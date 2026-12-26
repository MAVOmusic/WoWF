local ADDON_NAME = select(1, ...) or "MavoAddondon"
local FORECAST_ROW_COUNT = 7
local FORECAST_YELLOW = { 1.00, 0.88, 0.32, 1 }
local FORECAST_ORANGE = { 1.00, 0.52, 0.16, 1 }
local DEFAULTS = {
    point = "BOTTOMLEFT",
    relativePoint = "BOTTOMLEFT",
    x = 74,
    y = 690,
    width = 320,
    height = 155,
    scale = 1.0,
    anchorToPowerBar = true,
    hidden = false,
    locked = false,
    hudDisplayVersion = "beta",
}

local XP = {
    frame = nil,
    text = nil,
    progressFill = nil,
    percentText = nil,
    remainingText = nil,
    titleText = nil,
    powerBar = nil,
    resizeGrip = nil,
    forecastFrame = nil,
    forecastTitle = nil,
    forecastRows = {},
    percentBox = nil,
    restedXPActive = false,
    foodTooltip = nil,
    foodBonusActive = false,
    wellRestedBonusActive = false,
    settingsFrame = nil,
    settingsRows = {},
    settingsCloseButton = nil,
    lastXPState = nil,
    pendingTargetXP = nil,
    lastTargetLevel = nil,
    lastXPUpdateState = nil,
}
_G.LevelXP = XP
_G.WarRoomXP = XP

local function SafeNumber(value)
    local ok, number = pcall(tonumber, value)
    if ok and type(number) == "number" then return number end
    return nil
end

local function FormatInteger(value)
    local integer = math.floor(value + 0.5)
    local reversed = string.reverse(tostring(integer))
    local grouped = string.reverse(string.gsub(reversed, "(%d%d%d)", "%1,"))
    if string.sub(grouped, 1, 1) == "," then grouped = string.sub(grouped, 2) end
    return grouped
end

function XP.Format(current, maximum)
    current = SafeNumber(current)
    maximum = SafeNumber(maximum)
    if not current or not maximum or maximum <= 0 then return "MAX LEVEL" end
    current = math.max(0, math.min(current, maximum))
    local remaining = math.max(0, maximum - current)
    local percent = math.floor((current / maximum * 100) + 0.5)
    return string.format("%d%% - (%s XP to level up)", percent, FormatInteger(remaining))
end

local DB

function XP.LevelWindow(playerLevel)
    playerLevel = SafeNumber(playerLevel)
    if not playerLevel or playerLevel < 1 then return nil end
    local first = math.max(1, playerLevel - 2)
    return { first, first + 1, first + 2, first + 3, first + 4 }
end

