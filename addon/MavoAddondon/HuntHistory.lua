-- Hunt History: record targeted creature deaths and self-loot without subscribing to
-- COMBAT_LOG_EVENT_UNFILTERED (that event is blocked by the current Forever client).
local ADDON, WR = ...
if type(WR) ~= "table" then WR = _G.WarRoom end
_G.WarRoom = WR

local function Number(value)
	local ok, result = pcall(tonumber, value)
	return ok and result or nil
end

local function HuntDB(self)
	local db = self:DB()
	db.huntHistory = type(db.huntHistory) == "table" and db.huntHistory or {}
	local history = db.huntHistory
	history.zones = type(history.zones) == "table" and history.zones or {}
	return history
end

local function Now()
	if type(_G.GetTime) == "function" then
		local ok, value = pcall(_G.GetTime)
		if ok and type(value) == "number" then return value end
	end
	return time and time() or 0
end

local function SafeUnit(fn, unit)
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, unit)
	if ok then return value end
	return nil
end

local function CurrentPlace()
	local zone = SafeUnit(_G.GetZoneText)
	local area = SafeUnit(_G.GetSubZoneText)
	if type(zone) ~= "string" or zone == "" then zone = "Unknown Zone" end
	if type(area) ~= "string" or area == "" then area = zone end
	return zone, area
end

local function TargetInfo()
	local guid = SafeUnit(_G.UnitGUID, "target")
	local name = SafeUnit(_G.UnitName, "target")
	if type(name) ~= "string" or name == "" or not guid then return nil end
	local level = Number(SafeUnit(_G.UnitLevel, "target"))
	if level and level < 1 then level = nil end
	return { guid = guid, name = name, level = level }
end

local function IsTargetDead()
	local dead = SafeUnit(_G.UnitIsDeadOrGhost, "target")
	if dead then return true end
	local health = Number(SafeUnit(_G.UnitHealth, "target"))
	return health ~= nil and health <= 0
end

function WR:HuntHistoryDB()
	return HuntDB(self)
end

