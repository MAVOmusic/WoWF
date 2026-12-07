local ADDON_NAME = "LevelXP"
local WoWCreateFrame = CreateFrame
local DEFAULTS = {
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = -160,
    width = 390,
    height = 54,
    hidden = false,
    locked = false,
}

local XP = {
    frame = nil,
    text = nil,
    resizeGrip = nil,
    ticker = 0,
}
_G.LevelXP = XP

local function SafeNumber(value)
    local ok, number = pcall(tonumber, value)
    if ok and type(number) == "number" then
        return number
    end
    return nil
end

local function FormatInteger(value)
    local integer = math.floor(value + 0.5)
    local stringValue = tostring(integer)
    local reversed = string.reverse(stringValue)
    local grouped = string.gsub(reversed, "(%d%d%d)", "%1,")
    grouped = string.reverse(grouped)
    if string.sub(grouped, 1, 1) == "," then
        grouped = string.sub(grouped, 2)
    end
    return grouped
end

function XP.Format(current, maximum)
    current = SafeNumber(current)
    maximum = SafeNumber(maximum)
    if not current or not maximum or maximum <= 0 then
        return "MAX LEVEL"
    end

    current = math.max(0, math.min(current, maximum))
    local remaining = math.max(0, maximum - current)
    local percent = math.floor((current / maximum * 100) + 0.5)
    return string.format("%d%% - (%s XP to level up)", percent, FormatInteger(remaining))
end

local function DB()
    if type(LevelXPDB) ~= "table" then
        LevelXPDB = {}
    end
    for key, value in pairs(DEFAULTS) do
        if LevelXPDB[key] == nil then
            LevelXPDB[key] = value
        end
    end
    return LevelXPDB
end

local function Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffLevel XP:|r " .. tostring(message))
    end
end

local function SavePosition(frame)
    local db = DB()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    db.point = point or "CENTER"
    db.relativePoint = relativePoint or "CENTER"
    db.x = x or 0
    db.y = y or 0
    db.width = frame:GetWidth()
    db.height = frame:GetHeight()
end

local function SetFontSize()
    if not XP.frame or not XP.text then return end
    local size = math.floor(math.min(22, math.max(12, XP.frame:GetHeight() * 0.38)))
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    XP.text:SetFont(font, size, "OUTLINE")
end

function XP:Refresh()
    if not self.text then return end
    local current, maximum
    local ok = pcall(function()
        current = UnitXP("player")
        maximum = UnitXPMax("player")
    end)
    if not ok then
        self.text:SetText("XP unavailable")
        return
    end
    self.text:SetText(self.Format(current, maximum))
end

local function SetLocked(locked)
    local db = DB()
    db.locked = locked and true or false
    if XP.frame then
        XP.frame:EnableMouse(not db.locked)
    end
    if XP.resizeGrip then
        XP.resizeGrip:SetShown(not db.locked)
    end
end

local function BuildFrame()
    if XP.frame then return XP.frame end

    local ok, frame = pcall(WoWCreateFrame, "Frame", "LevelXPFrame", UIParent, "BackdropTemplate")
    if not ok or not frame then
        frame = WoWCreateFrame("Frame", "LevelXPFrame", UIParent)
    end

    XP.frame = frame
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetMinResize(260, 42)
    frame:SetMaxResize(900, 180)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")

    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(0.025, 0.035, 0.055, 0.88)
        frame:SetBackdropBorderColor(0.22, 0.65, 0.86, 0.9)
    end

    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -4)
    text:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 4)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")
    text:SetTextColor(1, 1, 1, 1)
    XP.text = text

    local grip = WoWCreateFrame("Button", "LevelXPResizeGrip", frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    grip:EnableMouse(true)
    local gripTexture = grip:CreateTexture(nil, "OVERLAY")
    gripTexture:SetAllPoints(grip)
    gripTexture:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    XP.resizeGrip = grip

    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and not DB().locked then
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        SavePosition(frame)
        SetFontSize()
    end)

    frame:SetScript("OnDragStart", function(self)
        if not DB().locked then
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self)
    end)
    frame:SetScript("OnSizeChanged", function(self)
        local db = DB()
        db.width = self:GetWidth()
        db.height = self:GetHeight()
        SetFontSize()
    end)
    frame:SetScript("OnEnter", function()
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:SetText("Level XP")
        GameTooltip:AddLine("Drag to move · drag the bottom-right corner to resize", 0.8, 0.85, 0.9, true)
        GameTooltip:AddLine("/xp lock · /xp unlock · /xp reset", 0.8, 0.85, 0.9, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local db = DB()
    frame:SetSize(db.width, db.height)
    frame:ClearAllPoints()
    frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
    SetFontSize()
    SetLocked(db.locked)
    if db.hidden then
        frame:Hide()
    else
        frame:Show()
    end
    return frame
end

local function Reset()
    local db = DB()
    db.point = DEFAULTS.point
    db.relativePoint = DEFAULTS.relativePoint
    db.x = DEFAULTS.x
    db.y = DEFAULTS.y
    db.width = DEFAULTS.width
    db.height = DEFAULTS.height
    db.hidden = false
    db.locked = false
    if XP.frame then
        XP.frame:ClearAllPoints()
        XP.frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
        XP.frame:SetSize(db.width, db.height)
        XP.frame:Show()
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
        if frame:IsShown() then
            frame:Hide()
            db.hidden = true
        else
            frame:Show()
            db.hidden = false
            XP:Refresh()
        end
    elseif command == "show" then
        frame:Show()
        db.hidden = false
        XP:Refresh()
    elseif command == "hide" then
        frame:Hide()
        db.hidden = true
    elseif command == "lock" then
        SetLocked(true)
        Print("frame locked")
    elseif command == "unlock" then
        SetLocked(false)
        Print("frame unlocked; drag to move or use the bottom-right grip to resize")
    elseif command == "reset" then
        Reset()
        Print("position and size reset")
    elseif command == "help" then
        Print("/xp toggles the display · /xp show · /xp hide · /xp lock · /xp unlock · /xp reset")
    else
        Print("unknown command. Use /xp help")
    end
end

local events = WoWCreateFrame("Frame", "LevelXPEvents")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("UPDATE_EXHAUSTION")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            DB()
        end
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
        XP:Refresh()
    end
end)

SLASH_LEVELXP1 = "/xp"
SLASH_LEVELXP2 = "/levelxp"
SlashCmdList["LEVELXP"] = HandleCommand
