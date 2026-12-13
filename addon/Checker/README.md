# Checker

A **separate**, read-only auction-house helper for WoW Forever (Interface 16001). Checker does not read Auctionator data and never buys, bids or posts.

## Install

Unzip `release/Checker-0.1.2.zip` into `World of Warcraft\_forever_\Interface\AddOns\` so the client sees `AddOns\Checker\Checker.toc`, then `/reload` or restart the client. Checker can run by itself or alongside other addons.

## Use

Open the Auction House, then run `/checker scan` or click **Scan AH** in the panel. The scan walks the client's browse-result pages and stores observed listings for each item. Leave the AH open until the scan finishes. It is a broad market snapshot, not an instant targeted search. Writ rows are sorted by the lowest combined writ-plus-required-item cost first.

`/checker` opens the standalone panel. Tabs:

- **Writs** — all Craftsman's Writs found in the current scan, the requested crafted item inferred from the writ name, writ price, cheapest observed requested-item price and quantity. The initial candidate ceiling is a **combined writ + full required-item cost of up to 3g** (inclusive). The special Crafted Solid Shot order is treated as 200 shots.
- **BS Plans** — currently listed `Plans:` items at or below the configurable **3g maximum**, sorted cheapest first. The panel shows the item’s vendor sell price when known. Learnability, usefulness to your character and resale potential are unverified.
- **< Vendor** — items whose AH unit price is at least 10% below the item's vendor sell price. This is a potential buy-and-vendor margin before travel/time costs, not an automated transaction.
- **Low Price** — scanned listings at or below the configurable **3g** AH unit-price ceiling, sorted cheapest first. A **BELOW VENDOR** tag means the live AH unit price is at least 10% below the item’s vendor sell value; other rows are simply low-price leads and need a value check. Unknown vendor data is shown as unknown, never treated as zero-value proof.

All tabs show only items found in the last AH scan. The panel persists that snapshot across reloads; run a fresh scan for current listings. Client item names and vendor values are loaded asynchronously; rows update as the client returns item data. Item names are hyperlinks: hover a row for the item tooltip plus Checker’s scanned price/quantity/vendor snapshot, or click a row to echo a clickable item link and details into chat. **Use the normal AH interface to inspect and buy.**

## Commands

| Command | Action |
|---|---|
| `/checker` or `/check` | Toggle the panel |
| `/checker scan` | Start a full AH browse scan (AH must be open) |
| `/checker writs` / `plans` / `bargains` / `deals` | Open that tab |
| `/checker limit 3` | Combined writ + requested-item cost ceiling in gold |
| `/checker plancap 3` | “Cheap plan” cap in gold |
| `/checker dealcap 3` | Low Price tab ceiling in gold |
| `/checker status` | Print scan status |

Checker reads the client’s AH browse results and its own client item metadata for names and vendor values. It stores its scan under `CheckerDB`; no other addon’s saved price database is needed. Missing item metadata is requested from the client and applied when `GET_ITEM_INFO_RECEIVED` arrives. A full browse may take time and behavior depends on the live Forever AH API; the repository Lua harness is simulation coverage, not in-client verification.
