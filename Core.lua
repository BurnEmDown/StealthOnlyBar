--[[
	StealthOnlyBar - WoW: Forever (1.60.1, Interface 16001)

	A separate 12-button action bar that is shown only while [stealth] is true
	(Stealth, Vanish, Prowl, Shadowmeld). Visibility and optional key takeover
	are handled by a secure state driver, so both work in combat.
]]

local ADDON_NAME, ns = ...
ns.onLoad = {} -- other files add functions here; called with db after SavedVariables load
local NUM_BUTTONS = 12
local BUTTON_PREFIX = "StealthOnlyBarButton"

-- Key Bindings UI labels -----------------------------------------------------
BINDING_HEADER_STEALTHONLYBAR = "StealthOnlyBar"
for i = 1, NUM_BUTTONS do
	_G["BINDING_NAME_CLICK " .. BUTTON_PREFIX .. i .. ":LeftButton"] = "Stealth Bar Button " .. i
end

-- Defaults --------------------------------------------------------------------
-- Page 7 (slots 73-84) is bonus bar 1: what Action Bar 1 switches to in rogue stealth and in
-- druid Cat Form (where Prowl lives). Existing stealth setups carry over. Confirmed in Forever:
-- C_ActionBar.GetBonusBarIndexForSlot(73) == C_ActionBar.GetBonusBarIndex() == 7 while stealthed.
local function DefaultPage()
	return 7
end

local DEFAULTS = {
	page = nil,        -- filled by DefaultPage() on first load
	scale = 1,
	rows = 1,
	spacing = 4,
	takeover = false,  -- while stealthed, Action Button 1-12 keys press this bar instead
	showEmpty = false, -- show empty slots outside of config mode
	point = { "BOTTOM", "UIParent", "BOTTOM", 0, 200 },
	keys = nil,        -- explicit stealth keys per button; nil = use Action Button 1-12 keys
	minimap = { hide = false, angle = 200 },
}
ns.DEFAULTS = DEFAULTS

local db
local configMode = false
local pending = {} -- work deferred until combat ends

local function Print(msg)
	print("|cff8f8fffStealthOnlyBar|r: " .. msg)
end

-- Run fn now, or once combat ends if we are locked down.
local function OutOfCombat(key, fn)
	if InCombatLockdown() then
		pending[key] = fn
		return false
	end
	fn()
	return true
end

-- Secure header -----------------------------------------------------------------
local header = CreateFrame("Frame", "StealthOnlyBarFrame", UIParent, "SecureHandlerStateTemplate")
header:SetMovable(true)
header:SetClampedToScreen(true)
header:Hide()

-- Runs in the restricted environment. `...` = state ("on", "off" or "config").
header:SetAttribute("refresh", [[
	local state = ...

	-- Bindings first: Show/Hide below runs the buttons' own show/hide scripts, and nothing
	-- after that point should be able to affect the bindings.
	self:ClearBindings()
	if state == "on" and self:GetAttribute("takeover") then
		for i = 1, 12 do
			local name = "StealthOnlyBarButton" .. i
			local k1 = self:GetAttribute("key1-" .. i)
			local k2 = self:GetAttribute("key2-" .. i)
			if k1 then self:SetBindingClick(true, k1, name, "LeftButton") end
			if k2 then self:SetBindingClick(true, k2, name, "LeftButton") end
		end
	end

	if state == "on" or state == "config" then
		self:Show()
	else
		self:Hide()
	end
]])

header:SetAttribute("_onstate-stealth", [[
	self:RunAttribute("refresh", newstate)
]])

-- Buttons -------------------------------------------------------------------------
local buttons = {}

local function UpdateHotkey(button)
	local hotkey = button.HotKey
	if not hotkey then return end
	local key
	if db and db.takeover then
		-- Use the cached key: while takeover is active the live binding is shadowed.
		key = header:GetAttribute("key1-" .. button.index) or GetBindingKey("ACTIONBUTTON" .. button.index)
	end
	key = key or GetBindingKey("CLICK " .. button:GetName() .. ":LeftButton")
	if key then
		hotkey:SetText(GetBindingText(key, true))
		hotkey:Show()
	else
		hotkey:SetText("")
		hotkey:Hide()
	end
end

