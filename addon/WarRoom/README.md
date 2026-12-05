# War Room

WarRoom — planning, auction and shopping tools, now with a live fishing journal/HUD and feature guide.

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
| **Shopping** | Searchable item upgrade list with quality/category filters |
| **Fishing** | Live cast/catch session counters; Catch Journal; session history and goals; live Fishing/Cooking skill; secure cast control with lure/effect timers; recognized pole/lure scan with click-to-equip/use; guide subtabs |

**Left-click a row** = mark it done. **Right-click** = skip it. The action bar does the same for the
next open milestone, plus `Next`, `Reset` and `Help`. Progress is saved per character in `WarRoomDB`.
On Fishing pages, the five actions become Refresh, Alerts, New Session, Goal + and Help; lure rows use
left-click to pin a choice and right-click to activate it.

A resizable compact fishing control appears on login. Use `/wr fishing show` (also `/wr fishhud show`) to force it visible, `/wr fishing hide` to hide it, or `/wr fishing widget` to toggle it. `/wr fishing` opens the Fishing page and the compact control. Hiding is session-only; it always shows again at login, including when an older saved setting had hidden it. Drag the HUD to move; drag its lower-right grip or use `/wr fishing size 620 190` to resize. `/wr fishing size reset` restores the default. The HUD has four lower boxes in order: **Cast**, lure time remaining, Fishing-food buff duration and Water Walking duration. When no main-hand lure is active, the configured key's secure macro applies the best available lure and immediately attempts the pole-use/Fishing cast in the same press; once the lure enchant is visible, that key is a direct Fishing cast. WoW may reject the same-press follow-up on clients that gate casting while a lure is being applied, so the in-client result still needs verification. You can also apply a lure from your bags or by right-clicking its row in the Fishing gear list. The original client cast bar is suppressed while a bobber is pending and restored on catch, failure, or timeout; the custom green meter starts on successful cast/bobber-ready, and returns to **Ready** as soon as the client reports that the bobber's soft-interact target disappeared, or through a polling fallback if it remains unavailable after a short spawn grace period. That lets the configured key return to Cast promptly after manually pulling the bobber or moving out of range.

The key cycles **Cast → catch → Cast**: after the Fishing cast completes, the configured key temporarily becomes WoW's built-in **Interact With Target** action, backed by soft-interact targeting; no mouseover or pointer placement on the bobber is required. Loot resolution restores the key to casting. The HUD reads the current key binding for its Cast button (including a changed or secondary binding) instead of assuming the default; Ctrl+F is assigned only when free. Configure with `/wr fishing bind ALT-F`, or remove it with `/wr fishing bind off`. Secure actions and resizing are unavailable in combat.

The Fishing journal recognizes player Fishing cast events (`SENT`, `START`, `CHANNEL_START`, and `SUCCEEDED`) and records linked self-loot received within 90 seconds; a matching bobber loot window can also confirm a catch when chat attribution is absent. One cast remains one catch across multiple loot messages. The session catch total updates both the compact HUD and Fishing tab. The Catch Journal is local to the character and is not imported from another addon. Loot without an item link, self-loot attribution, or bobber confirmation cannot be safely assigned an item. Fishing gear values are shown only for known item IDs; other candidates remain unscored. Cooking and Field Guide content is currently reference/status information: WarRoom does not craft recipes, place camps, alter the global auto-loot setting, or bundle voice recordings.

## Commands

| Command | Does |
|---|---|
| `/wr` | open / close the panel |
| `/wr next` | print the single next move |
| `/wr level` · `gear` · `profs` · `money` | the same content in chat |
| `/wr fishing [hud\|gear\|chef\|journal\|stats\|guide\|audio\|masteries\|more]` | open the Fishing HUD page |
| `/wr fishing goal casts\|catches\|unique <n>` | set a saved per-character Fishing goal |
| `/wr fishing lure auto\|<itemID>` | choose the best known lure automatically or pin one item |
| `/wr fishing alerts on\|off` · `fishing reset` | toggle catch chime · archive/reset the current session |
| `/wr fishing widget` | show/hide the compact always-on fishing control |
| `/wr fishing size <w> <h>` · `fishing size reset` | resize the compact HUD (also drag the lower-right grip) |
| `/wr fishing bind CTRL-F` · `fishing bind off` | assign/remove the cast/catch cycling hotkey (default Ctrl+F only when free) |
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

- `WarRoom.toc` — load order: Data → Core → fishing and inventory modules → UI, `## Interface: 16001`
- `Core.lua` — saved state, plan logic, slash commands, events (every handler in `pcall`)
- `Fishing.lua` — cast/loot event attribution, session journal, goals, live skills and click-guarded pole/lure helpers
- `UI.lua` — the panel: icon tabs outside the left border with black-boxed names, 16-row list and Fishing subtabs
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
