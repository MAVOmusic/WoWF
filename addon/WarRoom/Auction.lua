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

local function ContainerSlots(bag)
	local ok, slots = pcall(function()
		local api = _G.C_Container
		if api and api.GetContainerNumSlots then
			return api.GetContainerNumSlots(bag)
		end
		if _G.GetContainerNumSlots then
			return _G.GetContainerNumSlots(bag)
		end
	end)
	return ok and Num(slots) or 0
end

local function ContainerItem(bag, slot)
	local ok, info = pcall(function()
		local api = _G.C_Container
		if api and api.GetContainerItemInfo then
			return api.GetContainerItemInfo(bag, slot)
		end
		if _G.GetContainerItemInfo then
			local icon, count, locked, quality, readable, lootable, link, filtered,
				noValue, itemID, isBound = _G.GetContainerItemInfo(bag, slot)
			if not link then return nil end
			return {
				iconTexture = icon, stackCount = count, quality = quality,
				itemLink = link, itemID = itemID, isBound = isBound,
				isLocked = locked, hasNoValue = noValue,
			}
		end
	end)
	if not ok or type(info) ~= "table" then return nil end
	return info
end

local function ItemInfo(itemID)
	local ok, name, link, quality, iLevel, reqLevel, class, subclass, maxStack,
		equipLoc, texture, sellPrice = pcall(GetItemInfo, itemID)
	if not ok or not name then return nil end
	return {
		name = name, link = link, quality = quality, reqLevel = reqLevel,
		class = class, subclass = subclass, maxStack = maxStack,
		sellPrice = Num(sellPrice),
	}
end

-- ------------------------------------------------------------------ price book

function WR:PriceEntry(itemID)
	local db = self:DB()
	if type(db.prices) ~= "table" then db.prices = {} end
	return db.prices[itemID]
end

