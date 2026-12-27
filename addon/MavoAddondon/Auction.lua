-- WarRoom / Auction.lua — the Auction tab.
--
-- Scope of this build (0.2.0):
--   * full bag sync: every bag, every stack, quantity, quality, vendor price
--   * a price book in WarRoomDB (itemID -> copper), filled three ways:
--       - harvested from any Auctionator price table already on the client
--       - from our own recorded prices (manual entry / future AH scans)
--       - from the server data we ship (trunk contents, etc.)
--   * a sell sheet: stack sizes, market value, undercut price, total per item
--   * guided posting: prepares the exact stack/buyout, and fills the AH window
--     when the client exposes a way to do it (guarded - never assumes an API)
--
-- Everything that touches a client API is inside pcall: the Midnight client
-- hides values (secret values) and silently drops APIs between patches.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local Data = _G.WarRoomData

local QUALITY = {
	[0] = "|cff9d9d9d", [1] = "|cffffffff", [2] = "|cff1eff00",
	[3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000",
}
local GOLD, GREY, WHITE, RED, GREEN = "|cffffd200", "|cff808080", "|cffffffff", "|cffff4040", "|cff20ff20"

local function Num(value)
	if type(value) ~= "number" then return nil end
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- ------------------------------------------------------------------ client shims

-- How many slots a container has — asked of *every* source, never just the first one
-- that answers. On the player's client the C_Container shim answers the maximum the
-- client supports (90 bank slots) while the classic function answers what was actually
-- bought (58), and preferring the shim is what drew 32 phantom cells in the bank grid.
local function SlotSource(bag)
	local answers = {}
	local function ask(name, fn)
		if type(fn) ~= "function" then return end
		local ok, value = pcall(fn, bag)
		value = ok and Num(value) or nil
		if value and value > 0 then answers[#answers + 1] = { name = name, slots = value } end
	end
	local api = _G.C_Container
	ask("C", api and api.GetContainerNumSlots)
	ask("global", _G.GetContainerNumSlots)
	return answers
end

local function ContainerSlots(bag)
	local answers = SlotSource(bag)
	if #answers == 0 then return 0 end
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local bank = bag < 0 or bag > personal
	local best = answers[1].slots
	for i = 2, #answers do
		local value = answers[i].slots
		if bank then
			-- the bank is the container clients over-report: the smaller answer is the one
			-- the player can actually put something in
			if value < best then best = value end
		else
			if value > best then best = value end
		end
	end
	return best
end

-- The largest answer any source gave: a ceiling, not a size. Free slots plus the items we
-- can see is the size; this is only there to stop a nonsense free-slot number inventing a
-- container twice the size of the biggest thing the client admits to.
function WR:ContainerSlotMax(bag)
	local answers = SlotSource(bag)
	local best = 0
	for _, answer in ipairs(answers) do
		if answer.slots > best then best = answer.slots end
	end
	return best
end

-- What each source claimed, for /wr diag: "C 90 · global 58 → 58".
function WR:SlotSources(bag)
	local answers = SlotSource(bag)
	if #answers == 0 then return nil end
	local parts = {}
	for _, answer in ipairs(answers) do
		parts[#parts + 1] = answer.name .. " " .. tostring(answer.slots)
	end
	return table.concat(parts, " · ") .. " → " .. tostring(ContainerSlots(bag))
end

-- Container APIs disagree on everything. Retail hides the item inside C_Container
-- and calls the link `hyperlink` (NOT `itemLink`); classic returns the link only
-- from GetContainerItemLink and never an itemID. Reading just one shape is what
-- made the panel say "0 items found in bags" on a character with full bags.
local function LegacyContainerInfo(bag, slot)
	if not _G.GetContainerItemInfo then return nil end
	local ok, icon, count, locked, quality, readable, lootable, link, filtered,
		noValue, itemID, isBound = pcall(_G.GetContainerItemInfo, bag, slot)
	if not ok then return nil end
	if type(count) ~= "number" and not link and not itemID then return nil end
	return {
		iconTexture = icon, stackCount = count, quality = quality, itemLink = link,
		itemID = itemID, isBound = isBound, isLocked = locked, hasNoValue = noValue,
	}
end

local function LinkFromSlot(bag, slot)
	if not _G.GetContainerItemLink then return nil end
	local ok, value = pcall(_G.GetContainerItemLink, bag, slot)
	if ok and type(value) == "string" and value ~= "" then return value end
	return nil
end

local function ContainerItem(bag, slot)
	local info, link, legacy

	local api = _G.C_Container
	if api and api.GetContainerItemInfo then
		local ok, value = pcall(api.GetContainerItemInfo, bag, slot)
		if ok and type(value) == "table" then
			info = value
			link = value.hyperlink or value.itemLink
		end
	end
	if type(link) ~= "string" or link == "" then link = nil end
	if not link then link = LinkFromSlot(bag, slot) end

	if not info then
		legacy = LegacyContainerInfo(bag, slot)
		info = legacy or {}
		link = link or info.itemLink
	else
		-- C_Container answered but without a stack count: fill the gaps from the
		-- classic functions instead of dropping the slot.
		if info.stackCount == nil and info.count == nil then
			legacy = LegacyContainerInfo(bag, slot)
			if legacy then
				info.stackCount = legacy.stackCount
				if info.quality == nil then info.quality = legacy.quality end
			end
		end
		link = link or (legacy and legacy.itemLink)
	end

	if not link and not info.itemID and not info.iconTexture then return nil end

	local itemID = Num(info.itemID)
	if not itemID and type(link) == "string" then
		itemID = tonumber(string.match(link, "item:(%d+)"))
	end
	if not itemID and _G.GetContainerItemID then
		local okID, value = pcall(_G.GetContainerItemID, bag, slot)
		if okID then itemID = tonumber(value) end
	end
	if not itemID then return nil end

	return {
		itemLink = link,
		itemID = itemID,
		-- retail gives a fileID, classic a path; the bag grid takes either
		iconTexture = info.iconTexture or info.iconFileID or (legacy and legacy.iconTexture),
		stackCount = Num(info.stackCount) or Num(info.count) or 1,
		quality = Num(info.quality),
		isBound = info.isBound,
		isLocked = info.isLocked,
		hasNoValue = info.hasNoValue,
	}
end

-- Moving and using items is the same story as reading them: modern clients keep the
-- actions in C_Container, older ones expose them as globals, and at least one client in
-- the wild has neither. "this client has no PickupContainerItem" printed while the bags
-- were plainly readable was exactly this: we only ever looked at _G.
local function ContainerAction(name, ...)
	local api = _G.C_Container
	local fn = api and api[name]
	if type(fn) ~= "function" then fn = _G[name] end
	if type(fn) ~= "function" then return false, "missing" end
	local ok, err = pcall(fn, ...)
	if not ok then return false, tostring(err) end
	return true
end

WR.ContainerAction = ContainerAction

-- The bag window (Bags.lua) reads slots through the same tolerant shims, so a client
-- whose container API is half-modern does not get a second, different answer.
WR.ContainerSlots, WR.ContainerItem = ContainerSlots, ContainerItem

-- The item link already carries the name ("|Hitem:12345:0:0:0|h[Name]|h|r"), so a
-- character whose client has not cached GetItemInfo yet still reads as names
-- instead of "Item:12345".
local function NameFromLink(link)
	if type(link) ~= "string" then return nil end
	local name = string.match(link, "%[(.-)%]")
	if type(name) == "string" and name ~= "" then return name end
	return nil
end

-- Item data: modern clients expose it through C_Item, older ones through the
-- global GetItemInfo, and some only after the item has been seen. Every shape is
-- tried; the caller gets nil rather than a half-filled table.
local function TryItemInfo(call)
	local ok, name, link, quality, iLevel, reqLevel, class, subclass, maxStack,
		equipLoc, texture, sellPrice = pcall(call)
	if not ok or type(name) ~= "string" then return nil end
	return {
		name = name, link = link, quality = quality, iLevel = Num(iLevel),
		reqLevel = Num(reqLevel), class = class, subclass = subclass,
		maxStack = Num(maxStack), equipLoc = equipLoc, texture = texture,
		sellPrice = Num(sellPrice),
	}
end

local function ItemInfo(itemID)
	if not itemID then return nil end
	local meta = TryItemInfo(function() return GetItemInfo(itemID) end)
	if meta then return meta end
	local api = _G.C_Item
	if api and api.GetItemInfo then
		meta = TryItemInfo(function() return api.GetItemInfo(itemID) end)
		if meta then return meta end
	end
	if api and api.GetItemInfoInstant then
		meta = TryItemInfo(function() return api.GetItemInfoInstant(itemID) end)
	end
	return meta
end

function WR:ItemInfo(itemID)
	return ItemInfo(itemID)
end

-- ------------------------------------------------------------------ price book

function WR:PriceEntry(itemID)
	local db = self:DB()
	if type(db.prices) ~= "table" then db.prices = {} end
	return db.prices[itemID]
end

-- Who wins when two sources disagree: a typed price beats a scan, a scan beats an
-- import. Without this an Auctionator import at login silently undid the fresh scan.
local SOURCE_RANK = { manual = 4, scan = 3, auctionator = 2, harvested = 2 }

function WR:SetPrice(itemID, copper, source, samples)
	copper = Num(copper)
	if not itemID or not copper or copper <= 0 then return false end
	local db = self:DB()
	if type(db.prices) ~= "table" then db.prices = {} end
	local entry = db.prices[itemID] or {}
	local incoming = SOURCE_RANK[source or "manual"] or 1
	local current = SOURCE_RANK[entry.source or ""] or 0
	if entry.value and entry.value > 0 and current > incoming then
		-- keep the better source, but remember that we saw this item again
		entry.samples = (entry.samples or 0) + (samples or 1)
		return false
	end
	entry.value = copper
	entry.source = source or "manual"
	entry.seen = time and time() or 0
	entry.samples = (entry.samples or 0) + (samples or 1)
	db.prices[itemID] = entry
	-- Prices can change without a new scan timestamp (imports, manual edits, or a
	-- same-second AH refresh). Drop derived recommendations whenever the book changes.
	self.shopCache = nil
	return true
end

function WR:MarketValue(itemID)
	local entry = self:PriceEntry(itemID)
	return entry and entry.value or nil
end

function WR:PriceCount()
	local db = self:DB()
	local n = 0
	for _ in pairs(type(db.prices) == "table" and db.prices or {}) do n = n + 1 end
	return n
end

-- Undercut: one copper below market, never below 1c.
function WR:Undercut(unit)
	unit = Num(unit) or 0
	if unit <= 1 then return 1 end
	return math.floor(unit) - 1
end

-- ------------------------------------------------------------------ bag sync

function WR:ScanBags()
	local items, order = {}, {}
	local maxBag = Num(_G.NUM_BAG_SLOTS) or 4
	local bagSlots, bagCount, seen = 0, 0, 0

	for bag = 0, maxBag + 1 do
		local slots = ContainerSlots(bag)
		bagSlots = bagSlots + slots
		if slots > 0 then bagCount = bagCount + 1 end
		for slot = 1, slots do
			local info = ContainerItem(bag, slot)
			if info then
				seen = seen + 1
				local itemID = Num(info.itemID)
				if itemID then
					local entry = items[itemID]
					if not entry then
						local meta = ItemInfo(itemID) or {}
						entry = {
							itemID = itemID,
							name = meta.name or NameFromLink(info.itemLink) or
								("item:" .. tostring(itemID)),
							link = info.itemLink or meta.link,
							quality = Num(info.quality) or meta.quality or 1,
							count = 0,
							stacks = {},
							bound = info.isBound and true or false,
							vendorUnit = meta.sellPrice,
							maxStack = meta.maxStack or 20,
							bagID = bag,
							slotID = slot,
						}
						items[itemID] = entry
						order[#order + 1] = itemID
					end
					local stackCount = Num(info.stackCount) or 1
					entry.count = entry.count + stackCount
					entry.stacks[#entry.stacks + 1] = stackCount
					if info.isBound then entry.bound = true end
				end
			end
		end
	end

	local list = {}
	for _, itemID in ipairs(order) do
		local entry = items[itemID]
		local market = self:MarketValue(itemID)
		entry.market = market
		entry.post = market and self:Undercut(market) or nil
		entry.totalMarket = market and (market * entry.count) or nil
		entry.sellable = (not entry.bound) and (entry.quality or 0) >= 1
		list[#list + 1] = entry
	end
	table.sort(list, function(a, b)
		local av = a.totalMarket or 0
		local bv = b.totalMarket or 0
		if av ~= bv then return av > bv end
		return tostring(a.name) < tostring(b.name)
	end)

	self.lastBagScan = {
		at = (time and time() or 0), items = list, bagSlots = bagSlots,
		bags = bagCount, itemsSeen = seen,
	}
	return list
end

function WR:BagItems()
	-- Always rescan: ~120 slots is nothing, and a cached scan is what let "no items
	-- found in bags" survive for a whole session on a character with full bags.
	local items = self:ScanBags()
	-- Prices change under the cached scan (an import, a manual price), so the
	-- money side is always derived fresh from the price book.
	for _, entry in ipairs(items) do
		local market = self:MarketValue(entry.itemID)
		entry.market = market
		entry.post = market and self:Undercut(market) or nil
		entry.totalMarket = market and (market * entry.count) or nil
		entry.sellable = (not entry.bound) and (entry.quality or 0) >= 1
	end
	return items
end

-- Suggested posting plan: the stack sizes that match the item's max stack.
function WR:StackPlan(entry)
	local plan = {}
	local remaining = entry.count or 0
	local size = Num(entry.maxStack) or 20
	if size < 1 then size = 1 end
	while remaining > 0 do
		local take = remaining >= size and size or remaining
		plan[#plan + 1] = take
		remaining = remaining - take
		if #plan > 8 then break end
	end
	return plan
end

-- ------------------------------------------------------------------ harvest

-- Auctionator (v357, the same build that ships for Forever) stores prices like this:
--
--   AUCTIONATOR_PRICE_DATABASE = {
--     ["__dbversion"] = 8.3,
--     ["<Realm>"] = {
--       ["12345"] = { m = <last seen minimum buyout>, l = { [day] = price },
--                     h = { [day] = price }, a = { [day] = available } },
--       ...
--     },
--   }
--
-- We read `m` first (their "last seen minimum price"), then the newest day in `h`
-- or `l`. Pet keys ("p:<id>") are skipped: our sell sheet is about bag items.
local function LatestDayPrice(record)
	if type(record) ~= "table" then return nil end
	local best, bestDay = nil, nil
	for _, field in ipairs({ "h", "l" }) do
		local series = record[field]
		if type(series) == "table" then
			for day, price in pairs(series) do
				local dayNumber = tonumber(day)
				local value = Num(price)
				if dayNumber and value and value > 0 then
					if not bestDay or dayNumber > bestDay then
						bestDay, best = dayNumber, value
					end
				end
			end
		end
	end
	return best
end

function WR:ImportAuctionatorDatabase()
	local db = _G.AUCTIONATOR_PRICE_DATABASE
	if type(db) ~= "table" then return 0, "no AUCTIONATOR_PRICE_DATABASE" end

	local imported, realms = 0, {}
	for realm, records in pairs(db) do
		if type(records) == "table" and realm ~= "__dbversion" then
			local count = 0
			for dbKey, record in pairs(records) do
				local key = tostring(dbKey)
				local itemID = tonumber(string.match(key, "^(%d+)$"))
				if itemID then
					local price = Num(type(record) == "table" and record.m or record)
						or LatestDayPrice(record)
					if price and price > 0 and self:SetPrice(itemID, price, "auctionator") then
						count = count + 1
					end
				end
			end
			imported = imported + count
			realms[#realms + 1] = string.format("%s: %d", tostring(realm), count)
		end
	end
	return imported, table.concat(realms, ", ")
end

-- Fallback for other Auctionator builds: walk any table and take itemID -> price.
local PRICE_FIELDS = {
	"mr", "market", "m", "ppu", "price", "buyout", "b", "v", "value",
	"p", "min", "max", "avg", "mean", "last",
}

local function HarvestTable(root, budget)
	local found, visited = {}, 0
	local function looksLikeItem(key)
		return type(key) == "number" and key >= 1 and key <= 400000
	end
	local function priceOf(value)
		if type(value) == "number" then return Num(value) end
		if type(value) ~= "table" then return nil end
		for _, field in ipairs(PRICE_FIELDS) do
			local candidate = Num(value[field])
			if candidate and candidate > 0 then return candidate end
		end
		for _, nested in pairs(value) do
			local candidate = Num(nested)
			if candidate and candidate > 0 then return candidate end
		end
		return nil
	end
	local function walk(node, depth)
		if depth > 6 or visited > 200000 then return end
		for key, value in pairs(node) do
			visited = visited + 1
			if looksLikeItem(key) then
				local price = priceOf(value)
				if price and price >= 1 and price <= 1000000000 then
					if not found[key] or price > found[key] then
						found[key] = price
					end
				end
			elseif type(value) == "table" then
				walk(value, depth + 1)
			end
			if visited > budget then return end
		end
	end
	walk(root, 0)
	return found, visited
end

function WR:ImportPrices()
	local total, detail = self:ImportAuctionatorDatabase()

	-- Older/other builds: harvest whatever else is loaded.
	local harvested, sources = 0, {}
	for _, name in ipairs({ "Auctionator", "AuctionatorDB", "Auctionator_Config" }) do
		local root = _G[name]
		if type(root) == "table" then
			local ok, found = pcall(HarvestTable, root, 400000)
			if ok and type(found) == "table" then
				local count = 0
				for itemID, price in pairs(found) do
					if not self:MarketValue(itemID) and self:SetPrice(itemID, price, "auctionator") then
						count = count + 1
					end
				end
				harvested = harvested + count
				if count > 0 then sources[#sources + 1] = string.format("%s: %d", name, count) end
			end
		end
	end

	local db = self:DB()
	db.pricesImportedAt = time and time() or 0

	if total > 0 or harvested > 0 then
		self:Print(string.format("imported %d prices from Auctionator%s", total + harvested,
			detail and (" (" .. detail .. ")") or ""))
		if harvested > 0 then self:Config("fallback tables: " .. table.concat(sources, ", ")) end
		self:Config(string.format("%d prices in the book", self:PriceCount()))
	else
		self:Print("no Auctionator price data on this client")
		self:Config("AUCTIONATOR_PRICE_DATABASE appears after Auctionator has scanned once")
		self:Config("a disabled addon's saved variables still load if its folder is installed")
	end
	if self:GetTab() == "ah" then self:Refresh() end
	return total + harvested
end

-- ------------------------------------------------------------------ posting

-- The modern client exposes the auction house through C_AuctionHouse, and the
-- sell frame needs its pending post cached when the client asks for confirmation:
--
--   C_AuctionHouse.PostItem(location, duration, quantity, bid, buyout)
--   C_AuctionHouse.PostCommodity(location, duration, quantity, buyout)
--   AuctionHouseFrame.ItemSellFrame:CachePendingPost(...)
--
-- duration is 1 / 2 / 3 for 12 / 24 / 48 hours (the same numbers the default UI
-- uses). We never guess a posting price: no price in the book means no post.

local DURATIONS = { [12] = 1, [24] = 2, [48] = 3 }

function WR:Duration()
	local hours = tonumber(self:DB().durationHours) or 48
	return DURATIONS[hours] or 3, hours
end

function WR:SetDurationHours(hours)
	hours = tonumber(hours)
	if not hours or not DURATIONS[hours] then
		self:Print("duration must be 12, 24 or 48 hours")
		return false
	end
	self:DB().durationHours = hours
	self:Print("auction duration set to " .. hours .. " hours")
	return true
end

-- What we actually know about one item: the number, where it came from, how many are
-- listed and how old it is. This is the "is my price real?" view, on /wr price.
function WR:PriceReport(argument)
	local itemID = tonumber(argument)
	if not itemID and type(argument) == "string" then
		itemID = tonumber(string.match(argument, "item:(%d+)"))
	end
	if not itemID then
		self:Print("usage: /wr price <itemID | shift-click a link>")
		self:Config("the tooltip shows the same numbers on every item you hover")
		return false
	end
	local meta = self:ItemInfo(itemID) or {}
	local name = meta.name or ("item:" .. tostring(itemID))
	local entry = self:PriceEntry(itemID)
	self:Print(GOLD .. tostring(name) .. "|r  " .. GREY .. "(" .. tostring(itemID) .. ")|r")
	if entry and entry.value then
		self:Config("auction: " .. self:Money(entry.value) .. "  " .. GREY ..
			"(" .. tostring(entry.source or "?") .. ")" .. "|r")
		if entry.qty and entry.qty > 0 then
			self:Config(string.format("%d on the auction house · %d listings", entry.qty,
				tonumber(entry.listings) or 0))
		end
		if entry.seen and _G.time then
			local age = math.max(0, time() - entry.seen)
			self:Config("scanned " .. (age < 60 and "just now" or (math.floor(age / 60) .. "m ago")))
		end
	else
		self:Config("auction: " .. GREY .. "nothing yet — /wr scan or /wr ah import|r")
	end
	if meta.sellPrice and meta.sellPrice > 0 then
		self:Config("vendor: " .. self:Money(meta.sellPrice))
	end
	local bags
	if self.FindBagItem then bags = self:FindBagItem(itemID) end
	if bags then
		self:Config(string.format("in your bags: %d", tonumber(bags.count) or 0))
	end
	return true
end

function WR:PriceText(copper)
	if not copper then return "?" end
	return self:Money(copper)
end

local function AuctionAPI()
	local api = _G.C_AuctionHouse
	if type(api) ~= "table" then return nil end
	return api
end

function WR:ItemLocation(bagID, slotID)
	local ok, location = pcall(function()
		if _G.ItemLocation and _G.ItemLocation.CreateFromBagAndSlot then
			return _G.ItemLocation:CreateFromBagAndSlot(bagID, slotID)
		end
		local api = AuctionAPI()
		if api and api.CreateItemLocationFromBagSlot then
			return api.CreateItemLocationFromBagSlot(bagID, slotID)
		end
	end)
	if ok and location then return location end
	return nil
end

-- Commodities (stackable trade goods) use PostCommodity; gear uses PostItem.
function WR:IsCommodity(location)
	local api = AuctionAPI()
	if not api then return false end
	if api.GetItemCommodityStatus and location then
		local ok, status = pcall(api.GetItemCommodityStatus, location)
		if ok and type(status) == "number" then
			local enum = _G.Enum and _G.Enum.AuctionHouseCommodityStatus
			if enum and enum.Commodity then
				return status == enum.Commodity
			end
		end
	end
	if api.GetItemKeyInfo and location then
		local ok, info = pcall(function()
			local key = api.GetItemKeyFromItem and api.GetItemKeyFromItem(location)
			return key and api.GetItemKeyInfo(key)
		end)
		if ok and type(info) == "table" and info.isCommodity then return true end
	end
	return false
end

function WR:FindBagItem(itemID)
	for _, entry in ipairs(self:BagItems()) do
		if entry.itemID == itemID then return entry end
	end
	return nil
end

-- Post one stack. Returns true on success, false plus a reason otherwise.
function WR:PostStack(entry, size, buyout)
	local api = AuctionAPI()
	if not api then
		return false, "no auction house API (C_AuctionHouse missing)"
	end
	local location = self:ItemLocation(entry.bagID, entry.slotID)
	if not location then
		return false, "could not refer to the bag slot (ItemLocation missing)"
	end
	local duration, hours = self:Duration()
	local commodity = self:IsCommodity(location)

	local ok, result, err
	if commodity then
		if not api.PostCommodity then
			return false, "PostCommodity missing; cannot post commodities"
		end
		ok, result = pcall(api.PostCommodity, location, duration, size, buyout)
	else
		if not api.PostItem then
			return false, "PostItem missing; cannot post items"
		end
		ok, result = pcall(api.PostItem, location, duration, size, nil, buyout)
	end
	if not ok then
		return false, tostring(result)
	end
	if result == nil or result == false then
		return false, "the client refused the post (returned false)"
	end

	-- The 9.2.7+ client asks the sell frame to confirm; cache the pending post.
	local frame = _G.AuctionHouseFrame
	if frame then
		local sellFrame = commodity and frame.CommoditiesSellFrame or frame.ItemSellFrame
		if sellFrame and sellFrame.CachePendingPost then
			if commodity then
				pcall(sellFrame.CachePendingPost, sellFrame, location, duration, size, buyout)
			else
				pcall(sellFrame.CachePendingPost, sellFrame, location, duration, size, nil, buyout)
			end
		end
	end
	return true, string.format("%s: %dx%d at %s (%dh)", tostring(entry.name), size, size,
		self:PriceText(buyout), hours)
end

-- Post every stack the shelf says to post, one call per stack.
function WR:PostItem(itemID, allStacks)
	local entry = self:FindBagItem(itemID)
	if not entry then
		self:Print("that item is not in your bags")
		return 0
	end
	if entry.bound then
		self:Print(entry.name .. " is bound: it cannot be auctioned")
		return 0
	end
	if not entry.post then
		self:Print(entry.name .. ": no price — /wr ah import, or /wr ah price " ..
			tostring(itemID) .. " <gold>")
		return 0
	end

	local plan = self:StackPlan(entry)
	local posted = 0
	local limit = allStacks and #plan or 1
	for index = 1, limit do
		local size = plan[index]
		local ok, message = self:PostStack(entry, size, entry.post * size)
		if ok then
			posted = posted + 1
			self:Config(GREEN .. "posted|r " .. tostring(message))
		else
			self:Config(RED .. "not posted:|r " .. tostring(message))
			break
		end
	end
	self:Print(string.format("%d of %d stacks posted for %s", posted, #plan, tostring(entry.name)))
	if posted > 0 then
		self.lastBagScan = nil
		self:ScanBags()
		self:Refresh()
	end
	return posted
end

-- Post the first stack of every sellable, priced item in the bag.
function WR:PostBag()
	local posted, skipped = 0, 0
	for _, entry in ipairs(self:BagItems()) do
		if entry.sellable and entry.post then
			if self:PostItem(entry.itemID, false) > 0 then
				posted = posted + 1
			else
				skipped = skipped + 1
			end
		end
	end
	self:Print(string.format("%d items posted, %d skipped", posted, skipped))
	return posted
end

function WR:PreparePost(itemID)
	local entry = self:FindBagItem(itemID)
	if not entry then
		self:Print("that item is not in your bags any more")
		return false
	end
	if not entry.post then
		self:Print(entry.name .. ": no price yet — /wr ah import, or set one with " ..
			"/wr ah price " .. tostring(itemID) .. " <gold>")
		return false
	end
	local plan = self:StackPlan(entry)
	self:Print("|cffffd200post plan|r " .. tostring(entry.name) ..
		" (" .. tostring(entry.count) .. " in bags)")
	for index, size in ipairs(plan) do
		self:Config(string.format("  stack %d: %dx%d  buyout %s", index, size, size,
			self:PriceText(entry.post * size)))
	end
	self:Config(string.format("  market %s each · undercut %s each · %d hours",
		self:PriceText(entry.market), self:PriceText(entry.post), select(2, self:Duration())))
	self:Config(GREY .. "bar: Post posts the first stack · /wr ah postall " ..
		tostring(itemID) .. " posts every stack|r")
	return true
end

-- What the client actually exposes right now — the answer decides how far the
-- automation can go. Paste this into chat when reporting back.
function WR:AhProbe()
	self:Print("|cffffd200auction house probe|r")
	local api = _G.C_AuctionHouse
	self:Config(string.format("C_AuctionHouse          %s", type(api)))
	if type(api) == "table" then
		for _, name in ipairs({ "PostItem", "PostCommodity", "SendSearchQuery",
			"SendBrowseQuery", "GetItemCommodityStatus", "GetItemKeyFromItem",
			"PlaceBid", "StartCommoditiesPurchase", "GetAvailablePostCount" }) do
			self:Config(string.format("  %-26s %s", name, type(api[name])))
		end
	end
	self:Config(string.format("ItemLocation            %s", type(_G.ItemLocation)))
	local frame = _G.AuctionHouseFrame
	self:Config(string.format("AuctionHouseFrame       %s", type(frame)))
	if type(frame) == "table" then
		local sell = frame.ItemSellFrame
		local commodity = frame.CommoditiesSellFrame
		self:Config(string.format("  ItemSellFrame         %s", type(sell)))
		self:Config(string.format("  CommoditiesSellFrame  %s", type(commodity)))
		if type(sell) == "table" then
			self:Config(string.format("  CachePendingPost      %s", type(sell.CachePendingPost)))
		end
	end
	local priceDB = _G.AUCTIONATOR_PRICE_DATABASE
	self:Config(string.format("Auctionator price DB    %s", type(priceDB)))
	if type(priceDB) == "table" then
		local realms, records = 0, 0
		for realm, realmData in pairs(priceDB) do
			if type(realmData) == "table" and realm ~= "__dbversion" then
				realms = realms + 1
				for _ in pairs(realmData) do records = records + 1 end
			end
		end
		self:Config(string.format("  %d realm(s), %d price records", realms, records))
	end
	self:Config(string.format("prices in our book: %d", self:PriceCount()))
end

function WR:ChatAuction()
	local items = self:BagItems()
	local priced, total = 0, 0
	for _, item in ipairs(items) do
		if item.sellable and item.totalMarket then
			priced = priced + 1
			total = total + item.totalMarket
		end
	end
	self:Print(string.format("|cffffd200auction|r %d item kinds in bags · %d priced · %s market value",
		#items, priced, self:PriceText(total)))
	self:Config(string.format("%d prices known · %d hour auctions · /wr ah import · /wr ah probe",
		self:PriceCount(), select(2, self:Duration())))
	local shown = 0
	for _, item in ipairs(items) do
		if item.sellable and item.totalMarket then
			shown = shown + 1
			if shown > 8 then break end
			self:Config(string.format("%s x%d — %s each, %s total", item.name, item.count,
				self:PriceText(item.market), self:PriceText(item.totalMarket)))
		end
	end
end

-- Rows for the Auction tab, so the panel stays a dumb renderer.
-- ------------------------------------------------------------------ shopping

-- Where an item can be worn, so a candidate can be compared with what is on the
-- character right now.
-- One slot name per equip location, so a filter can say "Helm" and mean exactly that.
local SLOT_NAME_BY_EQUIP = {
	INVTYPE_HEAD = "Helm", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulder",
	INVTYPE_BODY = "Shirt", INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest",
	INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet",
	INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands", INVTYPE_FINGER = "Ring",
	INVTYPE_TRINKET = "Trinket", INVTYPE_CLOAK = "Back", INVTYPE_SHIELD = "Off-hand",
	INVTYPE_HOLDABLE = "Off-hand", INVTYPE_WEAPONMAINHAND = "Weapon",
	INVTYPE_WEAPONOFFHAND = "Weapon", INVTYPE_WEAPON = "Weapon",
	INVTYPE_2HWEAPON = "Weapon", INVTYPE_STAFF = "Weapon", INVTYPE_RANGED = "Ranged",
	INVTYPE_RANGEDRIGHT = "Ranged", INVTYPE_THROWN = "Ranged", INVTYPE_RELIC = "Ranged",
}

-- The quality ladder in the client's own numbering (0 is grey Poor, 1 is white Common,
-- 2 green Uncommon, 3 blue Rare, 4 purple Epic) with the names players use.
local QUALITY_NAME = { [0] = "Poor", [1] = "Common", [2] = "Uncommon", [3] = "Rare",
	[4] = "Epic", [5] = "Legendary" }
WR.QUALITY_NAME = QUALITY_NAME

-- Filter chips: "All" clears the filter, the rest pick exactly one thing.
local QUALITY_FILTERS = { "All", "Common", "Uncommon", "Rare", "Epic" }
local CATEGORY_FILTERS = { "All", "Armor", "Weapon", "Helm", "Shoulder", "Chest", "Hands",
	"Waist", "Legs", "Feet", "Wrist", "Back", "Neck", "Ring", "Trinket", "Off-hand" }
WR.QUALITY_FILTERS = QUALITY_FILTERS
WR.CATEGORY_FILTERS = CATEGORY_FILTERS

-- What is on the shopping list right now: a quality, a category, or both. Kept in the
-- saved variables so the list a player tuned is still tuned after a reload.
function WR:ShopFilters()
	local db = self:DB()
	local filters = db and db.shopFilters
	if type(filters) ~= "table" then
		filters = { quality = nil, category = nil }
		if db then db.shopFilters = filters end
	end
	return filters
end

function WR:ShopFilterSummary()
	local filters = self:ShopFilters()
	local parts = {}
	if filters.quality ~= nil then
		parts[#parts + 1] = QUALITY_NAME[filters.quality] or ("quality " .. tostring(filters.quality))
	end
	if filters.category ~= nil then parts[#parts + 1] = filters.category end
	if #parts == 0 then return "All" end
	return table.concat(parts, " · ")
end

-- kind is "quality" or "category"; a nil/absent value clears that filter, and clicking the
-- chip that is already on clears it too — one click on, one click off.
function WR:SetShopFilter(kind, value)
	local filters = self:ShopFilters()
	if kind ~= "quality" and kind ~= "category" then return false end
	if value == nil or filters[kind] == value then
		filters[kind] = nil
	else
		filters[kind] = value
	end
	self.shopCache = nil
	if self.Refresh and _G.WarRoomFrame and _G.WarRoomFrame:IsShown() then self:Refresh() end
	return true
end

function WR:ShopFilterActive()
	local filters = self:ShopFilters()
	return filters.quality ~= nil or filters.category ~= nil
end

-- Which chip lights up for a row: the slot name, and the broad bucket it belongs to.
local function CategoryOf(meta)
	if not meta then return nil end
	local slotName = meta.equipLoc and SLOT_NAME_BY_EQUIP[meta.equipLoc] or nil
	local bucket = meta.class
	return slotName, bucket
end

local SLOT_BY_EQUIP = {
	INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4,
	INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7,
	INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11,
	INVTYPE_TRINKET = 13, INVTYPE_CLOAK = 15, INVTYPE_WEAPONMAINHAND = 16,
	INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_SHIELD = 17,
	INVTYPE_WEAPONOFFHAND = 17, INVTYPE_HOLDABLE = 17,
	INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18,
}

-- What a character can actually wear, worked out from class + level instead of being
-- hard-coded to one alt. Armour is the *best* tier available right now.
-- Mail is NOT a high-level tier: warriors, paladins, hunters and shaman wear it from
-- level 1 (a level 27 warrior wears mail, not leather). The only level gate on armour
-- in this game is plate at 40.
local ARMOR_TIERS = { "Cloth", "Leather", "Mail", "Plate" }
local ARMOR_BEST = {
	WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 3, DRUID = 2,
	PRIEST = 1, MAGE = 1, WARLOCK = 1,
}
local PLATE_LEVEL = 40

-- Weapons a dual-wielding fury warrior can hold. Two-handers and staves are out: on
-- this server two-handed fury does not exist, so listing them is noise.
local ONE_HANDED = {
	["One-Handed Axes"] = true, ["One-Handed Maces"] = true, ["One-Handed Swords"] = true,
	["Daggers"] = true, ["Fist Weapons"] = true,
}
local CLASS_OPTIONS = {
	{ token = "WARRIOR", label = "Warrior" }, { token = "MAGE", label = "Mage" },
	{ token = "PALADIN", label = "Paladin" }, { token = "HUNTER", label = "Hunter" },
	{ token = "ROGUE", label = "Rogue" }, { token = "PRIEST", label = "Priest" },
	{ token = "SHAMAN", label = "Shaman" }, { token = "WARLOCK", label = "Warlock" },
	{ token = "DRUID", label = "Druid" },
}
local TALENT_OPTIONS = {
	WARRIOR = { "Arms", "Fury", "Protection" },
	MAGE = { "Arcane", "Fire", "Frost" },
	PALADIN = { "Holy", "Protection", "Retribution" },
	HUNTER = { "Beast Mastery", "Marksmanship", "Survival" },
	ROGUE = { "Assassination", "Combat", "Subtlety" },
	PRIEST = { "Discipline", "Holy", "Shadow" },
	SHAMAN = { "Elemental", "Enhancement", "Restoration" },
	WARLOCK = { "Affliction", "Demonology", "Destruction" },
	DRUID = { "Balance", "Feral", "Restoration" },
}
WR.CLASS_OPTIONS = CLASS_OPTIONS
WR.TALENT_OPTIONS = TALENT_OPTIONS

local function IsKnownClass(token)
	for _, option in ipairs(CLASS_OPTIONS) do
		if option.token == token then return true end
	end
	return false
end

local function CurrentShopProfile(db)
	db.shopProfiles = type(db.shopProfiles) == "table" and db.shopProfiles or {}
	local character = db.character or {}
	local realm
	if _G.GetRealmName then
		local ok, value = pcall(_G.GetRealmName)
		if ok and type(value) == "string" then realm = value end
	end
	local key = tostring(character.name or "current") .. "@" .. tostring(realm or "realm")
	db.shopProfiles[key] = type(db.shopProfiles[key]) == "table" and db.shopProfiles[key] or {}
	return db.shopProfiles[key]
end

function WR:RecommendationClass()
	local db = self:DB()
	local profile = CurrentShopProfile(db)
	local selected = profile.class
	if IsKnownClass(selected) then return selected end
	local character = db and db.character or {}
	if IsKnownClass(character.class) then return character.class end
	if _G.UnitClass then
		local ok, _, token = pcall(UnitClass, "player")
		if ok and IsKnownClass(token) then return token end
	end
	-- Do not silently assume Warrior: an unknown or not-yet-loaded character profile
	-- must not receive recommendations for gear their actual class cannot equip.
	return "UNKNOWN"
end

function WR:RecommendationSpec()
	local token = self:RecommendationClass()
	local db = self:DB()
	local profile = CurrentShopProfile(db)
	local selected = profile.spec
	local options = TALENT_OPTIONS[token] or {}
	for _, name in ipairs(options) do if name == selected then return name end end
	local character = db and db.character or {}
	if token == character.class and type(character.spec) == "string" then
		for _, name in ipairs(options) do if name == character.spec then return name end end
	end
	return options[1]
end

function WR:SetRecommendationClass(token)
	if not IsKnownClass(token) then return false end
	local previousClass, previousSpec = self:RecommendationClass(), self:RecommendationSpec()
	local profile = CurrentShopProfile(self:DB())
	profile.class = token
	if token == previousClass then
		profile.spec = previousSpec
	else
		profile.spec = (TALENT_OPTIONS[token] or {})[1]
	end
	self.gearProfile, self.shopCache = nil, nil
	if self.Refresh and _G.WarRoomFrame and _G.WarRoomFrame:IsShown() then self:Refresh() end
	return true
end

function WR:SetRecommendationSpec(spec)
	local token = self:RecommendationClass()
	for _, name in ipairs(TALENT_OPTIONS[token] or {}) do
		if name == spec then
			local profile = CurrentShopProfile(self:DB())
			profile.class, profile.spec = token, spec
			self.gearProfile, self.shopCache = nil, nil
			if self.Refresh and _G.WarRoomFrame and _G.WarRoomFrame:IsShown() then self:Refresh() end
			return true
		end
	end
	return false
end

function WR:ClassToken()
	return self:RecommendationClass()
end

function WR:SpecName()
	return self:RecommendationSpec()
end

-- Class weapon proficiencies keep the automatic recommendations equippable; spec-specific
-- styles narrow dual wielding where that choice changes the practical weapon set.
local WEAPONS_BY_CLASS = {
	WARRIOR = { ["One-Handed Axes"] = true, ["One-Handed Maces"] = true,
		["One-Handed Swords"] = true, ["Two-Handed Axes"] = true, ["Two-Handed Maces"] = true,
		["Two-Handed Swords"] = true, ["Polearms"] = true, ["Staves"] = true,
		["Daggers"] = true, ["Fist Weapons"] = true, ["Bows"] = true, ["Guns"] = true,
		["Crossbows"] = true, ["Thrown"] = true },
	PALADIN = { ["One-Handed Axes"] = true, ["One-Handed Maces"] = true,
		["One-Handed Swords"] = true, ["Two-Handed Axes"] = true, ["Two-Handed Maces"] = true,
		["Two-Handed Swords"] = true, ["Polearms"] = true },
	HUNTER = { ["One-Handed Axes"] = true, ["One-Handed Swords"] = true,
		["Two-Handed Axes"] = true, ["Two-Handed Swords"] = true, ["Polearms"] = true,
		["Staves"] = true, ["Daggers"] = true, ["Fist Weapons"] = true,
		["Bows"] = true, ["Guns"] = true, ["Crossbows"] = true, ["Thrown"] = true },
	ROGUE = { ["One-Handed Maces"] = true,
		["One-Handed Swords"] = true, ["Daggers"] = true, ["Fist Weapons"] = true,
		["Bows"] = true, ["Guns"] = true, ["Crossbows"] = true, ["Thrown"] = true },
	PRIEST = { ["One-Handed Maces"] = true, ["Staves"] = true, ["Daggers"] = true, ["Wands"] = true },
	SHAMAN = { ["One-Handed Axes"] = true, ["One-Handed Maces"] = true,
		["Two-Handed Axes"] = true, ["Two-Handed Maces"] = true, ["Staves"] = true,
		["Daggers"] = true, ["Fist Weapons"] = true },
	MAGE = { ["One-Handed Swords"] = true, ["Staves"] = true, ["Daggers"] = true, ["Wands"] = true },
	WARLOCK = { ["One-Handed Swords"] = true, ["Staves"] = true, ["Daggers"] = true, ["Wands"] = true },
	DRUID = { ["One-Handed Maces"] = true, ["Two-Handed Maces"] = true,
		["Staves"] = true, ["Daggers"] = true, ["Fist Weapons"] = true, ["Polearms"] = true },
}
local SHIELD_CLASSES = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local SPEC_WEAPON_PREFERENCE = {
	WARRIOR = {
		Arms = { ["Two-Handed Axes"] = 2, ["Two-Handed Maces"] = 2, ["Two-Handed Swords"] = 2, ["Polearms"] = 2 },
		Fury = { ["One-Handed Axes"] = 2, ["One-Handed Maces"] = 2, ["One-Handed Swords"] = 2, ["Daggers"] = 2, ["Fist Weapons"] = 2 },
		Protection = { ["One-Handed Axes"] = 2, ["One-Handed Maces"] = 2, ["One-Handed Swords"] = 2 },
	},
	PALADIN = { Retribution = { ["Two-Handed Axes"] = 2, ["Two-Handed Maces"] = 2,
		["Two-Handed Swords"] = 2, ["Polearms"] = 2 }, Protection = { ["One-Handed Axes"] = 2,
		["One-Handed Maces"] = 2, ["One-Handed Swords"] = 2 } },
	ROGUE = {
		Assassination = { ["Daggers"] = 2 }, Subtlety = { ["Daggers"] = 2 },
		Combat = { ["One-Handed Maces"] = 2, ["One-Handed Swords"] = 2, ["Fist Weapons"] = 2 },
	},
	HUNTER = {
		["Beast Mastery"] = { Bows = 2, Guns = 2, Crossbows = 2 },
		Marksmanship = { Bows = 2, Guns = 2, Crossbows = 2 },
		Survival = { Bows = 2, Guns = 2, Crossbows = 2 },
	},
	SHAMAN = {
		Enhancement = { ["One-Handed Axes"] = 2, ["One-Handed Maces"] = 2,
			["Two-Handed Axes"] = 2, ["Two-Handed Maces"] = 2 },
		Elemental = { Staves = 2, ["One-Handed Maces"] = 2 },
		Restoration = { Staves = 2, ["One-Handed Maces"] = 2 },
	},
	DRUID = {
		Feral = { Staves = 2, ["Two-Handed Maces"] = 2, Polearms = 2 },
		Balance = { Staves = 2 }, Restoration = { Staves = 2 },
	},
}

function WR:DualWield()
	local token, spec = self:ClassToken(), tostring(self:SpecName() or ""):lower()
	if token == "ROGUE" then return true end
	return token == "WARRIOR" and (spec:find("fury") ~= nil or spec:find("dual") ~= nil)
end

local function GearProfileFor(token, level, spec, dual)
	level = tonumber(level) or 0
	local best = ARMOR_BEST[token] or 0
	if best == 4 and level < PLATE_LEVEL then best = 3 end
	local armor = ARMOR_TIERS[best] or "Cloth"
	local weapons = {}
	for weapon, allowed in pairs(WEAPONS_BY_CLASS[token] or {}) do
		if allowed and (not dual or ONE_HANDED[weapon]) then weapons[weapon] = true end
	end
	local weaponPreference = ((SPEC_WEAPON_PREFERENCE[token] or {})[spec or ""]) or {}
	return {
		class = token, spec = spec, level = level, dual = dual and true or false,
		armor = armor, armorOk = { [armor] = true }, weapons = weapons,
		weaponPreference = weaponPreference,
		protection = tostring(spec or ""):lower() == "protection",
		-- Keep the auction shortlist build-focused: only a Protection profile gets
		-- shield/off-hand armour recommendations, even when the class can equip one.
		shield = SHIELD_CLASSES[token] and tostring(spec or ""):lower() == "protection" or false,
	}
end

function WR:GearProfile()
	local token, spec = self:ClassToken(), self:SpecName()
	local level, dual = self:Level() or 0, self:DualWield()
	local key = table.concat({ tostring(token), tostring(spec), tostring(level), tostring(dual) }, ":")
	if self.gearProfile and self.gearProfile.key == key then return self.gearProfile end
	local profile = GearProfileFor(token, level, spec, dual)
	profile.key = key
	self.gearProfile = profile
	return profile
end

local function EquippedInfo(slot)
	if not slot then return nil end
	-- the live client is asked first; the character scan answers when the client hides
	-- a slot (the paper doll can be empty while everything is actually worn)
	if WR and WR.Equipped then return WR:Equipped(slot) end
	if not _G.GetInventoryItemLink then return nil end
	local ok, link = pcall(GetInventoryItemLink, "player", slot)
	if not ok or type(link) ~= "string" then return nil end
	local itemID = tonumber(string.match(link, "item:(%d+)"))
	local meta = itemID and ItemInfo(itemID)
	return { itemID = itemID, link = link, name = meta and meta.name or nil,
		iLevel = meta and meta.iLevel or nil }
end

local function EquippedLevel(slot)
	local info = EquippedInfo(slot)
	return info and info.iLevel or nil
end

-- Grey (Poor, 0) and white (Common, 1) gear is what questing hands out. From level 15
-- on, a shopping list that includes it is noise: the point is the upgrade you cannot
-- find in the world.
local STARTER_LEVEL = 15
local STARTER_QUALITY = 1
WR.STARTER_LEVEL = STARTER_LEVEL

-- The armour slots that actually have a cloth/leather/mail/plate tier. Everything else
-- class "Armor" — neck, ring, trinket, cloak — is wearable by anyone.
local BODY_SLOTS = { [1] = true, [3] = true, [5] = true, [6] = true, [7] = true, [8] = true,
	[9] = true, [10] = true }
WR.BODY_SLOTS = BODY_SLOTS

-- Every priced upgrade this character could use right now. Cached, because the filters
-- are applied on top of this list: switching a quality chip never re-reads the book.
local function ShopCandidates(self)
	local level = self:Level() or 0
	local profile = self:GearProfile()
	local db = self:DB()
	local book = db.prices
	local scan = db.lastScan
	local key = tostring(scan and scan.at or 0) .. ":" .. tostring(level) .. ":" ..
		tostring(profile.key)
	if self.shopCache and self.shopCache.key == key and self.shopCache.candidates then
		return self.shopCache.candidates
	end

	local candidates = {}
	for itemID, entry in pairs(book) do
		if type(entry) == "table" and type(entry.value) == "number" then
			local meta = ItemInfo(itemID)
			local equipLoc = meta and meta.equipLoc or nil
			local slot = equipLoc and SLOT_BY_EQUIP[equipLoc] or nil
			if slot and meta then
				local subclass = meta.subclass or ""
				local usable = false
				if meta.class == "Weapon" then
					usable = profile.weapons and profile.weapons[subclass] and true or false
				elseif meta.class == "Armor" or meta.class == "Shields" then
					-- only the body pieces have an armour tier: a ring, a neck, a trinket or
					-- a cloak is class "Armor" too, and any class may wear it. Shields and
					-- off-hand frills are ALSO class "Armor" in the client's data (subclass
					-- "Shields"), which is how a fury warrior was being offered shields.
					if meta.class == "Shields" or subclass == "Shields" or
						equipLoc == "INVTYPE_SHIELD" or equipLoc == "INVTYPE_HOLDABLE" then
						usable = profile.shield and true or false
					elseif BODY_SLOTS[slot] then
						usable = profile.armorOk[subclass] and true or false
					else
						usable = true
					end
				end
				-- Poor and Common gear is starter kit: from level 15 on it is never the
				-- upgrade worth walking to the auction house for.
				local quality = Num(meta.quality) or 1
				if level >= STARTER_LEVEL and quality <= STARTER_QUALITY then usable = false end
				local required = meta.reqLevel or 0
				if usable and required >= level - 2 and required <= level + 2 then
					-- a dual wielder compares a WEAPON against the weaker hand: that is the
					-- hand an upgrade would actually replace. Armour compares to its slot.
					local worn, current
					if meta.class == "Weapon" and profile.dual and (slot == 16 or slot == 17) then
						local main = EquippedLevel(16) or 0
						local off = EquippedLevel(17) or 0
						if main <= off then
							worn, current = EquippedInfo(16), main
						else
							worn, current = EquippedInfo(17), off
						end
					else
						worn, current = EquippedInfo(slot), EquippedLevel(slot) or 0
					end
					local gain = (meta.iLevel or 0) - (current or 0)
					if gain > 0 then
						local slotName = SLOT_NAME_BY_EQUIP[equipLoc] or meta.class
						candidates[#candidates + 1] = {
							itemID = itemID, meta = meta, price = entry.value,
							gain = gain, slot = slot, current = current or 0,
							worn = worn, link = meta.link,
							slotName = slotName, bucket = meta.class,
							buildFit = profile.weaponPreference[subclass] or 0,
						}
					end
				end
			end
		end
	end

	self.shopCache = { key = key, candidates = candidates }
	return candidates
end

local function MatchesFilters(candidate, filters)
	if filters.quality ~= nil and (candidate.meta.quality or 0) ~= filters.quality then
		return false
	end
	local want = filters.category
	if want == nil then return true end
	if want == "Armor" then return candidate.bucket == "Armor" end
	if want == "Weapon" then
		return candidate.bucket == "Weapon" or candidate.bucket == "Shields"
	end
	return candidate.slotName == want
end

-- How many upgrades a chip would leave on the list, with the *other* filter as it is.
-- Used for the chip tooltips: knowing "Rare · 4" before clicking beats clicking blind.
function WR:ShopMatchCount(kind, value)
	if type(kind) ~= "string" then return 0 end
	local filters = self:ShopFilters()
	local probe = { quality = filters.quality, category = filters.category }
	probe[kind] = value
	local candidates = ShopCandidates(self)
	local count = 0
	for _, candidate in ipairs(candidates) do
		if MatchesFilters(candidate, probe) then count = count + 1 end
	end
	return count
end

-- What to buy: gear from the scan that is within two levels of the player, that this
-- character can actually wear, and that beats what is equipped. Without a filter the
-- list is ranked by item level gained per copper; with a quality or category chip on, it
-- is ordered by price instead, cheapest first — that is what the chip is for.
function WR:ShoppingRows()
	local rows = {}
	local level = self:Level() or 0
	local profile = self:GearProfile()
	local db = self:DB()
	local book = db.prices
	local filters = self:ShopFilters()
	local classLabel = profile.class:gsub("^%l", string.upper):lower()
	classLabel = classLabel:gsub("^%l", string.upper)
	local specLabel = profile.spec or ""
	local activeFilter = (filters.quality ~= nil or filters.category ~= nil) and
		(" · filter " .. self:ShopFilterSummary()) or ""

	rows[#rows + 1] = {
		title = GOLD .. "Gear picks · level " .. tostring(level) .. " · " ..
			classLabel .. (specLabel ~= "" and (" / " .. specLabel) or "") .. "|r",
		detail = GREY .. "BIS = highest item-level upgrade per slot from your AH scan (not a stat sim); Affordable = cheapest positive upgrade. Filters apply to both" .. activeFilter .. ".|r",
		kind = "info",
	}
	if type(book) ~= "table" or not next(book) then
		rows[#rows + 1] = { title = RED .. "No auction prices scanned yet|r",
			detail = GREY .. "Open the Auction House and use Scan AH. Shopping reads the saved scan automatically; no item-info copying needed.|r",
			kind = "info" }
		return rows
	end

	local candidates, matched = ShopCandidates(self), {}
	for _, candidate in ipairs(candidates) do
		if MatchesFilters(candidate, filters) then matched[#matched + 1] = candidate end
	end

	local function buildPicks(affordable)
		local bestBySlot = {}
		for _, candidate in ipairs(matched) do
			local key = tostring(candidate.slotName or candidate.slot)
			local current = bestBySlot[key]
			local wins
			if not current then
				wins = true
			elseif affordable then
				wins = candidate.price < current.price or
					(candidate.price == current.price and candidate.buildFit > current.buildFit) or
					(candidate.price == current.price and candidate.buildFit == current.buildFit and
						candidate.gain > current.gain) or
					(candidate.price == current.price and candidate.buildFit == current.buildFit and
						candidate.gain == current.gain and tostring(candidate.meta.name) < tostring(current.meta.name))
			else
				wins = candidate.buildFit > current.buildFit or
					(candidate.buildFit == current.buildFit and candidate.gain > current.gain) or
					(candidate.buildFit == current.buildFit and candidate.gain == current.gain and
						candidate.price < current.price) or
					(candidate.buildFit == current.buildFit and candidate.gain == current.gain and
						candidate.price == current.price and tostring(candidate.meta.name) < tostring(current.meta.name))
			end
			if wins then bestBySlot[key] = candidate end
		end
		local picks = {}
		for _, candidate in pairs(bestBySlot) do picks[#picks + 1] = candidate end
		table.sort(picks, function(a, b)
			if a.slot ~= b.slot then return a.slot < b.slot end
			return tostring(a.meta.name) < tostring(b.meta.name)
		end)
		return picks
	end

	local function appendSection(title, detail, picks, affordable)
		rows[#rows + 1] = { title = GOLD .. title .. "|r",
			detail = GREY .. detail .. "|r", kind = "info" }
		if #picks == 0 then
			local reason = (filters.category ~= nil or filters.quality ~= nil) and
				(self:ShopFilterSummary() .. " filter") or "No priced positive upgrade in this level window"
			rows[#rows + 1] = { title = GREY .. "No matching upgrades|r",
				detail = GREY .. reason .. "|r", kind = "info" }
			return
		end
		for _, candidate in ipairs(picks) do
			local meta = candidate.meta
			local color = QUALITY[meta.quality or 1] or WHITE
			local worn = candidate.worn
			local wornText
			if worn and worn.name then
				wornText = "replaces " .. tostring(worn.name) ..
					(worn.iLevel and (" · iLvl " .. tostring(worn.iLevel)) or "")
			elseif candidate.slot == 16 or candidate.slot == 17 or candidate.slot == 18 then
				wornText = "empty weapon slot"
			else
				wornText = "empty slot"
			end
			local detail = string.format("%s · +%d item level · %s · req %s",
				self:PriceText(candidate.price), candidate.gain, wornText,
				tostring(meta.reqLevel or 0))
			rows[#rows + 1] = {
				title = color .. tostring(meta.name or ("item:" .. tostring(candidate.itemID))) .. "|r " ..
					GREY .. tostring(candidate.slotName or "") .. " · L" ..
					tostring(meta.reqLevel or 0) .. "|r",
				detail = GREY .. detail .. "|r",
				kind = "shopping", itemID = candidate.itemID,
				icon = meta.texture, link = meta.link, gain = candidate.gain,
				price = candidate.price, quality = meta.quality or 0,
				category = candidate.slotName, recommendation = affordable and "affordable" or "bis",
			}
		end
	end

	local bis = buildPicks(false)
	local affordable = buildPicks(true)
	local summary = (filters.quality ~= nil or filters.category ~= nil) and
		(" · filter " .. self:ShopFilterSummary()) or ""
	appendSection("BIS · best available by slot" .. (summary or ""),
		"Highest item-level gain among priced upgrades in your current level ±2 window.", bis, false)
	appendSection("Affordable · budget-friendly" .. (summary or ""),
		"Cheapest priced item that improves the slot; one pick per slot.", affordable, true)
	return rows
end

function WR:AuctionRows()
	local rows = {}
	self:ScanBags()
	local items = self:BagItems()
	local priced, total, unpriced = 0, 0, 0
	for _, item in ipairs(items) do
		if item.sellable then
			if item.totalMarket then
				priced = priced + 1
				total = total + item.totalMarket
			else
				unpriced = unpriced + 1
			end
		end
	end

	rows[#rows + 1] = {
		title = GOLD .. "Auction scan|r " .. GREY .. tostring(self:ScanStatus()) .. "|r",
		detail = GREY .. "bar: Scan pages the whole auction house into the price book|r",
		kind = "info",
	}
	local bagScan = self.lastBagScan or {}
	rows[#rows + 1] = {
		title = GOLD .. "Bag sync|r " .. GREY .. tostring(#items) .. " kinds · " ..
			tostring(priced) .. " priced · " .. tostring(unpriced) .. " unpriced|r",
		detail = WHITE .. tostring(self:PriceText(total)) .. "|r " .. GREY ..
			string.format("at undercut · %d bags, %d slots read|r",
				tonumber(bagScan.bags) or 0, tonumber(bagScan.bagSlots) or 0),
		kind = "info",
	}
	rows[#rows + 1] = {
		title = GOLD .. "Price book|r " .. GREY .. tostring(self:PriceCount()) .. " items|r",
		detail = GREY .. "post = market - 1c · /wr ah import pulls Auctionator prices|r",
		kind = "info",
	}

	if #items == 0 then
		local scan = self.lastBagScan or {}
		rows[#rows + 1] = {
			title = RED .. "No items found in bags|r",
			detail = GREY .. string.format("scanned %d bags · %d slots · %d items|r",
				tonumber(scan.bags) or 0, tonumber(scan.bagSlots) or 0,
				tonumber(scan.itemsSeen) or 0),
			kind = "info",
		}
		return rows
	end

	for _, item in ipairs(items) do
		if type(item.name) == "string" and string.sub(item.name, 1, 5) == "item:" then
			local meta = ItemInfo(item.itemID)
			local fresh = (meta and meta.name) or NameFromLink(item.link)
			if fresh then item.name = fresh end
			if not item.link and meta then item.link = meta.link end
		end
		local color = QUALITY[item.quality or 1] or WHITE
		local title = color .. tostring(item.name) .. "|r " .. GREY .. "x" ..
			tostring(item.count) .. "|r"
		if item.bound then
			title = title .. GREY .. " bound|r"
		end
		local detail
		if item.totalMarket then
			detail = GREEN .. self:PriceText(item.post) .. "|r" .. GREY .. " each (" ..
				self:PriceText(item.market) .. " market) · " .. self:PriceText(item.totalMarket) ..
				" total|r"
		elseif item.vendorUnit then
			detail = GREY .. "no market price · vendor " .. self:PriceText(item.vendorUnit) ..
				" each|r"
		else
			detail = GREY .. "no price yet — /wr ah import|r"
		end
		rows[#rows + 1] = {
			title = title, detail = detail, kind = "auction",
			itemID = item.itemID, item = item,
		}
	end
	return rows
end
