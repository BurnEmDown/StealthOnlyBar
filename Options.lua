--[[
	StealthOnlyBar - settings window (/sob or the minimap button)

	"Shadow" theme: a dark violet window with three tabs (Bar, Keys, General). Everything is
	drawn from plain colour textures, so it doesn't depend on Blizzard's widget templates.
]]

local ADDON_NAME, ns = ...
local NUM_BUTTONS = 12
local WIDTH, HEIGHT = 400, 560
local HEADER_H, TABS_H, FOOTER_H = 48, 34, 52
local PAD = 16

-- Palette ---------------------------------------------------------------------------------
local C = {
	bg      = { 0.071, 0.055, 0.106, 0.97 }, -- window
	header  = { 0.102, 0.078, 0.149, 1 },    -- title bar, tabs, small buttons
	footer  = { 0.059, 0.043, 0.090, 1 },
	line    = { 0.173, 0.137, 0.251, 1 },    -- dividers, slider track
	border  = { 0.227, 0.188, 0.322, 1 },    -- control borders, switch off
	soft    = { 0.141, 0.110, 0.208, 1 },    -- inputs, pressed
	tile    = { 0.086, 0.059, 0.133, 1 },
	iconBg  = { 0.165, 0.129, 0.251, 1 },
	well    = { 0.043, 0.031, 0.071, 1 },    -- preview box
	text    = { 0.941, 0.918, 1.000, 1 },
	muted   = { 0.647, 0.612, 0.753, 1 },
	dim     = { 0.561, 0.525, 0.671, 1 },
	accent  = { 0.486, 0.361, 0.839, 1 },
	white   = { 1, 1, 1, 1 },
}

local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local BODY_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local TITLE_FONT = "Fonts\\MORPHEUS.ttf"
local ICON = "Interface\\AddOns\\StealthOnlyBar\\Media\\Icon"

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

-- Drawing helpers ---------------------------------------------------------------------------
local function Color(obj, c, method)
	obj[method or "SetColorTexture"](obj, c[1], c[2], c[3], c[4] or 1)
end

local function Paint(f, bg, edge)
	f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
	local e = edge or bg
	f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
end

local function Box(parent, bg, edge)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	Paint(f, bg, edge)
	return f
end

local function Text(parent, size, c, flags)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetFont(BODY_FONT, size, flags or "")
	fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
	fs:SetJustifyH("LEFT")
	return fs
end

local function Round(tex)
	if tex.SetMask then tex:SetMask(ROUND_MASK) end
	return tex
end