function WR:SetPrice(itemID, copper, source, samples)
	copper = Num(copper)
	if not itemID or not copper or copper <= 0 then return false end
	local db = self:DB()
	if type(db.prices) ~= "table" then db.prices = {} end
	local entry = db.prices[itemID] or {}
	entry.value = copper
	entry.source = source or "manual"
	entry.seen = time and time() or 0
	entry.samples = (entry.samples or 0) + (samples or 1)
	db.prices[itemID] = entry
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
	local bagSlots = 0

	for bag = 0, maxBag + 1 do
		local slots = ContainerSlots(bag)
		bagSlots = bagSlots + slots
		for slot = 1, slots do
			local info = ContainerItem(bag, slot)
			if info and info.itemLink then
				local itemID = Num(info.itemID)
				if not itemID and info.itemLink then
					itemID = tonumber(string.match(info.itemLink, "item:(%d+)"))
				end
				if itemID then
					local entry = items[itemID]
					if not entry then
						local meta = ItemInfo(itemID) or {}
						entry = {
							itemID = itemID,
							name = meta.name or ("item:" .. tostring(itemID)),
							link = info.itemLink,
							quality = Num(info.quality) or meta.quality or 1,
							count = 0,
							stacks = {},
							bound = info.isBound and true or false,
							vendorUnit = meta.sellPrice,
							maxStack = meta.maxStack or 20,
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

	self.lastBagScan = { at = (time and time() or 0), items = list, bagSlots = bagSlots }
	return list
end

function WR:BagItems()
	if not self.lastBagScan then
		self:ScanBags()
	end
	return self.lastBagScan and self.lastBagScan.items or {}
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

-- Auctionator keeps its prices in tables we do not control, and the shape changes
-- between versions. Rather than hard-coding one schema, walk the table and take
-- any (numeric key -> numeric value) pair that looks like an item price.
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
	local db = self:DB()
	local sources = { "_G.Auctionator", "_G.AuctionatorDB", "_G.Auctionator_Config",
		"_G.AuctionatorShoppingList" }
	local total, report = 0, {}
	for _, name in ipairs(sources) do
		local root = _G[string.gsub(name, "^_G%.", "")]
		if type(root) == "table" then
			local ok, found = pcall(HarvestTable, root, 400000)
			if ok and type(found) == "table" then
				local count = 0
				for itemID, price in pairs(found) do
					if self:SetPrice(itemID, price, "auctionator") then
						count = count + 1
					end
				end
				total = total + count
				report[#report + 1] = string.format("%s: %d", name, count)
			end
		end
	end
	db.pricesImportedAt = time and time() or 0
	if total > 0 then
		self:Print("imported " .. total .. " prices (" .. table.concat(report, ", ") .. ")")
	else
		self:Print("no Auctionator price table on this client yet")
		self:Config("it appears after Auctionator has run once; a disabled addon's")
		self:Config("SavedVariables still load, so re-run /wr ah import after a session")
	end
	if total > 0 and self:GetTab() == "ah" then self:Refresh() end
	return total
end

-- ------------------------------------------------------------------ posting

function WR:PriceText(copper)
	if not copper then return "?" end
	return self:Money(copper)
end

-- Fill the sell frame's money fields when we can find them. Every step is
-- optional: the panel is useful even if not a single field can be set.
function WR:FillMoneyField(frame, amount, label)
	if not frame or not amount or not amount.Start then return false end
	local ok = pcall(function() frame.Start(amount) end)
	return ok
end

function WR:PreparePost(itemID)
	local entry
	for _, item in ipairs(self:BagItems()) do
		if item.itemID == itemID then entry = item break end
	end
	if not entry then
		self:Print("that item is not in your bags any more")
		return false
	end
	if not entry.post then
		self:Print(entry.name .. ": no price yet — /wr ah import, or set one with /wr ah price <itemID> <gold>")
		return false
	end

	local plan = self:StackPlan(entry)
	self:Print("|cffffd200post plan|r " .. tostring(entry.name) ..
		" (" .. tostring(entry.count) .. " in bags)")
	for index, size in ipairs(plan) do
		self:Config(string.format("  stack %d: %dx%d  buyout %s", index, size, size,
			self:PriceText(entry.post * size)))
	end
	self:Config(string.format("  market %s each · undercut %s each",
		self:PriceText(entry.market), self:PriceText(entry.post)))

	-- Attempt to hand the item to the auction house sell frame.
	local put = false
	for _, candidate in ipairs({
		function() return _G.ClickAuctionSellItemButton and
			_G.ClickAuctionSellItemButton({ bagID = entry.bagID, slotIndex = entry.slotIndex }) end,
		function() return _G.ClickAuctionSellItemButton and
			_G.ClickAuctionSellItemButton(entry.bagID, entry.slotIndex) end,
	}) do
		local ok, result = pcall(candidate)
		if ok and result ~= nil then put = true break end
	end
	if put then
		self:Config(GREEN .. "handed to the sell frame|r — set the buyout above")
	else
		self:Config(GREY .. "no public API to place it: drag the stack, then set the buyout above|r")
	end
	return true
end

-- What the client actually exposes right now — the answer decides how far the
-- automation can go. Paste this into chat when reporting back.
function WR:AhProbe()
	self:Print("|cffffd200auction house probe|r")
	local names = { "AuctionHouseFrame", "AuctionFrame", "Auctionator", "AuctionatorDB",
		"ContainerFrameCombinedBags", "C_AuctionHouse", "C_Container" }
	for _, name in ipairs(names) do
		local value = _G[name]
		self:Config(string.format("%-26s %s", name, type(value)))
	end
	local ah = _G.AuctionHouseFrame or _G.AuctionFrame
	if type(ah) == "table" then
		local seen = 0
		local function list(node, depth, path)
			if depth > 2 or seen > 12 then return end
			for key, value in pairs(node) do
				if type(key) == "string" and type(value) == "table" and seen < 12 then
					seen = seen + 1
					self:Config("  " .. path .. tostring(key))
					if depth < 2 then list(value, depth + 1, path .. tostring(key) .. ".") end
				end
			end
		end
		list(ah, 1, "")
	end
	self:Config("send this list back and the posting automation can be exact")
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
	self:Config(string.format("%d prices known · /wr ah import · /wr ah scan",
		self:PriceCount()))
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
		title = GOLD .. "Bag sync|r " .. GREY .. tostring(#items) .. " kinds · " ..
			tostring(priced) .. " priced · " .. tostring(unpriced) .. " unpriced|r",
		detail = WHITE .. tostring(self:PriceText(total)) .. "|r " ..
			GREY .. "market value if it all sold at undercut|r",
		kind = "info",
	}
	rows[#rows + 1] = {
		title = GOLD .. "Price book|r " .. GREY .. tostring(self:PriceCount()) .. " items|r",
		detail = GREY .. "post = market - 1c · /wr ah import pulls Auctionator prices|r",
		kind = "info",
	}

	if #items == 0 then
		rows[#rows + 1] = { title = RED .. "No items found in bags|r",
			detail = GREY .. "open your bags once, then /wr ah|r", kind = "info" }
		return rows
	end

	for _, item in ipairs(items) do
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
