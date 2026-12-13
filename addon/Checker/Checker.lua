-- Checker — standalone auction-house research helper for WoW Forever.
-- Read-only: it scans listings and reports opportunities; it never buys, bids or posts.

local ADDON, NS = ...
local C = type(NS) == "table" and NS or {}
_G.Checker = C

local GOLD = "|cffffd200"
local GREEN = "|cff20ff20"
local RED = "|cffff5050"
local GREY = "|cff999999"
local WHITE = "|cffffffff"
local MAX_SAVED_ITEMS = 12000
local ROWS_PER_PAGE = 15
local COPPER_PER_GOLD = 10000

local function SafeNumber(v)
	if type(v) ~= "number" then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function Trim(s)
	if type(s) ~= "string" then return "" end
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function Normalize(s)
	if type(s) ~= "string" then return "" end
	s = string.lower(s)
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	s = s:gsub("[^%w]", "")
	return s
end

local function Money(copper)
	copper = math.max(0, math.floor((tonumber(copper) or 0) + 0.5))
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	if g > 0 then return string.format("%dg %02ds %02dc", g, s, c) end
	if s > 0 then return string.format("%ds %02dc", s, c) end
	return string.format("%dc", c)
end

local function Print(text)
	text = "|cffffd200[Checker]|r " .. tostring(text or "")
	if _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
		_G.DEFAULT_CHAT_FRAME:AddMessage(text)
	elseif _G.print then
		_G.print(text)
	end
end

local function NameFromLink(link)
	if type(link) ~= "string" then return nil end
	local name = link:match("%[(.-)%]")
	return name and name ~= "" and name or nil
end

