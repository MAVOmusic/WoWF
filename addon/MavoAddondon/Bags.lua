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
	if self.GuildBankIsOpen and self:GuildBankIsOpen() then return "guild" end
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
local function SlotSize() return tonumber(WR.bagSlotSize) or SLOT_SIZE end
local HEADER = 42 -- centered search box plus a compact gap before the first grid
local FOOTER = 36 -- purse/free-space line and its bottom margin
local SECTION_STATUS = 22
local SECTION_GAP = 7
local SECTION_TOP_PAD = 7
local GUILD_TAB_HEIGHT = 26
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

local frame, searchBox, moneyText, freeText, bagsTitle, bankFreeText, bankSeparator
local bankSnapshotMode = false
local bankShopButton
local guildTabButtons = {}
local slotButtons = {}
local bankOpen = false
local guildBankOpenState = nil
local savedGuildBankUI = nil
local hookedGuildBankFrames = {}
local GuildBankItemCount
local GuildBankClickButton, GuildBankEmptySlot, GuildBankEmptyBagSlot, GuildBankNativeTab
-- A bank *visit* starts when the client says the bank opened, not when `IsShown()` starts
-- answering true: the event arrives first, and between the two this client answers
-- `GetContainerNumSlots(-1)` with whatever it feels like (80 on the player's client). Treating
-- that gap as "not at the bank" made the pane trust that first answer and draw 80 rows.
WR.bankVisit = false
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
	local probe, best, bestItems, exactMain = {}, -1, 0, nil
	local previous = tonumber(self.bankContainerID)
	local previousSlots = previous and BagSlots(previous) or 0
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
		-- The live-verified bank is 48 slots. Prefer that exact main-store capacity over
		-- item counts (which change as the player moves things) and over the -1 decoy.
		if slots == 48 and not exactMain then exactMain = id end
		if slots > 0 and slots <= 48 and items > bestItems then best, bestItems = id, items end
	end
	-- A chosen 48-slot container stays chosen even if it is emptied. If the client does not
	-- report that size, keep the prior live ID while it still exists; only then fall back to
	-- the most populated plausible container. Never let changing contents reorder storage.
	if exactMain then best = exactMain
	elseif previous and previousSlots > 0 then best = previous end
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
	if not ((WR.BankIsOpen and WR:BankIsOpen()) or WR.bankVisit) then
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

-- The equipped bag's own link: an item, with a name, in the bank-bag slot. This is the one piece
-- of evidence a client cannot fake by accident.
local function BankBagLink(bag)
	if type(_G.ContainerIDToInventoryID) ~= "function" or type(_G.GetInventoryItemLink) ~= "function" then
		return nil
	end
	local okID, invID = pcall(_G.ContainerIDToInventoryID, bag)
	if not okID or not invID then return nil end
	local ok, link = pcall(_G.GetInventoryItemLink, "player", invID)
	if not ok or type(link) ~= "string" or link == "" then return nil end
	return link
end

-- Does a bank-bag container really hold a bag? A bag is drawn only when there is evidence a
-- client cannot invent:
--   * the equipped bag has a *link* (an item with a name), or
--   * something is in the container, and it is not another container's contents copied over.
-- A bare texture is not evidence: this client handed textures out for bank-bag ids with no bag
-- behind them, which is how 80 slots were drawn for a bank of 32.
-- Is this container nothing but the contents of the player's own bags, again? 0.5.21 counted 48
-- items in a bank bag for a bank the player cannot have: on this client a bank-bag id answers with
-- the union of what is in the bags, which is not a copy of any *one* container, so the mirror check
-- walked past it. Anything in that container that is not also in the bags makes it real.
local function BankBagRepeatsBags(bag, slots)
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local stock, seen = {}, 0
	for other = 0, personal do
		local limit = math.min(BANK_SCAN_LIMIT, math.max(BagSlots(other) or 0, slots))
		for slot = 1, limit do
			local item = BagItem(other, slot)
			if item and item.itemID then
				local key = tostring(item.itemID)
				stock[key] = (stock[key] or 0) + (Num(item.stackCount) or 1)
				seen = seen + 1
			end
		end
	end
	if seen == 0 then return false end
	local limit = math.min(slots, BANK_SCAN_LIMIT)
	local used = 0
	for slot = 1, limit do
		local item = BagItem(bag, slot)
		if item and item.itemID then
			used = used + 1
			local key = tostring(item.itemID)
			local have = stock[key] or 0
			if have <= 0 then return false end
			stock[key] = have - 1
		end
	end
	-- only a container that is *mostly* the bags' contents counts as a repeat: a real bank bag that
	-- happens to hold one of the same items is still a bank bag
	return used > 0 and (used * 5) >= (seen * 4)
end

local function BankBagExists(bag, slots)
	slots = slots or RealSlots(bag)
	if slots <= 0 then return false end
	-- An empty bag the player bought has to be believed on its free-slot count alone: it has no
	-- item to show, and the "this bag repeats the bank / the player's bags" tests both misfire on
	-- two empty containers (empty == empty). A real bag capacity — 8, 12, 14 … 40, never 1 and
	-- never 48 — on an empty bag is proof enough, and it is the one number the client hands out
	-- for a bag the player just bought. 0.5.24 could not see the player's new 12-slot bank bag
	-- because of exactly that misfire.
	local emptyFree = tonumber(BagFree(bag))
	if emptyFree and emptyFree >= 8 and emptyFree <= 40 and emptyFree % 2 == 0 and
		not BankBagHasItems(bag, slots) then
		return true
	end
	if BankBagIsMirror(bag, slots) then return false end
	if BankBagRepeatsBags(bag, slots) then return false end
	-- The client's own free-slot count is the number a bag that is not there cannot fake: a
	-- bank-bag slot the player has not bought answers nothing at all (nil), while a bag that is
	-- hanging in it answers its size. 0.5.20 drew 80 slots for a bank of 32 because an inventory
	-- *link* on the bag slot was taken as proof of a bag; the link is there for slot ids the
	-- client also reports as locked, so it proves nothing. No free count, no bag.
	local seen = WR.clientBankBags
	if seen and (seen[bag] or 0) > 0 then return true end
	if BankBagHasItems(bag, slots) then return true end
	-- A bag the player has bought is real even with nothing in it. What an *unbought* slot answers
	-- is nothing at all (0 slots), which is why this can be believed now: the number is the
	-- client's own free-slot count, and the sizes this client invents for locked slots are not
	-- sizes at all. 0.5.24 skipped the player's empty 12-slot bank bag for exactly this reason.
	-- A bought-but-empty bank bag is invisible to every other test: no link, no item, and the
	-- client will not say how many bag slots were bought. What it *does* answer is a free-slot
	-- count, and a bag's free slots are a bag capacity — 12, 14, 18, 20, never 1 and never 48.
	-- That is also what separates the real 12-slot bag from a bag slot that echoes the bank's own
	-- numbers back at us (48 slots, 47 items, 1 free — a capacity no bag has).
	local free = tonumber(BagFree(bag))
	if free and free >= 8 and free <= 40 and free % 2 == 0 then return true end
	return false
end

-- How many item buttons the client's own bank window is drawing per bag id. The client's
-- window is the arbiter for "is there a bag in that bank-bag slot": a slot it draws locked has
-- no item buttons, while a bag hanging there has as many as it has slots. 0.5.20 counted 48
-- slots for a bag the player's own bank window shows locked, because every *answer* the client
-- gave (link, claimed size, free slots) agreed with each other and none of them was the window.
function WR:ClientBankBagButtons()
	local frame = _G.BankFrame
	if type(frame) ~= "table" or type(frame.GetChildren) ~= "function" then return nil end
	local counts, total, seen = {}, 0, {}
	local function bagOf(button)
		local ok, id = pcall(function()
			if type(button.GetBagID) == "function" then return button:GetBagID() end
			return button.bagID
		end)
		if not ok then return nil end
		return tonumber(id)
	end
	local function isItemButton(button)
		local ok, name = pcall(function()
			return type(button.GetName) == "function" and button:GetName() or nil
		end)
		return ok and type(name) == "string" and string.find(name, "Item", 1, true) ~= nil
	end
	local function visit(parent, depth)
		if depth > 4 or type(parent) ~= "table" or seen[parent] then return end
		seen[parent] = true
		local ok, children = pcall(function() return parent:GetChildren() end)
		if not ok or type(children) ~= "table" then return end
		for _, child in ipairs(children) do
			if type(child) == "table" then
				if isItemButton(child) then
					local bag = bagOf(child)
					if bag then
						counts[bag] = (counts[bag] or 0) + 1
						total = total + 1
					end
				end
				visit(child, depth + 1)
			end
		end
	end
	visit(frame, 0)
	if total == 0 then return nil end
	counts.total = total
	return counts
end

-- How many bank bag slots this client says the player has bought. Zero means the seven slots in
-- the client's own bank window are the locked ones, and the extra container the client answers for
-- is not a bag at all: it is the rest of the bank.
function WR:BankBagSlotsBought()
	local api = _G.C_Container
	local fn = api and api.GetBankBagSlotCount
	if type(fn) ~= "function" then fn = _G.GetBankBagSlotCount end
	if type(fn) ~= "function" then return nil end
	local ok, count = pcall(fn)
	count = ok and Num(count) or nil
	return count
end

-- Every bank-bag slot the client says anything about, and what each source said about it. This
-- is the line the next screenshot has to be explainable by: if the pane and the client's window
-- disagree, one of these numbers is the reason, and it is printed with its name on it.
function WR:BankBagsReport()
	WR.clientBankBags = self:ClientBankBagButtons()
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local parts = {}
	if WR.clientBankBags then
		parts[#parts + 1] = "client window " .. tostring(WR.clientBankBags.total) .. " item buttons"
	end
	local mainBag = self:BankContainer()
	local mainSlots = RealSlots(mainBag)
	local live48Bank = mainBag ~= -1 and mainSlots == 48
	if mainSlots > 0 and not BankBagHasItems(mainBag, mainSlots) and not live48Bank then
		parts[#parts + 1] = GREY .. "container " .. tostring(mainBag) .. " holds nothing: not drawn|r"
	end
	if live48Bank then
		parts[#parts + 1] = "verified layout: main " .. tostring(mainBag) .. " 48 slots + bag #7 12 slots"
	end
	local bought = self:BankBagSlotsBought()
	parts[#parts + 1] = (bought == nil) and "bank bag slots bought: the client does not say" or
		("bank bag slots bought: " .. tostring(bought))
	for bag = personal + 1, personal + 7 do
		local slots = RealSlots(bag)
		if slots > 0 then
			local limit = math.min(BANK_SCAN_LIMIT, math.max(slots, 64))
			local used = ScanBank(bag, limit)
			local free = BagFree(bag)
			local bits = { "#" .. tostring(bag), tostring(slots) .. "s",
				tostring(free) .. " free", tostring(used) .. " items" }
			bits[#bits + 1] = BankBagLink(bag) and "link" or "no link"
			if BankBagIsMirror(bag, slots) then bits[#bits + 1] = "mirror" end
			if BankBagRepeatsBags(bag, slots) then bits[#bits + 1] = "repeats your bags" end
			local counted
			if live48Bank then
				counted = (bag == 7 and slots == 12 and BankBagExists(bag, slots))
				if not counted then bits[#bits + 1] = "excluded from verified 48+12 model" end
			else
				counted = BankBagExists(bag, slots)
			end
			bits[#bits + 1] = counted and "counted" or "skipped"
			parts[#parts + 1] = table.concat(bits, " ")
		end
	end
	if #parts == 0 then return "bank bags · nothing the client answers for" end
	return "bank bags · " .. table.concat(parts, " · ")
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
	-- Snapshot exactly the containers shown in the live bank pane. This excludes the -1
	-- decoy and any phantom 16-slot bank-bag response, while preserving the real empty 12-slot
	-- bag #7 as a visible empty snapshot grid.
	for _, holder in ipairs(self:BankHolders()) do record(holder.bag) end
	if #bags == 0 then return false end
	local db = self:DB()
	db.bankSnapshot = { at = time and time() or 0, bags = bags, items = items }
	self.bankSnapshotSavedAt = db.bankSnapshot.at
	return true
end

function WR:GuildBankIsOpen()
	if guildBankOpenState ~= nil then return guildBankOpenState end
	local frame = _G.GuildBankFrame
	if frame and type(frame.IsShown) == "function" then
		local ok, value = pcall(frame.IsShown, frame)
		return ok and value and true or false
	end
	return false
end

local function GuildBankSlotItem(tab, slot)
	local icon, count, locked, filtered, quality
	if type(_G.GetGuildBankItemInfo) == "function" then
		local ok, a, b, c, d, e = pcall(_G.GetGuildBankItemInfo, tab, slot)
		if ok then icon, count, locked, filtered, quality = a, b, c, d, e end
	end
	local link
	if type(_G.GetGuildBankItemLink) == "function" then
		local ok, value = pcall(_G.GetGuildBankItemLink, tab, slot)
		if ok then link = value end
	end
	if not link and (not icon or icon == "") then return nil end
	local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
	return { itemID = itemID, stackCount = Num(count) or 1, quality = quality or filtered,
		itemLink = link, iconTexture = icon, locked = locked }
end

GuildBankItemCount = function(tab, itemID)
	local total = 0
	local slots = tonumber(_G.MAX_GUILDBANK_SLOTS_PER_TAB) or 98
	for slot = 1, slots do
		local item = GuildBankSlotItem(tab, slot)
		if item and tonumber(item.itemID) == tonumber(itemID) then
			total = total + (Num(item.stackCount) or 1)
		end
	end
	return total
end

function WR:GuildBankGroup()
	if not self:GuildBankIsOpen() then return nil end
	local tab = 1
	if type(_G.GetCurrentGuildBankTab) == "function" then
		local ok, value = pcall(_G.GetCurrentGuildBankTab)
		if ok and type(value) == "number" then tab = value end
	end
	local slots = tonumber(_G.MAX_GUILDBANK_SLOTS_PER_TAB) or 98
	return { key = "guild", label = "Guild Bank", readonly = false, tab = tab,
		bags = { { bag = -100 - tab, slots = slots, guildTab = tab } } }
end

function WR:BagGroups()
	local groups = {}
	local guild = self:GuildBankGroup()
	if guild then groups[#groups + 1] = guild end
	local personal = {}
	local maxBag = Num(_G.NUM_BAG_SLOTS) or 4
	for bag = 0, maxBag do
		local slots = BagSlots(bag)
		if slots > 0 then
			personal[#personal + 1] = { bag = bag, slots = slots }
		end
	end
	if WR.BankIsOpen and WR:BankIsOpen() then
		-- A bank container is drawn only when it is *shown to exist*, and the one with the items
		-- comes first: see `BankHolders`.
		groups[#groups + 1] = { key = "bank", label = "Bank", bags = WR:BankHolders() }
	elseif bankSnapshotMode then
		local snapshot = self:BankSnapshot()
		if snapshot then groups[#groups + 1] = snapshot end
	end
	groups[#groups + 1] = { key = "bags", label = "Bags", bags = personal }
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
				elseif holder.guildTab then
					item = GuildBankSlotItem(holder.guildTab, slot)
				else
					item = BagItem(holder.bag, slot)
				end
				entries[#entries + 1] = { bag = holder.bag, slot = slot, item = item,
					guildTab = holder.guildTab, groupKey = group.key,
					readonly = group.readonly and true or false }
			end
		end
		layout[#layout + 1] = { key = group.key, label = group.label, entries = entries,
			readonly = group.readonly, at = group.at, tab = group.tab }
	end
	return layout
end

-- The number of rows the bank pane draws: the main container plus the bank bags that are shown
-- to exist. `/wr diag` prints this same number (`pane 32 slots`), because 0.5.18 drew
-- "BANK 80 slots" in a visit where diag measured 32 — two numbers with one truth between them.
function WR:BankRowCount()
	local main, bags = WR:BankRowSplit()
	return main + bags
end

-- The same count, split the way the player thinks about it: the bank's own slots, and the slots
-- that come from bank bags. A caption that says "80 slots" while all seven bag slots in the
-- client's window are padlocked deserves to say where the 80 came from.
-- The bank's containers, in the order the pane draws them: the ones that hold something first.
--
-- On this client the bank is two containers — `-1` (32 slots, empty) and one more (48 slots, full)
-- — and the client's own window draws them as one grid with the *filled* container at the top,
-- slot 1. Our pane drew them in id order, so a bank the player sees filled from the first slot
-- started with 32 empty ones. Same total, drawn in the order the player is looking at.
function WR:BankHolders()
	WR.clientBankBags = self:ClientBankBagButtons()
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local holders = {}
	local mainBag = self:BankContainer()
	local mainSlots = RealSlots(mainBag)
	-- On this client's verified layout, -1 is the 32-slot deposit-refusing decoy; the
	-- real 48-slot main store is another container and must remain present even when empty.
	local live48Bank = mainBag ~= -1 and mainSlots == 48
	if mainSlots > 0 and (live48Bank or BankBagHasItems(mainBag, mainSlots)) then
		holders[#holders + 1] = { bag = mainBag, slots = mainSlots, main = true }
	end
	for bag = personal + 1, personal + 7 do
		local slots = RealSlots(bag)
		local exists
		if live48Bank then
			-- Live diagnostics identify exactly one purchased empty container: bag #7, 12
			-- slots, 12 free. Other bank-bag IDs that echo 16/48 slots are not real bags
			-- on this client; allowing them made the grid 48 + 16 and remapped the bottom.
			exists = (bag == 7 and slots == 12 and BankBagExists(bag, slots))
		else
			exists = BankBagExists(bag, slots)
		end
		if slots > 0 and exists then
			holders[#holders + 1] = { bag = bag, slots = slots }
		end
	end
	-- Keep physical containers in a fixed order. Sorting filled containers first made the
	-- visual row order depend on current contents; the 48-slot main store and the purchased
	-- 12-slot bag could swap places as deposits changed their item counts, so the extra rows
	-- appeared to jump between destinations. The holder list already starts with the selected
	-- main store and then walks bank-bag IDs in ascending order: never reorder it by contents.
	for _, holder in ipairs(holders) do
		holder.items = BankBagHasItems(holder.bag, holder.slots) and true or false
	end
	return holders
end

function WR:BankRowSplit()
	WR.clientBankBags = self:ClientBankBagButtons()
	-- `RealSlots` answers (size, free) and the free count can be nil: take the first value only
	local main = RealSlots(WR:BankContainer()) or 0
	main = math.max(0, main)
	local holders = self:BankHolders()
	local bags = 0
	for index = 2, #holders do bags = bags + (holders[index].slots or 0) end
	main = holders[1] and (holders[1].slots or 0) or 0
	-- The client says how many bank bag slots are bought. None bought means those extra slots are
	-- not bags: they are the rest of the bank, and calling them "in bank bags" made a bank of 80
	-- look like a bank of 32 with 48 invented ones.
	if bags > 0 and self:BankBagSlotsBought() == 0 then
		main = main + bags
		bags = 0
	end
	return main, bags
end

-- How many item buttons the client's own bank window is drawing. Read-only — a walk over the
-- children of `BankFrame` — and the one number the player can check against the window in front of
-- them, so a disagreement with our measurement is worth printing rather than arguing about.
function WR:ClientBankButtons()
	local frame = _G.BankFrame
	if type(frame) ~= "table" or type(frame.GetChildren) ~= "function" then return nil end
	local count, seen = 0, {}
	local function visit(parent, depth)
		if depth > 4 or type(parent) ~= "table" or seen[parent] then return end
		seen[parent] = true
		local ok, children = pcall(function() return parent:GetChildren() end)
		if not ok or type(children) ~= "table" then return end
		for _, child in ipairs(children) do
			if type(child) == "table" then
				local okName, name = pcall(function()
					return child.GetName and child:GetName() or nil
				end)
				if okName and type(name) == "string" and string.find(name, "Item", 1, true) then
					count = count + 1
				end
				visit(child, depth + 1)
			end
		end
	end
	visit(frame, 0)
	if count == 0 then return nil end
	return count
end

local function RowsFor(count, columns)
	if count <= 0 then return 1 end
	return math.ceil(count / (columns or COLUMNS))
end

local function BagsHeight(columns, slotSize)
	slotSize = slotSize or SlotSize()
	local rows, sections, guildTabs = 0, 0, false
	for _, group in ipairs(WR:BagLayout()) do
		rows = rows + RowsFor(#group.entries, columns)
		if group.key == "bank" or group.key == "guild" then sections = sections + 1 end
		if group.key == "guild" then guildTabs = true end
	end
	return HEADER + (guildTabs and GUILD_TAB_HEIGHT or 0) + (rows * (slotSize + SLOT_GAP)) +
		(sections * (SECTION_STATUS + SECTION_GAP)) + FOOTER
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
--   namespace    C_Container.UseContainerItem   (retail, and the shims that copy it)
--   global       _G.UseContainerItem            (clients that still expose it)
--   clientbutton the client's own item button for that slot, pressed (`:Click`)
--   byname       _G.UseItemByName               (vanilla: the first match in the bags)
--   blizzard     ContainerFrameItemButton_OnClick  (last, because it stands in for the client)
--
-- The order is the fix, and 0.5.18 had it exactly backwards. `blizzard` means running Blizzard's
-- own handler, which reaches for globals and windows a shimmed client does not have — and
-- supplying them means writing into Blizzard's tables (`AuctionHouseFrame`, `MerchantFrame`,
-- `ItemButtonUtil`, `C_ItemSocketInfo`…). An addon that has written into a Blizzard frame is
-- tainted, and a tainted addon is exactly what the client answers with "WarRoom has been blocked
-- from an action only available to the Blizzard UI": the pop-up the player has been getting.
-- So the plain API call goes first, from the click itself — the click *is* the hardware event
-- the client asks for — and nothing Blizzard owns is touched on the way there.
--
-- A mechanism that raises is dropped at once; a mechanism that stays silent (the client popped
-- "blocked" and did nothing) is dropped when the stack is still there a moment later. Either way
-- it is never tried again this session, because the pop-up is the client talking and repeating
-- it is the bug.
local USE_ORDER = { "namespace", "global", "clientbutton", "byname", "blizzard" }
local useFailed = {}
local useNoted = {}
-- Mechanisms this client has *popped a block over*. A block is the client talking, and asking a
-- second time pops the same window on the player's screen: `/wr use` is a report, not a reason to
-- raise it again.
local useBlocked = {}

local useButton
local function SecureButton()
	if useButton ~= nil then return useButton or nil end
	useButton = false
	local created
	local ok, err = pcall(function()
		created = CreateFrame("Button", "WarRoomUseItem", UIParent, "SecureActionButtonTemplate")
	end)
	if not ok or not created then
		-- Keep the client's own reason. "This client has no SecureActionButtonTemplate" is a
		-- guess; a failed CreateFrame is evidence, and the two need different fixes.
		WR.secureCreateError = not ok and ("CreateFrame: " .. tostring(err)) or
			"CreateFrame returned nil"
		WR.secureTemplateMissing = true
		return nil
	end
	-- a client without secure templates hands back a plain frame (or a stub): the template
	-- is only real if attributes can be written AND read back
	if type(created.SetAttribute) ~= "function" or type(created.GetAttribute) ~= "function" then
		WR.secureCreateError = "created frame has no SetAttribute/GetAttribute"
		WR.secureTemplateMissing = true
		return nil
	end
	local probe, probeErr
	local okProbe
	okProbe, probeErr = pcall(function()
		created:SetAttribute("warroomprobe", "yes")
		probe = created:GetAttribute("warroomprobe")
	end)
	if not okProbe or probe ~= "yes" then
		WR.secureCreateError = "SetAttribute probe failed" ..
			(probeErr and (" · " .. tostring(probeErr)) or "")
		WR.secureTemplateMissing = true
		return nil
	end
	WR.secureCreateError = nil
	WR.secureTemplateMissing = nil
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
	useBlocked = {}
	self.useWinner, self.usedCount, self.pendingUse = nil, nil, nil
	self.useWarned, self.pendingForced = nil, nil
	self.secureUseForm = "slot"
	self.secureNoEffect, self.secureLastNoEffect = nil, nil
	self.bankTransferCount, self.bankTransferLast = nil, nil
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

-- A secure action button does not fire on the same mouse edge as an ordinary button. The
-- client's own SecureActionButton_OnClick runs when
--
--   clickAction = (down and useOnKeyDown) or (not down and not useOnKeyDown)
--
-- with `useOnKeyDown` defaulting to the ActionButtonUseKeyDown cvar. A bag slot registered
-- for RightButtonUp therefore never runs its action while that cvar is on: the down edge is
-- not registered, and the up edge is the wrong edge. The button is still clicked, so the
-- addon's own OnClick hook runs and the item sits there — exactly the live 0.5.26 report
-- `the client did not run the armed macro`.
--
-- Our slot says `useOnKeyDown = false` explicitly and registers both right-button edges.
-- That is deterministic twice over: with the attribute honoured the action runs on release;
-- on a client that ignores it, the down edge is registered too, so the cvar can only choose
-- which one of the two runs the macro — never whether it runs at all.
local function ClientUsesKeyDown()
	if type(_G.GetCVarBool) == "function" then
		local ok, value = pcall(_G.GetCVarBool, "ActionButtonUseKeyDown")
		if ok then return value and true or false end
	end
	return nil
end

function WR:SecureUseEdgeStatus()
	local cvar = ClientUsesKeyDown()
	local cvarText = (cvar == nil) and "the client does not say" or
		(cvar and "on" or "off")
	return "RightButtonDown+Up with useOnKeyDown=false (ActionButtonUseKeyDown is " ..
		cvarText .. ")"
end

-- the item as this slot sees it right now, so a use can be checked against it
local TransferDestinationCount
local function SlotItem(bag, slot)
	local item = BagItem(bag, slot)
	if type(item) ~= "table" then return nil end
	return item
end

local function SecureTransferMoved(button, itemID, count, destinationCount)
	local item = button and button.guildSource and GuildBankSlotItem(button.guildTab, button.slot) or
		(button and SlotItem(button.bag, button.slot))
	local sourceChanged = (not item) or (item.itemID ~= itemID) or
		((count or 1) > (Num(item.stackCount) or 1))
	local afterDestination = TransferDestinationCount(button or {}, itemID, true)
	return sourceChanged and afterDestination > (destinationCount or 0), afterDestination
end

-- What a right click on a bag slot is, and who performs it.
--
-- 0.5.16–0.5.18 armed these buttons with the secure `item` action — `type2 = "item"`, `item = "0 1"`
-- — and this client did nothing with it: the secure *item* action goes through `UseItemByName`,
-- which this client does not have (`use api: C.UseContainerItem · UseItemByName missing`).
-- 0.5.24–0.5.25 armed a macro on the right button (`type2`) and hooked our handler after the
-- client's, and the probe showed the client never ran that macro either: the click landed on the
-- client's own item button, whose secure action is the client's `/use`.
--
-- So the slot the player actually right-clicks is our secure button, and `type = "macro"` is the
-- action it runs: a hardware click makes the client run the probe and the `/use` lines as the
-- *client*, not as us. Our code no longer asks for the protected action — the player's click
-- does — which is also why nothing pops "WarRoom has been blocked from an action only available
-- to the Blizzard UI".
-- Did the client actually run the macro we armed? A macro cannot print into our state, but it can
-- *click a button of ours*: `/click <name>` is the oldest macro command there is. So the armed text
-- starts with `/click WarRoomSecureProbe`, and if that button's OnClick ever fires we know the
-- client ran the macro — which is the difference between "the client ignores secure actions" and
-- "the macro ran and its /use line did nothing". Every earlier version guessed at that difference.
local function ProbeButton()
	if WR.secureProbe then return WR.secureProbe end
	local ok, button = pcall(function()
		return CreateFrame("Button", "WarRoomSecureProbe", UIParent)
	end)
	if not ok or not button then return nil end
	pcall(function()
		button:SetSize(1, 1)
		button:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -200, -200)
		button:SetAlpha(0)
		button:EnableMouse(false)
		button:Show()
	end)
	button:SetScript("OnClick", function()
		WR.secureProbeCount = (WR.secureProbeCount or 0) + 1
		WR.secureProbeAt = (_G.GetTime and GetTime()) or 0
	end)
	WR.secureProbe = button
	return button
end

local cachedBankContainerIDs
local cachedTransferCounts = {}
local function BankContainerIDs()
	if cachedBankContainerIDs then return cachedBankContainerIDs end
	local ids = {}
	local main = WR.BankContainer and WR:BankContainer() or -1
	ids[main] = true
	if WR.BankHolders then
		local ok, holders = pcall(WR.BankHolders, WR)
		if ok and type(holders) == "table" then
			for _, holder in ipairs(holders) do
				if holder and holder.bag ~= nil then ids[holder.bag] = true end
			end
		end
	end
	cachedBankContainerIDs = ids
	return ids
end

local function ItemCountInContainers(itemID, containers)
	local total = 0
	for bag in pairs(containers or {}) do
		for slot = 1, math.min(BagSlots(bag) or 0, BANK_SCAN_LIMIT) do
			local item = BagItem(bag, slot)
			if item and tonumber(item.itemID) == tonumber(itemID) then
				total = total + (Num(item.stackCount) or 1)
			end
		end
	end
	return total
end

TransferDestinationCount = function(button, itemID, refresh)
	local destination, side = {}, "bank"
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	if button.transferKind == "guildDeposit" then
		side = "guild:" .. tostring(button.guildTab or 1)
	elseif button.transferKind == "guildWithdraw" then
		side = "bags"
		for bag = 0, personal do destination[bag] = true end
	else
		local bankIDs = BankContainerIDs()
		if bankIDs[button.bag] then
			side = "bags"
			for bag = 0, personal do destination[bag] = true end
		else
			destination = bankIDs
		end
	end
	local cacheKey = side .. ":" .. tostring(itemID)
	if not refresh and cachedTransferCounts[cacheKey] ~= nil then
		return cachedTransferCounts[cacheKey]
	end
	local count
	if button.transferKind == "guildDeposit" then
		count = GuildBankItemCount and GuildBankItemCount(button.guildTab or 1, itemID) or 0
	else
		count = ItemCountInContainers(itemID, destination)
	end
	if not refresh then cachedTransferCounts[cacheKey] = count end
	return count
end

-- The live client rejected item-name macro options and link/id variants in its own chat.
-- Use only the exact bag/slot spelling, which is also the food form live-confirmed in 0.5.31.
-- This is an item-use action, not a bank transfer; bank slots are never armed with it.
local function SecureUseLine(button)
	if button.bag == nil or button.slot == nil then return nil, nil end
	return "/use " .. tostring(button.bag) .. " " .. tostring(button.slot), "slot"
end

function WR:SecureUseForm()
	return "slot"
end

local function ArmSecure(button, item, readonly, transfer)
	if not button then return false end
	local want, form
	if item and not readonly then
		if not ProbeButton() then
			want = nil
		elseif transfer == "guildWithdraw" then
			-- A right-click on Blizzard's guild-bank slot opens its menu; it does not
			-- withdraw the item. Match the ordinary shift-click transfer with two native
			-- item-button clicks: pick the guild item up, then place it in an empty bag slot.
			local native = GuildBankClickButton and GuildBankClickButton(button.guildTab, button.slot)
			local targetBag, targetSlot
			if GuildBankEmptyBagSlot then
				targetBag, targetSlot = GuildBankEmptyBagSlot(item.itemID, Num(item.stackCount) or 1)
			end
			local destination = targetBag ~= nil and targetSlot and WR.BlizzardClickButton and
				WR.BlizzardClickButton(targetBag, targetSlot, "ContainerFrameItemButtonTemplate")
			local sourceName = native and type(native.GetName) == "function" and native:GetName()
			local destinationName = destination and type(destination.GetName) == "function" and destination:GetName()
			if sourceName and destinationName then
				want = "/click " .. sourceName .. " LeftButton\n/click " .. destinationName ..
					" LeftButton\n/click WarRoomSecureProbe"
				form = "guild-bank-withdraw"
			end
		elseif transfer == "guildDeposit" then
			local source = WR.BlizzardClickButton and
				WR.BlizzardClickButton(button.bag, button.slot, "ContainerFrameItemButtonTemplate")
			local destinationSlot = GuildBankEmptySlot and GuildBankEmptySlot(button.guildTab)
			local destination = destinationSlot and GuildBankClickButton and
				GuildBankClickButton(button.guildTab, destinationSlot)
			local sourceName = source and type(source.GetName) == "function" and source:GetName()
			local destinationName = destination and type(destination.GetName) == "function" and destination:GetName()
			if sourceName and destinationName then
				-- The player's secure click lifts the item with Blizzard's native bag handler,
				-- then places it into an empty native guild-bank slot. No addon code calls the
				-- protected pickup/store APIs.
				want = "/click " .. sourceName .. " LeftButton\n/click " .. destinationName ..
					" LeftButton\n/click WarRoomSecureProbe"
				form = "guild-bank-deposit"
			end
		elseif transfer then
			-- Route through the client's own ContainerFrame item-button handler. The macro
			-- /click originates from the player's secure right-click, so this is the same
			-- hardware-driven path as the native bank button, not an addon call to a protected
			-- transfer API. The bank frame stays shown (WarRoom only fades it), preserving the
			-- live bank context that the handler reads.
			local proxy = WR.BlizzardClickButton and
				WR.BlizzardClickButton(button.bag, button.slot, "ContainerFrameItemButtonTemplate")
			local name = proxy and type(proxy.GetName) == "function" and proxy:GetName()
			if name then
				want = "/click " .. name .. " RightButton\n/click WarRoomSecureProbe"
				form = "client-transfer"
			end
		else
			-- Away from a bank, the exact bag/slot is the client's secure item-use path.
			local useLine, usedForm = SecureUseLine(button)
			if useLine then
				want = useLine .. "\n/click WarRoomSecureProbe"
				form = usedForm
			end
		end
		if want then button.secureProbeAtArm = WR.secureProbeCount or 0 end
	end
	button.secureTransfer = transfer and true or nil
	-- the state of the slot *before* the click: the click itself may consume it
	if item then
		button.secureItem = { itemID = tonumber(item.itemID), count = Num(item.stackCount) or 1,
			destinationCount = transfer and TransferDestinationCount(button, item.itemID) or nil }
	else
		button.secureItem = nil
	end
	if button.secureMacro == want then return want ~= nil end
	if InCombatLockdown and InCombatLockdown() then return button.secureMacro ~= nil end
	if type(button.SetAttribute) == "function" then
		local okSet, errSet = pcall(function()
			-- The right click *is* the secure action, on WarRoom's own slot button. Arm both
			-- the per-button attributes (`type2`/`macrotext2`) and the plain ones, because
			-- secure templates differ in which they resolve first. Only the right button is
			-- registered, so the left is free for pick-up.
			button:SetAttribute("type", want and "macro" or nil)
			button:SetAttribute("macrotext", want)
			button:SetAttribute("type2", want and "macro" or nil)
			button:SetAttribute("macrotext2", want)
			-- The live 0.5.26 failure was the mouse edge, not the macro text: with the
			-- client's ActionButtonUseKeyDown on, an action registered only for the up
			-- edge is never run. The slot is explicitly an up-edge button.
			button:SetAttribute("useOnKeyDown", false)
			-- an older version's plain item action is not wanted on the same button
			button:SetAttribute("item", nil)
			button:SetAttribute("bag", nil)
			button:SetAttribute("slot", nil)
		end)
		if not okSet then
			WR.secureAttributeError = tostring(errSet)
		else
			WR.secureAttributeError = nil
		end
	end
	button.secureMacro, button.secureUse = want, want
	button.secureUseForm = form
	button.secureUseOnKeyDown = false
	button.secureClientUseOnKeyDown = ClientUsesKeyDown()
	if want then WR.secureArmed = true end
	return want ~= nil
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
	if template then
		-- A secure /click can invoke the client's item-button handler without the proxy
		-- covering WarRoom's visible slot. Keep this addon-owned proxy shown, transparent,
		-- and offscreen; its parent/ID pair matches the native container-button convention.
		pcall(function()
			button.bagID, button.slotIndex = bag, slot
			parent:SetSize(1, 1)
			parent:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -300, -300)
			parent:SetAlpha(0)
			parent:Show()
			button:SetSize(1, 1)
			button:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
			button:SetAlpha(0)
			button:EnableMouse(true)
			button:Show()
		end)
	end
	return button
end

WR.BlizzardClickButton = function(bag, slot, template) return ClickButton(bag, slot, template) end


local function GuildBankNativeSlot(tab, slot)
	local guild = _G.GuildBankFrame
	if not guild or not slot then return nil end
	local perColumn = tonumber(_G.NUM_SLOTS_PER_GUILDBANK_GROUP) or 14
	local column = math.floor((slot - 1) / perColumn) + 1
	local row = ((slot - 1) % perColumn) + 1
	local columnFrame = guild.Columns and guild.Columns[column]
	local button = columnFrame and columnFrame.Buttons and columnFrame.Buttons[row]
	if not button then
		button = _G["GuildBankColumn" .. column .. "Button" .. row] or
			_G["GuildBankFrameColumn" .. column .. "Button" .. row]
	end
	if not button or type(button.GetName) ~= "function" then return nil end
	if WR:GuildBankIsOpen() and type(_G.GetCurrentGuildBankTab) == "function" then
		local ok, current = pcall(_G.GetCurrentGuildBankTab)
		if ok and current ~= tab then return nil end
	end
	return button
end

GuildBankClickButton = function(tab, slot)
	return GuildBankNativeSlot(tab, slot)
end

GuildBankNativeTab = function(tab)
	local guild = _G.GuildBankFrame
	local tabFrame = guild and guild.BankTabs and guild.BankTabs[tab]
	local button = tabFrame and (tabFrame.Button or tabFrame)
	if not button then
		tabFrame = _G["GuildBankTab" .. tostring(tab)]
		button = tabFrame and (tabFrame.Button or tabFrame)
	end
	if not button and tab then button = _G["GuildBankTab" .. tostring(tab) .. "Button"] end
	if not button or type(button.GetName) ~= "function" then return nil end
	return button
end

GuildBankEmptySlot = function(tab)
	if not tab or type(_G.GetGuildBankItemInfo) ~= "function" then return nil end
	local canDeposit
	if type(_G.GetGuildBankTabInfo) == "function" then
		local ok, _, _, _, allowed = pcall(_G.GetGuildBankTabInfo, tab)
		if ok then canDeposit = allowed end
	end
	if canDeposit == false then return nil end
	local slots = tonumber(_G.MAX_GUILDBANK_SLOTS_PER_TAB) or 98
	for slot = 1, slots do
		local item = GuildBankSlotItem(tab, slot)
		if not item then
			local _, _, locked = _G.GetGuildBankItemInfo(tab, slot)
			if not locked then return slot end
		end
	end
	return nil
end

-- The destination is an empty personal bag slot or a matching stack with enough room.
-- The native container button is the second half of the secure macro; addon Lua never
-- calls PickupContainerItem or another protected pickup/store API.
GuildBankEmptyBagSlot = function(itemID, incoming)
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local emptyBag, emptySlot
	local metadata = WR.ItemInfo and WR:ItemInfo(itemID)
	local maxStack = metadata and Num(metadata.maxStack)
	incoming = Num(incoming) or 1
	for bag = 0, personal do
		for slot = 1, math.min(BagSlots(bag) or 0, BANK_SCAN_LIMIT) do
			local existing = BagItem(bag, slot)
			if not existing then
				if emptyBag == nil then emptyBag, emptySlot = bag, slot end
			elseif maxStack and maxStack > 1 and tonumber(existing.itemID) == tonumber(itemID) and
				(Num(existing.stackCount) or 1) + incoming <= maxStack then
				-- Prefer an exact-fit stack merge; otherwise use the first empty slot below.
				return bag, slot
			end
		end
	end
	return emptyBag, emptySlot
end

-- `C_Container.UseContainerItem(bag, slot, unit, bankType, reagentBank)` reads the bank type from
-- the bank window, and the bank window is *read*: the value is taken when the client offers it
-- and left nil when it does not. Writing a method into Blizzard's bank window (0.5.18 did) taints
-- it, and a tainted bank window cannot buy slots.
local function BankTypeValue()
	local frame = _G.BankFrame
	if type(frame) == "table" and type(frame.GetActiveBankType) == "function" then
		local ok, value = pcall(frame.GetActiveBankType, frame)
		if ok then return value end
	end
	return nil
end

-- The client's own item button, pressed the way an addon presses anything. This is what a bag
-- addon that works on a locked-down client actually does: it never calls the use API at all — it
-- presses the button Blizzard made, on the frame Blizzard made it on, so the client is running its
-- own code with its own state. Our synthetic button is only ever as good as our guess of the
-- handler's shape; this one is the real thing.
-- Where a button says it is: retail's `GetBagID`/`GetSlotID`, the `bagID`/`slotIndex` fields the
-- item-button mixin carries, or 3.3.5's "the parent's ID is the bag, mine is the slot". A frame is
-- only ever considered if it also looks like an item button, because pressing the wrong button is
-- worse than pressing none.
local function ButtonLooksLikeItem(frame)
	local name = frame.GetName and frame:GetName() or nil
	if type(name) ~= "string" then return false end
	-- The client's bag item buttons live in a container window: `ContainerFrame…Item…`,
	-- `BankFrameItem…`, `BankFrameBag…Item…`. Without this a scan of the whole UI finds the mail
	-- attachment button (`OpenMailAttachmentButton1`, which also answers GetBagID) and calls it
	-- "the client's item button for bag 0 slot 1" — which it is not.
	if not (string.find(name, "Container", 1, true) or string.find(name, "Bank", 1, true)) then
		return false
	end
	if string.find(name, "Item", 1, true) or string.find(name, "Slot", 1, true) then
		return true
	end
	return frame.bagID ~= nil and type(frame.GetBagID) == "function"
end

local function ButtonIsAt(frame, bag, slot)
	if type(frame.GetBagID) == "function" then
		local okBag, gotBag = pcall(frame.GetBagID, frame)
		if okBag and tonumber(gotBag) == bag then
			if type(frame.GetSlotID) ~= "function" then return true end
			local okSlot, gotSlot = pcall(frame.GetSlotID, frame)
			if okSlot and tonumber(gotSlot) == slot then return true end
		end
	end
	if frame.bagID ~= nil and tonumber(frame.bagID) == bag then
		if frame.slotIndex == nil or tonumber(frame.slotIndex) == slot then return true end
	end
	if type(frame.GetParent) == "function" and type(frame.GetID) == "function" then
		local ok, hit = pcall(function()
			local parent = frame:GetParent()
			return parent and type(parent.GetID) == "function" and
				tonumber(parent:GetID()) == bag and tonumber(frame:GetID()) == slot
		end)
		if ok and hit then return true end
	end
	return false
end

-- The client's own item button for a bag slot. This client has no `ContainerFrame1Item1` at all —
-- its bags are drawn by its own code, under its own names — so the button is *found*, not assumed.
-- Reads only: nothing is written into any frame the client owns.
local function FindClientButton(bag, slot, report)
	local name = "ContainerFrame" .. tostring(bag + 1) .. "Item" .. tostring(slot)
	local direct = _G[name]
	if type(direct) == "table" and type(direct.Click) == "function" then
		return direct, name
	end
	local found = {}
	for key, value in pairs(_G) do
		if type(key) == "string" and type(value) == "table" and
			type(value.Click) == "function" and #found < 6 then
			local ok, hit = pcall(function()
				return ButtonLooksLikeItem(value) and ButtonIsAt(value, bag, slot)
			end)
			if ok and hit then found[#found + 1] = { name = key, button = value } end
		end
	end
	if #found == 0 then return nil, nil end
	if report then
		local names = {}
		for _, entry in ipairs(found) do names[#names + 1] = entry.name end
		return found[1].button, found[1].name, table.concat(names, ", ")
	end
	return found[1].button, found[1].name
end
WR.FindClientButton = FindClientButton

local function ClientButtonUse(bag, slot)
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	if bag < 0 or bag > personal then return false, "unavailable" end
	local button, name = FindClientButton(bag, slot)
	if type(button) ~= "table" or type(button.Click) ~= "function" then
		return false, "no client item button for bag " .. tostring(bag) .. " slot " .. tostring(slot)
	end
	WR.clientButtonUsed = name
	local before = SlotItem(bag, slot)
	local beforeCount = before and (tonumber(before.stackCount) or 1) or 0
	local ok, err = pcall(function() button:Click("RightButton") end)
	if not ok then return false, tostring(err) end
	-- the button is the client's, so the same rule as everywhere else: believe it only when the
	-- stack moved
	local after = SlotItem(bag, slot)
	local afterCount = after and (tonumber(after.stackCount) or 1) or 0
	if not after or afterCount < beforeCount or (before and after and after.itemID ~= before.itemID) then
		return true, nil, true
	end
	return true
end

-- Blizzard's own bag-slot click handler, as the *last* resort: it is what Bagnon calls, and it
-- is the client acting with every protection the client has.
--
-- It used to be helped along here — the merchant and auction branches answered "not shown", and
-- the modern globals it reaches for (`BankUtil_IsAccountBankDepositRefundable`, `ItemButtonUtil`,
-- `C_ItemSocketInfo`, the bank window's own `GetActiveBankType`) were supplied for the length of
-- the call. Every one of those writes landed in a table Blizzard owns, and an addon that has
-- written into a Blizzard frame is tainted for the rest of the session: from then on the client
-- answers its protected calls with "blocked from an action only available to the Blizzard UI" —
-- the pop-up the player kept getting, and the reason the plain API call after it was refused too.
--
-- So the handler is called as it is: no globals supplied, no windows muted, nothing written into
-- anything Blizzard owns. If this client's handler cannot run for a bag click, the cascade has
-- already reported that in words, and the addon does not patch the client to get its way.
local function BlizzardUse(bag, slot)
	local fn = _G.ContainerFrameItemButton_OnClick
	if type(fn) ~= "function" then return false, "missing" end
	local last
	for _, template in ipairs({ false, "ContainerFrameItemButtonTemplate" }) do
		local button = ClickButton(bag, slot, template)
		if button then
			local before = BagItem(bag, slot)
			local beforeCount = before and (tonumber(before.stackCount) or 1) or 0
			local function wentDown()
				local after = BagItem(bag, slot)
				local afterCount = after and (tonumber(after.stackCount) or 1) or 0
				return (not after) or (beforeCount > 1 and afterCount < beforeCount) or
					(before and after and after.itemID ~= before.itemID)
			end
			-- mainline handlers take the button as `self`; vanilla ones read the global `this`.
			-- The first shape is the current one, and the second is only reached when the first
			-- left the stack alone, so a client that answers the first call is never asked twice.
			local ok, err = pcall(fn, button, "RightButton")
			if ok and wentDown() then
				WR.blizzardVariant = template and "at the client's own item-button template" or nil
				return true
			end
			local previous = _G["this"]
			_G["this"] = button
			local ok2, err2 = pcall(fn, "RightButton")
			_G["this"] = previous
			if ok2 and wentDown() then
				WR.blizzardVariant = template and "at the client's own item-button template" or nil
				return true
			end
			-- a shape that raised is worth reporting *even if the other shape answered
			-- politely and did nothing*: "Unavailable/ContainerFrame.lua:1554: attempt to call a
			-- nil value" is the sentence that explains the client, "did nothing" is not
			last = tostring(err2 or err or "did nothing")
		else
			last = "unavailable"
		end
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
	if name == "global" then
		local fn = _G.UseContainerItem
		if type(fn) ~= "function" then return false, "missing" end
		return pcall(fn, bag, slot)
	end
	if name == "clientbutton" then
		return ClientButtonUse(bag, slot)
	end
	if name == "namespace" then
		local api = _G.C_Container
		local fn = api and api.UseContainerItem
		if type(fn) ~= "function" then return false, "missing" end
		-- The player's client is Mainline-derived: Blizzard's own handler calls
		-- `UseContainerItem(bagID, slotIndex, unit, bankType, isReagentBankOpen)`, and the
		-- short calls there are a silent no-op. The bank type is what the bank window says
		-- (nil when it cannot), never a made-up number.
		local bankType = BankTypeValue()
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
	parts[#parts + 1] = self:BankBagsReport()
	-- what the pane actually drew: if this ever differs from the measured `honest` above, the
	-- caption is lying and the report says so in the same breath
	if self.bankDrawn then
		parts[#parts + 1] = "pane " .. tostring(self.bankDrawn) .. " slots"
	end
	local clientButtons = self:ClientBankButtons()
	if clientButtons then
		-- the number in the player's own bank window, from the client's own buttons
		parts[#parts + 1] = "client window " .. tostring(clientButtons) .. " buttons"
	end
	return table.concat(parts, " · ")
end

-- Try the secure-looking templates this client may expose. This is diagnostic: a template that
-- exists but cannot be created, or refuses an attribute, is a different problem from one that
-- simply is not there. The frames are 1x1, hidden and mouse-transparent.
local SECURE_TEMPLATE_PROBES = { "SecureActionButtonTemplate", "SecureHandlerClickTemplate",
	"SecureHandlerBaseTemplate", "ActionButtonTemplate", "ContainerFrameItemButtonTemplate" }
local secureProbeAttempt = 0

function WR:SecureTemplateProbe()
	secureProbeAttempt = secureProbeAttempt + 1
	local results = {}
	for index, template in ipairs(SECURE_TEMPLATE_PROBES) do
		local name = "WarRoomTemplateProbe" .. secureProbeAttempt .. "_" .. index
		local ok, created = pcall(function()
			return CreateFrame("Button", name, UIParent, template)
		end)
		if not ok then
			results[#results + 1] = template .. " → error: " .. tostring(created)
		elseif not created then
			results[#results + 1] = template .. " → nil"
		else
			pcall(function()
				created:SetSize(1, 1)
				created:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -200, -200)
				created:Hide()
				if created.EnableMouse then created:EnableMouse(false) end
			end)
			local attrs = type(created.SetAttribute) == "function" and
				type(created.GetAttribute) == "function"
			local probe, probeErr
			if attrs then
				local okAttr
				okAttr, probeErr = pcall(function()
					created:SetAttribute("warroomprobe", "yes")
					probe = created:GetAttribute("warroomprobe")
				end)
				if not okAttr then probe = nil end
			end
			results[#results + 1] = template .. " → created · attrs " ..
				(attrs and "yes" or "no") .. " · probe " ..
				(probe == "yes" and "yes" or ("no" .. (probeErr and (" (" .. tostring(probeErr) .. ")") or "")))
		end
	end
	local locked = "unknown"
	if type(_G.InCombatLockdown) == "function" then
		local okLock, value = pcall(_G.InCombatLockdown)
		locked = okLock and (value and "yes" or "no") or "error"
	end
	return "in combat " .. locked .. " · " .. table.concat(results, " · ")
end

-- What /wr diag says about using items, in the player's words.
function WR:UseItemStatus()
	local winner = self.useWinner
	local parts = {}
	-- the right click is the client's own secure action on *our* slot button: `type = "macro"`
	-- runs the probe and the /use lines for a click the player made, so no protected API is
	-- called by us
	local armed = 0
	for _, button in ipairs(slotButtons or {}) do
		if button and button.secureMacro then armed = armed + 1 end
	end
	parts[#parts + 1] = "right click " .. GREY ..
		"WarRoom's own secure slot button (type/type2=macro, " ..
		(self.SecureUseEdgeStatus and self:SecureUseEdgeStatus() or "RightButtonUp") .. ")|r"
	parts[#parts + 1] = "slot buttons " .. GREY ..
		(self.slotButtonsSecure and tostring(self.slotHandler) .. "|r" or
		("not secure · " .. tostring(WR.secureCreateError or
		"this client has no SecureActionButtonTemplate") .. "|r"))
	parts[#parts + 1] = "macro form " .. GREY .. tostring(self:SecureUseForm()) ..
		" · exact bag/slot; fixed, no fallback cycling|r"
	if self.secureLastNoEffect then
		parts[#parts + 1] = GREY .. "last unchanged click: bag " ..
			tostring(self.secureLastNoEffect.bag) .. " slot " ..
			tostring(self.secureLastNoEffect.slot) .. " · macro " ..
			(self.secureLastNoEffect.macroRan and "ran" or "did not run") ..
			" · unchanged is expected for quest items, lures and full-health potions|r"
	end
	if self.BankIsOpen and self:BankIsOpen() then
		if self.bankTransferUnavailable or not self.slotButtonsSecure then
			parts[#parts + 1] = RED .. "bank transfer secure route unavailable on this button; use the native bank UI or drag/drop|r"
		else
			parts[#parts + 1] = GOLD .. "bank right-click uses a secure /click into the client's native item-button handler|r"
		end
		if self.bankTransferLast then
			parts[#parts + 1] = (self.bankTransferLast.moved and GREEN or RED) ..
				"last bank click " .. (self.bankTransferLast.moved and "verified at destination" or
				"not verified: source/destination did not both change") .. " · bag " ..
				tostring(self.bankTransferLast.bag) .. " slot " .. tostring(self.bankTransferLast.slot) ..
				" · macro " .. (self.bankTransferLast.macroRan and "ran" or "did not run") .. "|r"
		end
		if (self.bankTransferCount or 0) > 0 then
			parts[#parts + 1] = tostring(self.bankTransferCount) .. " destination-verified bank transfer(s) this session"
		end
	end
	if self.secureProbeMissed then
		parts[#parts + 1] = GREY .. "the item moved, but the probe line did not run|r"
	end
	if (self.secureNoRun or 0) > 0 then
		parts[#parts + 1] = GREY .. tostring(self.secureNoRun) ..
			" click(s) where the client ran no macro|r"
	end
	if self.secureClicked and self.secureMacroRan == false then
		-- the honest verdict: the button was clicked and the client did not run the macro
		parts[#parts + 1] = RED .. "the client did not run the armed macro — this client does " ..
			"not permit addon-driven item use|r"
	elseif self.secureRan then
		parts[#parts + 1] = "the client ran the armed macro"
	elseif armed > 0 then
		parts[#parts + 1] = GREY .. "the client has not run it yet|r"
	end
	if armed > 0 then
		parts[#parts + 1] = tostring(armed) .. " slot buttons armed"
		local sample
		for _, button in ipairs(slotButtons or {}) do
			if button and button.secureMacro and not sample then sample = button.secureMacro end
		end
		if sample then parts[#parts + 1] = GREY .. sample .. "|r" end
		if self.secureAttributeError then
			parts[#parts + 1] = RED .. "attributes refused: " .. tostring(self.secureAttributeError) .. "|r"
		end
	elseif self.secureTemplateMissing then
		parts[#parts + 1] = GREY .. "no secure action buttons on this client: " ..
			"C.UseContainerItem → UseContainerItem → client item button → UseItemByName → " ..
			"Blizzard's handler|r"
	end
	if winner then
		parts[#parts + 1] = "using " .. tostring(winner)
	else
		parts[#parts + 1] = "not used yet"
	end
	if self.blizzardVariant then parts[#parts + 1] = GREY .. tostring(self.blizzardVariant) .. "|r" end
	if (self.usedCount or 0) > 0 then parts[#parts + 1] = tostring(self.usedCount) .. " used" end
	local failed = {}
	for _, name in ipairs(USE_ORDER) do
		if useFailed[name] then failed[#failed + 1] = name end
	end
	if #failed > 0 then parts[#parts + 1] = RED .. "refused: " .. table.concat(failed, ", ") .. "|r" end
	if self.SecureTemplateProbe then
		parts[#parts + 1] = "secure templates " .. GREY .. self:SecureTemplateProbe() .. "|r"
	end
	return table.concat(parts, " · ")
end

-- `/wr use` — the whole truth about using an item on this client, in one report.
--
-- `/wr diag` says "not used yet", which is not an answer: the answer is *which* call this client
-- refuses, and whether it refuses it loudly or silently. So: take the first item in the bags, try
-- every way in on it one at a time, and print what each one did — used it, did nothing, refused
-- with this message, and whether the client popped a block over it. Nothing is remembered between
-- attempts here, so a mechanism cannot be excused by an earlier failure.
function WR:UseTrialCommand(rest)
	rest = string.lower(tostring(rest or "")):gsub("%s+$", "")
	local db = self:DB()
	if rest == "openbag" then
		db.keepBagOpen = not db.keepBagOpen
		self:Print("keep the client's bag window open: " .. (db.keepBagOpen and "on" or "off") ..
			GREY .. (db.keepBagOpen and " — right click an item and see if it goes" or "") .. "|r")
		if self.bagsShown and self.BagsUpdate then pcall(function() self:BagsUpdate() end) end
		return db.keepBagOpen
	end
	local bag, slot, item
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	for b = 0, personal do
		local slots = BagSlots(b)
		for index = 1, slots do
			local found = BagItem(b, index)
			if found then bag, slot, item = b, index, found break end
		end
		if item then break end
	end
	if not item then
		self:Print("use trial: there is nothing in the bags to try")
		return false
	end
	self:Print("use trial: " .. GREY .. (NameFromLink(item.itemLink) or ("item " .. tostring(item.itemID))) ..
		" at bag " .. tostring(bag) .. " slot " .. tostring(slot) .. "|r")
	-- The client's own button for this slot, found rather than guessed: "no client item button" and
	-- "client item button found: <name>" are different problems with different fixes.
	local _, buttonName, buttonNames = FindClientButton(bag, slot, true)
	self:Print("  " .. GREY .. (buttonName and ("the client's own button: " .. buttonName ..
		(#buttonNames > 0 and (" · also " .. buttonNames) or "")) or
		"no client item button for this slot") .. "|r")
	-- What a real right click does now, which no code can try for the player: a secure action runs
	-- only for a hardware click.
	local armed
	for _, slotButton in ipairs(slotButtons or {}) do
		if slotButton and slotButton.secureMacro and slotButton.bag == bag and
			slotButton.slot == slot then armed = slotButton.secureMacro end
	end
	self:Print("  " .. GREY .. "a right click on this slot: " ..
		(armed and ("WarRoom's own secure button runs\n" .. armed .. " (only a real click can run it)") or
		"no secure action armed — the mechanisms below are what a right click falls back to") .. "|r")
	-- `/wr use` is a report. Every API mechanism in it is a *protected* call, and this client
	-- answers each one with the "blocked from an action only available to the Blizzard UI" window
	-- on the player's screen — so they are only tried when the player asks for them by name.
	if rest ~= "force" then
		self:Print("  " .. GREY .. "no API mechanism is called unless you ask: they are protected " ..
			"calls and this client answers each with its block window. /wr use force tries them " ..
			"(once each) and records the answers.|r")
		local known = {}
		for _, mechanism in ipairs(USE_ORDER) do
			if useBlocked[mechanism] then
				known[#known + 1] = mechanism .. " → " .. tostring(useBlocked[mechanism])
			end
		end
		if #known > 0 then
			self:Print("  " .. GREY .. "already blocked this session: " ..
				table.concat(known, ", ") .. "|r")
		end
		local armed
		for _, button in ipairs(slotButtons or {}) do
			if button and button.secureMacro and button.bag == bag and button.slot == slot then
				armed = button.secureMacro
			end
		end
		self:Print("  " .. GREY .. "the right click on this slot runs: " ..
			tostring(armed or "nothing (no secure action armed)") .. "|r")
		local ran
		if self.secureClicked and self.secureMacroRan == false then
			ran = "the client did not run the armed macro — this client does not permit " ..
				"addon-driven item use"
		elseif self.secureRan then
			ran = "the client has run the armed macro at least once this session"
		else
			ran = "the client has not run the armed macro yet — right click it once and re-run this"
		end
		self:Print("  " .. GREY .. ran .. "|r")
		return false
	end
	local previousWinner, previousFailed = self.useWinner, useFailed
	self.useWinner, useFailed = nil, {}
	local won
	for _, mechanism in ipairs(USE_ORDER) do
		local before = BagItem(bag, slot)
		local beforeCount = before and (tonumber(before.stackCount) or 1) or 0
		local blockedBefore = {}
		for key in pairs(self.actionBlocked or {}) do blockedBefore[key] = true end
		local mechanismBlocked = useBlocked[mechanism]
		local ok, err, verified
		if mechanismBlocked then
			ok, err = false, "skipped · the client already blocked " .. tostring(mechanismBlocked)
		else
			self.currentMechanism = mechanism
			ok, err, verified = TryMechanism(mechanism, { bag = bag, slot = slot,
				itemLink = item.itemLink, itemID = item.itemID })
			self.currentMechanism = nil
		end
		local after = BagItem(bag, slot)
		local afterCount = after and (tonumber(after.stackCount) or 1) or 0
		local moved = (not after) or afterCount < beforeCount or
			(after and before and after.itemID ~= before.itemID)
		local newly = {}
		for key in pairs(self.actionBlocked or {}) do
			if not blockedBefore[key] then newly[#newly + 1] = tostring(key) end
		end
		local line
		if moved or (ok and verified) then
			line = GREEN .. "used it|r"
		elseif ok then
			line = RED .. "did nothing|r" .. GREY .. " (no error, stack unchanged)|r"
		else
			line = RED .. tostring(err) .. "|r"
		end
		if #newly > 0 then
			line = line .. GREY .. " · the client popped a block: " .. table.concat(newly, ", ") .. "|r"
		end
		self:Print("  " .. GOLD .. mechanism .. "|r · " .. line)
		if moved and not won then won = mechanism end
	end
	self.useWinner, useFailed = previousWinner, previousFailed
	if won then
		self:Print(GREEN .. "that one worked|r " .. GREY .. "— right click is switched to it|r")
		self.useWinner = won
		return true
	end
	-- What the namespace call *answers*, which `/wr use` can only show by calling it: a client
	-- that refuses a use often says so in its return values rather than in an error.
	local api = _G.C_Container
	if api and type(api.UseContainerItem) == "function" then
		local ok, a, b = pcall(api.UseContainerItem, bag, slot)
		self:Print("  " .. GOLD .. "namespace (return values)|r · " ..
			(ok and ("returned " .. tostring(a) .. " · " .. tostring(b)) or ("raised: " .. tostring(a))))
	end
	-- The last theory worth testing without a round trip: some clients only accept a use while
	-- the bag is open in *their* window. Ours hides those frames, so this one opens the client's
	-- frame for the call and closes it again. Nothing is kept: if it works, it becomes a
	-- mechanism next time, with the window shown before the click rather than during it.
	-- Which containers report this item at this slot. If reads and uses number containers
	-- differently on this client, that is the only place it can show up.
	local seats = {}
	for _, candidate in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, -1, -2, -3 }) do
		local found = BagItem(candidate, slot)
		if found and item.itemID and tonumber(found.itemID) == tonumber(item.itemID) then
			seats[#seats + 1] = tostring(candidate)
		end
	end
	if #seats > 0 then
		self:Print("  " .. GOLD .. "containers answering that item at that slot|r · " ..
			table.concat(seats, ", "))
	end
	-- The three-argument call is a real shape on the newer clients (`unit` in the middle), and it is
	-- the one shape the cascade never tries.
	if api and type(api.UseContainerItem) == "function" then
		local before = BagItem(bag, slot)
		local beforeCount = before and (tonumber(before.stackCount) or 1) or 0
		local ok, err = pcall(api.UseContainerItem, bag, slot, "player")
		local after = BagItem(bag, slot)
		local afterCount = after and (tonumber(after.stackCount) or 1) or 0
		local moved = (not after) or afterCount < beforeCount
		self:Print("  " .. GOLD .. "namespace with unit 'player'|r · " ..
			(moved and (GREEN .. "used it|r") or (RED .. "did nothing|r" .. GREY .. " · " ..
				tostring(ok and "no error" or err) .. "|r")))
	end
	local frame = _G["ContainerFrame" .. tostring(bag + 1)]
	if not frame and type(_G.ContainerFrame1) == "table" then frame = _G.ContainerFrame1 end
	if type(frame) == "table" and type(frame.Show) == "function" and not InCombat() then
		local wasShown = frame.IsShown and frame:IsShown()
		local before = BagItem(bag, slot)
		local beforeCount = before and (tonumber(before.stackCount) or 1) or 0
		-- the client's own "open the bag" first, then the frame, because a frame that is only a
		-- shell says nothing to the client's own bookkeeping
		if type(_G.OpenBag) == "function" then pcall(_G.OpenBag, bag) end
		pcall(function() frame:Show() end)
		local ok, err = pcall(function()
			if api and type(api.UseContainerItem) == "function" then
				api.UseContainerItem(bag, slot)
			end
		end)
		if not wasShown then pcall(function() frame:Hide() end) end
		if type(_G.CloseBag) == "function" then pcall(_G.CloseBag, bag) end
		local after = BagItem(bag, slot)
		local afterCount = after and (tonumber(after.stackCount) or 1) or 0
		local moved = (not after) or afterCount < beforeCount
		self:Print("  " .. GOLD .. "open bag first|r · " ..
			(moved and (GREEN .. "used it|r") or
				(RED .. "did nothing|r" .. GREY .. " (client frame opened for the call)|r")) ..
			(moved and "" or (GREY .. " · " .. tostring(err) .. "|r")))
		if moved then won = won or "openbag" end
	end
	if won == "openbag" then
		self:Print(GREEN .. "the use worked once the client's own bag window was open|r " .. GREY ..
			"— that is the missing piece: right click should keep the window open behind the pane|r")
		return true
	end
	if won then
		self:Print(GREEN .. "that one worked|r " .. GREY .. "— right click uses " .. won ..
			" from now on|r")
		self.useWinner = won
		return true
	end
	self:Print(GREY .. "not one of them used it — this report is the whole picture|r")
	return false
end

-- Whether the bank pane is the live bank or the saved picture of it: the difference
-- between "move this out" and "this is a photograph" has to be readable at a glance.
function WR:BankStatus()
	if self.BankIsOpen and self:BankIsOpen() then
		local items, total = 0, 0
		if self.BankSignature then items, total = self:BankSignature() end
		local transfer = (self.bankTransferUnavailable or not self.slotButtonsSecure) and
			"right-click transfer secure route unavailable; use native bank UI or drag/drop" or
			"right-click transfer uses the secure native item-button route"
		if self.bankTransferLast then
			transfer = transfer .. (self.bankTransferLast.moved and " · last transfer verified at destination" or
				" · last click not verified (source/destination unchanged)")
		end
		if (self.bankTransferCount or 0) > 0 then
			transfer = transfer .. " · " .. tostring(self.bankTransferCount) .. " verified this session"
		end
		return "open · " .. tostring(items) .. " items readable in " .. tostring(total) ..
			" slots · " .. transfer
	end
	local snapshot = self:BankSnapshot()
	if not snapshot then return "closed · no snapshot yet (stand at a banker once)" end
	local seconds = ((_G.time and time()) or 0) - (tonumber(snapshot.at) or 0)
	if seconds < 60 then return "closed · snapshot taken just now" end
	local minutes = math.floor(seconds / 60)
	if minutes < 60 then return "closed · snapshot " .. minutes .. "m old" end
	return "closed · snapshot " .. math.floor(minutes / 60) .. "h old"
end

-- Whose bank/bag windows are on screen. The player asked for ours alone at the bank, so the
-- diag says which client windows are covered by our curtain and that the client frames
-- themselves are left alone (which is what keeps PurchaseBankTab() usable).
function WR:ClientBankUIStatus()
	if self.bankUIReleased then return "the client's own bank window is back for a purchase" end
	local names = {}
	for name in pairs(self.clientUIHidden or {}) do names[#names + 1] = name end
	table.sort(names)
	if self.clientBankFramesHidden and next(self.clientBankFramesHidden) then
		return "hidden while bank visit is active (transparent, not closed) · BankFrame" ..
			" · kept hidden when pane closes; restored on BANKFRAME_CLOSED/logout"
	end
	if self.bankUIHidden then
		return "covered while our pane is open · " ..
			(#names > 0 and table.concat(names, ", ") or "BankFrame") ..
			" · client frames untouched · restored on close"
	end
	if self:LeaveClientBags() then return "bags left to the client (/wr bags client)" end
	if #names > 0 then
		return "bag windows covered · " .. table.concat(names, ", ") .. " · " ..
			(self.bagsShown and "curtain removed on close" or
				"kept covered while WarRoom owns the bags")
	end
	return "not hidden"
end

-- ... and about the banker: auto-picked on the clients that allow it, otherwise one click.
function WR:BankPurchaseStatus()
	-- PurchaseBankTab is a restricted C_Bank call on this client. WarRoom must never call it:
	-- the one supported route is the player's own click on the Blizzard bank window, which
	-- shows the confirmation popup, and then the player's click on Yes. If the client blocks
	-- its own button too, there is no addon route and the diag says that instead of a fix.
	local api = _G.C_Bank
	local exists = api and type(api.PurchaseBankTab) == "function"
	local purchase = _G.BankFramePurchaseButton
	local button = type(purchase) == "table" and "the client's Purchase button is present" or
		"the client's Purchase button was not found"
	return (exists and "C_Bank.PurchaseBankTab is protected · " or
		"C_Bank.PurchaseBankTab not present · ") ..
		"WarRoom never calls it · Bank slots… restores the client's window and its alpha · " ..
		button .. " · click it, then Yes · WarRoom's alpha hide can taint that button; " ..
		"if the client blocks its own button, this client does not allow bank-slot purchases"
end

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

-- Which mechanisms this client even has: the diag line that ends the argument.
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
	-- is the client's own item button reachable? That is the one way that does not depend on us
	-- guessing an API's shape, so its presence is worth a line of its own
	local personal = Num(_G.NUM_BAG_SLOTS) or 4
	local buttonName
	for bag = 0, personal do
		local _, name = FindClientButton(bag, 1)
		if name then buttonName = name break end
	end
	out[#out + 1] = buttonName and ("client button " .. buttonName) or
		(RED .. "no client item button|r")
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
		if not tried[name] and not useFailed[name] and not useBlocked[name] then
			tried[name] = true
			self.currentMechanism = name
			local ok, err, verified = TryMechanism(name, button)
			self.currentMechanism = nil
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
				(err and string.find(tostring(err), "no item", 1, true)) or
				-- "no client item button for bag 0 slot 2" says the client has no such button,
				-- which is a fact about the client, not a refusal by it
				(err and (string.find(tostring(err), "no button", 1, true) or
					string.find(tostring(err), "client item button", 1, true))))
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
			"— /wr diag lists every way it tried and what the client answered|r")
	end
	return nil
end

-- A right click that the client performed through its own macro engine. Nothing to try: the
-- click already happened, as the client. All that is left is to look at the slot and say whether
-- the item moved, which is what `CheckPendingUse` does for a use that was seen to move later.
-- The client-supported route is a hardware click on a secure action button. If that route
-- is unavailable, calling C_Container.UseContainerItem (or UseItemByName) from our own
-- script is the one thing this client answers with the blocked-action pop-up. It is not a
-- fallback: it is the bug the player reported. Say so once and leave the item alone.
function WR:NoSecureUse()
	if not self.secureWarned then
		self.secureWarned = true
		self:Config("use: no secure action is available on this client — addon-driven item use " ..
			"is not permitted")
		self:Print(RED .. "right click did nothing|r " .. GREY ..
			"— this client does not permit addon-driven item use. WarRoom does not call the " ..
			"protected container API, because that is what raises the client's block window.|r")
	end
	return false
end

function WR:NoteSecureUse(button)
	if not button then return false end
	local armed = button.secureItem or {}
	-- the probe line at the top of the armed macro: if it fired, the client ran the macro.
	-- The answer is per click, because a client that ran the macro once can still ignore the
	-- next one — and "the client never ran it" is the verdict that matters now.
	self.secureClicked = true
	self.secureClickedAt = (_G.GetTime and GetTime()) or 0
	-- per click, not per arm: the probe count is a running total, so only the change
	-- since the previous right click says whether *this* macro ran.
	local probeCount = self.secureProbeCount or 0
	local probeFired = probeCount > (self.secureProbeSeen or 0)
	self.secureProbeSeen = probeCount
	if probeFired then
		self.secureRan = true
		self.secureMacroRan = true
		self.secureRanAt = self.secureClickedAt
	else
		self.secureMacroRan = false
		self.secureNoRun = (self.secureNoRun or 0) + 1
	end
	local item = SlotItem(button.bag, button.slot)
	local moved = (not item) or
		(armed.itemID and item.itemID ~= armed.itemID) or
		((armed.count or 0) > 1 and (tonumber(item.stackCount) or 1) < armed.count)
	if moved then
		-- The item leaving is the proof that matters. The probe is only there to tell the
		-- two failures apart; if the macro used the item but the probe line was not
		-- executed, that is still a working right click, not "the client ignores us".
		self.secureRan = true
		self.secureMacroRan = true
		self.secureProbeMissed = (not probeFired) or nil
		self.pendingUse = nil
		-- the form that worked is the form this client understands
		if button.secureUseForm then self.secureUseForm = button.secureUseForm end
		self:CountUse("secure")
		return true
	end
	self.pendingUse = { bag = button.bag, slot = button.slot, itemID = armed.itemID,
		count = armed.count, winner = "secure", at = (_G.GetTime and GetTime()) or 0 }
	return false
end

function WR:NoteSecureTransfer(button)
	if not button then return false end
	local armed = button.secureItem or {}
	local probeCount = self.secureProbeCount or 0
	local probeFired = probeCount > (self.secureProbeSeen or 0)
	self.secureProbeSeen = probeCount
	self.secureClicked = true
	self.secureClickedAt = (_G.GetTime and GetTime()) or 0
	self.secureMacroRan = probeFired and true or false
	local moved, destinationCount = SecureTransferMoved(button,
		armed.itemID, armed.count, armed.destinationCount)
	if moved then
		self.bankTransferCount = (self.bankTransferCount or 0) + 1
		self.bankTransferLast = { bag = button.bag, slot = button.slot, moved = true,
			macroRan = probeFired, destinationCount = destinationCount, at = self.secureClickedAt }
		self.pendingUse = nil
		return true
	end
	self.pendingUse = { bag = button.bag, slot = button.slot, guildTab = button.guildTab,
		guildSource = button.guildSource, transferKind = button.transferKind, itemID = armed.itemID,
		count = armed.count, destinationCount = armed.destinationCount,
		winner = "banktransfer", at = self.secureClickedAt, macroRan = probeFired }
	return false
end

local function SpellIsEnchantTargeting()
	local api = _G.C_Spell
	if type(api) == "table" and type(api.TargetSpellIsEnchanting) == "function" then
		local ok, targeting = pcall(api.TargetSpellIsEnchanting)
		if ok and targeting then return true end
	end
	-- Older client builds may expose the broader item-targeting predicate instead.
	if type(_G.SpellCanTargetItem) == "function" then
		local ok, targeting = pcall(_G.SpellCanTargetItem)
		if ok and targeting then return true end
	end
	return false
end

local function OpenCharacterForEnchant(button)
	if not button or button.secureTransfer or not button.secureMacro or InCombat() then return false end
	if not SpellIsEnchantTargeting() then return false end
	local characterFrame = _G.CharacterFrame
	if type(characterFrame) ~= "table" then return false end
	local okShown, shown = pcall(function() return characterFrame:IsShown() end)
	if okShown and shown then return true end
	-- ShowUIPanel is idempotent; do not click the CharacterMicroButton (a toggle would
	-- close an already-open character panel). This runs after the secure /use action has
	-- entered its item-targeting state, and only for enchant/lure targeting items.
	if type(_G.ShowUIPanel) == "function" then
		local ok = pcall(_G.ShowUIPanel, characterFrame)
		if ok then
			local checkOK, nowShown = pcall(function() return characterFrame:IsShown() end)
			if checkOK and nowShown then return true end
		end
	end
	-- Some older UI versions expose ToggleCharacter but not ShowUIPanel. Only call it
	-- after confirming the frame is closed, so this fallback cannot toggle it shut.
	if type(_G.ToggleCharacter) == "function" then
		local ok = pcall(_G.ToggleCharacter, "PaperDollFrame")
		if ok then
			local checkOK, nowShown = pcall(function() return characterFrame:IsShown() end)
			if checkOK and nowShown then return true end
		end
	end
	return false
end

-- Did the use actually happen? Called from the ticker a moment after the click. A stack that is
-- still sitting there in the same size means the client ignored the call — and since every
-- mechanism was already tried *inside* the click, the answer is "no" and a plain report, not a
-- second attempt from a ticker: a use made outside a hardware event is a use a protected client
-- refuses, which is the pop-up this addon exists to stop causing.
function WR:CheckPendingUse(now)
	local pending = self.pendingUse
	if not pending then return false end
	now = now or ((_G.GetTime and GetTime()) or 0)
	if not self.pendingForced and (now - (pending.at or 0)) < 0.35 then return false end
	self.pendingUse = nil
	self.pendingForced = nil
	local pendingButton = { bag = pending.bag, slot = pending.slot, guildTab = pending.guildTab,
		guildSource = pending.guildSource, transferKind = pending.transferKind }
	local item = pending.guildSource and GuildBankSlotItem(pending.guildTab, pending.slot) or
		SlotItem(pending.bag, pending.slot)
	local gone = (not item) or (item.itemID ~= pending.itemID) or
		((pending.count or 0) > 1 and (tonumber(item.stackCount) or 1) < pending.count)
	if pending.winner == "banktransfer" then
		local moved, destinationCount = SecureTransferMoved(pendingButton,
			pending.itemID, pending.count, pending.destinationCount)
		if moved then
			self.bankTransferCount = (self.bankTransferCount or 0) + 1
			self.bankTransferLast = { bag = pending.bag, slot = pending.slot, moved = true,
				macroRan = pending.macroRan, destinationCount = destinationCount, at = now }
			return true
		end
		self.bankTransferLast = { bag = pending.bag, slot = pending.slot, moved = false,
			macroRan = pending.macroRan, destinationCount = destinationCount, at = now }
		return false
	end
	if gone then
		self:CountUse(pending.winner)
		return true
	end
	if pending.winner == "secure" then
		-- An unchanged slot does not prove a failed use: quest starters, lures and potions
		-- at full health remain in place. The former adaptive `/use` fallback printed into
		-- chat and changed spellings on every right-click, making those valid outcomes noisy
		-- and unsafe. Keep a quiet diagnostic record; retain the exact bag/slot macro.
		self.secureFailed = true
		self.secureNoEffect = (self.secureNoEffect or 0) + 1
		self.secureLastNoEffect = {
			bag = pending.bag, slot = pending.slot, itemID = pending.itemID,
			macroRan = self.secureMacroRan and true or false,
			form = self.secureUseForm or "slot",
		}
		return false
	end
	useFailed[pending.winner] = true
	self:Config("use: " .. tostring(pending.winner) .. " did nothing (stack unchanged)")
	if not self.useWarned then
		self.useWarned = true
		self:Print(RED .. "right click did not use that item|r " .. GREY ..
			"— /wr diag lists what this client refused|r")
	end
	return false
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
		-- the mechanism that was running when the block arrived is not tried again, by a click
		-- or by `/wr use`
		if self.currentMechanism then useBlocked[self.currentMechanism] = action end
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
	-- Secure action buttons must be made and armed outside combat; a SetAttribute refused
	-- in lockdown would leave a plain button that can never use an item. If the player opens
	-- the pane in combat, build it when combat ends instead of caching a broken button.
	if InCombat() then
		WR.bagsBuildDeferred = true
		return nil
	end

	local api = BackdropTemplateMixin and "BackdropTemplate" or nil
	frame = CreateFrame("Frame", "WarRoomBags", UIParent, api)
	frame:SetSize((WR:BagColumns("bags") * (SLOT_SIZE + SLOT_GAP)) + 24, 400)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame.warRoomBaseLevel = (frame.GetFrameLevel and frame:GetFrameLevel()) or 1
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	if frame.SetResizable then pcall(frame.SetResizable, frame, true) end
	if frame.SetMinResize then pcall(frame.SetMinResize, frame, 300, 180) end
	if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, (24 * (SLOT_SIZE + SLOT_GAP)) + 24, 1200) end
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

	bagsTitle = nil -- the inventory window intentionally has no generic "Bags" heading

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
	local resize = CreateFrame("Button", "WarRoomBagsResize", frame)
	resize:SetSize(20, 20)
	resize:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
	pcall(function() resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") end)
	resize:SetScript("OnMouseDown", function()
		if frame and frame.StartSizing then frame:StartSizing("BOTTOMRIGHT") end
	end)
	resize:SetScript("OnMouseUp", function()
		if not frame then return end
		frame:StopMovingOrSizing()
		local view = WR:BagView()
		view.width = math.max(180, frame:GetWidth() or 480)
		view.height = math.max(180, frame:GetHeight() or 400)
		local columns = math.floor((view.width - 24) / (SLOT_SIZE + SLOT_GAP) + 0.5)
		view.columns = math.max(4, math.min(24, columns))
		WR:BagsUpdate()
	end)

	-- search: type and everything that does not match fades away
	local okBox = pcall(function()
		searchBox = CreateFrame("EditBox", "WarRoomBagsSearch", frame, "InputBoxTemplate")
	end)
	if okBox and searchBox then
		searchBox:SetSize(180, 20)
		searchBox:SetPoint("TOP", frame, "TOP", 0, -14)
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

	for tab = 1, 8 do
		local name = "WarRoomGuildBankTab" .. tab
		local button = _G[name]
		if not button then
			local template = SecureButton() and "SecureActionButtonTemplate" or nil
			local ok, created = pcall(function() return CreateFrame("Button", name, frame, template) end)
			if ok then button = created end
		end
		if button then
			guildTabButtons[tab] = button
			button.tabIndex = tab
			button:SetSize(48, 20)
			local bg = button:CreateTexture(name .. "Bg", "BACKGROUND")
			bg:SetTexture("Interface\\Buttons\\WHITE8X8")
			bg:SetAllPoints(button)
			bg:SetVertexColor(0.08, 0.06, 0.04, 0.9)
			button.bg = bg
			local label = button:CreateFontString(name .. "Label", "OVERLAY", "GameFontNormalSmall")
			label:SetPoint("CENTER", button, "CENTER", 0, 0)
			button.label = label
			button:HookScript("OnClick", function(self, _, down)
				if down == true or down == 1 then return end
				if WR.BagsUpdate then WR:BagsUpdate() end
			end)
			button:Hide()
		end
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

	bankHeader = frame:CreateFontString("WarRoomBagsBankLabel", "OVERLAY", "GameFontNormalSmall")
	bankFreeText = frame:CreateFontString("WarRoomBagsBankFree", "OVERLAY", "GameFontNormalSmall")
	if bankHeader.SetJustifyH then bankHeader:SetJustifyH("LEFT") end
	if bankFreeText.SetJustifyH then bankFreeText:SetJustifyH("RIGHT") end
	bankSeparator = frame:CreateTexture("WarRoomBagsBankSeparator", "BORDER")
	if bankSeparator.SetColorTexture then bankSeparator:SetColorTexture(0.65, 0.45, 0.25, 0.9)
	elseif bankSeparator.SetTexture then
		bankSeparator:SetTexture("Interface\\Buttons\\WHITE8X8")
		if bankSeparator.SetVertexColor then bankSeparator:SetVertexColor(0.65, 0.45, 0.25, 0.9) end
	end
	bankSeparator:Hide()

	-- one button per bag slot, created once and reused: no growing frame on every update
	--
	-- The button itself is a secure action button. Using an item is a protected action on
	-- this client, and a click the *client* delivers to a secure button is the one thing it
	-- always accepts: our `:Click()` on a hidden button is not a hardware event, which is
	-- why `use item: secure click · 0 used` never worked. Button 2 (right) is told to use
	-- the item; button 1 (left, pick up) is left to our own script.
	local secureTemplate = SecureButton() and "SecureActionButtonTemplate" or nil
	local secureSlots = false
	for index = 1, MAX_SLOT_BUTTONS do
		local button
		if secureTemplate then
			local ok, created = pcall(function()
				return CreateFrame("Button", "WarRoomBagSlot" .. index, frame, secureTemplate)
			end)
			if ok and created then
				button = created
				secureSlots = true
			elseif not ok then
				-- the template does not exist on this client: a plain button it is, and the
				-- reason goes into /wr diag instead of being swallowed
				WR.secureCreateError = tostring(created)
			end
		end
		if not button then
			button = CreateFrame("Button", "WarRoomBagSlot" .. index, frame)
		end
		-- The slot button is one button, not an overlay: icons, tooltip, drag, pick-up and the
		-- right click all land on it. When it is a secure action button the *client* performs
		-- the right click on this very button — `type = "macro"` with the probe and /use lines —
		-- which is the only thing this client accepts for using an item. 0.5.25 armed the
		-- right button's `type2` and hooked our click after the client's; 0.5.26 armed `type`
		-- and the probe proved the client ignored it. A separate secure overlay was tried in
		-- 0.5.15 and took the left click and the drag with it.
		button.secureUse = nil
		WR.secureSlots = false
		button:SetSize(SlotSize(), SlotSize())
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
				elseif self.guildSource and self.guildTab then
					okTip = pcall(function() GameTooltip:SetGuildBankItem(self.guildTab, self.slot) end)
				elseif self.bag < 0 then
					-- the personal bank is inventory slots 39..62 on a vanilla client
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
		-- click that follows would then put it straight back. So a drag marks the
		-- button, and the click that comes with it is ignored.
		local function DragJustEnded(button)
			local at = button.dragEndedAt
			if not at then return false end
			button.dragEndedAt = nil
			local now = (_G.GetTime and GetTime()) or 0
			return (now - at) < 0.5
		end
		local onClick = function(self, mouseButton)
			if self.bag == nil then return end
			if self.readonly then
				WR:Print("that is the saved bank snapshot: nothing is really there to move")
				return
			end
			if self.guildSource then
				if mouseButton == "RightButton" then WR.bankTransferUnavailable = true end
				return
			end
			if self.dragged or DragJustEnded(self) then
				self.dragged = nil
				WR:BagsUpdate()
				return
			end
			-- Only the secure action button can invoke the native transfer handler. A plain
			-- button never falls back to pickup or /use, because those are not transfers.
			if mouseButton == "RightButton" and self.secureTransfer then
				WR.bankTransferUnavailable = true
			elseif mouseButton == "LeftButton" then
				BagCall("PickupContainerItem", self.bag, self.slot, "pick up")
			elseif mouseButton == "RightButton" then
				if self.secureMacro then
					-- The client ran the armed macro for this click, as the client, because
					-- a hardware click on our secure button is not addon code. Asking the API
					-- as well would use the item twice when it works and pop "blocked" when
					-- it does not, so the click does not: it only notes what happened.
					WR:NoteSecureUse(self)
				else
					-- no secure action on this client: there is no unprotected way for an
					-- addon to use an item here. Do not call the protected API and pop the
					-- block window; say it once.
					WR:NoSecureUse()
				end
			end
			WR:BagsUpdate()
		end
		-- The secure slot button's right click *is* the client's own secure action: `type`
		-- is `macro` and only the right button is registered. Our handler is hooked after the
		-- client's so it can look at the result, never set over it — `SetScript` would remove
		-- the only script that executes a secure action (0.5.16–0.5.23).
		--
		-- The left button is not registered for clicks at all: registering it would run the
		-- macro on pick-up. Its pick-up is an insecure OnMouseUp, which is a raw mouse event
		-- and does not go through the secure action.
		local onSecureClick = function(self, mouseButton, down)
			if self.bag == nil or mouseButton ~= "RightButton" then return end
			-- Both right edges are registered so the secure action cannot be skipped. OnClick
			-- therefore arrives twice; only the edge the action runs on may act or diagnose.
			-- `secureUseOnKeyDown` is false on our slots, so the release is the edge. On a
			-- client that ignores the attribute and runs the action on press, the press hook
			-- does nothing and the release hook reads the result — still exactly once.
			if down ~= nil then
				local pressed = (down == true or down == 1)
				if pressed ~= (self.secureUseOnKeyDown == true) then return end
			end
			if self.readonly then
				WR:Print("that is the saved bank snapshot: nothing is really there to move")
				return
			end
			if self.dragged or DragJustEnded(self) then
				self.dragged = nil
				WR:BagsUpdate()
				return
			end
			-- Empty guild-bank slots have no withdraw action; do not mistake a right click
			-- on one for an unsupported item-use action.
			if self.guildSource and not self.secureTransfer then return end
			-- The secure slot macro has already invoked the hidden native item-button proxy.
			-- Verify both a source decrease and an increase on the destination side; a cursor
			-- pickup, consumed item, or no-op is never reported as a transfer.
			if self.secureTransfer then
				if self.secureMacro then WR:NoteSecureTransfer(self)
				else WR.bankTransferUnavailable = true end
			elseif self.secureMacro then
				WR:NoteSecureUse(self)
				OpenCharacterForEnchant(self)
			else
				WR:NoSecureUse()
			end
			WR:BagsUpdate()
		end
		local onMouseUp = function(self, mouseButton)
			if mouseButton ~= "LeftButton" or self.bag == nil then return end
			if self.readonly then
				WR:Print("that is the saved bank snapshot: nothing is really there to move")
				return
			end
			if self.guildSource then
				if self.link then
					WR:Print("use right-click to withdraw a Guild Bank item; Mavo Addondon routes it through the client's secure handler")
				end
				return
			end
			if self.dragged or DragJustEnded(self) then
				self.dragged = nil
				WR:BagsUpdate()
				return
			end
			BagCall("PickupContainerItem", self.bag, self.slot, "pick up")
			WR:BagsUpdate()
		end
		if secureSlots then
			button:SetScript("OnMouseUp", onMouseUp)
			button:HookScript("OnClick", onSecureClick)
		else
			button:SetScript("OnClick", onClick)
		end
		button:SetScript("OnDragStart", function(self)
			if self.bag == nil or self.readonly or self.guildSource then return end
			self.dragged = true
			BagCall("PickupContainerItem", self.bag, self.slot, "drag")
		end)
		button:SetScript("OnDragStop", function(self)
			self.dragged = nil
			self.dragEndedAt = (_G.GetTime and GetTime()) or 0
			WR:BagsUpdate()
		end)
		button:SetScript("OnReceiveDrag", function(self)
			if self.bag == nil or self.readonly or self.guildSource then return end
			self.dragged = nil
			self.dragEndedAt = (_G.GetTime and GetTime()) or 0
			BagCall("PickupContainerItem", self.bag, self.slot, "drop")
			WR:BagsUpdate()
		end)
		-- A secure slot registers the right button only: its `type = "macro"` is the
		-- right-click action, and registering the left button would run the same macro when
		-- the player picks the item up. The left button is handled on mouse-up instead.
		if button.RegisterForClicks then
			if secureSlots then
				-- Both right edges, never the left. The action's own useOnKeyDown picks one;
				-- registering only the up edge is what left the macro unrun in 0.5.26.
				local ok = pcall(function()
					button:RegisterForClicks("RightButtonDown", "RightButtonUp")
				end)
				if not ok then
					-- an older client that only knows the up edge cannot have the cvar
					-- problem the down edge guards against
					ok = pcall(function() button:RegisterForClicks("RightButtonUp") end)
				if not ok then
					pcall(function() button:RegisterForClicks("RightButton") end)
				end
				end
			else
				local ok = pcall(function() button:RegisterForClicks("LeftButtonUp", "RightButtonUp") end)
				if not ok then pcall(function() button:RegisterForClicks("LeftButton", "RightButton") end) end
			end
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
	-- what the pane can tell `/wr diag` about the buttons themselves
	WR.slotButtonsSecure = secureSlots
	WR.slotHandler = secureSlots and
		"secure action on our own slot (type+type2=macro, RightButtonDown+Up) · left on mouse-up" or
		"set (plain button)"

	bankShopButton = nil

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
			if WR:GuildBankIsOpen() then pcall(function() WR:RestoreClientGuildBankUI() end) end
		end)
	end)

	frame:RegisterEvent("BAG_UPDATE")
	frame:RegisterEvent("GUILDBANKFRAME_OPENED")
	frame:RegisterEvent("GUILDBANKFRAME_CLOSED")
	frame:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED")
	frame:RegisterEvent("GUILDBANK_UPDATE_TABS")
	frame:RegisterEvent("PLAYER_MONEY")
	frame:RegisterEvent("BANKFRAME_OPENED")
	frame:RegisterEvent("BANKFRAME_CLOSED")
	frame:SetScript("OnEvent", function(_, event)
		local restoredOnClose = false
		if event == "GUILDBANKFRAME_OPENED" then
			guildBankOpenState = true
			if not WR:LeaveClientBags() then
				pcall(function() WR:OpenBags("guild") end)
				pcall(function() WR:HideClientGuildBankUI() end)
			end
		elseif event == "GUILDBANKFRAME_CLOSED" then
			guildBankOpenState = false
			pcall(function() WR:RestoreClientGuildBankUI() end)
			restoredOnClose = true
			if frame and frame:IsShown() then WR:BagsUpdate() end
		elseif event == "BANKFRAME_OPENED" then
			bankOpen = true
			WR.bankVisit = true
			WR.bankOpenedAt = (_G.GetTime and GetTime()) or 0
			WR.bankUIReleased = false
			-- the client has opened its bank. In the default mode ours takes the screen
			-- instead; in `/wr bags client` mode the client keeps its own bank window and
			-- there is no WarRoom bank pane to show beside it.
			if not WR:LeaveClientBags() then
				pcall(function() WR:OpenBags("bank") end)
			end
		elseif event == "BANKFRAME_CLOSED" then
			WR:SaveBankSnapshot()
			bankOpen = false
			WR.bankVisit = false
			WR.bankDrawn = nil
			WR.bankOpenedAt = nil
			WR.allowBankFrame = false
			-- the bank is over: give the bag windows back, and leave BankFrame to the client,
			-- which has put it away
			pcall(function() WR:RestoreClientBankUI("bankclosed") end)
			restoredOnClose = true
			if frame and frame:IsShown() then WR:BagsUpdate() end
		end
		if event == "PLAYER_LOGOUT" then
			WR:SaveBankSnapshot()
			pcall(function() WR:RestoreClientGuildBankUI() end)
			-- never leave a client window hidden behind us
			pcall(function() WR:RestoreClientBankUI("logout") end)
			restoredOnClose = true
		elseif bankOpen then
			WR:SaveBankSnapshot()
		end
		if frame and frame:IsShown() then
			-- the bank closing just gave the client's windows back: do not hide them again
			-- in the same breath (a later bag update is ours to manage as usual)
			if not restoredOnClose then WR:HideBlizzardBags() end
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
	cachedBankContainerIDs = nil
	cachedTransferCounts = {}
	local built = BuildBags()
	if not built then return end
	local layout = self:BagLayout()
	local search = self.bagsSearch or ""

	local index, shown, used, total = 0, 0, 0, 0
	local y = HEADER
	local view = self:BagView()
	local hasResizeBounds = tonumber(view.width) and tonumber(view.height)
	local targetWidth = tonumber(view.width) or ((self:BagColumns() * (SLOT_SIZE + SLOT_GAP)) + 40)
	local targetHeight = tonumber(view.height) or BagsHeight(self:BagColumns(), SLOT_SIZE)
	local columns = self:BagColumns()
	local sectionCount = 0
	for _, group in ipairs(layout) do
		if group.key == "bank" or group.key == "guild" then sectionCount = sectionCount + 1 end
	end
	local bestSize, bestColumns = SLOT_SIZE, columns
	if hasResizeBounds then
		bestSize = 0
		for candidateColumns = 4, 24 do
			local rows = 0
			for _, group in ipairs(layout) do rows = rows + RowsFor(#group.entries, candidateColumns) end
			local hasGuild = false
			for _, group in ipairs(layout) do if group.key == "guild" then hasGuild = true end end
			local fixedHeight = HEADER + (hasGuild and GUILD_TAB_HEIGHT or 0) + FOOTER +
				(sectionCount * (SECTION_TOP_PAD + SECTION_STATUS + SECTION_GAP))
			local widthFit = (targetWidth - 40 - ((candidateColumns - 1) * SLOT_GAP)) / candidateColumns
			local heightFit = (targetHeight - fixedHeight) / math.max(1, rows) - SLOT_GAP
			local fit = math.min(SLOT_SIZE, widthFit, heightFit)
			if fit > bestSize then bestSize, bestColumns = fit, candidateColumns end
		end
	end
	local slotSize = math.max(12, math.floor(bestSize))
	self.bagSlotSize = slotSize
	columns = bestColumns
	view.columns = columns
	local contentHeight = BagsHeight(columns, slotSize)
	if contentHeight > targetHeight then
		targetHeight = contentHeight
		view.height = targetHeight
	end
	if searchBox then
		pcall(function()
			searchBox:SetWidth(math.max(120, math.min(180, targetWidth - 220)))
			searchBox:ClearAllPoints()
			searchBox:SetPoint("TOP", frame, "TOP", 0, -12)
		end)
	end
	local hasGuildSection = false
	for _, group in ipairs(layout) do if group.key == "guild" then hasGuildSection = true end end
	local guildTabOffset = hasGuildSection and GUILD_TAB_HEIGHT or 0
	if hasGuildSection then
		local count = 0
		if type(_G.GetNumGuildBankTabs) == "function" then
			local ok, value = pcall(_G.GetNumGuildBankTabs)
			if ok then count = tonumber(value) or 0 end
		end
		if count <= 0 then count = math.min(8, tonumber(_G.MAX_GUILDBANK_TABS) or 8) end
		local visible = {}
		for tab = 1, math.min(8, count) do
			local tabName, viewable = nil, true
			if type(_G.GetGuildBankTabInfo) == "function" then
				local ok, name, _, canView = pcall(_G.GetGuildBankTabInfo, tab)
				if ok then tabName, viewable = name, canView ~= false end
			end
			local button = guildTabButtons[tab]
			local native = GuildBankNativeTab and GuildBankNativeTab(tab)
			local nativeName = native and native.GetName and native:GetName()
			if button and viewable then
				visible[#visible + 1] = { tab = tab, button = button, nativeName = nativeName,
					label = (type(tabName) == "string" and tabName ~= "" and tabName) or ("Tab " .. tab) }
			end
		end
		local buttonGap = 4
		local buttonWidth = #visible > 0 and math.min(82, (targetWidth - 40 - ((#visible - 1) * buttonGap)) / #visible) or 82
		local stripWidth = (#visible * buttonWidth) + (math.max(0, #visible - 1) * buttonGap)
		local startX = math.max(20, (targetWidth - stripWidth) / 2)
		local selected = 1
		if type(_G.GetCurrentGuildBankTab) == "function" then
			local ok, value = pcall(_G.GetCurrentGuildBankTab)
			if ok then selected = tonumber(value) or 1 end
		end
		for i, info in ipairs(visible) do
			local button = info.button
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", frame, "TOPLEFT", startX + ((i - 1) * (buttonWidth + buttonGap)), -36)
			button.label:SetText((info.tab == selected and GOLD or WHITE) .. tostring(info.label) .. "|r")
			button:SetWidth(math.min(buttonWidth, targetWidth - 40))
			if info.nativeName and button.SetAttribute and not InCombat() then
				pcall(function()
					button:SetAttribute("type", "macro")
					button:SetAttribute("macrotext", "/click " .. info.nativeName .. " LeftButton\n/click WarRoomSecureProbe")
					button:SetAttribute("useOnKeyDown", false)
				end)
			end
			if button.RegisterForClicks then pcall(button.RegisterForClicks, button, "LeftButtonUp") end
			button:Show()
		end
		for tab, button in pairs(guildTabButtons) do
			local shown = false
			for _, info in ipairs(visible) do if info.tab == tab then shown = true; break end end
			if not shown then button:Hide() end
		end
	else
		for _, button in pairs(guildTabButtons) do button:Hide() end
	end
	y = HEADER + guildTabOffset
	local bankSectionShown = false
	local personalBankFree, personalBankTotal

	for _, group in ipairs(layout) do
		local groupUsed = 0
		local groupTotal = #group.entries
		for slotIndex, entry in ipairs(group.entries) do
			total = total + 1
			index = index + 1
			local button = slotButtons[index]
			if button then
				local column = (slotIndex - 1) % columns
				local row = math.floor((slotIndex - 1) / columns)
				button:ClearAllPoints()
				button:SetSize(slotSize, slotSize)
				button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + (column * (slotSize + SLOT_GAP)),
					-y - (row * (slotSize + SLOT_GAP)))
				button.bag, button.slot, button.readonly = entry.bag, entry.slot,
					entry.readonly and true or false
				local item = entry.item
				local shownHere = item ~= nil
				if shownHere then
					used = used + 1
					groupUsed = groupUsed + 1
					-- the link belongs to the slot, not to what the search lets through:
					-- a filtered item still has to hover as itself
					button.link = item.itemLink
					button.itemLink, button.itemID = item.itemLink, item.itemID
					button.count_value = Num(item.stackCount) or 1
					local activeGuildTab
				if WR:GuildBankIsOpen() and type(_G.GetCurrentGuildBankTab) == "function" then
					local ok, value = pcall(_G.GetCurrentGuildBankTab)
					if ok then activeGuildTab = value end
				end
				button.guildSource = group.key == "guild" and true or nil
				button.guildTab = entry.guildTab or activeGuildTab
				local transfer
				if group.key == "guild" then
					transfer = "guildWithdraw"
				elseif group.key == "bags" and WR:GuildBankIsOpen() then
					transfer = "guildDeposit"
				elseif WR.BankIsOpen and WR:BankIsOpen() then
					transfer = true
				end
				button.transferKind = type(transfer) == "string" and transfer or nil
				ArmSecure(button, item, entry.readonly, transfer)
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
					button.guildSource = group.key == "guild" and true or nil
					button.guildTab = entry.guildTab or activeGuildTab
					button.transferKind = nil
					ArmSecure(button, nil)
					if button.bg and button.bg.SetVertexColor then
						button.bg:SetVertexColor(1, 1, 1, 0.12)
					end
					button:Show()
				end
			end
		end

		if group.key == "bags" then
			local backpackTotal, backpackUsed = 0, 0
			for _, entry in ipairs(group.entries) do
				if entry.bag == 0 then
					backpackTotal = backpackTotal + 1
					if entry.item then backpackUsed = backpackUsed + 1 end
				end
			end
			local apiFree = BagFree(0)
			WR.backpackFree, WR.backpackTotal = apiFree or math.max(0, backpackTotal - backpackUsed), backpackTotal
		end
		local rows = RowsFor(#group.entries, columns)
		y = y + (rows * (slotSize + SLOT_GAP))
		if (group.key == "bank" or group.key == "guild") and bankHeader and bankFreeText and bankSeparator then
			bankSectionShown = true
			local free = math.max(0, groupTotal - groupUsed)
			y = y + SECTION_TOP_PAD
			bankHeader:ClearAllPoints()
			bankFreeText:ClearAllPoints()
			bankSeparator:ClearAllPoints()
			bankHeader:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -(y + 1))
			bankFreeText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -(y + 1))
			local leftWidth = math.max(90, (targetWidth - 40) * 0.34)
			local rightWidth = math.max(150, (targetWidth - 40) * 0.66)
			bankHeader:SetWidth(leftWidth)
			bankFreeText:SetWidth(rightWidth)
			local statusFont = math.max(9, math.min(13, targetWidth * 0.03))
			if bankHeader.SetFont then bankHeader:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", statusFont, "OUTLINE") end
			if bankFreeText.SetFont then bankFreeText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", statusFont, "OUTLINE") end
			if group.key == "guild" then
				bankHeader:SetText(GOLD .. "GUILD BANK · TAB " .. tostring(group.tab or 1) .. "|r")
				bankFreeText:SetText(GREEN .. tostring(free) .. "|r " .. GREY .. "of " ..
					tostring(groupTotal) .. " guild bank slots free|r")
			else
				local prefix = group.readonly and "PERSONAL BANK SNAPSHOT" or "PERSONAL BANK"
				bankHeader:SetText(GOLD .. prefix .. "|r")
				bankFreeText:SetText(GREEN .. tostring(free) .. "|r " .. GREY .. "of " ..
					tostring(groupTotal) .. " personal bank slots free|r")
				personalBankFree, personalBankTotal = free, groupTotal
				WR.bankDrawn = groupTotal
			end
			bankSeparator:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -(y + SECTION_STATUS))
			bankSeparator:SetSize(math.max(100, targetWidth - 40), 1)
			bankSeparator:Show()
			y = y + SECTION_STATUS + SECTION_GAP
		end
	end

	for index = index + 1, MAX_SLOT_BUTTONS do
		if slotButtons[index] then slotButtons[index]:Hide() end
	end
	-- a fresh layout means no drag is in flight: clear the guard so a later click on
	-- the same slot is honoured (the flag only lives for the drag that set it)
	for _, button in pairs(slotButtons) do button.dragged = nil end
	if bankHeader and bankFreeText then
		if bankSectionShown then bankHeader:Show(); bankFreeText:Show()
		else bankHeader:Hide(); bankFreeText:Hide() end
	end
	if bankSeparator and not bankSectionShown then bankSeparator:Hide() end
	if bankShopButton then
		if WR.BankIsOpen and WR:BankIsOpen() then bankShopButton:Show() else bankShopButton:Hide() end
	end

	local height = BagsHeight(columns, slotSize)
	frame:SetSize(targetWidth, targetHeight)
	WR.bagsContentHeight = height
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
		freeText:SetText(GREEN .. tostring(WR.backpackFree or 0) .. "|r " .. GREY .. "of " ..
			tostring(WR.backpackTotal or 0) .. " backpack slots free|r")
		local footerAvailable = math.max(240, targetWidth - 40)
		local leftWidth, rightWidth = footerAvailable * 0.36, footerAvailable * 0.64
		freeText:SetWidth(rightWidth)
		moneyText:SetWidth(leftWidth)
		local footerFont = math.max(9, math.min(16, targetWidth * 0.035))
		if freeText.SetFont then freeText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", footerFont, "OUTLINE") end
		if moneyText.SetFont then moneyText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", footerFont, "OUTLINE") end
		WR.bagsFree = math.max(0, total - used)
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

-- Is the client's own bag window meant to stay on screen? (`/wr use openbag`)
function WR:KeepBagFramesOpen()
	local db = WR.DB and WR:DB()
	return (db and db.keepBagOpen) and true or false
end

-- The client's bag windows are never written to. Hiding, showing or hooking a Blizzard frame
-- is exactly what taints it, and on this client a tainted bank answers
-- `PurchaseBankTab()` protected. So the original UI is closed with the client's own global
-- functions, and whatever is left is *covered* by a frame of ours: visually gone, never
-- touched. The curtain is ours, so it can be shown, moved and hidden freely.
local CLIENT_BAG_WINDOWS = { "ContainerFrameCombinedBags", "BackpackFrame", "BagsFrame",
	"ContainerFrame1Tab", "ContainerFrameCombinedBagsTab" }
local CLIENT_BANK_WINDOWS = { "BankFrame", "BankSlotsFrame", "BankBagItemsFrame",
	"BankFrameSlotsFrame", "BankFrameMoneyFrame", "BankFramePurchaseButton", "BankBagFrame" }
local clientCurtains = {}

-- A curtain has to be above the window it covers, and "above" is not a fixed strata: a client
-- can put its bank in DIALOG, FULLSCREEN_DIALOG or higher. The curtain takes the target's own
-- strata and a level well above the target's, and the pane takes one step above the curtain.
local STRATA_ORDER = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local function StrataOf(target)
	local ok, strata = pcall(function()
		return type(target.GetFrameStrata) == "function" and target:GetFrameStrata() or nil
	end)
	if ok and STRATA_ORDER[strata] then return strata end
	return "HIGH"
end

local function LevelOf(target)
	local ok, level = pcall(function()
		return type(target.GetFrameLevel) == "function" and target:GetFrameLevel() or nil
	end)
	if ok and type(level) == "number" then return level end
	return 1
end

-- GetChildren() is a multi-return on some clients and a table on others. Both shapes are
-- read here; the bank code has its own reader and is left exactly as it is.
local function ChildFrames(parent)
	if type(parent) ~= "table" or type(parent.GetChildren) ~= "function" then return {} end
	local results = { pcall(function() return parent:GetChildren() end) }
	if not results[1] then return {} end
	-- a table of children is one return value; a frame is also a table, so tell them
	-- apart by the frame's methods before treating the first value as the list
	if type(results[2]) == "table" and type(results[2].GetChildren) ~= "function" and
		type(results[2].GetName) ~= "function" then
		return results[2]
	end
	local children = {}
	for index = 2, #results do
		if type(results[index]) == "table" then children[#children + 1] = results[index] end
	end
	return children
end

local function FrameRect(target)
	if type(target) ~= "table" or type(target.GetLeft) ~= "function" then return nil end
	local ok, left, right, top, bottom = pcall(function()
		return target:GetLeft(), target:GetRight(), target:GetTop(), target:GetBottom()
	end)
	if not ok or type(left) ~= "number" or type(right) ~= "number" or
		type(top) ~= "number" or type(bottom) ~= "number" then return nil end
	if right <= left or top <= bottom then return nil end
	return left, right, top, bottom
end

local function ScreenSize()
	if type(UIParent) ~= "table" then return 0, 0 end
	local ok, width, height = pcall(function()
		return type(UIParent.GetWidth) == "function" and UIParent:GetWidth() or 0,
			type(UIParent.GetHeight) == "function" and UIParent:GetHeight() or 0
	end)
	if not ok then return 0, 0 end
	return tonumber(width) or 0, tonumber(height) or 0
end

local function HugeRect(left, right, top, bottom, screenW, screenH)
	return screenW > 0 and screenH > 0 and
		(right - left) >= screenW * 0.9 and (top - bottom) >= screenH * 0.9
end

-- A curtain may cover a client window, never the whole game. 0.5.28 measured the union of
-- every visible descendant: one screen-sized child (or children in opposite corners) made the
-- union 1920x1080, and the "curtain" was the black screen in the live report. The replacement
-- works in regions:
--
--   * a screen-sized target is not a rectangle to cover; its visible children are;
--   * children that belong together (a panel and its slots) are merged;
--   * children in different parts of the screen stay separate curtains;
--   * a single curtain can never exceed 60% of the screen.
--
-- A normal window keeps its own rectangle and absorbs nearby tabs/bag bars. A child farther
-- away gets its own curtain rather than turning the space between them black.
local MAX_COVER_SCREEN_FRACTION = 0.60

local function RectArea(rect)
	return math.max(0, rect.right - rect.left) * math.max(0, rect.top - rect.bottom)
end

local function RectUnion(a, b)
	return { left = math.min(a.left, b.left), right = math.max(a.right, b.right),
		top = math.max(a.top, b.top), bottom = math.min(a.bottom, b.bottom) }
end

local function RectNear(a, b, margin)
	return not (a.right + margin < b.left or b.right + margin < a.left or
		a.top + margin < b.bottom or b.top + margin < a.bottom)
end

local function AddCoverRegion(regions, rect, screenW, screenH)
	if not rect or rect.right <= rect.left or rect.top <= rect.bottom then return end
	local limit = screenW * screenH * MAX_COVER_SCREEN_FRACTION
	if screenW <= 0 or screenH <= 0 or RectArea(rect) > limit then return end
	local index = 1
	while index <= #regions do
		local other = regions[index]
		if RectNear(rect, other, 12) then
			local merged = RectUnion(rect, other)
			if RectArea(merged) <= limit then
				table.remove(regions, index)
				rect = merged
				index = 1
			else
				index = index + 1
			end
		else
			index = index + 1
		end
	end
	regions[#regions + 1] = rect
end

local function CoverRects(target)
	local left, right, top, bottom = FrameRect(target)
	if not left then return {} end
	local screenW, screenH = ScreenSize()
	local limit = screenW * screenH * MAX_COVER_SCREEN_FRACTION
	local own = { left = left, right = right, top = top, bottom = bottom }
	local ownHuge = HugeRect(left, right, top, bottom, screenW, screenH)
	local children = {}
	for _, child in ipairs(ChildFrames(target)) do
		if type(child) == "table" then
			local shown = true
			if type(child.IsShown) == "function" then
				local okShown, value = pcall(function() return child:IsShown() end)
				shown = okShown and value and true or false
			end
			if shown then
				local cl, cr, ct, cb = FrameRect(child)
				if cl and not HugeRect(cl, cr, ct, cb, screenW, screenH) then
					local rect = { left = cl, right = cr, top = ct, bottom = cb }
					if RectArea(rect) > 16 then children[#children + 1] = rect end
			end
		end
		end
	end
	local regions = {}
	if ownHuge or (limit > 0 and RectArea(own) > limit) then
		for _, rect in ipairs(children) do AddCoverRegion(regions, rect, screenW, screenH) end
		return regions
	end
	-- A normal window is one region; nearby children join it, distant ones do not.
	local base = own
	regions[1] = base
	for _, rect in ipairs(children) do
		if RectNear(base, rect, 160) then
			local merged = RectUnion(base, rect)
			if limit <= 0 or RectArea(merged) <= limit then
				base = merged
				regions[1] = base
			else
				AddCoverRegion(regions, rect, screenW, screenH)
			end
		else
			AddCoverRegion(regions, rect, screenW, screenH)
		end
	end
	return regions
end

local function RaiseCurtain(curtain, target, deep)
	local strata, level = StrataOf(target), LevelOf(target)
	if deep then
		local function visit(parent, depth)
			if depth > 4 then return end
			for _, child in ipairs(ChildFrames(parent)) do
				if type(child) == "table" then
					local shown = true
					if type(child.IsShown) == "function" then
						local okShown, value = pcall(function() return child:IsShown() end)
						shown = okShown and value and true or false
					end
					if shown then
						local childStrata, childLevel = StrataOf(child), LevelOf(child)
						if STRATA_ORDER[childStrata] > STRATA_ORDER[strata] or
							(childStrata == strata and childLevel > level) then
							strata, level = childStrata, childLevel
						end
						visit(child, depth + 1)
					end
				end
			end
		end
		visit(target, 0)
	end
	level = level + 20
	if curtain.curtainStrata ~= strata then
		curtain:SetFrameStrata(strata)
		curtain.curtainStrata = strata
	end
	if curtain.curtainLevel ~= level then
		curtain:SetFrameLevel(level)
		curtain.curtainLevel = level
	end
end

local function PositionCurtain(curtain, rect)
	if not rect then return false end
	curtain:ClearAllPoints()
	curtain:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", rect.left, rect.top)
	curtain:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", rect.right, rect.bottom)
	return true
end

-- One logical cover per client window, and one curtain per region of it. Most windows need
-- one; a screen-sized container with panels in two corners needs two, and no longer paints
-- the space between them.
local clientCovers = {}

local function CurtainFor(key, owner, primary)
	local curtain = clientCurtains[key]
	if curtain then return curtain end
	local ok, created = pcall(function()
		return CreateFrame("Frame", "WarRoomClientCurtain" .. tostring(key), UIParent)
	end)
	if not ok or not created then return nil end
	curtain = created
	curtain.owner = owner
	curtain.coverIndex = tonumber(string.match(tostring(key), "#(%d+)$")) or 1
	-- Strata/level are set per target in RaiseCurtain: a fixed strata is what left the
	-- original bank UI visible in 0.5.26.
	curtain:SetFrameStrata("HIGH")
	if curtain.SetFrameLevel then curtain:SetFrameLevel(1) end
	local texture = curtain:CreateTexture(nil, "BACKGROUND")
	if texture then
		texture:SetAllPoints(curtain)
		if texture.SetTexture then texture:SetTexture("Interface\\Buttons\\WHITE8X8") end
		if texture.SetVertexColor then texture:SetVertexColor(0.02, 0.02, 0.03, 0.98) end
	end
	if curtain.EnableMouse then curtain:EnableMouse(true) end
	curtain:Hide()
	if primary then
		curtain:SetScript("OnUpdate", function(self)
			local cover = clientCovers[self.owner]
			local target = cover and cover.target
			if not target then
				self:Hide()
				return
			end
			if type(target.IsShown) == "function" then
				local okShown, shown = pcall(function() return target:IsShown() end)
				if not okShown or not shown then
					WR:HideClientCover(self.owner)
					return
				end
			end
			-- the client can raise, re-stratify, move or resize its window after we covered it
			local now = (_G.GetTime and GetTime()) or 0
			if not self.nextPosition or now >= self.nextPosition then
				self.nextPosition = now + 0.1
				WR:RefreshClientCover(self.owner)
			end
		end)
	end
	clientCurtains[key] = curtain
	return curtain
end

function WR:HideClientCover(name)
	local cover = clientCovers[name]
	if cover then cover.target = nil cover.count = 0 end
	for _, curtain in pairs(clientCurtains) do
		if curtain.owner == name then
			curtain.target = nil
			pcall(function() curtain:Hide() end)
		end
	end
end

-- Cover one client window with our frames. The client frame is only read: its position is
-- used to place our curtains, which is a write to our frames and nothing else.
function WR:RefreshClientCover(name)
	local cover = clientCovers[name]
	local clientFrame = cover and cover.target
	if type(clientFrame) ~= "table" or type(clientFrame.IsShown) ~= "function" then
		self:HideClientCover(name)
		return false
	end
	local ok, shown = pcall(function() return clientFrame:IsShown() end)
	if not ok or not shown then
		self:HideClientCover(name)
		return false
	end
	local regions = CoverRects(clientFrame)
	if #regions == 0 then
		self:HideClientCover(name)
		return false
	end
	for index, rect in ipairs(regions) do
		local key = index == 1 and name or (name .. "#" .. tostring(index))
		local curtain = CurtainFor(key, name, index == 1)
		if not curtain then return false end
		curtain.target = clientFrame
		curtain.coverIndex = index
		RaiseCurtain(curtain, clientFrame, true)
		if not PositionCurtain(curtain, rect) then
			curtain:Hide()
			return false
		end
		curtain:Show()
	end
	for _, curtain in pairs(clientCurtains) do
		if curtain.owner == name and curtain.coverIndex > #regions then
			curtain.target = nil
			pcall(function() curtain:Hide() end)
		end
	end
	cover.count = #regions
	return true
end

function WR:CoverClientFrame(name, clientFrame)
	if type(clientFrame) ~= "table" or type(clientFrame.IsShown) ~= "function" then return false end
	-- The bank frame is faded, not curtained: a curtain here is the black block that used to
	-- sit beside the visible bank art.
	if name == "BankFrame" and self.clientBankFramesHidden and
		self.clientBankFramesHidden[clientFrame] then
		self:HideClientCover(name)
		return false
	end
	local ok, shown = pcall(function() return clientFrame:IsShown() end)
	if not ok or not shown then
		self:HideClientCover(name)
		return false
	end
	clientCovers[name] = clientCovers[name] or {}
	clientCovers[name].target = clientFrame
	return self:RefreshClientCover(name)
end

function WR:HideClientCurtains()
	for name in pairs(clientCovers) do self:HideClientCover(name) end
	for _, curtain in pairs(clientCurtains) do
		curtain.target = nil
		pcall(function() curtain:Hide() end)
	end
end

-- Close the client's bag windows through the client's own functions, saved before the bag
-- keys were taken over. This is a function call, not a write to a frame, and it is the same
-- thing the client's own close button does.
--
-- The saved originals are not enough on their own. The client's CloseAllBags calls the
-- *global* CloseBackpack and CloseBag, and those names are our wrappers while WarRoom owns
-- the bags — so calling the saved CloseAllBags called straight back into WR:CloseBags and
-- left the real client window on screen. That is the "B opens both"/"red X comes back" bug.
-- The client functions are put back for the duration of the call and the wrappers restored
-- afterwards, so the client's close path is entirely the client's.
function WR:CloseClientBags()
	if self.closingClientBags then return false end
	self.closingClientBags = true
	local names = { "ToggleBackpack", "OpenBackpack", "CloseBackpack", "OpenAllBags",
		"CloseAllBags", "ToggleBag", "OpenBag", "CloseBag" }
	local originals = self.bagKeyOriginals or {}
	local current = {}
	for _, name in ipairs(names) do
		current[name] = _G[name]
		if type(originals[name]) == "function" then _G[name] = originals[name] end
	end
	-- With the keys taken, only the saved client originals may be called: a missing
	-- original means the current global is our wrapper, and calling it would recurse. A
	-- missing original is replaced by a no-op for the duration, so a client CloseAllBags
	-- that calls CloseBag cannot call back into WarRoom either.
	local noop = function() end
	for _, name in ipairs(names) do
		if type(originals[name]) ~= "function" then _G[name] = noop end
	end
	local function original(name)
		local fn = originals[name]
		if type(fn) == "function" then return fn end
		if not self.bagKeysTaken then
			fn = current[name]
			if type(fn) == "function" then return fn end
		end
		return nil
	end
	-- Call every close path the client has, not just the first one that exists: on a
	-- combined-bag client CloseAllBags closes the individual frames while CloseBackpack is
	-- what puts the combined window away (and the other way round on other clients).
	local closeAll = original("CloseAllBags")
	if closeAll then pcall(closeAll) end
	local closeBackpack = original("CloseBackpack")
	if closeBackpack and closeBackpack ~= closeAll then pcall(closeBackpack) end
	local closeBag = original("CloseBag")
	if closeBag and closeBag ~= closeAll and closeBag ~= closeBackpack then
		local last = tonumber(_G.NUM_TOTAL_BAG_FRAMES) or 13
		for bag = 0, last do pcall(closeBag, bag) end
	end
	for _, name in ipairs(names) do _G[name] = current[name] end
	self.closingClientBags = nil
	return true
end

function WR:AnyClientBagShown()
	for _, name in ipairs(CLIENT_BAG_WINDOWS) do
		local clientFrame = _G[name]
		if type(clientFrame) == "table" and type(clientFrame.IsShown) == "function" then
			local ok, shown = pcall(function() return clientFrame:IsShown() end)
			if ok and shown then return true end
		end
	end
	for index = 1, 13 do
		local clientFrame = _G["ContainerFrame" .. index]
		if type(clientFrame) == "table" and type(clientFrame.IsShown) == "function" then
			local ok, shown = pcall(function() return clientFrame:IsShown() end)
			if ok and shown then return true end
		end
	end
	return false
end

-- Cover every top-level client window whose name says it is a bag/bank window. The named
-- lists are the known shapes; the UIParent walk catches a client that names its combined
-- bank or bag window something else. Matching is anywhere in the name, not just a prefix:
-- 0.5.28 live left the bank visible, and a `BlizzardBank...` window starts with "Blizzard".
-- Our own frames are never candidates.
local function IsOurWindowName(name)
	return string.sub(name, 1, 7) == "WarRoom"
end

-- The bag bar and micro menu are not the backpack. 0.5.29 covered them and left two black
-- rectangles in the bottom-right corner, which the live report correctly rejected. They may
-- stay on screen; only the actual bag/bank windows are replaced.
local NEVER_COVER_WINDOWS = {
	BagsBar = true,
	MicroButtonAndBagsBar = true,
	ContainerFrameBagsBar = true,
}

local function ClientWindowNameMatches(name, needle)
	if IsOurWindowName(name) or NEVER_COVER_WINDOWS[name] then return false end
	if needle == "ContainerFrame" then
		-- `UIWidgetTopCenterContainerFrame` is not a bag; it only ends with the same word.
		return string.match(name, "^ContainerFrame%d+$") ~= nil
	end
	return string.find(string.lower(name), string.lower(needle), 1, true) ~= nil
end

local function CoverClientWindows(wr, covered, names, needle)
	for _, name in ipairs(names) do
		local clientFrame = _G[name]
		if clientFrame and wr:CoverClientFrame(name, clientFrame) then covered[name] = clientFrame end
	end
	if not UIParent or type(UIParent.GetChildren) ~= "function" then return end
	for _, child in ipairs(ChildFrames(UIParent)) do
		local ok, name = pcall(function()
			return type(child.GetName) == "function" and child:GetName() or nil
		end)
		if ok and type(name) == "string" and ClientWindowNameMatches(name, needle) and
			not covered[name] and wr:CoverClientFrame(name, child) then
			covered[name] = child
		end
	end
end

local function FrameName(frame)
	if type(frame) ~= "table" or type(frame.GetName) ~= "function" then return "?" end
	local ok, name = pcall(function() return frame:GetName() end)
	return ok and tostring(name) or "?"
end

local function RectText(frame)
	local left, right, top, bottom = FrameRect(frame)
	if not left then return "?" end
	return string.format("%.0f,%.0f,%.0f,%.0f", left, right, top, bottom)
end

-- Live geometry for the two questions a screenshot cannot answer: which client windows are
-- covered, and how big the curtains are. `/wr curtains` prints it.
function WR:CurtainReport()
	local lines = { "state: bagsShown=" .. tostring(self.bagsShown) ..
		" bankOpen=" .. tostring(bankOpen) ..
		" bankUIReleased=" .. tostring(self.bankUIReleased) ..
		" clientUIRestored=" .. tostring(self.clientUIRestored) }
	local names = {}
	for name in pairs(clientCurtains) do names[#names + 1] = name end
	table.sort(names)
	if #names == 0 then lines[#lines + 1] = "no curtains created" end
	for _, name in ipairs(names) do
		local curtain = clientCurtains[name]
		local target = curtain.target
		lines[#lines + 1] = name .. " target=" .. FrameName(target) ..
			" shown=" .. tostring(curtain:IsShown()) ..
			" strata=" .. tostring(curtain.GetFrameStrata and curtain:GetFrameStrata()) ..
			"/" .. tostring(curtain.GetFrameLevel and curtain:GetFrameLevel()) ..
			" targetStrata=" .. tostring(target and target.GetFrameStrata and target:GetFrameStrata()) ..
			"/" .. tostring(target and target.GetFrameLevel and target:GetFrameLevel()) ..
			" curtainRect=" .. RectText(curtain) .. " targetRect=" .. RectText(target)
	end
	return lines
end

-- Every visible top-level window, for the case where the client's bank/bag UI is not named
-- what this addon expects. `/wr windows` prints it.
function WR:WindowReport()
	local lines = {}
	local seen = {}
	for _, child in ipairs(ChildFrames(UIParent)) do
		if type(child) == "table" and not seen[child] then
			seen[child] = true
			local shown = true
			if type(child.IsShown) == "function" then
				local okShown, value = pcall(function() return child:IsShown() end)
				shown = okShown and value and true or false
			end
			if shown then
				lines[#lines + 1] = FrameName(child) .. " rect=" .. RectText(child) ..
					" strata=" .. tostring(child.GetFrameStrata and child:GetFrameStrata()) ..
					"/" .. tostring(child.GetFrameLevel and child:GetFrameLevel())
			end
		end
	end
	table.sort(lines)
	if #lines == 0 then lines[1] = "no visible top-level windows" end
	return lines
end

-- What is covered right now. `clientUIHidden` keeps its old name because `/wr diag`, the
-- harness and saved state read it, but it now means "covered by our curtain", not "hidden by
-- us": the client frame is still shown and still untainted.
function WR:UpdateClientCurtain(forceBags)
	local covered = {}
	-- `/wr bags client` means the client's windows are the only ones. Never cover them.
	if self:LeaveClientBags() then
		self:HideClientCurtains()
		self.clientUIHidden = {}
		self.bankUIHidden = false
		self.bankFrameTucked = false
		if frame then
			frame:SetFrameStrata("HIGH")
			if frame.warRoomBaseLevel then frame:SetFrameLevel(frame.warRoomBaseLevel) end
		end
		return false
	end
	local active = self.bagsShown and frame and frame:IsShown()
	local bankActive = active and bankOpen and not self.bankUIReleased
	-- After the red X the client's bag windows must stay away too, even though our pane is
	-- gone: a close function that could not put one away is not allowed to leave it on
	-- screen. `forceBags` is that case; a normal update only covers while our pane is up.
	local coverBags = (active and not self.bankUIReleased) or
		(forceBags and not self.bankUIReleased and not self.clientUIRestored and
			not self:KeepBagFramesOpen())
	if coverBags then
		if bankActive then
			CoverClientWindows(self, covered, CLIENT_BANK_WINDOWS, "Bank")
			for index = 1, 7 do
				local name = "BankFrameBag" .. index
				local clientFrame = _G[name]
				if clientFrame and self:CoverClientFrame(name, clientFrame) then
					covered[name] = clientFrame
				end
			end
		end
		-- at the bank the client's bag windows go too; outside it, `/wr bags client` and
		-- `/wr use openbag` are the two trials that leave them alone
		local skipBags = self:LeaveClientBags() or self:KeepBagFramesOpen() or self.clientUIRestored
		if bankActive or not skipBags then
			CoverClientWindows(self, covered, CLIENT_BAG_WINDOWS, "ContainerFrame")
			CoverClientWindows(self, covered, {}, "Backpack")
			CoverClientWindows(self, covered, {}, "Bags")
			for index = 1, 13 do
				local name = "ContainerFrame" .. index
				local clientFrame = _G[name]
				if clientFrame and self:CoverClientFrame(name, clientFrame) then
					covered[name] = clientFrame
				end
			end
		end
	end
	for name, curtain in pairs(clientCurtains) do
		if not covered[curtain.owner] then
			curtain.target = nil
			pcall(function() curtain:Hide() end)
		end
	end
	self.clientUIHidden = covered
	local bankCovered = false
	for name in pairs(covered) do
		if string.find(string.lower(tostring(name)), "bank", 1, true) then bankCovered = true end
	end
	local bankHidden = self.clientBankFramesHidden and next(self.clientBankFramesHidden) ~= nil
	self.bankUIHidden = (bankActive and (bankCovered or bankHidden)) and true or false
	-- the name the rest of the file and `/wr diag` know this by
	self.bankFrameTucked = self.bankUIHidden
	if frame then
		if self.bankUIReleased then
			-- the Bank slots button: our pane gets out of the way so the untouched client
			-- window can be used, Purchase included
			frame:SetFrameStrata("BACKGROUND")
			if frame.warRoomBaseLevel then frame:SetFrameLevel(frame.warRoomBaseLevel) end
		else
			-- above the highest curtain, which is above the client window it covers
			local topStrata, topLevel
			for _, curtain in pairs(clientCurtains) do
				local strata = curtain.curtainStrata
				local level = curtain.curtainLevel
				local shown = curtain.IsShown and curtain:IsShown()
				if shown and strata and level and (not topStrata or
					STRATA_ORDER[strata] > STRATA_ORDER[topStrata] or
					(STRATA_ORDER[strata] == STRATA_ORDER[topStrata] and level > topLevel)) then
					topStrata, topLevel = strata, level
				end
			end
			if topStrata then
				frame:SetFrameStrata(topStrata)
				frame:SetFrameLevel(topLevel + 10)
			else
				frame:SetFrameStrata("HIGH")
				if frame.warRoomBaseLevel then frame:SetFrameLevel(frame.warRoomBaseLevel) end
			end
		end
	end
	return next(covered) ~= nil
end

function WR:HideBlizzardBags()
	-- `/wr bags client` and the `/wr use openbag` trial are explicit decisions to let the
	-- client's own bag window stay; every other opening takes it away with the client's own
	-- close function, so B cannot leave the two windows side by side.
	if not WR:LeaveClientBags() and not WR:KeepBagFramesOpen() and
		not WR.clientUIRestored and WR:AnyClientBagShown() then
		WR:CloseClientBags()
	end
	-- At the bank the client's BankFrame is hidden immediately, not on the next tick: the
	-- black curtain was only ever a stand-in and the live report saw both windows at once.
	if bankOpen and not WR.bankUIReleased and not WR:LeaveClientBags() and
		WR.bagsShown and frame and frame:IsShown() then
		return WR:HideClientBankUI()
	end
	if WR:GuildBankIsOpen() and not WR:LeaveClientBags() and WR.bagsShown and frame and frame:IsShown() then
		WR:HideClientGuildBankUI()
	end
	return WR:UpdateClientCurtain()
end

-- mode: "bags" (default) or "bank". `bank` shows the live bank when it is open,
-- else the saved snapshot, which is the whole point of opening it on the road.
function WR:OpenBags(mode)
	-- `/wr bags client` is a deliberate "use the client's window instead" mode. It is not
	-- "open two bag windows", so there is no WarRoom bag pane to open in it.
	if self:LeaveClientBags() then return false end
	local built = BuildBags()
	if not built then
		self.bagsWanted = mode or "bags"
		if InCombat() and not self.bagsCombatWarned then
			self.bagsCombatWarned = true
			self:Print("the bag pane cannot be prepared in combat " .. GREY ..
				"— it opens as soon as combat ends|r")
		end
		return false
	end
	self.bagsWanted = nil
	-- opening our pane is a fresh decision to be the bag/bank window: the Bank slots
	-- button's release lasts until the pane is opened again, and a pane the player closed
	-- is allowed to open again only when the player asks for it
	self.clientUIRestored = false
	self.bankUIReleased = false
	self.bagsDismissed = false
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
	-- This closes WarRoom's bank pane, not the client's bank session. Keep bankOpen and
	-- the visit timestamp until BANKFRAME_CLOSED; BankIsOpen relies on them while the client
	-- frame is transparent. The previous unconditional reset made CloseBags restore the
	-- visible Blizzard window immediately behind the red X.
	if not open then
		bankOpen = false
		self.bankVisit = false
		WR.bankFrameTucked = false
		WR.bankOpenedAt = nil
		WR.bankSignature = nil
		pcall(function() WR:RestoreClientBankUI("bankclosed") end)
	end
	WR.bankUIReleased = false
	if self.bagsShown and frame and frame:IsShown() then pcall(function() WR:BagsUpdate() end) end
	return open and true or false
end

function WR:CloseBags()
	-- the player closed the pane: the ticker must not open it again just because the
	-- client's bag window appeared. B (or `/wr bags`) is what opens it next.
	self.bagsDismissed = true
	if not frame then return true end
	bankSnapshotMode = false
	frame:Hide()
	self.bagsShown = false
	-- the window going away takes the bank with it (OnHide calls CloseBank)
	if self.BankIsOpen and self:BankIsOpen() then
		pcall(function() self:CloseBank() end)
	end
	-- the client's own bag windows are closed by the client's own function, and our
	-- curtains come down. Nothing of the client's is left hidden or shown by us.
	if not self:LeaveClientBags() then pcall(function() self:CloseClientBags() end) end
	if not (self.BankIsOpen and self:BankIsOpen()) then
		pcall(function() self:RestoreClientBankUI("pane") end)
	end
	-- a client window the close functions could not put away is still not allowed on
	-- screen: cover it until the client closes it, and never reopen our pane for it
	if not self:LeaveClientBags() and self:AnyClientBagShown() then
		pcall(function() self:UpdateClientCurtain(true) end)
	end
	return true
end

function WR:ToggleBags()
	if self:LeaveClientBags() then
		-- the client's key is the one that opens the window; mimic it rather than replacing it
		local original = (WR.bagKeyOriginals and WR.bagKeyOriginals.ToggleBackpack) or
			_G.ToggleBackpackWarRoom or _G.ToggleBackpack
		if type(original) == "function" and original ~= self.ToggleBags then
			pcall(original)
			return true
		end
	end
	if frame and frame:IsShown() then return self:CloseBags() end
	return self:OpenBags()
end

-- Half a second is fast enough for a bag and slow enough to cost nothing. This tick makes
-- ownership unambiguous:
--
--   * WarRoom owns the bags (the default): a client bag window that appears is closed with
--     the client's own function, and our pane is the one that opens. B can never leave the
--     backpack and WarRoom side by side.
--   * `/wr bags client`: the client owns the bags. WarRoom does not follow it, open beside
--     it, or reopen when the client window closes. Our pane is not in the picture.
--
-- The old "follow" behaviour was exactly the red-X bug: closing our pane left the client's
-- window on screen, the next tick saw it, and opened our pane again.
function WR:BagFrameTick()
	if self:LeaveClientBags() then
		if self.bagsShown and not (self.BankIsOpen and self:BankIsOpen()) and
			not bankSnapshotMode then
			pcall(function() self:CloseBags() end)
			return "client"
		end
		return nil
	end
	-- the bank closing gave the client its windows back: leave them there until our
	-- pane is opened again (which clears this flag)
	if self.clientUIRestored then return nil end
	if self:KeepBagFramesOpen() then return nil end
	if not self:AnyClientBagShown() then
		-- the client's window went away: drop a curtain that was covering it now rather
		-- than waiting for the curtain's own next frame
		if next(self.clientUIHidden or {}) then
			pcall(function() self:UpdateClientCurtain(not self.bagsShown) end)
		end
		return nil
	end
	-- A client bag window is on screen in a mode where it should not be. Close it through
	-- the client's own function. It is only replaced by our pane if the player has not
	-- just closed our pane: the red X must leave both windows closed, not reopen ours on
	-- the next tick.
	pcall(function() self:CloseClientBags() end)
	pcall(function() self:UpdateClientCurtain(not self.bagsShown) end)
	if not self.bagsShown and not self.bagsDismissed then
		pcall(function() self:OpenBags("bags") end)
		return "reclaimed"
	end
	return "closed"
end

-- ------------------------------------------------------------------ the bank
-- The bank is open when the client says so: BANKFRAME_OPENED starts the visit and
-- BANKFRAME_CLOSED ends it. While our pane is the bank window the client's own BankFrame is
-- covered by our curtain, not hidden: its IsShown stays true and it stays untainted, which is
-- what lets the player buy bank slots from it. The events are the authority while covered.
local function BankFrame()
	local bank = _G.BankFrame
	if type(bank) == "table" then return bank end
	return nil
end

function WR:BankIsOpen()
	if self.bankUIHidden then
		-- the client's frame is covered: the visit is the event's answer, not a frame state
		-- we changed (we did not change it)
		return bankOpen and true or false
	end
	local bank = BankFrame()
	if bank and bank.IsShown then
		local ok, shown = pcall(function() return bank:IsShown() end)
		if ok then return shown and true or false end
	end
	return bankOpen
end

-- The client's bank window, and the bag windows that come with it, while our pane is the one
-- on screen. A direct Hide() was tried in 0.5.30 and live did exactly what the old D49 note
-- warned: the bank session ended and neither bank window opened. So BankFrame is hidden
-- *visually* instead: alpha 0 with the mouse off. The frame stays shown, the bank session and
-- its containers stay alive, and there is no curtain left to paint a black block beside it.
--
-- The cost is the known D68 one: writing alpha to a Blizzard frame is a taint, and this is
-- reported honestly in `bank purchase:`. It is restored on every close path.
function WR:HideClientBankUI()
	if self.bankUIReleased then return false end
	-- the visit starts with the client's event, not with a BankFrame that happens to be on
	-- screen: a frame shown for some other reason is not a bank to hide.
	if not bankOpen then return false end
	local bank = BankFrame()
	if bank and type(bank.IsShown) == "function" and type(bank.SetAlpha) == "function" then
		local okShown, shown = pcall(function() return bank:IsShown() end)
		if okShown and shown then
			self.clientBankFramesHidden = self.clientBankFramesHidden or {}
			if not self.clientBankFramesHidden[bank] then
				local alpha, mouse = 1, true
				if type(bank.GetAlpha) == "function" then
					local okAlpha, value = pcall(function() return bank:GetAlpha() end)
					if okAlpha and type(value) == "number" then alpha = value end
				end
				if type(bank.IsMouseEnabled) == "function" then
					local okMouse, value = pcall(function() return bank:IsMouseEnabled() end)
					if okMouse and value ~= nil then mouse = value and true or false end
				end
				self.clientBankFramesHidden[bank] = { alpha = alpha, mouse = mouse }
				pcall(function() bank:SetAlpha(0) end)
				if type(bank.EnableMouse) == "function" then
					pcall(function() bank:EnableMouse(false) end)
				end
			end
		end
	end
	local covered = self:UpdateClientCurtain()
	if self.clientBankFramesHidden and next(self.clientBankFramesHidden) then
		self.bankUIHidden = true
		self.bankFrameTucked = true
		covered = true
	end
	return covered
end

-- Give the client its window back on every path, including `bankclosed`: the alpha is ours and
-- must not survive the visit. The bank frame itself is never shown or hidden here — the client
-- owns that — so a closed bank stays closed.
function WR:RestoreClientBankUI(reason)
	self:HideClientCurtains()
	self.clientUIHidden = {}
	self.bankUIHidden = false
	self.bankFrameTucked = false
	local hidden = self.clientBankFramesHidden
	self.clientBankFramesHidden = nil
	if hidden then
		for clientFrame, saved in pairs(hidden) do
			if type(clientFrame) == "table" then
				if type(clientFrame.SetAlpha) == "function" then
					pcall(function() clientFrame:SetAlpha(saved.alpha or 1) end)
				end
				if type(clientFrame.EnableMouse) == "function" then
					pcall(function() clientFrame:EnableMouse(saved.mouse ~= false) end)
				end
			end
		end
	end
	-- the BagsUpdate that follows a bank close (or the Bank slots button) must not take
	-- the windows straight back; a plain pane close hides our frame, so it needs no guard
	if reason == "bankclosed" or reason == "shop" then self.clientUIRestored = true end
	-- the Bank slots release lasts while the pane is open; any other restore ends it
	if reason ~= "shop" then self.bankUIReleased = false end
	if frame then
		if self.bankUIReleased then
			frame:SetFrameStrata("BACKGROUND")
		else
			frame:SetFrameStrata("HIGH")
		end
		if frame.warRoomBaseLevel then frame:SetFrameLevel(frame.warRoomBaseLevel) end
	end
	return true
end

local function GuildBankUIFrameState(frame, saved)
	if type(frame) ~= "table" then return end
	saved.frames = saved.frames or {}
	if not saved.frames[frame] then
		local alpha, mouse = 1, true
		if type(frame.GetAlpha) == "function" then
			local ok, value = pcall(frame.GetAlpha, frame)
			if ok and type(value) == "number" then alpha = value end
		end
		if type(frame.IsMouseEnabled) == "function" then
			local ok, value = pcall(frame.IsMouseEnabled, frame)
			if ok and value ~= nil then mouse = value and true or false end
		end
		saved.frames[frame] = { alpha = alpha, mouse = mouse }
	end
	if type(frame.SetAlpha) == "function" then pcall(frame.SetAlpha, frame, 0) end
	if type(frame.EnableMouse) == "function" then pcall(frame.EnableMouse, frame, false) end
	if type(frame.GetChildren) == "function" then
		local ok, children = pcall(function() return { frame:GetChildren() } end)
		if ok then for _, child in pairs(children) do GuildBankUIFrameState(child, saved) end end
	end
	if type(frame.GetRegions) == "function" then
		local ok, regions = pcall(function() return { frame:GetRegions() } end)
		if ok then for _, region in pairs(regions) do GuildBankUIFrameState(region, saved) end end
	end
end

function WR:HideClientGuildBankUI()
	local guild = _G.GuildBankFrame
	if type(guild) ~= "table" then return false end
	if savedGuildBankUI and savedGuildBankUI.frame ~= guild then return false end
	if not savedGuildBankUI then savedGuildBankUI = { frame = guild, frames = {} } end
	GuildBankUIFrameState(guild, savedGuildBankUI)
	-- Blizzard may show the root again after the opened event; reapply visual suppression
	-- after its Show handler without hiding it (the live guild-bank session must stay open).
	if not hookedGuildBankFrames[guild] and type(_G.hooksecurefunc) == "function" then
		local okHook = pcall(_G.hooksecurefunc, guild, "Show", function()
			if savedGuildBankUI and savedGuildBankUI.frame == guild then
				GuildBankUIFrameState(guild, savedGuildBankUI)
			end
		end)
		if okHook then hookedGuildBankFrames[guild] = true end
	end
	self.guildBankUIHidden = true
	return true
end

function WR:RestoreClientGuildBankUI()
	local saved = savedGuildBankUI
	if not saved then self.guildBankUIHidden = false; return false end
	for clientFrame, state in pairs(saved.frames or {}) do
		if type(clientFrame) == "table" then
			if type(clientFrame.SetAlpha) == "function" then pcall(clientFrame.SetAlpha, clientFrame, state.alpha or 1) end
			if type(clientFrame.EnableMouse) == "function" then pcall(clientFrame.EnableMouse, clientFrame, state.mouse ~= false) end
		end
	end
	savedGuildBankUI = nil
	self.guildBankUIHidden = false
	return true
end

-- Kept as the name the ticker and older callers use.
WR.TuckBankFrame = function(self) return self:HideClientBankUI() end
WR.RestoreBankFrame = function(self) return self:RestoreClientBankUI("pane") end

-- What the bank holds, as a cheap signature: the count of readable items and the total
-- of their stacks. Changes when the client fills the bank in, which is what the grid
-- watches for while the bank is open.
function WR:BankSignature()
	local total, items = 0, 0
	for _, holder in ipairs(self:BankHolders()) do
		total = total + holder.slots
		for slot = 1, holder.slots do
			local item = BagItem(holder.bag, slot)
			if item then items = items + 1 end
		end
	end
	return items, total
end

-- Called every half second while the window is up (and once when the bank opens): reads
-- the bank, and rebuilds the grid if the answer changed. Without this, a bank whose slots
-- the client fills in a moment after BANKFRAME_OPENED stayed empty on screen.
function WR:BankTick()
	-- `/wr bags client` leaves the bank to the client as well: no WarRoom bank pane, no
	-- covering, no fight. The open/close events still keep the saved snapshot current.
	if self:LeaveClientBags() then
		if self:BankIsOpen() then pcall(function() self:SaveBankSnapshot() end) end
		return nil
	end
	local open = self:BankIsOpen()
	if open and not bankOpen then
		bankOpen = true
		self.bankVisit = true
		self.bankOpenedAt = (_G.GetTime and GetTime()) or 0
		-- which container the bank really is (the items are not always in -1)
		pcall(function() WR:ProbeBanks() end)
		self.bankProbeAt = (_G.GetTime and GetTime()) or 0
		if self.bagsShown and frame then pcall(function() WR:OpenBags("bank") end) end
	end
	if not open and bankOpen then
		-- a client can fire BANKFRAME_OPENED a moment before its frame answers IsShown.
		-- Give it that moment: closing on the first unanswered tick would empty the pane
		-- of a bank that is really there.
		local now = (_G.GetTime and GetTime()) or 0
		if self.bankOpenedAt and now > 0 and (now - self.bankOpenedAt) < 2 then return nil end
		self.bankVisit = false
		self.bankDrawn = nil
		self.bankOpenedAt = nil
		WR.allowBankFrame = false
		pcall(function() WR:SaveBankSnapshot() end)
		bankOpen = false
		pcall(function() WR:RestoreClientBankUI("bankclosed") end)
		if self.bagsShown and frame then pcall(function() WR:BagsUpdate() end) end
		return "closed"
	end
	if not open then return nil end
	if not self.bagsShown or not frame then
		-- The player closed only WarRoom's pane. Keep the Blizzard frame transparent for
		-- the rest of this live bank visit; revealing it here is the popup-over-the-red-X
		-- regression. BANKFRAME_CLOSED/logout owns restoration.
		pcall(function() WR:SaveBankSnapshot() end)
		return nil
	end
	pcall(function() WR:HideClientBankUI() end)
	-- the client can fill the bank a moment after the window opens, and on a custom client
	-- the items can appear in a different container than the one probed at open
	local now = (_G.GetTime and GetTime()) or 0
	if not self.bankProbeAt or (now - self.bankProbeAt) > 3 then
		pcall(function() WR:ProbeBanks() end)
		self.bankProbeAt = now
	end
	local items, total = self:BankSignature()
	-- the *rows* belong in the signature: on this client the honest size settles a moment after
	-- the window opens (80 → 32), and a pane laid out from the first answer kept saying 80
	-- because only the items were watched
	-- and the *drawn* count belongs in it too: the truth can settle while the caption stays
	-- behind, and a signature built only from the truth would never notice the difference
	local signature = tostring(items) .. "/" .. tostring(total) .. "/" ..
		tostring(WR:BankRowCount()) .. "/" .. tostring(WR.bankDrawn or -1)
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
-- Should WarRoom leave the client's own bag window alone?
--
-- Hiding it, hooking it and taking the bag key over are all *writes* into frames Blizzard owns,
-- and on retail-derived clients (this one is build 71139, i.e. 12.1.x) that is the documented
-- way to break using items: the classic reports are "open all bags from an addon, then no item
-- can be used until /reload", and "TitanBag has been blocked from an action only available to
-- the Blizzard UI" — with stock bags working fine in the same session. Our pane never opens the
-- client's frames, but it does hide them and hook them, which is the same class of touch.
--
-- So there is a mode where the client's window is the one that opens, untouched, and our pane
-- simply follows it. `/wr bags client` switches it on. Right click in our pane is now WarRoom's
-- own secure slot button, so it does not depend on that window either way.
local BAG_KEY_NAMES = { "ToggleBackpack", "OpenBackpack", "CloseBackpack", "OpenAllBags",
	"CloseAllBags", "ToggleBag", "OpenBag", "CloseBag" }

function WR:LeaveClientBags()
	local db = WR.DB and WR:DB()
	return (db and db.leaveClientBags) and true or false
end

-- Stable wrappers: `TakeOverBagKeys` runs more than once (login, entering the world, the
-- `/wr bags` switch), and a fresh closure each time would make the previous wrapper look like
-- a client function to save. The client originals are saved once, the first time they are seen.
local function BagKeyOpen() if WR.OpenBags then WR:OpenBags() end end
local function BagKeyClose() if WR.CloseBags then WR:CloseBags() end end
local function BagKeyToggle() if WR.ToggleBags then WR:ToggleBags() end end

function WR:TakeOverBagKeys()
	WR.bagKeyOriginals = WR.bagKeyOriginals or {}
	WR.bagKeyHandlers = WR.bagKeyHandlers or {}
	local function replace(name, handler)
		local current = _G[name]
		-- A client function that appeared after the first takeover (a load-on-demand bag UI)
		-- is still the original to save. Our own wrapper is not.
		if type(current) == "function" and current ~= WR.bagKeyHandlers[name] and
			current ~= WR.bagKeyOriginals[name] then
			WR.bagKeyOriginals[name] = current
			_G[name .. "WarRoom"] = current
		end
		WR.bagKeyHandlers[name] = handler
		_G[name] = handler
	end
	if WR:LeaveClientBags() then
		-- give the client its keys back: `ToggleBackpack` and friends were saved on the way in
		for _, name in ipairs(BAG_KEY_NAMES) do
			local original = WR.bagKeyOriginals and WR.bagKeyOriginals[name]
			if type(original) == "function" and _G[name] ~= original then _G[name] = original end
		end
		self.bagKeysTaken = false
		return false
	end
	-- B is a toggle. 0.5.26 replaced ToggleBackpack with open, so the key could only ever
	-- open the pane, and the next press fell through to whatever else the client had bound.
	replace("ToggleBackpack", BagKeyToggle)
	replace("OpenBackpack", BagKeyOpen)
	replace("CloseBackpack", BagKeyClose)
	replace("OpenAllBags", BagKeyOpen)
	replace("CloseAllBags", BagKeyClose)
	-- the click on one of the five bag buttons takes this road, not ToggleBackpack
	replace("ToggleBag", BagKeyToggle)
	replace("OpenBag", BagKeyOpen)
	replace("CloseBag", BagKeyClose)
	self.bagKeysTaken = true
	return true
end

-- What the bag keys are doing, for `/wr diag`: a B that opens the client's backpack is a key
-- that is not ours (a late bag UI, another addon), and the report should say so.
function WR:BagKeyStatus()
	if self.customBagsDisabled then return "custom bag and bank UI disabled · client/Bagnon keys untouched" end
	local originals, wrapped = 0, 0
	for _, name in ipairs(BAG_KEY_NAMES) do
		if type(self.bagKeyOriginals and self.bagKeyOriginals[name]) == "function" then
			originals = originals + 1
		end
		if self.bagKeyHandlers and _G[name] == self.bagKeyHandlers[name] then
			wrapped = wrapped + 1
		end
	end
	local parts = { self.bagKeysTaken and "B/bag keys are Mavo Addondon's" or "the client's bag keys" }
	parts[#parts + 1] = tostring(wrapped) .. "/" .. tostring(#BAG_KEY_NAMES) .. " wrapped"
	parts[#parts + 1] = tostring(originals) .. " client originals saved"
	parts[#parts + 1] = self.bagsDismissed and "pane closed by the player" or "pane may open"
	parts[#parts + 1] = self:AnyClientBagShown() and "a client bag window is on screen" or
		"no client bag window"
	return table.concat(parts, " · ")
end

-- Belt and braces: even if some other code shows Blizzard's frame directly, it is hidden
-- again the moment it appears and ours takes its place. This is what "the main bag menu
-- still exists" needed — overriding the key functions alone was not enough.
function WR:HookBlizzardFrames()
	-- Never hook, hide or show a Blizzard bag/bank frame. A write to one of those frames is
	-- what taints it, and on this client a tainted bank answers `PurchaseBankTab()` protected.
	-- The bag keys are taken over instead, the client's own close functions close its windows,
	-- and our own curtain covers anything that is still on screen. Kept as a function because
	-- `/wr diag`, the harness and older callers ask it.
	self.blizzardFramesHooked = false
	return false
end

-- B opens the bags even if something else owns the binding, and a stray Blizzard
-- container frame is hidden the moment it appears: two bag windows is the bug, not a feature.
function WR:BagsOnLoad()
	-- 0.5.26's diag said `bank window: left to the client (/wr bags client)` and the
	-- screenshot had the original backpack and our pane at once. That was an old trial flag
	-- surviving in saved variables. Reset it (and the old open-bag trial) once; a choice made
	-- after this point is remembered. Client mode is now "the client's window instead",
	-- never "both", so it cannot bring the two-window fight back.
	local db = WR.DB and WR:DB()
	if db and (tonumber(db.bagsClientReset) or 0) < 3 then
		db.leaveClientBags = false
		db.keepBagOpen = false
		db.bagsClientReset = 3
	end
	self.bagsDismissed = false
	local watcher = CreateFrame("Frame", "WarRoomBagsWatch", UIParent)
	watcher:RegisterEvent("ADDON_LOADED")
	watcher:RegisterEvent("PLAYER_LOGIN")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	watcher:SetScript("OnEvent", function(_, event, arg1)
		if event == "ADDON_LOADED" and arg1 ~= ADDON then return end
		-- SavedVariables are only real from ADDON_LOADED on. InitDB clears the old trial
		-- modes, and taking the keys afterwards is what makes B WarRoom's key again.
		if WR.InitDB then pcall(function() WR:InitDB() end) end
		WR:TakeOverBagKeys()
		WR:HookBlizzardFrames()
		if event ~= "ADDON_LOADED" then
			-- Build the secure slot buttons while the player is out of combat. This is what
			-- keeps the first B press from being the moment SetAttribute is first tried.
			if not InCombat() then pcall(function() BuildBags() end) end
		if WR.bagsWanted and not InCombat() then
			local mode = WR.bagsWanted
			WR.bagsWanted = nil
			pcall(function() WR:OpenBags(mode) end)
		end
	end
	end)
	self.bagsWatcher = watcher
	pcall(function() WR:TakeOverBagKeys() end)
	pcall(function() WR:HookBlizzardFrames() end)
	return true
end

-- Keep the inventory implementation shipped but dormant: Bagnon owns bags and bank UI
-- until the custom pane is deliberately re-enabled in a later release.
WR.customBagsDisabled = true
if not WR.customBagsDisabled then WR:BagsOnLoad() end

-- start the banker watcher only when the custom inventory feature is enabled
if not WR.customBagsDisabled then WR:TakeOverBanker() end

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
			pcall(function() WR:BagFrameTick() end)
		end
	end)
	ticker = created
	WR.ticker = created
	return ticker
end

if not WR.customBagsDisabled then WR:StartTick() end
