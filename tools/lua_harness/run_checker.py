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
    (900016, "Vendor-only Widget", "Armor", "Miscellaneous", 20000),
    (900017, "Luxury Widget", "Armor", "Miscellaneous", 250000),
    (900018, "Trainer Widget", "Armor", "Miscellaneous", 30000),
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
local records = {
  {900001,200,1}, {900002,300,2}, {900003,500,1}, {900004,800,3},
  {900005,100,1}, {900006,11900,1}, {900007,800,1}, {900008,950,1},
  {900009,1500,2}, {900010,500,1}, {900011,5000,4}, {900012,1000,10},
  {900013,1000,10}, {900014,100,10}, {900015,100,10},
}
AUCTIONATOR_PRICE_DATABASE = { ["__dbversion"] = 8.3, ["Test Realm"] = {} }
for _, record in ipairs(records) do
  AUCTIONATOR_PRICE_DATABASE["Test Realm"][tostring(record[1])] = { m=record[2], a={ ["1"] = record[3] } }
end
AUCTIONATOR_PRICE_DATABASE["Test Realm"]["p:900099"] = {m=1, a={["1"]=999}}
AUCTIONATOR_PRICE_DATABASE["Test Realm"]["gr:900002:1"] = {m=1, a={["1"]=999}}
Auctionator = {
  State = { CurrentRealm = "Test Realm" },
  FullScan = { Events = { ScanComplete = "replicate_scan_complete" } },
  IncrementalScan = { Events = { ScanComplete = "full_incremental_scan_complete" } },
  EventBus = { Register = function(self, listener, events)
    Harness.auctionatorListener = listener
    Harness.auctionatorScanEvents = events
  end },
  API = { v1 = { RegisterForDBUpdate = function(addonName, callback)
    Harness.auctionatorUpdate = callback
  end } }
}
''')
lua.execute('Harness:FireEvent("PLAYER_LOGIN")')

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
check("Checker has no AH scan state or browse loop", lua.eval("Checker.scan == nil"))
check("Auctionator update callback registered", lua.eval("type(Harness.auctionatorUpdate) == 'function'"))
check("Auctionator import recorded as the active source", lua.globals().CheckerDB.lastScan.source == "auctionator")
check("default writ maximum is unlimited", lua.globals().CheckerDB.settings.writLimit == 0)
check("default plan maximum is unlimited", lua.globals().CheckerDB.settings.planLimit == 0)
check("default AH-to-vendor minimum is 1c", lua.globals().CheckerDB.settings.dealMin == 1)
check("default AH-to-vendor and crate maximum is unlimited", lua.globals().CheckerDB.settings.dealLimit == 0)
check("default AH-to-vendor minimum profit is strictly over 20c", lua.globals().CheckerDB.settings.dealMinProfit == 20)
check("Auctionator item prices indexed, while pets and random-stat keys are ignored", lua.eval("#CheckerDB.items == 15 and Checker.savedItemsByID[900002].price == 300 and Checker.savedItemsByID[900099] == nil"))
check("item metadata requests queued for unresolved AH IDs", lua.eval("Harness.requestedItemData[900005] and Harness.requestedItemData[900006]") is True)
check("writ mapped to required item", len(checker.writRows) == 2 and checker.writRows[1].requested == "Copper Bar")
check("late-loaded writ and item names become a candidate", checker.writRows[2].requested == "Big Bronze Bomb" and checker.writRows[2].completeCost == 12000 and checker.writRows[2].underLimit is True)
check("cheapest requested item unit used", checker.writRows[1].targetCost == 300,
      str(checker.writRows[1].targetCost))
check("unmatched Blacksmithing plans are not shown as profitable opportunities", len(checker.planRows) == 0)
check("vendor-value candidates use resolved vendor sell values", len(checker.vendorRows) == 4 and
      lua.eval("(function(rows) local a,b,c=false,false,false; for _,r in ipairs(rows) do if r.itemID==900004 then a=true elseif r.itemID==900007 then b=true elseif r.itemID==900009 then c=true end end; return a and b and c end)(Checker.vendorRows)"))
check("above-vendor listing is not flagged", lua.eval("(function(rows) for _,r in ipairs(rows) do if r.itemID==900008 then return false end end; return true end)(Checker.vendorRows)"))
check("AH-to-vendor includes profitable leads from 1c to 10g and ranks by descending profit", len(checker.lowPriceRows) == 5 and
      checker.lowPriceRows[1].itemID == 900010 and checker.lowPriceRows[1].vendorProfit == 2000 and
      checker.lowPriceRows[2].itemID == 900009 and checker.lowPriceRows[2].vendorProfit == 1000)
lua.execute('AUCTIONATOR_PRICE_DATABASE["Test Realm"]["900002"].m = 250; Harness.auctionatorUpdate()')
check("ordinary Auctionator database updates do not refresh Checker", checker.savedItemsByID[900002].price == 300)
lua.execute('Harness:FireEvent("AUCTION_HOUSE_CLOSED")')
check("leaving the AH after a search does not trigger a Checker import", checker.savedItemsByID[900002].price == 300)
lua.execute('Harness.auctionatorListener:ReceiveEvent("replicate_scan_complete")')
check("full-scan completion imports prices immediately without waiting for AH close", checker.savedItemsByID[900002].price == 250 and checker.writRows[1].targetCost == 250, f"price={checker.savedItemsByID[900002].price} target={checker.writRows[1].targetCost} pending={checker.auctionatorImportPending}")
lua.execute('AUCTIONATOR_PRICE_DATABASE["Test Realm"]["900002"].m = 225; Harness:FireEvent("AUCTION_HOUSE_CLOSED")')
check("closing the AH does not trigger a second import", checker.savedItemsByID[900002].price == 250)
lua.execute('AUCTIONATOR_PRICE_DATABASE["Test Realm"]["900002"].m = 225; DEFAULT_CHAT_FRAME:AddMessage("Auctionator: Finished processing 7,456 items.")')
check("Auctionator's finished-processing chat line imports prices immediately", checker.savedItemsByID[900002].price == 225 and checker.writRows[1].targetCost == 225)
lua.execute('AUCTIONATOR_PRICE_DATABASE["Test Realm"]["900002"].m = 200; DEFAULT_CHAT_FRAME:AddMessage("Auctionator: Searching for items")')
check("non-completion Auctionator chat does not trigger an import", checker.savedItemsByID[900002].price == 225)
check("legacy scan command alias imports locally without creating a scanner", lua.eval("Checker:StartScan() == 15 and Checker.scan == nil"))

# No default combined writ maximum: higher totals remain in the list.
lua.execute(r'''
CheckerDB.items = {
  {itemID=1, name="Craftsman's Writ: Copper Bar", price=1000, quantity=1, vendor=0, offers={{price=1000,quantity=1}}},
  {itemID=2, name="Copper Bar", price=99000, quantity=1, vendor=0, offers={{price=99000,quantity=1}}},
}
Checker:Refresh()
''')
check("exactly 10g remains within the unlimited range", checker.writRows[1].completeCost == 100000 and checker.writRows[1].underLimit is True)
lua.execute('CheckerDB.items[2].price = 99001; CheckerDB.items[2].offers[1].price = 99001; Checker:Refresh()')
check("writ cost above 10g stays included with no limit", checker.writRows[1].completeCost == 100001 and checker.writRows[1].underLimit is True)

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

# Recipe economics, 1c–10g bounds, >20c vendor margin, and observed vendor flips.
lua.execute(r'''
CheckerDB.settings.planLimit = 100000
CheckerDB.settings.dealMin = 1
CheckerDB.settings.dealLimit = 100000
CheckerDB.settings.dealMinProfit = 20
CheckerDB.recipes = {
  [1] = {recipeID=1, name="Sample Spurs", outputItemID=101, outputQuantity=2, learned=false,
    reagents={{itemIDs={102}, name="Sample Bar", count=3}, {itemIDs={103}, name="Sample Stone", count=1}}},
}
CheckerDB.vendorCosts = {
  [113] = {unitPrice=5, merchant="Test Merchant", available=10},
  [114] = {unitPrice=2, merchant="Test Merchant", available=10},
  [115] = {unitPrice=4, merchant="Test Merchant", available=10},
  [119] = {unitPrice=5, merchant="Test Merchant", available=10},
}
CheckerDB.items = {
  {itemID=100, name="Plans: Sample Spurs", price=2500, quantity=1, offers={{price=2500,quantity=1}}},
  {itemID=101, name="Sample Spurs", price=10000, quantity=4, offers={{price=10000,quantity=4}}},
  {itemID=102, name="Sample Bar", price=2000, quantity=10, offers={{price=2000,quantity=10}}},
  {itemID=103, name="Sample Stone", price=1000, quantity=10, offers={{price=1000,quantity=10}}},
  {itemID=110, name="Low A", price=1000, quantity=1, vendor=5000, vendorKnown=true, offers={{price=1000,quantity=1}}},
  {itemID=111, name="Low B", price=3000, quantity=1, vendor=4500, vendorKnown=true, offers={{price=3000,quantity=1}}},
  {itemID=112, name="Twenty Copper Margin", price=1000, quantity=1, vendor=1020, vendorKnown=true, offers={{price=1000,quantity=1}}},
  {itemID=113, name="Over 10g Cap", price=100001, quantity=1, vendor=200000, vendorKnown=true, offers={{price=100001,quantity=1}}},
  {itemID=118, name="One Copper Ask", price=1, quantity=1, vendor=50, vendorKnown=true, offers={{price=1,quantity=1}}},
  {itemID=119, name="Ten Gold Ask", price=100000, quantity=1, vendor=120000, vendorKnown=true, offers={{price=100000,quantity=1}}},
  {itemID=114, name="Vendor Spice", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=115, name="Vendor Vial", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=116, name="Merchant Example", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=120, name="Waylaid Crate: Apprentice Ore", price=800, quantity=1, offers={{price=800,quantity=1}}},
  {itemID=121, name="Copper Ore", price=300, quantity=20, offers={{price=300,quantity=20}}},
  {itemID=122, name="Tin Ore", price=50, quantity=40, offers={{price=50,quantity=40}}},
  {itemID=123, name="Waylaid Crate: Journeyman Ore", price=2500, quantity=1, offers={{price=2500,quantity=1}}},
  {itemID=124, name="Silver Ore", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=125, name="Iron Ore", price=30, quantity=20, offers={{price=30,quantity=20}}},
  {itemID=126, name="Waylaid Crate: Apprentice Textiles", price=1000, quantity=1, offers={{price=1000,quantity=1}}},
  {itemID=127, name="Linen Cloth", price=20, quantity=40, offers={{price=20,quantity=40}}},
  {itemID=128, name="Light Leather", price=20, quantity=20, offers={{price=20,quantity=20}}},
  {itemID=129, name="Waylaid Crate: Apprentice Herbs", price=9000, quantity=1, offers={{price=9000,quantity=1}}},
  {itemID=130, name="Peacebloom", price=50, quantity=20, offers={{price=50,quantity=20}}},
  {itemID=131, name="Waylaid Crate: Expert Ore", price=99000, quantity=1, offers={{price=99000,quantity=1}}},
  {itemID=132, name="Gold Ore", price=100, quantity=10, offers={{price=100,quantity=10}}},
  {itemID=133, name="Waylaid Crate: Artisan Ore", price=99000, quantity=1, offers={{price=99000,quantity=1}}},
  {itemID=134, name="Thorium Ore", price=100, quantity=20, offers={{price=100,quantity=20}}},
  {itemID=135, name="Waylaid Crate: Journeyman Parts", price=500, quantity=1, offers={{price=500,quantity=1}}},
}
Checker:IndexSavedRecipes()
Checker:Refresh()
''')
check("plan resale includes yield, 5% fee, mats, and plan cost", len(checker.planRows) == 1 and
      checker.planRows[1].planProfit.status == "priced" and checker.planRows[1].planProfit.ahGross == 20000 and
      checker.planRows[1].planProfit.ahNet == 19000 and checker.planRows[1].planProfit.materialCost == 7000 and
      checker.planRows[1].planProfit.totalCost == 9500 and checker.planRows[1].planProfit.ahProfit == 9500)
check("plan exposes repeat-craft profit, vendor comparison, and payback", checker.planRows[1].planProfit.ahRepeatProfit == 12000 and
      checker.planRows[1].planProfit.vendorProfit is None and checker.planRows[1].planProfit.breakEvenCrafts == 1 and
      checker.planRows[1].planProfit.bestRoute == "AH")
lua.execute('CheckerDB.recipes[1].name = "Different schematic label"; Checker:IndexSavedRecipes(); Checker:Refresh()')
check("plan title can match the AH-listed crafted output even when schematic title differs", len(checker.planRows) == 1 and
      checker.planRows[1].planProfit.recipe.name == "Different schematic label")
lua.execute('CheckerDB.recipes[1].name = "Sample Spurs"; Checker:IndexSavedRecipes(); Checker:Refresh()')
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
lua.execute('Checker.recipeCache[77].reagents[1].itemIDs = {9999}; Checker:Refresh()')
check("missing required AH materials exclude that plan and cannot claim profitability", len(checker.planRows) == 0)
lua.execute('''
Checker.recipeCache[77].reagents[1].itemIDs = {102}
CheckerDB.items[#CheckerDB.items+1] = {itemID=136, name="Plans: Vendor Widget", price=1000, quantity=1, offers={{price=1000,quantity=1}}}
CheckerDB.items[#CheckerDB.items+1] = {itemID=137, name="Vendor-only Widget", price=1000, quantity=10, offers={{price=1000,quantity=10}}}
CheckerDB.items[#CheckerDB.items+1] = {itemID=138, name="Widget Ore", price=100, quantity=10, offers={{price=100,quantity=10}}}
CheckerDB.recipes[78] = {recipeID=78, name="Vendor Widget", outputItemID=900016, outputQuantity=1,
  reagents={{itemIDs={138},name="Widget Ore",count=1}}}
Checker:IndexSavedRecipes()
Checker:Refresh()
''')
check("vendor-profit plan appears without an AH listing of its crafted output", len(checker.planRows) == 2 and
      checker.planRows[1].planProfit.bestRoute == "vendor" and checker.planRows[1].planProfit.vendorProfit == 18900 and
      checker.planRows[1].planProfit.ahProfit is None)
lua.execute(r'''
CheckerDB.recipes[79] = {recipeID=79, name="Trainer Widget", outputItemID=900018, outputQuantity=1, learned=false,
  reagents={{itemIDs={138},name="Widget Ore",count=1}}}
GetNumTrainerServices = function() return 1 end
GetTrainerServiceInfo = function(index) return "Trainer Widget", nil, nil, nil, nil, 500, "available" end
C_MerchantFrame = {
  GetNumItems = function() return 1 end,
  GetItemInfo = function() return {name="Plans: Vendor Widget", price=250, quantity=1, numAvailable=3, extendedCost=false} end,
  GetItemLink = function() return Harness.MakeLink(139, "Plans: Vendor Widget") end,
}
UnitName = function() return "Blacksmith Supplier" end
Harness:FireEvent("MERCHANT_SHOW")
Harness:FireEvent("TRAINER_SHOW")
Checker:IndexSavedRecipes()
Checker:Refresh()
''')
check("trainer and vendor learnable crafts join BS Profit using observed acquisition costs", len(checker.planRows) == 3 and
      checker.planRows[1].planProfit.sourceType == "Trainer" and checker.planRows[1].planProfit.planInvestment == 500 and
      checker.planRows[1].planProfit.bestProfit == 29400 and checker.planRows[2].planProfit.sourceType == "Vendor" and
      checker.planRows[2].planProfit.planInvestment == 250 and checker.planRows[2].planProfit.bestProfit == 19650 and
      lua.globals().CheckerDB.trainerCosts["trainerwidget"].price == 500 and lua.globals().CheckerDB.vendorCosts[139].unitPrice == 250)
lua.execute(r'''
CheckerDB.settings.planLimit = 0
CheckerDB.recipes[81] = {recipeID=81, name="Luxury Widget", outputItemID=900017, outputQuantity=1,
  reagents={{itemIDs={138},name="Widget Ore",count=1}}}
CheckerDB.items[#CheckerDB.items+1] = {itemID=150, name="Plans: Luxury Widget", price=150000, quantity=1, offers={{price=150000,quantity=1}}}
CheckerDB.items[#CheckerDB.items+1] = {itemID=900017, name="Luxury Widget", price=300000, quantity=1, offers={{price=300000,quantity=1}}}
Checker:IndexSavedRecipes()
Checker:Refresh()
''')
check("plan opportunities above 10g remain visible and rank by profit", len(checker.planRows) == 4 and
      checker.planRows[1].name == "Plans: Luxury Widget" and checker.planRows[1].planProfit.bestProfit == 134900)
lua.execute('SlashCmdList.CHECKER("plans")')
plan_line = checker.frame.rows[2].text.GetText(checker.frame.rows[2].text)
check("BS Profit tab shows vendor/trainer crafts alongside AH plans", checker.activeTab == "plans" and
      "|Hitem:900018|" in plan_line and "Trainer" in plan_line)

check("AH-to-vendor filters out exactly 20c and over-10g asks, includes 1c/10g, and ranks descending",   len(checker.lowPriceRows) == 4 and
      checker.lowPriceRows[1].itemID == 119 and checker.lowPriceRows[1].vendorProfit == 20000 and
      checker.lowPriceRows[2].itemID == 110 and checker.lowPriceRows[2].vendorProfit == 4000 and
      checker.lowPriceRows[3].itemID == 111 and checker.lowPriceRows[4].itemID == 118 and
      lua.eval("(function(rows) for _,r in ipairs(rows) do if r.itemID==112 or r.itemID==113 then return false end end return true end)(Checker.lowPriceRows)"))
check("Below Vendor applies the shared 10g ask cap and 20c profit floor", lua.eval("(function(rows) local found119=false; for _,r in ipairs(rows) do if r.itemID==113 then return false elseif r.itemID==119 then found119=true end end return found119 end)(Checker.vendorRows)"))
check("vendor-to-AH applies shared 10g cap and ranks profit after 5% fee", len(checker.vendorFlipRows) == 3 and
      checker.vendorFlipRows[1].itemID == 119 and checker.vendorFlipRows[1].vendorFlipProfit == 94995 and
      checker.vendorFlipRows[2].itemID == 114 and checker.vendorFlipRows[2].vendorFlipProfit == 93 and
      checker.vendorFlipRows[3].itemID == 115 and checker.vendorFlipRows[3].vendorFlipProfit == 91 and
      lua.eval("(function(rows) for _,r in ipairs(rows) do if r.itemID==113 then return false end end return true end)(Checker.vendorFlipRows)"))
check("Waylaid tab chooses the cheapest full accepted fill and adds crate cost", len(checker.crateRows) == 5 and
      checker.crateRows[1].crate.itemID == 126 and checker.crateRows[1].material.itemID == 128 and
      checker.crateRows[1].materialCost == 400 and checker.crateRows[1].combinedCost == 1400 and
      checker.crateRows[2].crate.itemID == 120 and checker.crateRows[2].material.itemID == 122 and
      checker.crateRows[2].combinedCost == 1800)
check("Waylaid combined range includes 10g and excludes over-cap or incomplete", checker.crateRows[4].combinedCost == 10000 and
      checker.crateRows[5].combinedCost == 100000 and
      lua.eval("(function(rows) for _,r in ipairs(rows) do if r.crate.itemID==133 or r.crate.itemID==135 then return false end end return true end)(Checker.crateRows)"))
lua.execute('CheckerDB.settings.dealLimit = 0; Checker:Refresh()')
check("no-limit AH-to-vendor includes profitable asks above 10g", lua.eval("(function(rows) for _,r in ipairs(rows) do if r.itemID==113 and r.price==100001 then return true end end return false end)(Checker.lowPriceRows)"))
check("no-limit crate range includes combined costs above 10g", lua.eval("(function(rows) for _,r in ipairs(rows) do if r.crate.itemID==133 and r.combinedCost==101000 then return true end end return false end)(Checker.crateRows)"))
lua.execute('SlashCmdList.CHECKER("dealcap 10"); SlashCmdList.CHECKER("dealcap 0")')
check("dealcap 0 restores no maximum", lua.globals().CheckerDB.settings.dealLimit == 0)
lua.execute('Checker.activeTab = "crates"; Checker:Refresh()')
check("Waylaid tab renders crate and material item links", "|Hitem:126|" in checker.frame.rows[1].text.GetText(checker.frame.rows[1].text) and
      "|Hitem:128|" in checker.frame.rows[1].text.GetText(checker.frame.rows[1].text))
lua.execute('SlashCmdList.CHECKER("crates"); Checker.frame.rows[1]:GetScript("OnClick")(Checker.frame.rows[1])')
check("/checker crates opens the tab and reports combined cost with both item links", checker.activeTab == "crates" and
      lua.eval("(function() local s=Harness.chat[#Harness.chat] or ''; return string.find(s, '|Hitem:126|', 1, true) and string.find(s, '|Hitem:128|', 1, true) and string.find(s, '14s', 1, true) end)()"))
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
check("legacy shipped caps migrate to unlimited and minimum stays 1c", migration_lua.eval("CheckerDB.settings.writLimit == 0 and CheckerDB.settings.planLimit == 0 and CheckerDB.settings.dealLimit == 0 and CheckerDB.settings.dealMin == 1"))
migration_lua3 = lupa.LuaRuntime(unpack_returned_tuples=True)
migration_lua3.execute((HARNESS / "wow_stub.lua").read_text(encoding="utf-8"))
migration_lua3.execute("CheckerDB = {settings={writLimit=30000, planLimit=30000, dealLimit=30000, dealMin=1000, schemaVersion=3}, items={}}")
migration_lua3.execute('assert(loadfile("addon/Checker/Checker.lua"))("Checker")')
migration_lua3.execute('Harness:FireEvent("ADDON_LOADED", "Checker")')
check("previous 3g/10g defaults migrate to unlimited and 1c", migration_lua3.eval("CheckerDB.settings.writLimit == 0 and CheckerDB.settings.planLimit == 0 and CheckerDB.settings.dealLimit == 0 and CheckerDB.settings.dealMin == 1"))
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
