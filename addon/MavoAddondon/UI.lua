-- WarRoom / UI.lua — the panel: tab strip, row list, action bar.
-- Everything here is created with plain API calls and pcall-guarded on refresh,
-- so one bad string can never leave a blank frame on screen.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local Data = _G.WarRoomData

-- Defaults only: the panel resizes (see Layout) and remembers its own width.
local ROW_HEIGHT = 42
-- Side tab strip: icon buttons OUTSIDE the left border, the tab's name in a black
-- box beside the icon (the character-pane pattern).
local TAB_SIZE = 40
-- Room for the name box above each icon, so the strip breathes when the panel is tall
-- enough and closes up gracefully when it is not (the name then overlaps the icon's
-- top edge instead of colliding with the icon above it).
local TAB_STEP = 46
local TAB_STEP_MAX = 64
local TAB_X = -22
local LABEL_HEIGHT = 22
local LABEL_GAP = 2

local GOLD = "|cffffd200"
local WHITE = "|cffffffff"
local GREY = "|cffb8b8b8"
local GREEN = "|cff20ff20"
local RED = "|cffff4040"
local BRAND = "|cffff4040M|r|cffffffffA|r|cff20ff20D|r"

-- Defaults mirror Core.lua: the trading and planning tabs are visible on fresh profiles.
local DEFAULT_TABS = { ah = true, shopping = true, fishing = true, profs = true, money = true, hunt = true }

