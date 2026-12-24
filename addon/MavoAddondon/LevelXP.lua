local ADDON_NAME = "MavoAddondon"
local FORECAST_ROW_COUNT = 7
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
    percentOutlineTexts = {},
    restedXPActive = false,
    foodTooltip = nil,
    foodBonusActive = false,
    settingsFrame = nil,
    settingsRows = {},
    settingsCloseButton = nil,
    lastXPState = nil,
    pendingCombatXP = nil,
    lastTargetLevel = nil,
    targetLevelByGUID = {},
    currentTrackedTargetGUID = nil,
    xpUpdateContext = nil,
    recentXPUpdate = nil,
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
    local levels = XP.LevelWindow(playerLevel)
    if not levels then return nil end
    local first = levels[1]
    -- The silver duplicate is a deliberate above/below-level comparison row;
    -- the orange final row samples four levels above the player.
    return { first, levels[1], levels[2], levels[3], levels[4], levels[5], playerLevel + 4 }
end

function XP.KillsNeeded(remainingXP, mobXP, applyBonus)
    remainingXP, mobXP = SafeNumber(remainingXP), SafeNumber(mobXP)
    if not remainingXP or not mobXP or mobXP <= 0 then return nil end
    if remainingXP <= 0 then return 0 end
    local effectiveXP = mobXP * (applyBonus and 1.05 or 1)
    return math.ceil(remainingXP / effectiveXP)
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

function XP.GetMobXP(mobLevel, playerLevel)
    mobLevel = SafeNumber(mobLevel)
    if not mobLevel then return nil end
    local values = MobXPLevelTable(playerLevel, false)
    return values and SafeNumber(values[tostring(mobLevel)]) or nil
end

