# AUCTION — the WarRoom auction tab

**Status: 0.4.6.** Bag sync, Auctionator price import (their real schema), real posting through
`C_AuctionHouse`, batch posting, durations, shortcuts and key bindings.

**Scanning is ours now.** No other addon is needed: the tab pages the whole auction house into the
price book itself.

**Still missing:** shopping lists, price graphs, commodity purchase, auto-scan on open.
See the parity table at the bottom.

## What the tab does

Open with `/wr ah`, the **Auction** tab, or a key binding (Key Bindings → **War Room**).

| Row | Meaning |
|---|---|
| **Bag sync** | item kinds carried, how many are priced, total market value |
| **Price book** | how many prices are known and where they came from |
| item rows | every kind in your bags: quality colour, count, market, undercut, total |

Click a row to see the post plan (stacks + buyouts). The bar on this tab reads
**Post · Import · Probe · List · Help**: *Post* posts the first stack of the selected item.

## Bag sync — nothing missed

- bags `0 .. NUM_BAG_SLOTS + 1`, plus the reagent bag when it exists
- `C_Container.GetContainerNumSlots` / `GetContainerItemInfo` first, legacy 11-value
  `GetContainerItemInfo` second, item ID parsed from the item link as a last resort
- stacks aggregated per item ID (12 + 13 = one row of 25), each row keeps the **bag/slot of its
  first stack**, which is what posting needs
- bound items and grey (quality 0) are listed but never posted
- prices are re-derived from the price book on every access, so an import or a manual price shows
  up immediately without rescanning

## Scanning the auction house (our own scanner)

Open the auction house, press **Scan** on the Auction tab (or `/wr ah scan`, or `/wr scan`). The
client does the paging:

```lua
C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
-- AUCTION_HOUSE_BROWSE_RESULTS_ADDED / _UPDATED fire per page
C_AuctionHouse.GetBrowseResults()                -- or GetNumBrowseResults()/GetBrowseResultInfo(i)
C_AuctionHouse.HasFullBrowseResults()            -- keep asking until this is true
C_AuctionHouse.RequestMoreBrowseResults()
```

For every listing we keep **the lowest unit price** and the **quantity seen**:

- commodity listings give `minPrice` (unit price) directly; when it is missing we divide
  `buyoutAmount` by `totalQuantity`
- the item ID comes from `itemKey` through `C_AuctionHouse.GetItemKeyInfo`
- listings with zero quantity are skipped
- duplicates of the same item collapse to the cheapest, with quantities summed

At the end everything is written to the price book with `source = "scan"`, plus per-item `qty`,
`listings` and `scannedAt`, and a `WarRoomDB.lastScan` record (time, items, listings, pages). The
Auction tab's first row always shows the scan state — *scanning… 1 240 listings*, or *312 items ·
1 980 listings · 14 min ago*.

Safety rules, learned the hard way:

- closing the auction house mid-scan **ends the scan** and keeps what it collected
- `/wr ah scanstop` does the same on demand
- a scan that cannot page further finishes instead of spinning
- every client call is `pcall`-wrapped; a refused query is reported, never swallowed

## On the auction house frame itself

A **War Room** button is attached to `AuctionHouseFrame` (created on `AUCTION_HOUSE_SHOW`, with the
event registered at load). Clicking it opens the Auction tab; the sell sheet, scan button and posting
are then one click from the window you are already in.

**Styling (0.4.4).** The tab copies its neighbour's normal/pushed/highlight texture, then sizes itself
from its **own measured label**: `label:GetStringWidth() + 26`, never narrower than the neighbour, with
the label re-centred and `SetWordWrap(false)`. Our fallback art is cropped to the button face
(`SetTexCoord(0, 0.625, 0, 0.6875)`) so the text cannot sit under the drawn tab.

**Styling (0.4.3).** The tab copies its neighbour: `GetNormalTexture()/GetPushedTexture()/
GetHighlightTexture()` → `GetTexture()` → our button's setter, the tab's height, its label font from
`GetFontString():GetFont()`, and `max(tab:GetWidth(), 96)` so the words "War Room" fit. Newer clients
put the label in `tab:GetFontString()`; older ones leave it nil, in which case our 13 px font stands.

**Placement (0.4.2).** Our tab belongs **in the auction window's own tab strip**, not floating over
it. `AttachAuctionHouseButton` walks `AuctionHouseFrame:GetChildren()` (plus `AuctionFrameTab1..3`,
`AuctionHouseFrameTab1..2`, `AuctionsTab`, `BidsTab`), keeps the buttons whose name contains `Tab`,
takes the **rightmost** (by `GetRight`), anchors to its `RIGHT` (`LEFT` → tab `RIGHT` `+2, 0`) and
copies its height. In the client that reported the overlap, that puts *War Room* immediately right of
*Bids*.

Fallbacks, in order, only when no tab strip is found (resized/skinned frames):