function WR:HuntZones()
	local zones, history = {}, HuntDB(self)
	for zoneName, zone in pairs(history.zones) do
		local kills = 0
		for _, area in pairs(type(zone) == "table" and zone.areas or {}) do
			for _, mob in pairs(type(area) == "table" and area.mobs or {}) do
				kills = kills + (Number(mob.kills) or 0)
			end
		end
		if kills > 0 then zones[#zones + 1] = { name = tostring(zoneName), kills = kills } end
	end
	table.sort(zones, function(a, b) return a.name:lower() < b.name:lower() end)
	return zones
end

function WR:HuntAreas(zoneName)
	local areas, history = {}, HuntDB(self)
	local zone = history.zones[zoneName]
	for areaName, area in pairs(type(zone) == "table" and zone.areas or {}) do
		local kills = 0
		for _, mob in pairs(type(area) == "table" and area.mobs or {}) do
			kills = kills + (Number(mob.kills) or 0)
		end
		if kills > 0 then areas[#areas + 1] = { name = tostring(areaName), kills = kills } end
	end
	table.sort(areas, function(a, b) return a.name:lower() < b.name:lower() end)
	return areas
end

function WR:SetHuntZone(zoneName)
	local history = HuntDB(self)
	local found = false
	for _, zone in ipairs(self:HuntZones()) do if zone.name == zoneName then found = true; break end end
	if not found then return false end
	history.selectedZone = zoneName
	local areas = self:HuntAreas(zoneName)
	local selected = false
	for _, area in ipairs(areas) do if area.name == history.selectedArea then selected = true end end
	if not selected then history.selectedArea = areas[1] and areas[1].name or nil end
	if self.Refresh then self:Refresh() end
	return true
end

function WR:SetHuntArea(areaName)
	local history = HuntDB(self)
	local zoneName = history.selectedZone
	local found = false
	for _, area in ipairs(self:HuntAreas(zoneName)) do if area.name == areaName then found = true; break end end
	if not found then return false end
	history.selectedArea = areaName
	if self.Refresh then self:Refresh() end
	return true
end

local function LevelLabel(levels)
	local list = {}
	for level, count in pairs(type(levels) == "table" and levels or {}) do
		if (Number(count) or 0) > 0 then
			local value = Number(level)
			if value then list[#list + 1] = value end
		end
	end
	table.sort(list)
	local text = {}
	for _, level in ipairs(list) do text[#text + 1] = tostring(level) end
	if #text == 0 then return "level unknown" end
	return "level" .. (#text == 1 and " " or "s ") .. table.concat(text, ", ")
end

local function CountKeys(value)
	local count = 0
	for _ in pairs(type(value) == "table" and value or {}) do count = count + 1 end
	return count
end

function WR:HuntHistoryRows()
	local history = HuntDB(self)
	local zones = self:HuntZones()
	if #zones == 0 then
		return {
			{ title = "Hunt History", detail = "No kills recorded yet. Target normal creatures as you hunt; kills are grouped by zone and subzone.", kind = "info" },
			{ title = "Tracking note", detail = "The addon records targeted mob deaths from target-health/XP events and reads your self-loot messages. It does not use the blocked combat-log event.", kind = "info" },
		}
	end
	local zoneName = history.selectedZone
	local zoneExists = false
	for _, zone in ipairs(zones) do if zone.name == zoneName then zoneExists = true end end
	if not zoneExists then zoneName = zones[1].name; history.selectedZone = zoneName end
	local areas = self:HuntAreas(zoneName)
	local areaName = history.selectedArea
	local areaExists = false
	for _, area in ipairs(areas) do if area.name == areaName then areaExists = true end end
	if not areaExists then areaName = areas[1] and areas[1].name or zoneName; history.selectedArea = areaName end
	local area = history.zones[zoneName] and history.zones[zoneName].areas and history.zones[zoneName].areas[areaName]
	local mobs = {}
	for mobName, mob in pairs(type(area) == "table" and area.mobs or {}) do
		mobs[#mobs + 1] = { name = tostring(mobName), data = mob }
	end
	table.sort(mobs, function(a, b)
		local ak, bk = Number(a.data.kills) or 0, Number(b.data.kills) or 0
		if ak ~= bk then return ak > bk end
		return a.name:lower() < b.name:lower()
	end)
	local rows = {
		{ title = "Hunt History · " .. zoneName .. " / " .. areaName, detail = "Kills are grouped by mob and exact observed level. Loot rate is observed loot events divided by recorded kills; market prices are read live from the AH price book.", kind = "info" },
	}
	if #mobs == 0 then
		rows[#rows + 1] = { title = "No kills in this place yet", detail = "Choose a zone and subzone above, then hunt a few targeted mobs.", kind = "info" }
		return rows
	end
	for _, entry in ipairs(mobs) do
		local mobName, mob = entry.name, entry.data
		local kills = math.max(0, Number(mob.kills) or 0)
		rows[#rows + 1] = {
			title = mobName .. " · " .. LevelLabel(mob.levels),
			detail = tostring(kills) .. (kills == 1 and " kill" or " kills") .. " · " .. CountKeys(mob.loot) .. " loot types",
			kind = "info",
		}
		local loot = {}
		for itemKey, item in pairs(type(mob.loot) == "table" and mob.loot or {}) do
			if type(item) == "table" then
				local hits = math.max(0, Number(item.hits) or 0)
				local quantity = math.max(0, Number(item.quantity) or 0)
				local rate = kills > 0 and math.min(100, hits / kills * 100) or 0
				loot[#loot + 1] = { key = tostring(itemKey), data = item, hits = hits,
					quantity = quantity, rate = rate }
			end
		end
		table.sort(loot, function(a, b)
			if a.rate ~= b.rate then return a.rate > b.rate end
			if a.quantity ~= b.quantity then return a.quantity > b.quantity end
			return tostring(a.data.name or a.key):lower() < tostring(b.data.name or b.key):lower()
		end)
		for _, drop in ipairs(loot) do
			local item = drop.data
			local itemID = Number(item.itemID) or Number(drop.key)
			local meta = itemID and self.ItemInfo and self:ItemInfo(itemID) or nil
			local link = item.link or (meta and meta.link)
			local name = (meta and meta.name) or item.name or (itemID and ("item:" .. tostring(itemID))) or "Unknown item"
			local price = itemID and self:PriceEntry(itemID) or nil
			local vendor = meta and Number(meta.sellPrice) or Number(item.vendorPrice)
			local money = self.Money or function(_, copper) return tostring(copper or "?") .. "c" end
			local moneyText = "AH " .. (price and price.value and self:PriceText(price.value) or "not scanned") ..
				" · vendor " .. (vendor and vendor > 0 and money(self, vendor) or "unknown")
			rows[#rows + 1] = {
				title = tostring(name) .. " x" .. tostring(drop.quantity) ..
					string.format(" (%.0f%%)", drop.rate),
				detail = string.format("Observed on %d/%d kills · %s", drop.hits, kills, moneyText),
				kind = "hunt-loot", itemID = itemID, link = link, icon = meta and meta.texture,
				price = price and price.value or nil, vendorPrice = vendor,
			}
		end
	end
	rows[#rows + 1] = { title = "Loot and prices", detail = "The item hyperlink is saved from self-loot when available; AH prices refresh from each completed scan. Vendor value comes from the client item record. Missing prices are shown as not scanned, not estimated.", kind = "info" }
	return rows
end

local function LootSelf(message, sender)
	if type(message) == "string" then
		for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF" }) do
			local template = _G[key]
			if type(template) == "string" then
				local prefix = template:match("^(.-)%%")
				if prefix and prefix ~= "" and message:sub(1, #prefix) == prefix then return true end
			end
		end
	end
	local player = SafeUnit(_G.UnitName, "player")
	return type(sender) == "string" and type(player) == "string" and
		(sender == player or sender:match("^([^%-]+)") == player)
end

local function EnsureMobRecord(self, info)
	local history = HuntDB(self)
	local zoneName, areaName = CurrentPlace()
	local zone = history.zones[zoneName]
	if type(zone) ~= "table" then zone = { areas = {} }; history.zones[zoneName] = zone end
	zone.areas = type(zone.areas) == "table" and zone.areas or {}
	local area = zone.areas[areaName]
	if type(area) ~= "table" then area = { mobs = {} }; zone.areas[areaName] = area end
	area.mobs = type(area.mobs) == "table" and area.mobs or {}
	local mob = area.mobs[info.name]
	if type(mob) ~= "table" then mob = { kills = 0, levels = {}, loot = {} }; area.mobs[info.name] = mob end
	mob.kills = math.max(0, Number(mob.kills) or 0) + 1
	mob.levels = type(mob.levels) == "table" and mob.levels or {}
	if info.level then
		local key = tostring(info.level)
		mob.levels[key] = math.max(0, Number(mob.levels[key]) or 0) + 1
	end
	mob.loot = type(mob.loot) == "table" and mob.loot or {}
	return mob, zoneName, areaName
end

local seenGUIDs = {}
local lastKill
local function RecordTargetKill(self)
	if not IsTargetDead() then return false end
	local info = TargetInfo()
	if not info then return false end
	if seenGUIDs[info.guid] then return false end
	seenGUIDs[info.guid] = true
	-- Bound the transient duplicate guard during very long sessions.
	local count = 0
	for _ in pairs(seenGUIDs) do count = count + 1 end
	if count > 500 then seenGUIDs = { [info.guid] = true } end
	local mob, zoneName, areaName = EnsureMobRecord(self, info)
	lastKill = { mob = mob, at = Now(), zone = zoneName, area = areaName }
	local history = HuntDB(self)
	if not history.selectedZone then history.selectedZone = zoneName end
	if history.selectedZone == zoneName and not history.selectedArea then history.selectedArea = areaName end
	if self.GetTab and self:GetTab() == "hunt" and self.Refresh then self:Refresh() end
	return true
end

local events = CreateFrame("Frame", "WarRoomHuntHistoryEvents")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT",
	"UNIT_HEALTH", "PLAYER_XP_UPDATE", "CHAT_MSG_COMBAT_HOSTILE_DEATH", "CHAT_MSG_LOOT" }) do
	pcall(function() events:RegisterEvent(event) end)
end
events:SetScript("OnEvent", function(_, event, ...)
	local args = { ... }
	pcall(function()
		if event == "ADDON_LOADED" then
			if args[1] == ADDON then HuntDB(WR) end
		elseif event == "PLAYER_LOGIN" then
			HuntDB(WR)
		elseif event == "UNIT_HEALTH" then
			if args[1] == "target" then RecordTargetKill(WR) end
		elseif event == "PLAYER_XP_UPDATE" or event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
			RecordTargetKill(WR)
		elseif event == "CHAT_MSG_LOOT" then
			local message, sender = args[1], args[2]
			if not LootSelf(message, sender) or type(lastKill) ~= "table" or Now() - lastKill.at > 30 then return end
			if type(message) ~= "string" then return end
			for link in message:gmatch("(|Hitem:[^|]+|h%[[^%]]-%]|h)") do
				local itemID = Number(link:match("|Hitem:(%d+)"))
				if itemID then
					local name = link:match("|h%[(.-)%]|h") or ("item:" .. tostring(itemID))
					local linkStart = message:find(link, 1, true)
					local quantity = 1
					if linkStart then
						local tail = message:sub(linkStart + #link):gsub("^|r", "")
						quantity = Number(tail:match("^%s*x(%d+)")) or 1
					end
					local recordKey = tostring(itemID)
					local item = lastKill.mob.loot[recordKey]
					if type(item) ~= "table" then
						item = { itemID = itemID, name = name, link = link, quantity = 0, hits = 0 }
						lastKill.mob.loot[recordKey] = item
					end
					item.name, item.link = name, link
					item.quantity = (Number(item.quantity) or 0) + quantity
					item.hits = (Number(item.hits) or 0) + 1
					local meta = WR.ItemInfo and WR:ItemInfo(itemID)
					if meta and Number(meta.sellPrice) then item.vendorPrice = Number(meta.sellPrice) end
				end
			end
			if WR.GetTab and WR:GetTab() == "hunt" and WR.Refresh then WR:Refresh() end
		end
	end)
end)
