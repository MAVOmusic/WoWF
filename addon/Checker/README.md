# Checker

A **separate**, standalone, read-only auction-house helper for WoW Forever (Interface 16001). Checker does not read Auctionator data and never buys, bids or posts.

## Install

Unzip `release/Checker-0.2.2.zip` into `World of Warcraft\_forever_\Interface\AddOns\` so the client sees `AddOns\Checker\Checker.toc`, then `/reload` or restart the client. Checker can run by itself or alongside other addons.

## Use

Open the Auction House, then run `/checker scan` or click **Scan AH** in the panel. The scan walks the client's browse-result pages and stores observed listings for each item. Leave the AH open until the scan finishes. It is a broad market snapshot, not an instant targeted search. Writ rows are sorted by the lowest combined writ-plus-required-item cost first.

`/checker` opens the panel. Tabs:

- **Writs** — Craftsman's Writs found in the current scan, requested crafted item inferred from the writ name, observed full required-item quantity cost, and combined cost. The initial ceiling is **10g inclusive**, and the combined writ plus full-item cost is sorted cheapest first. The special Crafted Solid Shot order is treated as 200 shots.
- **BS Profit** — listed `Plans:` items up to the configurable **10g plan-price cap**. Checker reads the Blacksmithing recipe schematics exposed by the client and matches plan titles against recipe names and crafted-output names/item IDs. A plan can be evaluated from an available schematic even if that recipe is not yet learned: the estimate assumes you buy the plan, learn it, then craft. Rows appear only when every required reagent has enough AH quantity at the observed asks and at least one sale route is profitable after both the plan ask and all material costs. Results compare AH sale proceeds after the 5% cut with vendor proceeds; they show first-craft cost/profit, repeat-craft profit, and plan payback, ranked by highest first-craft profit. An AH output listing is not required when client item data provides a vendor sell price. A plan is omitted—not shown as an opportunity—if recipe/reagent data, required AH quantities, or both sale values are unavailable, or neither route yields positive first-craft profit. Estimates use the minimum schematic output quantity and cheapest sufficient AH offers; they do not account for AH deposits, sell-through, or market changes. Check the craftable recipe's output and live prices before buying.
- **Crates** — finds AH-listed `Waylaid Crate:` items and pairs each with the cheapest currently observed **single accepted material option** and enough stock to fill it. Rows show the crate ask, selected material and full required quantity, material cost, and combined total; lowest total first. The default all-in range is **1c–10g inclusive**, shared with `/checker dealmin` and `/checker dealcap`. This estimates acquisition cost only, not Merchant’s Favor value or guaranteed reward. It needs the crate and enough material quantity in the latest AH scan; missing material prices/stock are omitted. Confirm the in-game crate tooltip because accepted options may change.
- **< Vendor** — observed AH-to-vendor resale candidates capped at **10g AH ask**, requiring more than **20c** vendor margin. Rows rank by resale profit; results require resolved client vendor-sale data. These are estimates before travel/time costs, not automated transactions.
- **AH → Vendor** — vendor-resell leads within the default **1c minimum to 10g maximum** AH buy-price range (inclusive), requiring vendor resale profit **strictly greater than 20c** and ranked highest-profit first. `/checker dealmin` and `/checker dealcap` adjust the price bounds; values are gold amounts unless suffixed with `g`, `s`, or `c` (for example `dealmin 1c`). AH price, observed vendor sell price, and profit per item are shown. The 20c profit floor suppresses tiny margins; it is not a guarantee that a listing is still available or that the item is worth buying.
- **Vendor → AH** — separate vendor-restock opportunities with AH asks capped at **10g**. When you visit a merchant, Checker records observed gold-priced item costs and stock (excluding extended-currency items); the tab compares those recorded costs with the AH snapshot and subtracts the 5% AH cut. It ranks positive net profit first. Visit merchants that sell reagents such as spices or vials to populate candidates; examples are not hard-coded, and a listing is not a guarantee of current stock, AH sale, or profit.

All tabs are based on item listings found in the last AH scan. Snapshots persist across reloads; run a fresh scan for current prices. Client item names and vendor sell values load asynchronously and rows update when data arrives. Item names are clickable links: hover for a tooltip with the item and snapshot details; click for a clickable item link and detail summary in chat. **Use the normal AH interface to inspect and buy.** Prices are market-sensitive and Checker is read-only.

## Commands

| Command | Action |
|---|---|
| `/checker` or `/check` | Toggle the panel |
| `/checker scan` | Start a full AH browse scan (AH must be open) |
| `/checker writs` / `plans` / `bargains` / `deals` / `flips` / `crates` | Open a tab |
| `/checker limit 10` | Combined writ + requested-item cost ceiling in gold (default 10g) |
| `/checker plancap 10` | Listed plan-price cap in gold (default 10g) |
| `/checker dealmin 1c` | AH → Vendor and Crates minimum (default 1 copper) |
| `/checker dealcap 10` | AH → Vendor and Crates maximum (default 10 gold) |
| `/checker status` | Print scan status |

Checker reads the client's AH browse results and its own item metadata for item names/vendor sell values. It stores snapshots under `CheckerDB`; no other addon price database is needed. Missing item metadata is requested from the client and applied when `GET_ITEM_INFO_RECEIVED` arrives. Recipe schematic capture and merchant price/stock capture are client-driven observations. The “loaded N Blacksmithing recipe schematics” message counts client-returned schematics, not how many auctioned plans can be matched and priced: plans may be absent because name/output identity differs, a required reagent or sufficient AH quantity is missing, or neither sale value is known/profitable. Checker now joins through normalized recipe/output names and AH output item IDs when available, and intentionally omits incomplete/unprofitable plans rather than presenting “recipe data unavailable” rows as opportunities. Open your own Blacksmithing window, perform a fresh AH scan, and confirm the matching recipe/output in-game if a plan you expect is absent. The repository Lua harness checks simulations only, not live-client API availability or market results; verify the addon in WoW Forever before relying on any estimate.