function XP.SetMobXP(mobLevel, amount, playerLevel)
    mobLevel, amount = SafeNumber(mobLevel), SafeNumber(amount)
    if not mobLevel or mobLevel < 1 or not amount or amount < 0 then return false end
    if amount == 0 then
        local values = MobXPLevelTable(playerLevel, false)
        if values then values[tostring(mobLevel)] = nil end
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
    if WarRoomXPDB.mobXPDataVersion ~= 1 then
        for _, byPlayerLevel in pairs(WarRoomXPDB.mobXPByCharacter) do
            if type(byPlayerLevel) == "table" then
                for _, byMobLevel in pairs(byPlayerLevel) do
                    if type(byMobLevel) == "table" then
                        for mobLevel, storedXP in pairs(byMobLevel) do
                            local amount = SafeNumber(storedXP)
                            if not amount or amount <= 0 then
                                byMobLevel[mobLevel] = nil
                            else
                                byMobLevel[mobLevel] = math.floor(amount + 0.5)
                            end
                        end
                    end
                end
            end
        end
        WarRoomXPDB.mobXPDataVersion = 1
    end
    if WarRoomXPDB.autoLearnMobXP == nil then WarRoomXPDB.autoLearnMobXP = true end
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
    local offsets = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 },
        { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }
    for index, outline in ipairs(XP.percentOutlineTexts or {}) do
        local offset = offsets[index]
        outline:ClearAllPoints()
        outline:SetPoint("TOPLEFT", XP.frame, "TOPLEFT", percentX + offset[1], summaryY + offset[2])
        outline:SetFont(font, percentSize, "")
        outline:SetWidth(percentWidth)
        outline:SetJustifyH("LEFT")
    end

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
        { 0.75, 0.75, 0.78, 1 }, -- silver duplicate comparison row
        { 0.72, 1.00, 0.50, 1 }, -- light green
        { 0.28, 0.88, 0.38, 1 }, -- green
        { 0.12, 0.52, 0.25, 1 }, -- dark green
        { 0.78, 0.62, 0.20, 1 }, -- dark yellow
        { 1.00, 0.88, 0.32, 1 }, -- yellow
        { 1.00, 0.52, 0.16, 1 }, -- orange test row four levels above player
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
        XP.forecastRows[i] = { frame = row, label = levelText, count = countText, color = levelColors[i] }
    end
    LayoutForecastFrame = function()
        if not XP.frame or not XP.forecastFrame then return end
        local width = math.max(200, XP.frame:GetWidth() - 20)
        local height = math.max(76, XP.frame:GetHeight() - 44)
        SetFrameSize(XP.forecastFrame, width, height)
        XP.forecastFrame:ClearAllPoints()
        XP.forecastFrame:SetPoint("TOPLEFT", XP.frame, "TOPLEFT", 10, -45)
        XP.forecastTitle:ClearAllPoints()
        XP.forecastTitle:SetPoint("TOP", XP.forecastFrame, "TOP", 0, -1)
        local rowGap = math.max(11, math.min(16, (height - 19) / #XP.forecastRows))
        local rowHeight = math.max(10, rowGap - 1)
        local rowFont = math.max(10, math.min(15, rowHeight * 1.0))
        for i, row in ipairs(XP.forecastRows) do
            row.frame:ClearAllPoints()
            row.frame:SetSize(width - 8, rowHeight)
            row.frame:SetPoint("TOPLEFT", XP.forecastFrame, "TOPLEFT", 4, -21 - ((i - 1) * rowGap))
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row.frame, "LEFT", 8, 0)
            row.label:SetWidth((width - 24) * 0.42)
            row.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", rowFont, "OUTLINE")
            row.count:ClearAllPoints()
            row.count:SetPoint("RIGHT", row.frame, "RIGHT", -8, 0)
            row.count:SetWidth((width - 24) * 0.54)
            row.count:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", rowFont, "OUTLINE")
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
            local estimate = mobXP and XP.KillsNeeded(remainingXP, mobXP, XP.foodBonusActive)
            row.label:SetText("Level " .. tostring(mobLevel))
            if row.color then row.label:SetTextColor(row.color[1], row.color[2], row.color[3], row.color[4] or 1) end
            if estimate ~= nil then
                row.count:SetText(tostring(estimate) .. " mobs")
                row.count:SetTextColor(0.82, 0.84, 0.88, 1)
            else
                row.count:SetText("Unknown")
                row.count:SetTextColor(1.0, 0.24, 0.24, 1)
            end
        end
    end
end

local function UpdateSettingsRows()
    local levels = XP.LevelWindow(PlayerLevel())
    if not levels then return end
    local playerLevel = PlayerLevel()
    for i, mobLevel in ipairs(levels) do
        local row = XP.settingsRows[i]
        if row then
            row.level = mobLevel
            row.label:SetText("Level " .. tostring(mobLevel))
            local value = XP.GetMobXP(mobLevel, playerLevel)
            row.input:SetText(value and tostring(value) or "")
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
    local foodLabel = MakeText(panel, 9, "BOTTOMLEFT", 12, 11, "LEFT")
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

local function DetectXPFoodBonus()
    for index = 1, 40 do
        local text
        if C_TooltipInfo and type(C_TooltipInfo.GetUnitBuff) == "function" then
            local ok, info = pcall(C_TooltipInfo.GetUnitBuff, "player", index)
            if ok and info then text = TooltipInfoText(info) end
        end
        if not text or text == "" then text = LegacyBuffTooltipText(index) end
        if not text then break end
        if HasFoodEffectText(text) then return true end
    end
    return false
end

XP.DetectXPFoodBonus = DetectXPFoodBonus

local function UpdateSettingsLabels()
    local db = DB()
    if XP.autoLearnLabel then XP.autoLearnLabel:SetText("Auto-learn from kills: " .. (db.autoLearnMobXP and "ON" or "OFF")) end
    if XP.foodBonusLabel then XP.foodBonusLabel:SetText("5% XP food bonus: " .. (XP.foodBonusActive and "detected" or "not detected")) end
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

local function TargetGUID()
    if type(UnitGUID) ~= "function" then return nil end
    local ok, guid = pcall(UnitGUID, "target")
    if ok then return guid end
    return nil
end

local LearnXPFromGain

local function CaptureTargetXPContext(mobLevel, targetGUID)
    if not mobLevel then
        CaptureTargetLevel()
        mobLevel = XP.lastTargetLevel
    end
    if not mobLevel then return nil end
    if targetGUID == nil then targetGUID = TargetGUID() end
    local previous = XP.lastXPState or {}
    XP.foodBonusActive = DetectXPFoodBonus()
    local restedBefore = SafeNumber(previous.rested)
    local liveRested = RestedPool()
    if liveRested ~= nil and (restedBefore == nil or liveRested > restedBefore) then
        restedBefore = liveRested
    end
    return {
        level = mobLevel,
        targetGUID = targetGUID,
        playerLevel = previous.playerLevel or PlayerLevel(),
        restedBefore = restedBefore,
        restedActive = restedBefore ~= nil and restedBefore > 0 or false,
        foodBonusActive = XP.foodBonusActive,
        at = Now(),
    }
end

local function CapturePendingTargetXP(mobLevel, targetGUID)
    if not DB().autoLearnMobXP then return end
    local context = CaptureTargetXPContext(mobLevel, targetGUID)
    if not context then return end
    local existing = XP.pendingCombatXP
    if existing and existing.level == context.level and existing.targetGUID == context.targetGUID
        and (context.at - existing.at) <= 8 then
        return
    end
    XP.pendingCombatXP = context
end

local function RememberCurrentTargetLevel()
    local targetGUID = TargetGUID()
    if not targetGUID then return end
    local now = Now()
    local entry
    local readOK
    readOK, entry = pcall(function() return XP.targetLevelByGUID[targetGUID] end)
    if readOK and entry then
        entry.seenAt = now
        XP.currentTrackedTargetGUID = targetGUID
        return
    end
    CaptureTargetLevel()
    if not XP.lastTargetLevel then return end
    local saved = { level = XP.lastTargetLevel, seenAt = now }
    local saveOK = pcall(function() XP.targetLevelByGUID[targetGUID] = saved end)
    if saveOK then XP.currentTrackedTargetGUID = targetGUID end
    for guid, record in pairs(XP.targetLevelByGUID) do
        if not record or (now - (record.seenAt or 0)) > 120 then
            XP.targetLevelByGUID[guid] = nil
        end
    end
end

local function CombatLogDeathMatchesTarget(destGUID)
    local targetGUID = TargetGUID()
    local ok, matches = pcall(function()
        return targetGUID ~= nil and destGUID ~= nil and targetGUID == destGUID
    end)
    return ok and matches or false
end

local function RecentXPMatchesTarget(recent, targetGUID)
    if not recent or not recent.context or not targetGUID or (Now() - recent.at) > 5 then return false end
    local ok, matches = pcall(function() return recent.context.targetGUID == targetGUID end)
    return ok and matches or false
end

local function CaptureCombatLogDeath()
    if not DB().autoLearnMobXP or type(CombatLogGetCurrentEventInfo) ~= "function" then return end
    RememberCurrentTargetLevel()
    local ok, timestamp, subevent, hideCaster, sourceGUID, sourceName, sourceFlags,
        sourceRaidFlags, destGUID = pcall(CombatLogGetCurrentEventInfo)
    local deathCheckOK, isDeath = pcall(function()
        return subevent == "UNIT_DIED" or subevent == "UNIT_DESTROYED"
    end)
    if not ok or not deathCheckOK or not isDeath then return end
    local recent = XP.recentXPUpdate
    if RecentXPMatchesTarget(recent, destGUID) then
        XP.pendingCombatXP = recent.context
        XP.recentXPUpdate = nil
        LearnXPFromGain(recent.gained, recent.restedUsed)
        XP:Refresh()
        return
    end
    local level
    if CombatLogDeathMatchesTarget(destGUID) then
        CaptureTargetLevel()
        level = XP.lastTargetLevel
    else
        local readOK, entry = pcall(function() return XP.targetLevelByGUID[destGUID] end)
        if readOK and entry then level = entry.level end
    end
    if level then CapturePendingTargetXP(level, destGUID) end
end

LearnXPFromGain = function(gained, restedUsed)
    local db = DB()
    local pending = XP.pendingCombatXP
    if not gained or gained <= 0 or not pending then return end
    XP.pendingCombatXP = nil
    if not db.autoLearnMobXP then return end
    if (Now() - pending.at) > 8 then return end
    local playerLevel = pending.playerLevel or PlayerLevel()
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
    local foodFactor = pending.foodBonusActive and 1.05 or 1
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
    for _, outline in ipairs(XP.percentOutlineTexts or {}) do outline:SetText(value) end
end

local function ApplyXPStatusStyle()
    if not XP.percentText then return end
    if XP.restedXPActive then
        XP.percentText:SetTextColor(0.58, 0.84, 1.0, 1) -- light blue: rested pool available
    else
        XP.percentText:SetTextColor(0.78, 0.64, 1.0, 1) -- light purple: no rested pool
    end
    for _, outline in ipairs(XP.percentOutlineTexts or {}) do
        if XP.foodBonusActive then outline:Show() else outline:Hide() end
    end
end

function XP:Refresh()
    if not self.percentText or not self.remainingText then return end
    self.foodBonusActive = DetectXPFoodBonus()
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
    if self.lastXPState then
        local gained
        if self.lastXPState.maximum == maximum and current > self.lastXPState.current then
            gained = current - self.lastXPState.current
        elseif maximum > self.lastXPState.maximum and current >= 0 then
            gained = (self.lastXPState.maximum - self.lastXPState.current) + current
        end
        if gained and gained > 0 then
            local restedUsed
            if self.lastXPState.rested ~= nil and rested ~= nil then
                restedUsed = math.max(0, self.lastXPState.rested - rested)
            end
            if self.pendingCombatXP then
                LearnXPFromGain(gained, restedUsed)
            elseif self.xpUpdateContext and self.xpUpdateContext.targetGUID then
                self.recentXPUpdate = {
                    context = self.xpUpdateContext,
                    gained = gained,
                    restedUsed = restedUsed,
                    at = Now(),
                }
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

    XP.percentOutlineTexts = {}
    local percentOffsets = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 },
        { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }
    for _, offset in ipairs(percentOffsets) do
        local outline = MakeText(frame, 20, "TOPLEFT", 13 + offset[1], -14 + offset[2], "LEFT")
        if outline.SetDrawLayer then outline:SetDrawLayer("ARTWORK", 7) end
        outline:SetTextColor(1.0, 0.92, 0.02, 1)
        outline:SetWidth((db.width - 28) * 0.29)
        outline:Hide()
        XP.percentOutlineTexts[#XP.percentOutlineTexts + 1] = outline
    end

    local percentText = MakeText(frame, 20, "TOPLEFT", 14, -14, "LEFT")
    if percentText.SetDrawLayer then percentText:SetDrawLayer("OVERLAY", 0) end
    percentText:SetTextColor(0.78, 0.64, 1.0, 1)
    percentText:SetText("--%")
    XP.percentText = percentText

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
        GameTooltip:AddLine("Use the Addondon XP Settings button or /xp settings to edit values", 0.8, 0.85, 0.9, true)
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

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("UPDATE_EXHAUSTION")
events:RegisterEvent("UNIT_AURA")
events:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then DB() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        BuildFrame()
        XP:Refresh()
    elseif event == "UNIT_AURA" and arg1 == "player" then
        XP:Refresh()
    elseif event == "PLAYER_LEVEL_UP" then
        UpdateSettingsRows()
        XP:Refresh()
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        -- The target-death record arrives before XP updates on many clients;
        -- snapshot its level and bonus state so later updates can be attributed
        -- even if the target's dead flag is not ready during PLAYER_XP_UPDATE.
        CaptureCombatLogDeath()
    elseif event == "PLAYER_XP_UPDATE" then
        XP.recentXPUpdate = nil
        local targetContext = CaptureTargetXPContext()
        -- Keep a fallback for clients without accessible combat-log details.
        if TargetIsDead() then
            CapturePendingTargetXP()
            targetContext = XP.pendingCombatXP or targetContext
        end
        XP.xpUpdateContext = targetContext
        XP:Refresh()
        XP.xpUpdateContext = nil
    elseif event == "UPDATE_EXHAUSTION" then
        XP:Refresh()
    end
end)
SLASH_LEVELXP1 = "/xp"
SLASH_LEVELXP2 = "/levelxp"
SlashCmdList["LEVELXP"] = HandleCommand
