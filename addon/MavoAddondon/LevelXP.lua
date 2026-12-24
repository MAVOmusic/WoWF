local ADDON_NAME = "MavoAddondon"
local DEFAULTS = {
    point = "BOTTOMLEFT",
    relativePoint = "BOTTOMLEFT",
    x = 74,
    y = 690,
    width = 140,
    height = 112,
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
    foodTooltip = nil,
    foodBonusActive = false,
    settingsFrame = nil,
    settingsRows = {},
    settingsCloseButton = nil,
    lastXPState = nil,
    pendingCombatXP = nil,
    lastTargetLevel = nil,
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
    -- Reset once for this new frame implementation so it cannot inherit stale
    -- geometry or a hidden flag from the earlier HUD experiments.
    if WarRoomXPDB.hudVersion ~= 13 then
        for key, value in pairs(DEFAULTS) do WarRoomXPDB[key] = value end
        WarRoomXPDB.hudVersion = 13
    end
    if type(WarRoomXPDB.mobXPByCharacter) ~= "table" then WarRoomXPDB.mobXPByCharacter = {} end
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
        pcall(frame.SetResizeBounds, frame, 96, 100, 900, 240)
    else
        if frame.SetMinResize then pcall(frame.SetMinResize, frame, 96, 100) end
        if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, 900, 240) end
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
        local powerBar, width = FindPlayerPowerBar()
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
            width = DEFAULTS.width
        end
        db.width = width
        SetFrameSize(frame, width, db.height)
        if frame.SetResizeBounds then
            pcall(frame.SetResizeBounds, frame, width, 100, width, 200)
        else
            if frame.SetMinResize then pcall(frame.SetMinResize, frame, width, 100) end
            if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, width, 200) end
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
    local leftWidth = math.max(1, width - 16)
    local percentSize = math.max(6, math.min(18, math.min(leftWidth / 5, height * 0.18)))
    local remainingSize = math.max(5, math.min(10, math.min(leftWidth / 9, height * 0.10)))
    local titleSize = math.max(5, math.min(12, math.min(width * 0.06, height * 0.12)))
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    XP.percentText:SetFont(font, percentSize, "")
    XP.remainingText:SetFont(font, remainingSize, "")
    if XP.titleText then XP.titleText:SetFont(font, titleSize, "") end
    XP.percentText:SetWidth(leftWidth)
    XP.remainingText:SetWidth(leftWidth)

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

local function AddBorder(frame, color)
    local function Edge(points, dimension, thickness)
        local texture = frame:CreateTexture(nil, "BORDER")
        for _, point in ipairs(points) do texture:SetPoint(point, frame, point, 0, 0) end
        if dimension == "width" then texture:SetWidth(thickness) else texture:SetHeight(thickness) end
        texture:SetColorTexture(color[1], color[2], color[3], 1)
    end
    Edge({ "TOPLEFT", "TOPRIGHT" }, "height", 3)
    Edge({ "BOTTOMLEFT", "BOTTOMRIGHT" }, "height", 3)
    Edge({ "TOPLEFT", "BOTTOMLEFT" }, "width", 3)
    Edge({ "TOPRIGHT", "BOTTOMRIGHT" }, "width", 3)
end

