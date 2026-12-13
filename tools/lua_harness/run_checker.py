#!/usr/bin/env python3
"""Headless smoke tests for the standalone Checker addon (Lua 5.1 via lupa)."""
from __future__ import annotations

import sys
from pathlib import Path

import lupa

ROOT = Path(__file__).resolve().parents[2]
HARNESS = ROOT / "tools" / "lua_harness"
failures: list[str] = []
checks = 0


def check(label: str, ok: bool, detail: str = "") -> None:
    global checks
    checks += 1
    if not ok:
        failures.append(f"FAIL {label}" + (f": {detail}" if detail else ""))


lua = lupa.LuaRuntime(unpack_returned_tuples=True)
lua.execute((HARNESS / "wow_stub.lua").read_text(encoding="utf-8"))
lua.execute('assert(loadfile("addon/Checker/Checker.lua"))("Checker")')
lua.execute('Harness:FireEvent("ADDON_LOADED", "Checker")')

# Seed the stub's local item metadata via its public test table.
for item_id, name, cls, subcls, vendor in [
    (900001, "Craftsman's Writ: Copper Bar", "Quest", "Quest", 0),
    (900002, "Copper Bar", "Trade Goods", "Metal", 12),
    (900003, "Plans: Mithril Spurs", "Recipe", "Blacksmithing", 500),
    (900004, "Vendor Example", "Trade Goods", "Other", 1000),
    (900009, "Vendor Sale Lead", "Trade Goods", "Other", 2500),
    (900010, "Vendor Sale Lead Two", "Trade Goods", "Other", 2500),
    (900011, "Mithril Spurs", "Armor", "Miscellaneous", 1000),
    (900012, "Mithril Bar", "Trade Goods", "Metal", 0),
    (900013, "Solid Grinding Stone", "Trade Goods", "Parts", 0),
    (900014, "Mild Spices", "Trade Goods", "Other", 1),
    (900015, "Empty Vial", "Trade Goods", "Other", 1),
]:
    lua.globals().Harness["items"][item_id] = lua.table_from({
        "name": name, "class": cls, "subclass": subcls, "sellPrice": vendor,
        "maxStack": 20,
    })

lua.execute(r''' 
C_Item = { RequestLoadItemDataByID = function(itemID)
  Harness.requestedItemData = Harness.requestedItemData or {}
  Harness.requestedItemData[itemID] = true
end }
Harness.browseResults = {
  { itemKey = { itemID = 900001, itemName = "Craftsman's Writ: Copper Bar" }, minPrice = 200, totalQuantity = 1 },
  { itemKey = { itemID = 900002, itemName = "Copper Bar" }, minPrice = 300, totalQuantity = 1 },
  { itemKey = { itemID = 900002, itemName = "Copper Bar" }, minPrice = 400, totalQuantity = 1 },
  { itemKey = { itemID = 900003, itemName = "Plans: Mithril Spurs" }, minPrice = 500, totalQuantity = 1 },
  { itemKey = { itemID = 900004, itemName = "Vendor Example" }, minPrice = 800, totalQuantity = 3 },
  { itemKey = { itemID = 900005 }, minPrice = 100, totalQuantity = 1 },
  { itemKey = { itemID = 900006 }, minPrice = 11900, totalQuantity = 1 },
  { itemKey = { itemID = 900007 }, minPrice = 800, totalQuantity = 1 },
  { itemKey = { itemID = 900008 }, minPrice = 950, totalQuantity = 1 },
  { itemKey = { itemID = 900009 }, minPrice = 1500, totalQuantity = 2 },
  { itemKey = { itemID = 900010 }, minPrice = 500, totalQuantity = 1 },
  { itemKey = { itemID = 900011 }, minPrice = 5000, totalQuantity = 4 },
  { itemKey = { itemID = 900012 }, minPrice = 1000, totalQuantity = 10 },
  { itemKey = { itemID = 900013 }, minPrice = 1000, totalQuantity = 10 },
  { itemKey = { itemID = 900014 }, minPrice = 100, totalQuantity = 10 },
  { itemKey = { itemID = 900015 }, minPrice = 100, totalQuantity = 10 },
}
Harness.browseFull = false
Checker:StartScan()
Harness:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
Harness.browseFull = true
Harness:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
''')

for item_id, name, vendor in [
    (900005, "Craftsman's Writ: Big Bronze Bomb", 0),
    (900006, "Big Bronze Bomb", 1000),
    (900007, "Vendor Lead", 1000),
    (900008, "Fair Vendor Price", 1000),
]:
    lua.globals().Harness["items"][item_id] = lua.table_from({
        "name": name, "class": "Trade Goods", "subclass": "Test",
        "sellPrice": vendor, "maxStack": 20,
    })