function XP.ForecastLevelWindow(playerLevel)
    playerLevel = SafeNumber(playerLevel)
    if not playerLevel or playerLevel < 1 then return nil end
    local first = math.max(1, playerLevel - 2)
    -- Show the calculator's active band: five levels through player+2, then
    -- two orange, higher-level samples. Level 39 therefore shows 37–43.
    local levels = {}
    for offset = 0, FORECAST_ROW_COUNT - 1 do
        levels[#levels + 1] = first + offset
    end
    return levels
end

function XP.BonusMultiplier(foodActive, wellRestedActive)
    local multiplier = 1
    if foodActive then multiplier = multiplier * 1.05 end
    if wellRestedActive then multiplier = multiplier * 1.03 end
    return multiplier
end

function XP.ModifiedMobXP(mobXP, multiplier, restedActive)
    mobXP = SafeNumber(mobXP)
    multiplier = SafeNumber(multiplier) or 1
    if not mobXP or mobXP <= 0 then return nil end
    local restedMultiplier = restedActive and 2 or 1
    return math.floor(mobXP * multiplier * restedMultiplier + 0.5)
end

function XP.KillsNeeded(remainingXP, mobXP, applyBonus)
    remainingXP, mobXP = SafeNumber(remainingXP), SafeNumber(mobXP)
    if not remainingXP or not mobXP or mobXP <= 0 then return nil end
    if remainingXP <= 0 then return 0 end
    local multiplier = applyBonus and 1.05 or 1
    return math.ceil(remainingXP / XP.ModifiedMobXP(mobXP, multiplier, false))
end

function XP.KillsNeededWithBonuses(remainingXP, mobXP, multiplier, restedPool)
    remainingXP, mobXP = SafeNumber(remainingXP), SafeNumber(mobXP)
    multiplier = SafeNumber(multiplier) or 1
    restedPool = math.max(0, SafeNumber(restedPool) or 0)
    if not remainingXP or not mobXP or mobXP <= 0 then return nil end
    if remainingXP <= 0 then return 0 end
    local normalAward = XP.ModifiedMobXP(mobXP, multiplier, false)
    if restedPool <= 0 then return math.ceil(remainingXP / normalAward) end
    -- GetXPExhaustion reports the remaining rested-pool bonus. Each kill can
    -- consume up to one base mob award from that pool; food/sleeping-bag
    -- modifiers affect the awarded XP but do not inflate pool depletion.
    local restedAwardPerKill = XP.ModifiedMobXP(mobXP, multiplier, true) - normalAward
    local function XPAfterKills(kills)
        local restedBase = math.min(restedPool, kills * mobXP)
        local restedAward = (restedBase / mobXP) * restedAwardPerKill
        return kills * normalAward + restedAward
    end
    local low, high = 0, math.ceil(remainingXP / normalAward)
    while low < high do
        local middle = math.floor((low + high) / 2)
        if XPAfterKills(middle) >= remainingXP then high = middle else low = middle + 1 end
    end
    return low
end

local function PlayerLevel()
    if type(UnitLevel) ~= "function" then return nil end
    local ok, value = pcall(UnitLevel, "player")
    value = ok and SafeNumber(value) or nil
    return value and value > 0 and value or nil
end

local function CharacterKey()
    local name, realm
    if type(UnitName) == "function" then
        local ok, value = pcall(UnitName, "player")
        if ok and type(value) == "string" then name = value end
    end
    if type(GetRealmName) == "function" then
        local ok, value = pcall(GetRealmName)
        if ok and type(value) == "string" then realm = value end
    end
    return (realm and (realm .. "-") or "") .. (name or "Unknown")
end

local function MobXPLevelTable(playerLevel, create)
    local db = DB()
    if type(db.mobXPByCharacter) ~= "table" then db.mobXPByCharacter = {} end
    local key = CharacterKey()
    if type(db.mobXPByCharacter[key]) ~= "table" and create then db.mobXPByCharacter[key] = {} end
    local byPlayerLevel = db.mobXPByCharacter[key]
    if type(byPlayerLevel) ~= "table" then return nil end
    local levelKey = tostring(playerLevel or PlayerLevel() or "unknown")
    if type(byPlayerLevel[levelKey]) ~= "table" and create then byPlayerLevel[levelKey] = {} end
    return byPlayerLevel[levelKey]
end

local function PresetPlayerLevelTable(playerLevel)
    local presets = _G.LevelXPPresets
    if type(presets) ~= "table" then return nil end
    local level = SafeNumber(playerLevel or PlayerLevel())
    if not level then return nil end
    return presets[level] or presets[tostring(level)]
end

local function PresetMobXP(mobLevel, playerLevel)
    mobLevel = SafeNumber(mobLevel)
    local byPlayerLevel = PresetPlayerLevelTable(playerLevel)
    return mobLevel and byPlayerLevel and SafeNumber(byPlayerLevel[mobLevel] or byPlayerLevel[tostring(mobLevel)]) or nil
end

function XP.GetMobXP(mobLevel, playerLevel)
    mobLevel = SafeNumber(mobLevel)
    if not mobLevel then return nil end
    local key = tostring(mobLevel)
    local values = MobXPLevelTable(playerLevel, false)
    -- Saved positive values are explicit per-character overrides. A saved
    -- false sentinel means the user intentionally marked this preset unknown.
    if values and values[key] ~= nil then return SafeNumber(values[key]) end
    return PresetMobXP(mobLevel, playerLevel)
end

function XP.SetMobXP(mobLevel, amount, playerLevel)
    mobLevel, amount = SafeNumber(mobLevel), SafeNumber(amount)
    if not mobLevel or mobLevel < 1 or not amount or amount < 0 then return false end
    if amount == 0 then
        local values = MobXPLevelTable(playerLevel, true)
        values[tostring(mobLevel)] = false
        return true
    end
    local values = MobXPLevelTable(playerLevel, true)
    values[tostring(mobLevel)] = math.floor(amount + 0.5)
    return true
end

local function Now()
    if type(GetTime) == "function" then
        local ok, value = pcall(GetTime)
        if ok and SafeNumber(value) then return value end
    end
    return 0
end

local function RestedPool()
    if type(GetXPExhaustion) ~= "function" then return nil end
    local ok, value = pcall(GetXPExhaustion)
    return ok and SafeNumber(value) or nil
end

local function PresetDerivedXP(value, base)
    value, base = SafeNumber(value), SafeNumber(base)
    if not value or not base then return false end
    local factors = { 1, 1.03, 1.05, 1.0815, 2, 2.06, 2.08, 2.1, 2.163 }
    for _, factor in ipairs(factors) do
        if value == math.floor(base * factor + 0.5) then return true end
    end
    return false
end

local function RemovePresetDerivedOverrides(byCharacter)
    for characterKey, byPlayerLevel in pairs(byCharacter) do
        if type(byPlayerLevel) == "table" then
            for playerLevel, values in pairs(byPlayerLevel) do
                local source = PresetPlayerLevelTable(playerLevel)
                if source and type(values) == "table" then
                    for mobLevel, savedXP in pairs(values) do
                        local baseXP = source[SafeNumber(mobLevel) or mobLevel]
                        if baseXP and PresetDerivedXP(savedXP, baseXP) then
                            values[mobLevel] = nil
                        end
                    end
                    if not next(values) then byPlayerLevel[playerLevel] = nil end
                end
            end
            if not next(byPlayerLevel) then byCharacter[characterKey] = nil end
        end
    end
end

DB = function()
    if type(WarRoomXPDB) ~= "table" then
        WarRoomXPDB = type(LevelXPDB) == "table" and LevelXPDB or {}
    end
    for key, value in pairs(DEFAULTS) do
        if WarRoomXPDB[key] == nil then WarRoomXPDB[key] = value end
    end
    -- Keep the player's saved position while compacting the new single-panel
    -- layout and lowering the resize floor so five estimates still fit tightly.
    if WarRoomXPDB.hudVersion ~= 15 then
        local savedWidth = SafeNumber(WarRoomXPDB.width) or DEFAULTS.width
        local savedHeight = SafeNumber(WarRoomXPDB.height) or DEFAULTS.height
        WarRoomXPDB.width = math.max(220, math.min(900, savedWidth))
        WarRoomXPDB.height = math.max(140, math.min(DEFAULTS.height, savedHeight))
        WarRoomXPDB.hudVersion = 15
    end
    if type(WarRoomXPDB.mobXPByCharacter) ~= "table" then WarRoomXPDB.mobXPByCharacter = {} end
    if WarRoomXPDB.mobXPDataVersion == 4 then
        -- 1.0.24 could save a food/sleeping-bag multiplier into a screenshot
        -- preset. Remove only values matching known bonus variants and retain
        -- unrelated user overrides.
        RemovePresetDerivedOverrides(WarRoomXPDB.mobXPByCharacter)
    elseif WarRoomXPDB.mobXPDataVersion ~= 5 then
        WarRoomXPDB.mobXPByCharacter = {}
    end
    WarRoomXPDB.mobXPDataVersion = 5
    if WarRoomXPDB.autoLearnMobXP == nil then WarRoomXPDB.autoLearnMobXP = true end
    -- Stable was the original default, so treat an unversioned saved Stable
    -- value as an inherited default. After this one-time migration, explicit
    -- Stable selections remain respected.
    if WarRoomXPDB.hudDisplayVersionSchema ~= 1 then
        if WarRoomXPDB.hudDisplayVersion ~= "beta" then
            WarRoomXPDB.hudDisplayVersion = DEFAULTS.hudDisplayVersion
        end
        WarRoomXPDB.hudDisplayVersionSchema = 1
    end
    if WarRoomXPDB.hudDisplayVersion ~= "stable" and WarRoomXPDB.hudDisplayVersion ~= "beta" then
        WarRoomXPDB.hudDisplayVersion = DEFAULTS.hudDisplayVersion
    end
    return WarRoomXPDB
end

local function Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffLevel XP:|r " .. tostring(message))
    end
end

local function SavePosition(frame, keepPowerBarAnchor)
    local db = DB()
    if not keepPowerBarAnchor then
        db.anchorToPowerBar = false
        local left, bottom = frame:GetLeft(), frame:GetBottom()
        if left and bottom then
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        end
    end
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    db.point = point or DEFAULTS.point
    db.relativePoint = relativePoint or DEFAULTS.relativePoint
    db.x = x or 0
    db.y = y or 0
    db.width = frame:GetWidth()
    db.height = frame:GetHeight()
end

local function SetFrameSize(frame, width, height)
    -- Keep the setters used by legacy clients as well as SetSize.
    frame:SetSize(width, height)
    if frame.SetWidth then frame:SetWidth(width) end
    if frame.SetHeight then frame:SetHeight(height) end
end

local function FindPlayerPowerBar()
    local names = { "PlayerFrameManaBar", "PlayerFramePowerBar", "PlayerFrameAlternateManaBar" }
    for _, name in ipairs(names) do
        local bar = _G[name]
        if bar and bar.GetWidth then
            local ok, width = pcall(bar.GetWidth, bar)
            if ok and type(width) == "number" and width > 80 then return bar, width end
        end
    end
    return nil, nil
end

local function SetFreeResizeBounds(frame)
    if frame.SetResizeBounds then
        pcall(frame.SetResizeBounds, frame, 220, 140, 900, 320)
    else
        if frame.SetMinResize then pcall(frame.SetMinResize, frame, 220, 140) end
        if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, 900, 320) end
    end
