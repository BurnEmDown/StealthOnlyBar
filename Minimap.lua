--[[
	StealthOnlyBar - minimap button (no library needed)
	Left-click: settings window. Right-click: toggle setup mode. Drag: move around the minimap.
]]

local ADDON_NAME, ns = ...
local ICON = "Interface\\AddOns\\StealthOnlyBar\\Media\\Icon" -- original art, Media/Icon.tga

local button

local function Radius()
	return (Minimap:GetWidth() / 2) + 5
end

local function Place()
	local angle = math.rad(ns.db.minimap.angle or 200)
	local r = Radius()
	local x, y = math.cos(angle) * r, math.sin(angle) * r
	-- Square minimaps (some UI addons): push the button out to the corners.
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		local diag = math.sqrt(2) * r
		x = math.max(-r, math.min(r, math.cos(angle) * diag))
		y = math.max(-r, math.min(r, math.sin(angle) * diag))
	end
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function OnDragUpdate()
	local mx, my = Minimap:GetCenter()
	local cx, cy = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	cx, cy = cx / scale, cy / scale
	ns.db.minimap.angle = math.deg(math.atan2(cy - my, cx - mx)) % 360
	Place()
end

local function Create()
	button = CreateFrame("Button", "StealthOnlyBarMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER", 0, 1)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ICON)
	-- 22 px (larger than the usual 17) so the slot mark stays readable, with a round
	-- mask so the square corners stay inside the gold ring.
	icon:SetSize(22, 22)
	icon:SetPoint("CENTER", 0, 1)
	icon:SetTexCoord(0, 1, 0, 1)
	if icon.SetMask then
		icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
	end

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			ns.SetConfigMode(not ns.IsConfigMode())
			if ns.RefreshOptions then ns.RefreshOptions() end
		else
			ns.ToggleOptions()
		end
	end)

	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", OnDragUpdate)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)

	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("StealthOnlyBar", 1, 1, 1)
		GameTooltip:AddLine("Left-click: settings", nil, nil, nil)
		GameTooltip:AddLine("Right-click: toggle setup mode", nil, nil, nil)
		GameTooltip:AddLine("Drag: move this button", nil, nil, nil)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
end

ns.UpdateMinimapButton = function()
	if not button then return end
	if ns.db.minimap.hide then
		button:Hide()
	else
		Place()
		button:Show()
	end
end

table.insert(ns.onLoad, function()
	Create()
	ns.UpdateMinimapButton()
end)

-- Addon compartment (the addons drop-down by the minimap), if this client has it.
-- Referenced from the TOC's AddonCompartmentFunc line.
function StealthOnlyBar_OnAddonCompartmentClick()
	ns.ToggleOptions()
end