lua.execute('Harness:FireEvent("GET_ITEM_INFO_RECEIVED", 900005, true); Harness:FireEvent("GET_ITEM_INFO_RECEIVED", 900006, true); Harness:FireEvent("GET_ITEM_INFO_RECEIVED", 900007, true); Harness:FireEvent("GET_ITEM_INFO_RECEIVED", 900008, true)')

checker = lua.globals().Checker
check("scan completed", not checker.scan.running)
check("default writ ceiling is 3g", lua.globals().CheckerDB.settings.writLimit == 30000)
check("default plan ceiling is 3g", lua.globals().CheckerDB.settings.planLimit == 30000)
check("default AH-to-vendor minimum is 10s", lua.globals().CheckerDB.settings.dealMin == 1000)
check("default AH-to-vendor maximum is 3g", lua.globals().CheckerDB.settings.dealLimit == 30000)
check("scan indexed item results", lua.eval("(function(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end)(Checker.scan.items)") == 15)
check("item metadata requests queued for unresolved AH IDs", lua.eval("Harness.requestedItemData[900005] and Harness.requestedItemData[900006]") is True)
check("writ mapped to required item", len(checker.writRows) == 2 and checker.writRows[1].requested == "Copper Bar")
check("late-loaded writ and item names become a candidate", checker.writRows[2].requested == "Big Bronze Bomb" and checker.writRows[2].completeCost == 12000 and checker.writRows[2].underLimit is True)
check("cheapest requested item unit used", checker.writRows[1].targetCost == 300,
      str(checker.writRows[1].targetCost))
check("Blacksmithing plan found", len(checker.planRows) == 1 and checker.planRows[1].name == "Plans: Mithril Spurs")
check("vendor-value candidates use resolved vendor sell values", len(checker.vendorRows) == 4 and
      lua.eval("(function(rows) local a,b,c=false,false,false; for _,r in ipairs(rows) do if r.itemID==900004 then a=true elseif r.itemID==900007 then b=true elseif r.itemID==900009 then c=true end end; return a and b and c end)(Checker.vendorRows)"))
check("above-vendor listing is not flagged", lua.eval("(function(rows) for _,r in ipairs(rows) do if r.itemID==900008 then return false end end; return true end)(Checker.vendorRows)"))
check("low-price tab filters below 10s and keeps observed vendor resale candidates", len(checker.lowPriceRows) == 1 and checker.lowPriceRows[1].itemID == 900009)
check("low-price candidates rank by vendor resale profit", checker.lowPriceRows[1].vendorProfit == 1000)

# The configured 3g maximum is inclusive.
lua.execute(r'''
CheckerDB.items = {
  {itemID=1, name="Craftsman's Writ: Copper Bar", price=1000, quantity=1, vendor=0, offers={{price=1000,quantity=1}}},
  {itemID=2, name="Copper Bar", price=29000, quantity=1, vendor=0, offers={{price=29000,quantity=1}}},
}
Checker:Refresh()
''')
check("exactly 3g remains within the ceiling", checker.writRows[1].completeCost == 30000 and checker.writRows[1].underLimit is True)
lua.execute('CheckerDB.items[2].price = 29001; CheckerDB.items[2].offers[1].price = 29001; Checker:Refresh()')
check("above 3g is outside the ceiling", checker.writRows[1].completeCost == 30001 and checker.writRows[1].underLimit is False)

# Writ tab ranks by combined live cost, not by writ price or threshold status.
lua.execute(r'''
CheckerDB.items = {
  {itemID=10, name="Craftsman's Writ: Copper Bar", price=500, quantity=1, vendor=0, offers={{price=500,quantity=1}}},
  {itemID=11, name="Copper Bar", price=1000, quantity=1, vendor=0, offers={{price=1000,quantity=1}}},
  {itemID=12, name="Craftsman's Writ: Rough Stone", price=100, quantity=1, vendor=0, offers={{price=100,quantity=1}}},
  {itemID=13, name="Rough Stone", price=100, quantity=1, vendor=0, offers={{price=100,quantity=1}}},
}
Checker:Refresh()
''')
check("lowest combined writ cost is first", checker.writRows[1].requested == "Rough Stone" and checker.writRows[1].completeCost == 200)

