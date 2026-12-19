-- WarRoom / Minimap.lua — the minimap button.
--
-- Left click opens the panel, right click opens the Auction tab. Dragging moves it
-- anywhere on screen (WarRoomDB.minimapFree, UIParent coordinates); until it is
-- dragged it sits on the ring at WarRoomDB.minimapAngle, outside the map border.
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

-- Ring radius follows the minimap's real size, so the button sits OUTSIDE the map
-- instead of on top of it. If the player dragged it somewhere, that wins.
local function RingRadius()
	local ok, width = pcall(function() return _G.Minimap:GetWidth() end)
	if ok and type(width) == "number" and width > 0 then
		return (width / 2) + 16
	end
	return RADIUS
end

local function Position()
	if not button then return end
	local db = WR:DB()
	local free = db.minimapFree
	local ok = pcall(function()
		button:ClearAllPoints()
		if type(free) == "table" and free.x and free.y then
			button:SetPoint("CENTER", _G.UIParent, "CENTER", free.x, free.y)
			return
		end
		local angle = math.rad(tonumber(db.minimapAngle) or 200)
		local radius = RingRadius()
		button:SetPoint("CENTER", _G.Minimap or _G.UIParent, "CENTER",
			math.cos(angle) * radius, math.sin(angle) * radius)
	end)
	return ok
end

-- Free drag: the button goes wherever the cursor is, anywhere on screen.
-- (Falls back to ring-angle maths if UIParent does not report a size.)
local function DragUpdate()
	local ok = pcall(function()
		local x, y = GetCursorPosition()
		if not x or not y then return end
		local ui = _G.UIParent
		local scale = 1
		if ui and ui.GetEffectiveScale then scale = ui:GetEffectiveScale() or 1 end
		local width, height = nil, nil
		if ui and ui.GetWidth then
			local okw, w = pcall(function() return ui:GetWidth() end)
			local okh, h = pcall(function() return ui:GetHeight() end)
			if okw then width = w end
			if okh then height = h end
		end
		x, y = x / scale, y / scale

		if width and height then
			WR:DB().minimapFree = { x = x - (width / 2), y = y - (height / 2) }
			Position()
			return
		end

		local minimap = _G.Minimap
		if minimap and minimap.GetCenter then
			local mx, my = minimap:GetCenter()
			if mx and my then
				WR:DB().minimapAngle = math.deg(atan2(y - my, x - mx))
				Position()
			end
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

		-- A drag must not also count as a click: releasing the button would open or
		-- close the panel right after the player placed it.
		local moved, suppressUntil = false, nil
		local function Now()
			if type(_G.GetTime) ~= "function" then return nil end
			local ok, value = pcall(_G.GetTime)
			if ok and type(value) == "number" then return value end
			return nil
		end
		button:SetScript("OnClick", function(_, mouseButton)
			local now = Now()
			if suppressUntil and (now == nil or now - suppressUntil < 0.3) then
				suppressUntil = nil
				return
			end
			if mouseButton == "RightButton" then
				WR:ShowTab("ah")
			else
				WR:Toggle()
			end
		end)
		button:SetScript("OnDragStart", function()
			moved = false
			button:SetScript("OnUpdate", function(self)
				moved = true
				DragUpdate(self)
			end)
		end)
		button:SetScript("OnDragStop", function()
			button:SetScript("OnUpdate", nil)
			if moved then suppressUntil = Now() end
			moved = false
		end)
		button:SetScript("OnEnter", function()
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(button, "ANCHOR_LEFT")
				GameTooltip:AddLine("Mavo Addondon", 1, 0.82, 0)
				GameTooltip:AddLine("Left click: open", 1, 1, 1)
				GameTooltip:AddLine("Right click: auction tab", 1, 1, 1)
				GameTooltip:AddLine("Drag: move it anywhere on screen", 0.6, 0.6, 0.6)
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
		self:Print("angle: " .. tostring(self:DB().minimapAngle) ..
			" · free position: " .. (self:DB().minimapFree and "yes" or "no"))
		return
	end
	self:DB().minimapFree = nil
	self:DB().minimapAngle = degrees
	Position()
	self:Print("minimap button placed at " .. degrees .. " degrees on the ring")
end

-- Drop the free position and go back to the ring.
function WR:MinimapReset()
	self:DB().minimapFree = nil
	self:DB().minimapAngle = 200
	Position()
	self:Print("minimap button back on the ring — drag it anywhere you like")
end