| # | Anchor | When it wins |
|---|--------|--------------|
| 1 | `TOPLEFT` → frame `BOTTOMLEFT` `+8, -6` | no tabs, room below the window |
| 2 | `BOTTOMLEFT` → frame `BOTTOMLEFT` `+8, +6` | the frame touches the bottom of the screen |
| 3 | `BOTTOMLEFT` → frame `BOTTOMLEFT` `+8, +34` | something occupies the bottom strip (sell bar) |
| 4 | `TOPLEFT` → frame `TOPLEFT` `+8, -30` | the frame's bottom edge is unusable |

Each placement is measured against `UIParent` before it is accepted; `/wr diag` prints where the tab
ended up (`next to AuctionHouseFrameTab2` / `under the auction window`).

**One panel, always.** `ShowTab` is a toggle: clicking the auction tab while it is showing closes the
panel, clicking it from another tab switches to it, and `Build` never creates a second frame.

## Reading the bags

The panel's sell sheet comes from `ScanBags`, which accepts every container shape in the wild:

```
C_Container.GetContainerItemInfo(bag, slot) -> { hyperlink = "|Hitem:12345...", itemID = 12345, stackCount = 12 }
GetContainerItemLink(bag, slot)             -> "|cff1eff00|Hitem:12345:0:0:0|h[...]|h|r"
GetContainerItemInfo(bag, slot)             -> icon, count, locked, quality, readable, lootable
GetContainerItemID(bag, slot)               -> itemID
```

`hyperlink` is the field retail uses; `itemLink` is the one Auctionator-era addons remember. Reading
only `itemLink` is what made a full character report *"No items found in bags"*. The scan is re-run
every render (≈120 slots) and `BAG_UPDATE` clears the cache, so loot appears immediately; the empty
state prints what was read (`scanned 6 bags · 84 slots · 0 items`).

## Tooltip prices (Auctionator's most-used feature)

`Tooltip.lua` appends two lines to any item tooltip — **one `AddLine` each**, never `AddDoubleLine`
(its right column is clipped on this client, which is exactly how prices went missing in 0.5.0):

```
Vendor 1s 25c
Auction 3s 99c  7 on the AH · 5m ago
```

If the book has no price the line says so: `Auction no price yet  /wr scan · /wr ah import`. Sources
are ranked `manual > scan > auctionator`, so an import can never undo a fresher scan. Hold **Shift**
and the lines become whole-bag totals (`Vendor x5 6s 25c`). `/wr price <itemID|link>` prints the same
information in chat. The auction number
comes from our price book (scan / import / manual); the vendor number is `GetItemInfo`'s sell price.
Hook: `GameTooltip:HookScript("OnTooltipSetItem")`, with `SetBagItem`/`SetInventoryItem`/`SetHyperlink`
wrappers as a fallback for clients without `HookScript`.

## Shopping — what to buy for this level

`WR:ShoppingRows` walks the price book and keeps:

| rule | value |
|---|---|
| class | `Armor` (cloth/leather/mail; plate only from 40), `Weapon` (no wands), `Shields` |
| required level | `player level - 2 … player level + 2` |
| slot | compared with `GetInventoryItemLink("player", slot)` → item level must be **higher** |
| price | must exist in the price book |

Only the body pieces (head, shoulder, chest, waist, legs, feet, wrist, hands) have an armour tier;
neck, ring, trinket and cloak are class `Armor` but wear on anyone, so they are never tier-gated.
**Shields and off-hand frills are class `Armor` too** (subclass `Shields`) — they follow the shield
rule, so a dual wielder is never offered one.

**Poor (grey) and Common (white) gear is ignored from level 15 on.** It is starter kit, it is
everywhere in the world, and a shopping list that includes it is noise. Below 15 it is still
offered, because at that level it *is* the upgrade.

Ranking is `item level gained / copper`, so the cheapest useful upgrade is first. Rows show the price,
the gain, your current item level in that slot and the item's required level; clicking one echoes the
item link into chat for the auction search. Candidates are cached per scan + level; the filters are
applied on top, so switching a chip never re-reads the price book.

### Filters — two rows of chips on the Shopping tab

| row | chips |
|---|---|
| quality | **All · Common · Uncommon · Rare · Epic** (client quality ids 1–4) |
| category | **All · Armor · Weapon · Helm · Shoulder · Chest · Hands · Waist · Legs · Feet · Wrist · Back · Neck · Ring · Trinket · Off-hand** |

- Clicking a chip turns that filter on; clicking it again (or **All**) turns it off. The two filters
  stack (Rare + Helm), and the active chip is lit gold.
- **With a filter on, the list is ordered by price, cheapest first** — it is a shopping list, not a
  ranking. With no filter it goes back to `item level / copper`.
- The header row always says what is on (`2 matching upgrades · Rare`), the chip tooltip says how many
  items it would leave, and an empty result says so instead of showing a blank list.
- Filters live in `WarRoomDB.shopFilters`, so they survive a reload.

## Prices — Auctionator's real database (optional)

Auctionator v357 (the build that ships for Forever) keeps prices in
`AUCTIONATOR_PRICE_DATABASE`:

```lua
AUCTIONATOR_PRICE_DATABASE = {
  ["__dbversion"] = 8.3,
  ["<Realm>"] = {
    ["12345"] = { m = 42000, l = {[day]=price}, h = {[day]=price}, a = {[day]=qty} },
    ...
  },
}
```

