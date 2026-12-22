-- Checker — embedded Auction House research for WoW Forever.
-- Native browse scans are the primary price source; Auctionator import is explicit/optional.

local ADDON, NS = ...
-- `WarRoom` remains a compatibility identity for older/manual source loads.
local EMBEDDED = ADDON == "WarRoom" or ADDON == "MavoAddondon"
local C = EMBEDDED and {} or (type(NS) == "table" and NS or {})
if EMBEDDED then
	_G.WarRoomChecker = C
else
	_G.Checker = C
end

local GOLD = "|cffffd200"
local GREEN = "|cff20ff20"
local RED = "|cffff5050"
local ORANGE = "|cffffa500"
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

local function SignedMoney(copper)
	copper = tonumber(copper) or 0
	return (copper >= 0 and "+" or "−") .. Money(math.abs(copper))
end

local function LimitText(copper)
	return (tonumber(copper) or 0) <= 0 and "No limit" or Money(copper)
end

local function WithinMaximum(value, maximum)
	maximum = tonumber(maximum) or 0
	return maximum <= 0 or value <= maximum
end

local function RecipeNameKey(name)
	if type(name) ~= "string" then return "" end
	name = Trim(name)
	name = name:gsub("^[Pp]lans:%s*", "")
	name = name:gsub("^[Pp]attern:%s*", "")
	name = name:gsub("^[Ss]chematic:%s*", "")
	name = name:gsub("^[Rr]ecipe:%s*", "")
	name = name:gsub("^[Dd]esign:%s*", "")
	return Normalize(name)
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
				name = name, link = type(link) == "string" and link or nil, texture = texture,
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
	local settingsVersion = tonumber(db.settings.schemaVersion) or 0
	local savedWritLimit = tonumber(db.settings.writLimit)
	local savedPlanLimit = tonumber(db.settings.planLimit)
	local savedDealLimit = tonumber(db.settings.dealLimit)
	local savedDealMin = tonumber(db.settings.dealMin)
	-- Migrate shipped defaults forward while preserving explicit non-default overrides.
	if settingsVersion < 3 then
		savedWritLimit = (not savedWritLimit or savedWritLimit == COPPER_PER_GOLD)
			and (3 * COPPER_PER_GOLD) or savedWritLimit
		savedPlanLimit = (not savedPlanLimit or savedPlanLimit == COPPER_PER_GOLD)
			and (3 * COPPER_PER_GOLD) or savedPlanLimit
		settingsVersion = 3
	end
	if settingsVersion < 4 then
		savedWritLimit = (not savedWritLimit or savedWritLimit == 3 * COPPER_PER_GOLD)
			and (10 * COPPER_PER_GOLD) or savedWritLimit
		savedPlanLimit = (not savedPlanLimit or savedPlanLimit == 3 * COPPER_PER_GOLD)
			and (10 * COPPER_PER_GOLD) or savedPlanLimit
		savedDealLimit = (not savedDealLimit or savedDealLimit == 3 * COPPER_PER_GOLD)
			and (10 * COPPER_PER_GOLD) or savedDealLimit
		savedDealMin = (not savedDealMin or savedDealMin == 10 * 100) and 1 or savedDealMin
		settingsVersion = 4
	end
	if settingsVersion < 5 then
		savedWritLimit = (not savedWritLimit or savedWritLimit == 10 * COPPER_PER_GOLD) and 0 or savedWritLimit
		savedPlanLimit = (not savedPlanLimit or savedPlanLimit == 10 * COPPER_PER_GOLD) and 0 or savedPlanLimit
		savedDealLimit = (not savedDealLimit or savedDealLimit == 10 * COPPER_PER_GOLD) and 0 or savedDealLimit
		db.settings.schemaVersion = 5
	end
	db.settings.writLimit = savedWritLimit or 0
	db.settings.planLimit = savedPlanLimit or 0
	db.settings.dealLimit = savedDealLimit or 0
	db.settings.dealMin = savedDealMin or 1
	db.settings.dealMinProfit = tonumber(db.settings.dealMinProfit) or 20
	db.items = type(db.items) == "table" and db.items or {}
	db.recipes = type(db.recipes) == "table" and db.recipes or {}
	db.professionRecipeSnapshots = type(db.professionRecipeSnapshots) == "table" and db.professionRecipeSnapshots or {}
	db.vendorCosts = type(db.vendorCosts) == "table" and db.vendorCosts or {}
	db.trainerCosts = type(db.trainerCosts) == "table" and db.trainerCosts or {}
	return db
end

local db = DefaultDB()
C.savedItemsByID = {}
C.recipeByName = {}
C.recipeByOutputID = {}
C.recipeCache = {}
C.vendorFlipRows = {}
C.crateRows = {}
C.activeTab = "plans"
C.page = 1

local refreshQueued = false
local function ScheduleRefresh()
	if refreshQueued then return end
	local timer = _G.C_Timer
	if type(timer) == "table" and type(timer.After) == "function" then
		refreshQueued = true
		timer.After(0.35, function()
			refreshQueued = false
			if C.frame then C:Refresh() end
		end)
	elseif C.frame then
		C:Refresh()
	end
end

function C:IndexSavedItems(requestMissing)
	self.savedItemsByID = {}
	for _, entry in ipairs(db.items or {}) do
		if entry.itemID then
			self.savedItemsByID[entry.itemID] = entry
			if requestMissing ~= false and (not entry.vendorKnown or not entry.quality or not entry.name or entry.name == ("Item " .. entry.itemID)) then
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
	local saved = self.savedItemsByID and self.savedItemsByID[itemID]
	local changed = false
	local function Apply(entry)
		if not entry then return end
		if info.name and entry.name ~= info.name then entry.name = info.name; changed = true end
		if info.link and entry.link ~= info.link then entry.link = info.link; changed = true end
		if info.quality and entry.quality ~= info.quality then entry.quality = info.quality; changed = true end
		if info.sellPrice ~= nil then
			if entry.vendor ~= info.sellPrice or not entry.vendorKnown then changed = true end
			entry.vendor = info.sellPrice
			entry.vendorKnown = true
		end
		if info.class and entry.class ~= info.class then entry.class = info.class; changed = true end
		if info.subclass and entry.subclass ~= info.subclass then entry.subclass = info.subclass; changed = true end
	end
	Apply(saved)
	local outputRecipe = self.recipeByOutputID and self.recipeByOutputID[itemID]
	if outputRecipe and info.name and outputRecipe.outputName ~= info.name then
		outputRecipe.outputName = info.name
		if not outputRecipe.name or outputRecipe.name == "" then outputRecipe.name = info.name end
		if self.IndexSavedRecipes then self:IndexSavedRecipes() end
		changed = true
	end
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

-- One listed material option is sufficient to fill each empty Waylaid Crate.
-- Names and stack counts mirror the live-client crate choices; verify in-game if changed.
local WAYLAID_CRATE_OPTIONS = {
	["apprentice herbs"] = {{"Peacebloom",20},{"Silverleaf",20},{"Earthroot",10},{"Mageroyal",10},{"Briarthorn",10}},
	["journeyman herbs"] = {{"Stranglekelp",10},{"Bruiseweed",10},{"Wild Steelbloom",10},{"Grave Moss",10},{"Kingsblood",10}},
	["earthly expert herbs"] = {{"Liferoot",20},{"Fadeleaf",10},{"Goldthorn",10},{"Khadgar's Whisker",10}},
	["flowering expert herbs"] = {{"Wintersbite",10},{"Firebloom",10},{"Purple Lotus",20},{"Arthas' Tears",10}},
	["earthly artisan herbs"] = {{"Golden Sansam",10},{"Sungrass",20},{"Blindweed",10},{"Ghost Mushroom",10},{"Gromsblood",10}},
	["flowering artisan herbs"] = {{"Dreamfoil",20},{"Mountain Silversage",20},{"Plaguebloom",20},{"Icecap",20}},
	["apprentice ore"] = {{"Copper Ore",20},{"Tin Ore",20}},
	["journeyman ore"] = {{"Silver Ore",10},{"Iron Ore",20}},
	["expert ore"] = {{"Gold Ore",10},{"Mithril Ore",20}},
	["artisan ore"] = {{"Truesilver Ore",10},{"Thorium Ore",20},{"Dark Iron Ore",20}},
	["apprentice textiles"] = {{"Linen Cloth",40},{"Light Leather",20}},
	["journeyman textiles"] = {{"Wool Cloth",20},{"Silk Cloth",40},{"Medium Leather",20}},
	["expert textiles"] = {{"Mageweave Cloth",40},{"Heavy Leather",20}},
	["artisan textiles"] = {{"Runecloth",40},{"Thick Leather",20},{"Rugged Leather",20}},
	["apprentice curiosities"] = {{"Strange Dust",20},{"Greater Magic Essence",4},{"Small Glimmering Shard",6},{"Large Glimmering Shard",2}},
	["journeyman curiosities"] = {{"Soul Dust",20},{"Greater Astral Essence",4},{"Small Glowing Shard",6},{"Large Glowing Shard",2}},
	["expert curiosities"] = {{"Vision Dust",20},{"Greater Mystic Essence",4},{"Small Radiant Shard",6},{"Large Radiant Shard",2}},
	["artisan curiosities"] = {{"Dream Dust",20},{"Greater Nether Essence",4},{"Small Brilliant Shard",6},{"Large Brilliant Shard",2}},
	["apprentice fabrics"] = {{"Cured Light Hide",2},{"Bolt of Linen Cloth",20}},
	["journeyman fabrics"] = {{"Bolt of Woolen Cloth",6},{"Bolt of Silk Cloth",10},{"Cured Medium Hide",2}},
	["expert fabrics"] = {{"Bolt of Mageweave",8},{"Cured Heavy Hide",2}},
	["artisan fabrics"] = {{"Bolt of Runecloth",8},{"Cured Thick Hide",2}},
	["apprentice ingots"] = {{"Copper Bar",20},{"Tin Bar",20},{"Bronze Bar",10}},
	["journeyman ingots"] = {{"Silver Bar",10},{"Iron Bar",20}},
	["expert ingots"] = {{"Mithril Bar",20},{"Steel Bar",15},{"Gold Bar",10}},
	["artisan ingots"] = {{"Dark Iron Bar",2},{"Truesilver Bar",10},{"Thorium Bar",20}},
	["apprentice parts"] = {{"Handful of Copper Bolts",16},{"Copper Tube",16},{"Copper Modulator",4}},
	["journeyman parts"] = {{"Bronze Tube",8},{"Whirring Bronze Gizmo",7},{"Bronze Framework",4},{"Gold Power Core",45}},
	["expert parts"] = {{"Iron Strut",8},{"Mithril Tube",5},{"Unstable Trigger",12},{"Mithril Casing",5}},
	["artisan parts"] = {{"Thorium Widget",5},{"Truesilver Transformer",5},{"Thorium Tube",2}},
}

local function WaylaidOptions(crateName)
	if type(crateName) ~= "string" then return nil end
	local suffix = string.lower(crateName):match("^waylaid crate:%s*(.+)$")
	return suffix and WAYLAID_CRATE_OPTIONS[Trim(suffix)] or nil
end

-- Source: data/Deliverables/Crate Info.jpeg (common/uncommon only; rare and Elite remain unconfirmed).
local CRATE_BASE_FAVOR = { apprentice = 5, journeyman = 10, expert = 15, artisan = 20 }
local CRATE_UNCOMMON_FAVOR = { apprentice = 10, journeyman = 20, expert = 30, artisan = 40 }

local function CrateRank(name)
	local low = string.lower(tostring(name or ""))
	for _, rank in ipairs({ "apprentice", "journeyman", "expert", "artisan" }) do
		if low:find(rank, 1, true) then return rank end
	end
	return nil
end

local function CrateFavor(name, quality)
	local rank = CrateRank(name)
	if quality == 1 then return rank and CRATE_BASE_FAVOR[rank], rank, "Common" end
	if quality == 2 then return rank and CRATE_UNCOMMON_FAVOR[rank], rank, "Uncommon" end
	return nil, rank, quality == 3 and "Rare · unconfirmed" or "Quality unknown"
end

