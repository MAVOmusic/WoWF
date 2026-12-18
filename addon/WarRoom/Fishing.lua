-- WarRoom / Fishing.lua — live fishing HUD state and safe item helpers.
-- The late-bite highlight is an estimated timing window: WoW exposes no public bobber-splash event.
-- All reference copy is generated from the independent WoWF fishing catalog.
-- No source-addon code, art, or voice assets are included.

local ADDON, WR = ...
if type(WR) ~= "table" then WR = _G.WarRoom or {} end
_G.WarRoom = WR

local Data = _G.WarRoomData
local GOLD, WHITE, GREY = "|cffffd200", "|cffffffff", "|cffb8b8b8"
local GREEN, RED = "|cff20ff20", "|cffff4040"
local FISHING_SPELL_ID = 7620
local SESSION_HISTORY_LIMIT = 12
local FISHING_HUD_WIDTH, FISHING_HUD_HEIGHT = 600, 180
local FISHING_HUD_MIN_WIDTH, FISHING_HUD_MIN_HEIGHT = 560, 160
local FISHING_BITE_WINDOW_SECONDS = 30
local FISHING_BOBBER_DETECT_GRACE_SECONDS = 4
local FISHING_BOBBER_MISSING_SECONDS = 1.5
local FISHING_HUD_MAX_WIDTH, FISHING_HUD_MAX_HEIGHT = 960, 420
local ZoneName
local function IsCombat() return _G.InCombatLockdown and InCombatLockdown() end


WR.FISHING_SUBTABS = {
    { id="hud", label="HUD" },
    { id="gear", label="Smart Gear" },
    { id="chef", label="Master Chef" },
    { id="journal", label="Catch Journal" },
    { id="stats", label="Stats & Goals" },
    { id="guide", label="Field Guide" },
    { id="audio", label="Audio & Loot" },
    { id="masteries", label="Masteries/Places" },
    { id="more", label="More" },
}

-- Bonuses are used only for these recognized classic item IDs. Unknown items remain
-- visible as candidates without a guessed Fishing value.
WR.FISHING_POLE_BONUS = {
    [12225]=3, [6365]=5, [285094]=15, [6367]=20,
    [19022]=25, [19970]=35, [6366]=15,
}
WR.FISHING_GEAR_BONUS = {
    [19972]=5, [19969]=5, [19971]=5,
}
WR.FISHING_LURE_BONUS = {
    [6529]=25, [6530]=50, [6811]=50, [291005]=60,
    [6532]=75, [7307]=75, [6533]=100,
}

local function Num(value)
    local ok, number = pcall(tonumber, value)
    return ok and number or nil
end

local function NameFromLink(link)
    if type(link) ~= "string" then return nil end
    return link:match("|h%[(.-)%]|h")
end

local function FishingDB(self)
    local db = self:DB()
    db.fishing = type(db.fishing) == "table" and db.fishing or {}
    local f = db.fishing
    f.lifetime = type(f.lifetime) == "table" and f.lifetime or { casts=0, catches=0 }
    f.lifetime.casts = math.max(0, Num(f.lifetime.casts) or 0)
    f.lifetime.catches = math.max(0, Num(f.lifetime.catches) or 0)
    f.byItem = type(f.byItem) == "table" and f.byItem or {}
    f.history = type(f.history) == "table" and f.history or {}
    f.goals = type(f.goals) == "table" and f.goals or {}
    f.goals.casts = math.max(1, Num(f.goals.casts) or 100)
    f.goals.catches = math.max(1, Num(f.goals.catches) or 50)
    f.goals.uniqueFish = math.max(1, Num(f.goals.uniqueFish) or 10)
    if f.alerts == nil then f.alerts = true end
    return f
end

function WR:ActiveFishingSubtab()
    local f = FishingDB(self)
    local id = f.subtab or "hud"
    for _, tab in ipairs(self.FISHING_SUBTABS) do
        if tab.id == id then return id end
    end
    f.subtab = "hud"
    return "hud"
end

function WR:SetFishingSubtab(id)
    for _, tab in ipairs(self.FISHING_SUBTABS) do
        if tab.id == id then
            FishingDB(self).subtab = id
            if self.Refresh then self:Refresh() end
            return true
        end
    end
    return false
end

local function NewSession()
    local now = time and time() or 0
    local zone
    if _G.GetRealZoneText then
        local ok, value = pcall(GetRealZoneText)
        if ok and type(value) == "string" then zone = value end
    end
    if not zone and _G.GetZoneText then
        local ok, value = pcall(GetZoneText)
        if ok and type(value) == "string" then zone = value end
    end
    return { startedAt=now, casts=0, catches=0, byZone={}, lastCastAt=nil,
        currentZone=zone or "Unknown", fish={} }
end

local function ArchiveSession(f, reason)
    local current = f.session
    if type(current) ~= "table" or (current.casts or 0) + (current.catches or 0) == 0 then
        f.session = nil
        return false
    end
    f.history[#f.history + 1] = {
        startedAt=current.startedAt, endedAt=time and time() or current.startedAt,
        casts=current.casts or 0, catches=current.catches or 0,
        zones=current.byZone or {}, reason=reason or "session ended",
    }
    while #f.history > SESSION_HISTORY_LIMIT do table.remove(f.history, 1) end
    f.session = nil
    return true
end

function WR:StartFishingSession(reason)
    local f = FishingDB(self)
    if f.session then ArchiveSession(f, reason or "reloaded") end
    f.session = NewSession()
    self.fishingPendingCast = nil
    self.fishingActiveCastGUID = nil
    self:SetFishingHotkeyMode(false)
    self:SetFishingNativeCastBarHidden(false)
    return f.session
end

function WR:EnsureFishingSession()
    local f = FishingDB(self)
    if type(f.session) ~= "table" then f.session = NewSession() end
    f.session.casts = math.max(0, Num(f.session.casts) or 0)
    f.session.catches = math.max(0, Num(f.session.catches) or 0)
    f.session.byZone = type(f.session.byZone) == "table" and f.session.byZone or {}
    f.session.fish = type(f.session.fish) == "table" and f.session.fish or {}
    return f, f.session
end

local function CurrentTime()
    if _G.GetTime then
        local ok, value = pcall(GetTime)
        if ok and type(value) == "number" then return value end
    end
    return time and time() or 0
end

function WR:RecordFishingCast(castGUID)
    local f, session = self:EnsureFishingSession()
    local now = CurrentTime()
    if castGUID and self.fishingActiveCastGUID == castGUID then return false end
    if session.lastCastAt and now - session.lastCastAt < 1.25 then return false end
    self.fishingActiveCastGUID = castGUID
    session.lastCastAt = now
    session.casts = session.casts + 1
    f.lifetime.casts = f.lifetime.casts + 1
    local zone = session.currentZone or "Unknown"
    session.byZone[zone] = session.byZone[zone] or { casts=0, catches=0 }
    session.byZone[zone].casts = session.byZone[zone].casts + 1
    self.fishingPendingCast = { startedAt=now, castGUID=castGUID, recorded=false }
    return true
end

