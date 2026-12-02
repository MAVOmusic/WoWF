# AUCTION — the WarRoom auction tab

**Status: 0.3.0.** Bag sync, Auctionator price import (their real schema), real posting through
`C_AuctionHouse`, batch posting, durations, shortcuts and key bindings.

**Still missing:** live-scan undercutting, shopping lists, price graphs, commodity purchase.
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

## Prices — Auctionator's real database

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

| Auctionator does | WarRoom 0.3.0 | What closes the gap |
|---|---|---|
| Sell tab with per-item price box | yes, as the sell sheet + post plan | — |
| Undercut from a live scan of that item | **no** — we undercut our cached market by 1c | `C_AuctionHouse.SendSearchQuery` + the browse-result events; needs a scan loop with the client's throttle |
| Batch posting a whole bag | yes (`/wr ah postbag`) | — |
| Price history database | import yes, own scanning no | same scan loop |
| Shopping lists | no | pure data + a list tab; can land before scanning |
| Price graphs | no | needs scanning |
| Commodity purchase (buy X at cheapest) | no | `StartCommoditiesPurchase` after a commodity search |
| Tooltip price lines on item links | no | a hook on `ItemRefTooltip`/`GameTooltip`, low risk |

Order I would build them: **scan + live undercut** (needs the browse event plumbing), then shopping
list, then tooltip lines, then graphs.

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

## Where the API knowledge came from

`_Forever_Addons/Auctionator.zip` (v357, **All Rights Reserved**) was read for two things only: the
shape of its price database, and which client API surface it relies on. No code, textures or
databases were copied; every call above is a public Blizzard function called from our own file, and
the price reader takes the player's own saved values, not their code. That is the rule from D22/D24.
