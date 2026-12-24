#!/usr/bin/env python3
"""Smoke-test LevelXP formatting and HUD construction without a live game client."""
from pathlib import Path

from lupa import LuaRuntime

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "MavoAddondon" / "LevelXP.lua"

MOCK_CLIENT = r'''
MockFrames = {}
MockFrameList = {}
WarRoomXPDB = { hidden = true, width = 390, height = 54 }
mockXP = 12345
mockPlayerLevel = 39
mockTargetLevel = 39
UnitXP = function() return mockXP end
UnitXPMax = function() return 20000 end
UnitLevel = function(unit) if unit == "player" then return mockPlayerLevel elseif unit == "target" then return mockTargetLevel end end
UnitExists = function(unit) return unit == "target" end
UnitName = function(unit) if unit == "player" then return "Testchar" elseif unit == "target" then return "Test mob" end end
GetRealmName = function() return "Testrealm" end
GetTime = function() return 100 end
CombatLogGetCurrentEventInfo = function() return 100, "UNIT_DIED", false, "src", "Monster", 0, 0, "dst", "Test mob", 0, 0 end
mockXPFoodActive = false
C_TooltipInfo = { GetUnitBuff = function(unit, index)
    if mockXPFoodActive and index == 1 then
        return { lines = { { leftText = "Well Fed" }, { leftText = "Increases Stamina and Spirit." } } }
    end
    return nil
end }
STANDARD_TEXT_FONT = "mock-font"
SlashCmdList = {}

local function noop() end
local function newTexture(owner)
    local texture = { owner = owner, width = 0, height = 0, shown = true }
    function texture:SetTexture(...) end
    function texture:SetVertexColor(...) end
    function texture:SetColorTexture(...) end
    function texture:SetAllPoints(...) end
    function texture:SetPoint(...) end
    function texture:SetHeight(value) self.height = value end
    function texture:SetWidth(value) self.width = value end
    function texture:Show() self.shown = true end
    function texture:Hide() self.shown = false end
    owner.textureCount = owner.textureCount + 1
    return texture
end
local function newFontString(owner)
    local text = { owner = owner, shown = true }
    function text:SetPoint(...)
        self.point = { ... }
    end
    function text:ClearAllPoints() self.point = nil end
    function text:SetFont(font, size, flags) self.fontSize = size end
    function text:SetWidth(value) self.width = value end
    function text:SetWordWrap(...) end
    function text:SetTextColor(red, green, blue, alpha) self.color = { red, green, blue, alpha } end
    function text:SetJustifyH(value) self.justifyH = value end
    function text:SetJustifyV(...) end
    function text:SetText(value) self.value = value end
    function text:Show() self.shown = true end
    function text:Hide() self.shown = false end
    owner.fontStringCount = owner.fontStringCount + 1
    owner.fontStrings[#owner.fontStrings + 1] = text
    return text
end

function CreateFrame(kind, name, parent, template)
    local frame = {
        kind = kind, name = name, parent = parent, template = template,
        width = 0, height = 0, shown = false, scripts = {},
        textureCount = 0, fontStringCount = 0, fontStrings = {},
    }
    function frame:RegisterEvent(...) end
    function frame:SetScript(name, callback) self.scripts[name] = callback end
    function frame:CreateTexture(...) return newTexture(self) end
    function frame:CreateFontString(...) return newFontString(self) end
    -- Simulate a client shim whose SetSize is ineffective; LevelXP must still
    -- get non-zero dimensions from the SetWidth/SetHeight compatibility path.
    function frame:SetSize(width, height) end
    function frame:SetWidth(width) self.width = width end
    function frame:SetHeight(height) self.height = height end
    function frame:SetText(value) self.value = value end
    function frame:GetText() return self.value or "" end
    function frame:SetAutoFocus(...) end
    function frame:SetNumeric(...) end
    function frame:SetMaxLetters(...) end
    function frame:ClearFocus() self.focused = false end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:SetPoint(point, relative, relativePoint, x, y)
        self.point = { point, relative, relativePoint, x, y }
    end
    function frame:ClearAllPoints() self.point = nil end
    function frame:GetPoint()
        if not self.point then return nil end
        return self.point[1], self.point[2], self.point[3], self.point[4], self.point[5]
    end
    function frame:SetFrameStrata(value) self.strata = value end
    function frame:SetToplevel(...) end
    function frame:SetAlpha(value) self.alpha = value end
    function frame:SetScale(value) self.scale = value end
    function frame:GetLeft() return 74 end
    function frame:GetBottom() return 690 end
    function frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
        self.resizeBounds = { minWidth, minHeight, maxWidth, maxHeight }
    end
    function frame:SetClampedToScreen(...) end
    function frame:SetMovable(...) end
    function frame:SetResizable(...) end
    function frame:SetMinResize(...) end
    function frame:SetMaxResize(...) end
    function frame:EnableMouse(...) end
    function frame:RegisterForDrag(...) end
    function frame:SetShown(value) self.shown = value end
    function frame:SetNormalTexture(...) end
    function frame:SetHighlightTexture(...) end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    function frame:StartMoving() self.moving = true end
    function frame:StartSizing(...) self.sizing = true end
    function frame:StopMovingOrSizing() end
    if name then MockFrames[name] = frame end
    MockFrameList[#MockFrameList + 1] = frame
    return frame
end
UIParent = { textureCount = 0, fontStringCount = 0, fontStrings = {} }
function UIParent:CreateTexture(...) return newTexture(self) end
function UIParent:CreateFontString(...) return newFontString(self) end
PlayerFrameManaBar = { width = 136 }
function PlayerFrameManaBar:GetWidth() return self.width end
'''


