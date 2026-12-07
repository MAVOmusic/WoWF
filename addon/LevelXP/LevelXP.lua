local ADDON_NAME = "LevelXP"
local WoWCreateFrame = CreateFrame
local DEFAULTS = {
    point = "TOP",
    relativePoint = "TOP",
    x = 0,
    y = -120,
    width = 520,
    height = 100,
    hidden = false,
    locked = false,
}

local XP = {
    frame = nil,
    text = nil,
    progressFill = nil,
    overlayRegions = {},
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
    -- Make the redesigned HUD visible once on upgrade, even if an older saved
    -- toggle state had hidden the text-only display.
    if LevelXPDB.hudVersion ~= 5 then
        LevelXPDB.hidden = false
        LevelXPDB.point = DEFAULTS.point
        LevelXPDB.relativePoint = DEFAULTS.relativePoint
        LevelXPDB.x = DEFAULTS.x
        LevelXPDB.y = DEFAULTS.y
        LevelXPDB.width = DEFAULTS.width
        LevelXPDB.height = DEFAULTS.height
        LevelXPDB.hudVersion = 5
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
    local heightSize = XP.frame:GetHeight() * 0.30
    local widthSize = XP.frame:GetWidth() / 20
    local size = math.floor(math.min(24, math.max(14, math.min(heightSize, widthSize))))
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    XP.text:SetFont(font, size, "OUTLINE")
end

local function SetFrameSize(frame, width, height)
    -- SetWidth/SetHeight are the most widely supported calls across the
    -- different Classic/Fork UI builds; apply all three to avoid a zero-size
    -- frame when a client shim does not implement SetSize consistently.
    frame:SetSize(width, height)
    if frame.SetWidth then frame:SetWidth(width) end
    if frame.SetHeight then frame:SetHeight(height) end
end

local function CreateSolidTexture(parent, layer, red, green, blue, alpha)
    local texture = parent:CreateTexture(nil, layer)
    if texture.SetColorTexture then
        texture:SetColorTexture(red, green, blue, alpha)
    else
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(red, green, blue, alpha)
    end
    return texture
end

local function TrackOverlay(region)
    XP.overlayRegions[#XP.overlayRegions + 1] = region
    return region
end

local function ShowOverlay(shown)
    for _, region in ipairs(XP.overlayRegions) do
        if shown then region:Show() else region:Hide() end
    end
end

local function UpdateProgress(current, maximum)
    if not XP.frame or not XP.progressFill then return end
    current = SafeNumber(current)
    maximum = SafeNumber(maximum)
    local ratio = 0
    if current and maximum and maximum > 0 then
        ratio = math.max(0, math.min(1, current / maximum))
    end
    XP.progressFill:SetWidth(math.max(0, (XP.frame:GetWidth() - 20) * ratio))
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
        UpdateProgress(nil, nil)
        return
    end
    self.text:SetText(self.Format(current, maximum))
    UpdateProgress(current, maximum)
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

local function SetHUDVisible(frame, shown)
    if shown then frame:Show() else frame:Hide() end
    ShowOverlay(shown)
end

local function BuildFrame()
    if XP.frame then return XP.frame end

    -- Keep the HUD unnamed so another addon or an older copy cannot reserve
    -- a named global frame and leave us manipulating a stale zero-sized frame.
    local ok, frame = pcall(WoWCreateFrame, "Frame", nil, UIParent, "BackdropTemplate")
    if not ok or not frame then
        frame = WoWCreateFrame("Frame", nil, UIParent)
    end

    XP.frame = frame
    frame:SetFrameStrata("TOOLTIP")
    if frame.SetToplevel then frame:SetToplevel(true) end
    if frame.SetAlpha then frame:SetAlpha(1) end
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetMinResize(330, 76)
    frame:SetMaxResize(900, 180)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")

    -- Build the HUD from explicit textures, not backdrop templates. This keeps
    -- the bright border visible on both old and modern WoW frame APIs.
    local background = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.015, 0.025, 0.045, 0.97))
    background:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    background:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

    local border = 4
    local top = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.18, 0.78, 1, 1))
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    top:SetHeight(border)
    local bottom = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.18, 0.78, 1, 1))
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(border)
    local left = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.18, 0.78, 1, 1))
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    left:SetWidth(border)
    local right = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.18, 0.78, 1, 1))
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    right:SetWidth(border)

    local header = TrackOverlay(UIParent:CreateFontString(nil, "OVERLAY"))
    header:SetPoint("TOP", frame, "TOP", 0, -8)
    header:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    header:SetTextColor(0.45, 0.86, 1, 1)
    header:SetText("LEVEL XP")

    local text = TrackOverlay(UIParent:CreateFontString(nil, "OVERLAY"))
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -25)
    text:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 14)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")
    text:SetTextColor(1, 1, 1, 1)
    XP.text = text

    local progressTrack = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.08, 0.14, 0.19, 1))
    progressTrack:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 8)
    progressTrack:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 8)
    progressTrack:SetHeight(4)
    local progressFill = TrackOverlay(CreateSolidTexture(UIParent, "OVERLAY", 0.2, 0.82, 1, 1))
    progressFill:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 8)
    progressFill:SetHeight(4)
    progressFill:SetWidth(0)
    XP.progressFill = progressFill

    local grip = WoWCreateFrame("Button", nil, frame)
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
    -- Upgrade older saved layouts so the HUD is not left tiny after updating.
    db.width = math.max(330, math.min(900, SafeNumber(db.width) or DEFAULTS.width))
    db.height = math.max(76, math.min(180, SafeNumber(db.height) or DEFAULTS.height))
    SetFrameSize(frame, db.width, db.height)
    frame:ClearAllPoints()
    frame:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
    SetFontSize()
    SetLocked(db.locked)
    SetHUDVisible(frame, not db.hidden)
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
        if frame:IsShown() then
            SetHUDVisible(frame, false)
            db.hidden = true
        else
            SetHUDVisible(frame, true)
            db.hidden = false
            XP:Refresh()
        end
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
        Print("HUD " .. (frame:IsShown() and "shown" or "hidden") .. " · actual " ..
            tostring(math.floor(frame:GetWidth())) .. "x" .. tostring(math.floor(frame:GetHeight())) ..
            " · saved " .. tostring(DB().width) .. "x" .. tostring(DB().height) ..
            " · UI version " .. tostring(DB().hudVersion) .. " · use /xp show or /xp reset")
    elseif command == "help" then
        Print("/xp toggles · /xp show · /xp hide · /xp lock · /xp unlock · /xp reset · /xp status")
    else
        Print("unknown command. Use /xp help")
    end
end

local events = WoWCreateFrame("Frame", nil)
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