--[[
	Why not Blizzard's ActionBarButtonTemplate: it registers every button with Blizzard's
	shared action-bar event loop. Our buttons are created by addon code, so they're tainted,
	and in combat that taint reaches Blizzard's own buttons further down the loop. Their
	cooldown update then fails on secret values ("Secret values are only allowed during
	untainted execution"). So the buttons here are SecureActionButtonTemplate (the click)
	plus ActionButtonTemplate (art only; listed first, see CreateButton), and everything they display is updated by this
	addon's own event frame, using APIs that accept secret values.
]]

-- Secret-value helpers ----------------------------------------------------------------
local issecret = issecretvalue or function() return false end

-- A boolean we may branch on, or nil if it's secret (tainted code can't test secrets).
local function Known(v)
	if issecret(v) then return nil end
	return v and true or false
end

-- Call a widget method, ignoring "secret value" errors on builds that refuse it.
local function Try(obj, method, ...)
	local fn = obj and obj[method]
	if fn then pcall(fn, obj, ...) end
end

local WHITE = { 1, 1, 1 }
local UNUSABLE = { 0.4, 0.4, 0.4 }
local NO_MANA = { 0.5, 0.5, 1.0 }
local OUT_OF_RANGE = { 1, 0.15, 0.15 }

local function Part(b, key, suffix)
	return b[key] or _G[b:GetName() .. suffix]
end