def main() -> None:
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(MOCK_CLIENT)
    lua.execute(ADDON.read_text(encoding="utf-8"))
    formatter = lua.globals().LevelXP.Format

    cases = [
        (12_345, 20_000, "62% - (7,655 XP to level up)"),
        (999_999, 1_000_000, "100% - (1 XP to level up)"),
        (0, 1_000, "0% - (1,000 XP to level up)"),
        (20_000, 20_000, "100% - (0 XP to level up)"),
        (1, 0, "MAX LEVEL"),
        (None, None, "MAX LEVEL"),
    ]
    for current, maximum, expected in cases:
        actual = formatter(current, maximum)
        assert actual == expected, f"{current}/{maximum}: {actual!r} != {expected!r}"

    events = lua.globals().MockFrameList[1]
    events.scripts.OnEvent(events, "ADDON_LOADED", "MavoAddondon")
    events.scripts.OnEvent(events, "PLAYER_LOGIN")
    hud = lua.globals().LevelXP.frame
    assert hud.shown, "HUD should initialize visible by default after login"
    assert hud.width == 136 and hud.height == 112, "HUD should fit five estimate rows under the rage bar"
    assert hud.strata == "HIGH", "HUD should use the working Fishing HUD strata"
    assert hud.point[1] == "TOP" and hud.point[3] == "BOTTOM" and hud.point[2].width == 136, "HUD should center beneath the power bar"
    assert hud.scale == 1.0, "default whole-HUD size should exactly match the rage bar"
    resize_grip = lua.globals().LevelXP.resizeGrip
    resize_grip.scripts.OnMouseDown(resize_grip, "LeftButton")
    assert hud.sizing and lua.globals().WarRoomXPDB.anchorToPowerBar is False, "grip should detach and resize the full HUD"
    assert hud.resizeBounds[1] == 96 and hud.resizeBounds[2] == 100, "resize minimum should preserve the five-row estimate layout"
    resize_grip.scripts.OnMouseUp(resize_grip)
    lua.globals().SlashCmdList["LEVELXP"]("scale 10")
    assert hud.scale == 0.3, "scale command should clamp at 30%"
    lua.globals().SlashCmdList["LEVELXP"]("scale 250")
    assert hud.scale == 2.0, "scale command should clamp at 200%"
    xp = lua.globals().LevelXP
    initial_percent_size = xp.percentText.fontSize
    old_forecast_height = xp.forecastFrame.height
    hud.SetWidth(hud, 72)
    hud.SetHeight(hud, 30)
    hud.scripts.OnSizeChanged(hud)
    assert xp.percentText.fontSize < initial_percent_size, "percentage text should shrink with the frame"
    assert xp.remainingText.fontSize < initial_percent_size, "remaining XP text should shrink with the frame"
    assert xp.remainingText.width <= 64, "text region must stay inside a narrower frame"
    assert xp.percentText.color[2] == 1, "percentage text should be neon green"
    assert hud.textureCount >= 7, "HUD frame should own its background, border, and progress textures"
    assert hud.fontStringCount == 2, "main XP bar should omit the redundant title and XP button labels"
    assert xp.forecastFrame.height < old_forecast_height, "the separate forecast bar should resize with the XP bar"
    assert xp.forecastFrame.point[1] == "LEFT", "forecast panel should sit immediately to the XP bar's right"
    assert xp.forecastTitle.value == "MOBS TO LEVEL"
    assert lua.globals().WarRoomXPDB.hidden is False, "the HUD should be visible after the visibility migration"
    assert lua.globals().WarRoomXPDB.hudVersion == 13, "HUD migration should be marked complete"
    assert xp.percentText.value == "62%"
    assert xp.remainingText.value == "7,655 XP left"
    window = xp.LevelWindow(39)
    assert [window[i] for i in range(1, 6)] == [37, 38, 39, 40, 41]
    window40 = xp.LevelWindow(40)
    assert [window40[i] for i in range(1, 6)] == [38, 39, 40, 41, 42]
    assert xp.KillsNeeded(101, 50, False) == 3, "fractional mob counts must round up"
    assert xp.KillsNeeded(105, 100, True) == 1, "5% food must apply to XP per mob"
    assert xp.KillsNeeded(100, 0, False) is None, "unknown XP should not make an estimate"

    hud.scripts.OnSizeChanged(hud)
    old_last_row_y = xp.forecastRows[5].frame.point[5]
    hud.SetHeight(hud, 150)
    hud.scripts.OnSizeChanged(hud)
    assert xp.forecastFrame.height == 150, "companion forecast bar should resize with the HUD"
    assert xp.forecastRows[5].frame.point[5] < old_last_row_y, "taller HUD should spread the five styled forecast rows"
    hud.SetHeight(hud, 112)
    hud.scripts.OnSizeChanged(hud)
    assert xp.settingsButton is None, "the redundant XP button should be removed from the HUD"
    lua.globals().SlashCmdList["LEVELXP"]("settings")
    panel = xp.settingsFrame
    assert panel.shown, "/xp settings should open the editable panel"
    panel.scripts.OnDragStart(panel)
    assert panel.moving, "settings panel should be draggable"
    panel.scripts.OnDragStop(panel)
    level37 = xp.settingsRows[1]
    level37.input.SetText(level37.input, "125")
    level37.input.scripts.OnEnterPressed(level37.input)
    assert xp.GetMobXP(37, 39) == 125, "Enter should save XP per mob level"
    assert xp.forecastRows[1].count.value == "62 mobs", "forecast should show a rounded-up count"

    lua.globals().mockXPFoodActive = True
    events.scripts.OnEvent(events, "UNIT_AURA", "player")
    assert xp.foodBonusActive is True, "XP food bonus should be detected from the active buff tooltip"
    assert xp.forecastRows[1].count.value == "59 mobs", "detected food bonus should lower the required mob count"
    assert "detected" in xp.foodBonusLabel.value, "settings should report the detected buff, without a manual toggle"

    events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    lua.globals().mockXP = 12432
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(39, 39) == 83, "XP gain should auto-learn base XP after normalizing the detected food bonus"
    xp.settingsCloseButton.scripts.OnClick(xp.settingsCloseButton)
    assert not panel.shown, "settings panel close button should hide the panel"
    lua.globals().mockPlayerLevel = 40
    xp.Refresh(xp)
    assert xp.forecastRows[1].label.value == "Level 38", "forecasts should recenter after leveling"

    print(f"LevelXP: {len(cases)}/{len(cases)} formatting checks + estimate math, settings, auto-learn, food bonus, and resizable HUD passed (simulation only)")


if __name__ == "__main__":
    main()
