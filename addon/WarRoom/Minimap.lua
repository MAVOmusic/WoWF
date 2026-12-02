-- WarRoom / Minimap.lua — the minimap button.
--
-- Left click opens the panel, right click opens the Auction tab, drag moves it
-- around the minimap ring (angle saved in WarRoomDB.minimapAngle).
-- Every client call is guarded: the button is a convenience, never a crash source.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local RADIUS = 80
local ICON = "Interface\\Icons\\INV_Shield_06"

local button

-- math.atan2 exists in the game's Lua 5.1; newer runtimes only have math.atan(y, x).
local function atan2(y, x)
	if math.atan2 then
		return math.atan2(y, x)
	end
	return math.atan(y, x)
end

local function Position()
	if not button then return end
	local ok = pcall(function()
		local parent = _G.Minimap or _G.UIParent
		local angle = math.rad(tonumber(WR:DB().minimapAngle) or 200)
		local x = math.cos(angle) * RADIUS
		local y = math.sin(angle) * RADIUS
		button:ClearAllPoints()
		button:SetPoint("CENTER", parent, "CENTER", x, y)
	end)
	return ok
end

-- Drag around the ring: angle from the cursor to the minimap centre.
local function DragUpdate()
	local ok = pcall(function()
		local minimap = _G.Minimap
		if not minimap then return end
		local mx, my = minimap:GetCenter()
		local scale = 1
		if minimap.GetEffectiveScale then
			scale = minimap:GetEffectiveScale() or 1
		end
		if not mx or not my then return end
		local x, y = GetCursorPosition()
		if not x or not y then return end
		x, y = x / scale, y / scale
		local angle = math.deg(atan2(y - my, x - mx))
		if angle then
			WR:DB().minimapAngle = angle
			Position()
		end
	end)
	return ok
end

function WR:CreateMinimapButton()
	if button then return button end
	local parent = _G.Minimap or _G.UIParent
	if not parent then return nil end

	local created = pcall(function()
		button = CreateFrame("Button", "WarRoomMinimapButton", parent)
		button:SetSize(26, 26)
		button:SetFrameStrata("MEDIUM")
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:RegisterForDrag("LeftButton")

		local icon = button:CreateTexture("WarRoomMinimapButtonIcon", "BACKGROUND")
		icon:SetTexture(ICON)
		icon:SetAllPoints(button)
		if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		button.icon = icon

		local border = button:CreateTexture("WarRoomMinimapButtonBorder", "OVERLAY")
		border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
		border:SetAllPoints(button)
		button.border = border

		button:SetScript("OnClick", function(_, mouseButton)
			if mouseButton == "RightButton" then
				WR:ShowTab("ah")
			else
				WR:Toggle()
			end
		end)
		button:SetScript("OnDragStart", function()
			button:SetScript("OnUpdate", DragUpdate)
		end)
		button:SetScript("OnDragStop", function()
			button:SetScript("OnUpdate", nil)
		end)
		button:SetScript("OnEnter", function()
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(button, "ANCHOR_LEFT")
				GameTooltip:AddLine("War Room", 1, 0.82, 0)
				GameTooltip:AddLine("Left click: open", 1, 1, 1)
				GameTooltip:AddLine("Right click: auction tab", 1, 1, 1)
				GameTooltip:AddLine("Drag: move around the minimap", 0.6, 0.6, 0.6)
				GameTooltip:Show()
			end
		end)
		button:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
	end)

	if not created then
		button = nil
		return nil
	end
	Position()
	return button
end

function WR:MinimapButton(show)
	local db = self:DB()
	if show == nil then
		-- toggle: currently shown (default true) -> hide
		show = (db.minimap == false)
		db.minimap = show
	else
		db.minimap = show and true or false
	end
	if show then
		local created = self:CreateMinimapButton()
		if button then button:Show() end
		if not created then
			self:Print("the minimap button could not be created on this client")
		end
	elseif button then
		button:Hide()
	end
	return show
end

function WR:MinimapAngle(degrees)
	degrees = tonumber(degrees)
	if not degrees then
		self:Print("angle: " .. tostring(self:DB().minimapAngle))
		return
	end
	self:DB().minimapAngle = degrees
	Position()
	self:Print("minimap button moved to " .. degrees .. " degrees")
end