local TABS = {
	{ key = "level", label = "Level", icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ key = "next", label = "Next", icon = "Interface\\Icons\\Ability_Hunter_SwiftStrike" },
	{ key = "gear", label = "Gear", icon = "Interface\\Icons\\INV_Chest_Plate01" },
	{ key = "ah", label = "Auction", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
	{ key = "shopping", label = "Shopping", icon = "Interface\\Icons\\INV_Misc_Bag_08" },
	{ key = "fishing", label = "Fishing", icon = "Interface\\Icons\\INV_Misc_Fish_02" },
	{ key = "profs", label = "Professions", icon = "Interface\\Icons\\Trade_BlackSmithing" },
	{ key = "money", label = "Levelling/Gold", icon = "Interface\\Icons\\INV_Misc_Coin_01" },
	{ key = "hunt", label = "Hunt History", icon = "Interface\\Icons\\INV_Misc_Bone_06" },
}

local frame, rows, tabs, statusText, headerText, characterText, classChoice, specChoice
local classMenu, specMenu, hintText, tabLabel, selected, scanTimeText
local CHECKER_TABS = {
	{ key = "bsprofit", label = "BS Profit" },
	{ key = "ahvendor", label = "AH → Vendor" },
	{ key = "profmet", label = "Prof Mats" },
	{ key = "writs", label = "Writs" },
	{ key = "crates", label = "Crates" },
}
local scrollFrame, scrollBar, resizeGrip
local filterChips, fishingSubtabs, fishingSubtabBackdrop
local planningSubtabs, planningSubtabBackdrop, profMatsSubtabs
local huntZoneTabs, huntAreaTabs, huntSubtabBackdrop
local PLANNING_SUBTABS = {
	profs = {
		{ id = "skills", label = "Skill Plan" },
		{ id = "roadmap", label = "Level 35 Roadmap" },
		{ id = "legacy", label = "Legacy Points" },
	},
	ah = {
		{ id = "blacksmithing", label = "Blacksmithing" },
		{ id = "engineering", label = "Engineering" },
		{ id = "tailoring", label = "Tailoring" },
		{ id = "enchanting", label = "Enchanting" },
		{ id = "alchemy", label = "Alchemy" },
		{ id = "leatherworking", label = "Leatherworking" },
		{ id = "mining", label = "Mining" },
		{ id = "herbalism", label = "Herbalism" },
		{ id = "skinning", label = "Skinning" },
	},
	money = {
		{ id = "farms", label = "Gold Farms" },
		{ id = "routes", label = "Trunk Routes" },
		{ id = "milestones", label = "Milestones" },
		{ id = "perks", label = "Perks" },
	},
}

-- A FontString created without a template has NO font on the Midnight client and
-- SetText() then raises "Font not set". Always give the template, then force a
-- font object as a second attempt, then SetFont as a third. All guarded.
local FONT_TEMPLATE = "GameFontNormalSmall"

local function FontString(parent, name, template, size, flags)
	template = template or FONT_TEMPLATE
	local created
	local ok = pcall(function()
		created = parent:CreateFontString(name, "OVERLAY", template)
	end)
	if not ok or not created then
		created = parent:CreateFontString(name, "OVERLAY")
	end
	pcall(function()
		local fontObject = _G[template]
		if created.SetFontObject and type(fontObject) == "table" then
			created:SetFontObject(fontObject)
		end
	end)
	pcall(function()
		if created.SetFont and _G.STANDARD_TEXT_FONT then
			created:SetFont(_G.STANDARD_TEXT_FONT, size or 12, flags or "OUTLINE")
		end
	end)
	return created
end

local function Tick(flag)
	return flag and GREEN .. "[x]|r " or GREY .. "[ ]|r "
end

-- ------------------------------------------------------------------ row model

-- Every row is { title, detail, key, kind }. Rows with a key are milestones and
-- can be ticked; the rest are information.
local function MilestoneRow(milestone)
	local done = WR:IsDone(milestone.key)
	local skipped = WR:IsSkipped(milestone.key)
	local badge = string.format("%sL%02d|r ", GOLD, milestone.level or 0)
	local title = Tick(done) .. badge .. (done and GREY or WHITE) .. tostring(milestone.title) .. "|r"
	if skipped then
		title = title .. GREY .. "  (skipped)|r"
	end
	return {
		title = title,
		detail = (done and GREY or WHITE) .. tostring(milestone.action or "") .. "|r",
		key = milestone.key,
		kind = "milestone",
		milestone = milestone,
	}
end

local function InfoRow(title, detail)
	return { title = title, detail = GREY .. tostring(detail or "") .. "|r", kind = "info" }
end

local function LevelRows()
	local list, level = {}, WR:Level() or 0
	table.insert(list, InfoRow(GOLD .. "Fastest route to 40|r",
		"tick what you have done; the Next tab keeps the order"))

	for _, milestone in ipairs(WR:Milestones()) do
		if (milestone.level or 0) >= level - 1 and (milestone.level or 0) <= 40 then
			table.insert(list, MilestoneRow(milestone))
		end
	end

	for _, tip in ipairs(Data and Data.tips or {}) do
		table.insert(list, InfoRow(GOLD .. "tip|r", tip))
	end
	return list
end

local function NextRows()
	local list = {}
	local nextMilestone = WR:NextMilestone()
	if not nextMilestone then
		table.insert(list, InfoRow(GREEN .. "Everything is done or skipped|r",
			"/wr reset starts the list over"))
		return list
	end

	table.insert(list, InfoRow(GOLD .. "Do this next|r", "one thing at a time beats a plan you never finish"))
	table.insert(list, {
		title = string.format("%sL%02d|r %s%s|r", GOLD, nextMilestone.level or 0,
			WHITE, tostring(nextMilestone.title)),
		detail = GREEN .. tostring(nextMilestone.action or "") .. "|r",
		key = nextMilestone.key,
		kind = "milestone",
		milestone = nextMilestone,
	})
	table.insert(list, InfoRow(GREY .. "where|r", tostring(nextMilestone.where)))
	table.insert(list, InfoRow(GREY .. "why|r", tostring(nextMilestone.why)))

	local shown = 0
	for _, milestone in ipairs(WR:Milestones()) do
		if milestone.key ~= nextMilestone.key and WR:IsOpen(milestone.key) then
			if shown == 0 then
				table.insert(list, InfoRow(GOLD .. "Then, in order|r", "priority order, not level order"))
			end
			shown = shown + 1
			if shown > 8 then break end
			table.insert(list, MilestoneRow(milestone))
		end
	end
	return list
end

local function GearRows()
	local list = {}
	if not Data or not Data.equipment then
		return { InfoRow(RED .. "No equipment in this build|r", "re-run scripts/build_warroom.py") }
	end
	local character = Data.character or {}
	local saved = WR:DB()
	local worn = saved.equipment or {}
	if character.scannedAt and WR.EQUIP_SLOTS then
		local scannedAt = type(_G.date) == "function" and date("%Y-%m-%d %H:%M", character.scannedAt) or tostring(character.scannedAt)
		table.insert(list, InfoRow(GOLD .. "Live equipped gear · " .. tostring(character.name or "character") .. "|r",
			"Scanned " .. scannedAt .. " · item names and item levels come from the active character."))
		for _, slot in ipairs(WR.EQUIP_SLOTS) do
			local item = worn[slot.slot]
			if item then
				local detail = item.iLevel and ("item level " .. tostring(item.iLevel)) or "item level pending"
				if item.quality then detail = detail .. " · quality " .. tostring(item.quality) end
				table.insert(list, InfoRow(GOLD .. tostring(slot.name) .. "|r " .. WHITE ..
					tostring(item.name or ("item " .. tostring(item.itemID or "?"))) .. "|r", detail))
			end
		end
	else
		table.insert(list, InfoRow(GOLD .. "Live gear not scanned yet|r", "Scan Me or relog to read this character's equipped items."))
	end
	local empty = {}
	table.insert(list, InfoRow(GOLD .. "Workbook gear reference|r", "Starting target set from " .. tostring(Data.generatedAt) .. "; not a live equipment report."))
	for _, slot in ipairs(Data.equipment) do
		if slot.empty then
			table.insert(empty, slot.label)
			table.insert(list, InfoRow(GOLD .. tostring(slot.label) .. "|r " .. RED .. "EMPTY|r",
				"an empty slot is free stats - fill it before you buy anything expensive"))
		else
			local suffix = slot.reqLevel and (" · req " .. tostring(slot.reqLevel)) or ""
			table.insert(list, InfoRow(GOLD .. tostring(slot.label) .. "|r " .. WHITE ..
				tostring(slot.item) .. "|r", "armor " .. tostring(slot.armor or "?") .. suffix))
		end
	end
	if Data.specNote then
		table.insert(list, InfoRow(GOLD .. "Spec note|r", Data.specNote))
	end
	return list
end

local function CharacterProfessions()
	local character = Data and Data.character or {}
	local live = character.professions
	if type(live) ~= "table" then
		local db = WR:DB()
		live = db.character and db.character.professions or {}
	end
	return live
end

local function ProfessionRows()
	local list = {}
	local level = WR:Level() or 0
	local character = Data and Data.character or {}
	local spec = character.spec
	local className = character.className or character.class or "class not detected"
	local talentParts = {}
	for _, talent in ipairs(character.talents or {}) do
		if talent.points ~= nil then
			talentParts[#talentParts + 1] = tostring(talent.name) .. " " .. tostring(talent.points)
		end
	end
	local talentText = #talentParts > 0 and (" · Talents: " .. table.concat(talentParts, " / ")) or " · talent points unavailable"
	table.insert(list, InfoRow(GOLD .. "Live character profile|r",
		"Level " .. tostring(level) .. " · " .. tostring(className) ..
		(spec and (" · " .. tostring(spec)) or " · specialization not detected") .. talentText ..
		". Current skill ranks are scanned from this character; workbook paths below are references."))
	local selectedTalents = {}
	for _, tree in ipairs(character.talents or {}) do
		for _, talent in ipairs(tree.selected or {}) do
			selectedTalents[#selectedTalents + 1] = tostring(talent.name) .. " " .. tostring(talent.rank)
		end
	end
	if #selectedTalents > 0 then
		table.insert(list, InfoRow(GOLD .. "Selected talents|r", table.concat(selectedTalents, " · ")))
	end
	local live = CharacterProfessions()
	local references, byName = Data and Data.professions or {}, {}
	for _, ref in ipairs(references) do byName[string.lower(tostring(ref.name or ""))] = ref end
	if #live == 0 then
		table.insert(list, InfoRow(GOLD .. "No trained professions detected|r",
			"This character is new or the client has not exposed profession data yet. Learn professions in game; Scan Me will retry."))
	else
		for _, profession in ipairs(live) do
			local current, cap = tonumber(profession.current) or 0, tonumber(profession.cap) or 0
			local reference = byName[string.lower(tostring(profession.name or ""))]
			local detail
			if cap > 0 and current >= cap then
				detail = RED .. "At current trained cap — visit a trainer before farming more skill points.|r"
			else
				detail = GREEN .. (cap > 0 and "Within current cap" or "Live skill detected") ..
					"|r · " .. GREY .. "use recipes/nodes appropriate to this rank; check the trainer for the next unlock.|r"
			end
			if reference and reference.next and reference.next ~= "" then
				detail = detail .. "  " .. GREY .. "Workbook reference (verify against current rank): " ..
					tostring(reference.next) .. "|r"
			end
			table.insert(list, { title = WHITE .. tostring(profession.name) .. "|r  " .. GREY ..
				tostring(current) .. (cap > 0 and ("/" .. tostring(cap)) or " skill") .. "|r",
				detail = detail, kind = "info" })
		end
	end

	local mining
	for _, profession in ipairs(live) do
		if string.lower(tostring(profession.name or "")) == "mining" then mining = profession end
	end
	if mining and (tonumber(mining.current) or 0) > 0 then
		for _, zone in ipairs(Data and Data.zones or {}) do
			local minLevel, maxLevel = tonumber(zone.min) or 0, tonumber(zone.max) or 0
			if zone.mining and level >= minLevel - 5 and (maxLevel == 0 or level <= maxLevel + 5) then
				table.insert(list, InfoRow(GOLD .. "Mining · " .. tostring(zone.name) .. "|r " ..
					GREY .. string.format("level %s-%s", tostring(zone.min), tostring(zone.max)) .. "|r",
					tostring(zone.mining) .. " · compare node difficulty with live Mining " .. tostring(mining.current)))
			end
		end
	end
	return list
end

local function ProfRows()
	return ProfessionRows()
end
local function MoneyRows()
	local list = {}
	local level, liveFishing = WR:Level() or 0, nil
	for _, profession in ipairs(CharacterProfessions()) do
		if string.lower(tostring(profession.name or "")) == "fishing" then liveFishing = profession end
	end
	local fishingSkill = liveFishing and (tonumber(liveFishing.current) or 0) or 0
	table.insert(list, InfoRow(GOLD .. "Trunk routes · level " .. tostring(level) .. " · Fishing " ..
		tostring(fishingSkill) .. "|r", "Only show workbook routes supported by this character's live level and Fishing rank. Prices are estimates."))
	local shown = 0
	for _, route in ipairs(Data and Data.moneyRoutes or {}) do
		local required = tonumber(route.skill) or 0
		local low, high = tostring(route.mobs or ""):match("(%d+)[%-%–](%d+)")
		low, high = tonumber(low), tonumber(high)
		local levelFits = level == 0 or not low or (level >= low - 5 and (not high or level <= high + 5))
		if liveFishing and fishingSkill >= required and levelFits then
			local detail
			if route.boxes then
				detail = GREEN .. tostring(route.boxes) .. "|r" ..
					(route.value and (" · " .. tostring(route.value) .. "/hr") or "")
			else
				detail = GREY .. "untested — read the Fishing Book here|r"
			end
			table.insert(list, {
				title = WHITE .. tostring(route.zone) .. "|r " .. GREY .. string.format("needs %s Fishing · mobs %s",
					tostring(route.skill), tostring(route.mobs)) .. "|r",
				detail = detail, kind = "info",
			})
			shown = shown + 1
		end
	end
	if shown == 0 then
		local reason = not liveFishing and "No trained Fishing profession was detected; learn it and scan again."
			or (fishingSkill < 130 and ("Current Fishing " .. tostring(fishingSkill) .. " is below the first 130-skill reference route.")
			or "No workbook route matches this character level band.")
		table.insert(list, InfoRow(GOLD .. "No currently suitable trunk route|r", reason))
	end
	for _, loot in ipairs(Data and Data.trunkLoot or {}) do
		table.insert(list, InfoRow(GOLD .. "In trunks|r " .. WHITE .. tostring(loot.item) .. "|r",
			string.format("vendor %s, auction %s — post it, do not vendor it",
				WR:Money(loot.vendor), WR:Money(loot.auction))))
	end
	return list
end

local function ActivePlanningSubtab(tabKey)
	local db = WR:DB()
	db.planningSubtabs = type(db.planningSubtabs) == "table" and db.planningSubtabs or {}
	local allowed = PLANNING_SUBTABS[tabKey] or {}
	local saved = db.planningSubtabs[tabKey]
	for _, tab in ipairs(allowed) do
		if tab.id == saved then return saved end
	end
	local default = allowed[1] and allowed[1].id or nil
	db.planningSubtabs[tabKey] = default
	return default
end

local function SkillsRows()
	return ProfessionRows()
end

local PROF_MATS_VIEWS = {
	{ id = "remaining", label = "Remaining" },
	{ id = "completed", label = "Completed" },
	{ id = "holygrail", label = "Holy Grail" },
}

local function ProfMatsProfession()
	return ActivePlanningSubtab("ah") or "blacksmithing"
end

local function ActiveProfMatsView()
	local db = WR:DB()
	db.professionPlanViews = type(db.professionPlanViews) == "table" and db.professionPlanViews or {}
	local profession = ProfMatsProfession()
	local selected = db.professionPlanViews[profession]
	for _, view in ipairs(PROF_MATS_VIEWS) do
		if view.id == selected and (view.id ~= "holygrail" or profession == "blacksmithing") then return selected end
	end
	db.professionPlanViews[profession] = "remaining"
	return "remaining"
end

function WR:SetProfMatsView(id)
	local profession = ProfMatsProfession()
	for _, view in ipairs(PROF_MATS_VIEWS) do
		if view.id == id and (id ~= "holygrail" or profession == "blacksmithing") then
			local db = self:DB()
			db.professionPlanViews = type(db.professionPlanViews) == "table" and db.professionPlanViews or {}
			db.professionPlanViews[profession] = id
			self:Refresh()
			return true
		end
	end
	return false
end

local function RoadmapRows()
	local wb = _G.WarRoomWorkbookData or {}
	local level = WR:Level() or 0
	local list = { InfoRow(GOLD .. "Workbook roadmap · character level " .. tostring(level) .. "|r",
		"Starting reference only; live skill ranks below override its old snapshot. " ..
		tostring(wb.level35Caveat or "Verify skill values in game")) }
	local live = {}
	for _, profession in ipairs(CharacterProfessions()) do
		live[string.lower(tostring(profession.name or ""))] = profession
	end
	for _, row in ipairs(wb.level35Roadmap or {}) do
		local detail = tostring(row.detail or "")
		local title = string.lower(tostring(row.title or ""))
		for name, profession in pairs(live) do
			if string.find(title, name, 1, true) then
				detail = detail .. " · Live rank: " .. tostring(profession.current or "?") ..
					(profession.cap and profession.cap > 0 and ("/" .. tostring(profession.cap)) or "") .. "."
				break
			end
		end
		table.insert(list, InfoRow(WHITE .. row.title .. "|r", detail))
	end
	return list
end

local function GoldFarmRows()
	local farms = _G.WarRoomFarmData or {}
	local level = tonumber(WR:Level()) or 0
	local class = type(WR.ClassToken) == "function" and WR:ClassToken() or "UNKNOWN"
	local spec = type(WR.SpecName) == "function" and tostring(WR:SpecName() or "") or ""
	local mode = "melee"
	if class == "HUNTER" then
		mode = "hunter"
	elseif class == "MAGE" or class == "WARLOCK" or class == "PRIEST" then
		mode = "caster"
	elseif (class == "DRUID" and string.find(spec, "Balance", 1, true)) or
		(class == "SHAMAN" and string.find(spec, "Elemental", 1, true)) then
		mode = "caster"
	elseif class == "DRUID" or class == "SHAMAN" or class == "PALADIN" then
		mode = "hybrid"
	end
	local chosen
	for _, row in ipairs(farms.rows or {}) do
		if level >= (tonumber(row.low) or 0) and level <= (tonumber(row.high) or 0) then
			chosen = row
			break
		end
	end
	local xp = _G.WarRoomXP or _G.LevelXP
	local mobLow, mobHigh
	if level > 0 and xp and type(xp.ForecastLevelWindow) == "function" then
		local ok, band = pcall(xp.ForecastLevelWindow, level)
		if ok and type(band) == "table" then
			mobLow, mobHigh = tonumber(band[1]), tonumber(band[#band])
		end
	end
	local classLabel = tostring(class):lower():gsub("^%l", string.upper)
	local list = { InfoRow(GOLD .. "Level-appropriate farms · " .. classLabel .. " / " .. spec .. " · level " .. tostring(level) .. "|r",
		"Use normal mobs only. Favor targets at or below your level; +1/+2 is optional only when kills stay safe. Skip red/skull targets, elites, casters that interrupt you, and dangerous patrols. " ..
		"LevelXP sample band: " .. tostring(mobLow or "?") .. "–" .. tostring(mobHigh or "?") .. ".") }
	if not chosen then
		table.insert(list, InfoRow(GOLD .. "No matching level band|r", "No farm row covers the current level yet; use the safe-target rules above."))
		return list
	end
	local target = tostring(chosen[mode] or chosen.mobs or "normal mobs near your level")
	local goldDetail = tostring(chosen.region) .. ": " .. tostring(chosen.gold) ..
		". Class-fit targets: " .. target .. ". Nearby alternatives: " .. tostring(chosen.mobs) ..
		". Prefer normal green/yellow mobs; abandon any red/skull or elite pull."
	local xpDetail
	if level >= 60 then
		xpDetail = tostring(chosen.xp or "Level cap")
	else
		xpDetail = tostring(chosen.region) .. ": " .. target .. ". Choose the camp's normal mobs within the LevelXP window, prioritizing same-level or lower targets over +1/+2. " ..
			tostring(chosen.xp or "")
	end
	table.insert(list, InfoRow(GREEN .. "XP farm · safest character-fit option|r", xpDetail))
	table.insert(list, InfoRow(GOLD .. "Gold farm · market-sensitive option|r", goldDetail))
	local source = tostring(farms.sources and farms.sources[chosen.source] or "No source recorded")
	table.insert(list, InfoRow(GREY .. "Evidence and caveat|r", tostring(farms.sourceNote or "Validate in game") .. " Source: " .. source))
	return list
end

WR.FarmRows = GoldFarmRows

local function ProfessionLegacyRows()
	local list = {}
	local wb = _G.WarRoomWorkbookData or {}
	table.insert(list, InfoRow(GOLD .. "Legacy craft milestones|r", "one-time account points; six crafting professions only"))
	table.insert(list, InfoRow(GOLD .. "Verify baseline|r", wb.legacyBaseline or "Check current in-game points"))
	for _, milestone in ipairs(wb.legacyMilestones or {}) do
		if string.find(string.lower(milestone.title or ""), "craft", 1, true) then
			table.insert(list, InfoRow(WHITE .. milestone.title .. "|r", milestone.detail))
		end
	end
	return list
end

local function PlanningRows(tabKey)
	local subtab = ActivePlanningSubtab(tabKey)
	if tabKey == "profs" then
		if subtab == "legacy" then return ProfessionLegacyRows() end
		if subtab == "roadmap" then return RoadmapRows() end
		return SkillsRows()
	end
	if subtab == "farms" then return GoldFarmRows() end
	if subtab == "milestones" then
		local list = { InfoRow(GOLD .. "Legacy progression|r", "Workbook baseline: 2 points; confirm current account total before tracking") }
		local wb = _G.WarRoomWorkbookData or {}
		for _, row in ipairs(wb.legacyMilestones or {}) do
			table.insert(list, InfoRow(WHITE .. row.title .. "|r", row.detail))
		end
		return list
	elseif subtab == "perks" then
		local wb = _G.WarRoomWorkbookData or {}
		local list = { InfoRow(GOLD .. "Per-character perk builds|r", "earned points are account-wide; each character allocates independently") }
		for _, row in ipairs(wb.legacyPerks or {}) do
			table.insert(list, InfoRow(WHITE .. row.title .. "|r", row.detail))
		end
		table.insert(list, InfoRow(GOLD .. "Verify baseline|r", wb.legacyBaseline or "Check current in-game points"))
		return list
	end
	return MoneyRows()
end

local function AuctionRows()
	if WR.AuctionRows then
		local ok, list = pcall(WR.AuctionRows, WR)
		if ok and type(list) == "table" then
			return list
		end
		return { InfoRow(RED .. "The auction tab failed to build|r", tostring(list)) }
	end
	return { InfoRow(RED .. "Auction module missing|r", "Auction.lua did not load") }
end

local function ShoppingRows()
	if WR.ShoppingRows then
		local ok, list = pcall(WR.ShoppingRows, WR)
		if ok and type(list) == "table" then return list end
		return { InfoRow(RED .. "The shopping tab failed to build|r", tostring(list)) }
	end
	return { InfoRow(RED .. "Shopping module missing|r", "Auction.lua did not load") }
end

local function HuntHistoryRows()
	if WR.HuntHistoryRows then
		local ok, list = pcall(WR.HuntHistoryRows, WR)
		if ok and type(list) == "table" then return list end
		return { InfoRow(RED .. "Hunt History failed to build|r", tostring(list)) }
	end
	return { InfoRow(RED .. "Hunt History module missing|r", "HuntHistory.lua did not load") }
end

local function FishingRows()
	if WR.FishingRows then
		local ok, list = pcall(WR.FishingRows, WR)
		if ok and type(list) == "table" then return list end
		return { InfoRow(RED .. "The Fishing HUD failed to build|r", tostring(list)) }
	end
	return { InfoRow(RED .. "Fishing module missing|r", "Fishing.lua did not load") }
end

local BUILDERS = {
	level = LevelRows, next = NextRows, gear = GearRows,
	profs = function() return PlanningRows("profs") end,
	money = function() return PlanningRows("money") end,
	ah = AuctionRows, shopping = ShoppingRows, fishing = FishingRows, hunt = HuntHistoryRows,
}

local function RowsForTab(key)
	if key == "ah" then
		local checker = _G.WarRoomChecker
		local active = WR:DB().checkerTab or "bsprofit"
		if active == "vendorah" then active = "profmet"; WR:DB().checkerTab = active end
		if checker and checker.WarRoomRows then
			local profession = active == "profmet" and ActivePlanningSubtab("ah") or nil
			local ok, list = pcall(checker.WarRoomRows, checker, active, profession)
			if ok and type(list) == "table" and #list > 0 then return list end
		end
		local imported = checker and checker.WarRoomImportedCount and checker:WarRoomImportedCount() or 0
		if imported > 0 then
			local labels = { bsprofit = "BS Profit", ahvendor = "AH → Vendor", profmet = "Prof Mats",
				writs = "Writs", crates = "Crates" }
			return { InfoRow(GOLD .. "No " .. (labels[active] or "Checker") .. " matches|r",
				string.format("Checker has %d priced item(s), but this view has no qualifying rows yet.", imported)) }
		end
		return { InfoRow(GOLD .. "No Checker scan data yet|r",
			"Open the Auction House and click Scan AH; /checker scan also starts the in-addon browse scan") }
	end
	local builder = BUILDERS[key] or NextRows
	local ok, list = pcall(builder)
	if not ok then
		return { InfoRow(RED .. "This tab failed to build|r", tostring(list)) }
	end
	return list
end

-- ------------------------------------------------------------------ rendering

function WR:SavePanelPosition()
	if not frame or not frame.GetPoint then return end
	local ok, point, _, relPoint, x, y = pcall(function()
		return frame:GetPoint(1)
	end)
	if ok and point and x and y then
		self:DB().position = { point = point, relPoint = relPoint or point, x = x, y = y }
	end
end

function WR:ResetPanelPosition()
	self:DB().position = nil
	if frame then
		pcall(function()
			frame:ClearAllPoints()
			frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end)
	end
	self:Print("panel position reset")
end

local function PlainFontString(text)
	text = tostring(text or "")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "")
	local count, index = 0, 1
	while index <= #text do
		local byte = text:byte(index)
		if not byte or byte < 128 or byte >= 192 then count = count + 1 end
		index = index + 1
	end
	return count
end

local function EstimateLines(text, width, fontSize)
	local chars = math.max(8, math.floor((tonumber(width) or 200) / (fontSize * 0.55)))
	local lines = 0
	for segment in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
		lines = lines + math.max(1, math.ceil(PlainFontString(segment) / chars))
	end
	return math.max(1, lines)
end

local function BuildRowMetrics(self, list)
	local heights, offsets, metrics = {}, {}, {}
	local cursor, width = 0, tonumber(self.listWidth) or 280
	for index, entry in ipairs(list or {}) do
		local hasIcon = entry.icon ~= nil or entry.itemID ~= nil
		local titleWidth = math.max(70, width - (hasIcon and 44 or 8))
		local detailWidth = math.max(60, width - (hasIcon and 44 or 26))
		local detailFontSize = tonumber(entry.detailFontSize) or 14
		local titleLines = entry.isHeader and 1 or EstimateLines(entry.title, titleWidth, 16)
		local detailLines = entry.isHeader and 0 or EstimateLines(entry.detail, detailWidth, detailFontSize)
		local titleHeight = math.max(16, titleLines * 16)
		local detailHeight = detailLines * detailFontSize
		local height = math.max(ROW_HEIGHT, titleHeight + (detailLines > 0 and 4 or 0) + detailHeight + 6)
		heights[index], offsets[index] = height, cursor
		metrics[index] = { titleHeight = titleHeight, detailHeight = detailHeight,
			titleWidth = titleWidth, detailWidth = detailWidth, detailFontSize = detailFontSize }
		cursor = cursor + height
	end
	self.rowHeights, self.rowOffsets, self.rowMetrics = heights, offsets, metrics
	self.contentHeight = math.max(cursor, ROW_HEIGHT)
end

local function RenderRows(self, list, firstIndex)
	firstIndex = math.max(1, math.floor(tonumber(firstIndex) or 1))
	for rowIndex, row in ipairs(rows or {}) do
		local dataIndex = firstIndex + rowIndex - 1
		local entry = list and list[dataIndex]
		row:ClearAllPoints()
		local rowTop = self.rowOffsets and self.rowOffsets[dataIndex] or ((dataIndex - 1) * ROW_HEIGHT)
		local rowHeight = self.rowHeights and self.rowHeights[dataIndex] or ROW_HEIGHT
		local metric = self.rowMetrics and self.rowMetrics[dataIndex] or { titleHeight = 16, detailHeight = 20,
			titleWidth = math.max(80, (self.listWidth or 280) - 8), detailWidth = math.max(60, (self.listWidth or 280) - 26) }
		row:SetSize(self.listWidth or 300, rowHeight)
		row:SetPoint("TOPLEFT", WR.content, "TOPLEFT", 0, -rowTop)
		if entry then
			row.entry = entry
			row.title:SetText(entry.title or "")
			row.detail:SetText(entry.isHeader and "" or (entry.detail or ""))
			if row.title.SetWordWrap then row.title:SetWordWrap(true) end
			if row.detail.SetWordWrap then row.detail:SetWordWrap(true) end
			if row.detail.SetNonSpaceWrap then row.detail:SetNonSpaceWrap(true) end
			if entry.isHeader then
				row.title:ClearAllPoints()
					row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -1)
				row.title:SetWidth(math.max(80, (WR.listWidth or 280) - 8))
				if row.title.SetHeight then row.title:SetHeight(metric.titleHeight) end
				row.title:SetJustifyH("LEFT")
				row.detail:Hide()
				if row.icon then row.icon:Hide() end
			else
				row.detail:Show()
			end
			local icon = row.icon
			local texture = entry.icon
			if texture == nil and entry.itemID and self.ItemInfo then
				local ok, meta = pcall(function() return self:ItemInfo(entry.itemID) end)
				if ok and type(meta) == "table" and meta.texture ~= nil then
					texture = meta.texture
					entry.icon = texture
				end
			end
			local kind = type(texture)
			local hasIcon = texture ~= nil and (kind == "string" or kind == "number")
			if icon then
				if hasIcon then
					icon:SetTexture(texture)
					icon:Show()
					if icon.SetVertexColor then
						local tint = entry.iconTint
						if tint then icon:SetVertexColor(tint[1], tint[2], tint[3])
						else icon:SetVertexColor(1, 1, 1) end
					end
				else icon:Hide() end
			end
			row.title:ClearAllPoints()
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", hasIcon and 38 or 4, -1)
			if row.title.SetWidth then row.title:SetWidth(metric.titleWidth) end
			if row.title.SetHeight then row.title:SetHeight(metric.titleHeight) end
			row.detail:ClearAllPoints()
			row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", hasIcon and 38 or 20, -(metric.titleHeight + 4))
			if row.detail.SetWidth then row.detail:SetWidth(metric.detailWidth) end
			if row.detail.SetHeight then row.detail:SetHeight(math.max(16, metric.detailHeight)) end
			row:Show()
			row.title:Show()
			if entry.isHeader then row.detail:Hide() else row.detail:Show() end
		else
			row.entry = nil
			row:Hide()
			row.title:Hide()
			row.detail:Hide()
		end
	end
end

function WR:RefreshProfMatsInventory()
	if not frame or self:ActiveTab() ~= "ah" then return false end
	local db = self:DB()
	if (db.checkerTab or "bsprofit") ~= "profmet" then return false end
	if type(frame.IsShown) == "function" then
		local okShown, shown = pcall(frame.IsShown, frame)
		if okShown and not shown then return false end
	end
	local list = RowsForTab("ah")
	if type(list) ~= "table" then return false end
	self.rowCount = #list
	self.renderList = list
	BuildRowMetrics(self, list)
	self:UpdateScrollRange()
	return true
end

function WR:Refresh()
	-- A half-built panel (one stage failed) must never throw here: rebuild instead.
	if not frame or not tabs or not rows then
		self:Build(true)
		if not frame or not tabs then return end
	end
	local ok, err = pcall(function()
		local tabKey = self:ActiveTab()
		local character = self:DB().character or (Data and Data.character) or {}
		if headerText then headerText:SetText(BRAND) end
		if self.SyncRecommendationControls then self:SyncRecommendationControls() end
		local list = RowsForTab(tabKey)
		if type(list) ~= "table" then list = {} end

		self:StyleTabs(tabKey)
		if self.SyncFilters then self:SyncFilters() end
		if self.SyncFishingSubtabs then self:SyncFishingSubtabs() end
		if self.SyncPlanningSubtabs then self:SyncPlanningSubtabs() end
		if self.SyncHuntTabs then self:SyncHuntTabs() end

		self.rowCount = #list
		self.renderList = list
		BuildRowMetrics(self, list)
		RenderRows(self, list, 1)

		-- the bar is context aware: milestones on the plan tabs, auction on the ah tab
		local ah = tabKey == "ah"
		local fishing = tabKey == "fishing"
		local hunt = tabKey == "hunt"
		local labels = ah and { "BS Profit", "AH → Vendor", "Prof Mats", "Writs", "Crates" }
			or fishing and { "Refresh", "Alerts", "New Session", "Goal +", "Help" }
			or hunt and { "Refresh", "", "", "", "Help" }
			or { "Done", "Skip", "Next", "Reset", "Help" }
		for index, label in ipairs(labels) do
			local button = _G["WarRoomBar" .. index]
			if button and button.SetText then
				local checkerSelected = WR:DB().checkerTab or "bsprofit"
				local checkerColor = checkerSelected == CHECKER_TABS[index].key and GOLD or WHITE
				button:SetText((ah and checkerColor or "") .. label .. "|r")
				if hunt and label == "" then
					button:Hide()
				elseif hunt then
					button:Show()
					button:SetScript("OnClick", function()
						if index == 1 then WR:Refresh() else WR:Help() end
					end)
				elseif ah then
					button:Show()
					local checkerTab = CHECKER_TABS[index].key
					button:SetScript("OnClick", function()
						WR:DB().checkerTab = checkerTab
						WR:Refresh()
					end)
				else
					button:Show()
					button:SetScript("OnClick", function() WR:BarAction(index) end)
				end
			end
		end

		self:UpdateScrollRange()

		local done, total = self:Progress()
		if statusText then
			if ah then
				local checker = _G.WarRoomChecker
				local count = checker and checker.WarRoomImportedCount and checker:WarRoomImportedCount() or 0
				if hintText then hintText:SetText(GOLD .. tostring(count) .. (count == 1 and " priced item|r" or " priced items|r")) end
				local scan = checker and checker.WarRoomLastScan and checker:WarRoomLastScan()
				local function Clock(at)
					if type(at) ~= "number" or at <= 0 then return "unknown time" end
					if type(_G.date) == "function" then
						local okClock, value = pcall(_G.date, "%H:%M", at)
						if okClock and value then return value end
					end
					return tostring(at)
				end
				if self:ScanRunning() then
					statusText:SetText(GOLD .. "Checker browse scan in progress|r")
					if scanTimeText then scanTimeText:SetText(self:ScanStatus()) end
				elseif scan and scan.at and scan.source == "checker" then
					statusText:SetText(GREY .. "Checker scan · " .. tostring(scan.items or count) .. " items|r")
					if scanTimeText then scanTimeText:SetText("Updated " .. Clock(scan.at) .. " · " .. self:ScanStatus()) end
				elseif scan and scan.at and scan.source == "auctionator" then
					statusText:SetText(GREY .. "Optional Auctionator import · " .. tostring(scan.items or count) .. " items|r")
					if scanTimeText then scanTimeText:SetText("Imported " .. Clock(scan.at) .. " · run Checker scan for live browse data") end
				else
					statusText:SetText(GREY .. "No Checker scan yet|r")
					if scanTimeText then scanTimeText:SetText("Open the AH and click Scan AH; it can take a while") end
				end
			elseif hunt and self.HuntZones then
				if scanTimeText then scanTimeText:SetText("") end
				local zones = self:HuntZones()
				statusText:SetText(GOLD .. tostring(#zones) .. ( #zones == 1 and " zone recorded|r" or " zones recorded|r"))
			elseif fishing and self.EnsureFishingSession then
				if scanTimeText then scanTimeText:SetText("") end
				local f, session = self:EnsureFishingSession()
				statusText:SetText(string.format("%s%d/%d catches|r · %d casts",
					GOLD, session.catches or 0, f.goals.catches or 0, session.casts or 0))
			else
				if scanTimeText then scanTimeText:SetText("") end
				statusText:SetText(string.format("%s%d/%d done|r · %s%s|r",
					GOLD, done, total, GREY, Data and Data.generatedAt or "?"))
			end
		end
		if hintText then
			if ah then
				-- imported-count footer is set above
			elseif fishing then
				hintText:SetText(GREY .. "left-click a lure to select · right-click to use · session history is saved|r")
			elseif hunt then
				hintText:SetText(GREY .. "choose zone, then place · hover a loot row for its full item tooltip|r")
			else
				hintText:SetText(GREY .. "click = done · right-click = skip|r")
			end
		end
	end)
	if not ok then
		WR:Print("|cffff4040render failed:|r " .. tostring(err))
	end
end

-- The panel frame, or nil when it has not been built (or failed to build).
function WR:Panel()
	return frame
end

function WR:SetTab(key)
	self:DB().tab = key
	self:Refresh()
end

function WR:RowClicked(row, button)
	if not row or not row.entry or row.entry.isHeader then return end
	local entry = row.entry
	if entry.key then
		if button == "RightButton" then
			self:MarkSkipped(entry.key)
			self:Print("skipped: " .. tostring(entry.milestone and entry.milestone.title))
		else
			local nowDone = self:MarkDone(entry.key)
			self:Print((nowDone and "done: " or "reopened: ") ..
				tostring(entry.milestone and entry.milestone.title))
		end
		self:Refresh()
		return
	end
	if entry.kind == "fishing-rod" and self.EquipFishingRod then
		self:EquipFishingRod(entry)
		return
	end
	if entry.kind == "fishing-gear" and self.EquipFishingGear then
		self:EquipFishingGear(entry)
		return
	end
	if entry.kind == "fishing-lure-best" then
		if button == "RightButton" then
			if self.UseFishingLure then self:UseFishingLure(entry) end
		else
			if self.ChooseFishingLure then self:ChooseFishingLure(nil) end
		end
		return
	end
	if entry.kind == "fishing-lure" then
		if button == "RightButton" then
			if self.UseFishingLure then self:UseFishingLure(entry) end
		else
			if self.ChooseFishingLure then self:ChooseFishingLure(entry.itemID) end
		end
		return
	end
	if entry.kind == "checker" then
		if entry.link and _G.GameTooltip and GameTooltip.SetHyperlink then
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetHyperlink, GameTooltip, entry.link)
			if entry.detail then GameTooltip:AddLine(entry.detail, 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end
		return
	end
	if entry.kind == "auction" and entry.itemID then
		self.selected = entry.itemID
		if self.PreparePost then
			self:PreparePost(entry.itemID)
		end
		return
	end
	-- shopping rows: say what it is and how to get it, no posting
	if entry.kind == "shopping" and entry.itemID then
		local name, link = GetItemInfo and GetItemInfo(entry.itemID) or nil
		self:Print(GOLD .. tostring(name or ("item:" .. tostring(entry.itemID))) .. "|r " ..
			GREY .. tostring(entry.detail) .. "|r")
		if link and _G.DEFAULT_CHAT_FRAME then
			self:Config("search the auction for: " .. tostring(link))
		end
		return
	end
	self:Print(entry.title)
	self:Config(entry.detail)
end

function WR:ActionDone()
	local next = self:NextMilestone()
	if not next then
		self:Print("nothing open to mark")
		return
	end
	self:MarkDone(next.key)
	self:Print("done: " .. tostring(next.title))
	self:Refresh()
end

function WR:ActionSkip()
	local next = self:NextMilestone()
	if not next then
		self:Print("nothing open to skip")
		return
	end
	self:MarkSkipped(next.key)
	self:Print("skipped: " .. tostring(next.title))
	self:Refresh()
end

function WR:ActionReset()
	self:Reset()
	self:Print("milestones reset")
	self:Refresh()
end

function WR:BarAction(index)
	if self:GetTab() == "fishing" and self.FishingBarAction then
		self:FishingBarAction(index)
		return
	end
	if self:GetTab() == "ah" then
		local tab = CHECKER_TABS[index]
		if tab then self:DB().checkerTab = tab.key end
		self:Refresh()
		return
	end
	if index == 1 then
		self:ActionDone()
	elseif index == 2 then
		self:ActionSkip()
	elseif index == 3 then
		self:ChatNext()
	elseif index == 4 then
		self:ActionReset()
	else
		self:Help()
	end
end

-- ------------------------------------------------------------------ build

-- The panel is resizable: widen it and rows get more room for text, heighten it
-- and more rows fit before scrolling. Size lives in WarRoomDB.size.
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 740, 700
local MIN_WIDTH, MIN_HEIGHT = 520, 380
local MAX_WIDTH, MAX_HEIGHT = 1100, 950
local MAX_ROWS = 40
local TAB_TOP = -48

local function MakeButton(name, parent, width, height, label, size)
	size = size or 13
	local button = CreateFrame("Button", name, parent)
	button:SetSize(width, height)
	button.label = FontString(button, tostring(name) .. "Label", "GameFontNormalSmall", size)
	button.label:SetPoint("CENTER", button, "CENTER", 0, -1)
	if button.label.SetWidth then button.label:SetWidth(width - 4) end
	if button.label.SetWordWrap then button.label:SetWordWrap(false) end
	button.label:SetText(label or "")
	button.SetText = function(self, text) self.label:SetText(text) end
	button:SetNormalTexture("Interface\\Buttons\\UI-Panel-Button-Up")
	button:SetPushedTexture("Interface\\Buttons\\UI-Panel-Button-Down")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
	-- UI-Panel-Button-Up is a 256x64 sheet with the button face in the top part;
	-- stretched without texcoords the face lands above the label — that is why the
	-- text looked like it had fallen out of the button.
	local function FixCoords(getter)
		if not button[getter] then return end
		local ok, texture = pcall(function() return button[getter](button) end)
		if ok and texture and texture.SetTexCoord then
			pcall(function() texture:SetTexCoord(0, 0.625, 0, 0.6875) end)
		end
	end
	FixCoords("GetNormalTexture")
	FixCoords("GetPushedTexture")
	FixCoords("GetHighlightTexture")
	if button.label.SetTextHeight then button.label:SetTextHeight(size) end
	return button
end

-- The active tab keeps its name in a black box beside its icon; hovering any other
-- icon shows that tab's name in the same box. Everything sits OUTSIDE the frame.
local function ShowTabName(tab)
	if not tabLabel then return end
	pcall(function()
		if not tab or not tab.button then
			tabLabel:Hide()
			return
		end
		local label = GOLD .. tostring(tab.label or "") .. "|r"
		if tabLabel.text then tabLabel.text:SetText(label) end
		-- the box hugs the text: no 120 px block for a 50 px word
		local textWidth = 60
		if tabLabel.text and tabLabel.text.GetStringWidth then
			local ok, measured = pcall(function() return tabLabel.text:GetStringWidth() end)
			if ok and type(measured) == "number" and measured > 0 then textWidth = measured end
		end
		tabLabel:SetSize(textWidth + 14, LABEL_HEIGHT)
		tabLabel:ClearAllPoints()
		-- Above the icon, centred, with a small gap — and if the strip is too tight for
		-- that (small panel), the box slides down onto the icon's top edge instead of
		-- landing on the icon above. It is drawn above the icons, so the text stays
		-- readable either way.
		local gap = (WR.tabStep or TAB_STEP) - TAB_SIZE
		local push = math.max(0, (LABEL_HEIGHT + LABEL_GAP) - gap)
		tabLabel:SetPoint("BOTTOM", tab.button, "TOP", 0, LABEL_GAP - push)
		tabLabel:Show()
	end)
end

-- Selected icon is full brightness with a gold edge, the rest are dimmed.
function WR:StyleTabs(key)
	key = key or self:ActiveTab()
	-- Vertical rhythm: use the panel height so a tall window gives the icons room for
	-- their name boxes, and a short one never pushes the strip off the bottom.
	local enabledCount = 0
	for _, tab in ipairs(tabs or {}) do
		if self:TabEnabled(tab.key) then enabledCount = enabledCount + 1 end
	end
	local step = TAB_STEP
	if frame and enabledCount > 1 then
		local height = frame:GetHeight() or 700
		local available = height - math.abs(TAB_TOP) - TAB_SIZE - 10
		step = available / (enabledCount - 1)
		if step > TAB_STEP_MAX then step = TAB_STEP_MAX end
		if step < TAB_STEP then step = TAB_STEP end
	end
	self.tabStep = step

	local chosen, slot = nil, 0
	for _, tab in ipairs(tabs or {}) do
		if tab.button then
			local enabled = self:TabEnabled(tab.key)
			if enabled then
				-- stack the ENABLED tabs from the top, not the tab's fixed index:
				-- with only Auction on, it belongs directly under the header.
				slot = slot + 1
				pcall(function()
					tab.button:ClearAllPoints()
					tab.button:SetPoint("TOPLEFT", frame, "TOPLEFT", TAB_X,
						TAB_TOP - ((slot - 1) * step))
				end)
				tab.button:Show()
			else
				tab.button:Hide()
			end
			local active = enabled and tab.key == key
			if active then chosen = tab end
			local icon = tab.button.icon
			if icon and icon.SetVertexColor then
				local shade = active and 1 or 0.4
				icon:SetVertexColor(shade, shade, shade)
			end
			local border = tab.button.border
			if border then
				if active then border:Show() else border:Hide() end
			end
		end
	end
	ShowTabName(chosen)
end

-- Where the panel sits: the saved drag position, else the middle of the screen.
function WR:ApplyPanelPosition()
	if not frame then return end
	local saved = self:DB().position
	pcall(function()
		frame:ClearAllPoints()
		if type(saved) == "table" and saved.x and saved.y then
			frame:SetPoint(saved.point or "TOPLEFT", UIParent, saved.relPoint or saved.point or "TOPLEFT",
				saved.x, saved.y)
		else
			frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end
	end)
end

-- ------------------------------------------------------------------ size

local function Clamp(value, low, high)
	value = tonumber(value) or low
	if value < low then return low end
	if value > high then return high end
	return value
end

function WR:CurrentSize()
	local saved = self:DB().size
	local width, height = DEFAULT_WIDTH, DEFAULT_HEIGHT
	if type(saved) == "table" then
		if type(saved.w) == "number" then width = saved.w end
		if type(saved.h) == "number" then height = saved.h end
	end
	return Clamp(width, MIN_WIDTH, MAX_WIDTH), Clamp(height, MIN_HEIGHT, MAX_HEIGHT)
end

function WR:SavePanelSize()
	if not frame then return end
	local ok, width, height = pcall(function() return frame:GetWidth(), frame:GetHeight() end)
	if not ok or type(width) ~= "number" or type(height) ~= "number" then return end
	self:DB().size = { w = math.floor(width + 0.5), h = math.floor(height + 0.5) }
end

function WR:ResetPanelSize()
	self:DB().size = nil
	self:ApplySize()
	self:Print("panel size back to default")
end

function WR:ApplySize()
	if not frame then return end
	local width, height = self:CurrentSize()
	pcall(function()
		frame:SetSize(width, height)
		if frame.SetMinResize then frame:SetMinResize(MIN_WIDTH, MIN_HEIGHT) end
		if frame.SetMaxResize then frame:SetMaxResize(MAX_WIDTH, MAX_HEIGHT) end
	end)
	self:Layout()
end

-- How tall the filter strip is right now. Zero everywhere except the Shopping tab, so
-- every other tab keeps the full window for its list.
function WR:ShopFilterBarHeight()
	if not filterChips or not filterChips.quality then return 0 end
	if self:ActiveTab() ~= "shopping" then return 0 end
	return self.filterBarHeight or 0
end

function WR:FishingSubtabBarHeight()
	if self:ActiveTab() ~= "fishing" or not fishingSubtabs then return 0 end
	return self.fishingSubtabHeight or 0
end

function WR:HuntTabBarHeight()
	if self:ActiveTab() ~= "hunt" or not huntSubtabBackdrop then return 0 end
	return self.huntTabHeight or 0
end

function WR:HuntTabLayout()
	if not huntZoneTabs or not huntAreaTabs then return end
	local listWidth = self.listWidth or 620
	local gap, buttonHeight = 4, 18
	local function place(group, y, indent)
		local visible = 0
		for _, button in ipairs(group) do if button:IsShown() then visible = visible + 1 end end
		local usable = math.max(160, listWidth - indent - 8)
		local perRow = math.max(1, math.floor((usable + gap) / (90 + gap)))
		local width = math.floor((usable - (perRow - 1) * gap) / perRow)
		for index, button in ipairs(group) do
			if button:IsShown() then
				local visibleIndex = 0
				for prior = 1, index do if group[prior]:IsShown() then visibleIndex = visibleIndex + 1 end end
				local row = math.floor((visibleIndex - 1) / perRow)
				local column = (visibleIndex - 1) % perRow
				button:SetSize(width, buttonHeight)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + indent + column * (width + gap), -(y + row * 21))
			end
		end
		return visible > 0 and math.ceil(visible / perRow) or 0
	end
	local zones = place(huntZoneTabs, 44, 74)
	local areaY = 44 + zones * 21 + 18
	local areas = place(huntAreaTabs, areaY, 74)
	if self.huntZoneCaption then
		self.huntZoneCaption:ClearAllPoints()
		self.huntZoneCaption:SetPoint("TOPLEFT", frame, "TOPLEFT", 21, -46)
		if zones > 0 and self:ActiveTab() == "hunt" then self.huntZoneCaption:Show() else self.huntZoneCaption:Hide() end
	end
	if self.huntAreaCaption then
		self.huntAreaCaption:ClearAllPoints()
		self.huntAreaCaption:SetPoint("TOPLEFT", frame, "TOPLEFT", 21, -areaY - 2)
		if areas > 0 and self:ActiveTab() == "hunt" then self.huntAreaCaption:Show() else self.huntAreaCaption:Hide() end
	end
	self.huntTabHeight = (zones + areas) > 0 and (12 + (zones + areas) * 21 + 18) or 0
	if huntSubtabBackdrop then
		if self:ActiveTab() == "hunt" and self.huntTabHeight > 0 then
			huntSubtabBackdrop:ClearAllPoints()
			huntSubtabBackdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -40)
			huntSubtabBackdrop:SetSize(listWidth + 8, self.huntTabHeight - 4)
			huntSubtabBackdrop:Show()
		else
			huntSubtabBackdrop:Hide()
		end
	end
end

function WR:SyncHuntTabs()
	if not huntZoneTabs or not huntAreaTabs or not self.HuntZones then return end
	local zones = self:HuntZones()
	local db = self:HuntHistoryDB()
	local areas = self:HuntAreas(db.selectedZone)
	if self.EnsureHuntButtonCapacity then
		self:EnsureHuntButtonCapacity(huntZoneTabs, "WarRoomHuntZoneTab", "zone", #zones)
		self:EnsureHuntButtonCapacity(huntAreaTabs, "WarRoomHuntAreaTab", "area", #areas)
	end
	local function sync(group, values, setter)
		for index, button in ipairs(group) do
			local entry = values[index]
			if entry then
				button.value = entry.name
				button:SetText(entry.name .. " · " .. tostring(entry.kills))
				button:Show()
				local active = entry.name == (setter == "zone" and db.selectedZone or db.selectedArea)
				if button.label and button.label.SetTextColor then
					if active then button.label:SetTextColor(1, 0.82, 0)
					else button.label:SetTextColor(0.85, 0.85, 0.85) end
				end
			else
				button.value = nil
				button:Hide()
			end
		end
	end
	sync(huntZoneTabs, zones, "zone")
	sync(huntAreaTabs, areas, "area")
	self:HuntTabLayout()
	if self.Layout then self:Layout() end
end

function WR:PlanningSubtabBarHeight()
	local key = self:ActiveTab()
	local auctionMats = key == "ah" and (self:DB().checkerTab or "bsprofit") == "profmet"
	if (key ~= "profs" and key ~= "money" and not auctionMats) or not planningSubtabs then return 0 end
	return (self.planningSubtabHeight or 0) + (self.profMatsSubtabHeight or 0)
end

function WR:SetPlanningSubtab(tabKey, id)
	for _, tab in ipairs(PLANNING_SUBTABS[tabKey] or {}) do
		if tab.id == id then
			local db = self:DB()
			db.planningSubtabs = type(db.planningSubtabs) == "table" and db.planningSubtabs or {}
			db.planningSubtabs[tabKey] = id
			self:Refresh()
			return true
		end
	end
	return false
end

function WR:PlanningSubtabLayout()
	if not planningSubtabs then return end
	local key = self:ActiveTab()
	local activeTabs = PLANNING_SUBTABS[key] or {}
	local listWidth = self.listWidth or 620
	local gap, minWidth = 4, 88
	local perRow = math.max(1, math.floor((listWidth + gap) / (minWidth + gap)))
	local buttonWidth = math.floor((listWidth - ((perRow - 1) * gap)) / perRow)
	local visibleIndex = 0
	for _, button in ipairs(planningSubtabs) do
		if button.parentTab == key then
			visibleIndex = visibleIndex + 1
			local row = math.floor((visibleIndex - 1) / perRow)
			local column = (visibleIndex - 1) % perRow
			button:SetSize(buttonWidth, 18)
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + column * (buttonWidth + gap),
				-(44 + row * 21))
		end
	end
	local rowsNeeded = math.ceil(#activeTabs / perRow)
	self.planningSubtabHeight = rowsNeeded > 0 and (12 + rowsNeeded * 21) or 0
	local showProfMats = key == "ah" and (self:DB().checkerTab or "bsprofit") == "profmet"
	self.profMatsSubtabHeight = showProfMats and 25 or 0
	if showProfMats then
		local profession = ActivePlanningSubtab("ah") or "blacksmithing"
		local visibleViews = profession == "blacksmithing" and 3 or 2
		local buttonWidth, gap = 122, 6
		local totalWidth = visibleViews * buttonWidth + (visibleViews - 1) * gap
		local startX = 20 + math.max(0, math.floor((listWidth - totalWidth) / 2))
		local rowY = -(44 + rowsNeeded * 21)
		for _, button in ipairs(profMatsSubtabs or {}) do
			if button.value == "holygrail" and profession ~= "blacksmithing" then button:Hide()
			else button:Show() end
			local index = button.value == "remaining" and 0 or (button.value == "completed" and 1 or 2)
			button:SetSize(buttonWidth, 18)
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", frame, "TOPLEFT", startX + index * (buttonWidth + gap), rowY)
		end
	else
		self.profMatsSubtabHeight = 0
		for _, button in ipairs(profMatsSubtabs or {}) do button:Hide() end
	end
	if planningSubtabBackdrop then
		planningSubtabBackdrop:ClearAllPoints()
		planningSubtabBackdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -40)
		planningSubtabBackdrop:SetSize(listWidth + 8, math.max(1, self.planningSubtabHeight + self.profMatsSubtabHeight - 4))
	end
end

function WR:SyncPlanningSubtabs()
	local key = self:ActiveTab()
	local visible = key == "profs" or key == "money" or
		(key == "ah" and (self:DB().checkerTab or "bsprofit") == "profmet")
	local selectedID = ActivePlanningSubtab(key)
	for _, button in ipairs(planningSubtabs or {}) do
		local inTab = button.parentTab == key
		if visible and inTab then button:Show() else button:Hide() end
		local active = visible and inTab and button.value == selectedID
		if button.label and button.label.SetTextColor then
			if active then button.label:SetTextColor(1, 0.82, 0)
			else button.label:SetTextColor(0.78, 0.78, 0.78) end
		end
		button.active = active
	end
	local showProfMats = visible and key == "ah" and (self:DB().checkerTab or "bsprofit") == "profmet"
	local selectedView = showProfMats and ActiveProfMatsView() or nil
	local profession = showProfMats and ProfMatsProfession() or nil
	for _, button in ipairs(profMatsSubtabs or {}) do
		local shown = showProfMats and (button.value ~= "holygrail" or profession == "blacksmithing")
		if shown then button:Show() else button:Hide() end
		local active = shown and button.value == selectedView
		if button.label and button.label.SetTextColor then
			if active then button.label:SetTextColor(1, 0.82, 0)
			else button.label:SetTextColor(0.78, 0.78, 0.78) end
		end
		button.active = active
	end
	if planningSubtabBackdrop then
		if visible then planningSubtabBackdrop:Show() else planningSubtabBackdrop:Hide() end
	end
	if self.Layout then self:Layout() end
end

function WR:FishingSubtabLayout()
	if not fishingSubtabs or #fishingSubtabs == 0 then return end
	local listWidth = self.listWidth or 620
	local gap, minWidth = 4, 88
	local perRow = math.max(1, math.floor((listWidth + gap) / (minWidth + gap)))
	local buttonWidth = math.floor((listWidth - ((perRow - 1) * gap)) / perRow)
	local rows = math.ceil(#fishingSubtabs / perRow)
	for index, button in ipairs(fishingSubtabs) do
		local row = math.floor((index - 1) / perRow)
		local column = (index - 1) % perRow
		button:SetSize(buttonWidth, 18)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + column * (buttonWidth + gap),
			-(44 + row * 21))
	end
	self.fishingSubtabHeight = 12 + (rows * 21)
	if fishingSubtabBackdrop then
		fishingSubtabBackdrop:ClearAllPoints()
		fishingSubtabBackdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -40)
		fishingSubtabBackdrop:SetSize(listWidth + 8, self.fishingSubtabHeight - 4)
	end
end

function WR:SyncFishingSubtabs()
	local visible = self:ActiveTab() == "fishing"
	for _, button in ipairs(fishingSubtabs or {}) do
		if visible then button:Show() else button:Hide() end
		local active = button.value == (self.ActiveFishingSubtab and self:ActiveFishingSubtab() or "hud")
		if button.label and button.label.SetTextColor then
			if active then button.label:SetTextColor(1, 0.82, 0)
			else button.label:SetTextColor(0.78, 0.78, 0.78) end
		end
		button.active = active
	end
	if fishingSubtabBackdrop then
		if visible then fishingSubtabBackdrop:Show() else fishingSubtabBackdrop:Hide() end
	end
	if self.Layout then self:Layout() end
end

-- Lay the chips out from the panel's width: qualities in one row, categories wrapped
-- into as many rows as the width needs. Called on build and on every resize.
function WR:ShopFilterLayout()
	if not filterChips or not filterChips.quality then return end
	local listWidth = self.listWidth or 620
	local gap = 4
	local captionWidth = 46 -- "SHOW" / "TYPE" down the left edge
	local usableWidth = math.max(200, listWidth - captionWidth)
	local qualities = filterChips.quality
	local categories = filterChips.category
	local qWidth = math.floor((usableWidth - ((#qualities - 1) * gap)) / math.max(#qualities, 1))
	qWidth = Clamp(qWidth, 40, 120)
	-- 64 is the narrowest a category label ("Shoulder", "Uncommon") is comfortable in
	local perRow = math.max(1, math.floor((usableWidth + gap) / (64 + gap)))
	local cWidth = Clamp(math.floor((usableWidth - ((perRow - 1) * gap)) / perRow), 40, 78)
	for index, button in ipairs(qualities) do
		if button.SetSize then button:SetSize(qWidth, 17) end
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + captionWidth + ((index - 1) * (qWidth + gap)), -45)
	end
	local rows = math.ceil(#categories / perRow)
	for index, button in ipairs(categories) do
		local row = math.floor((index - 1) / perRow)
		local column = (index - 1) % perRow
		if button.SetSize then button:SetSize(cWidth, 17) end
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", frame, "TOPLEFT",
			20 + captionWidth + (column * (cWidth + gap)), -(66 + (row * 19)))
	end
	self.filterPerRow = perRow
	self.filterBarHeight = 22 + 21 + (rows * 19)

	if filterChips.backdrop then
		filterChips.backdrop:ClearAllPoints()
		filterChips.backdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -40)
		filterChips.backdrop:SetSize(listWidth + 8, self.filterBarHeight - 6)
	end
	-- one caption per row, so the strip explains itself even when a chip is not lit
	local captions = filterChips.captions
	if not captions then
		captions = {}
		for index, text in ipairs({ "SHOW", "TYPE" }) do
			captions[index] = FontString(frame, "WarRoomFilterCaption" .. index,
				"GameFontNormalSmall", 11)
			captions[index]:SetText(GREY .. text .. "|r")
			captions[index]:SetJustifyH("LEFT")
			captions[index]:SetWidth(captionWidth)
			if captions[index].SetFrameLevel and captions[index].GetParent then
				-- font strings have no frame level of their own; their parent has
			end
		end
		filterChips.captions = captions
	end
	captions[1]:ClearAllPoints()
	captions[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -46)
	captions[2]:ClearAllPoints()
	captions[2]:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -67)
	-- the text is drawn with the panel, not with the chips: keep it on top of the strip
	if captions[1].SetDrawLayer then captions[1]:SetDrawLayer("OVERLAY") end
	if captions[2].SetDrawLayer then captions[2]:SetDrawLayer("OVERLAY") end
end

-- One chip per filter is lit: the one that is on. Everything else is dimmed.
function WR:SyncFilters()
	if not filterChips or not filterChips.quality then return end
	local shopping = self:ActiveTab() == "shopping"
	local show = shopping and "Show" or "Hide"
	for _, button in ipairs(filterChips.quality) do
		if button[show] then pcall(function() button[show](button) end) end
	end
	for _, button in ipairs(filterChips.category) do
		if button[show] then pcall(function() button[show](button) end) end
	end
	for _, caption in ipairs(filterChips.captions or {}) do
		if caption[show] then pcall(function() caption[show](caption) end) end
	end
	if filterChips.backdrop then
		if shopping and filterChips.backdrop.Show then filterChips.backdrop:Show()
		elseif filterChips.backdrop.Hide then filterChips.backdrop:Hide() end
	end
	local filters = self:ShopFilters()
	local function style(button, active)
		button.active = active and true or false
		if button.label and button.label.SetTextColor then
			if active then
				button.label:SetTextColor(1, 0.82, 0)
			else
				button.label:SetTextColor(0.78, 0.78, 0.78)
			end
		end
		if button.SetAlpha then button:SetAlpha(active and 1 or 0.75) end
	end
	for _, button in ipairs(filterChips.quality) do
		local on = (button.value == nil and filters.quality == nil) or
			(button.value ~= nil and button.value == filters.quality)
		style(button, on)
	end
	for _, button in ipairs(filterChips.category) do
		local on = (button.value == nil and filters.category == nil) or
			(button.value ~= nil and button.value == filters.category)
		style(button, on)
	end
	-- the strip is part of the layout, so the list has to move with it
	if self.Layout then self:Layout() end
end

-- Everything below the header is placed from the frame's current size, so a
-- resize (or a wider panel) re-flows the list and the action bar.
function WR:Layout()
	if not frame then return end
	local okW, width = pcall(function() return frame:GetWidth() end)
	local okH, height = pcall(function() return frame:GetHeight() end)
	width = okW and tonumber(width) or DEFAULT_WIDTH
	height = okH and tonumber(height) or DEFAULT_HEIGHT

	if headerText then
		pcall(function()
			headerText:SetWidth(58)
			if headerText.SetWordWrap then headerText:SetWordWrap(false) end
			if headerText.SetFont then headerText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 20, "OUTLINE") end
		end)
	end
	if characterText then
		pcall(function()
			-- Keep the complete name + both controls as a centered header group, clear of
			-- the MAD mark. Fixed control widths also prevent long labels from drifting.
			local characterWidth, groupWidth = 155, 406
			local groupLeft = math.max(76, math.floor((width - groupWidth) / 2))
			characterText:SetWidth(characterWidth)
			characterText:ClearAllPoints()
			characterText:SetPoint("TOPLEFT", frame, "TOPLEFT", groupLeft, -10)
			if characterText.SetWordWrap then characterText:SetWordWrap(false) end
			if characterText.SetFont then characterText:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "OUTLINE") end
			if classChoice and specChoice then
				classChoice:ClearAllPoints()
				classChoice:SetPoint("LEFT", characterText, "RIGHT", 6, 0)
				specChoice:ClearAllPoints()
				specChoice:SetPoint("LEFT", classChoice, "RIGHT", 5, 0)
			end
		end)
	end

	local listWidth = math.max(240, width - 92)
	WR.listWidth = listWidth
	-- the chips are measured from this width, and the list is placed under them, so they
	-- have to be laid out *before* the offset is read — otherwise a resize uses the strip
	-- height of the previous size
	if filterChips and self.ShopFilterLayout then pcall(function() self:ShopFilterLayout() end) end
	if self.FishingSubtabLayout then pcall(function() self:FishingSubtabLayout() end) end
	if self.PlanningSubtabLayout then pcall(function() self:PlanningSubtabLayout() end) end
	if self.HuntTabLayout then pcall(function() self:HuntTabLayout() end) end
	local barHeight = self:ShopFilterBarHeight()
	local fishingHeight = self.FishingSubtabBarHeight and self:FishingSubtabBarHeight() or 0
	local planningHeight = self.PlanningSubtabBarHeight and self:PlanningSubtabBarHeight() or 0
	local huntHeight = self.HuntTabBarHeight and self:HuntTabBarHeight() or 0
	local subtabHeight = math.max(fishingHeight, planningHeight, huntHeight)
	local viewHeight = math.max(120, height - 156 - barHeight - subtabHeight)
	WR.viewHeight = viewHeight

	if scrollFrame then
		pcall(function()
			scrollFrame:ClearAllPoints()
			scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 24,
				-(62 + barHeight + subtabHeight))
			scrollFrame:SetSize(listWidth, viewHeight)
		end)
	end
	if WR.content then
		pcall(function() WR.content:SetWidth(listWidth) end)
	end
	if scrollBar then
		pcall(function()
			scrollBar:ClearAllPoints()
			scrollBar:SetPoint("TOPLEFT", scrollFrame, "TOPRIGHT", 12, -16)
			scrollBar:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMRIGHT", 12, 16)
		end)
	end
	local rowScale = math.min(1, listWidth / 560)
	for _, row in ipairs(rows or {}) do
		pcall(function()
			row:SetSize(listWidth, ROW_HEIGHT)
			if row.title then
				row.title:SetWidth(listWidth - 8)
				if row.title.SetFont then row.title:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(10, 16 * rowScale), "OUTLINE") end
			end
			if row.detail then
				row.detail:SetWidth(listWidth - 26)
				local detailSize = row.entry and tonumber(row.entry.detailFontSize) or 14
				if row.detail.SetFont then row.detail:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, detailSize * rowScale), "OUTLINE") end
			end
		end)
	end

	local gap = 8
	local buttonWidth = math.floor((width - 48 - (gap * 4)) / 5)
	if buttonWidth < 88 then buttonWidth = 88 end
	if buttonWidth > 190 then buttonWidth = 190 end
	for index = 1, 5 do
		local button = _G["WarRoomBar" .. index]
		if button then
			pcall(function()
				button:ClearAllPoints()
				button:SetSize(buttonWidth, 30)
				button:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT",
					24 + ((index - 1) * (buttonWidth + gap)), 42)
				if button.label and button.label.SetWidth then
					button.label:SetWidth(buttonWidth - 6)
				end
			end)
		end
	end
	local footerWidth = math.max(64, (width - 72) / 3)
	local function FitFooter(text)
		if not text then return end
		pcall(function()
			text:SetWidth(footerWidth)
			if text.SetWordWrap then text:SetWordWrap(false) end
			if text.GetFont and text.SetFont then
				local file, _, flags = text:GetFont()
				if file then text:SetFont(file, math.max(9, math.min(13, footerWidth / 12)), flags or "OUTLINE") end
			end
		end)
	end
	if hintText then
		pcall(function()
			hintText:ClearAllPoints()
			hintText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 24, 20)
		end)
		FitFooter(hintText)
	end
	if scanTimeText then
		pcall(function()
			scanTimeText:ClearAllPoints()
			scanTimeText:SetPoint("BOTTOM", frame, "BOTTOM", 0, 20)
		end)
		FitFooter(scanTimeText)
	end
	if statusText then
		pcall(function()
			statusText:ClearAllPoints()
			statusText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -26, 20)
		end)
		FitFooter(statusText)
	end
	if resizeGrip then
		pcall(function()
			resizeGrip:ClearAllPoints()
			resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
		end)
	end
	-- Dragging the panel taller/shorter re-spaces the icon column so the name boxes
	-- keep their room.
	if tabs then
		pcall(function() WR:StyleTabs(WR:ActiveTab()) end)
	end
	if self.renderList then BuildRowMetrics(self, self.renderList) end
	WR:UpdateScrollRange()