end

local function DetachFromPowerBar(frame, db)
    if not db.anchorToPowerBar then return end
    local left, bottom
    if frame.GetLeft then left = frame:GetLeft() end
    if frame.GetBottom then bottom = frame:GetBottom() end
    db.anchorToPowerBar = false
    XP.powerBar = nil
    frame:ClearAllPoints()
    if left and bottom then
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 74, -82)
    end
    SetFreeResizeBounds(frame)
end

local function PositionHUD(frame, db)
    if db.anchorToPowerBar then
        local powerBar = FindPlayerPowerBar()
        if powerBar then
            if XP.powerBar ~= powerBar then
                frame:ClearAllPoints()
                frame:SetPoint("TOP", powerBar, "BOTTOM", 0, -3)
                XP.powerBar = powerBar
            end
        else
            if XP.powerBar ~= false then
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 74, -82)
                XP.powerBar = false
            end
        end
        -- Keep it centered beneath the power bar, but wide enough for the XP
        -- summary and five forecast rows to share one panel.
        local width = DEFAULTS.width
        db.width = width
        SetFrameSize(frame, width, db.height)
        if frame.SetResizeBounds then
            pcall(frame.SetResizeBounds, frame, width, 140, width, 320)
        else
            if frame.SetMinResize then pcall(frame.SetMinResize, frame, width, 140) end
            if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, width, 320) end
        end
    else
        XP.powerBar = nil
        frame:ClearAllPoints()
        frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
        SetFrameSize(frame, db.width, db.height)
        SetFreeResizeBounds(frame)
    end
    if frame.SetScale then frame:SetScale(db.scale or DEFAULTS.scale) end
end

local LayoutForecastFrame

local function UpdatePercentBox()
    local box, text = XP.percentBox, XP.percentText
    if not box or not text then return end
    local textWidth, textHeight
    if text.GetStringWidth then
        local ok, value = pcall(text.GetStringWidth, text)
        if ok then textWidth = SafeNumber(value) end
    end
    if text.GetStringHeight then
        local ok, value = pcall(text.GetStringHeight, text)
        if ok then textHeight = SafeNumber(value) end
    end
    textWidth = textWidth and textWidth > 0 and textWidth or math.max(1, (text.fontSize or 12) * 1.8)
    textHeight = textHeight and textHeight > 0 and textHeight or math.max(1, (text.fontSize or 12) * 1.15)
    local padding = 2
    SetFrameSize(box, textWidth + padding * 2, textHeight + padding * 2)
end

local function SetFontSize()
    if not XP.frame or not XP.percentText or not XP.remainingText then return end
    local width, height = XP.frame:GetWidth(), XP.frame:GetHeight()
    local contentWidth = math.max(1, width - 28)
    local percentSize = math.max(10, math.min(25, math.min(contentWidth / 9, height * 0.14)))
    local remainingSize = math.max(9, math.min(16, math.min(contentWidth / 16, height * 0.10)))
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local percentWidth = contentWidth * 0.29
    local remainingWidth = contentWidth * 0.65
    local percentX, summaryY, rightMargin = 14, -14, -14
    XP.percentText:ClearAllPoints()
    XP.percentText:SetPoint("TOPLEFT", XP.frame, "TOPLEFT", percentX, summaryY)
    XP.percentText:SetFont(font, percentSize, "OUTLINE")
    XP.percentText:SetWidth(percentWidth)
    XP.percentText:SetJustifyH("LEFT")
    XP.remainingText:ClearAllPoints()
    XP.remainingText:SetPoint("TOPRIGHT", XP.frame, "TOPRIGHT", rightMargin, summaryY)
    XP.remainingText:SetFont(font, remainingSize, "OUTLINE")
    XP.remainingText:SetWidth(remainingWidth)
    XP.remainingText:SetJustifyH("RIGHT")
    UpdatePercentBox()

    if LayoutForecastFrame then LayoutForecastFrame() end
end

local function MakeText(parent, size, point, x, y, justify)
    -- Match the working Fishing HUD's frame-local GameFontNormalSmall pattern.
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint(point, parent, point, x, y)
    text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
    text:SetJustifyH(justify or "LEFT")
    text:SetTextColor(0.95, 0.93, 0.84, 1)
    return text
end

