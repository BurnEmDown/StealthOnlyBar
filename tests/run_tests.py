"""Runs StealthOnlyBar against a stubbed WoW API (tests/mock.lua).

    pip install lupa
    python tests/run_tests.py

This checks the addon's own logic: loading, settings, layout, key handling, the settings
window and the minimap button. It can't check the secure snippets as the game runs them,
or how anything looks, so it doesn't replace testing in the game.
"""
import os
import re
import sys

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOCK = os.path.join(ROOT, "tests", "mock.lua")

PRELUDE = r'''
local function fire(ev, ...)
  for _, f in ipairs(ALL) do if f.scripts.OnEvent then f.scripts.OnEvent(f, ev, ...) end end
end
FIRE = fire
'''

CHECKS = {
    "loads with defaults": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        local db = StealthOnlyBarDB
        assert(db.page == 7, "rogue default page should be 7")
        assert(db.rows == 1, "default rows should be 1")
        assert(StealthOnlyBarButton1:GetAttribute("action") == 73)
        assert(StealthOnlyBarButton12:GetAttribute("action") == 84)
        assert(StealthOnlyBarFrame.driver == "[stealth] on; off")
    ''',
    "setup mode toggles the driver": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        SlashCmdList.STEALTHONLYBAR("config")
        assert(StealthOnlyBarFrame.driver == "config")
        SlashCmdList.STEALTHONLYBAR("lock")
        assert(StealthOnlyBarFrame.driver == "[stealth] on; off")
    ''',
    "changes in combat wait for combat to end": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        inCombat = true
        SlashCmdList.STEALTHONLYBAR("page 9")
        assert(StealthOnlyBarButton1:GetAttribute("action") == 73)
        inCombat = false
        FIRE("PLAYER_REGEN_ENABLED")
        assert(StealthOnlyBarButton1:GetAttribute("action") == 97)
    ''',
    "custom keys and takeover": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        SlashCmdList.STEALTHONLYBAR("keys 1 2 3 4 5 e q t f r c x")
        local h = StealthOnlyBarFrame
        assert(h:GetAttribute("takeover") == true)
        assert(h:GetAttribute("key1-6") == "E" and h:GetAttribute("key1-12") == "X")
        FIRE("UPDATE_BINDINGS")
        assert(h:GetAttribute("key1-6") == "E", "UPDATE_BINDINGS must not wipe custom keys")
    ''',
    "rows give the expected layout": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        local expect = { [1] = "12", [2] = "6,6", [5] = "3,3,2,2,2", [7] = "2,2,2,2,2,1,1", [12] = "1,1,1,1,1,1,1,1,1,1,1,1" }
        for n, want in pairs(expect) do
          SlashCmdList.STEALTHONLYBAR("rows " .. n)
          local rows = {}
          for i = 1, 12 do
            local r = math.floor(-_G["StealthOnlyBarButton" .. i].pt[2] / 49 + 0.5)
            rows[r] = (rows[r] or 0) + 1
          end
          local t = {}
          for r = 0, 11 do if rows[r] then t[#t + 1] = rows[r] end end
          assert(table.concat(t, ",") == want, n .. " rows gave " .. table.concat(t, ","))
        end
    ''',
    "old 'buttons per row' setting migrates": r'''
        StealthOnlyBarDB = { columns = 6 }
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        assert(StealthOnlyBarDB.rows == 2 and StealthOnlyBarDB.columns == nil)
    ''',
    "a key slot can be set again and again": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        SlashCmdList.STEALTHONLYBAR("")
        local slot
        for _, f in ipairs(ALL) do if f.index == 3 and f.template == "UIPanelButtonTemplate" then slot = f end end
        local c = StealthOnlyBarKeyCatcher
        for _, key in ipairs({ "E", "F", "G" }) do
          slot.scripts.OnClick(slot, "LeftButton")
          assert(c:IsShown(), "catcher should show while capturing")
          c.scripts.OnKeyDown(c, key)
          assert(not c:IsShown())
          assert(NS.GetStealthKey(3) == key, "slot 3 should be " .. key)
        end
    ''',
    "escape closes the settings window": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        SlashCmdList.STEALTHONLYBAR("")
        local w = StealthOnlyBarOptions
        assert(w:IsShown())
        w.scripts.OnKeyDown(w, "ESCAPE")
        assert(not w:IsShown())
        SlashCmdList.STEALTHONLYBAR("")
        assert(w.prop == true, "reopened window must pass keys on to the game")
    ''',
    "buttons stay out of Blizzard's action-bar loop": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        for _, t in ipairs(TEMPLATES_USED) do
          assert(not t:find("ActionBarButtonTemplate"),
            "ActionBarButtonTemplate joins Blizzard's shared loop and spreads taint (secret SetCooldown error)")
        end
        local b = StealthOnlyBarButton1
        assert(b:GetAttribute("type") == "action")
    ''',
    "secure click handler wins over the flyout click": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        -- Later templates' scripts win. ActionButtonTemplate brings FlyoutButtonTemplate's
        -- OnClick (opens flyouts, casts nothing), so the secure template must be last.
        local t = StealthOnlyBarButton1.template
        local last = t:match("([^,%s]+)%s*$")
        assert(last == "SecureActionButtonTemplate", "secure template must be last, got: " .. t)
        assert(StealthOnlyBarButton1.scripts.OnClick == nil, "the addon must not set OnClick (it would be insecure)")
    ''',
    "nothing hooks the secure bar frame": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        local h = StealthOnlyBarFrame
        for name in pairs(h.scripts) do
          error("script/hook on the secure header: " .. name .. " (could taint the stealth handler)")
        end
    ''',
    "icons refresh when the bar appears": r'''
        ACTIONS[73] = 132320
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        local b = StealthOnlyBarButton1
        b.icon.tex = nil
        local display
        for _, f in ipairs(ALL) do if f.scripts.OnUpdate and f.scripts.OnEvent and not f.name then display = f end end
        StealthOnlyBarFrame.shown = true      -- the secure handler showed the bar
        display.scripts.OnUpdate(display, 0.01)
        assert(b.icon.tex == 132320, "bar appearing should trigger an update")
    ''',
    "buttons show icons, fade empty slots": r'''
        ACTIONS[73] = 132320
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        NS.UpdateButtons()
        local b1, b2 = StealthOnlyBarButton1, StealthOnlyBarButton2
        assert(b1.icon.tex == 132320, "slot 73 icon")
        assert(b1.alpha == 1 and b2.alpha == 0, "empty slot should be faded out")
        SlashCmdList.STEALTHONLYBAR("config")
        assert(b2.alpha == 1, "empty slots visible in setup mode")
    ''',
    "secret values in combat don't break the buttons": r'''
        ACTIONS[73] = 132320
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        NS.UpdateButtons()
        local b = StealthOnlyBarButton1
        local before = DURATIONS_SET
        SECRET_MODE = true
        inCombat = true
        NS.UpdateButtons()             -- must not raise
        assert(DURATIONS_SET > before, "cooldown should go through duration objects")
        assert(b.icon.color[1] == 1, "secret usability must leave the colour alone")
        SECRET_MODE = false
        inCombat = false
    ''',
    "drag and drop places and picks up actions": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        local b = StealthOnlyBarButton5
        b.scripts.OnReceiveDrag(b)
        assert(PLACED == 77)
        b.scripts.OnDragStart(b)
        assert(PICKED == 77)
        PLACED = nil
        inCombat = true
        b.scripts.OnReceiveDrag(b)
        assert(PLACED == nil, "no placing in combat")
        inCombat = false
    ''',
    "minimap button opens the window and hides on request": r'''
        FIRE("ADDON_LOADED", "StealthOnlyBar")
        local mm = StealthOnlyBarMinimapButton
        assert(mm:IsShown())
        mm.scripts.OnClick(mm, "LeftButton")
        assert(StealthOnlyBarOptions:IsShown())
        SlashCmdList.STEALTHONLYBAR("minimap")
        assert(not mm:IsShown())
    ''',
}

# Extra stubs the checks rely on: recorded points/sizes, HookScript, keyboard propagation.
PATCHES = [
    ("function f:GetPoint()",
     "function f:SetPoint(p, rel, rp, x, y) self.pt = {x or 0, y or 0} end\n"
     "  function f:SetSize(w, h) self.sz = {w, h} end\n  function f:GetPoint()"),
    ("function f:SetScript(n, fn) self.scripts[n] = fn end",
     "function f:SetScript(n, fn) self.scripts[n] = fn end\n"
     "  function f:HookScript(n, fn) local o = self.scripts[n]; self.scripts[n] = function(...) if o then o(...) end fn(...) end end\n"
     "  function f:SetPropagateKeyboardInput(v) self.prop = v end"),
]


def fresh_runtime():
    src = open(MOCK).read()
    for old, new in PATCHES:
        assert old in src, "mock.lua changed; update PATCHES"
        src = src.replace(old, new, 1)
    lua = lua51.LuaRuntime()
    lua.globals().ADDON_DIR = ROOT.replace("\\", "/")
    lua.execute(src)
    lua.execute(PRELUDE)
    return lua


def syntax_check():
    lua = lua51.LuaRuntime()
    ok = True
    for name in ("Core.lua", "Options.lua", "Minimap.lua"):
        code = open(os.path.join(ROOT, name)).read()
        err = lua.execute('local s, n = ...; local f, e = loadstring(s, n); return e', code, name)
        if err:
            print(f"FAIL syntax {name}: {err}")
            ok = False
        # Restricted-environment snippets are Lua bodies run by the secure handler.
        for m in re.finditer(r'(?:SetAttribute\("[^"]+",|Execute\()\s*\[\[(.*?)\]\]', code, re.S):
            body = "local self, stateid, newstate = ...\n" + m.group(1)
            err = lua.execute('local s = ...; local f, e = loadstring(s, "snippet"); return e', body)
            if err:
                print(f"FAIL snippet in {name}: {err}")
                ok = False
    return ok


def main():
    failed = 0 if syntax_check() else 1
    for name, body in CHECKS.items():
        try:
            fresh_runtime().execute(body)
            print(f"ok    {name}")
        except Exception as e:  # noqa: BLE001 - report any Lua error as a failed check
            failed += 1
            print(f"FAIL  {name}: {e}")
    print("all passed" if not failed else f"{failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
