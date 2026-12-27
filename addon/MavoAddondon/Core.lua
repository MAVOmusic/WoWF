-- WarRoom / Core.lua — state, plan logic, slash commands, events.
-- Rules: every event handler and every slash command runs inside pcall, so a
-- surprise from the client (secret values, missing API) can never break login.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = {}
end
_G.WarRoom = WR

WR.version = "0.5.45"
WR.displayName = "|cffffd200War|r|cffffffffRoom|r"

local Data = _G.WarRoomData

local GOLD, GREY, WHITE = "|cffffd200", "|cffb8b8b8", "|cffffffff"
local GREEN, RED = "|cff20ff20", "|cffff4040"

-- ------------------------------------------------------------------ output

function WR:Print(message)
	DEFAULT_CHAT_FRAME:AddMessage(self.displayName .. ": " .. tostring(message))
end

function WR:Config(message)
	DEFAULT_CHAT_FRAME:AddMessage("  " .. tostring(message))
end

-- ------------------------------------------------------------------ saved state

-- tab: the saved tab opens when available; Fishing is now enabled by default.
local DEFAULTS = { done = {}, skipped = {}, tab = "ah", minimap = true, autoCheckerImport = false,
	minimapAngle = 200, durationHours = 48, tabs = {} }

function WR:InitDB()
	if type(WarRoomDB) ~= "table" then
		WarRoomDB = {}
	end
	for key, value in pairs(DEFAULTS) do
		if type(WarRoomDB[key]) ~= type(value) then
			WarRoomDB[key] = value
		end
	end
	-- Automatic Auctionator imports are intentionally retired; only the explicit
	-- optional command may read its local database.
	WarRoomDB.autoCheckerImport = false
	-- 0.5.26's trial modes were saved. A `leaveClientBags` left over from one of them makes
	-- B open the original backpack and leaves the bank to the client, which looks exactly
	-- like WarRoom not loading. The reset has to happen here, after the saved variables are
	-- loaded (ADDON_LOADED), not at file scope where it writes into a table the client is
	-- about to replace. Version 3 clears the flags 0.5.27 could leave behind.
	if (tonumber(WarRoomDB.bagsClientReset) or 0) < 3 then
		WarRoomDB.leaveClientBags = false
		WarRoomDB.keepBagOpen = false
		WarRoomDB.bagsClientReset = 3
	end
	return WarRoomDB
end

function WR:DB()
	if type(WarRoomDB) ~= "table" then
		return self:InitDB()
	end
	return WarRoomDB
end

-- ------------------------------------------------------------------ helpers

function WR:Money(copper)
	copper = tonumber(copper) or 0
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local cop = copper % 100
	if gold > 0 then
		return string.format("%dg %ds", gold, silver)
	end
	if silver > 0 then
		return string.format("%ds %dc", silver, cop)
	end
	return string.format("%dc", cop)
end

-- UnitLevel can be a "secret" value on the Midnight client: never compare it raw.
function WR:Level()
	local ok, level = pcall(UnitLevel)
	if not ok or type(level) ~= "number" then
		return Data and Data.character and Data.character.level or nil
	end
	if issecretvalue and issecretvalue(level) then
		return Data and Data.character and Data.character.level or nil
	end
	return level
end

-- Scan the character: class, level, and everything worn. The panel then adapts itself
-- to whoever is playing, which is what makes it safe to hand to a friend.
local EQUIP_SLOTS = {
	{ slot = 1, name = "Head" }, { slot = 2, name = "Neck" }, { slot = 3, name = "Shoulder" },
	{ slot = 5, name = "Chest" }, { slot = 6, name = "Waist" }, { slot = 7, name = "Legs" },
	{ slot = 8, name = "Feet" }, { slot = 9, name = "Wrist" }, { slot = 10, name = "Hands" },
	{ slot = 11, name = "Ring 1" }, { slot = 12, name = "Ring 2" }, { slot = 13, name = "Trinket 1" },
	{ slot = 14, name = "Trinket 2" }, { slot = 15, name = "Back" }, { slot = 16, name = "Main hand" },
	{ slot = 17, name = "Off hand" }, { slot = 18, name = "Ranged" },
}
WR.EQUIP_SLOTS = EQUIP_SLOTS

local function TalentPathName()
	local count = 0
	if type(_G.GetNumTalentTabs) == "function" then
		local ok, n = pcall(_G.GetNumTalentTabs, false, false)
		if ok and type(n) == "number" and not (issecretvalue and issecretvalue(n)) then count = n end
	end
	if count <= 0 or type(_G.GetTalentTabInfo) ~= "function" then return nil end
	local bestName, bestPoints, second = nil, 0, 0
	for index = 1, count do
		local ok, name, _, points = pcall(_G.GetTalentTabInfo, index, false, false)
		if ok and type(name) == "string" and type(points) == "number" and
			not (issecretvalue and issecretvalue(points)) then
			if points > bestPoints then second, bestName, bestPoints = bestPoints, name, points
			elseif points > second then second = points end
		end
	end
	if bestPoints > 0 and bestPoints >= second + 1 then return bestName end
	-- Retail-style specialization APIs replace talent tabs on newer clients. A chosen
	-- specialization is the best available character-specific path when legacy tree
	-- point data is absent (for example, freshly created characters).
	if type(_G.GetSpecialization) == "function" and type(_G.GetSpecializationInfo) == "function" then
		local okIndex, index = pcall(_G.GetSpecialization, false, false)
		if okIndex and type(index) == "number" and not (issecretvalue and issecretvalue(index)) then
			local okInfo, id, name = pcall(_G.GetSpecializationInfo, index, false, false)
			if okInfo and type(name) == "string" and name ~= "" then return name end
		end
	end
	return nil
