-- WarRoom / Scan.lua — our own auction house scanner.
--
-- No other addon needed. The client does the work:
--
--   C_AuctionHouse.SendBrowseQuery({searchString="", sorts={}, filters={}, itemClassFilters={}})
--   -> AUCTION_HOUSE_BROWSE_RESULTS_ADDED / _UPDATED fires per page
--   -> C_AuctionHouse.GetBrowseResults() returns that page
--   -> C_AuctionHouse.HasFullBrowseResults() / RequestMoreBrowseResults() pages through
--
-- Each result carries itemKey (-> itemID), minPrice (unit price on commodities) and
-- totalQuantity. We keep the lowest unit price and the quantity seen, per item, and
-- write it into the price book with source "scan".

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local GOLD, GREY, WHITE, RED, GREEN = "|cffffd200", "|cff808080", "|cffffffff", "|cffff4040", "|cff20ff20"

local function Num(value)
	if type(value) ~= "number" then return nil end
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

WR.scan = WR.scan or { running = false, prices = {}, pages = 0, results = 0 }

local function API()
	local api = _G.C_AuctionHouse
	if type(api) ~= "table" then return nil end
	return api
end

-- ------------------------------------------------------------------ reading results

-- Two shapes exist in the wild: GetBrowseResults() (a table) and the indexed
-- GetNumBrowseResults()/GetBrowseResultInfo(i) pair. Try the cheap one first.
local function ReadResults()
	local api = API()
	if not api then return {}, nil end

	local ok, results = pcall(function()
		if api.GetBrowseResults then
			return api.GetBrowseResults()
		end
	end)
	if ok and type(results) == "table" and #results > 0 then
		return results, "GetBrowseResults"
	end

	local collected = {}
	local okCount, count = pcall(function()
		if api.GetNumBrowseResults then return api.GetNumBrowseResults() end
	end)
	if okCount and Num(count) and api.GetBrowseResultInfo then
		for index = 1, count do
			local okInfo, info = pcall(api.GetBrowseResultInfo, index)
			if okInfo and type(info) == "table" then
				collected[#collected + 1] = info
			end
		end
	end
	return collected, "GetBrowseResultInfo"
end

local function ItemIDFromKey(itemKey)
	if not itemKey then return nil end
	local api = API()
	if api and api.GetItemKeyInfo then
		local ok, info = pcall(api.GetItemKeyInfo, itemKey)
		if ok and type(info) == "table" then
			local itemID = Num(info.itemID)
			if itemID then return itemID end
		end
	end
	-- ItemKeyMixin exposes itemID directly on some builds.
	local direct = Num(itemKey.itemID)
	if direct then return direct end
	return nil
end

local function UnitPrice(info, quantity)
	local price = Num(info.minPrice)
	local kind = price and "unit price" or nil
	if not price then
		local buyout = Num(info.buyoutAmount)
		if buyout then
			price = quantity and quantity > 0 and buyout / quantity or buyout
			kind = "buyout per item"
		else
			local bid = Num(info.minBid)
			if bid then
				price = quantity and quantity > 0 and bid / quantity or bid
				kind = "starting bid per item"
			end
		end
	end
	if not price or price <= 0 then return nil end
	return math.floor(price + 0.5), kind
end

-- ------------------------------------------------------------------ scan loop

function WR:ScanRunning()
	return self.scan and self.scan.running or false
end

function WR:CollectScanResults(results)
	local scan = self.scan
	local counted = 0
	for _, info in ipairs(results or {}) do
		local quantity = Num(info.totalQuantity) or Num(info.quantity) or 0
		if quantity > 0 then
			local itemID = ItemIDFromKey(info.itemKey)
			local price, kind
			if itemID then price, kind = UnitPrice(info, quantity) end
			if itemID and price then
				local entry = scan.prices[itemID]
				if not entry then
					scan.prices[itemID] = { min = price, kind = kind, qty = quantity, listings = 1 }
				else
					if price < entry.min then entry.min, entry.kind = price, kind end
					entry.qty = entry.qty + quantity
					entry.listings = entry.listings + 1
				end
				counted = counted + 1
			end
		end
	end
	scan.results = (scan.results or 0) + counted
	return counted
end

function WR:ScanProgress()
	local scan = self.scan
	if not scan.running then return end
	if scan.results and scan.results > 0 and scan.results % 500 < 20 then
		self:Print(string.format("scanning… %d listings, %d items, %d pages",
			scan.results, self:CountKeys(scan.prices), scan.pages or 0))
	end
end

function WR:RequestMorePages()
	local api = API()
	if not api then return false, "no auction API" end
	if api.HasFullBrowseResults then
		local ok, full = pcall(api.HasFullBrowseResults)
		if ok and full then
			return false, "full"
		end
	end
	if not api.RequestMoreBrowseResults then
		return false, "no RequestMoreBrowseResults"
	end
	local ok, err = pcall(api.RequestMoreBrowseResults)
	if not ok then return false, tostring(err) end
	self.scan.pages = (self.scan.pages or 0) + 1
	return true, "more"
end

function WR:FinishScan(reason)
	local scan = self.scan
	if not scan.running then return 0 end
	scan.running = false

	local count, cheapest, dearest = 0, nil, nil
	for itemID, entry in pairs(scan.prices) do
		if self:SetPrice(itemID, entry.min, "scan") then
			local stored = self:PriceEntry(itemID)
			if stored then
				stored.qty = entry.qty
				stored.listings = entry.listings
				stored.scannedAt = time and time() or 0
			end
			count = count + 1
			if not cheapest or entry.min < cheapest then cheapest = entry.min end
			if not dearest or entry.min > dearest then dearest = entry.min end
		end
	end

	local db = self:DB()
	db.lastScan = {
		at = time and time() or 0,
		items = count,
		listings = scan.results or 0,
		pages = scan.pages or 0,
		reason = reason or "done",
	}
	-- Keep the just-finished AH prices available for the character-specific gear export.
	-- The game addon API cannot write arbitrary .txt files; the export window below
	-- presents copyable tab-separated text for the user to save with its suggested name.
	local priceSnapshot = {}
	for itemID, entry in pairs(scan.prices or {}) do
		priceSnapshot[#priceSnapshot + 1] = {
			itemID = itemID, min = entry.min, kind = entry.kind, qty = entry.qty,
		}
	end
	table.sort(priceSnapshot, function(a, b) return a.itemID < b.itemID end)
	db.gearAHExport = {
		startedAt = scan.started or (time and time() or 0),
		finishedAt = time and time() or 0,
		prices = priceSnapshot,
		complete = not reason or reason == "done" or reason == "full",
	}
	-- Keep the embedded Checker price/index snapshot synchronized with the same
	-- completed native scan, so all Auction views refresh from one authoritative source.
	local checker = _G.WarRoomChecker
	if checker and type(checker.ImportWarRoomScan) == "function" then
		pcall(checker.ImportWarRoomScan, checker, true)
	end

	self:Print(string.format("|cff20ff20scan finished|r — %d items priced from %d listings (%d pages)",
		count, scan.results or 0, scan.pages or 0))
	if count > 0 then
		self:Config(string.format("cheapest %s · dearest %s · price book %d items",
			self:Money(cheapest), self:Money(dearest), self:PriceCount()))
	end
	if reason and reason ~= "done" and reason ~= "full" then
		self:Config(GREY .. "stopped: " .. tostring(reason) .. "|r")
	end

	scan.prices = {}
	scan.results = 0
	scan.pages = 0
	if self.GetTab and (self:GetTab() == "ah" or self:GetTab() == "hunt") and self.Refresh then
		-- Hunt History reads AH and vendor prices at render time, so completed scans
		-- refresh that view even when the player never visits the Auction tab.
		self:Refresh()
	end
	if db.gearAHExport and db.gearAHExport.complete then
		self:ShowGearAHExport()
	end
	return count
end

function WR:CountKeys(tbl)
	local n = 0
	for _ in pairs(tbl or {}) do n = n + 1 end
	return n
end

function WR:StartScan()
	local api = API()
	if not api then
		self:Print("no auction house API on this client")
		return false
	end
	if not api.SendBrowseQuery then
		self:Print("SendBrowseQuery missing — cannot scan here")
		return false
	end
	if self.scan.running then
		self:Print("a scan is already running")
		return false
	end
	if _G.AuctionHouseFrame and _G.AuctionHouseFrame.IsShown and not _G.AuctionHouseFrame:IsShown() then
		self:Print("open the auction house first — the client only answers while it is open")
		return false
	end

	self.scan = { running = true, prices = {}, pages = 0, results = 0, started = time and time() or 0 }
	local ok, err = pcall(api.SendBrowseQuery,
		{ searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
	if not ok then
		self.scan.running = false
		self:Print("the client refused the browse query: " .. tostring(err))
		return false
	end
	self:Print("scanning the auction house… this pages in the background, no need to wait")
	return true
end

function WR:ScanStatus()
	local db = self:DB()
	local scan = self.scan
	if scan.running then
		return string.format("%s · %d items · %d listings · %d pages",
			GOLD .. "scanning|r", self:CountKeys(scan.prices), scan.results or 0, scan.pages or 0)
	end
	local last = db.lastScan
	if type(last) == "table" and last.at and last.at > 0 then
		local age = (time and time() or 0) - last.at
		return string.format("%d items · %d listings · %d min ago",
			last.items or 0, last.listings or 0, math.floor(age / 60))
	end
	return "never scanned"
end

-- ------------------------------------------------------------------ Warrior AH gear export

local function SafeText(value)
	if value == nil then return "" end
	return tostring(value):gsub("[\t\r\n]", " ")
end

local function InstantItemClass(itemID)
	local fn = _G.GetItemInfoInstant
	if type(fn) ~= "function" and _G.C_Item then fn = _G.C_Item.GetItemInfoInstant end
	if type(fn) ~= "function" then return nil, nil end
	local ok, _, _, _, _, _, classID, subclassID = pcall(fn, itemID)
	if ok then return Num(classID), Num(subclassID) end
	return nil, nil
end

local FURY_WEAPON_SLOTS = {
	INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true,
}
local FURY_ARMOR_SLOTS = {
	INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
	INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true,
	INVTYPE_HAND = true, INVTYPE_CLOAK = true, INVTYPE_NECK = true,
	INVTYPE_FINGER = true, INVTYPE_TRINKET = true,
}
local FURY_ONE_HAND_SUBCLASSES = { [0] = true, [4] = true, [7] = true, [13] = true, [15] = true }

local function FuryDWCanUse(meta, classID, subclassID)
	local equipLoc = tostring(meta.equipLoc or "")
	if classID == 2 or string.find(string.lower(tostring(meta.class or "")), "weapon", 1, true) then
		if not FURY_WEAPON_SLOTS[equipLoc] then return false end
		if classID == 2 and subclassID ~= nil then
			return FURY_ONE_HAND_SUBCLASSES[subclassID] == true
		end
		local subtype = string.lower(tostring(meta.subclass or ""))
		return string.find(subtype, "one-handed axe", 1, true) ~= nil
			or string.find(subtype, "one-handed mace", 1, true) ~= nil
			or string.find(subtype, "one-handed sword", 1, true) ~= nil
			or string.find(subtype, "dagger", 1, true) ~= nil
			or string.find(subtype, "fist weapon", 1, true) ~= nil
	end

	if classID == 4 or string.find(string.lower(tostring(meta.class or "")), "armor", 1, true) then
		if not FURY_ARMOR_SLOTS[equipLoc] then return false end
		if classID == 4 and subclassID ~= nil then
			-- Armor subclasses: mail=3, plate=4, miscellaneous jewelry/cloaks=0.
			return subclassID == 0 or subclassID == 3 or subclassID == 4
		end
		local subtype = string.lower(tostring(meta.subclass or ""))
		return string.find(subtype, "mail", 1, true) ~= nil
			or string.find(subtype, "plate", 1, true) ~= nil
			or string.find(subtype, "miscellaneous", 1, true) ~= nil
	end
	return false
end

local STAT_LABELS = {
	ITEM_MOD_STRENGTH_SHORT = "Strength", ITEM_MOD_AGILITY_SHORT = "Agility",
	ITEM_MOD_STAMINA_SHORT = "Stamina", ITEM_MOD_INTELLECT_SHORT = "Intellect",
	ITEM_MOD_SPIRIT_SHORT = "Spirit", ITEM_MOD_ATTACK_POWER_SHORT = "Attack Power",
	ITEM_MOD_CRIT_RATING_SHORT = "Crit Rating", ITEM_MOD_HIT_RATING_SHORT = "Hit Rating",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "Defense Rating", ITEM_MOD_DODGE_RATING_SHORT = "Dodge Rating",
	ITEM_MOD_PARRY_RATING_SHORT = "Parry Rating", ITEM_MOD_BLOCK_RATING_SHORT = "Block Rating",
	ITEM_MOD_BLOCK_VALUE_SHORT = "Block Value", ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "Armor Penetration",
	ITEM_MOD_HASTE_RATING_SHORT = "Haste Rating", ITEM_MOD_EXPERTISE_RATING_SHORT = "Expertise Rating",
	ITEM_MOD_SPELL_POWER_SHORT = "Spell Power", ITEM_MOD_HEALING_DONE_SHORT = "Healing",
	ITEM_MOD_MANA_REGENERATION_SHORT = "Mana per 5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "Health per 5",
}

local function TooltipItemStats(itemID, meta)
	local tooltip = _G.WarRoomFuryGearTooltip
	if not tooltip then
		if type(CreateFrame) ~= "function" then return nil end
		local okCreate, created = pcall(CreateFrame, "GameTooltip", "WarRoomFuryGearTooltip",
			UIParent, "GameTooltipTemplate")
		if not okCreate or not created then return nil end
		tooltip = created
		_G.WarRoomFuryGearTooltip = tooltip
	end
	local link = meta.link or ("item:" .. tostring(itemID))
	local ok = pcall(function()
		tooltip:SetOwner(UIParent, "ANCHOR_NONE")
		tooltip:SetHyperlink(link)
		tooltip:Show()
	end)
	if not ok then pcall(tooltip.Hide, tooltip); return nil end

	local count = 0
	if tooltip.NumLines then
		local okCount, value = pcall(tooltip.NumLines, tooltip)
		if okCount then count = Num(value) or 0 end
	end
	if count < 2 then count = 30 end
	local parts = {}
	for index = 2, count do -- omit the item-name title; retain damage, armor, stats and effects.
		local left = _G["WarRoomFuryGearTooltipTextLeft" .. index]
		local right = _G["WarRoomFuryGearTooltipTextRight" .. index]
		local function Text(region)
			if not region or not region.GetText then return nil end
			local okText, value = pcall(region.GetText, region)
			if not okText or type(value) ~= "string" or value == "" then return nil end
			value = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			return SafeText(value)
		end
		local leftText, rightText = Text(left), Text(right)
		if not leftText and not rightText then
			if count == 30 then break end
		elseif leftText or rightText then
			local line = leftText or ""
			if rightText then line = line == "" and rightText or (line .. " " .. rightText) end
			parts[#parts + 1] = line
		end
	end
	pcall(tooltip.Hide, tooltip)
	if #parts == 0 then return nil end
	return table.concat(parts, "; ")
end

local function NumericItemStats(itemID, meta)
	if type(_G.GetItemStats) ~= "function" then return nil end
	local link = meta.link or ("item:" .. tostring(itemID))
	local ok, values = pcall(_G.GetItemStats, link)
	if not ok or type(values) ~= "table" then return nil end
	local keys, numbers = {}, {}
	for key, value in pairs(values) do
		local number = Num(value)
		if number and number ~= 0 then
			keys[#keys + 1] = key
			numbers[key] = number
		end
	end
	table.sort(keys)
	local parts = {}
	for _, key in ipairs(keys) do
		local label = STAT_LABELS[key] or _G[key]
		if type(label) ~= "string" or label == "" then
			label = tostring(key):gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_RATING$", " Rating"):gsub("_", " ")
		end
		parts[#parts + 1] = SafeText(label) .. " " .. tostring(numbers[key])
	end
	if #parts == 0 then return nil end
	return table.concat(parts, "; ")
end

local function ItemStats(itemID, meta)
	-- GetItemStats is absent on some Forever/classic clients. The tooltip fallback
	-- also captures weapon damage/speed and armor, which numeric stat tables omit.
	return TooltipItemStats(itemID, meta) or NumericItemStats(itemID, meta)
		or "Item details not cached; scan again after item data loads"
end

local function ExportTimestamp(at)
	if type(_G.date) == "function" then
		local ok, value = pcall(_G.date, "%Y-%m-%d-%H-%M", at)
		if ok and type(value) == "string" then return value end
	end
	return "AH-Export"
end

local function BuildGearExport(snapshot)
	local stamp = ExportTimestamp(snapshot.startedAt or (time and time() or 0))
	local filename = stamp .. ".txt"
	local rows, missingMeta = {}, 0
	for _, entry in ipairs(snapshot.prices or {}) do
		local meta = WR:ItemInfo(entry.itemID)
		local required = meta and Num(meta.reqLevel) or nil
		if not meta or not meta.name or not required then
			missingMeta = missingMeta + 1
		else
			local classID, subclassID = InstantItemClass(entry.itemID)
			local link = meta.link or ("item:" .. tostring(entry.itemID))
			if required >= 35 and required <= 42 and FuryDWCanUse(meta, classID, subclassID) then
				rows[#rows + 1] = {
					type = SafeText(meta.class or "Unknown"), subtype = SafeText(meta.subclass or "Unknown"),
					name = SafeText(meta.name), stats = ItemStats(entry.itemID, meta),
					price = (entry.kind and (entry.kind .. " ") or "") .. WR:Money(entry.min),
					req = required, link = link,
				}
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.req ~= b.req then return a.req < b.req end
		if a.type ~= b.type then return a.type < b.type end
		if a.subtype ~= b.subtype then return a.subtype < b.subtype end
		return a.name < b.name
	end)
	local lines = {
		"# AH gear export " .. filename,
		"# Fury dual-wield shortlist: Mail/Plate armor, jewelry/cloaks, and one-hand melee weapons; excludes Cloth/Leather, 2H, shields, staves and ranged weapons.",
		"# Required character level 35-42 (level 42 entries are planning-ahead items).",
		"# AH price is the lowest observed listing price per item; the source labels distinguish buyout, unit price, and starting bid.",
		"# Req Level\tItem Type\tItem Subtype\tName\tAll Stats\tAH Price",
	}
	for _, row in ipairs(rows) do
		lines[#lines + 1] = table.concat({ row.req, row.type, row.subtype, row.name, row.stats, row.price }, "\t")
	end
	return filename, table.concat(lines, "\n"), #rows, missingMeta
end

function WR:BuildGearAHExport(snapshot)
	return BuildGearExport(snapshot)
end

function WR:ShowGearAHExport()
	local snapshot = self:DB().gearAHExport
	if type(snapshot) ~= "table" or type(snapshot.prices) ~= "table" then
		self:Print("no completed AH scan to export; open the AH and run Scan AH first")
		return false
	end
	local filename, text, rowCount, missingMeta = self:BuildGearAHExport(snapshot)
	local frame = _G.WarRoomGearAHExport
	if not frame then
		frame = CreateFrame("Frame", "WarRoomGearAHExport", UIParent)
		frame:SetSize(700, 490)
		frame:SetPoint("CENTER")
		frame:SetFrameStrata("DIALOG")
		frame:SetToplevel(true)
		frame:EnableMouse(true)
		frame:SetMovable(true)
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", function(f) f:StartMoving() end)
		frame:SetScript("OnDragStop", function(f) f:StopMovingOrSizing() end)
		local bg = frame:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(frame)
		bg:SetColorTexture(0.025, 0.035, 0.05, 0.98)
		local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
		frame.titleText = title
		local help = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		help:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -7)
		help:SetWidth(660)
		help:SetJustifyH("LEFT")
		frame.helpText = help
		local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -3)
		close:SetScript("OnClick", function() frame:Hide() end)
		local scroll = CreateFrame("ScrollFrame", nil, frame)
		scroll:EnableMouseWheel(true)
		scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -70)
		scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -28, 18)
		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetWidth(640)
		edit:SetHeight(360)
		edit:SetTextInsets(5, 5, 5, 5)
		scroll:SetScrollChild(edit)
		frame.exportScroll = scroll
		scroll:SetScript("OnMouseWheel", function(f, delta)
			local current = f:GetVerticalScroll() or 0
			local maximum = f:GetVerticalScrollRange() or 0
			f:SetVerticalScroll(math.max(0, math.min(maximum, current - delta * 40)))
		end)
		edit:SetScript("OnEscapePressed", function() frame:Hide() end)
		frame.exportEdit = edit
	end
	frame.titleText:SetText("AH export: " .. filename)
	frame.helpText:SetText("Select the text, Ctrl+C, then paste into a plain-text file named " .. filename .. ". " ..
		"Rows found: " .. rowCount .. (missingMeta > 0 and (" · item data not cached: " .. missingMeta) or ""))
	frame.exportEdit:SetText(text)
	local estimatedLines = math.max(rowCount + 4, math.ceil(#text / 75))
	frame.exportEdit:SetHeight(math.max(360, estimatedLines * 18))
	if frame.exportScroll then frame.exportScroll:SetVerticalScroll(0) end
	frame.exportEdit:SetCursorPosition(0)
	frame.exportEdit:SetFocus()
	frame.exportEdit:HighlightText()
	frame:Show()
	self:Print("gear export ready: " .. filename .. " · " .. rowCount .. " Fury dual-wield candidates; copy the text and save it as that .txt filename")
	return true
end

-- ------------------------------------------------------------------ events

local events = CreateFrame("Frame", "WarRoomScanEvents")
local EVENTS = {
	"AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
	"AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
	"AUCTION_HOUSE_CLOSED",
}

for _, event in ipairs(EVENTS) do
	pcall(function() events:RegisterEvent(event) end)
end

local function OnAuctionEvent(event)
	if event == "AUCTION_HOUSE_CLOSED" then
		if WR:ScanRunning() then
			WR:FinishScan("auction house closed")
		end
		return
	end
	if not WR:ScanRunning() then return end
	local results = ReadResults()
	if #results > 0 then
		WR:CollectScanResults(results)
	end
	WR:ScanProgress()
	local more = WR:RequestMorePages()
	if not more then
		WR:FinishScan()
	end
end

events:SetScript("OnEvent", function(_, event)
	pcall(OnAuctionEvent, event)
end)
