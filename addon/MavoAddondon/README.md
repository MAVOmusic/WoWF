# Mavo Addondon

Mavo Addondon 1.0.2 — character planning, Auction House analysis, shopping, inventory, and the live Fishing journal/HUD. Checker is included in this addon; the standalone Checker addon is not required and should be disabled while using the bundled copy to avoid duplicate Checker panels.

## Install

1. Remove or disable the older `WarRoom` addon folder to avoid loading both copies. Keep the saved variables; Mavo Addondon 1.0.2 reuses them.
2. Put the `MavoAddondon` folder into `World of Warcraft\_forever_\Interface\AddOns\` (or unzip `release/MavoAddondon-1.0.2.zip` there — it contains that folder).
3. **Restart the client** (a renamed addon folder is not picked up by `/reload`).
4. Type `/wr`; the legacy slash commands and saved data are retained for compatibility.

## The panel

| Tab | What it shows |
|---|---|
| **Level** | The 27 → 40 plan in order, with tips |
| **Next** | The single next move: where, what, why |
| **Gear** | Live equipped items and item levels from the current character scan, followed by the workbook target set as a clearly labelled reference |
| **Auction** | Checker analysis: BS Profit, AH → Vendor, Vendor → AH, Writs, and Crates. Writs show verified reputation/gold tiers and one-time favor rewards; crates show common/uncommon favor values and sort by reward, then cheapest total. Rare/Elite crate rewards remain unconfirmed. |
| **Shopping** | Searchable item upgrade list with quality/category filters |
| **Fishing** | Live cast/catch session counters; Catch Journal; session history and goals; live Fishing/Cooking skill; secure cast control with lure/effect timers; recognized pole/lure scan with click-to-equip/use; guide subtabs |
| **Professions** | Live character level/class/spec, legacy talent-tree point totals, and profession ranks/caps; workbook **Roadmap** and **Legacy Points** subtabs are explicitly references. |
| **Levelling/Gold** | Compact **Gold Farms**, **Trunk Routes**, **Milestones**, and **Perks** subtabs. Farm bands are filtered by the active level; trunk-route suggestions require a live Fishing rank and matching level band. Workbook routes remain estimates. |

On every login/reload, the addon scans the active character's name, class, level, specialization, talent-tree points, equipped items, and profession skill/cap data; **Scan Me** repeats that scan and reimports the latest local Auctionator data. New characters show an explicit no-professions-found state rather than inheriting the workbook character's ranks. Opening the Auction House automatically shows War Room on its Auction tab. The header keeps **Refresh** (Auctionator import) and **Scan AH** (War Room browse scan) available beside **Scan Me**.

**Left-click a row** = mark it done. **Right-click** = skip it. The action bar does the same for the
next open milestone, plus `Next`, `Reset` and `Help`. Progress is saved per character in `WarRoomDB`.
On Fishing pages, the five actions become Refresh, Alerts, New Session, Goal + and Help; lure rows use
left-click to pin a choice and right-click to activate it.

The compact Fishing HUD is opt-in and hidden by default so another fishing addon can be used while it is being refined. Use `/wr fishing show` (also `/wr fishhud show`) to enable it, `/wr fishing hide` to turn it off, or `/wr fishing widget` to toggle it. The choice is saved between sessions. `/wr fishing` opens the Fishing page. Drag the HUD to move; drag its lower-right grip or use `/wr fishing size 620 190` to resize. `/wr fishing size reset` restores the default. The HUD has four lower boxes in order: **Cast**, lure time remaining, Fishing-food buff duration and Water Walking duration. When no main-hand lure is active, the configured key's secure macro applies the best available lure and immediately attempts the pole-use/Fishing cast in the same press; once the lure enchant is visible, that key is a direct Fishing cast. WoW may reject the same-press follow-up on clients that gate casting while a lure is being applied, so the in-client result still needs verification. You can also apply a lure from your bags or by right-clicking its row in the Fishing gear list. The original client cast bar is suppressed while a bobber is pending and restored on catch, failure, or timeout; the custom green meter starts on successful cast/bobber-ready, and returns to **Ready** as soon as the client reports that the bobber's soft-interact target disappeared, or through a polling fallback if it remains unavailable after a short spawn grace period. That lets the configured key return to Cast promptly after manually pulling the bobber or moving out of range.

The key cycles **Cast → catch → Cast**: after the Fishing cast completes, the configured key temporarily becomes WoW's built-in **Interact With Target** action, backed by soft-interact targeting; no mouseover or pointer placement on the bobber is required. Loot resolution restores the key to casting. The HUD reads the current key binding for its Cast button (including a changed or secondary binding) instead of assuming the default; Ctrl+F is assigned only when free. Configure with `/wr fishing bind ALT-F`, or remove it with `/wr fishing bind off`. Secure actions and resizing are unavailable in combat.

The Fishing journal recognizes player Fishing cast events (`SENT`, `START`, `CHANNEL_START`, and `SUCCEEDED`) and records linked self-loot received within 90 seconds; a matching bobber loot window can also confirm a catch when chat attribution is absent. One cast remains one catch across multiple loot messages. The session catch total updates both the compact HUD and Fishing tab. The Catch Journal is local to the character and is not imported from another addon. Loot without an item link, self-loot attribution, or bobber confirmation cannot be safely assigned an item. Fishing gear values are shown only for known item IDs; other candidates remain unscored. Cooking and Field Guide content is currently reference/status information: Mavo Addondon does not craft recipes, place camps, alter the global auto-loot setting, or bundle voice recordings.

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
| `/wr ah` | open the Auction tab with the five Checker analysis views |
| `/wr import now` · `import on` · `import off` | manually import Auctionator prices, or enable/disable automatic imports at Auctionator scan completion |
| `/wr xp show` · `xp hide` · `xp toggle` | show/hide the merged Level XP HUD (shown by default; `/wr xp hide` persists) |
| `/wr bags client` | switch between Mavo Addondon's inventory and the client's own bag window (for Bagnon development/testing) |
| `/wr bagviews` · `/wr bagviews bank columns 16` · `/wr bagviews guild columns 10` | inspect or set per-kind grid columns/scale; drag the lower-right grip to resize (slots reflow/shrink; labels keep their size) |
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

The inventory pane orders search, Personal Bank slots and their compact label/free-space footer, a divider, backpack/bag slots, then the original money-left/free-space-right footer. Slots shrink to fit both resize dimensions. Opening the Guild Bank automatically opens the Mavo Addondon pane and visually suppresses the full Blizzard frame tree while retaining the live session for secure native item actions; tabs remain available in the custom pane. Right-click a bag item to deposit it or a guild item to withdraw it. A withdrawal uses a native guild-slot pickup followed by placement in an empty personal-bag slot or a matching stack with enough room; addon Lua never calls protected pickup/store APIs. Auctionator start/completion status is timestamped separately from each data import; DB updates refresh imported prices when no full scan is running, and full-scan completion imports immediately without waiting for the AH to close. The panel has no Bags or Reload buttons: use `/wr bags` (or B) for inventory, `/wr rebuild` to redraw Mavo Addondon, and `/wr reload` only when you intentionally want a full UI reload. Toggling a Dummy addon cannot unload/re-execute already-loaded WarRoom Lua.

## Files

- `MavoAddondon.toc` — load order: Data → Core → Fishing → workbook references → Checker/UI, `## Interface: 16001`
- `Core.lua` — saved state, plan logic, slash commands, events (every handler in `pcall`)
- `Fishing.lua` — cast/loot event attribution, session journal, goals, live skills and click-guarded pole/lure helpers
- `UI.lua` — icon tabs outside the left border, compact workbook subtabs, scrollable rows and the action bar; drag it anywhere (`/wr resetpos`)
- `WorkbookData.lua` — compact Legacy Points and Level 35 plan excerpts; the latter flags its conflict with the current character snapshot
- `Auction.lua` — bag sync, price book, sell sheet, posting
- `Scan.lua` — the auction house scanner + the War Room tab on the AH frame
- `Tooltip.lua` — Vendor / Auction prices on item tooltips (Shift = bag totals)
- `Bags.lua` — the Bagnon-style bag window (B or `/wr bags`)
- `Data.lua` — **generated** by `scripts/build_warroom.py`, never edited by hand
- `Minimap.lua` — the minimap button (left = panel, right = auction tab; drag it anywhere, a
  drag never counts as a click)
- `Bindings.xml` — key bindings (toggle, auction tab, next move)

Prices live in `WarRoomDB.prices` (per character), filled by `/wr ah import`, `/wr ah price` and,
once the auction API names are known, our own scans. See `docs/AUCTION.md`.

Every claim in the data carries a `verification` tag: `armory` (read off the capture),
`observed` (seen in game by the player), `classic` (vanilla knowledge, not yet re-tested here).
