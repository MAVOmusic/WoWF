# Checker

A read-only Auction House analyzer for WoW Forever (Interface 16001). Checker **does not scan the Auction House**. It imports the current-realm price summary from Auctionator when a full scan completes, including the `Auctionator: Finished processing … items` chat-message fallback, and refreshes without waiting for the Auction House to close. The same analysis is embedded in WarRoom's Auction tab; the standalone addon remains available for compatibility. It never buys, bids or posts.

## Install

Unzip `release/Checker-0.2.5.zip` into `World of Warcraft/_forever_/Interface/AddOns/` so the client sees `AddOns/Checker/Checker.toc`, then `/reload` or restart. Auctionator must also be installed and enabled for AH prices to appear; it remains the only addon doing AH searches/scans.

## Use

1. Open the AH and use Auctionator's own search or scan.
2. Checker imports existing Auctionator prices at login. Ordinary searches do not trigger a refresh; when Auctionator reports that scanning is finished, Checker imports immediately even if the AH remains open. You can also request a manual import with **Refresh AH** / `/checker refresh`.
3. Checker updates its saved price snapshot and recalculates the tabs; it does not send browse queries or page the AH itself.

`/checker` opens the panel. Tabs:

- **Writs** — Craftsman's Writs and the requested crafted item, with combined cost ranked lowest first. Crafted Solid Shot uses the 200-shot order.
- **BS Profit** — AH-listed Blacksmithing plans and known trainer/vendor recipes, matched against client recipe schematics and material prices. Includes acquisition costs and expected output sale values, after the 5% AH fee. It does not include deposits, sell-through, or unobserved trainer/vendor costs.
- **Crates** — AH-listed Waylaid Crates paired with the cheapest observed accepted material option and required quantity. This is an acquisition estimate, not a Merchant's Favor valuation or guaranteed reward.
- **< Vendor / AH → Vendor** — AH-to-vendor resale candidates, using observed client vendor sell values.
- **Vendor → AH** — vendor-restock candidates based on observed merchant prices and current imported AH prices.

Prices and client item metadata are snapshots and market-sensitive. Visit relevant merchants/trainers to capture their costs or services. Use the normal Auctionator/AH interface to inspect listings and buy.

## Commands

| Command | Action |
|---|---|
| `/checker` or `/check` | Toggle the panel |
| `/checker refresh` or `/checker import` | Refresh from Auctionator's current-realm price database; no AH scan is started |
| `/checker scan` | Backward-compatible alias for `/checker refresh` |
| `/checker writs` / `plans` / `bargains` / `deals` / `flips` / `crates` | Open a tab |
| `/checker limit 10` | Optional combined writ + item maximum in gold; `0` means unlimited |
| `/checker plancap 10` | Optional AH plan-price maximum in gold; `0` means unlimited |
| `/checker dealmin 1c` | Minimum for AH-to-vendor and crate rows |
| `/checker dealcap 10` | Optional AH buy-price / crate combined maximum; `0` means unlimited |
| `/checker status` | Show the imported price snapshot age/source |

## Price-data limitations

Auctionator stores a minimum recorded price and a day-level maximum available quantity, not the complete price/quantity ladder for each listing. Checker imports those summaries and uses the minimum as an estimate; it **cannot confirm that enough units remain at that price**. As a result, recipe, writ, crate, and arbitrage totals that depend on multi-unit depth are estimates, not exact executable costs. Listing counts are not available from this summary. Verify current quantity and individual prices in Auctionator before buying.

The in-game addon uses Auctionator's public database-update callback where available and reads the player's own Auctionator SavedVariables for the current realm. With no Auctionator data, `/checker refresh` reports that no import is available. The Lua harness covers simulated addon behaviour only—not live-client API availability or market prices. Verify the integration in WoW Forever before relying on estimates.