local function AddBorder(frame, color, thickness)
    thickness = thickness or 3
    local edges = {}
    local function Edge(points, dimension)
        local texture = frame:CreateTexture(nil, "BORDER")
        for _, point in ipairs(points) do texture:SetPoint(point, frame, point, 0, 0) end
        if dimension == "width" then texture:SetWidth(thickness) else texture:SetHeight(thickness) end
        texture:SetColorTexture(color[1], color[2], color[3], 1)
        edges[#edges + 1] = texture
    end
    Edge({ "TOPLEFT", "TOPRIGHT" }, "height")
    Edge({ "BOTTOMLEFT", "BOTTOMRIGHT" }, "height")
    Edge({ "TOPLEFT", "BOTTOMLEFT" }, "width")
    Edge({ "TOPRIGHT", "BOTTOMRIGHT" }, "width")
    return edges
end

local function BuildForecastFrame()
    if XP.forecastFrame then return XP.forecastFrame end
    -- The forecasts now live inside the XP frame, directly below the centered
    -- percentage and remaining-XP summary.
    local panel = CreateFrame("Frame", nil, XP.frame)
    XP.forecastFrame = panel
    panel:EnableMouse(false)

    local heading = MakeText(panel, 13, "TOP", 0, 0, "CENTER")
    heading:SetTextColor(1, 0.48, 0.52, 1)
    heading:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
    heading:SetText("Mobs to level")
    XP.forecastTitle = heading
    XP.forecastRows = {}
    local levelColors = {
        FORECAST_YELLOW, FORECAST_YELLOW, FORECAST_YELLOW, FORECAST_YELLOW,
        FORECAST_YELLOW, FORECAST_ORANGE, FORECAST_ORANGE,
    }
    for i = 1, FORECAST_ROW_COUNT do
        local row = CreateFrame("Frame", nil, panel)
        local rowBackground = row:CreateTexture(nil, "BACKGROUND")
        rowBackground:SetAllPoints(row)
        rowBackground:SetColorTexture(0.08, 0.12, 0.16, i % 2 == 0 and 0.66 or 0.38)
        local levelText = MakeText(row, 10, "LEFT", 8, 0, "LEFT")
        levelText:SetTextColor(levelColors[i][1], levelColors[i][2], levelColors[i][3], 1)
        levelText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
        local countText = MakeText(row, 10, "RIGHT", -8, 0, "RIGHT")
        countText:SetTextColor(0.82, 0.84, 0.88, 1)
        countText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
        local normalText = MakeText(row, 9, "RIGHT", 0, 0, "RIGHT")
        normalText:SetTextColor(0.82, 0.84, 0.88, 1)
        normalText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
        local restedText = MakeText(row, 9, "RIGHT", 0, 0, "RIGHT")
        restedText:SetTextColor(0.53, 0.82, 1.0, 1)
        restedText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
        local rowData = { frame = row, label = levelText, count = countText,
            normal = normalText, rested = restedText, color = levelColors[i] }
        XP.forecastRows[i] = rowData
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            if not GameTooltip or not rowData.mobLevel or not rowData.baseXP then return end
            local base = rowData.baseXP
            local level = rowData.mobLevel
            local playerLevel = rowData.playerLevel
            local pool = RestedPool()
            local food = XP.ModifiedMobXP(base, 1.05, false)
            local bag = XP.ModifiedMobXP(base, 1.03, false)
            local foodBag = XP.ModifiedMobXP(base, XP.BonusMultiplier(true, true), false)
            GameTooltip:ClearLines()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Level " .. tostring(level) .. " mob XP · player " .. tostring(playerLevel))
            GameTooltip:AddLine("Base, no bonuses: " .. FormatInteger(base) .. " XP", 0.90, 0.92, 0.96, true)
            GameTooltip:AddLine("Well Fed (+5%): " .. FormatInteger(food) .. " XP", 0.95, 0.82, 0.42, true)
            GameTooltip:AddLine("Sleeping bag (+3%): " .. FormatInteger(bag) .. " XP", 0.55, 0.85, 1.0, true)
            GameTooltip:AddLine("Well Fed + sleeping bag: " .. FormatInteger(foodBag) .. " XP", 0.95, 0.82, 0.42, true)
            GameTooltip:AddLine("Rested XP (2×): " .. FormatInteger(XP.ModifiedMobXP(base, 1, true)) .. " XP", 0.60, 0.86, 1.0, true)
            GameTooltip:AddLine("Rested + Well Fed: " .. FormatInteger(XP.ModifiedMobXP(base, 1.05, true)) .. " XP", 0.95, 0.82, 0.42, true)
            GameTooltip:AddLine("Rested + sleeping bag: " .. FormatInteger(XP.ModifiedMobXP(base, 1.03, true)) .. " XP", 0.60, 0.86, 1.0, true)
            GameTooltip:AddLine("All three bonuses: " .. FormatInteger(XP.ModifiedMobXP(base, XP.BonusMultiplier(true, true), true)) .. " XP", 1.0, 0.72, 0.36, true)
            GameTooltip:AddLine("Rested pool: " .. (pool and FormatInteger(pool) .. " XP remaining" or "unavailable"), 0.72, 0.82, 0.92, true)
            if DB().hudDisplayVersion == "beta" then
                GameTooltip:AddLine("Beta shows normal (no rested pool) and rested (enough pool for this forecast) scenarios; detected food and sleeping-bag bonuses apply to both.", 0.72, 0.82, 0.92, true)
            else
                GameTooltip:AddLine("Stable uses detected bonuses and your current remaining rested pool.", 0.72, 0.82, 0.92, true)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    LayoutForecastFrame = function()
        if not XP.frame or not XP.forecastFrame then return end
        local width = math.max(200, XP.frame:GetWidth() - 20)
        -- Use the gap below the summary efficiently: raising the forecast
        -- keeps all seven rows inside the compact frame instead of clipping
        -- the final comparison row against the bottom border.
        local height = math.max(76, XP.frame:GetHeight() - 34)
        SetFrameSize(XP.forecastFrame, width, height)
        XP.forecastFrame:ClearAllPoints()
        XP.forecastFrame:SetPoint("TOPLEFT", XP.frame, "TOPLEFT", 10, -34)
        XP.forecastTitle:ClearAllPoints()
        XP.forecastTitle:SetPoint("TOP", XP.forecastFrame, "TOP", 0, -1)
        local rowGap = math.max(11, math.min(16, (height - 26) / #XP.forecastRows))
        local rowHeight = math.max(10, rowGap - 1)
        local rowFont = math.max(10, math.min(15, rowHeight * 1.0))
        for i, row in ipairs(XP.forecastRows) do
            row.frame:ClearAllPoints()
            row.frame:SetSize(width - 8, rowHeight)
            row.frame:SetPoint("TOPLEFT", XP.forecastFrame, "TOPLEFT", 4, -21 - ((i - 1) * rowGap))
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row.frame, "LEFT", 8, 0)
            row.label:SetWidth((width - 24) * 0.38)
            row.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", rowFont, "OUTLINE")
            row.count:ClearAllPoints()
            row.count:SetPoint("RIGHT", row.frame, "RIGHT", -8, 0)
            row.count:SetWidth((width - 24) * 0.54)
            row.count:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", rowFont, "OUTLINE")
            row.normal:ClearAllPoints()
            row.normal:SetPoint("RIGHT", row.frame, "RIGHT", -((width - 16) * 0.29), 0)
            row.normal:SetWidth((width - 24) * 0.28)
            row.normal:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, rowFont - 1), "OUTLINE")
            row.rested:ClearAllPoints()
            row.rested:SetPoint("RIGHT", row.frame, "RIGHT", -8, 0)
            row.rested:SetWidth((width - 24) * 0.28)
            row.rested:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, rowFont - 1), "OUTLINE")
        end
    end
    LayoutForecastFrame()
    return panel
end

