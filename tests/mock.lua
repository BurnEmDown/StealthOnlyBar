inCombat = false
local function noop() end
function newFrame(kind, name, parent, template)
  local f = {attrs = {}, scripts = {}, name = name, shown = false, template = template}
  if template then TEMPLATES_USED[#TEMPLATES_USED + 1] = template end
  setmetatable(f, {__index = function(_, k) if type(k) == "string" and k:match("^%l") then return nil end if k == "TitleText" or k == "Text" or k == "text" or k == "Border" or k == "Name" or k == "NormalTexture" or k == "Flash" then return nil end return noop end})
  function f:SetAttribute(k, v)
    if inCombat and template and template:find("Secure") then error("protected SetAttribute in combat") end
    self.attrs[k] = v end
  function f:GetAttribute(k) return self.attrs[k] end
  function f:SetScript(n, fn) self.scripts[n] = fn end
  function f:GetScript(n) return self.scripts[n] end
  function f:GetWidth() return 45 end
  function f:GetName() return self.name end
  function f:GetFrameLevel() return 1 end
  function f:CreateFontString() return newFrame() end
  function f:CreateTexture() return newFrame() end
  function f:GetPoint() return "CENTER", nil, "CENTER", 10, 20 end
  function f:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
  function f:Hide() self.shown = false end
  function f:SetShown(v) if v then self:Show() else self:Hide() end end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown end
  function f:SetAlpha(a) self.alpha = a end
  function f:SetChecked(v) self.checked = v end
  function f:GetChecked() return self.checked end
  function f:SetText(t) self.text = t end
  function f:GetStringWidth() return #(tostring(self.text or "")) * 6 end
  function f:SetValue(v) self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
  function f:GetValue() return self.value end
  function f:GetThumbTexture() self.thumb = self.thumb or newFrame(); return self.thumb end
  function f:GetCenter() return 100, 100 end
  function f:GetEffectiveScale() return 1 end
  f.HotKey = {SetText=noop, Show=noop, Hide=noop, SetVertexColor=function(t, r, g, b) t.color = {r, g, b} end}
  if template and template:find("ActionButtonTemplate") then
    f.icon = {SetTexture=function(t, x) t.tex = x end, Show=noop, Hide=noop, SetVertexColor=function(t, r, g, b) t.color = {r, g, b} end}
    f.Count = {SetText=function(t, x) if x == SECRET and not ALLOW_SECRET_TEXT then error("secret") end t.text = x end}
    f.cooldown = {SetCooldownFromDurationObject=function() DURATIONS_SET = DURATIONS_SET + 1 end, Clear=noop, SetCooldown=function() error("SetCooldown must not be called with these values") end}
  end
  table.insert(ALL, f)
  if name then _G[name] = f end
  return f
end
ALL = {}
CreateFrame = newFrame
UIParent = newFrame("Frame", "UIParent")
Minimap = newFrame("Frame", "Minimap")
GameTooltip = newFrame("Frame", "GameTooltip")
GameTooltip_Hide = noop
UISpecialFrames = {}
tinsert = table.insert
UnitClass = function() return "Rogue", "ROGUE" end
InCombatLockdown = function() return inCombat end
GetBindingKey = function(a) if a:match("^ACTIONBUTTON") then return a:sub(13) end end
GetBindingText = function(k) return k end
IsAltKeyDown = function() return false end
IsControlKeyDown = function() return false end
IsShiftKeyDown = function() return SHIFT end
GetCursorPosition = function() return 150, 100 end
RegisterStateDriver = function(f, s, c) f.driver = c end
UnregisterStateDriver = noop
CopyTable = function(t) local r = {} for k,v in pairs(t) do r[k]=v end return r end
SlashCmdList = {}
-- Action API stubs. SECRET is a stand-in secret value: tainted code may store and pass it
-- but not test it, so the stubs below raise an error if the addon branches on one.
SECRET = setmetatable({}, {__tostring = function() return "<secret>" end})
issecretvalue = function(v) return v == SECRET end
SECRET_MODE = false
ACTIONS = {}            -- slot -> texture id for slots that hold something
HasAction = function(s) return ACTIONS[s] ~= nil end
GetActionTexture = function(s) return ACTIONS[s] end
GetActionDisplayCount = function(s) return SECRET_MODE and SECRET or "" end
IsUsableAction = function(s) if SECRET_MODE then return SECRET, SECRET end return true, false end
IsActionInRange = function(s) if SECRET_MODE then return SECRET end return true end
IsCurrentAction = function() if SECRET_MODE then return SECRET end return false end
IsAutoRepeatAction = function() return false end
DURATIONS_SET = 0
C_ActionBar = { GetActionCooldownDuration = function(s) return {duration = SECRET_MODE and SECRET or 0} end }
PickupAction = function(s) PICKED = s end
PlaceAction = function(s) PLACED = s end
LOCK_ACTIONBAR = "0"
IsModifiedClick = function() return false end
TEMPLATES_USED = {}
print = function(...) LAST = table.concat({...}, " ") end
local ns = {}
for _, file in ipairs({"Core.lua", "Options.lua", "Minimap.lua"}) do
  assert(loadfile(ADDON_DIR .. "/" .. file))("StealthOnlyBar", ns)
end
NS = ns
