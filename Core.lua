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
local function DefaultPage()
	local _, class = UnitClass("player")
	if class == "DRUID" then
		return 10 -- page 7 (73-84) is the Cat Form bar for druids
	end
	return 7 -- rogue stealth page (slots 73-84): existing stealth setups carry over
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
	if state == "on" or state == "config" then
		self:Show()
	else
		self:Hide()
	end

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

for i = 1, NUM_BUTTONS do
	local b = CreateFrame("CheckButton", BUTTON_PREFIX .. i, header, "ActionBarButtonTemplate")
	b.index = i
	b:SetID(0) -- ID 0 => Blizzard's mixin reads the explicit "action" attribute
	-- Key-binding clicks arrive as a down and an up event. The modern secure button acts
	-- on whichever one matches the "ActionButtonUseKeyDown" setting, so it must receive both.
	b:RegisterForClicks("AnyUp", "AnyDown")
	-- Our own hotkey text (Blizzard's looks up ACTIONBUTTONn by ID).
	b.UpdateHotkeys = UpdateHotkey
	buttons[i] = b
	header:SetFrameRef("btn" .. i, b)
end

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

local function SetGrid(show)
	local reason = ACTION_BUTTON_SHOW_GRID_REASON_CVAR or 1
	for _, b in ipairs(buttons) do
		if show and b.ShowGrid then
			b:ShowGrid(reason)
		elseif not show and b.HideGrid then
			b:HideGrid(reason)
		end
	end
end

local function ApplyActions()
	local first = (db.page - 1) * NUM_BUTTONS
	for i, b in ipairs(buttons) do
		b:SetAttribute("type", "action")
		b:SetAttribute("action", first + i)
		if b.UpdateAction then b:UpdateAction(true) end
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
	SetGrid(configMode or db.showEmpty)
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
	print("  /sob page <1-15>  - which action page the bar uses (now " .. db.page .. ")")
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