local function RefreshForecast(remainingXP)
    if not XP.forecastRows then return end
    local level = PlayerLevel()
    local levels = XP.ForecastLevelWindow(level)
    if not levels then return end
    for i, mobLevel in ipairs(levels) do
        local row = XP.forecastRows[i]
        if row then
            local mobXP = XP.GetMobXP(mobLevel, level)
            local multiplier = XP.BonusMultiplier(XP.foodBonusActive, XP.wellRestedBonusActive)
            local activeRestedEstimate = mobXP and XP.KillsNeededWithBonuses(remainingXP, mobXP, multiplier, RestedPool())
            local normalEstimate = mobXP and XP.KillsNeededWithBonuses(remainingXP, mobXP, multiplier, 0)
            -- Round the scenario pool up to a whole mob award so even a small
            -- remainder has enough rested pool for its final kill. Stable uses
            -- the player's actual remaining pool instead.
            local scenarioRestedPool = mobXP and mobXP * math.ceil(remainingXP / mobXP)
            local restedEstimate = mobXP and XP.KillsNeededWithBonuses(remainingXP, mobXP, multiplier, scenarioRestedPool)
            local beta = DB().hudDisplayVersion == "beta"
            if XP.forecastTitle then
                XP.forecastTitle:SetText(beta and "Mobs to level · N=no-rest / R=full-rest" or
                    "Mobs to level · current rested pool")
                XP.forecastTitle:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", beta and 10 or 11, "OUTLINE")
            end
            if beta then row.count:Hide(); row.normal:Show(); row.rested:Show()
            else row.count:Show(); row.normal:Hide(); row.rested:Hide() end
            row.mobLevel = mobLevel
            row.playerLevel = level
            row.baseXP = mobXP
            row.label:SetText("Level " .. tostring(mobLevel))
            row.color = mobLevel <= level + 2 and FORECAST_YELLOW or FORECAST_ORANGE
            row.label:SetTextColor(row.color[1], row.color[2], row.color[3], row.color[4])
            if beta then
                row.normal:SetText(normalEstimate ~= nil and ("N " .. tostring(normalEstimate)) or "N —")
                row.rested:SetText(restedEstimate ~= nil and ("R " .. tostring(restedEstimate)) or "R —")
                row.normal:SetTextColor(normalEstimate ~= nil and 0.82 or 1.0,
                    normalEstimate ~= nil and 0.84 or 0.24, normalEstimate ~= nil and 0.88 or 0.24, 1)
                row.rested:SetTextColor(restedEstimate ~= nil and 0.53 or 1.0,
                    restedEstimate ~= nil and 0.82 or 0.24, restedEstimate ~= nil and 1.0 or 0.24, 1)
            elseif activeRestedEstimate ~= nil then
                row.count:SetText(tostring(activeRestedEstimate) .. " mobs")
                row.count:SetTextColor(0.82, 0.84, 0.88, 1)
            else
                row.count:SetText("Unknown")
                row.count:SetTextColor(1.0, 0.24, 0.24, 1)
            end
        end
    end
end

local function UpdateSettingsRows()
    if XP.versionLabel then
        XP.versionLabel:SetText("HUD: " .. (DB().hudDisplayVersion == "beta" and "Beta" or "Stable"))
    end
    local levels = XP.LevelWindow(PlayerLevel())
    if not levels then return end
    local playerLevel = PlayerLevel()
    for i, mobLevel in ipairs(levels) do
        local row = XP.settingsRows[i]
        if row then
            row.level = mobLevel
            row.label:SetText("Level " .. tostring(mobLevel))
            local value = XP.GetMobXP(mobLevel, playerLevel)
            row.input:SetText(value and tostring(value) or "0")
        end
    end
end

local function BuildSettingsPanel()
    if XP.settingsFrame then return XP.settingsFrame end
    local panel = CreateFrame("Frame", nil, UIParent)
    XP.settingsFrame = panel
    panel:SetSize(250, 230)
    panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -110)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(panel)
    bg:SetColorTexture(0.035, 0.045, 0.055, 0.98)
    AddBorder(panel, { 0.20, 0.78, 1.0 })
    local heading = MakeText(panel, 12, "TOPLEFT", 12, -10, "LEFT")
    heading:SetText("XP per mob level")
    local close = CreateFrame("Button", nil, panel)
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -5)
    local closeText = MakeText(close, 12, "CENTER", 0, 0, "CENTER")
    closeText:SetText("x")
    close:SetScript("OnClick", function() panel:Hide() end)
    XP.settingsCloseButton = close
    local versionButton = CreateFrame("Button", nil, panel)
    versionButton:SetSize(104, 20)
    versionButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -30, -5)
    local versionLabel = MakeText(versionButton, 9, "CENTER", 0, 0, "CENTER")
    XP.versionButton = versionButton
    XP.versionLabel = versionLabel
    versionButton:SetScript("OnClick", function()
        DB().hudDisplayVersion = DB().hudDisplayVersion == "beta" and "stable" or "beta"
        UpdateSettingsRows()
        XP:Refresh()
    end)
    for i = 1, 5 do
        local label = MakeText(panel, 10, "TOPLEFT", 14, -38 - (i - 1) * 26, "LEFT")
        local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        input:SetSize(74, 20)
        input:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -31 - (i - 1) * 26)
        input:SetAutoFocus(false)
        input:SetNumeric(true)
        input:SetMaxLetters(8)
        local row = { label = label, input = input }
        XP.settingsRows[i] = row
        input:SetScript("OnEnterPressed", function(editBox)
            local amount = SafeNumber(editBox:GetText())
            if XP.SetMobXP(row.level, amount, PlayerLevel()) then
                editBox:ClearFocus()
                if amount == 0 then
                    Print("Level " .. tostring(row.level) .. " XP marked unknown")
                else
                    Print("saved " .. tostring(amount) .. " XP for level " .. tostring(row.level))
                end
                XP:Refresh()
                UpdateSettingsRows()
            else
                Print("enter a positive XP amount; zero is treated as unknown")
                UpdateSettingsRows()
            end
        end)
        input:SetScript("OnEscapePressed", function(editBox) editBox:ClearFocus(); UpdateSettingsRows() end)
    end
    local autoButton = CreateFrame("Button", nil, panel)
    autoButton:SetSize(220, 20)
    autoButton:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 32)
    local autoLabel = MakeText(autoButton, 9, "LEFT", 0, 0, "LEFT")
    XP.autoLearnLabel = autoLabel
    XP.autoLearnButton = autoButton
    autoButton:SetScript("OnClick", function()
        DB().autoLearnMobXP = not DB().autoLearnMobXP
        UpdateSettingsRows()
        XP:Refresh()
    end)
    local foodLabel = MakeText(panel, 8, "BOTTOMLEFT", 12, 11, "LEFT")
    foodLabel:SetWidth(226)
    if foodLabel.SetWordWrap then foodLabel:SetWordWrap(false) end
    XP.foodBonusLabel = foodLabel
    panel:SetScript("OnShow", UpdateSettingsRows)
    if panel.Hide then panel:Hide() end
    return panel
end

local function HasFoodEffectText(value)
    if type(value) ~= "string" then return false end
    local text = string.lower(value)
    -- Food buffs can be titled "Well Fed" while the remaining tooltip lines
    -- describe stamina, spirit, or another stat. Identify the aura itself,
    -- not its stat payload; the addon applies its fixed +5% kill-XP adjustment.
    if string.find(text, "well fed", 1, true) or string.find(text, "well%-fed") then return true end
    local hasExperience = string.find(text, "experience", 1, true) or string.find(text, "xp", 1, true)
    local hasFivePercent = string.find(text, "5%%") or string.find(text, "5 percent", 1, true) or
        string.find(text, "five percent", 1, true)
    return hasExperience and hasFivePercent and true or false
end

