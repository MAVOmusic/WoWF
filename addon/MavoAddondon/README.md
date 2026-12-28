# Mavo Addondon

Mavo Addondon 1.0.32 — character planning, Auction House analysis and per-character, class/spec-aware shopping recommendations, optional Warrior gear exports, Fishing tools, and a combined Level XP forecast panel. Checker is included in this addon; the standalone Checker addon is not required and should be disabled while using the bundled copy to avoid duplicate Checker panels. The custom bags/bank pane is dormant; use Bagnon or Blizzard's inventory UI.

## Install

1. Remove or disable the older `WarRoom` addon folder to avoid loading both copies. Keep the saved variables; Mavo Addondon 1.0.32 reuses them.
2. Put the `MavoAddondon` folder into `World of Warcraft\_forever_\Interface\AddOns\` (or unzip `release/MavoAddondon-1.0.32.zip` there — it contains that folder).
3. **Restart the client** (a renamed addon folder is not picked up by `/reload`).
4. Type `/wr`; the legacy slash commands and saved data are retained for compatibility.

## The panel

| Tab | What it shows |
|---|---|
| **Level** | The 27 → 40 plan in order, with tips |
| **Next** | The single next move: where, what, why |
| **Gear** | Live equipped items and item levels from the current character scan, followed by the workbook target set as a clearly labelled reference |
| **Auction** | Checker analysis: BS Profit, AH → Vendor, **Prof Mats**, Writs, and Crates. Prof Mats has profession selectors plus **Remaining** and **Completed** history views; Blacksmithing adds **Holy Grail** for unlearned plans, scanned prices, requirements and known sources. Segment rows show remaining quantities and costs after backpack and, while open, personal-bank holdings are counted; one-to-one smelt ores and bars are interchangeable. The Blacksmithing route follows this character’s Weaponsmith plans from 240–300; learned recipe snapshots and AH prices remain character/scan-specific. Writs show verified reputation/gold tiers and one-time favor rewards; crates show common/uncommon favor values and sort by reward, then cheapest total. Rare/Elite crate rewards remain unconfirmed. |
| **Shopping** | Two separate, scan-priced lists: **BIS** (highest item-level upgrade per slot) and **Affordable** (cheapest positive upgrade per slot), both filtered by the selected class/talent, current level ±2, rarity, and exact equipment slot. Filter toggles are repeatable, and updated AH prices invalidate cached recommendations. Unknown classes no longer default to Warrior gear. Uses the in-addon AH scan directly; no item-info copy/paste. The BIS label is an item-level shortlist, not a stat-weight simulator. |
| **Fishing** | Live cast/catch session counters; Catch Journal; session history and goals; live Fishing/Cooking skill; secure cast control with lure/effect timers; recognized pole/lure scan with click-to-equip/use; guide subtabs |
| **Professions** | Live character level/class/spec, legacy talent-tree point totals, and profession ranks/caps; workbook **Roadmap** and **Legacy Points** subtabs are explicitly references. |
| **Hunt History** | Tracks targeted creature kills and self-loot by zone and subzone. Zone tabs lead to place/cave tabs; each mob shows exact observed levels and kills, followed by loot sorted by observed drop-event rate with saved item links/icons, live AH scan price, and client vendor price. It uses target health/XP and loot chat events rather than the blocked combat-log subscription, so only deaths recognized while the creature is targeted and self-loot messages can be attributed. |
| **Levelling/Gold** | Compact **Gold Farms**, **Trunk Routes**, **Milestones**, and **Perks** subtabs. Gold Farms now gives separate XP and market-sensitive gold options for levels 1–60, adapts target style to class/spec (including hunters, casters, melee, and hybrids), and prioritizes normal same-level or lower mobs; +1/+2 is optional, and red/skull mobs, elites, dangerous casters, and patrols are called out to skip. Early-zone ranges and the 30–60 creature lists rely partly on Classic-era baselines, not a complete verified Forever mob database; the panel labels that limitation and guarantees neither XP/hour nor gold/hour. Verify target levels and current local AH prices. Trunk-route suggestions require a live Fishing rank and matching level band. Workbook routes remain estimates. |

The XP HUD keeps the existing one-column forecast as **Stable**. Open **XP Settings** and use the HUD selector to switch to **Beta**, which shows separate normal-XP and rested-XP mob counts for each mob level. Beta applies detected Well Fed (+5%) and sleeping-bag (+3%) bonuses to both scenarios; when those auras end, the forecasts refresh without the bonus. Its rested count assumes enough rested pool to cover that forecast, while Stable uses the currently available rested pool. The selector is saved between sessions. The main panel’s top-left shows the full **MAD** mark with red M, white A, green D; the scanned character name/level and class/talent selectors are centered across the header, and their menus render above the Auction House. The chosen recommendations are saved per character.

On every login/reload, the addon scans the active character's name, class, level, specialization, talent-tree points, equipped items, and profession skill/cap data; **Scan Me** repeats that character scan. The header dropdowns default to the scanned class/spec and let you override the shopping profile (Warrior/Mage/etc. plus that class’s talent tree); a class change resets the talent choice to that class’s first tree. Choices are stored per character. New characters show an explicit no-professions-found state rather than inheriting the workbook character's ranks. Opening the Auction House shows War Room on its Auction tab. Use **Scan AH** to page the Auction House with the native browse API; Checker updates when that scan completes. Auctionator is optional and is read only when explicitly requested. Prof Mats keeps skill and learned-recipe state character-specific and uses the latest saved in-addon scan for prices. On Mavo Music’s Blacksmithing route, 235–240 Mithril Spurs are retained as completed history only; from 240 onward the owned-plan route is Thorium Bracers to 255, Thorium Boots to 265, Radiant Boots to 280, then Radiant Leggings to 300. It does not recommend more Mithril Spurs or any Armorsmith-only route. Open the relevant profession window to refresh its learned recipes; Mining smelts are applied to material lines when the character knows the smelt and the scan prices the inputs. Materials are priced only for what remains after backpack and live personal-bank inventory is applied. Bag and bank changes refresh Prof Mats. Learnable names and known prices/sources are stated plainly; Holy Grail combines the saved plan catalog with every Plans listing present in the latest scan and labels unknown requirements/sources instead of guessing. Engineering's source lists route-wide material totals rather than per-step reagents.

Separately, after a full **Scan AH**, Mavo Addondon can open an optional copyable tab-separated Fury dual-wield export named `YYYY-MM-DD-HH-MM.txt`. It includes required levels 35–42, mail/plate armor, jewelry/cloaks, and one-hand melee weapons (axes, maces, swords, daggers, fist weapons); it filters out cloth/leather, two-handers, shields, staves, ranged weapons, and items outside that build-focused equipment set. It includes the required level, item type/subtype, name, item stats/tooltip lines, and lowest observed AH price per item with the price source labeled. Level-42 entries are planning-ahead options. If `GetItemStats` is absent, the exporter reads item-tooltip lines to capture armor, weapon damage/speed, attributes and effects. The game addon sandbox cannot create arbitrary files, so copy the selected export text into a plain-text file with the suggested name. `/wr ah export` reopens the latest export. Uncached item metadata is reported and omitted rather than guessed.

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
| `/wr hunt` · `/wr history` | open Hunt History |
| `/wr fishing [hud\|gear\|chef\|journal\|stats\|guide\|audio\|masteries\|more]` | open the Fishing HUD page |
| `/wr fishing goal casts\|catches\|unique <n>` | set a saved per-character Fishing goal |
| `/wr fishing lure auto\|<itemID>` | choose the best known lure automatically or pin one item |
| `/wr fishing alerts on\|off` · `fishing reset` | toggle catch chime · archive/reset the current session |
| `/wr fishing widget` | show/hide the compact always-on fishing control |
| `/wr fishing size <w> <h>` · `fishing size reset` | resize the compact HUD (also drag the lower-right grip) |
| `/wr fishing bind CTRL-F` · `fishing bind off` | assign/remove the cast/catch cycling hotkey (default Ctrl+F only when free) |
| `/wr done <n\|key>` · `skip <n\|key>` | tick something off without the panel |
| `/wr reset` | clear done/skipped |
| `/wr scan` | scan the whole auction house; a completed scan opens the copyable level 35–42 Fury dual-wield shortlist |
| `/wr ah export` | reopen the most recent copyable Warrior gear export |
| `/wr ah` | open the Auction tab with the five Checker analysis views |
| `/wr import now` · `/wr ah import` | optional secondary Auctionator price import; neither login nor AH open triggers it |
| `/wr xp show` · `xp hide` · `xp toggle` | show/hide the merged Level XP HUD (shown by default; `/wr xp hide` persists) |
| `/wr xp settings` · main-panel **XP Settings** | open a draggable, closable panel to choose Stable/Beta, enter base XP per mob level, and toggle kill auto-learning; the current target's level and observed XP gain/rested-pool change infer base mob XP only when the client already reports that target dead during `PLAYER_XP_UPDATE`; Well Fed is detected automatically and its fixed +5% kill-XP bonus is removed independently of the buff's stat effect. Off-target deaths and XP updates that precede the dead-target state are not attributed |
| XP forecast | a single panel with centered percent and XP remaining above seven consecutive mob-level rows; the five levels through player+2 are yellow and the two higher levels are orange. **Beta is the default:** `N` is the no-rested scenario and `R` assumes enough rested pool for the forecast; both use detected food/sleeping-bag bonuses. **Stable** keeps the single estimate based on the live rested pool. The XP-to-level value is shared by both versions; their mob counts differ only by rested-pool assumptions. Hover a mob row for the detailed XP and bonus explanation |
| XP status colors | bold percent fill is light blue while rested XP is available and light purple otherwise; Well Fed adds a tightly fitted one-pixel neon-yellow box around the percentage |
| Unknown XP | the bundled no-bonus XP matrix covers player levels 1–59 and each mob level shown in its calculator screenshot; the first 1.0.25 load removes recognized bonus-inflated values left by 1.0.24 while preserving unrelated overrides; later manual values override presets. Unknown/out-of-range values display `0`, and entering `0` explicitly masks a preset as unknown |
| Kill capture | base XP presets come from `data/Levelling Infos/No Rested + No Well Fed/Level <range>/Level <n>.jpeg`; auto-learning does not overwrite screenshot presets; it only fills uncovered levels or refreshes a saved override. The settings panel also shows the actual rested-pool amount; Stable uses that live pool, while Beta compares no-rested and fully-rested estimates |
| `/wr bags` | reports that the custom inventory is disabled; use Bagnon or Blizzard's bags/bank |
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
| `/wr taint` | enable WoW's taint log, reproduce the generic blocked-action popup once, and inspect `Logs/taint.log` for the exact protected caller; the popup alone does not expose it |

The custom inventory implementation remains in the repository for reference but its runtime hooks, bag-key overrides, bank watcher and UI are disabled; Bagnon/Blizzard retains the inventory and bank windows. `/wr bags` is informational only. The panel has no Bags or Reload buttons; `/wr rebuild` redraws Mavo Addondon and `/wr reload` intentionally reloads the interface. Native Checker browse results are the primary AH price source. An explicit Auctionator import is secondary and is clearly labelled; opening the Auction House or logging in never imports Auctionator data automatically.

## Files

- `MavoAddondon.toc` — load order: Data → Core → Fishing → workbook references → Checker/UI, `## Interface: 16001`
- `Core.lua` — saved state, plan logic, slash commands, events (every handler in `pcall`)
- `Fishing.lua` — cast/loot event attribution, session journal, goals, live skills and click-guarded pole/lure helpers
- `UI.lua` — icon tabs outside the left border, compact workbook subtabs, scrollable rows and the action bar; drag it anywhere (`/wr resetpos`)
- `WorkbookData.lua` — compact Legacy Points and Level 35 plan excerpts; the latter flags its conflict with the current character snapshot
- `Auction.lua` — bag sync, price book, sell sheet, posting
- `Scan.lua` — the auction house scanner + the War Room tab on the AH frame
- `Tooltip.lua` — Vendor / Auction prices on item tooltips (Shift = bag totals)
- `Bags.lua` — dormant custom inventory implementation; runtime loading hooks are disabled
- `Data.lua` — **generated** by `scripts/build_warroom.py`, never edited by hand
- `Minimap.lua` — the minimap button (left = panel, right = auction tab; drag it anywhere, a
  drag never counts as a click)
- `Bindings.xml` — key bindings (toggle, auction tab, next move)

Native AH prices live in `WarRoomDB.prices` (per character) and are mirrored into bundled Checker after scan completion. The optional Auctionator import and manual `/wr ah price` override remain secondary. See `docs/AUCTION.md`.

Every claim in the data carries a `verification` tag: `armory` (read off the capture),
`observed` (seen in game by the player), `classic` (vanilla knowledge, not yet re-tested here).
