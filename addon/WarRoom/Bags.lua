-- WarRoom / Bags.lua — one window for every bag, the way Bagnon does it.
--
-- Bagnon is All Rights Reserved (`## X-License: All Rights Reserved` in its .toc), so none of
-- its code or art is used here: this is the same *behaviour* written from scratch against the
-- vanilla container API.
--
--   * one frame holding the backpack and all four bags as a single 12-column grid
--   * the bank, its seven slots and the bank bags appear underneath while it is open
--   * stack counts, quality-coloured borders, junk greyed out
--   * a search box that dims everything that does not match
--   * money and free-slot count on the frame
--   * B opens/closes it (the Blizzard container frames are never shown), Escape closes it
--
-- Nothing here is required by the rest of WarRoom: if this file fails to load, the panel still
-- works.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local GOLD = "|cffffd200"
local GREY = "|cffb8b8b8"
local WHITE = "|cffffffff"
local GREEN = "|cff20ff20"
local RED = "|cffff4040"

local COLUMNS = 12
local SLOT_SIZE = 36
local SLOT_GAP = 2
local HEADER = 34
local FOOTER = 52
-- backpack + 4 bags + bank (24) + 6 bank bags of 18 = 212 on a full vanilla character
local MAX_SLOT_BUTTONS = 260

local QUALITY = {
	[0] = { 0.62, 0.62, 0.62 },
	[1] = { 1, 1, 1 },
	[2] = { 0.12, 1, 0.12 },
	[3] = { 0.0, 0.44, 0.87 },
	[4] = { 0.64, 0.21, 0.93 },
	[5] = { 1, 0.5, 0 },
	[6] = { 0.9, 0.8, 0.5 },
}

local frame, searchBox, moneyText, freeText, bagBar
local slotButtons = {}
local bankOpen = false
local bankHeader = nil
local lastState = nil

local function Num(value)
	if type(value) ~= "number" then return nil end
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function BagSlots(bag)
	if WR.ContainerSlots then return WR.ContainerSlots(bag) end
	local ok, value = pcall(function() return _G.GetContainerNumSlots(bag) end)
	return ok and (Num(value) or 0) or 0
end

local function BagItem(bag, slot)
	if WR.ContainerItem then return WR.ContainerItem(bag, slot) end
	return nil
end

function WR:BagSlots(bag)
	return BagSlots(bag)
end