local function ItemInfo(itemID)
	if not itemID then return nil end
	local api = _G.C_Item
	local calls = {}
	if type(_G.GetItemInfo) == "function" then
		calls[#calls + 1] = function() return _G.GetItemInfo(itemID) end
	end
	if type(api) == "table" and type(api.GetItemInfo) == "function" then
		calls[#calls + 1] = function() return api.GetItemInfo(itemID) end
	end
	local result
	for _, call in ipairs(calls) do
		local ok, name, link, quality, itemLevel, reqLevel, class, subclass,
			maxStack, equipLoc, texture, sellPrice = pcall(call)
		if ok and type(name) == "string" and name ~= "" then
			result = {
				name = name, link = type(link) == "string" and link or nil,
				quality = SafeNumber(quality),
				class = type(class) == "string" and class or nil,
				subclass = type(subclass) == "string" and subclass or nil,
				maxStack = SafeNumber(maxStack), sellPrice = SafeNumber(sellPrice),
			}
			break
		end
	end
	if not result then result = {} end
	if type(api) == "table" and type(api.GetItemNameByID) == "function" and not result.name then
		local ok, name = pcall(api.GetItemNameByID, itemID)
		if ok and type(name) == "string" and name ~= "" then result.name = name end
	end
	if type(api) == "table" and type(api.GetItemLinkByID) == "function" and not result.link then
		local ok, link = pcall(api.GetItemLinkByID, itemID)
		if ok and type(link) == "string" then result.link = link end
	end
	if not result.name then result.name = NameFromLink(result.link) end
	if not result.name and not result.link then return nil end
	result.name = result.name or NameFromLink(result.link)
	return result
end

local RequestedItemData = {}
local function RequestItemData(itemID)
	if not itemID or RequestedItemData[itemID] then return end
	RequestedItemData[itemID] = true
	local api = _G.C_Item
	if type(api) == "table" and type(api.RequestLoadItemDataByID) == "function" then
		pcall(api.RequestLoadItemDataByID, itemID)
		return
	end
	if type(_G.Item) == "table" and type(_G.Item.CreateFromItemID) == "function" then
		local ok, item = pcall(_G.Item.CreateFromItemID, _G.Item, itemID)
		if ok and item and type(item.ContinueOnItemLoad) == "function" then
			pcall(item.ContinueOnItemLoad, item, function()
				if _G.Checker and _G.Checker.ItemInfoReceived then
					_G.Checker:ItemInfoReceived(itemID, true)
				end
			end)
		end
	end
end

local function DefaultDB()
	_G.CheckerDB = type(_G.CheckerDB) == "table" and _G.CheckerDB or {}
	local db = _G.CheckerDB
	db.settings = type(db.settings) == "table" and db.settings or {}
	-- One-time migration: update both original 1g defaults to 3g, preserving overrides.
	local settingsVersion = tonumber(db.settings.schemaVersion) or 0
	local savedWritLimit = tonumber(db.settings.writLimit)
	local savedPlanLimit = tonumber(db.settings.planLimit)
	if settingsVersion < 3 then
		db.settings.writLimit = (not savedWritLimit or savedWritLimit == COPPER_PER_GOLD)
			and (3 * COPPER_PER_GOLD) or savedWritLimit
		db.settings.planLimit = (not savedPlanLimit or savedPlanLimit == COPPER_PER_GOLD)
			and (3 * COPPER_PER_GOLD) or savedPlanLimit
		db.settings.schemaVersion = 3
	else
		db.settings.writLimit = savedWritLimit or (3 * COPPER_PER_GOLD)
		db.settings.planLimit = savedPlanLimit or (3 * COPPER_PER_GOLD)
	end
	db.settings.dealLimit = tonumber(db.settings.dealLimit) or (3 * COPPER_PER_GOLD)
	db.items = type(db.items) == "table" and db.items or {}
	return db
end

local db = DefaultDB()
C.scan = { running = false, items = {}, pages = 0, listings = 0 }
C.savedItemsByID = {}
C.activeTab = "writs"
C.page = 1

local function ReadItemKey(itemKey)
	if type(itemKey) ~= "table" then return nil end
	local api = _G.C_AuctionHouse
	if type(api) == "table" and type(api.GetItemKeyInfo) == "function" then
		local ok, info = pcall(api.GetItemKeyInfo, itemKey)
		if ok and type(info) == "table" then
			local itemID = SafeNumber(info.itemID)
			if itemID then return itemID end
		end
	end
	return SafeNumber(itemKey.itemID)
end

local function ReadBrowseResults()
	local api = _G.C_AuctionHouse
	if type(api) ~= "table" then return {} end
	if type(api.GetBrowseResults) == "function" then
		local ok, rows = pcall(api.GetBrowseResults)
		if ok and type(rows) == "table" and #rows > 0 then return rows end
	end
	local rows = {}
	if type(api.GetNumBrowseResults) == "function" and type(api.GetBrowseResultInfo) == "function" then
		local ok, count = pcall(api.GetNumBrowseResults)
		count = ok and SafeNumber(count) or 0
		for i = 1, count or 0 do
			local okRow, row = pcall(api.GetBrowseResultInfo, i)
			if okRow and type(row) == "table" then rows[#rows + 1] = row end
		end
	end
	return rows
end

local function UnitPrice(row, quantity)
	local price = SafeNumber(row.minPrice)
	if not price then
		local total = SafeNumber(row.buyoutAmount) or SafeNumber(row.minBid)
		if total and quantity and quantity > 0 then price = total / quantity end
	end
	if not price or price <= 0 then return nil end
	return math.floor(price + 0.5)
end

function C:Collect(results)
	local scan = self.scan
	for _, row in ipairs(results or {}) do
		local itemID = ReadItemKey(row.itemKey) or SafeNumber(row.itemID)
		local quantity = SafeNumber(row.totalQuantity) or SafeNumber(row.quantity) or 0
		local price = UnitPrice(row, quantity)
		if itemID and quantity > 0 and price then
			local info = ItemInfo(itemID)
			local itemName = (info and info.name) or (type(row.itemKey) == "table" and
				(row.itemKey.itemName or row.itemKey.name)) or row.itemName
			local existing = scan.items[itemID]
			if not existing then
				existing = {
					itemID = itemID,
					name = type(itemName) == "string" and itemName or ("Item " .. itemID),
					price = price,
					quantity = 0,
					listings = 0,
					offers = {},
					vendor = info and info.sellPrice or 0,
					vendorKnown = info and info.sellPrice ~= nil or false,
					class = info and info.class or "",
					subclass = info and info.subclass or "",
					link = info and info.link or nil,
				}
				scan.items[itemID] = existing
			end
			if info then
				existing.vendor = info.sellPrice or existing.vendor or 0
				existing.vendorKnown = info.sellPrice ~= nil
				existing.class = info.class or existing.class
				existing.subclass = info.subclass or existing.subclass
				existing.link = info.link or existing.link
			end
			if not info or not info.name or info.sellPrice == nil then RequestItemData(itemID) end
			if price < existing.price then existing.price = price end
			existing.quantity = existing.quantity + quantity
			existing.listings = existing.listings + 1
			existing.offers[#existing.offers + 1] = { price = price, quantity = quantity }
			if existing.name == "Item " .. itemID and type(itemName) == "string" then
				existing.name = itemName
			end
			scan.listings = (scan.listings or 0) + 1
		end
	end
end

local refreshQueued = false
local function ScheduleRefresh()
	if refreshQueued then return end
	local timer = _G.C_Timer
	if type(timer) == "table" and type(timer.After) == "function" then
		refreshQueued = true
		timer.After(0.35, function()
			refreshQueued = false
			if C.frame and not (C.scan and C.scan.running) then C:Refresh() end
		end)
	elseif C.frame and not (C.scan and C.scan.running) then
		C:Refresh()
	end
end

function C:IndexSavedItems()
	self.savedItemsByID = {}
	for _, entry in ipairs(db.items or {}) do
		if entry.itemID then
			self.savedItemsByID[entry.itemID] = entry
			if not entry.vendorKnown or not entry.name or entry.name == ("Item " .. entry.itemID) then
				RequestItemData(entry.itemID)
			end
		end
	end
end

function C:ItemInfoReceived(itemID, success)
	itemID = SafeNumber(itemID)
	if not itemID then return end
	local info = ItemInfo(itemID)
	if not info then return end
	local live = self.scan and self.scan.items and self.scan.items[itemID]
	local saved = self.savedItemsByID and self.savedItemsByID[itemID]
	local changed = false
	local function Apply(entry)
		if not entry then return end
		if info.name and entry.name ~= info.name then entry.name = info.name; changed = true end
		if info.link and entry.link ~= info.link then entry.link = info.link; changed = true end
		if info.sellPrice ~= nil then
			if entry.vendor ~= info.sellPrice or not entry.vendorKnown then changed = true end
			entry.vendor = info.sellPrice
			entry.vendorKnown = true
		end
		if info.class and entry.class ~= info.class then entry.class = info.class; changed = true end
		if info.subclass and entry.subclass ~= info.subclass then entry.subclass = info.subclass; changed = true end
	end
	Apply(live)
	Apply(saved)
	if changed then ScheduleRefresh() end
end

local function IsWrit(name)
	if type(name) ~= "string" then return false end
	local low = string.lower(name)
	return string.find(low, "craftsman", 1, true) ~= nil and
		string.find(low, "writ:", 1, true) ~= nil
end

local function WritTarget(name)
	if not IsWrit(name) then return nil end
	local target = name:match("[Ww]rit:%s*(.+)$")
	return Trim(target)
end

local WRIT_ALIASES = {
	[Normalize("Potion of Demonslaying")] = "Potion of Demon Slaying",
	[Normalize("Gyromatic Micro-Adjuster")] = "Gyromatic Micro-Adjustor",
}
local WRIT_QUANTITIES = {
	[Normalize("Crafted Solid Shot")] = 200,
}

local function TargetEntry(target, itemsByName)
	if not target then return nil end
	local alias = WRIT_ALIASES[Normalize(target)]
	if alias then target = alias end
	return itemsByName[Normalize(target)]
end

local function CostForQuantity(entry, required)
	if not entry or type(entry.offers) ~= "table" or required < 1 then return nil end
	local offers = {}
	for _, offer in ipairs(entry.offers) do
		if tonumber(offer.price) and tonumber(offer.quantity) and offer.price > 0 and offer.quantity > 0 then
			offers[#offers + 1] = offer
		end
	end
	table.sort(offers, function(a, b) return a.price < b.price end)
	local remaining, total = required, 0
	for _, offer in ipairs(offers) do
		local take = math.min(remaining, offer.quantity)
		total = total + take * offer.price
		remaining = remaining - take
		if remaining <= 0 then return math.floor(total + 0.5) end
	end
	return nil
end

local function BuildIndexes(items)
	local byName, writs, plans, bargains, deals = {}, {}, {}, {}, {}
	for _, entry in pairs(items or {}) do
		local key = Normalize(entry.name)
		if key ~= "" then
			local old = byName[key]
			if not old or entry.price < old.price then byName[key] = entry end
		end
		if IsWrit(entry.name) then writs[#writs + 1] = entry end
		if string.match(string.lower(entry.name or ""), "^plans:") and
			entry.price <= (db.settings.planLimit or 3 * COPPER_PER_GOLD) then
			plans[#plans + 1] = entry
		end
		local vendor = tonumber(entry.vendor) or 0
		if vendor > 0 and entry.price <= vendor * 0.90 then
			entry.vendorMargin = vendor - entry.price
			bargains[#bargains + 1] = entry
		end
		if entry.price <= (db.settings.dealLimit or 3 * COPPER_PER_GOLD) then
			deals[#deals + 1] = entry
		end
	end

	local writRows = {}
	for _, writ in ipairs(writs) do
		local requested = WritTarget(writ.name)
		local target = TargetEntry(requested, byName)
		local qty = requested and (WRIT_QUANTITIES[Normalize(requested)] or 1) or 1
		local targetCost = target and CostForQuantity(target, qty) or nil
		local completeCost = targetCost and (writ.price + targetCost) or nil
		writRows[#writRows + 1] = {
			writ = writ,
			requested = requested or "Unknown requested item",
			target = target,
				quantity = qty,
				targetCost = targetCost,
				completeCost = completeCost,
				underLimit = completeCost and completeCost <= db.settings.writLimit or false,
		}
	end

	table.sort(writRows, function(a, b)
		if a.completeCost and b.completeCost and a.completeCost ~= b.completeCost then
			return a.completeCost < b.completeCost
		end
		if a.completeCost then return true end
		if b.completeCost then return false end
		return a.writ.price < b.writ.price
	end)
	table.sort(plans, function(a, b) return a.price < b.price end)
	table.sort(bargains, function(a, b) return a.price < b.price end)
	table.sort(deals, function(a, b) return a.price < b.price end)
	return writRows, plans, bargains, deals
end

function C:FinishScan(reason)
	local scan = self.scan
	if not scan or not scan.running then return end
	scan.running = false
	local items = {}
	local count = 0
	for _, entry in pairs(scan.items or {}) do
		if count < MAX_SAVED_ITEMS then
			items[#items + 1] = entry
			count = count + 1
		end
	end
	db.items = items
	self:IndexSavedItems()
	db.lastScan = {
		at = time and time() or 0,
		items = count,
		listings = scan.listings or 0,
		pages = scan.pages or 0,
		reason = reason or "complete",
	}
	self.writRows, self.planRows, self.vendorRows, self.lowPriceRows = BuildIndexes(items)
	self.page = 1
	Print(string.format("scan complete: %d item types from %d listings (%d pages)",
		count, db.lastScan.listings, db.lastScan.pages))
	if self.Refresh then self:Refresh() end
end

function C:StartScan()
	local api = _G.C_AuctionHouse
	if type(api) ~= "table" or type(api.SendBrowseQuery) ~= "function" then
		Print("this client has no browse-scan API")
		return false
	end
	if _G.AuctionHouseFrame and _G.AuctionHouseFrame.IsShown and not _G.AuctionHouseFrame:IsShown() then
		Print("open the Auction House first; the client only returns listings while it is open")
		return false
	end
	if self.scan and self.scan.running then
		Print("a scan is already running")
		return false
	end
	self.scan = { running = true, items = {}, pages = 0, listings = 0 }
	local query = { searchString = "", sorts = {}, filters = {}, itemClassFilters = {} }
	local ok, err = pcall(api.SendBrowseQuery, query)
	if not ok then
		self.scan.running = false
		Print("browse query failed: " .. tostring(err))
		return false
	end
	Print("scanning all AH pages… this is read-only; Checker will not buy or post anything")
	return true
end

function C:ScanStatus()
	if self.scan and self.scan.running then
		local n = 0
		for _ in pairs(self.scan.items) do n = n + 1 end
		return string.format("scanning · %d item types · %d listings · %d pages",
			n, self.scan.listings or 0, self.scan.pages or 0)
	end
	if db.lastScan and db.lastScan.at then
		local age = math.max(0, (time and time() or 0) - db.lastScan.at)
		return string.format("%d item types · %d listings · %d min ago",
			db.lastScan.items or 0, db.lastScan.listings or 0, math.floor(age / 60))
	end
	return "never scanned"
end

local function VisibleList(self, tab)
	local writRows, plans, vendorRows, lowPriceRows = BuildIndexes(db.items)
	self.writRows, self.planRows, self.vendorRows, self.lowPriceRows = writRows, plans, vendorRows, lowPriceRows
	if tab == "writs" then return writRows end
	if tab == "plans" then return plans end
	if tab == "vendor" then return vendorRows end
	return lowPriceRows
end

local function ItemLink(entry)
	if type(entry) ~= "table" or not entry.itemID then return tostring(entry and entry.name or "unknown item") end
	local name = type(entry.name) == "string" and entry.name ~= "" and entry.name or ("Item " .. entry.itemID)
	return string.format("|Hitem:%d|h[%s]|h", entry.itemID, name)
end

local function RowText(tab, entry)
	if tab == "writs" then
		local writ, target = entry.writ, entry.target
		local note
		if target and entry.underLimit then
			note = GREEN .. "WRIT + ITEM ≤ " .. Money(db.settings.writLimit) .. "|r"
		elseif target and not entry.targetCost then
			note = GREY .. "not enough quantity observed|r"
		elseif target then
			note = GREY .. "combined cost above limit|r"
		else
			note = RED .. "requested item not listed in scan|r"
		end
		local targetName = target and ItemLink(target) or entry.requested
		local targetPrice = target and (entry.targetCost and
			(Money(entry.targetCost) .. " for x" .. entry.quantity .. " · combined " .. Money(entry.completeCost)) or
			("insufficient quantity · observed " .. (target.quantity or 0))) or "no live price"
		return string.format("%s  %s  →  %s  %s", ItemLink(writ), note,
			targetName, targetPrice)
	elseif tab == "plans" then
		local cap = db.settings.planLimit or COPPER_PER_GOLD
		local badge = entry.price <= cap and (GREEN .. "CHEAP|r") or GREY .. "listed|r"
		local vendor = entry.vendorKnown and Money(entry.vendor or 0) or "unknown"
		return string.format("%s  %s  AH %s · vendor %s · learn/use and resale unverified",
			ItemLink(entry), badge, Money(entry.price), vendor)
	elseif tab == "vendor" then
		return string.format("%s  AH %s · vendor %s · margin %s / item · qty %d",
			ItemLink(entry), Money(entry.price), Money(entry.vendor or 0),
			Money(entry.vendorMargin or 0), entry.quantity or 0)
	end
	local badge = entry.vendorMargin and (GREEN .. "BELOW VENDOR|r") or GOLD .. "≤ cap · value check|r"
	local vendor = entry.vendorKnown and Money(entry.vendor or 0) or "unknown"
	return string.format("%s  %s · AH %s · vendor %s",
		ItemLink(entry), badge, Money(entry.price), vendor)
end

local function EntryDetail(tab, entry)
	if tab == "writs" then
		local target = entry.target
		return string.format("%s — requires %s ×%d; writ %s; item cost %s; combined cost %s",
			ItemLink(entry.writ), target and ItemLink(target) or entry.requested, entry.quantity,
			Money(entry.writ.price), target and (entry.targetCost and Money(entry.targetCost) or "insufficient quantity") or "not listed",
			entry.completeCost and Money(entry.completeCost) or "unknown")
	end
	if tab == "plans" then
		return string.format("%s — AH %s; vendor %s; recipe learnability/usability and resale potential are unverified",
			ItemLink(entry), Money(entry.price),
			entry.vendorKnown and Money(entry.vendor or 0) or "unknown")
	end
	return string.format("%s — live AH snapshot: %s per item, %d observed; vendor sell %s. Prices can change; confirm before buying.",
		ItemLink(entry), Money(entry.price), entry.quantity or 0,
		entry.vendorKnown and Money(entry.vendor or 0) or "unknown")
end

local function ShowSnapshotTooltip(button, entry, tab)
	if not button or not entry or not _G.GameTooltip then return end
	local snapshot = tab == "writs" and entry.writ or entry
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	if snapshot and snapshot.itemID and type(GameTooltip.SetHyperlink) == "function" then
		pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(snapshot.itemID))
	else
		GameTooltip:AddLine(ItemLink(snapshot), 1, 1, 1, true)
	end
	GameTooltip:AddLine("Checker · live AH snapshot", 1, 0.82, 0.1, true)
	GameTooltip:AddLine("Lowest observed unit price: " .. Money(snapshot.price), 1, 1, 1, true)
	GameTooltip:AddLine("Observed quantity: " .. tostring(snapshot.quantity or 0) ..
		" · listings: " .. tostring(snapshot.listings or 0), 0.85, 0.85, 0.85, true)
	if snapshot.vendorKnown then
		GameTooltip:AddLine("Vendor sell: " .. Money(snapshot.vendor or 0), 0.75, 0.9, 0.75, true)
	else
		GameTooltip:AddLine("Vendor sell: client item data pending", 0.75, 0.75, 0.75, true)
	end
	if tab == "writs" then
		GameTooltip:AddLine("Required item: " .. (entry.target and ItemLink(entry.target) or entry.requested) ..
			" ×" .. tostring(entry.quantity), 1, 1, 1, true)
		GameTooltip:AddLine("Combined writ + item: " .. (entry.completeCost and Money(entry.completeCost) or "not priced"), 1, 0.82, 0.1, true)
	elseif tab == "plans" then
		GameTooltip:AddLine("Learnability, usefulness and resale are unverified.", 0.75, 0.75, 0.75, true)
	else
		GameTooltip:AddLine("Snapshot only; AH prices can change. Confirm before buying.", 0.75, 0.75, 0.75, true)
	end
	GameTooltip:Show()
end

function C:Refresh()
	if not self.frame then return end
	local tab = self.activeTab or "writs"
	local rows = VisibleList(self, tab)
	local title = ({writs="Craftsman's Writs", plans="Blacksmithing Plans",
		vendor="Below Vendor Value", reference="Low-price AH watch · cap " .. Money(db.settings.dealLimit)})[tab] or tab
	self.frame.status:SetText("AH: " .. self:ScanStatus() .. " · Writ + item cap " ..
	Money(db.settings.writLimit) .. " · plan cap " .. Money(db.settings.planLimit))
	self.frame.section:SetText(title .. " · " .. #rows .. " matches · page " .. self.page)
	local startAt = (self.page - 1) * ROWS_PER_PAGE + 1
	for i, button in ipairs(self.frame.rows) do
		local index = startAt + i - 1
		local entry = rows[index]
		if entry then
			button.entry = entry
			button.text:SetText(RowText(tab, entry))
			button:Show()
		else
			button.entry = nil
			button.text:SetText("")
			button:Hide()
		end
	end
	self.frame.pageText:SetText(string.format("%d–%d / %d", startAt,
		math.min(startAt + ROWS_PER_PAGE - 1, #rows), #rows))
end

local function CreateButton(parent, name, label, width, height)
	local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	b:SetSize(width, height)
	b:SetText(label)
	return b
end

function C:BuildUI()
	if self.frame then return self.frame end
	local f = CreateFrame("Frame", "CheckerFrame", UIParent, "BackdropTemplate")
	f:SetSize(700, 500)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
	f:SetScript("OnDragStop", function(frame) frame:StopMovingOrSizing() end)
	if f.SetBackdrop then
		f:SetBackdrop({bgFile="Interface/Tooltips/UI-Tooltip-Background", edgeFile="Interface/Tooltips/UI-Tooltip-Border", tile=true, tileSize=16, edgeSize=12, insets={left=3,right=3,top=3,bottom=3}})
		f:SetBackdropColor(0.04, 0.05, 0.07, 0.97)
	end
	f:Hide()
	self.frame = f

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
	title:SetText("Checker — Auction House watch")
	f.title = title
	local close = CreateButton(f, "CheckerClose", "×", 26, 24)
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)
	close:SetScript("OnClick", function() f:Hide() end)

	local scan = CreateButton(f, "CheckerScanButton", "Scan AH", 90, 24)
	scan:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -42)
	scan:SetScript("OnClick", function() C:StartScan() end)
	f.scanButton = scan

	local tabDefs = {
		{key="writs", text="Writs"}, {key="plans", text="BS Plans"},
		{key="vendor", text="< Vendor"}, {key="reference", text="Low Price"},
	}
	f.tabs = {}
	local left = 114
	for _, def in ipairs(tabDefs) do
		local b = CreateButton(f, "CheckerTab" .. def.key, def.text, 94, 24)
		b:SetPoint("LEFT", scan, "RIGHT", left - 114, 0)
		left = left + 98
		b:SetScript("OnClick", function()
			C.activeTab, C.page = def.key, 1
			C:Refresh()
		end)
		f.tabs[#f.tabs + 1] = b
	end
	local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -76)
	status:SetWidth(665)
	status:SetJustifyH("LEFT")
	f.status = status
	local section = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	section:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -99)
	section:SetWidth(665)
	section:SetJustifyH("LEFT")
	f.section = section

	f.rows = {}
	for i = 1, ROWS_PER_PAGE do
		local row = CreateFrame("Button", "CheckerRow" .. i, f)
		row:SetSize(670, 22)
		row:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -122 - ((i - 1) * 22))
		row:EnableMouse(true)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("LEFT", row, "LEFT", 3, 0)
		text:SetWidth(660)
		text:SetJustifyH("LEFT")
		row.text = text
		if type(text.SetHyperlinksEnabled) == "function" then
			pcall(text.SetHyperlinksEnabled, text, true)
		end
		row:SetScript("OnClick", function(button)
			if button.entry then Print(EntryDetail(C.activeTab, button.entry)) end
		end)
		row:SetScript("OnEnter", function(button)
			if button.entry then ShowSnapshotTooltip(button, button.entry, C.activeTab) end
		end)
		row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		row:Hide()
		f.rows[#f.rows + 1] = row
	end

	local prev = CreateButton(f, "CheckerPrev", "◀", 44, 24)
	prev:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
	prev:SetScript("OnClick", function() C.page = math.max(1, C.page - 1); C:Refresh() end)
	local next = CreateButton(f, "CheckerNext", "▶", 44, 24)
	next:SetPoint("LEFT", prev, "RIGHT", 6, 0)
	next:SetScript("OnClick", function()
		local rows = VisibleList(C, C.activeTab)
		local maxPage = math.max(1, math.ceil(#rows / ROWS_PER_PAGE))
		C.page = math.min(maxPage, C.page + 1)
		C:Refresh()
	end)
	local pageText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pageText:SetPoint("LEFT", next, "RIGHT", 12, 0)
	f.pageText = pageText
	local note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	note:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 17)
	note:SetText("/checker · scan is read-only")
	f.note = note
	self:Refresh()
	return f
end

function C:Toggle(tab)
	local frame = self:BuildUI()
	if tab then self.activeTab, self.page = tab, 1 end
	self:Refresh()
	if frame:IsShown() then frame:Hide() else frame:Show() end
end

local function ParseCopper(text)
	if type(text) ~= "string" then return nil end
	text = string.lower(Trim(text))
	local gold = tonumber(text:match("([%d%.]+)%s*g"))
	local silver = tonumber(text:match("([%d%.]+)%s*s"))
	local copper = tonumber(text:match("([%d%.]+)%s*c"))
	if gold or silver or copper then
		return math.floor((gold or 0) * 10000 + (silver or 0) * 100 + (copper or 0) + 0.5)
	end
	local value = tonumber(text)
	return value and math.floor(value * COPPER_PER_GOLD + 0.5) or nil
end

local function Command(message)
	local args = {}
	for token in string.gmatch(message or "", "%S+") do args[#args + 1] = token end
	local sub = string.lower(args[1] or "")
	if sub == "scan" then
		C:StartScan()
	elseif sub == "writs" then
		C:Toggle("writs")
	elseif sub == "plans" then
		C:Toggle("plans")
	elseif sub == "vendor" or sub == "bargains" then
		C:Toggle("vendor")
	elseif sub == "deals" or sub == "cheap" then
		C:Toggle("reference")
	elseif sub == "limit" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.writLimit = value; Print("combined writ + item limit set to " .. Money(value)); C:Refresh() end
	elseif sub == "plancap" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.planLimit = value; Print("cheap-plan cap set to " .. Money(value)); C:Refresh() end
	elseif sub == "dealcap" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.dealLimit = value; Print("low-price AH watch cap set to " .. Money(value)); C:Refresh() end
	elseif sub == "status" then
		Print(C:ScanStatus())
	else
		C:Toggle()
		Print("/checker scan · writs · plans · bargains · deals · limit <gold> · plancap <gold> · dealcap <gold>")
	end
end

SLASH_CHECKER1 = "/checker"
SLASH_CHECKER2 = "/check"
SlashCmdList = SlashCmdList or {}
SlashCmdList.CHECKER = Command

local events = CreateFrame("Frame", "CheckerEvents")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "GET_ITEM_INFO_RECEIVED",
	"AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
	"AUCTION_HOUSE_CLOSED" }) do
	pcall(function() events:RegisterEvent(event) end)
end

events:SetScript("OnEvent", function(_, event, arg1, arg2)
	if event == "GET_ITEM_INFO_RECEIVED" then
		C:ItemInfoReceived(arg1, arg2)
		return
	end
	if event == "ADDON_LOADED" and arg1 == ADDON then
		db = DefaultDB()
		C:IndexSavedItems()
		if type(db.items) == "table" and #db.items > 0 then
			C.writRows, C.planRows, C.vendorRows, C.lowPriceRows = BuildIndexes(db.items)
		end
		C:BuildUI()
	elseif event == "PLAYER_LOGIN" then
		Print("ready · /checker to open · /checker scan with the Auction House open")
	elseif event == "AUCTION_HOUSE_CLOSED" then
		if C.scan and C.scan.running then C:FinishScan("Auction House closed") end
	elseif C.scan and C.scan.running then
		local rows = ReadBrowseResults()
		if #rows > 0 then C:Collect(rows) end
		local api = _G.C_AuctionHouse
		local full = false
		if type(api) == "table" and type(api.HasFullBrowseResults) == "function" then
			local ok, value = pcall(api.HasFullBrowseResults)
			full = ok and value == true
		end
		if full then
			C:FinishScan("complete")
		elseif type(api) == "table" and type(api.RequestMoreBrowseResults) == "function" then
			local ok, more = pcall(api.RequestMoreBrowseResults)
			if not ok or more == false then C:FinishScan("complete")
			else C.scan.pages = (C.scan.pages or 0) + 1 end
		else
			C:FinishScan("paging API unavailable")
		end
	end
end)