end

function WR:UpdateScrollRange()
	if not scrollFrame then return end
	local count = math.max(self.rowCount or 0, 1)
	local contentHeight = self.contentHeight or (count * ROW_HEIGHT)
	if WR.content then pcall(function() WR.content:SetHeight(contentHeight) end) end
	local view = self.viewHeight or 200
	local maxScroll = contentHeight - view
	if maxScroll < 0 then maxScroll = 0 end
	if scrollBar then
		pcall(function()
			scrollBar:SetMinMaxValues(0, maxScroll)
			if scrollBar.SetValueStep then scrollBar:SetValueStep(1) end
			local current = scrollFrame:GetVerticalScroll() or 0
			if current > maxScroll then current = maxScroll end
			scrollBar:SetValue(current)
		end)
	end
	self:ScrollTo(scrollFrame:GetVerticalScroll() or 0)
end

function WR:ScrollTo(value)
	value = tonumber(value) or 0
	if value < 0 then value = 0 end
	local view = self.viewHeight or 200
	local maxScroll = (self.contentHeight or (math.max(self.rowCount or 0, 1) * ROW_HEIGHT)) - view
	if maxScroll < 0 then maxScroll = 0 end
	if value > maxScroll then value = maxScroll end
	if scrollFrame then
		pcall(function() scrollFrame:SetVerticalScroll(value) end)
	end
	if scrollBar then
		pcall(function() scrollBar:SetValue(value) end)
	end
	if self.renderList then
		local firstIndex = 1
		for index = 1, self.rowCount or 0 do
			local top = self.rowOffsets and self.rowOffsets[index] or ((index - 1) * ROW_HEIGHT)
			local height = self.rowHeights and self.rowHeights[index] or ROW_HEIGHT
			if top + height > value then firstIndex = index; break end
			firstIndex = index
		end
		RenderRows(self, self.renderList, firstIndex)
	end
	return value
