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
]:
    lua.globals().Harness["items"][item_id] = lua.table_from({
        "name": name, "class": cls, "subclass": subcls, "sellPrice": vendor,
        "maxStack": 20,
    })

lua.execute(r''' 
Harness.browseResults = {
  { itemKey = { itemID = 900001, itemName = "Craftsman's Writ: Copper Bar" }, minPrice = 200, totalQuantity = 1 },
  { itemKey = { itemID = 900002, itemName = "Copper Bar" }, minPrice = 300, totalQuantity = 1 },
  { itemKey = { itemID = 900002, itemName = "Copper Bar" }, minPrice = 400, totalQuantity = 1 },
  { itemKey = { itemID = 900003, itemName = "Plans: Mithril Spurs" }, minPrice = 500, totalQuantity = 1 },
  { itemKey = { itemID = 900004, itemName = "Vendor Example" }, minPrice = 800, totalQuantity = 3 },
}
Harness.browseFull = false
Checker:StartScan()
Harness:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
Harness.browseFull = true
Harness:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
''')

checker = lua.globals().Checker
check("scan completed", not checker.scan.running)
check("scan indexed item results", lua.eval("(function(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end)(Checker.scan.items)") == 4)
check("writ mapped to required item", len(checker.writRows) == 1 and checker.writRows[1].requested == "Copper Bar")
check("writ + required items below 1g", checker.writRows[1].underLimit is True,
      str(checker.writRows[1].completeCost))
check("cheapest requested item unit used", checker.writRows[1].targetCost == 300,
      str(checker.writRows[1].targetCost))
check("Blacksmithing plan found", len(checker.planRows) == 1 and checker.planRows[1].name == "Plans: Mithril Spurs")
check("vendor-value candidate found", len(checker.vendorRows) == 1 and checker.vendorRows[1].itemID == 900004)

# Exact 1g is not "under 1g".
lua.execute(r'''
CheckerDB.items = {
  {itemID=1, name="Craftsman's Writ: Copper Bar", price=300, quantity=1, vendor=0, offers={{price=300,quantity=1}}},
  {itemID=2, name="Copper Bar", price=9700, quantity=1, vendor=0, offers={{price=9700,quantity=1}}},
}
Checker:Refresh()
''')
# Refresh rebuilds derived data from the saved market snapshot.
check("threshold is strictly below 1g", checker.writRows[1].completeCost == 10000 and checker.writRows[1].underLimit is False)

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

# Exercise UI construction and commands, including persistence defaults.
lua.execute('SlashCmdList.CHECKER("status")')
check("panel builds", checker.frame is not None)

if failures:
    print("\n".join(failures))
    print(f"{len(failures)}/{checks} Checker checks failed")
    sys.exit(1)
print(f"{checks}/{checks} Checker checks passed")
