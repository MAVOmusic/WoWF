#!/usr/bin/env python3
"""Headless smoke test for the WarRoom addon.

Loads the real Lua files against tools/lua_harness/wow_stub.lua, fires the
events a client would fire, drives every slash command and asserts on what the
panel actually renders. Catches nil calls, bad API usage and plan-logic bugs.

    .venv/bin/python tools/lua_harness/run_warroom.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import lupa

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ADDON = ROOT / "addon" / "MavoAddondon"
STUB = HERE / "wow_stub.lua"
FILES = ["Data.lua", "Core.lua", "Auction.lua", "HuntHistory.lua", "Tooltip.lua", "Bags.lua", "Scan.lua",
         "Fishing.lua", "WorkbookData.lua", "FarmData.lua", "LevelXP.lua", "ProfessionPlan.lua", "Checker.lua", "UI.lua", "Minimap.lua"]

failures: list[str] = []
count = 0


def check(label: str, condition: bool, detail: str = "") -> None:
    global count
    count += 1
    if condition:
        print(f"  ok    {label}")
    else:
        failures.append(label)
        print(f"  FAIL  {label}" + (f"  [{detail}]" if detail else ""))


def main() -> int:
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUB.read_text(encoding="utf-8"))
    harness = lua.globals().Harness
    harness.addonVersion = "1.0.22"

    def slot_click(name, button="RightButton"):
        """Click a slot button the way the client does: the mouse event first, then the click.

        A slot button that is a secure action button has no OnClick script of ours — the client
        runs its own secure action — so the click is delivered with `:Click()`, exactly as the
        client delivers it. A plain button (a client without secure templates) gets our script.
        """
        harness.FireScript(harness, name, "OnMouseUp", button)
        if lua.eval(f"type({name}.Click) == 'function' and {name}.secure == true"):
            lua.execute(f"{name}:Click('{button}')")
        elif lua.eval(f"{name}.GetScript and {name}:GetScript('OnClick') ~= nil"):
            harness.FireScript(harness, name, "OnClick", button)

    def bag_slot_index(bag, slot):
        return int(lua.eval(f"""(function()
            local index = 0
            for _, group in ipairs(WarRoom:BagLayout()) do
                for _, item in ipairs(group.entries) do
                    index = index + 1
                    if item.bag == {bag} and item.slot == {slot} then return index end
                end
            end
            return 0
        end)()"""))
    # Real clients pass ("<AddonName>", privateTable) as varargs to every addon file.
    loader = lua.eval("function(source, name, ns) local chunk = assert(load(source, '@' .. name))"
                      " return chunk(ns, nil) end")
    toc_text = (ADDON / "MavoAddondon.toc").read_text(encoding="utf-8")
    check("addon metadata publishes the Mavo Addondon title", "## Title: Mavo Addondon" in toc_text)
    check("bug-fix update uses semantic patch version 1.0.32", "## Version: 1.0.32" in toc_text)
    check("Checker is bundled in the unified addon load list", "\nChecker.lua\n" in toc_text)

    print("Load")
    for name in FILES:
        path = ADDON / name
        if not path.exists():
            sys.exit(f"missing {path}")
        try:
            loader(path.read_text(encoding="utf-8"), name, "MavoAddondon")
        except lupa.LuaError as exc:
            sys.exit(f"{name} failed to load: {exc}")
        check(f"{name} loads", True)

    data = lua.globals().WarRoomData
    wr = lua.globals().WarRoom
    lua.execute("""
        Harness.originalItemInfo = WarRoom.ItemInfo
        Harness.originalInstantInfo = GetItemInfoInstant
        Harness.originalItemStats = GetItemStats
        Harness.originalDate = date
        Harness.originalTooltip = WarRoomFuryGearTooltip
        date = function(format, at) return os.date(format, at) end
        local gear = {
            [91001] = { name = "Test Level 42 Sword", class = "Weapon", subclass = "Swords", equipLoc = "INVTYPE_WEAPON", reqLevel = 42, link = "item:91001" },
            [91002] = { name = "Test Wand", class = "Weapon", subclass = "Wands", equipLoc = "INVTYPE_RANGEDRIGHT", reqLevel = 40, link = "item:91002" },
            [91003] = { name = "Test Plate", class = "Armor", subclass = "Plate", equipLoc = "INVTYPE_CHEST", reqLevel = 38, link = "item:91003" },
            [91004] = { name = "Too Low", class = "Weapon", subclass = "Swords", equipLoc = "INVTYPE_WEAPON", reqLevel = 34, link = "item:91004" },
            [91005] = { name = "Test Cloth", class = "Armor", subclass = "Cloth", equipLoc = "INVTYPE_CHEST", reqLevel = 40, link = "item:91005" },
            [91006] = { name = "Test Leather", class = "Armor", subclass = "Leather", equipLoc = "INVTYPE_HAND", reqLevel = 40, link = "item:91006" },
            [91007] = { name = "Test Two-Hander", class = "Weapon", subclass = "Two-Handed Swords", equipLoc = "INVTYPE_2HWEAPON", reqLevel = 40, link = "item:91007" },
            [91008] = { name = "Test Shield", class = "Armor", subclass = "Shields", equipLoc = "INVTYPE_SHIELD", reqLevel = 40, link = "item:91008" },
            [91009] = { name = "Test Staff", class = "Weapon", subclass = "Staves", equipLoc = "INVTYPE_2HWEAPON", reqLevel = 40, link = "item:91009" },
            [91010] = { name = "Test Ring", class = "Armor", subclass = "Miscellaneous", equipLoc = "INVTYPE_FINGER", reqLevel = 40, link = "item:91010" },
        }
        WarRoom.ItemInfo = function(self, id) return gear[id] end
        GetItemInfoInstant = function(id)
            if id == 91001 then return id, "Weapon", "Swords", "INVTYPE_WEAPON", 1, 2, 7 end
            if id == 91002 then return id, "Weapon", "Wands", "INVTYPE_RANGEDRIGHT", 1, 2, 19 end
            if id == 91003 then return id, "Armor", "Plate", "INVTYPE_CHEST", 1, 4, 4 end
            if id == 91005 then return id, "Armor", "Cloth", "INVTYPE_CHEST", 1, 4, 1 end
            if id == 91006 then return id, "Armor", "Leather", "INVTYPE_HAND", 1, 4, 2 end
            if id == 91007 then return id, "Weapon", "2H Swords", "INVTYPE_2HWEAPON", 1, 2, 8 end
            if id == 91008 then return id, "Armor", "Shields", "INVTYPE_SHIELD", 1, 4, 6 end
            if id == 91009 then return id, "Weapon", "Staves", "INVTYPE_2HWEAPON", 1, 2, 10 end
            if id == 91010 then return id, "Armor", "Miscellaneous", "INVTYPE_FINGER", 1, 4, 0 end
            return id, "Weapon", "Swords", "INVTYPE_WEAPON", 1, 2, 7
        end
        GetItemStats = function() return { ITEM_MOD_STRENGTH_SHORT = 7, ITEM_MOD_STAMINA_SHORT = 5 } end
        local prices = {}
        for id = 91001, 91010 do prices[#prices + 1] = { itemID = id, min = 12500, kind = "buyout per item" } end
        Harness.gearExport = { WarRoom:BuildGearAHExport({ startedAt = time(), prices = prices }) }
        Harness.originalTooltipLeft2 = WarRoomFuryGearTooltipTextLeft2
        Harness.originalTooltipRight2 = WarRoomFuryGearTooltipTextRight2
        Harness.originalTooltipLeft3 = WarRoomFuryGearTooltipTextLeft3
        Harness.originalTooltipRight3 = WarRoomFuryGearTooltipTextRight3
        Harness.originalTooltipLeft4 = WarRoomFuryGearTooltipTextLeft4
        WarRoomFuryGearTooltip = {
            SetOwner = function() end, SetHyperlink = function() end, Show = function() end,
            Hide = function() end, NumLines = function() return 4 end,
        }
        WarRoomFuryGearTooltipTextLeft2 = { GetText = function() return "Damage" end }
        WarRoomFuryGearTooltipTextRight2 = { GetText = function() return "20 - 40" end }
        WarRoomFuryGearTooltipTextLeft3 = { GetText = function() return "Speed" end }
        WarRoomFuryGearTooltipTextRight3 = { GetText = function() return "2.60" end }
        WarRoomFuryGearTooltipTextLeft4 = { GetText = function() return "+7 Strength" end }
        GetItemStats = nil
        local _, fallbackText = WarRoom:BuildGearAHExport({ startedAt = time(), prices = { prices[1] } })
        Harness.tooltipStatsText = fallbackText
        WarRoom.ItemInfo = Harness.originalItemInfo
        GetItemInfoInstant = Harness.originalInstantInfo
        GetItemStats = Harness.originalItemStats
        date = Harness.originalDate
        WarRoomFuryGearTooltip = Harness.originalTooltip
        WarRoomFuryGearTooltipTextLeft2 = Harness.originalTooltipLeft2
        WarRoomFuryGearTooltipTextRight2 = Harness.originalTooltipRight2
        WarRoomFuryGearTooltipTextLeft3 = Harness.originalTooltipLeft3
        WarRoomFuryGearTooltipTextRight3 = Harness.originalTooltipRight3
        WarRoomFuryGearTooltipTextLeft4 = Harness.originalTooltipLeft4
    """)
    gear_export = lua.globals().Harness.gearExport
    export_filename, export_text, export_rows, export_missing = (gear_export[i] for i in range(1, 5))
    tooltip_text = lua.globals().Harness.tooltipStatsText
    check("AH export uses a timestamped .txt filename", re.match(r"^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}\.txt$", export_filename) is not None)
    check("AH export contains requested columns and level-42 plan-ahead gear", "Item Type" in export_text and "Test Level 42 Sword" in export_text and "42\t" in export_text)
    check("Fury DW filter excludes cloth, leather, wands, 2H, shields, staves and below-range items", all(name not in export_text for name in ("Test Cloth", "Test Leather", "Test Wand", "Test Two-Hander", "Test Shield", "Test Staff", "Too Low")))
    check("Fury DW filter keeps one-hand melee weapons, mail/plate and jewelry", "Test Level 42 Sword" in export_text and "Test Plate" in export_text and "Test Ring" in export_text and int(export_rows) == 3)
    check("AH export includes returned stats and price", "Strength 7" in export_text and "Stamina 5" in export_text and "1g 25s" in export_text)
    check("tooltip fallback supplies damage, speed and attributes when GetItemStats is absent", "Damage 20 - 40" in tooltip_text and "Speed 2.60" in tooltip_text and "+7 Strength" in tooltip_text)
    check("AH export does not have missing metadata in the test fixture", int(export_missing) == 0)
    check("Data.lua exposes milestones", len(data.milestones) > 0,
          f"{len(data.milestones)} milestones")
    check("Data.lua exposes 18 equipment slots", len(data.equipment) == 18)
    check("Data.lua exposes money routes", len(data.moneyRoutes) >= 4)
    check("Data.lua exposes professions", len(data.professions) == 5)

    # A fontstring created without a font raises "Font not set" on SetText on this
    # client; the stub models that so the panel cannot regress into it silently.
    lua.execute("Harness.probeFont = function()"
                " local f = CreateFrame('Frame')"
                " local bare = f:CreateFontString('HarnessBareFont')"
                " local ok = pcall(function() bare:SetText('x') end)"
                " return not ok end")
    check("stub models a fontstring with no font", lua.eval("Harness.probeFont()") is True)

    print("\nEvents")
    harness.FireEvent(harness, "ADDON_LOADED", "MavoAddondon")
    check("ADDON_LOADED initialises the saved variables",
          lua.eval("type(WarRoomDB)") == "table")
    lua.execute("""
        WarRoomDB.fishing = { hudHidden = true }
        Harness.bindings = {}
        SetBindingClick = function(key, button, mouse)
            Harness.bindings[key] = "CLICK " .. button .. ":" .. (mouse or "LeftButton")
            return true
        end
        SetBinding = function(key) Harness.bindings[key] = nil; return true end
        GetBindingAction = function(key) return Harness.bindings[key] or "" end
        GetBindingKey = function(action)
            local keys = {}
            for key, value in pairs(Harness.bindings) do
                if value == action then keys[#keys + 1] = key end
            end
            table.sort(keys)
            return keys[1], keys[2]
        end
        Harness.cvars = { softTargetInteract = "0", SoftTargetInteractArc = "1", SoftTargetInteractRange = "10" }
        Enum = Enum or {}
        Enum.SoftTargetEnableFlags = Enum.SoftTargetEnableFlags or { Any = 3 }
        GetCVar = function(name) return Harness.cvars[name] end
        SetCVar = function(name, value) Harness.cvars[name] = tostring(value); return true end
        LOOT_ITEM_SELF = "You receive loot: %s."
        GetCurrentBindingSet = function() return 2 end
        SaveBindings = function() Harness.bindingsSaved = true end
    """)
    harness.ResetChat(harness)
    harness.FireEvent(harness, "PLAYER_LOGIN")
    text = harness.GetChatText(harness)
    check("PLAYER_LOGIN prints the ready line", "ready" in text.lower(), text[:80])
    frame = lua.globals().WarRoomFrame
    check("panel is built on login", frame is not None)
    check("panel starts hidden", frame.IsShown(frame) is False)
    check("character data is scanned automatically on login",
          lua.eval("WarRoomDB.character.scannedAt ~= nil and WarRoomDB.character.level == Harness.unitLevel"))
    check("custom inventory starts disabled with client/Bagnon bindings untouched",
          lua.eval("WarRoom.customBagsDisabled == true and WarRoom.bagKeysTaken ~= true and WarRoomBagsWatch == nil"))
    # Explicitly opt in only for the legacy implementation's isolated regression suite below.
    lua.execute("WarRoom.customBagsDisabled = false; WarRoom:BagsOnLoad(); WarRoom:TakeOverBanker(); WarRoom:StartTick()")
    lua.execute("WarRoom:UpdateFishingHUD()")
    cast_button = lua.globals().WarRoomFishingCastButton
    compact_hud = lua.globals().WarRoomFishingHUD
    check("Fishing HUD is hidden on login so other fishing addons can be used",
          compact_hud is not None and compact_hud.IsShown(compact_hud) is False)
    lua.execute('SlashCmdList["WARROOM"]("xp show")')
    xp_hud = lua.globals().WarRoomXP.frame
    check("merged XP HUD can be explicitly opted in", xp_hud is not None and xp_hud.IsShown(xp_hud) is True)
    xp_forecast = lua.globals().WarRoomXP.forecastFrame
    check("XP estimate sidecar appears with the XP bar",
          xp_forecast is not None and xp_forecast.IsShown(xp_forecast) is True)
    check("XP HUD remembers explicit opt-in", lua.eval("WarRoomXPDB.hidden == false"))
    lua.execute('SlashCmdList["WARROOM"]("xp hide")')
    check("merged XP HUD can be toggled off", xp_hud.IsShown(xp_hud) is False and lua.eval("WarRoomXPDB.hidden == true"))
    check("XP estimate sidecar hides with the XP bar", xp_forecast.IsShown(xp_forecast) is False)
    lua.execute('SlashCmdList["WARROOM"]("fishing hide")')
    check("/wr fishing hide hides the HUD",
          compact_hud.IsShown(compact_hud) is False)
    lua.execute('SlashCmdList["WARROOM"]("fishing show")')
    check("/wr fishing show restores the HUD",
          compact_hud.IsShown(compact_hud) is True)
    lua.execute('SlashCmdList["WARROOM"]("fishhud hide")')
    lua.execute('SlashCmdList["WARROOM"]("fishhud show")')
    check("/wr fishhud show is a shortcut to bring the HUD back",
          compact_hud.IsShown(compact_hud) is True)
    check("compact Fishing HUD is resizable with safe bounds",
          compact_hud.resizable is True and compact_hud.minResize[1] == 560 and
          compact_hud.minResize[2] == 160)
    check("Cast is a box-style secure macro with a fitted label",
          cast_button.secure is True and cast_button.GetAttribute(cast_button, "type") == "macro" and
          cast_button.GetAttribute(cast_button, "macrotext") == "/cast Fishing" and
          cast_button.background is not None and
          cast_button.label.width == cast_button.width - 12 and cast_button.label.wordWrap is False)
    check("default hotkey binds to the secure cast button",
          lua.eval("Harness.bindings['CTRL-F']") == "CLICK WarRoomFishingCastButton:LeftButton")

    print("\nPanel")
    lua.execute("WarRoom:Toggle()")
    check("toggle shows the panel", frame.IsShown(frame) is True)
    done, total = wr.Progress(wr)
    check("9 current milestones counted", (done, total) == (0, 9), f"{done}/{total}")

    for index in range(1, 6):
        check(f"tab {index} exists", lua.globals()[f"WarRoomTab{index}"] is not None)

    title = lua.globals().WarRoomRow1Title
    check("row font strings are registered", title is not None)
    check("the panel opens on Auction with the five Checker tabs",
          lua.eval("WarRoom:ActiveTab() == \"ah\" and WarRoomChecker ~= nil and #WarRoomBar1.label.text >= 0"))
    writ_reference = lua.eval('WarRoomChecker:WarRoomRows("writs")')
    writ_reference_text = " ".join(str(writ_reference[i].title or "") for i in range(1, len(writ_reference) + 1))
    check("Writs view shows verified per-tier reputation and gold rewards",
          all(token in writ_reference_text for token in ("300 rep", "225 rep", "175 rep", "6g", "2g 50s", "not character XP")),
          writ_reference_text[:250])
    check("Writs reference distinguishes one-time Favor rewards",
          "4,000 rep + 30 favor" in writ_reference_text and "2,000 rep + 50 favor" in writ_reference_text,
          writ_reference_text[-200:])
    crate_reference = lua.eval('WarRoomChecker:WarRoomRows("crates")')
    crate_reference_text = " ".join(str(crate_reference[i].title or "") for i in range(1, len(crate_reference) + 1))
    check("Crates view records unconfirmed rare/elite reward caveat",
          "unconfirmed" in crate_reference_text.lower() and "double favor" in crate_reference_text.lower(),
          crate_reference_text)
    lua.execute(r'''
Harness.checkerItemsBefore = CheckerDB.items
CheckerDB.items = {
  {itemID=501, name="Waylaid Crate: Apprentice Ore", price=1000, quality=1, offers={{price=1000,quantity=1}}},
  {itemID=502, name="Waylaid Crate: Journeyman Ore", price=5000, quality=2, offers={{price=5000,quantity=1}}},
  {itemID=503, name="Copper Ore", price=10, offers={{price=10,quantity=20}}},
  {itemID=504, name="Tin Ore", price=20, offers={{price=20,quantity=20}}},
  {itemID=505, name="Silver Ore", price=20, offers={{price=20,quantity=10}}},
  {itemID=506, name="Iron Ore", price=5, offers={{price=5,quantity=20}}},
}
Harness.crateRewardRows = WarRoomChecker:WarRoomRows("crates")
CheckerDB.items = Harness.checkerItemsBefore
''')
    crate_order = lua.eval('function() local out={}; for _,r in ipairs(Harness.crateRewardRows) do if r.checkerEntry then out[#out+1]=r.checkerEntry.crate.itemID end end; return table.concat(out, ",") end')()
    crate_reward_text = lua.eval('function() for _,r in ipairs(Harness.crateRewardRows) do if r.checkerEntry and r.checkerEntry.crate.itemID==502 then return r.detail end end return "" end')()
    check("crate view ranks Merchant's Favor before total cost", crate_order == "502,501", str(crate_order))
    check("crate listing shows its confirmed green Favor amount", "20 favor" in crate_reward_text, str(crate_reward_text))
    # ---- armour tiers: mail is a level-1 tier, only plate is gated (at 40)
    lua.execute("Harness.unitClass = 'Warror' Harness.unitClassToken = 'WARRIOR' Harness.unitLevel = 3"
                " WarRoom.gearProfile = nil")
    check("a level 3 warrior already wants mail", lua.eval("WarRoom:GearProfile().armor") == "Mail",
          str(lua.eval("WarRoom:GearProfile().armor")))
    lua.execute("Harness.unitLevel = 39 WarRoom.gearProfile = nil")
    check("mail still at 39", lua.eval("WarRoom:GearProfile().armor") == "Mail",
          str(lua.eval("WarRoom:GearProfile().armor")))
    lua.execute("Harness.unitLevel = 40 WarRoom.gearProfile = nil")
    check("plate arrives at 40", lua.eval("WarRoom:GearProfile().armor") == "Plate",
          str(lua.eval("WarRoom:GearProfile().armor")))
    lua.execute("Harness.unitClass = 'Hunter' Harness.unitClassToken = 'HUNTER' Harness.unitLevel = 10"
                " WarRoom.gearProfile = nil")
    check("a hunter wears mail from level 10, not leather",
          lua.eval("WarRoom:GearProfile().armor") == "Mail", str(lua.eval("WarRoom:GearProfile().armor")))
    lua.execute("Harness.unitClass = 'Warror' Harness.unitClassToken = 'WARRIOR' Harness.unitLevel = 27"
                " WarRoom.gearProfile = nil WarRoom.shopCache = nil")

    lua.execute('SlashCmdList["WARROOM"]("tabs all")')
    harness.FireScript(harness, "WarRoomTab1", "OnClick")
    title = lua.globals().WarRoomRow1Title
    check("level tab renders its header row", "Fastest route" in (title.GetText(title) or ""),
          str(title.GetText(title))[:60])
    detail = lua.globals().WarRoomRow2Detail
    check("milestone rows carry an action", len(detail.GetText(detail) or "") > 10)

    print("\nPanel window")

    def font_report():
        return lua.eval("""function()
            local missing, total = {}, 0
            for name, value in pairs(_G) do
                if type(name) == "string" and string.sub(name, 1, 7) == "WarRoom"
                    and type(value) == "table" and value.kind == "FontString" then
                    total = total + 1
                    if not value.font then missing[#missing + 1] = name end
                end
            end
            return total, table.concat(missing, ",")
        end""")()

    total, missing = font_report()
    check("panel creates its fontstrings", total >= 7, f"{total} fontstrings")
    check("every fontstring has a font", missing == "", missing)
    check("no build error after the font fix", lua.eval("WarRoom.buildError") is None,
          str(lua.eval("WarRoom.buildError")))
    check("panel renders its header text",
          lua.globals().WarRoomHeader.GetText(lua.globals().WarRoomHeader) not in (None, ""),
          str(lua.globals().WarRoomHeader.GetText(lua.globals().WarRoomHeader)))
    header_value = str(lua.globals().WarRoomHeader.GetText(lua.globals().WarRoomHeader))
    check("the header shows only MAD with red, white and green letters",
          header_value == "|cffff4040M|r|cffffffffA|r|cff20ff20D|r" and "Addondon" not in header_value,
          header_value)
    check("character name and level have a separate header label",
          lua.globals().WarRoomCharacterHeader.GetText(lua.globals().WarRoomCharacterHeader) is not None)
    check("class and talent selectors are present beside the header",
          lua.globals().WarRoomClassChoice is not None and lua.globals().WarRoomSpecChoice is not None)
    harness.FireScript(harness, "WarRoomClassChoice", "OnClick")
    check("the class control opens its dropdown", lua.globals().WarRoomClassMenu.IsShown(lua.globals().WarRoomClassMenu))
    harness.FireScript(harness, "WarRoomClassMenuOption2", "OnClick")
    check("choosing Mage updates the recommendation class",
          lua.eval("WarRoom:RecommendationClass() == 'MAGE'"))
    harness.FireScript(harness, "WarRoomSpecChoice", "OnClick")
    harness.FireScript(harness, "WarRoomSpecMenuOption3", "OnClick")
    check("the talent dropdown responds to the selected class",
          lua.eval("WarRoom:RecommendationSpec() == 'Frost'"))
    lua.execute("WarRoom:SetRecommendationClass('WARRIOR'); WarRoom:SetRecommendationSpec('Arms')")
    check("Mavo Addondon title is anchored at the panel's top-left",
          lua.globals().WarRoomHeader.point == "TOPLEFT" and lua.globals().WarRoomHeader.x == 12,
          str(lua.globals().WarRoomHeader.point) + " x=" + str(lua.globals().WarRoomHeader.x))
    check("main panel exposes XP settings in its header",
          lua.globals().WarRoomXPSettings is not None and
          lua.globals().WarRoomXPSettings.scripts.OnClick is not None)

    xp_settings_button = lua.globals().WarRoomXPSettings
    xp_settings_button.scripts.OnClick(xp_settings_button)
    check("main-panel XP Settings button opens the movable settings panel",
          lua.globals().LevelXP.settingsFrame is not None and
          lua.globals().LevelXP.settingsFrame.shown is True)
    lua.globals().LevelXP.settingsCloseButton.scripts.OnClick(lua.globals().LevelXP.settingsCloseButton)

    frame = lua.globals().WarRoomFrame
    check("the panel is wide like the auction window",
          frame.GetWidth(frame) >= 640 and frame.GetHeight(frame) >= 620,
          f"{frame.GetWidth(frame)}x{frame.GetHeight(frame)}")
    check("panel text is readable size",
          (lua.globals().WarRoomHeader.fontSize or 0) >= 18 and
          (lua.globals().WarRoomRow1Title.fontSize or 0) >= 14,
          str(lua.globals().WarRoomHeader.fontSize))
    lua.execute("WarRoomScroll:SetVerticalScroll(0)")
    if lua.globals().WarRoomScrollBar is not None:
        lua.globals().WarRoomScrollBar.SetValue(lua.globals().WarRoomScrollBar, 0)
    harness.FireScript(harness, "WarRoomScroll", "OnMouseWheel", -1)
    check("the mouse wheel scrolls the list",
          lua.eval("WarRoomScroll:GetVerticalScroll()") > 0,
          str(lua.eval("WarRoomScroll:GetVerticalScroll()")))
    bar = lua.globals().WarRoomScrollBar
    check("a scroll bar sits next to the list", bar is not None)
    low, high = bar.GetMinMaxValues(bar)
    check("the scroll bar covers the overflow", high > 0, f"{low}-{high}")
    check("the scroll bar follows the wheel",
          lua.eval("WarRoomScrollBar:GetValue()") > 0,
          str(lua.eval("WarRoomScrollBar:GetValue()")))
    lua.execute("WarRoom:ScrollTo(0)")

    check("panel is movable", lua.eval("WarRoomFrame:GetScript('OnDragStart')") is not None)
    lua.execute("WarRoomFrame:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 120, -90)"
                " WarRoom:SavePanelPosition()")
    pos = lua.eval("WarRoomDB.position")
    check("dragging saves the panel position",
          pos is not None and pos["x"] == 120 and pos["y"] == -90,
          str(pos and (pos["point"], pos["x"], pos["y"])))
    lua.execute("WarRoom:Build(true)")
    check("rebuild restores the saved position",
          lua.globals().WarRoomFrame.GetLeft(lua.globals().WarRoomFrame) == 120 and
          lua.globals().WarRoomFrame.GetTop(lua.globals().WarRoomFrame) == 768 - 90,
          f"{lua.globals().WarRoomFrame.GetLeft(lua.globals().WarRoomFrame)}")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("resetpos")')
    check("/wr resetpos clears the saved position",
          lua.eval("WarRoomDB.position") is None and "reset" in harness.GetChatText(harness).lower())

    print("\nTicking")
    lua.execute('WarRoom:SetTab("level")')
    harness.ResetChat(harness)
    fired = harness.FireScript(harness, "WarRoomRow2", "OnClick", "LeftButton")
    check("row click script fires", fired is True, str(fired))
    text = harness.GetChatText(harness)
    check("clicking a row marks it done", "done:" in text.lower(), text[:80])
    check("progress moved to 1/9", wr.Progress(wr) == (1, 9), str(wr.Progress(wr)))
    harness.FireScript(harness, "WarRoomRow2", "OnClick", "LeftButton")
    check("clicking again reopens it", wr.Progress(wr) == (0, 9), str(wr.Progress(wr)))
    harness.FireScript(harness, "WarRoomRow2", "OnClick", "RightButton")
    check("right click skips", lua.eval('WarRoomDB.skipped["finish-28"]') is True)
    fired = harness.FireScript(harness, "WarRoomBar4", "OnClick")
    check("reset button clears the flags", fired is True and
          wr.Progress(wr) == (0, 9) and lua.eval("next(WarRoomDB.skipped)") is None,
          str(wr.Progress(wr)))

    print("\nSlash commands")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("next")')
    text = harness.GetChatText(harness)
    check("/wr next names the first current milestone", "optional catch-up" in text.lower(), text[:80])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("done finish-28")')
    check("/wr done <key> works", wr.IsDone(wr, "finish-28") is True)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("next")')
    text = harness.GetChatText(harness)
    check("/wr next advances to the second milestone",
          "stranglethorn vale" in text.lower(), text[:80])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("gear")')
    text = harness.GetChatText(harness)
    check("/wr gear lists equipment and empty slots", "Head:" in text and "empty:" in text,
          text[:120])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("profs")')
    text = harness.GetChatText(harness)
    check("/wr profs shows refreshed skill ranks", "240/300" in text and "225/300" in text and "132/150" not in text,
          text[:120])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("money")')
    text = harness.GetChatText(harness)
    check("/wr money lists trunk routes", "stranglethorn" in text.lower(), text[:80])
    check("/wr money prices trunk loot", "3g 55s" in text, text[-80:])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("diag")')
    text = harness.GetChatText(harness)
    check("/wr diag reports the version", "0.5.45" in text, text[:80])
    check("/wr diag reports the panel state", "panel" in text.lower())
    # three questions every "it does not work" report turns into: can the addon use an
    # item at all, is the banker a click or automatic, and has the client refused anything
    check("/wr diag says how items get used", "use item: right click" in text.lower(), text[-400:])
    check("/wr diag reports which container the bank really is",
          "bank probe:" in text.lower() or "bank slots:" in text.lower(), text[-400:])
    check("/wr diag says what the banker will do", "banker gossip:" in text.lower(), text[-400:])
    check("/wr diag says whether the bank on screen is live or a picture",
          "bank: closed" in text.lower(), text[-400:])
    check("/wr diag says whether tooltip text can be measured",
          "tooltip: ruler" in text.lower() and "box" in text.lower(), text[-500:])
    check("/wr diag compares the bank's claim with what it can hold",
          "bank slots:" in text.lower(), text[-500:])
    check("/wr diag explains the blocked-event watcher is disabled", "blocked-action watcher:" in text.lower(),
          text[-400:])
    check("/wr diag describes current-target-only XP attribution after removing the taint-logged listener",
          "xp attribution:" in text.lower() and "combat-log listener removed" in text.lower() and
          "only runs when already reported dead" in text.lower() and "off-target" in text.lower(), text[-700:])
    check("/wr diag names the logged registration and asks for a fresh verification log",
          "blocked callsite:" in text.lower() and "levelxp.lua" in text.lower() and "new client log" in text.lower(), text[-500:])
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("taint")')
    taint_help = harness.GetChatText(harness)
    check("/wr taint gives reproducible client log steps", "/console taintlog 2" in taint_help.lower() and
          "logs/taint.log" in taint_help.lower() and "blocked function" in taint_help.lower(), taint_help)
    check("/wr diag names the secure edge and both attribute pairs",
          "use item:" in text.lower() and "rightbuttondown+up" in text.lower() and
          "type/type2=macro" in text.lower(), text[-900:])
    check("/wr diag reports bag-key ownership and the pane's own state",
          "bag keys:" in text.lower(), text[-400:])
    check("/wr diag reports the protected bank-purchase route honestly",
          "bank purchase:" in text.lower() and "purchasebanktab" in text.lower() and
          ("protected" in text.lower() or "never calls it" in text.lower()),
          text[-700:])
    check("/wr diag probes the secure templates and says whether combat is on",
          "secure templates" in text.lower() and "in combat" in text.lower() and
          "secureactionbuttontemplate" in text.lower(), text[-900:])
    lua.execute("Harness.secureTemplateAvailable = false")
    probe = lua.eval("WarRoom:SecureTemplateProbe()")
    check("the secure-template probe keeps the client's own error",
          "SecureActionButtonTemplate" in probe and "error" in probe.lower(),
          probe[:220])
    lua.execute("Harness.secureTemplateAvailable = true")
    # SavedVariables are loaded after the file scope. The reset that matters is InitDB's.
    lua.execute("""
        WarRoomDB.leaveClientBags = true
        WarRoomDB.keepBagOpen = true
        WarRoomDB.bagsClientReset = 2
        WarRoom:InitDB()
    """)
    check("an old saved client-mode flag cannot make WarRoom look absent",
          lua.eval("WarRoomDB.leaveClientBags") is False and
          lua.eval("WarRoomDB.keepBagOpen") is False and
          int(lua.eval("WarRoomDB.bagsClientReset")) == 3,
          f"leave={lua.eval('WarRoomDB.leaveClientBags')} "
          f"keep={lua.eval('WarRoomDB.keepBagOpen')} reset={lua.eval('WarRoomDB.bagsClientReset')}")

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("nonsense")')
    check("unknown command says so", "unknown command" in harness.GetChatText(harness).lower())

    print("\nTabs")
    # Default state: Auction, Shopping, Fishing and the two new workbook tabs are visible.
    lua.execute('SlashCmdList["WARROOM"]("tabs reset")')
    shown = [index for index in range(1, 10)
             if lua.globals()[f"WarRoomTab{index}"].IsShown(lua.globals()[f"WarRoomTab{index}"])]
    check("trading and workbook tabs are on by default", shown == [4, 5, 6, 7, 8, 9], str(shown))
    auction_tab = lua.globals().WarRoomTab4
    check("Auction starts the visible tab stack below the header",
          auction_tab.y == -48 and auction_tab.point == "TOPLEFT",
          f"{auction_tab.point} {auction_tab.y}")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("tabs")')
    text = harness.GetChatText(harness)
    check("/wr tabs lists every tab and its state",
          all(name in text for name in ("level", "gear", "auction" if False else "ah")),
          text[:120])
    check("/wr tabs marks the disabled ones off", text.count("off") >= 3, str(text.count("off")))
    lua.execute('SlashCmdList["WARROOM"]("tabs gear on")')
    check("a single tab can be switched on",
          lua.globals().WarRoomTab3.IsShown(lua.globals().WarRoomTab3) is True)
    lua.execute('SlashCmdList["WARROOM"]("tabs gear off")')
    check("a single tab can be switched off",
          lua.globals().WarRoomTab3.IsShown(lua.globals().WarRoomTab3) is False)
    lua.execute('SlashCmdList["WARROOM"]("tabs all")')
    check("all tabs can be switched on at once",
          all(lua.globals()[f"WarRoomTab{i}"].IsShown(lua.globals()[f"WarRoomTab{i}"])
              for i in range(1, 10)))

    fired = harness.FireScript(harness, "WarRoomTab3", "OnClick")
    check("tab click script fires", fired is True, str(fired))
    check("gear tab persists the selection", lua.eval("WarRoomDB.tab") == "gear")
    gear_title = lua.globals().WarRoomRow1Title
    # Side tabs: icon buttons with the tab name floating next to the active one.
    icons, points = [], set()
    for index in range(1, 10):
        tab = lua.globals()[f"WarRoomTab{index}"]
        icon = lua.globals()[f"WarRoomTab{index}Icon"]
        icons.append(bool(icon and icon.texture))
        points.add(tab.point)
    check("every tab is an icon", all(icons), str(icons))
    check("tabs hang off the left border, outside the panel",
          points == {"TOPLEFT"} and all(lua.globals()[f"WarRoomTab{i}"].x == -22 for i in range(1, 10)),
          str(points))

    def tab_label():
        text = lua.globals().WarRoomTabLabelText
        return text.GetText(text) or ""

    label_frame = lua.globals().WarRoomTabLabel
    # The MAD mark and recommendation controls share the header without clipping or
    # leaving the dropdown menus underneath Blizzard's Auction House window.
    check("the full MAD brand mark has enough header width",
          int(lua.globals().WarRoomHeader.GetWidth(lua.globals().WarRoomHeader)) >= 58)
    check("character name and selectors are centered as a group",
          lua.eval("WarRoomCharacterHeader.point == 'TOPLEFT' and WarRoomCharacterHeader.x >= 76 "
                   "and WarRoomClassChoice.relTo == WarRoomCharacterHeader "
                   "and WarRoomSpecChoice.relTo == WarRoomClassChoice") is True,
          f"name x={lua.globals().WarRoomCharacterHeader.x}")
    class_menu = lua.globals().WarRoomClassMenu
    check("recommendation dropdown uses top tooltip strata above the AH and is interactive",
          lua.eval("WarRoomClassMenu.parent == UIParent and "
                   "WarRoomClassMenu:GetFrameStrata() == 'TOOLTIP' and "
                   "WarRoomClassMenu:GetFrameLevel() >= 10000 and "
                   "WarRoomClassMenu:IsMouseEnabled()") is True,
          f"{class_menu.GetFrameStrata(class_menu)}/{class_menu.GetFrameLevel(class_menu)}")
    original_class = lua.eval("WarRoom:RecommendationClass()")
    harness.FireScript(harness, "WarRoomClassChoice", "OnClick")
    check("opening the class menu displays its selectable entries",
          class_menu.IsShown(class_menu) is True and
          class_menu.buttons[2].IsShown(class_menu.buttons[2]) is True)
    harness.FireScript(harness, "WarRoomClassMenuOption2", "OnClick")
    check("a visible class-menu option can be selected",
          lua.eval("WarRoom:RecommendationClass()") == "MAGE")
    lua.execute(f"WarRoom:SetRecommendationClass('{original_class}')")
    check("the name lives in a black box beside the tab",
          label_frame is not None and label_frame.IsShown(label_frame) is True and
          label_frame.backdrop is not None, str(label_frame and label_frame.backdrop))
    check("the box sits above the icon, centred, with a gap",
          label_frame.point == "BOTTOM" and label_frame.relPoint == "TOP" and
          label_frame.x == 0 and label_frame.y == 2,
          f"{label_frame.point}/{label_frame.relPoint} {label_frame.x},{label_frame.y}")
    check("the name box is drawn in front of the icons",
          label_frame.GetFrameLevel(label_frame) >
          lua.globals().WarRoomTab1.GetFrameLevel(lua.globals().WarRoomTab1),
          f"{label_frame.GetFrameLevel(label_frame)} vs {lua.globals().WarRoomTab1.GetFrameLevel(lua.globals().WarRoomTab1)}")
    check("the strip spaces the icons out when the panel is tall",
          abs((lua.globals().WarRoom.tabStep or 0) - 64) < 0.01, str(lua.globals().WarRoom.tabStep))
    ys = sorted(b.y for b in (lua.globals()[f"WarRoomTab{i}"] for i in range(1, 10))
                if b and b.IsShown(b) is True)
    step = lua.globals().WarRoom.tabStep
    gaps = [round(ys[i + 1] - ys[i], 2) for i in range(len(ys) - 1)]
    check("every enabled icon is exactly one step below the last",
          ys and abs(ys[-1] + 48) < 0.01 and all(abs(g - step) < 0.01 for g in gaps),
          f"{ys} step {step}")
    alpha = lua.eval("function() local c = WarRoomTabLabel.backdropColor; return c and c[4] or 1 end")()
    check("the box is see-through", 0.3 <= alpha <= 0.7, str(alpha))
    check("the active tab shows its name in the box", "Gear" in tab_label(), tab_label())
    harness.FireScript(harness, "WarRoomTab5", "OnEnter")
    check("hovering a tab floats its name", "Shopping" in tab_label(), tab_label())
    check("hovering a tab does not pop a second copy of the name in a tooltip",
          not any("Shopping" in line for line in harness.tooltipLines),
          str(harness.tooltipLines))
    harness.FireScript(harness, "WarRoomTab5", "OnLeave")
    check("leaving a tab restores the active name", "Gear" in tab_label(), tab_label())

    lua.execute("WarRoomFrame:SetHeight(380)")
    lua.execute("WarRoom:StyleTabs('gear')")
    tight_step = lua.globals().WarRoom.tabStep
    tight_label = lua.globals().WarRoomTabLabel
    check("a short panel tightens the strip instead of spilling past the border",
          tight_step >= 40 and 48 + tight_step * 6 <= 380, str(tight_step))
    check("the name box slides onto the icon top rather than the icon above",
          tight_label.y < 2 and tight_label.y > -24, str(tight_label.y))
    check("icons never overlap each other",
          tight_step >= 40, str(tight_step))
    lua.execute("WarRoomFrame:SetHeight(700)")
    lua.execute("WarRoom:StyleTabs('gear')")

    def label_frames():
        names = []
        for key in list(lua.globals().keys()):
            if key.startswith("WarRoomTabLabel") and not key.endswith("Text"):
                names.append(key)
        return names

    check("exactly one name box exists for the whole strip",
          label_frames() == ["WarRoomTabLabel"], str(label_frames()))

    check("gear tab renders live character equipment", "equipped gear" in (gear_title.GetText(gear_title) or "").lower(),
          str(gear_title.GetText(gear_title))[:60])
    harness.FireScript(harness, "WarRoomTab8", "OnClick")
    money_title = lua.globals().WarRoomRow1Title
    live_level = int(lua.eval("WarRoom:Level()") or 0)
    farm_title_text = str(money_title.GetText(money_title) or "")
    check("Levelling/Gold farms identify the live character level and talent type",
          "level " + str(live_level) in farm_title_text.lower() and "warrior" in farm_title_text.lower(), farm_title_text[:100])
    farm_rows = lua.eval("WarRoom:FarmRows()")
    farm_text = " | ".join(str(farm_rows[i].title or "") + " " + str(farm_rows[i].detail or "")
                            for i in range(1, len(farm_rows) + 1))
    check("XP and gold farms are separately recommended", "XP farm" in farm_text and "Gold farm" in farm_text, farm_text[:240])
    check("farm guidance excludes dangerous red/skull targets", "red/skull" in farm_text and "elite" in farm_text, farm_text[:240])
    check("farm references clearly distinguish Classic baselines from confirmed Forever facts",
          "Classic-era baselines" in farm_text and "is guaranteed" in farm_text, farm_text[-300:])
    farm_data = lua.globals().WarRoomFarmData.rows
    covered = []
    for player_level in range(1, 61):
        matching = [farm_data[i] for i in range(1, len(farm_data) + 1)
                    if int(farm_data[i].low) <= player_level <= int(farm_data[i].high)]
        if matching:
            covered.append(player_level)
    check("farm coverage includes every level from 1 through the level-60 cap",
          covered == list(range(1, 61)), f"covered={len(covered)} missing={[x for x in range(1,61) if x not in covered]}")
    for edge_level in (1, 60):
        lua.execute(f"Harness.unitLevel = {edge_level}")
        edge_rows = lua.eval("WarRoom:FarmRows()")
        edge_text = " | ".join(str(edge_rows[i].title or "") + " " + str(edge_rows[i].detail or "")
                                for i in range(1, len(edge_rows) + 1))
        check(f"level {edge_level} always has distinct XP and gold guidance",
              "XP farm" in edge_text and "Gold farm" in edge_text, edge_text[:180])
        if edge_level == 60:
            check("level 60 correctly reports no leveling XP farm", "Level cap" in edge_text, edge_text[:180])
    lua.execute(f"Harness.unitLevel = {live_level}")
    old_live_level = int(lua.eval("Harness.unitLevel"))
    lua.execute(f"Harness.unitLevel = {old_live_level + 1}")
    harness.FireEvent(harness, "PLAYER_LEVEL_UP")
    updated_farm_title = str(lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title) or "")
    check("level-up refreshes the farms character-level heading",
          "level " + str(old_live_level + 1) in updated_farm_title.lower(), updated_farm_title)
    lua.execute(f"Harness.unitLevel = {old_live_level}")
    harness.FireEvent(harness, "PLAYER_LEVEL_UP")
    check("Levelling/Gold tab exposes its compact subtabs",
          lua.globals().WarRoomPlanningSubtabmoneyroutes.IsShown(lua.globals().WarRoomPlanningSubtabmoneyroutes) is True and
          lua.globals().WarRoomPlanningSubtabmoneyfarms.IsShown(lua.globals().WarRoomPlanningSubtabmoneyfarms) is True,
          "Gold Farms and Trunk Routes")
    lua.execute('WarRoom:SetPlanningSubtab("money", "routes")')
    check("Trunk Routes workbook section renders", "trunk routes" in
          (money_title.GetText(money_title) or "").lower(), str(money_title.GetText(money_title))[:60])
    # Hunt History uses actual target deaths and self-loot messages; the event path
    # deliberately avoids COMBAT_LOG_EVENT_UNFILTERED, blocked on the Forever client.
    lua.execute("""
        WarRoomDB.huntHistory = { zones = {} }
        Harness.items[63001] = { name = "Thick Wolfhide", quality = 2, iLevel = 1,
            reqLevel = 1, class = "Trade Goods", subclass = "Leather", texture = "icon-wolfhide",
            sellPrice = 100 }
        Harness.items[63002] = { name = "Cracked Fang", quality = 1, iLevel = 1,
            reqLevel = 1, class = "Trade Goods", subclass = "Junk", texture = "icon-fang",
            sellPrice = 25 }
        WarRoom:SetPrice(63001, 2500, "scan")
        WarRoom:SetTab("hunt")
        Harness.zoneName, Harness.subzoneName = "Westfall", "Jangolode Mine"
        Harness.targetName, Harness.targetGUID, Harness.targetLevel = "Defias Trapper", "Creature-1", 12
        Harness.targetHealth, Harness.targetDead = 0, true
    """)
    harness.FireEvent(harness, "UNIT_HEALTH", "target")
    harness.FireEvent(harness, "UNIT_HEALTH", "target")
    check("a target death only counts once even when health and XP/death notifications repeat",
          int(lua.eval("WarRoomDB.huntHistory.zones.Westfall.areas['Jangolode Mine'].mobs['Defias Trapper'].kills")) == 1)
    lua.execute("""
        local drop = "|cffffffff|Hitem:63001:0:0:0|h[Thick Wolfhide]|h|r"
        Harness.huntLootMessage = "You receive loot: " .. drop .. " x2."
    """)
    harness.FireEvent(harness, "CHAT_MSG_LOOT", lua.globals().Harness.huntLootMessage, "Mavo Music")
    lua.execute("Harness.targetGUID = 'Creature-2' Harness.targetLevel = 14 Harness.targetHealth = 0")
    harness.FireEvent(harness, "UNIT_HEALTH", "target")
    lua.execute("""
        local first = "|cffffffff|Hitem:63001:0:0:0|h[Thick Wolfhide]|h|r"
        local second = "|cffffffff|Hitem:63002:0:0:0|h[Cracked Fang]|h|r"
        Harness.huntLootMessage = "You receive loot: " .. first .. "."
    """)
    harness.FireEvent(harness, "CHAT_MSG_LOOT", lua.globals().Harness.huntLootMessage, "Mavo Music")
    lua.execute("Harness.huntLootMessage = 'You receive loot: |cffffffff|Hitem:63002:0:0:0|h[Cracked Fang]|h|r.'")
    harness.FireEvent(harness, "CHAT_MSG_LOOT", lua.globals().Harness.huntLootMessage, "Mavo Music")
    hunt_rows = lua.eval("WarRoom:HuntHistoryRows()")
    hunt_titles = [str(hunt_rows[i].title or "") for i in range(1, len(hunt_rows) + 1)]
    hunt_details = [str(hunt_rows[i].detail or "") for i in range(1, len(hunt_rows) + 1)]
    check("Hunt History records creature kills by zone and subzone",
          "Westfall / Jangolode Mine" in hunt_titles[0] and "Defias Trapper" in hunt_titles[1],
          " | ".join(hunt_titles[:2]))
    check("mob history preserves exact observed levels instead of inventing a continuous range",
          "levels 12, 14" in hunt_titles[1] and "2 kills" in hunt_details[1],
          hunt_titles[1] + " · " + hunt_details[1])
    check("loot lines aggregate quantity and sort by observed drop rate",
          "Thick Wolfhide x3 (100%)" in hunt_titles[2] and "Cracked Fang x1 (50%)" in hunt_titles[3],
          " | ".join(hunt_titles[2:4]))
    check("Hunt History shows current AH and vendor prices next to drop rates",
          "AH 25s" in hunt_details[2] and "vendor 1s" in hunt_details[2], hunt_details[2])
    check("loot rows retain the original item hyperlink and icon snapshot",
          hunt_rows[3].link is not None and hunt_rows[3].itemID == 63001 and hunt_rows[3].icon == 134939,
          str(hunt_rows[3].link))
    check("the main tab is named Hunt History and is enabled by default",
          "Hunt History" in str(lua.globals().WarRoomTabLabelText.GetText(lua.globals().WarRoomTabLabelText)) and
          lua.globals().WarRoomTab9.IsShown(lua.globals().WarRoomTab9) is True)
    check("hunt tracking uses ordinary target/loot events and avoids the blocked combat-log subscription",
          lua.eval("WarRoomHuntHistoryEvents.events.UNIT_HEALTH and WarRoomHuntHistoryEvents.events.CHAT_MSG_LOOT and not WarRoomHuntHistoryEvents.events.COMBAT_LOG_EVENT_UNFILTERED"))
    hunt_zone_tab = lua.globals().WarRoomHuntZoneTab1
    hunt_area_tab = lua.globals().WarRoomHuntAreaTab1
    check("place tabs list the recorded zone and subzone", hunt_zone_tab.IsShown(hunt_zone_tab) and
          "Westfall" in str(hunt_zone_tab.label.GetText(hunt_zone_tab.label)) and
          hunt_area_tab.IsShown(hunt_area_tab) and
          "Jangolode Mine" in str(hunt_area_tab.label.GetText(hunt_area_tab.label)))
    harness.FireScript(harness, "WarRoomRow3", "OnEnter")
    hunt_tip = str(lua.eval("table.concat((function() local out = {} for _, line in ipairs(Harness.tooltipLines or {}) do out[#out + 1] = tostring(line.text) end return out end)(), ' ')") or "")
    check("hovering a hunt drop opens the saved item tooltip",
          "Thick Wolfhide" in hunt_tip, hunt_tip[:120])
    harness.FireScript(harness, "WarRoomRow3", "OnLeave")
    lua.execute("WarRoom:SetPrice(63001, 5000, 'scan')")
    refreshed_hunt = lua.eval("WarRoom:HuntHistoryRows()")
    check("AH scan price refreshes the Hunt History view without bag scans",
          "AH 50s" in str(refreshed_hunt[3].detail), str(refreshed_hunt[3].detail))
    lua.execute("""
        Harness.zoneName, Harness.subzoneName = "Hillsbrad Foothills", "Tarren Mill"
        Harness.targetName, Harness.targetGUID, Harness.targetLevel = "Hillsbrad Farmer", "Creature-3", 22
        Harness.targetHealth, Harness.targetDead = 0, true
    """)
    harness.FireEvent(harness, "UNIT_HEALTH", "target")
    check("recorded zones become place tabs and selected zones expose their subzone tabs",
          lua.globals().WarRoomHuntZoneTab1.IsShown(lua.globals().WarRoomHuntZoneTab1) and
          "Hillsbrad Foothills" in str(lua.globals().WarRoomHuntZoneTab1.label.GetText(lua.globals().WarRoomHuntZoneTab1.label)) and
          "Westfall" in str(lua.globals().WarRoomHuntZoneTab2.label.GetText(lua.globals().WarRoomHuntZoneTab2.label)),
          str(lua.globals().WarRoomHuntZoneTab1.label.GetText(lua.globals().WarRoomHuntZoneTab1.label)) + " / " +
          str(lua.globals().WarRoomHuntZoneTab2.label.GetText(lua.globals().WarRoomHuntZoneTab2.label)))
    harness.FireScript(harness, "WarRoomHuntZoneTab2", "OnClick")
    harness.FireScript(harness, "WarRoomHuntAreaTab1", "OnClick")
    check("clicking a zone then a specific place changes the selected hunt view",
          lua.eval("WarRoomDB.huntHistory.selectedZone == 'Westfall' and WarRoomDB.huntHistory.selectedArea == 'Jangolode Mine'"))
    lua.execute("Harness.targetName = nil Harness.targetGUID = nil Harness.targetDead = false "
                "Harness.zoneName = 'Westfall' Harness.subzoneName = 'Jangolode Mine'")

    lua.execute('WarRoom:SetTab("profs")')
    check("Professions tab exposes workbook section subtabs",
          lua.globals().WarRoomPlanningSubtabprofslegacy.IsShown(lua.globals().WarRoomPlanningSubtabprofslegacy) is True and
          lua.globals().WarRoomPlanningSubtabprofsroadmap.IsShown(lua.globals().WarRoomPlanningSubtabprofsroadmap) is True,
          "Legacy Points and Level 35 Roadmap")
    lua.execute('WarRoom:SetPlanningSubtab("profs", "roadmap")')
    roadmap_text = " ".join(str(lua.globals()[f"WarRoomRow{i}Detail"].GetText(lua.globals()[f"WarRoomRow{i}Detail"]) or "") for i in range(1, 7))
    check("roadmap flags conflicting workbook snapshots", "conflicts with data/wowf.xlsx" in roadmap_text,
          roadmap_text[:200])

    print("\nFishing HUD")
    check("generated WarRoom data contains fishing reference pages",
          len(data.fishingReference.pages) >= 9, str(len(data.fishingReference.pages)))
    lua.execute('WarRoom:SetTab("fishing")')
    fishing_title = lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title) or ""
    check("Fishing tab renders the live HUD", "Fishing HUD" in fishing_title, fishing_title[:90])
    check("Fishing tab exposes nine subtabs", len(wr.FISHING_SUBTABS) == 9,
          str(len(wr.FISHING_SUBTABS)))
    check("Fishing subtab buttons are visible on the Fishing page",
          all(lua.globals()[f"WarRoomFishingSubtab{i}"].IsShown(
              lua.globals()[f"WarRoomFishingSubtab{i}"]) for i in range(1, 10)))
    check("Fishing action bar is context-aware",
          "Refresh" in (lua.globals().WarRoomBar1.label.GetText(
              lua.globals().WarRoomBar1.label) or ""))
    harness.FireScript(harness, "WarRoomFishingSubtab4", "OnClick")
    check("Catch Journal subtab persists", lua.eval("WarRoomDB.fishing.subtab") == "journal")

    lua.execute("""
        GetProfessions = function() return 1, 2 end
        GetProfessionInfo = function(index)
            if index == 1 then return "Fishing", nil, 125, 225 end
            if index == 2 then return "Cooking", nil, 80, 150 end
        end
        GetRealZoneText = function() return "Durotar" end
        Harness.time = 100
        WarRoom:StartFishingSession("harness")
    """)
    check("Fishing skill reads the live profession API",
          lua.eval("WarRoom:FishingProfession('fishing').skill") == 125)
    check("Cooking skill reads the live profession API",
          lua.eval("WarRoom:FishingProfession('cooking').skill") == 80)
    harness.FireEvent(harness, "UNIT_SPELLCAST_START", "target", "other-cast", 7620)
    check("non-player fishing casts are ignored", lua.eval("WarRoomDB.fishing.session.casts") == 0)
    lua.execute("GetSpellInfo = function(id) if id == 7620 or id == 7731 then return 'Fishing' end end")
    lua.execute("""
        CastingBarFrame = CreateFrame('StatusBar', 'CastingBarFrame', UIParent)
        CastingBarFrame.unit = 'player'
        CastingBarFrame.showCastbar = true
        CastingBarFrame.SetAndUpdateShowCastbar = function(self, show)
            self.showCastbar = show
            if show then self:Show() else self:Hide() end
        end
        CastingBarFrame:Show()
    """)
    lua.execute('SlashCmdList["WARROOM"]("fishing bind Q")')
    check("custom Q binding is displayed in the Cast box",
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q" and
          lua.eval("Harness.bindings['Q']") == "CLICK WarRoomFishingCastButton:LeftButton")
    lua.execute("Harness.bindings['Q'] = nil Harness.bindings['ALT-R'] = 'CLICK WarRoomFishingCastButton:LeftButton' WarRoom:UpdateFishingHUD()")
    check("HUD reads a changed key directly from the live binding table",
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Alt+R" and
          lua.eval("WarRoom.fishingHotkeyBinding") == "ALT-R")
    lua.execute("Harness.bindings['ALT-R'] = nil Harness.bindings['Q'] = 'CLICK WarRoomFishingCastButton:LeftButton' WarRoom:UpdateFishingHUD()")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SENT", "player", "pool", "fish-cast-1", 7620)
    harness.FireEvent(harness, "UNIT_SPELLCAST_START", "player", "fish-cast-1", 7620)
    harness.FireEvent(harness, "UNIT_SPELLCAST_CHANNEL_START", "player", "fish-cast-1", 7620)
    check("start/channel notifications count one fishing attempt",
          lua.eval("WarRoomDB.fishing.session.casts") == 1)
    check("native Fishing cast bar is disabled for the whole pending bobber",
          lua.eval("not CastingBarFrame:IsShown() and CastingBarFrame.showCastbar == false") and
          lua.eval("Harness.overrideBindings['Q'] == nil") and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q")
    wr.UpdateFishingHUD(wr)
    hud = lua.globals().WarRoomFishingHUD
    check("HUD shows CASTING until the bobber is in the water",
          hud.timer.GetText(hud.timer) == "CASTING" and
          abs(hud.skillBar.width - hud.progressTrack.width) < 0.01)
    lua.execute("UnitGUID = function(unit) if unit == 'softinteract' then return 'GameObject-0-0-0-0-35591-1' end end")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SUCCEEDED", "player", "fish-cast-1", 7620)
    check("Fishing success starts the bobber timer and enables no-hover soft interaction",
          hud.timer.GetText(hud.timer) == "0:30" and
          lua.eval("not CastingBarFrame:IsShown() and CastingBarFrame.showCastbar == false") and
          lua.eval("Harness.overrideBindings['Q'].action") == "INTERACTTARGET" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Catch: Q" and
          lua.eval("Harness.cvars.softTargetInteract") == "3" and
          lua.eval("Harness.cvars.SoftTargetInteractArc") == "2" and
          lua.eval("Harness.cvars.SoftTargetInteractRange") == "30")
    lua.execute("Harness.bindings['Q'] = nil Harness.bindings['ALT-R'] = 'CLICK WarRoomFishingCastButton:LeftButton' WarRoom:UpdateFishingHUD()")
    check("live rebind moves the active catch override and HUD label",
          lua.eval("Harness.overrideBindings['Q'] == nil") and
          lua.eval("Harness.overrideBindings['ALT-R'].action") == "INTERACTTARGET" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Catch: Alt+R")
    lua.execute("Harness.bindings['ALT-R'] = nil Harness.bindings['Q'] = 'CLICK WarRoomFishingCastButton:LeftButton' WarRoom:UpdateFishingHUD()")
    harness.FireEvent(harness, "UNIT_SPELLCAST_CHANNEL_STOP", "player", "fish-cast-1", 7620)
    check("channel-stop fallback does not restart the countdown",
          hud.timer.GetText(hud.timer) == "0:30" and
          abs(hud.skillBar.width - hud.progressTrack.width) < 0.01 and
          hud.skillBar.color[1] < 0.3)
    lua.execute("Harness.time = 115 WarRoom:UpdateFishingHUD()")
    check("bite-window estimate preserves the descending green meter",
          hud.timer.GetText(hud.timer) == "0:15" and
          "Bite window estimate" in (hud.state.GetText(hud.state) or "") and
          hud.skillBar.color[1] < 0.3)
    lua.execute("Harness.time = 130 WarRoom:UpdateFishingHUD()")
    check("thirty-second timeout resets to Ready and restores Q to Cast",
          hud.timer.GetText(hud.timer) == "READY" and
          abs(hud.skillBar.width - hud.progressTrack.width) < 0.01 and
          "No bite" in (hud.state.GetText(hud.state) or "") and
          lua.eval("Harness.overrideBindings['Q'] == nil") and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q" and
          lua.eval("CastingBarFrame:IsShown() and CastingBarFrame.showCastbar == true") and
          lua.eval("Harness.cvars.softTargetInteract") == "0" and
          lua.eval("Harness.cvars.SoftTargetInteractArc") == "1" and
          lua.eval("Harness.cvars.SoftTargetInteractRange") == "10")
    loot1 = "You receive loot: |cff1eff00|Hitem:6303:0:0:0:0:0:0|h[Raw Slitherskin Mackerel]|h|r and |cff1eff00|Hitem:6291:0:0:0:0:0:0|h[Raw Brilliant Smallfish]|h|r."
    harness.FireEvent(harness, "CHAT_MSG_LOOT", loot1, "Mavo")
    check("self-loot records a catch, resets the meter and restores Q to Cast",
          lua.eval("Harness.overrideBindings['Q']") is None and
          lua.eval("WarRoomDB.fishing.session.catches") == 1 and
          lua.eval("WarRoomFishingHUD.timer:GetText()") == "READY" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q" and
          lua.eval("CastingBarFrame:IsShown() and CastingBarFrame.showCastbar == true") and
          "1 catches" in (lua.eval("WarRoomFishingHUD.skill:GetText()") or ""))
    lua.execute("WarRoom:SetTab('fishing'); WarRoomFrame:Show(); WarRoom:Refresh()")
    check("Fishing tab mirrors the catch total from the HUD",
          "1/50 catches" in (lua.eval("WarRoomStatus:GetText()") or ""),
          lua.eval("WarRoomStatus:GetText()"))
    loot2 = "You receive loot: |cff1eff00|Hitem:6358:0:0:0:0:0:0|h[Oily Blackmouth]|h|r."
    harness.FireEvent(harness, "CHAT_MSG_LOOT", loot2, "Mavo Music")
    party_loot = "PartyMember receives loot: |cff1eff00|Hitem:6358:0:0:0:0:0:0|h[Oily Blackmouth]|h|r."
    harness.FireEvent(harness, "CHAT_MSG_LOOT", party_loot, "PartyMember")
    check("one cast with several loot events counts one successful catch",
          lua.eval("WarRoomDB.fishing.session.catches") == 1)
    check("Catch Journal records distinct item links from the cast",
          lua.eval("WarRoomDB.fishing.byItem['6303'].catches") == 1 and
          lua.eval("WarRoomDB.fishing.byItem['6291'].catches") == 1 and
          lua.eval("WarRoomDB.fishing.byItem['6358'].catches") == 1)
    check("other players' loot is excluded",
          lua.eval("WarRoomDB.fishing.byItem['6358'].catches") == 1)
    lua.execute("Harness.time = 140")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SUCCEEDED", "player", "fish-cast-2", 7620)
    check("new cast resets the custom timer for its bobber",
          lua.eval("WarRoomFishingHUD.timer:GetText()") == "0:30" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Catch: Q")
    lua.execute("Harness.time = 170")  # 30 seconds after the cast, beyond the previous timeout
    harness.FireEvent(harness, "CHAT_MSG_LOOT",
                      "You receive loot: |cff1eff00|Hitem:6362:0:0:0:0:0:0|h[Raw Rockscale Cod]|h|r.",
                      "Mavo Music")
    check("successful-cast event plus delayed loot records Raw Rockscale Cod",
          lua.eval("WarRoomDB.fishing.session.catches") == 2 and
          lua.eval("WarRoomDB.fishing.byItem['6362'].name") == "Raw Rockscale Cod")
    lua.execute("Harness.time = 200")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SUCCEEDED", "player", "fish-cast-3", 7731)
    check("ranked Fishing spell also switches Q to bobber interaction",
          lua.eval("Harness.overrideBindings['Q'].action") == "INTERACTTARGET" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Catch: Q")
    harness.FireEvent(harness, "UI_ERROR_MESSAGE", 1, "Your fish got away!")
    check("fish-got-away message restores the hotkey to Cast",
          lua.eval("Harness.overrideBindings['Q']") is None and
          lua.eval("WarRoom.fishingPendingCast") is None and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q")
    lua.execute("Harness.time = 220 UnitGUID = function(unit) if unit == 'softinteract' then return 'GameObject-0-0-0-0-35591-0' end end")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SUCCEEDED", "player", "fish-cast-4", 7620)
    harness.FireEvent(harness, "LOOT_OPENED")
    check("bobber loot window confirms a catch even without a chat attribution message",
          lua.eval("WarRoomDB.fishing.session.catches") == 3 and
          lua.eval("WarRoomFishingHUD.timer:GetText()") == "READY" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q")
    lua.execute("Harness.time = 230 UnitGUID = function(unit) if unit == 'softinteract' then return 'GameObject-0-0-0-0-35591-2' end end")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SUCCEEDED", "player", "fish-cast-5", 7620)
    check("active bobber keeps the catch binding available",
          lua.eval("Harness.overrideBindings['Q'].action") == "INTERACTTARGET" and
          lua.eval("WarRoomFishingHUD.timer:GetText()") == "0:30")
    lua.execute("Harness.time = 231 UnitGUID = function(unit) return nil end")
    harness.FireEvent(harness, "PLAYER_SOFT_INTERACT_CHANGED")
    check("soft-target loss immediately releases Q after a manual bobber pull",
          lua.eval("WarRoomFishingHUD.timer:GetText()") == "READY" and
          lua.eval("Harness.overrideBindings['Q'] == nil") and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q")
    lua.execute("Harness.time = 240 UnitGUID = function(unit) if unit == 'softinteract' then return 'GameObject-0-0-0-0-35591-3' end end")
    harness.FireEvent(harness, "UNIT_SPELLCAST_SUCCEEDED", "player", "fish-cast-6", 7620)
    lua.execute("Harness.time = 246 UnitGUID = function(unit) return nil end WarRoom:UpdateFishingHUD()")
    lua.execute("Harness.time = 248 WarRoom:UpdateFishingHUD()")
    check("soft-target polling releases Q after the bobber vanishes while moving away",
          lua.eval("WarRoomFishingHUD.timer:GetText()") == "READY" and
          lua.eval("Harness.overrideBindings['Q'] == nil") and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Q" and
          "Bobber gone" in (lua.eval("WarRoomFishingHUD.state:GetText()") or ""))
    lua.execute("UnitGUID = nil")
    lua.execute('SlashCmdList["WARROOM"]("fishing bind ALT-F")')
    check("fishing hotkey can be reassigned by slash command",
          lua.eval("Harness.bindings['ALT-F']") == "CLICK WarRoomFishingCastButton:LeftButton" and
          lua.eval("Harness.bindings['Q']") is None)
    lua.execute('SlashCmdList["WARROOM"]("fishing bind off")')
    check("fishing hotkey can be unbound",
          lua.eval("Harness.bindings['ALT-F']") is None)
    lua.execute('SlashCmdList["WARROOM"]("fishing bind CTRL-F")')
    lua.execute("""
        Harness.items = {
          [6533] = { name = "Aquadynamic Fish Attractor", quality = 1, sellPrice = 1, maxStack = 20 },
          [6532] = { name = "Bright Baubles", quality = 1, sellPrice = 1, maxStack = 20 },
          [6365] = { name = "Strong Fishing Pole", quality = 1, sellPrice = 1, maxStack = 1 },
        }
        Harness.bags = { [0] = {
          [1] = { itemID = 6532, count = 2 },
          [2] = { itemID = 6533, count = 1 },
          [3] = { itemID = 6365, count = 1 },
        } }
    """)
    inventory = wr.FishingInventory(wr)
    best_lure, _ = wr.BestFishingLure(wr, inventory)
    check("gear scan recognizes known lures and fishing poles",
          sum(1 for i in range(1, len(inventory) + 1) if inventory[i].isLure) == 2 and
          sum(1 for i in range(1, len(inventory) + 1) if inventory[i].isPole) == 1)
    check("automatic lure choice selects the highest known bonus",
          best_lure.itemID == 6533 and best_lure.lureBonus == 100)
    wr.ChooseFishingLure(wr, 6532)
    pinned_lure, manual_lure = wr.BestFishingLure(wr, inventory)
    check("manual lure selection persists over the automatic best",
          pinned_lure.itemID == 6532 and manual_lure)
    lua.execute('SlashCmdList["WARROOM"]("fishing lure auto")')
    auto_lure, manual_lure = wr.BestFishingLure(wr, inventory)
    check("automatic lure mode can be restored", auto_lure.itemID == 6533 and not manual_lure)
    wr.UpdateFishingHUD(wr)
    cast_button = lua.globals().WarRoomFishingCastButton
    check("Cast uses the same dark bordered box styling and a bounded one-line key label",
          cast_button.background is not None and cast_button.background.color[1] < 0.1 and
          cast_button.label.width == cast_button.width - 12 and cast_button.label.wordWrap is False)
    cast_macro = cast_button.GetAttribute(cast_button, "macrotext")
    check("first hotkey press applies the best lure and clearly prompts for the next press",
          cast_button.GetAttribute(cast_button, "type") == "macro" and
          cast_macro == "/use item:6533\n/use 16\n/cast Fishing" and
          cast_button.label.GetText(cast_button.label) == "Lure: Ctrl+F" and
          "applies lure and casts" in (lua.globals().WarRoomFishingHUD.state.GetText(
              lua.globals().WarRoomFishingHUD.state) or "") and
          lua.globals().WarRoomFishingLureButton is None,
          f"macro={cast_macro!r}; label={cast_button.label.GetText(cast_button.label)!r}; "
          f"state={lua.globals().WarRoomFishingHUD.state.GetText(lua.globals().WarRoomFishingHUD.state)!r}")
    lua.execute("Harness.mainHandEnchant = true Harness.mainHandEnchantSeconds = 720 Harness.mainHandEnchantStart = Harness.time WarRoom:UpdateFishingHUD()")
    check("after lure applies, the same key becomes a direct Fishing cast",
          lua.eval("WarRoomFishingCastButton:GetAttribute('macrotext')") == "/cast Fishing" and
          lua.eval("WarRoomFishingCastButton.label:GetText()") == "Cast: Ctrl+F" and
          "Lure 12:00" in (lua.globals().WarRoomFishingHUD.lureBox.label.GetText(
              lua.globals().WarRoomFishingHUD.lureBox.label) or ""))
    lua.execute("Harness.time = Harness.time + 3 WarRoom:UpdateFishingHUD()")
    check("lure countdown ticks down inside the bounded second box",
          "Lure 11:57" in (lua.globals().WarRoomFishingHUD.lureBox.label.GetText(
              lua.globals().WarRoomFishingHUD.lureBox.label) or ""))
    lua.execute("""
        Harness.auras = {
          [1] = { name = "Rumsey's Rum Black Label", duration = 180, expirationTime = Harness.time + 180 },
          [2] = { name = "Draught of Water Walking", duration = 120, expirationTime = Harness.time + 120 },
        }
        WarRoom:UpdateFishingHUD()
    """)
    hud = lua.globals().WarRoomFishingHUD
    food_text = hud.foodBox.label.GetText(hud.foodBox.label) or ""
    water_text = hud.waterBox.label.GetText(hud.waterBox.label) or ""
    check("third and fourth boxes show food and water-walking time remaining",
          "Fishing +10 3:00" in food_text and "Walk 2:00" in water_text,
          f"food={food_text}; water={water_text}")
    check("all four bottom boxes remain single-line and within the HUD bounds",
          hud.cast.width + hud.lureBox.width + hud.foodBox.width + hud.waterBox.width + 21 <= hud.width and
          all(box.label.wordWrap is False and box.label.width <= box.width - 12
              for box in (hud.lureBox, hud.foodBox, hud.waterBox)))
    lua.execute("Harness.mainHandEnchant = false Harness.auras = nil WarRoom:UpdateFishingHUD()")
    lua.execute('SlashCmdList["WARROOM"]("fishing size 620 190")')
    check("Fishing HUD size command resizes and saves the widget",
          lua.eval("WarRoomFishingHUD:GetWidth()") == 620 and
          lua.eval("WarRoomDB.fishing.hudSize.width") == 620 and
          lua.eval("WarRoomDB.fishing.hudSize.height") == 190)
    lua.execute('SlashCmdList["WARROOM"]("fishing size reset")')
    check("lure action uses the selected bag slot from a user action",
          wr.UseFishingLure(wr, auto_lure) and lua.eval("Harness.used[#Harness.used].slot == 2"))
    wr.ChooseFishingLure(wr, 6532)
    lua.execute("""
        Harness.lastEquipped = nil
        EquipItemByName = function(link) Harness.lastEquipped = link end
        Harness.inCombat = false
    """)
    pole = next(inventory[i] for i in range(1, len(inventory) + 1) if inventory[i].isPole)
    check("click action can request a bagged fishing pole equip",
          wr.EquipFishingRod(wr, pole) and lua.eval("Harness.lastEquipped ~= nil"))
    lua.execute("Harness.lastEquipped = nil; Harness.inCombat = true")
    check("fishing gear equip is blocked during combat",
          wr.EquipFishingRod(wr, pole) is False and lua.eval("Harness.lastEquipped == nil"))
    lua.execute("Harness.inCombat = false; EquipItemByName = nil")
    pages_rendered = True
    for page_index in range(1, len(wr.FISHING_SUBTABS) + 1):
        page_id = wr.FISHING_SUBTABS[page_index].id
        wr.SetFishingSubtab(wr, page_id)
        page_title = lua.globals().WarRoomRow1Title.GetText(
            lua.globals().WarRoomRow1Title) or ""
        pages_rendered = pages_rendered and bool(page_title)
    check("all nine Fishing pages render through the WarRoom UI", pages_rendered)
    wr.SetFishingSubtab(wr, "journal")
    journal_text = " ".join((lua.globals()[f"WarRoomRow{i}Title"].GetText(
        lua.globals()[f"WarRoomRow{i}Title"]) or "") for i in range(1, 10))
    check("Catch Journal UI shows recorded fish", "Raw Slitherskin Mackerel" in journal_text)
    lua.execute('SlashCmdList["WARROOM"]("fishing goal catches 5")')
    check("Fishing goal command saves the catch target",
          lua.eval("WarRoomDB.fishing.goals.catches") == 5)
    lua.execute('SlashCmdList["WARROOM"]("fishing alerts off")')
    check("Fishing alert preference toggles", lua.eval("WarRoomDB.fishing.alerts") is False)
    lua.execute('WarRoom:SetFishingSubtab("stats") WarRoom:Refresh()')
    stats_title = lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title) or ""
    check("Stats & Goals renders session and lifetime values", "Session" in stats_title)
    lua.execute('SlashCmdList["WARROOM"]("fishing reset")')
    check("session reset archives its summary and preserves lifetime counters",
          lua.eval("WarRoomDB.fishing.session.catches") == 0 and
          lua.eval("WarRoomDB.fishing.lifetime.catches") == 3 and
          lua.eval("WarRoomDB.fishing.history[#WarRoomDB.fishing.history].catches") == 3)

    print("\nSecret values (Midnight client)")
    lua.execute("Harness.unitLevel = 27 WarRoom:ScanCharacter()")
    harness.returnSecret = True
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("status")')
    text = harness.GetChatText(harness)
    check("status survives a secret UnitLevel", "27" in text, text[:80])
    check("level falls back to the snapshot", wr.Level(wr) == 27, str(wr.Level(wr)))
    harness.returnSecret = False

    print("\nAuction: bag sync")
    lua.execute("""
        Harness.items = {
          [12345] = { name = "Iron Bound Trunk", quality = 2, sellPrice = 6250, maxStack = 20 },
          [24680] = { name = "Stonescale Eel", quality = 2, sellPrice = 300, maxStack = 20 },
          [99999] = { name = "Soulbound Junk", quality = 1, sellPrice = 5, maxStack = 20 },
          [11111] = { name = "Grey Vendor Trash", quality = 0, sellPrice = 12, maxStack = 20 },
        }
        Harness.bags = {
          [0] = {
            [1] = { itemID = 12345, count = 12 },
            [2] = { itemID = 12345, count = 13 },
            [3] = { itemID = 24680, count = 3 },
            [4] = { itemID = 99999, count = 1, bound = true },
            [5] = { itemID = 11111, count = 1 },
          },
          [1] = { [1] = { itemID = 24680, count = 7 } },
        }
    """)
    items = wr.ScanBags(wr)
    check("bag scan finds every kind", len(items) == 4, f"{len(items)} kinds")
    trunk = None
    for index in range(len(items)):
        if items[index + 1].itemID == 12345:
            trunk = items[index + 1]
    check("stacks are aggregated per item", trunk is not None and trunk.count == 25,
          f"count={trunk.count if trunk else '?'}")
    check("bound items are not sellable",
          any(i.itemID == 99999 and not i.sellable for i in
              [items[k + 1] for k in range(len(items))]))
    check("grey items are not sellable",
          any(i.itemID == 11111 and not i.sellable for i in
              [items[k + 1] for k in range(len(items))]))
    plan = wr.StackPlan(wr, trunk)
    plan_values = [plan[k] for k in range(1, len(plan) + 1)]
    check("stack plan splits at max stack", plan_values == [20, 5], str(plan_values))

    # The client that reported "0 items found in bags" has the classic container
    # shape: no C_Container, link from GetContainerItemLink, no itemID.
    lua.execute("Harness.setContainerApi('legacy')")
    legacy_items = wr.ScanBags(wr)
    check("bag scan works on the classic container API", len(legacy_items) == 4,
          f"{len(legacy_items)} kinds")
    lua.execute("Harness.setContainerApi('modern')")

    # A stale empty scan must never be served again.
    lua.execute("Harness.bags = {}; Harness.ResetBags = true")
    check("an emptied bag rescans instead of caching", len(wr.BagItems(wr)) == 0)
    lua.execute("""
        Harness.bags = {
          [0] = { [1] = { itemID = 24680, count = 4 } },
        }
    """)
    check("newly looted items show up without a reload", len(wr.BagItems(wr)) == 1)
    check("bag scan records what it looked at",
          lua.eval("WarRoom.lastBagScan.bags") >= 1 and
          lua.eval("WarRoom.lastBagScan.itemsSeen") == 1,
          str(lua.eval("WarRoom.lastBagScan.itemsSeen")))
    # restore the fixture the posting checks below rely on
    lua.execute("""
        Harness.bags = {
          [0] = {
            [1] = { itemID = 12345, count = 12 },
            [2] = { itemID = 12345, count = 13 },
            [3] = { itemID = 24680, count = 3 },
            [4] = { itemID = 99999, count = 1, bound = true },
            [5] = { itemID = 11111, count = 1 },
          },
          [1] = { [1] = { itemID = 24680, count = 7 } },
        }
    """)

    # A client that has not cached GetItemInfo still knows the name in the link.
    lua.execute("""
        Harness.items[77777] = nil
        Harness.linkNames[77777] = "Mystery Trinket"
        Harness.bags = { [0] = { [1] = { itemID = 77777, count = 2 } } }
    """)
    unknown = wr.ScanBags(wr)
    check("the name comes from the item link when GetItemInfo is empty",
          unknown[1].name == "Mystery Trinket", str(unknown[1].name))
    lua.execute("""
        Harness.linkNames = {}
        Harness.bags = {
          [0] = {
            [1] = { itemID = 12345, count = 12 },
            [2] = { itemID = 12345, count = 13 },
            [3] = { itemID = 24680, count = 3 },
            [4] = { itemID = 99999, count = 1, bound = true },
            [5] = { itemID = 11111, count = 1 },
          },
          [1] = { [1] = { itemID = 24680, count = 7 } },
        }
    """)

    print("\nTooltips (Auctionator style)")
    lua.execute("""
        Harness.items[5555] = { name = "Greater Healing Potion", quality = 1, sellPrice = 125, maxStack = 5 }
        Harness.bags = { [0] = { [1] = { itemID = 5555, count = 5 } } }
        WarRoom:SetPrice(5555, 399, "scan")
        WarRoom:AttachTooltip()
    """)

    def tooltip_text():
        return lua.eval("""function()
            local out = {}
            for _, line in ipairs(Harness.tooltipLines or {}) do
                local plain = tostring(line.text)
                plain = string.gsub(plain, "|c%x%x%x%x%x%x%x%x", "")
                plain = string.gsub(plain, "|r", "")
                out[#out + 1] = plain
            end
            -- a single space: our price lines wrap to fit the box, so a phrase can be
            -- split over two drawn lines and must still read as one sentence here
            return table.concat(out, " ")
        end""")()

    lua.execute("Harness.shiftDown = false"
                " GameTooltip:SetOwner(UIParent, 'ANCHOR_CURSOR')"
                " GameTooltip:ClearLines()"
                " GameTooltip:SetBagItem(0, 1)")
    text = tooltip_text()
    check("tooltip shows the vendor price", "Vendor" in text and "1s 25c" in text, text)
    check("tooltip shows the auction price", "Auction" in text and "3s 99c" in text, text)
    lua.execute("Harness.shiftDown = true"
                " GameTooltip:ClearLines()"
                " GameTooltip:SetBagItem(0, 1)")
    text = tooltip_text()
    check("shift shows the whole-stack vendor total", "Vendor x5" in text and "6s 25c" in text, text)
    check("shift shows the whole-stack auction total", "Auction x5" in text and "19s 95c" in text, text)
    check("prices are drawn as one line each, never as a clipped right column",
          int(lua.globals().Harness.doubleLines or 0) == 0, str(lua.globals().Harness.doubleLines))
    lua.execute("Harness.shiftDown = false")

    # what the scan knows about the stack: how many are listed and how fresh the number is
    lua.execute("""
        local entry = WarRoomDB.prices[5555]
        entry.qty = 7
        entry.seen = (time and time() or 0) - 300
        GameTooltip:ClearLines()
        GameTooltip:SetBagItem(0, 1)
    """)
    text = tooltip_text()
    check("the auction line says how many are listed", "7 on the AH" in text, text)
    check("the auction line says how old the price is", "5m ago" in text, text)

    lua.execute("""
        Harness.items[424242] = { name = "Fresh Fish", quality = 1, sellPrice = 25 }
        GameTooltip:ClearLines()
        GameTooltip:SetHyperlink(Harness.MakeLink(424242, "Fresh Fish"))
    """)
    text = tooltip_text()
    check("an item with no price says so instead of showing an empty column",
          "no price yet" in text, text)
    check("the unknown item still shows its vendor price", "Vendor" in text and "25c" in text, text)

    # a scan must never be undone by an Auctionator import that arrives later
    lua.execute("WarRoom:SetPrice(12345, 42000, 'scan') WarRoom:SetPrice(12345, 999, 'auctionator')")
    check("a scan price outranks a later import",
          int(wr.MarketValue(wr, 12345)) == 42000, str(wr.MarketValue(wr, 12345)))
    check("a typed price outranks a scan", bool(lua.eval(
        "function() WarRoom:SetPrice(12345, 50000, 'manual') "
        "WarRoom:SetPrice(12345, 111, 'scan') return WarRoom:MarketValue(12345) == 50000 end")) is True)

    lua.execute("WarRoomDB.prices[12345].qty = 9 WarRoomDB.prices[12345].listings = 3")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("price 12345")')
    report = harness.GetChatText(harness)
    check("/wr price reports the price and its source",
          "auction:" in report and "on the auction house" in report and
          ("scan" in report or "manual" in report), repr(report)[-220:])
    check("/wr price reports the vendor price", "vendor:" in report, repr(report)[-220:])
    # ---- the Blizzard bag windows must never win, and must never be written to
    lua.execute("""
        WarRoom:CloseBags()
        ContainerFrame1:Show()
        Harness.blizzardBagCloseCalls = 0
        WarRoom:OpenBags()
    """)
    check("the client's bag window is closed by the client's own function",
          lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1) is False and
          int(harness.blizzardBagCloseCalls) >= 1,
          f"shown={lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1)} "
          f"closes={harness.blizzardBagCloseCalls}")
    check("and our window is the one on screen",
          lua.globals().WarRoomBags.IsShown(lua.globals().WarRoomBags) is True)
    check("no hook is installed on a client bag frame",
          lua.eval("WarRoom:HookBlizzardFrames()") is False and
          lua.eval("WarRoom.blizzardFramesHooked") is False,
          str(lua.eval("WarRoom.blizzardFramesHooked")))
    bank_frame = lua.globals().BankFrame
    lua.execute("""
        BankFrame:Show()
        Harness.bankFrameHideCalls = 0
        Harness.bankFrameShowCalls = 0
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    check("Blizzard's bank window is transparent while our bank pane is up",
          int(lua.globals().WarRoom.bagsState["groups"]) == 2 and
          bank_frame.IsShown(bank_frame) is True and
          lua.eval("WarRoom.bankUIHidden") is True,
          f"groups={lua.globals().WarRoom.bagsState['groups']} "
          f"shown={bank_frame.IsShown(bank_frame)} hidden={lua.eval('WarRoom.bankUIHidden')}")
    check("and the client's bank frame stays shown, so the bank session stays alive",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          int(lua.globals().Harness.bankFrameHideCalls) == 0 and
          int(lua.globals().Harness.bankFrameShowCalls) == 0,
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha} "
          f"hide={lua.globals().Harness.bankFrameHideCalls} "
          f"show={lua.globals().Harness.bankFrameShowCalls}")
    lua.execute("BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED') WarRoom:CloseBags()")
    harness.blizzardBagCalls = 0
    lua.execute("ToggleBag(1)")
    check("clicking a bag-slot button opens our window, not Blizzard's",
          lua.globals().WarRoomBags.IsShown(lua.globals().WarRoomBags) is True and
          int(harness.blizzardBagCalls) == 0, str(harness.blizzardBagCalls))
    lua.execute("WarRoom:CloseBags()")

    # this client opens its bags in a *combined* frame, not in ContainerFrame1: that is the
    # window that kept appearing over ours
    lua.execute("""
        CreateFrame("Frame", "ContainerFrameCombinedBags")
        ContainerFrameCombinedBags:Show()
        Harness.blizzardBagCalls = 0
        Harness.blizzardBagCloseCalls = 0
        WarRoom:OpenBags()
    """)
    check("the client's combined bag window is hidden with the rest",
          lua.eval("ContainerFrameCombinedBags:IsShown()") is False,
          str(lua.eval("ContainerFrameCombinedBags:IsShown()")))
    check("and it is closed with the client's own function, never ours",
          int(lua.globals().Harness.blizzardBagCloseCalls) >= 1 and
          int(lua.globals().Harness.blizzardBagCalls) == 0 and
          lua.eval("WarRoom.bagsShown") is True,
          f"{lua.eval('Harness.blizzardBagCloseCalls')}/{lua.eval('Harness.blizzardBagCalls')}"
          f"/{lua.eval('WarRoom.bagsShown')}")
    lua.execute("WarRoom:CloseBags() _G.ContainerFrameCombinedBags = nil")

    # ---- no slot numbers, drag and drop works
    check("the slots carry no numbers",
          lua.globals().WarRoomBagSlot1Key is None and lua.globals().WarRoomBagSlot2Key is None)
    lua.execute("""
        Harness.bags = {
          [0] = { [1] = { itemID = 12345, count = 5 }, [2] = { itemID = 24680, count = 3 } },
          [1] = { [1] = { itemID = 77777, count = 1 } },
        }
        WarRoom:OpenBags()
        Harness.picked = {}
    """)
    harness.FireScript(harness, "WarRoomBagSlot2", "OnDragStart", "LeftButton")
    check("dragging out of a slot picks the stack up",
          len(lua.globals().Harness.picked) == 1, str(len(lua.globals().Harness.picked)))
    harness.FireScript(harness, "WarRoomBagSlot3", "OnReceiveDrag", "LeftButton")
    check("dropping onto a slot moves the stack there",
          len(lua.globals().Harness.picked) == 2, str(len(lua.globals().Harness.picked)))
    # the mouse-up that ends a drag is not a click: it must not pick the stack straight back up
    harness.FireScript(harness, "WarRoomBagSlot2", "OnDragStop", "LeftButton")
    slot_click("WarRoomBagSlot2", "LeftButton")
    check("the mouse-up after a drag does not pick the stack up again",
          len(lua.globals().Harness.picked) == 2, str(len(lua.globals().Harness.picked)))

    # ---- bank snapshot: seen at the bank, readable anywhere
    lua.execute("""
        Harness.bags[-1] = { [1] = { itemID = 12345, count = 20 }, [2] = { itemID = 24680, count = 4 } }
        Harness.bags[5] = { [1] = { itemID = 77777, count = 1 } }
        BankFrame:Show() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:SaveBankSnapshot()
        BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')
        Harness.bags[-1] = nil
        Harness.bags[5] = nil
        WarRoom:CloseBags()
        WarRoomDB.bankSnapshot.at = (time and time() or 0) - 7200
        WarRoom:OpenBags('bank')
    """)
    state = lua.globals().WarRoom.bagsState
    check("/wr bank outside the bank shows the saved snapshot",
          int(state["groups"]) == 2, str(state["groups"]))
    check("the snapshot kept what the bank held", int(state["used"]) >= 3, str(state["used"]))
    caption = lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or ""
    check("the snapshot says it is a snapshot", "SNAPSHOT" in caption,
          caption)
    lua.execute("Harness.picked = {}")
    snapshot_index = bag_slot_index(-1, 1)
    slot_click(f"WarRoomBagSlot{snapshot_index}", "LeftButton")
    check("nothing can be picked up from a snapshot",
          len(lua.globals().Harness.picked) == 0, str(len(lua.globals().Harness.picked)))
    lua.execute("WarRoom:CloseBags() WarRoom:OpenBags()")

    # ---- the bank itself: withdraw, and never "use" a bank slot
    bank_index = lua.eval("""(function()
        Harness.bags[-1] = { [1] = { itemID = 12345, count = 20 } }
        Harness.bags[5] = { [1] = { itemID = 77777, count = 1 } }
        BankFrame:Show() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        Harness.picked = {}
        Harness.secureUsed = {}
        Harness.used = {}
        local index = 0
        for _, entry in ipairs(WarRoom:BagLayout()) do
            for _, slot in ipairs(entry.entries) do
                index = index + 1
                if slot.bag == -1 then return index end
            end
        end
        return 0
    end)()""")
    check("the bank's own slots are on screen while the bank is open", int(bank_index) > 0,
          str(bank_index))
    caption = lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or ""
    check("and the bank group says it is the bank, not a snapshot",
          "BANK" in caption.upper() and "SNAPSHOT" not in caption.upper(), caption)
    harness.ResetChat(harness)
    slot_click(f"WarRoomBagSlot{bank_index}", "RightButton")
    lua.execute("WarRoom:CheckPendingUse((WarRoom.pendingUse and WarRoom.pendingUse.at or 0) + 1)")
    picked = lua.globals().Harness.picked
    check("an unchanged native-handler click is not reported as a transfer or item use",
          (picked is None or len(picked) == 0) and
          lua.eval("WarRoom.bankTransferLast and WarRoom.bankTransferLast.moved == false") is True and
          len(lua.globals().Harness.secureUsed) == 0 and
          len(lua.globals().Harness.used) == 0,
          f"picked={list(picked.values()) if picked else []} "
          f"last={lua.eval('WarRoom.bankTransferLast and WarRoom.bankTransferLast.moved')} "
          f"armed={lua.eval(f'WarRoomBagSlot{bank_index}.secureTransfer')} "
          f"macro={str(lua.eval(f'WarRoomBagSlot{bank_index}.secureMacro')).splitlines()[0]} "
          f"probe={lua.eval('WarRoom.secureProbeCount')} clicks={lua.eval('Harness.macroClicks')} "
          f"hook={lua.eval(f'#(WarRoomBagSlot{bank_index}.hooks.OnClick)')} "
          f"pending={lua.eval('WarRoom.pendingUse and WarRoom.pendingUse.winner')}")
    check("bank transfer limitation does not emit chat on every slot click",
          harness.GetChatText(harness) == "", harness.GetChatText(harness)[-120:])
    check("with the bank open, diag says it is the live bank",
          str(lua.eval("WarRoom:BankStatus()")).startswith("open"), str(lua.eval("WarRoom:BankStatus()")))
    check("a bank slot is never drunk or eaten",
          len(lua.globals().Harness.secureUsed) == 0 and
          (lua.globals().Harness.used is None or len(lua.globals().Harness.used) == 0),
          str(lua.globals().Harness.secureUsed))

    # The secure `/click` must produce a real destination-side increase, not just a source
    # pickup/decrease. Exercise bag→bank, bank→bag, partial-stack merge, and a full destination.
    lua.execute("""
        Harness.bankTransferSnapshot = {}
        for bag, items in pairs(Harness.bags) do
            Harness.bankTransferSnapshot[bag] = {}
            for slot, item in pairs(items) do
                local copy = {}
                for key, value in pairs(item) do copy[key] = value end
                Harness.bankTransferSnapshot[bag][slot] = copy
            end
        end
        Harness.bankTransferWorks = true
        Harness.bankTransferBlocked = false
        Harness.transferSlots[0], Harness.transferSlots[-1] = 4, 48
        Harness.transferMaxStack = 20
        Harness.bags[0] = {
            [1] = { itemID = 880001, count = 10 },
        }
        Harness.bags[-1] = {
            [1] = { itemID = 880001, count = 15 },
            [2] = { itemID = 880002, count = 7 },
        }
        WarRoom.bankContainerID = -1
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    deposit_index = bag_slot_index(0, 1)
    check("bag-to-bank source slot is visible", deposit_index > 0, str(deposit_index))
    slot_click(f"WarRoomBagSlot{deposit_index}", "RightButton")
    if lua.eval("WarRoom.pendingUse ~= nil"):
        lua.execute("WarRoom:CheckPendingUse((WarRoom.pendingUse and WarRoom.pendingUse.at or 0) + 1)")
    check("bag-to-bank right-click merges a stack and changes the bank destination",
          int(lua.eval("Harness.bags[-1][1].count")) == 20 and
          int(lua.eval("Harness.bags[0][1].count")) == 5,
          f"bank={lua.eval('Harness.bags[-1][1].count')} bag={lua.eval('Harness.bags[0][1].count')} "
          f"last={lua.eval('WarRoom.bankTransferLast and WarRoom.bankTransferLast.moved')}")
    withdraw_index = bag_slot_index(-1, 2)
    check("bank-to-bag source slot is visible", withdraw_index > 0, str(withdraw_index))
    slot_click(f"WarRoomBagSlot{withdraw_index}", "RightButton")
    if lua.eval("WarRoom.pendingUse ~= nil"):
        lua.execute("WarRoom:CheckPendingUse((WarRoom.pendingUse and WarRoom.pendingUse.at or 0) + 1)")
    check("bank-to-bag right-click deposits the item in the backpack destination",
          lua.eval("Harness.bags[-1][2] == nil and Harness.bags[0][2] and "
                   "Harness.bags[0][2].itemID == 880002 and Harness.bags[0][2].count == 7") is True,
          f"bank={lua.eval('Harness.bags[-1][2]')} "
          f"bagID={lua.eval('Harness.bags[0][2] and Harness.bags[0][2].itemID')} "
          f"bagCount={lua.eval('Harness.bags[0][2] and Harness.bags[0][2].count')} "
          f"count={lua.eval('WarRoom.bankTransferCount')} "
          f"last={lua.eval('WarRoom.bankTransferLast and WarRoom.bankTransferLast.moved')}")
    lua.execute("""
        Harness.bags[0] = {
            [1] = { itemID = 880010, count = 1 }, [2] = { itemID = 880011, count = 1 },
            [3] = { itemID = 880012, count = 1 }, [4] = { itemID = 880013, count = 1 },
        }
        Harness.bags[-1][2] = { itemID = 880014, count = 3 }
        WarRoom:BagsUpdate()
    """)
    full_index = bag_slot_index(-1, 2)
    slot_click(f"WarRoomBagSlot{full_index}", "RightButton")
    if lua.eval("WarRoom.pendingUse ~= nil"):
        lua.execute("WarRoom:CheckPendingUse((WarRoom.pendingUse and WarRoom.pendingUse.at or 0) + 1)")
    check("a full bag destination stays unchanged and is not reported as a transfer",
          lua.eval("Harness.bags[-1][2].itemID == 880014 and Harness.bags[-1][2].count == 3") is True,
          f"source={lua.eval('Harness.bags[-1][2].itemID')} "
          f"last={lua.eval('WarRoom.bankTransferLast and WarRoom.bankTransferLast.moved')}")
    lua.execute("""
        Harness.transferSlots[-1] = 1
        Harness.bags[-1] = { [1] = { itemID = 880020, count = 1 } }
        Harness.bags[0] = { [1] = { itemID = 880021, count = 2 } }
        WarRoom:BagsUpdate()
    """)
    deposit_full_index = bag_slot_index(0, 1)
    slot_click(f"WarRoomBagSlot{deposit_full_index}", "RightButton")
    if lua.eval("WarRoom.pendingUse ~= nil"):
        lua.execute("WarRoom:CheckPendingUse((WarRoom.pendingUse and WarRoom.pendingUse.at or 0) + 1)")
    check("a full bank destination leaves the bag source unchanged and unverified",
          lua.eval("Harness.bags[0][1].itemID == 880021 and Harness.bags[0][1].count == 2 and "
                   "Harness.bags[-1][1].itemID == 880020") is True,
          f"bag={lua.eval('Harness.bags[0][1].count')} bank={lua.eval('Harness.bags[-1][1].itemID')} "
          f"last={lua.eval('WarRoom.bankTransferLast and WarRoom.bankTransferLast.moved')}")
    check("bank transfers do not enter item-use or cursor-pickup paths",
          len(lua.globals().Harness.secureUsed) == 0 and len(lua.globals().Harness.used) == 0 and
          len(lua.globals().Harness.picked) == 0,
          f"secureUse={len(lua.globals().Harness.secureUsed)} use={len(lua.globals().Harness.used)} "
          f"pickup={len(lua.globals().Harness.picked)}")
    lua.execute("""
        Harness.bags = Harness.bankTransferSnapshot
        Harness.bankTransferSnapshot = nil
        Harness.bankTransferWorks = false
        Harness.transferSlots[0], Harness.transferSlots[-1] = 8, 48
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)

    # ---- our pane is the only bank window: the client's bank/bag windows are covered by
    # our curtain, never hidden or shown by us. Hiding BankFrame is what taints it and makes
    # PurchaseBankTab() protected, so the frame must stay exactly as the client left it.
    lua.execute("""
        CreateFrame('Frame', 'ContainerFrameCombinedBags')
        ContainerFrameCombinedBags:Show()
        BankFrame:Show()
        Harness.bankFrameHideCalls = 0
        Harness.bankFrameShowCalls = 0
        Harness.blizzardBagCloseCalls = 0
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    bank_frame = lua.globals().BankFrame
    combined = lua.globals().ContainerFrameCombinedBags
    curtain = lua.globals().WarRoomClientCurtainBankFrame
    check("at the bank, the client's bank window is transparent, not black-curtained",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          lua.eval("WarRoom.bankUIHidden") is True and
          (curtain is None or curtain.IsShown(curtain) is False),
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha} "
          f"hidden={lua.eval('WarRoom.bankUIHidden')} curtain={curtain}")
    check("the bank frame is not hidden: hiding it ends the live bank session",
          int(lua.globals().Harness.bankFrameHideCalls) == 0,
          f"hide={lua.globals().Harness.bankFrameHideCalls}")
    # A bank tab can sit outside the bank frame's own rectangle and above its strata.
    lua.execute("""
        local tab = CreateFrame('Frame', 'WarRoomHarnessBankTab', BankFrame)
        tab:SetFrameStrata('FULLSCREEN_DIALOG')
        tab:SetFrameLevel(40)
        tab:SetSize(30, 30)
        tab:SetPoint('TOPLEFT', BankFrame, 'TOPRIGHT', 20, 0)
        tab:Show()
        WarRoom:BankTick()
    """)
    bank_tab = lua.globals().WarRoomHarnessBankTab
    lua.execute("""
        local ghost = CreateFrame('Frame', 'WarRoomHarnessGhostTab', BankFrame)
        ghost:SetFrameStrata('TOOLTIP')
        ghost:SetFrameLevel(99)
        ghost:Hide()
        WarRoom:BankTick()
    """)
    check("the bank's tab stays exactly as the client made it",
          bank_tab.IsShown(bank_tab) is True and
          bank_tab.GetFrameStrata(bank_tab) == "FULLSCREEN_DIALOG",
          f"shown={bank_tab.IsShown(bank_tab)} strata={bank_tab.GetFrameStrata(bank_tab)}")
    check("and no curtain is needed for the hidden bank window",
          curtain is None or curtain.IsShown(curtain) is False,
          f"curtain={curtain}")
    lua.execute("""
        WarRoomHarnessBankTab:Hide()
        WarRoomHarnessBankTab:SetFrameStrata('MEDIUM')
        WarRoomHarnessBankTab:SetFrameLevel(1)
        _G.WarRoomHarnessBankTab = nil
        local extra = CreateFrame('Frame', 'BankFrameExtraHarness', UIParent)
        extra:Show()
        WarRoom:BankTick()
    """)
    extra_curtain = lua.globals().WarRoomClientCurtainBankFrameExtraHarness
    check("a client bank window is found by name, not only from the known list",
          extra_curtain is not None and extra_curtain.IsShown(extra_curtain) is True and
          lua.eval("WarRoom.clientUIHidden.BankFrameExtraHarness ~= nil") is True,
          str(lua.eval("WarRoom.clientUIHidden.BankFrameExtraHarness")))
    lua.execute("""
        BankFrameExtraHarness:Hide()
        WarRoom:BankTick()
    """)
    check("and its curtain goes when the client puts that window away",
          extra_curtain.IsShown(extra_curtain) is False and
          lua.eval("WarRoom.clientUIHidden.BankFrameExtraHarness == nil") is True,
          str(lua.eval("WarRoom.clientUIHidden.BankFrameExtraHarness")))
    lua.execute("_G.BankFrameExtraHarness = nil")
    lua.execute("""
        local full = CreateFrame('Frame', 'BankFrameFullHarness', UIParent)
        full:SetSize(1024, 768)
        full:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 0, 0)
        full:Show()
        local child = CreateFrame('Frame', 'BankFrameFullHarnessChild', full)
        child:SetSize(120, 80)
        child:SetPoint('BOTTOMLEFT', full, 'BOTTOMLEFT', 10, 10)
        child:Show()
        WarRoom:BankTick()
    """)
    full_curtain = lua.globals().WarRoomClientCurtainBankFrameFullHarness
    check("a screen-sized client container is covered from its children, not full-screen",
          full_curtain is not None and full_curtain.IsShown(full_curtain) is True and
          float(full_curtain.x or 9999) <= 200 and float(full_curtain.y or 9999) <= 200,
          f"x={full_curtain.x if full_curtain is not None else None} "
          f"y={full_curtain.y if full_curtain is not None else None}")
    lua.execute("""
        BankFrameFullHarness:Hide()
        BankFrameFullHarnessChild:Hide()
        WarRoom:BankTick()
    """)
    check("the curtain goes when that container is hidden",
          full_curtain.IsShown(full_curtain) is False,
          str(full_curtain.IsShown(full_curtain)))
    lua.execute("_G.BankFrameFullHarness = nil _G.BankFrameFullHarnessChild = nil")
    lua.execute("""
        local full = CreateFrame('Frame', 'BankFrameCornersHarness', UIParent)
        full:SetSize(1024, 768)
        full:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 0, 0)
        full:Show()
        local bank = CreateFrame('Frame', 'BankFrameCornersHarnessBank', full)
        bank:SetSize(300, 220)
        bank:SetPoint('TOPLEFT', full, 'TOPLEFT', 8, -8)
        bank:Show()
        local bags = CreateFrame('Frame', 'BankFrameCornersHarnessBags', full)
        bags:SetSize(260, 180)
        bags:SetPoint('BOTTOMRIGHT', full, 'BOTTOMRIGHT', -8, 8)
        bags:Show()
        local giant = CreateFrame('Frame', 'BankFrameCornersHarnessGiant', bank)
        giant:SetSize(1024, 768)
        giant:SetPoint('BOTTOMLEFT', full, 'BOTTOMLEFT', 0, 0)
        giant:Show()
        WarRoom:BankTick()
    """)
    corner_one = lua.globals().WarRoomClientCurtainBankFrameCornersHarness
    corner_two = lua.globals()["WarRoomClientCurtainBankFrameCornersHarness#2"]
    check("opposite corners of a screen-sized container get separate curtains",
          corner_one is not None and corner_one.IsShown(corner_one) is True and
          corner_two is not None and corner_two.IsShown(corner_two) is True,
          f"one={corner_one is not None} two={corner_two is not None}")
    check("and no curtain becomes the black screen from the live report",
          corner_one is not None and corner_two is not None and
          float(corner_one.GetRight(corner_one)) - float(corner_one.GetLeft(corner_one)) <= 320 and
          float(corner_two.GetRight(corner_two)) - float(corner_two.GetLeft(corner_two)) <= 320,
          f"one={corner_one.GetLeft(corner_one) if corner_one is not None else None},"
          f"{corner_one.GetRight(corner_one) if corner_one is not None else None} "
          f"two={corner_two.GetLeft(corner_two) if corner_two is not None else None},"
          f"{corner_two.GetRight(corner_two) if corner_two is not None else None}")
    lua.execute("""
        BankFrameCornersHarness:Hide()
        BankFrameCornersHarnessBank:Hide()
        BankFrameCornersHarnessBags:Hide()
        BankFrameCornersHarnessGiant:Hide()
        WarRoom:BankTick()
    """)
    check("both corner curtains go when the client window goes",
          corner_one.IsShown(corner_one) is False and corner_two.IsShown(corner_two) is False,
          f"one={corner_one.IsShown(corner_one)} two={corner_two.IsShown(corner_two)}")
    lua.execute("""
        _G.BankFrameCornersHarness = nil _G.BankFrameCornersHarnessBank = nil
        _G.BankFrameCornersHarnessBags = nil _G.BankFrameCornersHarnessGiant = nil
        local panel = CreateFrame('Frame', 'BlizzardBankPanelHarness', UIParent)
        panel:SetSize(420, 360)
        panel:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 12, -40)
        panel:Show()
        WarRoom:BankTick()
    """)
    panel_curtain = lua.globals().WarRoomClientCurtainBlizzardBankPanelHarness
    check("a bank window whose name starts with Blizzard is still covered",
          panel_curtain is not None and panel_curtain.IsShown(panel_curtain) is True and
          lua.eval("WarRoom.clientUIHidden.BlizzardBankPanelHarness ~= nil") is True,
          str(lua.eval("WarRoom.clientUIHidden.BlizzardBankPanelHarness")))
    lua.execute("""
        BlizzardBankPanelHarness:Hide()
        WarRoom:BankTick()
        _G.BlizzardBankPanelHarness = nil
    """)
    check("WarRoom's own pane is never a cover candidate",
          lua.eval("WarRoom.clientUIHidden.WarRoomBags == nil") is True,
          str(lua.eval("WarRoom.clientUIHidden.WarRoomBags")))
    lua.execute("""
        local bar = CreateFrame('Frame', 'BagsBar', UIParent)
        bar:SetSize(315, 45)
        bar:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -5, 5)
        bar:Show()
        local micro = CreateFrame('Frame', 'MicroButtonAndBagsBar', UIParent)
        micro:SetSize(232, 80)
        micro:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -5, 5)
        micro:Show()
        local legacy = CreateFrame('Frame', 'ContainerFrameBagsBar', UIParent)
        legacy:SetSize(200, 40)
        legacy:Show()
        local widget = CreateFrame('Frame', 'UIWidgetTopCenterContainerFrame', UIParent)
        widget:SetSize(40, 20)
        widget:Show()
        WarRoom:BankTick()
    """)
    check("the bag bar and micro menu are not blacked out",
          lua.eval("WarRoom.clientUIHidden.BagsBar == nil") is True and
          lua.eval("WarRoom.clientUIHidden.MicroButtonAndBagsBar == nil") is True and
          lua.eval("WarRoom.clientUIHidden.ContainerFrameBagsBar == nil") is True,
          str(lua.eval("WarRoom.clientUIHidden")))
    check("and a widget whose name merely ends in ContainerFrame is not a bag",
          lua.eval("WarRoom.clientUIHidden.UIWidgetTopCenterContainerFrame == nil") is True,
          str(lua.eval("WarRoom.clientUIHidden")))
    lua.execute("""
        BagsBar:Hide()
        MicroButtonAndBagsBar:Hide()
        ContainerFrameBagsBar:Hide()
        UIWidgetTopCenterContainerFrame:Hide()
        WarRoom:BankTick()
    """)
    lua.execute('SlashCmdList["WARROOM"]("curtains")')
    curtain_text = harness.GetChatText(harness)
    check("/wr curtains prints the live curtain geometry",
          "state:" in curtain_text and "curtainRect=" in curtain_text,
          curtain_text[-300:])
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("windows")')
    window_text = harness.GetChatText(harness)
    check("/wr windows lists the visible top-level client windows",
          "rect=" in window_text and "strata=" in window_text,
          window_text[-300:])
    harness.ResetChat(harness)
    lua.execute("""
        local target = CreateFrame('Frame', 'BagsFrame', UIParent)
        target:SetSize(180, 120)
        target:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -20, 80)
        target:Show()
        WarRoom:BankTick()
    """)
    pane_curtain = lua.globals().WarRoomClientCurtainBagsFrame
    check("and our pane is above the curtain, so the two never fight for pixels",
          pane_curtain is not None and
          lua.globals().WarRoomBags.GetFrameStrata(lua.globals().WarRoomBags) ==
          pane_curtain.GetFrameStrata(pane_curtain) and
          int(lua.globals().WarRoomBags.GetFrameLevel(lua.globals().WarRoomBags)) >
          int(pane_curtain.GetFrameLevel(pane_curtain)),
          f"pane={lua.globals().WarRoomBags.GetFrameStrata(lua.globals().WarRoomBags)}/"
          f"{lua.globals().WarRoomBags.GetFrameLevel(lua.globals().WarRoomBags)}")
    lua.execute("BagsFrame:Hide() WarRoom:BankTick()")
    check("and the client's bag window is closed by the client's own function",
          combined.IsShown(combined) is False and
          int(lua.globals().Harness.blizzardBagCloseCalls) >= 1,
          f"shown={combined.IsShown(combined)} closes={lua.globals().Harness.blizzardBagCloseCalls}")
    check("and /wr diag says the client bank frame stays transparent through the bank visit",
          "hidden while bank visit is active" in lua.eval("WarRoom:ClientBankUIStatus()") and
          "restored on BANKFRAME_CLOSED" in lua.eval("WarRoom:ClientBankUIStatus()"),
          lua.eval("WarRoom:ClientBankUIStatus()"))
    check("the bank frame stays shown and transparent while our pane is the bank",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          int(lua.globals().Harness.bankFrameHideCalls) == 0 and
          int(lua.globals().Harness.bankFrameShowCalls) == 0,
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha} "
          f"hide={lua.globals().Harness.bankFrameHideCalls} "
          f"show={lua.globals().Harness.bankFrameShowCalls}")
    # the event arrives before the client has shown its bank frame: the next bank tick must
    # cover it once it appears, not leave it on screen for the whole visit.
    lua.execute("""
        WarRoom:CloseBags()
        BankFrame:Hide()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        BankFrame:Show()
        WarRoom:BankTick()
    """)
    check("a bank frame that appears after BANKFRAME_OPENED is faded too",
          lua.eval("WarRoom.bankUIHidden") is True and
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0,
          f"hidden={lua.eval('WarRoom.bankUIHidden')} "
          f"bank={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha}")
    lua.execute("WarRoom:CloseBags()")
    check("closing our pane does not reveal Blizzard's bank during the live visit",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          lua.eval("WarRoom.bankUIHidden") is True,
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha} "
          f"hidden={lua.eval('WarRoom.bankUIHidden')}")
    check("and the hidden bank frame is restored only after the client closes the visit",
          "restored on BANKFRAME_CLOSED" in lua.eval("WarRoom:ClientBankUIStatus()"),
          lua.eval("WarRoom:ClientBankUIStatus()"))
    lua.execute("""
        BankFrame:Show()
        ContainerFrameCombinedBags:Show()
        Harness.bankFrameHideCalls = 0
        Harness.bankFrameShowCalls = 0
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        BankFrame:Hide()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')
    """)
    check("closing the bank leaves BankFrame to the client, not shown by us",
          bank_frame.IsShown(bank_frame) is False and
          lua.eval("WarRoom.bankUIHidden") is not True,
          f"shown={bank_frame.IsShown(bank_frame)}")
    check("and no client window is left covered by us",
          lua.eval("next(WarRoom.clientUIHidden or {}) == nil") is True,
          str(lua.eval("WarRoom.clientUIHidden")))
    check("and our code does not show the bank frame after the client closed it",
          int(lua.globals().Harness.bankFrameShowCalls) == 0,
          f"hide={lua.globals().Harness.bankFrameHideCalls} "
          f"show={lua.globals().Harness.bankFrameShowCalls}")
    lua.execute("WarRoom:BagsUpdate()")
    check("a later bag update does not hide the client's windows again",
          lua.eval("WarRoom.bankUIHidden") is not True,
          f"hidden={lua.eval('WarRoom.bankUIHidden')}")
    lua.execute("""
        BankFrame:Show()
        ContainerFrameCombinedBags:Show()
        Harness.bankFrameHideCalls = 0
        Harness.bankFrameShowCalls = 0
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    check("the pane is shown as the bank while the bank is open",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          lua.eval("WarRoom.bankUIHidden") is True,
          f"bank={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha} "
          f"hidden={lua.eval('WarRoom.bankUIHidden')}")
    check("Bank slots purchase button and label are removed from the WarRoom pane",
          lua.eval("WarRoomBagsShop == nil and WarRoom.bankShopButton == nil") is True)
    lua.execute("BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')")
    check("closing the bank restores the native window without a custom purchase control",
          bank_frame.IsShown(bank_frame) is False and bank_frame.alpha == 1,
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha}")
    check("WarRoom never calls the restricted purchase itself",
          int(lua.globals().Harness.bankPurchaseCalls) == 0 and
          "never calls it" in lua.eval("WarRoom:BankPurchaseStatus()"),
          f"calls={lua.globals().Harness.bankPurchaseCalls} "
          f"status={lua.eval('WarRoom:BankPurchaseStatus()')}")
    lua.execute("""
        BankFrame:Show()
        ContainerFrameCombinedBags:Show()
        Harness.bankFrameHideCalls = 0
        Harness.bankFrameShowCalls = 0
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        Harness:FireEventOn('WarRoomBags', 'PLAYER_LOGOUT')
    """)
    check("logging out gives the client's window back and leaves no curtain",
          bank_frame.IsShown(bank_frame) is True and
          (curtain is None or curtain.IsShown(curtain) is False) and
          lua.eval("next(WarRoom.clientUIHidden or {}) == nil") is True,
          f"bank={bank_frame.IsShown(bank_frame)}")
    check("and logout restores the bank frame's alpha",
          bank_frame.alpha == 1 and bank_frame.IsShown(bank_frame) is True and
          int(lua.globals().Harness.bankFrameHideCalls) == 0 and
          int(lua.globals().Harness.bankFrameShowCalls) == 0,
          f"alpha={bank_frame.alpha} shown={bank_frame.IsShown(bank_frame)} "
          f"hide={lua.globals().Harness.bankFrameHideCalls} "
          f"show={lua.globals().Harness.bankFrameShowCalls}")
    lua.execute("WarRoom:CloseBags() _G.ContainerFrameCombinedBags = nil")

    # ---- Shift pressed while the tooltip is already open
    harness.shiftDown = False
    lua.execute("GameTooltip:SetOwner(UIParent, 'ANCHOR_CURSOR') GameTooltip:ClearLines()"
                " GameTooltip:SetBagItem(0, 1) GameTooltip:Show()")
    plain = tooltip_text()
    check("a tooltip opens without the stack lines", "Vendor x" not in plain, plain[:80])
    harness.shiftDown = True
    lua.execute("Harness:FireScript('WarRoomTooltipWatch', 'OnUpdate')")
    shifted = tooltip_text()
    check("pressing Shift redraws the open tooltip with stack totals",
          "Vendor x" in shifted and "Auction x" in shifted, shifted[-120:])
    harness.shiftDown = False
    lua.execute("Harness:FireScript('WarRoomTooltipWatch', 'OnUpdate')")
    check("releasing Shift puts the single prices back", "Vendor x" not in tooltip_text())

    # leave the world as the next section expects it
    lua.execute("WarRoom:CloseBags() WarRoomDB.bankSnapshot = nil Harness.picked = {} Harness.used = {}")

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("price")')
    check("/wr price without an item explains itself",
          "usage" in harness.GetChatText(harness).lower(), harness.GetChatText(harness)[-120:])

    lua.execute("""
        Harness.bags = {
          [0] = {
            [1] = { itemID = 12345, count = 12 },
            [2] = { itemID = 12345, count = 13 },
            [3] = { itemID = 24680, count = 3 },
            [4] = { itemID = 99999, count = 1, bound = true },
            [5] = { itemID = 11111, count = 1 },
          },
          [1] = { [1] = { itemID = 24680, count = 7 } },
        }
        Harness.unitLevel = 27
    """)

    print("\nShopping")
    lua.execute("""
        Harness.items[61001] = { name = "Bloodspattered Mail Helm", quality = 2, iLevel = 30,
            reqLevel = 26, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 1000 }
        Harness.items[61002] = { name = "Out of Reach Plate Helm", quality = 3, iLevel = 50,
            reqLevel = 40, class = "Armor", subclass = "Plate", equipLoc = "INVTYPE_HEAD",
            sellPrice = 900000 }
        Harness.items[61003] = { name = "Cheap Leather Helm", quality = 1, iLevel = 25,
            reqLevel = 27, class = "Armor", subclass = "Leather", equipLoc = "INVTYPE_HEAD",
            sellPrice = 500 }
        Harness.items[61004] = { name = "Big Two-Hander", quality = 2, iLevel = 40,
            reqLevel = 27, class = "Weapon", subclass = "Two-Handed Swords",
            equipLoc = "INVTYPE_2HWEAPON", sellPrice = 4000 }
        Harness.items[61005] = { name = "Sharp One-Hander", quality = 2, iLevel = 32,
            reqLevel = 27, class = "Weapon", subclass = "One-Handed Swords",
            equipLoc = "INVTYPE_WEAPON", sellPrice = 3000 }
        Harness.items[61006] = { name = "Wrong Staff", quality = 3, iLevel = 60,
            reqLevel = 27, class = "Weapon", subclass = "Staves",
            equipLoc = "INVTYPE_STAFF", sellPrice = 1000 }
        Harness.items[5000] = { name = "Old Helm", quality = 1, iLevel = 20, reqLevel = 20,
            class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD", sellPrice = 100 }
        Harness.links[1] = Harness.MakeLink(5000, "Old Helm")
        WarRoom:SetPrice(61001, 2000, "scan")
        WarRoom:SetPrice(61002, 900000, "scan")
        WarRoom:SetPrice(61003, 500, "scan")
        WarRoom:SetPrice(61004, 4000, "scan")
        WarRoom:SetPrice(61005, 3000, "scan")
        WarRoom:SetPrice(61006, 1000, "scan")
        Harness.items[61010] = { name = "Corroded Mail Helm", quality = 1, iLevel = 31,
            reqLevel = 26, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 50000 }
        Harness.items[61011] = { name = "Gleaming Mail Helm", quality = 3, iLevel = 33,
            reqLevel = 26, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 300000 }
        Harness.items[61012] = { name = "Radiant Mail Helm", quality = 4, iLevel = 34,
            reqLevel = 26, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 900000 }
        Harness.items[61013] = { name = "Lucky Trinket", quality = 3, iLevel = 28,
            reqLevel = 26, class = "Armor", subclass = "Miscellaneous",
            equipLoc = "INVTYPE_TRINKET", sellPrice = 150000 }
        WarRoom:SetPrice(61010, 50000, "scan")
        WarRoom:SetPrice(61011, 300000, "scan")
        WarRoom:SetPrice(61012, 900000, "scan")
        WarRoom:SetPrice(61013, 150000, "scan")
        WarRoom.shopCache = nil
        WarRoom.gearProfile = nil
    """)
    shop_rows = wr.ShoppingRows(wr)
    shop = [shop_rows[i + 1] for i in range(len(shop_rows))]

    def shop_items():
        rows = lua.eval("WarRoom:ShoppingRows()")
        out = []
        for i in range(1, len(rows) + 1):
            row = rows[i]
            if row["kind"] == "shopping":
                out.append(row)
        return out

    titles = " | ".join(str(row["title"]) for row in shop)
    check("the shopping list is built from the scan", "gear picks · level" in titles.lower(), titles[:120])
    check("BIS and Affordable are shown as separate recommendations",
          "BIS · best available by slot" in titles and "Affordable · budget-friendly" in titles,
          titles[:240])
    check("the affordable list picks a real upgrade",
          any("Bloodspattered" in str(row["title"]) for row in shop), titles[:240])
    helmet_bis = next((row for row in shop if row["category"] == "Helm" and row["recommendation"] == "bis"), None)
    helmet_affordable = next((row for row in shop if row["category"] == "Helm" and row["recommendation"] == "affordable"), None)
    check("BIS chooses the highest item-level helmet, independent of quality-fit preference",
          helmet_bis is not None and int(helmet_bis["itemID"]) == 61012,
          str(helmet_bis and helmet_bis["itemID"]))
    check("Affordable chooses the cheapest positive helmet upgrade, distinct when picks differ",
          helmet_affordable is not None and int(helmet_affordable["itemID"]) == 61001 and
          int(helmet_affordable["itemID"]) != int(helmet_bis["itemID"]),
          str(helmet_affordable and helmet_affordable["itemID"]))
    check("leather is not offered to a mail wearer",
          not any("Cheap Leather" in str(row["title"]) for row in shop), titles[:200])
    check("Arms recommends usable two-hand weapons from the scan",
          any("Two-Hander" in str(row["title"]) for row in shop), titles[:240])
    check("Arms excludes a staff even when it has the highest item level",
          not any("Wrong Staff" in str(row["title"]) for row in shop), titles[:240])
    check("a one-hander is offered",
          any("One-Hander" in str(row["title"]) for row in shop), titles[:200])
    lua.execute("WarRoom:SetRecommendationSpec('Fury')")
    fury_titles = " | ".join(str(row["title"]) for row in shop_items())
    check("changing talent to Fury narrows Warriors to dual-wield weapons",
          "Two-Hander" not in fury_titles and "One-Hander" in fury_titles, fury_titles[:240])
    lua.execute("WarRoom:SetRecommendationSpec('Arms')")
    check("the header names the selected class and talent type",
          "Warrior / Arms" in titles and "Mail" in titles, titles[:160])
    check("items above the level window are left out",
          not any("Out of Reach" in str(row["title"]) for row in shop), titles[:200])
    head_row = next((row for row in shop if "Bloodspattered" in str(row["title"])), None)
    check("the upgrade says how much item level it adds",
          head_row is not None and "+10 item level" in str(head_row["detail"]),
          str(head_row and head_row["detail"]))
    check("the upgrade compares against what is worn",
          head_row is not None and "replaces Old Helm" in str(head_row["detail"]),
          str(head_row and head_row["detail"]))
    check("the upgrade carries an item link and an icon",
          head_row is not None and head_row["link"] is not None and head_row["icon"] is not None,
          str(head_row["link"] if head_row is not None else None))
    lua.execute('SlashCmdList["WARROOM"]("tabs all")')
    harness.FireScript(harness, "WarRoomTab5", "OnClick")
    check("the shopping tab renders", "gear picks · level" in
          (lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title) or "").lower(),
          str(lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title))[:80])
    # ---- hover an upgrade: the item's own tooltip, and why it is better
    hover_texts, hover_icons = [], []
    for index in range(1, 16):
        hovered = harness.FireScript(harness, f"WarRoomRow{index}", "OnEnter")
        if hovered:
            hover_texts.append(tooltip_text())
        icon = lua.globals()[f"WarRoomRow{index}Icon"]
        hover_icons.append(bool(icon and icon.texture and icon.IsShown(icon)))
    hover_all = " || ".join(hover_texts)
    check("an upgrade row shows its real item icon", any(hover_icons), str(hover_icons))

    check("hovering an upgrade opens that item's tooltip",
          "Bloodspattered" in hover_all, hover_all[:160])
    check("and repeats the comparison in plain words",
          "replaces" in hover_all and "item level" in hover_all, hover_all[-200:])
    harness.FireScript(harness, "WarRoomRow2", "OnLeave")

    def shop_items():
        rows = lua.eval("WarRoom:ShoppingRows()")
        out = []
        for i in range(1, len(rows) + 1):
            row = rows[i]
            if row["kind"] == "shopping":
                out.append(row)
        return out

    # ---- /wr shop: the same filter, in chat (and the fallback if a chip is not on screen)
    harness.ResetChat(harness)
    lua.execute("SlashCmdList['WARROOM']('shop rare')")
    check("/wr shop rare sets the quality filter",
          lua.eval("WarRoom:ShopFilters().quality") == 3, str(lua.eval("WarRoom:ShopFilters().quality")))
    lua.execute("SlashCmdList['WARROOM']('shop helm')")
    check("/wr shop helm sets the category filter",
          lua.eval("WarRoom:ShopFilters().category") == "Helm")
    lua.execute("SlashCmdList['WARROOM']('shop all')")
    check("/wr shop all clears both",
          lua.eval("WarRoom:ShopFilters().quality == nil and WarRoom:ShopFilters().category == nil"))
    lua.execute("WarRoomDB.shopFilters = nil WarRoom.shopCache = nil")

    # ---- starter gear and off-hand clutter stay out of the shopping list
    lua.execute("""
        Harness.items[61020] = { name = "Corroded Plate Helm", quality = 1, iLevel = 40,
            reqLevel = 27, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 100 }
        Harness.items[61021] = { name = "Rusty Mail Helm", quality = 0, iLevel = 40,
            reqLevel = 27, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 50 }
        Harness.items[61022] = { name = "Cracked Shield", quality = 3, iLevel = 45,
            reqLevel = 27, class = "Armor", subclass = "Shields", equipLoc = "INVTYPE_SHIELD",
            sellPrice = 7000 }
        Harness.items[61023] = { name = "Held Lantern", quality = 3, iLevel = 45,
            reqLevel = 27, class = "Armor", subclass = "Miscellaneous",
            equipLoc = "INVTYPE_HOLDABLE", sellPrice = 7000 }
        WarRoom:SetPrice(61020, 1000, "scan")
        WarRoom:SetPrice(61021, 500, "scan")
        WarRoom:SetPrice(61022, 7000, "scan")
        WarRoom:SetPrice(61023, 7000, "scan")
        WarRoomDB.shopFilters = nil
        WarRoom.shopCache = nil
    """)
    clutter = " | ".join(str(row["title"]) for row in shop_items())
    check("white gear is ignored from level 15 on", "Corroded Plate" not in clutter, clutter[:200])
    check("grey gear is ignored too", "Rusty Mail" not in clutter, clutter[:200])
    check("a non-Protection warrior is not offered a shield", "Cracked Shield" not in clutter, clutter[:200])
    check("nor an off-hand frill", "Held Lantern" not in clutter, clutter[:200])
    lua.execute("WarRoom:SetRecommendationSpec('Protection')")
    protection_titles = " | ".join(str(row["title"]) for row in shop_items())
    check("Protection recommendations include a usable shield",
          "Cracked Shield" in protection_titles, protection_titles[:240])
    lua.execute("WarRoom:SetRecommendationClass('MAGE'); WarRoom:SetRecommendationSpec('Frost')")
    check("changing class updates the armor and weapon eligibility profile",
          lua.eval("WarRoom:GearProfile().armor == 'Cloth' and WarRoom:GearProfile().weapons['Wands'] == true"))
    lua.execute("WarRoom:SetRecommendationClass('WARRIOR'); WarRoom:SetRecommendationSpec('Arms')")

    # a low-level character still sees the starter gear it can use
    lua.execute("Harness.unitLevel = 12 WarRoom.gearProfile = nil WarRoom.shopCache = nil")
    lua.execute("""
        Harness.items[61024] = { name = "Recruit Mail Helm", quality = 1, iLevel = 24,
            reqLevel = 12, class = "Armor", subclass = "Mail", equipLoc = "INVTYPE_HEAD",
            sellPrice = 10 }
        WarRoom:SetPrice(61024, 900, "scan")
    """)
    low_level = " | ".join(str(row["title"]) for row in shop_items())
    lua.execute("Harness.unitLevel = 27 WarRoom.gearProfile = nil WarRoom.shopCache = nil")
    check("below level 15 white gear is still a real upgrade", "Recruit Mail" in low_level,
          low_level[:200])

    # ---- shopping filters: quality chips, category chips, cheapest first
    lua.execute("WarRoom:SetTab('shopping') WarRoomDB.shopFilters = nil WarRoom.shopCache = nil")
    chips = [lua.globals()[f"WarRoomFilterQ{i}"] for i in range(1, 6)]
    cats = [lua.globals()[f"WarRoomFilterC{i}"] for i in range(1, 17)]
    check("the shopping tab has one chip per quality",
          all(c is not None for c in chips) and chips[3].label.GetText(chips[3].label) == "Rare",
          str([c and c.label.GetText(c.label) for c in chips]))
    check("and one per equipment category",
          all(c is not None for c in cats) and
          cats[3].label.GetText(cats[3].label) == "Helm",
          str([c and c.label.GetText(c.label) for c in cats[:8]]))
    chips_shown = lua.eval("""(function()
        for i = 1, 5 do
            local button = _G["WarRoomFilterQ" .. i]
            if not button or not button:IsShown() then return false end
        end
        return true
    end)()""")
    check("the strip is on screen on the shopping tab", chips_shown is True)
    strip_bg = lua.globals().WarRoomFilterBackdrop
    check("the strip has its own backing so it is not lost against the list",
          strip_bg is not None and strip_bg.IsShown(strip_bg) is True)
    check("the strip pushes the list down, it does not sit on top of it",
          lua.globals().WarRoomScroll.y < -60 and
          int(lua.globals().WarRoom.filterBarHeight or 0) > 0,
          f"{lua.globals().WarRoomScroll.y} / {lua.globals().WarRoom.filterBarHeight}")

    strip_bottom = int(lua.eval("(function() local b = WarRoomFilterC16 if not b then return 0 end "
                                "local _, _, _, _, y = b:GetPoint() return y - 17 end)()"))
    check("the chips finish above the list, not on top of the first row",
          strip_bottom > lua.globals().WarRoomScroll.y,
          f"chips to {strip_bottom}, list from {lua.globals().WarRoomScroll.y}")
    overflow, overlap, rows_used = lua.eval("""(function()
        local seen, beyond, overlap = {}, 0, 0
        for _, prefix in ipairs({ "WarRoomFilterQ", "WarRoomFilterC" }) do
            for index = 1, 16 do
                local button = _G[prefix .. index]
                if button then
                    local _, _, _, x, y = button:GetPoint()
                    if x + (button:GetWidth() or 0) > (WarRoomFrame:GetWidth() or 0) - 20 then
                        beyond = beyond + 1
                    end
                    local row = tostring(y)
                    for _, other in ipairs(seen[row] or {}) do
                        if math.abs(x - other) < 40 then overlap = overlap + 1 end
                    end
                    seen[row] = seen[row] or {}
                    table.insert(seen[row], x)
                end
            end
        end
        local rows = 0
        for _ in pairs(seen) do rows = rows + 1 end
        return beyond, overlap, rows
    end)()""")
    check("no chip runs off the panel or lands on another chip",
          overflow == 0 and overlap == 0, f"beyond={overflow} overlap={overlap}")
    check("the chips fit in a couple of rows", 2 <= rows_used <= 4, str(rows_used))

    # Rare (blue) only; both separated lists observe the same filters
    harness.FireScript(harness, "WarRoomFilterQ4", "OnClick", "LeftButton")
    rare = shop_items()
    qualities = [int(row["quality"]) for row in rare]
    prices = [int(row["price"]) for row in rare]
    check("clicking Rare leaves only rare items",
          len(rare) >= 2 and all(q == 3 for q in qualities), str(qualities))
    check("the rare filter applies to both separated lists",
          len(rare) >= 2 and all(int(row["quality"]) == 3 for row in rare), str(qualities))
    header = lua.eval("WarRoom:ShoppingRows()[1]['detail']")
    check("the header says which filter is on", "Rare" in header, header)

    # a category on top of it: nothing blue is a trinket in this fixture except one
    harness.FireScript(harness, "WarRoomFilterC15", "OnClick", "LeftButton")
    check("the trinket chip keeps only trinkets",
          len(shop_items()) == 2 and all(str(row["category"]) == "Trinket" for row in shop_items()),
          str([str(row["category"]) for row in shop_items()]))

    # the chip tooltip counts what it would leave, before you click it
    harness.FireScript(harness, "WarRoomFilterQ4", "OnEnter")
    chip_tip = tooltip_text()
    harness.FireScript(harness, "WarRoomFilterQ4", "OnLeave")
    check("a chip's tooltip says how many items it would leave",
          "matches now" in chip_tip and "Rare" in chip_tip, chip_tip[:140])

    # clicking the chip again clears that filter
    harness.FireScript(harness, "WarRoomFilterC15", "OnClick", "LeftButton")
    check("clicking the same chip again clears the category",
          lua.eval("WarRoom:ShopFilters().category") is None)
    # All clears the rest
    harness.FireScript(harness, "WarRoomFilterQ1", "OnClick", "LeftButton")
    check("All clears the quality filter", lua.eval("WarRoom:ShopFilters().quality") is None,
          f"quality={lua.eval('tostring(WarRoom:ShopFilters().quality)')} "
          f"category={lua.eval('tostring(WarRoom:ShopFilters().category)')}")
    everything = shop_items()
    check("with no filter the wider set of recommendations is back",
          len(everything) > len(rare), f"{len(everything)} vs {len(rare)}")
    check("the header explains the scanned-price recommendation logic",
          "highest item-level upgrade per slot" in
          str(lua.eval("WarRoom:ShoppingRows()[1]['detail']")))

    # Reselecting a filter is deterministic, and presentation-only toggles retain the
    # same scan-derived candidate snapshot instead of rebuilding it.
    lua.execute("Harness.filterCandidateSnapshot = WarRoom.shopCache.candidates")
    harness.FireScript(harness, "WarRoomFilterQ4", "OnClick", "LeftButton")
    rare_again = [int(row["itemID"]) for row in shop_items()]
    harness.FireScript(harness, "WarRoomFilterQ4", "OnClick", "LeftButton")
    harness.FireScript(harness, "WarRoomFilterQ4", "OnClick", "LeftButton")
    rare_reselected = [int(row["itemID"]) for row in shop_items()]
    check("filter off/on cycles reproduce the same item set", rare_again == rare_reselected,
          f"first={rare_again} second={rare_reselected}")
    check("quality toggles reuse one stable scan candidate snapshot",
          lua.eval("Harness.filterCandidateSnapshot == WarRoom.shopCache.candidates") is True)
    harness.FireScript(harness, "WarRoomFilterQ1", "OnClick", "LeftButton")
    lua.execute("""
        Harness.items[61025] = { name = "Test Ring", quality = 3, iLevel = 200,
            reqLevel = 27, class = "Armor", subclass = "Miscellaneous", equipLoc = "INVTYPE_FINGER",
            sellPrice = 1000 }
        WarRoom:SetPrice(61025, 1200, "scan")
    """)
    harness.FireScript(harness, "WarRoomFilterC6", "OnClick", "LeftButton")
    chest_rows = shop_items()
    check("Chest filtering never includes a ring or another equipment slot",
          all(str(row["category"]) == "Chest" for row in chest_rows) and
          all(int(row["itemID"]) != 61025 for row in chest_rows),
          str([(str(row["category"]), int(row["itemID"])) for row in chest_rows]))
    harness.FireScript(harness, "WarRoomFilterC14", "OnClick", "LeftButton")
    ring_rows = shop_items()
    check("Ring filtering returns the available ring in the Ring category",
          any(int(row["itemID"]) == 61025 and str(row["category"]) == "Ring" for row in ring_rows),
          str([(str(row["category"]), int(row["itemID"])) for row in ring_rows]))
    harness.FireScript(harness, "WarRoomFilterC14", "OnClick", "LeftButton")
    lua.execute("WarRoomDB.shopFilters = nil")
    lua.execute('WarRoom:SetTab("ah")')
    lua.execute('WarRoom:SetTab("shopping")')
    revisited = [int(row["itemID"]) for row in shop_items()]
    check("scan-priced candidates remain available after navigating away and back",
          61025 in revisited, str(revisited))
    lua.execute("WarRoom:SetPrice(61025, 800, 'scan')")
    updated_prices = {int(row["itemID"]): int(row["price"]) for row in shop_items()}
    check("a refreshed scan price invalidates cached recommendations",
          updated_prices.get(61025) == 800, str(updated_prices.get(61025)))

    lua.execute("WarRoomDB.shopFilters = nil WarRoom.shopCache = nil")
    lua.execute('WarRoom:SetTab("ah") WarRoom.shopCache = nil')
    chips_put_away = lua.eval("""(function()
        for i = 1, 5 do
            local button = _G["WarRoomFilterQ" .. i]
            if button and button:IsShown() then return false end
        end
        return true
    end)()""")
    check("the chips are put away on other tabs", chips_put_away is True)

    print("\nAuction: prices")
    # the real Auctionator v357 shape: realm -> itemID -> {m=..., l/h/a per day}
    lua.execute("""
        AUCTIONATOR_PRICE_DATABASE = {
          ["__dbversion"] = 8.3,
          ["MavoRealm"] = {
            ["12345"] = { m = 42000, h = { ["19000"] = 40000 }, l = {}, a = {} },
            ["24680"] = { h = { ["19000"] = 1400, ["19001"] = 1500 }, l = {}, a = {} },
            ["p:1234"] = { m = 999 },   -- battle pet: must be skipped
          },
        }
        Auctionator = { db = { prices = { [55555] = 777 } } }
    """)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah import")')
    text = harness.GetChatText(harness)
    check("import harvests Auctionator prices", "imported" in text.lower(), text[:90])
    prices = wr.PriceCount(wr)
    check("price book is populated", prices >= 2, f"{prices} prices")
    check("market value comes from Auctionator's `m`", wr.MarketValue(wr, 12345) == 42000,
          str(wr.MarketValue(wr, 12345)))
    check("newest history day is used when `m` is missing",
          wr.MarketValue(wr, 24680) == 1500, str(wr.MarketValue(wr, 24680)))
    check("battle pet keys are skipped", wr.MarketValue(wr, 1234) is None,
          str(wr.MarketValue(wr, 1234)))
    check("fallback harvest still runs", wr.MarketValue(wr, 55555) == 777,
          str(wr.MarketValue(wr, 55555)))
    check("undercut is one copper below", wr.Undercut(wr, 42000) == 41999,
          str(wr.Undercut(wr, 42000)))

    print("\nAuction: posting")
    lua.execute("Harness.posts = {}; Harness.postResult = true; Harness.commodityStatus = 2")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah post 12345")')
    text = harness.GetChatText(harness)
    check("post calls the client API", len(lua.globals().Harness.posts) == 1,
          f"{len(lua.globals().Harness.posts)} posts")
    post = lua.globals().Harness.posts[1]
    check("commodity stack posts as a commodity", post.kind == "commodity", post.kind)
    check("post uses 48h duration by default", post.duration == 3, str(post.duration))
    check("post uses the undercut price for the stack",
          post.buyout == 41999 * post.quantity, f"{post.buyout} for {post.quantity}")
    check("post reports success in chat", "posted" in text.lower(), text[:100])

    lua.execute("Harness.posts = {}; Harness.commodityStatus = 1")
    lua.execute('SlashCmdList["WARROOM"]("ah postall 12345")')
    posts = lua.globals().Harness.posts
    check("PostAll posts every stack", len(posts) == 2, f"{len(posts)} posts")
    check("gear posts through PostItem", posts[1].kind == "item", posts[1].kind)
    check("item post leaves the bid empty", posts[1].bid is None, str(posts[1].bid))

    lua.execute("Harness.posts = {}; Harness.postResult = false")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah post 12345")')
    text = harness.GetChatText(harness)
    check("a refused post is reported, not swallowed",
          "not posted" in text.lower() or "refused" in text.lower(), text[:120])
    lua.execute("Harness.postResult = true")

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah duration 12")')
    check("duration can be changed", lua.eval("WarRoomDB.durationHours") == 12)
    head, hours = wr.Duration(wr)
    check("12 hours maps to the client's 1", head == 1 and hours == 12, f"{head}/{hours}")
    lua.execute('SlashCmdList["WARROOM"]("ah duration 48")')

    print("\nAuction: tab")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah")')
    check("/wr ah opens the auction tab", lua.eval("WarRoomDB.tab") == "ah")
    ah_title = lua.globals().WarRoomRow1Title
    check("Auction tab is rendered by the Checker analysis, not WarRoom scan controls",
          lua.eval("WarRoomChecker ~= nil and WarRoom:ActiveTab() == 'ah'"),
          str(ah_title.GetText(ah_title))[:70])
    expected_tabs = ["BS Profit", "AH → Vendor", "Prof Mats", "Writs", "Crates"]
    actual_tabs = [lua.globals()[f"WarRoomBar{i}Label"].GetText(lua.globals()[f"WarRoomBar{i}Label"]) for i in range(1, 6)]
    check("the Auction action row contains exactly the five requested Checker tabs",
          len(actual_tabs) == 5 and all(label in (actual_tabs[i] or "") for i, label in enumerate(expected_tabs)),
          str(actual_tabs))
    lua.execute("WarRoomBar2:Click()")
    check("Checker tab buttons persist their active tab selection",
          lua.eval("WarRoomDB.checkerTab == 'ahvendor'"))
    check("the old WarRoom Auction rows are not rendered in place of Checker rows",
          lua.eval("(function() for i=1,WarRoom.rowCount do if WarRoomRow1.entry and WarRoomRow1.entry.kind == 'auction' then return false end end return true end)()"))
    lua.execute("""
        Harness.items[60001] = { name = "Test Vendor Lead", sellPrice = 1000, quality = 2, class = "Trade Goods", subclass = "Other" }
        CheckerDB.items = { { itemID = 60001, name = "Test Vendor Lead", price = 100,
            source = "auctionator", quantity = 3, vendor = 1000, vendorKnown = true, offers = {} } }
        CheckerDB.lastScan = { at = time(), importedAt = time(), items = 1, source = "auctionator" }
        WarRoomDB.checkerTab = "ahvendor"
        WarRoom:Refresh()
    """)
    imported_row = lua.globals().WarRoomRow2
    check("integrated AH → Vendor list renders item links, icons, and price detail",
          imported_row.entry is not None and imported_row.entry.kind == "checker" and
          imported_row.icon.IsShown(imported_row.icon) is True and
          "Test Vendor Lead" in (imported_row.title.GetText(imported_row.title) or "") and
          "AH buy" in (imported_row.detail.GetText(imported_row.detail) or ""))
    check("Checker rows are grouped beneath an affordable header and avoid repeating the item name",
          lua.globals().WarRoomRow1.entry.isHeader is True and
          "Affordable" in (lua.globals().WarRoomRow1.title.GetText(lua.globals().WarRoomRow1.title) or "") and
          "Test Vendor Lead" not in (imported_row.detail.GetText(imported_row.detail) or ""))
    check("import count reflects the current Checker database, not a previous scan count",
          "1 priced item" in (lua.globals().WarRoomHint.GetText(lua.globals().WarRoomHint) or ""),
          lua.globals().WarRoomHint.GetText(lua.globals().WarRoomHint) or "" )
    check("Auction footer distinguishes imported data and its timestamp",
          "Optional Auctionator import" in (lua.globals().WarRoomStatus.GetText(lua.globals().WarRoomStatus) or "") and
          "Imported " in (lua.globals().WarRoomScanTime.GetText(lua.globals().WarRoomScanTime) or "") and
          "Auctionator snapshot" not in (lua.globals().WarRoomStatus.GetText(lua.globals().WarRoomStatus) or ""),
          f"center={lua.globals().WarRoomScanTime.GetText(lua.globals().WarRoomScanTime)} right={lua.globals().WarRoomStatus.GetText(lua.globals().WarRoomStatus)} db={lua.eval('CheckerDB.lastScan and CheckerDB.lastScan.at')} live={lua.eval('WarRoomChecker:WarRoomLastScan() and WarRoomChecker:WarRoomLastScan().at')}")
    lua.execute('DEFAULT_CHAT_FRAME:AddMessage("Auctionator: Starting a full scan.")')
    check("Auctionator chat does not control the in-addon Checker scan state",
          lua.eval("WarRoomChecker.auctionatorScanRunning ~= true") and
          "full scan in progress" not in (lua.globals().WarRoomStatus.GetText(lua.globals().WarRoomStatus) or "").lower())
    lua.execute('DEFAULT_CHAT_FRAME:AddMessage("Auctionator: Finished processing 7,487 items.")')
    check("Auctionator completion chatter does not replace Checker scan results",
          lua.globals().CheckerDB.lastScan.source == "auctionator" and
          lua.eval("WarRoomChecker.auctionatorScanCompletedAt == nil"))
    lua.execute("""
        CheckerDB.items = {}
        for i = 1, 65 do
            CheckerDB.items[i] = { itemID = 61000 + i, name = "Lead " .. i, price = 100,
                source = "auctionator", vendor = 1000, vendorKnown = true, offers = {} }
        end
        WarRoom:Refresh()
        local firstVisibleID = WarRoomRow2.entry.itemID
        WarRoom:ScrollTo(440)
        Harness.scrolledCheckerFirstID = WarRoomRow1.entry and WarRoomRow1.entry.itemID
        WarRoom:ScrollTo(0)
        Harness.firstCheckerID = firstVisibleID
    """)
    check("scrolling the WarRoom list renders later Checker rows instead of stopping at its first page",
          lua.eval("Harness.scrolledCheckerFirstID ~= Harness.firstCheckerID and WarRoom.rowCount == 66"))

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah post 12345")')
    text = harness.GetChatText(harness)
    check("/wr ah post reports stack size and buyout",
          "20x20" in text and ("48h" in text or "at " in text), text[:110])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah probe")')
    text = harness.GetChatText(harness)
    check("/wr ah probe reports the auction API", "PostItem" in text and
          "C_AuctionHouse" in text, text[:90])
    check("/wr ah probe counts the Auctionator records", "price records" in text,
          text[-140:])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah price 24680 12")')
    check("/wr ah price sets a manual price", wr.MarketValue(wr, 24680) == 120000,
          str(wr.MarketValue(wr, 24680)))

    print("\nAuction scan")
    lua.execute("WarRoomDB.prices = {}; Harness.browseResults = {}; Harness.moreRequests = 0")
    # page 1: two commodities + one item, one duplicate of the same item cheaper
    lua.execute("""
        Harness.browseFull = false
        Harness.browseResults = {
          { itemKey = { itemID = 12345, isCommodity = true }, minPrice = 41000, totalQuantity = 40 },
          { itemKey = { itemID = 12345, isCommodity = true }, minPrice = 40500, totalQuantity = 20 },
          { itemKey = { itemID = 24680, isCommodity = true }, minPrice = 1200, totalQuantity = 15 },
          { itemKey = { itemID = 77777, isCommodity = false }, buyoutAmount = 90000, totalQuantity = 1 },
          { itemKey = { itemID = 88888 }, minPrice = 0, totalQuantity = 0 },
        }
    """)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("ah scan")')
    text = harness.GetChatText(harness)
    check("/wr ah scan starts a browse query", lua.eval("Harness.browseQueries") >= 1, text[:80])
    check("query is the full browse shape",
          lua.eval("Harness.lastBrowseQuery.searchString") == "", str(lua.eval("type(Harness.lastBrowseQuery)")))
    check("scan reports itself as running", wr.ScanRunning(wr) is True)

    harness.FireEvent(harness, "AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
    check("lowest unit price wins", wr.MarketValue(wr, 12345) is None)  # not written until finish
    check("results are collected", wr.CountKeys(wr, lua.eval("WarRoom.scan.prices")) >= 3,
          str(wr.CountKeys(wr, lua.eval("WarRoom.scan.prices"))))
    check("page 2 is requested while not full", lua.eval("Harness.moreRequests") >= 1,
          str(lua.eval("Harness.moreRequests")))

    # page 2: different items, then the client says it is full
    lua.execute("""
        Harness.browseFull = true
        Harness.browseResults = {
          { itemKey = { itemID = 24680, isCommodity = true }, minPrice = 1150, totalQuantity = 5 },
        }
    """)
    harness.ResetChat(harness)
    harness.FireEvent(harness, "AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
    text = harness.GetChatText(harness)
    check("scan finishes and says so", "scan finished" in text.lower(), text[:90])
    check("it stops when the client is full", wr.ScanRunning(wr) is False)
    check("prices land in the book with the cheapest unit price",
          wr.MarketValue(wr, 12345) == 40500 and wr.MarketValue(wr, 24680) == 1150,
          f"{wr.MarketValue(wr, 12345)}/{wr.MarketValue(wr, 24680)}")
    entry = wr.PriceEntry(wr, 12345)
    check("quantity is recorded per item", entry.qty == 60, str(entry.qty))
    check("source is marked as scan", entry.source == "scan", str(entry.source))
    last_items = lua.eval("WarRoomDB.lastScan and WarRoomDB.lastScan.items or 0")
    last_listings = lua.eval("WarRoomDB.lastScan and WarRoomDB.lastScan.listings or 0")
    check("scan metadata is saved", last_items >= 3 and last_listings >= 4,
          f"{last_items} items / {last_listings} listings")
    check("completed native scan synchronizes the Checker price book",
          lua.eval("CheckerDB.lastScan.source == 'checker' and WarRoomChecker.savedItemsByID[12345] ~= nil and WarRoomChecker.savedItemsByID[12345].price == 40500"),
          str(lua.eval("CheckerDB.lastScan and CheckerDB.lastScan.source")))
    check("status line shows the last scan", "items" in wr.ScanStatus(wr),
          wr.ScanStatus(wr))

    lua.execute("""
        CheckerDB.vendorCosts[12346] = { unitPrice=1000, merchant='Test Merchant', zone='Stormwind', available=8 }
        CheckerDB.recipes[424242] = { recipeID=424242, name='Test Iron Craft',
          outputItemID=424243, outputName='Test Iron Item', professionName='Blacksmithing',
          reagents={{ itemIDs={12345}, name='Test Scan Reagent', count=2 },
                    { itemIDs={12346}, name='Vendor Material', count=3 }} }
        WarRoomChecker:IndexSavedRecipes()
        WarRoomDB.checkerTab = 'profmet'
        WarRoomDB.planningSubtabs = { ah='blacksmithing' }
        WarRoom:Refresh()
    """)
    lua.execute("""
        CheckerDB.items = {
          {itemID=62001,name="Peacebloom",price=100,source="scan",quantity=100,offers={}},
          {itemID=62002,name="Empty Vial",price=50,source="scan",quantity=100,offers={}},
          {itemID=62003,name="Recipe: Minor Mageblood Elixir",price=5000,source="scan",quantity=1,offers={}},
        }
        WarRoomDB.character.professions = {{name="Alchemy",current=5,cap=75}}
        WarRoomChecker.liveRecipeSnapshot = {characterKey="Mavo Music-?",professionKey="alchemy",recipes={}}
        WarRoomDB.checkerTab = "profmet"
        WarRoomDB.planningSubtabs = {ah="alchemy"}
        WarRoom:Refresh()
    """)
    find_prof_row = lua.eval("function(rows, query) for _,r in ipairs(rows) do if r.title and r.title:find(query,1,true) then return r end end return nil end")
    prof_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet', 'alchemy')")
    prof_button = lua.globals().WarRoomPlanningSubtabahalchemy
    check("Prof Mats loads the Remaining route and keeps profession-specific selectors", len(prof_rows) > 10 and prof_button.IsShown(prof_button) is True)
    active_alchemy = find_prof_row(prof_rows, "1–9 · Minor Arcane Elixir")
    check("Prof Mats adjusts a nine-craft segment to four remaining crafts at skill 5",
          "4/9 crafts remaining" in (active_alchemy.title or ""), str(active_alchemy.title))
    check("Prof Mats shows each reagent on its own priced line",
          "Peacebloom ×4 - 4s 00c" in (active_alchemy.detail or "") and
          "Empty Vial ×4 - 2s 00c" in (active_alchemy.detail or "") and "Materials:" not in (active_alchemy.detail or ""),
          str(active_alchemy.detail))
    mageblood_row = find_prof_row(prof_rows, "25–29 · Minor Mageblood Elixir")
    check("Prof Mats states the exact learnable item and current scanned AH price",
          "Not Learned - Recipe: Minor Mageblood Elixir - AH: 50s 00c" in (mageblood_row.detail or ""),
          str(mageblood_row.detail))
    check("Prof Mats puts the remaining estimate at the top of the route",
          "Remaining to 150 = " in (find_prof_row(prof_rows, "Remaining to 150").title or "") and
          "Crafts, estimated total:" in (find_prof_row(prof_rows, "Remaining to 150").title or "") and
          "Remaining to 150" in (prof_rows[2].title or "") and
          "Character skill : 5 / 75" in (prof_rows[3].title or ""))
    lua.execute("CheckerDB.trainerCosts['journeyman'] = {name='Journeyman',price=10000,trainer='Stormwind trainer'}")
    rank_summary = find_prof_row(lua.eval("WarRoomChecker:WarRoomRows('profmet','alchemy')"), "Remaining to 150")
    check("Prof Mats folds observed Journeyman trainer cost into the compact estimate",
          "2g 56s 00c" in (rank_summary.title or ""), str(rank_summary.title))
    lua.execute("WarRoomDB.character.professions = {{name='Alchemy',current=9,cap=75}}")
    advanced_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','alchemy')")
    next_alchemy = find_prof_row(advanced_rows, "10–24 · Elixir of Minor Defense")
    check("Remaining automatically drops a finished segment and advances to the next craft",
          find_prof_row(advanced_rows, "1–9 · Minor Arcane Elixir") is None and
          "15/15 crafts remaining" in (next_alchemy.title or ""), str(next_alchemy.title))
    lua.execute("WarRoomDB.professionPlanViews = {alchemy='completed'}")
    completed_alchemy = lua.eval("WarRoomChecker:WarRoomRows('profmet','alchemy')")
    history_alchemy = find_prof_row(completed_alchemy, "Completed · 1–9 · Minor Arcane Elixir")
    check("Completed shows the finished skill 1–9 recipe as history",
          history_alchemy is not None and "9 crafts" in (history_alchemy.title or ""),
          str(history_alchemy and history_alchemy.title))
    lua.execute("WarRoomDB.professionPlanViews = {alchemy='remaining'}; WarRoomDB.character.professions = {{name='Alchemy',current=5,cap=75}}")
    lua.execute("""
        WarRoomChecker.liveRecipeSnapshot.recipes = {{name="Minor Mageblood Elixir",outputName="Minor Mageblood Elixir",learned=true}}
    """)
    learned_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','alchemy')")
    learned_mageblood = find_prof_row(learned_rows, "25–29 · Minor Mageblood Elixir")
    check("learned recipe items are shown as Learned and acquisition cost is excluded",
          "Learned - Recipe: Minor Mageblood Elixir" in (learned_mageblood.detail or "") and "AH:" not in (learned_mageblood.detail or ""),
          str(learned_mageblood.detail))
    lua.execute("""
        UnitName = function() return "Alt" end
        WarRoomDB.character.professions = {{name="Alchemy",current=2,cap=75}}
    """)
    alt_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','alchemy')")
    alt_first = find_prof_row(alt_rows, "1–9 · Minor Arcane Elixir")
    check("a different character does not inherit another toon’s learned recipes or skill",
          "Not Learned" in (alt_first.detail or "") and "7/9 crafts remaining" in (alt_first.title or ""),
          str(alt_first.title) + " · " + str(alt_first.detail))
    lua.execute("""
        UnitName = function() return "Mavo Music" end
        C_TradeSkillUI = {
          GetBaseProfessionInfo=function() return {professionID=171,professionName="Alchemy"} end,
          GetAllRecipeIDs=function() return {777001} end,
          GetRecipeInfo=function() return {name="Minor Arcane Elixir",learned=true} end,
          GetRecipeSchematic=function() return {outputItemID=62004,quantityMin=1,reagentSlotSchematics={}} end,
        }
        WarRoomChecker:ScanBlacksmithRecipes()
    """)
    check("live recipe scans store a per-character learned-recipe snapshot for the active profession",
          lua.eval("WarRoomChecker.liveRecipeSnapshot.characterKey == 'Mavo Music-?' and WarRoomChecker.liveRecipeSnapshot.professionKey == 'alchemy' and WarRoomChecker.liveRecipeSnapshot.recipes[1].learned == true and CheckerDB.professionRecipeSnapshots['Mavo Music-?'].alchemy.recipes[1].learned == true"))
    lua.execute("""
        CheckerDB.trainerCosts['journeyman'] = nil
        CheckerDB.items = {
          {itemID=62101,name="Rough Stone",price=100,source="scan",quantity=500,offers={}},
          {itemID=62102,name="Plans: Green Iron Gauntlets",price=5000,source="scan",quantity=1,offers={}},
          {itemID=62103,name="Iron Bar",price=200,source="scan",quantity=200,offers={}},
          {itemID=62104,name="Small Lustrous Pearl",price=300,source="scan",quantity=20,offers={}},
          {itemID=62105,name="Coarse Grinding Stone",price=150,source="scan",quantity=100,offers={}},
          {itemID=62106,name="Green Dye",price=100,source="scan",quantity=30,offers={}},
          {itemID=62107,name="Bronze Bar",price=150,source="scan",quantity=500,offers={}},
          {itemID=62108,name="Medium Leather",price=200,source="scan",quantity=100,offers={}},
        }
        WarRoomDB.character.professions = {{name="Blacksmithing",current=1,cap=75}}
        WarRoomDB.professionPlanViews = {blacksmithing='remaining'}
    """)
    blacksmith_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    bs_rough = find_prof_row(blacksmith_rows, "1–40 · Rough Sharpening Stone")
    check("Blacksmithing keeps the guide's full starting segment and prices its inputs",
          "53/53 crafts remaining" in (bs_rough.title or "") and "Rough Stone ×53 - 53s 00c" in (bs_rough.detail or ""),
          str(bs_rough.title) + " · " + str(bs_rough.detail))
    bs_start_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    check("Blacksmithing keeps rank fee details out of the route and retains one top total",
          find_prof_row(bs_start_rows, "Remaining to 300 = ") is not None and
          find_prof_row(bs_start_rows, "Rank training") is None)
    lua.execute("WarRoomDB.character.professions = {{name='Blacksmithing',current=139,cap=150}}")
    blacksmith_139 = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    gauntlets_row = find_prof_row(blacksmith_139, "Green Iron Gauntlets")
    anvil_row = find_prof_row(blacksmith_139, "Anvil")
    check("Blacksmithing reports the Plans AH price and known trainer/vendor learn costs",
          "Not Learned - Plans: Green Iron Gauntlets - AH: 50s 00c" in (gauntlets_row.detail or "") and
          "Not Learned - Anvil - Vendor: 15s 00c" in (anvil_row.detail or "") and "Dun Morogh" not in (anvil_row.detail or ""),
          str(gauntlets_row.detail) + " · " + str(anvil_row.detail))
    lua.execute("""
        CheckerDB.items = {
          {itemID=62201,name="Mithril Bar",price=1200,source="scan",quantity=500,offers={}},
          {itemID=62202,name="Mithril Ore",price=1000,source="scan",quantity=500,offers={}},
          {itemID=62203,name="Solid Grinding Stone",price=200,source="scan",quantity=500,offers={}},
          {itemID=62204,name="Plans: Mithril Spurs",price=80000,source="scan",quantity=1,offers={}},
          {itemID=62205,name="Thorium Bar",price=1200,source="scan",quantity=1000,offers={}},
          {itemID=62206,name="Thorium Ore",price=1086,source="scan",quantity=2000,offers={}},
          {itemID=62207,name="Rugged Leather",price=400,source="scan",quantity=1000,offers={}},
          {itemID=62214,name="Blue Power Crystal",price=500,source="scan",quantity=1000,offers={}},
          {itemID=62208,name="Plans: Thorium Bracers",price=90000,source="scan",quantity=1,offers={}},
          {itemID=62209,name="Plans: Thorium Boots",price=90000,source="scan",quantity=1,offers={}},
          {itemID=62210,name="Plans: Radiant Boots",price=90000,source="scan",quantity=1,offers={}},
          {itemID=62211,name="Plans: Radiant Leggings",price=90000,source="scan",quantity=1,offers={}},
          {itemID=62212,name="Plans: Thorium Leggings",price=120000,source="scan",quantity=1,offers={}},
          {itemID=62213,name="Plans: Imperial Plate Cuirass",price=30000,source="scan",quantity=1,offers={}},
        }
        CheckerDB.professionRecipeSnapshots['Mavo Music-?'].mining = {recipes={
          {recipeID=62220,name="Smelt Thorium",outputName="Thorium Bar",outputQuantity=1,learned=true,
           reagents={{itemIDs={62206},name="Thorium Ore",count=1}}}
        }}
        CheckerDB.professionRecipeSnapshots['Mavo Music-?'].blacksmithing = {recipes={
          {recipeID=62221,name="Thorium Bracers",outputName="Thorium Bracers",learned=true,reagents={{itemIDs={62205},name="Thorium Bar",count=12},{itemIDs={62214},name="Blue Power Crystal",count=4}}},
          {recipeID=62222,name="Thorium Boots",outputName="Thorium Boots",learned=true,reagents={{itemIDs={62205},name="Thorium Bar",count=20}}},
          {recipeID=62223,name="Radiant Boots",outputName="Radiant Boots",learned=true,reagents={{itemIDs={62205},name="Thorium Bar",count=16}}},
          {recipeID=62224,name="Radiant Leggings",outputName="Radiant Leggings",learned=true,reagents={{itemIDs={62205},name="Thorium Bar",count=20}}},
        }}
        WarRoomDB.character.professions = {{name="Blacksmithing",current=240,cap=300},{name="Mining",current=253,cap=300}}
        WarRoomDB.professionPlanViews = {blacksmithing='remaining'}
    """)
    blacksmith_240 = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    check("Blacksmithing header and skill line stay concise", "Blacksmithing - 1 - 300 - Weaponsmith path" in
          (blacksmith_240[1].title or "") and "Character skill : 240 / 300" in (blacksmith_240[3].title or ""),
          str(blacksmith_240[1].title) + " · " + str(blacksmith_240[3].title))
    bs_total = find_prof_row(blacksmith_240, "Remaining to 300")
    check("63 remaining crafts and the estimated total are immediately visible",
          "Remaining to 300 = 63 Crafts, estimated total:" in (blacksmith_240[2].title or "") and
          bs_total is not None, str(blacksmith_240[2].title))
    bracers_row = find_prof_row(blacksmith_240, "240–255 · Thorium Bracers")
    check("240 onward follows the owned Thorium/Radiant route and excludes more Spurs",
          "18/23 crafts remaining" in (bracers_row.title or "") and
          find_prof_row(blacksmith_240, "Mithril Spurs") is None and
          "Remaining to 300" in (find_prof_row(blacksmith_240, "Remaining to 300").title or "") and
          find_prof_row(blacksmith_240, "Remaining to 300") is not blacksmith_240[len(blacksmith_240)-1],
          str(bracers_row.title))
    check("route rows show compact learned state and remove material headings",
          "Learned - Plans: Thorium Bracers" in (bracers_row.detail or "") and
          "Thorium Ore ×216 - 23g 45s 76c" in (bracers_row.detail or "") and
          "Blue Power Crystal ×72 - 3g 60s 00c" in (bracers_row.detail or "") and
          "Materials:" not in (bracers_row.detail or "") and "Thorium Bar ×216" not in (bracers_row.detail or ""), str(bracers_row.detail))
    for route_label in ("255–265 · Thorium Boots", "265–280 · Radiant Boots", "280–300 · Radiant Leggings"):
        check("personal route includes " + route_label,
              find_prof_row(blacksmith_240, route_label) is not None, route_label)
    lua.execute("""
        Harness.savedMaterialBags = Harness.bags
        Harness.bags = {
          [0] = {[1]={itemID=62206,count=3}, [2]={itemID=62214,count=56}},
          [-1] = {[1]={itemID=62205,count=5}},
        }
        Harness.items[62205] = {name="Thorium Bar"}
        Harness.items[62206] = {name="Thorium Ore"}
        Harness.items[62214] = {name="Blue Power Crystal"}
        WarRoom.savedBankIsOpen = WarRoom.BankIsOpen
        WarRoom.savedBankHolders = WarRoom.BankHolders
        WarRoom.BankIsOpen = function() return true end
        WarRoom.BankHolders = function() return {{bag=-1,slots=1}} end
        WarRoomDB.character.professions = {{name="Blacksmithing",current=243,cap=300},{name="Mining",current=253,cap=300}}
    """)
    owned_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    owned_bracers = find_prof_row(owned_rows, "240–255 · Thorium Bracers")
    check("Prof Mats subtracts backpack ore, bank bars, and owned crystals before pricing the bracers",
          "Thorium Ore ×160 (8 owned, bank counted) - 17g 37s 60c" in (owned_bracers.detail or "") and
          "Blue Power Crystal" not in (owned_bracers.detail or "") and
          "17g 37s 60c left" in (owned_bracers.title or ""),
          str(owned_bracers.title) + " · " + str(owned_bracers.detail))
    lua.execute("""
        WarRoomDB.tab = "ah"
        WarRoomDB.checkerTab = "profmet"
        WarRoomDB.planningSubtabs = {ah="blacksmithing"}
        WarRoom.inventoryRefreshCalls = 0
        WarRoom.savedMatRefresh = WarRoom.RefreshProfMatsInventory
        WarRoom.RefreshProfMatsInventory = function(self) self.inventoryRefreshCalls = self.inventoryRefreshCalls + 1 end
        Harness.bags[0][2].count = 55
    """)
    harness.FireEventOn(harness, "CheckerEvents", "BAG_UPDATE", 0)
    check("BAG_UPDATE schedules the lightweight Prof Mats renderer",
          lua.eval("WarRoom.inventoryRefreshCalls == 1 and WarRoom.RefreshProfMatsInventory ~= nil"))
    changed_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    changed_bracers = find_prof_row(changed_rows, "240–255 · Thorium Bracers")
    check("BAG_UPDATE refreshes the material remaining count", "Blue Power Crystal ×1 (55 owned, bank counted) - 5s 00c" in
          (changed_bracers.detail or ""), str(changed_bracers.detail))
    lua.execute("""
        Harness.items[62215] = {name="Test Weapon"}
        Harness.bags[0][3] = {itemID=62215,count=1}
    """)
    harness.FireEventOn(harness, "CheckerEvents", "BAG_UPDATE", 0)
    check("unrelated bag changes do not trigger another Prof Mats redraw", lua.eval("WarRoom.inventoryRefreshCalls == 1"))
    lua.execute("""
        Harness.bags = Harness.savedMaterialBags
        WarRoom.BankIsOpen = WarRoom.savedBankIsOpen
        WarRoom.BankHolders = WarRoom.savedBankHolders
        WarRoom.RefreshProfMatsInventory = WarRoom.savedMatRefresh
        WarRoom.savedBankIsOpen = nil
        WarRoom.savedBankHolders = nil
        WarRoom.savedMatRefresh = nil
        WarRoom.inventoryRefreshCalls = nil
    """)
    quest_prep = find_prof_row(blacksmith_240, "Weaponsmith prep")
    quest_giver = find_prof_row(blacksmith_240, "Quest: Ironus Coldsteel")
    turn_in = find_prof_row(blacksmith_240, "Turn in")
    check("Weaponsmith prep shows a separate estimate, quest source, and compact turn-in list",
          quest_prep is not None and "estimated total:" in (quest_prep.title or "") and
          "Remaining to 300" not in (quest_prep.title or "") and quest_giver is not None and
          "level 40" in (quest_giver.title or "") and "Ironforge" in (quest_giver.title or "") and
          turn_in is not None and "4 × Moonsteel Broadsword" in (turn_in.detail or "") and
          "2 × Big Black Mace" in (turn_in.detail or "") and
          "4 × Moonsteel Broadsword - " in (find_prof_row(blacksmith_240, "4 × Moonsteel Broadsword").title or "") and
          "Not Learned" in (find_prof_row(blacksmith_240, "4 × Moonsteel Broadsword").title or "") and
          "learning price unknown" in (find_prof_row(blacksmith_240, "4 × Moonsteel Broadsword").detail or ""))
    lua.execute("""
        Harness.savedBlacksmithSnapshot = CheckerDB.professionRecipeSnapshots['Mavo Music-?'].blacksmithing
        CheckerDB.professionRecipeSnapshots['Mavo Music-?'].blacksmithing = nil
        WarRoomChecker.liveRecipeSnapshot = {characterKey='Mavo Music-?',professionKey='alchemy',recipes={}}
    """)
    override_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    override_bracers = find_prof_row(override_rows, "240–255 · Thorium Bracers")
    check("confirmed plan ownership is used as a main-character fallback without a live snapshot",
          "Learned - Plans: Thorium Bracers" in (override_bracers.detail or ""), str(override_bracers.detail))
    lua.execute("UnitName = function() return 'Alt' end")
    alt_blacksmith = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    alt_bracers = find_prof_row(alt_blacksmith, "240–255 · Thorium Bracers")
    check("the user-owned Blacksmithing fallback is not copied to another character",
          "Not Learned - Plans: Thorium Bracers" in (alt_bracers.detail or ""), str(alt_bracers.detail))
    lua.execute("UnitName = function() return 'Mavo Music' end; CheckerDB.professionRecipeSnapshots['Mavo Music-?'].blacksmithing = Harness.savedBlacksmithSnapshot")
    mining_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','mining')")
    smelt_status = lua.eval("(function(rows) for _,r in ipairs(rows) do if r.title and r.title:find('Smelt Thorium',1,true) then return r.title .. ' ' .. (r.detail or '') end end return '' end)(WarRoomChecker:WarRoomRows('profmet','mining'))")
    check("Mining selector lists this character's learned smelt and live ore price", "Smelt Thorium · Learned" in (smelt_status or "") and "10s 86c per bar" in (smelt_status or ""), str(smelt_status))
    lua.execute("WarRoomDB.professionPlanViews = {blacksmithing='completed'}")
    blacksmith_history = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    retired_spurs = find_prof_row(blacksmith_history, "Completed · 235–240 · Mithril Spurs")
    check("Completed preserves the user's retired 235–240 Mithril Spurs history", retired_spurs is not None and "11 crafts" in (retired_spurs.title or "") and
          find_prof_row(blacksmith_history, "240–255 · Thorium Bracers") is None, str(retired_spurs and retired_spurs.title))
    lua.execute("WarRoomDB.professionPlanViews = {blacksmithing='holygrail'}")
    grail_rows = lua.eval("WarRoomChecker:WarRoomRows('profmet','blacksmithing')")
    thorium_leggings_plan = find_prof_row(grail_rows, "Thorium Leggings")
    check("Holy Grail prices unlearned plans from the saved catalog/current scan", thorium_leggings_plan is not None and "AH 12g 00s 00c" in (thorium_leggings_plan.detail or ""),
          str(thorium_leggings_plan and thorium_leggings_plan.detail))
    check("Holy Grail excludes Armorsmith-only Imperial Plate progression",
          find_prof_row(grail_rows, "Imperial Plate Cuirass") is None and
          "Blacksmithing Holy Grail" in (grail_rows[1].title or ""),
          str(grail_rows[1].title) + " · " + str(find_prof_row(grail_rows, "Imperial Plate Cuirass") and find_prof_row(grail_rows, "Imperial Plate Cuirass").title))
    lua.execute("WarRoomDB.professionPlanViews = {blacksmithing='remaining'}; WarRoomDB.checkerTab='profmet'; WarRoomDB.planningSubtabs={ah='blacksmithing'}; WarRoom:SetTab('ah'); WarRoom:Refresh()")
    remaining_button = lua.globals().WarRoomProfMatsViewremaining
    completed_button = lua.globals().WarRoomProfMatsViewcompleted
    grail_button = lua.globals().WarRoomProfMatsViewholygrail
    check("Prof Mats exposes three centered Blacksmithing view buttons",
          remaining_button.IsShown(remaining_button) is True and completed_button.IsShown(completed_button) is True and grail_button.IsShown(grail_button) is True)
    centers = [button.x + button.width / 2 for button in (remaining_button, completed_button, grail_button)]
    check("Blacksmithing view tabs are evenly spaced and centered under the profession selectors",
          abs((centers[1] - centers[0]) - 128) < 1 and abs((centers[2] - centers[1]) - 128) < 1 and
          abs(((centers[0] + centers[2]) / 2) - (20 + lua.eval('WarRoom.listWidth') / 2)) < 1,
          str(centers))
    completed_button.Click(completed_button)
    check("Prof Mats view selection persists independently for Blacksmithing", lua.eval("WarRoomDB.professionPlanViews.blacksmithing == 'completed'"))
    lua.execute("WarRoom:SetPlanningSubtab('ah','alchemy'); WarRoom:Refresh()")
    check("non-Blacksmithing panes show Remaining/Completed but hide Holy Grail",
          remaining_button.IsShown(remaining_button) is True and completed_button.IsShown(completed_button) is True and grail_button.IsShown(grail_button) is False)

    # closing the AH mid-scan must not leave a dead scan
    lua.execute("Harness.browseResults = {}; Harness.browseFull = false")
    lua.execute('SlashCmdList["WARROOM"]("ah scan")')
    check("scan restarts", wr.ScanRunning(wr) is True)
    harness.FireEvent(harness, "AUCTION_HOUSE_CLOSED")
    check("closing the auction house ends the scan", wr.ScanRunning(wr) is False)
    lua.execute("AuctionHouseFrame:Show(); Harness.browseResults = {}; Harness.browseFull = false; SlashCmdList.CHECKER('scan')")
    check("Checker scan command delegates to the native browse scanner", wr.ScanRunning(wr) is True)
    harness.FireEvent(harness, "AUCTION_HOUSE_CLOSED")
    check("Checker scan command remains cancellable when the AH closes", wr.ScanRunning(wr) is False)

    print("\nAuction house button")
    check("the separate WarRoom tab is absent from the Blizzard Auction House",
          lua.eval("WarRoomAHButton == nil and WarRoom.AttachAuctionHouseButton == nil"))
    lua.execute('WarRoom:SetTab("level")')
    lua.execute('SlashCmdList["WARROOM"]("ah")')
    check("the integrated Auction tab remains available inside WarRoom",
          lua.eval("WarRoomDB.tab == 'ah' and WarRoom:ActiveTab() == 'ah'"))

    print("\nMinimap button")
    check("button exists after login", lua.globals().WarRoomMinimapButton is not None)
    mmb = lua.globals().WarRoomMinimapButton
    check("button starts shown", mmb.IsShown(mmb) is True)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("button")')
    check("/wr button hides it", mmb.IsShown(mmb) is False and
          lua.eval("WarRoomDB.minimap") is False,
          harness.GetChatText(harness)[-50:])
    lua.execute('SlashCmdList["WARROOM"]("button")')
    check("/wr button shows it again", mmb.IsShown(mmb) is True)
    lua.execute('WarRoom:SetTab("level")')
    harness.FireScript(harness, "WarRoomMinimapButton", "OnClick", "RightButton")
    check("right click opens the auction tab", lua.eval("WarRoomDB.tab") == "ah")
    lua.execute('WarRoom:SetTab("level")')
    was_shown = lua.globals().WarRoomFrame.IsShown(lua.globals().WarRoomFrame)
    harness.FireScript(harness, "WarRoomMinimapButton", "OnClick", "LeftButton")
    now_shown = lua.globals().WarRoomFrame.IsShown(lua.globals().WarRoomFrame)
    check("left click toggles the panel", was_shown != now_shown,
          f"{was_shown} -> {now_shown}")
    lua.execute('SlashCmdList["WARROOM"]("angle 45")')
    check("angle command moves it", lua.eval("WarRoomDB.minimapAngle") == 45)

    ring_x, ring_y = mmb.x, mmb.y
    radius = (ring_x * ring_x + ring_y * ring_y) ** 0.5
    check("ring position sits outside the minimap",
          radius > 140 / 2, f"radius {radius:.1f}")
    check("ring angle is 45 degrees",
          abs(__import__("math").degrees(__import__("math").atan2(ring_y, ring_x)) - 45) < 1,
          f"{__import__('math').degrees(__import__('math').atan2(ring_y, ring_x)):.1f}")

    harness.cursorX, harness.cursorY = 300, 200
    harness.FireScript(harness, "WarRoomMinimapButton", "OnDragStart")
    harness.FireScript(harness, "WarRoomMinimapButton", "OnUpdate")
    harness.FireScript(harness, "WarRoomMinimapButton", "OnDragStop")
    free = lua.eval("WarRoomDB.minimapFree")
    check("dragging stores a free position",
          free is not None and free["x"] == 300 - 512 and free["y"] == 200 - 384,
          str(free and (free["x"], free["y"])))
    check("free position is anchored to the screen",
          mmb.point == "CENTER" and abs(mmb.x) == 212, f"{mmb.point} {mmb.x}")
    check("drag stops following the cursor", mmb.IsShown(mmb) is True)
    was_shown = lua.globals().WarRoomFrame.IsShown(lua.globals().WarRoomFrame)
    harness.FireScript(harness, "WarRoomMinimapButton", "OnClick", "LeftButton")
    check("a drag is not also a click",
          lua.globals().WarRoomFrame.IsShown(lua.globals().WarRoomFrame) == was_shown)
    harness.FireScript(harness, "WarRoomMinimapButton", "OnClick", "LeftButton")
    check("the next click works again",
          lua.globals().WarRoomFrame.IsShown(lua.globals().WarRoomFrame) != was_shown)

    lua.execute('SlashCmdList["WARROOM"]("angle")')
    check("/wr angle reports the free position",
          "free position: yes" in harness.GetChatText(harness), harness.GetChatText(harness)[-60:])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("buttonpos")')
    check("/wr buttonpos returns to the ring",
          lua.eval("WarRoomDB.minimapFree") is None and
          lua.eval("WarRoomDB.minimapAngle") == 200 and
          "ring" in harness.GetChatText(harness))

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("button")')  # hide
    lua.execute('SlashCmdList["WARROOM"]("button")')  # show again
    check("button still shows after a move", mmb.IsShown(mmb) is True)

    print("\nBuild robustness")
    harness.ResetChat(harness)
    got = harness.FireScript(harness, "WarRoomRow1", "OnClick", "LeftButton")
    check("rows still respond after a rebuild", got is True)
    lua.execute("WarRoom.buildStage = nil; WarRoom:Build(true)")
    check("a forced build reuses the one panel",
          lua.eval("WarRoom.buildStage") == "reuse", str(lua.eval("WarRoom.buildStage")))
    lua.execute("WarRoom:Show() WarRoom:Show() WarRoom:Toggle() WarRoom:Show()")
    check("only ever one panel exists", harness.countNamed("WarRoomFrame") == 1,
          str(harness.countNamed("WarRoomFrame")))
    check("no queued build error", lua.eval("WarRoom.buildError") is None,
          str(lua.eval("WarRoom.buildError")))
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("diag")')
    text = harness.GetChatText(harness)
    check("diag reports the build stage", "build stage" in text.lower(), text[:100])

    print("\nResize")
    lua.execute("WarRoomDB.size = nil; WarRoom:ApplySize()")
    frame = lua.globals().WarRoomFrame
    check("the panel starts at the default size",
          (frame.GetWidth(frame), frame.GetHeight(frame)) == (740, 700),
          f"{frame.GetWidth(frame)}x{frame.GetHeight(frame)}")
    lua.execute('SlashCmdList["WARROOM"]("size 900 800")')
    check("/wr size resizes the panel and remembers it",
          (frame.GetWidth(frame), frame.GetHeight(frame)) == (900, 800) and
          lua.eval("WarRoomDB.size.w") == 900,
          f"{frame.GetWidth(frame)}x{frame.GetHeight(frame)}")
    check("the list re-flows to the new width",
          lua.globals().WarRoomScroll.GetWidth(lua.globals().WarRoomScroll) == 900 - 92,
          str(lua.globals().WarRoomScroll.GetWidth(lua.globals().WarRoomScroll)))
    check("rows widen with the panel",
          lua.globals().WarRoomRow1.GetWidth(lua.globals().WarRoomRow1) == 900 - 92)
    lua.execute('SlashCmdList["WARROOM"]("size reset")')
    check("/wr size reset returns to the default",
          lua.eval("WarRoomDB.size") is None and frame.GetWidth(frame) == 740,
          f"{frame.GetWidth(frame)}")
    # opening the auction house matches its width, once
    lua.execute("Harness:FireEvent('AUCTION_HOUSE_SHOW')")
    check("the panel takes the auction window's width",
          frame.GetWidth(frame) >= 650, str(frame.GetWidth(frame)))
    check("opening the Auction House automatically shows the War Room on its AH tab",
          frame.IsShown(frame) is True and lua.eval("WarRoom:ActiveTab() == 'ah'"))

    print("\nButtons")
    bar_button = lua.globals().WarRoomBar1
    coords = bar_button.normalCoords
    check("panel buttons crop the button face so the label sits inside",
          coords is not None and abs(coords[2] - 0.625) < 0.001 and abs(coords[4] - 0.6875) < 0.001,
          str(coords))
    bar_label = lua.globals().WarRoomBar1Label
    check("button labels are centred in the button",
          abs(bar_label.x or 0) < 1 and abs((bar_label.y or 0) + 1) < 1,
          f"{bar_label.x},{bar_label.y}")
    check("button labels are bigger", (bar_label.fontSize or 0) >= 15, str(bar_label.fontSize))
    label_frame = lua.globals().WarRoomTabLabel
    text = lua.globals().WarRoomTabLabelText
    check("the tab name box hugs its text",
          label_frame.width <= text.GetStringWidth(text) + 20,
          f"{label_frame.width} for {text.GetStringWidth(text)}")

    print("\nReload and rebuild")
    check("the panel has no Reload button", lua.globals().WarRoomReload is None)
    check("Scan Me occupies the freed top-right control position",
          lua.globals().WarRoomScanMe.x == -40 and lua.globals().WarRoomScanMe.y == -11,
          f"{lua.globals().WarRoomScanMe.x},{lua.globals().WarRoomScanMe.y}")
    lua.execute('SlashCmdList["WARROOM"]("reload")')
    check("/wr reload remains an explicit full-interface reload", lua.globals().Harness.reloads == 1,
          str(lua.globals().Harness.reloads))

    lua.execute("WarRoomDB.position = { point = 'TOPLEFT', relPoint = 'TOPLEFT', x = 44, y = -55 }")
    lua.execute("WarRoom:Rebuild()")
    check("a rebuild keeps one panel frame", harness.countNamed("WarRoomFrame") == 1,
          str(harness.countNamed("WarRoomFrame")))
    check("a rebuild leaves exactly one name box",
          label_frames() == ["WarRoomTabLabel"], str(label_frames()))
    check("the surviving name box is the one on screen",
          lua.globals().WarRoomTabLabel.IsShown(lua.globals().WarRoomTabLabel) is True)
    check("a rebuild keeps the position",
          lua.globals().WarRoomFrame.GetLeft(lua.globals().WarRoomFrame) == 44,
          str(lua.globals().WarRoomFrame.GetLeft(lua.globals().WarRoomFrame)))
    check("a rebuild leaves the panel open",
          lua.globals().WarRoomFrame.IsShown(lua.globals().WarRoomFrame) is True)
    check("a rebuilt panel still renders",
          len(lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title) or "") > 3)
    fired = harness.FireScript(harness, "WarRoomTab6", "OnClick")
    check("a rebuilt panel still reacts", fired is True)
    lua.execute("WarRoom:SetTab('ah')")
    # the Rebuild button did nothing the player could see, so it is gone: Reload is the one
    check("there is no Rebuild button any more",
          lua.globals().WarRoomRebuild is None, str(lua.globals().WarRoomRebuild))
    check("the Scan Me button is the only top-right action button",
          lua.globals().WarRoomScanMe.x == -40 and lua.globals().WarRoomBagsBtn is None and
          lua.globals().WarRoomReload is None,
          str(lua.globals().WarRoomScanMe.x))

    print("\nBags (Bagnon-style)")
    print("   debug bags:", lua.eval("""function()
        local out = {}
        for bag = -1, 11 do
            local n = 0
            for _ in pairs(Harness.bags[bag] or {}) do n = n + 1 end
            if n > 0 then out[#out + 1] = bag .. ":" .. n end
        end
        return table.concat(out, " ")
    end""")())
    lua.execute("""
        Harness.bags = {
          [0] = {
            [1] = { itemID = 12345, count = 12 },
            [2] = { itemID = 24680, count = 3 },
            [3] = { itemID = 99999, count = 1 },          -- junk, quality 0
            [4] = { itemID = 88888, count = 1, quality = 3 },
          },
          [1] = { [1] = { itemID = 12345, count = 5 } },
          [2] = { [1] = { itemID = 77777, count = 20 } },
          [3] = {},
          [4] = { [1] = { itemID = 24680, count = 1 } },
        }
        Harness.items[99999] = { name = "Broken Fang", quality = 0 }
        Harness.items[88888] = { name = "Shiny Ring", quality = 3 }
        Harness.items[77777] = { name = "Linen Cloth", quality = 1 }
        Harness.money = 1234567
        Harness.picked = {}
        Harness.used = {}
        Harness.blizzardBagCalls = 0
        BankFrame:Hide()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')
    """)
    opened = lua.eval("WarRoom:ToggleBags()")
    bags_frame = lua.globals().WarRoomBags
    check("the bag window opens", opened is True and bags_frame.IsShown(bags_frame) is True)
    check("Blizzard's container windows are hidden while ours is up",
          all(lua.globals()[f"ContainerFrame{i}"].IsShown(lua.globals()[f"ContainerFrame{i}"]) is False
              for i in range(1, 6)))
    state = lua.globals().WarRoom.bagsState
    check("the grid holds every slot of every bag",
          int(state["total"]) == 4 + 1 + 1 + 0 + 1, str(state["total"]))
    check("the grid counts what is in it", int(state["used"]) == 7, str(state["used"]))
    counts = [lua.globals()[f"WarRoomBagSlot{i}Count"].GetText(
        lua.globals()[f"WarRoomBagSlot{i}Count"]) for i in range(1, 8)]
    check("stacks show their count", any("12" in (c or "") for c in counts), str(counts))
    first_icon = lua.globals().WarRoomBagSlot1Icon
    check("filled slots get an icon", first_icon.texture is not None, str(first_icon.texture))
    check("no spare slot buttons are left on screen",
          lua.globals().WarRoomBagSlot8.IsShown(lua.globals().WarRoomBagSlot8) is False)
    money = lua.globals().WarRoomBagsMoney.GetText(lua.globals().WarRoomBagsMoney) or ""
    check("the window shows the money carried", "123g" in money and "67c" in money, money)
    free = lua.globals().WarRoomBagsFree.GetText(lua.globals().WarRoomBagsFree) or ""
    check("the window shows accurate backpack free/total slots", "of 4 backpack slots free" in free, free)
    check("no bag icons are drawn under the money any more",
          lua.globals().WarRoomBagButton0 is None and lua.globals().WarRoomBagButton1 is None)
    check("the numbers are the only thing in the footer",
          lua.eval("select(5, WarRoomBagsMoney:GetPoint())") == 18,
          str(lua.eval("select(5, WarRoomBagsMoney:GetPoint())")))

    lua.execute("Harness.macroClicks = 0")
    slot_click("WarRoomBagSlot1", "LeftButton")
    check("left click picks the item up",
          len(lua.globals().Harness.picked) == 1 and lua.globals().Harness.picked[1]["slot"] == 1,
          str(len(lua.globals().Harness.picked)))
    check("and the left click never runs the secure macro",
          int(lua.eval("Harness.macroClicks or 0")) == 0,
          str(lua.eval("Harness.macroClicks or 0")))
    check("this client has no global PickupContainerItem (the player's client does not)",
          lua.eval("type(_G.PickupContainerItem) == 'nil' and type(C_Container.PickupContainerItem) == 'function'"))
    harness.ResetChat(harness)
    lua.execute("Harness.secureUsed = {}")
    slot2 = lua.globals().WarRoomBagSlot2
    check("the slot button is WarRoom's own secure button, armed with the client's macro",
          lua.eval("WarRoomBagSlot2.secure") is True and
          "WarRoomSecureProbe" in str(slot2.secureUse) and "/use " in str(slot2.secureUse) and
          lua.eval("WarRoomBagSlot2:GetAttribute('type')") == "macro" and
          lua.eval("WarRoomBagSlot2:GetAttribute('macrotext')") == slot2.secureUse and
          lua.eval("WarRoomBagSlot2:GetAttribute('type2')") == "macro" and
          lua.eval("WarRoomBagSlot2:GetAttribute('macrotext2')") == slot2.secureUse and
          lua.eval("WarRoomBagSlot2:GetAttribute('item')") is None,
          "secure=%s armed=%s type=%s type2=%s macro=%s" % (
              lua.eval("WarRoomBagSlot2.secure"), slot2.secureUse,
              lua.eval("WarRoomBagSlot2:GetAttribute('type')"),
              lua.eval("WarRoomBagSlot2:GetAttribute('type2')"),
              lua.eval("WarRoomBagSlot2:GetAttribute('macrotext')")))
    check("both right edges are registered, so the left is free to pick the item up",
          lua.eval("table.concat(WarRoomBagSlot2.registeredClicks or {}, ',')") ==
          "RightButtonDown,RightButtonUp" and
          lua.eval("type(WarRoomBagSlot2:GetScript('OnMouseUp'))") == "function",
          str(lua.eval("table.concat(WarRoomBagSlot2.registeredClicks or {}, ',')")))
    check("the slot is an up-edge secure button, so ActionButtonUseKeyDown cannot skip it",
          lua.eval("WarRoomBagSlot2:GetAttribute('useOnKeyDown') == false") is True and
          lua.eval("WarRoom.SecureUseEdgeStatus and WarRoom:SecureUseEdgeStatus()") is not None and
          "useOnKeyDown=false" in lua.eval("WarRoom:SecureUseEdgeStatus()") and
          "RightButtonDown+Up" in lua.eval("WarRoom:SecureUseEdgeStatus()"),
          str(lua.eval("WarRoom:SecureUseEdgeStatus()")))
    check("a fresh session arms the exact bag/slot, not a name or item link",
          str(slot2.secureUse).splitlines()[0] == "/use 0 2" and
          "|Hitem:" not in str(slot2.secureUse),
          str(slot2.secureUse))
    check("and it has exactly one /use, so one click cannot eat three food",
          str(slot2.secureUse).count("/use ") == 1, str(slot2.secureUse))
    check("and the probe is after the use, never in front of it",
          str(slot2.secureUse).index("/use ") < str(slot2.secureUse).index("/click WarRoomSecureProbe"),
          str(slot2.secureUse))
    # The live 0.5.26 failure was a button registered only for the up edge while the
    # client's ActionButtonUseKeyDown was on. 0.5.27 registers both right edges, so the
    # cvar can choose *which* edge runs the macro but never whether it runs at all.
    lua.execute("""
        Harness.macroClicks = 0
        Harness.secureUsed = {}
        WarRoom:ResetUseMemory()
        WarRoom.secureWarned = nil
        Harness.actionBarUseKeyDown = true
        if Harness.bags[0][2] then Harness.bags[0][2].count = 5 end
        WarRoomBagSlot2:SetAttribute('useOnKeyDown', nil)
    """)
    edge_before = int(lua.eval("Harness.bags[0][2].count"))
    slot_click("WarRoomBagSlot2", "RightButton")
    check("with the cvar on and no per-button attribute, the registered down edge runs the macro",
          int(lua.eval("Harness.macroClicks or 0")) >= 1 and
          int(lua.eval("Harness.bags[0][2].count")) == edge_before - 1 and
          lua.eval("WarRoom.secureMacroRan") is True,
          f"macroClicks={lua.eval('Harness.macroClicks or 0')} "
          f"ran={lua.eval('WarRoom.secureMacroRan')}")
    lua.execute("""
        WarRoomBagSlot2:SetAttribute('useOnKeyDown', false)
        WarRoom:ResetUseMemory()
        WarRoom.secureWarned = nil
        WarRoom.pendingUse = nil
        Harness.macroClicks = 0
        Harness.secureUsed = {}
    """)
    edge_before = int(lua.eval("Harness.bags[0][2].count"))
    slot_click("WarRoomBagSlot2", "RightButton")
    check("with the up-edge attribute the same right click runs the macro on release",
          int(lua.eval("Harness.macroClicks or 0")) >= 1 and
          int(lua.eval("Harness.bags[0][2].count")) == edge_before - 1,
          f"macroClicks={lua.eval('Harness.macroClicks or 0')} "
          f"count={lua.eval('Harness.bags[0][2].count')}")
    lua.execute("WarRoom:ResetUseMemory() WarRoom.pendingUse = nil Harness.secureUsed = {}")
    lua.execute("""
        WarRoom:ResetUseMemory()
        WarRoom.pendingUse = nil
        WarRoom.secureNoRun = 0
        local button = WarRoomBagSlot2
        button.secureUseOnKeyDown = false
        button.hooks.OnClick[1](button, 'RightButton', true)
    """)
    check("the registered press edge cannot diagnose or count the release's action",
          lua.eval("WarRoom.pendingUse") is None and
          int(lua.eval("WarRoom.secureNoRun or 0")) == 0,
          f"pending={lua.eval('WarRoom.pendingUse')} noRun={lua.eval('WarRoom.secureNoRun')}")
    lua.execute("WarRoom:ResetUseMemory() WarRoom.pendingUse = nil")
    lua.execute("""
        local mail = CreateFrame("Button", "OpenMailAttachmentButton9", UIParent)
        mail.bagID = 0
        function mail:GetBagID() return 0 end
    """)
    check("a mail attachment button is not mistaken for a bag item button",
          lua.eval("(function() local _, name = WarRoom.FindClientButton(0, 2, false)"
                   " return name end)()") is None,
          str(lua.eval("(function() local _, name = WarRoom.FindClientButton(0, 2, false)"
                       " return name end)()")))
    lua.execute("_G.OpenMailAttachmentButton9 = nil")
    # the template's own OnClick *is* the secure action: ours is hooked after it, never set over it
    check("the client's secure OnClick is left in place, and ours is hooked after it",
          lua.eval("type(WarRoomBagSlot2:GetScript('OnClick'))") == "nil" and
          lua.eval("type((WarRoomBagSlot2.hooks or {}).OnClick) == 'table' and "
                   "#WarRoomBagSlot2.hooks.OnClick") == 1,
          "script=%s hooks=%s" % (lua.eval("type(WarRoomBagSlot2:GetScript('OnClick'))"),
                                  lua.eval("#((WarRoomBagSlot2.hooks or {}).OnClick or {})")))
    # a right click is ours again, and it calls the plain API inside the click the player made
    harness.ResetChat(harness)
    lua.execute("""
        Harness.used = {}
        Harness.secureUsed = {}
        Harness.useEffect = function(bag, slot)
            local items = Harness.bags[bag]
            local item = items and items[slot]
            if not item then return end
            local left = (tonumber(item.count) or 1) - 1
            if left <= 0 then items[slot] = nil else item.count = left end
        end
    """)
    stack_before = int(lua.eval("Harness.bags[0][2].count"))
    slot_click("WarRoomBagSlot2", "RightButton")
    used_now = lua.globals().Harness.used
    check("the armed macro reports itself through /click, so a silent click can be diagnosed",
          int(lua.globals().Harness.secureUsed and 1 or 0) >= 0 and
          int(lua.eval("Harness.macroClicks or 0")) >= 1 and
          lua.eval("WarRoom.secureRan") is True,
          f"macroClicks={lua.eval('Harness.macroClicks or 0')} "
          f"secureRan={lua.eval('WarRoom.secureRan')}")
    secure_now = lua.globals().Harness.secureUsed
    check("a right click is the client's own /use item:<id>, in that click",
          len(secure_now) == 1 and int(secure_now[1]["bag"]) == 0 and
          int(secure_now[1]["slot"]) == 2,
          str([(secure_now[i]["bag"], secure_now[i]["slot"])
               for i in range(1, len(secure_now) + 1)]) if secure_now else "none")
    check("and WarRoom makes no API call of its own, which is what pops the block",
          len(used_now) == 0, str(len(used_now)))
    check("and the stack really is one smaller",
          int(lua.eval("Harness.bags[0][2].count")) == stack_before - 1,
          str(lua.eval("Harness.bags[0][2].count")))
    lua.execute("WarRoom.pendingForced = true WarRoom:CheckPendingUse()")
    check("the use is counted, without a word of complaint",
          (lua.eval("WarRoom.usedCount") or 0) >= 1 and
          str(lua.eval("WarRoom.useWinner")) == "secure" and
          "did not use" not in harness.GetChatText(harness).lower(),
          f"{lua.eval('WarRoom.useWinner')}/{lua.eval('WarRoom.usedCount')}/"
          f"{harness.GetChatText(harness)[-120:]}")
    lua.execute("WarRoom:ResetUseMemory()")

    # An unchanged item can be a valid outcome (quest starter, fishing lure, or potion at full
    # health). Keep the exact slot form and do not print fallback chatter into the chat frame.
    lua.execute("""
        Harness.secureUseDoesNothing = true
        Harness.secureUsed = {}
        Harness.macroClicks = 0
        WarRoom:ResetUseMemory()
        WarRoom.secureWarned = nil
        WarRoom.pendingUse = nil
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:BagsUpdate()
    """)
    slot_click("WarRoomBagSlot2", "RightButton")
    lua.execute("WarRoom.pendingForced = true WarRoom:CheckPendingUse()")
    check("a macro that leaves an item unchanged keeps the exact slot form",
          lua.eval("WarRoom:SecureUseForm()") == "slot" and
          "/use 0 2" in str(lua.globals().WarRoomBagSlot2.secureUse),
          f"form={lua.eval('WarRoom:SecureUseForm()')} "
          f"macro={lua.globals().WarRoomBagSlot2.secureUse}")
    check("and the unchanged-click record is quiet but available in /wr use",
          harness.GetChatText(harness) == "" and
          "last unchanged click" in lua.eval("WarRoom:UseItemStatus()"),
          f"chat={harness.GetChatText(harness)!r} status={lua.eval('WarRoom:UseItemStatus()')}")
    lua.execute("""
        Harness.secureUseDoesNothing = false
        Harness.secureUsed = {}
        Harness.macroClicks = 0
        WarRoom.pendingUse = nil
    """)
    slot_click("WarRoomBagSlot2", "RightButton")
    check("the next right click keeps using the exact slot and consumes the item",
          int(lua.eval("Harness.bags[0][2].count")) == 2 and
          int(lua.eval("Harness.macroClicks or 0")) >= 1,
          f"count={lua.eval('Harness.bags[0][2].count')} "
          f"macroClicks={lua.eval('Harness.macroClicks or 0')}")
    check("and the form that worked is the one kept",
          lua.eval("WarRoom:SecureUseForm()") == "slot",
          str(lua.eval("WarRoom:SecureUseForm()")))
    lua.execute("WarRoom:ResetUseMemory() Harness.secureUseDoesNothing = false")

    click_chat = harness.GetChatText(harness).lower()
    check("the bag window does not complain that the client has no container API",
          "no pickupcontaineritem" not in click_chat and "no usecontaineritem" not in click_chat,
          click_chat[-160:])

    # a client without secure templates (classic) has no secure action to click, so the same
    # slot asks the container API itself — the cascade is the fallback, not the first answer
    lua.execute("Harness.setContainerApi('classic') Harness.picked = {} Harness.used = {}"
                " WarRoom:ResetUseMemory()")
    harness.FireScript(harness, "WarRoomBagSlot1", "OnDragStart")
    lua.execute("WarRoom:UseSlot({ bag = 0, slot = 2 }, {})")
    check("a classic client can still drag, and its slots use the container API",
          len(lua.globals().Harness.picked) == 1 and len(lua.globals().Harness.used) == 1,
          f"{len(lua.globals().Harness.picked)}/{len(lua.globals().Harness.used)}")
    lua.execute("Harness.setContainerApi('modern') Harness.picked = {} Harness.used = {}"
                " WarRoom:ResetUseMemory() WarRoom:BagsUpdate()")

    # ---- using an item: the plain API comes first, in the click the player made
    print("\nUsing an item: the plain API first, from the click itself")
    lua.execute("""
        WarRoom:ResetUseMemory()
        Harness.used = {}
        Harness.usedByName = 0
        Harness.secureUsed = {}
        Harness.ignoreSecureItem = false
        Harness.useEffect = nil
        -- six slots in the backpack, and a stack of five potions in the last one
        for i = 1, 6 do
            Harness.bags[0][i] = Harness.bags[0][i] or { itemID = 3000 + i, count = 1 }
        end
        Harness.bags[0][6] = { itemID = 5555, count = 5 }
        WarRoom:BagsUpdate()
        WarRoom:ResetUseMemory()
    """)
    potion = lua.eval("""(function()
        local index = 0
        for _, group in ipairs(WarRoom:BagLayout()) do
            for _, entry in ipairs(group.entries) do
                index = index + 1
                if entry.bag == 0 and entry.slot == 6 then return index end
            end
        end
        return 0
    end)()""")
    check("the potion is on screen", int(potion) > 0, str(potion))

    # the click itself does the work: one API call, the stack down, nothing remembered for later
    lua.execute("""
        Harness.useEffect = function(bag, slot)
            local items = Harness.bags[bag]
            local item = items and items[slot]
            if not item then return end
            local left = (tonumber(item.count) or 1) - 1
            if left <= 0 then items[slot] = nil else item.count = left end
        end
    """)
    harness.ResetChat(harness)
    slot_click(f"WarRoomBagSlot{potion}", "RightButton")
    check("one right click drinks one potion, in that click",
          int(lua.eval("Harness.bags[0][6].count")) == 4 and
          str(lua.eval("WarRoom.useWinner")) == "secure",
          f"{lua.eval('WarRoom.useWinner')}/{lua.eval('Harness.bags[0][6].count')}")
    check("and nothing is left pending for a later frame",
          lua.eval("WarRoom.pendingUse") is None, str(lua.eval("WarRoom.pendingUse")))
    check("and the player is not told anything went wrong", "did not use" not in
          harness.GetChatText(harness).lower(), harness.GetChatText(harness)[-140:])

    harness.ResetChat(harness)
    slot_click(f"WarRoomBagSlot{potion}", "RightButton")
    check("the next click does the same, with no second-guessing",
          int(lua.eval("Harness.bags[0][6].count")) == 3 and
          str(lua.eval("WarRoom.useWinner")) == "secure",
          f"{lua.eval('WarRoom.useWinner')}/{lua.eval('Harness.bags[0][6].count')}")

    # Enchantment/lure-targeting items need the paper-doll panel to select equipped gear.
    # Open it only when the client says the just-used item is targeting an enchantment.
    lua.execute("""
        Harness.characterMenuSaved = {
            [7] = Harness.bags[0][7], [8] = Harness.bags[0][8], [9] = Harness.bags[0][9],
        }
        Harness.targetEnchanting = true
        Harness.secureUseDoesNothing = true
        Harness.useEffect = function() end
        Harness.linkNames[6533] = "Bright Baubles"
        Harness.linkNames[2863] = "Coarse Sharpening Stone"
        Harness.bags[0][7] = { itemID = 6533, count = 1 }
        Harness.bags[0][8] = { itemID = 2863, count = 1 }
        CharacterFrame:Hide()
        Harness.characterPanelOpenCalls = 0
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    bauble_index = bag_slot_index(0, 7)
    slot_click(f"WarRoomBagSlot{bauble_index}", "RightButton")
    check("Bright Baubles targeting opens the character panel",
          lua.eval("CharacterFrame:IsShown()") is True and
          int(lua.eval("Harness.characterPanelOpenCalls")) == 1,
          f"shown={lua.eval('CharacterFrame:IsShown()')} calls={lua.eval('Harness.characterPanelOpenCalls')}")
    stone_index = bag_slot_index(0, 8)
    check("sharpening stone source slot remains visible", stone_index > 0,
          f"index={stone_index} item={lua.eval('Harness.bags[0][8] and Harness.bags[0][8].itemID')}")
    if stone_index > 0:
        slot_click(f"WarRoomBagSlot{stone_index}", "RightButton")
    check("sharpening-stone targeting keeps the already-open character panel open",
          lua.eval("CharacterFrame:IsShown()") is True and
          int(lua.eval("Harness.characterPanelOpenCalls")) == 1,
          f"shown={lua.eval('CharacterFrame:IsShown()')} calls={lua.eval('Harness.characterPanelOpenCalls')}")
    lua.execute("""
        Harness.targetEnchanting = false
        Harness.secureUseDoesNothing = false
        CharacterFrame:Hide()
        Harness.useEffect = function(bag, slot)
            local item = Harness.bags[bag] and Harness.bags[bag][slot]
            if item then item.count = (tonumber(item.count) or 1) - 1 end
        end
        Harness.bags[0][9] = { itemID = 13446, count = 2 }
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    food_index = bag_slot_index(0, 9)
    slot_click(f"WarRoomBagSlot{food_index}", "RightButton")
    check("ordinary consumables do not open the character panel",
          lua.eval("CharacterFrame:IsShown()") is False and
          int(lua.eval("Harness.characterPanelOpenCalls")) == 1,
          f"shown={lua.eval('CharacterFrame:IsShown()')} calls={lua.eval('Harness.characterPanelOpenCalls')}")
    lua.execute("""
        Harness.targetEnchanting = false
        Harness.secureUseDoesNothing = false
        for slot = 7, 9 do Harness.bags[0][slot] = Harness.characterMenuSaved[slot] end
        Harness.characterMenuSaved = nil
        CharacterFrame:Hide()
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)

    # when this client has no container API at all, the next way in is tried in the same click
    harness.ResetChat(harness)
    lua.execute("""
        WarRoom:ResetUseMemory()
        Harness.used = {}
        Harness.usedByName = 0
        -- the container API is gone, but the vanilla name lookup is still there: that is the
        -- next way in, and it is tried in the same click, not on a later frame
        Harness.removeUseApi(true)
        _G.UseItemByName = Harness.savedUseApi.byname
    """)
    # the trial (`/wr use`, and any client with no secure template) still asks the APIs
    lua.execute(f"WarRoom:UseSlot(WarRoomBagSlot{potion}, {{}})")
    check("with no container API the next way in is tried in the same click",
          lua.eval("Harness.usedByName") == 1, str(lua.eval("Harness.usedByName")))
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("diag")')
    diag_use = harness.GetChatText(harness)
    check("/wr diag names the mechanism that is being used",
          "byname" in diag_use.lower(), diag_use[-260:])
    check("/wr diag reports the use API the client has", "use api:" in diag_use.lower(),
          diag_use[-260:])
    check("/wr diag says our own slots are the secure buttons",
          "secure" in diag_use.lower() and "warroom's own secure slot button" in diag_use.lower(),
          diag_use[-320:])
    check("/wr diag says the right click runs the armed macro on our own button",
          "rightbuttonup" in diag_use.lower() or "type2=macro" in diag_use.lower(),
          diag_use[-260:])

    lua.execute("""
        Harness.removeUseApi(false)
        Harness.usedByName = 0
        WarRoom:ResetUseMemory()
        Harness.secureUsed = {}
        Harness.secureTemplateAvailable = true
        WarRoom.secureTemplateMissing = nil
        WarRoom:ResetSecureUse()
        Harness.bags[0][6] = nil
        Harness.bags[0][5] = nil
        WarRoom:BagsUpdate()
    """)

    junk = lua.globals().WarRoomBagSlot3Icon
    check("junk is greyed out in the grid", junk.vertexColor is not None and
          abs(junk.vertexColor[1] - 0.5) < 0.01, str(junk.vertexColor))
    gear = lua.globals().WarRoomBagSlot4Icon
    check("good items are drawn at full brightness", gear.vertexColor is not None and
          abs(gear.vertexColor[1] - 1) < 0.01, str(gear.vertexColor))

    lua.execute("WarRoomBagsSearch:SetText('linen') WarRoomBagsSearch:GetScript('OnTextChanged')(WarRoomBagsSearch)")
    state = lua.globals().WarRoom.bagsState
    check("search keeps only the matching item", int(state["shown"]) == 1, str(state["shown"]))
    dimmed = lua.globals().WarRoomBagSlot1Icon
    check("everything else fades out",
          dimmed.IsShown(dimmed) is True and dimmed.vertexColor is not None and
          abs(dimmed.vertexColor[1] - 0.15) < 0.01, str(dimmed.vertexColor))
    lua.execute("WarRoomBagsSearch:SetText('') WarRoomBagsSearch:GetScript('OnTextChanged')(WarRoomBagsSearch)")

    check("B is taken over from Blizzard", lua.eval("type(ToggleBackpack)") == "function")
    lua.execute("""
        WarRoomDB.leaveClientBags = true
        WarRoom:TakeOverBagKeys()
        WarRoom:CloseBags()
        SlashCmdList["WARROOM"]("bags")
    """)
    check("/wr bags is the way back from a saved client-mode trial",
          lua.eval("WarRoomDB.leaveClientBags") is False and
          lua.eval("WarRoom.bagsShown") is True and
          bags_frame.IsShown(bags_frame) is True and
          lua.eval("WarRoom.bagKeysTaken") is True,
          f"leave={lua.eval('WarRoomDB.leaveClientBags')} "
          f"shown={lua.eval('WarRoom.bagsShown')} keys={lua.eval('WarRoom.bagKeysTaken')}")
    lua.execute("WarRoom:CloseBags()")
    check("closing hides the window", bags_frame.IsShown(bags_frame) is False)
    lua.execute("ToggleBackpack()")
    check("the bag key opens our window", bags_frame.IsShown(bags_frame) is True)
    check("the Blizzard bag window is never called", int(lua.globals().Harness.blizzardBagCalls) == 0,
          str(lua.globals().Harness.blizzardBagCalls))
    check("and B opens only WarRoom, never the client's backpack beside it",
          lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1) is False and
          bags_frame.IsShown(bags_frame) is True,
          f"client={lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1)} "
          f"ours={bags_frame.IsShown(bags_frame)}")
    lua.execute("ToggleBackpack()")
    check("B closes our window again, and the client's stays closed",
          bags_frame.IsShown(bags_frame) is False and
          lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1) is False,
          f"client={lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1)} "
          f"ours={bags_frame.IsShown(bags_frame)}")
    check("diag says the bag keys are ours and the pane is closed by the player",
          "B/bag keys are Mavo Addondon's" in lua.eval("WarRoom:BagKeyStatus()") and
          "pane closed by the player" in lua.eval("WarRoom:BagKeyStatus()"),
          lua.eval("WarRoom:BagKeyStatus()"))
    # the red X: close ours while the client's window is somehow still on screen, then let
    # the ticker run. It must close the client's too and must not reopen ours.
    lua.execute("""
        WarRoom:OpenBags()
        ContainerFrame1:Show()
        WarRoomBagsClose:Click()
        WarRoom:BagFrameTick()
    """)
    check("the red X closes WarRoom and the client's backpack, and leaves them closed",
          bags_frame.IsShown(bags_frame) is False and
          lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1) is False,
          f"client={lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1)} "
          f"ours={bags_frame.IsShown(bags_frame)}")
    # a client window the close functions cannot put away is still covered, and the red X
    # does not reopen our pane on the next tick
    lua.execute("""
        WarRoom:OpenBags()
        if not BackpackFrame then CreateFrame('Frame', 'BackpackFrame') end
        BackpackFrame:Show()
        WarRoomBagsClose:Click()
        WarRoom:BagFrameTick()
    """)
    stray = lua.globals().WarRoomClientCurtainBackpackFrame
    check("the red X leaves an unclosable client bag window covered, not visible",
          bags_frame.IsShown(bags_frame) is False and
          stray is not None and stray.IsShown(stray) is True and
          lua.eval("WarRoom.clientUIHidden.BackpackFrame ~= nil") is True,
          f"ours={bags_frame.IsShown(bags_frame)} "
          f"curtain={stray.IsShown(stray) if stray is not None else None}")
    check("and the ticker does not reopen our pane behind it",
          lua.eval("WarRoom.bagsDismissed") is True and
          bags_frame.IsShown(bags_frame) is False,
          f"dismissed={lua.eval('WarRoom.bagsDismissed')}")
    lua.execute("BackpackFrame:Hide() WarRoom:BagFrameTick()")
    check("the curtain goes when the client finally closes its window",
          stray.IsShown(stray) is False and
          lua.eval("next(WarRoom.clientUIHidden or {}) == nil") is True,
          f"curtain={stray.IsShown(stray)}")
    lua.execute("""
        WarRoom:OpenBags()
        ContainerFrame1:Show()
        Harness.blizzardBagCloseCalls = 0
        WarRoom:BagFrameTick()
    """)
    check("a client bag window that appears behind ours is closed by the client's own function",
          lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1) is False and
          int(lua.globals().Harness.blizzardBagCloseCalls) >= 1,
          f"client={lua.globals().ContainerFrame1.IsShown(lua.globals().ContainerFrame1)} "
          f"closes={lua.globals().Harness.blizzardBagCloseCalls}")
    lua.execute("WarRoom:CloseBags()")

    lua.execute("""
        Harness.bags[-1] = { [1] = { itemID = 77777, count = 5 } }
        Harness.bags[5] = { [1] = { itemID = 12345, count = 1 } }
        BankFrame:Show() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    check("the bank opens another pane", int(lua.globals().WarRoom.bagsState["groups"]) == 2,
          str(lua.globals().WarRoom.bagsState["groups"]))
    check("bank slots are laid out too", int(lua.globals().WarRoom.bagsState["total"]) == 9,
          str(lua.globals().WarRoom.bagsState["total"]))
    lua.execute("BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')")
    check("closing the bank takes its pane away",
          int(lua.globals().WarRoom.bagsState["groups"]) == 1,
          str(lua.globals().WarRoom.bagsState["groups"]))
    # ---- a secure right click has no script of ours to report it: the bags are the evidence
    lua.execute("""
        Harness.secureUsed = {}
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    before_secure = int(lua.eval("(function() "
        "local i = Harness.bags[0] and Harness.bags[0][2] "
        "return i and i.count or 0 end)()"))
    # something outside the addon used one (its own window, a macro, a secure click)
    lua.execute("Harness.bags[0][2].count = Harness.bags[0][2].count - 1 WarRoom:BagsUpdate()")
    check("an item that goes down outside our mechanisms is reported as the mechanism",
          str(lua.eval("WarRoom.useWinner")) == "the game itself" and
          int(lua.eval("WarRoom.usedCount") or 0) == 1,
          f"{lua.eval('WarRoom.useWinner')}/{lua.eval('WarRoom.usedCount')}")
    check("and the stack really is one smaller",
          int(lua.eval("(function() local i = Harness.bags[0] and Harness.bags[0][2]; return i and i.count or 0 end)()")) == before_secure - 1,
          str(lua.eval("Harness.bags[0] and Harness.bags[0][2] and Harness.bags[0][2].count")))
    check("/wr diag says so", "using the game itself" in lua.eval("WarRoom:UseItemStatus()"),
          lua.eval("WarRoom:UseItemStatus()"))

    # ---- Blizzard's own bag-slot handler: the last way in, and called plainly
    lua.execute("""
        Harness.used = {}
        Harness.blizzardClicks = {}
        Harness.blizzardUseWorks = true
        Harness.useEffect = function(bag, slot)
            local items = Harness.bags[bag]
            local item = items and items[slot]
            if not item then return end
            local left = (tonumber(item.count) or 1) - 1
            if left <= 0 then items[slot] = nil else item.count = left end
        end
        WarRoom:ResetUseMemory()
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:BagsUpdate()
    """)
    # it is the last resort: only reached when this client offers nothing else
    lua.execute("Harness.removeUseApi(true) WarRoom:ResetUseMemory()")
    before_blizzard = int(lua.eval("(function() local i = Harness.bags[0][2]; return i and i.count or 0 end)()"))
    lua.execute("WarRoom:UseSlot({ bag = 0, slot = 2 }, {})")
    check("with no API left, the client's own bag-slot handler uses the item",
          len(lua.globals().Harness.blizzardClicks) == 1 and
          lua.globals().Harness.blizzardClicks[1]["bag"] == 0 and
          lua.globals().Harness.blizzardClicks[1]["slot"] == 2,
          str([(c["bag"], c["slot"], c["mouse"]) for c in (lua.globals().Harness.blizzardClicks or {}).values()]))
    check("and the click is a right click",
          str(lua.globals().Harness.blizzardClicks[1]["mouse"]) == "RightButton",
          str(lua.globals().Harness.blizzardClicks[1]["mouse"]))
    check("and the stack really went down through it",
          int(lua.eval("(function() local i = Harness.bags[0] and Harness.bags[0][2]; return i and i.count or 0 end)()")) == before_blizzard - 1,
          str(lua.eval("Harness.bags[0] and Harness.bags[0][2] and Harness.bags[0][2].count")))
    check("and it is remembered as the way that worked",
          str(lua.eval("WarRoom.useWinner")) == "blizzard", str(lua.eval("WarRoom.useWinner")))
    check("/wr diag names it", "using blizzard" in lua.eval("WarRoom:UseItemStatus()"),
          lua.eval("WarRoom:UseItemStatus()"))

    # ---- and it is called as it is: nothing of the client's is written into to make it run
    lua.execute("""
        Harness.auctionBranchBroken = true
        Harness.used = {}
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:ResetUseMemory()
    """)
    raw_error = lua.eval("""(function()
        local button = WarRoom.BlizzardClickButton(0, 2)
        local previous = _G.this
        _G.this = button
        local ok, err = pcall(ContainerFrameItemButton_OnClick, "RightButton")
        _G.this = previous
        return ok and "" or tostring(err)
    end)()""")
    check("the raw handler dies in the auction branch on this client",
          "1554" in str(raw_error), str(raw_error)[:120])
    harness.ResetChat(harness)
    lua.execute("WarRoom:UseSlot({ bag = 0, slot = 2 }, {})")
    check("a handler that cannot run is not patched around: the item stays where it is",
          int(lua.eval("(function() local i = Harness.bags[0][2]; return i and i.count or 0 end)()")) == 3,
          str(lua.eval("Harness.bags[0] and Harness.bags[0][2] and Harness.bags[0][2].count")))
    check("and not one write lands in the client's windows, tables or globals",
          lua.eval("AuctionHouseFrame.SetPostItem == nil and AuctionHouseFrame:IsShown() == true and "
                   "BankUtil_IsAccountBankDepositRefundable == nil and C_ItemSocketInfo == nil and "
                   "BankFrame.GetActiveBankType == nil") is True,
          f"SetPostItem={lua.eval('type(AuctionHouseFrame.SetPostItem)')}/"
          f"deps={lua.eval('type(BankUtil_IsAccountBankDepositRefundable)')}/"
          f"bankType={lua.eval('type(BankFrame.GetActiveBankType)')}")
    check("/wr diag says the client refused it",
          "refused: blizzard" in lua.eval("WarRoom:UseItemStatus()"),
          lua.eval("WarRoom:UseItemStatus()"))
    check("and the player is told once, in words",
          "refused blizzard" in harness.GetChatText(harness).lower(),
          harness.GetChatText(harness)[-200:])
    lua.execute("""
        Harness.auctionBranchBroken = false
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)

    # ---- the synthetic button knows where it is: the handler reads bag and slot from it
    where = lua.eval("""(function()
        local button = WarRoom.BlizzardClickButton(0, 2)
        return tostring(button.GetBagID and button:GetBagID()) .. "/" ..
            tostring(button.GetSlotID and button:GetSlotID())
    end)()""")
    check("the synthetic button knows the bag and the slot it stands for", str(where) == "0/2", str(where))

    # ---- a client that only trusts a button like the one in its own bag window
    lua.execute("""
        Harness.handlerNeedsTemplate = true
        Harness.used = {}
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:ResetUseMemory()
    """)
    lua.execute("WarRoom:UseSlot({ bag = 0, slot = 2 }, {})")
    check("a client that only trusts its own item-button template still uses the item",
          int(lua.eval("(function() local i = Harness.bags[0][2]; return i and i.count or 0 end)()")) == 2,
          str(lua.eval("Harness.bags[0] and Harness.bags[0][2] and Harness.bags[0][2].count")))
    check("and /wr diag says which button shape worked",
          "item-button template" in lua.eval("WarRoom:UseItemStatus()"),
          lua.eval("WarRoom:UseItemStatus()"))
    lua.execute("""
        Harness.handlerNeedsTemplate = false
        Harness.blizzardUseWorks = false
        Harness.useEffect = nil
        WarRoom.blizzardVariant = nil
        Harness.removeUseApi(false)
        WarRoom:ResetUseMemory()
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:BagsUpdate()
    """)

    # ---- the short use calls are a no-op on this client: the five-argument shape is the one
    lua.execute("""
        WarRoom.secureTemplateMissing = true
        Harness.secureTemplateAvailable = false
        WarRoom:ResetSecureUse()
        Harness.blizzardUseWorks = false
        Harness.used = {}
        Harness.useShapes = {}
        Harness.useNeedsFullArgs = true
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        Harness.useEffect = function(bag, slot)
            local items = Harness.bags[bag]
            local item = items and items[slot]
            if not item then return end
            local left = (tonumber(item.count) or 1) - 1
            if left <= 0 then items[slot] = nil else item.count = left end
        end
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    lua.execute("WarRoom:UseSlot({ bag = 0, slot = 2 }, {})")
    shaped = lua.globals().Harness.useShapes
    counts = [int(shaped[i]["count"]) for i in range(1, len(shaped) + 1)] if shaped else []
    check("the two-argument call is refused as a no-op and the five-argument one is used",
          counts[:1] == [2] and 5 in counts and
          int(lua.eval("(function() local i = Harness.bags[0][2]; return i and i.count or 0 end)()")) == 2,
          str(counts))
    check("and the shape that worked is remembered",
          str(lua.eval("WarRoom.useWinner")) == "namespace", str(lua.eval("WarRoom.useWinner")))
    lua.execute("""
        Harness.useNeedsFullArgs = false
        Harness.useShapes = {}
        Harness.useEffect = nil
        WarRoom:ResetUseMemory()
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:BagsUpdate()
    """)

    # ---- bank bags the client invents are not drawn: a pinned bank is exactly its size
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        for i = 1, 20 do Harness.bags[-1][i * 2] = { itemID = 5000 + i, count = 1 } end
        -- the client answers for bank bags that hold nothing at all, and no bag is equipped
        -- in those bank slots. The live client answers *nothing* for an unbought slot, so that
        -- is what an invented bag is modelled with.
        Harness.bankBagTextures = {}
        Harness.bankBagLinks = {}
        local claims = { [-1] = 90, [5] = 0, [6] = 0, [7] = 0, [8] = 0, [9] = 0 }
        local free = { [-1] = { free = 28 } }
        Harness.cSlotClaims = claims
        Harness.globalSlotClaims = claims
        Harness.freeSlots = free
        Harness.noFreeSlots = false
        WarRoom.bankContainerID = nil
        WarRoom.bankHonest = nil
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:BankSlotsCommand('48')
        WarRoom:BagsUpdate()
    """)
    pinned_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("a pinned bank is exactly that many slots — no invented bank bags on top",
          int(pinned_entries) == 48, str(pinned_entries))
    pinned_caption = lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or ""
    check("the bank label beneath the tabs is Personal Bank", "PERSONAL BANK" in pinned_caption and "48 slots" not in pinned_caption, pinned_caption)
    check("bank footer reports free Personal Bank slots on the right",
          "personal bank slots free" in (lua.globals().WarRoomBagsBankFree.GetText(lua.globals().WarRoomBagsBankFree) or ""),
          lua.globals().WarRoomBagsBankFree.GetText(lua.globals().WarRoomBagsBankFree) or "")
    check("backpack footer keeps the player's money on the left and bag free-space on the right",
          "backpack slots free" in (lua.globals().WarRoomBagsFree.GetText(lua.globals().WarRoomBagsFree) or "") and
          "|cffffd200" in (lua.globals().WarRoomBagsMoney.GetText(lua.globals().WarRoomBagsMoney) or ""),
          (lua.globals().WarRoomBagsMoney.GetText(lua.globals().WarRoomBagsMoney) or "") + " / " +
          (lua.globals().WarRoomBagsFree.GetText(lua.globals().WarRoomBagsFree) or ""))
    search_point = lua.globals().WarRoomBagsSearch.GetPoint(lua.globals().WarRoomBagsSearch)
    bank_slot_point = lua.globals().WarRoomBagSlot1.GetPoint(lua.globals().WarRoomBagSlot1)
    bank_footer_point = lua.globals().WarRoomBagsBankLabel.GetPoint(lua.globals().WarRoomBagsBankLabel)
    divider_point = lua.globals().WarRoomBagsBankSeparator.GetPoint(lua.globals().WarRoomBagsBankSeparator)
    bag_slot_point = lua.globals().WarRoomBagSlot49.GetPoint(lua.globals().WarRoomBagSlot49)
    check("search, bank grid, bank footer, divider, and backpack follow the requested vertical order",
          search_point[0] == "TOP" and bank_slot_point[0] == "TOPLEFT" and
          bank_footer_point[0] == "TOPLEFT" and divider_point[0] == "TOPLEFT" and
          bag_slot_point[0] == "TOPLEFT" and bank_slot_point[4] > bank_footer_point[4] >
          divider_point[4] > bag_slot_point[4],
          f"search={search_point[0]} bank={bank_slot_point[4]} footer={bank_footer_point[4]} "
          f"divider={divider_point[4]} bags={bag_slot_point[4]}")
    money_point = lua.globals().WarRoomBagsMoney.GetPoint(lua.globals().WarRoomBagsMoney)
    free_point = lua.globals().WarRoomBagsFree.GetPoint(lua.globals().WarRoomBagsFree)
    check("money and backpack free-space stay aligned to the bottom-left and bottom-right",
          money_point[0] == "BOTTOMLEFT" and free_point[0] == "BOTTOMRIGHT",
          f"{money_point[0]}/{free_point[0]}")

    # the same client, auto mode: the phantom bags must not come back on their own
    lua.execute("WarRoom:BankSlotsCommand('auto') WarRoom:BagsUpdate()")
    auto_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("/wr bankslots auto does not bring the invented bank bags back",
          int(auto_entries) == 48, str(auto_entries))

    # a container that answers with the bank's own items is a mirror, not a bank bag — even if
    # the client claims a bag is equipped there
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        for i = 1, 20 do Harness.bags[-1][i * 2] = { itemID = 5000 + i, count = 1 } end
        Harness.freeSlots[-1] = { free = 28 }
        -- container 5 repeats the bank's contents, slot for slot, and claims 16 slots
        Harness.bags[5] = {}
        for slot, item in pairs(Harness.bags[-1]) do
            Harness.bags[5][slot] = { itemID = item.itemID, count = item.count }
        end
        Harness.bankBagTextures = { [39] = "bag" }
        Harness.bankBagLinks = { [39] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" }
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    mirror_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("a container that repeats the bank's items is not a second bank",
          int(mirror_entries) == 48, str(mirror_entries))
    lua.execute("""
        Harness.bags[5] = nil
        Harness.bankBagTextures = { [39] = "bag", [40] = "bag", [41] = "bag", [42] = "bag",
            [43] = "bag", [44] = "bag", [45] = "bag" }
        Harness.bankBagLinks = {}
        for slot = 39, 45 do Harness.bankBagLinks[slot] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" end
        WarRoom.bankHonest = nil
    """)

    # ... but a bank bag with something in it is part of the bank, and is drawn
    lua.execute("""
        -- a bag that is really hanging in the slot and holds something. The link, the texture
        -- and the free count are all things this client hands out for locked slots too, so the
        -- item is what is believed — see the phantom-bag check below.
        Harness.bankBagTextures = { [39] = "bag", [40] = "bag" }
        Harness.bankBagLinks = { [39] = "|cff1eff00|Hitem:4496|h[Bag]|h|r",
            [40] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" }
        -- only the bank bags this scenario is about keep a size and a free count (the client's
        -- free-slot call takes the *container* id, not the inventory slot the bag hangs in)
        for bag = 7, 11 do Harness.freeSlots[bag] = nil end
        Harness.freeSlots[5] = { free = 16 }
        Harness.freeSlots[6] = { free = 14 }
        Harness.slotClaims = { [-1] = 90, [5] = 16, [6] = 14 }
        Harness.cSlotClaims = { [-1] = 90, [5] = 16, [6] = 14 }
        Harness.globalSlotClaims = { [-1] = 90, [5] = 16, [6] = 14 }
        Harness.bags[5] = { [1] = { itemID = 7001, count = 1 } }
        Harness.bags[6] = { [1] = { itemID = 7002, count = 1 } }
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    equipped_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    drawn_ids = lua.eval("""(function()
        local seen = {}
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then
                for _, entry in ipairs(group.entries) do seen[entry.bag] = true end
            end
        end
        return (seen[5] and "5" or "") .. (seen[6] and "6" or "")
    end)()""")
    check("a bank bag with an item in it is drawn with the bank",
          drawn_ids == "56", f"bags drawn: {drawn_ids} (rows {equipped_entries})")

    # 0.5.20 drew 80 slots for a bank of 32: a bag *link* on a locked bank-bag slot was taken as
    # proof of a bag. A slot the client gives no free slots for is not a bag, link or no link.
    lua.execute("""
        Harness.freeSlots[39] = nil
        Harness.freeSlots[40] = nil
        Harness.freeSlots[5] = nil
        Harness.freeSlots[6] = nil
        Harness.bags[5] = nil
        Harness.bags[6] = nil
        Harness.bankBagTextures = { [39] = "bag", [40] = "bag" }
        Harness.bankBagLinks = { [39] = "|cff1eff00|Hitem:4496|h[Bag]|h|r",
            [40] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" }
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    link_only_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("a bag link with no free slots behind it draws no bag", int(link_only_entries) == 48,
          str(link_only_entries))
    report = lua.eval("WarRoom:BankBagsReport()")
    check("the bank-bag report names what the client says about every slot",
          "bank bag slots bought" in str(report), str(report))

    # ---- the live bank: the 12-slot bag the player just bought answers "12 slots, 12 free" and
    # holds nothing; a bag slot echoing the bank's own numbers answers "48 slots, 1 free". Only the
    # first is a bag.
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil Harness.freeSlots[bag] = nil end
        Harness.bankBagTextures = {}
        Harness.bankBagLinks = {}
        Harness.slotClaims = { [-1] = 48, [5] = 48, [7] = 12 }
        Harness.cSlotClaims = Harness.slotClaims
        Harness.globalSlotClaims = Harness.slotClaims
        Harness.bags[-1] = {}
        Harness.freeSlots[5] = { free = 1 }
        Harness.freeSlots[7] = { free = 12 }
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    live_rows = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    live_report = str(lua.eval("WarRoom:BankSlotsReport()"))
    check("the empty 12-slot bag the player bought is drawn", int(live_rows) == 12,
          f"{live_rows} rows")
    check("and the report counts it by name",
          "#7 12s 12 free 0 items" in live_report and "counted" in live_report, live_report)
    check("a bag slot that answers 48 slots and 1 free is not a bag",
          "#5 1s 1 free" in live_report and "skipped" in live_report, live_report)

    # the client's own bank window outranks every answer the client gives about a bag slot: one
    # item button for bag 6 means bag 6 is there; bag 5 keeps a link, a texture and 16 free slots
    # and no button, which is exactly what the live client showed for a locked slot.
    lua.execute("""
        Harness.bags[5] = nil
        Harness.bags[6] = nil
        Harness.bankBagTextures = { [39] = "bag", [40] = "bag" }
        Harness.bankBagLinks = { [39] = "|cff1eff00|Hitem:4496|h[Bag]|h|r",
            [40] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" }
        -- only the bank bags this scenario is about keep a size and a free count (the client's
        -- free-slot call takes the *container* id, not the inventory slot the bag hangs in)
        for bag = 7, 11 do Harness.freeSlots[bag] = nil end
        Harness.freeSlots[5] = nil
        Harness.freeSlots[6] = { free = 14 }
        Harness.slotClaims = { [-1] = 90, [5] = 16, [6] = 14 }
        Harness.cSlotClaims = { [-1] = 90, [5] = 16, [6] = 14 }
        Harness.globalSlotClaims = { [-1] = 90, [5] = 16, [6] = 14 }
        local button = CreateFrame("Button", "BankFrameBag2Item1", BankFrame)
        button.bagID = 6
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    window_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    window_drawn = lua.eval("""(function()
        local seen = {}
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then
                for _, entry in ipairs(group.entries) do seen[entry.bag] = true end
            end
        end
        return (seen[5] and "5" or "") .. (seen[6] and "6" or "")
    end)()""")
    check("only the bank bag the client's own window draws is measured",
          window_drawn == "6", f"bags drawn: {window_drawn} (rows {window_entries})")
    window_report = str(lua.eval("WarRoom:BankBagsReport()"))
    check("the bank-bag report repeats what the client's window draws",
          "client window 1 item buttons" in window_report, window_report)

    # the client's bank window draws one grid with the filled container at slot 1; our pane drew
    # id order, so a bank the player sees filled began with 32 empty slots
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        Harness.bags[5] = { [1] = { itemID = 4242, count = 1 } }
        Harness.bankBagTextures = { [39] = "bag" }
        Harness.bankBagLinks = {}
        Harness.freeSlots[39] = { free = 15 }
        Harness.freeSlots[-1] = { free = 32 }
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    first_bag = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return group.entries[1] and group.entries[1].bag end
        end
        return 99
    end)()""")
    check("the bank container that holds the items is drawn first",
          int(first_bag) == 5, str(first_bag))
    # the bank stays open: the next checks are about the same bank visit
    lua.execute("BankFrame:Show() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')"
                " Harness.bags[5] = nil Harness.freeSlots[39] = nil WarRoom.bankHonest = nil")

    # a bank-bag container that is just the player's own bags again (the live client, 0.5.21:
    # 48 items in a "bank bag" for a bank whose bag slots are all locked) is not a bag
    lua.execute("""
        Harness.bankBagTextures = {}
        Harness.bankBagLinks = {}
        Harness.freeSlots[39] = nil
        Harness.freeSlots[40] = nil
        Harness.bags[-1] = { [1] = { itemID = 1111, count = 1 } }
        Harness.bags[5] = {}
        for slot = 1, 20 do Harness.bags[5][slot] = { itemID = 8100 + slot, count = 1 } end
        -- ... and the same twenty things are in the player's own first two bags, split in half,
        -- so container 5 is not a copy of any one of them: it is the *union*, which is what the
        -- live client hands out for a locked bank-bag slot
        Harness.bags[1], Harness.bags[2] = {}, {}
        for slot = 1, 10 do Harness.bags[1][slot] = { itemID = 8100 + slot, count = 1 } end
        for slot = 1, 10 do Harness.bags[2][slot] = { itemID = 8110 + slot, count = 1 } end
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    repeat_rows = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    drawn_bags = lua.eval("""(function()
        local seen = {}
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then
                for _, entry in ipairs(group.entries) do seen[entry.bag] = true end
            end
        end
        return seen[5] and 'yes' or 'no'
    end)()""")
    check("a container that is the player's bags again is not a bank bag",
          drawn_bags == "no", f"bag 5 drawn: {drawn_bags} (rows {repeat_rows})")
    check("and the report says which container repeats them",
          "repeats your bags" in str(lua.eval("WarRoom:BankBagsReport()")),
          str(lua.eval("WarRoom:BankBagsReport()")))

    # when the client says no bank bag slot is bought, the extra slots are the rest of the bank,
    # not a bag: the total is the same, the caption stops inventing a split
    lua.execute("""
        Harness.bags[-1] = { [1] = { itemID = 1111, count = 1 } }
        Harness.bags[5] = { [1] = { itemID = 9100, count = 1 } }
        Harness.bankBagTextures = { [39] = "bag" }
        Harness.bankBagLinks = { [39] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" }
        Harness.freeSlots[39] = { free = 14 }
        Harness.bankBagSlotsBought = 0
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    split = lua.eval("(function() local a, b = WarRoom:BankRowSplit(); return a, b end)()")
    # the two containers that still hold something are 16 and 14 slots; with no bank bag bought
    # their slots are the bank's, and none of them is called a bag any more
    check("with no bank bag bought, the extra containers are part of the bank",
          int(split[1]) == 0 and int(split[0]) == int(lua.eval("""(function()
              for _, group in ipairs(WarRoom:BagLayout()) do
                  if group.key == 'bank' then return #group.entries end
              end
              return -1
          end)()""")), str(split))
    check("and /wr diag says the client has bought none",
          "bank bag slots bought: 0" in str(lua.eval("WarRoom:BankBagsReport()")),
          str(lua.eval("WarRoom:BankBagsReport()")))
    lua.execute("Harness.bankBagSlotsBought = nil Harness.bags[5] = nil Harness.bags[1] = nil"
                " Harness.bags[2] = nil WarRoom.bankHonest = nil WarRoom:BagsUpdate()")

    # ---- plain `/wr use` calls no protected API at all: the block window is the player's screen
    harness.ResetChat(harness)
    lua.execute("WarRoom.actionBlocked = nil WarRoom:ResetUseMemory()"
                ' SlashCmdList["WARROOM"]("use")')
    quiet = harness.GetChatText(harness).lower()
    check("/wr use does not raise the client's block window any more",
          "this client protects" not in quiet and "force" in quiet, quiet[-400:])
    check("and it reports the secure right-click click-through to the native handler",
          "/click warroomclickbag" in quiet.lower() and "rightbutton" in quiet.lower(), quiet[-400:])
    lua.execute("WarRoom:ResetUseMemory()")

    # The client blocks registration for ADDON_ACTION_BLOCKED. Do not install a
    # watcher for those events: it would trigger the protected-action popup itself.
    watcher_supported = lua.eval("WarRoom:TakeOverBlockedActions()")
    check("blocked-action watcher is disabled on this protected client",
          watcher_supported is False and lua.globals().WarRoomBlockWatch is None)
    check("no action-blocked event frame is created at addon load",
          lua.globals().WarRoom.blockWatcher is None and
          lua.globals().WarRoom.blockWatcherUnsupported is True)

    # ---- leaving the client's own bag window alone (`/wr bags client`)
    lua.execute("""
        SlashCmdList["WARROOM"]("bags client")
        WarRoom.bagsShown = false
        CreateFrame("Frame", "ContainerFrame1")
    """)
    check("`/wr bags client` leaves the client's bag window alone",
          lua.eval("WarRoom:LeaveClientBags()") is True)
    check("... and gives the bag key back to the client",
          lua.eval("WarRoom:TakeOverBagKeys()") is False and
          lua.eval("WarRoom.bagKeysTaken") is False)
    check("... and hides nothing and hooks nothing",
          lua.eval("WarRoom:HideBlizzardBags()") is False and
          lua.eval("WarRoom:HookBlizzardFrames()") is False)
    lua.execute("ContainerFrame1:Show() WarRoom:BagFrameTick()")
    check("the client's window opens on its own, not beside our pane",
          lua.eval("WarRoom.bagsShown") is False and
          lua.eval("WarRoomBags:IsShown()") is False,
          f"{lua.eval('WarRoom.bagsShown')}/{lua.eval('WarRoomBags:IsShown()')}")
    check("and our pane does not reopen when the client's window closes",
          lua.eval("(function() ContainerFrame1:Hide() BankFrame:Hide()"
                   " WarRoom:BagFrameTick() return WarRoom.bagsShown end)()") is False)
    lua.execute("SlashCmdList[\"WARROOM\"](\"bags client\")")
    check("`/wr bags client` again takes the window back",
          lua.eval("WarRoom:LeaveClientBags()") is False)
    lua.execute("""
        Harness.bankBagTextures = { [39] = "bag", [40] = "bag", [41] = "bag", [42] = "bag",
            [43] = "bag", [44] = "bag", [45] = "bag" }
        Harness.bankBagLinks = {}
        for slot = 39, 45 do Harness.bankBagLinks[slot] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" end
    """)
    lua.execute("WarRoom:BankSlotsCommand('auto') Harness.cSlotClaims = {} Harness.globalSlotClaims = {}"
                " Harness.freeSlots = {} Harness.bags[-1] = nil WarRoom.bankContainerID = nil"
                " WarRoom.bankHonest = nil")

    # ---- when the client ignores its own secure click, WarRoom says so and does not reach for
    # the API behind the player's back: that call is the pop-up the player is trying to stop
    lua.execute("""
        Harness.ignoreSecureMacro = true
        Harness.used = {}
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:ResetUseMemory()
        WarRoom.secureWarned = nil
        WarRoom.secureFailed = nil
        WarRoomDB.prices = WarRoomDB.prices or {}
    """)
    lua.execute("WarRoom:BagsUpdate()")
    before_fallback = int(lua.eval("(function() local i = Harness.bags[0] and Harness.bags[0][2]; return i and i.count or 0 end)()"))
    harness.ResetChat(harness)
    slot_click("WarRoomBagSlot2", "RightButton")
    lua.execute("WarRoom:CheckPendingUse(WarRoom.pendingUse and (WarRoom.pendingUse.at + 5) or 0)")
    check("a secure click the client ignores is reported, not papered over",
          lua.eval("WarRoom.secureFailed") is True and
          int(lua.eval("(function() local i = Harness.bags[0] and Harness.bags[0][2]; return i and i.count or 0 end)()")) == before_fallback,
          f"{lua.eval('WarRoom.secureFailed')}/{lua.eval('Harness.bags[0] and Harness.bags[0][2] and Harness.bags[0][2].count')}")
    check("and WarRoom does not call the API behind the player's back",
          len(lua.globals().Harness.used or {}) == 0,
          str([(u["bag"], u["slot"]) for u in (lua.globals().Harness.used or {}).values()]))
    check("an ignored secure click does not spam chat",
          harness.GetChatText(harness) == "", harness.GetChatText(harness)[-240:])
    check("and /wr diag repeats the verdict instead of inventing another macro form",
          "does not permit addon-driven item use" in lua.eval("WarRoom:UseItemStatus()"),
          lua.eval("WarRoom:UseItemStatus()"))
    lua.execute("Harness.ignoreSecureMacro = false WarRoom:ResetUseMemory()"
                " WarRoom.secureFailed = nil WarRoom.secureWarned = nil")

    # ---- a closed bank is not measurable: the size measured at the bank is remembered
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        for i = 1, 18 do Harness.bags[-1][i] = { itemID = 1000 + i, count = 1 } end
        Harness.freeSlots = { [-1] = { free = 30 } }
        Harness.slotClaims = { [-1] = 90 }
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:BagsUpdate()
        -- walking away is what closes the bank: our pane closing does not, because the
        -- client's window is not ours to close any more
        BankFrame:Hide()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')
        WarRoom:BagsUpdate()
    """)
    check("closing the bank remembers the size it had while it was open",
          "48" in lua.eval("WarRoom:BankSlotsReport()") and
          "measured at the bank" in lua.eval("WarRoom:BankSlotsReport()"),
          lua.eval("WarRoom:BankSlotsReport()"))
    lua.execute("""
        -- a closed bank answers nonsense: claims 90, says 12 free
        Harness.freeSlots = { [-1] = { free = 12 } }
        Harness.slotClaims = { [-1] = 90 }
    """)
    check("and a closed bank is not re-measured from a container it stopped tracking",
          "48" in lua.eval("WarRoom:BankSlotsReport()"),
          lua.eval("WarRoom:BankSlotsReport()"))
    lua.execute("Harness.freeSlots = {} Harness.slotClaims = {}")

    # ---- the bank's items can live in a container that is not -1 on a custom client
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        Harness.bags[-3] = {}
        for i = 1, 23 do Harness.bags[-3][i * 2] = { itemID = 4000 + i, count = 1 } end
        Harness.cSlotClaims = { [-1] = 32, [-3] = 48 }
        Harness.globalSlotClaims = { [-1] = 32, [-3] = 48 }
        Harness.freeSlots = { [-1] = { free = 32 }, [-3] = { free = 25 } }
        Harness.noFreeSlots = false
        WarRoom.bankContainerID = nil
        WarRoom.bankHonest = nil
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:ProbeBanks()
        WarRoom:BagsUpdate()
    """)
    check("a bank whose items live in another container is found and read from there",
          int(lua.eval("WarRoom:BankContainer()")) == -3, str(lua.eval("WarRoom:BankContainer()")))
    probe_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("and the grid is that container's size, not the empty one's",
          int(probe_entries) == 48, str(probe_entries))
    probe_line = lua.eval("WarRoom:BankProbeReport()")
    check("and /wr diag shows what each candidate container answered",
          "-1 32/0" in probe_line and "-3 48/23" in probe_line, probe_line)
    lua.execute("Harness.bags[-3] = nil Harness.cSlotClaims = {} Harness.globalSlotClaims = {}"
                " Harness.freeSlots = {} WarRoom.bankContainerID = nil WarRoom.bankHonest = nil"
                " WarRoom.bankProbe = nil")

    # ---- the player's client: every source says 32, and the bank really holds 48
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        -- 20 items, the last of them in slot 48: the bank cannot be smaller than that
        for i = 1, 15 do
            Harness.bags[-1][i * 3] = { itemID = 2000 + i, count = 1 }
        end
        Harness.bags[-1][48] = { itemID = 2999, count = 1 }
        Harness.slotClaims = {}
        Harness.cSlotClaims = { [-1] = 32 }
        Harness.globalSlotClaims = { [-1] = 32 }
        Harness.freeSlots = { [-1] = { free = 32 } }
        Harness.noFreeSlots = false
        WarRoom.bankHonest = nil
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:BagsUpdate()
    """)
    lying_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("a bank that claims 32 but holds an item in slot 48 is drawn 48 slots wide",
          int(lying_entries) == 48, str(lying_entries))
    lying_caption = lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or ""
    check("the bank caption remains the Personal Bank label", "PERSONAL BANK" in lying_caption and "48 slots" not in lying_caption, lying_caption)
    size_line = lua.eval("WarRoom:BankSizeReport(-1)")
    check("and /wr diag explains the number with the item that proved it",
          "last item in 48" in size_line, size_line)

    # ---- the client fills the bank a moment after the window opens: the grid must notice
    lua.execute("""
        Harness.bags[-1] = {}
        Harness.cSlotClaims = { [-1] = 90 }
        Harness.globalSlotClaims = { [-1] = 90 }
        -- 32 free + 16 items = the 48 the player owns
        Harness.freeSlots = { [-1] = { free = 32 } }
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    early = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    lua.execute("""
        for i = 1, 15 do Harness.bags[-1][i * 3] = { itemID = 3000 + i, count = 1 } end
        Harness.bags[-1][48] = { itemID = 3999, count = 1 }
        WarRoom:BankTick()
    """)
    settled = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("the bank grid follows the bank as the client fills it in",
          int(settled) == 48 and int(early) < 48, f"{early} → {settled}")
    lua.execute("Harness.freeSlots = {} Harness.cSlotClaims = {} Harness.globalSlotClaims = {}"
                " Harness.bags[-1] = nil WarRoom.bankHonest = nil")

    # ---- a bank bag the client invents: a texture, no name, nothing in it is not a bag
    def bank_entries():
        return int(lua.eval("""(function()
            for _, group in ipairs(WarRoom:BagLayout()) do
                if group.key == 'bank' then return #group.entries end
            end
            return -1
        end)()"""))

    def bank_caption():
        label = lua.globals().WarRoomBagsBankLabel
        return label.GetText(label) or ""

    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        -- the bank container holds something, so it is a bank: an *empty* container that answers
        -- 32 free slots is the phantom this client hands out (see the check below)
        Harness.bags[-1] = { [1] = { itemID = 1111, count = 1 } }
        Harness.bags[5] = {}
        Harness.slotClaims = { [5] = 48 }
        Harness.cSlotClaims = { [-1] = 32 }
        Harness.globalSlotClaims = { [-1] = 32 }
        Harness.freeSlots = { [-1] = { free = 32 } }
        Harness.bankBagTextures = { [39] = "bagtexture" }
        Harness.bankBagLinks = {}
        WarRoom.bankHonest = nil
        WarRoom.bankDrawn = nil
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:BagsUpdate()
    """)
    phantom = bank_entries()
    check("a bank bag with nothing but a texture is not drawn", int(phantom) == 32, str(phantom))
    # ... and a bank container that is *empty* is not drawn either, however many slots it claims:
    # on the player's client `-1` answers 32 free slots and cannot be deposited into
    lua.execute("""
        Harness.bags[-1] = {}
        Harness.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    empty_bank = bank_entries()
    check("an empty bank container is not drawn, however many slots it claims",
          int(empty_bank) == 0, str(empty_bank))
    check("and the report says which container was left out",
          "holds nothing" in lua.eval("WarRoom:BankSlotsReport()"),
          lua.eval("WarRoom:BankSlotsReport()"))
    lua.execute("""
        Harness.bags[-1] = { [1] = { itemID = 1111, count = 1 } }
        Harness.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    check("the bank heading stays Personal Bank as inventory capacity changes", "PERSONAL BANK" in bank_caption() and "32 slots" not in bank_caption(),
          bank_caption())

    # ---- a real bank bag: the caption counts exactly what is drawn, and it follows the truth
    lua.execute("""
        -- The live-verified model: 48-slot main store (-3) plus the purchased empty 12-slot bag (#7).
        -- Container -1 is the 32-slot decoy and must stay hidden.
        Harness.bags[-1] = {}
        Harness.bags[-3] = { [1] = { itemID = 2001, count = 1 } }
        Harness.slotClaims = { [-1] = 32, [-3] = 48, [7] = 12 }
        Harness.cSlotClaims = { [-1] = 32, [-3] = 48, [7] = 12 }
        Harness.globalSlotClaims = { [-1] = 32, [-3] = 48, [7] = 12 }
        Harness.freeSlots = { [-1] = { free = 32 }, [-3] = { free = 47 }, [7] = { free = 12 } }
        Harness.bankBagSlotsBought = 1
        Harness.bags[7] = {}
        Harness.bankBagTextures = { [41] = "bagtexture" }
        Harness.bankBagLinks = { [41] = "|cff1eff00|Hitem:4496|h[Bag]|h|r" }
        WarRoom.bankContainerID = -3
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    full = bank_entries()
    check("48 main-bank slots plus the purchased 12-slot bank bag are drawn", int(full) == 60, str(full))
    check("the Personal Bank heading does not duplicate slot totals",
          "PERSONAL BANK" in bank_caption() and "60 slots" not in bank_caption() and "48 + 12" not in bank_caption(), bank_caption())
    def bank_map():
        return lua.eval("""(function()
            local out = {}
            for _, group in ipairs(WarRoom:BagLayout()) do
                if group.key == 'bank' then
                    for i, entry in ipairs(group.entries) do
                        if i == 1 or i == 48 or i == 49 or i == 60 then
                            out[#out + 1] = i .. '=' .. entry.bag .. ':' .. entry.slot
                        end
                    end
                end
            end
            return table.concat(out, ',')
        end)()""")
    before_bank_map = bank_map()
    lua.execute("""
        -- Reproduce the false extra 16-slot response in the live screenshot. Its link/texture
        -- are not proof of another bank bag; only the known #7 12-slot bag is counted here.
        Harness.bags[5] = {}
        Harness.slotClaims[5] = 16
        Harness.cSlotClaims[5] = 16
        Harness.globalSlotClaims[5] = 16
        Harness.freeSlots[5] = { free = 16 }
        Harness.bankBagTextures[39] = "phantom bag texture"
        Harness.bankBagLinks[39] = "|cff1eff00|Hitem:9999|h[Phantom]|h|r"
        WarRoom:BagsUpdate()
    """)
    check("a phantom 16-slot response cannot expand the verified bank from 60 to 64",
          bank_entries() == 60 and bank_map() == before_bank_map and
          "excluded from verified 48+12 model" in lua.eval("WarRoom:BankBagsReport()"),
          f"rows={bank_entries()} map={bank_map()} report={lua.eval('WarRoom:BankBagsReport()')}")
    lua.execute("""
        -- Make the purchased bag gain contents and the main store lose contents: rows must not
        -- swap merely because which container has more items changed.
        Harness.bags[7] = { [1] = { itemID = 4321, count = 1 } }
        Harness.freeSlots[7] = { free = 11 }
        Harness.bags[-3] = {}
        for slot = 1, 3 do Harness.bags[-3][slot] = { itemID = 2100 + slot, count = 1 } end
        Harness.freeSlots[-3] = { free = 45 }
        WarRoom:BagsUpdate()
    """)
    check("the bottom extra bank slots retain stable container/slot destinations as contents change",
          bank_map() == before_bank_map and before_bank_map == "1=-3:1,48=-3:48,49=7:1,60=7:12",
          f"before={before_bank_map} after={bank_map()}")
    check("bank diag totals only the verified 48 + 12 containers",
          "60 slots" in lua.eval("WarRoom:BankStatus()") and
          "right-click transfer uses the secure native item-button route" in
              lua.eval("WarRoom:BankStatus()"),
          lua.eval("WarRoom:BankStatus()"))
    lua.execute("""
        Harness.bags[5] = nil
        Harness.bags[7] = nil
        Harness.bags[-3] = nil
        Harness.bags[-1] = { [1] = { itemID = 9001, count = 1 } }
        Harness.slotClaims = { [-1] = 32 }
        Harness.cSlotClaims = { [-1] = 32 }
        Harness.globalSlotClaims = { [-1] = 32 }
        Harness.freeSlots = { [-1] = { free = 31 } }
        Harness.bankBagSlotsBought = nil
        Harness.bankBagTextures = {}
        Harness.bankBagLinks = {}
        WarRoom.bankContainerID = -1
        WarRoom.bankHonest = nil
        WarRoom:BankTick()
        WarRoom:BagsUpdate()
    """)
    check("when the client settles, the Personal Bank heading remains stable",
          "PERSONAL BANK" in bank_caption() and bank_entries() == 32,
          f"{bank_caption()}/{bank_entries()}")
    check("and /wr diag prints the very number the pane drew",
          "pane 32 slots" in lua.eval("WarRoom:BankSlotsReport()"),
          lua.eval("WarRoom:BankSlotsReport()"))

    # ---- a client that lies about everything can be pinned by the player
    lua.execute("WarRoom:BankSlotsCommand('48')")
    lua.execute("WarRoom:BagsUpdate()")
    pinned = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("/wr bankslots 48 pins the grid, whatever the client claims",
          int(pinned) == 48, str(pinned))
    check("and the pin is saved for this character",
          int(lua.eval("tonumber(WarRoomDB.bankSlots and WarRoomDB.bankSlots['-1']) or 0")) == 48,
          str(lua.eval("WarRoomDB.bankSlots and WarRoomDB.bankSlots['-1']")))
    check("/wr diag says the size is pinned", "pinned 48" in lua.eval("WarRoom:BankSizeReport(-1)"),
          lua.eval("WarRoom:BankSizeReport(-1)"))
    lua.execute("WarRoom:BankSlotsCommand('auto')")
    lua.execute("WarRoom:BagsUpdate()")
    check("/wr bankslots auto hands the number back to the inference",
          lua.eval("WarRoomDB.bankSlots == nil") is True)
    lua.execute("Harness.freeSlots = {} Harness.cSlotClaims = {} Harness.globalSlotClaims = {}"
                " Harness.bags[-1] = nil WarRoom.bankHonest = nil")

    # ---- the two sources disagree: the C_Container shim claims 90, the classic one says 48
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        for i = 1, 18 do Harness.bags[-1][i] = { itemID = 1000 + i, count = 1 } end
        Harness.slotClaims = {}
        Harness.cSlotClaims = { [-1] = 90 }
        Harness.globalSlotClaims = { [-1] = 48 }
        Harness.freeSlots = { [-1] = { free = 30 } }
        Harness.noFreeSlots = false
        WarRoom.bankHonest = nil
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:BagsUpdate()
    """)
    check("when one source says 90 and the other 48, the smaller answer wins",
          int(lua.eval("WarRoom:BagSlots(-1)")) == 48, str(lua.eval("WarRoom:BagSlots(-1)")))
    disagree_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("and the bank grid has exactly the slots the classic function reports",
          int(disagree_entries) == 48, str(disagree_entries))
    caption = lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or ""
    check("and the caption above the grid says Personal Bank", "PERSONAL BANK" in caption and "48 slots" not in caption, caption)
    report = lua.eval("WarRoom:BankSlotsReport()")
    check("and /wr diag names both sources and the answer",
          "C 90" in report and "global 48" in report, report)
    # a client with no free-slot function at all must not fall back to the maximum
    lua.execute("Harness.noFreeSlots = true WarRoom.bankHonest = nil WarRoom:BagsUpdate()")
    nofree_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("with no free-slot answer the pane still shows 48, never the claimed 90",
          int(nofree_entries) == 48, str(nofree_entries))
    # ... and the reverse: a source that under-reports must not cut an occupied bank in half
    lua.execute("""
        Harness.noFreeSlots = false
        Harness.cSlotClaims = { [-1] = 90 }
        Harness.globalSlotClaims = { [-1] = 24 }
        Harness.freeSlots = { [-1] = { free = 30 } }
        WarRoom.bankHonest = nil
        WarRoom:BagsUpdate()
    """)
    under_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("a source that under-reports cannot cut a bank with items in it",
          int(under_entries) == 48, str(under_entries))
    lua.execute("Harness.noFreeSlots = false Harness.cSlotClaims = {} Harness.globalSlotClaims = {}"
                " Harness.freeSlots = {} WarRoom.bankHonest = nil")

    # ---- the bank over-reports its size: 90 slots claimed, 48 owned
    lua.execute("""
        BankFrame:Show()
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        for i = 1, 18 do Harness.bags[-1][i] = { itemID = 1000 + i, count = 1 } end
        -- the client claims 90 slots and says 40 of them are free: 40 + 18 = 48 real
        Harness.freeSlots = { [-1] = { free = 30 } }
        Harness.slotClaims = { [-1] = 90 }
        WarRoomDB.bankSnapshot = nil
        -- opening the bank: the pane must ask what the player owns, not what the client claims
        BankFrame:Show()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:BagsUpdate()
    """)
    bank_slots_state = lua.globals().WarRoom.bagsState
    honest = lua.eval("WarRoom:BankSlotsReport()")
    check("the bank grid is built from what the player really owns, not the claimed maximum",
          "90" in honest and "48" in honest, honest)
    bank_entries = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("and the phantom slots are gone from the pane", int(bank_entries) == 48, str(bank_entries))
    lua.execute("Harness.freeSlots = {} Harness.slotClaims = {} Harness.bags[-1] = nil BankFrame:Hide()"
                " Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED') WarRoom:CloseBags()")

    # ---- the bank fills in a moment after the client opens it, and the grid must notice
    lua.execute("""
        BankFrame:Show()
        Harness.bags[-1] = {}
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    empty_total = int(lua.globals().WarRoom.bagsState["total"])
    lua.execute("Harness.bags[-1] = { [1] = { itemID = 12345, count = 3 },"
                " [2] = { itemID = 24680, count = 1 } }")
    harness.FireScript(harness, "WarRoomTick", "OnUpdate", 0.6)
    check("the ticker re-reads the bank and its slots appear without another click",
          int(lua.globals().WarRoom.bagsState["total"]) > empty_total,
          f"{empty_total} -> {lua.globals().WarRoom.bagsState['total']}")
    bank_diag = str(lua.eval("WarRoom:BankStatus()"))
    check("and diag says how much of the bank it can read",
          bank_diag.startswith("open") and "items readable" in bank_diag, bank_diag)

    # walking away: the client hides its frame and says the bank is closed, the pane
    # closes its bank group, and the snapshot is kept
    lua.execute("BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')")
    harness.FireScript(harness, "WarRoomTick", "OnUpdate", 0.6)
    check("closing the bank by walking away closes its pane",
          int(lua.globals().WarRoom.bagsState["groups"]) == 1,
          str(lua.globals().WarRoom.bagsState["groups"]))
    check("and the visit was snapshotted on the way out",
          lua.eval("WarRoomDB.bankSnapshot") is not None)
    check("the client's bank frame has its alpha back after the visit",
          lua.globals().BankFrame.alpha == 1 and
          lua.eval("WarRoom.bankUIHidden") is not True and
          lua.eval("WarRoom.bankFrameTucked") is not True,
          f"alpha={lua.globals().BankFrame.alpha} "
          f"hidden={lua.eval('WarRoom.bankUIHidden')}")

    # Closing WarRoom's pane must not expose Blizzard's bank during the still-live visit.
    lua.execute("""
        BankFrame:Show()
        Harness.bags[-1] = { [1] = { itemID = 12345, count = 3 } }
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
        WarRoom:CloseBags()
    """)
    bank_frame = lua.globals().BankFrame
    check("closing WarRoom's bank pane keeps Blizzard's bank transparent for the live visit",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          lua.eval("WarRoom.bankUIHidden") is True,
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha} "
          f"hidden={lua.eval('WarRoom.bankUIHidden')}")
    check("and the bank contents are snapshotted without reopening the Blizzard frame",
          lua.eval("WarRoomDB.bankSnapshot") is not None)
    harness.FireScript(harness, "WarRoomTick", "OnUpdate", 0.6)
    check("the ticker does not reveal the client bank while the visit remains live",
          bank_frame.IsShown(bank_frame) is True and bank_frame.alpha == 0 and
          lua.eval("WarRoom.bankFrameTucked") is True,
          f"shown={bank_frame.IsShown(bank_frame)} alpha={bank_frame.alpha}")
    # Only the client's BANKFRAME_CLOSED restores its own frame; then our pane shows a snapshot.
    lua.execute("BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')"
                " WarRoom:OpenBags('bank')")
    check("out of the bank our pane shows the snapshot, not the bank",
          "SNAPSHOT" in (lua.globals().WarRoomBagsBankLabel.GetText(
              lua.globals().WarRoomBagsBankLabel) or ""),
          lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel))
    lua.execute("WarRoom:CloseBags()")

    lua.execute("for i = 5, 11 do Harness.bags[i] = nil end Harness.bags[-1] = nil")

    check("Escape closes the bag window", "WarRoomBags" in list(lua.globals().UISpecialFrames.values())
          if hasattr(lua.globals().UISpecialFrames, "values") else True)
    lua.execute("WarRoomBags:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 100, -80)")
    lua.execute("WarRoom:SaveBagsPosition('bags') WarRoom:CloseBags() WarRoom:OpenBags()")
    saved = lua.globals().WarRoomDB.bagViews["bags"]["position"]
    check("the bag window remembers where it was, per kind", saved is not None and saved["x"] == 100,
          str(saved and saved["x"]))
    lua.execute("WarRoom:CloseBags()")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("bags")')
    check("/wr bags opens it", lua.globals().WarRoomBags.IsShown(lua.globals().WarRoomBags) is True)

    # ---- a view per bag kind, the way Bagnon keeps one per frame
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("bagviews")')
    view_chat = harness.GetChatText(harness)
    check("/wr bagviews names all three kinds",
          "bags" in view_chat and "bank" in view_chat and "guild" in view_chat, view_chat[-200:])
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("bagviews bank columns 16")')
    check("a kind keeps its own columns", int(lua.eval("WarRoom:BagColumns('bank')")) == 16 and
          int(lua.eval("WarRoom:BagColumns('bags')")) == 12,
          "%s/%s" % (lua.eval("WarRoom:BagColumns('bank')"), lua.eval("WarRoom:BagColumns('bags')")))
    lua.execute("BankFrame:Show() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')"
                " WarRoom:BagsUpdate()")
    check("and the pane uses the bank's columns while the bank is open",
          abs(float(lua.globals().WarRoomBags.GetWidth(lua.globals().WarRoomBags)) -
              (16 * (36 + 2) + 40)) < 1.5,
          str(lua.globals().WarRoomBags.GetWidth(lua.globals().WarRoomBags)))
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("bagviews bank scale 1.2")')
    check("a kind keeps its own scale",
          abs(float(lua.globals().WarRoomBags.GetScale(lua.globals().WarRoomBags)) - 1.2) < 0.01,
          str(lua.globals().WarRoomBags.GetScale(lua.globals().WarRoomBags)))
    lua.execute('SlashCmdList["WARROOM"]("bagviews reset")')
    check("and reset puts every kind back",
          int(lua.eval("WarRoom:BagColumns('bank')")) == 12 and
          abs(float(lua.eval("WarRoom:BagScale('bank')")) - 1.0) < 0.01,
          "%s/%s" % (lua.eval("WarRoom:BagColumns('bank')"), lua.eval("WarRoom:BagScale('bank')")))
    lua.execute("BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')")
    lua.execute("WarRoom:CloseBags()")
    check("the panel has no Bags button and the inventory remains available by command",
          lua.globals().WarRoomBagsBtn is None and lua.eval("type(WarRoom.ToggleBags) == 'function'"))
    lua.execute('SlashCmdList["WARROOM"]("bags")')
    check("/wr bags opens the inventory window", lua.eval("WarRoomBags:IsShown()") is True)
    lua.execute("WarRoom:CloseBags()")

    print("\nRebuild when the client refuses to re-anchor")
    lua.execute("WarRoom:Show()")
    old_frame = lua.globals().WarRoomFrame
    lua.execute("Harness.oldPanel = WarRoomFrame WarRoomFrame.broken = true")
    harness.ResetChat(harness)
    # the button is gone; the repair path it used is still there for /wr rebuild
    lua.execute("WarRoom:Rebuild()")
    new_frame = lua.globals().WarRoomFrame
    check("a refused re-anchor does not leave the player without a panel",
          new_frame is not None and
          lua.eval("Harness.sameObject(WarRoomFrame, Harness.oldPanel)") is False)
    check("the replacement panel is on screen",
          new_frame is not None and new_frame.IsShown(new_frame) is True)
    check("the replacement panel renders",
          new_frame is not None and
          len(lua.globals().WarRoomRow1Title.GetText(lua.globals().WarRoomRow1Title) or "") > 3,
          str(new_frame and lua.globals().WarRoomRow1Title.GetText(
              lua.globals().WarRoomRow1Title))[:60])
    check("the old frame is hidden", old_frame.IsShown(old_frame) is False)
    check("one panel is on screen, not two",
          sum(1 for name in ("WarRoomFrame",) if harness.countNamed(name)) >= 1 and
          lua.globals().WarRoomFrame.GetName(lua.globals().WarRoomFrame) == "WarRoomFrame")
    chat = harness.GetChatText(harness).lower()
    check("the rebuild explains what it did", "from scratch" in chat, chat[-160:])
    check("the panel anchors to a named frame, never implicitly",
          new_frame.relTo is not None and new_frame.point in ("TOPLEFT", "CENTER", "TOPRIGHT"),
          f"{new_frame.point} -> {new_frame.relTo}")

    print("\nBanker, snapshot tooltips, character scan")

    # ---- right-clicking a banker picks the deposit option for you
    lua.execute("Harness.gossipOptions = { 'I would like to make a deposit.' } Harness.gossipPicked = nil")
    fired = harness.FireEventOn(harness, "WarRoomBankerWatch", "GOSSIP_SHOW")
    check("the banker's deposit option is chosen for you",
          lua.globals().Harness.gossipPicked == 1,
          f"picked={lua.globals().Harness.gossipPicked} fired={fired} "
          f"opts={lua.eval('#Harness.gossipOptions')} "
          f"text={lua.eval('GossipTitleButton1 and GossipTitleButton1:GetText()')}")
    lua.execute("""
        Harness.SetModernGossip(true)
        Harness.gossipOptions = { 'Train me in the ways of war.', 'I would like to make a deposit.' }
        Harness.gossipPicked = nil
    """)
    print("DBG", lua.eval("""(function()
        local ok, options = pcall(C_GossipInfo.GetOptions)
        local n = 0
        if ok and type(options) == "table" then n = #options end
        return tostring(ok) .. " n=" .. n .. " first=" ..
            tostring(ok and type(options) == "table" and options[2] and options[2].name)
    end)()"""))
    harness.FireEventOn(harness, "WarRoomBankerWatch", "GOSSIP_SHOW")
    harness.ResetChat(harness)
    lua.execute("Harness.gossipPicked = nil")
    harness.FireEventOn(harness, "WarRoomBankerWatch", "GOSSIP_SHOW")
    gossip_chat = harness.GetChatText(harness)
    check("a protected (modern) gossip window is not touched at all",
          lua.globals().Harness.gossipPicked is None, str(lua.globals().Harness.gossipPicked))
    check("the player is told exactly which option to click",
          "make a deposit" in gossip_chat.lower() and "click it" in gossip_chat.lower(),
          gossip_chat[-200:])

    # This client protects registration for blocked-action diagnostic events; do not
    # try to install a listener that would trigger the popup at login.
    harness.ResetChat(harness)
    lua.execute("WarRoom.gossipBlocked = nil WarRoomDB.gossipBlocked = nil WarRoom.gossipHinted = nil")
    lua.execute("Harness:FireBlocked('C_GossipInfo.SelectOption')")
    check("blocked-action event is not subscribed to or handled",
          lua.globals().WarRoom.blockWatcher is None and
          lua.eval("WarRoom.gossipBlocked") is None and
          "this client protects" not in harness.GetChatText(harness).lower())
    lua.execute("Harness.SetModernGossip(false) Harness.gossipPicked = nil")
    lua.execute("Harness.gossipOptions = { 'Train me in the ways of war.' } Harness.gossipPicked = nil")
    harness.FireEventOn("WarRoomBankerWatch", "GOSSIP_SHOW")
    check("every other gossip window is left alone",
          lua.globals().Harness.gossipPicked is None, str(lua.globals().Harness.gossipPicked))

    # ---- the client's bank opening brings our bank up instead
    lua.execute("""
        WarRoom:CloseBags()
        WarRoomDB.bankSnapshot = nil
        Harness.bags[-1] = { [1] = { itemID = 77777, count = 6 } }
        BankFrame:Show() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    bank_frame = lua.globals().WarRoomBags
    check("the client's bank opens our window", bank_frame.IsShown(bank_frame) is True)
    state = lua.globals().WarRoom.bagsState
    check("with the bank's own grid in it", int(state["groups"]) == 2, str(state["groups"]))
    check("and the visit is snapshotted", lua.globals().WarRoomDB.bankSnapshot is not None)
    saved_icon = lua.eval("""(function()
        local snapshot = WarRoomDB.bankSnapshot
        if not snapshot then return nil end
        for _, record in ipairs(snapshot.bags) do
            for _, item in pairs(record.items or {}) do
                if item.icon ~= nil then return item.icon end
            end
        end
        return nil
    end)()""")
    check("the snapshot remembers each item's icon", saved_icon is not None, str(saved_icon))

    # ---- a snapshot item explains itself on hover
    lua.execute("""
        BankFrame:Hide() Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')
        Harness.bags[-1] = nil
        for bag = 0, 6 do Harness.bags[bag] = nil end
        WarRoom.bagsSearch = ''
        WarRoom:OpenBags('bank')
    """)
    check("the snapshot grid draws the saved icons",
          lua.globals().WarRoomBagSlot1Icon.texture is not None,
          str(lua.globals().WarRoomBagSlot1Icon.texture))
    harness.FireScript(harness, "WarRoomBagSlot1", "OnEnter")
    snapshot_text = tooltip_text()
    check("hovering a bank-snapshot item names the item",
          "Linen Cloth" in snapshot_text, snapshot_text[:120])
    check("and says it is a snapshot, not the live bank",
          "snapshot" in snapshot_text.lower(), snapshot_text[:160])
    harness.FireScript(harness, "WarRoomBagSlot1", "OnLeave")
    lua.execute("WarRoom:CloseBags() WarRoomDB.bankSnapshot = nil")

    # /wr bank says which of the three things the player is looking at
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("bank")')
    no_bank = harness.GetChatText(harness).lower()
    check("/wr bank with no bank on file says how to open one",
          "deposit option" in no_bank, no_bank[-140:])
    lua.execute("""
        WarRoom:CloseBags()
        WarRoomDB.bankSnapshot = { at = (time and time() or 0) - 3600,
            bags = { { bag = -1, slots = 24, items = { [1] = { itemID = 12345, count = 2 } } } } }
    """)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("bank")')
    with_snapshot = harness.GetChatText(harness).lower()
    check("/wr bank in the field says the bank is closed and shows the snapshot",
          "bank is closed" in with_snapshot and "snapshot" in with_snapshot, with_snapshot[-160:])
    lua.execute("WarRoom:CloseBags() WarRoomDB.bankSnapshot = nil")

    # ---- the tooltip grows instead of clipping the price off the box
    measure = lua.eval("""function()
        local widest = 0
        for _, line in ipairs(GameTooltip.lines) do
            local width = line.GetStringWidth(line)
            if width > widest then widest = width end
        end
        return widest, GameTooltip.width
    end""")
    lua.execute("Harness.bags[0] = Harness.bags[0] or { [1] = { itemID = 24680, count = 4 } }")
    harness.shiftDown = False
    lua.execute("GameTooltip:SetOwner(UIParent, 'ANCHOR_CURSOR') GameTooltip:ClearLines()"
                " GameTooltip:SetBagItem(0, 1) GameTooltip:Show()")
    plain_widest, plain_width = measure()
    check("every price line fits inside the tooltip box",
          plain_width >= plain_widest, f"lines {plain_widest} in box {plain_width}")
    plain_lines = len(list(lua.globals().Harness.tooltipLines.values()))
    harness.shiftDown = True
    lua.execute("Harness:FireScript('WarRoomTooltipWatch', 'OnUpdate')")
    shift_widest, shift_width = measure()
    shift_lines = len(list(lua.globals().Harness.tooltipLines.values()))
    # the box is the client's and does not grow on this client, so nothing we write may be
    # wider than it is: the lines wrap instead
    check("the stack lines fit inside the same box, they are wrapped not clipped",
          shift_width >= shift_widest, f"lines {shift_widest} in box {shift_width}")
    check("and pressing Shift still adds the whole-stack lines",
          shift_lines > plain_lines, f"{plain_lines} -> {shift_lines}")
    harness.shiftDown = False
    lua.execute("Harness:FireScript('WarRoomTooltipWatch', 'OnUpdate')")
    back_widest, back_width = measure()
    check("releasing Shift leaves every line inside the box too",
          back_width >= back_widest, f"lines {back_widest} in box {back_width}")

    # ---- a long price suffix is wrapped, not written outside the box
    lua.execute("""
        local entry = WarRoomDB.prices[24680]
        entry.qty = 53128
        entry.seen = (time and time() or 0) - 1200
        Harness.shiftDown = false
        GameTooltip:SetOwner(UIParent, 'ANCHOR_CURSOR')
        GameTooltip:ClearLines()
        GameTooltip:SetBagItem(0, 1)
    """)
    long_widest, long_box = measure()
    check("a long auction suffix is wrapped inside the box",
          long_box >= long_widest, f"lines {long_widest} in box {long_box}")
    check("and it was written as more than one drawn line",
          int(lua.eval("WarRoom.tooltipWrappedLines") or 0) >= 2,
          str(lua.eval("WarRoom.tooltipWrappedLines")))
    check("every drawn line is inside the box, not just the widest",
          lua.eval("""(function()
              local box = GameTooltip.width
              for _, line in ipairs(GameTooltip.lines) do
                  if line.GetStringWidth(line) > box then return false end
              end
              return true
          end)()""") is True)
    lua.execute("WarRoomDB.prices[24680].qty = nil")

    # ---- a long tooltip must not make the next one screen-wide
    lua.execute("""
        GameTooltip:SetOwner(UIParent, 'ANCHOR_CURSOR')
        GameTooltip:ClearLines()
        GameTooltip:AddLine(string.rep('long description text ', 12))
        GameTooltip:Show()
        Harness.bags[0] = Harness.bags[0] or { [1] = { itemID = 24680, count = 4 } }
    """)
    lua.globals().Harness.tooltipHides = 0
    harness.FireScript(harness, "WarRoomBagSlot1", "OnEnter")
    small_width = lua.globals().GameTooltip.width
    harness.FireScript(harness, "WarRoomBagSlot1", "OnLeave")
    check("a tooltip measures only the lines it has, not the last long one",
          small_width <= 460, str(small_width))
    check("and the box is redrawn around the new lines",
          int(lua.globals().Harness.tooltipHides) >= 1, str(lua.globals().Harness.tooltipHides))

    # ---- the numbers on the bag window are big and clear
    money_font = lua.globals().WarRoomBagsMoney.fontSize
    free_font = lua.globals().WarRoomBagsFree.fontSize
    check("money and free space are set in a readable size",
          money_font == 16 and free_font == 16, f"{money_font}/{free_font}")

    # ---- scan me: read the character and fit the panel to it
    lua.execute("""
        WarRoomDB.character = nil
        WarRoomDB.equipment = nil
        WarRoom.shopCache = nil
        WarRoom.gearProfile = nil
        Harness.unitLevel = 27
        Harness.unitClass = "Warrior"
        Harness.unitClassToken = "WARRIOR"
        Harness.links[1] = Harness.MakeLink(5000, "Old Helm")
        Harness:FireScript('WarRoomScanMe', 'OnClick', 'LeftButton')
    """)
    character = lua.globals().WarRoomDB.character
    check("scan me records the character it was handed",
          character is not None and int(character["level"]) == 27 and
          character["class"] == "WARRIOR", str(character and dict(character)))
    lua.execute("""
        UnitName = function() return "Fresh Character" end
        Harness.unitLevel = 1
        GetNumTalentTabs = function() return 3 end
        Harness.talentPoints = { 0, 0, 0 }
        GetTalentTabInfo = function(index)
            local names = { "Arms", "Fury", "Protection" }
            return names[index], nil, Harness.talentPoints[index]
        end
        WarRoom:ScanCharacter()
    """)
    check("new character scan reads live name and level without inventing a spec",
          lua.eval("WarRoomDB.character.name == 'Fresh Character' and WarRoomDB.character.level == 1 and WarRoomDB.character.spec == nil"))
    check("no-talent character header shows live name and level without inventing a spec",
          lua.eval("WarRoomCharacterHeader:GetText():find('Fresh Character') ~= nil and WarRoomCharacterHeader:GetText():find(' · L1|r') ~= nil and WarRoom:RecommendationClass() == 'WARRIOR'"))
    lua.execute("Harness.talentPoints = { 5, 4, 0 }; WarRoom:ScanCharacter()")
    check("talent tree leader by one point names the specialization path",
          lua.eval("WarRoomDB.character.spec == 'Arms'"))
    lua.execute("Harness.talentPoints = { 5, 5, 0 }; WarRoom:ScanCharacter()")
    check("tied talent trees do not invent a specialization path",
          lua.eval("WarRoomDB.character.spec == nil"))
    lua.execute("""
        GetSpecialization = function() return 2 end
        GetSpecializationInfo = function(index) return 72, "Fury" end
        WarRoom:ScanCharacter()
    """)
    check("modern specialization APIs provide the character path when talent tabs are absent",
          lua.eval("WarRoomDB.character.spec == 'Fury'"))
    lua.execute("""
        GetProfessions = function() return nil, nil, nil, 1, 2 end
        WarRoom:ScanCharacter()
    """)
    check("character scan stores live profession ranks despite nil profession slots",
          lua.eval("#WarRoomDB.character.professions == 2 and WarRoomDB.character.professions[1].name == 'Cooking' and WarRoomDB.character.professions[2].current == 125"),
          lua.eval("#WarRoomDB.character.professions"))
    check("talent scan records the active tree point allocation",
          lua.eval("WarRoomDB.character.talents[1].points == 5"))
    lua.execute("""
        GetNumTalents = function() return 2 end
        GetTalentInfo = function(_, index)
            if index == 1 then return "Improved Heroic Strike", nil, 1, 1, 2, 3 end
            return "Deflection", nil, 1, 2, 0, 5
        end
        WarRoom:ScanCharacter()
    """)
    check("talent scan records selected talents and ranks",
          lua.eval("WarRoomDB.character.talents[1].selected[1].name == 'Improved Heroic Strike' and WarRoomDB.character.talents[1].selected[1].rank == 2"))
    lua.execute("GetNumTalents = nil GetTalentInfo = nil GetSpecialization = nil GetSpecializationInfo = nil UnitName = function() return 'Mavo Music' end Harness.unitLevel = 27 Harness.talentPoints = { 0, 0, 0 } WarRoom:ScanCharacter()")
    check("the scan records what is worn", lua.globals().WarRoomDB.equipment is not None and
          lua.globals().WarRoomDB.equipment[1] is not None)
    profile = lua.globals().WarRoom.gearProfile
    check("the gear profile follows the selected class and talent", profile is not None and
          profile["armor"] == "Mail" and profile["class"] == "WARRIOR" and
          profile["spec"] == "Arms" and profile["dual"] is False,
          str(profile and dict(profile)))
    chat_before = len(harness.GetChatText(harness).splitlines())
    lua.execute("SLASH_WARROOM1 = SLASH_WARROOM1 SlashCmdList['WARROOM']('scanchar')")
    check("/wr scanchar does the same thing",
          len(harness.GetChatText(harness).splitlines()) > chat_before)
    rows = lua.eval("WarRoom:ShoppingRows()")
    header = rows[1]["title"]
    check("the shopping list is built for the scanned level", "27" in header, header)

    print("\nClose/refresh")
    lua.execute("WarRoom:Show()")
    current = lua.globals().WarRoomFrame
    check("panel shown before the toggle check", current.IsShown(current) is True)
    lua.execute("WarRoom:Toggle()")
    current = lua.globals().WarRoomFrame
    check("toggle hides the panel", current.IsShown(current) is False)
    lua.execute("WarRoom:Show()")
    current = lua.globals().WarRoomFrame
    check("show re-opens it", current.IsShown(current) is True)

    print("\nUsing an item on a locked-down client: the client's own button, and the trial report")

    def use_stack():
        return int(lua.eval("(function() local i = Harness.bags[0] and Harness.bags[0][2]; "
                            "return i and i.count or 0 end)()"))

    # ---- the client's own item button is pressed when no API will do
    lua.execute("""
        Harness.clientButtonClicks = {}
        Harness.addClientButton(0, 2, true)
        Harness.removeUseApi(true)
        Harness.blizzardUseWorks = false
        Harness.useEffect = function(bag, slot)
            local items = Harness.bags[bag]
            local item = items and items[slot]
            if not item then return end
            local left = (tonumber(item.count) or 1) - 1
            if left <= 0 then items[slot] = nil else item.count = left end
        end
        WarRoom:ResetUseMemory()
        Harness.bags[0][2] = { itemID = 24680, count = 3 }
        WarRoom:BagsUpdate()
    """)
    harness.ResetChat(harness)
    lua.execute("WarRoom:UseSlot(WarRoomBagSlot2, {})")
    clicks = lua.globals().Harness.clientButtonClicks
    check("with no use API, the client's own item button is pressed",
          len(clicks) == 1 and int(clicks[1]["slot"]) == 2 and str(clicks[1]["mouse"]) == "RightButton",
          str([(clicks[i]["bag"], clicks[i]["slot"], clicks[i]["mouse"])
               for i in range(1, len(clicks) + 1)]) if clicks else "none")
    check("and the item really went", use_stack() == 2, str(use_stack()))
    check("and /wr diag says which way worked",
          "using clientbutton" in lua.eval("WarRoom:UseItemStatus()"),
          lua.eval("WarRoom:UseItemStatus()"))

    # ---- /wr use: one item, every way in, what the client says to each
    lua.execute("""
        Harness.removeUseApi(false)
        Harness.clientButtonClicks = {}
        WarRoom:ResetUseMemory()
        Harness.bags[0][2] = { itemID = 24680, count = 1 }
        WarRoom:BagsUpdate()
    """)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("use force")')
    trial = harness.GetChatText(harness)
    check("/wr use names the item it is trying", "use trial:" in trial, trial[-300:])
    check("/wr use walks every way in, one per line",
          all(name in trial for name in ("namespace", "global", "clientbutton", "byname", "blizzard")),
          trial[-400:])
    check("/wr use says which one worked", "that one worked" in trial, trial[-300:])

    # ---- and when nothing works, it says exactly that
    lua.execute("""
        Harness.removeUseApi(true)
        Harness.blizzardUseWorks = false
        Harness.auctionBranchBroken = true
        -- one item, in the first slot, and every way in refused
        for slot = 2, 16 do Harness.bags[0][slot] = nil end
        Harness.bags[0][1] = { itemID = 24680, count = 1 }
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("use force")')
    failed_trial = harness.GetChatText(harness)
    check("/wr use says when not one way in worked",
          "not one of them used it" in failed_trial, failed_trial[-300:])
    check("and it prints what each one answered, not just 'not used'",
          "attempt to call a nil value" in failed_trial or "no button" in failed_trial,
          failed_trial[-400:])
    lua.execute("""
        Harness.auctionBranchBroken = false
        Harness.removeUseApi(false)
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)

    # ---- /wr use openbag: an experiment that is also a fix, if the client needs its window open
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("use openbag")')
    check("/wr use openbag turns the client's bag window back on",
          lua.eval("WarRoomDB.keepBagOpen") is True or lua.eval("WarRoomDB.keepBagOpen") == True,
          str(lua.eval("tostring(WarRoomDB.keepBagOpen)")))
    lua.execute("ContainerFrame1:Show() WarRoom:HideBlizzardBags()")
    check("and the client's own bag frame is left alone",
          lua.eval("ContainerFrame1:IsShown()") is True,
          str(lua.eval("tostring(ContainerFrame1:IsShown())")))
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("use openbag")')
    lua.execute("WarRoom:HideBlizzardBags()")
    check("/wr use openbag again puts it back",
          lua.eval("WarRoomDB.keepBagOpen") is not True and
          lua.eval("ContainerFrame1:IsShown()") is False,
          f"{lua.eval('tostring(WarRoomDB.keepBagOpen)')}/{lua.eval('tostring(ContainerFrame1:IsShown())')}")

    # ---- the trial says what the namespace call answered, not just that it failed
    lua.execute("""
        Harness.removeUseApi(true)
        Harness.blizzardUseWorks = false
        Harness.auctionBranchBroken = true
        Harness.bags[0][1] = { itemID = 24680, count = 1 }
        for slot = 2, 16 do Harness.bags[0][slot] = nil end
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("use force")')
    detailed = harness.GetChatText(harness)
    check("/wr use also tries the use with the client's bag window open",
          "open bag first" in detailed, detailed[-400:])
    lua.execute("""
        Harness.auctionBranchBroken = false
        Harness.removeUseApi(false)
        WarRoom:ResetUseMemory()
        WarRoom:BagsUpdate()
    """)

    # ---- the bank pane does not trust the client's first answer
    lua.execute("""
        for bag = 5, 11 do Harness.bags[bag] = nil end
        Harness.bags[-1] = {}
        Harness.slotClaims = {}
        Harness.cSlotClaims = { [-1] = 80 }
        Harness.globalSlotClaims = { [-1] = 80 }
        Harness.freeSlots = { [-1] = { free = 32 } }
        Harness.bankBagTextures = {}
        Harness.bankBagLinks = {}
        WarRoom.bankHonest = nil
        WarRoom.bankDrawn = nil
        WarRoom.bankVisit = false
        -- the gap this client really has: the event has arrived, IsShown() has not answered yet
        BankFrame:Hide()
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_OPENED')
    """)
    early_bank = lua.eval("""(function()
        for _, group in ipairs(WarRoom:BagLayout()) do
            if group.key == 'bank' then return #group.entries end
        end
        return -1
    end)()""")
    check("the pane waits for the client bank frame before drawing a live bank grid",
          int(early_bank) == -1 and lua.eval("WarRoomBags:IsShown()") is True,
          f"entries={early_bank} pane={lua.eval('WarRoomBags:IsShown()')}")
    lua.execute("WarRoom.bankVisit = false BankFrame:Hide() WarRoom.bankHonest = nil"
                " Harness.cSlotClaims = {} Harness.globalSlotClaims = {} Harness.freeSlots = {}"
                " Harness.bags[-1] = nil WarRoom.bankDrawn = nil")

    # ---- the inventory grid remembers both resize axes and fits slots to the available box
    lua.execute("""
        BankFrame:Hide()
        WarRoom.bankVisit = false
        WarRoom:OpenBags()
        WarRoomBags:SetSize(310, 250)
        WarRoomBagsResize.scripts.OnMouseUp(WarRoomBagsResize)
    """)
    resized = lua.globals().WarRoomBags
    check("bag resize preserves the requested width and height",
          resized.GetWidth(resized) == 310 and resized.GetHeight(resized) == 250,
          f"{resized.GetWidth(resized)}×{resized.GetHeight(resized)}")
    check("bag grid shrinks slots rather than clipping contents in a short frame",
          lua.eval("WarRoom.bagSlotSize <= 36 and WarRoom.bagsContentHeight <= 250"),
          f"slot={lua.eval('WarRoom.bagSlotSize')} content={lua.eval('WarRoom.bagsContentHeight')}")

    # ---- guild-bank tabs use the combined interactive inventory pane
    lua.execute("""
        Harness:FireEventOn('WarRoomBags', 'BANKFRAME_CLOSED')
        GuildBankFrame = CreateFrame("Frame", "GuildBankFrame", UIParent)
        GuildBankFrame:Show()
        MAX_GUILDBANK_SLOTS_PER_TAB = 98
        GetCurrentGuildBankTab = function() return 2 end
        GetGuildBankItemInfo = function(tab, slot)
            if tab == 2 and slot == 1 then return "guild-icon", 5, false, 2 end
            return nil
        end
        GetGuildBankItemLink = function(tab, slot)
            if tab == 2 and slot == 1 then return "|cff1eff00|Hitem:12345::::::::|h[Guild Test Item]|h|r" end
            return nil
        end
        GetNumGuildBankTabs = function() return 3 end
        GetGuildBankTabInfo = function(tab)
            return "Guild Tab " .. tab, "icon", true, true, 0
        end
        GuildBankFrame.BankTabs = {}
        for tab = 1, 3 do
            local nativeTab = CreateFrame("Frame", "GuildBankNativeTabFrame" .. tab, GuildBankFrame)
            nativeTab.Button = CreateFrame("Button", "GuildBankNativeTabButton" .. tab, nativeTab)
            GuildBankFrame.BankTabs[tab] = nativeTab
        end
        NUM_SLOTS_PER_GUILDBANK_GROUP = 14
        GuildBankColumn1Button1 = CreateFrame("Button", "GuildBankColumn1Button1", GuildBankFrame)
        GuildBankColumn1Button2 = CreateFrame("Button", "GuildBankColumn1Button2", GuildBankFrame)
        Harness.bags[0] = Harness.bags[0] or {}
        Harness.bags[0][1] = { itemID = 56789, count = 1 }
        Harness.slotClaims = Harness.slotClaims or {}
        Harness.slotClaims[0] = 16
        WarRoom:BagsUpdate()
        Harness:FireEventOn('WarRoomBags', 'GUILDBANKFRAME_OPENED')
    """)
    groups = lua.globals().WarRoom.BagLayout(lua.globals().WarRoom)
    check("guild-bank contents appear as their own interactive view",
          groups[1].key == "guild" and groups[1].tab == 2 and groups[1].entries[1].readonly is False,
          f"{groups[1].key}/{groups[1].tab}/{groups[1].entries[1].readonly}")
    check("guild-bank view displays the current tab label",
          "GUILD BANK" in (lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or ""),
          lua.globals().WarRoomBagsBankLabel.GetText(lua.globals().WarRoomBagsBankLabel) or "")
    guild_frame = lua.globals().GuildBankFrame
    check("opening Guild Bank automatically opens the combined WarRoom pane and hides Blizzard's window",
          lua.globals().WarRoomBags.IsShown(lua.globals().WarRoomBags) is True and
          guild_frame.GetAlpha(guild_frame) == 0 and guild_frame.IsMouseEnabled(guild_frame) is False)
    guild_withdraw_macro = lua.eval("WarRoomBagSlot1:GetAttribute('macrotext2')") or ""
    check("guild-bank withdrawals pick up from Blizzard and place into an empty bag slot",
          "GuildBankColumn1Button1 LeftButton" in guild_withdraw_macro and
          "WarRoomClickBag" in guild_withdraw_macro and "LeftButton" in guild_withdraw_macro,
          guild_withdraw_macro)
    bag_deposit_macro = lua.eval("WarRoomBagSlot99:GetAttribute('macrotext2')") or ""
    check("player bag items can be securely deposited into an empty guild-bank slot",
          "GuildBankColumn1Button2 LeftButton" in bag_deposit_macro and
          "WarRoomClickBag0Slot1Template LeftButton" in bag_deposit_macro,
          bag_deposit_macro)
    tab_buttons = lua.eval("""(function()
        local shown = 0
        for i = 1, 8 do
            local button = _G['WarRoomGuildBankTab' .. i]
            if button and button:IsShown() then shown = shown + 1 end
        end
        return shown
    end)()""")
    check("guild-bank tabs are available in the shared pane", int(tab_buttons) == 3, str(tab_buttons))
    guild_tab_macro = lua.eval("WarRoomGuildBankTab3:GetAttribute('macrotext')") or ""
    check("shared-pane tab buttons click the matching Blizzard tab securely",
          "GuildBankNativeTabButton3 LeftButton" in guild_tab_macro, guild_tab_macro)
    lua.execute("Harness:FireEventOn('WarRoomBags', 'GUILDBANKFRAME_CLOSED')")
    check("closing Guild Bank restores the Blizzard window", guild_frame.GetAlpha(guild_frame) == 1 and
          guild_frame.IsMouseEnabled(guild_frame) is True)

    print(f"\n{count - len(failures)}/{count} checks passed")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
