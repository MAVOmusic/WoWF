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

-- Bagnon keeps a view per bag *kind* — the backpack, the bank, the guild bank — and so does
-- this: the same pane, but each kind remembers its own columns, its own scale and its own
-- position. A bank is not a backpack, and the column count that suits one rarely suits the other.
local VIEW_KINDS = { "bags", "bank", "guild" }
local VIEW_DEFAULTS = { columns = 12, scale = 1 }

function WR:BagViewKind()
	local guildBank = _G.GuildBankFrame
	if guildBank and type(guildBank.IsShown) == "function" then
		local ok, shown = pcall(function() return guildBank:IsShown() end)
		if ok and shown then return "guild" end
	end
	if self.BankIsOpen and self:BankIsOpen() then return "bank" end
	return "bags"
end

function WR:BagView(kind)
	kind = kind or self:BagViewKind()
	local db = self.DB and self:DB()
	if type(db) ~= "table" then return { columns = VIEW_DEFAULTS.columns, scale = VIEW_DEFAULTS.scale } end
	db.bagViews = db.bagViews or {}
	local view = db.bagViews[kind]
	if type(view) ~= "table" then
		view = {}
		db.bagViews[kind] = view
	end
	return view
end

function WR:BagColumns(kind)
	local view = self:BagView(kind)
	local columns = math.floor(tonumber(view.columns) or VIEW_DEFAULTS.columns)
	if columns < 4 then columns = 4 end
	if columns > 24 then columns = 24 end
	return columns
end

function WR:BagScale(kind)
	local view = self:BagView(kind)
	local scale = tonumber(view.scale) or VIEW_DEFAULTS.scale
	if scale < 0.6 then scale = 0.6 end
	if scale > 2 then scale = 2 end
	return scale
end
local SLOT_SIZE = 36
local SLOT_GAP = 2
local HEADER = 34
local FOOTER = 62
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

local frame, searchBox, moneyText, freeText
local bankSnapshotMode = false
local bankShopButton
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

-- How many free slots the client says a container has. This is the only number that knows
-- which bank slots the player has actually *bought*: a client that reports the maximum from
-- GetContainerNumSlots still reports the truth here, and an unbought bank bag reports none.
local function BagFree(bag)
	local api = _G.C_Container
	local fn = api and api.GetContainerNumFreeSlots
	if type(fn) ~= "function" then fn = _G.GetContainerNumFreeSlots end
	if type(fn) ~= "function" then return nil end
	local ok, free = pcall(fn, bag)
	if not ok then return nil end
	free = Num(free)
	if not free or free < 0 then return nil end
	return free
end

-- The bank's size is not something this client answers honestly. What we have seen:
--   * GetContainerNumSlots(-1) answers the maximum the client supports (90) right after the
--     window opens, and a smaller, wrong number (32) a moment later
--   * the player's own bank window draws 58 slots, with items sitting in the last row
-- So the size is *inferred*: every source, the free-slot count, and — the part that cannot
-- be argued with — the highest slot that actually has an item in it. A bank cannot be
-- smaller than the last item you put in it.
local BANK_SCAN_LIMIT = 200

-- Which container the bank actually is. It is -1 on every client Blizzard ever shipped,
-- but on a client whose bank is a custom window the items can live somewhere else: the
-- player's diag said `main 32 slots · 0 items` while their bank window was full. So the
-- candidates are probed and the one that actually holds items wins.
local BANK_CANDIDATES = { -1, -3, -5, -6, -2 }

function WR:BankContainer()
	local id = self.bankContainerID
	if type(id) == "number" then return id end
	return -1
end

