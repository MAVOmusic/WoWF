# Checker

A **separate**, standalone, read-only auction-house helper for WoW Forever (Interface 16001). Checker does not read Auctionator data and never buys, bids or posts.

## Install

Unzip `release/Checker-0.2.1.zip` into `World of Warcraft\_forever_\Interface\AddOns\` so the client sees `AddOns\Checker\Checker.toc`, then `/reload` or restart the client. Checker can run by itself or alongside other addons.

## Use

Open the Auction House, then run `/checker scan` or click **Scan AH** in the panel. The scan walks the client's browse-result pages and stores observed listings for each item. Leave the AH open until the scan finishes. It is a broad market snapshot, not an instant targeted search. Writ rows are sorted by the lowest combined writ-plus-required-item cost first.

`/checker` opens the panel. Tabs:

- **Writs** — Craftsman's Writs found in the current scan, requested crafted item inferred from the writ name, observed full required-item quantity cost, and combined cost. The initial ceiling is **3g inclusive**, and the combined writ plus full-item cost is sorted cheapest first. The special Crafted Solid Shot order is treated as 200 shots.
- **BS Profit** — listed `Plans:` items up to the configurable **3g plan-price cap**. After you open your own Blacksmithing profession, Checker reads the client's available recipe schematics and joins matching plans to AH snapshots for the crafted output and reagents. Rows/tooltips show plan ask, material totals and per-input prices, output quantity, AH sale value after the 5% cut, estimated first-craft net (including plan cost), repeat-craft net, and plan payback in crafts. Missing recipe, output, or reagent snapshots are called out rather than reported as verified profit. The calculation assumes the cheapest observed AH offers can be bought, uses the minimum schematic output quantity when available, and does not guarantee sale-through; deposits, learned/usable status, market movement, and server-specific recipes can change the result.
- **Crates** — finds AH-listed `Waylaid Crate:` items and pairs each with the cheapest currently observed **single accepted material option** and enough stock to fill it. Rows show the crate ask, selected material and full required quantity, material cost, and combined total; lowest total first. The default all-in range is **10s–3g inclusive**, shared with `/checker dealmin` and `/checker dealcap`. This estimates acquisition cost only, not Merchant’s Favor value or guaranteed reward. It needs the crate and enough material quantity in the latest AH scan; missing material prices/stock are omitted. Confirm the in-game crate tooltip because accepted options may change.
- **< Vendor** — observed AH-to-vendor resale candidates, with AH buy, vendor sell, and per-item vendor profit. Rows rank by resale profit; results require resolved client vendor-sale data. These are estimates before travel/time costs, not automated transactions.
- **AH → Vendor** — vendor-resell leads within the default **10s minimum to 3g maximum** AH buy-price range (inclusive), ranked by highest vendor-sale profit. `/checker dealmin` and `/checker dealcap` adjust these bounds; values are gold amounts unless you use `g`, `s`, or `c` (for example `dealmin 10s`). AH price, observed vendor sell price, and profit per item are shown. The minimum intentionally suppresses very low-value clutter; it is not a claim that every item in the broader 1s–3g range is a worthwhile bargain.
- **Vendor → AH** — separate vendor-restock opportunities. When you visit a merchant, Checker records observed gold-priced item costs and stock (excluding extended-currency items); the tab compares those recorded costs with the AH snapshot and subtracts the 5% AH cut. It ranks positive net profit first. Visit merchants that sell reagents such as spices or vials to populate candidates; examples are not hard-coded, and a listing is not a guarantee of current stock, AH sale, or profit.

All tabs are based on item listings found in the last AH scan. Snapshots persist across reloads; run a fresh scan for current prices. Client item names and vendor sell values load asynchronously and rows update when data arrives. Item names are clickable links: hover for a tooltip with the item and snapshot details; click for a clickable item link and detail summary in chat. **Use the normal AH interface to inspect and buy.** Prices are market-sensitive and Checker is read-only.

## Commands

| Command | Action |
|---|---|
| `/checker` or `/check` | Toggle the panel |
| `/checker scan` | Start a full AH browse scan (AH must be open) |
| `/checker writs` / `plans` / `bargains` / `deals` / `flips` / `crates` | Open a tab |
| `/checker limit 3` | Combined writ + requested-item cost ceiling in gold |
| `/checker plancap 3` | Listed plan-price cap in gold |
| `/checker dealmin 10s` | AH → Vendor minimum AH buy price (default 10 silver) |
| `/checker dealcap 3` | AH → Vendor maximum AH buy price (default 3 gold) |
| `/checker status` | Print scan status |

Checker reads the client's AH browse results and its own item metadata for item names/vendor sell values. It stores snapshots under `CheckerDB`; no other addon price database is needed. Missing item metadata is requested from the client and applied when `GET_ITEM_INFO_RECEIVED` arrives. Recipe schematic capture and merchant price/stock capture are client-driven observations. The repository Lua harness checks simulations only, not live-client API availability or market results; verify the addon in WoW Forever before relying on any estimate.