end

local function LiveTalents()
	local talents = {}
	if type(_G.GetNumTalentTabs) ~= "function" or type(_G.GetTalentTabInfo) ~= "function" then
		return talents
	end
	local okCount, count = pcall(_G.GetNumTalentTabs, false, false)
	if not okCount or type(count) ~= "number" or (issecretvalue and issecretvalue(count)) then return talents end
	for index = 1, count do
		local ok, name, _, points = pcall(_G.GetTalentTabInfo, index, false, false)
		if ok and type(name) == "string" and name ~= "" then
			local rank = type(points) == "number" and not (issecretvalue and issecretvalue(points)) and points or nil
			local tree = { name = name, points = rank, selected = {} }
			if type(_G.GetNumTalents) == "function" and type(_G.GetTalentInfo) == "function" then
				local okNum, talentCount = pcall(_G.GetNumTalents, index, false, false)
				if okNum and type(talentCount) == "number" and not (issecretvalue and issecretvalue(talentCount)) then
					for talentIndex = 1, talentCount do
						local values = { pcall(_G.GetTalentInfo, index, talentIndex, false, false) }
						local picked, pickedRank = values[2], values[6]
					if type(picked) == "string" and type(pickedRank) == "number" and
						pickedRank > 0 and not (issecretvalue and issecretvalue(pickedRank)) then
						tree.selected[#tree.selected + 1] = { name = picked, rank = pickedRank }
					end
					end
				end
				end
				talents[#talents + 1] = tree
		end
	end
	return talents
end

local function LiveProfessions()
	local found, seen = {}, {}
	local function Add(name, current, cap)
		if type(name) ~= "string" or name == "" then return end
		if type(current) ~= "number" or (issecretvalue and issecretvalue(current)) then return end
		if type(cap) ~= "number" or (issecretvalue and issecretvalue(cap)) then cap = 0 end
		local key = string.lower(name)
		if seen[key] then return end
		seen[key] = true
		found[#found + 1] = { name = name, current = current, cap = cap }
	end
	if type(_G.GetProfessions) == "function" and type(_G.GetProfessionInfo) == "function" then
		local ok, a, b, c, d, e, f, g, h, i = pcall(_G.GetProfessions)
		if ok then
			for _, index in pairs({ a, b, c, d, e, f, g, h, i }) do
				if index then
					local values = { pcall(_G.GetProfessionInfo, index) }
					if values[1] then Add(values[2], values[4], values[5]) end
				end
			end
		end
	end
	-- Classic-era builds expose some secondary skills only through the skill-line API.
	if #found == 0 and type(_G.GetNumSkillLines) == "function" and type(_G.GetSkillLineInfo) == "function" then
		local okCount, count = pcall(_G.GetNumSkillLines)
		if okCount and type(count) == "number" then
			for index = 1, count do
				local values = { pcall(_G.GetSkillLineInfo, index) }
				if values[1] and type(values[2]) == "string" then
					Add(values[2], values[4], values[7])
				end
			end
		end
	end
	table.sort(found, function(left, right) return left.name < right.name end)
	return found
end

function WR:ScanCharacter()
	local db = self:DB()
	local okName, name = pcall(function() return UnitName("player") end)
	local okClass, localised, token = pcall(function() return UnitClass("player") end)
	local level
	local okLevel, liveLevel = pcall(UnitLevel, "player")
	if okLevel and type(liveLevel) == "number" and not (issecretvalue and issecretvalue(liveLevel)) then
		level = liveLevel
	else
		level = self:Level()
	end
	local spec = TalentPathName()
	local talents = LiveTalents()

	db.character = db.character or {}
	if okName and type(name) == "string" and name ~= "" then db.character.name = name end
	if okClass and type(token) == "string" and token ~= "" then
		db.character.class = token
		if type(localised) == "string" then db.character.className = localised end
	end
	db.character.class = db.character.class or "WARRIOR"
	db.character.level = tonumber(level) or db.character.level
	db.character.spec = spec
	db.character.scannedAt = time and time() or 0
	db.character.professions = LiveProfessions()
	db.character.talents = talents

	-- what is worn, slot by slot: item, item level, quality
	local worn, equipped = {}, 0
	for _, info in ipairs(EQUIP_SLOTS) do
		local link
		if _G.GetInventoryItemLink then
			local ok, value = pcall(GetInventoryItemLink, "player", info.slot)
			if ok then link = value end
		end
		if type(link) == "string" and link ~= "" then
			local itemID = tonumber(string.match(link, "item:(%d+)"))
			local meta
			if itemID and self.ItemInfo then meta = self:ItemInfo(itemID) end
			worn[info.slot] = {
				itemID = itemID, link = link,
				name = meta and meta.name or (link:match("%[(.-)%]") or nil),
				iLevel = meta and meta.iLevel or nil, quality = meta and meta.quality or nil,
			}
			equipped = equipped + 1
		end
	end
	db.equipment = worn
	self.equipment = worn
	self.equippedCount = equipped

	-- the data table is what the panel header and the plan read
	if Data then
		Data.character = Data.character or {}
		Data.character.name = db.character.name
		Data.character.level = db.character.level
		Data.character.class = db.character.class
		Data.character.className = db.character.className
		Data.character.spec = db.character.spec
		Data.character.professions = db.character.professions
		Data.character.talents = db.character.talents
		Data.character.scannedAt = db.character.scannedAt
		Data.character.generatedAt = Data.character.generatedAt or nil
	end

	-- everything cached about this character is stale now
	self.gearProfile = nil
	self.shopCache = nil

	local profile = {}
	if self.GearProfile then profile = self:GearProfile() or {} end
	self:Print(GOLD .. tostring(db.character.name or "?") .. "|r " .. GREY ..
		"level " .. tostring(db.character.level or "?") .. " " ..
		tostring(spec or "") .. " " .. tostring(db.character.className or db.character.class or "?") ..
		"|r")
	self:Config(GOLD .. "wears|r " .. tostring(profile.armor or "?") .. GREY ..
		" · " .. (profile.dual and "dual 1H" or "1H + 2H + shield") .. "|r")
	self:Config(string.format("%d of %d gear slots filled", equipped, #EQUIP_SLOTS))
	if self.Refresh and _G.WarRoomFrame and _G.WarRoomFrame:IsShown() then self:Refresh() end
	return db.character, worn
end

-- What is worn in a slot, from the last character scan (the live API wins when it
-- answers, so the scan is only a fallback for a slot the client hides).
function WR:Equipped(slot)
	local live
	if _G.GetInventoryItemLink then
		local ok, link = pcall(GetInventoryItemLink, "player", slot)
		if ok and type(link) == "string" and link ~= "" then live = link end
	end
	local db = self:DB()
	local saved = db.equipment and db.equipment[slot] or nil
	local link = live or (saved and saved.link) or nil
	if not link then return nil end
	local itemID = tonumber(string.match(link, "item:(%d+)"))
	local meta
	if itemID and self.ItemInfo then meta = self:ItemInfo(itemID) end
	return { itemID = itemID, link = link, name = (meta and meta.name) or (saved and saved.name),
		iLevel = (meta and meta.iLevel) or (saved and saved.iLevel),
		quality = (meta and meta.quality) or (saved and saved.quality) }
end

-- /wr shop [all|common|uncommon|rare|epic|<category>]
-- The same two filters the chips set, for anyone who prefers typing — and the fastest way
-- to tell me whether the chips are on screen at all (it prints their state).
function WR:ShopCommand(rest)
	local word = tostring(rest or ""):lower()
	word = word:gsub("^%s+", ""):gsub("%s+$", "")
	local qualities = { all = nil, poor = 0, common = 1, uncommon = 2, rare = 3, epic = 4 }
	if word == "" then
		self:Print(GOLD .. "shopping filter|r " .. WHITE .. self:ShopFilterSummary() .. "|r")
		self:Config("chips: quality " .. #(self.QUALITY_FILTERS or {}) .. ", type " ..
			#(self.CATEGORY_FILTERS or {}) .. " · " ..
			(self:ActiveTab() == "shopping" and "shown" or "only on the Shopping tab"))
		self:Config("/wr shop all|common|uncommon|rare|epic|<Helm, Trinket, Armor…>")
		return true
	end
	if word == "all" or word == "none" or word == "clear" then
		local filters = self:ShopFilters()
		filters.quality, filters.category = nil, nil
		self.shopCache = nil
		self:Print("shopping filter cleared")
		if self.Refresh then self:Refresh() end
		return true
	end
	if qualities[word] ~= nil or word == "poor" then
		self:SetShopFilter("quality", qualities[word])
		self:Print("shopping quality: " .. WHITE .. self:ShopFilterSummary() .. "|r")
		return true
	end
	for _, label in ipairs(self.CATEGORY_FILTERS or {}) do
		if string.lower(label) == word then
			self:SetShopFilter("category", label)
			self:Print("shopping type: " .. WHITE .. self:ShopFilterSummary() .. "|r")
			return true
		end
	end
	self:Print(RED .. "unknown filter '" .. word .. "'|r — try rare, epic, helm, trinket, all")
	return false
end

function WR:Data()
	return Data
end

function WR:IsDone(key)
	if not key then return false end
	return self:DB().done[key] == true
end

function WR:IsSkipped(key)
	if not key then return false end
	return self:DB().skipped[key] == true
end

function WR:IsOpen(key)
	return not self:IsDone(key) and not self:IsSkipped(key)
end

function WR:GetTab()
	return self:DB().tab or "level"
end

-- ------------------------------------------------------------------ tabs

-- Which tabs exist, in strip order (UI.lua fills the same list in tab order).
WR.TabKeys = { "level", "next", "gear", "ah", "shopping", "fishing", "profs", "money", "hunt" }
-- Main workflow tabs are available on fresh profiles.
WR.DEFAULT_TABS = { ah = true, shopping = true, fishing = true, profs = true, money = true, hunt = true }

function WR:TabEnabled(key)
	local db = self:DB()
	if type(db.tabs) ~= "table" then db.tabs = {} end
	local value = db.tabs[key]
	if value == nil then
		return self.DEFAULT_TABS[key] and true or false
	end
	return value and true or false
end

function WR:SetTabEnabled(key, enabled)
	local db = self:DB()
	if type(db.tabs) ~= "table" then db.tabs = {} end
	db.tabs[key] = enabled and true or false
	return db.tabs[key]
end

-- The tab actually rendered: the saved one if it is enabled, else the first
-- enabled tab in strip order.
function WR:ActiveTab()
	local key = self:DB().tab
	if key and self:TabEnabled(key) then return key end
	for _, candidate in ipairs(self.TabKeys or {}) do
		if self:TabEnabled(candidate) then return candidate end
	end
	return "ah"
end

local TAB_ALIAS = { auction = "ah", ah = "ah", shop = "shopping", shopping = "shopping",
	money = "money", gold = "money", levelling = "money", leveling = "money",
	hunt = "hunt", history = "hunt", hunting = "hunt", fishing = "fishing", fishhud = "fishing", profs = "profs",
	prof = "profs", profession = "profs", professions = "profs", gear = "gear",
	level = "level", next = "next" }

-- /wr size · /wr size reset · /wr size 900 760
function WR:SizeCommand(rest)
	rest = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local panel = self.Panel and self:Panel()
	if rest == "reset" or rest == "default" then
		self:ResetPanelSize()
		return
	end
	local width, height = rest:match("^(%d+)%s*(%d*)$")
	if width then
		width = tonumber(width)
		height = tonumber(height)
		if not height or height <= 0 then height = self:CurrentSize() end
		self:DB().size = { w = width, h = height }
		self:ApplySize()
		self:Print(string.format("panel set to %dx%d", width, height))
		return
	end
	if not panel then
		self:Print("the panel is not built yet — /wr opens it")
		return
	end
	self:Print(string.format("panel %dx%d · drag the bottom-right corner to resize",
		math.floor(panel:GetWidth() + 0.5), math.floor(panel:GetHeight() + 0.5)))
end

function WR:TabsCommand(rest)
	rest = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local function line(key)
		return (key == self:ActiveTab() and GOLD or WHITE) .. key ..
			(self:TabEnabled(key) and (" " .. GREEN .. "on") or (" " .. GREY .. "off")) .. "|r"
	end
	if rest == "" then
		local parts = {}
		for _, key in ipairs(self.TabKeys) do parts[#parts + 1] = line(key) end
		self:Config("tabs: " .. table.concat(parts, " · "))
		self:Config("/wr tabs <name> on|off · /wr tabs all · /wr tabs reset")
		return
	end
	if rest == "all" or rest == "on" then
		for _, key in ipairs(self.TabKeys) do self:SetTabEnabled(key, true) end
		self:Refresh()
		self:Config("all tabs on")
		return
	end
	if rest == "reset" or rest == "default" then
		self:DB().tabs = {}
		self:Refresh()
		self:Config("tabs back to the defaults (auction, shopping, fishing, hunt)")
		return
	end
	local name, state = rest:match("^(%S+)%s*(%S*)$")
	name = TAB_ALIAS[name] or name
	if not name or not self:DB() then return end
	local known = false
	for _, key in ipairs(self.TabKeys) do if key == name then known = true end end
	if not known then
		self:Config("no tab called \"" .. tostring(name) .. "\" — /wr tabs lists them")
		return
	end
	if state == "" then
		-- bare name: toggle it
		state = self:TabEnabled(name) and "off" or "on"
	end
	local enabled = (state == "on" or state == "enable" or state == "show" or state == "1")
	if state ~= "off" and state ~= "on" and state ~= "enable" and state ~= "off" and
		state ~= "disable" and state ~= "hide" and state ~= "0" and state ~= "1" and
		state ~= "show" then
			self:Config("use on or off — /wr tabs " .. name .. " on")
			return
	end
	if state == "disable" or state == "hide" or state == "0" then enabled = false end
	self:SetTabEnabled(name, enabled)
	if not enabled and self:DB().tab == name then
		self:DB().tab = self:ActiveTab()
	end
	self:Refresh()
	self:Config("tab " .. name .. (enabled and " on" or " off"))
end

-- Show a tab. If that tab is already on screen the panel closes instead of
-- opening another copy: the auction button is a toggle.
function WR:ShowTab(key)
	local panel = self.Panel and self:Panel()
	if panel and panel.IsShown and panel:IsShown() and (self:DB().tab == key) then
		panel:Hide()
		return false
	end
	self:DB().tab = key
	if self.Show then
		self:Show()
	elseif self.Refresh then
		self:Refresh()
	end
	return true
end

function WR:Milestones()
	if not Data or not Data.milestones then return {} end
	return Data.milestones
end

-- The single next thing to do: first open milestone by priority.
function WR:NextMilestone()
	for _, milestone in ipairs(self:Milestones()) do
		if self:IsOpen(milestone.key) then
			return milestone
		end
	end
	return nil
end

function WR:Progress()
	local done, total = 0, 0
	for _, milestone in ipairs(self:Milestones()) do
		total = total + 1
		if self:IsDone(milestone.key) then
			done = done + 1
		end
	end
	return done, total
end

function WR:MarkDone(key)
	if not key then return false end
	local db = self:DB()
	db.done[key] = not db.done[key] or nil
	if db.skipped[key] then db.skipped[key] = nil end
	return db.done[key] == true
end

function WR:MarkSkipped(key)
	if not key then return false end
	local db = self:DB()
	db.skipped[key] = not db.skipped[key] or nil
	if db.skipped[key] and db.done[key] then db.done[key] = nil end
	return db.skipped[key] == true
end

function WR:Reset()
	local db = self:DB()
	db.done = {}
	db.skipped = {}
end

function WR:FindMilestone(keyOrIndex)
	local index = tonumber(keyOrIndex)
	if index then
		return self:Milestones()[index]
	end
	for _, milestone in ipairs(self:Milestones()) do
		if milestone.key == keyOrIndex then
			return milestone
		end
	end
	return nil
end

-- ------------------------------------------------------------------ chat views

function WR:ChatStatus()
	local done, total = self:Progress()
	self:Print(string.format("%s level %s %s · %d/%d milestones done · data %s",
		tostring(Data and Data.character.name or "?"),
		tostring(self:Level() or "?"),
		tostring(Data and Data.character.spec or "?"),
		total, done, tostring(Data and Data.generatedAt or "?")))
	local next = self:NextMilestone()
	if next then
		self:Config(string.format("next: [%d] %s — %s", next.level, next.title, next.where))
	else
		self:Config("nothing open — everything is done or skipped")
	end
end

function WR:ChatNext()
	local next = self:NextMilestone()
	if not next then
		self:Print("nothing open. /wr reset to start over.")
		return
	end
	self:Print("|cffffd200next move|r")
	self:Config(string.format("[%d] %s  (%s)", next.level, next.title, next.where))
	self:Config(next.action)
	self:Config("why: " .. tostring(next.why))
end

function WR:ChatLevel()
	local level = self:Level() or 0
	self:Print("|cffffd200leveling plan to 40|r")
	for _, milestone in ipairs(self:Milestones()) do
		if (milestone.level or 0) >= level - 1 and (milestone.level or 0) <= 40 then
			local mark = self:IsDone(milestone.key) and "|cff20ff20x|r" or " "
			self:Config(string.format("[%s] L%d %s — %s", mark, milestone.level, milestone.title,
				tostring(milestone.where)))
		end
	end
	if Data and Data.tips then
		for index, tip in ipairs(Data.tips) do
			if index > 3 then break end
			self:Config("tip: " .. tostring(tip))
		end
	end
end

function WR:ChatGear()
	self:Print("|cffffd200gear from the armory snapshot|r")
	if not Data or not Data.equipment then
		self:Config("no equipment in this build")
		return
	end
	local empty = {}
	for _, slot in ipairs(Data.equipment) do
		if slot.empty then
			table.insert(empty, slot.label)
		else
			self:Config(string.format("%s: %s", slot.label, tostring(slot.item)))
		end
	end
	self:Config("empty: " .. (next(empty) and table.concat(empty, ", ") or "none"))
end

function WR:ChatProfs()
	self:Print("|cffffd200professions|r")
	if not Data or not Data.professions then
		self:Config("no professions in this build")
		return
	end
	for _, p in ipairs(Data.professions) do
		local flag = p.capped and " |cffff4040capped|r" or ""
		self:Config(string.format("%s %s/%s%s — %s", tostring(p.name), tostring(p.current),
			tostring(p.cap), flag, tostring(p.next or "")))
	end
end

function WR:ChatMoney()
	self:Print("|cffffd200where the money is|r")
	for _, route in ipairs(Data and Data.moneyRoutes or {}) do
		self:Config(string.format("%s (needs %s): %s%s", tostring(route.zone), tostring(route.skill),
			tostring(route.boxes or "untested"),
			route.value and (" · " .. tostring(route.value) .. "/hr") or ""))
	end
	for _, loot in ipairs(Data and Data.trunkLoot or {}) do
		self:Config(string.format("in trunks: %s — vendor %s, auction %s", tostring(loot.item),
			self:Money(loot.vendor), self:Money(loot.auction)))
	end
end

function WR:ChatAuctionImport()
	return self:ImportPrices()
end

function WR:AhCommand(rest)
	local sub, arg = string.match(tostring(rest or ""), "^(%S*)%s*(.-)$")
	sub = string.lower(sub or "")
	arg = tostring(arg or "")

	if sub == "" or sub == "open" then
		self:ShowTab("ah")
		return
	elseif sub == "list" then
		self:ChatAuction()
		return
	elseif sub == "import" then
		self:ImportPrices()
		return
	elseif sub == "probe" or sub == "names" then
		self:AhProbe()
		return
	elseif sub == "scan" then
		self:StartScan()
		return
	elseif sub == "scanstop" then
		self:FinishScan("stopped by command")
		return
	elseif sub == "status" then
		self:Print("scan: " .. self:ScanStatus())
		return
	elseif sub == "export" then
		if self.ShowGearAHExport then self:ShowGearAHExport() end
		return
	elseif sub == "post" then
		local itemID = tonumber(arg)
		if not itemID then
			self:Print("usage: /wr ah post <itemID>  (itemID is shown by /wr ah list)")
			return
		end
		self:PostItem(itemID, false)
		return
	elseif sub == "postall" then
		local itemID = tonumber(arg)
		if not itemID then
			self:Print("usage: /wr ah postall <itemID>")
			return
		end
		self:PostItem(itemID, true)
		return
	elseif sub == "postbag" then
		self:PostBag()
		return
	elseif sub == "duration" then
		self:SetDurationHours(tonumber(arg))
		return
	elseif sub == "plan" then
		local itemID = tonumber(arg)
		if not itemID then
			self:Print("usage: /wr ah plan <itemID>")
			return
		end
		self:PreparePost(itemID)
		return
	elseif sub == "price" then
		local itemID, gold = string.match(arg, "^(%d+)%s+([%d%.]+)$")
		itemID, gold = tonumber(itemID), tonumber(gold)
		if not itemID or not gold then
			self:Print("usage: /wr ah price <itemID> <gold>")
			return
		end
		self:SetPrice(itemID, math.floor(gold * 10000), "manual")
		self:Print(string.format("price set for %d: %s", itemID, self:Money(math.floor(gold * 10000))))
		return
	end

	self:Print("unknown auction command '" .. sub .. "'")
	self:Config("/wr ah — auction tab")
	self:Config("  ah list · ah import · ah probe · ah export")
	self:Config("  ah post <itemID> · ah postall <itemID> · ah postbag · ah plan <itemID>")
	self:Config("  ah price <itemID> <gold> · ah duration 12|24|48")
	self:Config("/wr scan — scan the auction house into the price book")
end

function WR:Diag()
	local done, total = self:Progress()
	self:Print("|cffffd200diagnostics|r")
	self:Config("addon " .. tostring(WR.version) .. " · client " ..
		tostring(select(2, GetBuildInfo())))
	self:Config("data build " .. tostring(Data and Data.generatedAt) ..
		" · character " .. tostring(Data and Data.character.name))
	self:Config(string.format("milestones %d · done %d · zones %d · routes %d", total, done,
		Data and #Data.zones or 0, Data and #Data.moneyRoutes or 0))
	self:Config("live unit level: " .. tostring(self:Level()))
	self:Config("tab: " .. tostring(self:DB().tab) .. " · panel " ..
		(_G.WarRoomFrame and (_G.WarRoomFrame:IsShown() and "shown" or "hidden") or "not built"))
	self:Config("build stage: " .. tostring(self.buildStage or "?") ..
		(self.buildError and (" · |cffff4040" .. tostring(self.buildError) .. "|r") or " · no error"))
	self:Config("scan: " .. tostring(self:ScanStatus()))
	-- the bag window can only move and use items if the client exposes these somewhere
	local function actionWhere(name)
		local api = _G.C_Container
		if api and type(api[name]) == "function" then return "C_Container." .. name end
		if type(_G[name]) == "function" then return "global " .. name end
		return "|cffff4040missing|r"
	end
	self:Config("containers: " .. actionWhere("PickupContainerItem") .. " · " ..
		actionWhere("UseContainerItem"))
	if self.UseItemStatus then self:Config("use item: " .. self:UseItemStatus()) end
	if self.UseApiReport then self:Config("use api: " .. self:UseApiReport()) end
	if self.GossipStatus then self:Config("banker gossip: " .. self:GossipStatus()) end
	if self.BankStatus then self:Config("bank: " .. self:BankStatus()) end
	if self.ClientBankUIStatus then
		self:Config("bank window: " .. self:ClientBankUIStatus())
	end
	if self.BagKeyStatus then
		self:Config("bag keys: " .. self:BagKeyStatus())
	end
	if self.BankPurchaseStatus then
		self:Config("bank purchase: " .. self:BankPurchaseStatus())
	end
	if self.TooltipStatus then self:Config("tooltip: " .. self:TooltipStatus()) end
	if self.BankSlotsReport then self:Config("bank slots: " .. self:BankSlotsReport()) end
	if self.BankProbeReport then
		local probe = self:BankProbeReport()
		if probe then self:Config("bank probe: " .. probe) end
	end
	if self.BankSizeReport then
		local size = self:BankSizeReport(-1)
		if size and size ~= "" then self:Config("bank size: " .. size) end
	end
	if type(self.actionBlocked) == "table" then
		local names = {}
		for name in pairs(self.actionBlocked) do names[#names + 1] = tostring(name) end
		table.sort(names)
		self:Config("blocked by client: " .. (#names > 0 and table.concat(names, " · ") or "none"))
	elseif self.blockWatcherUnsupported then
		self:Config("blocked-action watcher: disabled; subscribing is unsafe on this client")
		self:Config("XP attribution: combat-log listener removed; current-target auto-learning only runs when already reported dead at PLAYER_XP_UPDATE. Off-target and early updates are not attributed.")
		self:Config("blocked callsite: /wr taint captured the blocked LevelXP.lua combat-log RegisterEvent; a new client log is needed to verify the change")
	end
	self:Config("shopping filter: " .. self:ShopFilterSummary() .. " · " ..
		(#(self.QUALITY_FILTERS or {}) + #(self.CATEGORY_FILTERS or {})) .. " chips")
	self:Config("panel position: " .. (self:DB().position and "saved" or "default centre"))
	local sizeOk, width, height = pcall(function()
		return _G.WarRoomFrame and _G.WarRoomFrame:GetWidth(), _G.WarRoomFrame and _G.WarRoomFrame:GetHeight()
	end)
	if sizeOk and width then
		self:Config(string.format("panel size: %dx%d%s", math.floor(width), math.floor(height),
			self:DB().size and " (saved)" or " (default)"))
	end
	local bagScan = self.lastBagScan
	if bagScan then
		self:Config(string.format("bags: %d containers · %d slots · %d items · %d kinds",
			tonumber(bagScan.bags) or 0, tonumber(bagScan.bagSlots) or 0,
			tonumber(bagScan.itemsSeen) or 0, #(bagScan.items or {})))
	else
		self:Config("bags: not scanned yet")
	end
	self:Config("auction tab: " .. tostring(self.ahAnchor or "not attached"))
	local on = {}
	for _, key in ipairs(self.TabKeys or {}) do
		if self:TabEnabled(key) then on[#on + 1] = key end
	end
	self:Config("tabs on: " .. (#on > 0 and table.concat(on, ", ") or "none") ..
		" · panel " .. tostring(_G.WarRoomFrame and _G.WarRoomFrame:GetWidth() or "?") .. "px wide")
	if self.discardedAt then
		self:Config("panel: rebuilt from scratch after a client anchor refusal")
	end
	self:Config("minimap button: " .. tostring(self:DB().minimap ~= false) ..
		" · angle " .. tostring(self:DB().minimapAngle))
end

function WR:Help()
	self:Print("|cffffd200commands|r")
	self:Config("/wr — open or close the panel")
	self:Config("/wr next — the single next move")
	self:Config("/wr level · gear · profs · money — chat views")
	self:Config("/wr hunt or /wr history — open Hunt History")
	self:Config("/wr done <n|key> · skip <n|key> · reset")
	self:Config("/wr ah — Auction tab · /wr scan — native AH scan · /wr ah import — optional Auctionator import · ah post <itemID>")
	self:Config("/wr ah postall <itemID> · ah postbag · ah duration 12|24|48")
	self:Config("/wr fishing [hud|gear|chef|journal|stats|guide|audio|masteries|more]")
	self:Config("/wr fishing goal casts|catches|unique <number> · fishing lure auto|<itemID>")
	self:Config("/wr fishing alerts on|off · fishing reset")
	self:Config("/wr fishing show|hide|widget · compact HUD (also /wr fishhud show)")
	self:Config("/wr fishing bind CTRL-F|off · cast/catch hotkey; /wr fishing size <w> <h>|reset")
	self:Config("/wr fishing with no option also shows the compact HUD")
	self:Config("/wr tabs — list tabs · tabs <name> on|off · tabs all · tabs reset")
	self:Config("/wr status · diag · taint · help (taint gives safe blocked-action logging steps)")
	self:Config("/wr curtains · windows — live bag/bank cover geometry and top-level windows " ..
		"(the two screenshots of text to send with a black-screen report)")
	self:Config("/wr button · buttonpos · angle <degrees> · resetpos (panel)")
	self:Config("/wr size · size reset · size <width> <height>")
	self:Config("/wr reload (re-reads every addon, like /reload)")
	self:Config("Inventory UI is disabled for now; use Bagnon (or Blizzard's bags).")
	self:Config("/wr xp [show|hide|toggle|settings] — Level XP HUD and mob XP estimates · /wr import now — optional secondary Auctionator price import")
	self:Config("/wr bankslots <n> — pin the bank grid size when the client lies · bankslots auto")
	self:Config("/wr use — exact bag/slot secure /use on right-click · at the personal or Guild Bank, " ..
		"right-click transfers through Blizzard's native secure item handlers · use force is diagnostic only · " ..
		"use openbag keeps the client's bag window open")
	self:Config("Bagnon owns inventory windows while WarRoom's custom bags are disabled.")
	self:Config("/wr scanchar — read this character and fit the panel to it")
	self:Config("/wr shop [rare|epic|helm|all] — the shopping filter chips, in chat")
	self:Config("/wr price <itemID|link> — what the scan knows about one item")
end

-- ------------------------------------------------------------------ slash

local function UseWarRoomBags(self)
	local db = self:DB()
	db.leaveClientBags = false
	if self.TakeOverBagKeys then pcall(function() self:TakeOverBagKeys() end) end
	if self.HookBlizzardFrames then pcall(function() self:HookBlizzardFrames() end) end
end

local COMMANDS = {
	[""] = function(self) if self.Toggle then self:Toggle() end end,
	button = function(self)
		local shown = self:MinimapButton()
		self:Print("minimap button " .. (shown and "shown" or "hidden"))
	end,
	minimap = function(self)
		local shown = self:MinimapButton()
		self:Print("minimap button " .. (shown and "shown" or "hidden"))
	end,
	import = function(self, rest)
		rest = tostring(rest or "now"):lower():gsub("^%s+", ""):gsub("%s+$", "")
		if rest == "off" or rest == "disable" or rest == "on" or rest == "enable" then
			self:DB().autoCheckerImport = false
			self:Print("automatic Auctionator imports are disabled; use /wr import now for an optional manual import")
			return
		end
		local checker = _G.WarRoomChecker
		if checker and checker.ImportAuctionatorPrices then
			local count = checker:ImportAuctionatorPrices(false)
			if self.Refresh then self:Refresh() end
			self:Print("imported items currently available: " .. tostring(count or 0))
		else self:Print("Auctionator importer is not ready") end
	end,
	xp = function(self, rest)
		local xp = _G.WarRoomXP
		if not xp or not xp.BuildFrame then self:Print("XP HUD is unavailable"); return end
		local f = xp.BuildFrame()
		local action = tostring(rest or "toggle"):lower()
		if action == "settings" and xp.ShowSettings then
			xp:ShowSettings()
		elseif action == "show" and xp.SetVisible then
			xp:SetVisible(true)
		elseif action == "hide" and xp.SetVisible then
			xp:SetVisible(false)
		elseif action == "toggle" and xp.SetVisible then
			xp:SetVisible(not f:IsShown())
		else self:Print("usage: /wr xp [show|hide|toggle|settings]") end
	end,
	next = function(self) self:ChatNext() end,
	level = function(self) self:ChatLevel() end,
	gear = function(self) self:ChatGear() end,
	profs = function(self) self:ChatProfs() end,
	prof = function(self) self:ChatProfs() end,
	money = function(self) self:ChatMoney() end,
	hunt = function(self) self:ShowTab("hunt") end,
	history = function(self) self:ShowTab("hunt") end,
	fish = function(self) self:ChatMoney() end,
	fishing = function(self, rest)
		if self.HandleFishingCommand then self:HandleFishingCommand(rest)
		else self:Print("Fishing module missing") end
	end,
	status = function(self) self:ChatStatus() end,
	taint = function(self)
		self:Print("the Blizzard popup names MavoAddondon but does not expose the blocked function")
		self:Config("run /console taintLog 2, then /reload and reproduce the popup once")
		self:Config("inspect Logs/taint.log for the MavoAddondon blocked-action entry; disable logging with /console taintLog 0")
		self:Config("send the matching log lines to identify the exact file, function, and protected action")
	end,
	size = function(self, rest) self:SizeCommand(rest) end,
	reload = function(self) self:ReloadUI() end,
	reloadui = function(self) self:ReloadUI() end,
	rebuild = function(self) self:Rebuild() end,
	scanchar = function(self) self:ScanCharacter() end,
	shop = function(self, rest) self:ShopCommand(rest) end,
	shopfilter = function(self, rest) self:ShopCommand(rest) end,
	scanme = function(self) self:ScanCharacter() end,
	refresh = function(self) self:Rebuild() end,
	tabs = function(self, rest) self:TabsCommand(rest) end,
	tab = function(self, rest) self:TabsCommand(rest) end,
	resetpos = function(self) self:ResetPanelPosition() end,
	buttonpos = function(self) self:MinimapReset() end,
	price = function(self, rest) self:PriceReport(rest) end,
	bags = function(self, rest)
		if self.customBagsDisabled then
			self:Print("custom bags are disabled; use Bagnon (or the Blizzard bag UI)")
			return
		end
		rest = string.lower(tostring(rest or "")):gsub("%s+$", "")
		if rest == "client" or rest == "blizzard" then
			local db = self:DB()
			db.leaveClientBags = not db.leaveClientBags
			self:TakeOverBagKeys(); self:HookBlizzardFrames(); self:CloseBags()
			self:Print(db.leaveClientBags and "client bag UI enabled" or "custom bag UI enabled")
			return
		end
		UseWarRoomBags(self)
		if self.ToggleBags then self:ToggleBags() end
	end,
	bag = function(self)
		if self.customBagsDisabled then self:Print("custom bags are disabled; use Bagnon (or the Blizzard bag UI)"); return end
		UseWarRoomBags(self)
		if self.ToggleBags then self:ToggleBags() end
	end,
	bank = function(self)
		if self.customBagsDisabled then self:Print("custom bank UI is disabled; use Bagnon (or the Blizzard bank UI)"); return end
		if not self.OpenBags then return end
		self:OpenBags("bank")
		if self.BankIsOpen and self:BankIsOpen() then
			self:Print("live bank " .. GREY .. "- click an item to take it out|r")
		elseif self.BankSnapshot and self:BankSnapshot() then
			self:Print("the bank is closed " .. GREY .. "- this is the snapshot (" .. tostring(self:BankStatus()) .. ")|r")
		else
			self:Print(GREY .. "the bank has not been opened yet: right-click a banker, click the deposit option, and this pane fills itself|r")
		end
	end,
	scan = function(self) self:StartScan() end,
	stopscan = function(self) self:FinishScan("stopped by command") end,
	curtains = function(self)
		if not self.CurtainReport then self:Print("no curtain report") return end
		for _, line in ipairs(self:CurtainReport()) do self:Config(line) end
	end,
	windows = function(self)
		if not self.WindowReport then self:Print("no window report") return end
		for _, line in ipairs(self:WindowReport()) do self:Config(line) end
	end,
	bagviews = function(self, rest) self:BagViewCommand(rest) end,
	bankslots = function(self, rest) self:BankSlotsCommand(rest) end,
	banksize = function(self, rest) self:BankSlotsCommand(rest) end,
	-- one item, every way in, what this client says to each: the report that answers "why did
	-- my right click do nothing" without a round trip
	use = function(self, rest) self:UseTrialCommand(rest) end,
	diag = function(self) self:Diag() end,
	help = function(self) self:Help() end,
	reset = function(self) self:Reset(); self:Print("milestones reset") end,
}

local function OnCommand(input)
	local ok, err = pcall(function()
		local cmd, rest = string.match(tostring(input or ""), "^(%S*)%s*(.-)$")
		cmd = string.lower(cmd or "")
		rest = tostring(rest or ""):gsub("%s+$", "")

		if cmd == "angle" then
			WarRoom:MinimapAngle(rest)
			return
		end

		if cmd == "ah" or cmd == "auction" then
			WarRoom:AhCommand(rest)
			return
		end

		if cmd == "done" or cmd == "skip" then
			local milestone = WarRoom:FindMilestone(rest)
			if not milestone then
				WarRoom:Print("no milestone matches '" .. rest .. "'")
				return
			end
			if cmd == "done" then
				WarRoom:MarkDone(milestone.key)
			else
				WarRoom:MarkSkipped(milestone.key)
			end
			WarRoom:Print(string.format("%s: %s", cmd, milestone.title))
			if WarRoom.Refresh and _G.WarRoomFrame and _G.WarRoomFrame:IsShown() then
				WarRoom:Refresh()
			end
			return
		end

		local handler = COMMANDS[cmd]
		if handler then
			handler(WarRoom, rest)
		else
			WarRoom:Print("unknown command '" .. cmd .. "'")
			WarRoom:Help()
		end
	end)
	if not ok then
		WarRoom:Print("|cffff4040command failed:|r " .. tostring(err))
	end
end

SLASH_WARROOM1 = "/wr"
SLASH_WARROOM2 = "/warroom"
SlashCmdList["WARROOM"] = OnCommand

-- ------------------------------------------------------------------ events

local events = CreateFrame("Frame", "WarRoomEvents")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("BAG_UPDATE")

events:SetScript("OnEvent", function(_, event, arg1)
	pcall(function()
		if event == "ADDON_LOADED" and arg1 == ADDON then
			WarRoom:InitDB()
		elseif event == "BAG_UPDATE" then
			-- something was looted or sold: the bag sheet must not stay stale
			WarRoom.lastBagScan = nil
		elseif event == "PLAYER_LEVEL_UP" then
			if WarRoom.ScanCharacter then WarRoom:ScanCharacter() end
			if _G.WarRoomFrame and _G.WarRoomFrame:IsShown() and WarRoom.Refresh then WarRoom:Refresh() end
		elseif event == "PLAYER_LOGIN" then
			WarRoom:InitDB()
			if WarRoom.Build then
				WarRoom:Build()
			end
			-- Treat the live character as authoritative on every login/reload; saved
			-- workbook-era level and profession snapshots are only fallbacks.
			if WarRoom.ScanCharacter then WarRoom:ScanCharacter() end
			if WarRoom.Refresh then WarRoom:Refresh() end
			if WarRoom.MinimapButton then
				WarRoom:MinimapButton(WarRoom:DB().minimap ~= false)
			end
			WarRoom:Print("ready — /wr opens the panel, /wr help lists commands")
		end
	end)
end)