-- slots/items for each candidate, cheap enough to run once when the bank opens
function WR:ProbeBanks()
	local probe, best, bestItems = {}, -1, 0
	for _, id in ipairs(BANK_CANDIDATES) do
		local slots = BagSlots(id)
		local items = 0
		if slots > 0 then
			local limit = math.min(slots, BANK_SCAN_LIMIT)
			for slot = 1, limit do
				if BagItem(id, slot) then items = items + 1 end
			end
		end
		probe[#probe + 1] = { id = id, slots = slots, items = items }
		if items > bestItems then best, bestItems = id, items end
	end
	self.bankProbe = probe
	self.bankContainerID = best
	return best
end

function WR:BankProbeReport()
	local probe = self.bankProbe
	if type(probe) ~= "table" or #probe == 0 then return nil end
	local parts = {}
	for _, entry in ipairs(probe) do
		parts[#parts + 1] = tostring(entry.id) .. " " .. tostring(entry.slots) .. "/" ..
			tostring(entry.items)
	end
	return table.concat(parts, " · ") .. " → using " .. tostring(self:BankContainer())
end

local function BankPin(bag)
	local db = WR.DB and WR:DB()
	local pinned = db and type(db.bankSlots) == "table" and tonumber(db.bankSlots[tostring(bag)])
	if pinned and pinned > 0 then return pinned end
	return nil
end

-- The highest slot in the container that holds something: free slots plus these prove size.
local function ScanBank(bag, limit)
	local used, high = 0, 0
	for slot = 1, limit do
		if BagItem(bag, slot) then
			used = used + 1
			if slot > high then high = slot end
		end
	end
	return used, high
end

-- Bagnon's rule, and the one that matches the player's own bank window: a bank bag exists
-- only if a bag is actually *equipped* in that slot. On this client the ids for bank bags
-- answered with the personal bags' sizes and contents, so every one of them was drawn on
-- top of a pinned bank (58 + 58 = 116 slots).
local function BankBagEquipped(bag)
	if type(_G.ContainerIDToInventoryID) ~= "function" then return nil end
	local ok, invID = pcall(_G.ContainerIDToInventoryID, bag)
	if not ok or not invID then return nil end
	-- The bag itself has a name: an equipped bag answers with its link. A texture without a
	-- link is this client inventing a bag in an empty bank slot, which is how 80 slots were
	-- drawn for a bank of 32 and one bank bag that does not exist.
	if type(_G.GetInventoryItemLink) == "function" then
		local okLink, link = pcall(_G.GetInventoryItemLink, "player", invID)
		if okLink then
			if type(link) == "string" and link ~= "" then return true end
			local okTex, texture = pcall(function()
				return type(_G.GetInventoryItemTexture) == "function" and
					_G.GetInventoryItemTexture("player", invID) or nil
			end)
			if okTex and texture then return false end
			return nil
		end
	end
	if type(_G.GetInventoryItemTexture) ~= "function" then return nil end
	local ok2, texture = pcall(_G.GetInventoryItemTexture, "player", invID)
	if not ok2 then return nil end
	return texture and true or false
end

-- Does this bank bag hold anything? That is the only evidence that it exists at all.
local function BankBagHasItems(bag, slots)
	local limit = math.min(slots, BANK_SCAN_LIMIT)
	for slot = 1, limit do
		if BagItem(bag, slot) then return true end
	end
	return false
end

-- Free slots plus the items we can see, and never less than the last occupied slot.
local function RealSlots(bag, reported)
	reported = reported or BagSlots(bag)
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	if bag >= 0 and bag <= personal then return reported, BagFree(bag) end
	local pinned = BankPin(bag)
	if pinned then return pinned, BagFree(bag) end
	if reported <= 0 then return 0, nil end
	if not (WR.BankIsOpen and WR:BankIsOpen()) then
		local remembered = WR.bankHonest and WR.bankHonest[bag]
		if remembered then return remembered, nil end
		-- nothing measured yet: the smallest answer any source gave, never a maximum
		return reported, nil
	end
	local claimMax = (WR.ContainerSlotMax and WR:ContainerSlotMax(bag)) or reported
	if claimMax < reported then claimMax = reported end
	local limit = math.min(BANK_SCAN_LIMIT, math.max(claimMax, 64))
	-- the scan costs the same order as the layout scan above (one read per slot), and a
	-- stale answer here is a hole in the pane, so it is simply done every time
	local used, high = ScanBank(bag, limit)
	local free = BagFree(bag)
	local honest
	if free then
		-- free slots + readable items is the size, capped by the largest claim any source made
		honest = math.min(claimMax, free + used)
	else
		honest = math.min(claimMax, reported)
	end
	-- the last occupied slot outranks both: the client cannot argue with an item
	if high > honest then honest = high end
	if honest > limit then honest = limit end
	WR.bankHonest = WR.bankHonest or {}
	WR.bankHonest[bag] = honest
	return honest, free
end

-- A container's contents as one string: bag 5 answering with the bank's own items is a mirror,
-- not a bank bag, and no item read can tell those apart any other way.
local function ContainerSignature(bag, slots)
	slots = math.min(slots or 0, BANK_SCAN_LIMIT)
	local parts = {}
	for slot = 1, slots do
		local item = BagItem(bag, slot)
		if item then
			parts[#parts + 1] = tostring(slot) .. ":" .. tostring(item.itemID) .. ":" ..
				tostring(tonumber(item.stackCount) or 1)
		end
	end
	if #parts == 0 then return nil end
	return table.concat(parts, ",")
end

-- The same items in the same slots as the bank or as one of the personal bags: the client is
-- answering this bank-bag container with another container's contents.
local function BankBagIsMirror(bag, slots)
	local signature = ContainerSignature(bag, slots)
	if not signature then return false end
	local others = {}
	local bankID = (WR.BankContainer and WR:BankContainer()) or -1
	others[#others + 1] = { bankID, math.max(slots, 64) }
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	for other = 0, personal do
		others[#others + 1] = { other, BagSlots(other) }
	end
	for _, entry in ipairs(others) do
		local otherBag, otherSlots = entry[1], entry[2]
		if otherBag ~= bag and (otherSlots or 0) > 0 then
			if ContainerSignature(otherBag, math.max(otherSlots, slots)) == signature then
				return true
			end
		end
	end
	return false
end

-- Does a bank-bag container really hold a bag? Three answers, in order: a bag is equipped there
-- (a link or a texture), the client cannot say at all, or the container is a mirror of another
-- container's contents. Nothing else is evidence.
local function BankBagExists(bag, slots)
	slots = slots or RealSlots(bag)
	if slots <= 0 then return false end
	if BankBagIsMirror(bag, slots) then return false end
	local equipped = BankBagEquipped(bag)
	if equipped ~= nil then return equipped end
	return BankBagHasItems(bag, slots)
end

-- The honest size and why: what the sources claimed, what free+items said, and the last
-- occupied slot. This is the line the next screenshot has to be able to explain.
function WR:BankSizeReport(bag)
	bag = bag or WR:BankContainer()
	local reported = BagSlots(bag)
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local isBank = bag < 0 or bag > personal
	local parts = {}
	if isBank then
		local pinned = BankPin(bag)
		if pinned then parts[#parts + 1] = "pinned " .. tostring(pinned) end
		local claimMax = (self.ContainerSlotMax and self:ContainerSlotMax(bag)) or reported
		if not pinned then
			local limit = math.min(BANK_SCAN_LIMIT, math.max(claimMax, 64))
			local used, high = ScanBank(bag, limit)
			local free = BagFree(bag)
			if free then parts[#parts + 1] = tostring(free) .. " free + " .. tostring(used) .. " items" end
			if high > 0 then parts[#parts + 1] = "last item in " .. tostring(high) end
			if self.BankIsOpen and self:BankIsOpen() then
				parts[#parts + 1] = "honest " .. tostring(RealSlots(bag))
			elseif self.bankHonest and self.bankHonest[bag] then
				parts[#parts + 1] = "measured at the bank: " .. tostring(self.bankHonest[bag])
			end
		end
	end
	return table.concat(parts, " · ")
end

-- /wr bags — what each kind looks like, and how to change it. Bagnon keeps these per bag kind
-- (backpack, bank, guild bank); so do we: the columns, the scale and the place on screen are
-- remembered separately for each of the three.
function WR:BagViewReport()
	local here = self:BagViewKind()
	local parts = {}
	for _, kind in ipairs(VIEW_KINDS) do
		local view = self:BagView(kind)
		local name = kind
		if kind == here then name = "|cffffd200" .. kind .. "|r" end
		parts[#parts + 1] = name .. " " .. tostring(self:BagColumns(kind)) .. " cols · x" ..
			string.format("%.2f", self:BagScale(kind)) ..
			((type(view.position) == "table") and " · placed" or " · default place")
	end
	return table.concat(parts, "\n")
end

function WR:BagViewCommand(rest)
	rest = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local db = self:DB()
	if not db then return end
	if rest == "" then
		self:Print("bag views " .. GREY .. "(columns · scale · place, per kind)|r\n" ..
			self:BagViewReport())
		return
	end
	if rest == "reset" then
		for _, kind in ipairs(VIEW_KINDS) do db.bagViews[kind] = nil end
		self:Print("bag views: every kind back to 12 columns, scale 1, default place")
		if frame and frame:IsShown() then pcall(function() self:BagsUpdate() end) end
		return
	end
	local kind = self:BagViewKind()
	local first, remainder = string.match(rest, "^(%a+)%s*(.*)$")
	for _, candidate in ipairs(VIEW_KINDS) do
		if first == candidate then
			kind, rest = candidate, remainder
			first, remainder = string.match(rest, "^(%a+)%s*(.*)$")
			break
		end
	end
	local key, value = first, tonumber(remainder ~= "" and remainder or nil)
	if key == "columns" and value then
		local columns = math.floor(value)
		if columns < 4 or columns > 24 then
			self:Print("columns: 4 to 24")
			return
		end
		self:BagView(kind).columns = columns
	elseif key == "scale" and value then
		if value < 0.6 or value > 2 then
			self:Print("scale: 0.6 to 2")
			return
		end
		self:BagView(kind).scale = value
	else
		self:Print("usage: /wr bags · /wr bags columns 14 · /wr bags scale 1.1 · " ..
			"/wr bags bank columns 16 · /wr bags reset")
		return
	end
	self:Print(kind .. ": " .. tostring(self:BagColumns(kind)) .. " columns · x" ..
		string.format("%.2f", self:BagScale(kind)))
	if frame and frame:IsShown() then pcall(function() self:BagsUpdate() end) end
end

-- /wr bankslots 58 keeps a client that lies out of the pane; /wr bankslots auto gives the
-- inference back. Saved per character, because the bank is per character.
function WR:BankSlotsCommand(rest)
	rest = tostring(rest or ""):lower():gsub("%s+$", "")
	local db = self:DB()
	if not db then return end
	if rest == "" or rest == "auto" or rest == "off" then
		db.bankSlots = nil
		self.bankHonest = nil
		self:Print("bank slots: inferred again " .. GREY .. "(the client's own numbers)|r")
	else
		local value = tonumber(rest)
		if not value or value < 1 or value > BANK_SCAN_LIMIT then
			self:Print("usage: /wr bankslots 58 · /wr bankslots auto")
			return
		end
		db.bankSlots = db.bankSlots or {}
		db.bankSlots["-1"] = math.floor(value)
		self.bankHonest = nil
		self:Print("bank slots pinned to " .. math.floor(value) .. GREY ..
			" · the pane now draws that many, /wr bankslots auto undoes it|r")
	end
	if self.Refresh and _G.WarRoomBags and _G.WarRoomBags:IsShown() then
		pcall(function() WR:BagsUpdate() end)
	end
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
-- The saved bank, as it looked the last time the player stood at it. This is what
-- makes "what is in my bank?" answerable while fishing on the other side of the world.
function WR:BankSnapshot()
	local db = self:DB()
	local saved = db and db.bankSnapshot
	if type(saved) ~= "table" or type(saved.bags) ~= "table" then return nil end
	local bags = {}
	for _, record in ipairs(saved.bags) do
		if type(record) == "table" and tonumber(record.slots) then
			bags[#bags + 1] = { bag = record.bag, slots = record.slots, snapshot = record.items or {} }
		end
	end
	if #bags == 0 then return nil end
	return { key = "bank", label = "Bank", bags = bags, readonly = true, at = saved.at }
end

function WR:SaveBankSnapshot()
	if not bankOpen then return false end
	local bags, items = {}, 0
	local function record(bag)
		-- the honest count: a snapshot of 90 phantom slots is a picture of nothing
		local total = RealSlots(bag)
		if total <= 0 then return end
		local record_ = { bag = bag, slots = total, items = {} }
		for slot = 1, total do
			local item = BagItem(bag, slot)
			if item then
				items = items + 1
				record_.items[slot] = {
					itemID = item.itemID, count = item.stackCount,
					quality = item.quality, link = item.itemLink,
					-- the icon is saved with the snapshot: a bank item that is not in the
					-- client's item cache has no texture to look up later, which is why the
					-- snapshot grid showed empty squares
					icon = item.iconTexture,
				}
			end
		end
		bags[#bags + 1] = record_
	end
	record(WR:BankContainer())
	local maxBag = Num(_G.NUM_BAG_SLOTS) or 4
	for bag = maxBag + 1, maxBag + 7 do
		-- a container the client invents is not part of the bank, so it is not photographed
		if BankBagExists(bag) then record(bag) end
	end
	if #bags == 0 then return false end
	local db = self:DB()
	db.bankSnapshot = { at = time and time() or 0, bags = bags, items = items }
	self.bankSnapshotSavedAt = db.bankSnapshot.at
	return true
end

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

	if WR.BankIsOpen and WR:BankIsOpen() then
		local bank = {}
		-- the bank is the container that over-reports: ask what it can really hold
		local bankBag = WR:BankContainer()
		local bankSlots = RealSlots(bankBag)
		if bankSlots > 0 then bank[#bank + 1] = { bag = bankBag, slots = bankSlots } end
		for bag = maxBag + 1, maxBag + 7 do
			-- A bank bag is drawn only when it is *shown to exist*: an equipped bag, per
			-- Bagnon's rule. On the player's client these ids answered with sizes that were
			-- really the personal bags', and pinning the main bank to 58 drew 116 slots.
			local slots = RealSlots(bag)
			if BankBagExists(bag, slots) then
				bank[#bank + 1] = { bag = bag, slots = slots }
			end
		end
		groups[#groups + 1] = { key = "bank", label = "Bank", bags = bank }
	elseif bankSnapshotMode then
		local snapshot = self:BankSnapshot()
		if snapshot then groups[#groups + 1] = snapshot end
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
				local item
				if holder.snapshot then
					local saved = holder.snapshot[slot]
					if saved then
						item = { itemID = saved.itemID, stackCount = saved.count,
							quality = saved.quality, itemLink = saved.link,
							iconTexture = saved.icon }
					end
				else
					item = BagItem(holder.bag, slot)
				end
				entries[#entries + 1] = { bag = holder.bag, slot = slot, item = item,
					readonly = group.readonly and true or false }
			end
		end
		layout[#layout + 1] = { key = group.key, label = group.label, entries = entries,
			readonly = group.readonly, at = group.at }
	end
	return layout
end

local function RowsFor(count, columns)
	if count <= 0 then return 1 end
	return math.ceil(count / (columns or COLUMNS))
end

local function BagsHeight(columns)
	local rows = 0
	for _, group in ipairs(WR:BagLayout()) do
		rows = rows + RowsFor(#group.entries, columns)
		if group.key == "bank" then rows = rows + 1 end -- its own caption row
	end
	return HEADER + (rows * (SLOT_SIZE + SLOT_GAP)) + FOOTER
end

local function QualityColor(quality)
	local color = QUALITY[Num(quality) or 1] or QUALITY[1]
	return color[1], color[2], color[3]
end

-- Every call into the client's container API goes through here, so a refusal is
-- reported once instead of failing silently and looking like a dead window.
local refusedAt = 0
local function BagCall(what, bag, slot, verb)
	-- C_Container first: on this client PickupContainerItem/UseContainerItem are not
	-- globals at all, which is why every click printed "this client has no …".
	local ok, err = false, "missing"
	if WR.ContainerAction then
		ok, err = WR.ContainerAction(what, bag, slot)
	else
		local fn = _G[what]
		if type(fn) == "function" then ok, err = pcall(fn, bag, slot) else err = "missing" end
	end
	if ok then return true end
	local now = (_G.time and time()) or 0
	if now - refusedAt > 4 then
		refusedAt = now
		if err == "missing" then
			WR:Print(RED .. "this client has no " .. what .. "|r " .. GREY ..
				"(looked in C_Container and the globals) — /wr diag records it|r")
		else
			WR:Print(RED .. "client refused to " .. verb .. " bag " .. tostring(bag) ..
				" slot " .. tostring(slot) .. "|r")
			if err then WR:Print(GREY .. tostring(err) .. "|r") end
		end
	end
	return false
end
WR.BagCall = function(self, what, bag, slot, verb) return BagCall(what, bag, slot, verb) end

-- ---------------------------------------------------------------- using an item
-- One report, three clients' worth of history behind it: "right click does nothing", "the
-- potion is never drunk", "now the belt is blocked too". There is no single API that works
-- everywhere, so every mechanism the clients in the wild offer is tried, in order, and the
-- one that works is remembered:
--
--   secure     a real SecureActionButtonTemplate clicked from the player's own click
--   global     _G.UseContainerItem        (clients that still expose it)
--   namespace  C_Container.UseContainerItem  (retail, and shims that copy it)
--   byname     _G.UseItemByName           (vanilla: the first match in the bags)
--
-- A mechanism that raises is dropped at once; a mechanism that stays silent (the client
-- popped "blocked" and did nothing) is dropped the next frame, when the stack is still
-- there. Either way it is never tried again this session, because the pop-up is the client
-- talking and repeating it is the bug.
-- "secure" is not in the list any more: a programmatic click on a hidden secure button
-- never was a hardware event, and the slot overlays do that job properly now.
local USE_ORDER = { "blizzard", "global", "namespace", "byname" }
local useFailed = {}
local useNoted = {}

local useButton
local function SecureButton()
	if useButton ~= nil then return useButton or nil end
	useButton = false
	local created
	local ok = pcall(function()
		created = CreateFrame("Button", "WarRoomUseItem", UIParent, "SecureActionButtonTemplate")
	end)
	if not ok or not created then return nil end
	-- a client without secure templates hands back a plain frame (or a stub): the template
	-- is only real if attributes can be written AND read back
	if type(created.SetAttribute) ~= "function" or type(created.GetAttribute) ~= "function" then
		WR.secureTemplateMissing = true
		return nil
	end
	local probe
	pcall(function()
		created:SetAttribute("warroomprobe", "yes")
		probe = created:GetAttribute("warroomprobe")
	end)
	if probe ~= "yes" then
		WR.secureTemplateMissing = true
		return nil
	end
	pcall(function()
		created:SetSize(1, 1)
		created:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -100, -100)
		created:RegisterForClicks("AnyUp")
		created:SetAttribute("type", "item")
		created:SetAlpha(0)
		created:EnableMouse(false)
		created:Show()
	end)
	useButton = created
	return useButton
end

-- For tests and for a real "it stopped working" report: forget what was learned about
-- this client and try every mechanism again from the top.
function WR:ResetUseMemory()
	useFailed = {}
	useNoted = {}
	self.useWinner, self.usedCount, self.pendingUse = nil, nil, nil
	self.useWarned, self.pendingForced = nil, nil
	return true
end

function WR:ResetSecureUse()
	useButton = nil
	WR.secureTemplateMissing = nil
	return true
end

local function InCombat()
	if _G.InCombatLockdown then
		local ok, locked = pcall(InCombatLockdown)
		return ok and locked and true or false
	end
	return false
end

-- the item as this slot sees it right now, so a use can be checked against it
local function SlotItem(bag, slot)
	local item = BagItem(bag, slot)
	if type(item) ~= "table" then return nil end
	return item
end

-- Telling a slot button "right click uses this item" is what makes the client perform the use
-- itself, and on this client that is the only door left: insecure code calling UseContainerItem
-- is answered `WarRoom has been blocked from an action only available to the Blizzard UI`.
--
-- The arming matters more than anything else here. `SECURE_ACTIONS.item` reads the *`item`*
-- attribute first and only falls back to `bag`/`slot` when it is missing, and it parses that
-- value with `SecureCmdItemParse`, which understands exactly one container-slot format: the two
-- numbers, `"<bag> <slot>"`. A link or `item:<id>` there sends the client looking for the item
-- *by name* — `UseItemByName`, which this client does not have. That is why 0.5.15's secure
-- button did nothing with a link armed on it.
--
-- So: `type2 = "item"` (the right button), `item = "<bag> <slot>"`, plus `bag` and `slot` for the
-- clients that read the older shape. `type1` is left alone: a left click is a pick-up, and no
-- secure action does a pick-up.
local function ArmSecure(button, item, readonly)
	if not button or not button.SetAttribute then
		if button then button.secureUse = nil end
		return false
	end
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	-- only the player's own bags are armed: a bank slot is a withdraw, and a snapshot is a
	-- photograph — neither is ever "used"
	local armed = (item ~= nil) and not readonly and button.bag ~= nil and
		button.bag >= 0 and button.bag <= personal
	if button.secureUse == armed and button.secureBag == button.bag and
		button.secureSlot == button.slot then
		return armed
	end
	-- attributes cannot be written in combat: the last arming stays until combat ends, and the
	-- next update out of combat puts it right
	local ok = pcall(function()
		if armed then
			button:SetAttribute("type2", "item")
			button:SetAttribute("item", tostring(button.bag) .. " " .. tostring(button.slot))
			button:SetAttribute("bag", button.bag)
			button:SetAttribute("slot", button.slot)
		else
			button:SetAttribute("type2", nil)
			button:SetAttribute("item", nil)
		end
	end)
	if not ok then
		-- in combat the client refuses attribute writes: the last arming stands until the next
		-- update out of combat, and the player is told rather than left guessing
		WR.secureStale = true
		return button.secureUse or false
	end
	button.secureUse = armed
	button.secureBag, button.secureSlot = button.bag, button.slot
	return armed
end

-- Bagnon's answer, and the one that works on this client: Blizzard's own bag-slot click
-- handler. It reads the bag from the parent frame's ID and the slot from the button's ID, and
-- then does whatever the client does for a right click in the default bag window — use it,
-- equip it, drink it — with every protection the client has, because it *is* the client.
local clickBags = {}
local function ClickButton(bag, slot, template)
	local parent = clickBags[bag]
	if not parent then
		local ok, created = pcall(function()
			local created = CreateFrame("Frame", "WarRoomClickBag" .. tostring(bag), UIParent)
			created:SetID(bag)
			return created
		end)
		if not ok or not created then return nil end
		parent = created
		clickBags[bag] = parent
	end
	local name = "WarRoomClickBag" .. tostring(bag) .. "Slot" .. tostring(slot)
	if template then name = name .. "Template" end
	local button = _G[name]
	if not button then
		local ok, created = pcall(function()
			local created
			if template then
				created = CreateFrame("Button", name, parent, template)
			else
				created = CreateFrame("Button", name, parent)
			end
			created:SetID(slot)
			return created
		end)
		if not ok or not created then return nil end
		button = created
	end
	button:SetParent(parent)
	button:SetID(slot)
	-- The handler asks the button where it is — `self:GetBagID()` on the newer clients,
	-- `self:GetParent():GetID()` on the older ones. A plain Button has neither, so both are
	-- answered here; a button that already knows the answer is left alone.
	if type(button.GetBagID) ~= "function" then
		button.GetBagID = function() return bag end
	end
	if type(button.GetSlotID) ~= "function" then
		button.GetSlotID = function() return slot end
	end
	return button
end

WR.BlizzardClickButton = function(bag, slot) return ClickButton(bag, slot) end

-- A right click inside Blizzard's handler is written for two windows *before* the use path:
-- `AuctionHouseFrame:SetPostItem(...)` when the auction house is up, and the merchant's sell
-- branch. On this client `AuctionHouseFrame` exists without a `SetPostItem`, so the handler dies
-- at `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1554 — attempt to call a nil value`
-- before it ever reaches the code the right click was meant for.
--
-- Both windows are answered "not open" for the length of the call and put back afterwards. That is
-- also the honest answer: a right click in our pane means *use*, never sell and never post.
local MUTED_WINDOWS = {
	{ "AuctionHouseFrame", { "IsShown", "IsListingAuctions", "SetPostItem" } },
	{ "MerchantFrame", { "IsShown", "SetSellItem" } },
}

local function MuteWindows()
	local muted = {}
	for _, entry in ipairs(MUTED_WINDOWS) do
		local window = _G[entry[1]]
		if type(window) == "table" then
			-- the methods are kept as a *list*: a method the client does not have is nil, and
			-- `pairs` would skip it — which is exactly how `SetPostItem` stayed muted for good
			local saved = {}
			for _, method in ipairs(entry[2]) do
				saved[#saved + 1] = { name = method, original = window[method] }
				window[method] = function() return false end
			end
			muted[#muted + 1] = { window = window, saved = saved }
		end
	end
	return muted
end

-- `C_Container.UseContainerItem(bag, slot, unit, bankType, reagentBank)` reads the bank type
-- from the bank window itself. A client whose bank window is a custom frame cannot answer, and
-- the handler would die at that argument instead of using the item — so "no bank" is supplied
-- for the length of the call.
local function ShimBankType()
	local frame = _G.BankFrame
	if type(frame) == "table" and type(frame.GetActiveBankType) ~= "function" then
		frame.GetActiveBankType = function() return nil end
		return function() frame.GetActiveBankType = nil end
	end
	return nil
end

-- The handler also leans on a handful of modern globals on its way to the use call:
-- `BankUtil_IsAccountBankDepositRefundable` guards the call itself, `C_ItemSocketInfo`,
-- `C_MountJournal` and `C_GameRules` are consulted for relic and mount-equipment clicks, and
-- `ItemButtonUtil` bookkeeping runs around it. A client that lacks any of them dies on a nil
-- call *before* the item is used, so the missing ones are answered harmlessly for the length of
-- the call and removed again afterwards.
local HANDLER_DEPS = {
	{ "BankUtil_IsAccountBankDepositRefundable", false },
	{ "MerchantFrame_ResetRefundItem", nil },
	{ "ItemButtonUtil", "MarkItemSelectionFromBag" },
	{ "ItemButtonUtil", "ClearPendingItemSelectionSource" },
	{ "C_ItemSocketInfo", "IsArtifactRelicItem", false },
	{ "C_MountJournal", "IsItemMountEquipment", false },
	{ "C_GameRules", "IsGameRuleActive", false },
	{ "C_Spell", "TargetSpellIsEnchanting", false },
}

local function ShimHandlerDeps()
	local restores = {}
	for _, entry in ipairs(HANDLER_DEPS) do
		local ok, restore = pcall(function()
			local owner
			if entry[2] == nil then
				if _G[entry[1]] ~= nil then return nil end
				_G[entry[1]] = function() return false end
				return function() _G[entry[1]] = nil end
			end
			owner = _G[entry[1]]
			if type(owner) ~= "table" or owner[entry[2]] ~= nil then return nil end
			local answer = entry[3]
			if answer == nil then
				owner[entry[2]] = function() end
			else
				owner[entry[2]] = function() return answer end
			end
			return function() owner[entry[2]] = nil end
		end)
		if ok and restore then restores[#restores + 1] = restore end
	end
	return function()
		for index = #restores, 1, -1 do pcall(restores[index]) end
	end
end

local function UnmuteWindows(muted)
	for _, entry in ipairs(muted or {}) do
		for _, method in ipairs(entry.saved) do
			entry.window[method.name] = method.original
		end
	end
end

-- `ContainerFrameItemButton_OnClick` is written against the global `this` on the clients
-- this addon runs on, and against `self` on the newer ones: both shapes are tried. The handler
-- runs *now*, so the item is checked in the same click — an inert handler is answered in the
-- same click instead of being waited on.
local function RunBlizzardHandler(fn, bag, slot, template)
	local button = ClickButton(bag, slot, template)
	if not button then return false, "unavailable" end
	local before = BagItem(bag, slot)
	local beforeCount = before and (tonumber(before.stackCount) or 1) or 0
	local ah = _G.AuctionHouseFrame
	if type(ah) == "table" and type(ah.SetPostItem) ~= "function" then
		WR.blizzardGuard = "auction branch muted (this client has no SetPostItem)"
	end
	local muted = MuteWindows()
	local unshim = ShimBankType()
	local unshimDeps = ShimHandlerDeps()
	local previous = _G["this"]
	_G["this"] = button
	local ok, err = pcall(fn, "RightButton")
	if not ok then
		local ok2, err2 = pcall(fn, button, "RightButton")
		if ok2 then ok, err = true, nil else err = tostring(err2 or err) end
	end
	_G["this"] = previous
	if unshim then unshim() end
	unshimDeps()
	UnmuteWindows(muted)
	if not ok then return false, tostring(err) end
	local after = BagItem(bag, slot)
	if not after then return true end
	local afterCount = tonumber(after.stackCount) or 1
	if beforeCount > 1 and afterCount < beforeCount then return true end
	if before and after and after.itemID ~= before.itemID then return true end
	return false, "did nothing"
end

local function BlizzardUse(bag, slot)
	local fn = _G.ContainerFrameItemButton_OnClick
	if type(fn) ~= "function" then return false, "missing" end
	-- A plain button first, then the client's own bag-slot template: some clients only trust a
	-- button that looks like the one in their bag window. The second attempt costs one call.
	local last
	for _, template in ipairs({ false, "ContainerFrameItemButtonTemplate" }) do
		local ok, err = RunBlizzardHandler(fn, bag, slot, template)
		if ok then
			WR.blizzardVariant = template and "at the client's own item-button template" or nil
			return true
		end
		if err then last = err end
	end
	return false, tostring(last)
end

local function NameFromLink(link)
	if type(link) ~= "string" then return nil end
	return string.match(link, "%[(.-)%]")
end

local function TryMechanism(name, button)
	local bag, slot = button.bag, button.slot
	if name == "blizzard" then
		local ok, err = BlizzardUse(bag, slot)
		return ok, err
	end
	if name == "secure" then
		local secure = SecureButton()
		if not secure or InCombat() then return false, "unavailable" end
		local item = SlotItem(bag, slot)
		local link = (item and item.itemLink) or button.itemLink
		local itemID = (item and item.itemID) or button.itemID
		if not link and not itemID then
			return false, "no item in bag " .. tostring(bag) .. " slot " .. tostring(slot)
		end
		-- `item:<id>` is the form every client parses; the link is the readable fallback.
		-- bag/slot say *which* copy, which is what charged and unique items need.
		local value = itemID and ("item:" .. tostring(itemID)) or link
		if not value then return false, "no item" end
		local ok = pcall(function()
			secure:SetAttribute("item", value)
			secure:SetAttribute("bag", bag)
			secure:SetAttribute("slot", slot)
			secure:Click()
		end)
		return ok and true or false
	end
	if name == "global" then
		local fn = _G.UseContainerItem
		if type(fn) ~= "function" then return false, "missing" end
		return pcall(fn, bag, slot)
	end
	if name == "namespace" then
		local api = _G.C_Container
		local fn = api and api.UseContainerItem
		if type(fn) ~= "function" then return false, "missing" end
		-- The player's client is Mainline-derived: Blizzard's own handler calls
		-- `UseContainerItem(bagID, slotIndex, unit, bankType, isReagentBankOpen)`, and the
		-- short calls there are a silent no-op. The bank type is what the bank window says
		-- (nil when it cannot), never a made-up number.
		local bankType
		local bankFrame = _G.BankFrame
		if bankFrame and type(bankFrame.GetActiveBankType) == "function" then
			local okType, value = pcall(bankFrame.GetActiveBankType, bankFrame)
			if okType then bankType = value end
		end
		-- The shapes are closures, not argument lists: `{ bag, slot, nil, bankType, false }` has a
		-- nil in the middle, and `#` on that table is not a number anyone can rely on.
		local shapes = {
			function() return fn(bag, slot) end,
			function() return fn(bag, slot, nil, bankType, false) end,
			function() return fn(bag, slot, nil, nil, false) end,
		}
		local last, accepted
		for _, shape in ipairs(shapes) do
			-- a call that returns without complaint and leaves the stack alone is a no-op, not
			-- a success: the next shape is tried in the same click instead of waiting a frame
			local was = BagItem(bag, slot)
			local wasCount = was and (tonumber(was.stackCount) or 1) or 0
			local ok, err = pcall(shape)
			if ok then
				accepted = true
				local now = BagItem(bag, slot)
				if not now or (tonumber(now.stackCount) or 1) < wasCount or now.itemID ~= was.itemID then
					-- the third value says "seen to work": no need to wait a frame to believe it
					return true, nil, true
				end
			else
				last = err
			end
		end
		if accepted then return false, "did nothing" end
		return false, tostring(last)
	end
	if name == "byname" then
		local fn = _G.UseItemByName
		if type(fn) ~= "function" then return false, "missing" end
		local item = SlotItem(bag, slot)
		local itemName = NameFromLink(item and item.itemLink)
		if not itemName then return false, "no name" end
		return pcall(fn, itemName)
	end
	return false, "unknown"
end
WR.TryUseMechanism = function(self, name, button) return TryMechanism(name, button) end

-- What the client claims the bank holds, against what it can actually hold. The difference
-- is the phantom slots that answered "That item doesn't go in that container".
function WR:BankSlotsReport()
	local bagID = self:BankContainer()
	local reported = BagSlots(bagID)
	local honest, free = RealSlots(bagID)
	local parts = { "main " .. tostring(reported) .. "→" .. tostring(honest) }
	if self.SlotSources then
		-- which source claimed what: the disagreement is the whole story
		local sources = self:SlotSources(bagID)
		if sources and sources ~= tostring(reported) then parts[#parts + 1] = "sources " .. sources end
	end
	if not (self.BankIsOpen and self:BankIsOpen()) and self.bankHonest and self.bankHonest[bagID] then
		parts[#parts + 1] = "measured at the bank"
	end
	if free then parts[#parts + 1] = tostring(free) .. " free" end
	local maxBag = Num(_G.NUM_BAG_SLOTS) or 4
	local bags, slots = 0, 0
	for bag = maxBag + 1, maxBag + 7 do
		local count = RealSlots(bag)
		if count > 0 and BankBagExists(bag, count) then
			bags = bags + 1
			slots = slots + count
		end
	end
	parts[#parts + 1] = bags .. " bank bags · " .. slots .. " slots"
	return table.concat(parts, " · ")
end

-- What /wr diag says about using items, in the player's words.
function WR:UseItemStatus()
	local winner = self.useWinner
	local parts = {}
	if self.secureSlots then
		-- the client performs the use on the click it is armed for, so this is the whole story
		parts[#parts + 1] = "secure right-click " .. GREY .. "(type2=item, item=\"bag slot\")|r"
	else
		-- the slot button is ours and the right click walks the cascade, saying what it tried
		parts[#parts + 1] = "click cascade " .. GREY .. "blizzard → global → namespace → byname|r"
	end
	if winner then
		parts[#parts + 1] = "using " .. tostring(winner)
	else
		parts[#parts + 1] = "not used yet"
	end
	if self.secureStale then
		parts[#parts + 1] = GREY .. "armed before combat (attributes cannot change in combat)|r"
	end
	if self.blizzardGuard then parts[#parts + 1] = GREY .. tostring(self.blizzardGuard) .. "|r" end
	if self.blizzardVariant then parts[#parts + 1] = GREY .. tostring(self.blizzardVariant) .. "|r" end
	if (self.usedCount or 0) > 0 then parts[#parts + 1] = tostring(self.usedCount) .. " used" end
	local failed = {}
	for _, name in ipairs(USE_ORDER) do
		if useFailed[name] then failed[#failed + 1] = name end
	end
	if #failed > 0 then parts[#parts + 1] = RED .. "refused: " .. table.concat(failed, ", ") .. "|r" end
	return table.concat(parts, " · ")
end

-- Whether the bank pane is the live bank or the saved picture of it: the difference
-- between "move this out" and "this is a photograph" has to be readable at a glance.
function WR:BankStatus()
	if self.BankIsOpen and self:BankIsOpen() then
		local items, total = 0, 0
		if self.BankSignature then items, total = self:BankSignature() end
		return "open · " .. tostring(items) .. " items readable in " .. tostring(total) .. " slots"
	end
	local snapshot = self:BankSnapshot()
	if not snapshot then return "closed · no snapshot yet (stand at a banker once)" end
	local seconds = ((_G.time and time()) or 0) - (tonumber(snapshot.at) or 0)
	if seconds < 60 then return "closed · snapshot taken just now" end
	local minutes = math.floor(seconds / 60)
	if minutes < 60 then return "closed · snapshot " .. minutes .. "m old" end
	return "closed · snapshot " .. math.floor(minutes / 60) .. "h old"
end

-- ... and about the banker: auto-picked on the clients that allow it, otherwise one click.
function WR:GossipStatus()
	-- only through WR.*: GossipBlocked is a local further down this file
	if self.GossipNeedsPlayerClick and self.GossipNeedsPlayerClick() then
		if self.gossipBlocked then return RED .. "blocked|r · click the bank option yourself" end
		return "player click · the bank opens as soon as it does"
	end
	return "auto-picked"
end

-- One place counts a use, because every count has to do the same second thing: forget the
-- baseline of the bags. Our own click just moved a stack, and the next look at the bags must
-- not read that as somebody else's use.
function WR:CountUse(name)
	self.useWinner = name
	self.usedCount = (self.usedCount or 0) + 1
	self.bagCounts = nil
end

-- Which mechanisms this client even has: the diag line that ends the argument.: the diag line that ends the argument.
function WR:UseApiReport()
	local function where(namespace, name)
		local api = _G.C_Container
		if api and type(api[name]) == "function" then return "C." .. name end
		if type(_G[name]) == "function" then return "global " .. name end
		return nil
	end
	local out = {}
	for _, name in ipairs({ "UseContainerItem", "UseItemByName" }) do
		local found = where("C_Container", name) or where("_G", name)
		out[#out + 1] = found or (RED .. name .. " missing|r")
	end
	if SecureButton() then
		out[#out + 1] = "secure template"
	elseif self.secureTemplateMissing then
		out[#out + 1] = RED .. "secure template missing|r"
	end
	return table.concat(out, " · ")
end

-- Try, in order, remembering what works. `tried` collects the mechanisms that were
-- attempted in this one click so a verification failure can escalate without looping.
function WR:UseSlot(button, tried)
	tried = tried or {}
	local order = {}
	if self.useWinner and not useFailed[self.useWinner] then order[#order + 1] = self.useWinner end
	for _, name in ipairs(USE_ORDER) do
		if name ~= self.useWinner then order[#order + 1] = name end
	end
	for _, name in ipairs(order) do
		if not tried[name] and not useFailed[name] then
			tried[name] = true
			local ok, err, verified = TryMechanism(name, button)
			if ok then
				if name == "blizzard" or verified then
					-- the client's own handler already did it, or the stack was seen to move:
					-- no lag, no second guess
					self:CountUse(name)
					self.pendingUse = nil
					return name
				end
				local item = SlotItem(button.bag, button.slot)
				local stackable = item and tonumber(item.stackCount) and item.stackCount > 1
				if stackable then
					-- a stack that does not go down means the client ignored the call, so
					-- the answer arrives next frame instead of being guessed at now
					self.pendingUse = { bag = button.bag, slot = button.slot,
						itemID = item.itemID, count = item.stackCount, winner = name,
						tried = tried, at = (_G.GetTime and GetTime()) or 0 }
				else
					self:CountUse(name)
				end
				return name
			end
			-- "missing" and "unavailable" are facts about the client, not refusals: they
			-- cost nothing to re-check, and must not poison the session's memory
			local absent = (err == "missing" or err == "unavailable" or err == "no name" or
				err == "did nothing" or
				(err and string.find(tostring(err), "no item", 1, true)))
			if not absent then
				useFailed[name] = true
				self:Config("use: " .. name .. " refused (" .. tostring(err) ..
					") — falling back to the next mechanism")
				if not useNoted[name] then
					useNoted[name] = true
					self:Print(GREY .. "this client refused " .. name .. " for using an item — " ..
						"WarRoom will use a different way|r")
				end
			end
		end
	end
	if not self.useWarned then
		self.useWarned = true
		self:Print(RED .. "no way to use an item was accepted by this client|r " .. GREY ..
			"— open the bag in Blizzard's own window for now, and send /wr diag|r")
	end
	return nil
end

-- The secure click on the slot button already happened — the client performed it. All
-- that is left is to see whether the item really went (a stack that stays the same size
-- means the client ignored even that, so the cascade takes over).
function WR:VerifySecureUse(button)
	local item = SlotItem(button.bag, button.slot)
	local count = item and (tonumber(item.stackCount) or 1) or 0
	if not item or count <= 1 then
		self:CountUse("secure slot")
		self.pendingUse = nil
		return true
	end
	self.pendingUse = { bag = button.bag, slot = button.slot, itemID = item.itemID,
		count = count, winner = "secure slot", tried = { ["secure slot"] = true },
		at = (_G.GetTime and GetTime()) or 0 }
	return true
end

-- Did the use actually happen? Called from the ticker a frame or two later. A stack that
-- is still sitting there in the same size means the client ignored the mechanism.
function WR:CheckPendingUse(now)
	local pending = self.pendingUse
	if not pending then return false end
	now = now or ((_G.GetTime and GetTime()) or 0)
	if not self.pendingForced and (now - (pending.at or 0)) < 0.35 then return false end
	self.pendingUse = nil
	self.pendingForced = nil
	local item = SlotItem(pending.bag, pending.slot)
	local gone = (not item) or (item.itemID ~= pending.itemID) or
		((pending.count or 0) > 1 and (tonumber(item.stackCount) or 1) < pending.count)
	if gone then
		self:CountUse(pending.winner)
		return true
	end
	useFailed[pending.winner] = true
	self:Config("use: " .. tostring(pending.winner) .. " did nothing (stack unchanged)")
	self:Print(GREY .. tostring(pending.winner) .. " did not use the item — trying another way|r")
	local tried = pending.tried or {}
	if pending.winner == "secure slot" then tried.secure = true end
	return self:UseSlot({ bag = pending.bag, slot = pending.slot,
		itemLink = item and item.itemLink, itemID = item and item.itemID }, tried)
end

-- When the client says we are blocked, believe it: remember which action, stop trying it,
-- and say so once in words instead of letting the pop-up do the talking every click.
function WR:TakeOverBlockedActions()
	if self.blockWatcher then return true end
	local watcher = CreateFrame("Frame", "WarRoomBlockWatch", UIParent)
	if not watcher then return false end
	local function record(action)
		action = tostring(action or "?")
		self.actionBlocked = self.actionBlocked or {}
		local first = not self.actionBlocked[action]
		self.actionBlocked[action] = true
		if string.find(action, "Gossip") or string.find(action, "gossip") then
			self.gossipBlocked = true
			local db = self.DB and self:DB()
			if db then db.gossipBlocked = true end
		end
		if first then
			self:Print(GREY .. "this client protects " .. action ..
				": WarRoom stops trying it (that is what the pop-up was)|r")
			self:Config("/wr diag records it · nothing to fix on your side")
		end
	end
	watcher:RegisterEvent("ADDON_ACTION_BLOCKED")
	watcher:RegisterEvent("ADDON_ACTION_FORBIDDEN")
	watcher:SetScript("OnEvent", function(_, event, addon, action)
		record(action or event)
	end)
	self.blockWatcher = watcher
	return true
end

WR:TakeOverBlockedActions()

-- ---------------------------------------------------------------- the frame

local function BuildBags()
	if frame then return frame end

	local api = BackdropTemplateMixin and "BackdropTemplate" or nil
	frame = CreateFrame("Frame", "WarRoomBags", UIParent, api)
	frame:SetSize((WR:BagColumns("bags") * (SLOT_SIZE + SLOT_GAP)) + 24, 400)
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

	-- money and free space: the two numbers a player actually reads, so they get a
	-- bigger font and their own band above the bag bar instead of being squeezed in
	moneyText = frame:CreateFontString("WarRoomBagsMoney", "OVERLAY", "GameFontNormal")
	if not moneyText then
		moneyText = frame:CreateFontString("WarRoomBagsMoney", "OVERLAY", "GameFontNormalSmall")
	end
	moneyText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 18)
	if moneyText.SetFont then
		pcall(function()
			moneyText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
		end)
	end

	freeText = frame:CreateFontString("WarRoomBagsFree", "OVERLAY", "GameFontNormal")
	if not freeText then
		freeText = frame:CreateFontString("WarRoomBagsFree", "OVERLAY", "GameFontNormalSmall")
	end
	freeText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 18)
	if freeText.SetFont then
		pcall(function()
			freeText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
		end)
	end
	if moneyText.SetJustifyH then moneyText:SetJustifyH("LEFT") end
	if freeText.SetJustifyH then freeText:SetJustifyH("RIGHT") end

	-- one button per bag slot, created once and reused: no growing frame on every update
	--
	-- The button itself is a secure action button. Using an item is a protected action on
	-- this client, and a click the *client* delivers to a secure button is the one thing it
	-- always accepts: our `:Click()` on a hidden button is not a hardware event, which is
	-- why `use item: secure click · 0 used` never worked. Button 2 (right) is told to use
	-- the item; button 1 (left, pick up) is left to our own script.
	local secureTemplate = SecureButton() and "SecureActionButtonTemplate" or nil
	for index = 1, MAX_SLOT_BUTTONS do
		local button
		if secureTemplate then
			local ok, created = pcall(function()
				return CreateFrame("Button", "WarRoomBagSlot" .. index, frame, secureTemplate)
			end)
			if ok then button = created end
		end
		if not button then
			button = CreateFrame("Button", "WarRoomBagSlot" .. index, frame)
		end
		-- The slot button is one button, not an overlay: icons, tooltip, drag, pick-up and the
		-- right click all land on it. When it is a secure action button the *client* performs
		-- the right click (our scripts never run for it, and none of ours is called OnClick),
		-- which is the only thing this client accepts for using an item. A separate secure
		-- overlay was tried in 0.5.15 and took the left click and the drag with it.
		button.secureUse = nil
		WR.secureSlots = (button.SetAttribute ~= nil and secureTemplate ~= nil)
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

		button:SetScript("OnEnter", function(self)
			if not self.bag then return end
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				-- SetBagItem fires OnTooltipSetItem, so Vendor/Auction from Tooltip.lua come along
				local okTip
				if self.readonly then
					-- a snapshot: the client has nothing to show for a bank slot that is
					-- empty right now, so the saved link is what goes on the tooltip
					okTip = false
				elseif self.bag < 0 then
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
					local okLink = pcall(function() GameTooltip:SetHyperlink(self.link) end)
					okTip = okLink and true or false
				end
				-- only name the item when the client drew nothing: it already writes the
				-- item's own name, and a second one looked like a bug in the box
				local drawn = 0
				if GameTooltip.NumLines then
					local okLines, lines = pcall(function() return GameTooltip:NumLines() end)
					if okLines and type(lines) == "number" then drawn = lines end
				end
				local name = NameOf(self.link)
				if name and drawn == 0 then
					GameTooltip:AddLine(GREY .. name .. "|r", 1, 1, 1)
				end
				if self.count_value and tonumber(self.count_value) and tonumber(self.count_value) > 1 then
					GameTooltip:AddLine(GREY .. tostring(self.count_value) .. " in this stack|r", 1, 1, 1)
				end
				if self.readonly then
					GameTooltip:AddLine(GOLD .. "Bank snapshot|r " .. GREY ..
						"- a picture of the bank, taken earlier|r", 1, 1, 1)
				end
				GameTooltip:Show()
				if WR.FitTooltip then pcall(function() WR:FitTooltip(GameTooltip) end) end
			end
		end)
		button:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
		-- Left click picks up, right click uses, dragging works both ways. The one trap
		-- here is doing the pick-up twice: a drag lifts the item on OnDragStart, and the
		-- OnClick that follows would then put it straight back. So a drag marks the
		-- button, and the click that comes with it is ignored.
		local onClick = function(self, mouseButton)
			if self.bag == nil then return end
			if self.readonly then
				WR:Print("that is the saved bank snapshot: nothing is really there to move")
				return
			end
			if self.dragged then
				self.dragged = nil
				WR:BagsUpdate()
				return
			end
			-- a bank slot is a place things sit, not a thing to drink: there, both buttons
			-- take the item out, which is the only move a bank has
			local personal = Num(_G.NUM_BAG_SLOTS) or 4
			local inBank = (self.bag < 0) or (self.bag > personal)
			if mouseButton == "RightButton" and inBank then
				BagCall("PickupContainerItem", self.bag, self.slot, "withdraw")
			elseif mouseButton == "RightButton" and self.secureUse then
				-- the client has already performed the use from the secure click: all that
				-- is left is to check that it really happened
				WR:VerifySecureUse(self)
			elseif mouseButton == "RightButton" then
				-- no secure template here: try the mechanisms the client might accept
				WR:UseSlot(self)
			elseif mouseButton == "LeftButton" then
				if not self.SetAttribute then
					BagCall("PickupContainerItem", self.bag, self.slot, "pick up")
				end
			end
			WR:BagsUpdate()
		end
		-- The client's own click runs *after* OnMouseUp, so the stack is noted here and the
		-- ticker says whether the use really happened. A left click has no secure action (a
		-- pick-up is not one), so it stays ours.
		button:SetScript("OnMouseUp", function(self, mouseButton)
			if mouseButton == "LeftButton" then
				if self.bag == nil or self.readonly then return end
				BagCall("PickupContainerItem", self.bag, self.slot, "pick up")
				WR:BagsUpdate()
			elseif mouseButton == "RightButton" then
				if self.readonly then return end
				local personal = Num(_G.NUM_BAG_SLOTS) or 4
				if self.bag < 0 or self.bag > personal then
					-- a bank slot: taking an item out is a pick-up, not a use
					BagCall("PickupContainerItem", self.bag, self.slot, "withdraw")
					WR:BagsUpdate()
				elseif self.secureUse then
					-- the client's own secure action runs on the click that follows; the stack
					-- is noted here so the next frame can say whether it really happened
					WR:VerifySecureUse(self)
				end
			end
		end)
		if not button.SetAttribute then
			-- a client without secure templates: the right click is ours to script
			button:SetScript("OnClick", onClick)
		end
		button:SetScript("OnDragStart", function(self)
			if self.bag == nil or self.readonly then return end
			self.dragged = true
			BagCall("PickupContainerItem", self.bag, self.slot, "drag")
		end)
		button:SetScript("OnDragStop", function(self)
			self.dragged = nil
			WR:BagsUpdate()
		end)
		button:SetScript("OnReceiveDrag", function(self)
			if self.bag == nil or self.readonly then return end
			self.dragged = nil
			BagCall("PickupContainerItem", self.bag, self.slot, "drop")
			WR:BagsUpdate()
		end)
		-- button-up clicks where the client has them, plain clicks where it does not
		if button.RegisterForClicks then
			local ok = pcall(function() button:RegisterForClicks("LeftButtonUp", "RightButtonUp") end)
			if not ok then pcall(function() button:RegisterForClicks("LeftButton", "RightButton") end) end
		end
		if button.RegisterForDrag then pcall(function() button:RegisterForDrag("LeftButton") end) end
		if button.EnableMouse then button:EnableMouse(true) end
		if button.SetFrameLevel and frame.GetFrameLevel then
			local level = 0
			local okLevel, value = pcall(function() return frame:GetFrameLevel() end)
			if okLevel and type(value) == "number" then level = value end
			pcall(function() button:SetFrameLevel(level + 3) end)
		end

		button:Hide()
		slotButtons[index] = button
	end

	-- Buying a bank slot is the one thing Blizzard's bank window still does better, so
	-- our pane keeps a door back to it instead of pretending the feature does not exist.
	bankShopButton = CreateFrame("Button", "WarRoomBagsShop", frame, nil)
	if bankShopButton then
		bankShopButton:SetSize(96, 20)
		bankShopButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 24)
		local shopLabel
		local okShop = pcall(function()
			shopLabel = bankShopButton:CreateFontString("WarRoomBagsShopLabel", "OVERLAY", "GameFontNormalSmall")
		end)
		if not okShop or not shopLabel then
			shopLabel = bankShopButton:CreateFontString("WarRoomBagsShopLabel", "OVERLAY")
		end
		shopLabel:SetPoint("CENTER", bankShopButton, "CENTER", 0, 0)
		shopLabel:SetText(GOLD .. "Bank slots…|r")
		-- Nothing here touches the client's bank window: showing it is what tainted it, and a
		-- tainted bank window cannot buy slots. The window is already on screen at the banker.
		bankShopButton:SetScript("OnClick", function()
			WR:Print("buy bank slots in the client's own bank window " .. GREY ..
				"— the Purchase row there stays usable because WarRoom never touches that window|r")
		end)
		bankShopButton:SetScript("OnEnter", function(self)
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine("Buy bank slots", 1, 0.82, 0)
				GameTooltip:AddLine("Opens the Blizzard bank window for the purchase only.", 1, 1, 1)
				GameTooltip:Show()
			end
		end)
		bankShopButton:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
		bankShopButton:Hide()
	end

	-- Escape closes it, like every other Blizzard window
	local okSpecial = pcall(function()
		if type(UISpecialFrames) == "table" then
			table.insert(UISpecialFrames, "WarRoomBags")
		end
	end)
	if okSpecial then WR.bagsEscapable = true end

	-- Escape and the close button hide the frame without going through CloseBags, and the
	-- bank must close with the window however it was closed
	pcall(function()
		frame:HookScript("OnHide", function()
			if WR.BankIsOpen and WR:BankIsOpen() then
				if WR.CloseBank then pcall(function() WR:CloseBank() end) end
			end
		end)
	end)

	frame:RegisterEvent("BAG_UPDATE")
	frame:RegisterEvent("PLAYER_MONEY")
	frame:RegisterEvent("BANKFRAME_OPENED")
	frame:RegisterEvent("BANKFRAME_CLOSED")
	frame:SetScript("OnEvent", function(_, event)
		if event == "BANKFRAME_OPENED" then
			bankOpen = true
			-- the client has opened its bank: ours takes the screen instead
			pcall(function() WR:OpenBags("bank") end)
		elseif event == "BANKFRAME_CLOSED" then
			WR:SaveBankSnapshot()
			bankOpen = false
			WR.allowBankFrame = false
			if frame and frame:IsShown() then WR:BagsUpdate() end
		end
		if event == "PLAYER_LOGOUT" then
			WR:SaveBankSnapshot()
		elseif bankOpen then
			WR:SaveBankSnapshot()
		end
		if frame and frame:IsShown() then
			WR:HideBlizzardBags()
			WR:BagsUpdate()
		end
	end)
	frame:RegisterEvent("PLAYER_LOGOUT")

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
	-- the pane's shape is the current kind's shape: the bank's columns are its own
	local columns = self:BagColumns()

	for _, group in ipairs(layout) do
		if group.key == "bank" then
			if not bankHeader then
				bankHeader = frame:CreateFontString("WarRoomBagsBankLabel", "OVERLAY", "GameFontNormalSmall")
			end
			bankHeader:ClearAllPoints()
			bankHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, y)
			local bankCaption
			if group.readonly then
				-- a snapshot: say so, and say how old it is, or it will be mistaken for live
				local age = ""
				if group.at and _G.time then
					local seconds = math.max(0, time() - group.at)
					if seconds < 3600 then
						age = " · " .. math.max(1, math.floor(seconds / 60)) .. "m ago"
					elseif seconds < 172800 then
						age = " · " .. math.floor(seconds / 3600) .. "h ago"
					else
						age = " · " .. math.floor(seconds / 86400) .. "d ago"
					end
				end
				bankCaption = GOLD .. "BANK SNAPSHOT|r " .. GREY .. "- nothing here can be moved" .. age .. "|r"
			else
				bankCaption = GOLD .. "BANK|r " .. GREY .. tostring(#group.entries) .. " slots|r"
			end
			bankHeader:SetText(bankCaption)
			y = y - (SLOT_SIZE * 0.9)
		end

		for slotIndex, entry in ipairs(group.entries) do
			total = total + 1
			index = index + 1
			local button = slotButtons[index]
			if button then
				local column = (slotIndex - 1) % columns
				local row = math.floor((slotIndex - 1) / columns)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + (column * (SLOT_SIZE + SLOT_GAP)),
					y - (row * (SLOT_SIZE + SLOT_GAP)))
				button.bag, button.slot, button.readonly = entry.bag, entry.slot,
					entry.readonly and true or false
				local item = entry.item
				local shownHere = item ~= nil
				if shownHere then
					used = used + 1
					-- the link belongs to the slot, not to what the search lets through:
					-- a filtered item still has to hover as itself
					button.link = item.itemLink
					button.itemLink, button.itemID = item.itemLink, item.itemID
					button.count_value = Num(item.stackCount) or 1
					ArmSecure(button, item, entry.readonly)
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
						button.count_value = count
						button.count:SetText(count > 1 and (WHITE .. count .. "|r") or "")
						local r, g, b = QualityColor(item.quality)
						if button.bg and button.bg.SetVertexColor then
							button.bg:SetVertexColor(r, g, b, 0.28)
						end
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
					ArmSecure(button, nil)
					if button.bg and button.bg.SetVertexColor then
						button.bg:SetVertexColor(1, 1, 1, 0.12)
					end
					button:Show()
				end
			end
		end

		local rows = RowsFor(#group.entries, columns)
		y = y - (rows * (SLOT_SIZE + SLOT_GAP)) - (group.key == "bank" and 0 or 6)
	end

	for index = index + 1, MAX_SLOT_BUTTONS do
		if slotButtons[index] then slotButtons[index]:Hide() end
	end
	-- a fresh layout means no drag is in flight: clear the guard so a later click on
	-- the same slot is honoured (the flag only lives for the drag that set it)
	for _, button in pairs(slotButtons) do button.dragged = nil end
	if bankHeader then
		if (WR.BankIsOpen and WR:BankIsOpen()) or (bankSnapshotMode and self:BankSnapshot()) then
			bankHeader:Show()
		else
			bankHeader:Hide()
		end
	end
	if bankShopButton then
		if WR.BankIsOpen and WR:BankIsOpen() then bankShopButton:Show() else bankShopButton:Hide() end
	end

	local height = BagsHeight()
	frame:SetSize((columns * (SLOT_SIZE + SLOT_GAP)) + 24, height)
	if frame.SetScale then
		local okScale = pcall(function() frame:SetScale(self:BagScale()) end)
		if not okScale then WR.scaleBlocked = true end
	end

	if moneyText then
		local money = 0
		if _G.GetMoney then
			local ok, value = pcall(_G.GetMoney)
			if ok then money = Num(value) or 0 end
		end
		moneyText:SetText(MoneyText(money))
	end
	if freeText then
		local free = math.max(0, total - used)
		freeText:SetText(GREEN .. tostring(free) .. "|r " .. GREY .. "of " ..
			tostring(total) .. " slots free|r")
		WR.bagsFree = free
	end

	-- An item can also leave the bags without our button: Blizzard's own window, a macro, the
	-- auction house. There is no script of ours in that path, so the only evidence is a stack
	-- that went down while none of our own mechanisms was busy.
	if self.TrackSecureUses then pcall(function() self:TrackSecureUses() end) end

	lastState = { shown = shown, used = used, total = total, groups = #layout }
	self.bagsState = lastState
	return lastState
end

-- Did anything leave the bags since the last look? If yes and no mechanism of ours was
-- running, the client did it by some other door — which is what the diag reports as
-- `using the game itself`.
function WR:TrackSecureUses()
	if self.pendingUse then self.bagCounts = nil; return nil end
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local counts = {}
	local went = nil
	for bag = 0, personal do
		local slots = BagSlots(bag)
		for slot = 1, slots do
			local item = BagItem(bag, slot)
			if item then
				local key = tostring(bag) .. ":" .. tostring(slot)
				local count = tonumber(item.stackCount) or 1
				counts[key] = { count = count, itemID = item.itemID }
				local before = self.bagCounts and self.bagCounts[key]
				if before and before.itemID == item.itemID and before.count > count then went = key end
			end
		end
	end
	local known = self.bagCounts ~= nil
	self.bagCounts = counts
	if went and known then
		-- somebody else's door: this one must *not* forget the baseline, it is the evidence
		self.useWinner = "the game itself"
		self.usedCount = (self.usedCount or 0) + 1
		return went
	end
	return nil
end

-- The position belongs to the kind too: the bank can sit where the bank is comfortable and the
-- backpack somewhere else, which is exactly what Bagnon's per-frame settings do.
function WR:SaveBagsPosition(kind)
	if not frame or not self:DB() then return end
	local point, _, relPoint, x, y = frame:GetPoint()
	if not point then return end
	local view = self:BagView(kind or WR.bagsViewKind)
	view.position = { point = point, relPoint = relPoint, x = x, y = y }
end

function WR:ApplyBagsPosition(kind)
	if not frame then return end
	local view = self:BagView(kind or self:BagViewKind())
	local saved = view.position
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
	-- the bank frame is made invisible, never hidden: hiding it ends the bank session on
	-- this client, and an ended session is an empty pane that never closes
	if self.TuckBankFrame then pcall(function() self:TuckBankFrame() end) end
end

-- mode: "bags" (default) or "bank". `bank` shows the live bank when it is open,
-- else the saved snapshot, which is the whole point of opening it on the road.
function WR:OpenBags(mode)
	local built = BuildBags()
	if not built then return false end
	bankSnapshotMode = (mode == "bank") and not (self.BankIsOpen and self:BankIsOpen())
	self:ApplyBagsPosition()
	frame:Show()
	self.bagsShown = true
	self:HideBlizzardBags()
	self:BagsUpdate()
	return true
end

-- Closing the bags at the bank closes the bank. Leaving the client's bank frame behind
-- meant the player closed one window and got another ("the original bank UI opens upon
-- close"), and an invisible bank frame they could not see or use.
function WR:CloseBank()
	local open = self.BankIsOpen and self:BankIsOpen()
	if open then pcall(function() WR:SaveBankSnapshot() end) end
	self.allowBankFrame = false
	bankOpen = false
	WR.bankFrameTucked = false
	WR.bankSignature = nil
	-- the client's window is left exactly as it is: hiding it here is what tainted it, and a
	-- tainted bank window cannot buy slots
	if self.bagsShown and frame and frame:IsShown() then pcall(function() WR:BagsUpdate() end) end
	return open and true or false
end

function WR:CloseBags()
	if not frame then return true end
	bankSnapshotMode = false
	frame:Hide()
	self.bagsShown = false
	-- the window going away takes the bank with it (OnHide calls CloseBank)
	if self.BankIsOpen and self:BankIsOpen() then
		pcall(function() self:CloseBank() end)
	end
	return true
end

function WR:ToggleBags()
	if frame and frame:IsShown() then return self:CloseBags() end
	return self:OpenBags()
end

-- ------------------------------------------------------------------ the bank
-- The bank is open when the client's own bank frame is shown — never because we remember
-- opening it. On this client hiding `BankFrame` ends the bank session while our pane stays
-- on screen: empty slots that look like an empty bank, and a pane that never closes. So the
-- frame is never hidden; it is made invisible (alpha 0, mouse off) so ours is the only one
-- on screen, and it keeps the session alive.
local function BankFrame()
	local bank = _G.BankFrame
	if type(bank) == "table" then return bank end
	return nil
end

function WR:BankIsOpen()
	local bank = BankFrame()
	if bank and bank.IsShown then
		local ok, shown = pcall(function() return bank:IsShown() end)
		if ok then return shown and true or false end
	end
	return bankOpen
end

-- Blizzard's bank window is *never touched*: no alpha, no mouse, no hide, no show, no move.
-- Any one of those from our code taints the window, and a tainted bank window is a bank the
-- player cannot buy slots from — the client answers `WarRoom has been blocked from an action
-- only available to the Blizzard UI: PurchaseBankTab()` and the Purchase button dies.
--
-- The cost is that the client's own bank window stays on screen at the banker, which is also
-- where the Purchase button lives. That is the honest trade: one extra window, and a bank you
-- can actually enlarge.
local function TuckBankFrame()
	return false
end
WR.TuckBankFrame = function(self) return TuckBankFrame() end

function WR:RestoreBankFrame()
	WR.bankFrameTucked = false
	return false
end

-- What the bank holds, as a cheap signature: the count of readable items and the total
-- of their stacks. Changes when the client fills the bank in, which is what the grid
-- watches for while the bank is open.
function WR:BankSignature()
	local total, items = 0, 0
	local maxBag = Num(_G.NUM_BAG_SLOTS) or 4
	local function scan(bag)
		local slots = RealSlots(bag)
		if slots <= 0 then return end
		total = total + slots
		for slot = 1, slots do
			local item = BagItem(bag, slot)
			if item then items = items + 1 end
		end
	end
	scan(WR:BankContainer())
	for bag = maxBag + 1, maxBag + 7 do scan(bag) end
	return items, total
end

-- Called every half second while the window is up (and once when the bank opens): reads
-- the bank, and rebuilds the grid if the answer changed. Without this, a bank whose slots
-- the client fills in a moment after BANKFRAME_OPENED stayed empty on screen.
function WR:BankTick()
	local open = self:BankIsOpen()
	if open and not bankOpen then
		bankOpen = true
		-- which container the bank really is (the items are not always in -1)
		pcall(function() WR:ProbeBanks() end)
		self.bankProbeAt = (_G.GetTime and GetTime()) or 0
		if self.bagsShown and frame then pcall(function() WR:OpenBags("bank") end) end
	end
	if not open and bankOpen then
		WR.allowBankFrame = false
		pcall(function() WR:SaveBankSnapshot() end)
		bankOpen = false
		if WR.bankFrameTucked then pcall(function() WR:RestoreBankFrame() end) end
		if self.bagsShown and frame then pcall(function() WR:BagsUpdate() end) end
		return "closed"
	end
	if not open then return nil end
	if not self.bagsShown or not frame then
		-- nothing of ours is on screen: the client's bank is the bank the player uses
		if WR.bankFrameTucked then pcall(function() WR:RestoreBankFrame() end) end
		return nil
	end
	pcall(function() TuckBankFrame() end)
	WR.bankFrameTucked = true
	-- the client can fill the bank a moment after the window opens, and on a custom client
	-- the items can appear in a different container than the one probed at open
	local now = (_G.GetTime and GetTime()) or 0
	if not self.bankProbeAt or (now - self.bankProbeAt) > 3 then
		pcall(function() WR:ProbeBanks() end)
		self.bankProbeAt = now
	end
	local items, total = self:BankSignature()
	local signature = tostring(items) .. "/" .. tostring(total)
	if signature ~= self.bankSignature then
		self.bankSignature = signature
		pcall(function() WR:BagsUpdate() end)
		return signature
	end
	return nil
end

-- Right-clicking a banker opens the client's gossip window, and the bank only opens
-- once you have picked "I would like to make a deposit." Nobody wants that click, so
-- the option is chosen for you. Three client shapes are covered:
--   * C_GossipInfo.GetOptions()      (modern: {name/title, gossipOptionID, icon})
--   * GossipTitleButton1..8:GetText() (classic)
--   * GossipOptionButton1..8:GetText() (the newer gossip frame)
-- and the option is picked through whichever Select call the client has.
local BANK_WORDS = { "deposit", "einzahlung", "einzahlen", "d\195\169p\195\180t", "depot",
	"dep\195\179sito", "deposito", "wp\197\130at", "wplat", "\208\178\208\186\208\187\208\176\208\180",
	"yat\196\177r", "inl\195\165g", "ins\195\164ttning", "bank" }

local function BankOption(text)
	if type(text) ~= "string" or text == "" then return false end
	local lower = string.lower(text)
	for _, word in ipairs(BANK_WORDS) do
		if string.find(lower, word, 1, true) then return true end
	end
	return false
end

local function GossipButtonText(index)
	for _, prefix in ipairs({ "GossipTitleButton", "GossipOptionButton" }) do
		local button = _G[prefix .. index]
		if button then
			if button.GetText then
				local ok, text = pcall(function() return button:GetText() end)
				if ok and type(text) == "string" and text ~= "" then return text end
			end
			for _, field in ipairs({ "Text", "text", "optionText" }) do
				if type(button[field]) == "string" and button[field] ~= "" then return button[field] end
			end
		end
	end
	return nil
end

local function SelectGossip(index)
	local api = _G.C_GossipInfo
	if api and type(api.SelectOption) == "function" then
		if pcall(api.SelectOption, index) then return true end
	end
	if type(_G.SelectGossipOption) == "function" then
		if pcall(_G.SelectGossipOption, index) then return true end
	end
	return false
end

local function GossipOptions()
	-- returns a list of { index, text }
	local out = {}
	local api = _G.C_GossipInfo
	if api and type(api.GetOptions) == "function" then
		local ok, options = pcall(api.GetOptions)
		if ok and type(options) == "table" then
			for index, option in ipairs(options) do
				if type(option) == "table" then
					out[#out + 1] = { index = index,
						text = option.name or option.title or option.text }
				elseif type(option) == "string" then
					out[#out + 1] = { index = index, text = option }
				end
			end
		end
	end
	if #out == 0 then
		local count = 0
		if type(_G.GetNumGossipOptions) == "function" then
			local ok, value = pcall(_G.GetNumGossipOptions)
			if ok then count = tonumber(value) or 0 end
		end
		if count <= 0 then count = 8 end
		for index = 1, count do
			out[#out + 1] = { index = index, text = GossipButtonText(index) }
		end
	end
	return out
end

local function GossipBlocked()
	if WR.gossipBlocked then return true end
	local db = WR.DB and WR:DB()
	return (db and db.gossipBlocked) and true or false
end

-- On a modern client gossip selection is protected: it must come from a hardware event,
-- so an add-on answering GOSSIP_SHOW gets "blocked from an action only available to the
-- Blizzard UI" and never opens the bank. There is nothing to fix — the player's own click
-- is the hardware event, and the bank opens a moment later. So we only auto-pick where
-- the client allows it (the classic shape), and otherwise say what to click.
local function GossipNeedsPlayerClick()
	if GossipBlocked() then return true end
	return _G.C_GossipInfo ~= nil
end
WR.GossipNeedsPlayerClick = function() return GossipNeedsPlayerClick() end

local function PickBankGossip()
	if GossipBlocked() then return nil end
	for _, option in ipairs(GossipOptions()) do
		if BankOption(option.text) then
			WR.bankGossip = { index = option.index, text = option.text }
			if SelectGossip(option.index) then
				WR:Config("banker: picked \"" .. tostring(option.text) .. "\"")
				return option.index
			end
			WR.bankGossipError = true
			WR:Config("banker: found the bank option but the client refused to select it")
			return nil
		end
	end
	return nil
end
WR.PickBankGossip = function() return PickBankGossip() end

-- Called by the watcher; says something useful when nothing matched, because "the banker
-- does nothing" is impossible to act on without knowing what the gossip offered.
function WR:HandleGossip()
	if GossipNeedsPlayerClick() then
		-- do not call the protected API at all: find out whether this is even a banker
		local bank = nil
		for _, option in ipairs(GossipOptions()) do
			if BankOption(option.text) then bank = option break end
		end
		if bank and not self.gossipHinted then
			self.gossipHinted = true
			self:Print(GOLD .. "banker|r " .. WHITE .. tostring(bank.text) .. "|r " .. GREY ..
				"— click it: this client only lets the player's own click open the bank, " ..
				"and my bank window takes over the moment it opens|r")
		end
		return nil
	end
	local picked = PickBankGossip()
	if picked then return picked end
	local seen = {}
	for _, option in ipairs(GossipOptions()) do
		if type(option.text) == "string" and option.text ~= "" then
			seen[#seen + 1] = tostring(option.index) .. ": " .. option.text
		end
	end
	if #seen > 0 and not self.gossipReported then
		self.gossipReported = true
		self:Config("gossip (no bank option): " .. table.concat(seen, " · "))
	end
	return nil
end

function WR:TakeOverBanker()
	if self.bankerHooked then return true end
	local watcher = CreateFrame("Frame", "WarRoomBankerWatch", UIParent)
	if not watcher then return false end
	watcher:RegisterEvent("GOSSIP_SHOW")
	watcher:SetScript("OnEvent", function(_, event)
		if event == "GOSSIP_SHOW" then
			WR.gossipReported = false
			WR.gossipHinted = false
			pcall(function() WR:HandleGossip() end)
		end
	end)
	self.bankerHooked = true
	self.bankerWatcher = watcher
	return true
end

-- The client's own bag windows: B, the backpack button, the four bag-slot buttons,
-- the bank — every entry point goes through ours instead.
function WR:TakeOverBagKeys()
	local function replace(name, handler)
		if type(_G[name]) == "function" and _G[name] ~= handler then
			_G[name .. "WarRoom"] = _G[name]
		end
		_G[name] = handler
	end
	local function open() if WR.OpenBags then WR:OpenBags() end end
	local function close() if WR.CloseBags then WR:CloseBags() end end
	local function toggle() if WR.ToggleBags then WR:ToggleBags() end end

	replace("ToggleBackpack", open)
	replace("OpenBackpack", open)
	replace("CloseBackpack", close)
	replace("OpenAllBags", open)
	replace("CloseAllBags", close)
	-- the click on one of the five bag buttons takes this road, not ToggleBackpack
	replace("ToggleBag", function() toggle() end)
	replace("OpenBag", function() open() end)
	replace("CloseBag", function() close() end)
	self.bagKeysTaken = true
	return true
end

-- Belt and braces: even if some other code shows Blizzard's frame directly, it is hidden
-- again the moment it appears and ours takes its place. This is what "the main bag menu
-- still exists" needed — overriding the key functions alone was not enough.
function WR:HookBlizzardFrames()
	for index = 1, 13 do
		local container = _G["ContainerFrame" .. index]
		if type(container) == "table" and container.HookScript and not container.warRoomHooked then
			container.warRoomHooked = true
			pcall(function()
				container:HookScript("OnShow", function(self)
					if WR.allowBankFrame then return end
					pcall(function() self:Hide() end)
					if WR.OpenBags then WR:OpenBags() end
				end)
			end)
		end
	end
	local bank = _G.BankFrame
	if type(bank) == "table" and bank.HookScript and not bank.warRoomHooked then
		bank.warRoomHooked = true
		pcall(function()
			bank:HookScript("OnShow", function()
				bankOpen = true
				-- the window is *not* touched: our pane opens beside it, so the Purchase button
				-- in it stays usable (a tainted bank window cannot buy slots)
				if WR.OpenBags then pcall(function() WR:OpenBags("bank") end) end
			end)
			bank:HookScript("OnHide", function()
				WR.allowBankFrame = false
				if WR.SaveBankSnapshot then pcall(function() WR:SaveBankSnapshot() end) end
			end)
		end)
	end
	self.blizzardFramesHooked = true
	return true
end

-- B opens the bags even if something else owns the binding, and a stray Blizzard
-- container frame is hidden the moment it appears: two bag windows is the bug, not a feature.
function WR:BagsOnLoad()
	local watcher = CreateFrame("Frame", "WarRoomBagsWatch", UIParent)
	watcher:RegisterEvent("PLAYER_LOGIN")
	watcher:SetScript("OnEvent", function()
		WR:TakeOverBagKeys()
		WR:HookBlizzardFrames()
	end)
	self.bagsWatcher = watcher
	pcall(function() WR:TakeOverBagKeys() end)
	pcall(function() WR:HookBlizzardFrames() end)
	return true
end

WR:BagsOnLoad()

-- start the banker watcher as soon as the file is read
WR:TakeOverBanker()

-- The only timer this file needs: the bank fills in a moment after the client opens it,
-- and a use the client ignored has to be noticed rather than hoped about. Twice a second.
local ticker
function WR:StartTick()
	if ticker then return ticker end
	local created = CreateFrame("Frame", "WarRoomTick", UIParent)
	if not created or not created.SetScript then return nil end
	local elapsed = 0
	created:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + (tonumber(delta) or 0.1)
		pcall(function() WR:CheckPendingUse() end)
		if elapsed >= 0.5 then
			elapsed = 0
			pcall(function() WR:BankTick() end)
		end
	end)
	ticker = created
	WR.ticker = created
	return ticker
end

WR:StartTick()
