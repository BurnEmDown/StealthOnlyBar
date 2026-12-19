--[[
	StealthOnlyBar - settings window (/sob or the minimap button)
]]

local _, ns = ...
local NUM_BUTTONS = 12
local WIDTH, HEIGHT = 400, 620

local frame -- created on first open
local refreshers = {} -- functions that re-read db into the controls

local function Refresh()
	for _, fn in ipairs(refreshers) do fn() end
end
ns.RefreshOptions = function()
	if frame and frame:IsShown() then Refresh() end
end

-- Apply a change and update the window.
local function Changed()
	ns.ApplyAll()
	Refresh()
end

-- Widgets -----------------------------------------------------------------------------
local function Header(parent, text, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	fs:SetPoint("TOPLEFT", 16, y)
	fs:SetText(text)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.35)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
	line:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
	return fs
end

local function Check(parent, label, tooltip, y, get, set)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", 14, y)
	cb:SetSize(26, 26)
	local text = cb.Text or cb.text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:ClearAllPoints()
	text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	text:SetFontObject("GameFontHighlight")
	text:SetText(label)
	cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	if tooltip then
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tooltip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", GameTooltip_Hide)
	end
	refreshers[#refreshers + 1] = function() cb:SetChecked(get()) end
	return cb
end

-- Self-contained horizontal slider (doesn't depend on Blizzard slider templates).
local function Slider(parent, label, y, min, max, step, format, get, set)
	local title = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOPLEFT", 20, y)
	title:SetText(label)

	local value = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	value:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -20, y)

	local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
	s:SetOrientation("HORIZONTAL")
	s:SetPoint("TOPLEFT", 20, y - 16)
	s:SetPoint("RIGHT", parent, "RIGHT", -20, 0)
	s:SetHeight(16)
	s:SetBackdrop({
		bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
		edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
		tile = true, tileSize = 8, edgeSize = 8,
		insets = { left = 3, right = 3, top = 6, bottom = 6 },
	})
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s:EnableMouseWheel(true)

	local updating = false
	s:SetScript("OnValueChanged", function(self, v)
		v = math.floor(v / step + 0.5) * step
		value:SetText(format(v))
		if not updating and v ~= get() then set(v) end
	end)
	s:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(self:GetValue() + delta * step)
	end)

	refreshers[#refreshers + 1] = function()
		updating = true
		s:SetValue(get())
		value:SetText(format(get()))
		updating = false
	end
	return s
end

local function PushButton(parent, text, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

-- Bars whose key bindings can be copied ---------------------------------------------------
-- Binding command prefixes as used by the default UI's Key Bindings screen.
local BARS = {
	{ label = "Action Bar 1 (main bar)", prefix = "ACTIONBUTTON" },
	{ label = "Action Bar 2", prefix = "MULTIACTIONBAR1BUTTON" },
	{ label = "Action Bar 3", prefix = "MULTIACTIONBAR2BUTTON" },
	{ label = "Action Bar 4", prefix = "MULTIACTIONBAR3BUTTON" },
	{ label = "Action Bar 5", prefix = "MULTIACTIONBAR4BUTTON" },
	{ label = "Action Bar 6", prefix = "MULTIACTIONBAR5BUTTON" },
	{ label = "Action Bar 7", prefix = "MULTIACTIONBAR6BUTTON" },
	{ label = "Action Bar 8", prefix = "MULTIACTIONBAR7BUTTON" },
}

local function BoundCount(bar)
	local n = 0
	for i = 1, NUM_BUTTONS do
		local k1, k2 = GetBindingKey(bar.prefix .. i)
		if k1 or k2 then n = n + 1 end
	end
	return n
end

-- Bars this client has (the Key Bindings screen names them), with their key counts.
local function AvailableBars()
	local list = {}
	for _, bar in ipairs(BARS) do
		if bar.prefix == "ACTIONBUTTON" or _G["BINDING_NAME_" .. bar.prefix .. "1"] then
			local n = BoundCount(bar)
			list[#list + 1] = { bar = bar, text = ("%s  |cff999999(%d key%s bound)|r"):format(bar.label, n, n == 1 and "" or "s") }
		end
	end
	return list
end

-- Minimal dropdown that doesn't depend on Blizzard's menu templates.
local function Dropdown(parent, width, getItems, onSelect)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)

	local arrow = b:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -6, -2)

	local list = CreateFrame("Frame", nil, b, "BackdropTemplate")
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
	list:SetWidth(width + 60)
	list:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	list:SetBackdropColor(0, 0, 0, 0.95)
	list:Hide()
	list.rows = {}

	function b:SetSelection(bar)
		self:SetText(bar.label)
	end

	b:SetScript("OnClick", function()
		if list:IsShown() then list:Hide() return end
		local items = getItems()
		for i, item in ipairs(items) do
			local row = list.rows[i]
			if not row then
				row = CreateFrame("Button", nil, list)
				row:SetHeight(18)
				row:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 18)
				row:SetPoint("RIGHT", list, "RIGHT", -8, 0)
				row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
				row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				row.text:SetPoint("LEFT", 4, 0)
				list.rows[i] = row
			end
			row.text:SetText(item.text)
			row:SetScript("OnClick", function()
				b:SetSelection(item.bar)
				onSelect(item.bar)
				list:Hide()
			end)
			row:Show()
		end
		for i = #items + 1, #list.rows do list.rows[i]:Hide() end
		list:SetHeight(#items * 18 + 12)
		list:Show()
	end)
	b:SetScript("OnHide", function() list:Hide() end)
	return b
end

-- Key capture ----------------------------------------------------------------------------
local IGNORED = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
	LALT = true, RALT = true, LMETA = true, RMETA = true, UNKNOWN = true,
}