end

-- ------------------------------------------------------------------ build

function WR:Build(force)
	-- ONE panel, always. Re-creating the frame on every open is what stacked a new
	-- copy on screen each time the auction button was clicked, none of them closable.
	if frame and not self.rebuilding then
		-- Reuse, never recreate: the panel is a singleton.
		self.buildStage = "reuse"
		self.buildError = nil
		if force then
			self:ApplyPanelPosition()
			self:ApplySize()
			self:Refresh()
		end
		return frame
	end

	-- Each stage runs on its own: if the client rejects one call, the error names the
	-- stage and the panel is torn down instead of being left half-alive.
	-- A rebuild that half-failed could leave a name box behind, and two name boxes
	-- over the icons is exactly the bug the player reported. One box, always.
	do
		local stale = { _G.WarRoomTabLabel, _G.WarRoomTabLabel1, _G.WarRoomTabLabel2,
			_G.WarRoomTabLabel3, _G.WarRoomTabLabel4 }
		for _, old in ipairs(stale) do
			if old then pcall(function() old:Hide() end) end
		end
		tabLabel = nil
	end

	local function stage(name, fn)
		local ok, err = pcall(fn)
		if not ok then
			WR.buildError = name .. ": " .. tostring(err)
			WR.buildStage = name
			return false
		end
		WR.buildStage = name
		WR.buildError = nil
		return true
	end

	local function shell()
		local template = BackdropTemplateMixin and "BackdropTemplate" or nil
		if not frame then
			frame = CreateFrame("Frame", "WarRoomFrame", UIParent, template)
		end
		local width, height = WR:CurrentSize()
		frame:SetSize(width, height)
		-- Anchor to UIParent by name, never implicitly through the parent: a rebuild can
		-- leave the frame's family in a state where an implicit anchor is refused with
		-- "SetPoint would result in anchor family connection" (reported 0.5.2).
		pcall(function() frame:ClearAllPoints() end)
		-- deliberately NOT pcall'd: if the client refuses the anchor, the stage records
		-- it and Rebuild throws the frame away instead of building a panel with no anchor
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		frame:SetFrameStrata("FULLSCREEN_DIALOG")
		frame:EnableMouse(true)
		frame:SetMovable(true)
		pcall(function() frame:SetResizable(true) end)
		frame:SetClampedToScreen(true)
		if frame.SetMinResize then frame:SetMinResize(MIN_WIDTH, MIN_HEIGHT) end
		if frame.SetMaxResize then frame:SetMaxResize(MAX_WIDTH, MAX_HEIGHT) end
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
		frame:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			WR:SavePanelPosition()
		end)
		frame:SetScript("OnSizeChanged", function() pcall(function() WR:Layout() end) end)
		-- restore where the player left it
		WR:ApplyPanelPosition()
		if frame.SetBackdrop then
			frame:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		-- A near-solid panel: the old 0.92 over a busy world was unreadable.
		if frame.SetBackdropColor then frame:SetBackdropColor(0.02, 0.02, 0.03, 1) end
		if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(0.6, 0.5, 0.2, 1) end
		frame:Hide()
	end

	local function ClassLabel(token)
		for _, option in ipairs(WR.CLASS_OPTIONS or {}) do
			if option.token == token then return option.label end
		end
		return tostring(token or "Class")
	end

	function WR:SyncRecommendationControls()
		if not characterText or not classChoice or not specChoice then return end
		local character = self:DB().character or (Data and Data.character) or {}
		characterText:SetText(GREY .. tostring(character.name or "?") .. " · L" ..
			tostring(character.level or self:Level() or "?") .. "|r")
		classChoice:SetText(ClassLabel(self:RecommendationClass()) .. "  ▼")
		specChoice:SetText(tostring(self:RecommendationSpec() or "Talent") .. "  ▼")
	end

	local function CreateChoiceMenu(name, selector, getChoices, choose)
		local backdrop = BackdropTemplateMixin and "BackdropTemplate" or nil
		-- Use UIParent rather than the addon panel as parent: the panel is
		-- FULLSCREEN_DIALOG, and a DIALOG child can still sit underneath the Auction House.
		local menu = CreateFrame("Frame", name, UIParent, backdrop)
		menu.buttons = {}
		pcall(function() menu:SetFrameStrata("TOOLTIP") end)
		pcall(function() menu:SetFrameLevel(10000) end)
		pcall(function() menu:EnableMouse(true) end)
		pcall(function()
			menu:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true,
				tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			menu:SetBackdropColor(0.02, 0.02, 0.02, 0.98)
		end)
		menu:Hide()
		menu.selector = selector
		menu.Populate = function()
			local choices = getChoices() or {}
			local width = selector:GetWidth()
			menu:SetSize(width, #choices * 21 + 6)
			menu:ClearAllPoints()
			menu:SetPoint("TOPLEFT", selector, "BOTTOMLEFT", 0, -2)
			for index, choice in ipairs(choices) do
				local entry = type(choice) == "table" and choice or { value = choice, label = choice }
				local button = menu.buttons[index]
				if not button then
					button = MakeButton(name .. "Option" .. index, menu, width - 8, 19, "", 11)
					menu.buttons[index] = button
				end
				button:SetSize(width - 8, 19)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -(3 + (index - 1) * 21))
				button:SetText(tostring(entry.label or entry.value))
				button.value = entry.value
				button:Show()
				button:SetScript("OnClick", function(self)
					choose(self.value)
					menu:Hide()
					if classMenu then classMenu:Hide() end
					if specMenu then specMenu:Hide() end
					WR:SyncRecommendationControls()
				end)
			end
			for index = #choices + 1, #menu.buttons do menu.buttons[index]:Hide() end
		end
		selector:SetScript("OnClick", function()
			if menu:IsShown() then menu:Hide() else
				if classMenu and classMenu ~= menu then classMenu:Hide() end
				if specMenu and specMenu ~= menu then specMenu:Hide() end
				menu.Populate()
				menu:Show()
			end
		end)
		return menu
	end

	local function header()
		headerText = FontString(frame, "WarRoomHeader", "GameFontNormal", 20)
		headerText:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -8)
		headerText:SetText(BRAND)
		if headerText.SetTextHeight then headerText:SetTextHeight(20) end
		characterText = FontString(frame, "WarRoomCharacterHeader", "GameFontNormal", 15)
		characterText:SetPoint("LEFT", headerText, "RIGHT", 9, 0)

		classChoice = MakeButton("WarRoomClassChoice", frame, 110, 21, "Warrior  ▼", 11)
		classChoice:SetPoint("LEFT", characterText, "RIGHT", 6, 0)
		specChoice = MakeButton("WarRoomSpecChoice", frame, 130, 21, "Fury  ▼", 11)
		specChoice:SetPoint("LEFT", classChoice, "RIGHT", 5, 0)
		classMenu = CreateChoiceMenu("WarRoomClassMenu", classChoice,
			function()
				local choices = {}
				for _, option in ipairs(WR.CLASS_OPTIONS or {}) do
					choices[#choices + 1] = { value = option.token, label = option.label }
				end
				return choices
			end,
			function(token) WR:SetRecommendationClass(token) end)
		specMenu = CreateChoiceMenu("WarRoomSpecMenu", specChoice,
			function() return WR.TALENT_OPTIONS[WR:RecommendationClass()] or {} end,
			function(spec) WR:SetRecommendationSpec(spec) end)
		WR:SyncRecommendationControls()

		-- the black box the tab names live in, always outside the panel border
		local template = BackdropTemplateMixin and "BackdropTemplate" or nil
		tabLabel = CreateFrame("Frame", "WarRoomTabLabel", frame, template)
		tabLabel:SetSize(70, 26)
		if tabLabel.SetBackdrop then
			tabLabel:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 12,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			-- mostly transparent: the icon behind it must still read as an icon
			tabLabel:SetBackdropColor(0, 0, 0, 0.55)
			tabLabel:SetBackdropBorderColor(0.55, 0.45, 0.15, 0.9)
		end
		-- Icons are frame level +4; the name box belongs IN FRONT of them or the
		-- icon paints over the text.
		pcall(function() tabLabel:SetFrameLevel((frame:GetFrameLevel() or 1) + 8) end)
		if frame.GetFrameStrata then
			pcall(function() tabLabel:SetFrameStrata(frame:GetFrameStrata()) end)
		end
		tabLabel.text = FontString(tabLabel, "WarRoomTabLabelText", "GameFontNormal", 13)
		tabLabel.text:SetPoint("CENTER", tabLabel, "CENTER", 0, 0)
		tabLabel:Hide()

		-- Scan me: read class, level, spec and everything worn, then fit the whole panel
		-- to that character. The addon is meant to be handed to anyone, at any level.
		local scanMe = MakeButton("WarRoomScanMe", frame, 66, 22, "Scan Me", 13)
		scanMe:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -40, -11)
		scanMe:SetScript("OnClick", function()
			if WR.ScanCharacter then WR:ScanCharacter() end
			local checker = _G.WarRoomChecker
			if checker and checker.ImportAuctionatorPrices then
				pcall(function() checker:ImportAuctionatorPrices(true) end)
			end
			if WR.Refresh then WR:Refresh() end
		end)
		scanMe:SetScript("OnEnter", function()
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(scanMe, "ANCHOR_TOP")
				GameTooltip:AddLine("Scan this character", 1, 0.82, 0)
				GameTooltip:AddLine("Class, level, spec and what is worn — then the panel " ..
					"fits itself to whoever is playing.", 1, 1, 1)
				GameTooltip:Show()
			end
		end)
		scanMe:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)

		local scanAH = MakeButton("WarRoomScanAH", frame, 72, 22, "Scan AH", 13)
		scanAH:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -112, -11)
		scanAH:SetScript("OnClick", function()
			if WR.StartScan then WR:StartScan() end
			if WR.Refresh then WR:Refresh() end
		end)

		local xpSettings = MakeButton("WarRoomXPSettings", frame, 82, 22, "XP Settings", 12)
		xpSettings:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -190, -11)
		xpSettings:SetScript("OnClick", function()
			local xp = _G.WarRoomXP or _G.LevelXP
			if xp and xp.ShowSettings then
				xp:ShowSettings()
			elseif SlashCmdList and SlashCmdList["LEVELXP"] then
				SlashCmdList["LEVELXP"]("settings")
			end
		end)
		xpSettings:SetScript("OnEnter", function()
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(xpSettings, "ANCHOR_TOP")
				GameTooltip:AddLine("Level XP settings", 1, 0.82, 0)
				GameTooltip:AddLine("Edit saved XP-per-mob values and automatic learning.", 1, 1, 1)
				GameTooltip:Show()
			end
		end)
		xpSettings:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)

		local close = CreateFrame("Button", "WarRoomClose", frame)
		close:SetSize(24, 24)
		close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
		close:SetScript("OnClick", function() if frame then frame:Hide() end end)
		local label = FontString(close, "WarRoomCloseLabel", "GameFontHighlightLarge", 20)
		label:SetPoint("CENTER", close, "CENTER", 0, 0)
		label:SetText(RED .. "x|r")
		close.label = label
	end

	local function tabStrip()
		tabs = {}
		for index, tab in ipairs(TABS) do
			local button = CreateFrame("Button", "WarRoomTab" .. index, frame)
			button:SetSize(TAB_SIZE, TAB_SIZE)
			-- outside the left border, starting right under the header line
			button:SetPoint("TOPLEFT", frame, "TOPLEFT", TAB_X, TAB_TOP - ((index - 1) * TAB_STEP))
			button:SetFrameLevel((frame:GetFrameLevel() or 1) + 4)
			local icon = button:CreateTexture("WarRoomTab" .. index .. "Icon", "ARTWORK")
			icon:SetTexture(tab.icon)
			icon:SetAllPoints(button)
			if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			button.icon = icon
			local border = button:CreateTexture("WarRoomTab" .. index .. "Border", "OVERLAY")
			border:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
			border:SetAllPoints(button)
			if border.SetBlendMode then border:SetBlendMode("ADD") end
			border:Hide()
			button.border = border
			if button.SetHighlightTexture then
				button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
			end
			-- The name lives on the icon, so hovering must NOT pop a second copy of it
			-- in a tooltip: the icon brightens and the name box follows the pointer.
			button:SetScript("OnEnter", function()
				ShowTabName(tab)
				if icon and icon.SetVertexColor then icon:SetVertexColor(1, 1, 1) end
				if button.border then button.border:Show() end
			end)
			button:SetScript("OnLeave", function()
				WR:StyleTabs(WR:ActiveTab())
			end)
			button:SetScript("OnClick", function() WR:SetTab(tab.key) end)
			tab.button = button
			tabs[index] = tab
			if not WR:TabEnabled(tab.key) then button:Hide() end
		end
	end

	local function scrollRegion()
		local scroll = CreateFrame("ScrollFrame", "WarRoomScroll", frame)
		scroll:SetSize(300, 200)
		scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -62)
		scrollFrame = scroll
		local content = CreateFrame("Frame", "WarRoomContent", scroll)
		content:SetSize(300, MAX_ROWS * ROW_HEIGHT)
		scroll:SetScrollChild(content)
		WR.content = content

		scroll:EnableMouseWheel(true)
		scroll:SetScript("OnMouseWheel", function(_, delta)
			WR:ScrollTo((scroll:GetVerticalScroll() or 0) - (delta * ROW_HEIGHT))
		end)

		-- a real scroll bar next to the list (UIPanelScrollBarTemplate has arrows)
		local okBar = pcall(function()
			scrollBar = CreateFrame("Slider", "WarRoomScrollBar", frame, "UIPanelScrollBarTemplate")
		end)
		if okBar and scrollBar and scrollBar.SetMinMaxValues then
			pcall(function()
				scrollBar:SetWidth(16)
				scrollBar:SetMinMaxValues(0, 1)
				scrollBar:SetValueStep(1)
				scrollBar:SetValue(0)
				scrollBar:SetScript("OnValueChanged", function(_, value)
					value = tonumber(value) or 0
					if math.abs((scroll:GetVerticalScroll() or 0) - value) > 0.5 then
						scroll:SetVerticalScroll(value)
					end
				end)
			end)
		else
			scrollBar = nil
		end

		rows = {}
		for index = 1, MAX_ROWS do
			local row = CreateFrame("Button", "WarRoomRow" .. index, content)
			row:SetSize(300, ROW_HEIGHT)
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((index - 1) * ROW_HEIGHT))
			local bg = row:CreateTexture("WarRoomRow" .. index .. "Bg", "BACKGROUND")
			bg:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
			if bg.SetVertexColor then
				bg:SetVertexColor(0, 0, 0, (index % 2 == 0) and 0.55 or 0.3)
			end
			bg:SetAllPoints(row)
			row.bg = bg
			row.title = FontString(row, "WarRoomRow" .. index .. "Title", "GameFontHighlightSmall", 16)
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -1)
			row.title:SetWidth(280)
			row.title:SetJustifyH("LEFT")
			if row.title.SetWordWrap then row.title:SetWordWrap(true) end
			if row.title.SetNonSpaceWrap then row.title:SetNonSpaceWrap(true) end
			-- an item icon, when the row has one (the shopping list does)
			local icon = row:CreateTexture("WarRoomRow" .. index .. "Icon", "ARTWORK")
			icon:SetSize(26, 26)
			icon:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6)
			if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			icon:Hide()
			row.icon = icon
			row.detail = FontString(row, "WarRoomRow" .. index .. "Detail", "GameFontHighlightSmall", 14)
			row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", 20, -20)
			row.detail:SetWidth(260)
			row.detail:SetJustifyH("LEFT")
			if row.detail.SetWordWrap then row.detail:SetWordWrap(true) end
			if row.detail.SetNonSpaceWrap then row.detail:SetNonSpaceWrap(true) end
			row:SetScript("OnClick", function(self, button) WR:RowClicked(self, button) end)
			-- every row carries its item link when it has one: hovering gives the real
			-- Blizzard tooltip (stats, damage, armour) so an upgrade can be judged
			row:SetScript("OnEnter", function(self)
				local entry = self.entry
				if not entry or not entry.link then return end
				if _G.GameTooltip and GameTooltip.SetOwner then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					local ok = pcall(function() GameTooltip:SetHyperlink(entry.link) end)
					if not ok then GameTooltip:AddLine(entry.title or "item", 1, 1, 1) end
					if entry.detail then
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine(entry.detail, 0.6, 0.6, 0.6)
					end
					GameTooltip:Show()
					if WR.FitTooltip then pcall(function() WR:FitTooltip(GameTooltip) end) end
				end
			end)
			row:SetScript("OnLeave", function()
				if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
			end)
			rows[index] = row
		end
	end

	-- The shopping filters: one chip per quality, one per equipment category. They live
	-- straight on the panel at a high frame level (not inside an invisible parent frame),
	-- with a dark strip behind them, so nothing the list draws can cover them.
	local function filterStrip()
		filterChips = { quality = {}, category = {} }
		local backdrop = frame:CreateTexture("WarRoomFilterBackdrop", "BACKGROUND")
		backdrop:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
		if backdrop.SetVertexColor then backdrop:SetVertexColor(0, 0, 0, 0.55) end
		filterChips.backdrop = backdrop
		local level = 0
		local okLevel, value = pcall(function() return frame:GetFrameLevel() end)
		if okLevel and type(value) == "number" then level = value end
		local function chip(name, label, kind, value, tooltip)
			local button = MakeButton(name, frame, 70, 17, label, 11)
			button.kind, button.value, button.baseLabel = kind, value, label
			if button.SetFrameLevel then pcall(function() button:SetFrameLevel(level + 6) end) end
			button:SetScript("OnClick", function(self)
				WR:SetShopFilter(self.kind, self.value)
			end)
			button:SetScript("OnEnter", function(self)
				if _G.GameTooltip and GameTooltip.SetOwner then
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:AddLine(tooltip or self.baseLabel or "", 1, 0.82, 0)
					local count = 0
					if WR.ShopMatchCount then count = WR:ShopMatchCount(self.kind, self.value) or 0 end
					GameTooltip:AddLine(count .. (count == 1 and " upgrade matches now" or
						" upgrades match now"), 1, 1, 1)
					GameTooltip:AddLine("Click to filter the list, click again to clear it.",
						0.7, 0.7, 0.7)
					GameTooltip:Show()
				end
			end)
			button:SetScript("OnLeave", function()
				if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
			end)
			return button
		end
		for index, label in ipairs(WR.QUALITY_FILTERS or { "All" }) do
			-- quality numbers are the client's: Common is 1, Uncommon 2, Rare 3, Epic 4.
			-- (`index == 1 and nil or x` would be x even for All — nil and X is always X.)
			local value = nil
			if index > 1 then value = index - 1 end
			filterChips.quality[#filterChips.quality + 1] = chip("WarRoomFilterQ" .. index,
				label, "quality", value, label .. " items")
		end
		for index, label in ipairs(WR.CATEGORY_FILTERS or { "All" }) do
			local value = nil
			if index > 1 then value = label end
			filterChips.category[#filterChips.category + 1] = chip("WarRoomFilterC" .. index,
				label, "category", value, label .. " only")
		end
		WR:ShopFilterLayout()
		WR:SyncFilters()
	end

	local function fishingStrip()
		fishingSubtabs = {}
		fishingSubtabBackdrop = frame:CreateTexture("WarRoomFishingSubtabBackdrop", "BACKGROUND")
		fishingSubtabBackdrop:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
		if fishingSubtabBackdrop.SetVertexColor then
			fishingSubtabBackdrop:SetVertexColor(0, 0, 0, 0.52)
		end
		for index, tab in ipairs(WR.FISHING_SUBTABS or {}) do
			local tabID, tabLabel = tab.id, tab.label
			local button = MakeButton("WarRoomFishingSubtab" .. index, frame, 100, 18,
				tabLabel, 11)
			button.value = tabID
			button:SetScript("OnClick", function() WR:SetFishingSubtab(tabID) end)
			button:SetScript("OnEnter", function()
				if _G.GameTooltip and GameTooltip.SetOwner then
					GameTooltip:SetOwner(button, "ANCHOR_TOP")
					GameTooltip:AddLine(tabLabel, 1, 0.82, 0)
					GameTooltip:AddLine("Open this Fishing HUD page", 1, 1, 1)
					GameTooltip:Show()
				end
			end)
			button:SetScript("OnLeave", function()
				if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
			end)
			fishingSubtabs[index] = button
		end
		WR:FishingSubtabLayout()
		WR:SyncFishingSubtabs()
	end

	local function planningStrip()
		planningSubtabs = {}
		planningSubtabBackdrop = frame:CreateTexture("WarRoomPlanningSubtabBackdrop", "BACKGROUND")
		planningSubtabBackdrop:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
		if planningSubtabBackdrop.SetVertexColor then
			planningSubtabBackdrop:SetVertexColor(0, 0, 0, 0.52)
		end
		for parentTab, sectionTabs in pairs(PLANNING_SUBTABS) do
			for _, tab in ipairs(sectionTabs) do
				local tabID, tabLabel = tab.id, tab.label
				local button = MakeButton("WarRoomPlanningSubtab" .. parentTab .. tabID, frame, 100, 18,
					tabLabel, 11)
				button.value, button.parentTab = tabID, parentTab
				button:SetScript("OnClick", function() WR:SetPlanningSubtab(parentTab, tabID) end)
				button:SetScript("OnEnter", function()
					if _G.GameTooltip and GameTooltip.SetOwner then
						GameTooltip:SetOwner(button, "ANCHOR_TOP")
						GameTooltip:AddLine(tabLabel, 1, 0.82, 0)
						GameTooltip:AddLine("Open this workbook section", 1, 1, 1)
						GameTooltip:Show()
					end
				end)
				button:SetScript("OnLeave", function()
					if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
				end)
				planningSubtabs[#planningSubtabs + 1] = button
			end
		end
		profMatsSubtabs = {}
		for _, tab in ipairs(PROF_MATS_VIEWS) do
			local tabID, tabLabel = tab.id, tab.label
			local button = MakeButton("WarRoomProfMatsView" .. tabID, frame, 122, 18, tabLabel, 11)
			button.value = tabID
			button:SetScript("OnClick", function() WR:SetProfMatsView(tabID) end)
			profMatsSubtabs[#profMatsSubtabs + 1] = button
		end
		WR:PlanningSubtabLayout()
		WR:SyncPlanningSubtabs()
	end

	local function huntStrip()
		huntZoneTabs, huntAreaTabs = {}, {}
		huntSubtabBackdrop = frame:CreateTexture("WarRoomHuntSubtabBackdrop", "BACKGROUND")
		huntSubtabBackdrop:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
		if huntSubtabBackdrop.SetVertexColor then huntSubtabBackdrop:SetVertexColor(0, 0, 0, 0.52) end
		local function caption(name, text, y)
			local label = FontString(frame, name, "GameFontNormalSmall", 10)
			label:SetText(GREY .. text .. "|r")
			label:SetPoint("TOPLEFT", frame, "TOPLEFT", 21, -y)
			label:SetWidth(70)
			label:SetJustifyH("LEFT")
			label:Hide()
			return label
		end
		self = WR
		self.huntZoneCaption = caption("WarRoomHuntZoneCaption", "ZONE", 46)
		self.huntAreaCaption = caption("WarRoomHuntAreaCaption", "PLACE", 46)
		WR.EnsureHuntButtonCapacity = function(_, group, prefix, kind, capacity)
			for index = #group + 1, capacity do
				local button = MakeButton(prefix .. index, frame, 100, 18, "", 11)
				button.huntKind = kind
				button:SetScript("OnClick", function(selfButton)
					if not selfButton.value then return end
					if selfButton.huntKind == "zone" then WR:SetHuntZone(selfButton.value)
					else WR:SetHuntArea(selfButton.value) end
				end)
				button:Hide()
				group[index] = button
			end
		end
		WR:SyncHuntTabs()
	end

	local function actionBar()
		local LABELS = { "Done", "Skip", "Next", "Reset", "Help" }
		for index = 1, 5 do
			local button = MakeButton("WarRoomBar" .. index, frame, 120, 30, LABELS[index], 15)
			button:SetScript("OnClick", function() WR:BarAction(index) end)
		end
		hintText = FontString(frame, "WarRoomHint", "GameFontHighlightSmall", 13)
		statusText = FontString(frame, "WarRoomStatus", "GameFontHighlightSmall", 13)
		scanTimeText = FontString(frame, "WarRoomScanTime", "GameFontHighlightSmall", 13)

		-- drag the bottom-right corner to resize (like the chat frame)
		resizeGrip = CreateFrame("Button", "WarRoomResize", frame)
		resizeGrip:SetSize(22, 22)
		resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
		pcall(function()
			resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
			resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
			resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
		end)
		resizeGrip:SetScript("OnMouseDown", function()
			if frame then
				pcall(function() frame:StartSizing("BOTTOMRIGHT") end)
			end
		end)
		resizeGrip:SetScript("OnMouseUp", function()
			if frame then
				pcall(function() frame:StopMovingOrSizing() end)
				pcall(function() WR:Layout() end)
				WR:SavePanelSize()
				WR:Print(string.format("panel %dx%d — drag the corner to resize",
					math.floor(frame:GetWidth() or 0), math.floor(frame:GetHeight() or 0)))
			end
		end)
	end

	local function finish()
		if type(UISpecialFrames) == "table" then
			-- once only: a rebuild must not keep appending the same name
			local listed = false
			for _, name in ipairs(UISpecialFrames) do
				if name == "WarRoomFrame" then listed = true end
			end
			if not listed then
				UISpecialFrames[#UISpecialFrames + 1] = "WarRoomFrame"
			end
		end
		WR:ApplySize()
	end

	local stages = {
		{ "shell", shell }, { "header", header }, { "tabs", tabStrip },
		{ "rows", scrollRegion }, { "filters", filterStrip },
		{ "fishing tabs", fishingStrip }, { "planning tabs", planningStrip },
		{ "hunt tabs", huntStrip }, { "actionbar", actionBar },
		{ "finish", finish },
	}
	for _, entry in ipairs(stages) do
		if not stage(entry[1], entry[2]) then
			local message = WR.buildError
			if frame then frame:Hide() end
			frame, rows, tabs = nil, nil, nil
			WR:Print("|cffff4040panel could not be built|r — " .. tostring(message))
			WR:Config("this is a client API difference, not your data: paste /wr diag")
			return nil
		end
	end

	WR:Refresh()
	return frame
end

-- Throw the panel frame away completely. Used when the client refuses to re-anchor an
-- existing frame during a rebuild: a fresh frame has no family history to complain about,
-- which is better than leaving the player with a panel that cannot be rebuilt.
function WR:DiscardFrame()
	if not frame then return nil end
	-- remember where it was before it goes: a fresh frame should come back in the same place
	pcall(function() WR:SavePanelPosition() end)
	pcall(function() frame:Hide() end)
	pcall(function() frame:SetParent(nil) end)
	if _G.WarRoomFrame == frame then _G.WarRoomFrame = nil end
	frame = nil
	rows, tabs, statusText, headerText, characterText, classChoice, specChoice = nil, nil, nil, nil, nil, nil, nil
	classMenu, specMenu, hintText, tabLabel, scanTimeText = nil, nil, nil, nil, nil
	scrollFrame, scrollBar, resizeGrip = nil, nil, nil
	filterChips = nil
	planningSubtabs, planningSubtabBackdrop, profMatsSubtabs = nil, nil, nil
	huntZoneTabs, huntAreaTabs, huntSubtabBackdrop = nil, nil, nil
	WR.huntZoneCaption, WR.huntAreaCaption, WR.huntTabHeight = nil, nil, 0
	WR.EnsureHuntButtonCapacity = nil
	WR.profMatsSubtabHeight = 0
	WR.content, WR.rowCount = nil, 0
	WR.discardedAt = time and time() or 0
	return true
end

-- Park every child of the panel on a hidden frame and build a fresh set, keeping
-- the same top-level frame (no duplicate WarRoomFrame, no lost position).
function WR:Rebuild()
	if not frame then
		return self:Build(true)
	end
	self.rebuilding = true
	local ok, err = pcall(function()
		if not _G.WarRoomDump then
			local dump = CreateFrame("Frame", "WarRoomDump", UIParent)
			dump:Hide()
		end
		local dump = _G.WarRoomDump
		if dump and dump.GetParent and dump:GetParent() ~= UIParent then
			-- the dumping ground must never live inside the panel's own family
			pcall(function() dump:SetParent(UIParent) end)
		end
		local children = { frame:GetChildren() }
		for _, child in ipairs(children) do
			pcall(function() child:SetParent(dump) end)
		end
		-- forget every name we are about to create again
		for index = 1, MAX_ROWS do
			_G["WarRoomRow" .. index] = nil
			_G["WarRoomRow" .. index .. "Title"] = nil
			_G["WarRoomRow" .. index .. "Detail"] = nil
			_G["WarRoomRow" .. index .. "Bg"] = nil
		end
		for index = 1, #TABS do
			_G["WarRoomTab" .. index] = nil
			_G["WarRoomTab" .. index .. "Icon"] = nil
			_G["WarRoomTab" .. index .. "Border"] = nil
		end
		for _, name in ipairs({
			"WarRoomHeader", "WarRoomCharacterHeader", "WarRoomClassChoice", "WarRoomClassChoiceLabel",
			"WarRoomSpecChoice", "WarRoomSpecChoiceLabel", "WarRoomClassMenu", "WarRoomSpecMenu",
			"WarRoomClose", "WarRoomCloseLabel", "WarRoomTabLabel",
			"WarRoomTabLabelText", "WarRoomScroll", "WarRoomContent", "WarRoomScrollBar",
			"WarRoomHint", "WarRoomStatus", "WarRoomResize", "WarRoomReload", "WarRoomRebuild",
			"WarRoomReloadLabel", "WarRoomRebuildLabel", "WarRoomBagsBtn", "WarRoomBagsBtnLabel",
			"WarRoomScanMe", "WarRoomScanMeLabel", "WarRoomRefreshAH", "WarRoomRefreshAHLabel",
			"WarRoomScanAH", "WarRoomScanAHLabel",
		}) do
			_G[name] = nil
		end
		for index = 1, 9 do
			_G["WarRoomClassMenuOption" .. index] = nil
			_G["WarRoomClassMenuOption" .. index .. "Label"] = nil
			if index <= 3 then
				_G["WarRoomSpecMenuOption" .. index] = nil
				_G["WarRoomSpecMenuOption" .. index .. "Label"] = nil
			end
		end
		for index = 1, 5 do
			_G["WarRoomBar" .. index] = nil
			_G["WarRoomBar" .. index .. "Label"] = nil
		end
		for _, view in ipairs(PROF_MATS_VIEWS) do
			local name = "WarRoomProfMatsView" .. view.id
			_G[name], _G[name .. "Label"] = nil, nil
		end
		profMatsSubtabs, WR.profMatsSubtabHeight = nil, 0
		rows, tabs, statusText, headerText, characterText, classChoice, specChoice = nil, nil, nil, nil, nil, nil, nil
		classMenu, specMenu, hintText, tabLabel, scanTimeText = nil, nil, nil, nil, nil
		scrollFrame, scrollBar, resizeGrip = nil, nil, nil
		WR.content, WR.rowCount = nil, 0
	end)
	-- Build must run WHILE the flag is set: otherwise it takes the "reuse" path and
	-- Refresh (panel still empty) would ask for a build again, forever.
	self:Build(true)

	-- The client can refuse to re-anchor a frame that already exists ("SetPoint would
	-- result in anchor family connection"). Rather than leave the player with a panel
	-- that cannot be rebuilt, throw the frame away and build a brand new one: a fresh
	-- frame has no anchor history at all.
	if not frame or self.buildError then
		self:Print("|cffffd200rebuilding from scratch|r " .. GREY ..
			"(the client would not re-anchor the old frame)|r")
		self:DiscardFrame()
		self:Build(true)
	end

	self.rebuilding = false
	if frame then
		self:Refresh()
		frame:Show()
	end
	if not ok then
		self:Print("|cffff4040rebuild failed:|r " .. tostring(err))
		return nil
	end
	if self.buildError then
		self:Print("|cffff4040panel could not be rebuilt:|r " .. tostring(self.buildError))
		return nil
	end
	return frame
end

-- Reload the whole interface: re-reads every addon from disk, the same as /reload.
function WR:ReloadUI()
	if self:DB() then self:DB().tab = self:ActiveTab() end
	self:Print("reloading the interface…")
	local ok = pcall(function() ReloadUI() end)
	if not ok then
		self:Print("this client has no ReloadUI() — type /reload")
	end
end

function WR:Toggle()
	if not frame or not tabs then
		self:Build(true)
	end
	if not frame then return end
	if frame:IsShown() then
		frame:Hide()
	else
		self:Refresh()
		frame:Show()
	end
end

function WR:Show()
	self:Build(true)
	if not frame then return end
	self:Refresh()
	frame:Show()
end


-- Keep the War Room in view with the Auction House. Price updates come from the
-- native in-addon scan; Auctionator is a manual, optional secondary import only.
local auctionHouseEvents = CreateFrame("Frame", "WarRoomAuctionHouseEvents")
pcall(function() auctionHouseEvents:RegisterEvent("AUCTION_HOUSE_SHOW") end)
auctionHouseEvents:SetScript("OnEvent", function(_, event)
	if event ~= "AUCTION_HOUSE_SHOW" then return end
	pcall(function()
		if WR.DB then WR:DB().tab = "ah" end
		if WR.Show then WR:Show() else WR:Build(true) end
	end)
end)