local function Circle(parent, size, c, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetSize(size, size)
	Color(t, c)
	return Round(t)
end

local function Tooltip(f, title, body)
	f:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		if body then GameTooltip:AddLine(body, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	f:HookScript("OnLeave", GameTooltip_Hide)
end

local function Divider(parent, y)
	local t = parent:CreateTexture(nil, "ARTWORK")
	Color(t, C.line)
	t:SetHeight(1)
	t:SetPoint("TOPLEFT", PAD, y)
	t:SetPoint("TOPRIGHT", -PAD, y)
	return t
end

-- A flat button: label, background and border colours, hover tint.
local function FlatButton(parent, label, w, h, style, onClick)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(w, h)
	local primary = style == "primary"
	Paint(b, primary and C.accent or (style == "soft" and C.soft or C.header), primary and C.accent or C.border)
	local fs = Text(b, 12, primary and C.white or C.text)
	fs:SetJustifyH("CENTER")
	fs:SetPoint("CENTER")
	fs:SetText(label)
	b.label = fs
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", 1, -1)
	hl:SetPoint("BOTTOMRIGHT", -1, 1)
	hl:SetColorTexture(1, 1, 1, 0.06)
	b:SetScript("OnClick", onClick)
	return b
end

-- Pill-shaped on/off switch.
local function Switch(parent, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(38, 22)
	local left = Circle(b, 22, C.border, "BACKGROUND")
	left:SetPoint("LEFT")
	local right = Circle(b, 22, C.border, "BACKGROUND")
	right:SetPoint("RIGHT")
	local mid = b:CreateTexture(nil, "BACKGROUND")
	mid:SetPoint("TOPLEFT", 11, 0)
	mid:SetPoint("BOTTOMRIGHT", -11, 0)
	local knob = Circle(b, 16, C.muted, "ARTWORK")

	local function Update()
		local on = get() and true or false
		local track = on and C.accent or C.border
		Color(left, track); Color(right, track); Color(mid, track)
		Color(knob, on and C.white or C.muted)
		knob:ClearAllPoints()
		if on then knob:SetPoint("RIGHT", -3, 0) else knob:SetPoint("LEFT", 3, 0) end
	end
	b:SetScript("OnClick", function()
		set(not get())
		Update()
	end)
	refreshers[#refreshers + 1] = Update
	return b
end

-- A setting row: title, one-line hint, and a switch on the right.
local function SwitchRow(parent, y, title, hint, tip, get, set)
	local t = Text(parent, 13, C.text)
	t:SetPoint("TOPLEFT", PAD, y)
	t:SetText(title)
	local h = Text(parent, 11, C.muted)
	h:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
	h:SetText(hint)
	local sw = Switch(parent, get, set)
	sw:SetPoint("TOPRIGHT", -PAD, y + 2)
	Tooltip(sw, title, tip)
	return sw
end

-- Slider with - and + buttons and the value on the right.
local function Stepper(parent, y, label, hint, min, max, step, format, get, set, tip)
	local t = Text(parent, 13, C.text)
	t:SetPoint("TOPLEFT", PAD, y)
	t:SetText(label)
	local h = Text(parent, 10, C.muted)
	h:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2)

	local value = Text(parent, 13, C.text)
	value:SetJustifyH("RIGHT")
	value:SetWidth(44)
	value:SetPoint("TOPRIGHT", -PAD, y - 4)

	local s = CreateFrame("Slider", nil, parent)
	local minus = FlatButton(parent, "-", 22, 22, nil, function() s:SetValue(s:GetValue() - step) end)
	local plus = FlatButton(parent, "+", 22, 22, nil, function() s:SetValue(s:GetValue() + step) end)
	minus:SetPoint("TOPLEFT", PAD + 112, y - 1)
	plus:SetPoint("TOPRIGHT", value, "TOPLEFT", -8, 3)

	s:SetOrientation("HORIZONTAL")
	s:SetHeight(18)
	s:SetPoint("LEFT", minus, "RIGHT", 10, 0)
	s:SetPoint("RIGHT", plus, "LEFT", -10, 0)
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s:EnableMouseWheel(true)

	local track = s:CreateTexture(nil, "BACKGROUND")
	Color(track, C.line)
	track:SetHeight(4)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	-- SetThumbTexture takes a texture asset (file), so set one and style the texture it makes.
	s:SetThumbTexture(WHITE8)
	local thumb = s:GetThumbTexture()
	thumb:SetSize(14, 14)
	thumb:SetDrawLayer("OVERLAY")
	thumb:SetVertexColor(1, 1, 1, 1)
	Round(thumb)
	local fill = s:CreateTexture(nil, "ARTWORK")
	Color(fill, C.accent)
	fill:SetHeight(4)
	fill:SetPoint("LEFT", track, "LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")

	local updating = false
	s:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v / step + 0.5) * step
		local text, sub = format(v)
		value:SetText(text)
		h:SetText(sub or hint)
		if not updating and v ~= get() then set(v) end
	end)
	s:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(self:GetValue() + delta * step)
	end)
	Tooltip(s, label, tip)

	refreshers[#refreshers + 1] = function()
		updating = true
		s:SetValue(get())
		local text, sub = format(get())
		value:SetText(text)
		h:SetText(sub or hint)
		updating = false
	end
	return s
end

-- Actions on the stealth bar's page ------------------------------------------------------------
local issecret = issecretvalue or function() return false end

local function SlotFor(i)
	return (ns.db.page - 1) * NUM_BUTTONS + i
end

local function ActionIcon(slot)
	if not HasAction(slot) then return nil end
	local tex = GetActionTexture(slot)
	if issecret(tex) then return nil end
	return tex
end

local function ActionName(slot)
	if not HasAction(slot) then return nil end
	local ok, name = pcall(function()
		local kind, id = GetActionInfo(slot)
		if kind == "spell" then
			if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
			return GetSpellInfo and (GetSpellInfo(id))
		elseif kind == "item" then
			if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(id) end
			return GetItemInfo and (GetItemInfo(id))
		end
		return GetActionText(slot)
	end)
	if not ok or not name or issecret(name) then return "Action" end
	return name
end

-- Rows used by the real bar: the top rows get the extra button when 12 doesn't divide evenly.
local function RowSizes(rows)
	rows = math.max(1, math.min(NUM_BUTTONS, rows))
	local base, extra = math.floor(NUM_BUTTONS / rows), NUM_BUTTONS % rows
	local sizes = {}
	for r = 1, rows do sizes[r] = base + (r <= extra and 1 or 0) end
	return sizes
end

-- Which spells the stealth bar shows: named by action bar, never by page number -------------------
-- Pages from Blizzard's MultiActionBars.lua: Action Bar 1 = page 1, bars 2-5 = pages 6, 5, 3, 4,
-- bars 6-8 = pages 13-15. Page 7 is bonus bar 1: the slots Action Bar 1 switches to in rogue
-- stealth and in Cat Form (confirmed in Forever: GetBonusBarIndexForSlot(73) == 7 while stealthed).
local FIRST_CHOICE = {
	ROGUE = { label = "Action Bar 1 - stealth page", hint = "Switches in when you stealth",
		tip = "The slots Action Bar 1 switches to while you're stealthed. The buttons you set up there for stealth show here." },
	DRUID = { label = "Action Bar 1 - Cat Form page", hint = "Switches in for Cat Form",
		tip = "The slots Action Bar 1 switches to in Cat Form, where Prowl abilities live." },
}
local OTHER_FIRST = { label = "Action Bar 1 - extra page", hint = "Unused by most classes",
	tip = "A page of slots that Action Bar 1 only shows for some classes' stances and forms." }

local BAR_PAGES = {
	{ page = 1, label = "Action Bar 1" },
	{ page = 6, label = "Action Bar 2", prefix = "MULTIACTIONBAR1BUTTON" },
	{ page = 5, label = "Action Bar 3", prefix = "MULTIACTIONBAR2BUTTON" },
	{ page = 3, label = "Action Bar 4", prefix = "MULTIACTIONBAR3BUTTON" },
	{ page = 4, label = "Action Bar 5", prefix = "MULTIACTIONBAR4BUTTON" },
	{ page = 13, label = "Action Bar 6", prefix = "MULTIACTIONBAR5BUTTON" },
	{ page = 14, label = "Action Bar 7", prefix = "MULTIACTIONBAR6BUTTON" },
	{ page = 15, label = "Action Bar 8", prefix = "MULTIACTIONBAR7BUTTON" },
}
local MIRROR_TIP = "The same buttons as %s: changing one changes both. Tip: hide %s in Edit Mode to keep its slots just for stealth."

local function PageChoices()
	local _, class = UnitClass("player")
	local first = FIRST_CHOICE[class] or OTHER_FIRST
	local list = { { page = 7, label = first.label, text = first.label, hint = first.hint, tip = first.tip } }
	for _, b in ipairs(BAR_PAGES) do
		-- Bars 2-8 only if this client has them (the Key Bindings screen names them).
		if not b.prefix or _G["BINDING_NAME_" .. b.prefix .. "1"] then
			list[#list + 1] = { page = b.page, label = b.label, text = b.label, hint = "Same buttons as that bar",
				tip = MIRROR_TIP:format(b.label, b.label) }
		end
	end
	return list
end

-- The choice for a saved page; pages not in the list (set by /sob page or older versions) still work.
local function PageChoice(page)
	for _, c in ipairs(PageChoices()) do
		if c.page == page then return c end
	end
	return { page = page, label = ("Page %d (custom)"):format(page), hint = ("slots %d-%d"):format((page - 1) * 12 + 1, page * 12),
		tip = "A page chosen with /sob page. Pick an entry from the list to switch to a named bar." }
end
ns.PageChoice = PageChoice

-- Bars whose key bindings can be copied ---------------------------------------------------------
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
			list[#list + 1] = { bar = bar, label = bar.label, text = ("%s  |cffa59cc0%d key%s|r"):format(bar.label, n, n == 1 and "" or "s") }
		end
	end
	return list
end

-- Themed dropdown that doesn't depend on Blizzard's menu templates.
local function Dropdown(parent, width, getItems, onSelect)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(width, 30)
	Paint(b, C.header, C.border)
	local label = Text(b, 12, C.text)
	label:SetPoint("LEFT", 10, 0)
	label:SetPoint("RIGHT", -26, 0)
	label:SetWordWrap(false)
	local arrow = b:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	arrow:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -9, -3)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", 1, -1)
	hl:SetPoint("BOTTOMRIGHT", -1, 1)
	hl:SetColorTexture(1, 1, 1, 0.05)

	local list = Box(b, C.bg, C.border)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
	list:SetWidth(width)
	list:Hide()
	list.rows = {}

	-- item: { label = text shown on the button, text = text shown in the list, ... }
	function b:SetSelection(item)
		label:SetText(item.label)
	end

	b:SetScript("OnClick", function()
		if list:IsShown() then list:Hide() return end
		local items = getItems()
		for i, item in ipairs(items) do
			local row = list.rows[i]
			if not row then
				row = CreateFrame("Button", nil, list)
				row:SetHeight(22)
				row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
				row:SetPoint("RIGHT", list, "RIGHT", -4, 0)
				local rhl = row:CreateTexture(nil, "HIGHLIGHT")
				rhl:SetAllPoints()
				rhl:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.35)
				row.text = Text(row, 12, C.text)
				row.text:SetPoint("LEFT", 8, 0)
				list.rows[i] = row
			end
			row.text:SetText(item.text)
			row:SetScript("OnClick", function()
				b:SetSelection(item)
				onSelect(item)
				list:Hide()
			end)
			row:Show()
		end
		for i = #items + 1, #list.rows do list.rows[i]:Hide() end
		list:SetHeight(#items * 22 + 8)
		list:Show()
	end)
	b:SetScript("OnHide", function() list:Hide() end)
	return b
end

-- Key capture ----------------------------------------------------------------------------------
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

local capturing -- the key tile waiting for a key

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
	capturing = nil
	catcher:Hide()
	Refresh()
end

local function StartCapture(tile)
	capturing = tile
	Refresh() -- redraws the previous tile and draws this one in its "press a key" state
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

-- A key tile: the action's icon, its key in a badge, and its name.
local TILE_W, TILE_H, TILE_GAP = 86, 78, 8

local function KeyTile(parent, index)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(TILE_W, TILE_H)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.index = index
	b.isKeyTile = true
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", 1, -1)
	hl:SetPoint("BOTTOMRIGHT", -1, 1)
	hl:SetColorTexture(1, 1, 1, 0.05)

	local well = Box(b, C.iconBg, C.border)
	well:SetSize(40, 40)
	well:SetPoint("TOP", 0, -10)
	local icon = well:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 1, -1)
	icon:SetPoint("BOTTOMRIGHT", -1, 1)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local plus = Text(well, 18, C.dim)
	plus:SetPoint("CENTER", 0, 1)
	plus:SetText("+")

	-- Key badge: a pill at the icon's top-right corner.
	local badge = CreateFrame("Frame", nil, well)
	badge:SetHeight(18)
	badge:SetFrameLevel(well:GetFrameLevel() + 2)
	badge:SetPoint("CENTER", well, "TOPRIGHT", -2, -1)
	local bl = Circle(badge, 18, C.accent, "BACKGROUND"); bl:SetPoint("LEFT")
	local br = Circle(badge, 18, C.accent, "BACKGROUND"); br:SetPoint("RIGHT")
	local bm = badge:CreateTexture(nil, "BACKGROUND"); bm:SetPoint("TOPLEFT", 9, 0); bm:SetPoint("BOTTOMRIGHT", -9, 0)
	local keyText = Text(badge, 10, C.white, "")
	keyText:SetFont(BODY_FONT, 10, "")
	keyText:SetJustifyH("CENTER")
	keyText:SetPoint("CENTER", 0, 0)

	local name = Text(b, 10, C.muted)
	name:SetJustifyH("CENTER")
	name:SetWidth(TILE_W - 6)
	name:SetWordWrap(false)
	name:SetPoint("BOTTOM", 0, 9)

	b:SetScript("OnClick", function(self, mouse)
		if InCombatLockdown() then
			ns.Print("keys can't be changed in combat.")
			return
		end
		if mouse == "RightButton" then
			if capturing then StopCapture() end
			SetSlotKey(index, nil)
			return
		end
		if capturing == self then StopCapture() return end
		StartCapture(self)
	end)
	b:SetScript("OnHide", function(self) if capturing == self then StopCapture() end end)
	b:SetScript("OnEnter", function(self)
		local slot = SlotFor(index)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(("Stealth button %d"):format(index), 1, 1, 1)
		local spell = ActionName(slot)
		if spell then GameTooltip:AddLine(spell, C.text[1], C.text[2], C.text[3]) end
		GameTooltip:AddLine("Left-click, then press a key (modifiers allowed).", nil, nil, nil, true)
		GameTooltip:AddLine("Right-click to clear. Escape cancels.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)

	local function SetBadge(text, bg, fg)
		keyText:SetText(text)
		keyText:SetTextColor(fg[1], fg[2], fg[3])
		Color(bl, bg); Color(br, bg); Color(bm, bg)
		badge:SetWidth(math.max(18, math.ceil(keyText:GetStringWidth()) + 10))
		badge:Show()
	end

	refreshers[#refreshers + 1] = function()
		local slot = SlotFor(index)
		local tex = ActionIcon(slot)
		icon:SetTexture(tex)
		icon:SetShown(tex ~= nil)
		plus:SetShown(tex == nil)
		Paint(well, tex and C.iconBg or C.tile, C.border)

		if capturing == b then
			Paint(b, C.soft, C.accent)
			SetBadge("...", C.white, C.bg)
			name:SetText("Press a key")
			name:SetTextColor(C.text[1], C.text[2], C.text[3])
			return
		end
		Paint(b, C.tile, C.line)
		local key = ns.GetStealthKey(index)
		if key then
			SetBadge(GetBindingText(key, true), C.accent, C.white)
		else
			badge:Hide()
		end
		local spell = ActionName(slot)
		name:SetText(spell or "Empty")
		local c = spell and C.muted or C.dim
		name:SetTextColor(c[1], c[2], c[3])
	end
	return b
end

-- Bar preview: the real layout (rows) with the real icons, scaled to fit the box.
local PREVIEW_H = 96

local function Preview(parent, y)
	local box = Box(parent, C.well, C.border)
	box:SetPoint("TOPLEFT", PAD, y)
	box:SetPoint("TOPRIGHT", -PAD, y)
	box:SetHeight(PREVIEW_H)
	local cells = {}
	for i = 1, NUM_BUTTONS do
		local cell = Box(box, C.iconBg, C.accent)
		local tex = cell:CreateTexture(nil, "ARTWORK")
		tex:SetPoint("TOPLEFT", 1, -1)
		tex:SetPoint("BOTTOMRIGHT", -1, 1)
		tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		cell.tex = tex
		cells[i] = cell
	end
	refreshers[#refreshers + 1] = function()
		local sizes = RowSizes(ns.db.rows)
		local rows, cols = #sizes, sizes[1]
		local gap = 3
		local size = math.floor(math.min(26,
			(PREVIEW_H - 20 - (rows - 1) * gap) / rows,
			(WIDTH - 2 * PAD - 24 - (cols - 1) * gap) / cols))
		local totalW = cols * size + (cols - 1) * gap
		local totalH = rows * size + (rows - 1) * gap
		local x0 = math.floor(((WIDTH - 2 * PAD) - totalW) / 2)
		local y0 = -math.floor((PREVIEW_H - totalH) / 2)
		local i = 1
		for r, count in ipairs(sizes) do
			for c = 1, count do
				local cell = cells[i]
				cell:SetSize(size, size)
				cell:ClearAllPoints()
				cell:SetPoint("TOPLEFT", x0 + (c - 1) * (size + gap), y0 - (r - 1) * (size + gap))
				local t = ActionIcon(SlotFor(i))
				cell.tex:SetTexture(t)
				cell.tex:SetShown(t ~= nil)
				Paint(cell, t and C.iconBg or C.well, t and C.accent or C.border)
				i = i + 1
			end
		end
	end
	return box
end

-- Window ------------------------------------------------------------------------------------------
local function SavePosition()
	local point, _, relPoint, x, y = frame:GetPoint(1)
	ns.db.optionsPoint = { point, relPoint, x, y }
end

local function RestorePosition()
	frame:ClearAllPoints()
	local p = ns.db.optionsPoint
	if p then
		frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		frame:SetPoint("CENTER")
	end
end

local function Build()
	frame = CreateFrame("Frame", "StealthOnlyBarOptions", UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, HEIGHT)
	Paint(frame, C.bg, { C.accent[1], C.accent[2], C.accent[3], 0.6 })
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:Hide()
	RestorePosition()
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

	-- Title bar (drag to move) -------------------------------------------------------------------
	local titleBar = Box(frame, C.header, C.line)
	titleBar:SetPoint("TOPLEFT", 1, -1)
	titleBar:SetPoint("TOPRIGHT", -1, -1)
	titleBar:SetHeight(HEADER_H)
	titleBar:EnableMouse(true)
	titleBar:RegisterForDrag("LeftButton")
	titleBar:SetScript("OnDragStart", function() frame:StartMoving() end)
	titleBar:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); SavePosition() end)

	local iconRing = Circle(titleBar, 30, C.accent, "ARTWORK")
	iconRing:SetPoint("LEFT", 12, 0)
	local icon = titleBar:CreateTexture(nil, "OVERLAY")
	icon:SetTexture(ICON)
	icon:SetSize(28, 28)
	icon:SetPoint("CENTER", iconRing, "CENTER")
	Round(icon)

	local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	if not title:SetFont(TITLE_FONT, 18, "") then title:SetFontObject("GameFontHighlightLarge") end
	title:SetTextColor(C.text[1], C.text[2], C.text[3])
	title:SetPoint("LEFT", iconRing, "RIGHT", 10, 0)
	title:SetText("StealthOnlyBar")

	local close = CreateFrame("Button", nil, titleBar, "BackdropTemplate")
	close:SetSize(26, 26)
	close:SetPoint("RIGHT", -12, 0)
	Paint(close, C.header, C.border)
	for _, angle in ipairs({ 45, -45 }) do
		local line = close:CreateTexture(nil, "ARTWORK")
		line:SetSize(12, 2)
		line:SetPoint("CENTER")
		Color(line, C.muted)
		line:SetRotation(math.rad(angle))
	end
	local closeHl = close:CreateTexture(nil, "HIGHLIGHT")
	closeHl:SetPoint("TOPLEFT", 1, -1)
	closeHl:SetPoint("BOTTOMRIGHT", -1, 1)
	closeHl:SetColorTexture(1, 1, 1, 0.08)
	close:SetScript("OnClick", function() frame:Hide() end)
	Tooltip(close, "Close", "Escape also closes this window.")

	-- Tabs ------------------------------------------------------------------------------------------
	local tabBar = Box(frame, C.header, C.line)
	tabBar:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 1)
	tabBar:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 0, 1)
	tabBar:SetHeight(TABS_H)

	local pages, tabs = {}, {}
	local footerReset -- shown on the Bar tab only

	local function SelectTab(n)
		if capturing then StopCapture() end
		for i, tab in ipairs(tabs) do
			local on = i == n
			pages[i]:SetShown(on)
			tab.underline:SetShown(on)
			local c = on and C.text or C.muted
			tab.label:SetTextColor(c[1], c[2], c[3])
		end
		footerReset:SetShown(n == 1)
		ns.db.optionsTab = n
	end

	local x = 12
	for i, name in ipairs({ "Bar", "Keys", "General" }) do
		local tab = CreateFrame("Button", nil, tabBar)
		local label = Text(tab, 12, C.muted)
		label:SetPoint("CENTER", 0, 1)
		label:SetText(name)
		local w = math.ceil(label:GetStringWidth()) + 24
		tab:SetSize(w, TABS_H)
		tab:SetPoint("BOTTOMLEFT", x, 0)
		x = x + w + 4
		local underline = tab:CreateTexture(nil, "ARTWORK")
		Color(underline, C.accent)
		underline:SetHeight(2)
		underline:SetPoint("BOTTOMLEFT", 0, 1)
		underline:SetPoint("BOTTOMRIGHT", 0, 1)
		tab.label, tab.underline = label, underline
		tab:SetScript("OnClick", function() SelectTab(i) end)
		tabs[i] = tab

		local page = CreateFrame("Frame", nil, frame)
		page:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, 0)
		page:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, FOOTER_H)
		page:Hide()
		pages[i] = page
	end

	-- Footer --------------------------------------------------------------------------------------
	local footer = Box(frame, C.footer, C.line)
	footer:SetPoint("BOTTOMLEFT", 1, 1)
	footer:SetPoint("BOTTOMRIGHT", -1, 1)
	footer:SetHeight(FOOTER_H)
	local version = Text(footer, 11, C.dim)
	version:SetPoint("LEFT", PAD, 0)
	local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	version:SetText("v" .. (getMeta and getMeta(ADDON_NAME, "Version") or "?"))
	local done = FlatButton(footer, "Done", 64, 28, "primary", function() frame:Hide() end)
	done:SetPoint("RIGHT", -PAD, 0)
	footerReset = FlatButton(footer, "Reset layout", 104, 28, nil, function()
		local d, D = ns.db, ns.DEFAULTS
		d.point = CopyTable(D.point)
		d.scale, d.rows, d.spacing = D.scale, D.rows, D.spacing
		Changed()
	end)
	footerReset:SetPoint("RIGHT", done, "LEFT", -8, 0)
	Tooltip(footerReset, "Reset layout", "Puts the bar back in its default position, scale, rows and spacing. Your spells and keys stay.")

	local db = function() return ns.db end

	-- Bar tab -------------------------------------------------------------------------------------
	local bar = pages[1]
	local previewLabel = Text(bar, 11, C.muted)
	previewLabel:SetPoint("TOPLEFT", PAD, -14)
	previewLabel:SetText("PREVIEW")
	local previewHint = Text(bar, 11, C.muted)
	previewHint:SetPoint("TOPRIGHT", -PAD, -14)
	previewHint:SetJustifyH("RIGHT")
	previewHint:SetText("Shows while stealthed")
	Preview(bar, -32)

	SwitchRow(bar, -142, "Setup mode", "Keep the bar visible to place spells and move it",
		"Keeps the bar visible so you can drag spells onto it, and move it with the blue handle. Not available in combat.",
		function() return ns.IsConfigMode() end,
		function(v) ns.SetConfigMode(v); Refresh() end)
	SwitchRow(bar, -182, "Show empty slots", "Empty buttons stay visible on the bar",
		"Show empty buttons while the bar is visible. Off: only buttons with a spell show.",
		function() return db().showEmpty end,
		function(v) db().showEmpty = v; Changed() end)
	Divider(bar, -224)

	-- "Buttons from": which action bar's slots the stealth bar shows.
	local fromLabel = Text(bar, 13, C.text)
	fromLabel:SetPoint("TOPLEFT", PAD, -240)
	fromLabel:SetText("Buttons from")
	local fromHint = Text(bar, 10, C.muted)
	fromHint:SetPoint("TOPLEFT", fromLabel, "BOTTOMLEFT", 0, -2)
	fromHint:SetWidth(140)
	local pageDropdown = Dropdown(bar, 206, PageChoices, function(item)
		db().page = item.page
		Changed()
	end)
	pageDropdown:SetPoint("TOPRIGHT", -PAD, -236)
	pageDropdown:HookScript("OnEnter", function(self)
		local choice = PageChoice(db().page)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Buttons from: " .. choice.label, 1, 1, 1)
		GameTooltip:AddLine(choice.tip, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	pageDropdown:HookScript("OnLeave", GameTooltip_Hide)
	refreshers[#refreshers + 1] = function()
		local choice = PageChoice(db().page)
		pageDropdown:SetSelection(choice)
		fromHint:SetText(choice.hint)
	end
	Stepper(bar, -280, "Scale", "bar size", 0.5, 2, 0.05,
		function(v) return ("%d%%"):format(v * 100 + 0.5) end,
		function() return db().scale end,
		function(v) db().scale = v; Changed() end,
		"Size of the stealth bar, from 50% to 200%.")
	Stepper(bar, -320, "Rows", "1 to 12", 1, 12, 1,
		function(v) return tostring(v) end,
		function() return db().rows end,
		function(v) db().rows = v; Changed() end,
		"How many rows the 12 buttons are spread over. Uneven counts put the extra buttons in the top rows.")
	Stepper(bar, -360, "Spacing", "between buttons", 0, 20, 1,
		function(v) return tostring(v) end,
		function() return db().spacing end,
		function(v) db().spacing = v; Changed() end,
		"Space between the buttons, in pixels.")

	-- Keys tab ------------------------------------------------------------------------------------
	local keys = pages[2]
	SwitchRow(keys, -14, "Use these keys while stealthed", "Your main bar is never changed",
		"While you're stealthed, these keys press the stealth bar instead of your normal buttons. They go back to normal when you leave stealth.",
		function() return db().takeover end,
		function(v) db().takeover = v; Changed() end)

	for i = 1, NUM_BUTTONS do
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local tile = KeyTile(keys, i)
		tile:SetPoint("TOPLEFT", PAD + col * (TILE_W + TILE_GAP), -60 - row * (TILE_H + TILE_GAP))
	end

	local keyHint = Text(keys, 11, C.muted)
	keyHint:SetPoint("TOPLEFT", PAD, -60 - 3 * (TILE_H + TILE_GAP) + 2)
	keyHint:SetText("Click a slot, then press a key. Right-click to clear.")
	Divider(keys, -336)

	local copyLabel = Text(keys, 13, C.text)
	copyLabel:SetPoint("TOPLEFT", PAD, -350)
	copyLabel:SetText("Copy key bindings from")

	local selected = BARS[1]
	local copy -- defined below; the dropdown sits to its left
	local dropdown = Dropdown(keys, WIDTH - 2 * PAD - 78, AvailableBars, function(item) selected = item.bar end)
	dropdown:SetPoint("TOPLEFT", PAD, -370)
	dropdown:SetSelection({ label = selected.label })
	copy = FlatButton(keys, "Copy", 70, 30, "soft", function() CopyFromBar(selected) end)
	copy:SetPoint("LEFT", dropdown, "RIGHT", 8, 0)
	Tooltip(copy, "Copy key bindings", "Copies that bar's 12 keys into the slots above, by position. Not while stealthed or in combat.")

	-- General tab ---------------------------------------------------------------------------------
	local general = pages[3]
	SwitchRow(general, -14, "Show minimap button", "Left-click: settings. Right-click: setup mode",
		"The violet button on the minimap edge. Drag it to move it. You can always open this window with /sob.",
		function() return not db().minimap.hide end,
		function(v)
			db().minimap.hide = not v
			if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
		end)
	Divider(general, -58)

	local cmdTitle = Text(general, 11, C.muted)
	cmdTitle:SetPoint("TOPLEFT", PAD, -72)
	cmdTitle:SetText("CHAT COMMANDS")
	local cmdY = -92
	for _, line in ipairs({
		{ "/sob", "open or close this window" },
		{ "/sob config", "setup mode on   (/sob lock: off)" },
		{ "/sob keys 1 2 3 ...", "set stealth keys from chat" },
		{ "/sob debug", "bar state and keys, for bug reports" },
		{ "/sob help", "every command" },
	}) do
		local cmd = Text(general, 12, C.text)
		cmd:SetPoint("TOPLEFT", PAD, cmdY)
		cmd:SetText(line[1])
		local what = Text(general, 12, C.muted)
		what:SetPoint("TOPLEFT", PAD + 140, cmdY)
		what:SetText(line[2])
		cmdY = cmdY - 22
	end

	frame:HookScript("OnShow", Refresh)
	frame:SetScript("OnHide", function() if capturing then StopCapture() end end)
	SelectTab(ns.db.optionsTab or 1)
end

ns.ToggleOptions = function()
	if not ns.db then return end
	if not frame then Build() end
	frame:SetShown(not frame:IsShown())
end

-- Keep the window current: leave key capture before combat (keyboard propagation is protected
-- in combat), and redraw icons when spells are placed on or removed from the stealth page.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
watcher:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		if capturing then StopCapture() end
	else
		ns.RefreshOptions()
	end
end)