Our reader takes `m` (their last seen minimum buyout), falls back to the newest day in `h` or `l`,
skips `__dbversion` and battle-pet keys (`p:<id>`), and records the source as `auctionator`.
Older builds that keep prices elsewhere are covered by a fallback walk that accepts any
`itemID -> price` shape.

Manual overrides: `/wr ah price <itemID> <gold>`. Every price can be seen in
`/wr ah probe`, which also reports the realm/record counts it can see.

**A disabled addon's saved variables still load** if its folder is installed. Delete the folder and
the history goes with it — so import before deleting.

## Posting — through the client API, not through their code

The calls are Blizzard's, invoked from our own code:

```lua
local location = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
-- stackable trade goods:
C_AuctionHouse.PostCommodity(location, duration, quantity, buyout)
-- everything else:
C_AuctionHouse.PostItem(location, duration, quantity, nil, buyout)
-- the 9.2.7+ client asks the sell frame to confirm the pending post:
AuctionHouseFrame.ItemSellFrame:CachePendingPost(...)
```

`duration` is the client's own 1/2/3 for 12/24/48 hours (`/wr ah duration 12|24|48`).

Behaviour:

- **no price, no post** — the tab never invents a buyout
- commodity vs item is decided by `C_AuctionHouse.GetItemCommodityStatus` (falling back to the item
  key info)
- a `false`/`nil` return from the client is reported as *not posted*, never swallowed
- `/wr ah post <itemID>` posts one stack, `postall` posts every stack of that item, `postbag` posts
  the first stack of everything sellable and priced

## Shortcuts

| Command | Does |
|---|---|
| `/wr ah` | open the Auction tab |
| `/wr ah list` | the sell sheet in chat |
| `/wr ah import` | read Auctionator's price database |
| `/wr ah probe` | which AH APIs/frames exist, and how many price records are visible |
| `/wr ah plan <itemID>` | the stack/buyout plan for one item |
| `/wr ah post <itemID>` | post one stack |
| `/wr ah postall <itemID>` | post every stack |
| `/wr ah postbag` | post the first stack of every sellable item |
| `/wr ah price <itemID> <gold>` | set a price manually |
| `/wr ah duration 12\|24\|48` | auction length |

Key bindings: toggle panel · open auction tab · print next move.

## Parity with Auctionator

| Auctionator does | WarRoom 0.4.6 | Next |
|---|---|---|
| Sell tab with per-item price box | yes — sell sheet + post plan | — |
| Full auction scan into a price database | **yes — ours, `/wr scan`** | auto-scan X minutes after opening the AH |
| Undercut from a live scan of one item | partly — we undercut the *scanned* market by 1c | per-item targeted search (`SendSearchQuery`) right before posting |
| Batch posting a whole bag | yes (`/wr ah postbag`) | — |
| Price history (per day) | no — we keep the latest value + time | day buckets like theirs, then graphs |
| Shopping lists | no | pure data + a list tab; nothing blocks it |
| Price graphs | no | needs day buckets |
| Commodity purchase (buy X at cheapest) | no | `StartCommoditiesPurchase` after a commodity search |
| Tooltip price lines on item links | no | hook `GameTooltip`, low risk |
| Auto-scan on AH open | no | a timer + the interval setting |

Order I would build them: auto-scan interval → targeted undercut before each post → tooltip lines →
shopping list → day buckets + graphs → commodity purchase.

## Probe result on Forever (2026-12-01, in game)

`/wr ah probe` inside the auction house returned:

```
C_AuctionHouse            table
  PostItem                function     SendBrowseQuery          function
  PostCommodity           function     GetItemCommodityStatus   function
  SendSearchQuery         function     GetItemKeyFromItem       function
  PlaceBid                function     StartCommoditiesPurchase  function
  GetAvailablePostCount   function
ItemLocation              table
AuctionHouseFrame         table
  ItemSellFrame           table        CommoditiesSellFrame     table
  CachePendingPost        function
Auctionator price DB      nil
prices in our book: 0
```

So every call the scan loop needs exists on this client, and the only missing piece is data:
Auctionator's saved variables were not loaded (folder not installed in the game client, only in
the repo). Next build: the scan loop — `SendSearchQuery` + browse-result events, cached per item,
feeding both the undercut and the price book.

## Separate Checker addon

The standalone `Checker` has a different workflow: it no longer pages the Auction House itself. It imports Auctionator's current-realm price summary and refreshes after Auctionator's database-update callback. WarRoom still retains its independent scanner described above. Auctionator's stored minimum and daily quantity summary do not expose every listing tier, so Checker marks multi-unit costs as estimates. See `addon/Checker/README.md`.

## Where the API knowledge came from

`_Forever_Addons/Auctionator.zip` (v357, **All Rights Reserved**) was read for two things only: the
shape of its price database, and which client API surface it relies on. No code, textures or
databases were copied; every call above is a public Blizzard function called from our own file, and
the price reader takes the player's own saved values, not their code. That is the rule from D22/D24.