local function ReadRecipe(recipeID)
	local id = SafeNumber(recipeID)
	if not id then return nil end
	if C.recipeCache[id] then return C.recipeCache[id] end
	local api = _G.C_TradeSkillUI
	if type(api) ~= "table" or type(api.GetRecipeSchematic) ~= "function" then return nil end
	local info
	if type(api.GetRecipeInfo) == "function" then
		local ok, value = pcall(api.GetRecipeInfo, id)
		if ok and type(value) == "table" then info = value end
	end
	local ok, schematic = pcall(api.GetRecipeSchematic, id, false)
	if not ok or type(schematic) ~= "table" then return nil end
	local outputID = SafeNumber(schematic.outputItemID)
	if not outputID then return nil end
	local quantity = SafeNumber(schematic.quantityMin) or SafeNumber(schematic.quantityMax) or 1
	if quantity < 1 then quantity = 1 end
	local outputInfo = ItemInfo(outputID)
	if not outputInfo or not outputInfo.name then RequestItemData(outputID) end
	local recipe = {
		recipeID = id,
		name = (info and info.name) or schematic.name or (outputInfo and outputInfo.name) or "",
		outputItemID = outputID,
		outputName = outputInfo and outputInfo.name or schematic.outputName,
		outputQuantity = quantity,
		learned = info and info.learned,
		source = info and (info.source or info.sourceText or info.recipeSource) or nil,
		trainingCost = info and (SafeNumber(info.trainingCost) or SafeNumber(info.purchaseCost)) or nil,
		recipeItemID = info and SafeNumber(info.recipeItemID) or nil,
		reagents = {},
	}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		if slot.required ~= false then
			local alternatives, names = {}, {}
			for _, reagent in ipairs(slot.reagents or {}) do
				local reagentID = SafeNumber(reagent.itemID)
				if reagentID then
					alternatives[#alternatives + 1] = reagentID
					local reagentInfo = ItemInfo(reagentID)
					names[#names + 1] = (reagentInfo and reagentInfo.name) or reagent.name or ("Item " .. reagentID)
					if not reagentInfo or not reagentInfo.name then RequestItemData(reagentID) end
				end
			end
			if #alternatives > 0 then
				recipe.reagents[#recipe.reagents + 1] = {
					itemIDs = alternatives,
					name = table.concat(names, " / "),
					count = SafeNumber(slot.quantityRequired) or 1,
				}
			else
				recipe.reagents[#recipe.reagents + 1] = {
					itemIDs = {}, name = slot.slotText or "Required reagent", count = SafeNumber(slot.quantityRequired) or 1,
				}
			end
		end
	end
	C.recipeCache[id] = recipe
	db.recipes[id] = recipe
	return recipe
end

local function RecipeForPlan(plan, byID)
	local targetName = (plan.name or ""):match("^[Pp]lans:%s*(.+)$")
	local expected = Normalize(targetName or "")
	local spellID
	local getItemSpell = _G.GetItemSpell
	if type(getItemSpell) == "function" then
		local ok, _, value = pcall(getItemSpell, plan.itemID)
		if ok then spellID = SafeNumber(value) end
	end
	local itemAPI = _G.C_Item
	if not spellID and type(itemAPI) == "table" and type(itemAPI.GetItemSpell) == "function" then
		local ok, _, value = pcall(itemAPI.GetItemSpell, plan.itemID)
		if ok then spellID = SafeNumber(value) end
	end
	if spellID then
		local recipe = ReadRecipe(spellID)
		if recipe and (Normalize(recipe.name) == expected or Normalize(recipe.outputName) == expected) then
			return recipe
		end
	end
	if expected ~= "" and C.recipeByName[expected] then return C.recipeByName[expected] end
	-- Plan-item titles often differ from the recipe record title. Match the plan's
	-- crafted item name against AH item snapshots, then join by recipe output item ID.
	if expected ~= "" then
		for _, entry in pairs(byID or {}) do
			if Normalize(entry.name) == expected and C.recipeByOutputID[entry.itemID] then
				return C.recipeByOutputID[entry.itemID]
			end
		end
	end
	for _, recipe in pairs(db.recipes or {}) do
		if expected ~= "" and (Normalize(recipe.name) == expected or Normalize(recipe.outputName) == expected) then return recipe end
	end
	for _, recipe in pairs(C.recipeCache) do
		if expected ~= "" and (Normalize(recipe.name) == expected or Normalize(recipe.outputName) == expected) then return recipe end
	end
	return nil
end

local function SourceText(source)
	if type(source) == "string" then return string.lower(source) end
	if type(source) == "table" then
		local values = {}
		for _, value in pairs(source) do
			if type(value) == "string" then values[#values + 1] = string.lower(value) end
		end
		return table.concat(values, " ")
	end
	return ""
end

local function TrainerCostForRecipe(recipe)
	local expected = { [RecipeNameKey(recipe.name)] = true, [RecipeNameKey(recipe.outputName)] = true }
	local best
	for key, record in pairs(db.trainerCosts or {}) do
		local recordName = type(record) == "table" and record.name or key
		if expected[RecipeNameKey(recordName)] then
			local cost = type(record) == "table" and SafeNumber(record.price) or SafeNumber(record)
			if cost and cost >= 0 and (not best or cost < best.price) then
				best = { price = cost, sourceType = (type(record) == "table" and record.sourceType) or "Trainer",
					sourceName = type(record) == "table" and (record.trainer or record.sourceName) or nil }
			end
		end
	end
	local source = SourceText(recipe.source)
	local sourcePrice = SafeNumber(recipe.trainingCost)
	if sourcePrice and sourcePrice >= 0 and (source:find("trainer", 1, true) or source:find("vendor", 1, true)) and
		(not best or sourcePrice < best.price) then
		best = { price = sourcePrice, sourceType = source:find("vendor", 1, true) and "Vendor" or "Trainer" }
	end
	return best
end

local function VendorRecipeCostIndex()
	local byName, byItemID = {}, {}
	for itemID, record in pairs(db.vendorCosts or {}) do
		if type(record) == "table" then
			local itemName = record.itemName or ""
			local recipeItemName = itemName:match("^[Pp]lans:%s*(.+)$") or
				itemName:match("^[Pp]attern:%s*(.+)$") or itemName:match("^[Ss]chematic:%s*(.+)$") or
				itemName:match("^[Rr]ecipe:%s*(.+)$") or itemName:match("^[Dd]esign:%s*(.+)$")
			local price = SafeNumber(record.unitPrice)
			local available = SafeNumber(record.available)
			if recipeItemName and price and price >= 0 and (available == nil or available > 0) then
				local candidate = { price = price, sourceType = "Vendor", sourceName = record.merchant,
					itemID = SafeNumber(itemID) or itemID }
				local key = RecipeNameKey(recipeItemName)
				if key ~= "" and (not byName[key] or price < byName[key].price) then byName[key] = candidate end
				local numericID = SafeNumber(itemID)
				if numericID then
					local old = byItemID[numericID]
					if not old or price < old.price then byItemID[numericID] = candidate end
				end
			end
		end
	end
	return { byName = byName, byItemID = byItemID }
end

local function VendorRecipeCostForRecipe(recipe, index)
	if type(index) ~= "table" then return nil end
	local best = index.byItemID and index.byItemID[SafeNumber(recipe.recipeItemID)] or nil
	for _, name in ipairs({ RecipeNameKey(recipe.name), RecipeNameKey(recipe.outputName) }) do
		local candidate = index.byName and index.byName[name]
		if candidate and (not best or candidate.price < best.price) then best = candidate end
	end
	return best
end

local function LearnSourceForRecipe(recipe, vendorRecipeCosts)
	if recipe.learned == true then return nil end
	local best = TrainerCostForRecipe(recipe)
	local vendor = VendorRecipeCostForRecipe(recipe, vendorRecipeCosts)
	if vendor and (not best or vendor.price < best.price) then best = vendor end
	return best
end

local function RecipeProfit(plan, byID, recipeOverride)
	local recipe = recipeOverride or RecipeForPlan(plan, byID)
	if not recipe then return { status = "recipe data unavailable" } end
	if type(recipe.reagents) ~= "table" or #recipe.reagents == 0 then
		return { recipe = recipe, status = "recipe has no readable reagent schematic" }
	end
	local outputAH = byID[recipe.outputItemID]
	local planInvestment = SafeNumber(plan.sourcePrice) or SafeNumber(plan.price) or 0
	local outputInfo = ItemInfo(recipe.outputItemID)
	if not outputInfo or outputInfo.sellPrice == nil then RequestItemData(recipe.outputItemID) end
	local vendorUnit = outputAH and outputAH.vendorKnown and SafeNumber(outputAH.vendor) or
		(outputInfo and SafeNumber(outputInfo.sellPrice))
	local quantity = SafeNumber(recipe.outputQuantity) or 1
	local ahGross = outputAH and outputAH.price * quantity or nil
	local ahNet = ahGross and math.floor(ahGross * 0.95) or nil
	local vendorGross = vendorUnit and vendorUnit * quantity or nil
	local materialCost, materialRows, missing = 0, {}, {}
	for _, reagent in ipairs(recipe.reagents or {}) do
		local best, bestItem
		for _, itemID in ipairs(reagent.itemIDs or {}) do
			local candidate = byID[itemID]
			local cost = candidate and CostForQuantity(candidate, reagent.count) or nil
			if cost and (not best or cost < best) then best, bestItem = cost, candidate end
		end
		if best then
			materialCost = materialCost + best
			materialRows[#materialRows + 1] = {
				name = bestItem.name, item = bestItem, count = reagent.count,
				cost = best, unitPrice = bestItem.price,
			}
		else
			missing[#missing + 1] = reagent.name or "Required reagent"
		end
	end
	if #missing > 0 then
		return { recipe = recipe, output = outputAH, materialRows = materialRows,
			missing = missing, planInvestment = planInvestment, status = "required AH materials/quantity unavailable" }
	end
	local totalCost = planInvestment + materialCost
	if not ahNet and not vendorGross then
		return { recipe = recipe, output = outputAH, materialCost = materialCost, materialRows = materialRows,
			planInvestment = planInvestment, status = "output AH and vendor sale values unavailable" }
	end
	local ahProfit = ahNet and (ahNet - totalCost) or nil
	local vendorProfit = vendorGross and (vendorGross - totalCost) or nil
	local ahRepeatProfit = ahNet and (ahNet - materialCost) or nil
	local vendorRepeatProfit = vendorGross and (vendorGross - materialCost) or nil
	local bestRoute, bestProfit = nil, nil
	if ahProfit and (not bestProfit or ahProfit > bestProfit) then bestRoute, bestProfit = "AH", ahProfit end
	if vendorProfit and (not bestProfit or vendorProfit > bestProfit) then bestRoute, bestProfit = "vendor", vendorProfit end
	local bestRepeat = math.max(ahRepeatProfit or -math.huge, vendorRepeatProfit or -math.huge)
	local breakEven = bestProfit and bestProfit >= 0 and 1 or
		(bestRepeat > 0 and math.ceil(planInvestment / bestRepeat) or nil)
	local outputLink = outputAH or {
		itemID = recipe.outputItemID,
		name = (outputInfo and outputInfo.name) or recipe.outputName or recipe.name,
	}
	return {
		recipe = recipe, output = outputLink, outputAH = outputAH, outputInfo = outputInfo,
		outputQuantity = quantity, ahGross = ahGross, ahNet = ahNet, ahProfit = ahProfit,
		vendorUnit = vendorUnit, vendorGross = vendorGross, vendorProfit = vendorProfit,
		ahRepeatProfit = ahRepeatProfit, vendorRepeatProfit = vendorRepeatProfit,
		bestRoute = bestRoute, bestProfit = bestProfit,
		materialCost = materialCost, materialRows = materialRows, totalCost = totalCost,
		planInvestment = planInvestment, sourceType = plan.sourceType or "AH plan",
		sourceName = plan.sourceName, breakEvenCrafts = breakEven, status = "priced",
	}
end

function C:IndexSavedRecipes()
	self.recipeByName, self.recipeByOutputID = {}, {}
	for _, recipe in pairs(db.recipes or {}) do
		if recipe and recipe.outputItemID then
			self.recipeByOutputID[recipe.outputItemID] = recipe
			local outputInfo = ItemInfo(recipe.outputItemID)
			if outputInfo and outputInfo.name then
				recipe.outputName = outputInfo.name
				if not recipe.name or recipe.name == "" then recipe.name = outputInfo.name end
			end
			if recipe.name and recipe.name ~= "" then self.recipeByName[Normalize(recipe.name)] = recipe end
			if recipe.outputName and recipe.outputName ~= "" then
				self.recipeByName[Normalize(recipe.outputName)] = recipe
			end
		end
	end
	for _, recipe in pairs(C.recipeCache) do
		if recipe and recipe.outputItemID then self.recipeByOutputID[recipe.outputItemID] = recipe end
	end
end

local ProfessionCharacterKey

local PROFESSION_BY_ID = {
	[164] = "Blacksmithing", [171] = "Alchemy", [165] = "Leatherworking",
	[197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting",
	[186] = "Mining", [182] = "Herbalism", [393] = "Skinning",
}

function C:ScanBlacksmithRecipes()
	local api = _G.C_TradeSkillUI
	if type(api) ~= "table" or type(api.GetRecipeSchematic) ~= "function" then return false end
	if type(api.IsTradeSkillReady) == "function" then
		local ok, ready = pcall(api.IsTradeSkillReady)
		if ok and ready == false then return false end
	end
	for _, method in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
		if type(api[method]) == "function" then
			local ok, blocked = pcall(api[method])
			if ok and blocked then return false end
		end
	end
	local base
	if type(api.GetBaseProfessionInfo) == "function" then
		local ok, value, name = pcall(api.GetBaseProfessionInfo)
		if ok and type(value) == "table" then
			base = value
		elseif ok and value ~= nil then
			base = { professionID = value, professionName = name }
		end
	end
	local professionID = base and base.professionID
	local professionName = (base and base.professionName) or PROFESSION_BY_ID[SafeNumber(professionID)]
	-- Recipe capture follows whichever crafting profession window the player opens;
	-- do not hard-code Blacksmithing, since Prof Mats covers every roster profession.
	if not professionID and not professionName then return false end
	local ids
	if type(api.GetAllRecipeIDs) == "function" then
		local ok, value = pcall(api.GetAllRecipeIDs)
		if ok and type(value) == "table" then ids = value end
	end
	if not ids and type(api.GetFilteredRecipeIDs) == "function" then
		local ok, value = pcall(api.GetFilteredRecipeIDs)
		if ok and type(value) == "table" then ids = value end
	end
	if not ids then return false end
	local captured = 0
	local liveRecipes = {}
	for _, id in ipairs(ids) do
		local info
		if type(api.GetRecipeInfo) == "function" then
			local ok, value = pcall(api.GetRecipeInfo, id)
			if ok and type(value) == "table" then info = value end
		end
		if info and not info.isDummyRecipe and not info.isGatheringRecipe and not info.isSalvageRecipe then
			local recipe = ReadRecipe(id)
			if recipe then
				recipe.professionID = SafeNumber(professionID) or recipe.professionID
				recipe.professionName = professionName or recipe.professionName
				if info.name and info.name ~= "" then recipe.name = info.name end
				recipe.learned = info.learned
			recipe.source = info.source or info.sourceText or info.recipeSource or recipe.source
			recipe.trainingCost = SafeNumber(info.trainingCost) or SafeNumber(info.purchaseCost) or recipe.trainingCost
			recipe.recipeItemID = SafeNumber(info.recipeItemID) or recipe.recipeItemID
			local sourceText = SourceText(recipe.source)
			if recipe.trainingCost and (sourceText:find("trainer", 1, true) or sourceText:find("vendor", 1, true)) then
				local key = RecipeNameKey(recipe.name)
				db.trainerCosts[key] = {name = recipe.name, price = recipe.trainingCost,
					sourceType = sourceText:find("vendor", 1, true) and "Vendor" or "Trainer",
					observedAt = time and time() or 0}
			end
			if not recipe.outputName then
					local outputInfo = ItemInfo(recipe.outputItemID)
				recipe.outputName = outputInfo and outputInfo.name or nil
				end
				if recipe.name and recipe.name ~= "" then self.recipeByName[Normalize(recipe.name)] = recipe end
				if recipe.outputName then self.recipeByName[Normalize(recipe.outputName)] = recipe end
				self.recipeByOutputID[recipe.outputItemID] = recipe
				liveRecipes[#liveRecipes + 1] = recipe
				captured = captured + 1
			end
		end
	end
	self.liveRecipeSnapshot = {
		characterKey = ProfessionCharacterKey(),
		professionKey = string.lower(tostring(PROFESSION_BY_ID[SafeNumber(professionID)] or professionName or "")),
		recipes = liveRecipes,
	}
	db.professionRecipeSnapshots[self.liveRecipeSnapshot.characterKey] =
		type(db.professionRecipeSnapshots[self.liveRecipeSnapshot.characterKey]) == "table" and
		db.professionRecipeSnapshots[self.liveRecipeSnapshot.characterKey] or {}
	db.professionRecipeSnapshots[self.liveRecipeSnapshot.characterKey][self.liveRecipeSnapshot.professionKey] = {
		recipes = liveRecipes, scannedAt = time and time() or 0,
	}
	self:Refresh()
	if _G.WarRoom and _G.WarRoom.Refresh then _G.WarRoom:Refresh() end
	-- Opening professions repeatedly fires TRADE_SKILL_LIST_UPDATE. Do not emit a chat
	-- line for this routine refresh; the saved recipe cache and UI are updated quietly.
	return captured > 0
end

local function BuildIndexes(items)
	local byName, byID, writs, plans, bargains, deals, flips, crates = {}, {}, {}, {}, {}, {}, {}, {}
	for _, entry in pairs(items or {}) do
		byID[entry.itemID] = entry
		local key = Normalize(entry.name)
		if key ~= "" then
			local old = byName[key]
			if not old or entry.price < old.price then byName[key] = entry end
		end
	end
	for _, entry in pairs(items or {}) do
		entry.vendorProfit, entry.vendorBuyPrice, entry.vendorAHNet, entry.vendorFlipProfit = nil, nil, nil, nil
		entry.planProfit = nil
		if IsWrit(entry.name) then writs[#writs + 1] = entry end
		local isPlan = string.match(string.lower(entry.name or ""), "^plans:") ~= nil
		if isPlan and WithinMaximum(entry.price, db.settings.planLimit) then
			local estimate = RecipeProfit(entry, byID)
			local ahProfitable = estimate.status == "priced" and estimate.ahProfit and estimate.ahProfit > 0
			local vendorProfitable = estimate.status == "priced" and estimate.vendorProfit and estimate.vendorProfit > 0
			if ahProfitable or vendorProfitable then
				entry.planProfit = estimate
				plans[#plans + 1] = entry
			end
		end
		local alternatives = WaylaidOptions(entry.name)
		if alternatives then
			local bestOption, bestItem, bestCost
			for _, option in ipairs(alternatives) do
				local material = byName[Normalize(option[1])]
				local cost = material and CostForQuantity(material, option[2]) or nil
				if cost and (not bestCost or cost < bestCost) then
					bestOption, bestItem, bestCost = option, material, cost
				end
			end
			if bestOption then
				local combined = entry.price + bestCost
				local minimum = db.settings.dealMin or 1
				local maximum = db.settings.dealLimit or 0
				if combined >= minimum and WithinMaximum(combined, maximum) then
					local favor, rank, qualityLabel = CrateFavor(entry.name, entry.quality)
					crates[#crates + 1] = {
						crate = entry, optionName = bestOption[1], optionQuantity = bestOption[2],
						material = bestItem, materialCost = bestCost, combinedCost = combined,
						rank = rank, qualityLabel = qualityLabel, favorReward = favor,
					rewardAmount = favor, rewardType = "favor",
					}
				end
			end
		end
		local vendor = tonumber(entry.vendor) or 0
		local vendorProfit = vendor - entry.price
		local withinBuyRange = entry.price >= (db.settings.dealMin or 1) and
			WithinMaximum(entry.price, db.settings.dealLimit)
		if entry.vendorKnown and vendor > entry.price and withinBuyRange then
			entry.vendorProfit = vendorProfit
			if vendorProfit > (db.settings.dealMinProfit or 20) and entry.price <= vendor * 0.90 then
				bargains[#bargains + 1] = entry
			end
		end
		if entry.vendorKnown and vendor > entry.price and withinBuyRange and
			vendorProfit > (db.settings.dealMinProfit or 20) then
			entry.vendorProfit = vendorProfit
			deals[#deals + 1] = entry
		end
		local cost = db.vendorCosts[entry.itemID] or db.vendorCosts[tostring(entry.itemID)]
		local vendorBuy = type(cost) == "table" and SafeNumber(cost.unitPrice) or SafeNumber(cost)
		if vendorBuy and vendorBuy > 0 then
			local netAH = math.floor(entry.price * 0.95)
			local profit = netAH - vendorBuy
			local available = type(cost) == "table" and SafeNumber(cost.available) or nil
			local inStock = available == nil or available < 0 or available > 0
			if profit > 0 and inStock and withinBuyRange then
				entry.vendorBuyPrice, entry.vendorAHNet, entry.vendorFlipProfit = vendorBuy, netAH, profit
				entry.vendorSource = type(cost) == "table" and cost.merchant or nil
				entry.vendorAvailable = available
				flips[#flips + 1] = entry
			end
		end
	end
	local recipesByID = {}
	for id, recipe in pairs(db.recipes or {}) do
		if recipe then recipesByID[id] = recipe end
	end
	for id, recipe in pairs(C.recipeCache or {}) do
		if recipe then recipesByID[id] = recipe end
	end
	local vendorRecipeCosts = VendorRecipeCostIndex()
	for _, recipe in pairs(recipesByID) do
		if recipe.outputItemID and type(recipe.reagents) == "table" and #recipe.reagents > 0 then
			local source = LearnSourceForRecipe(recipe, vendorRecipeCosts)
			if source then
				local existingIndex
				for index, row in ipairs(plans) do
					local current = row.planProfit.recipe
					local sameRecipe = current and ((recipe.recipeID and current.recipeID and
						recipe.recipeID == current.recipeID) or
						((not recipe.recipeID or not current.recipeID) and current.outputItemID == recipe.outputItemID))
					if sameRecipe then
						existingIndex = index
						if row.planProfit.planInvestment <= source.price then source = nil end
						break
					end
				end
				if source then
					local learnable = {
						itemID = recipe.outputItemID,
						name = recipe.outputName or recipe.name or ("Item " .. recipe.outputItemID),
						price = source.price, sourcePrice = source.price,
						sourceType = source.sourceType, sourceName = source.sourceName,
					}
					local estimate = RecipeProfit(learnable, byID, recipe)
					local ahProfitable = estimate.status == "priced" and estimate.ahProfit and estimate.ahProfit > 0
					local vendorProfitable = estimate.status == "priced" and estimate.vendorProfit and estimate.vendorProfit > 0
					if ahProfitable or vendorProfitable then
						learnable.planProfit = estimate
						if existingIndex then plans[existingIndex] = learnable else plans[#plans + 1] = learnable end
					end
				end
			end
		end
	end
	local writRows = {}
	local WRIT_REPUTATION = { journeyman = 175, expert = 225, artisan = 300 }
	local WRIT_GOLD_COPPER = { journeyman = 10000, expert = 25000, artisan = 60000 }
	for _, writ in ipairs(writs) do
		local requested = WritTarget(writ.name)
		local tier = writ.tier or CrateRank(writ.name)
		local reputation = tier and WRIT_REPUTATION[tier] or nil
		local target = TargetEntry(requested, byName)
		local qty = requested and (WRIT_QUANTITIES[Normalize(requested)] or 1) or 1
		local targetCost = target and CostForQuantity(target, qty) or nil
		local completeCost = targetCost and (writ.price + targetCost) or nil
		writRows[#writRows + 1] = {
			writ = writ, requested = requested or "Unknown requested item", target = target,
			quantity = qty, targetCost = targetCost, completeCost = completeCost,
			tier = tier, reputationReward = reputation, rewardAmount = reputation,
			rewardType = "reputation", goldReward = tier and WRIT_GOLD_COPPER[tier] or nil,
			underLimit = completeCost and WithinMaximum(completeCost, db.settings.writLimit) or false,
		}
	end
	table.sort(writRows, function(a, b)
		if a.reputationReward and b.reputationReward and a.reputationReward ~= b.reputationReward then
			return a.reputationReward > b.reputationReward
		end
		if a.reputationReward and not b.reputationReward then return true end
		if b.reputationReward and not a.reputationReward then return false end
		if a.completeCost and b.completeCost and a.completeCost ~= b.completeCost then return a.completeCost < b.completeCost end
		if a.completeCost then return true end
		if b.completeCost then return false end
		return a.writ.price < b.writ.price
	end)
	table.sort(plans, function(a, b)
		if a.planProfit.bestProfit ~= b.planProfit.bestProfit then
			return a.planProfit.bestProfit > b.planProfit.bestProfit
		end
		return a.price < b.price
	end)
	table.sort(bargains, function(a, b) return (a.vendorProfit or 0) > (b.vendorProfit or 0) end)
	table.sort(deals, function(a, b) return (a.vendorProfit or 0) > (b.vendorProfit or 0) end)
	table.sort(flips, function(a, b) return (a.vendorFlipProfit or 0) > (b.vendorFlipProfit or 0) end)
	table.sort(crates, function(a, b)
		if a.favorReward and b.favorReward and a.favorReward ~= b.favorReward then return a.favorReward > b.favorReward end
		if a.favorReward and not b.favorReward then return true end
		if b.favorReward and not a.favorReward then return false end
		if a.combinedCost ~= b.combinedCost then return a.combinedCost < b.combinedCost end
		return tostring(a.crate.name) < tostring(b.crate.name)
	end)
	return writRows, plans, bargains, deals, flips, crates
end

local function CurrentAuctionatorPriceTable()
	local auctionator = _G.Auctionator
	local database = _G.AUCTIONATOR_PRICE_DATABASE
	if type(database) ~= "table" then return nil, nil end
	local realm
	if type(auctionator) == "table" and type(auctionator.State) == "table" then
		realm = auctionator.State.CurrentRealm
	end
	if (type(realm) ~= "string" or realm == "") and type(auctionator) == "table" and
		type(auctionator.Variables) == "table" and
		type(auctionator.Variables.GetConnectedRealmRoot) == "function" then
		local ok, value = pcall(auctionator.Variables.GetConnectedRealmRoot)
		if ok and type(value) == "string" then realm = value end
	end
	if type(realm) ~= "string" or realm == "" then
		if type(_G.GetRealmName) == "function" then
			local ok, value = pcall(_G.GetRealmName)
			if ok and type(value) == "string" then realm = value end
		end
	end
	local rows = realm and database[realm]
	if type(rows) ~= "table" and type(auctionator) == "table" and
		type(auctionator.Database) == "table" and type(auctionator.Database.db) == "table" then
		rows = auctionator.Database.db
	end
	if type(rows) ~= "table" or rows.serialized then return nil, realm end
	return rows, realm
end

local function LatestAvailable(data)
	if type(data) ~= "table" or type(data.a) ~= "table" then return 0 end
	local latestDay, latestQuantity
	for day, quantity in pairs(data.a) do
		local dayNumber = tonumber(day)
		quantity = SafeNumber(quantity)
		if dayNumber and quantity and quantity > 0 and (not latestDay or dayNumber > latestDay) then
			latestDay, latestQuantity = dayNumber, quantity
		end
	end
	return latestQuantity or 0, latestDay
end

local function QueueImportedMetadata(items)
	local ids = {}
	for _, entry in ipairs(items) do
		if not entry.quality or not entry.name or entry.name == ("Item " .. entry.itemID) then
			ids[#ids + 1] = entry.itemID
		end
	end
	local index = 1
	local function batch()
		local stopAt = math.min(index + 99, #ids)
		while index <= stopAt do
			RequestItemData(ids[index])
			index = index + 1
		end
		if index <= #ids and _G.C_Timer and type(_G.C_Timer.After) == "function" then
			_G.C_Timer.After(0, batch)
		elseif index <= #ids then
			batch()
		end
	end
	if #ids > 0 then batch() end
end

function C:ImportAuctionatorPrices(silent)
	local prices, realm = CurrentAuctionatorPriceTable()
	if not prices then
		if not silent then Print("Auctionator price database not available; install/enable Auctionator and open the Auction House") end
		return false
	end
	local imported, itemCount = {}, 0
	for key, data in pairs(prices) do
		-- Only base item IDs. Ignore version metadata, battle pets and random-stat keys;
		-- Auctionator also records a base key for gear, which is the usable summary here.
		local itemID = type(key) == "string" and key:match("^(%d+)$") and tonumber(key) or nil
		local price = type(data) == "table" and SafeNumber(data.m) or nil
		if itemID and price and price > 0 and itemCount < MAX_SAVED_ITEMS then
			local quantity, day = LatestAvailable(data)
			local info = ItemInfo(itemID)
			local entry = {
				itemID = itemID,
				name = (info and info.name) or ("Item " .. itemID),
				price = math.floor(price + 0.5),
				quantity = quantity,
				listings = 0,
				vendor = info and info.sellPrice or 0,
				vendorKnown = info and info.sellPrice ~= nil or false,
				class = info and info.class or "",
				subclass = info and info.subclass or "",
				quality = info and info.quality or nil,
				link = info and info.link or nil,
				source = "auctionator",
				quantityEstimate = true,
				priceDay = day,
				-- Auctionator exposes a minimum and a day-level available quantity, not
				-- the individual offer ladder. This single offer is deliberately marked
				-- as an estimate so Checker never presents the calculated depth as exact.
				offers = quantity > 0 and {{ price = math.floor(price + 0.5), quantity = quantity }} or {},
			}
			imported[#imported + 1] = entry
			itemCount = itemCount + 1
		end
	end
	if itemCount == 0 then
		if not silent then Print("Auctionator is loaded, but there are no numeric item prices for " .. tostring(realm or "this realm") .. " yet; run Auctionator's AH search/scan first") end
		return false
	end
	db.items = imported
	self:IndexSavedItems(false)
	self:IndexSavedRecipes()
	self.writRows, self.planRows, self.vendorRows, self.lowPriceRows, self.vendorFlipRows, self.crateRows = BuildIndexes(imported)
	self.page = 1
	local importedAt = time and time() or 0
	db.lastScan = {
		at = importedAt,
		importedAt = importedAt,
		scanStartedAt = self.auctionatorScanStartedAt,
		scanCompletedAt = self.auctionatorScanCompletedAt,
		items = itemCount,
		listings = 0,
		pages = 0,
		source = "auctionator",
		realm = realm,
		reason = "Auctionator database refreshed",
	}
	QueueImportedMetadata(imported)
	if not silent then Print(string.format("refreshed %d item prices from Auctionator · %s · no Checker scan started", itemCount, tostring(realm or "current realm"))) end
	if self.Refresh then self:Refresh() end
	if EMBEDDED and _G.WarRoom and _G.WarRoom.Refresh and
		_G.WarRoomFrame and _G.WarRoomFrame.IsShown and _G.WarRoomFrame:IsShown() then
		_G.WarRoom:Refresh()
	end
	return itemCount
end

-- Synchronize the embedded Checker from the price entries produced by the native
-- browse scanner. This keeps cost/ranking code shared across the Auction views.
function C:ImportWarRoomScan(silent)
	local warRoomDB = _G.WarRoomDB
	local prices = type(warRoomDB) == "table" and warRoomDB.prices or nil
	if type(prices) ~= "table" then return 0 end
	local imported = {}
	for key, observed in pairs(prices) do
		local itemID = SafeNumber(key)
		local price = type(observed) == "table" and SafeNumber(observed.value) or nil
		if itemID and price and price > 0 and observed.source == "scan" then
			local info = ItemInfo(itemID)
			imported[#imported + 1] = {
				itemID = itemID, name = (info and info.name) or ("Item " .. itemID),
				price = price, quantity = SafeNumber(observed.qty) or 0,
				listings = SafeNumber(observed.listings) or 0,
				vendor = info and info.sellPrice or 0,
				vendorKnown = info and info.sellPrice ~= nil or false,
				class = info and info.class or "", subclass = info and info.subclass or "",
				quality = info and info.quality or nil, link = info and info.link or nil,
				source = "scan", offers = { { price = price, quantity = SafeNumber(observed.qty) or 0 } },
			}
		end
	end
	table.sort(imported, function(a, b) return a.itemID < b.itemID end)
	if #imported == 0 then return 0 end
	db.items = imported
	self:IndexSavedItems(false)
	self:IndexSavedRecipes()
	self.writRows, self.planRows, self.vendorRows, self.lowPriceRows, self.vendorFlipRows, self.crateRows = BuildIndexes(imported)
	local sourceScan = warRoomDB.lastScan or {}
	db.lastScan = {
		at = sourceScan.at or (time and time() or 0), items = #imported,
		listings = sourceScan.listings or 0, pages = sourceScan.pages or 0,
		source = "checker", reason = sourceScan.reason or "WarRoom Checker browse scan",
	}
	self.page = 1
	if self.Refresh then self:Refresh() end
	if _G.WarRoom and _G.WarRoom.Refresh then _G.WarRoom:Refresh() end
	if not silent then Print("Checker updated from the in-addon Auction House scan: " .. #imported .. " items") end
	return #imported
end

function C:StartScan()
	-- The shared embedded Checker is driven by WarRoom's native browse scanner; no
	-- Auctionator install or data import is needed.
	local warRoom = _G.WarRoom
	if warRoom and type(warRoom.StartScan) == "function" then
		return warRoom:StartScan()
	end
	if not EMBEDDED then Print("the in-addon Auction House scanner is unavailable") end
	return false
end

function C:ScanStatus()
	local warRoom = _G.WarRoom
	if warRoom and type(warRoom.ScanStatus) == "function" then
		return "Checker · " .. tostring(warRoom:ScanStatus())
	end
	if db.lastScan and db.lastScan.at then
		local age = math.max(0, (time and time() or 0) - db.lastScan.at)
		return string.format("Checker snapshot · %d items · %d min ago", db.lastScan.items or 0, math.floor(age / 60))
	end
	return "open the Auction House and run a Checker scan"
end

local function ItemIDFromLink(link)
	if type(link) ~= "string" then return nil end
	local id = link:match("item:(%d+)")
	return id and tonumber(id) or nil
end

function C:CaptureMerchant(silent)
	local count
	if type(_G.GetMerchantNumItems) == "function" then
		local ok, value = pcall(_G.GetMerchantNumItems)
		if ok then count = SafeNumber(value) end
	end
	local merchantAPI = _G.C_MerchantFrame
	if not count and type(merchantAPI) == "table" and type(merchantAPI.GetNumItems) == "function" then
		local ok, value = pcall(merchantAPI.GetNumItems)
		if ok then count = SafeNumber(value) end
	end
	if not count or count < 1 then return 0 end
	local merchantName, zoneName
	if type(_G.UnitName) == "function" then
		local ok, value = pcall(_G.UnitName, "npc")
		if ok and type(value) == "string" then merchantName = value end
	end
	if type(_G.GetZoneText) == "function" then
		local ok, value = pcall(_G.GetZoneText)
		if ok and type(value) == "string" and value ~= "" then zoneName = value end
	end
	local captured = 0
	for index = 1, count do
		local name, price, quantity, available, extended
		if type(merchantAPI) == "table" and type(merchantAPI.GetItemInfo) == "function" then
			local ok, info = pcall(merchantAPI.GetItemInfo, index)
			if ok and type(info) == "table" then
				name = info.name
				price = SafeNumber(info.price)
				quantity = SafeNumber(info.quantity) or SafeNumber(info.stackCount)
				available = SafeNumber(info.numAvailable)
				extended = info.extendedCost or info.isExtendedCost
			end
		end
		if not price and type(_G.GetMerchantItemInfo) == "function" then
			local ok, itemName, texture, itemPrice, itemQuantity, numAvailable, isUsable, extendedCost =
				pcall(_G.GetMerchantItemInfo, index)
			if ok then
				name = itemName or name
				price = SafeNumber(itemPrice)
				quantity = SafeNumber(itemQuantity) or quantity
				available = SafeNumber(numAvailable) or available
				extended = extendedCost or extended
			end
		end
		local link
		if type(merchantAPI) == "table" and type(merchantAPI.GetItemLink) == "function" then
			local ok, value = pcall(merchantAPI.GetItemLink, index)
			if ok then link = value end
		end
		if not link and type(_G.GetMerchantItemLink) == "function" then
			local ok, value = pcall(_G.GetMerchantItemLink, index)
			if ok then link = value end
		end
		local itemID = ItemIDFromLink(link)
		quantity = quantity and quantity > 0 and quantity or 1
		if itemID and price and price > 0 and not extended then
			local unitPrice = math.floor(price / quantity + 0.5)
			if unitPrice > 0 then
				db.vendorCosts[itemID] = {
					unitPrice = unitPrice, bundleQuantity = quantity, available = available,
					merchant = merchantName or "visited merchant", zone = zoneName, itemName = name,
					observedAt = time and time() or 0,
				}
				captured = captured + 1
			end
		end
	end
	if captured > 0 then
		if not silent then Print("captured " .. captured .. " gold-priced merchant items; vendor flip scan updated") end
		if self.Refresh then self:Refresh() end
	end
	return captured
end

function C:CaptureTrainer(silent)
	local count
	if type(_G.GetNumTrainerServices) == "function" then
		local ok, value = pcall(_G.GetNumTrainerServices)
		if ok then count = SafeNumber(value) end
	end
	local trainerAPI = _G.C_Trainer
	if not count and type(trainerAPI) == "table" and type(trainerAPI.GetNumServices) == "function" then
		local ok, value = pcall(trainerAPI.GetNumServices)
		if ok then count = SafeNumber(value) end
	end
	if not count or count < 1 then return 0 end
	local trainerName
	if type(_G.UnitName) == "function" then
		local ok, value = pcall(_G.UnitName, "npc")
		if ok and type(value) == "string" then trainerName = value end
	end
	local captured = 0
	for index = 1, count do
		local name, price, serviceType
		if type(trainerAPI) == "table" and type(trainerAPI.GetServiceInfo) == "function" then
			local ok, info = pcall(trainerAPI.GetServiceInfo, index)
			if ok and type(info) == "table" then
				name = info.name
				price = SafeNumber(info.cost) or SafeNumber(info.trainingCost) or SafeNumber(info.price)
				serviceType = info.type
			end
		end
		if not name and type(_G.GetTrainerServiceInfo) == "function" then
			local ok, serviceName, _, _, _, _, trainingCost, kind = pcall(_G.GetTrainerServiceInfo, index)
			if ok then name, price, serviceType = serviceName, SafeNumber(trainingCost), kind end
		end
		if type(_G.GetTrainerServiceCost) == "function" then
			local ok, value = pcall(_G.GetTrainerServiceCost, index)
			if ok and SafeNumber(value) ~= nil then price = SafeNumber(value) end
		end
		if type(name) == "string" and name ~= "" and price ~= nil and
			string.lower(tostring(serviceType or "")) ~= "header" then
			local key = RecipeNameKey(name)
			db.trainerCosts[key] = {
				name = name, price = price, trainer = trainerName or "visited trainer",
				observedAt = time and time() or 0,
			}
			captured = captured + 1
		end
	end
	if captured > 0 then
		if not silent then Print("captured " .. captured .. " trainer services; Checker recipe and rank costs updated") end
		if self.Refresh then self:Refresh() end
		if _G.WarRoom and _G.WarRoom.Refresh then _G.WarRoom:Refresh() end
	end
	return captured
end

local function VisibleList(self, tab)
	local writRows, plans, vendorRows, lowPriceRows, vendorFlipRows, crateRows = BuildIndexes(db.items)
	self.writRows, self.planRows, self.vendorRows, self.lowPriceRows, self.vendorFlipRows, self.crateRows = writRows, plans, vendorRows, lowPriceRows, vendorFlipRows, crateRows
	if tab == "writs" then return writRows end
	if tab == "plans" then return plans end
	if tab == "vendor" then return vendorRows end
	if tab == "flips" then return vendorFlipRows end
	if tab == "crates" then return crateRows end
	return lowPriceRows
end

local function ItemLink(entry)
	if type(entry) ~= "table" then return "unknown item" end
	if type(entry.link) == "string" and entry.link ~= "" then return entry.link end
	if not entry.itemID then return tostring(entry.name or "unknown item") end
	local name = type(entry.name) == "string" and entry.name ~= "" and entry.name or ("Item " .. entry.itemID)
	return string.format("|Hitem:%d|h[%s]|h", entry.itemID, name)
end

local function RowText(tab, entry)
	if tab == "writs" then
		local writ, target = entry.writ, entry.target
		local note
		if target and not entry.targetCost then
			note = GREY .. "not enough quantity observed|r"
		elseif target then
			note = GREEN .. "price available|r"
		else
			note = RED .. "requested item not listed in scan|r"
		end
		local targetName = target and ItemLink(target) or entry.requested
		local estimateMark = target and target.source == "auctionator" and "~" or ""
		local quantityLabel = target and target.source == "auctionator" and "est. qty ~" or "observed "
		local targetPrice = target and (entry.targetCost and
			(estimateMark .. Money(entry.targetCost) .. " for x" .. entry.quantity .. " · combined " .. estimateMark .. Money(entry.completeCost)) or
			("insufficient quantity · " .. quantityLabel .. (target.quantity or 0))) or "no live price"
		return string.format("%s  %s  →  %s  %s", ItemLink(writ), note,
			targetName, targetPrice)
	elseif tab == "crates" then
		return string.format("%s  total %s · crate %s + %d × %s = %s",
			ItemLink(entry.crate), Money(entry.combinedCost), Money(entry.crate.price),
			entry.optionQuantity, ItemLink(entry.material), Money(entry.materialCost))
	elseif tab == "plans" then
		local p = entry.planProfit
		local ahProfit = p.ahProfit and SignedMoney(p.ahProfit) or "n/a"
		local vendorProfit = p.vendorProfit and SignedMoney(p.vendorProfit) or "n/a"
		return string.format("%s · %s %s + mats %s = %s · AH net %s / %s · vendor %s / %s · best %s %s",
			ItemLink(p.output), p.sourceType, Money(p.planInvestment), Money(p.materialCost), Money(p.totalCost),
			p.ahNet and Money(p.ahNet) or "n/a", ahProfit,
			p.vendorGross and Money(p.vendorGross) or "n/a", vendorProfit,
			p.bestRoute, SignedMoney(p.bestProfit))
	elseif tab == "vendor" then
		local quantityLabel = entry.source == "auctionator" and "day-max qty ~" or "qty "
		local estimateMark = entry.source == "auctionator" and "~" or ""
		return string.format("%s  AH %s%s · vendor sell %s · profit %s%s / item · %s%d",
			ItemLink(entry), estimateMark, Money(entry.price), Money(entry.vendor or 0),
			estimateMark, Money(entry.vendorProfit or 0), quantityLabel, entry.quantity or 0)
	elseif tab == "flips" then
		local estimateMark = entry.source == "auctionator" and "~" or ""
		return string.format("%s  vendor buy %s · AH %s%s · net after 5%% %s%s · profit +%s%s",
			ItemLink(entry), Money(entry.vendorBuyPrice), estimateMark, Money(entry.price),
			estimateMark, Money(entry.vendorAHNet), estimateMark, Money(entry.vendorFlipProfit))
	end
	local estimateMark = entry.source == "auctionator" and "~" or ""
	return string.format("%s  AH buy %s%s · vendor sell %s · profit +%s%s / item",
		ItemLink(entry), estimateMark, Money(entry.price), Money(entry.vendor or 0), estimateMark, Money(entry.vendorProfit or 0))
end

local function EntryDetail(tab, entry)
	if tab == "writs" then
		local target = entry.target
		return string.format("%s — requires %s ×%d; writ %s; item cost %s; combined cost %s",
			ItemLink(entry.writ), target and ItemLink(target) or entry.requested, entry.quantity,
			Money(entry.writ.price), target and (entry.targetCost and Money(entry.targetCost) or "insufficient quantity") or "not listed",
			entry.completeCost and Money(entry.completeCost) or "unknown")
	end
	if tab == "crates" then
		return string.format("%s — crate AH ask %s + cheapest observed accepted fill %d × %s (%s) = combined %s. One listed material option fills the crate; prices are a snapshot, not a guarantee.",
			ItemLink(entry.crate), Money(entry.crate.price), entry.optionQuantity, ItemLink(entry.material),
			Money(entry.materialCost), Money(entry.combinedCost))
	end
	if tab == "plans" then
		local p = entry.planProfit
		local lines = {
			string.format("%s — output %s ×%d", tostring(p.recipe.name or p.recipe.outputName or entry.name), ItemLink(p.output), p.outputQuantity),
			"Learn source: " .. tostring(p.sourceType or "AH plan") ..
				(p.sourceName and (" at " .. tostring(p.sourceName)) or "") .. " · acquisition cost " .. Money(p.planInvestment),
			"First craft cost: acquisition " .. Money(p.planInvestment) .. " + all materials " .. Money(p.materialCost) .. " = " .. Money(p.totalCost),
			"Materials at current AH asks:",
		}
		for _, material in ipairs(p.materialRows or {}) do
			lines[#lines + 1] = string.format("  %d × %s @ %s = %s", material.count,
				ItemLink(material.item), Money(material.unitPrice), Money(material.cost))
		end
		lines[#lines + 1] = "AH route: " .. (p.ahGross and Money(p.ahGross) or "output not listed") ..
			" gross; after 5% cut " .. (p.ahNet and Money(p.ahNet) or "n/a") ..
			"; first-craft net " .. (p.ahProfit and SignedMoney(p.ahProfit) or "n/a")
		lines[#lines + 1] = "Vendor route: " .. (p.vendorUnit and Money(p.vendorUnit) or "vendor sell unknown") ..
			" per item ×" .. p.outputQuantity .. " = " .. (p.vendorGross and Money(p.vendorGross) or "n/a") ..
			"; first-craft net " .. (p.vendorProfit and SignedMoney(p.vendorProfit) or "n/a")
		lines[#lines + 1] = "Best first-craft route: " .. p.bestRoute .. " " .. SignedMoney(p.bestProfit) ..
			"; repeat-craft profit " .. (p.bestRoute == "AH" and SignedMoney(p.ahRepeatProfit) or SignedMoney(p.vendorRepeatProfit)) ..
			"; acquisition payback " .. (p.breakEvenCrafts and (p.breakEvenCrafts .. " craft(s)") or "never")
		lines[#lines + 1] = "Estimate uses the available price source; with Auctionator, minimum-price material totals are approximate because Checker does not receive each listing tier."
		return table.concat(lines, "\n")
	end
	if tab == "flips" then
		return string.format("%s — vendor buy %s; AH sell %s; after 5%% AH cut %s; net profit %s per item. Vendor price was observed at %s.",
			ItemLink(entry), Money(entry.vendorBuyPrice), Money(entry.price), Money(entry.vendorAHNet),
			Money(entry.vendorFlipProfit), entry.vendorSource or "a visited merchant")
	end
	return string.format("%s — AH buy %s; vendor sell %s; net vendor profit %s per item; observed qty %d. Prices can change; verify before buying.",
		ItemLink(entry), Money(entry.price), Money(entry.vendor or 0), entry.vendorProfit and Money(entry.vendorProfit) or "unknown",
		entry.quantity or 0)
end

local function ShowSnapshotTooltip(button, entry, tab)
	if not button or not entry or not _G.GameTooltip then return end
	local planProfit = tab == "plans" and entry.planProfit or nil
	local snapshot = tab == "writs" and entry.writ or (tab == "crates" and entry.crate or
		(planProfit and (planProfit.outputAH or planProfit.output) or entry))
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	if snapshot and snapshot.itemID and type(GameTooltip.SetHyperlink) == "function" then
		pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(snapshot.itemID))
	else
		GameTooltip:AddLine(ItemLink(snapshot), 1, 1, 1, true)
	end
	GameTooltip:AddLine(tab == "plans" and "Checker · craft profit estimate" or "Checker · live AH snapshot", 1, 0.82, 0.1, true)
	if tab == "plans" then
		if planProfit.outputAH then
			local outputDepth = planProfit.outputAH.source == "auctionator"
				and (" · Auctionator day-max qty ~" .. tostring(planProfit.outputAH.quantity or 0) .. " · listing count unavailable")
				or (" · observed qty " .. tostring(planProfit.outputAH.quantity or 0) ..
					" · listings " .. tostring(planProfit.outputAH.listings or 0))
			GameTooltip:AddLine("Crafted output AH ask: " .. Money(planProfit.outputAH.price) .. outputDepth, 1, 1, 1, true)
		else
			GameTooltip:AddLine("Crafted output not listed in this AH scan", 0.8, 0.8, 0.8, true)
		end
	else
		GameTooltip:AddLine("Lowest recorded unit price: " .. Money(snapshot.price), 1, 1, 1, true)
		if snapshot.source == "auctionator" then
			GameTooltip:AddLine("Auctionator quantity: " .. tostring(snapshot.quantity or 0) ..
				" (day-level maximum; listing count unavailable)", 0.85, 0.85, 0.85, true)
			GameTooltip:AddLine("Material totals are minimum-price estimates, not an exact offer ladder.", 1, 0.72, 0.25, true)
		else
			GameTooltip:AddLine("Observed quantity: " .. tostring(snapshot.quantity or 0) ..
				" · listings: " .. tostring(snapshot.listings or 0), 0.85, 0.85, 0.85, true)
		end
	end
	if tab ~= "plans" then
		if snapshot.vendorKnown then
			GameTooltip:AddLine("Vendor sell: " .. Money(snapshot.vendor or 0), 0.75, 0.9, 0.75, true)
		else
			GameTooltip:AddLine("Vendor sell: client item data pending", 0.75, 0.75, 0.75, true)
		end
	end
	if tab == "writs" then
		GameTooltip:AddLine("Required item: " .. (entry.target and ItemLink(entry.target) or entry.requested) ..
			" ×" .. tostring(entry.quantity), 1, 1, 1, true)
		GameTooltip:AddLine("Combined writ + item: " .. (entry.completeCost and Money(entry.completeCost) or "not priced"), 1, 0.82, 0.1, true)
	elseif tab == "crates" then
		GameTooltip:AddLine("Crate price: " .. Money(entry.crate.price), 1, 1, 1, true)
		GameTooltip:AddLine("Cheapest observed accepted fill: " .. tostring(entry.optionQuantity) .. " × " .. ItemLink(entry.material), 1, 1, 1, true)
		GameTooltip:AddLine("Material total: " .. Money(entry.materialCost) .. " · combined buy cost: " .. Money(entry.combinedCost), 1, 0.82, 0.1, true)
		GameTooltip:AddLine("Only one listed material option is needed. Combined cost uses the AH price source; Auctionator provides a minimum-price estimate, not each listing tier. Check stock and crate requirements in-game.", 0.75, 0.75, 0.75, true)
	elseif tab == "plans" then
		local p = entry.planProfit
		GameTooltip:AddLine("Matched recipe: " .. tostring(p.recipe.name or p.recipe.outputName or entry.name), 1, 1, 1, true)
		GameTooltip:AddLine("Learn source: " .. tostring(p.sourceType or "AH plan") ..
			(p.sourceName and (" at " .. tostring(p.sourceName)) or "") .. " · acquisition cost: " .. Money(p.planInvestment), 1, 1, 1, true)
		GameTooltip:AddLine("AH materials: " .. Money(p.materialCost) .. " · first-craft cost: " .. Money(p.totalCost), 1, 1, 1, true)
		GameTooltip:AddLine("Inputs (cheapest enough AH quantity):", 0.85, 0.85, 0.85, true)
		for _, material in ipairs(p.materialRows or {}) do
			GameTooltip:AddLine(string.format("%d × %s @ %s = %s", material.count,
				ItemLink(material.item), Money(material.unitPrice), Money(material.cost)), 0.85, 0.85, 0.85, true)
		end
		if p.ahGross then
			GameTooltip:AddLine(string.format("AH: %s ×%d = %s gross · after 5%% cut %s · first-craft profit %s",
				ItemLink(p.output), p.outputQuantity, Money(p.ahGross), Money(p.ahNet), SignedMoney(p.ahProfit)), 1, 1, 1, true)
		else
			GameTooltip:AddLine("AH sale: output not listed in this scan", 0.8, 0.8, 0.8, true)
		end
		if p.vendorGross then
			GameTooltip:AddLine(string.format("Vendor: %s each ×%d = %s · first-craft profit %s",
				Money(p.vendorUnit), p.outputQuantity, Money(p.vendorGross), SignedMoney(p.vendorProfit)), 1, 1, 1, true)
		else
			GameTooltip:AddLine("Vendor sale: item vendor price unavailable", 0.8, 0.8, 0.8, true)
		end
		GameTooltip:AddLine("Best first craft: " .. p.bestRoute .. " " .. SignedMoney(p.bestProfit) ..
			" · acquisition payback " .. tostring(p.breakEvenCrafts or "never") .. " craft(s)", 1, 0.82, 0.1, true)
		GameTooltip:AddLine("Repeat craft (no additional learning/item cost): AH " ..
			(p.ahRepeatProfit and SignedMoney(p.ahRepeatProfit) or "n/a") .. " · vendor " ..
			(p.vendorRepeatProfit and SignedMoney(p.vendorRepeatProfit) or "n/a"), 0.85, 0.85, 0.85, true)
		GameTooltip:AddLine("Estimate uses lowest observed AH offers and the client vendor sell value; deposits, sell-through, and market changes are not included.", 0.75, 0.75, 0.75, true)
	elseif tab == "flips" then
		GameTooltip:AddLine("Vendor purchase: " .. Money(entry.vendorBuyPrice), 1, 1, 1, true)
		GameTooltip:AddLine("AH unit sell: " .. Money(entry.price) .. " · after 5% fee: " .. Money(entry.vendorAHNet), 1, 1, 1, true)
		GameTooltip:AddLine("Estimated profit/unit: " .. Money(entry.vendorFlipProfit), 1, 0.82, 0.1, true)
		GameTooltip:AddLine("Cost observed at " .. tostring(entry.vendorSource or "a visited merchant") .. ". Confirm stock and price before buying.", 0.75, 0.75, 0.75, true)
	else
		GameTooltip:AddLine("AH-to-vendor profit: " .. Money(entry.vendorProfit or 0) .. " per item", 1, 0.82, 0.1, true)
		GameTooltip:AddLine("Snapshot only; prices can change. Confirm before buying.", 0.75, 0.75, 0.75, true)
	end
	GameTooltip:Show()
end

local PROFESSION_DISPLAY = {
	blacksmithing = "Blacksmithing", engineering = "Engineering", tailoring = "Tailoring",
	enchanting = "Enchanting", alchemy = "Alchemy", leatherworking = "Leatherworking",
	mining = "Mining", herbalism = "Herbalism", skinning = "Skinning",
}

ProfessionCharacterKey = function()
	local guid, name, realm
	if type(_G.UnitGUID) == "function" then local ok, value = pcall(_G.UnitGUID, "player"); if ok then guid = value end end
	if type(_G.UnitName) == "function" then local ok, value = pcall(_G.UnitName, "player"); if ok then name = value end end
	if type(_G.GetRealmName) == "function" then local ok, value = pcall(_G.GetRealmName); if ok then realm = value end end
	return tostring(guid or ((name or "?") .. "-" .. (realm or "?")))
end

local PROFESSION_ID_FOR_KEY = {
		blacksmithing=164, alchemy=171, leatherworking=165, tailoring=197,
		engineering=202, enchanting=333, mining=186, herbalism=182, skinning=393,
}

local function LiveProfessionSkill(professionKey)
	local target = Normalize(PROFESSION_DISPLAY[professionKey] or professionKey)
	local expectedID = PROFESSION_ID_FOR_KEY[professionKey]
	local current, cap, rank
	if type(_G.GetProfessions) == "function" and type(_G.GetProfessionInfo) == "function" then
		local ok, a, b, c, d, e, f, g, h, i = pcall(_G.GetProfessions)
		if ok then
			for _, index in pairs({a,b,c,d,e,f,g,h,i}) do
				if index then
					local values = { pcall(_G.GetProfessionInfo, index) }
					local professionID = SafeNumber(values[11]) or SafeNumber(values[8])
					if values[1] and (Normalize(values[2]) == target or
						(expectedID and professionID == expectedID)) then
						current, cap = SafeNumber(values[4]), SafeNumber(values[5])
						rank = type(values[9]) == "string" and values[9] or nil
						break
					end
				end
			end
		end
	end
	if current == nil then
		local character = _G.WarRoomDB and _G.WarRoomDB.character
		for _, profession in ipairs(character and character.professions or {}) do
			if Normalize(profession.name) == target then current, cap = SafeNumber(profession.current), SafeNumber(profession.cap); break end
		end
	end
	if not rank and cap then
		if cap >= 300 then rank = "Artisan" elseif cap >= 225 then rank = "Expert"
		elseif cap >= 150 then rank = "Journeyman" elseif cap > 0 then rank = "Apprentice" end
	end
	return current or 0, cap or 0, rank
end

local function RecipeMatchesCraft(recipe, craftName)
	if not recipe then return false end
	local expected = Normalize(craftName)
	return expected ~= "" and (Normalize(recipe.name) == expected or Normalize(recipe.outputName) == expected)
end

local function LiveRecipeForCraft(professionKey, craftName)
	local characterKey = ProfessionCharacterKey()
	local snapshot = C.liveRecipeSnapshot
	if not snapshot or snapshot.characterKey ~= characterKey or snapshot.professionKey ~= professionKey then
		local byCharacter = db.professionRecipeSnapshots and db.professionRecipeSnapshots[characterKey]
		snapshot = byCharacter and byCharacter[professionKey] or nil
	end
	if not snapshot then return nil end
	for _, recipe in ipairs(snapshot.recipes or {}) do
		if RecipeMatchesCraft(recipe, craftName) then return recipe end
	end
	return nil
end

local function FindScannedItem(name, scanItems)
	local expected = Normalize(name)
	local best
	for _, item in pairs(scanItems or {}) do
		if Normalize(item.name) == expected and (not best or (item.price or math.huge) < (best.price or math.huge)) then best = item end
	end
	return best
end

local function RecipeSnapshotForProfession(professionKey)
	local characterKey = ProfessionCharacterKey()
	local snapshot = C.liveRecipeSnapshot
	if snapshot and snapshot.characterKey == characterKey and snapshot.professionKey == professionKey then return snapshot end
	local byCharacter = db.professionRecipeSnapshots and db.professionRecipeSnapshots[characterKey]
	return byCharacter and byCharacter[professionKey] or nil
end

local function BuildSmeltRecipeIndex(scanItems)
	local P = _G.WarRoomProfessionPlan or {}
	local result, byID = {}, {}
	for _, item in ipairs(scanItems or {}) do if item.itemID then byID[item.itemID] = item end end
	local snapshot = RecipeSnapshotForProfession("mining")
	for _, recipe in ipairs(snapshot and snapshot.recipes or {}) do
		if recipe.learned == true then
			local outputName = recipe.outputName
			if (not outputName or outputName == "") and recipe.outputItemID then
				local info = ItemInfo(recipe.outputItemID)
				outputName = (info and info.name) or (byID[recipe.outputItemID] and byID[recipe.outputItemID].name)
			end
			if not outputName then
				for _, bar in ipairs(P.smeltBars or {}) do
					if Normalize(bar.recipe) == Normalize(recipe.name) then outputName = bar.bar; break end
				end
			end
			if outputName then result[Normalize(outputName)] = recipe end
		end
	end
	return result, byID, snapshot
end

local function CopyCounts(source)
	local result = {}
	for key, value in pairs(source or {}) do result[key] = value end
	return result
end

local function MergeCounts(target, source)
	for key, value in pairs(source or {}) do target[key] = (target[key] or 0) + value end
end

local function MergeNames(target, source)
	for key, value in pairs(source or {}) do if value then target[key] = true end end
end

local function QuoteMaterial(name, count, scanItems, scanByID, smeltRecipes, visited)
	count = tonumber(count) or 0
	if count <= 0 then return {cost=0, components={}, smelts={}} end
	local normalized = Normalize(name)
	local directItem = FindScannedItem(name, scanItems)
	local direct = directItem and SafeNumber(directItem.price) and {
		cost = directItem.price * count, components = {[directItem.name or name]=count}, smelts = {}, source = "AH",
	} or nil
	if normalized == "" or (visited and visited[normalized]) then return direct end
	local recipe = smeltRecipes and smeltRecipes[normalized]
	if not recipe then return direct end
	local nextVisited = CopyCounts(visited)
	nextVisited[normalized] = true
	local outputQuantity = SafeNumber(recipe.outputQuantity) or 1
	if outputQuantity < 1 then outputQuantity = 1 end
	local craftCount = math.ceil(count / outputQuantity)
	local smelt = {cost=0, components={}, smelts={[recipe.name or ("Smelt " .. tostring(name))]=true}, source="Smelt"}
	local complete = true
	for _, reagent in ipairs(recipe.reagents or {}) do
		local bestQuote
		for _, itemID in ipairs(reagent.itemIDs or {}) do
			local item = scanByID[itemID]
			local itemName = item and item.name
			if not itemName then
				local info = ItemInfo(itemID)
				itemName = info and info.name
			end
			if itemName then
				local quote = QuoteMaterial(itemName, (reagent.count or 1) * craftCount,
					scanItems, scanByID, smeltRecipes, nextVisited)
				if quote and (not bestQuote or quote.cost < bestQuote.cost) then bestQuote = quote end
			end
		end
		if not bestQuote then complete = false; break end
		smelt.cost = smelt.cost + bestQuote.cost
		MergeCounts(smelt.components, bestQuote.components)
		MergeNames(smelt.smelts, bestQuote.smelts)
	end
	if complete and #(recipe.reagents or {}) > 0 and (not direct or smelt.cost < direct.cost) then
		return smelt
	end
	return direct or (complete and smelt or nil)
end

local function QuoteDescription(quote)
	if not quote then return "" end
	if quote.source == "AH" then return "AH bars" end
	local components = {}
	for name, count in pairs(quote.components or {}) do components[#components+1] = {name=name,count=count} end
	table.sort(components,function(a,b) return a.name < b.name end)
	local parts = {}
	for _, component in ipairs(components) do parts[#parts+1] = component.name .. " ×" .. component.count end
	local smelts = {}
	for name in pairs(quote.smelts or {}) do smelts[#smelts+1] = name end
	table.sort(smelts)
	return table.concat(smelts," + ") .. (#parts > 0 and (" using " .. table.concat(parts," + ")) or "")
end

local function MaterialEquivalences(smeltRecipes, scanByID)
	local P = _G.WarRoomProfessionPlan or {}
	local family = {}
	local function AddFamily(barName, oreName)
		local key = Normalize(barName)
		if key ~= "" and Normalize(oreName) ~= "" then
			family[key], family[Normalize(oreName)] = key, key
		end
	end
	for _, bar in ipairs(P.smeltBars or {}) do
		local recipe = smeltRecipes and smeltRecipes[Normalize(bar.bar)]
		if recipe and #(recipe.reagents or {}) == 1 then
			local reagent = recipe.reagents[1]
			local reagentName = reagent.name
			if not reagentName then
				for _, id in ipairs(reagent.itemIDs or {}) do
					local scanned = scanByID and scanByID[id]
					local info = not scanned and ItemInfo(id) or nil
					reagentName = (scanned and scanned.name) or (info and info.name)
					if reagentName then break end
				end
			end
			local outputCount = SafeNumber(recipe.outputQuantity) or 1
			local inputCount = SafeNumber(reagent.count) or 1
			if type(reagentName) == "string" and reagentName:lower():find("ore", 1, true) and
				outputCount == inputCount then
				AddFamily(bar.bar, reagentName)
			end
		end
	end
	-- Thorium smelting is one ore for one bar. Keep this equivalence useful even
	-- before a Mining recipe snapshot has been captured for this character.
	AddFamily("Thorium Bar", "Thorium Ore")
	return family
end

local function BuildMaterialInventory(smeltRecipes, scanByID)
	local WR = _G.WarRoom
	local family = MaterialEquivalences(smeltRecipes, scanByID)
	local stock, bankIncluded = {}, false
	local function AddStack(item)
		if type(item) ~= "table" then return end
		local itemID = SafeNumber(item.itemID)
		local link = item.itemLink or item.hyperlink
		local name = NameFromLink(link)
		if not name and itemID then
			local info = ItemInfo(itemID)
			name = info and info.name
		end
		local count = SafeNumber(item.stackCount) or SafeNumber(item.count) or 1
		local key = type(name) == "string" and Normalize(name) or ""
		if key ~= "" and count > 0 then
			key = family[key] or key
			stock[key] = (stock[key] or 0) + count
		end
	end
	local function AddContainer(bag, slots)
		if type(WR) ~= "table" or type(WR.ContainerItem) ~= "function" then return end
		for slot = 1, math.max(0, tonumber(slots) or 0) do
			local ok, item = pcall(WR.ContainerItem, bag, slot)
			if ok then AddStack(item) end
		end
	end
	if type(WR) == "table" and type(WR.ContainerSlots) == "function" then
		local maxBag = SafeNumber(_G.NUM_BAG_SLOTS) or 4
		for bag = 0, maxBag do
			local ok, slots = pcall(WR.ContainerSlots, bag)
			if ok then AddContainer(bag, slots) end
		end
		if type(WR.BankIsOpen) == "function" and type(WR.BankHolders) == "function" then
			local okOpen, isOpen = pcall(WR.BankIsOpen, WR)
			if okOpen and isOpen then
				local okHolders, holders = pcall(WR.BankHolders, WR)
				if okHolders and type(holders) == "table" then
					for _, holder in ipairs(holders) do
						if type(holder) == "table" then
							AddContainer(holder.bag, holder.slots)
						bankIncluded = true
						end
					end
				end
			end
		end
	end
	return stock, family, bankIncluded
end

local function UseOwnedMaterials(stock, family, name, required)
	local normalized = Normalize(name)
	local key = family[normalized] or normalized
	local held = math.max(0, SafeNumber(stock[key]) or 0)
	local used = math.min(required, held)
	stock[key] = held - used
	return required - used, used
end

local function MaterialInventorySignature(stock, bankIncluded, professionKey, family)
	local P = _G.WarRoomProfessionPlan or {}
	local relevant, keys, parts = {}, {}, {}
	for _, step in ipairs((P.routes and P.routes[professionKey]) or {}) do
		for _, material in ipairs(step[6] or {}) do
			local normalized = type(material) == "table" and Normalize(material[1]) or ""
			if normalized ~= "" then relevant[(family and family[normalized]) or normalized] = true end
		end
	end
	for key in pairs(relevant) do keys[#keys+1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local count = SafeNumber(stock and stock[key]) or 0
		if count > 0 then parts[#parts+1] = key .. ":" .. count end
	end
	parts[#parts+1] = bankIncluded and "bank:1" or "bank:0"
	return table.concat(parts, "|")
end

local function MiningSmeltRows(scanItems)
	local P = _G.WarRoomProfessionPlan or {}
	local smeltIndex, byID, snapshot = BuildSmeltRecipeIndex(scanItems)
	local rows = {
		{isHeader=true,title=GOLD .. "Smelting check · this character's learned Mining recipes|r",kind="checker-header"},
	}
	if not snapshot then
		rows[#rows+1] = {title=GREY .. "No Mining recipe snapshot for this character|r",detail="Open the character's Mining profession window once to check smelt recipes. Until then, Blacksmithing prices use the scanned bar listings.",kind="info"}
	end
	for _, bar in ipairs(P.smeltBars or {}) do
		local recipe = smeltIndex[Normalize(bar.bar)]
		if recipe then
			local outputQuantity = SafeNumber(recipe.outputQuantity) or 1
			local barQuote = QuoteMaterial(bar.bar,outputQuantity,scanItems,byID,smeltIndex,{})
			local detail = barQuote and (Money(barQuote.cost / outputQuantity) .. " per bar · cheapest " .. QuoteDescription(barQuote)) or "No scanned bar or smelt-input price"
			rows[#rows+1] = {title=GREEN .. bar.recipe .. " · Learned|r",detail=detail,kind="checker-header"}
		else
			rows[#rows+1] = {title=RED .. bar.recipe .. " · Not learned / not found|r",detail=bar.bar .. " purchases remain the fallback for Blacksmithing totals",kind="checker-header"}
		end
	end
	return rows
end

local function CharacterKnownLearned(professionKey, craftName, recipe)
	if recipe and recipe.learned ~= nil then return recipe.learned == true end
	local P = _G.WarRoomProfessionPlan or {}
	local overrides = P.characterLearnedOverrides or {}
	local playerName
	if type(_G.UnitName) == "function" then
		local ok, value = pcall(_G.UnitName, "player")
		if ok then playerName = value end
	end
	for _, known in ipairs(overrides[playerName or ""] or {}) do
		if RecipeNameKey(known) == RecipeNameKey(craftName) then return true end
	end
	return false
end

local function LearnableCost(professionKey, craftName, recipe)
	local P = _G.WarRoomProfessionPlan or {}
	local learnableName = P.learnables and P.learnables[professionKey] and P.learnables[professionKey][craftName]
	local source
	if CharacterKnownLearned(professionKey, craftName, recipe) then return nil, "Learned", learnableName end
	if recipe then source = TrainerCostForRecipe(recipe) end
	if not source then
		for key, record in pairs(db.trainerCosts or {}) do
			local recordName = type(record) == "table" and record.name or key
			if RecipeNameKey(recordName) == RecipeNameKey(craftName) or
				(learnableName and RecipeNameKey(recordName) == RecipeNameKey(learnableName)) then
					local price = type(record) == "table" and SafeNumber(record.price) or SafeNumber(record)
					if price then source = {price=price, sourceType=(type(record)=="table" and record.sourceType) or "Trainer", sourceName=type(record)=="table" and (record.trainer or record.sourceName)}; break end
			end
		end
	end
	local guideCost = P.learnCosts and P.learnCosts[professionKey] and P.learnCosts[professionKey][craftName]
	if not source and guideCost then
		source = {price=guideCost.price, sourceType=guideCost.sourceType, sourceName=guideCost.sourceName or "Timesaver guide fee"}
	end
	return source, CharacterKnownLearned(professionKey, craftName, recipe) and "Learned" or "Not Learned Yet", learnableName
end

local function SimpleLearnSource(source)
	if not source then return nil end
	local sourceType = source.sourceType or "Trainer"
	local sourceName = type(source.sourceName) == "string" and source.sourceName or ""
	if sourceName:lower():find("timesaver", 1, true) then return sourceType end
	local place
	for _, city in ipairs({"Ironforge", "Stormwind", "Darnassus", "Booty Bay", "Orgrimmar", "Undercity", "Thunder Bluff"}) do
		if sourceName:find(city, 1, true) then place = city; break end
	end
	return sourceType .. (place and (" (" .. place .. ")") or "")
end

local function BlacksmithingHolyGrailRows(scanItems)
	local P = _G.WarRoomProfessionPlan or {}
	local candidates = {}
	local function addCandidate(craft, itemName, requiredSkill)
		if type(craft) ~= "string" or craft == "" then return end
		local itemName = itemName or ((P.learnables and P.learnables.blacksmithing or {})[craft]) or ("Plans: " .. craft)
		local key = RecipeNameKey(craft)
		local candidate = candidates[key] or {craft=craft, item=itemName}
		candidate.skill = candidate.skill or requiredSkill
		candidate.item = itemName
		candidates[key] = candidate
	end
	for craft, learnable in pairs((P.learnables and P.learnables.blacksmithing) or {}) do
		local requirement
		for _, step in ipairs((P.routes and P.routes.blacksmithing) or {}) do
			if step[4] == craft then requirement = step[1]; break end
		end
		addCandidate(craft, learnable, requirement)
	end
	for _, item in ipairs(P.blacksmithingLearnables or {}) do
		addCandidate(item.craft, item.item, item.skill)
	end
	for _, item in ipairs(scanItems or {}) do
		if type(item.name) == "string" and item.name:lower():match("^plans:%s*") then
			local craft = item.name:gsub("^[Pp]lans:%s*", "")
			addCandidate(craft, item.name)
		end
	end
	local rows = {
		{isHeader=true,title=GOLD .. "Blacksmithing Holy Grail · unlearned plans|r",kind="checker-header"},
	}
	local ordered = {}
	for _, candidate in pairs(candidates) do ordered[#ordered + 1] = candidate end
	table.sort(ordered, function(a,b) return a.craft < b.craft end)
	for _, candidate in ipairs(ordered) do
		local recipe = LiveRecipeForCraft("blacksmithing", candidate.craft)
		local armorsmithOnly = candidate.craft:lower():find("imperial plate", 1, true) ~= nil
		if not armorsmithOnly and not CharacterKnownLearned("blacksmithing", candidate.craft, recipe) then
			local scanned = FindScannedItem(candidate.item, scanItems)
			local learnCost = LearnableCost("blacksmithing", candidate.craft, recipe)
			local requirement = candidate.skill and ("Blacksmithing skill " .. candidate.skill .. "+") or "Blacksmithing skill requirement not recorded"
			local price = scanned and ("AH " .. Money(scanned.price)) or "No AH listing in latest scan"
			local sourceNote = P.guideSourceNotes and P.guideSourceNotes[candidate.craft]
			local learnableCost = learnCost and (SimpleLearnSource(learnCost) .. ": " .. Money(learnCost.price)) or nil
			local source = learnableCost or sourceNote or "Learning source not recorded in saved guide"
			rows[#rows + 1] = {title=WHITE .. candidate.craft .. " · " .. candidate.item .. "|r",
				detail=requirement .. " · " .. price .. " · " .. source,
				kind="checker",itemID=scanned and scanned.itemID}
		end
	end
	if #rows == 2 then
		rows[#rows + 1] = {title=GREEN .. "No unlearned Blacksmithing plans found in the saved catalog or current scan.|r",kind="info"}
	end
	return rows
end

local function WeaponsmithQuestRows(scanItems, scanByID, smeltIndex)
	local P = _G.WarRoomProfessionPlan or {}
	local recipeRows, aggregateCost, aggregateKnown = {}, 0, true
	for _, questItem in ipairs(P.weaponsmithQuest or {}) do
		local recipe = LiveRecipeForCraft("blacksmithing", questItem.craft)
		local learnCost, learnedState = LearnableCost("blacksmithing", questItem.craft, recipe)
		local status, learningDetail
		if learnedState == "Learned" then
			status = GREEN .. "Learned|r"
		else
			local learnPrice = learnCost and SafeNumber(learnCost.price)
			status = RED .. "Not Learned|r"
			if learnPrice then
				aggregateCost = aggregateCost + learnPrice
				learningDetail = SimpleLearnSource(learnCost) .. ": " .. Money(learnPrice)
			else
				learningDetail = "learning price unknown"
				aggregateKnown = false
			end
		end
		if recipe and #(recipe.reagents or {}) > 0 then
			local craftCount = math.ceil(questItem.count / math.max(1, SafeNumber(recipe.outputQuantity) or 1))
			for _, reagent in ipairs(recipe.reagents) do
				local reagentName = reagent.name or "Required reagent"
				for _, id in ipairs(reagent.itemIDs or {}) do
					local scanned = scanByID[id]
					local info = not scanned and ItemInfo(id) or nil
					if scanned and scanned.name then reagentName = scanned.name; break end
					if info and info.name then reagentName = info.name; break end
				end
				local quantity = (SafeNumber(reagent.count) or 1) * craftCount
				local quote = QuoteMaterial(reagentName, quantity, scanItems, scanByID, smeltIndex, {})
				if quote then aggregateCost = aggregateCost + quote.cost
				else aggregateKnown = false end
			end
		elseif not recipe then
			aggregateKnown = false
		else
			aggregateKnown = false
		end
		recipeRows[#recipeRows+1] = {title=WHITE .. questItem.count .. " × " .. questItem.craft .. " - " .. status .. "|r",
			detail=learningDetail,kind="checker"}
	end
	local total = aggregateKnown and Money(aggregateCost) or
		(aggregateCost > 0 and (Money(aggregateCost) .. " + unpriced") or "incomplete")
	local rows = {
		{isHeader=true,title=GOLD .. "Weaponsmith prep · estimated total: " .. total .. "|r",kind="checker-header"},
		{title=WHITE .. "Quest: " .. (P.weaponsmithQuestSource or "source not recorded") .. "|r",kind="info"},
		{title=WHITE .. "Turn in|r",detail="4 × Moonsteel Broadsword · 4 × Massive Iron Axe · 2 × Heavy Mithril Axe · 2 × Big Black Mace",
			kind="info",detailFontSize=11},
	}
	for _, row in ipairs(recipeRows) do rows[#rows+1] = row end
	return rows
end

local function ProfessionMaterialRows(professionKey)
	local P = _G.WarRoomProfessionPlan or {}
	local warRoomDB = _G.WarRoomDB or {}
	local views = type(warRoomDB.professionPlanViews) == "table" and warRoomDB.professionPlanViews or {}
	local view = views[professionKey] or "remaining"
	if view == "holygrail" and professionKey == "blacksmithing" then
		local scanItems = {}
		for _, item in ipairs(db.items or {}) do if item.source == "scan" then scanItems[#scanItems + 1] = item end end
		return BlacksmithingHolyGrailRows(scanItems)
	end
	local display = PROFESSION_DISPLAY[professionKey] or professionKey:gsub("^%l", string.upper)
	local current, cap, rank = LiveProfessionSkill(professionKey)
	local targetSkill = (P.targets and P.targets[professionKey]) or 150
	local scanItems = {}
	for _, item in ipairs(db.items or {}) do
		if item.source == "scan" then scanItems[#scanItems + 1] = item end
	end
	local smeltIndex, scanByID = BuildSmeltRecipeIndex(scanItems)
	C.materialInventoryContext = {smeltIndex=smeltIndex, scanByID=scanByID,
		professionKey=professionKey, characterKey=ProfessionCharacterKey()}
	local materialStock, materialFamilies, bankMaterialsIncluded = BuildMaterialInventory(smeltIndex, scanByID)
	C.lastMaterialInventorySignature = MaterialInventorySignature(materialStock, bankMaterialsIncluded, professionKey, materialFamilies)
	local rows = {
		{isHeader=true,title=GOLD .. display .. " - 1 - " .. targetSkill ..
			(professionKey == "blacksmithing" and " - Weaponsmith path" or "") .. "|r",kind="checker-header"},
		{isHeader=true,title=GREY .. string.format("Character skill : %d / %d",current,cap) .. "|r",kind="checker-header"},
	}
	local route = P.routes and P.routes[professionKey]
	local gathering = P.gathering and P.gathering[professionKey]
	if gathering then
		for _, segment in ipairs(gathering) do
			local low, high, focus, zones = segment[1], segment[2], segment[3], segment[4]
			local complete = current >= high
			local active = current >= low and current < high
			local isHistory = view == "completed" and complete
			local shouldShow = isHistory or (view ~= "completed" and not complete)
			local tint = complete and GREY or (active and GOLD or WHITE)
			local status = isHistory and "Completed" or (active and "Current segment" or "Next segment")
			if shouldShow then
				rows[#rows+1] = {title=tint .. low .. "–" .. high .. " · " .. status .. "|r",
					detail=focus .. " · " .. zones .. " · Gathering route; no AH material cost",kind="checker-header"}
			end
		end
		if professionKey == "mining" and view == "remaining" then
			for _, row in ipairs(MiningSmeltRows(scanItems)) do rows[#rows+1] = row end
		end
		if view == "completed" then
			rows[#rows+1] = {isHeader=true,title=GREEN .. string.format("Completed history · gathering progress %d/150",math.min(current,150)) .. "|r",kind="checker-header"}
		else
			rows[#rows+1] = {isHeader=true,title=GREEN .. string.format("Remaining · progress %d/150 · gathering has no fixed AH material total",math.min(current,150)) .. "|r",kind="checker-header"}
		end
		return rows
	end
	if not route then
		rows[#rows+1] = {title=GOLD .. "No 1–150 craft route in the source plan|r",detail=professionKey == "blacksmithing" and P.blacksmithingNote or "No static route is available for this profession.",kind="info"}
		return rows
	end
	if current <= 0 then
		rows[#rows+1] = {title=RED .. "No live profession skill found|r",detail="Open this character's profession and refresh. The plan does not use another character's saved skill.",kind="info"}
	end
	local totalCost, totalKnown = 0, true
	local totalCrafts = 0
	local chargedLearnables = {}
	local nextRequired
	for index, step in ipairs(route) do
		if current < step[2] then nextRequired = index; break end
	end
	for index, step in ipairs(route) do
		local low, high, plannedCrafts, craftName, approximate, materials, color = step[1], step[2], step[3], step[4], step[5], step[6], step[7]
		local countLow = tonumber(step[8]) or low
		local done = current >= high
		local active = current >= low and current < high
		local isNext = index == nextRequired
		local isHistory = view == "completed" and done
		local shouldShow = (view == "completed" and done) or (view ~= "completed" and not done)
		local remaining
		if done then remaining = isHistory and plannedCrafts or 0
		elseif active and P.craftScaling and P.craftScaling[professionKey] then
			local span = math.max(1, high - countLow)
			remaining = math.max(0, math.min(plannedCrafts, math.ceil(plannedCrafts * (high - current) / span)))
		elseif active then remaining = math.max(0, math.min(plannedCrafts, high - current))
		else remaining = plannedCrafts end
		local recipe = LiveRecipeForCraft(professionKey, craftName)
		local learnCost, learnedState, learnableName = LearnableCost(professionKey, craftName, recipe)
		local learnPrice = nil
		if learnedState ~= "Learned" and learnableName then
			local learnItem = FindScannedItem(learnableName, scanItems)
			if learnItem then learnPrice = SafeNumber(learnItem.price) end
		end
		local recipeCost
		if done or learnedState == "Learned" then recipeCost = 0
		elseif learnCost and learnPrice then recipeCost = math.min(learnCost.price, learnPrice)
		else recipeCost = (learnCost and learnCost.price) or learnPrice end
		local learningAlreadyCharged = false
		local learnKey = Normalize(learnableName or craftName)
		if not done and learnedState ~= "Learned" and recipeCost ~= nil then
			if chargedLearnables[learnKey] then recipeCost, learningAlreadyCharged = 0, true
			else chargedLearnables[learnKey] = true end
		end
		local segmentCost, segmentKnown, detailParts = recipeCost or 0, true, {}
		if not done and learnedState ~= "Learned" and not recipeCost then segmentKnown = false end
		local displayLearnable = learnableName or craftName
		local learnLine
		if learnedState == "Learned" then
			learnLine = GREEN .. "Learned - " .. displayLearnable .. "|r"
		elseif learningAlreadyCharged then
			learnLine = RED .. "Not Learned - " .. displayLearnable .. " - cost counted above|r"
		elseif learnPrice and (not learnCost or learnPrice <= learnCost.price) then
			learnLine = RED .. "Not Learned - " .. displayLearnable .. " - AH: " .. Money(learnPrice) .. "|r"
		elseif learnCost then
			learnLine = RED .. "Not Learned - " .. displayLearnable .. " - " .. SimpleLearnSource(learnCost) ..
				": " .. Money(learnCost.price) .. "|r"
		else
			learnLine = RED .. "Not Learned - " .. displayLearnable .. " - learning price unknown|r"
		end
		local computedMaterials = {}
		local hasLiveReagents = recipe and #(recipe.reagents or {}) > 0
		if hasLiveReagents then
			for _, reagent in ipairs(recipe.reagents or {}) do
				local best
				for _, id in ipairs(reagent.itemIDs or {}) do
					local item
					for _, candidate in ipairs(scanItems) do if candidate.itemID == id then item=candidate; break end end
					if item and (not best or (item.price or math.huge) < (best.price or math.huge)) then best=item end
				end
				local info = reagent.name or "Required reagent"
				computedMaterials[#computedMaterials+1] = {name=info,count=reagent.count or 1,item=best}
			end
		else
			for _, material in ipairs(materials) do
				local quantity = plannedCrafts > 0 and math.floor((material[2] * remaining / plannedCrafts) + 0.5) or 0
				computedMaterials[#computedMaterials+1] = {name=material[1],count=quantity,total=true}
			end
		end
		local materialText = {}
		if #computedMaterials == 0 and professionKey == "blacksmithing" and index >= 18 and
			(not recipe or #(recipe.reagents or {}) == 0) then
			segmentKnown = false
			detailParts[#detailParts+1] = "Recipe materials not scanned"
		end
		for _, material in ipairs(computedMaterials) do
			local item = material.item or FindScannedItem(material.name, scanItems)
			local count = material.total and material.count or material.count * remaining
			if count > 0 then
				local quoteName = item and item.name or material.name
				local quote = QuoteMaterial(quoteName, count, scanItems, scanByID, smeltIndex, {})
				if quote then
					local components = {}
					for name, quantity in pairs(quote.components or {}) do components[#components+1] = {name=name,count=quantity} end
					table.sort(components, function(a,b) return a.name < b.name end)
					if #components == 0 then
						segmentKnown = false
						materialText[#materialText+1] = material.name .. " ×" .. count .. " · price unavailable"
					else
						for _, component in ipairs(components) do
							local needed, owned = component.count, 0
						if view == "remaining" and not done then
							needed, owned = UseOwnedMaterials(materialStock, materialFamilies, component.name, component.count)
						end
						if needed > 0 then
							local componentItem = FindScannedItem(component.name, scanItems)
						local unit = componentItem and SafeNumber(componentItem.price)
							local ownedNote = owned > 0 and (" (" .. owned .. " owned" .. (bankMaterialsIncluded and ", bank counted" or "") .. ")") or ""
						if unit then
							segmentCost = segmentCost + unit * needed
							materialText[#materialText+1] = string.format("%s ×%d%s - %s",
								component.name, needed, ownedNote, Money(unit * needed))
						else
							segmentKnown = false
							materialText[#materialText+1] = component.name .. " ×" .. needed .. ownedNote .. " · price unavailable"
						end
						end
					end
					end
				else
					segmentKnown = false
					materialText[#materialText+1] = material.name .. " ×" .. count .. " · price unavailable"
				end
			end
		end
		local titleTint = done and GREY or ((active or isNext) and GOLD or WHITE)
		local costText = segmentKnown and Money(segmentCost) or (Money(segmentCost) .. "+ unpriced")
		local title
		if isHistory then
			title = string.format("%sCompleted · %d–%d · %s · %d crafts|r",
				titleTint,low,high,craftName,plannedCrafts)
		else
			title = string.format("%s%d–%d · %s · %d/%d crafts remaining · %s left|r",
				titleTint,low,high,craftName,remaining,plannedCrafts,costText)
		end
		local detailPartsWithLearn = {learnLine}
		for _, part in ipairs(detailParts) do detailPartsWithLearn[#detailPartsWithLearn+1] = part end
		if not isHistory then
			for _, part in ipairs(materialText) do detailPartsWithLearn[#detailPartsWithLearn+1] = part end
		end
		local detail = table.concat(detailPartsWithLearn, "\n")
		if shouldShow then
			rows[#rows+1] = {title=title,detail=detail,kind="checker",itemID=recipe and recipe.outputItemID,
				icon=recipe and ItemInfo(recipe.outputItemID) and ItemInfo(recipe.outputItemID).texture,
				checkerSourceTab="profmet",cost=segmentKnown and segmentCost or nil,recipe=recipe,segmentIndex=index,
				segmentLow=low,segmentHigh=high,isHistory=isHistory}
		end
		local craftCount = remaining
		if not done then
			totalCrafts = totalCrafts + craftCount
			totalCost = totalCost + segmentCost
			if not segmentKnown or (learnedState ~= "Learned" and not recipeCost) then totalKnown = false end
		end
	end
	if view == "remaining" and professionKey == "blacksmithing" then
		for _, row in ipairs(WeaponsmithQuestRows(scanItems, scanByID, smeltIndex)) do rows[#rows+1] = row end
	end
	if view == "completed" then
		for _, entry in ipairs((P.historyEntries and P.historyEntries[professionKey]) or {}) do
			if current >= (tonumber(entry.high) or math.huge) then
				local recipe = LiveRecipeForCraft(professionKey, entry.craft)
				local _, learnedState, learnableName = LearnableCost(professionKey, entry.craft, recipe)
				local learnLabel = learnedState == "Learned" and ("Learned · " .. (learnableName or entry.craft)) or
					("Learn status not verified · " .. (learnableName or entry.craft))
				rows[#rows+1] = {title=GREY .. "Completed · " .. entry.low .. "–" .. entry.high .. " · " ..
					entry.craft .. " · " .. entry.crafts .. " crafts|r",
					detail=learnLabel,kind="checker-header",segmentLow=entry.low,segmentHigh=entry.high,isHistory=true}
			end
		end
	end
	if view == "remaining" and P.guideTotals and P.guideTotals[professionKey] then
		local guideCosts, guideKnown = 0, true
		local guideParts = {}
		for _, material in ipairs(P.guideTotals[professionKey]) do
			local item = FindScannedItem(material[1], scanItems)
			if item and SafeNumber(item.price) then
				local cost = item.price * material[2]
				guideCosts = guideCosts + cost
				guideParts[#guideParts+1] = string.format("%s ×%d @ %s = %s",material[1],material[2],Money(item.price),Money(cost))
			else
				guideKnown = false
				guideParts[#guideParts+1] = material[1] .. " ×" .. material[2] .. " · no AH price"
			end
		end
		rows[#rows+1] = {title=GOLD .. "Guide-reported full-route minimum materials · not allocated by segment|r",
			detail=table.concat(guideParts," · ") .. " · " .. (guideKnown and Money(guideCosts) or (Money(guideCosts).." + unpriced")) ..
			" · " .. (P.guideTotalNote or "Quantities are full-route source totals, not skill-adjusted."),kind="checker-header"}
	end
	local professionTraining = P.trainingCosts and P.trainingCosts[professionKey] or {}
	if view == "remaining" and current <= 0 and cap <= 0 and professionTraining.Apprentice then
		totalCost = totalCost + professionTraining.Apprentice
	end
	local trainings = P.rankTargets and P.rankTargets[professionKey]
	if not trainings and targetSkill >= 150 then trainings = P.training end
	for _, training in ipairs(view == "remaining" and (trainings or {}) or {}) do
		if cap < training.cap and training.cap <= targetSkill then
			local trainingCost, trainingName
			for key, record in pairs(db.trainerCosts or {}) do
				local name = type(record)=="table" and record.name or key
				if RecipeNameKey(name)==RecipeNameKey(training.name) then
					trainingCost = type(record)=="table" and SafeNumber(record.price) or SafeNumber(record)
					trainingName = type(record)=="table" and (record.trainer or record.sourceName)
					break
				end
			end
			if not trainingCost then
				trainingCost = SafeNumber(professionTraining[training.name])
				if trainingCost then trainingName = "Timesaver guide fee" end
			end
			if trainingCost then totalCost = totalCost + trainingCost
			else totalKnown = false end
		end
	end
	if view == "remaining" then
		local totalLabel = totalKnown and Money(totalCost) or (Money(totalCost) .. " + unpriced")
		local summary = {isHeader=true,title=GREEN .. string.format("Remaining to %d = %d Crafts, estimated total: %s",targetSkill,totalCrafts,totalLabel) .. "|r",kind="checker-header"}
		table.insert(rows, math.min(2, #rows + 1), summary)
	end
	return rows
end

-- WarRoom embeds this analyzer and reuses its saved Checker data, while rendering rows
-- in WarRoom's existing scroll region.
function C:WarRoomRows(tab, professionKey)
	if tab == "profmet" then return ProfessionMaterialRows(professionKey or "blacksmithing") end
	local sourceTab = ({bsprofit="plans", ahvendor="reference", writs="writs", crates="crates"})[tab]
	if not sourceTab then return {} end
	local entries = VisibleList(self, sourceTab)
	local function Cost(entry)
		if sourceTab == "writs" then return SafeNumber(entry.completeCost) end
		if sourceTab == "crates" then return SafeNumber(entry.combinedCost) end
		if sourceTab == "plans" then return entry.planProfit and SafeNumber(entry.planProfit.totalCost) end
		return SafeNumber(entry.price)
	end
	local money
	if type(_G.GetMoney) == "function" then
		local ok, value = pcall(_G.GetMoney)
		if ok then money = SafeNumber(value) end
	end
	table.sort(entries, function(a, b)
		local ac, bc = Cost(a) or math.huge, Cost(b) or math.huge
		if sourceTab == "crates" or sourceTab == "writs" then
			local ar = SafeNumber(a.favorReward or a.reputationReward)
			local br = SafeNumber(b.favorReward or b.reputationReward)
			if ar and br and ar ~= br then return ar > br end
			if ar and not br then return true end
			if br and not ar then return false end
		end
		if (money ~= nil and ((ac <= money) ~= (bc <= money))) then return ac <= money end
		if ac ~= bc then return ac < bc end
		return tostring(a.name or a.itemID or "") < tostring(b.name or b.itemID or "")
	end)
	local rows, affordable, unaffordable = {}, {}, {}
	if sourceTab == "writs" then
		-- Source: data/Deliverables/Writ Info 2.jpeg and Writ Info 3.jpeg.
		rows[#rows + 1] = { isHeader = true, title = GOLD .. "Base turn-in rewards · reputation (not character XP)|r" }
		rows[#rows + 1] = { isHeader = true, title = "|cff80cfffArtisan  300 rep/order · up to 6g|r" }
		rows[#rows + 1] = { isHeader = true, title = "|cff80cfffExpert  225 rep/order · up to 2g 50s|r" }
		rows[#rows + 1] = { isHeader = true, title = "|cff80cfffJourneyman  175 rep/order · up to 1g|r" }
		rows[#rows + 1] = { isHeader = true, title = GREY .. "AH orders: cheapest combined cost first; generic item name doesn't identify tier|r" }
		rows[#rows + 1] = { isHeader = true, title = GREY .. "Regular writ favor: not specified in source|r" }
		rows[#rows + 1] = { isHeader = true, title = GREEN .. "Special Deliveries  4,000 rep + 30 favor · one-time|r" }
		rows[#rows + 1] = { isHeader = true, title = GREEN .. "You're Hired!  3,000 rep + 25 favor · one-time|r" }
		rows[#rows + 1] = { isHeader = true, title = GREEN .. "Shipping Label  2,000 rep + 50 favor · one-time|r" }
	elseif sourceTab == "crates" then
		rows[#rows + 1] = { isHeader = true, title = GOLD .. "Favor reward order · best reward first, cheapest total breaks ties|r" }
		rows[#rows + 1] = { isHeader = true, title = GREY .. "Blue/Elite crate rewards unconfirmed; Performance Bonus may double favor.|r" }
	end
	for _, entry in ipairs(entries) do
		if money == nil or (Cost(entry) or math.huge) <= money then
			affordable[#affordable + 1] = entry
		else unaffordable[#unaffordable + 1] = entry end
	end
	local function appendSection(label, color, values)
		if #values == 0 then return end
		rows[#rows + 1] = { isHeader = true, title = color .. label .. "|r", detail = "", kind = "checker-header" }
		for _, entry in ipairs(values) do
			local itemID = entry.itemID or (entry.planProfit and entry.planProfit.output) or
				(entry.writ and entry.writ.itemID) or (entry.crate and entry.crate.itemID) or
				(entry.target and entry.target.itemID) or (entry.material and entry.material.itemID)
			local meta = itemID and ItemInfo(itemID) or nil
			local displayName = (meta and meta.name) or entry.name or
				(entry.writ and entry.writ.name) or (entry.crate and entry.crate.name) or "Auction analysis"
			local itemLink = itemID and ItemLink({ itemID = itemID, name = displayName }) or displayName
			local cost = Cost(entry)
			local title = itemLink .. (cost and ("  " .. GREEN .. Money(cost) .. "|r") or "")
			local detail
			if sourceTab == "writs" then
				local target = entry.target
				local targetName = target and ItemLink(target) or tostring(entry.requested or "item")
				local itemCost = entry.targetCost and Money(entry.targetCost) or "unknown"
				detail = targetName .. " ×" .. tostring(entry.quantity or 1) .. " · " .. itemCost ..
					(entry.completeCost and (" · " .. ORANGE .. "Total " .. Money(entry.completeCost) .. "|r") or "")
			elseif sourceTab == "crates" then
				detail = ItemLink(entry.material) .. " ×" .. tostring(entry.optionQuantity or 0) .. " · " ..
					Money(entry.materialCost or 0) .. " · " .. ORANGE .. "Total " .. Money(entry.combinedCost or 0) .. "|r"
			elseif sourceTab == "plans" then
				local p = entry.planProfit
				detail = tostring(p.sourceType or "Craft") .. " · materials " .. Money(p.materialCost or 0) ..
					" · " .. ORANGE .. "Total " .. Money(p.totalCost or 0) .. "|r · best " .. tostring(p.bestRoute or "?")
			else
				detail = RowText(sourceTab, entry)
				-- the title already names and links this item; remove its redundant leading link.
				if type(detail) == "string" then detail = detail:gsub("^.-%s%s", "", 1) end
			end
			local reward = SafeNumber(entry.rewardAmount or entry.reputationReward or entry.writPointReward or entry.favorReward)
			if reward and (sourceTab == "writs" or sourceTab == "crates") then
				local label = entry.rewardType == "reputation" and " rep" or " favor"
				local tint = entry.rewardType == "reputation" and "|cff80cfff" or GREEN
				detail = detail .. "  " .. tint .. tostring(reward) .. label .. "|r"
			end
			if sourceTab == "crates" then
				detail = detail .. "  " .. (entry.favorReward and GREEN .. tostring(entry.qualityLabel) .. "|r" or RED .. tostring(entry.qualityLabel or "Favor unconfirmed") .. "|r")
			elseif sourceTab == "writs" and entry.goldReward then
				detail = detail .. "  " .. GOLD .. "up to " .. Money(entry.goldReward) .. "|r"
			end
			rows[#rows + 1] = { title = title, detail = detail, kind = "checker",
				itemID = itemID, icon = meta and meta.texture, link = meta and meta.link, checkerEntry = entry,
				checkerSourceTab = sourceTab, cost = cost }
		end
	end
	if money ~= nil then
		appendSection("Affordable", "|cff90ee90", affordable)
		appendSection("Not enough money", RED, unaffordable)
	else
		appendSection("Items", "|cff90ee90", entries)
	end
	return rows
end

function C:WarRoomDetail(tab, entry)
	return EntryDetail(tab, entry)
end
function C:WarRoomImportedCount()
	local n = 0
	for _, item in pairs(db.items or {}) do
		if item.source == "scan" or item.source == "auctionator" then n = n + 1 end
	end
	return n
end
function C:WarRoomLastScan()
	return db.lastScan
end

function C:Refresh()
	if not self.frame then return end
	local tab = self.activeTab or "writs"
	local rows = VisibleList(self, tab)
	local title = ({writs="Craftsman's Writs", plans="BS Profit · AH plans + vendor/trainer crafts",
		vendor="Below Vendor · AH ≤" .. LimitText(db.settings.dealLimit), reference="AH → Vendor · min " .. Money(db.settings.dealMin) .. " · max " .. LimitText(db.settings.dealLimit) .. " · profit >" .. Money(db.settings.dealMinProfit),
		flips="Vendor → AH · AH ≤" .. LimitText(db.settings.dealLimit) .. " · net after 5% fee",
		crates="Waylaid Crates · combined min " .. Money(db.settings.dealMin) .. " · max " .. LimitText(db.settings.dealLimit)})[tab] or tab
	self.frame.status:SetText("AH: " .. self:ScanStatus() .. " · plan max " .. LimitText(db.settings.planLimit))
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
		{key="writs", text="Writs"}, {key="plans", text="BS Profit"},
		{key="vendor", text="< Vendor"}, {key="reference", text="AH → Vendor"},
		{key="flips", text="Vendor → AH"}, {key="crates", text="Crates"},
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
	note:SetText("/checker scan · native in-addon AH browse; Auctionator import is optional")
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
	if sub == "scan" or sub == "refresh" then
		C:StartScan()
	elseif sub == "auctionator" or sub == "import" then
		C:ImportAuctionatorPrices(false)
	elseif sub == "writs" then
		C:Toggle("writs")
	elseif sub == "plans" then
		C:Toggle("plans")
	elseif sub == "vendor" or sub == "bargains" then
		C:Toggle("vendor")
	elseif sub == "flips" then
		C:Toggle("flips")
	elseif sub == "crates" or sub == "waylaid" then
		C:Toggle("crates")
	elseif sub == "deals" or sub == "cheap" or sub == "low" then
		C:Toggle("reference")
	elseif sub == "limit" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.writLimit = value; Print("combined writ + item max set to " .. LimitText(value)); C:Refresh() end
	elseif sub == "plancap" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.planLimit = value; Print("plan maximum set to " .. LimitText(value)); C:Refresh() end
	elseif sub == "dealmin" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.dealMin = value; Print("AH-to-vendor minimum set to " .. Money(value)); C:Refresh() end
	elseif sub == "dealcap" and args[2] then
		local value = ParseCopper(args[2])
		if value then db.settings.dealLimit = value; Print("AH maximum set to " .. LimitText(value)); C:Refresh() end
	elseif sub == "status" then
		Print(C:ScanStatus())
	else
		C:Toggle()
		Print("/checker scan · status · auctionator (optional import) · writs · plans · bargains · deals · flips · crates · limit <money> · plancap <money> · dealmin <money> · dealcap <money>")
	end
end

SLASH_CHECKER1 = "/checker"
SLASH_CHECKER2 = "/check"
SlashCmdList = SlashCmdList or {}
SlashCmdList.CHECKER = Command

local events = CreateFrame("Frame", "CheckerEvents")
local tradeScanQueued = false
local function QueueTradeSkillScan()
	if tradeScanQueued then return end
	tradeScanQueued = true
	local function run()
		tradeScanQueued = false
		C:ScanBlacksmithRecipes() -- legacy API name; captures whichever trade skill is open
	end
	if _G.C_Timer and type(_G.C_Timer.After) == "function" then _G.C_Timer.After(0.35, run) else run() end
end

local auctionatorUpdateRegistered = false

function C:BeginAuctionatorScan()
	self.auctionatorScanRunning = true
	self.auctionatorScanStartedAt = time and time() or 0
	self.auctionatorScanCompletedAt = nil
	if self.Refresh then self:Refresh() end
	if _G.WarRoom and _G.WarRoom.Refresh then _G.WarRoom:Refresh() end
end

local function FinishAuctionatorImport(scanCompleted)
	if not C.auctionatorImportPending then return false end
	local wasScanning = C.auctionatorScanRunning
	C.auctionatorScanRunning = false
	if scanCompleted or wasScanning then C.auctionatorScanCompletedAt = time and time() or 0 end
	local enabled = not _G.WarRoomDB or _G.WarRoomDB.autoCheckerImport ~= false
	C.auctionatorImportPending = false
	C.auctionatorImportQueued = false
	if not enabled then return false end
	local imported = C:ImportAuctionatorPrices(true)
	if type(imported) == "number" and imported > 0 then C.auctionatorInitialImportComplete = true end
	-- ImportAuctionatorPrices refreshes Checker and, when integrated, WarRoom itself;
	-- refresh once more when no numeric rows were available so the finished state is visible.
	if _G.WarRoom and _G.WarRoom.Refresh then _G.WarRoom:Refresh() end
	return imported
end

local function QueueAuctionatorImport(scanCompleted)
	-- Import the already-processed realm database immediately. Only a scan-complete signal
	-- (or a previously observed scan start) changes scan completion time; ordinary DB updates
	-- refresh imported prices without pretending a full scan just finished.
	C.auctionatorImportPending = true
	FinishAuctionatorImport(scanCompleted and true or false)
end

local auctionatorDatabaseImportQueued = false
local function QueueAuctionatorDatabaseImport()
	if C.auctionatorScanRunning or auctionatorDatabaseImportQueued then return end
	auctionatorDatabaseImportQueued = true
	local function ImportWhenSettled()
		auctionatorDatabaseImportQueued = false
		if not C.auctionatorScanRunning then QueueAuctionatorImport(false) end
	end
	if _G.C_Timer and type(_G.C_Timer.After) == "function" then
		_G.C_Timer.After(0.4, ImportWhenSettled)
	else
		ImportWhenSettled()
	end
end

local function PlainAuctionatorMessage(message)
	if type(message) ~= "string" then return "" end
	return string.lower(message:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function IsAuctionatorStartedMessage(message)
	local plain = PlainAuctionatorMessage(message)
	return plain:find("starting a full scan", 1, true) ~= nil or
		plain:find("starting full scan", 1, true) ~= nil
end

local function IsAuctionatorFinishedMessage(message)
	local plain = PlainAuctionatorMessage(message)
	return plain:match("auctionator:%s*finished processing%s+[%d,]+%s+items?%s*%.?$") ~= nil
end

local function HookAuctionatorFinishedChat()
	if C.auctionatorChatHooked then return true end
	local chatFrame = _G.DEFAULT_CHAT_FRAME
	if type(chatFrame) ~= "table" or type(chatFrame.AddMessage) ~= "function" or
		type(_G.hooksecurefunc) ~= "function" then return false end
	local ok = pcall(_G.hooksecurefunc, chatFrame, "AddMessage", function(_, message)
		if IsAuctionatorStartedMessage(message) then
			C:BeginAuctionatorScan()
		elseif IsAuctionatorFinishedMessage(message) then
			-- Mark the actual processing completion even when automatic imports are off.
			C.auctionatorScanRunning = false
			C.auctionatorScanCompletedAt = time and time() or 0
			C.auctionatorImportPending = true
			if not _G.WarRoomDB or _G.WarRoomDB.autoCheckerImport ~= false then
				FinishAuctionatorImport()
			else
				C.auctionatorImportPending = false
				if C.Refresh then C:Refresh() end
				if _G.WarRoom and _G.WarRoom.Refresh then _G.WarRoom:Refresh() end
			end
		end
	end)
	if ok then C.auctionatorChatHooked = true end
	return ok
end

local function SetupAuctionatorBridge()
	HookAuctionatorFinishedChat()
	local auctionator = _G.Auctionator
	local api = type(auctionator) == "table" and auctionator.API and auctionator.API.v1
	if not auctionatorUpdateRegistered and type(api) == "table" and
		type(api.RegisterForDBUpdate) == "function" then
		local ok = pcall(api.RegisterForDBUpdate, ADDON or "Checker", function()
			C.auctionatorDatabaseChanged = true
			-- Searches and incremental updates can change stored prices without a full scan.
			-- Import those snapshots too, but defer while Auctionator is actively scanning.
			QueueAuctionatorDatabaseImport()
		end)
		auctionatorUpdateRegistered = ok
	end
	-- Database changes refresh prices unless a full scan is running; scan completion imports
	-- the final snapshot and stamps the completed scan separately from the import timestamp.
	local eventBus = type(auctionator) == "table" and auctionator.EventBus
	local fullEvents = {}
	local fullScanEvents = auctionator and auctionator.FullScan and auctionator.FullScan.Events
	local incrementalEvents = auctionator and auctionator.IncrementalScan and auctionator.IncrementalScan.Events
	if type(fullScanEvents) == "table" and type(fullScanEvents.ScanComplete) == "string" then
		fullEvents[#fullEvents + 1] = fullScanEvents.ScanComplete
	end
	if type(incrementalEvents) == "table" and type(incrementalEvents.ScanComplete) == "string" then
		fullEvents[#fullEvents + 1] = incrementalEvents.ScanComplete
	end
	if not C.auctionatorFullScanListener and type(eventBus) == "table" and
		type(eventBus.Register) == "function" and #fullEvents > 0 then
		C.auctionatorFullScanListener = { ReceiveEvent = function()
			local enabled = not _G.WarRoomDB or _G.WarRoomDB.autoCheckerImport ~= false
			if enabled then QueueAuctionatorImport(true) end
		end }
		pcall(eventBus.Register, eventBus, C.auctionatorFullScanListener, fullEvents)
	end
	-- Initial import picks up the existing realm snapshot without asking Auctionator
	-- to scan, but obeys the same opt-out and avoids repeating a successful import.
	local enabled = not _G.WarRoomDB or _G.WarRoomDB.autoCheckerImport ~= false
	if enabled and not C.auctionatorInitialImportComplete then
		local imported = C:ImportAuctionatorPrices(true)
		if type(imported) == "number" and imported > 0 then C.auctionatorInitialImportComplete = true end
	end
end

local function QueueAuctionatorBridge()
	if _G.C_Timer and type(_G.C_Timer.After) == "function" then
		_G.C_Timer.After(0.5, SetupAuctionatorBridge)
	else
		SetupAuctionatorBridge()
	end
end

local function CurrentMaterialInventorySignature()
	local context = C.materialInventoryContext
	if type(context) ~= "table" or context.characterKey ~= ProfessionCharacterKey() then return nil end
	local profession = ((_G.WarRoomDB or {}).planningSubtabs or {}).ah or "blacksmithing"
	if profession ~= context.professionKey then return nil end
	local stock, family, bankIncluded = BuildMaterialInventory(context.smeltIndex, context.scanByID)
	return MaterialInventorySignature(stock, bankIncluded, profession, family)
end

local materialRefreshQueued = false
local function QueueMaterialRefresh()
	if not EMBEDDED or materialRefreshQueued then return end
	local warRoomDB = _G.WarRoomDB or {}
	if warRoomDB.tab ~= "ah" or warRoomDB.checkerTab ~= "profmet" then return end
	materialRefreshQueued = true
	local function RefreshMaterials()
		materialRefreshQueued = false
		local okSignature, signature = pcall(CurrentMaterialInventorySignature)
		if not okSignature or signature == C.lastMaterialInventorySignature then return end
		local warRoom = _G.WarRoom
		if warRoom and type(warRoom.RefreshProfMatsInventory) == "function" then
			pcall(warRoom.RefreshProfMatsInventory, warRoom)
		end
	end
	if _G.C_Timer and type(_G.C_Timer.After) == "function" then
		_G.C_Timer.After(0.4, RefreshMaterials)
	else
		RefreshMaterials()
	end
end

for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "GET_ITEM_INFO_RECEIVED",
	"MERCHANT_SHOW", "MERCHANT_UPDATE", "TRAINER_SHOW", "TRAINER_UPDATE",
	"TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
	"BAG_UPDATE", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
	"PLAYERBANKSLOTS_CHANGED", "AUCTION_HOUSE_CLOSED" }) do
	pcall(function() events:RegisterEvent(event) end)
end

events:SetScript("OnEvent", function(_, event, arg1, arg2)
	if event == "BAG_UPDATE" or event == "BAG_UPDATE_DELAYED" or
		event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED" or
		event == "PLAYERBANKSLOTS_CHANGED" then
		QueueMaterialRefresh()
		return
	elseif event == "AUCTION_HOUSE_CLOSED" then
		if C.auctionatorImportPending then
			C.auctionatorDatabaseChanged = false
			FinishAuctionatorImport()
		end
		return
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		C:ItemInfoReceived(arg1, arg2)
		return
	elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
		C:CaptureMerchant(event == "MERCHANT_UPDATE")
		return
	elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
		C:CaptureTrainer(event == "TRAINER_UPDATE")
		return
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or
		event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
		QueueTradeSkillScan()
		return
	end
	if event == "ADDON_LOADED" and arg1 == ADDON then
		db = DefaultDB()
		C:IndexSavedItems()
		C:IndexSavedRecipes()
		if type(db.items) == "table" and #db.items > 0 then
			C.writRows, C.planRows, C.vendorRows, C.lowPriceRows, C.vendorFlipRows, C.crateRows = BuildIndexes(db.items)
		end
		if not EMBEDDED then C:BuildUI() end
	elseif event == "ADDON_LOADED" and arg1 == "Auctionator" then
		-- Auctionator is intentionally optional. Use /checker auctionator for a one-off
		-- secondary import; the in-addon browse scan is the default price source.
	elseif event == "PLAYER_LOGIN" then
		if not EMBEDDED then Print("ready · /checker to open · scan the AH in-addon; Auctionator import is optional") end
	end
end)