local function IsSelfLoot(message, sender)
    -- Prefer the client's localized self-loot templates: some Forever builds
    -- provide a sender string that is not identical to UnitName("player").
    if type(message) == "string" then
        for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF" }) do
            local template = _G[key]
            if type(template) == "string" then
                local prefix = template:match("^(.-)%%")
                if prefix and prefix ~= "" and message:sub(1, #prefix) == prefix then return true end
            end
        end
    end
    local player
    if _G.UnitName then
        local ok, value = pcall(UnitName, "player")
        if ok and type(value) == "string" then player = value end
    end
    if type(sender) ~= "string" or sender == "" or not player then return false end
    local senderName = sender:match("^([^%-]+)") or sender
    local senderLower, playerLower = string.lower(senderName), string.lower(player)
    if senderLower == playerLower then return true end
    if senderLower:sub(1, #playerLower) == playerLower then
        local separator = senderLower:sub(#playerLower + 1, #playerLower + 1)
        return separator == " " or separator == "-"
    end
    return false
end

local FISHING_CLICK_BINDING = "CLICK WarRoomFishingCastButton:LeftButton"

local function PrettyFishingKey(key)
    if type(key) ~= "string" then return nil end
    return key:gsub("CTRL%-", "Ctrl+"):gsub("ALT%-", "Alt+")
        :gsub("SHIFT%-", "Shift+"):gsub("%-", "+")
end

local function FishingBindingKeys(self)
    local keys, queried = {}, false
    if _G.GetBindingKey then
        local ok, first, second = pcall(GetBindingKey, FISHING_CLICK_BINDING)
        queried = ok
        if ok then
            if type(first) == "string" and first ~= "" then keys[#keys + 1] = first end
            if type(second) == "string" and second ~= "" and second ~= first then keys[#keys + 1] = second end
        end
    end
    if not queried and self.fishingHotkeyBinding then
        keys[1] = self.fishingHotkeyBinding
    end
    return keys, queried
end

function WR:RefreshFishingHotkey()
    local keys = FishingBindingKeys(self)
    local labels = {}
    for _, key in ipairs(keys) do labels[#labels + 1] = PrettyFishingKey(key) or key end
    local newDisplay = #labels > 0 and table.concat(labels, " / ") or nil
    local changed = self.fishingHotkeyBinding ~= keys[1] or self.fishingHotkey ~= newDisplay
    self.fishingHotkeyBinding = keys[1]
    self.fishingHotkey = newDisplay
    self.fishingHotkeyBindings = keys
    if changed and self.fishingKeyMode == "catch" then
        self:SetFishingHotkeyMode(true)
    end
    return keys
end

local function CVarMatches(value, expected)
    local left, right = tonumber(value), tonumber(expected)
    if left and right then return math.abs(left - right) < 0.001 end
    return tostring(value) == tostring(expected)
end

function WR:PrepareFishingInteractCVars()
    if IsCombat() or not _G.GetCVar or not _G.SetCVar then return false end
    local flags = _G.Enum and Enum.SoftTargetEnableFlags
    local desired = {
        softTargetInteract = tostring(flags and flags.Any or 3),
        SoftTargetInteractArc = "2",
        SoftTargetInteractRange = "30",
    }
    self.fishingInteractCVarRestore = self.fishingInteractCVarRestore or {}
    for name, target in pairs(desired) do
        local ok, current = pcall(GetCVar, name)
        if ok and current ~= nil then
            local currentNumber, targetNumber = tonumber(current), tonumber(target)
            if currentNumber and targetNumber and currentNumber < targetNumber then
                local changed = pcall(SetCVar, name, target)
                if changed then
                    self.fishingInteractCVarRestore[name] = { original=current, applied=target }
                end
            end
        end
    end
    return true
end

function WR:RestoreFishingInteractCVars()
    local saved = self.fishingInteractCVarRestore
    if not saved then return end
    if not IsCombat() and _G.GetCVar and _G.SetCVar then
        for name, state in pairs(saved) do
            local ok, current = pcall(GetCVar, name)
            if ok and CVarMatches(current, state.applied) then
                pcall(SetCVar, name, state.original)
            end
        end
    end
    self.fishingInteractCVarRestore = nil
end

function WR:SetFishingHotkeyMode(catchMode)
    local hud = self.fishingHUD
    if not hud or not _G.ClearOverrideBindings then return false end
    local ok = pcall(ClearOverrideBindings, hud)
    if not ok then return false end
    if not catchMode then
        self.fishingKeyMode = "cast"
        self:RestoreFishingInteractCVars()
        return true
    end
    local keys = FishingBindingKeys(self)
    if #keys == 0 or not _G.SetOverrideBinding then
        self.fishingKeyMode = "cast"
        self:RestoreFishingInteractCVars()
        return false
    end
    self:PrepareFishingInteractCVars()
    local boundAny = false
    for _, key in ipairs(keys) do
        local bound, result = pcall(SetOverrideBinding, hud, true, key, "INTERACTTARGET")
        if bound and result ~= false then boundAny = true end
    end
    self.fishingKeyMode = boundAny and "catch" or "cast"
    if not boundAny then self:RestoreFishingInteractCVars() end
    return boundAny
end

local function FishingBobberSoftTargetGUID()
    if _G.UnitGUID then
        local ok, guid = pcall(UnitGUID, "softinteract")
        if ok and type(guid) == "string" and
            guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") == "35591" then
            return guid
        end
    end
    if _G.UnitName then
        local ok, name = pcall(UnitName, "softinteract")
        if ok and type(name) == "string" then
            local lower = string.lower(name)
            if lower:find("fishing bobber", 1, true) or lower == "bobber" then
                return "name:" .. lower
            end
        end
    end
    return nil
end

local function IsFishingBobberSoftTarget()
    return FishingBobberSoftTargetGUID() ~= nil
end

local function UpdateFishingBobberPresence(self, pending, now, softTargetChanged)
    if not pending or pending.bobberResolved or not pending.waitStartedAt then return end
    if not _G.UnitGUID and not _G.UnitName then return end
    local guid = FishingBobberSoftTargetGUID()
    if guid then
        pending.bobberSeen = true
        pending.bobberGUID = guid
        pending.bobberLastSeenAt = now
        pending.bobberMissingSince = nil
        return
    end
    if softTargetChanged and now - pending.waitStartedAt >= 0.75 then
        pending.bobberResolved = true
        pending.resolutionReason = "bobber_unavailable"
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
        return
    end
    -- Give the just-cast bobber time to appear as the soft-interact target.
    -- Once it has gone missing (or never becomes interactable), release Catch
    -- mode so the player's configured key can cast again after retracting/moving.
    if now - pending.waitStartedAt < FISHING_BOBBER_DETECT_GRACE_SECONDS then return end
    pending.bobberMissingSince = pending.bobberMissingSince or now
    if now - pending.bobberMissingSince >= FISHING_BOBBER_MISSING_SECONDS then
        pending.bobberResolved = true
        pending.resolutionReason = "bobber_unavailable"
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
    end
end

function WR:RecordFishingCatch(pending)
    pending = pending or self.fishingPendingCast
    if type(pending) ~= "table" or pending.recorded then return false end
    pending.recorded = true
    pending.bobberResolved = true
    self.fishingActiveCastGUID = nil
    self:SetFishingHotkeyMode(false)
    local f, session = self:EnsureFishingSession()
    local zone = session.currentZone or "Unknown"
    session.catches = session.catches + 1
    f.lifetime.catches = f.lifetime.catches + 1
    session.byZone[zone] = session.byZone[zone] or { casts=0, catches=0 }
    session.byZone[zone].catches = session.byZone[zone].catches + 1
    if self.fishingHUD then self:UpdateFishingHUD() end
    if self.GetTab and self:GetTab() == "fishing" and _G.WarRoomFrame and WarRoomFrame:IsShown() then
        self:Refresh()
    end
    return true
end

function WR:RecordFishingLoot(message, sender)
    local pending = self.fishingPendingCast
    if type(pending) ~= "table" then return false end
    if not IsSelfLoot(message, sender) then return false end
    if CurrentTime() - (pending.startedAt or 0) > 90 then
        self.fishingPendingCast = nil
        self.fishingActiveCastGUID = nil
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
        return false
    end
    if type(message) ~= "string" then return false end
    local ids, names = {}, {}
    pending.itemIDs = type(pending.itemIDs) == "table" and pending.itemIDs or {}
    for rawID in message:gmatch("|Hitem:(%d+)") do
        local itemID = tonumber(rawID)
        if itemID and not pending.itemIDs[itemID] and not ids[itemID] then
            ids[itemID] = true
            local name = NameFromLink(message:match("(|Hitem:" .. tostring(itemID) .. "[^|]*|h%[[^%]]-%]|h)"))
            if not name and self.ItemInfo then
                local ok, meta = pcall(function() return self:ItemInfo(itemID) end)
                if ok and type(meta) == "table" then name = meta.name end
            end
            names[itemID] = name or ("item:" .. tostring(itemID))
        end
    end
    if next(ids) == nil then return false end
    self:RecordFishingCatch(pending)

    local f, session = self:EnsureFishingSession()
    local zone = session.currentZone or "Unknown"
    for id in pairs(ids) do
        pending.itemIDs[id] = true
        local key = tostring(id)
        local record = f.byItem[key]
        if type(record) ~= "table" then
            record = { name=names[id], catches=0, zones={} }
            f.byItem[key] = record
        end
        record.name = record.name or names[id]
        record.catches = (Num(record.catches) or 0) + 1
        record.zones = type(record.zones) == "table" and record.zones or {}
        record.zones[zone] = (Num(record.zones[zone]) or 0) + 1
        record.lastCaughtAt = time and time() or 0
        session.fish[key] = (Num(session.fish[key]) or 0) + 1
    end
    if f.alerts and _G.PlaySound then
        pcall(function()
            local sound = _G.SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
            if sound then PlaySound(sound, "Master") end
        end)
    end
    if self.GetTab and self:GetTab() == "fishing" and _G.WarRoomFrame and WarRoomFrame:IsShown() then
        self:Refresh()
    end
    return true
end

function WR:FishingProfession(name)
    local wanted = string.lower(name)
    if _G.GetProfessions and _G.GetProfessionInfo then
        local ok, professions = pcall(function() return { GetProfessions() } end)
        if ok then
            for _, index in ipairs(professions) do
                if index then
                    local values = { pcall(GetProfessionInfo, index) }
                    if values[1] then
                        local profName = values[2]
                        local skill = Num(values[4])
                        local cap = Num(values[5])
                        if type(profName) == "string" and string.lower(profName) == wanted then
                            return { name=profName, skill=skill, cap=cap }
                        end
                    end
                end
            end
        end
    end
    -- Some Classic clients expose profession ranks through the skill-line API.
    if _G.GetNumSkillLines and _G.GetSkillLineInfo then
        local ok, count = pcall(GetNumSkillLines)
        if ok and type(count) == "number" then
            for index = 1, count do
                local values = { pcall(GetSkillLineInfo, index) }
                if values[1] and type(values[2]) == "string" and
                    string.lower(values[2]) == wanted then
                    return { name=values[2], skill=Num(values[4]), cap=Num(values[7]) }
                end
            end
        end
    end
    return nil
end

function WR:FishingInventory()
    local items = {}
    if not self.ScanBags then return items end
    local ok, bagItems = pcall(function() return self:ScanBags() end)
    if not ok or type(bagItems) ~= "table" then return items end
    for _, item in ipairs(bagItems) do
        local id, name = Num(item.itemID), string.lower(tostring(item.name or ""))
        local lureBonus = id and self.FISHING_LURE_BONUS[id]
        local poleBonus = id and self.FISHING_POLE_BONUS[id]
        local gearBonus = id and self.FISHING_GEAR_BONUS[id]
        local isLure = lureBonus or name:find("lure", 1, true) or name:find("bauble", 1, true)
            or name:find("nightcrawler", 1, true) or name:find("fish attractor", 1, true)
            or name:find("fish lens", 1, true)
        local isPole = poleBonus or (name:find("fishing", 1, true)
            and (name:find("pole", 1, true) or name:find("rod", 1, true)))
        local isGear = gearBonus or (name:find("fishing", 1, true) and not isLure and not isPole)
        if isLure or isPole or isGear then
            items[#items + 1] = {
                itemID=id, name=item.name, link=item.link, count=item.count,
                bagID=item.bagID, slotID=item.slotID,
                lureBonus=lureBonus, poleBonus=poleBonus, gearBonus=gearBonus,
                isLure=isLure and true or false, isPole=isPole and true or false,
                isGear=isGear and true or false,
            }
        end
    end
    table.sort(items, function(a, b)
        local av = a.lureBonus or a.poleBonus or a.gearBonus or 0
        local bv = b.lureBonus or b.poleBonus or b.gearBonus or 0
        if av ~= bv then return av > bv end
        return tostring(a.name) < tostring(b.name)
    end)
    return items
end

function WR:BestFishingLure(items)
    local f = FishingDB(self)
    items = items or self:FishingInventory()
    local manual = Num(f.selectedLure)
    if manual then
        for _, item in ipairs(items) do
            if item.itemID == manual and item.isLure then return item, true end
        end
        f.selectedLure = nil
    end
    local best
    for _, item in ipairs(items) do
        if item.isLure and (not best or (item.lureBonus or 0) > (best.lureBonus or 0)) then
            best = item
        end
    end
    return best, false
end

function WR:ChooseFishingLure(itemID)
    local f = FishingDB(self)
    f.selectedLure = Num(itemID)
    if f.selectedLure then
        local name = "item:" .. tostring(f.selectedLure)
        for _, item in ipairs(self:FishingInventory()) do
            if item.itemID == f.selectedLure then name = item.name; break end
        end
        self:Print("selected lure: " .. tostring(name) .. " (right-click its row to use it)")
    else
        self:Print("lure choice set to automatic highest-known bonus")
    end
    if self.Refresh then self:Refresh() end
end

function WR:EquipFishingRod(item)
    if not item or not item.link then return false end
    if _G.InCombatLockdown and InCombatLockdown() then
        self:Print("equip fishing poles after combat")
        return false
    end
    if not _G.EquipItemByName then
        self:Print("this client has no EquipItemByName; equip the pole from your bags")
        return false
    end
    local ok, err = pcall(EquipItemByName, item.link)
    if not ok then
        self:Print("could not equip " .. tostring(item.name) .. ": " .. tostring(err))
        return false
    end
    self:Print("equip requested: " .. tostring(item.name))
    return true
end

function WR:EquipFishingGear(item)
    if not item or not item.link then return false end
    if _G.InCombatLockdown and InCombatLockdown() then
        self:Print("equip fishing gear after combat")
        return false
    end
    if not _G.EquipItemByName then
        self:Print("this client has no EquipItemByName; equip the item from your bags")
        return false
    end
    local ok, err = pcall(EquipItemByName, item.link)
    if not ok then
        self:Print("could not equip " .. tostring(item.name) .. ": " .. tostring(err))
        return false
    end
    self:Print("equip requested: " .. tostring(item.name))
    return true
end

function WR:UseFishingLure(item)
    if not item or not item.bagID or not item.slotID then return false end
    if _G.InCombatLockdown and InCombatLockdown() then
        self:Print("apply fishing lures after combat")
        return false
    end
    local api = _G.C_Container
    local use = api and api.UseContainerItem or _G.UseContainerItem
    if type(use) ~= "function" then
        self:Print("lure use is unavailable on this client; use it from your bags")
        return false
    end
    local ok, err = pcall(use, item.bagID, item.slotID)
    if not ok then
        self:Print("could not use lure: " .. tostring(err))
        return false
    end
    self:Print("lure used — click your equipped fishing pole if the client asks for a target")
    return true
end

local function FishingSpellName()
    if _G.GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, FISHING_SPELL_ID)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    if _G.C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, FISHING_SPELL_ID)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return "Fishing"
end

local function MainHandLureApplied()
    if not _G.GetWeaponEnchantInfo then return false, false, nil end
    local ok, applied, expiration = pcall(GetWeaponEnchantInfo)
    local remaining = Num(expiration)
    if remaining and remaining > 0 then remaining = remaining / 1000 else remaining = nil end
    return ok and (applied == true or applied == 1), ok, remaining
end

local function FormatClock(seconds)
    seconds = math.max(0, math.floor((Num(seconds) or 0) + 0.5))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function FormatRemaining(seconds)
    seconds = Num(seconds)
    if not seconds or seconds <= 0 then return "Active" end
    return FormatClock(seconds)
end

local function AuraDescription(spellID)
    if _G.GetSpellDescription then
        local ok, description = pcall(GetSpellDescription, spellID)
        if ok and type(description) == "string" then return description end
    end
    if _G.C_Spell and C_Spell.GetSpellDescription then
        local ok, description = pcall(C_Spell.GetSpellDescription, spellID)
        if ok and type(description) == "string" then return description end
    end
    return ""
end

local function FishingEffects()
    local found = {}
    local function add(name, spellID, duration, expiration)
        if type(name) ~= "string" then return end
        local lower = string.lower(name)
        local description = string.lower(AuraDescription(spellID))
        local waterWalk = lower:find("water walking", 1, true) or lower:find("water-walking", 1, true)
            or lower:find("waterwalk", 1, true)
        local fishing = lower:find("fishing", 1, true) or lower:find("rumsey", 1, true)
            or lower:find("rum black label", 1, true) or description:find("fishing skill", 1, true)
        if not waterWalk and not fishing then return end
        local remaining
        expiration = Num(expiration)
        duration = Num(duration)
        if expiration and expiration > 0 then remaining = math.max(0, expiration - CurrentTime())
        elseif duration and duration > 0 then remaining = duration end
        local label
        if waterWalk then
            label = "Walk " .. FormatRemaining(remaining)
            if not found.waterWalk or (remaining or math.huge) > (found.waterWalkRemaining or math.huge) then
                found.waterWalk, found.waterWalkRemaining = label, remaining
            end
        else
            local bonus = description:match("increas%w*%s+fishing skill by%s+(%d+)")
                or description:match("(%d+)%s+fishing skill")
            if not bonus and lower:find("rumsey", 1, true) then bonus = "10" end
            label = "Fishing" .. (bonus and (" +" .. bonus) or "") .. " " .. FormatRemaining(remaining)
            if not found.food or (remaining or math.huge) > (found.foodRemaining or math.huge) then
                found.food, found.foodRemaining = label, remaining
            end
        end
    end

    if _G.C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for index = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
            if not ok or not aura then break end
            add(aura.name, aura.spellId, aura.duration, aura.expirationTime)
        end
    elseif _G.UnitAura then
        for index = 1, 40 do
            local ok, name, _, _, _, duration, expiration, _, _, _, spellID = pcall(UnitAura, "player", index, "HELPFUL")
            if not ok or not name then break end
            add(name, spellID, duration, expiration)
        end
    end
    return found
end

local function CastFishingMacro(lure, lureApplied)
    -- Keep the lure application and pole use in the same secure macro action.
    -- On clients that block the follow-up cast until the lure finishes applying,
    -- the next press sees the enchant and safely casts Fishing directly.
    if lure and lure.itemID and not lureApplied then
        return "/use item:" .. tostring(lure.itemID) .. "\n/use 16\n/cast " .. FishingSpellName()
    end
    return "/cast " .. FishingSpellName()
end

function WR:SetFishingNativeCastBarHidden(hidden)
    local names = { "PlayerCastingBarFrame", "CastingBarFrame", "OverlayPlayerCastingBarFrame" }
    if hidden then
        if IsCombat() then return false end
        self.fishingNativeCastBarHidden = true
        self.fishingNativeCastBars = self.fishingNativeCastBars or {}
        for _, name in ipairs(names) do
            local bar = _G[name]
            if bar and bar.unit == "player" and bar.SetAndUpdateShowCastbar
                and bar.showCastbar == true and not (bar.IsProtected and bar:IsProtected())
                and not bar.isInEditMode and not self.fishingNativeCastBars[bar] then
                local state = { original = bar.showCastbar, method = true }
                self.fishingNativeCastBars[bar] = state
                local ok = pcall(bar.SetAndUpdateShowCastbar, bar, false)
                if not ok or bar.showCastbar ~= false then self.fishingNativeCastBars[bar] = nil end
            end
            -- Older client frames may not expose Blizzard's supported setter.
            -- Hide only as a fallback, preserving whether they were visible.
            if bar and not self.fishingNativeCastBars[bar] then
                local wasShown = false
                if bar.IsShown then
                    local ok, value = pcall(bar.IsShown, bar)
                    wasShown = ok and value and true or false
                end
                if wasShown then
                    self.fishingNativeCastBars[bar] = { original = true }
                    self.fishingNativeCastBarHooks = self.fishingNativeCastBarHooks or {}
                    if not self.fishingNativeCastBarHooks[bar] and _G.hooksecurefunc then
                        local ok = pcall(hooksecurefunc, bar, "Show", function(frame)
                            if WR.fishingNativeCastBarHidden and frame.Hide then pcall(frame.Hide, frame) end
                        end)
                        self.fishingNativeCastBarHooks[bar] = ok and true or nil
                    end
                    if bar.Hide then pcall(bar.Hide, bar) end
                end
            end
        end
    else
        self.fishingNativeCastBarHidden = false
        for bar, state in pairs(self.fishingNativeCastBars or {}) do
            if state.method and bar.showCastbar == false and bar.SetAndUpdateShowCastbar then
                pcall(bar.SetAndUpdateShowCastbar, bar, state.original)
            elseif state.original and bar.Show then
                pcall(bar.Show, bar)
            end
        end
        self.fishingNativeCastBars = nil
        self.fishingNativeCastBarHidden = false
    end
    return true
end

local function HUDText(parent, name, size, anchor, x, y, justify)
    local text = parent:CreateFontString(name, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint(anchor, parent, anchor, x, y)
    text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size or 11, "")
    text:SetJustifyH(justify or "LEFT")
    text:SetTextColor(0.92, 0.88, 0.72, 1)
    return text
end

local function StyleStatusBox(box, name, color)
    box:SetSize(120, 36)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(box)
    bg:SetColorTexture(0.055, 0.065, 0.075, 0.96)
    box.background = bg
    local function border(points, dimension, value)
        local texture = box:CreateTexture(nil, "BORDER")
        for _, point in ipairs(points) do texture:SetPoint(point, box, point, 0, 0) end
        if dimension == "width" then texture:SetWidth(value) else texture:SetHeight(value) end
        texture:SetColorTexture(color[1], color[2], color[3], 0.9)
    end
    border({ "TOPLEFT", "TOPRIGHT" }, "height", 1)
    border({ "BOTTOMLEFT", "BOTTOMRIGHT" }, "height", 1)
    border({ "TOPLEFT", "BOTTOMLEFT" }, "width", 1)
    border({ "TOPRIGHT", "BOTTOMRIGHT" }, "width", 1)
    box.label = HUDText(box, name .. "Label", 10, "CENTER", 0, 0, "CENTER")
    box.label:SetWidth(108)
    if box.label.SetWordWrap then box.label:SetWordWrap(false) end
    return box
end

local function MakeStatusBox(parent, name, color)
    return StyleStatusBox(CreateFrame("Frame", name, parent), name, color)
end

local function LayoutFishingBoxes(hud)
    if not hud or not hud.cast or not hud.lureBox then return end
    local width = hud:GetWidth() or FISHING_HUD_WIDTH
    local gap, castWidth = 7, 140
    local content = math.max(520, width - 24)
    local statusWidth = math.max(110, (content - castWidth - gap * 3) / 3)
    local x = 12
    hud.cast:SetSize(castWidth, 36)
    hud.cast.label:SetWidth(castWidth - 12)
    hud.cast:ClearAllPoints()
    hud.cast:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", x, 10)
    x = x + castWidth + gap
    for _, box in ipairs({ hud.lureBox, hud.foodBox, hud.waterBox }) do
        box:SetSize(statusWidth, 36)
        box:ClearAllPoints()
        box:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", x, 10)
        box.label:SetWidth(statusWidth - 12)
        x = x + statusWidth + gap
    end
end

function WR:UpdateFishingHUD()
    local hud = self.fishingHUD
    if not hud then return end
    self:RefreshFishingHotkey()
    local _, session = self:EnsureFishingSession()
    local profession = self:FishingProfession("fishing")
    local skill, cap = profession and profession.skill or 0, profession and profession.cap or 0
    local zone = ZoneName()
    local now = CurrentTime()
    local pending = self.fishingPendingCast
    if pending and now - (pending.startedAt or 0) > 90 then
        self.fishingPendingCast = nil
        self.fishingActiveCastGUID = nil
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
        pending = nil
    end
    if pending and not pending.waitStartedAt and pending.channelStoppedAt and
        now - pending.channelStoppedAt >= 0.75 then
        pending.waitStartedAt = pending.channelStoppedAt + 0.75
        self:SetFishingHotkeyMode(true)
    end
    if pending and not pending.bobberResolved and pending.waitStartedAt and
        now - pending.waitStartedAt >= FISHING_BITE_WINDOW_SECONDS then
        pending.bobberResolved = true
        pending.timedOut = true
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
    end
    if pending then UpdateFishingBobberPresence(self, pending, now) end

    local width = hud:GetWidth() or FISHING_HUD_WIDTH
    hud.skill:SetText("Fishing  " .. tostring(skill) .. " / " .. tostring(cap > 0 and cap or "?") ..
        "       " .. tostring(session.casts) .. " casts · " .. tostring(session.catches) .. " catches")
    hud.skill:SetWidth(math.max(180, width - 210))
    if hud.skill.SetWordWrap then hud.skill:SetWordWrap(false) end

    local fraction, timerText, statusText = 1, "READY", "Ready · " .. zone
    local barColor = { 0.14, 0.67, 0.39, 1 }
    if pending and pending.bobberResolved then
        if pending.recorded then
            statusText = "Catch recorded · ready to cast · " .. zone
        elseif pending.resolutionReason == "bobber_unavailable" then
            statusText = "Bobber gone · ready to cast · " .. zone
        else
            statusText = "No bite · ready to cast · " .. zone
        end
        self:SetFishingNativeCastBarHidden(false)
    elseif pending and not pending.waitStartedAt then
        timerText = "CASTING"
        statusText = "Casting line · " .. zone
        self:SetFishingNativeCastBarHidden(true)
    elseif pending then
        self:SetFishingNativeCastBarHidden(true)
        local elapsed = math.max(0, now - pending.waitStartedAt)
        local remaining = math.max(0, FISHING_BITE_WINDOW_SECONDS - elapsed)
        fraction = remaining / FISHING_BITE_WINDOW_SECONDS
        timerText = FormatClock(remaining)
        if remaining <= FISHING_BITE_WINDOW_SECONDS / 2 then
            statusText = "Bite window estimate · press " .. tostring(self.fishingHotkey or "key") ..
                " to reel · " .. zone
        else
            statusText = "Fishing · press " .. tostring(self.fishingHotkey or "key") .. " to reel · " .. zone
        end
    else
        self:SetFishingNativeCastBarHidden(false)
    end
    hud.state:SetText(statusText)
    hud.state:SetWidth(math.max(180, width - 24))
    if hud.state.SetWordWrap then hud.state:SetWordWrap(false) end
    hud.state:SetJustifyH("RIGHT")
    hud.timer:SetText(timerText)
    hud.timer:SetWidth(54)
    if hud.timer.SetWordWrap then hud.timer:SetWordWrap(false) end

    local trackWidth = math.max(120, width - 84)
    hud.progressTrack:SetWidth(trackWidth)
    hud.skillBar:SetWidth(math.max(0, trackWidth * fraction))
    hud.skillBar:SetColorTexture(barColor[1], barColor[2], barColor[3], barColor[4])

    local items = self:FishingInventory()
    local lure = self:BestFishingLure(items)
    local lureApplied, _, lureSeconds = MainHandLureApplied()
    if lureApplied then
        local lureLabel = "Lure"
        if lure and type(lure.name) == "string" and string.lower(lure.name):find("bauble", 1, true) then
            lureLabel = "Baubles"
        elseif lure and type(lure.name) == "string" and string.lower(lure.name):find("nightcrawler", 1, true) then
            lureLabel = "Crawler"
        end
        hud.lureBox.label:SetText(lureLabel .. " " .. FormatClock(lureSeconds or 0))
        hud.lureBox.label:SetTextColor(0.98, 0.92, 0.62, 1)
    elseif lure then
        hud.lureBox.label:SetText("Lure ready")
        hud.lureBox.label:SetTextColor(0.92, 0.88, 0.72, 1)
    else
        hud.lureBox.label:SetText("Lure —")
        hud.lureBox.label:SetTextColor(0.65, 0.65, 0.65, 1)
    end

    local effects = FishingEffects()
    hud.foodBox.label:SetText(effects.food or "Food —")
    hud.foodBox.label:SetTextColor(effects.food and 0.98 or 0.65, effects.food and 0.92 or 0.65,
        effects.food and 0.62 or 0.65, 1)
    hud.waterBox.label:SetText(effects.waterWalk or "Water walk —")
    hud.waterBox.label:SetTextColor(effects.waterWalk and 0.98 or 0.65,
        effects.waterWalk and 0.92 or 0.65, effects.waterWalk and 0.62 or 0.65, 1)

    if (not pending or pending.bobberResolved) and lure and not lureApplied then
        local prefix = pending and pending.recorded and "Catch recorded · " or ""
        hud.state:SetText(prefix .. "Lure ready · " .. tostring(self.fishingHotkey or "key") ..
            " applies lure and casts · " .. zone)
    elseif (not pending or pending.bobberResolved) and lureApplied then
        local prefix = pending and pending.recorded and "Catch recorded · " or ""
        hud.state:SetText(prefix .. "Lure applied · press " .. tostring(self.fishingHotkey or "key") ..
            " to cast · " .. zone)
    end
    if hud.cast then
        local actionLabel
        if self.fishingKeyMode == "catch" then
            actionLabel = "Catch: "
        elseif lure and not lureApplied then
            actionLabel = "Lure: "
        else
            actionLabel = "Cast: "
        end
        hud.cast.label:SetText(actionLabel .. tostring(self.fishingHotkey or "set key"))
        hud.cast.label:SetWidth((hud.cast:GetWidth() or 140) - 12)
    end
    if not IsCombat() and hud.cast then
        hud.cast:SetAttribute("type", "macro")
        hud.cast:SetAttribute("macrotext", CastFishingMacro(lure, lureApplied))
        hud.cast:SetAttribute("useOnKeyDown", false)
    end
end

function WR:BuildFishingHUD()
    if self.fishingHUD or not _G.CreateFrame or not _G.UIParent then return self.fishingHUD end
    local ok, hud = pcall(CreateFrame, "Frame", "WarRoomFishingHUD", UIParent)
    if not ok or not hud then return nil end
    local f = FishingDB(self)
    local savedSize = type(f.hudSize) == "table" and f.hudSize or {}
    local width = math.max(FISHING_HUD_MIN_WIDTH, math.min(FISHING_HUD_MAX_WIDTH, Num(savedSize.width) or FISHING_HUD_WIDTH))
    local height = math.max(FISHING_HUD_MIN_HEIGHT, math.min(FISHING_HUD_MAX_HEIGHT, Num(savedSize.height) or FISHING_HUD_HEIGHT))
    hud:SetSize(width, height)
    hud:SetPoint("TOP", UIParent, "TOP", 0, -150)
    hud:SetFrameStrata("HIGH")
    hud:SetMovable(true)
    if hud.SetResizable then pcall(hud.SetResizable, hud, true) end
    if hud.SetResizeBounds then
        pcall(hud.SetResizeBounds, hud, FISHING_HUD_MIN_WIDTH, FISHING_HUD_MIN_HEIGHT,
            FISHING_HUD_MAX_WIDTH, FISHING_HUD_MAX_HEIGHT)
    else
        if hud.SetMinResize then pcall(hud.SetMinResize, hud, FISHING_HUD_MIN_WIDTH, FISHING_HUD_MIN_HEIGHT) end
        if hud.SetMaxResize then pcall(hud.SetMaxResize, hud, FISHING_HUD_MAX_WIDTH, FISHING_HUD_MAX_HEIGHT) end
    end
    if hud.SetClampedToScreen then pcall(hud.SetClampedToScreen, hud, true) end
    hud:EnableMouse(true)
    hud:RegisterForDrag("LeftButton")
    hud:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
    hud:SetScript("OnDragStop", function(frame) frame:StopMovingOrSizing() end)
    local bg = hud:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(hud)
    bg:SetColorTexture(0.035, 0.045, 0.055, 0.96)
    hud.skill = HUDText(hud, "WarRoomFishingHUDSkill", 13, "TOPLEFT", 12, -10)
    hud.state = HUDText(hud, "WarRoomFishingHUDState", 10, "TOPRIGHT", -12, -78, "RIGHT")
    local track = hud:CreateTexture(nil, "ARTWORK")
    track:SetPoint("TOPLEFT", hud, "TOPLEFT", 12, -54)
    track:SetHeight(10)
    track:SetColorTexture(0.16, 0.17, 0.18, 1)
    hud.progressTrack = track
    hud.skillBar = hud:CreateTexture(nil, "OVERLAY")
    hud.skillBar:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
    hud.skillBar:SetHeight(10)
    hud.skillBar:SetColorTexture(0.14, 0.67, 0.39, 1)
    hud.timer = HUDText(hud, "WarRoomFishingHUDTimer", 11, "TOPLEFT", 12, -54, "CENTER")
    hud.timer:ClearAllPoints()
    hud.timer:SetPoint("LEFT", track, "RIGHT", 8, 0)
    hud.state:SetWidth(width - 24)

    local function MakeSecure(name, width, label, x)
        local buttonOK, button = pcall(CreateFrame, "Button", name, hud, "SecureActionButtonTemplate")
        if not buttonOK or not button then return nil end
        button:SetSize(width, 34)
        button:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", x, 12)
        button:RegisterForClicks("LeftButtonUp")
        button:SetAttribute("useOnKeyDown", false)
        StyleStatusBox(button, name, { 0.72, 0.58, 0.2 })
        if button.SetHighlightTexture then
            local hover = button:CreateTexture(nil, "HIGHLIGHT")
            hover:SetAllPoints(button)
            hover:SetColorTexture(0.24, 0.34, 0.48, 0.28)
            button:SetHighlightTexture(hover)
        end
        button.label:SetText(label)
        return button
    end
    hud.cast = MakeSecure("WarRoomFishingCastButton", 140, "Cast", 12)
    hud.lureBox = MakeStatusBox(hud, "WarRoomFishingLureBox", { 0.18, 0.42, 0.95 })
    hud.foodBox = MakeStatusBox(hud, "WarRoomFishingFoodBox", { 0.9, 0.2, 0.18 })
    hud.waterBox = MakeStatusBox(hud, "WarRoomFishingWaterBox", { 0.2, 0.62, 0.9 })
    LayoutFishingBoxes(hud)
    local close = CreateFrame("Button", nil, hud, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", hud, "TOPRIGHT", 1, 1)
    close:SetScript("OnClick", function() hud:Hide() end)

    local resize = CreateFrame("Button", nil, hud)
    resize:SetSize(18, 18)
    resize:SetPoint("BOTTOMRIGHT", hud, "BOTTOMRIGHT", -2, 2)
    if resize.SetNormalTexture then resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") end
    if resize.SetHighlightTexture then resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight") end
    resize:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and not IsCombat() and hud.StartSizing then hud:StartSizing("BOTTOMRIGHT") end
    end)
    resize:SetScript("OnMouseUp", function()
        hud:StopMovingOrSizing()
        WR:SaveFishingHUDSize()
    end)
    hud:SetScript("OnSizeChanged", function()
        LayoutFishingBoxes(hud)
        WR:UpdateFishingHUD()
    end)
    self.fishingHUD = hud

    local existingKeys = FishingBindingKeys(self)
    if #existingKeys > 0 then
        self:RefreshFishingHotkey()
    elseif hud.cast and _G.SetBindingClick and not self.fishingHotkey then
        local existing = _G.GetBindingAction and GetBindingAction("CTRL-F") or ""
        if not existing or existing == "" or existing == FISHING_CLICK_BINDING then
            local bound, result = pcall(SetBindingClick, "CTRL-F", "WarRoomFishingCastButton", "LeftButton")
            if bound and result ~= false then
                self.fishingHotkeyBinding = "CTRL-F"
                self:RefreshFishingHotkey()
                if _G.SaveBindings then
                    local set = _G.GetCurrentBindingSet and GetCurrentBindingSet() or 2
                    pcall(SaveBindings, set)
                end
            end
        end
    end
    hud:Show()
    self:UpdateFishingHUD()
    hud:SetScript("OnUpdate", function(_, elapsed)
        hud.updateElapsed = (hud.updateElapsed or 0) + elapsed
        if hud.updateElapsed >= 0.5 then
            hud.updateElapsed = 0
            WR:UpdateFishingHUD()
        end
    end)
    return hud
end

function WR:SaveFishingHUDSize()
    local hud = self.fishingHUD
    if not hud then return end
    local f = FishingDB(self)
    f.hudSize = { width=math.floor(hud:GetWidth() + 0.5), height=math.floor(hud:GetHeight() + 0.5) }
end

function WR:SetFishingHUDSize(width, height)
    if IsCombat() then
        self:Print("resize the Fishing HUD after combat")
        return false
    end
    local hud = self:BuildFishingHUD()
    if not hud then return false end
    if width == "reset" or height == "reset" then
        width, height = FISHING_HUD_WIDTH, FISHING_HUD_HEIGHT
    elseif width == nil and height == nil then
        self:Print("Fishing HUD size: " .. math.floor(hud:GetWidth()) .. " x " .. math.floor(hud:GetHeight()) ..
            " · drag the bottom-right handle or use /wr fishing size <width> <height>")
        return true
    else
        width, height = Num(width), Num(height)
        if not width or not height then
            self:Print("usage: /wr fishing size <width> <height> · /wr fishing size reset")
            return false
        end
    end
    width = math.floor(math.max(FISHING_HUD_MIN_WIDTH, math.min(FISHING_HUD_MAX_WIDTH, width)))
    height = math.floor(math.max(FISHING_HUD_MIN_HEIGHT, math.min(FISHING_HUD_MAX_HEIGHT, height)))
    hud:SetSize(width, height)
    self:SaveFishingHUDSize()
    self:UpdateFishingHUD()
    self:Print("Fishing HUD resized to " .. width .. " x " .. height)
    return true
end

function WR:SetFishingHotkey(key)
    self:BuildFishingHUD()
    if not self.fishingHUD or not self.fishingHUD.cast then
        self:Print("the client did not provide a secure Fishing cast button")
        return false
    end
    if not _G.SetBindingClick then
        self:Print("hotkey binding API is unavailable on this client")
        return false
    end
    if IsCombat() then self:Print("set the fishing hotkey after combat"); return false end
    key = string.upper(tostring(key or "")):gsub("%s+", "")
    self:SetFishingHotkeyMode(false)
    local oldKeys = FishingBindingKeys(self)
    if key == "OFF" or key == "NONE" or key == "UNBIND" then
        if _G.SetBinding then
            for _, oldKey in ipairs(oldKeys) do pcall(SetBinding, oldKey) end
        end
        self.fishingHotkey, self.fishingHotkeyBinding, self.fishingHotkeyBindings = nil, nil, nil
    elseif key == "" or not key:match("^[A-Z0-9%-]+$") then
        self:Print("usage: /wr fishing bind CTRL-F (or bind off)")
        return false
    else
        local ok, result = pcall(SetBindingClick, key, "WarRoomFishingCastButton", "LeftButton")
        if not ok or result == false then self:Print("could not bind " .. key); return false end
        for _, oldKey in ipairs(oldKeys) do
            if oldKey ~= key and _G.SetBinding then pcall(SetBinding, oldKey) end
        end
        self.fishingHotkeyBinding = key
    end
    if _G.SaveBindings then
        local set = _G.GetCurrentBindingSet and GetCurrentBindingSet() or 2
        pcall(SaveBindings, set)
    end
    self:RefreshFishingHotkey()
    if self.fishingPendingCast and not self.fishingPendingCast.recorded
        and not self.fishingPendingCast.bobberResolved then
        self:SetFishingHotkeyMode(true)
    end
    self:UpdateFishingHUD()
    self:Print("fishing cast hotkey: " .. tostring(self.fishingHotkey or "off"))
    return true
end

function WR:FishingBarAction(index)
    local f = FishingDB(self)
    if index == 1 then
        self.lastBagScan = nil
        self:FishingInventory()
        self:Print("fishing gear and lure scan refreshed")
    elseif index == 2 then
        f.alerts = not f.alerts
        self:Print("catch sound alerts " .. (f.alerts and "on" or "off"))
    elseif index == 3 then
        ArchiveSession(f, "manual reset")
        f.session = NewSession()
        self.fishingPendingCast = nil
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
        self:Print("fishing session reset; lifetime journal preserved")
    elseif index == 4 then
        f.goals.catches = f.goals.catches + 25
        self:Print("catch goal raised to " .. tostring(f.goals.catches))
    else
        self:Print("/wr fishing [hud|gear|chef|journal|stats|guide|audio|masteries|more]")
        self:Print("Your fishing key applies a lure first when needed, casts on the next press, then catches with the same key. Drag the lower-right grip to resize.")
    end
    if self.Refresh then self:Refresh() end
end

local function DetailRows(page)
    local result = {}
    for _, entry in ipairs(page and page.rows or {}) do
        result[#result + 1] = {
            title=WHITE .. tostring(entry.title or "") .. "|r",
            detail=GREY .. tostring(entry.detail or "") .. "|r",
            kind="fishing-reference",
        }
    end
    return result
end

local function Push(list, title, detail, kind, fields)
    local row = { title=title, detail=detail or "", kind=kind or "info" }
    if fields then for key, value in pairs(fields) do row[key] = value end end
    list[#list + 1] = row
end

local function FindReference(id)
    for _, page in ipairs(Data and Data.fishingReference and Data.fishingReference.pages or {}) do
        if page.id == id then return page end
    end
end

ZoneName = function()
    if _G.GetRealZoneText then
        local ok, value = pcall(GetRealZoneText)
        if ok and type(value) == "string" and value ~= "" then return value end
    end
    if _G.GetZoneText then
        local ok, value = pcall(GetZoneText)
        if ok and type(value) == "string" and value ~= "" then return value end
    end
    return "Unknown"
end

function WR:FishingRows()
    local subtab = self:ActiveFishingSubtab()
    local f, session = self:EnsureFishingSession()
    local rows = {}
    local castPending = self.fishingPendingCast
    if castPending and CurrentTime() - (castPending.startedAt or 0) > 90 then
        self.fishingPendingCast = nil
        self.fishingActiveCastGUID = nil
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
        castPending = nil
    end
    local pageID = subtab == "hud" and "cast" or (subtab == "more" and "extras" or subtab)
    local page = FindReference(pageID)
    local elapsed = math.max(0, (time and time() or session.startedAt or 0) - (session.startedAt or 0))
    local zone = ZoneName()
    session.currentZone = zone

    if subtab == "hud" then
        local fishing = self:FishingProfession("fishing")
        local cooking = self:FishingProfession("cooking")
        local poleLink
        if _G.GetInventoryItemLink then
            local ok, value = pcall(GetInventoryItemLink, "player", 16)
            if ok and type(value) == "string" then poleLink = value end
        end
        local poleName = NameFromLink(poleLink) or "none equipped"
        local state = castPending and (castPending.recorded and "catch recorded" or "cast awaiting loot message")
            or "idle / no known active cast"
        Push(rows, GOLD .. "Fishing HUD · " .. tostring(zone) .. "|r",
            GREY .. "live client state; loot attribution requires a Fishing cast and self-loot message|r")
        Push(rows, WHITE .. "Session: " .. tostring(session.casts) .. " casts · " ..
            tostring(session.catches) .. " catches|r",
            GREY .. string.format("%d min elapsed · lifetime %d casts / %d catches",
                math.floor(elapsed / 60), f.lifetime.casts, f.lifetime.catches))
        Push(rows, WHITE .. "Cast state: " .. state .. "|r",
            GREY .. "attempts without a matching loot event are not classified as escaped fish")
        Push(rows, WHITE .. "Fishing skill: " .. tostring(fishing and fishing.skill or "not available") ..
            " / " .. tostring(fishing and fishing.cap or "?") .. "|r",
            GREY .. "equipped pole: " .. tostring(poleName))
        Push(rows, WHITE .. "Cooking skill: " .. tostring(cooking and cooking.skill or "not available") ..
            " / " .. tostring(cooking and cooking.cap or "?") .. "|r",
            GREY .. "use the Master Chef subtab for meal/camp references")
        Push(rows, GOLD .. "Quick actions|r",
            GREY .. "Refresh scans bags · Alerts toggles catch chime · New Session archives this session · Goal + raises catch target")
    elseif subtab == "gear" then
        local items = self:FishingInventory()
        local lure, manual = self:BestFishingLure(items)
        local bestPole, bestGear
        for _, candidate in ipairs(items) do
            if candidate.isPole and candidate.poleBonus and
                (not bestPole or candidate.poleBonus > bestPole.poleBonus) then
                bestPole = candidate
            elseif candidate.isGear and candidate.gearBonus and
                (not bestGear or candidate.gearBonus > bestGear.gearBonus) then
                bestGear = candidate
            end
        end
        local pole
        if _G.GetInventoryItemLink then
            local ok, link = pcall(GetInventoryItemLink, "player", 16)
            if ok and type(link) == "string" then
                local itemID = tonumber(link:match("item:(%d+)"))
                local bonus = itemID and (self.FISHING_POLE_BONUS[itemID] or self.FISHING_GEAR_BONUS[itemID])
                Push(rows, WHITE .. "Equipped pole: " .. tostring(NameFromLink(link) or "unknown") .. "|r",
                    GREY .. (bonus and ("known bonus +" .. bonus .. " Fishing") or "bonus not catalogued"))
            else
                Push(rows, RED .. "No equipped fishing pole detected|r", GREY .. "equip a pole from the item list below")
            end
        end
        if bestPole then
            Push(rows, GOLD .. "Best known bagged pole: " .. tostring(bestPole.name) .. "|r",
                GREEN .. "+" .. tostring(bestPole.poleBonus) .. " Fishing · click to equip out of combat",
                "fishing-rod", { itemID=bestPole.itemID, link=bestPole.link,
                    bagID=bestPole.bagID, slotID=bestPole.slotID })
        end
        if bestGear then
            Push(rows, GOLD .. "Best known Fishing gear: " .. tostring(bestGear.name) .. "|r",
                GREEN .. "+" .. tostring(bestGear.gearBonus) .. " Fishing · click to equip out of combat",
                "fishing-gear", { itemID=bestGear.itemID, link=bestGear.link,
                    bagID=bestGear.bagID, slotID=bestGear.slotID })
        end
        if lure then
            Push(rows, GOLD .. "Best available lure: " .. tostring(lure.name) .. "|r",
                GREEN .. "+" .. tostring(lure.lureBonus or "?") .. " Fishing · " .. tostring(lure.count) ..
                    " in bags" .. (manual and " · manually selected" or " · automatic highest-known bonus") ..
                    " · left-click for Auto, right-click to use",
                "fishing-lure-best", { itemID=lure.itemID, link=lure.link,
                    bagID=lure.bagID, slotID=lure.slotID })
        else
            Push(rows, RED .. "No recognized lure in bags|r", GREY .. "unknown items are not assigned a guessed bonus")
        end
        Push(rows, GOLD .. "Bag candidates · left-click selects / equips, right-click uses lure|r",
            GREY .. "Known bonuses are shown only for catalogued items. Gear is never auto-swapped.")
        for _, item in ipairs(items) do
            local bonus = item.lureBonus or item.poleBonus or item.gearBonus
            local typeName = item.isLure and "Lure" or item.isPole and "Pole" or "Fishing gear"
            local detail = typeName .. (bonus and (" · +" .. tostring(bonus) .. " Fishing") or " · bonus unknown") ..
                " · bag " .. tostring(item.bagID) .. ", slot " .. tostring(item.slotID) ..
                " · count " .. tostring(item.count)
            Push(rows, WHITE .. tostring(item.name) .. "|r", GREY .. detail,
                item.isLure and "fishing-lure" or item.isPole and "fishing-rod" or "fishing-gear",
                { itemID=item.itemID, link=item.link, bagID=item.bagID, slotID=item.slotID,
                    selected=(f.selectedLure == item.itemID) })
        end
    elseif subtab == "chef" then
        local cooking = self:FishingProfession("cooking")
        Push(rows, GOLD .. "Master Chef · Cooking " .. tostring(cooking and cooking.skill or "not available") ..
            " / " .. tostring(cooking and cooking.cap or "?") .. "|r",
            GREY .. "This first WarRoom build is a live skill/read-only recipe and camp guide; it does not craft automatically.")
        Push(rows, WHITE .. "Recipe goal: learn all fishing recipes in the curated meal set|r",
            GREY .. "31 fish and fishable-clam recipes are referenced, with uncertain beta sources labelled.")
    elseif subtab == "journal" then
        local unique, records = 0, {}
        for id, record in pairs(f.byItem) do
            if type(record) == "table" then
                unique = unique + 1
                records[#records + 1] = { id=id, record=record }
            end
        end
        table.sort(records, function(a, b)
            local ac, bc = Num(a.record.catches) or 0, Num(b.record.catches) or 0
            if ac ~= bc then return ac > bc end
            return tostring(a.record.name) < tostring(b.record.name)
        end)
        Push(rows, GOLD .. "Catch Journal · " .. tostring(unique) .. " discovered item(s)|r",
            GREY .. tostring(session.catches) .. " successful fishing casts recorded this session; lifetime " .. tostring(f.lifetime.catches))
        for _, entry in ipairs(records) do
            local zones = {}
            for name, count in pairs(entry.record.zones or {}) do
                zones[#zones + 1] = tostring(name) .. " " .. tostring(count)
            end
            table.sort(zones)
            Push(rows, WHITE .. tostring(entry.record.name) .. " × " .. tostring(entry.record.catches) .. "|r",
                GREY .. ("item " .. tostring(entry.id) .. " · ") .. table.concat(zones, ", "),
                "fishing-catch", { itemID=tonumber(entry.id) })
        end
        if #records == 0 then Push(rows, GREY .. "No catches recorded yet|r", GREY .. "Open-water loot can be attributed only when the addon sees a Fishing cast first.") end
    elseif subtab == "stats" then
        local unique = 0
        for _ in pairs(f.byItem) do unique = unique + 1 end
        local goals = f.goals
        Push(rows, GOLD .. "Session · " .. tostring(session.casts) .. " casts / " .. tostring(session.catches) .. " catches|r",
            GREY .. "Lifetime · " .. tostring(f.lifetime.casts) .. " casts / " .. tostring(f.lifetime.catches) .. " catches · " .. unique .. " discovered item(s)")
        Push(rows, WHITE .. "Catch goal: " .. tostring(session.catches) .. " / " .. tostring(goals.catches) .. "|r",
            GREY .. "Use /wr fishing goal catches <number> to set a target")
        Push(rows, WHITE .. "Cast goal: " .. tostring(session.casts) .. " / " .. tostring(goals.casts) .. "|r",
            GREY .. "Goal targets are saved per character")
        Push(rows, WHITE .. "Collection goal: " .. tostring(unique) .. " / " .. tostring(goals.uniqueFish) .. "|r",
            GREY .. "Unknown and non-fish loot is recorded by item link, not reclassified as fish")
        Push(rows, GOLD .. "Recent session history|r", GREY .. "Last 12 saved sessions · reload/logout creates a history entry")
        for index = #f.history, math.max(1, #f.history - 5), -1 do
            local old = f.history[index]
            Push(rows, WHITE .. tostring(old.casts or 0) .. " casts · " .. tostring(old.catches or 0) ..
                " catches|r", GREY .. tostring(old.reason or "session") .. " · " .. tostring(old.endedAt or "time unknown"))
        end
    elseif subtab == "audio" then
        Push(rows, GOLD .. "Fishing sound alerts: " .. (f.alerts and GREEN .. "ON|r" or RED .. "OFF|r"),
            GREY .. "A native WoW chime plays for an attributed catch; toggle it with the Alerts action button.")
        Push(rows, WHITE .. "Voice alerts|r", GREY .. "No voice clips are bundled. Use game audio, or enable voice alerts in your separate fishing addon.")
        Push(rows, WHITE .. "Loot|r", GREY .. "WarRoom records the self-loot event for the pending fishing cast; it does not change global Auto Loot settings or take items from the loot window.")
    elseif subtab == "masteries" then
        local fishing = self:FishingProfession("fishing")
        local cooking = self:FishingProfession("cooking")
        local unique = 0
        for _ in pairs(f.byItem) do unique = unique + 1 end
        Push(rows, GOLD .. "Fishing mastery · " .. tostring(fishing and fishing.skill or "not available") ..
            " / " .. tostring(fishing and fishing.cap or "?") .. "|r",
            GREY .. "Base skill 300 is the mastery milestone; gear and temporary lure bonuses do not replace base skill.")
        Push(rows, GOLD .. "Cooking mastery · " .. tostring(cooking and cooking.skill or "not available") ..
            " / " .. tostring(cooking and cooking.cap or "?") .. "|r",
            GREY .. "Recipe collection goal: learn all 31 curated fish/fishable-clam recipes.")
        Push(rows, WHITE .. "Recorded collection: " .. tostring(unique) .. " item kinds|r",
            GREY .. "Catch every standard fish at least 10 times for the collection's first mastery tier.")
        Push(rows, WHITE .. "Current water: " .. tostring(zone) .. "|r",
            GREY .. "Trainer, cooking seller, camp blueprint and quest locations appear in the guide notes below.")
    else
        Push(rows, GOLD .. tostring((function()
            for _, tab in ipairs(self.FISHING_SUBTABS) do if tab.id == subtab then return tab.label end end
            return "Fishing"
        end)()) .. "|r", GREY .. "Independent reference notes plus live skill/session information where available.")
    end

    local detail = DetailRows(page)
    for _, entry in ipairs(detail) do rows[#rows + 1] = entry end
    return rows
end

function WR:HandleFishingCommand(rest)
    rest = string.lower(tostring(rest or "")):gsub("^%s+", ""):gsub("%s+$", "")
    local action, arg1, arg2 = rest:match("^(%S*)%s*(%S*)%s*(.-)$")
    action, arg1, arg2 = action or "", arg1 or "", arg2 or ""
    if action == "" or action == "show" or action == "open" then
        local hud = self:BuildFishingHUD()
        if hud then hud:Show() end
        FishingDB(self).hudHidden = false
        if action == "" then self:ShowTab("fishing") end
        return
    elseif action == "hide" then
        local hud = self:BuildFishingHUD()
        if hud then hud:Hide() end
        FishingDB(self).hudHidden = true
        return
    elseif action == "widget" or action == "compact" or action == "toggle" then
        local hud = self:BuildFishingHUD()
        if hud then
            if hud:IsShown() then hud:Hide(); FishingDB(self).hudHidden = true
            else hud:Show(); FishingDB(self).hudHidden = false end
        end
        return
    elseif action == "bind" then
        self:SetFishingHotkey(arg1)
        return
    elseif action == "size" then
        self:SetFishingHUDSize(arg1 ~= "" and arg1 or nil, arg2 ~= "" and arg2 or nil)
        return
    elseif action == "goal" then
        local goal = string.lower(arg1)
        local value = Num(arg2)
        local f = FishingDB(self)
        if (goal == "casts" or goal == "catches" or goal == "uniquefish" or goal == "unique")
            and value and value >= 1 then
            if goal == "unique" then goal = "uniqueFish" end
            f.goals[goal] = math.floor(value)
            self:Print("fishing " .. goal .. " goal set to " .. tostring(f.goals[goal]))
        else
            self:Print("usage: /wr fishing goal casts|catches|unique <positive number>")
        end
        self:SetTab("fishing")
        self:Show()
        return
    elseif action == "reset" then
        local f = FishingDB(self)
        ArchiveSession(f, "manual reset")
        f.session = NewSession()
        self.fishingPendingCast = nil
        self:SetFishingHotkeyMode(false)
        self:SetFishingNativeCastBarHidden(false)
        self:Print("session reset; lifetime journal preserved")
        self:SetTab("fishing")
        self:Show()
        return
    elseif action == "lure" then
        if string.lower(arg1) == "auto" then
            self:ChooseFishingLure(nil)
        else
            local itemID = Num(arg1)
            if itemID then self:ChooseFishingLure(itemID)
            else self:Print("usage: /wr fishing lure auto|<itemID>") end
        end
    elseif action == "alerts" then
        local f = FishingDB(self)
        if arg1 == "on" then f.alerts = true elseif arg1 == "off" then f.alerts = false
        else f.alerts = not f.alerts end
        self:Print("catch sound alerts " .. (f.alerts and "on" or "off"))
    elseif action ~= "" then
        local accepted = self:SetFishingSubtab(action)
        if not accepted then
            self:Print("unknown fishing subtab: " .. action)
            return
        end
    end
    self:SetTab("fishing")
    self:Show()
end

local function IsFishingSpell(spellID)
    if tonumber(spellID) == FISHING_SPELL_ID then return true end
    local expected = FishingSpellName()
    local actual
    local id = tonumber(spellID)
    if id and _G.GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, id)
        if ok and type(name) == "string" then actual = name end
    elseif id and _G.C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and type(name) == "string" then actual = name end
    end
    if not actual and type(spellID) == "string" then actual = spellID end
    return type(actual) == "string" and type(expected) == "string" and
        string.lower(actual) == string.lower(expected)
end

local events = CreateFrame("Frame", "WarRoomFishingEvents")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT", "BAG_UPDATE",
    "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "CHAT_MSG_LOOT", "CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE", "LOOT_OPENED", "LOOT_CLOSED",
    "PLAYER_SOFT_INTERACT_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED" }) do
    pcall(function() events:RegisterEvent(event) end)
end
events:SetScript("OnEvent", function(_, event, ...)
    local args = { ... }
    pcall(function()
        if event == "ADDON_LOADED" then
            local addonName = args[1]
            if addonName == ADDON then FishingDB(WR) end
            return
        elseif event == "PLAYER_LOGIN" then
            WR:StartFishingSession("reload/login")
            local ok, hud = pcall(WR.BuildFishingHUD, WR)
            if not ok or not hud then
                WR:Print("Fishing HUD is opt-in; use /wr fishing show when ready" .. (not ok and (": " .. tostring(hud)) or ""))
            elseif FishingDB(WR).hudHidden == false then
                hud:Show()
            else
                hud:Hide()
            end
            return
        elseif event == "PLAYER_LOGOUT" then
            WR:SetFishingHotkeyMode(false)
            WR:SetFishingNativeCastBarHidden(false)
            local f = FishingDB(WR)
            ArchiveSession(f, "logout")
            return
        elseif event == "BAG_UPDATE" then
            WR.lastBagScan = nil
            WR:UpdateFishingHUD()
            return
        elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" then
            local _, session = WR:EnsureFishingSession()
            session.currentZone = ZoneName()
            WR:UpdateFishingHUD()
            return
        elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
            local pending = WR.fishingPendingCast
            if pending then UpdateFishingBobberPresence(WR, pending, CurrentTime(), true) end
            WR:UpdateFishingHUD()
            return
        elseif event == "CHAT_MSG_LOOT" then
            WR:RecordFishingLoot(args[1], args[2])
            WR:UpdateFishingHUD()
            return
        elseif event == "LOOT_OPENED" then
            local pending = WR.fishingPendingCast
            if pending and pending.waitStartedAt and not pending.bobberResolved and IsFishingBobberSoftTarget() then
                WR:RecordFishingCatch(pending)
            end
            WR:UpdateFishingHUD()
            return
        elseif event == "CHAT_MSG_SYSTEM" or event == "UI_ERROR_MESSAGE" then
            local pieces = {}
            for _, value in pairs(args) do
                if type(value) == "string" then pieces[#pieces + 1] = string.lower(value) end
            end
            local message = table.concat(pieces, " ")
            if message:find("fish got away", 1, true) or message:find("got away", 1, true)
                or message:find("didn't catch", 1, true) or message:find("did not catch", 1, true)
                or message:find("line breaks", 1, true) or message:find("line snapped", 1, true) then
                WR.fishingPendingCast = nil
                WR.fishingActiveCastGUID = nil
                WR:SetFishingHotkeyMode(false)
                WR:UpdateFishingHUD()
            end
            return
        elseif event == "LOOT_CLOSED" then
            local pending = WR.fishingPendingCast
            if not pending or pending.bobberResolved then WR:SetFishingHotkeyMode(false) end
            WR:UpdateFishingHUD()
            return
        end
        local unit, castGUID, spellID
        if event == "UNIT_SPELLCAST_SENT" then
            unit, castGUID, spellID = args[1], args[3], args[4]
        else
            unit, castGUID, spellID = args[1], args[2], args[3]
        end
        if unit ~= "player" then return end
        if event == "UNIT_SPELLCAST_SENT" or event == "UNIT_SPELLCAST_START"
            or event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_SUCCEEDED" then
            if IsFishingSpell(spellID) then
                WR:RecordFishingCast(castGUID)
                local pending = WR.fishingPendingCast
                if event == "UNIT_SPELLCAST_SENT" or event == "UNIT_SPELLCAST_START"
                    or event == "UNIT_SPELLCAST_CHANNEL_START" then
                    if pending and event == "UNIT_SPELLCAST_CHANNEL_START" then
                        pending.channelStarted = true
                    end
                    WR:SetFishingNativeCastBarHidden(true)
                elseif pending then
                    -- Fishing's SUCCEEDED event marks the line cast completing on this
                    -- client. Start the bite timer here; CHANNEL_STOP is a fallback.
                    pending.waitStartedAt = pending.waitStartedAt or CurrentTime()
                    WR:SetFishingNativeCastBarHidden(false)
                    WR:SetFishingHotkeyMode(true)
                end
                WR:UpdateFishingHUD()
            end
        elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
            if IsFishingSpell(spellID) and (not castGUID or not WR.fishingActiveCastGUID or
                WR.fishingActiveCastGUID == castGUID) then
                WR.fishingActiveCastGUID = nil
                WR.fishingPendingCast = nil
                WR:SetFishingHotkeyMode(false)
                WR:SetFishingNativeCastBarHidden(false)
            end
            WR:UpdateFishingHUD()
        elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
            if IsFishingSpell(spellID) then
                local pending = WR.fishingPendingCast
                if pending and (not castGUID or not pending.castGUID or pending.castGUID == castGUID) then
                    pending.channelStoppedAt = pending.channelStoppedAt or CurrentTime()
                end
                WR:SetFishingNativeCastBarHidden(false)
            end
            WR:UpdateFishingHUD()
        end
    end)
end)

return WR
