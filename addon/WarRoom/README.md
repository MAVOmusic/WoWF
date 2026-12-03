# War Room

Warrior war room — what to do next, in what order, with buttons that act.

## Install

1. Put the `WarRoom` folder into `World of Warcraft\_retail_\Interface\AddOns\`
   (or unzip `release/WarRoom-<version>.zip` there — it already contains the folder).
2. **Restart the client** (a new addon is not picked up by `/reload`).
3. Type `/wr`.

## The panel

| Tab | What it shows |
|---|---|
| **Level** | The 27 → 40 plan in order, with tips |
| **Next** | The single next move: where, what, why |
| **Gear** | Every slot from the last armory capture; empty slots marked |
| **Profs** | Skill / cap, capped skills flagged, the next step |
| **Money** | Trunk routes by boxes/hour, and what trunks are worth |
| **Auction** | Bag sync, sell sheet, Auctionator price import, real posting |

**Left-click a row** = mark it done. **Right-click** = skip it. The action bar does the same for the
next open milestone, plus `Next`, `Reset` and `Help`. Progress is saved per character in `WarRoomDB`.

## Commands

| Command | Does |
|---|---|
| `/wr` | open / close the panel |
| `/wr next` | print the single next move |
| `/wr level` · `gear` · `profs` · `money` | the same content in chat |
| `/wr done <n\|key>` · `skip <n\|key>` | tick something off without the panel |
| `/wr reset` | clear done/skipped |
| `/wr scan` | scan the whole auction house into the price book |
| `/wr ah` | auction tab · `ah list` · `ah import` · `ah probe` · `ah plan/post/postall/postbag` · `ah price` · `ah duration` |
| `/wr tabs` | list the tabs (auction, shopping, …) · `tabs <name> on\|off` · `tabs all` · `tabs reset` |
| `/wr size` | print the size · `size <width> <height>` · `size reset` (or drag the corner) |
| `/wr reload` | reload the whole interface (`ReloadUI()`, same as `/reload`) |
| `/wr rebuild` | recreate just the War Room panel, no UI reload |
| `/wr button` | show / hide the minimap button |
| `/wr angle <deg>` | put the minimap button on the ring at that angle |
| `/wr buttonpos` | return the minimap button to the ring (drop a free drag) |
| `/wr resetpos` | recentre the panel |
| `/wr status` | character, data build, progress |
| `/wr diag` | versions, data counts, panel state — paste this when reporting a bug |

## Files

- `WarRoom.toc` — load order: Data → Core → UI, `## Interface: 16001`
- `Core.lua` — saved state, plan logic, slash commands, events (every handler in `pcall`)
- `UI.lua` — the panel: icon tabs outside the left border with black-boxed names, 16-row list
  with a scroll bar, action bar; drag it anywhere (`/wr resetpos`)
- `Auction.lua` — bag sync, price book, sell sheet, posting
- `Scan.lua` — the auction house scanner + the War Room tab on the AH frame
- `Tooltip.lua` — Vendor / Auction prices on item tooltips (Shift = bag totals)
- `Bags.lua` — the Bagnon-style bag window (B, `/wr bags`, or the Bags button)
- `Data.lua` — **generated** by `scripts/build_warroom.py`, never edited by hand
- `Minimap.lua` — the minimap button (left = panel, right = auction tab; drag it anywhere, a
  drag never counts as a click)
- `Bindings.xml` — key bindings (toggle, auction tab, next move)

Prices live in `WarRoomDB.prices` (per character), filled by `/wr ah import`, `/wr ah price` and,
once the auction API names are known, our own scans. See `docs/AUCTION.md`.

Every claim in the data carries a `verification` tag: `armory` (read off the capture),
`observed` (seen in game by the player), `classic` (vanilla knowledge, not yet re-tested here).
