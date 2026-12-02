# AUCTION — the WarRoom auction tab

**Status: 0.2.0.** Bag sync, price book, sell sheet, guided posting, shortcuts and key bindings.
Not yet: one-click posting and a full auction-house scan — those need frame names from the client
(`/wr ah probe`), not guesses.

## What the tab does

Open it with `/wr ah` or the **Auction** tab, or bind a key (Key Bindings → **War Room →
Open the auction tab**).

| Row | Meaning |
|---|---|
| **Bag sync** | how many item kinds you carry, how many have a price, what it is all worth |
| **Price book** | how many items have a known price, and where that number came from |
| item rows | every kind in your bags: quality colour, total count, market value, undercut price, total |

Clicking an item row **prepares a post**: it prints the stack split (`20 + 5`), the buyout per stack,
and the per-unit market/undercut price. `bound` items and grey vendor trash are listed but marked
not sellable, so the sheet never tells you to post something that cannot be posted.

The action bar changes meaning on this tab: **Post · Import · Probe · List · Help**.

## Bag sync — the part that must never be missed

`ScanBags()` walks **every** bag the client reports, not just the backpack:

- bag ids `0 .. NUM_BAG_SLOTS + 1` (backpack, the four normal bags, and the extra bag some clients
  add), plus the reagent bag when it exists,
- `C_Container.GetContainerNumSlots` / `GetContainerItemInfo` first, legacy
  `GetContainerNumSlots` / `GetContainerItemInfo` as a fallback (the legacy call returns 11 values,
  the binder is written against that order),
- stacks are **aggregated per item ID**, so 12 + 13 of the same item is one row of 25 with the stack
  plan `20 + 5`,
- item metadata (name, quality, vendor price, max stack) comes from `GetItemInfo`, with the item ID
  parsed out of the item link when the link is all the client will give us,
- `isBound` marks an item unsellable; quality 0 (grey) is vendor trash and marked the same way.

The scan runs every time the tab renders, so a bag change is visible without a `/reload`.

## Where prices come from

Three sources, in priority order:

1. **Harvested from Auctionator's own saved variables.** Auctionator's table shape changes between
   versions, so instead of hard-coding a schema the harvester walks `Auctionator`,
   `AuctionatorDB`, `Auctionator_Config` and `AuctionatorShoppingList` up to six levels deep and takes
   any `itemID -> price` pair it can recognise — a plain number, or a nested table with a field named
   `mr`, `market`, `m`, `ppu`, `price`, `buyout`, `min`, `max`, `avg`, `last`, or failing that the
   first numeric leaf. Results land in `WarRoomDB.prices` with `source = "auctionator"`.
   `/wr ah import` runs it and reports how many prices came from each table.
2. **Manual:** `/wr ah price <itemID> <gold>`.
3. **Our own scans** (next build).

**A disabled addon's saved variables still load** if the addon folder is still installed — so you can
turn Auctionator off and still harvest its price history. If you *delete* the folder, the prices are
gone: run `/wr ah import` **before** deleting, or keep the folder installed but disabled.

## What is still missing, and what unblocks it

| Missing | Why it is not done | What unblocks it |
|---|---|---|
| One-click posting (stack, bid, buyout) | The client decides which frame fields exist; the public API changed between patches and I will not guess at it in production code | `/wr ah probe` in game, pasted back — it prints which auction frames and APIs exist and the shape of the frame |
| Full AH scan (all pages, throttled) | Same: needs the query API names, plus the client's throttle behaviour | Same probe |
| Under-cut by percentage, per-item rules | Cheap to add once posting works — no point tuning a price you cannot submit | after posting |
| Commodity vs auction split | Needs the same API surface | after posting |

## Shortcuts

| Command | Does |
|---|---|
| `/wr ah` | open the panel on the Auction tab |
| `/wr ah list` | the sell sheet in chat |
| `/wr ah import` | harvest Auctionator prices |
| `/wr ah probe` | report which auction frames/APIs the client exposes |
| `/wr ah post <itemID>` | prepare the post for one item |
| `/wr ah price <itemID> <gold>` | set a price manually |

Key bindings (Key Bindings → War Room): **toggle the panel**, **open the auction tab**, **print the
next move**.

## What Auctionator does that this does not, yet

Straight answer, so the gap is on the record:

- **Shopping lists** with per-item quantity goals (Auctionator's "Shopping" tab).
- **Automatic undercutting by scanning** the exact item's current listings — we undercut our *cached*
  market value by 1c, which is the same rule but one scan stale.
- **Batch posting** of a whole bag in one pass.
- **Price history graphs** and "% of market" tooltips on item links.
- **Commodity purchase** (buy X of an item at the cheapest price).

The order I would build them: posting (needs the probe) → scanning (needs the probe) → shopping list
(pure data, can start anytime) → history graphs (needs scanning).
