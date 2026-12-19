local ADDON_NAME = "MavoAddondon"
local DEFAULTS = {
    point = "BOTTOMLEFT",
    relativePoint = "BOTTOMLEFT",
    x = 74,
    y = 690,
    width = 140,
    height = 48,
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
    ticker = 0,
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

local function DB()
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
        pcall(frame.SetResizeBounds, frame, 72, 30, 900, 160)
    else
        if frame.SetMinResize then pcall(frame.SetMinResize, frame, 72, 30) end
        if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, 900, 160) end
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
            pcall(frame.SetResizeBounds, frame, width, 42, width, 96)
        else
            if frame.SetMinResize then pcall(frame.SetMinResize, frame, width, 42) end
            if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, width, 96) end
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

local function SetFontSize()
    if not XP.frame or not XP.percentText or not XP.remainingText then return end
    local width, height = XP.frame:GetWidth(), XP.frame:GetHeight()
    local percentSize = math.max(5, math.min(24, math.min(width / 10, height * 0.34)))
    local remainingSize = math.max(4, math.min(20, math.min(width / 15, height * 0.21)))
    local titleSize = math.max(4, math.min(14, height * 0.16))
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    XP.percentText:SetFont(font, percentSize, "")
    XP.remainingText:SetFont(font, remainingSize, "")
    if XP.titleText then XP.titleText:SetFont(font, titleSize, "") end
    XP.percentText:SetWidth(math.max(1, width - 8))
    XP.remainingText:SetWidth(math.max(1, width - 8))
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

function XP:Refresh()
    if not self.percentText or not self.remainingText then return end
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
    local remaining = math.max(0, maximum - current)
    local percent = math.floor((current / maximum * 100) + 0.5)
    self.percentText:SetText(string.format("%d%% -", percent))
    self.remainingText:SetText("(" .. FormatInteger(remaining) .. " XP to level up)")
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
end

local function BuildFrame()
    if XP.frame then return XP.frame end

    -- Deliberately follow the working Fishing HUD: a normal UIParent child,
    -- HIGH strata, frame-local textures/fontstrings, and SetColorTexture.
    local ok, frame = pcall(CreateFrame, "Frame", "MavoMusicLevelXPHUD", UIParent)
    if not ok or not frame then frame = CreateFrame("Frame", nil, UIParent) end
    XP.frame = frame

    local db = DB()
    db.height = math.max(42, math.min(96, SafeNumber(db.height) or DEFAULTS.height))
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

    local title = MakeText(frame, 7, "TOP", 0, -3, "CENTER")
    title:SetTextColor(0.45, 0.86, 1, 1)
    title:SetText("LEVEL XP")
    XP.titleText = title

    local percentText = MakeText(frame, 12, "TOP", 0, -13, "CENTER")
    percentText:SetTextColor(0.22, 1, 0.08, 1)
    percentText:SetWidth(db.width - 8)
    percentText:SetText("--% -")
    XP.percentText = percentText

    local remainingText = MakeText(frame, 8, "TOP", 0, -27, "CENTER")
    remainingText:SetWidth(db.width - 8)
    if remainingText.SetWordWrap then remainingText:SetWordWrap(false) end
    XP.remainingText = remainingText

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
        Print("/xp show · /xp hide · /xp scale 30-200 · /xp lock · /xp unlock · /xp reset · /xp status")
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
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then DB() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        BuildFrame()
        XP:Refresh()
    elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" or event == "UPDATE_EXHAUSTION" then
        XP:Refresh()
    end
end)
events:SetScript("OnUpdate", function(_, elapsed)
    XP.ticker = XP.ticker + elapsed
    if XP.ticker >= 1 then
        XP.ticker = 0
        local db = DB()
        if XP.frame and db.anchorToPowerBar then PositionHUD(XP.frame, db) end
        XP:Refresh()
    end
end)

SLASH_LEVELXP1 = "/xp"
SLASH_LEVELXP2 = "/levelxp"
SlashCmdList["LEVELXP"] = HandleCommand