local function MoneyText(copper)
	copper = Num(copper) or 0
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local rest = copper % 100
	local parts = {}
	if gold > 0 then parts[#parts + 1] = GOLD .. gold .. "g|r" end
	if silver > 0 or gold > 0 then parts[#parts + 1] = GREY .. silver .. "s|r" end
	parts[#parts + 1] = (gold == 0 and silver == 0) and GREY or WHITE
	parts[#parts] = parts[#parts] .. rest .. "c|r"
	return table.concat(parts, " ")
end

-- Classic clients hand the slot an icon path, retail a texture fileID, and a link-only
-- client nothing at all: fall back to the item cache before giving up on the slot.
local function IconFor(item)
	if type(item) ~= "table" then return nil end
	if item.iconTexture then return item.iconTexture end
	if item.itemID and WR.ItemInfo then
		local ok, meta = pcall(function() return WR:ItemInfo(item.itemID) end)
		if ok and type(meta) == "table" then return meta.texture end
	end
	return nil
end

local function NameOf(link)
	if type(link) ~= "string" then return nil end
	return string.match(link, "%[(.-)%]")
end

-- Every bag the player is carrying, in bag order: the backpack first, then the four bags.
function WR:BagGroups()
	local groups = {}
	local personal = {}
	local maxBag = Num(_G.NUM_BAG_SLOTS) or 4
	for bag = 0, maxBag do
		local slots = BagSlots(bag)
		if slots > 0 then
			personal[#personal + 1] = { bag = bag, slots = slots }
		end
	end
	groups[#groups + 1] = { key = "bags", label = "Bags", bags = personal }

	if bankOpen then
		local bank = {}
		local bankSlots = BagSlots(-1)
		if bankSlots > 0 then bank[#bank + 1] = { bag = -1, slots = bankSlots } end
		for bag = maxBag + 1, maxBag + 7 do
			local slots = BagSlots(bag)
			if slots > 0 then bank[#bank + 1] = { bag = bag, slots = slots } end
		end
		groups[#groups + 1] = { key = "bank", label = "Bank", bags = bank }
	end
	return groups
end

-- What the grid currently holds: one entry per slot, in reading order.
function WR:BagLayout()
	local layout = {}
	for _, group in ipairs(self:BagGroups()) do
		local entries = {}
		for _, holder in ipairs(group.bags) do
			for slot = 1, holder.slots do
				entries[#entries + 1] = { bag = holder.bag, slot = slot, item = BagItem(holder.bag, slot) }
			end
		end
		layout[#layout + 1] = { key = group.key, label = group.label, entries = entries }
	end
	return layout
end

local function RowsFor(count)
	if count <= 0 then return 1 end
	return math.ceil(count / COLUMNS)
end

local function BagsHeight()
	local rows = 0
	for _, group in ipairs(WR:BagLayout()) do
		rows = rows + RowsFor(#group.entries)
		if group.key == "bank" then rows = rows + 1 end -- its own caption row
	end
	return HEADER + (rows * (SLOT_SIZE + SLOT_GAP)) + FOOTER
end

local function QualityColor(quality)
	local color = QUALITY[Num(quality) or 1] or QUALITY[1]
	return color[1], color[2], color[3]
end

-- ---------------------------------------------------------------- the frame

local function BuildBags()
	if frame then return frame end

	local api = BackdropTemplateMixin and "BackdropTemplate" or nil
	frame = CreateFrame("Frame", "WarRoomBags", UIParent, api)
	frame:SetSize((COLUMNS * (SLOT_SIZE + SLOT_GAP)) + 24, 400)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	if frame.SetScript then
		frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
		frame:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			WR:SaveBagsPosition()
		end)
	end
	if frame.SetBackdrop then
		frame:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 32,
			insets = { left = 11, right = 12, top = 12, bottom = 11 },
		})
	end

	local title
	local ok = pcall(function()
		title = frame:CreateFontString("WarRoomBagsTitle", "OVERLAY", "GameFontNormal")
	end)
	if not ok or not title then title = frame:CreateFontString("WarRoomBagsTitle", "OVERLAY") end
	title:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -14)
	title:SetText(GOLD .. "BAGS|r " .. GREY .. "everything you carry|r")

	local close = CreateFrame("Button", "WarRoomBagsClose", frame)
	close:SetSize(24, 24)
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
	close:SetScript("OnClick", function() WR:CloseBags() end)
	local closeLabel
	local okClose = pcall(function()
		closeLabel = close:CreateFontString("WarRoomBagsCloseLabel", "OVERLAY", "GameFontHighlightLarge")
	end)
	if not okClose or not closeLabel then
		closeLabel = close:CreateFontString("WarRoomBagsCloseLabel", "OVERLAY")
	end
	closeLabel:SetPoint("CENTER", close, "CENTER", 0, 0)
	closeLabel:SetText(RED .. "x|r")

	-- search: type and everything that does not match fades away
	local okBox = pcall(function()
		searchBox = CreateFrame("EditBox", "WarRoomBagsSearch", frame, "InputBoxTemplate")
	end)
	if okBox and searchBox then
		searchBox:SetSize(180, 20)
		searchBox:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -40, -14)
		searchBox:SetAutoFocus(false)
		if searchBox.SetTextInsets then searchBox:SetTextInsets(0, 0, 0, 0) end
		if searchBox.SetScript then
			searchBox:SetScript("OnTextChanged", function(self)
				WR.bagsSearch = self:GetText() or ""
				WR:BagsUpdate()
			end)
			searchBox:SetScript("OnEscapePressed", function(self)
				self:SetText("")
				self:ClearFocus()
			end)
			searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		end
	else
		searchBox = nil
	end

	moneyText = frame:CreateFontString("WarRoomBagsMoney", "OVERLAY", "GameFontNormalSmall")
	moneyText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 8)

	freeText = frame:CreateFontString("WarRoomBagsFree", "OVERLAY", "GameFontNormalSmall")
	freeText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 8)

	-- one button per bag slot, created once and reused: no growing frame on every update
	for index = 1, MAX_SLOT_BUTTONS do
		local button = CreateFrame("Button", "WarRoomBagSlot" .. index, frame)
		button:SetSize(SLOT_SIZE, SLOT_SIZE)
		local bg = button:CreateTexture("WarRoomBagSlot" .. index .. "Bg", "BACKGROUND")
		bg:SetTexture("Interface\\Buttons\\WHITE8X8")
		bg:SetAllPoints(button)
		if bg.SetVertexColor then bg:SetVertexColor(0, 0, 0, 0.75) end
		button.bg = bg

		local icon = button:CreateTexture("WarRoomBagSlot" .. index .. "Icon", "ARTWORK")
		icon:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
		button.icon = icon

		local border = button:CreateTexture("WarRoomBagSlot" .. index .. "Border", "OVERLAY")
		border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		if border.SetBlendMode then border:SetBlendMode("ADD") end
		border:SetAllPoints(button)
		border:Hide()
		button.border = border

		local count = button:CreateFontString("WarRoomBagSlot" .. index .. "Count", "OVERLAY", "GameFontHighlightSmall")
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
		button.count = count

		local hotkey = button:CreateFontString("WarRoomBagSlot" .. index .. "Key", "OVERLAY", "GameFontNormalSmall")
		hotkey:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -2)
		hotkey:SetText(GREY .. (index <= 9 and tostring(index) or ""))
		if index > 9 then hotkey:Hide() end
		button.hotkey = hotkey

		button:SetScript("OnEnter", function(self)
			if not self.bag then return end
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				-- SetBagItem fires OnTooltipSetItem, so Vendor/Auction from Tooltip.lua come along
				local okTip
				if self.bag < 0 then
					-- the bank is inventory slots 39..62 on a vanilla client
					local invSlot
					if _G.BankButtonIDToInvSlotID then
						invSlot = _G.BankButtonIDToInvSlotID(self.slot)
					end
					invSlot = invSlot or (38 + self.slot)
					okTip = pcall(function() GameTooltip:SetInventoryItem("player", invSlot) end)
				else
					okTip = pcall(function() GameTooltip:SetBagItem(self.bag, self.slot) end)
				end
				if not okTip and self.link then
					pcall(function() GameTooltip:SetHyperlink(self.link) end)
				end
				local name = NameOf(self.link)
				if name then
					GameTooltip:AddLine(GREY .. name .. "|r", 1, 1, 1)
				end
				GameTooltip:Show()
			end
		end)
		button:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
		button:SetScript("OnClick", function(self, mouseButton)
			if not self.bag then return end
			if mouseButton == "RightButton" then
				if _G.UseContainerItem then pcall(_G.UseContainerItem, self.bag, self.slot) end
			elseif _G.PickupContainerItem then
				pcall(_G.PickupContainerItem, self.bag, self.slot)
			end
			WR:BagsUpdate()
		end)

		button:Hide()
		slotButtons[index] = button
	end

	-- the bag bar: the backpack and the four bag slots the player has equipped
	bagBar = {}
	for index = 0, (Num(_G.NUM_BAG_SLOTS) or 4) do
		local button = CreateFrame("Button", "WarRoomBagButton" .. index, frame)
		button:SetSize(28, 28)
		local icon = button:CreateTexture("WarRoomBagButton" .. index .. "Icon", "ARTWORK")
		icon:SetAllPoints(button)
		if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
		button.icon = icon
		button.bag = index
		button:SetScript("OnClick", function()
			WR:Print("bag " .. tostring(index) .. ": " .. tostring(WR:BagSlots(index)) .. " slots")
		end)
		button:SetScript("OnEnter", function(self)
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(index == 0 and "Backpack" or ("Bag " .. index), 1, 0.82, 0)
				GameTooltip:AddLine(GREY .. tostring(self.slots or 0) .. " slots|r", 1, 1, 1)
				GameTooltip:Show()
			end
		end)
		button:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
		bagBar[index] = button
	end

	-- Escape closes it, like every other Blizzard window
	local okSpecial = pcall(function()
		if type(UISpecialFrames) == "table" then
			table.insert(UISpecialFrames, "WarRoomBags")
		end
	end)
	if okSpecial then WR.bagsEscapable = true end

	frame:RegisterEvent("BAG_UPDATE")
	frame:RegisterEvent("PLAYER_MONEY")
	frame:RegisterEvent("BANKFRAME_OPENED")
	frame:RegisterEvent("BANKFRAME_CLOSED")
	frame:SetScript("OnEvent", function(_, event)
		if event == "BANKFRAME_OPENED" then
			bankOpen = true
		elseif event == "BANKFRAME_CLOSED" then
			bankOpen = false
			if frame and frame:IsShown() then WR:BagsUpdate() end
		end
		if frame and frame:IsShown() then
			WR:HideBlizzardBags()
			WR:BagsUpdate()
		end
	end)

	WR.bagsFrame = frame
	return frame
end

-- ------------------------------------------------------------------ updates

local function Matches(entry, search)
	if not search or search == "" then return true end
	local name = NameOf(entry.item and entry.item.itemLink)
	if not name then return false end
	return string.find(string.lower(name), string.lower(search), 1, true) ~= nil
end

function WR:BagsUpdate()
	local built = BuildBags()
	if not built then return end
	local layout = self:BagLayout()
	local search = self.bagsSearch or ""

	local index, shown, used, total = 0, 0, 0, 0
	local y = -HEADER

	for _, group in ipairs(layout) do
		if group.key == "bank" then
			if not bankHeader then
				bankHeader = frame:CreateFontString("WarRoomBagsBankLabel", "OVERLAY", "GameFontNormalSmall")
			end
			bankHeader:ClearAllPoints()
			bankHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, y)
			bankHeader:SetText(GOLD .. "BANK|r " .. GREY .. tostring(#group.entries) .. " slots|r")
			y = y - (SLOT_SIZE * 0.9)
		end

		for slotIndex, entry in ipairs(group.entries) do
			total = total + 1
			index = index + 1
			local button = slotButtons[index]
			if button then
				local column = (slotIndex - 1) % COLUMNS
				local row = math.floor((slotIndex - 1) / COLUMNS)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + (column * (SLOT_SIZE + SLOT_GAP)),
					y - (row * (SLOT_SIZE + SLOT_GAP)))
				button.bag, button.slot = entry.bag, entry.slot
				local item = entry.item
				local shownHere = item ~= nil
				if shownHere then
					used = used + 1
					button.icon:SetTexture(IconFor(item) or "Interface\\Icons\\INV_Misc_QuestionMark")
					button.icon:Show()
					if Matches(entry, search) then
						shown = shown + 1
						if button.icon.SetVertexColor then
							if (Num(item.quality) or 1) == 0 then
								button.icon:SetVertexColor(0.5, 0.5, 0.5)
							else
								button.icon:SetVertexColor(1, 1, 1)
							end
						end
						local count = Num(item.stackCount) or 1
						button.count:SetText(count > 1 and (WHITE .. count .. "|r") or "")
						local r, g, b = QualityColor(item.quality)
						if button.bg and button.bg.SetVertexColor then
							button.bg:SetVertexColor(r, g, b, 0.28)
						end
						button.link = item.itemLink
						button:Show()
					else
						-- filtered out: keep the slot (so the grid doesn't jump) but fade it to a
						-- silhouette, the way Bagnon leaves the layout alone while you type
						if button.icon.SetVertexColor then button.icon:SetVertexColor(0.15, 0.15, 0.15) end
						button.count:SetText("")
						button:Show()
					end
				else
					button.icon:SetTexture(nil)
					button.icon:Hide()
					button.count:SetText("")
					button.link = nil
					if button.bg and button.bg.SetVertexColor then
						button.bg:SetVertexColor(1, 1, 1, 0.12)
					end
					button:Show()
				end
			end
		end

		local rows = RowsFor(#group.entries)
		y = y - (rows * (SLOT_SIZE + SLOT_GAP)) - (group.key == "bank" and 0 or 6)
	end

	for index = index + 1, MAX_SLOT_BUTTONS do
		if slotButtons[index] then slotButtons[index]:Hide() end
	end
	if bankHeader then
		if bankOpen then bankHeader:Show() else bankHeader:Hide() end
	end

	local height = BagsHeight()
	frame:SetSize((COLUMNS * (SLOT_SIZE + SLOT_GAP)) + 24, height)

	if moneyText then
		local money = 0
		if _G.GetMoney then
			local ok, value = pcall(_G.GetMoney)
			if ok then money = Num(value) or 0 end
		end
		moneyText:SetText(MoneyText(money))
	end
	if freeText then
		freeText:SetText(GREEN .. tostring(math.max(0, total - used)) .. "|r " .. GREY ..
			"of " .. tostring(total) .. " slots free|r")
	end

	-- bag bar along the bottom
	for bagIndex = 0, (Num(_G.NUM_BAG_SLOTS) or 4) do
		local button = bagBar and bagBar[bagIndex]
		if button then
			button:ClearAllPoints()
			button:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20 + (bagIndex * 34), 24)
			button.slots = BagSlots(bagIndex)
			local inventorySlot = 19 + bagIndex
			if bagIndex > 0 then inventorySlot = 19 + bagIndex end
			local texture
			if _G.GetInventoryItemTexture then
				local ok, value = pcall(_G.GetInventoryItemTexture, "player", inventorySlot)
				if ok then texture = value end
			end
			button.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_Bag_08")
			button:Show()
		end
	end

	lastState = { shown = shown, used = used, total = total, groups = #layout }
	self.bagsState = lastState
	return lastState
end

function WR:SaveBagsPosition()
	if not frame or not self:DB() then return end
	local point, _, relPoint, x, y = frame:GetPoint()
	if not point then return end
	self:DB().bagsPosition = { point = point, relPoint = relPoint, x = x, y = y }
end

function WR:ApplyBagsPosition()
	if not frame then return end
	local saved = self:DB() and self:DB().bagsPosition
	pcall(function()
		frame:ClearAllPoints()
		if type(saved) == "table" and saved.x and saved.y then
			frame:SetPoint(saved.point or "CENTER", UIParent, saved.relPoint or saved.point or "CENTER",
				saved.x, saved.y)
		else
			frame:SetPoint("CENTER", UIParent, "CENTER", -60, 0)
		end
	end)
end

-- ---------------------------------------------------------------- open/close

function WR:HideBlizzardBags()
	for index = 1, 13 do
		local blizzard = _G["ContainerFrame" .. index]
		if blizzard and blizzard.Hide then pcall(function() blizzard:Hide() end) end
	end
end

function WR:OpenBags()
	local built = BuildBags()
	if not built then return false end
	self:ApplyBagsPosition()
	frame:Show()
	self.bagsShown = true
	self:HideBlizzardBags()
	self:BagsUpdate()
	return true
end

function WR:CloseBags()
	if not frame then return true end
	frame:Hide()
	self.bagsShown = false
	return true
end

function WR:ToggleBags()
	if frame and frame:IsShown() then return self:CloseBags() end
	return self:OpenBags()
end

-- The client's own bag window: B, and every call anything else makes, goes through ours.
function WR:TakeOverBagKeys()
	local function replace(name, handler)
		if type(_G[name]) == "function" and _G[name] ~= handler then
			_G[name .. "WarRoom"] = _G[name]
		end
		_G[name] = handler
	end
	replace("ToggleBackpack", function() if WR.ToggleBags then WR:ToggleBags() end end)
	replace("OpenBackpack", function() if WR.ToggleBags then WR:ToggleBags() end end)
	replace("CloseBackpack", function() if WR.CloseBags then WR:CloseBags() end end)
	replace("OpenAllBags", function() if WR.ToggleBags then WR:ToggleBags() end end)
	replace("CloseAllBags", function() if WR.CloseBags then WR:CloseBags() end end)
	self.bagKeysTaken = true
	return true
end

-- B opens the bags even if something else owns the binding, and a stray Blizzard
-- container frame is hidden the moment it appears: two bag windows is the bug, not a feature.
function WR:BagsOnLoad()
	local watcher = CreateFrame("Frame", "WarRoomBagsWatch", UIParent)
	watcher:RegisterEvent("PLAYER_LOGIN")
	watcher:SetScript("OnEvent", function()
		WR:TakeOverBagKeys()
	end)
	self.bagsWatcher = watcher
	pcall(function() WR:TakeOverBagKeys() end)
	return true
end

WR:BagsOnLoad()
