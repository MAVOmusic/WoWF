# Checker

A **separate**, read-only auction-house helper for WoW Forever (Interface 16001). It does not modify Auctionator and never buys, bids or posts.

## Install

Unzip `release/Checker-0.1.1.zip` into `World of Warcraft\_forever_\Interface\AddOns\` so the client sees `AddOns\Checker\Checker.toc`, then `/reload` or restart the client. Checker loads alongside Auctionator and WarRoom.

## Use

Open the Auction House, then run `/checker scan` or click **Scan AH** in the panel. The scan walks the client's browse-result pages and stores observed listings for each item. Leave the AH open until the scan finishes. It is a broad market snapshot, not an instant targeted search. Writ rows are sorted by the lowest combined writ-plus-required-item cost first.

`/checker` opens the standalone panel. Tabs:

- **Writs** — all Craftsman's Writs found in the current scan, the requested crafted item inferred from the writ name, writ price, cheapest observed requested-item price and quantity. The initial candidate ceiling is a **combined writ + full required-item cost of up to 3g** (inclusive). The special Crafted Solid Shot order is treated as 200 shots.
- **BS Plans** — currently listed `Plans:` items at or below the configurable **3g maximum**, sorted cheapest first. If Auctionator has saved price data, Checker also flags a plan priced at or below 60% of that saved minimum as **LOW vs Auct**. It does not claim that a plan will resell for profit; inspect the plan and market before buying.
- **< Vendor** — items whose AH unit price is at least 10% below the item's vendor sell price. This is a potential buy-and-vendor margin before travel/time costs, not an automated transaction.
- **Low Price** — scanned listings at or below the configurable **3g** AH unit-price ceiling, sorted cheapest first so the tab is useful even when Auctionator has no saved reference data. A **LOW vs Auct** tag means the listing is also at or below 60% of the current-realm saved Auctionator reference. Otherwise it is only a low-price lead; check the item's value and market yourself. Auctionator's saved minimum is not a guaranteed fair price or current median.

All tabs show only items found in the last AH scan. The panel persists that snapshot across reloads; run a fresh scan for current listings. Click a row to print its details to chat. **Use the normal AH interface to inspect and buy.**

## Commands

| Command | Action |
|---|---|
| `/checker` or `/check` | Toggle the panel |
| `/checker scan` | Start a full AH browse scan (AH must be open) |
| `/checker writs` / `plans` / `bargains` / `deals` | Open that tab |
| `/checker limit 3` | Combined writ + requested-item cost ceiling in gold |
| `/checker plancap 3` | “Cheap plan” cap in gold |
| `/checker dealcap 3` | Low Price tab ceiling in gold |
| `/checker ratio 0.6` | Threshold for the **LOW vs Auct** tag; valid range is 0–1 |
| `/checker status` | Print scan status |

Checker reads the current browse results, item names/vendor values, and (if installed and populated) Auctionator's `AUCTIONATOR_PRICE_DATABASE`. It stores its scan under `CheckerDB`. A full browse may take time and behavior depends on the live Forever AH API; the repository Lua harness is simulation coverage, not in-client verification.