local function BuildForecastFrame()
    if XP.forecastFrame then return XP.forecastFrame end
    local panel = CreateFrame("Frame", nil, UIParent)
    XP.forecastFrame = panel
    panel:SetFrameStrata("HIGH")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(false)
    local background = panel:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(panel)
    background:SetColorTexture(0.025, 0.04, 0.055, 0.96)
    AddBorder(panel, { 0.20, 0.78, 1.0 })

    local heading = MakeText(panel, 9, "TOPLEFT", 9, -6, "LEFT")
    heading:SetTextColor(0.45, 0.86, 1, 1)
    heading:SetText("MOBS TO LEVEL")
    XP.forecastTitle = heading
    XP.forecastRows = {}
    for i = 1, 5 do
        local row = CreateFrame("Frame", nil, panel)
        local rowBackground = row:CreateTexture(nil, "BACKGROUND")
        rowBackground:SetAllPoints(row)
        rowBackground:SetColorTexture(0.08, 0.12, 0.16, i % 2 == 0 and 0.7 or 0.42)
        local levelText = MakeText(row, 9, "LEFT", 6, 0, "LEFT")
        levelText:SetTextColor(0.78, 0.84, 0.9, 1)
        local countText = MakeText(row, 9, "RIGHT", -6, 0, "RIGHT")
        countText:SetTextColor(0.92, 0.94, 0.98, 1)
        XP.forecastRows[i] = { frame = row, label = levelText, count = countText }
    end
    LayoutForecastFrame = function()
        if not XP.frame or not XP.forecastFrame then return end
        local width = math.max(124, math.min(180, XP.frame:GetWidth() * 0.9))
        local height = math.max(100, XP.frame:GetHeight())
        SetFrameSize(XP.forecastFrame, width, height)
        XP.forecastFrame:ClearAllPoints()
        XP.forecastFrame:SetPoint("LEFT", XP.frame, "RIGHT", 4, 0)
        local topPadding, bottomPadding = 24, 8
        local rowGap = math.max(13, (height - topPadding - bottomPadding) / #XP.forecastRows)
        local rowHeight = math.max(12, rowGap - 2)
        local rowFont = math.max(7, math.min(11, rowHeight * 0.58))
        for i, row in ipairs(XP.forecastRows) do
            row.frame:ClearAllPoints()
            row.frame:SetSize(width - 16, rowHeight)
            row.frame:SetPoint("TOPLEFT", XP.forecastFrame, "TOPLEFT", 8, -topPadding - ((i - 1) * rowGap))
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row.frame, "LEFT", 6, 0)
            row.label:SetWidth((width - 24) * 0.34)
            row.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", rowFont, "")
            row.count:ClearAllPoints()
            row.count:SetPoint("RIGHT", row.frame, "RIGHT", -6, 0)
            row.count:SetWidth((width - 24) * 0.62)
            row.count:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", rowFont, "")
        end
        if XP.frame.IsShown and XP.frame:IsShown() then XP.forecastFrame:Show() else XP.forecastFrame:Hide() end
    end
    LayoutForecastFrame()
    return panel
end