local function CreateButton(i)
	local name = BUTTON_PREFIX .. i
	-- Order matters: when templates are combined, the later one's scripts win. ActionButtonTemplate
	-- inherits FlyoutButtonTemplate, whose OnClick (Flyout_OnClick) only opens spell flyouts. The
	-- secure template must come last so its OnClick (SecureActionButton_OnClick -> UseAction) wins,
	-- as in Blizzard's own ActionBarButtonTemplate.
	local b = CreateFrame("CheckButton", name, header, "ActionButtonTemplate, SecureActionButtonTemplate")
	b.index = i
	b:SetAttribute("type", "action")
	-- Key-binding clicks arrive as a down and an up event. The secure button acts on whichever
	-- matches the "ActionButtonUseKeyDown" setting, so it must receive both.
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:RegisterForDrag("LeftButton", "RightButton")

	b.iconTex = Part(b, "icon", "Icon")
	b.countText = Part(b, "Count", "Count")
	b.hotkeyText = Part(b, "HotKey", "HotKey")
	b.nameText = Part(b, "Name", "Name")
	b.cd = Part(b, "cooldown", "Cooldown")
	if not b.cd then
		b.cd = CreateFrame("Cooldown", name .. "SOBCooldown", b, "CooldownFrameTemplate")
		b.cd:SetAllPoints()
	end
	b.HotKey = b.hotkeyText -- used by UpdateHotkey
	if b.Border then b.Border:Hide() end -- the "equipped item" border isn't used
	if b.nameText then b.nameText:SetText("") end

	-- Drag and drop, out of combat (PickupAction/PlaceAction are blocked in combat).
	b:SetScript("OnDragStart", function(self)
		if InCombatLockdown() then return end
		if LOCK_ACTIONBAR == "1" and not IsModifiedClick("PICKUPACTION") then return end
		PickupAction(self:GetAttribute("action"))
		ns.UpdateButtons()
	end)
	b:SetScript("OnReceiveDrag", function(self)
		if InCombatLockdown() then return end
		PlaceAction(self:GetAttribute("action"))
		ns.UpdateButtons()
	end)

	b:SetScript("OnEnter", function(self)
		local slot = self:GetAttribute("action")
		if slot and HasAction(slot) then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			Try(GameTooltip, "SetAction", slot)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

for i = 1, NUM_BUTTONS do
	local b = CreateButton(i)
	buttons[i] = b
	header:SetFrameRef("btn" .. i, b)
end

-- Display updates (our own events; never runs inside Blizzard's action-bar code) ----------
local function SetColor(tex, c)
	if tex then tex:SetVertexColor(c[1], c[2], c[3]) end
end

local function UpdateCooldown(b, slot)
	local cd = b.cd
	if C_ActionBar and C_ActionBar.GetActionCooldownDuration and cd.SetCooldownFromDurationObject then
		-- Duration objects are the Midnight-era way: allowed even when the values are secret.
		local ok, duration = pcall(C_ActionBar.GetActionCooldownDuration, slot)
		if ok and duration then
			Try(cd, "SetCooldownFromDurationObject", duration)
			return
		end
	end
	-- Older clients: plain numbers, only if they aren't secret.
	local getcd = (C_ActionBar and C_ActionBar.GetActionCooldown) or nil
	local start, duration, enable, modRate
	if getcd then
		local info = getcd(slot)
		if info then start, duration, enable, modRate = info.startTime, info.duration, info.isEnabled, info.modRate end
	elseif GetActionCooldown then
		start, duration, enable, modRate = GetActionCooldown(slot)
	end
	if issecret(start) or issecret(duration) then return end
	if start and duration and duration > 0 and enable ~= false and enable ~= 0 then
		cd:SetCooldown(start, duration, modRate)
	else
		cd:Clear()
	end
end

local function UpdateUsable(b, slot)
	local usable, noMana = IsUsableAction(slot)
	local u, m = Known(usable), Known(noMana)
	if u == nil or m == nil then return end -- secret: leave the current colour
	if u then
		SetColor(b.iconTex, WHITE)
	elseif m then
		SetColor(b.iconTex, NO_MANA)
	else
		SetColor(b.iconTex, UNUSABLE)
	end
end

local function UpdateRange(b, slot)
	if not b.hotkeyText then return end
	local inRange = IsActionInRange and IsActionInRange(slot)
	local known = Known(inRange)
	-- nil from the API = no range requirement; secret = can't tell. Both: normal colour.
	if inRange ~= nil and known == false then
		SetColor(b.hotkeyText, OUT_OF_RANGE)
	else
		SetColor(b.hotkeyText, WHITE)
	end
end

local function UpdateButton(b)
	local slot = b:GetAttribute("action")
	if not slot then return end
	local has = HasAction(slot)
	local showAll = configMode or (db and db.showEmpty)

	-- Empty slots are faded out rather than hidden: Hide() on a secure button is blocked in combat.
	b:SetAlpha((has or showAll) and 1 or 0)

	if not has then
		if b.iconTex then b.iconTex:Hide() end
		b.cd:Clear()
		if b.countText then b.countText:SetText("") end
		Try(b, "SetChecked", false)
		return
	end

	if b.iconTex then
		b.iconTex:SetTexture(GetActionTexture(slot))
		b.iconTex:Show()
	end
	if b.countText then
		local count = GetActionDisplayCount and GetActionDisplayCount(slot) or ""
		Try(b.countText, "SetText", count)
	end
	local checked = Known(IsCurrentAction(slot)) or Known(IsAutoRepeatAction(slot)) or false
	Try(b, "SetChecked", checked)
	UpdateCooldown(b, slot)
	UpdateUsable(b, slot)
	UpdateRange(b, slot)
end

function ns.UpdateButtons()
	for _, b in ipairs(buttons) do UpdateButton(b) end
end

-- Batch event bursts into one update on the next frame.
local display = CreateFrame("Frame")
local dirty = false
local rangeElapsed = 0
local wasVisible = false
display:SetScript("OnUpdate", function(_, elapsed)
	local visible = header:IsVisible()
	if visible and not wasVisible then dirty = true end -- bar just appeared
	wasVisible = visible
	if dirty then
		dirty = false
		ns.UpdateButtons()
	end
	-- Range has no reliable event on every build; poll it while the bar is visible.
	rangeElapsed = rangeElapsed + elapsed
	if rangeElapsed > 0.2 and header:IsVisible() then
		rangeElapsed = 0
		for _, b in ipairs(buttons) do
			local slot = b:GetAttribute("action")
			if slot and HasAction(slot) then
				UpdateRange(b, slot)
				UpdateUsable(b, slot)
			end
		end
	end
end)
for _, event in ipairs({
	"PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN",
	"ACTIONBAR_UPDATE_STATE", "ACTIONBAR_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN",
	"SPELL_UPDATE_USABLE", "SPELL_UPDATE_CHARGES", "UPDATE_SHAPESHIFT_FORM",
	"UPDATE_STEALTH", "PLAYER_TARGET_CHANGED", "UNIT_POWER_FREQUENT", "BAG_UPDATE_DELAYED",
	"START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL", "LOSS_OF_CONTROL_ADDED",
}) do
	pcall(display.RegisterEvent, display, event) -- skip events this client doesn't have
end
display:SetScript("OnEvent", function() dirty = true end)
-- No scripts or hooks on the secure header itself: it's shown by the secure stealth handler,
-- and addon code running inside that handler could taint it. The OnUpdate above notices
-- the bar appearing instead (see wasVisible).

-- Layout / attributes (out of combat only) -------------------------------------------
local function ApplyLayout()
	local size = buttons[1]:GetWidth()
	local rows = math.max(1, math.min(NUM_BUTTONS, db.rows))
	local sp = db.spacing

	-- Spread 12 buttons over exactly `rows` rows. When it doesn't divide evenly
	-- (5, 7-11 rows), the top rows get one extra button. Rows are left-aligned.
	local base = math.floor(NUM_BUTTONS / rows)
	local extra = NUM_BUTTONS % rows
	local cols = base + (extra > 0 and 1 or 0)

	local i = 1
	for row = 0, rows - 1 do
		local inRow = base + (row < extra and 1 or 0)
		for col = 0, inRow - 1 do
			local b = buttons[i]
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", header, "TOPLEFT", col * (size + sp), -row * (size + sp))
			i = i + 1
		end
	end

	header:SetSize(cols * size + (cols - 1) * sp, rows * size + (rows - 1) * sp)
	header:SetScale(db.scale)

	local p = db.point
	header:ClearAllPoints()
	header:SetPoint(p[1], _G[p[2]] or UIParent, p[3], p[4], p[5])
end

local function ApplyActions()
	local first = (db.page - 1) * NUM_BUTTONS
	for i, b in ipairs(buttons) do
		b:SetAttribute("type", "action")
		b:SetAttribute("action", first + i)
	end
end

-- Keys used while stealthed: an explicit list from /sob keys, or else whatever is
-- bound to Action Button 1-12.
local function StealthKeys(i)
	if db.keys then
		return db.keys[i] or nil, nil -- false marks a deliberately empty slot
	end
	return GetBindingKey("ACTIONBUTTON" .. i)
end

local function ApplyKeys()
	for i = 1, NUM_BUTTONS do
		local k1, k2 = StealthKeys(i)
		header:SetAttribute("key1-" .. i, k1)
		header:SetAttribute("key2-" .. i, k2)
	end
	header:SetAttribute("takeover", db.takeover)
	for _, b in ipairs(buttons) do UpdateHotkey(b) end
end

local function ApplyDriver()
	UnregisterStateDriver(header, "stealth")
	if configMode then
		RegisterStateDriver(header, "stealth", "config")
	else
		RegisterStateDriver(header, "stealth", "[stealth] on; off")
	end
	ns.UpdateButtons() -- empty-slot visibility depends on setup mode / showEmpty
	-- Re-run the handler with the current state so bindings/visibility are fresh.
	header:Execute([[ self:RunAttribute("refresh", self:GetAttribute("state-stealth")) ]])
end

local function ApplyAll()
	OutOfCombat("all", function()
		ApplyLayout()
		ApplyActions()
		ApplyKeys()
		ApplyDriver()
	end)
end

-- Mover overlay (config mode) ---------------------------------------------------------
local mover = CreateFrame("Frame", nil, header, "BackdropTemplate")
mover:SetAllPoints()
mover:SetFrameLevel(header:GetFrameLevel() + 20)
mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
mover:SetBackdropColor(0.3, 0.3, 1, 0.25)
mover:EnableMouse(false)
mover:Hide()

local label = mover:CreateFontString(nil, "OVERLAY", "GameFontNormal")
label:SetPoint("BOTTOM", mover, "TOP", 0, 4)
label:SetText("StealthOnlyBar: drag this handle to move | /sob lock when done")

local handle = CreateFrame("Frame", nil, mover)
handle:SetPoint("BOTTOMLEFT", mover, "TOPLEFT", 0, 20)
handle:SetPoint("BOTTOMRIGHT", mover, "TOPRIGHT", 0, 20)
handle:SetHeight(16)
local handleTex = handle:CreateTexture(nil, "BACKGROUND")
handleTex:SetAllPoints()
handleTex:SetColorTexture(0.3, 0.3, 1, 0.7)
handle:EnableMouse(true)
handle:RegisterForDrag("LeftButton")
handle:SetScript("OnDragStart", function()
	if not InCombatLockdown() then header:StartMoving() end
end)
handle:SetScript("OnDragStop", function()
	header:StopMovingOrSizing()
	local point, _, relPoint, x, y = header:GetPoint(1)
	db.point = { point, "UIParent", relPoint, x, y }
end)

local function SetConfigMode(on)
	if InCombatLockdown() then
		Print("can't change setup mode in combat.")
		return
	end
	configMode = on
	mover:SetShown(on)
	ApplyDriver()
	if on then
		Print("setup mode: the bar is shown. Drag spells onto it, drag the blue handle to move it. Type /sob lock when done.")
	else
		Print("locked. The bar now shows only while stealthed.")
	end
end

-- Shared with Options.lua / Minimap.lua ------------------------------------------------
ns.Print = Print
ns.ApplyAll = ApplyAll
ns.SetConfigMode = SetConfigMode
ns.IsConfigMode = function() return configMode end
ns.GetStealthKey = function(i) return header:GetAttribute("key1-" .. i) end
ns.IsTakeoverActive = function()
	return db.takeover and header:GetAttribute("state-stealth") == "on"
end

-- /sob debug: everything needed to tell why the bar or its keys aren't working.
local function Debug()
	local _, class = UnitClass("player")
	local cond = SecureCmdOptionParse and SecureCmdOptionParse("[stealth] on; off") or "?"
	Print("debug")
	print(("  class=%s  page=%d  [stealth] now=%s  bar state=%s  bar shown=%s  setup=%s"):format(
		class, db.page, tostring(cond), tostring(header:GetAttribute("state-stealth")),
		tostring(header:IsShown()), tostring(configMode)))
	print(("  takeover=%s  custom keys=%s  ActionButtonUseKeyDown=%s  in combat=%s"):format(
		tostring(db.takeover), db.keys and "yes" or "no (Action Button 1-12)",
		tostring(GetCVar and GetCVar("ActionButtonUseKeyDown")), tostring(InCombatLockdown())))
	for i, b in ipairs(buttons) do
		local slot = b:GetAttribute("action")
		local key = header:GetAttribute("key1-" .. i)
		local now = key and GetBindingAction and GetBindingAction(key, true) or ""
		print(("  %2d: slot %s %s | key %s -> %s"):format(
			i, tostring(slot), (slot and HasAction(slot)) and "has spell" or "EMPTY",
			key and GetBindingText(key, true) or "none", now ~= "" and now or "nothing"))
	end
	print("  (While stealthed with takeover on, each key should point at CLICK StealthOnlyBarButtonN.)")
end

-- Slash commands --------------------------------------------------------------------
local function Help()
	Print("commands:")
	print("  /sob         - open the settings window")
	print("  /sob minimap - show/hide the minimap button")
	print("  /sob config  - show the bar to set it up and move it")
	print("  /sob lock    - leave setup mode")
	print("  /sob page <1-15>  - advanced: raw action page (now " .. db.page .. "). The window names them by action bar.")
	print("  /sob scale <0.5-2>, /sob rows <1-12>, /sob spacing <0-20>")
	print("  /sob takeover on|off - stealthed: Action Button 1-12 keys press this bar (now " .. (db.takeover and "on" or "off") .. ")")
	print("  /sob keys 1 2 3 4 5 E Q T F R C X - exact keys for buttons 1-12 while stealthed (also turns takeover on)")
	print("  /sob keys auto - go back to the keys bound to Action Button 1-12")
	print("  /sob empty on|off - show empty slots (now " .. (db.showEmpty and "on" or "off") .. ")")
	print("  /sob reset   - reset position and layout")
	print("  /sob debug   - show bar state, slots and key bindings")
end

SLASH_STEALTHONLYBAR1 = "/sob"
SLASH_STEALTHONLYBAR2 = "/stealthbar"
SlashCmdList.STEALTHONLYBAR = function(input)
	local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	local num = tonumber(arg)

	if cmd == "" or cmd == "options" then
		if ns.ToggleOptions then ns.ToggleOptions() else Help() end
	elseif cmd == "help" then
		Help()
	elseif cmd == "debug" then
		Debug()
	elseif cmd == "minimap" then
		db.minimap.hide = not db.minimap.hide
		if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
		Print("minimap button " .. (db.minimap.hide and "hidden" or "shown") .. ".")
	elseif cmd == "config" or cmd == "unlock" then
		SetConfigMode(true)
	elseif cmd == "lock" then
		SetConfigMode(false)
	elseif cmd == "page" and num and num >= 1 and num <= 15 then
		db.page = math.floor(num)
		ApplyAll()
		Print("using action page " .. db.page .. " (slots " .. ((db.page - 1) * 12 + 1) .. "-" .. (db.page * 12) .. ").")
	elseif cmd == "scale" and num and num >= 0.5 and num <= 2 then
		db.scale = num
		ApplyAll()
	elseif cmd == "rows" and num and num >= 1 and num <= 12 then
		db.rows = math.floor(num)
		ApplyAll()
	elseif cmd == "spacing" and num and num >= 0 and num <= 20 then
		db.spacing = num
		ApplyAll()
	elseif cmd == "takeover" and (arg == "on" or arg == "off") then
		db.takeover = (arg == "on")
		ApplyAll()
		Print("key takeover " .. arg .. ".")
	elseif cmd == "keys" and arg == "auto" then
		db.keys = nil
		ApplyAll()
		Print("stealth keys follow your Action Button 1-12 bindings.")
	elseif cmd == "keys" and arg ~= "" then
		local list = {}
		for token in arg:gmatch("%S+") do
			list[#list + 1] = token:upper()
		end
		if #list > NUM_BUTTONS then
			Print("at most " .. NUM_BUTTONS .. " keys, one per button.")
		else
			db.keys = list
			db.takeover = true
			ApplyAll()
			Print("while stealthed, " .. table.concat(list, " ") .. " press stealth bar buttons 1-" .. #list .. ". Your main bar is unchanged.")
		end
	elseif cmd == "empty" and (arg == "on" or arg == "off") then
		db.showEmpty = (arg == "on")
		ApplyAll()
	elseif cmd == "reset" then
		db.point = CopyTable(DEFAULTS.point)
		db.scale, db.rows, db.spacing = DEFAULTS.scale, DEFAULTS.rows, DEFAULTS.spacing
		ApplyAll()
		Print("position and layout reset.")
	else
		Help()
	end
	if InCombatLockdown() and cmd ~= "" then
		Print("in combat: the change will apply when combat ends.")
	end
end

-- Events -------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UPDATE_BINDINGS")

events:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
		StealthOnlyBarDB = StealthOnlyBarDB or {}
		db = StealthOnlyBarDB
		-- 0.4.3 and earlier saved "buttons per row"; convert it to a row count.
		if db.columns and db.rows == nil then
			db.rows = math.ceil(NUM_BUTTONS / math.max(1, db.columns))
		end
		db.columns = nil
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil then
				db[k] = type(v) == "table" and CopyTable(v) or v
			end
		end
		db.page = db.page or DefaultPage()
		ns.db = db
		ApplyAll()
		for _, fn in ipairs(ns.onLoad) do fn(db) end
		events:UnregisterEvent("ADDON_LOADED")

	elseif event == "PLAYER_REGEN_ENABLED" then
		for key, fn in pairs(pending) do
			pending[key] = nil
			fn()
		end

	elseif event == "UPDATE_BINDINGS" and db then
		-- Our own override bindings (takeover) also fire UPDATE_BINDINGS, and while
		-- they're active the ACTIONBUTTON keys are shadowed. Only re-read keys when
		-- takeover isn't currently applied, and only re-run the handler on a change.
		OutOfCombat("keys", function()
			local takeoverActive = db.takeover and header:GetAttribute("state-stealth") == "on"
			if not takeoverActive then
				local changed = false
				for i = 1, NUM_BUTTONS do
					local k1, k2 = StealthKeys(i)
					if header:GetAttribute("key1-" .. i) ~= k1 or header:GetAttribute("key2-" .. i) ~= k2 then
						changed = true
						break
					end
				end
				if changed then
					ApplyKeys()
					header:Execute([[ self:RunAttribute("refresh", self:GetAttribute("state-stealth")) ]])
				end
			end
			for _, b in ipairs(buttons) do UpdateHotkey(b) end
		end)
	end
end)