# A multi-unit writ must have enough observed stock and use the cheapest quantity ladder.
lua.execute(r'''
CheckerDB.items = {
  {itemID=3, name="Craftsman's Writ: Crafted Solid Shot", price=100, quantity=1, vendor=0, offers={{price=100,quantity=1}}},
  {itemID=4, name="Crafted Solid Shot", price=4, quantity=200, vendor=0,
    offers={{price=4,quantity=150},{price=5,quantity=50}}},
}
Checker:Refresh()
''')
check("200-item writ quantity costed from offers", checker.writRows[1].quantity == 200 and checker.writRows[1].targetCost == 850)
check("multi-item total includes writ", checker.writRows[1].completeCost == 950 and checker.writRows[1].underLimit is True)

# Names may differ only in punctuation/spacing between the writ and the crafted item.
lua.execute(r'''
CheckerDB.items = {
  {itemID=5, name="Craftsman's Writ: Potion of Demonslaying", price=100, quantity=1, vendor=0, offers={{price=100,quantity=1}}},
  {itemID=6, name="Potion of Demon Slaying", price=200, quantity=1, vendor=0, offers={{price=200,quantity=1}}},
}
Checker:Refresh()
''')
check("writ/item names normalize punctuation and spacing", checker.writRows[1].target is not None)

# Recipe economics, explicit 10s–3g bounds, ranked resale, and observed vendor flips.
lua.execute(r'''
CheckerDB.settings.planLimit = 30000
CheckerDB.settings.dealMin = 1000
CheckerDB.settings.dealLimit = 30000
CheckerDB.recipes = {
  [1] = {recipeID=1, name="Sample Spurs", outputItemID=101, outputQuantity=2, learned=false,
    reagents={{itemIDs={102}, name="Sample Bar", count=3}, {itemIDs={103}, name="Sample Stone", count=1}}},
}
CheckerDB.vendorCosts = {
  [114] = {unitPrice=2, merchant="Test Merchant", available=10},
  [115] = {unitPrice=4, merchant="Test Merchant", available=10},
}
CheckerDB.items = {
  {itemID=100, name="Plans: Sample Spurs", price=2500, quantity=1, offers={{price=2500,quantity=1}}},
  {itemID=101, name="Sample Spurs", price=10000, quantity=4, offers={{price=10000,quantity=4}}},
  {itemID=102, name="Sample Bar", price=2000, quantity=10, offers={{price=2000,quantity=10}}},
  {itemID=103, name="Sample Stone", price=1000, quantity=10, offers={{price=1000,quantity=10}}},
  {itemID=110, name="Low A", price=1000, quantity=1, vendor=5000, vendorKnown=true, offers={{price=1000,quantity=1}}},
  {itemID=111, name="Low B", price=3000, quantity=1, vendor=4500, vendorKnown=true, offers={{price=3000,quantity=1}}},
  {itemID=112, name="Too Cheap", price=999, quantity=1, vendor=5000, vendorKnown=true, offers={{price=999,quantity=1}}},
  {itemID=113, name="Over Cap", price=30001, quantity=1, vendor=40000, vendorKnown=true, offers={{price=30001,quantity=1}}},
  {itemID=114, name="Vendor Spice", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=115, name="Vendor Vial", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=116, name="Merchant Example", price=100, quantity=10, offers={{price=100,quantity=10}}},
}
Checker:IndexSavedRecipes()
Checker:Refresh()
''')
check("plan resale includes yield, 5% fee, mats, and plan cost", checker.planRows[1].planProfit.status == "priced" and
      checker.planRows[1].planProfit.saleNet == 19000 and checker.planRows[1].planProfit.materialCost == 7000 and
      checker.planRows[1].planProfit.firstCraftProfit == 9500)
check("plan exposes repeat-craft profit and payback", checker.planRows[1].planProfit.repeatCraftProfit == 12000 and
      checker.planRows[1].planProfit.breakEvenCrafts == 1)
lua.execute(r'''
C_TradeSkillUI = {
  GetBaseProfessionInfo = function() return 164, "Blacksmithing" end,
  GetAllRecipeIDs = function() return {77} end,
  GetRecipeInfo = function(id) return {name="Sample Spurs", learned=false} end,
  GetRecipeSchematic = function(id, recraft) return {
    outputItemID=101, quantityMin=2,
    reagentSlotSchematics={
      {quantityRequired=3, reagents={{itemID=102}}},
      {quantityRequired=1, reagents={{itemID=103}}},
    },
  } end,
}
assert(Checker:ScanBlacksmithRecipes())
''')
check("client Blacksmithing schematic capture stores recipe output and reagents", lua.globals().CheckerDB.recipes[77].outputItemID == 101 and
      lua.globals().CheckerDB.recipes[77].outputQuantity == 2 and len(lua.globals().CheckerDB.recipes[77].reagents) == 2)