local function ModifiedKey(key)
	local prefix = ""
	if IsAltKeyDown() then prefix = prefix .. "ALT-" end
	if IsControlKeyDown() then prefix = prefix .. "CTRL-" end
	if IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
	return prefix .. key
end

-- Make db.keys an explicit 12-entry list, starting from what's currently in effect.
local function EnsureExplicitKeys(db)
	if db.keys then return end
	local list = {}
	for i = 1, NUM_BUTTONS do
		list[i] = ns.GetStealthKey(i) or false
	end
	db.keys = list
end

local capturing -- the key slot button waiting for a key

-- One invisible frame does all key capture. Its keyboard settings are fixed at creation and
-- never changed: it receives keys only while shown, and never passes them on to the game.
local catcher = CreateFrame("Frame", "StealthOnlyBarKeyCatcher", UIParent)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:SetAllPoints(UIParent)
catcher:EnableKeyboard(true)
catcher:SetPropagateKeyboardInput(false)
catcher:EnableMouse(false) -- clicks still reach the window
catcher:Hide()

local function StopCapture()
	if capturing then
		capturing:UnlockHighlight()
		capturing = nil
	end
	catcher:Hide()
	Refresh()
end

local function StartCapture(slot)
	if capturing then capturing:UnlockHighlight() end
	capturing = slot
	Refresh() -- puts the previous slot's key text back
	slot:SetText("press a key")
	slot:LockHighlight()
	catcher:Show()
end

local function SetSlotKey(index, key)
	local db = ns.db
	EnsureExplicitKeys(db)
	if key then
		-- A key can only drive one stealth button.
		for i = 1, NUM_BUTTONS do
			if db.keys[i] == key then db.keys[i] = false end
		end
	end
	db.keys[index] = key or false
	db.takeover = true
	Changed()
end

-- One-time copy of a bar's 12 bindings into the stealth key slots (button n <- bar button n).
local function CopyFromBar(bar)
	if InCombatLockdown() then
		ns.Print("keys can't be changed in combat.")
		return
	end
	if ns.IsTakeoverActive() then
		-- While stealthed the takeover overrides hide the real bindings.
		ns.Print("leave stealth first, then copy.")
		return
	end
	if capturing then StopCapture() end
	local list, seen, shown = {}, {}, {}
	for i = 1, NUM_BUTTONS do
		local k1, k2 = GetBindingKey(bar.prefix .. i)
		local key = k1 or k2
		if key and seen[key] then key = nil end
		if key then seen[key] = true end
		list[i] = key or false
		shown[i] = key and GetBindingText(key, true) or "-"
	end
	local db = ns.db
	db.keys = list
	db.takeover = true
	Changed()
	ns.Print(("copied from %s: %s"):format(bar.label, table.concat(shown, " ")))
end

catcher:SetScript("OnKeyDown", function(_, key)
	if not capturing or IGNORED[key] then return end
	local index = capturing.index
	if key == "ESCAPE" then StopCapture() return end
	StopCapture()
	SetSlotKey(index, ModifiedKey(key))
end)

