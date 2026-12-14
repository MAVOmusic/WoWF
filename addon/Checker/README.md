# Checker

A **separate**, standalone, read-only auction-house helper for WoW Forever (Interface 16001). Checker does not read Auctionator data and never buys, bids or posts.

## Install

Unzip `release/Checker-0.2.3.zip` into `World of Warcraft\_forever_\Interface\AddOns\` so the client sees `AddOns\Checker\Checker.toc`, then `/reload` or restart the client. Checker can run by itself or alongside other addons.

## Use

Open the Auction House, then run `/checker scan` or click **Scan AH** in the panel. The scan walks the client's browse-result pages and stores observed listings for each item. Leave the AH open until the scan finishes. It is a broad market snapshot, not an instant targeted search. Writ rows are sorted by the lowest combined writ-plus-required-item cost first.

`/checker` opens the panel. Tabs:

- **Writs** — Craftsman's Writs found in the current scan, requested crafted item inferred from the writ name, observed full required-item quantity cost, and combined cost. There is no maximum cost by default; combined writ plus full-item cost is sorted cheapest first. The special Crafted Solid Shot order is treated as 200 shots.
- **BS Profit** — one consolidated Blacksmithing profit list for AH-listed `Plans:`, recipe items observed at vendors, and recipes observed at trainers. Checker reads the client's recipe schematics and matches plan/service names to recipe and output names/item IDs. Visiting a merchant records gold-priced recipe items; opening a trainer records recipe service names and training costs. Learnable recipes are included when their acquisition cost is known and they are not already learned. Every row includes the source acquisition cost plus all required materials bought from current AH offers, then compares expected output sale proceeds on the AH after the 5% fee against vendor proceeds. Only crafts with complete required reagent quantities and positive first-craft profit through at least one sale route appear; highest first-craft profit is first. There is no AH purchase/plan-price maximum by default. Output AH listings are not required when client item data provides a vendor sell price. The estimate uses the minimum schematic yield and cheapest sufficient AH reagent offers; it does not include AH deposits, sell-through, market changes, or unobserved trainer/vendor prices. If a trainer recipe or vendor recipe scroll is missing, visit that source and open the Blacksmithing window, then rescan the AH. Verify the actual recipe, source price, output and live offers before buying.
- **Crates** — finds AH-listed `Waylaid Crate:` items and pairs each with the cheapest currently observed **single accepted material option** and enough stock to fill it. Rows show the crate ask, selected material and full required quantity, material cost, and combined total; lowest total first. The default range has a **1c minimum and no maximum**, shared with `/checker dealmin` and `/checker dealcap`. This estimates acquisition cost only, not Merchant’s Favor value or guaranteed reward. It needs the crate and enough material quantity in the latest AH scan; missing material prices/stock are omitted. Confirm the in-game crate tooltip because accepted options may change.
- **< Vendor** — observed AH-to-vendor resale candidates with no maximum AH ask by default, requiring more than **20c** vendor margin. Rows rank by resale profit; results require resolved client vendor-sale data. These are estimates before travel/time costs, not automated transactions.
- **AH → Vendor** — vendor-resell leads with a default **1c minimum and no maximum** AH buy-price limit, requiring vendor resale profit **strictly greater than 20c** and ranked highest-profit first. `/checker dealmin` and `/checker dealcap` adjust the price bounds; values are gold amounts unless suffixed with `g`, `s`, or `c` (for example `dealmin 1c`). Use `/checker dealcap 0` to restore no maximum. AH price, observed vendor sell price, and profit per item are shown. The 20c profit floor suppresses tiny margins; it is not a guarantee that a listing is still available or that the item is worth buying.
- **Vendor → AH** — separate vendor-restock opportunities with no AH ask maximum by default. When you visit a merchant, Checker records observed gold-priced item costs and stock (excluding extended-currency items); the tab compares those recorded costs with the AH snapshot and subtracts the 5% AH cut. It ranks positive net profit first. Visit merchants that sell reagents such as spices or vials to populate candidates; examples are not hard-coded, and a listing is not a guarantee of current stock, AH sale, or profit.

AH price components use item listings found in the last AH scan; BS Profit also uses client schematics and observed trainer/vendor acquisition costs. Snapshots persist across reloads; run a fresh scan for current AH prices and visit relevant trainer/vendors to refresh learn costs. Client item names and vendor sell values load asynchronously and rows update when data arrives. Item names are clickable links: hover for a tooltip with the item and estimate details; click for a clickable item link and detail summary in chat. **Use the normal AH interface to inspect and buy.** Prices are market-sensitive and Checker is read-only.

## Commands

| Command | Action |
|---|---|
| `/checker` or `/check` | Toggle the panel |
| `/checker scan` | Start a full AH browse scan (AH must be open) |
| `/checker writs` / `plans` / `bargains` / `deals` / `flips` / `crates` | Open a tab |
| `/checker limit 10` | Optional combined writ + item maximum in gold (default no maximum); use `0` for no maximum |
| `/checker plancap 10` | Optional AH plan-price maximum in gold (default no maximum); use `0` for no maximum |
| `/checker dealmin 1c` | AH → Vendor and Crates minimum (default 1 copper) |
| `/checker dealcap 10` | Optional AH buy-price / crate combined maximum (default no maximum); use `0` for no maximum |
| `/checker status` | Print scan status |

Checker reads the client's AH browse results and item metadata for names/vendor sell values. It stores snapshots under `CheckerDB`; no other addon price database is needed. Missing item metadata is requested from the client and applied when `GET_ITEM_INFO_RECEIVED` arrives. Recipe schematic capture, merchant price/stock capture, and trainer service capture are client-driven observations. The “loaded N Blacksmithing recipe schematics” message counts client-returned schematics, not how many opportunities can be matched and priced: a recipe may be absent because its name/output identity differs, a required reagent or sufficient AH quantity is missing, its vendor/trainer cost has not been observed, or neither sale value is known/profitable. Checker joins recipes through normalized names and AH output IDs; it intentionally omits incomplete or unprofitable crafts. Open your own Blacksmithing window, visit the trainer or recipe vendor, then perform a fresh AH scan to populate the consolidated **BS Profit** tab. All maximums default to unlimited; set `limit`, `plancap`, or `dealcap` to `0` to restore no maximum after setting a custom cap. The repository Lua harness checks simulations only, not live-client API availability or market results; verify the addon in WoW Forever before relying on estimates.
