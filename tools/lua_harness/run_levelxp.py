#!/usr/bin/env python3
"""Smoke-test LevelXP formatting and HUD construction without a live game client."""
from pathlib import Path

from lupa import LuaRuntime

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "MavoAddondon" / "LevelXP.lua"

MOCK_CLIENT = r'''
MockFrames = {}
MockFrameList = {}
WarRoomXPDB = { hidden = false, width = 320, height = 160, point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT", x = 74, y = 690, scale = 1.0, anchorToPowerBar = false, hudVersion = 14, mobXPDataVersion = 2, mobXPByCharacter = { ["Testrealm-Testchar"] = { ["39"] = { ["40"] = 0, ["41"] = 125 } } } }
mockXP = 12345
mockRestedXP = 0
GetXPExhaustion = function() return mockRestedXP end
mockPlayerLevel = 39
mockTargetLevel = 39
mockTargetDead = false
UnitIsDeadOrGhost = function(unit) return unit == "target" and mockTargetDead end
UnitXP = function() return mockXP end
UnitXPMax = function() return 20000 end
UnitLevel = function(unit) if unit == "player" then return mockPlayerLevel elseif unit == "target" then return mockTargetLevel end end
UnitExists = function(unit) return unit == "target" end
UnitName = function(unit) if unit == "player" then return "Testchar" elseif unit == "target" then return "Test mob" end end
mockTargetGUID = "dst"
UnitGUID = function(unit) if unit == "target" then return mockTargetGUID end end
GetRealmName = function() return "Testrealm" end
GetTime = function() return 100 end
mockCombatLogSubevent = "UNIT_DIED"
mockCombatLogDestGUID = "dst"
CombatLogGetCurrentEventInfo = function()
    return 100, mockCombatLogSubevent, false, "src", "Monster", 0, 0, mockCombatLogDestGUID, "Test mob", 0, 0
end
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
    function texture:SetColorTexture(...) self.color = { ... } end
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
    function text:SetFont(font, size, flags) self.fontFile, self.fontSize, self.fontFlags = font, size, flags end
    function text:SetDrawLayer(layer, sublevel) self.drawLayer, self.drawSublevel = layer, sublevel end
    function text:SetWidth(value) self.width = value end
    function text:SetWordWrap(...) end
    function text:SetTextColor(red, green, blue, alpha) self.color = { red, green, blue, alpha } end
    function text:SetJustifyH(value) self.justifyH = value end
    function text:SetJustifyV(...) end
    function text:SetText(value) self.value = value end
    function text:GetStringWidth() return #(tostring(self.value or "")) * (self.fontSize or 10) * 0.55 end
    function text:GetStringHeight() return (self.fontSize or 10) * 1.1 end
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
    function frame:RegisterEvent(event)
        self.registeredEvents = self.registeredEvents or {}
        self.registeredEvents[event] = true
    end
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
    assert events.registeredEvents["COMBAT_LOG_EVENT_UNFILTERED"] is True, "Level XP should capture target death before the XP update event"
    assert events.registeredEvents["PLAYER_TARGET_CHANGED"] is None, "Level XP must avoid the 1.0.10 target-change subscription"
    events.scripts.OnEvent(events, "ADDON_LOADED", "MavoAddondon")
    assert lua.globals().LevelXP.GetMobXP(40, 39) is None and lua.globals().LevelXP.GetMobXP(41, 39) is None, "upgrade should clear old zero and positive XP presets to unknown for a clean learning pass"
    assert lua.globals().WarRoomXPDB.mobXPDataVersion == 3, "clean-start mob XP migration should run once"
    events.scripts.OnEvent(events, "PLAYER_LOGIN")
    hud = lua.globals().LevelXP.frame
    assert hud.shown, "HUD should initialize visible by default after login"
    assert hud.width == 320 and hud.height == 155, "compact HUD should fit the XP summary and five estimate rows"
    assert hud.strata == "HIGH", "HUD should use the working Fishing HUD strata"
    assert hud.point[1] == "BOTTOMLEFT" and hud.point[4] == 74 and hud.point[5] == 690, "HUD migration should preserve its saved location"
    assert hud.scale == 1.0, "default whole-HUD size should exactly match the rage bar"
    resize_grip = lua.globals().LevelXP.resizeGrip
    resize_grip.scripts.OnMouseDown(resize_grip, "LeftButton")
    assert hud.sizing and lua.globals().WarRoomXPDB.anchorToPowerBar is False, "grip should detach and resize the full HUD"
    assert hud.resizeBounds[1] == 220 and hud.resizeBounds[2] == 140, "resize minimum should let the compact unified panel shrink"
    resize_grip.scripts.OnMouseUp(resize_grip)
    lua.globals().SlashCmdList["LEVELXP"]("scale 10")
    assert hud.scale == 0.3, "scale command should clamp at 30%"
    lua.globals().SlashCmdList["LEVELXP"]("scale 250")
    assert hud.scale == 2.0, "scale command should clamp at 200%"
    xp = lua.globals().LevelXP
    initial_percent_size = xp.percentText.fontSize
    old_forecast_height = xp.forecastFrame.height
    hud.SetWidth(hud, 260)
    hud.SetHeight(hud, 145)
    hud.scripts.OnSizeChanged(hud)
    assert xp.percentText.fontSize < initial_percent_size, "percentage text should shrink with the frame"
    assert xp.remainingText.fontSize < initial_percent_size, "remaining XP text should shrink with the frame"
    assert xp.remainingText.fontSize >= 13, "XP-left text should be larger and easier to read"
    assert xp.remainingText.width <= 232, "summary text must stay inside the narrower frame"
    assert xp.percentText.fontFlags == "OUTLINE", "the percentage fill should be bold even without Well Fed"
    assert xp.remainingText.fontFlags == "OUTLINE", "remaining XP text should be bold"
    assert xp.percentText.justifyH == "LEFT" and xp.remainingText.justifyH == "RIGHT", "summary values should share one line with aligned edges"
    assert xp.percentText.point[1] == "TOPLEFT" and xp.remainingText.point[1] == "TOPRIGHT" and xp.percentText.point[5] == xp.remainingText.point[5], "percentage and XP left must occupy the same row"
    assert [xp.remainingText.color[i] for i in range(1, 5)] == [1.0, 0.82, 0.24, 1], "XP left should be bold yellow"
    assert [xp.percentBoxBorder[1].color[i] for i in range(1, 5)] == [1.0, 0.92, 0.02, 1], "the compact percentage box should use a neon-yellow border"
    assert xp.percentText.color[1] > xp.percentText.color[2], "no-rested percentage should use light purple"
    assert not xp.percentBox.shown, "the yellow percentage box should be hidden without Well Fed"
    assert len(xp.percentBoxBorder) == 4 and xp.percentBoxBorder[1].height == 1 and xp.percentBoxBorder[3].width == 1, "percentage box should use a minimal one-pixel border"
    assert xp.percentBox.width < xp.percentText.width and xp.percentBox.width <= 45, "yellow box should closely fit the percentage text, not its whole column"
    assert xp.percentBox.point[1] == "TOPLEFT" and xp.percentBox.point[4] == -2, f"yellow box should tightly anchor to percentage text; point={xp.percentBox.point[1]!r},{xp.percentBox.point[2]!r},{xp.percentBox.point[4]!r}"
    assert xp.percentText.fontFlags == "OUTLINE" and xp.percentText.drawLayer == "OVERLAY", "the colored percentage fill should remain bold and above the box"
    assert hud.textureCount >= 7, "HUD frame should own its background, border, and progress textures"
    assert hud.fontStringCount == 2, "main HUD should only need the percentage and XP-left font strings"
    assert xp.forecastFrame.height < old_forecast_height, "forecast bar should resize with the unified XP panel"
    assert xp.forecastFrame.point[1] == "TOPLEFT" and xp.forecastFrame.point[5] == -34, "forecast should move closer beneath the XP summary"
    last_row = xp.forecastRows[7].frame
    last_row_bottom = -last_row.point[5] + last_row.height
    assert last_row_bottom <= xp.forecastFrame.height + 0.01, "the bottom comparison row must fit inside the forecast panel"
    assert xp.forecastFrame.height - last_row_bottom >= 5, "leave a visible gap above the outer HUD border below the orange row"
    assert xp.forecastTitle.value == "Mobs to level" and xp.forecastTitle.point[5] == -1, "forecast heading should sit near the top of its raised panel"
    assert xp.forecastTitle.fontFlags == "OUTLINE", "forecast heading should be bold"
    assert [xp.forecastTitle.color[i] for i in range(1, 5)] == [1, 0.48, 0.52, 1], "forecast heading should be light red"
    expected_level_colors = [
        [1.0, 0.88, 0.32, 1], [1.0, 0.88, 0.32, 1], [1.0, 0.88, 0.32, 1],
        [1.0, 0.88, 0.32, 1], [1.0, 0.88, 0.32, 1],
        [1.0, 0.52, 0.16, 1], [1.0, 0.52, 0.16, 1],
    ]
    for index, expected_color in enumerate(expected_level_colors, 1):
        assert [xp.forecastRows[index].label.color[i] for i in range(1, 5)] == expected_color, f"row {index} level color should match its test/gradient color"
        assert xp.forecastRows[index].count.fontFlags == "OUTLINE", f"row {index} mob count should be bold silver"
        assert xp.forecastRows[index].count.fontSize >= 10, f"row {index} text should remain legible at the compact resized height"
    assert lua.globals().WarRoomXPDB.hidden is False, "the HUD should preserve its saved visibility"
    assert lua.globals().WarRoomXPDB.hudVersion == 15, "HUD migration should be marked complete"
    assert xp.percentText.value == "62%"
    assert xp.remainingText.value == "7,655 XP left"
    window = xp.LevelWindow(39)
    assert [window[i] for i in range(1, 6)] == [37, 38, 39, 40, 41]
    forecastWindow = xp.ForecastLevelWindow(39)
    assert [forecastWindow[i] for i in range(1, 8)] == [37, 38, 39, 40, 41, 42, 43], "a level-39 player should see consecutive Levels 37–43"
    forecastWindow40 = xp.ForecastLevelWindow(40)
    forecastWindow41 = xp.ForecastLevelWindow(41)
    forecastWindow42 = xp.ForecastLevelWindow(42)
    assert [forecastWindow40[i] for i in range(1, 8)] == list(range(38, 45)), "level 40 band should follow the calculator chart"
    assert [forecastWindow41[i] for i in range(1, 8)] == list(range(39, 46)), "level 41 band should follow the calculator chart"
    assert [forecastWindow42[i] for i in range(1, 8)] == list(range(40, 47)), "level 42 band should follow the calculator chart"
    window40 = xp.LevelWindow(40)
    assert [window40[i] for i in range(1, 6)] == [38, 39, 40, 41, 42]
    assert xp.KillsNeeded(101, 50, False) == 3, "fractional mob counts must round up"
    assert xp.KillsNeeded(105, 100, True) == 1, "5% food must apply to XP per mob"
    assert xp.KillsNeeded(100, 0, False) is None, "unknown XP should not make an estimate"

    hud.scripts.OnSizeChanged(hud)
    old_last_row_y = xp.forecastRows[7].frame.point[5]
    hud.SetHeight(hud, 250)
    hud.scripts.OnSizeChanged(hud)
    assert xp.forecastFrame.height == 216, "forecast area should resize inside the combined panel"
    assert xp.forecastRows[7].frame.point[5] < old_last_row_y, "taller HUD should spread all seven forecast rows"
    hud.SetHeight(hud, 155)
    hud.scripts.OnSizeChanged(hud)
    assert xp.settingsButton is None, "the redundant XP button should be removed from the HUD"
    lua.globals().SlashCmdList["LEVELXP"]("settings")
    panel = xp.settingsFrame
    assert panel.shown, "/xp settings should open the editable panel"
    assert all(xp.settingsRows[index].input.GetText(xp.settingsRows[index].input) == "0" for index in range(1, 6)), "unknown XP settings should visibly start at zero"
    panel.scripts.OnDragStart(panel)
    assert panel.moving, "settings panel should be draggable"
    panel.scripts.OnDragStop(panel)
    level37 = xp.settingsRows[1]
    level37.input.SetText(level37.input, "125")
    level37.input.scripts.OnEnterPressed(level37.input)
    assert xp.GetMobXP(37, 39) == 125, "Enter should save XP per mob level"
    assert xp.forecastRows[1].count.value == "62 mobs", "forecast should show a rounded-up count for Level 37"
    level40 = xp.settingsRows[4]
    level40.input.SetText(level40.input, "530")
    level40.input.scripts.OnEnterPressed(level40.input)
    assert xp.GetMobXP(40, 39) == 530, "positive manually entered mob XP should be stored"
    level40.input.SetText(level40.input, "0")
    level40.input.scripts.OnEnterPressed(level40.input)
    assert xp.GetMobXP(40, 39) is None and level40.input.GetText(level40.input) == "0", f"zero should clear saved XP and remain visibly unknown; value={xp.GetMobXP(40, 39)!r}, text={level40.input.GetText(level40.input)!r}"
    assert xp.forecastRows[4].count.value == "Unknown" and [xp.forecastRows[4].count.color[i] for i in range(1, 5)] == [1.0, 0.24, 0.24, 1], "unknown mob estimates should be labeled in red"
    xp.SetMobXP(40, 530, 39)
    xp.Refresh(xp)

    lua.globals().mockXPFoodActive = True
    events.scripts.OnEvent(events, "UNIT_AURA", "player")
    assert xp.foodBonusActive is True, "Well Fed should be detected even when its tooltip describes only stat effects"
    assert xp.forecastRows[1].count.value == "59 mobs", "detected food bonus should lower the required Level 37 mob count"
    assert "detected" in xp.foodBonusLabel.value, "settings should report the detected buff, without a manual toggle"
    assert [xp.percentText.color[i] for i in range(1, 5)] == [0.78, 0.64, 1.0, 1] and xp.percentBox.shown, "food-only state should use purple text inside its yellow box"

    lua.globals().mockRestedXP = 5000
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")
    assert xp.restedXPActive is True and [xp.percentText.color[i] for i in range(1, 5)] == [0.58, 0.84, 1.0, 1], "rested plus food should use blue text"
    assert xp.percentBox.shown, "rested plus food should retain the yellow percentage box"

    lua.globals().mockRestedXP = 0
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")
    assert [xp.percentText.color[i] for i in range(1, 5)] == [0.78, 0.64, 1.0, 1] and xp.percentBox.shown, "food-only state should return to purple with yellow box"

    lua.globals().mockXPFoodActive = False
    events.scripts.OnEvent(events, "UNIT_AURA", "player")
    assert [xp.percentText.color[i] for i in range(1, 5)] == [0.78, 0.64, 1.0, 1] and not xp.percentBox.shown, "no rested XP and no food should be purple without yellow box"

    lua.globals().mockRestedXP = 5000
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")
    assert [xp.percentText.color[i] for i in range(1, 5)] == [0.58, 0.84, 1.0, 1] and not xp.percentBox.shown, "rested-only state should be blue without yellow box"

    lua.globals().mockXPFoodActive = True
    events.scripts.OnEvent(events, "UNIT_AURA", "player")
    lua.globals().mockRestedXP = 0
    xp.Refresh(xp)
    lua.globals().mockTargetDead = True
    lua.globals().mockTargetGUID = "not-the-dead-mob"
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    assert xp.pendingCombatXP is None, "combat-log deaths for other units must not be attributed to the target"
    lua.globals().mockTargetGUID = "dst"
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    assert xp.pendingCombatXP and xp.pendingCombatXP.level == 39, "a matching combat-log death should queue the target level"
    lua.globals().mockTargetDead = False  # Combat-log UNIT_DIED can beat UnitIsDeadOrGhost.
    lua.globals().mockXP = 12432
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(39, 39) == 83, "XP gain on a dead target should auto-learn base XP after normalizing the detected food bonus"
    lua.globals().mockTargetLevel = 40
    lua.globals().mockRestedXP = 0
    xp.Refresh(xp)
    lua.globals().mockXP = 12519  # 83 base XP with Well Fed
    lua.globals().mockTargetDead = False  # XP_UPDATE may precede the combat-log death record.
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(40, 39) == 530, "an XP update without matching death attribution must not overwrite the manual value"
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    assert xp.GetMobXP(40, 39) == 83, "a later matching death record should finalize the pending measured XP gain"
    xp.settingsCloseButton.scripts.OnClick(xp.settingsCloseButton)
    assert not panel.shown, "settings panel close button should hide the panel"
    lua.globals().mockPlayerLevel = 40
    xp.Refresh(xp)
    assert xp.forecastRows[1].label.value == "Level 38", "forecast band should recenter after leveling"
    lua.globals().mockXP = 12345
    lua.globals().mockRestedXP = 5000
    xp.Refresh(xp)
    xp.SetMobXP(40, 4, 40)  # Deliberately incorrect manual test value.
    xp.SetMobXP(41, 5, 40)
    xp.ShowSettings(xp)
    lua.globals().mockTargetLevel = 40
    lua.globals().mockTargetDead = True
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    lua.globals().mockXP = 13458  # 530 base XP, doubled by rested XP, plus 5% food
    lua.globals().mockRestedXP = 4470
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")  # Pool refresh may precede PLAYER_XP_UPDATE.
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(40, 40) == 530, "auto-learn should replace an incorrect manual value and remove rested XP plus the 5% food bonus"
    assert xp.settingsRows[3].input.GetText(xp.settingsRows[3].input) == "530", "the open settings row should show the learned Level 40 XP"
    assert xp.forecastRows[3].count.value == "12 mobs", "the live Level 40 estimate should immediately appear in the forecast"
    lua.globals().mockTargetLevel = 41
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    lua.globals().mockXP = 14621  # 554 base XP, doubled by rested XP, plus 5% food
    lua.globals().mockRestedXP = 3307  # Some clients report the full rested award as pool spent.
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(41, 40) == 554, "auto-learn should replace the incorrect Level 41 manual value and learn 554 base XP with both bonuses active"
    assert xp.settingsRows[4].input.GetText(xp.settingsRows[4].input) == "554", "the open settings row should show the learned Level 41 XP"
    assert xp.forecastRows[4].count.value == "10 mobs", "the live Level 41 estimate should immediately appear in the forecast"
    lua.globals().mockXPFoodActive = True
    events.scripts.OnEvent(events, "UNIT_AURA", "player")
    lua.globals().mockXP = 15000
    lua.globals().mockRestedXP = 5000
    xp.Refresh(xp)
    lua.globals().mockTargetLevel = 42
    lua.globals().mockTargetGUID = "no-rested-delta-guid"
    lua.globals().mockTargetDead = True
    lua.globals().mockCombatLogSubevent = "UNIT_DIED"
    lua.globals().mockCombatLogDestGUID = "no-rested-delta-guid"
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")
    lua.globals().mockXP = 15556  # 530 base XP plus 5% food; pool stays unchanged.
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(42, 40) == 530, f"unchanged rested pool should not halve XP; got {xp.GetMobXP(42, 40)!r}"

    lua.globals().mockXPFoodActive = False
    events.scripts.OnEvent(events, "UNIT_AURA", "player")
    lua.globals().mockXP = 15000
    lua.globals().mockRestedXP = 200
    xp.Refresh(xp)
    lua.globals().mockTargetLevel = 43
    lua.globals().mockTargetGUID = "fleeing-mob-guid"
    lua.globals().mockTargetDead = False
    lua.globals().mockCombatLogSubevent = "SWING_DAMAGE"
    lua.globals().mockCombatLogDestGUID = "other-combatant"
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")  # Cache its level while it is targeted.
    lua.globals().mockTargetGUID = "new-target-guid"
    lua.globals().mockTargetLevel = 42
    lua.globals().mockCombatLogSubevent = "UNIT_DIED"
    lua.globals().mockCombatLogDestGUID = "fleeing-mob-guid"
    events.scripts.OnEvent(events, "COMBAT_LOG_EVENT_UNFILTERED")  # Death after target changed.
    assert xp.pendingCombatXP and xp.pendingCombatXP.level == 43, "a cached fleeing mob death should retain its original level after the target changes"
    lua.globals().mockXP = 15800  # 600 base XP plus 200 rested XP, without food
    lua.globals().mockRestedXP = 0
    events.scripts.OnEvent(events, "UPDATE_EXHAUSTION")
    events.scripts.OnEvent(events, "PLAYER_XP_UPDATE")
    assert xp.GetMobXP(43, 40) == 600, "auto-learn should attribute an off-target death and subtract a partial rested award"

    print(f"LevelXP: {len(cases)}/{len(cases)} formatting checks + estimate math, settings, auto-learn, food bonus, and resizable HUD passed (simulation only)")


if __name__ == "__main__":
    main()
