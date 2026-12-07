local ADDON_NAME = "LevelXP"
local DEFAULTS = {
    point = "TOP",
    relativePoint = "TOP",
    x = 0,
    y = -150,
    width = 520,
    height = 100,
    hidden = false,
    locked = false,
}

local XP = {
    frame = nil,
    text = nil,
    progressFill = nil,
    resizeGrip = nil,
    ticker = 0,
}
_G.LevelXP = XP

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
    if type(LevelXPDB) ~= "table" then LevelXPDB = {} end
    for key, value in pairs(DEFAULTS) do
        if LevelXPDB[key] == nil then LevelXPDB[key] = value end
    end
    -- Reset once for this new frame implementation so it cannot inherit stale
    -- geometry or a hidden flag from the earlier HUD experiments.
    if LevelXPDB.hudVersion ~= 7 then
        for key, value in pairs(DEFAULTS) do LevelXPDB[key] = value end
        LevelXPDB.hudVersion = 7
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

local function SetFontSize()
    if not XP.frame or not XP.text then return end
    local size = math.floor(math.min(24, math.max(14,
        math.min(XP.frame:GetHeight() * 0.30, XP.frame:GetWidth() / 20))))
    XP.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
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
    if not self.text then return end
    local current, maximum
    local ok = pcall(function()
        current = UnitXP("player")
        maximum = UnitXPMax("player")
    end)
    if not ok then
        self.text:SetText("XP unavailable")
        if self.progressFill then self.progressFill:SetWidth(0) end
        return
    end
    self.text:SetText(self.Format(current, maximum))
    current = SafeNumber(current)
    maximum = SafeNumber(maximum)
    local ratio = 0
    if current and maximum and maximum > 0 then
        ratio = math.max(0, math.min(1, current / maximum))
    end
    if self.progressFill and self.frame then
        self.progressFill:SetWidth(math.max(0, self.frame:GetWidth() - 24) * ratio)
    end
end

local function SetLocked(locked)
    local db = DB()
    db.locked = locked and true or false
    if XP.frame then XP.frame:EnableMouse(not db.locked) end
    if XP.resizeGrip then XP.resizeGrip:SetShown(not db.locked) end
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
    db.width = math.max(330, math.min(900, SafeNumber(db.width) or DEFAULTS.width))
    db.height = math.max(76, math.min(180, SafeNumber(db.height) or DEFAULTS.height))
    SetFrameSize(frame, db.width, db.height)
    frame:ClearAllPoints()
    frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    if frame.SetResizable then pcall(frame.SetResizable, frame, true) end
    if frame.SetResizeBounds then
        pcall(frame.SetResizeBounds, frame, 330, 76, 900, 180)
    else
        if frame.SetMinResize then pcall(frame.SetMinResize, frame, 330, 76) end
        if frame.SetMaxResize then pcall(frame.SetMaxResize, frame, 900, 180) end
    end
    if frame.SetClampedToScreen then pcall(frame.SetClampedToScreen, frame, true) end
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(frame)
    background:SetColorTexture(0.035, 0.045, 0.055, 0.97)
    AddBorder(frame, { 0.20, 0.78, 1.0 })

    local title = MakeText(frame, 12, "TOP", 0, -9, "CENTER")
    title:SetTextColor(0.45, 0.86, 1, 1)
    title:SetText("LEVEL XP")

    local text = MakeText(frame, 22, "CENTER", 0, 1, "CENTER")
    text:SetWidth(db.width - 24)
    if text.SetWordWrap then text:SetWordWrap(false) end
    XP.text = text

    local track = frame:CreateTexture(nil, "ARTWORK")
    track:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 12)
    track:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    track:SetHeight(8)
    track:SetColorTexture(0.16, 0.17, 0.18, 1)
    local fill = frame:CreateTexture(nil, "OVERLAY")
    fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
    fill:SetHeight(8)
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
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        SavePosition(frame)
        SetFontSize()
    end)
    XP.resizeGrip = grip

    frame:SetScript("OnDragStart", function(self)
        if not DB().locked then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self)
    end)
    frame:SetScript("OnSizeChanged", function(self)
        local saved = DB()
        saved.width = self:GetWidth()
        saved.height = self:GetHeight()
        text:SetWidth(math.max(250, self:GetWidth() - 24))
        SetFontSize()
        XP:Refresh()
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

    SetFontSize()
    SetLocked(db.locked)
    SetHUDVisible(frame, not db.hidden)
    XP:Refresh()
    return frame
end

local function Reset()
    local db = DB()
    db.point, db.relativePoint = DEFAULTS.point, DEFAULTS.relativePoint
    db.x, db.y = DEFAULTS.x, DEFAULTS.y
    db.width, db.height = DEFAULTS.width, DEFAULTS.height
    db.hidden, db.locked = false, false
    if XP.frame then
        XP.frame:ClearAllPoints()
        XP.frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
        SetFrameSize(XP.frame, db.width, db.height)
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
    elseif command == "reset" then
        Reset()
        Print("position and size reset")
    elseif command == "status" then
        local point, _, relativePoint, x, y = frame:GetPoint(1)
        Print("HUD " .. (frame:IsShown() and "shown" or "hidden") .. " · " ..
            tostring(math.floor(frame:GetWidth())) .. "x" .. tostring(math.floor(frame:GetHeight())) ..
            " · " .. tostring(point) .. " " .. tostring(relativePoint) .. " " ..
            tostring(math.floor(x or 0)) .. "," .. tostring(math.floor(y or 0)) ..
            " · UI version " .. tostring(DB().hudVersion))
    elseif command == "help" then
        Print("/xp toggles · /xp show · /xp hide · /xp lock · /xp unlock · /xp reset · /xp status")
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
        XP:Refresh()
    end
end)

SLASH_LEVELXP1 = "/xp"
SLASH_LEVELXP2 = "/levelxp"
SlashCmdList["LEVELXP"] = HandleCommand