local function KeySlot(parent, index)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(84, 22)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local num = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	num:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 2, 1)
	num:SetText("Button " .. index)

	b:SetScript("OnClick", function(self, mouse)
		if InCombatLockdown() then
			ns.Print("keys can't be changed in combat.")
			return
		end
		if mouse == "RightButton" then
			StopCapture()
			SetSlotKey(index, nil)
			return
		end
		if capturing == self then StopCapture() return end
		StartCapture(self)
	end)
	b.index = index

	b:SetScript("OnHide", function(self) if capturing == self then StopCapture() end end)

	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Stealth bar button " .. index, 1, 1, 1)
		GameTooltip:AddLine("Left-click, then press a key (modifiers allowed).", nil, nil, nil, true)
		GameTooltip:AddLine("Right-click to clear. Escape cancels.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)

	refreshers[#refreshers + 1] = function()
		if capturing == b then return end
		local key = ns.GetStealthKey(index)
		b:SetText(key and GetBindingText(key, true) or "|cff808080none|r")
	end
	return b
end

-- Window ------------------------------------------------------------------------------------
local function Build()
	frame = CreateFrame("Frame", "StealthOnlyBarOptions", UIParent, "BasicFrameTemplateWithInset")
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	tinsert(UISpecialFrames, frame:GetName()) -- Escape closes it (game's standard list)

	-- Direct Escape handling as well, in case the standard list doesn't reach us.
	-- Every other key is passed on to the game, so movement and spells keep working.
	frame:EnableKeyboard(true)
	frame:SetPropagateKeyboardInput(true)
	frame:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then
			-- Keyboard propagation can't be changed in combat; just close on Escape.
			if key == "ESCAPE" then self:Hide() end
			return
		end
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false) -- don't also open the game menu
			self:Hide()
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
	frame:HookScript("OnShow", function(self)
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
	end)

	local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not frame.TitleText then title:SetPoint("TOP", 0, -5) end
	title:SetText("StealthOnlyBar")

	local db = function() return ns.db end
	local y = -34

	-- Bar --------------------------------------------------
	Header(frame, "Bar", y); y = y - 28

	Check(frame, "Setup mode", "Keeps the bar visible so you can drag spells onto it and move it with the blue handle. Not available in combat.", y,
		function() return ns.IsConfigMode() end,
		function(v) ns.SetConfigMode(v); Refresh() end)
	y = y - 26
	Check(frame, "Show empty slots", "Show empty buttons while the bar is visible.", y,
		function() return db().showEmpty end,
		function(v) db().showEmpty = v; Changed() end)
	y = y - 38

	Slider(frame, "Action page", y, 1, 15, 1,
		function(v) return ("%d  (slots %d-%d)"):format(v, (v - 1) * 12 + 1, v * 12) end,
		function() return db().page end,
		function(v) db().page = v; Changed() end)
	y = y - 44
	Slider(frame, "Scale", y, 0.5, 2, 0.05,
		function(v) return ("%d%%"):format(v * 100 + 0.5) end,
		function() return db().scale end,
		function(v) db().scale = v; Changed() end)
	y = y - 44
	Slider(frame, "Number of rows", y, 1, 12, 1,
		function(v) return tostring(v) end,
		function() return db().rows end,
		function(v) db().rows = v; Changed() end)
	y = y - 44
	Slider(frame, "Spacing", y, 0, 20, 1,
		function(v) return tostring(v) end,
		function() return db().spacing end,
		function(v) db().spacing = v; Changed() end)
	y = y - 44

	local reset = PushButton(frame, "Reset position & layout", 180, function()
		local d, D = db(), ns.DEFAULTS
		d.point = CopyTable(D.point)
		d.scale, d.rows, d.spacing = D.scale, D.rows, D.spacing
		Changed()
	end)
	reset:SetPoint("TOPLEFT", 20, y)
	y = y - 36

	-- Keys -------------------------------------------------
	Header(frame, "Keys while stealthed", y); y = y - 28

	Check(frame, "Use these keys while stealthed", "While you're stealthed, these keys press the stealth bar instead of your normal buttons. Your main bar isn't changed, and the keys go back to normal when you leave stealth.", y,
		function() return db().takeover end,
		function(v) db().takeover = v; Changed() end)
	y = y - 34

	for i = 1, NUM_BUTTONS do
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local slot = KeySlot(frame, i)
		slot:SetPoint("TOPLEFT", 20 + col * 92, y - row * 38)
	end
	y = y - 3 * 38 - 2

	local copyLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	copyLabel:SetPoint("TOPLEFT", 20, y)
	copyLabel:SetText("Copy key bindings from:")
	y = y - 18

	local selected = BARS[1]
	local dropdown = Dropdown(frame, 230, AvailableBars, function(bar) selected = bar end)
	dropdown:SetPoint("TOPLEFT", 20, y)
	dropdown:SetSelection(selected)

	local copy = PushButton(frame, "Copy", 80, function() CopyFromBar(selected) end)
	copy:SetPoint("LEFT", dropdown, "RIGHT", 8, 0)
	y = y - 34

	-- Minimap ------------------------------------------------
	Check(frame, "Show minimap button", nil, y,
		function() return not db().minimap.hide end,
		function(v)
			db().minimap.hide = not v
			if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
		end)

	frame:HookScript("OnShow", Refresh)
	frame:SetScript("OnHide", function() if capturing then StopCapture() end end)
end

ns.ToggleOptions = function()
	if not ns.db then return end
	if not frame then Build() end
	frame:SetShown(not frame:IsShown())
end

-- Leave key-capture mode before combat lockdown starts (keyboard propagation is protected in combat).
local combatWatcher = CreateFrame("Frame")
combatWatcher:RegisterEvent("PLAYER_REGEN_DISABLED")
combatWatcher:SetScript("OnEvent", function()
	if capturing then StopCapture() end
end)