local function TooltipInfoText(info)
    if type(info) ~= "table" or type(info.lines) ~= "table" then return "" end
    local chunks = {}
    for _, line in ipairs(info.lines) do
        if type(line) == "table" then
            if type(line.leftText) == "string" then chunks[#chunks + 1] = line.leftText end
            if type(line.rightText) == "string" then chunks[#chunks + 1] = line.rightText end
        end
    end
    return table.concat(chunks, " ")
end

local function LegacyBuffTooltipText(index)
    if type(UnitBuff) ~= "function" then return nil end
    local okName, name = pcall(UnitBuff, "player", index)
    if not okName or not name then return nil end
    if not XP.foodTooltip then
        local ok, tooltip = pcall(CreateFrame, "GameTooltip", "MavoXPFoodScanTooltip", UIParent, "GameTooltipTemplate")
        if ok and tooltip then XP.foodTooltip = tooltip end
    end
    local tooltip = XP.foodTooltip
    if not tooltip or type(tooltip.SetUnitBuff) ~= "function" then return tostring(name) end
    pcall(function() tooltip:SetOwner(UIParent, "ANCHOR_NONE") end)
    pcall(function() tooltip:ClearLines() end)
    local ok = pcall(function() tooltip:SetUnitBuff("player", index) end)
    if not ok then return tostring(name) end
    local lineCount = 0
    pcall(function() lineCount = tooltip:NumLines() or 0 end)
    local chunks = { tostring(name) }
    for line = 1, math.min(30, lineCount) do
        local left = _G["MavoXPFoodScanTooltipTextLeft" .. tostring(line)]
        local right = _G["MavoXPFoodScanTooltipTextRight" .. tostring(line)]
        if left and left.GetText then
            local text = left:GetText()
            if type(text) == "string" then chunks[#chunks + 1] = text end
        end
        if right and right.GetText then
            local text = right:GetText()
            if type(text) == "string" then chunks[#chunks + 1] = text end
        end
    end
    pcall(function() tooltip:Hide() end)
    return table.concat(chunks, " ")
end

local function HasWellRestedEffectText(value)
    if type(value) ~= "string" then return false end
    local text = string.lower(value)
    text = string.gsub(text, "%-", " ")
    return string.find(text, "well rested", 1, true) ~= nil
end

local function DetectXPBonus(predicate)
    for index = 1, 40 do
        local text
        if C_TooltipInfo and type(C_TooltipInfo.GetUnitBuff) == "function" then
            local ok, info = pcall(C_TooltipInfo.GetUnitBuff, "player", index)
            if ok and info then text = TooltipInfoText(info) end
        end
        if not text or text == "" then text = LegacyBuffTooltipText(index) end
        if not text then break end
        if predicate(text) then return true end
    end
    return false
end

local function DetectXPFoodBonus()
    return DetectXPBonus(HasFoodEffectText)
end

local function DetectWellRestedBonus()
    return DetectXPBonus(HasWellRestedEffectText)
end

XP.DetectXPFoodBonus = DetectXPFoodBonus
XP.DetectWellRestedBonus = DetectWellRestedBonus

local function UpdateSettingsLabels()
    local db = DB()
    if XP.autoLearnLabel then XP.autoLearnLabel:SetText("Auto-learn uncovered levels: " .. (db.autoLearnMobXP and "ON" or "OFF")) end
    if XP.foodBonusLabel then
        local rested = RestedPool()
        local restedText = rested ~= nil and (FormatInteger(math.max(0, rested)) .. " XP") or "?"
        XP.foodBonusLabel:SetText("Food +5%: " .. (XP.foodBonusActive and "ON" or "off") ..
            " · Bag +3%: " .. (XP.wellRestedBonusActive and "ON" or "off") ..
            " · Rest: " .. restedText)
    end
end

function XP:ShowSettings()
    local panel = BuildSettingsPanel()
    UpdateSettingsRows()
    UpdateSettingsLabels()
    panel:Show()
    return panel
end

local function CaptureTargetLevel()
    XP.lastTargetLevel = nil
    if type(UnitExists) ~= "function" or type(UnitLevel) ~= "function" then return end
    local okExists, exists = pcall(UnitExists, "target")
    if not okExists or not exists then return end
    local okLevel, level = pcall(UnitLevel, "target")
    level = okLevel and SafeNumber(level) or nil
    if level and level > 0 then XP.lastTargetLevel = level end
end

local function TargetIsDead()
    local isDead = UnitIsDeadOrGhost or UnitIsDead
    if type(isDead) ~= "function" then return false end
    local ok, dead = pcall(isDead, "target")
    return ok and dead and true or false
end

local LearnXPFromGain

local function CaptureTargetXPContext(mobLevel)
    if not mobLevel then
        CaptureTargetLevel()
        mobLevel = XP.lastTargetLevel
    end
    if not mobLevel then return nil end
    local previous = XP.lastXPState or {}
    XP.foodBonusActive = DetectXPFoodBonus()
    XP.wellRestedBonusActive = DetectWellRestedBonus()
    local restedBefore = XP.lastXPUpdateState and SafeNumber(XP.lastXPUpdateState.rested)
    if restedBefore == nil then restedBefore = SafeNumber(previous.rested) end
    local liveRested = RestedPool()
    if liveRested ~= nil and (restedBefore == nil or liveRested > restedBefore) then
        restedBefore = liveRested
    end
    return {
        level = mobLevel,
        playerLevel = previous.playerLevel or PlayerLevel(),
        restedBefore = restedBefore,
        restedActive = restedBefore ~= nil and restedBefore > 0 or false,
        foodBonusActive = XP.foodBonusActive,
        wellRestedBonusActive = XP.wellRestedBonusActive,
        at = Now(),
    }
end

local function CapturePendingTargetXP(mobLevel)
    if not DB().autoLearnMobXP then return end
    local context = CaptureTargetXPContext(mobLevel)
    if context then XP.pendingTargetXP = context end
end

LearnXPFromGain = function(gained, restedUsed)
    local db = DB()
    local pending = XP.pendingTargetXP
    if not gained or gained <= 0 or not pending then return end
    XP.pendingTargetXP = nil
    if not db.autoLearnMobXP then return end
    if (Now() - pending.at) > 8 then return end
    local playerLevel = pending.playerLevel or PlayerLevel()
    local saved = MobXPLevelTable(playerLevel, false)
    local savedValue = saved and saved[tostring(pending.level)]
    -- Screenshot-backed rows are authoritative and must not be rewritten by
    -- an event-order/buff-tooltip miss. Auto-learn only fills uncovered rows
    -- or refreshes an explicit per-character override.
    if PresetMobXP(pending.level, playerLevel) and savedValue == nil then return end
    if savedValue == false then return end
    -- Prefer the pool delta measured from the death-time snapshot. An
    -- UPDATE_EXHAUSTION event can refresh lastXPState before PLAYER_XP_UPDATE,
    -- which would otherwise hide the rested amount spent on this kill.
    local liveRested = RestedPool()
    if pending.restedBefore ~= nil and liveRested ~= nil then
        local killRestedUsed = math.max(0, pending.restedBefore - liveRested)
        if killRestedUsed > 0 then restedUsed = killRestedUsed end
    end
    -- A positive gain attributed to this dead target is the live measurement;
    -- use it to refresh the estimate even when a manual value already exists.
    local foodFactor = XP.BonusMultiplier(pending.foodBonusActive, pending.wellRestedBonusActive)
    local baseXP
    if restedUsed ~= nil and restedUsed > 0 then
        -- GetXPExhaustion is the bonus portion consumed. Remove food scaling
        -- first, then subtract the measured rested-pool delta.
        baseXP = (gained / foodFactor) - restedUsed
    else
        -- A rested pool being available does not prove that this award used it.
        -- Without a measured pool delta, avoid halving ordinary XP gains.
        baseXP = gained / foodFactor
    end
    if not baseXP or baseXP <= 0 then
        -- If the client reports the whole awarded amount as spent rested XP,
        -- the subtraction collapses to zero. Fall back to the known doubled
        -- rested multiplier rather than learning a false zero.
        if pending.restedActive then
            baseXP = gained / (foodFactor * 2)
        else
            return
        end
    end
    if XP.SetMobXP(pending.level, baseXP, playerLevel) then
        XP.lastTargetLevel = nil
        if XP.settingsFrame and XP.settingsFrame.IsShown and XP.settingsFrame:IsShown() then
            UpdateSettingsRows()
        end
    end
end

local function SetPercentDisplay(value)
    XP.percentText:SetText(value)
    UpdatePercentBox()
end

local function ApplyXPStatusStyle()
    if not XP.percentText then return end
    if XP.restedXPActive then
        XP.percentText:SetTextColor(0.58, 0.84, 1.0, 1) -- light blue: rested pool available
    else
        XP.percentText:SetTextColor(0.78, 0.64, 1.0, 1) -- light purple: no rested pool
    end
    if XP.percentBox then
        if XP.foodBonusActive then XP.percentBox:Show() else XP.percentBox:Hide() end
    end
end

function XP:Refresh()
    if not self.percentText or not self.remainingText then return end
    self.foodBonusActive = DetectXPFoodBonus()
    self.wellRestedBonusActive = DetectWellRestedBonus()
    local rested = RestedPool()
    self.restedXPActive = rested ~= nil and rested > 0 or false
    ApplyXPStatusStyle()
    local current, maximum
    local ok = pcall(function()
        current = UnitXP("player")
        maximum = UnitXPMax("player")
    end)
    if not ok then
        SetPercentDisplay("XP unavailable")
        self.remainingText:SetText("")
        if self.progressFill then self.progressFill:SetWidth(0) end
        return
    end
    current = SafeNumber(current)
    maximum = SafeNumber(maximum)
    if not current or not maximum or maximum <= 0 then
        SetPercentDisplay("MAX LEVEL")
        self.remainingText:SetText("")
        if self.progressFill then self.progressFill:SetWidth(0) end
        return
    end
    current = math.max(0, math.min(current, maximum))
    local gainBaseline = self.lastXPUpdateState or self.lastXPState
    if gainBaseline then
        local gained
        if gainBaseline.maximum == maximum and current > gainBaseline.current then
            gained = current - gainBaseline.current
        elseif maximum > gainBaseline.maximum and current >= 0 then
            gained = (gainBaseline.maximum - gainBaseline.current) + current
        end
        if gained and gained > 0 then
            local restedUsed
            if gainBaseline.rested ~= nil and rested ~= nil then
                restedUsed = math.max(0, gainBaseline.rested - rested)
            end
            if self.pendingTargetXP then
                LearnXPFromGain(gained, restedUsed)
            end
        end
    end
    self.lastXPState = { current = current, maximum = maximum, rested = rested,
        playerLevel = PlayerLevel() }
    local remaining = math.max(0, maximum - current)
    local percent = math.floor((current / maximum * 100) + 0.5)
    SetPercentDisplay(string.format("%d%%", percent))
    self.remainingText:SetText(FormatInteger(remaining) .. " XP left")
    RefreshForecast(remaining)
    UpdateSettingsLabels()
    if self.progressFill and self.frame then
        local ratio = current / maximum
        self.progressFill:SetWidth(math.max(0, self.frame:GetWidth() - 12) * ratio)
    end
    if self.frame and DB().anchorToPowerBar then
        PositionHUD(self.frame, DB())
    end
end

local function SetLocked(locked)
    local db = DB()
    db.locked = locked and true or false
    if XP.frame then XP.frame:EnableMouse(not db.locked) end
    if XP.resizeGrip then
        if XP.resizeGrip.SetShown then XP.resizeGrip:SetShown(not db.locked)
        elseif not db.locked then XP.resizeGrip:Show() else XP.resizeGrip:Hide() end
    end
end

local function SetHUDVisible(frame, shown)
    if shown then frame:Show() else frame:Hide() end
    if XP.forecastFrame then
        if shown then XP.forecastFrame:Show() else XP.forecastFrame:Hide() end
    end
end

local function BuildFrame()
    if XP.frame then return XP.frame end

    -- Deliberately follow the working Fishing HUD: a normal UIParent child,
    -- HIGH strata, frame-local textures/fontstrings, and SetColorTexture.
    local ok, frame = pcall(CreateFrame, "Frame", "MavoMusicLevelXPHUD", UIParent)
    if not ok or not frame then frame = CreateFrame("Frame", nil, UIParent) end
    XP.frame = frame

    local db = DB()
    db.height = math.max(140, math.min(320, SafeNumber(db.height) or DEFAULTS.height))
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    if frame.SetResizable then pcall(frame.SetResizable, frame, true) end
    if frame.SetClampedToScreen then pcall(frame.SetClampedToScreen, frame, true) end
    PositionHUD(frame, db)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(frame)
    background:SetColorTexture(0.035, 0.045, 0.055, 0.97)
    AddBorder(frame, { 0.20, 0.78, 1.0 })

    XP.titleText = nil

    local percentText = MakeText(frame, 20, "TOPLEFT", 14, -14, "LEFT")
    if percentText.SetDrawLayer then percentText:SetDrawLayer("OVERLAY", 0) end
    percentText:SetTextColor(0.78, 0.64, 1.0, 1)
    percentText:SetText("--%")
    XP.percentText = percentText

    -- A thin, content-sized neon-yellow rectangle is clearer than layered
    -- duplicate glyphs and only appears while the Well Fed bonus is active.
    local percentBox = CreateFrame("Frame", nil, frame)
    XP.percentBox = percentBox
    percentBox:SetFrameStrata("HIGH")
    percentBox:EnableMouse(false)
    percentBox:SetPoint("TOPLEFT", percentText, "TOPLEFT", -2, 2)
    XP.percentBoxBorder = AddBorder(percentBox, { 1.0, 0.92, 0.02 }, 1)
    percentBox:Hide()
    UpdatePercentBox()

    local remainingText = MakeText(frame, 11, "TOPRIGHT", -14, -14, "RIGHT")
    remainingText:SetTextColor(1.0, 0.82, 0.24, 1)
    remainingText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    if remainingText.SetWordWrap then remainingText:SetWordWrap(false) end
    XP.remainingText = remainingText

    BuildForecastFrame()

    local track = frame:CreateTexture(nil, "ARTWORK")
    track:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 5)
    track:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 5)
    track:SetHeight(3)
    track:SetColorTexture(0.16, 0.17, 0.18, 1)
    local fill = frame:CreateTexture(nil, "OVERLAY")
    fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
    fill:SetHeight(3)
    fill:SetWidth(0)
    fill:SetColorTexture(0.14, 0.67, 0.39, 1)
    XP.progressFill = fill

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    if grip.SetNormalTexture then grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") end
    if grip.SetHighlightTexture then grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight") end
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and not DB().locked and frame.StartSizing then
            DetachFromPowerBar(frame, DB())
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        SavePosition(frame, true)
        SetFontSize()
    end)
    XP.resizeGrip = grip

    frame:SetScript("OnDragStart", function(self)
        if not DB().locked then
            DetachFromPowerBar(self, DB())
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, false)
    end)
    frame:SetScript("OnSizeChanged", function(self)
        local saved = DB()
        saved.width = self:GetWidth()
        saved.height = self:GetHeight()
        SetFontSize()
        XP:Refresh()
    end)
    frame:SetScript("OnEnter", function()
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:SetText("Level XP")
        GameTooltip:AddLine("Drag to move · drag the bottom-right corner to resize", 0.8, 0.85, 0.9, true)
        GameTooltip:AddLine(ADDON_NAME == "LevelXP" and
            "Use the minimap button or /xp settings to edit values" or
            "Use the Addondon XP Settings button or /xp settings to edit values", 0.8, 0.85, 0.9, true)
        GameTooltip:AddLine("/xp scale 30-200 · /xp reset", 0.8, 0.85, 0.9, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    SetFontSize()
    SetLocked(db.locked)
    SetHUDVisible(frame, db.hidden ~= true)
    XP:Refresh()
    return frame
end

XP.BuildFrame = BuildFrame

function XP:SetVisible(shown)
    local frame = BuildFrame()
    SetHUDVisible(frame, shown)
    DB().hidden = not shown
    if shown then self:Refresh() end
end

local function Reset()
    local db = DB()
    db.point, db.relativePoint = DEFAULTS.point, DEFAULTS.relativePoint
    db.x, db.y = DEFAULTS.x, DEFAULTS.y
    db.width, db.height = DEFAULTS.width, DEFAULTS.height
    db.scale = DEFAULTS.scale
    db.anchorToPowerBar = true
    db.hidden, db.locked = false, false
    if XP.frame then
        PositionHUD(XP.frame, db)
        SetHUDVisible(XP.frame, true)
    end
    SetLocked(false)
    SetFontSize()
    XP:Refresh()
end

local function HandleCommand(message)
    local command = string.lower((string.match(message or "", "^%s*(.-)%s*$")) or "")
    local frame = BuildFrame()
    local db = DB()

    if command == "" or command == "toggle" then
        local show = not frame:IsShown()
        SetHUDVisible(frame, show)
        db.hidden = not show
        if show then XP:Refresh() end
    elseif command == "show" then
        SetHUDVisible(frame, true)
        db.hidden = false
        XP:Refresh()
    elseif command == "hide" then
        SetHUDVisible(frame, false)
        db.hidden = true
    elseif command == "lock" then
        SetLocked(true)
        Print("frame locked")
    elseif command == "unlock" then
        SetLocked(false)
        Print("frame unlocked; drag to move or use the bottom-right grip to resize")
    elseif string.match(command, "^scale") then
        local percent = SafeNumber(string.match(command, "^scale%s+(%d+)$"))
        if percent then
            percent = math.max(30, math.min(200, percent))
            db.scale = percent / 100
            if frame.SetScale then frame:SetScale(db.scale) end
            Print("full HUD scaled to " .. tostring(percent) .. "%")
        else
            Print("use /xp scale 30-200 · current scale " .. tostring(math.floor((db.scale or DEFAULTS.scale) * 100)) .. "%")
        end
    elseif command == "settings" then
        XP:ShowSettings()
    elseif command == "reset" then
        Reset()
        Print("position and size reset")
    elseif command == "status" then
        local point, _, relativePoint, x, y = frame:GetPoint(1)
        Print("HUD " .. (frame:IsShown() and "shown" or "hidden") .. " · " ..
            tostring(math.floor(frame:GetWidth())) .. "x" .. tostring(math.floor(frame:GetHeight())) ..
            " · " .. tostring(point) .. " " .. tostring(relativePoint) .. " " ..
            tostring(math.floor(x or 0)) .. "," .. tostring(math.floor(y or 0)) ..
            " · scale " .. tostring(math.floor((DB().scale or DEFAULTS.scale) * 100)) .. "%" ..
            " · power-bar anchored " .. tostring(DB().anchorToPowerBar) ..
            " · UI version " .. tostring(DB().hudVersion))
    elseif command == "help" then
        Print("/xp show · /xp hide · /xp settings · /xp scale 30-200 · /xp lock · /xp unlock · /xp reset · /xp status")
    else
        Print("unknown command. Use /xp help")
    end
end

local function StoreXPUpdateBaseline()
    local state = XP.lastXPState
    if not state then return end
    XP.lastXPUpdateState = {
        current = state.current,
        maximum = state.maximum,
        rested = state.rested,
        playerLevel = state.playerLevel,
    }
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("UPDATE_EXHAUSTION")
events:RegisterEvent("UNIT_AURA")
events:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then DB() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        BuildFrame()
        XP:Refresh()
        StoreXPUpdateBaseline()
    elseif event == "UNIT_AURA" and arg1 == "player" then
        XP:Refresh()
    elseif event == "PLAYER_LEVEL_UP" then
        UpdateSettingsRows()
        XP:Refresh()
    elseif event == "PLAYER_XP_UPDATE" then
        -- Learn only when the current target is already reported dead. This
        -- avoids combat-log subscriptions and does not guess about off-target kills.
        if TargetIsDead() then CapturePendingTargetXP() end
        XP:Refresh()
        StoreXPUpdateBaseline()
    elseif event == "UPDATE_EXHAUSTION" then
        local rested = RestedPool()
        local currentXP
        if type(UnitXP) == "function" then
            local ok, value = pcall(UnitXP, "player")
            if ok then currentXP = SafeNumber(value) end
        end
        -- UPDATE_EXHAUSTION can arrive after XP has already advanced but
        -- before PLAYER_XP_UPDATE. Preserve the prior-event baseline then.
        if rested ~= nil and XP.lastXPUpdateState
            and currentXP == XP.lastXPUpdateState.current then
            XP.lastXPUpdateState.rested = rested
        end
        XP:Refresh()
    end
end)
SLASH_LEVELXP1 = "/xp"
SLASH_LEVELXP2 = "/levelxp"
SlashCmdList["LEVELXP"] = HandleCommand