lua.execute('CheckerDB.recipes[77].reagents[1].itemIDs = {9999}; Checker:Refresh()')
check("missing required AH materials are not reported as profitable", checker.planRows[1].planProfit.status == "reagents not all listed" and
      checker.planRows[1].planProfit.missing[1] is not None)
lua.execute('CheckerDB.recipes[77].reagents[1].itemIDs = {102}; Checker:Refresh()')
check("low-price bounds are inclusive and rank vendor profit",   len(checker.lowPriceRows) == 2 and
      checker.lowPriceRows[1].itemID == 110 and checker.lowPriceRows[1].vendorProfit == 4000 and
      checker.lowPriceRows[2].itemID == 111)
check("vendor-to-AH flips apply 5% cut and rank net profit", len(checker.vendorFlipRows) == 2 and
      checker.vendorFlipRows[1].itemID == 114 and checker.vendorFlipRows[1].vendorFlipProfit == 93 and
      checker.vendorFlipRows[2].itemID == 115 and checker.vendorFlipRows[2].vendorFlipProfit == 91)
lua.execute(r'''
UnitName = function() return "Observed Vendor" end
C_MerchantFrame = {
  GetNumItems = function() return 1 end,
  GetItemInfo = function() return {name="Merchant Example", price=5, quantity=1, numAvailable=8, extendedCost=false} end,
  GetItemLink = function() return Harness.MakeLink(116, "Merchant Example") end,
}
Harness:FireEvent("MERCHANT_SHOW")
''')
check("merchant visit records actual cost/stock and refreshes arbitrage", lua.globals().CheckerDB.vendorCosts[116].unitPrice == 5 and
      lua.globals().CheckerDB.vendorCosts[116].available == 8 and
      lua.eval("(function(rows) for _,r in ipairs(rows) do if r.itemID==116 then return r.vendorFlipProfit==90 end end return false end)(Checker.vendorFlipRows)"))

# Exercise UI construction and commands, including persistence defaults.
lua.execute('SlashCmdList.CHECKER("status")')
check("panel builds", checker.frame is not None)
lua.execute('Checker.activeTab = "reference"; Checker:Refresh(); local r=Checker.frame.rows[1]; r:GetScript("OnEnter")(r)')
check("rows render clickable item links", "|Hitem:" in checker.frame.rows[1].text.GetText(checker.frame.rows[1].text))
check("hover shows AH snapshot tooltip", len(lua.globals().GameTooltip.lines) >= 4 and
      lua.globals().GameTooltip.lines[1].text == "Checker · live AH snapshot")
lua.execute('Checker.frame.rows[1]:GetScript("OnClick")(Checker.frame.rows[1])')
check("click echoes item link to chat", lua.eval("(function() for _,m in ipairs(Harness.chat) do if string.find(m, '|Hitem:', 1, true) then return true end end return false end)()"))

# Existing installs migrate the shipped 1g defaults once; explicit custom values survive.
migration_lua = lupa.LuaRuntime(unpack_returned_tuples=True)
migration_lua.execute((HARNESS / "wow_stub.lua").read_text(encoding="utf-8"))
migration_lua.execute("CheckerDB = {settings={writLimit=10000, planLimit=10000}, items={}}")
migration_lua.execute('assert(loadfile("addon/Checker/Checker.lua"))("Checker")')
migration_lua.execute('Harness:FireEvent("ADDON_LOADED", "Checker")')
check("saved 1g defaults migrate to 3g", migration_lua.eval("CheckerDB.settings.writLimit == 30000 and CheckerDB.settings.planLimit == 30000"))
migration_lua2 = lupa.LuaRuntime(unpack_returned_tuples=True)
migration_lua2.execute((HARNESS / "wow_stub.lua").read_text(encoding="utf-8"))
migration_lua2.execute("CheckerDB = {settings={writLimit=12500, planLimit=7500, schemaVersion=3}, items={}}")
migration_lua2.execute('assert(loadfile("addon/Checker/Checker.lua"))("Checker")')
migration_lua2.execute('Harness:FireEvent("ADDON_LOADED", "Checker")')
check("user custom caps survive reload migration", migration_lua2.eval("CheckerDB.settings.writLimit == 12500 and CheckerDB.settings.planLimit == 7500"))

if failures:
    print("\n".join(failures))
    print(f"{len(failures)}/{checks} Checker checks failed")
    sys.exit(1)
print(f"{checks}/{checks} Checker checks passed")