local function RefreshForecast(remainingXP)
    if not XP.forecastRows then return end
    local level = PlayerLevel()
    local levels = XP.LevelWindow(level)
    if not levels then return end
    for i, mobLevel in ipairs(levels) do
        local row = XP.forecastRows[i]
        if row then
            local mobXP = XP.GetMobXP(mobLevel, level)
            local estimate = mobXP and XP.KillsNeeded(remainingXP, mobXP, XP.foodBonusActive)
            row.label:SetText("Level " .. tostring(mobLevel))
            row.count:SetText(estimate and (tostring(estimate) .. " mobs") or "Set XP")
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
    local note = MakeText(panel, 9, "TOPLEFT", 12, -30, "LEFT")
    note:SetText("Enter base XP; auto-detects a +5% XP food buff")
    for i = 1, 5 do
        local label = MakeText(panel, 10, "TOPLEFT", 14, -54 - (i - 1) * 26, "LEFT")
        local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        input:SetSize(74, 20)
        input:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -45 - (i - 1) * 26)
        input:SetAutoFocus(false)
        input:SetNumeric(true)
        input:SetMaxLetters(8)
        local row = { label = label, input = input }
        XP.settingsRows[i] = row
        input:SetScript("OnEnterPressed", function(editBox)
            local amount = SafeNumber(editBox:GetText())
            if XP.SetMobXP(row.level, amount, PlayerLevel()) then
                editBox:ClearFocus()
                Print("saved " .. tostring(amount) .. " XP for level " .. tostring(row.level))
                XP:Refresh()
            else
                Print("enter a non-negative XP amount")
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
    if type(UnitExists) ~= "function" or type(UnitLevel) ~= "function" then return end
    local okExists, exists = pcall(UnitExists, "target")
    if not okExists or not exists then return end
    local okLevel, level = pcall(UnitLevel, "target")
    level = okLevel and SafeNumber(level) or nil
    if level and level > 0 then
        XP.lastTargetLevel = level
    end
end

local function LearnXPFromGain(gained, restedUsed)
    local db = DB()
    local pending = XP.pendingCombatXP
    if not gained or gained <= 0 or not pending then return end
    XP.pendingCombatXP = nil
    if not db.autoLearnMobXP then return end
    if (Now() - pending.at) > 8 then return end
    local baseXP = math.max(0, gained - (restedUsed or 0)) / (XP.foodBonusActive and 1.05 or 1)
    XP.SetMobXP(pending.level, baseXP, PlayerLevel())
    XP.lastTargetLevel = nil
end

function XP:Refresh()
    if not self.percentText or not self.remainingText then return end
    self.foodBonusActive = DetectXPFoodBonus()
    local current, maximum
    local ok = pcall(function()
        current = UnitXP("player")
        maximum = UnitXPMax("player")
    end)
    if not ok then
        self.percentText:SetText("XP unavailable")
        self.remainingText:SetText("")
        if self.progressFill then self.progressFill:SetWidth(0) end
        return
    end
    current = SafeNumber(current)
    maximum = SafeNumber(maximum)
    if not current or not maximum or maximum <= 0 then
        self.percentText:SetText("MAX LEVEL")
        self.remainingText:SetText("")
        if self.progressFill then self.progressFill:SetWidth(0) end
        return
    end
    current = math.max(0, math.min(current, maximum))
    local rested = RestedPool()
    if self.lastXPState and self.lastXPState.maximum == maximum and current > self.lastXPState.current then
        local restedUsed = rested and self.lastXPState.rested and math.max(0, self.lastXPState.rested - rested) or 0
        LearnXPFromGain(current - self.lastXPState.current, restedUsed)
    end
    self.lastXPState = { current = current, maximum = maximum, rested = rested }
    local remaining = math.max(0, maximum - current)
    local percent = math.floor((current / maximum * 100) + 0.5)
    self.percentText:SetText(string.format("%d%%", percent))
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
    db.height = math.max(100, math.min(200, SafeNumber(db.height) or DEFAULTS.height))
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

    local percentText = MakeText(frame, 13, "TOPLEFT", 8, -16, "LEFT")
    percentText:SetTextColor(0.22, 1, 0.08, 1)
    percentText:SetWidth(db.width - 8)
    percentText:SetText("--%")
    XP.percentText = percentText

    local remainingText = MakeText(frame, 8, "TOPLEFT", 8, -38, "LEFT")
    remainingText:SetWidth(db.width - 8)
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
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("UPDATE_EXHAUSTION")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
events:RegisterEvent("UNIT_AURA")
events:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then DB() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        BuildFrame()
        XP:Refresh()
    elseif event == "PLAYER_TARGET_CHANGED" then
        CaptureTargetLevel()
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local subevent, destName
        if type(CombatLogGetCurrentEventInfo) == "function" then
            local values = { pcall(CombatLogGetCurrentEventInfo) }
            if values[1] then subevent, destName = values[3], values[10] end
        else
            local legacyArgs = { ... }
            subevent, destName = legacyArgs[1], legacyArgs[8]
        end
        if subevent == "UNIT_DIED" and destName and type(UnitName) == "function" then
            local nameOK, targetName = pcall(UnitName, "target")
            if nameOK and targetName == destName then
                CaptureTargetLevel()
                if XP.lastTargetLevel then XP.pendingCombatXP = { level = XP.lastTargetLevel, at = Now() } end
            end
        end
    elseif event == "UNIT_AURA" and arg1 == "player" then
        XP:Refresh()
    elseif event == "PLAYER_LEVEL_UP" then
        UpdateSettingsRows()
        XP:Refresh()
    elseif event == "PLAYER_XP_UPDATE" or event == "UPDATE_EXHAUSTION" then
        XP:Refresh()
    end
end)
SLASH_LEVELXP1 = "/xp"
SLASH_LEVELXP2 = "/levelxp"
SlashCmdList["LEVELXP"] = HandleCommand
