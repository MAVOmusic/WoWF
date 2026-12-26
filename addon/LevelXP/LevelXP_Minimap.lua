-- Small minimap shortcut for the standalone Level XP addon.
local XP = _G.LevelXP
if type(XP) ~= "table" then return end

local button

local function CreateButton()
    if button then return button end
    local minimap = _G.Minimap
    local parent = minimap or _G.UIParent
    if not parent or type(CreateFrame) ~= "function" then return nil end

    local ok = pcall(function()
        button = CreateFrame("Button", "LevelXPMinimapButton", parent)
        button:SetSize(26, 26)
        button:SetFrameStrata("MEDIUM")
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:EnableMouse(true)
        button:SetPoint("TOPLEFT", parent, minimap and "TOPRIGHT" or "TOPRIGHT",
            minimap and 2 or -190, minimap and -28 or -210)

        local icon = button:CreateTexture(nil, "BACKGROUND")
        icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
        icon:SetAllPoints(button)
        if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        button.icon = icon

        local border = button:CreateTexture(nil, "OVERLAY")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        border:SetAllPoints(button)
        button.border = border

        button:SetScript("OnClick", function(_, mouseButton)
            if mouseButton == "RightButton" then
                local hud = XP.frame or (XP.BuildFrame and XP.BuildFrame())
                if hud and hud.IsShown and XP.SetVisible then
                    XP:SetVisible(not hud:IsShown())
                end
            elseif XP.ShowSettings then
                XP:ShowSettings()
            end
        end)
        button:SetScript("OnEnter", function(self)
            if not _G.GameTooltip or not GameTooltip.SetOwner then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Level XP", 0.35, 1.0, 0.35)
            GameTooltip:AddLine("Left-click: XP Settings", 1, 1, 1)
            GameTooltip:AddLine("Right-click: show or hide the XP HUD", 1, 1, 1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function()
            if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
        end)
    end)

    if not ok then button = nil; return nil end
    return button
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", CreateButton)
