# CHANGE LOG — WoWF Character Mapping

Keep-a-Changelog style. **Append-only.** Every session appends an entry, even if the
only change is a data refresh. Dates are absolute (YYYY-MM-DD) so future sessions can
count days — e.g. "13 days ago" resolves against these dates, not memory.

Tags: `[data]` armory refresh · `[model]` schema/DB · `[xlsx]` workbook · `[docs]` ·
`[tooling]` scripts · `[decision]` recorded in CONTEXT.md

---

## 2026-12-03 — Mavo Addondon 1.0.29: class/spec-aware BIS and Affordable shopping

- `[shopping]` Replace the long list of every priced candidate with two separated per-slot picks: **BIS** selects the highest item-level upgrade from the scanned price book, while **Affordable** selects the cheapest positive upgrade. Both reuse the quality/category chips and stay within the existing level ±2 requirement window.
- `[profile]` Add per-character class and talent-tree dropdowns beside the character header. The scanned class/spec is the default; saved overrides drive armor eligibility, class weapon eligibility, Warrior Fury dual-wield handling, Protection shields, and weapon-style ranking for supported trees.
- `[header]` Replace the full “Mavo Addondon” panel heading with **MAD** (M red, A white, D green), followed by character name/level and the two recommendation selectors.
- `[auction]` Shopping consumes the native AH scan/price book directly; no item-info copy/paste is needed. The separate Warrior text export remains optional.
- `[release]` `release/MavoAddondon-1.0.29.zip` · SHA-256 `a499998410f1d289959dc41bd76745d28ab5ad6305700ee23b67522c16411d42`.
- `[test]` WarRoom **723/723**, Checker **57/57**, LevelXP **6/6** plus preset/migration checks, and Forever Companion **52/52** pass in the simulated clients; real-client layout and AH listing completeness remain unverified.

## 2026-12-03 — Mavo Addondon 1.0.28: Fury dual-wield AH shortlist and tooltip stat fallback

- `[filter]` Narrow the level 35–42 export to Fury dual-wield candidates: mail/plate armor, eligible jewelry/cloaks, and one-hand melee weapon families. Exclude cloth/leather, two-handers, shields, staves, ranged weapons, and other equipment irrelevant to this build.
- `[stats]` Fall back to hidden item-tooltip lines when the Forever client does not provide `GetItemStats`, capturing damage, speed, armor, attributes, and effects instead of a generic unavailable message.
- `[release]` `release/MavoAddondon-1.0.28.zip` · SHA-256 `fcc98d02a3c2814f3702c3ac04a32ea93158a8b20d5681aff4e25010e0f99473`.
- `[test]` WarRoom 714/714, Checker 57/57, LevelXP 6/6, Lua syntax checks, and deterministic package validation pass. The pasted AH snapshot itself has no item-stat values, so its prices alone cannot prove which listing is an upgrade.

## 2026-12-03 — Mavo Addondon 1.0.27: copyable level 35–42 Warrior AH gear export

- `[auction]` After a complete native AH browse scan, create a timestamp-named (`YYYY-MM-DD-HH-MM.txt`) tab-separated export of Warrior-usable gear requiring levels 35–42, including required level, item type/subtype, name, item stats, and lowest observed AH price per item with its price-source label. Add `/wr ah export` to reopen it.
- `[platform limit]` WoW addon sandbox cannot write arbitrary text files. Present the export in a selectable in-game edit box so the player can copy it and save the suggested filename manually; uncached item metadata is reported and skipped.
- `[release]` `release/MavoAddondon-1.0.27.zip` · SHA-256 `24c996d59a80875f2843fa984a45410d2c7adaaded712802b2415baef1ded8e0`.
- `[test]` Lua parser and WarRoom harness pass (**712/712**), including level-range/Warrior filters, timestamp, stats, and price columns; live client AH result completeness, item cache availability, popup copy interaction and formatting remain unverified.

## 2026-12-03 — Mavo Addondon 1.0.26 / Level XP 0.2.1: clarify rested forecasts and default to Beta

- `[forecast]` Keep the XP remaining-to-level summary identical in Stable and Beta; label each count model clearly. Stable uses the current finite rested pool, while Beta's N/R values mean no-rested and fully-rested scenarios. Both Beta estimates include detected food/sleeping-bag bonuses.
- `[default]` Make Beta the default for new installs and migrate the previous inherited Stable default once; preserve later explicit Stable choices.
- `[release]` `release/MavoAddondon-1.0.26.zip` · SHA-256 `90161ac630a3c86a69def026f115c42d8ebbf29f19b81486451dc14a6cd5d59b`; `release/LevelXP-0.2.1.zip` · SHA-256 `118f482955beb553ab2e1af0874d0b731238f8d39f95fdd482ab19c7e36f2f9d`.
- `[test]` LevelXP simulation covers default migration, Stable/Beta consistency with zero and partial rested pool, food-bonus changes, standalone package and settings access; WarRoom 707/707. Live-client calculations and visual presentation remain unverified.

## 2026-12-03 — Level XP 0.2.0: standalone package and minimap settings shortcut

- `[standalone]` Package LevelXP independently with its XP presets and no Mavo Addondon dependency; use `LevelXPDB` for the standalone saved state.
- `[minimap]` Add a dedicated minimap book button: left-click opens XP Settings and right-click toggles the HUD. Explain that the bundled and standalone HUDs should not be enabled together.
- `[compatibility]` Resolve the addon name from WoW's loader arguments so the same XP implementation initializes in the bundled addon and in the standalone folder.
- `[test]` LevelXP harness covers standalone saved-variable initialization, minimap settings/toggle clicks, and archive contents; WarRoom 707/707 checks pass. Live-client placement/interaction has not been tested.
- `[release]` `release/LevelXP-0.2.0.zip` · SHA-256 `251d708f90f79bbb0426caf85ed88c1ab47a1a6229e945f0e7f1871e73ea80bf`.

## 2026-12-03 — Mavo Addondon 1.0.25: protect baseline XP from bonus-tainted learning

- `[fix]` The user's in-game screenshot showed Level 39/40 saved settings at 252/265 XP, exactly the 5%-Well-Fed-adjusted values for the source baselines 240/252. Prevent kill auto-learning from rewriting screenshot-backed presets; it may still fill uncovered levels and refresh an explicit saved override.
- `[migration]` Bump XP data schema to 5. On existing 1.0.24 installs, remove only saved values matching the known food, sleeping-bag, rested, or combined multipliers of a source preset; preserve other per-character overrides. This restores the screenshot baselines without broadly clearing custom values.
- `[visibility]` Show the current `GetXPExhaustion()` pool in XP Settings alongside food and sleeping-bag status, so a rested estimate is distinguishable from the no-rested case.
- `[test]` LevelXP 6/6 verifies the 252/265 cleanup, preserves unrelated overrides, prevents a Well Fed kill from modifying a preset, and permits learning for an uncovered mob level. WarRoom 706/706, Checker 57/57, Forever Companion 52/52 also pass. Live-client bonus and rested-pool behavior remain unverified.
- `[release]` `release/MavoAddondon-1.0.25.zip` · SHA-256 pending.

## 2026-12-03 — Mavo Addondon 1.0.24: source XP presets from levels 1–59

- `[xp data]` Add all 691 no-bonus mob XP cells from the supplied `data/Levelling Infos/No Rested + No Well Fed` screenshots, keyed by selected player level and enemy level. The screenshots have rested pool at 0 and both Well-Rested (+3%) and Well Fed (+5%) unchecked; the seven-row forecast and settings now default to these source values.
- `[modifiers]` Apply the existing +5% Well Fed rule, detect the sleeping-bag Well-Rested (+3%) buff, and account for the finite live rested pool when estimating kills. Hover a mob row to inspect base, food-only, sleeping-bag-only, rested-only, and combined XP awards.
- `[migration]` Bump the XP-data schema and clear pre-image guessed/learned values once; image-backed values become the baseline, and user-entered/learned values can override it. Entering zero masks a preset as explicitly unknown.
- `[test]` LevelXP 6/6 (including all 59 player-level tables/691 cells, representative level 39 and 59 values, bonus combinations, finite rested-pool calculations, tooltip breakdown, and sleeping-bag detection), WarRoom 706/706, Checker 57/57, and Forever Companion 52/52 simulations passed. Live-client buff wording/XP totals remain unverified.
- `[release]` `release/MavoAddondon-1.0.24.zip` · SHA-256 `0e58d8db03ad366912cc62b2b6831520b1594238d4765b7e240349ed37c5c9d6`.

## 2026-12-03 — Mavo Addondon 1.0.23: remove taint-logged combat-log subscription

- `[taint]` The user's `/wr taint` excerpt identifies the blocked operation as `Frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")` in `LevelXP.lua:1115`. Remove that subscription and its combat-log death/GUID-cache handler. The preceding `ForeverGather` dropdown-global taint is retained as separate log context; it is not Mavo's blocked callsite.
- `[learning]` Keep mob-XP learning only for the selected target when it is already reported dead at `PLAYER_XP_UPDATE`; no off-target-death attribution or speculative replacement listener. Preserve XP/rested baselines across earlier `UPDATE_EXHAUSTION` refreshes so the existing food/rested normalization continues to work.
- `[diagnostics]` Update `/wr diag` wording to disclose the removed listener, reduced attribution coverage, and need for a fresh client log to verify the result.
- `[test]` Extend LevelXP simulation coverage to assert the combat-log event is not registered and XP is not attributed while the target is alive. Simulations cannot establish that the live popup is resolved.
- `[release]` `release/MavoAddondon-1.0.23.zip` · SHA-256 `d422eb52f53d95e19705d6e2f72e4ecaea6249514352517d3c102870e7a7bd29`.

## 2026-12-03 — Mavo Addondon 1.0.22: align forecast band to calculator colors

- `[forecast]` Use player-2 through player+4: Levels 37–43 at level 39, then 38–44/39–45/40–46 at player levels 40/41/42. Color the central five yellow and the top two orange to match the calculator screenshots.
- `[settings]` Clear prior XP data once more on this upgrade and keep all unknown inputs at `0`; do not seed calculator XP until the user supplies the complete image set, preserving the clean learning test.
- `[test]` Cover the four forecast bands, row colors, and clearing version-2 saved values. Tests are simulation-only.
- `[troubleshoot]` Error source remains unknown without the actual script traceback or matching taint-log entry.
- `[release]` `release/MavoAddondon-1.0.22.zip` · SHA-256 `88e00b8d1a178a3339717588cca93d5cc2c74e5285c16cbc066eb98373d5fec4`.

## 2026-12-03 — Mavo Addondon 1.0.21: clean XP learning band and compact HUD markers

- `[forecast]` Show seven consecutive mob levels (36–42 for a level-39 player) instead of the duplicate/gapped test rows; bring the heading and rows closer beneath the XP summary and preserve space above the bottom border.
- `[settings]` On upgrade, clear previously saved mob XP estimates once. Unknown editable values display as `0`; zero remains the unknown/clear operation, while newly learned and manually entered values persist.
- `[style]` Replace unreliable duplicated glyph outlines with a one-pixel neon-yellow box sized to the percentage text while Well Fed is active; keep the rested blue/unrested purple fill.
- `[troubleshoot]` Audit the LevelXP path for protected-action APIs; none were found. The screenshot does not show an error trace, so the recurring client popup remains unattributed until a matching `/wr taint` log is available.
- `[test]` Cover consecutive rows, one-time saved-value reset, visible zero defaults, compact box sizing, and row bounds. Simulations only; no live visual or taint confirmation.
- `[release]` `release/MavoAddondon-1.0.21.zip` · SHA-256 `b257e523aa0aa4e5d5bcdccd2dca5b969a8e67359766e405081408c11ed8effd`.

## 2026-12-03 — Mavo Addondon 1.0.20: more reliable XP attribution and forecast test rows

- `[capture]` Retain a recent XP update until a matching death record can be attributed by target GUID; cache target levels seen during combat so a fleeing/off-target death can still use the correct level. The target-change event subscription remains disabled.
- `[forecast]` Add a silver duplicate of the lowest standard level above the existing row and an orange test row four levels above the player (Level 37 and Level 43 at level 39); keep settings inputs limited to the five editable standard levels.
- `[layout]` Remove the settings explanatory line that clipped outside the box; use matching font metrics for all percentage-outline glyph layers.
- `[test]` Add ordering, off-target death, unchanged rested-pool, and comparison-row coverage. All checks are simulations; live kill attribution and visual appearance remain unverified.
- `[release]` `release/MavoAddondon-1.0.20.zip` · SHA-256 `495f987010f4eb64ad58ac478b069379e2f45798800b2f1fe85e07e8711d3318`.

## 2026-12-03 — Mavo Addondon 1.0.19: red unknown rows and steadier XP capture

- `[xp]` Show missing per-mob estimates as red **Unknown**; entering `0` now clears a saved estimate. Increase XP-left text size.
- `[capture]` Match `UNIT_DIED` combat-log events to the selected target GUID and snapshot level/rested/food state before the XP update; retain the PLAYER_XP_UPDATE dead-target fallback. The new listener reads combat-log state only; it does not invoke protected actions or claim to fix the separate popup.
- `[style]` Brighten and thicken the normal-weight neon-yellow Well Fed edge while keeping it below the bold colored percentage fill.
- `[test]` Cover unknown/zero clearing, red row styling, exact-target death matching, larger XP-left text, and outline draw order. All tests are simulation-only; live attribution and visual confirmation remain needed.
- `[release]` `release/MavoAddondon-1.0.19.zip` · SHA-256 `b977e5d9c516ac0b94fc8037986323a55adc28325b33256e94df12b24fad6109`.

## 2026-12-03 — Mavo Addondon 1.0.18: keep Well Fed outline from obscuring percent

- `[level-xp]` Make the percentage fill bold and retain its light-blue/rested or light-purple/unrested color. Draw normal-weight neon-yellow glyph outline layers beneath the fill while Well Fed is active.
- `[test]` Extend LevelXP harness checks for draw-layer order, fill weight, outline weight, and neon-yellow tint. All addon harnesses remain simulation-only; live visual confirmation is pending.
- `[release]` `release/MavoAddondon-1.0.18.zip` · SHA-256 `0f8bb8f1499615d1bddd39dd661ce9bf365d0197b68387665446501f99801c41`.

## 2026-12-03 — Mavo Addondon 1.0.17: let live kill XP replace manual estimates

- `[learning]` Remove the positive manual-value guard. A successfully attributed dead-target XP gain overwrites the saved base XP estimate after rested/food normalization.
- `[display]` The XP refresh recalculates forecasts immediately after the estimate is learned, so mob counts use the new measurement.
- `[test]` Seed Level 40/41 with incorrect manual XP 4/5, then verify the measured kills replace them with 530/554 and the forecast updates. LevelXP 6/6 plus all full harnesses are simulation-only; live client attribution remains unverified.
- `[release]` `release/MavoAddondon-1.0.17.zip` · SHA-256 `d79710408a913ded32e1d1d27f85654cdc8e6a87e0f1e919a23ec087960b6bf9`.

## 2026-12-03 — Mavo Addondon 1.0.16: normalize kill XP auto-learning

- `[level-xp]` Pair XP gains with the dead target's level and player level; include same-level progress and level-up rollover gains.
- `[learning]` Normalize rested XP using the observed pool change when available, fall back to the doubled rested award when pool subtraction collapses, and remove the independently detected fixed +5% Well Fed kill adjustment. Continue protecting positive saved/manual estimates.
- `[test]` Simulation scenarios learn Level 40 = 530 XP and Level 41 = 554 XP with rested + Well Fed active, plus a partial-rested/no-food case. LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 pass. Live kill attribution and client rested-pool behavior remain unverified.
- `[release]` `release/MavoAddondon-1.0.16.zip` · SHA-256 `6293e12ac893fdb63f5bfc60d2e0953edb6e646b517be6dce2fff7d41744f9d7`.

## 2026-12-03 — Mavo Addondon 1.0.15: preserve mob XP and compact the HUD

- `[level-xp]` Reject zero mob-XP entries and clean old zero-valued estimates as unknown. Auto-learn now fills missing values only; it never replaces a positive user-entered mob XP and ignores zero/incomplete awards.
- `[layout]` Lower the resizable HUD floor to 220x140, compact the default height, and increase estimate row typography while keeping the XP summary on one line.
- `[test]` Verify legacy zero cleanup, manual Level 40 XP preservation after rested-pool changes, and the tighter minimum layout. WarRoom 706/706, Checker 57/57, Forever Companion 52/52, Level XP 6/6 simulation checks pass; live UI validation pending.
- `[release]` `release/MavoAddondon-1.0.15.zip` · SHA-256 `445619ceeda01a43abad59c478a50c9279bd243a7d382f2b029f937628586c85`.

## 2026-12-03 — Mavo Addondon 1.0.14: glyph outline, compact summary, and event-bisect fix

- `[investigation]` Compare the bundled 1.0.9 and 1.0.10 archives at the user's request: 1.0.10 first adds `PLAYER_TARGET_CHANGED` and `COMBAT_LOG_EVENT_UNFILTERED` subscriptions to LevelXP. Remove both as the strongest version-correlated candidates for the popup; this remains a hypothesis until tested in the live client/taint log.
- `[level-xp]` Put percent and XP-left on one row; make XP-left bold yellow. Replace the food indicator's rectangle with actual yellow glyph outline layers around the percent text, enabled only while Well Fed is active.
- `[learning]` Preserve opportunistic XP auto-learn from `PLAYER_XP_UPDATE` only when the current target is dead; neither 1.0.10-added target-change nor combat-log subscription remains in MavoAddondon.
- `[test]` WarRoom 706/706, Checker 57/57, Forever Companion 52/52, Level XP 6/6 simulation checks pass; live popup and visual confirmation pending.
- `[release]` `release/MavoAddondon-1.0.14.zip` · SHA-256 `54be8649084a35db2035b88f21be3a30be5e6cafd4777b89651ba07b3f274829`.

## 2026-12-03 — Mavo Addondon 1.0.13: unified XP HUD and taint diagnostics

- `[correction]` The 1.0.12 removal of the blocked-action event watcher did not eliminate the generic Blizzard popup. The screenshot identifies Mavo Addondon but not the blocked callsite; do not attribute it to the removed event registration without the client taint log.
- `[diagnostics]` Add `/wr taint` instructions for enabling `taintLog`, reproducing once, and inspecting `Logs/taint.log` for the exact file/function/action. `/wr diag` explicitly says the popup hides its callsite.
- `[level-xp]` Merge XP summary and forecasts into a single panel. Center bold percent and XP remaining above the mob rows; color the five level bands light green, green, dark green, dark yellow, yellow, with bold silver counts.
- `[status]` Color percent light blue when rested XP is available, light purple otherwise; show a yellow outline while Well Fed is active, independently of rested state.
- `[test]` WarRoom 705/705, Checker 57/57, Forever Companion 52/52, Level XP 6/6 simulation checks pass. No live-client visual or taint-log validation is claimed.
- `[release]` `release/MavoAddondon-1.0.13.zip` · SHA-256 `1f7bf9efe2166cbbc5a6cbcfc2b7460ff0e33ce05ff81e50efd1c083c0f8fd97`.

## 2026-12-03 — Mavo Addondon 1.0.12: XP UI, branding, and blocked-event fix

- `[security]` Stop registering `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN`; this client's `Frame:RegisterEvent` protection caused the startup popup. Keep the compatibility method as a no-op and report the limitation in `/wr diag`.
- `[branding]` Replace the visible WAR ROOM header with red MAVO, white 's, and green Addondon; add an XP Settings button to the main panel.
- `[level-xp]` Remove the redundant HUD title and XP button; add a styled, resizable sidecar with five mob estimates. Make the settings panel draggable and closable. Detect +5% XP from active buff tooltip text rather than requiring a toggle.
- `[gold]` Use the live character level to rank available farm bands nearest-first and label the mob-level gap; disclose that the bundled farm references are limited.
- `[test]` WarRoom 703/703, Checker 57/57, Forever Companion 52/52, Level XP 6/6 simulation checks pass; package integrity and `git diff --check` pass. No live-client validation is claimed.
- `[release]` `release/MavoAddondon-1.0.12.zip` · SHA-256 `44a77c0e60ac5c124bcf9e8269fde278a456ecec77a283cc8e062b776d4f6589`.

## 2026-12-03 — Mavo Addondon 1.0.11: right-column Level XP layout

- `[level-xp]` Move the five mob-level forecasts into a right-side column and keep remaining XP on the left. Reflow estimate rows and text sizes when the HUD is resized.
- `[stability]` Remove the once-per-second XP/HUD polling loop; position and refresh the HUD on login, XP, level, target, and exhaustion events instead.
- `[test]` Verify right-column alignment and resized row spacing. WarRoom 697/697, Checker 57/57, Forever Companion 52/52, and Level XP 6/6 simulation checks pass; package integrity and `git diff --check` pass. Live-client behavior remains unverified.
- `[note]` No protected action call was found in Level XP's event/UI paths. The blocking popup's exact taint source cannot be identified without the client's taint log; the revised code removes recurring polling and avoids adding any protected actions.
- `[release]` `release/MavoAddondon-1.0.11.zip` · SHA-256 `2db92972437844e3f4659f2c97d49046944b7ca28bcfcd2b6712af18b9667479`.

## 2026-12-03 — Mavo Addondon 1.0.10: Level XP mob forecast

- `[level-xp]` Add five rounded-up kill estimates for mob levels two below through two above the player's current level, refreshed on XP changes. Save editable base XP per mob level per character and player level; optionally auto-learn the award from a matching target death, normalizing the active 5% food bonus and subtracting measured rested XP where the client exposes it.
- `[ui]` Add a top-right mob XP settings panel with per-level inputs, auto-learning toggle, and active food-bonus toggle. Expand the HUD and preserve readable resize bounds.
- `[docs]` Document `/wr xp settings` and the HUD settings button.
- `[test]` WarRoom 697/697, Checker 57/57, Forever Companion 52/52 and Level XP 6/6 simulation checks pass; release ZIP integrity and `git diff --check` pass. No live-client validation is claimed.
- `[release]` `release/MavoAddondon-1.0.10.zip` · SHA-256 `fdb254f4fd94052a9c69adeda34c821dd048c72c0a4a61a9d17171286d8d5ce1`.

## 2026-12-03 — Refresh Mavo Music Armory snapshot

- `[data]` Update Mavo Music to the latest observed Armory profile: level 38 / item level 37, 29 Fury points, Mining 253, Blacksmithing 240, Cooking 237, Fishing 236, and First Aid 225; capture all current gear including ranged weapon and ammunition.
- `[catalog]` Add 17 equipped-item catalog records, synchronize all five profession roadmaps with their live Armory ranks, and close level-27 gear recommendations superseded by this snapshot. Remove completed weapon-swap/profession-training milestones and revise obsolete level-27 advice.
- `[pipeline]` Teach the capture parser to normalize ranged and ammo slots while keeping the addon gear panel's established 18 worn slots; derive `fetched_at` and addon generated dates from the raw capture date. Rebuild SQLite, workbook, both addon snapshots and their zip packages.
- `[test]` Checker 57/57, Forever Companion 52/52, Level XP 6/6, and Mavo Addondon 662/662 simulated checks pass; database integrity is `ok`. No live-client validation is implied.
- `[note]` Armory labels last online as Dec 19, 2026, 02:23 PM EST and “8 hours ago”, anomalous relative to the Dec 3 capture date; preserve as source-reported and potentially anomalous.

## 2026-12-03 — Checker-first AH refresh and Prof Mets groundwork

- `[checker]` Make the bundled Checker scan use the addon’s native browse scanner; copy completed scan prices and quantities into Checker, refresh its rows on completion, and retain Auctionator only as an explicit optional import. Opening the AH/login no longer imports Auctionator automatically.
- `[ui]` Replace the Auction `Vendor → AH` action with **Prof Mets** and nine unique-primary-profession subtabs. The initial view prices recipes discovered from the open profession window against actual Checker scan prices and separately observed merchant prices; a full curated 1–300 leveling route dataset is not part of this change yet.
- `[quiet]` Stop chat output on repeated profession schematic refreshes.
- `[bags]` Keep `Bags.lua` dormant without runtime bag/bank hooks or key overrides; route `/wr bags` to an informational Bagnon message.
- `[docs]` Reconcile the 1–150 guide’s stale Blacksmithing value with the 2 December Mining 156 / Blacksmithing 132 repository snapshot.
- `[test]` WarRoom 662/662, Checker 57/57, Level XP 6/6 and Forever Companion 52/52 simulated checks pass. No live-client validation is implied.

## 2026-12-03 — Add income-focused plans for final four Alliance alts

- `[xlsx]` Add detailed Hunter, Paladin, Priest and Shaman primary/secondary skill plans, quest-leveling order, guild supply roles, AH margin guardrails, and `Mavo` + three-letter profession-pair name suggestions.
- `[decision]` Use repeated Herbalism, Alchemy, Tailoring/Enchanting and Leatherworking/Skinning only as optional production capacity or materials income after the original Legacy profession owners reach 150; do not promise duplicate challenge points or guaranteed AH profits.

## 2026-12-03 — Remove redundant Mining from the Legacy alt plan

- `[decision]` Keep Mining on the existing Fury Warrior; do not repeat it on the Dwarf Rogue when ore can be shared from the main or purchased cheaply. Assign Rogue Engineering + Herbalism instead, feeding ore from the main to Engineering and herbs from Rogue to Warlock Alchemy through the guild bank.
- `[xlsx]` Reserve unused primary-profession slots on the non-crafting class alts until a real guild/market need appears; assign the six unique Legacy crafts and three needed gatherers once each before considering duplicates.

## 2026-12-03 — Alliance Legacy roster and profession plan

- `[xlsx]` Rebuild `Legacy_Points_Roster_Plan.xlsx` as an Alliance-only nine-class roster and play order around the current Fury Warrior, reported 3 Legacy points, the next Blacksmithing 225 milestone, and unique 150 crafting challenges. Add guild-material routing, per-character perk suggestions, Dwarf Rogue treasure/lockpick utility, and level-25 roadmaps.
- `[data]` Refresh the compact addon Legacy reference to the user-reported 3-point state and Blacksmithing 219→225, without treating stale Mining/level captures as current.
- `[test]` Workbook opens and all roster/roadmap sheets parse; WarRoom harness passes 656/656. No live-game challenge, skill, or profession tests implied.

## 2026-12-03 — Mavo Addondon 1.0.1 — Professions, Levelling/Gold and rewards

- `[ui]` Add **Professions** and **Levelling/Gold** main tabs after Auction, Shopping and Fishing, with compact sections for current skills, the Level 35 profession roadmap, gold farms, trunk routes, legacy milestones and perks.
- `[data]` Transcribe concise Legacy Points and Level 35 roadmap/gold farm excerpts from the workbooks. The Level 35 workbook conflicts with `data/wowf.xlsx` (Level 27); the tab explicitly warns that its skills are not live character state.
- `[checker]` Show Writ reputation and gold by tier plus one-time reputation/Favor rewards. Mark reputation accurately (the source does not give character XP) and state that regular writ Favor was not specified. Show common/uncommon crate Favor by tier; sort by highest confirmed Favor, then lowest combined AH cost. Rare/Elite crate values remain unconfirmed.
- `[test]` Mavo Addondon 649/649, Checker 57/57, Level XP 6/6 and Forever Companion 52/52 all pass in simulation harnesses. No live-client validation; verify the visual layout and in-game item quality metadata.
- `[release]` `release/MavoAddondon-1.0.1.zip` · SHA-256 `1a146ea871303eae8218e8caaa9d60ac85a278e4ae33d9ffe90fe92ac50e695d`.

## 2026-12-03 — Mavo Addondon 1.0.0 — Rename and unify the addon package

- `[rename]` Move the addon folder and package from `WarRoom` to `MavoAddondon`; retain `/wr`, `WarRoomDB`, the prior XP saved variables, and internal global/frame names for compatibility. Remove/disable the old WarRoom install before installing the renamed package.
- `[integration]` Checker is already bundled as `MavoAddondon/Checker.lua` and rendered in the Auction tab; the standalone Checker addon is optional, not a dependency.
- `[versioning]` Start the renamed addon at version 1.0.0; subsequent addon changes use semantic version increments.
- `[test]` Mavo Addondon 639/639 harness, Checker 57/57, Level XP 6/6 and Forever Companion 52/52 are simulation coverage; no live-client validation is implied.
- `[release]` `release/MavoAddondon-1.0.0.zip` · SHA-256 `61812627e36534df45fd2e6ea8db7ce2f7d008a67687f419d9939e0a05995079`.

## 2026-12-03 — WarRoom 0.6.3 / Checker 0.2.5 — Guild Bank transfers and compact inventory layout

- `[bags]` Tighten the vertical layout and shrink slot buttons to the available panel dimensions. Put the Personal Bank label/free-slot footer below its slots, separate it from backpack slots with a divider, and preserve money-left/backpack-free-right at the bottom.
- `[guild-bank]` Automatically open the shared WarRoom pane on Guild Bank open, add viewable guild-tab controls and per-kind layout settings, and hide/restore the Blizzard window while keeping its native secure item handlers. Right-click player-bag items to deposit and guild items to withdraw; transfer checks require source and destination changes.
- `[checker]` Refresh both Checker variants at Auctionator scan completion, including the `Auctionator: Finished processing … items` chat-message fallback, without waiting for AH close.
- `[test]` WarRoom 636/636 and Checker 57/57 checks pass; Level XP 6/6 and Forever Companion 52/52 are simulation coverage only. No live-client validation was performed for these changes.
- `[release]` `release/WarRoom-0.6.3.zip` · SHA-256 `306ff42da903bf1039ffbcae070549ce1cb5006ee5404deaaec8b13c41237307`; `release/Checker-0.2.5.zip` · SHA-256 `b26d3e553938cac033700c1526d94b5a8ace3865f162ee16ca5f3453b4929c21`.

## 2026-12-03 — WarRoom 0.6.2 — Refresh Checker on scan completion and refine responsive views

- `[checker]` Import Auctionator prices immediately after full or incremental scan completion and refresh the visible WarRoom Checker without waiting for the Auction House to close; preserve supplied item links.
- `[header]` Resize the character heading and result typography with the panel; remove Bags and Reload controls and put Scan Me in Reload's former position.
- `[auction]` Replace the Auction snapshot label with a right-aligned `Refreshed … ago` status.
- `[bags]` Remove the Bags title, center search, provide Personal Bank footer labels/counts, and resize the actual slot buttons to fit the available grid area.
- `[test]` WarRoom 627/627, Checker 55/55, Level XP 6/6 plus resize smoke test, and Forever Companion 52/52; harness simulation only, not in-game validation.
- `[release]` `release/WarRoom-0.6.2.zip` · SHA-256 `09b0fc60a4a082c3bf45619d35af4e00cb4615ed4b20a64925b165a25ce7ace3`.

## 2026-12-03 — WarRoom 0.6.1 — Repair Checker display, XP visibility, and inventory reflow

- `[checker]` Sort displayed opportunities by total cost, group affordable and unaffordable rows, render linked/icon rows with a green price and second-line cost/total, remove duplicate-name/old writ-limit copy, and show imported count, scan age, and Auctionator snapshot as a width-responsive three-part footer. Reward text is only shown when a reward value exists in the data.
- `[bags]` Preserve both resize dimensions, choose fitting columns/slot sizes without scaling the labels, put Personal Bank before Bags, count backpack free slots from the backpack container, and add a read-only selected-tab Guild Bank view. Guild-bank deposits/withdrawals are not implemented.
- `[character]` Fall back to the client's selected specialization when legacy talent-tab APIs are absent.
- `[hud]` Default the Level XP HUD to visible and migrate saved hidden profiles to the repaired default.
- `[reload]` Keep the honest full-UI Reload control. Addon enable/disable state does not unload or re-execute already-loaded WarRoom Lua; a Dummy toggle cannot hot-reload copied files.
- `[test]` Checker 54/54, WarRoom 626/626, Level XP 6/6, Forever Companion 52/52. Harnesses are simulation-only; no live in-game validation was performed.
- `[release]` `release/WarRoom-0.6.1.zip` · SHA-256 `635d196fa747aab2c92bfbaa3ccbca44315ed30ec5fce631f1644f63558fdeff`.

## 2026-12-03 — WarRoom 0.6.0 — Integrate Checker, optional XP/Fishing HUDs, and bag improvements

- `[integration]` Embed Checker in WarRoom's Auction tab with five analysis views (BS Profit, AH → Vendor, Vendor → AH, Writs, Crates), preserving the WarRoom row list and scrolling; BS Profit is sorted by descending profit. Remove the separate WarRoom tab attached to the Blizzard Auction House.
- `[prices]` Gate automatic imports on Auctionator’s explicit full-scan completion events (replicate or incremental), then wait for AH close; ordinary searches do not trigger a refresh. Display the current imported item count, and provide `/wr import off` plus manual `/wr import now` controls.
- `[hud]` Merge Level XP into WarRoom under `/wr xp`; it remains hidden until explicitly enabled. Keep the Fishing HUD hidden by default and persist the user's show/hide choice.
- `[bags]` Add a resize grip that adjusts grid columns, show backpack/bank free-versus-total counts, center the bank count, remove the “everything you carry” subtitle and bank-slot purchase button.
- `[character]` Scan Me reads live name/class/level and names a talent path only when the leading tree is at least one point ahead; no points or a tie leaves the specialization blank.
- `[test]` Checker 54/54, WarRoom 619/619, Level XP 6/6, and Forever Companion 52/52 harnesses pass in simulation; live in-client validation remains required.
- `[release]` `release/WarRoom-0.6.0.zip` · SHA-256 `cba8ab59c8a02b9ec99486db9f70fe47b767b296ac3acb465cb02a9fedf3b774`.

## 2026-12-03 — Checker 0.2.4 — Import Auctionator prices, remove Checker AH scan

- `[integration]` Import Auctionator's active-realm minimum-price and day-level quantity summary at login, on manual refresh, and via its database-updated callback. Added an optional load dependency so Auctionator initializes first.
- `[scope]` Removed Checker’s own browse-result scanner and changed `/checker scan` to a local-import compatibility alias. **Refresh AH** and `/checker refresh` now reload imported prices without issuing Auction House queries.
- `[accuracy]` Mark Auctionator quantity/depth as approximate in Checker tooltips and docs; it does not expose the exact per-listing price ladder required to guarantee multi-unit costs.
- `[test]` Checker harness **52/52** and WarRoom harness **622/622** pass; simulation only. Live in-client verification remains required.
- `[release]` `release/Checker-0.2.4.zip` — build after this entry.

---

## 2026-12-03 — LevelXP 0.1.9 — Match power-bar width and lower resize minimum

- `[layout]` Use 100% scale by default so the HUD's visible width matches the rage/power bar instead of extending beyond it.
- `[resize]` Lower free-resize bounds from 130×42 to 72×30 so the detached panel can shrink to or below the power-bar width. Keep font sizes responsive to both box dimensions.
- `[migration]` Reset to the bar-matched default on update; retain `/xp scale 30-200` for whole-HUD scaling.
- `[test]` Cover 72 px resize bounds, bar-width matching, text shrink, and scale limits in simulation.
- `[release]` `release/LevelXP-0.1.9.zip` · SHA-256 `d91fb26969c72196bdbfa16b75d979f6ad65e13ae297ee20f6c20711150049b2`.

---

## 2026-12-03 — LevelXP 0.1.8 — Font follows resize; scale range 30–200%

- `[resize]` Allow proportional full-HUD scaling from 30% to 200%; choose font sizes from both current frame width and height so reduced boxes also reduce their text.
- `[style]` Color the percentage neon green.
- `[test]` Cover low/high scale limits, whole-HUD scale updates, small-box font reduction, and green percentage styling in simulation.
- `[release]` `release/LevelXP-0.1.8.zip` · SHA-256 `bc59245b528dcd8c2e94ab863b8950bc032ecf5a77c1e43d95161f9e552dfea2`.

---

## 2026-12-03 — LevelXP 0.1.7 — Increase and proportionally resize full HUD

- `[ui]` Increase default HUD scale to 150%, scaling the panel, type, border, and progress bar together while retaining the power-bar anchor.
- `[resize]` Detach on bottom-right grip drag and restore free width+height resize bounds; add `/xp scale 75-200` for proportional whole-panel scaling.
- `[test]` Verify power-bar match, 150% default, resize-grip detachment, scale command, and formatting in the Lua simulation.
- `[release]` `release/LevelXP-0.1.7.zip` · SHA-256 `d8677c0594ef2e3451583b0f75eb9a05696f9bc3a4378c712049811538e57c7e`.

---

## 2026-12-03 — LevelXP 0.1.6 — Compact HUD under the player power bar

- `[ui]` Match the Fishing HUD's frame-local construction, then size the XP panel to `PlayerFrameManaBar` and anchor it immediately below the resource bar. Use a compact two-line readout and thin progress strip to fit the power bar's width.
- `[position]` Default to power-bar anchoring; dragging detaches the panel, and `/xp reset` reattaches it. Keep vertical resizing while anchored.
- `[test]` Simulate a 136 px player resource bar and verify the HUD anchors beneath it at exactly the same width, with both XP lines visible.
- `[release]` `release/LevelXP-0.1.6.zip` · SHA-256 `a7db73eb2767a061a53ba89fd84e9adbca1193bbde2f7c8d864f7094216ce0ff`.

---

## 2026-12-03 — LevelXP 0.1.5 — Rebuild using the working Fishing HUD pattern

- `[ui]` Replace the previous drawing experiment with the established WarRoom Fishing HUD construction: normal `UIParent` frame at `HIGH` strata, frame-local background/border/progress textures, `SetColorTexture`, and frame-local `GameFontNormalSmall` font strings.
- `[migration]` Reset saved position, size, and visibility once more; default position is top-center with a 520×100 panel.
- `[test]` Smoke-test the Fishing-style frame, text, textures, startup visibility, and XP formatting. Still needs in-client visual confirmation.
- `[release]` `release/LevelXP-0.1.5.zip` · SHA-256 `bfc82e4b574e852d2d0541c2858976d412040982b31a6013cf1ce37ba757a75c`.

---

## 2026-12-03 — LevelXP 0.1.4 — Draw HUD on the root UI layer

- `[ui]` The client's status now reports a nonzero 519×100 frame but no visible content. Move the visible title, XP text, background, cyan border, and progress bar out of the control frame and attach them directly to `UIParent`; retain the frame for drag/resize input only.
- `[migration]` Bump saved HUD layout revision to 5 and reset visibility/placement once on upgrade.
- `[test]` Verify root-layer regions are created, visible at login, and use the compatibility sizing path. Simulation only; live draw order still needs client confirmation.
- `[release]` `release/LevelXP-0.1.4.zip` · SHA-256 `beb4165bd9c1f98a0e7cf3bf388da785a07fee220893e3fba19c8ec4536ac638`.

---

## 2026-12-03 — LevelXP 0.1.3 — Fix zero-size frame reported by client

- `[ui]` The in-game `/xp status` output exposed the cause of the invisible HUD: the client reported `shown · 0x0`. Create the display, resize grip, and event frame without named globals, and set frame width and height individually in addition to `SetSize`.
- `[migration]` Reset saved HUD geometry and visibility once more; report actual and saved dimensions separately in `/xp status`.
- `[test]` Simulate a client whose `SetSize` call is ineffective and verify the individual width/height compatibility setters produce the intended visible dimensions.
- `[release]` `release/LevelXP-0.1.3.zip` · SHA-256 `382fcd578de3a8a40e566da9614e0d807dfe73dc10b362bf0c7f8dc0f41c7a55`.

---

## 2026-12-03 — LevelXP 0.1.2 — Force HUD into a visible, top-center location

- `[ui]` Pin the larger HUD at the top center and raise it to `TOOLTIP` strata; use `SetColorTexture` with a legacy white-texture fallback for the background, border, and progress bar.
- `[migration]` Bump the saved HUD layout version so updating from 0.1.1 resets stale position, size, and hidden state; add `/xp status` to report shown state and dimensions.
- `[test]` Extend startup simulation to cover the latest migration and visible HUD state; still requires client confirmation.
- `[release]` `release/LevelXP-0.1.2.zip` · SHA-256 `b07eea46c1396af7a76bea0d48d291c125816a4e73b7abafbc51d5792305dd27`.

---

## 2026-12-03 — LevelXP 0.1.1 — High-visibility bordered HUD

- `[ui]` Replace the fragile one-pixel backdrop with a self-contained opaque HUD, thick cyan border, `LEVEL XP` header, and live progress bar; raise it to dialog strata and keep it above normal panels.
- `[visibility]` Upgrade older saved layouts to a readable 460×92 HUD and reveal it once after upgrading, even if the earlier text-only frame had been hidden. `/xp hide` remains persistent afterward.
- `[test]` Expand the Lua smoke test to verify startup visibility, saved-layout migration, HUD textures, and current XP text; formatting and HUD simulation checks pass. Not tested in a live client.
- `[release]` `release/LevelXP-0.1.1.zip` · SHA-256 `c80fb5e63c08f9ba44454179cd5e72fc181d054134d85560c01a9104ee71b42f`.

---

## 2026-12-03 — v0.7.58 — Standalone Level XP display

- `[addon]` Add `addon/LevelXP`, a separate movable/resizable display showing rounded XP percentage and exact XP remaining to level.
- `[commands]` Add `/xp` and `/levelxp` slash commands for toggle/show/hide, lock/unlock, help, and reset. Store frame geometry and display state in `LevelXPDB`.
- `[test]` Add `tools/lua_harness/run_levelxp.py`; formatting checks pass for standard, near-level, zero-current-XP and max/no-XP cases. Package integrity checked; no live-client verification.
- `[release]` `release/LevelXP-0.1.0.zip` · SHA-256 `8e44d37a4a06879bb6a58e2a6fa9528ab817c3479227c3980223113fe3ce6400`.

---

## 2026-12-03 — v0.7.57 — WarRoom 0.5.47 immediate recast after bobber withdrawal

- `[timer]` Handle Blizzard's `PLAYER_SOFT_INTERACT_CHANGED` event so disappearance of the bobber restores Ready and Cast immediately instead of waiting for the polling fallback. Covers pulling the bobber and moving out of range.
- `[test]` WarRoom harness **622/622** and Forever Companion harness **52/52** pass; simulation only.
- `[release]` `release/WarRoom-0.5.47.zip` · SHA-256 `f2e1abf2c71f65d8c7fced4388272db8e515d68ca05836b5645bd7a71ee4b070`.

---

## 2026-12-03 — v0.7.56 — WarRoom 0.5.46 reset when bobber is withdrawn

- `[timer]` Track the soft-interact bobber after cast; after a short spawn grace period, if it disappears for 1.5 seconds, reset to Ready and release the catch binding so the configured key can cast again. This also covers moving out of soft-interact range.
- `[ui]` `/fstack` identifies the misplaced target display as Blizzard's `TargetFrame` from `TargetFrame.xml`, rather than a WarRoom/addon-created frame.
- `[test]` WarRoom harness **621/621** and Forever Companion harness **52/52** pass; simulation only.
- `[release]` `release/WarRoom-0.5.46.zip` · SHA-256 `f0c342a883e2f2454b3b5f0ef163e72dad4fa58b9996f7b703d18d736ea2e615`.

---

## 2026-12-03 — v0.7.55 — WarRoom 0.5.45 Fishing interaction, catch state and counts

- `[interaction]` Use the built-in `INTERACTTARGET` binding for catching, with temporary soft-interact targeting settings and conditional restoration; this does not require mouseover.
- `[lure]` The configured secure macro applies the lure and attempts pole casting within the same keypress; actual client action sequencing remains unverified.
- `[catch]` Recognize localized player-loot templates and the confirmed bobber loot window, count one catch per cast, and refresh both the HUD and Fishing tab.
- `[timer]` Reset to Ready and release catch interaction after catch resolution or the 30-second bobber timeout; suppress/restore the original cast bar during that period.
- `[test]` WarRoom harness **619/619** and Forever Companion harness **52/52** pass; simulation only.
- `[release]` `release/WarRoom-0.5.45.zip` · SHA-256 `5a29f74980169133bfcd1b2f1e0cb0434ba75080cf52165e43a7f0fcb7110538`.

---

## 2026-12-03 — v0.7.54 — WarRoom 0.5.44 live hotkey, lure stage and cast timer

- `[hotkey]` Read all current key(s) bound to the secure Cast button; keep the visible key label and catch-mode override synchronized after rebinds in WoW's keybinding settings.
- `[lure]` If no lure enchant is active, use the first press to apply the selected/best bagged lure. Once the enchant is detected, the same key changes to `/cast Fishing`; if a lure is already active, cast immediately. WoW's secure action rules require a second press after applying a lure; addons cannot auto-cast from the same hardware event.
- `[timer]` Begin the 30-second bobber countdown on Fishing spell success, use a short channel-stop fallback if success is omitted, and start a fresh timer for every new cast.
- `[test]` WarRoom harness **617/617** and Forever Companion harness **52/52** pass; simulation only.
- `[release]` `release/WarRoom-0.5.44.zip` · SHA-256 `24180b885125819c69a415f301bd8b4f55eeb2715751a475ed36d038c11978de`.

---

## 2026-12-03 — v0.7.53 — WarRoom 0.5.43 one-key cast/catch and live countdown

- `[meter]` Start the 30-second countdown after the fishing channel finishes, hide the native Fishing cast bar during that short channel, keep the custom countdown green while it drains, and reserve red for timeout.
- `[hotkey]` Display `Catch: <key>` when the bobber is ready and cycle the configured key from Fishing cast to Interact With Mouseover and back after loot/failure.
- `[cast]` Make the secure Cast action a single `/cast Fishing`; lure application is separate so it cannot consume the cast keypress.
- `[compat]` Match Fishing spell ranks by resolved spell name in addition to base spell ID.
- `[test]` WarRoom harness **614/614** and Forever Companion harness **52/52** pass; simulation only.
- `[release]` `release/WarRoom-0.5.43.zip` · SHA-256 `2f8ba20c68e28f9a0105f8d460af72a3e70f146ae266cafc708168b5f2a9aeac`.

---

## 2026-12-03 — v0.7.52 — WarRoom 0.5.42 Cast styling and bobber hotkey interaction

- `[ui]` Style the secure Cast control to match the other bordered HUD boxes and label it `Cast: <selected key>`.
- `[hotkey]` Route the selected key to `INTERACTMOUSEOVER` while a cast is pending, returning it to Cast after self-loot, recognized fishing failure messages, or the 90-second safety expiry. The 30-second meter timeout no longer resets the key prematurely.
- `[scope]` Bobber interaction requires the pointer to be over the bobber; the addon API does not expose a reliable splash event.
- `[test]` WarRoom harness **612/612** and Forever Companion harness **52/52** pass; simulation only.
- `[release]` `release/WarRoom-0.5.42.zip` · SHA-256 `c0cce2c7edc66f90f05aa7980f60d3153d389fbdcbe3ff5dab9e91ce0aa6e74b`.

---

## 2026-12-03 — v0.7.51 — WarRoom 0.5.41 fishing meter and four-box HUD

- `[layout]` Replace floating lure/effect lines and the bottom-right binding prompt with four boxed controls/statuses in the requested order: Cast, lure timer, Fishing-food timer, Water Walking timer. Put ready/zone state under the meter at the right.
- `[meter]` Replace the static skill fill as the fishing-status bar with a 30-second cast countdown that drains, turns yellow during the estimated last 15-second bite window, and turns red at timeout. Catch recording turns it bright green.
- `[scope]` WoW exposes no public bobber-splash event to the addon; the yellow bite-window is explicitly an estimate, not a live bite detector.
- `[test]` WarRoom harness **609/609** and Forever Companion harness **52/52** pass.
- `[release]` `release/WarRoom-0.5.41.zip` · SHA-256 `1388f4323fd4c48e0eb5173085604a50cffeb76e56ee85b3c4d0da2af602570d`.

---

## 2026-12-03 — v0.7.50 — WarRoom 0.5.40 full-width Cast control and timer rows

- `[ui]` Explicitly stretch normal, pressed and hover textures across the secure Cast button's full clickable area; bound its centered, non-wrapping label to the button width.
- `[layout]` Give lure/effect text fixed-width single-line regions and keep Fishing-food / Water Walking indicators right aligned, separate from the pole row.
- `[timers]` Include the selected lure's name alongside its countdown and retain live aura-duration countdowns for Fishing food and Water Walking.
- `[test]` WarRoom harness **606/606** and Forever Companion harness **52/52** pass.
- `[release]` `release/WarRoom-0.5.40.zip` · SHA-256 `abe7ffb04e352ed791e40e6ccb84d3835bd18b62af567a5bbbab41cc723632b5`.

---

## 2026-12-03 — v0.7.49 — WarRoom 0.5.39 Fishing HUD cleanup and effect timers

- `[ui]` Remove the redundant Apply Best Lure button and the icon clutter. Keep one short, legible **Cast** button; increase the default HUD size and place status text in separate rows to prevent clipping/overlap.
- `[lure]` Show the main-hand lure enchant's live remaining time; the Cast macro applies the best bagged lure only when no main-hand temporary enchant is active, then casts.
- `[effects]` Add right-aligned active Fishing-food skill buff and Water Walking aura indicators with duration countdowns when those helpful auras are exposed by the client.
- `[test]` WarRoom harness **604/604** and Forever Companion harness **52/52** pass.
- `[release]` `release/WarRoom-0.5.39.zip` · SHA-256 `164c6c1fea4d39da732585c74646a2007b51e8f065d09dc40f94b8227c08c81b`.

---

## 2026-12-03 — v0.7.48 — WarRoom 0.5.38 Fishing HUD startup and access fix

- `[startup]` Make the compact HUD visible on every login even if an older saved setting marked it hidden; report initialization failures rather than swallowing them.
- `[commands]` Add direct `/wr fishing show`, `hide`, `widget` (toggle), and `/wr fishing size` access; `/wr fishing` opens both the page and compact HUD, and `/wr fishhud show` is accepted. Hide is session-only so next login restores the HUD.
- `[compat]` Guard optional resize APIs and use resize-bounds APIs when exposed, avoiding failure to create the whole HUD on clients with a narrower Frame API.
- `[test]` WarRoom harness **603/603** and Forever Companion harness **52/52** pass.
- `[release]` `release/WarRoom-0.5.38.zip` · SHA-256 `ec2667f13fd5aa68cd8ff58c92bad1e43397a36683e3425588ce71210f95f532`.

---

## 2026-12-03 — v0.7.47 — WarRoom 0.5.37 resizable Cast/Catch Fishing HUD

- `[ui]` Increased the cramped HUD default to 540×156, added a lower-right drag resize grip, saved size and `/wr fishing size <w> <h>|reset`; removed the confusing decorative fish/pole icons and made the two action buttons explicit.
- `[actions]` Cast uses a secure macro that checks the pole's main-hand temporary enchant state; if absent it uses the strongest selected lure on slot 16, then casts. The separate Apply Best Lure button performs the lure step alone.
- `[hotkey]` The configured key now overrides to WoW's `INTERACTMOUSEOVER` after cast, so hovering the splash and pressing the same key catches/reels; self-loot, loot-window close, cast failure or timeout restores the key to Cast. The on-screen button cannot interact with a bobber in the world, so the hotkey/mouseover is the catch path.
- `[test]` WarRoom harness **600/600** and Forever Companion harness **52/52** pass. Simulated only; the actual client's binding/action sequence still needs user retest.
- `[release]` `release/WarRoom-0.5.37.zip` · SHA-256 `9ee5ec1556ae8365383ccdcf74b8afd02ab8a7dec4aa2f345d5f040eb500c51a`.

---

## 2026-12-03 — v0.7.46 — WarRoom 0.5.36 compact Fishing control and catch tracking

- `[ui]` Added an always-on compact, draggable Fishing HUD with skill/progress, cast/catch counters, location, pending-bite timer, pole and best-lure indicators; the large Fishing reference/journal page remains available.
- `[actions]` Added native secure click/double-click casting, a Ctrl+F default only when the key is free, configurable `/wr fishing bind <key|off>`, and a secure Use Lure button armed with the best known bagged lure. Protected actions remain player-driven; lure targeting may require clicking the pole.
- `[tracking]` Cast attribution now listens for SENT, START, CHANNEL_START and SUCCEEDED, allows 90 seconds for linked self-loot, and keeps one catch per cast. The generic item-link path records item IDs/names without a hard-coded fish list.
- `[test]` WarRoom harness **594/594** and Forever Companion harness **52/52** passed. Simulation only; user-client verification remains outstanding.
- `[release]` `release/WarRoom-0.5.36.zip` · SHA-256 `2999fc1a3860935d76e66f491c38bf99f89297e6e422e671ef90e7753fae7e48`.

---

## 2026-12-03 — v0.7.45 — WarRoom 0.5.35 first live Fishing HUD

- `[ui]` Added a default Fishing panel tab with nine subtabs for HUD, Smart Gear, Master Chef, Catch Journal, Stats & Goals, Field Guide, Audio & Loot, Masteries/Places and More.
- `[live]` Added per-character session/lifetime fishing counts from player spell-cast events and self-loot item links, one-catch-per-cast attribution, discovered item/zone records, session archives and saved goals.
- `[actions]` Scans known poles/lures/gear, chooses the strongest catalogued lure unless manually pinned, and offers click-to-equip/use helpers with combat checks. Actual automation is limited to client-supported APIs.
- `[scope]` Recipe crafting, camp placement, voice recordings, one-button cast/hook bindings and global auto-loot changes are not implemented in this first increment. No protected source-addon code, artwork, documentation or audio was copied.
- `[test]` WarRoom harness **587/587** and Forever Companion harness **52/52** passed (simulated only; live Fishing event/item behavior still needs client testing).
- `[release]` `release/WarRoom-0.5.35.zip` · SHA-256 `38dcfb5824548ba645dcd280213859a76ab3f89f0e9755f9949e7f0e8f719790`.

---

## 2026-12-03 — v0.7.44 — Forever Companion 0.2.3 Forever Fishing reference tabs

- `[data]` Added `data/catalog/forever_fishing.json` as an independently authored feature reference model based on factual information from the supplied archive. No source-addon code, artwork, documentation, or interface design was copied.
- `[ui]` Added a Fishing top-level tab with 10 subtabs: cast/recast, gear/lures, Master Chef, Catch Journal, stats/goals, Field Guide, audio/loot, masteries/places, Zone Data, and other features. Zone Data retains existing fishing and wreckage views.
- `[test]` Expanded the general Lua harness to verify all reference pages and Zone Data: **52/52** checks passed (simulated; not live-client acceptance).
- `[release]` Packaged `release/ForeverCompanion-0.2.3.zip` · SHA-256 `2234df1265770c57988a7aa034508464fee35b96bb11315165aff8dcb719e863`.

---

## 2026-12-03 — v0.7.43 — WarRoom 0.5.34: open CharacterFrame for targeting items

- `[live]` The user reports the 0.5.33 bank transfer behavior now works correctly. Bank↔bag transfers
  are accepted live, while the destination-change guard and secure native-button route remain.
- `[fix]` After the secure `/use` begins an enchantment/item-targeting action, WarRoom opens the
  CharacterFrame through `ShowUIPanel` so baubles and sharpening stones can be applied to equipped
  gear. It checks the client targeting state instead of hard-coding item IDs, leaves an already-open
  panel open, and skips opening the panel during combat.
- `[test]` Added Bright Baubles, sharpening-stone, already-open panel, and ordinary-consumable tests.
  Harness totals: **560/560 WarRoom + 47/47 general** (simulated; the 0.5.34 menu behavior still needs
  live confirmation).
- `[release]` Candidate package `release/WarRoom-0.5.34.zip` · SHA-256 `a2db0b7e29b859db5b53b2d003c466b18d6937ef23fdec3e8b510a4a3b784a45`.

---

## 2026-12-03 — v0.7.42 — WarRoom 0.5.33 secure bank-transfer candidate

- `[fix]` **Bank right-click now routes through a secure `/click` to an addon-owned
  `ContainerFrameItemButtonTemplate` proxy**, allowing the client handler to use the live bank
  context. WarRoom does not call `UseContainerItem`, `/use`, or pickup as a substitute.
- `[safety]` **A transfer is reported only when the source stack decreases/disappears and the
  intended destination-side item total increases.** An unchanged click is diagnosed as unverified;
  cursor pickup or item use cannot count as success.
- `[test]` The harness now models the native handler and verifies bag→bank partial-stack merge,
  bank→bag, and full destinations in both directions: **556/556 WarRoom + 47/47 general**.
- `[live]` The user confirms the native Blizzard bank UI transfers by right-click in both directions.
  WarRoom's offscreen secure proxy still needs a live test; do not mark the implementation accepted
  until destination changes are confirmed in WarRoom itself.
- `[release]` Candidate package: `release/WarRoom-0.5.33.zip` · SHA-256 `6c2dc911b62caae8a307286b97f4ea61d2f941145103cfeab6e6033c36b6ff9a`.

---

## 2026-12-03 — live report — WarRoom 0.5.32 partially verified

The user's latest live test reports: scroll use, Craftsman's Writ right-click behavior, food consumption,
Bright Baubles right-click behavior, and switching items after a bad attempt now work. No extra black
spaces, error/chat messages, or visible macro behavior were observed. Bank placements are now correct.
Bank right-click transfer remains in question, so that behavior is not marked accepted and no code
change is inferred from this report.

---

## 2026-12-03 — v0.7.41 — WarRoom 0.5.32: stable bank rows, quiet exact-slot use, no false Blizzard close

0.5.31 was live-tested and rejected for the right-click bank path, bottom extra slots, bank-close
state, and visible macro/use chatter. The supplied screenshots confirmed that a bank-slot right
click was running `/use item:264084` on Craftsman's Writ and opening the quest; Bright Baubles
also emitted `Unknown macro option: Bright Baubles`. The bank pane reported 64 slots (48 + 16),
while the established live model is 48 + 12 with container `-1` hidden.

- `[fix]` **bank container order is stable.** The 48-slot main store stays first and the purchased
  12-slot bag `#7` stays second; their visual slots no longer reorder based on which container has
  more items. The verified 48+12 layout ignores spurious 16-slot responses from other bank-bag IDs,
  keeps the empty 12-slot bag visible, excludes the `-1` decoy, and snapshots the same containers.
- `[fix]` **closing the WarRoom pane no longer restores Blizzard's bank mid-visit.** The bank state
  and transparent/mouse-disabled `BankFrame` remain in effect until `BANKFRAME_CLOSED` or logout.
  Those client lifecycle paths restore the frame; they do not call `Show()` to resurrect a closed bank.
- `[fix]` **item use stays on exact `/use <bag> <slot>`.** No adaptive name/id/link cycling, and an
  unchanged slot is recorded quietly rather than printing a false failure for quest starters,
  fishing lures, or full-health potions. Food's 0.5.31 live success is preserved by the exact-slot
  macro form, but 0.5.32 use results still need live confirmation.
- `[honest]` **bank right-click transfer is not claimed as fixed.** This client exposes no safe
  addon transfer call: the secure `/use` path activates writs/lures, while `PickupContainerItem`
  only leaves the item on the cursor. WarRoom now disarms item-use macros while banking, does not
  pick up the item as a pretend transfer, and states in the bank pane/`/wr use`/`/wr bank` that
  right-click transfer is unavailable; use drag/drop or left-pickup for now. This acceptance item
  remains unresolved pending a client-supported route.
- `[honest]` **purchases and targeting remain unaccepted.** `PurchaseBankTab()` is protected and
  remains uncalled. Bright Baubles' exact-slot targeting/character-panel flow, potions, and scrolls
  still require live tests; green harnesses do not prove them.
- `[tooling]` harness 549/549 + 47/47 (simulated only), including stable 48+12 slot mapping,
  false 16-slot exclusion, silent unchanged clicks, and bank-frame visibility across pane close.
- `[release]` `release/WarRoom-0.5.32.zip` · sha256 `1cd59b9d6809ca99238ff461da60d7de8b73e6cba93d5b59aac214146247007a`.

---

## 2026-12-03 — v0.7.40 — WarRoom 0.5.31: the bank stays alive, and /use starts with the name

0.5.30 was live-tested. The backpack curtain is gone. Two failures remained: directly hiding
`BankFrame` ended the bank session, so neither bank window opened; and the secure `/use` form
was still being judged on items that do not behave like ordinary food (a targeting enchant and
a healing potion at full health).

- `[fix]` **the bank frame stays shown and becomes transparent.** 0.5.30's `BankFrame:Hide()`
  ended the live session. BankFrame now stays shown with alpha 0 and mouse off, and its curtain
  is not created, so there is no black side block and the bank containers stay readable. Alpha
  and mouse are restored on pane close, `Bank slots…`, bank close, and logout.
- `[fix]` **the first `/use` is the plain item name.** `/use <name>` is the oldest macro form
  and avoids the raw link's `Unknown macro option`. The exact slot, `item:<id>`, and link remain
  fallbacks. No manual macro assignment is needed.
- `[honest]` **the alpha trade is reported.** Fading Blizzard's bank frame can taint its own
  Purchase button. `bank purchase:` now says that plainly; `PurchaseBankTab()` remains protected
  and uncalled.
- `[tooling]` harness 545/545 + 47/47. Bank tests now require a shown BankFrame, alpha 0 while
  WarRoom is the bank, no bank curtain, and restored alpha on every close path.
- `[release]` `release/WarRoom-0.5.31.zip` · sha256 `384799e9ecd628a7e55200c15c400a5a377dd8d534a7ccfccd13e368b74278e8`.

---

## 2026-12-03 — v0.7.39 — WarRoom 0.5.30: hide the bank, leave the bag bar, eat on click one

0.5.29 was live-tested. Bags now open on their own without the old full-screen black layer, but
three failures remained: a black cover over the bottom-right bag bar, Blizzard's bank window
beside WarRoom with a black block on its side, and a first food click that only armed the macro
before a second click ate.

- `[fix]` **the bag bar and micro menu are not covered.** `BagsBar`, `MicroButtonAndBagsBar`, and
  `ContainerFrameBagsBar` are excluded, and `ContainerFrame` discovery is restricted to the
  numeric bag frames so `UIWidgetTopCenterContainerFrame` is not painted.
- `[fix]` **the bank window itself is hidden.** `BankFrame` is hidden while WarRoom's bank pane is
  open and restored on pane close, `Bank slots…`, and logout. `BANKFRAME_CLOSED` does not show it
  again. The curtain remains for bag/bank windows that are genuinely separate, with the region
  bounds from 0.5.29.
- `[fix]` **the first right click eats.** The live client rejected `/use <item link>` with
  `Unknown macro option`, then accepted `/use bag slot` on the next click. The slot form is now
  the default; `item:<id>` and link are fallbacks. The addon arms the secure button itself — no
  manual macro assignment is needed.
- `[tooling]` harness 545/545 + 47/47. New regressions cover the bag-bar exclusion, the widget
  false positive, BankFrame hide/restore/logout, and the first-click slot form.
- `[release]` `release/WarRoom-0.5.30.zip` · sha256 `83d013fe28b390726536c33ba57fe3bae605705f6dfde1d0aadbfc6feaa264c0`.

---

## 2026-12-03 — v0.7.38 — WarRoom 0.5.29: the black screen was one rectangle too many

0.5.28 was live-tested: eating from WarRoom works and the red X closes correctly, but `/wr bags`
(B) and the bank put a black layer over the game, and Blizzard's main bank window stayed visible.
This entry fixes those two presentation failures without changing the working secure item-use
path or the bank layout.

- `[fix]` **curtains are regions, not a recursive screen-sized union.** A screen-sized client
  window is covered from its visible children, nearby children are merged, and panels in
  different corners get separate curtains. A single curtain is capped at 60% of the screen, so
  one container can no longer turn the whole game black.
- `[fix]` **the bank is found even when its window is named `BlizzardBank...`.** Top-level window
  discovery matches `bank`, `bag`, `backpack` and `containerframe` anywhere in the name, while
  `WarRoom...` frames are excluded.
- `[new]` **`/wr curtains` and `/wr windows`** print the live curtain rectangles, strata/levels,
  and visible top-level client window geometry. They are the evidence for any further
  black-screen/bank-window report.
- `[tooling]` harness 544/544 + 47/47. New regressions cover separate corner curtains for a
  screen-sized container, the non-full-screen bound, `BlizzardBank...` discovery, and
  WarRoom self-exclusion.
- `[release]` `release/WarRoom-0.5.29.zip` · sha256 `115e34b38ce6f455b0a56e65d20a2831f5525ad82c977656c89a0037dc436132`.

---

## 2026-12-03 — v0.7.37 — WarRoom 0.5.28: the pane was never built, and the key was
not ours

The 0.5.27 live screenshot showed `bank window: bags left to the client (/wr bags client)`,
`bag keys: the client's bag keys 0/8 wrapped`, and `slot buttons not secure`. The pane was not
missing because of a drawing bug: a saved trial flag was putting the client back in charge, and
the secure slot buttons were being built lazily — possibly in combat, where `SetAttribute` is
refused.

- `[fix]` **the saved client-mode flag is cleared after SavedVariables actually load.** The
  0.5.27 reset ran at file scope, before `ADDON_LOADED`; the client then replaced that table with
  the saved one and the old `leaveClientBags` value survived. `InitDB()` now performs the reset
  (`bagsClientReset = 3`), and the bag watcher runs it on `ADDON_LOADED` before taking the keys
  back. `/wr bags` and `/wr bag` also force WarRoom mode, so there is always a way out of a
  saved trial.
- `[fix]` **secure slot buttons are built out of combat, before the first B press.** The bag
  watcher builds the frame on login/entering world and on `PLAYER_REGEN_ENABLED`. If the pane is
  requested in combat, the build is deferred until combat ends instead of caching a plain button
  whose `SetAttribute` was refused.
- `[fix]` **the secure-template failure keeps the client's own error.** `SecureButton` now
  records `CreateFrame`/`SetAttribute` failures instead of reporting the generic "this client has
  no SecureActionButtonTemplate".
- `[new]` **`secure templates` in `/wr diag`** probes `SecureActionButtonTemplate`,
  `SecureHandlerClickTemplate`, `SecureHandlerBaseTemplate`, `ActionButtonTemplate`, and
  `ContainerFrameItemButtonTemplate`, and prints the combat state plus each template's
  create/attribute result.
- `[tooling]` harness 535/535 + 47/47. New regressions cover a saved `leaveClientBags=true`
  surviving until `InitDB`, `/wr bags` as the way back, and the secure-template probe's error.
- `[release]` `release/WarRoom-0.5.28.zip` · sha256 `af7f43136895b1fa598675933d5a58f9ee1468b046420f532773cd7fbf57d144`.

---

## 2026-12-03 — v0.7.36 — WarRoom 0.5.27: the macro runs on the right edge, and the
client's windows stay away

0.5.26 was announced and then rejected in the client: food and scrolls were still not consumed,
B opened the original backpack beside WarRoom, the red X did not stay closed, the original bank
window was still on screen, and `PurchaseBankTab()` is protected. A green harness was not a live
result. This entry is the follow-up, and every claim below is tied to a diagnostic the player can
read in `/wr diag`.

- `[fix]` **the secure action is armed for both attribute names and both right-button edges.**
  0.5.26 set `type` only and registered `RightButtonUp`; a secure action button runs on the edge
  selected by `useOnKeyDown` (the `ActionButtonUseKeyDown` cvar unless the button says otherwise),
  so the click arrived and the action did not run. The slot now sets `type`/`macrotext` **and**
  `type2`/`macrotext2`, registers `RightButtonDown` **and** `RightButtonUp`, and sets
  `useOnKeyDown = false`. A client that honours the attribute runs the action on release; one
  that ignores it has the down edge registered too. The cvar can choose the edge, never whether
  the macro runs. The left button is still not registered.
- `[fix]` **one `/use` per click, in the form this client resolves.** The item's own link is the
  first form (D78), the exact bag/slot is the fallback, and the probe is the second line — never
  three `/use` lines that would eat three food. If the probe proves the macro ran but the slot did
  not move, the next right click tries the next spelling once (`link` → `slot` → `id`); if the
  probe did not fire, the addon says plainly that the client did not run the macro instead of
  inventing another form.
- `[fix]` **B is a toggle and the red X is a decision.** The client's bag-key globals are saved
  once and restored while its own close functions run, and every close path (`CloseAllBags`,
  `CloseBackpack`, `CloseBag`) is called. `CloseBags` records that the player dismissed the pane,
  so the half-second tick closes a client bag window that appears but never reopens WarRoom behind
  the red X. A client window the close functions cannot put away is covered by WarRoom's own
  curtain instead of being left on screen.
- `[fix]` **the original bank UI is covered, not touched.** Hiding `BankFrame` ends the bank
  session on this client (D49) and fading it taints the Purchase button (D68). The curtain now
  takes the target window's own strata and a level above it, covers the union of the window and
  any child that sticks out (tabs, bag bars), and follows it. It also finds bank/bag windows by
  name instead of assuming one frame. `BankFrame` is never hidden, shown, faded, moved or hooked.
- `[new]` **`bank purchase:` in `/wr diag`.** `PurchaseBankTab()` is protected on this client and
  WarRoom never calls it. `Bank slots…` reveals the client's own bank window; the player's own
  click on its Purchase button and then Yes is the only supported route. If the client blocks its
  own button too, the line says that this client does not allow bank-slot purchases — there is no
  addon route and no forbidden pop-up from us.
- `[new]` **`bag keys:` in `/wr diag`** — how many of the eight bag-key globals are WarRoom's,
  how many client originals are saved, whether the pane was dismissed, and whether a client bag
  window is on screen.
- `[fix]` the bank layout is unchanged: 108 slots (48 carried + 48 bank + the bought empty
  12-slot bank bag), phantom container `-1` stays hidden, and the empty 12-slot bag stays drawn.
- `[tooling]` harness 531/531 + 47/47. The stub now models `useOnKeyDown` against
  `ActionButtonUseKeyDown`, per-button `type2`/`macrotext2`, frame strata/levels, a macro that
  runs but does not consume, `GetChildren` in both its table and multi-return shapes, and a
  `CloseAllBags` that calls `CloseBackpack`/`CloseBag` through the globals.
- `[release]` `release/WarRoom-0.5.27.zip` · sha256 `6dc575d061d983a4c6be636a355bc6b401c50482813cf4e5568de323c7cfe95a`.

---

## 2026-12-03 — v0.7.35 — WarRoom 0.5.26: the right click is our own secure button, and
the client's bank window gets out of the way

The 0.5.25 diag said `the client has not run it yet` with two slot buttons armed. The probe was
in the armed macro, so that sentence has only one meaning: the client never executed the macro at
all. The right click was landing on the client's own item button, whose secure OnClick is the
client's `/use`, and our armed button was never the button clicked.

- `[fix]` **WarRoom's own pane slots are the secure buttons now.** Each slot is a
  `SecureActionButtonTemplate` with `type = "macro"` and `macrotext = "/click
  WarRoomSecureProbe\n/use <link>\n/use <bag> <slot>"`, registered for `RightButtonUp` only.
  The right click the player makes *is* the client's secure action on our button — there is no
  client item button in the path any more.
- `[fix]` **the left button is ours, on mouse-up.** Only the right button is registered, so the
  secure macro cannot fire on pick-up; an insecure `OnMouseUp` does `PickupContainerItem`.
  `SetScript("OnClick")` is still never used on a secure button (it removes the template's own
  secure action).
- `[new]` **the honest verdict.** If the probe does not fire after a click on our secure button,
  `/wr diag` and the chat say `this client does not permit addon-driven item use` — instead of
  another macro form. If the probe fired but the slot did not move, it says the macro ran and its
  `/use` did nothing. The two failures are no longer the same sentence.
- `[new]` **the client's bank UI is hidden while our pane is the bank**: `BankFrame`, the combined
  bag window and the bag frames are hidden and remembered exactly as they were. They are given
  back when our pane closes, when the bank closes, and on `PLAYER_LOGOUT` — never left hidden. The
  `Bank slots…` button is the door back to the client's window for a purchase.
- `[new]` `bank window:` line in `/wr diag`: `hidden while our pane is open · BankFrame, … ·
  restored on close`.
- `[tooling]` harness 497/497 + 47/47; the stub now models the client's secure template as
  executing `type`/`macrotext` (not `type2`), enforces `RegisterForClicks`, runs every line of a
  macro, and can press a plain button by name (`/click`).
- `[release]` `release/WarRoom-0.5.26.zip` · sha256 `9271bfed36a0de288b5557f97e43c710ebfa9a1f2fab0afc56c825ae4e65c05a`.

---

## 2026-11-27 — v0.7.34 — WarRoom 0.5.25: the bank's phantom container, and a macro that
reports itself

Two things the player's own window had been saying all along. The bank stores its items in one
container of 48 slots, plus bank bags that really are bought (12 slots, bought in this session) —
and `-1` answers "32 slots, 32 free" while refusing every deposit. That empty 32 was being drawn at
the top of a filled bank, and the empty 12-slot bag was being skipped because it had nothing in it.

- `[fix]` **a bank container with nothing in it is not drawn.** The client's `-1` claims 32 free
  slots and cannot be deposited into; it appears only when something is really inside it.
  `/wr diag` says `container -1 holds nothing: not drawn` in words.
- `[fix]` **a bank bag the client answers a bag capacity for is drawn even when it is empty** — the
  12-slot bag the player bought was invisible until they moved an item into it, which is the one
  thing an empty bag cannot do for itself. Its free-slot count (12, 14, 18, 20 — never 1, never 48)
  is believed before the "this bag repeats the bank" tests, which misfire on two empty containers.
- `[fix]` **a bank-bag slot echoing the bank's own numbers is not a bag**: `#5 48 slots, 1 free,
  47 items` was being counted as a second 48-slot bank; a bag capacity is never 48.
- `[new]` **the armed macro reports itself.** Its first line is `/click WarRoomSecureProbe`, a
  button of ours: if the client runs the macro at all, that button fires and `/wr diag` says
  `the client ran the armed macro`. That is the difference between a client that ignores secure
  actions and a macro whose `/use` line did nothing — a difference four versions guessed at.
- `[new]` **the armed macro now also carries `/use <bag> <slot>`**, the oldest form in the game, for
  the slot the player clicked.
- `[fix]` **`/wr use` calls no protected API unless asked.** Every mechanism in it pops the client's
  block window on the player's screen; the plain command now reports what it knows and what a right
  click runs, and `/wr use force` is the version that tries the mechanisms (once each).
- `[tooling]` harness 477/477 + 47/47.

---

## 2026-11-27 — v0.7.33 — WarRoom 0.5.24: the secure action was armed into a script we had
replaced

`2 slot buttons armed · /use [Rockscale Cod]` and a right click that did nothing. The armed text was
right, the attributes were accepted, and the action never ran — because of three lines of ours from
0.5.16: `button:SetScript("OnClick", onClick)`.

`SecureActionButtonTemplate` executes its attributes from **its own OnClick script**. Setting our
handler over it removes the only thing that ever runs a secure action. Every armed action this addon
has had — `type2 = "item"` in 0.5.16–0.5.18, `type2 = "macro"` in 0.5.22–0.5.23 — was inert for that
reason, and each of those failures was read as "this client refuses". It does not: it was never
asked.

- `[fix]` **the slot's click is hooked after the client's, never set over it** (`HookScript`), so the
  client performs the armed action first and our handler runs afterwards to look at the result. A
  plain button (no secure template) still gets `SetScript`.
- `[fix]` **`/wr use` stops re-raising a block it has already seen.** The mechanism that made the
  client pop "blocked" is remembered with its action and reported as
  `skipped · the client already blocked UseContainerItem()` instead of popping the window again.
- `[docs]` `/wr diag` says whether the slot buttons are really secure and how the click is attached
  (`secure, our click hooked after the client's secure OnClick`), with the creation error if the
  template is missing.
- `[tooling]` the stub now models the real rule — a secure button whose `OnClick` was replaced runs
  no action — so this can never be undone by accident. Harness 472/472 + 47/47.

---

## 2026-11-27 — v0.7.32 — WarRoom 0.5.23: the client's own macro wording, the window it really
opens, and the bank drawn in the client's order

0.5.22's secure action was armed and silent: `2 slot buttons armed`, a right click, and
`the client's own /use did nothing`. Two things were wrong and neither was the client. The macro
text was `/use item:<id>` — a *modern* macro form; this client's macro engine is older than that
one and does not resolve it. And the stock bag window that kept opening over ours was never
`ContainerFrame1` at all: this client opens a **combined** bag frame, which our hide loop never
touched.

- `[fix]` **the armed macro is the item's own link** — `/use |cff…|Hitem:…|h[Name]|h|r` — which every
  version of the game's macro engine understands, and which is what a player gets when they
  shift-click an item into a macro.
- `[fix]` **the client's combined bag window is hidden with the rest** (`ContainerFrameCombinedBags`,
  `BackpackFrame`, …), and closed with the client's *own* `CloseAllBags`/`CloseBackpack`, as they
  were before we replaced them.
- `[fix]` **the bag key originals are saved once.** Saving them on every takeover saved our own
  wrapper the second time, and "close the client's bags" called straight back into us — which closed
  our own pane the moment it opened.
- `[fix]` **the bank is drawn in the client's order**: the container that holds the items first.
  `BANK 80 slots · 32 + 48` put 32 empty slots at the top of a bank the player's own window draws
  filled from slot 1; it is now `80 slots · 48 + 32`, the same bank in the order it is seen.
- `[fix]` **a mail attachment button is not a bag item button**: `FindClientButton` only accepts
  buttons inside a container or bank window, so `/wr diag` no longer reports
  `client button OpenMailAttachmentButton1`.
- `[docs]` `/wr diag` prints the armed macro text verbatim and any refusal of the attributes.
- `[tooling]` harness 469/469 + 47/47.

---

## 2026-11-27 — v0.7.31 — WarRoom 0.5.22: the right click is the player's, and the bank bag that
was the bags again

0.5.21 said the use was a taint problem and gave the client's bag window back. The player got their
four bag frames back, a pop-up on the first click, and `use: clientbutton did nothing (stack
unchanged)` — because pressing the client's button from *our* code is still our code. The trial had
already said it six ways: `C.Container.UseContainerItem` answers nothing, `UseItemByName` does not
exist on this client, Blizzard's handler raises, and there is no `ContainerFrame1Item1` to press.

- `[fix]` **the right click is a secure `/use item:<id>`, run by the client.** Every bag slot button
  is a secure action button, and its *right* button is armed with the client's own macro text — the
  same text a player types. A hardware click on a secure button is not addon code, so the client
  performs the use itself: no `UseContainerItem` call of ours, and therefore no
  "WarRoom has been blocked from an action only available to the Blizzard UI".
- `[fix]` **the previous secure attempt failed for a reason worth writing down**: 0.5.16–0.5.18 sent
  `type2 = "item"` with `item = "<bag> <slot>"`, and the secure *item* action resolves through
  `UseItemByName` — which this client does not have. The macro engine is the one path it does have.
- `[fix]` **a right click the client ignores is reported as such**, in its own words, and WarRoom
  does not reach for the API behind the player's back: that call is the pop-up.
- `[fix]` **`BANK 80 slots · 32 + 48 in bank bags`**: the 48-item container was the player's own
  bags, unioned, handed out under a bank-bag id. `BankBagRepeatsBags` compares the container against
  all of the player's bags together; a container that is 80%+ of them is not a bank bag.
- `[fix]` **a bank bag is only a bag if the client says one was bought** (`GetBankBagSlotCount`).
  When it says none, the extra slots are the rest of the bank and the caption stops splitting them.
- `[docs]` `/wr diag` prints `bank bag slots bought: N`, each bank-bag container's evidence
  (`repeats your bags`, `mirror`, …), and `N slot buttons armed` on the use line.
- `[tooling]` harness 464/464 + 47/47.

---

## 2026-11-27 — v0.7.30 — WarRoom 0.5.21: the bank bag the window does not draw, and a bag window
the client can keep

Two answers to the same 0.5.20 screenshot. The bank said `BANK 80 slots` beside `main 32 → 32`
and `client window` — the client's own bank window, in the same shot, draws those seven bag
slots **locked**. And the use trial said the same thing six ways: no client button to press, the
namespace call answering nothing, Blizzard's own handler dying. Both came down to WarRoom
believing a number the client invents for something that is not there.

- `[fix]` **`48 in bank bags` for a bank with no bank bags.** For a bank-bag slot the player has
  not bought this client still hands out a texture, an item link, a claimed size and a free-slot
  count, and all of them agree with each other. 0.5.20 believed the link. 0.5.21 believes two
  things instead: **the client's own bank window** (a bag slot with no item button in it is not a
  bag), and, when that window cannot be read yet, **an item in the container** — the one piece of
  evidence an empty slot cannot fake.
- `[new]` **`/wr bags client`** — the client's own bag window is the one that opens, untouched,
  and WarRoom's pane follows it (opens with it, closes with it). No hiding, no `HookScript`, no
  bag key taken over: those are all writes into frames Blizzard owns, and the documented way to
  end up with "TitanBag has been blocked from an action only available to the Blizzard UI" and
  items that stop being usable until `/reload`. With the client's own buttons on screen and
  untampered, right click is the client's own code path. `/wr bags client` again takes the window
  back.
- `[fix]` **`FindClientButton` is used everywhere the client's button is wanted**, so the trial
  and the diag agree about whether this client has one at all.
- `[docs]` **`/wr diag` prints a line per bank-bag slot** — claimed size, free slots, items, link,
  mirror, and `counted`/`skipped` — plus what the client's window draws. A disagreement between
  the pane and the window is now readable in one line instead of inferred.
- `[tooling]` harness 459/459 + 47/47.

---

## 2026-11-27 — v0.7.29 — WarRoom 0.5.20: the client's own button, and a trial that answers

0.5.19's report was precise for once: `use api: C.UseContainerItem · UseItemByName missing`,
`blocked by client: UseContainerItem(), fn()`, and `not used yet · refused: blizzard`. So the
namespace call was made, three shapes of it, and the client answered **nothing at all** — no error, no
pop-up, stack unchanged — while the global call raised a block and Blizzard's handler died on a nil
call. Three ways in, three silences, and no way to tell which silence meant what.

- `[fix]` **`BANK 80 slots` for a measured 32, for real this time.** 0.5.19 printed `pane 80 slots`
  next to `main 32` and that was the clue: the pane was laid out **in the gap between
  `BANKFRAME_OPENED` and `BankFrame:IsShown()` answering true**, and in that gap `RealSlots` fell back
  to the client's own claim (80). A bank *visit* now starts at the event, not at `IsShown`, so the
  first layout already measures. The drawn row count is also part of the bank signature, so a caption
  that ever does fall behind corrects itself within half a second.
- `[fix]` **a fourth way in: the client's own item button.** `ContainerFrame<bag+1>Item<slot>` —
  pressing the button Blizzard made, on the frame Blizzard made it on, instead of guessing an API's
  shape. This is what a bag addon that works on a locked-down client does, and it is tried in the
  click like everything else.
- `[new]` **`/wr use` — the trial that answers "why did my right click do nothing".** One item, every
  way in tried on its own, what each one answered: used it, did nothing, raised this, or made the
  client pop a block. It also reports what `C_Container.UseContainerItem` *returns* (a client that
  refuses quietly often says so in its return values), and it tests the last untested theory —
  **the use with the client's own bag window open**.
- `[new]` **`/wr use openbag`** keeps the client's bag frames on screen instead of hiding them, for
  clients that only accept a use while the bag is open in their own window. Off by default; one
  command to try, and the trial says whether it is what made the difference.
- `[tooling]` harness 449/449 + 47/47.

---

## 2026-11-27 — v0.7.28 — WarRoom 0.5.19: the API first, from the click itself

0.5.18's report settled the argument. The secure slot was armed exactly as Blizzard documents it
(`type2="item"`, `item="0 2"`) and the client performed **nothing** with it: `secure slot did not use
the item`, no error and no pop-up — a secure action on a frame an addon made is not a click this
client acts on. The insecure call that followed was then refused with `this client protects
UseContainerItem()` — and the reason it was refused is the order the cascade ran in.

- `[fix]` **the cascade runs the plain API first, from the click the player made.**
  `C_Container.UseContainerItem → UseContainerItem → UseItemByName → Blizzard's handler`. The click
  is the hardware event the client asks for, and nothing Blizzard owns is touched before the call.
- `[fix]` **the taint is gone, and it was ours.** The handler was helped along by writing into
  `AuctionHouseFrame`, `MerchantFrame`, `ItemButtonUtil`, `C_ItemSocketInfo`, `C_MountJournal`,
  `C_GameRules`, `BankUtil_IsAccountBankDepositRefundable` and the bank window's
  `GetActiveBankType`. An addon that has written into a Blizzard table is tainted, and a tainted
  addon is what `blocked from an action only available to the Blizzard UI` means. All of it is
  deleted: `MuteWindows`, `ShimHandlerDeps`, `HANDLER_DEPS`, `ShimBankType`, the `_G.this` shim.
  The last-resort handler is called as-is, and a client whose handler cannot run is reported in
  words instead of patched around.
- `[fix]` **the slot button carries no secure action**, and `OnClick` is ours on every client: one
  handler (the double `OnClick` + `OnMouseUp` pair that did every action twice is gone).
- `[fix]` **`BANK 80 slots` for a measured 32.** Two causes, both fixed: a bank bag now needs a
  *link* (an item with a name) or contents — a bare texture is what this client hands out for
  bank-bag ids with no bag behind them — and the pane's slot count is part of the bank signature
  the half-second ticker watches, so a caption laid out from the client's first (90-slot) answer
  corrects itself instead of staying wrong for the visit. `/wr diag` now prints `pane N slots` next
  to the measured number so the two can never tell different stories again.
- `[tooling]` harness 436/436 + 47/47; `Harness.removeUseApi` takes the use API away and gives it
  back, so a test cannot strand the client for the tests after it.

---

## 2026-11-27 — v0.7.27 — WarRoom 0.5.18: the client does the use, and never touch the bank window

The player's 0.5.17 log was blunt: `this client protects UseContainerItem()` and
`this client protects fn()` — the client blocks *insecure* use outright, whatever arguments are
passed, so no amount of API shape-fixing could ever work. It also named the bank bug:
`this client protects PurchaseBankTab()` — WarRoom had tainted Blizzard's bank window by fading it,
and a tainted bank window cannot buy slots.

- `[fix]` **the slot button is a secure action button, and the client performs the use.** Armed
  `type2="item"` with `item = "<bag> <slot>"` — the only container-slot form `SecureCmdItemParse`
  understands — because an `item` link or `item:<id>` makes the client look the item up *by name*
  (`UseItemByName`, missing here), which is why 0.5.15's secure button did nothing. No overlay: one
  button per slot, so the left click and the drag stay on it.
- `[fix]` **the secure click is verified, not assumed**: the stack is noted on `OnMouseUp` and checked
  a frame later; if it did not move, the cascade takes the item and says which mechanism it tried.
- `[fix]` **Blizzard's bank window is never touched again** — no alpha, no mouse, no hide, no show, no
  move. That is what tainted it. The cost is that the client's own bank window stays on screen at the
  banker, which is also where the Purchase button lives; the "Bank slots…" row no longer opens it.
- `[fix]` **a bank bag is only real when a bag is really equipped there**: `GetInventoryItemLink` is the
  evidence (`GetInventoryItemTexture` alone answered for empty bank slots), and a container whose
  contents are identical to the bank or to a personal bag is a mirror, not a bank bag.
  `BANK 80 slots` for 32 slots and no bank bag is the bug this closes.
- `[new]` **a view per bag kind, the way Bagnon keeps one per frame**: `/wr bagviews` reports the
  columns, scale and place of `bags`, `bank` and `guild`; `/wr bagviews bank columns 16`,
  `/wr bagviews scale 1.1`, `/wr bagviews reset`. Each kind remembers its own.
- `[tooling]` the stub models a secure slot button the client actually clicks, a client that ignores
  the secure action (`Harness.ignoreSecureItem`), and GetScale. 433 checks.

---

## 2026-11-27 — v0.7.26 — WarRoom 0.5.17: the branch that kills the handler, muted

The player's log named the failure outright:
`use: blizzard refused (.../Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1554: attempt to
call a nil value)`. Line 1554 of the client's own handler is
`AuctionHouseFrame:SetPostItem(itemLocation)` — the auction branch runs **before** the use path, and
on this client `AuctionHouseFrame` exists without that method, so every right click died there.

- `[fix]` **the auction and merchant branches are muted for the length of the handler call** — the two
  windows answer "not open", then are put back exactly as they were. A right click in our pane means
  *use*: never sell, never post.
- `[fix]` **the handler's other modern dependencies are supplied only when missing**:
  `BankUtil_IsAccountBankDepositRefundable`, `ItemButtonUtil`, `C_ItemSocketInfo`,
  `C_MountJournal`, `C_GameRules`, `C_Spell.TargetSpellIsEnchanting`, `MerchantFrame_ResetRefundItem`.
  One nil in that chain stops the item being used; each is restored immediately after the call.
- `[fix]` **the bank type is supplied** when the bank window cannot answer `GetActiveBankType()` —
  the handler reads it on the way to `C_Container.UseContainerItem`.
- `[fix]` **the five-argument use shape**: Blizzard calls
  `UseContainerItem(bagID, slotIndex, unit, bankType, isReagentBankOpen)`. The namespace stage now
  tries the short shape, then the five-argument one, then a variant without a bank type, and checks
  the stack **inside the same click** — a silent no-op moves on to the next shape instead of waiting.
- `[fix]` **a second button shape**: if a plain button is not accepted, the handler is called again on
  a button created from the client's own `ContainerFrameItemButtonTemplate`, which some clients trust
  and a plain `CreateFrame("Button")` is not.
- `[fix]` our own use is no longer reported as somebody else's: counting a use forgets the bag
  baseline, so `using the game itself` stays reserved for uses that really came from another door.
- `[tooling]` the stub models five client failures the player hit or will hit: the auction branch
  (`Harness.auctionBranchBroken`), the bank-type read, missing handler globals, the template-only
  client, and a use API that ignores short calls. 429 checks.

---

## 2026-11-27 — v0.7.25 — WarRoom 0.5.16: the overlay goes, the click comes back

- `[fix]` **the secure overlay is gone** (`WR.secureSlots == false`). Laid over the slot it took the
  *left* click and the drag as well as the right one — 0.5.15 cost the player "cannot move items in
  bag again or consume". The slot button is ours again, with pick-up, drag, drop and a right click
  that walks the cascade `blizzard → global → namespace → byname` and says which one the client took.
- `[fix]` **a use is counted only when the stack moves** — nothing is claimed in chat before that, and
  a mechanism that silently does nothing is dropped and the next one tried, once, in words.
- `[fix]` **bank bags are judged by Bagnon's rule**: `ContainerIDToInventoryID` +
  `GetInventoryItemTexture`. A container the client answers for, with no bag equipped in that bank
  slot, is invented and is not drawn — not in the grid, not in the snapshot, not in the diag count.
  The item scan stays only as the fallback for a client without the texture API.
- `[fix]` `use: secure slot did nothing` / `blizzard refused` chat is gone; an item that leaves the
  bags by another door is reported as `using the game itself`.
- `[tooling]` the stub models the equipped-bag texture (`Harness.bankBagTextures`), so the phantom-bank
  case is a test, not a guess: empty textures → 58, two equipped → 58 + their sizes.

---

## 2026-12-03 — v0.7.24 — WarRoom 0.5.15: the secure button must not be ours to script

- `[fix]` **right click uses items through a script-free secure overlay.** A single insecure script
  on a secure frame taints it, and a tainted secure button silently performs no protected action —
  which is why 0.5.10–0.5.14 always said `secure slot did nothing`. The secure button is now a
  separate `SecureActionButtonTemplate` overlay with no script of ours on it at all, registered for
  right clicks only, armed with `type2="item"` plus the **plain** `item`/`bag`/`slot` attributes.
- `[fix]` **the secure use is read from the bags**: a stack that goes down while none of our
  mechanisms is running is reported as `using secure item` in `/wr diag`.
- `[fix]` **bank bags have to prove they exist.** Pinning 58 drew 116 slots because the client
  answered for bank-bag containers that hold nothing; a bank bag is drawn only when it holds an item.
- `[tooling]` the stub models a script-free secure "item" button that uses the copy it is armed with.

---

## 2026-12-03 — v0.7.23 — WarRoom 0.5.14: use an item the way Bagnon does

The player said it plainly — *"Check bagnon config files. They made it work so you can too"* — and
Bagnon's vanilla source is the answer: it calls `ContainerFrameItemButton_OnClick`, Blizzard's own
bag-slot click handler, instead of guessing at a use API.

- `[fix]` **right click now goes through the client's own handler.** A hidden parent frame per bag
  (`SetID(bag)`) plus a hidden button per slot (`SetID(slot)`), and the handler is called with `this`
  pointing at it (both call shapes tried). Whatever the client does for a right click in the default
  bag window — use, equip, drink — happens, because it is the client's own code.
- `[fix]` **it is synchronous**: the slot is checked immediately, and an inert handler falls through
  to the secure button and the API cascade in the same click.
- `[fix]` **`macrotext` is set alongside `macrotext2`**: FrameXML reads `type` per mouse button but
  `macrotext` unmodified, so a right-click macro armed with only `macrotext2` had no text to run.
- `[fix]` **the bank is not always container -1**: the diag showed `32 free + 0 items` while the bank
  window was full, so the containers `-1/-3/-5/-6/-2` are probed and the one holding items is used.
- `[diag]` `bank probe: -1 32/0 · -3 58/23 → using -3`.

---

## 2026-12-03 — v0.7.22 — WarRoom 0.5.13: the bank cannot be smaller than its last item

Three numbers from one bank in one session: `90` when the window opened, `32` a moment later, and 58
in the player's own bank window. The client does not answer honestly, so the size is inferred.

- `[fix]` **the last occupied slot is evidence.** A bank that claims 32 while holding an item in slot
  58 is drawn 58 wide; the scan reaches past the claim (up to 200 slots) to find it.
- `[fix]` **free slots + readable items stays the size**, capped by the largest claim any source
  made — and never below the last item.
- `[fix]` **the grid follows the bank**: the ticker re-measures while the window is open, so a bank
  that fills in after opening is no longer frozen at the size it had when empty.
- `[new]` **`/wr bankslots 58` pins the size** for clients that lie about everything, per character;
  `/wr bankslots auto` hands it back to the inference. The pane, the snapshot and the diag all obey it.
- `[diag]` `bank size:` line explains the number: `32 free + 20 items · last item in 58 · honest 58`.

---

## 2026-12-03 — v0.7.21 — WarRoom 0.5.12: the smallest answer is the container

The pane caption said `BANK 90 slots` while the diag said `main 32→32`: one source, trusted once.

- `[fix]` **every slot source is asked, every time.** `C_Container.GetContainerNumSlots` answered the
  maximum the client supports (90) and, being asked first, was never compared with the classic
  global that reports what was bought (58). The bank now takes the **smaller** positive answer, so
  the grid is 58 cells and the caption reads `BANK 58 slots`.
- `[fix]` **a source that under-reports cannot cut an occupied bank in half**: when free slots are
  available, `free + readable items` is the size, capped by the largest answer any source gave.
- `[fix]` **no free-slot answer never means the maximum**: measured sizes are remembered, and the
  fallback is the smallest claim, not the largest.
- `[diag]` `bank slots:` prints the disagreement: `main 90→58 · sources C 90 · global 58 → 58 · 40 free`.

---

## 2026-12-03 — v0.7.20 — WarRoom 0.5.11: the use is a macro

Second screenshot round on the same click: `secure slot did nothing (stack unchanged)` — the API
behind the secure attribute is missing on this client.

- `[fix]` **right click uses items through a macro.** `type2="item"` is implemented by FrameXML on
  top of `UseContainerItem`/`UseItemByName`, and this client has neither, so the secure attribute
  could not do anything. The slot is armed with `type2="macro"` +
  `macrotext2="/use <item name>"` (fallbacks: `/use item:<id>`, `/use <bag> <slot>`): the client runs
  the command itself, from a hardware click, exactly as if the player typed it.
- `[fix]` **one click, one item** — the addon calls nothing behind the macro; the stack check on the
  next tick decides whether the cascade is needed at all.
- `[fix]` **a closed bank is not re-measured.** Free slots for a container the client no longer
  tracks are nonsense (32 for a bank of 58); the size measured at the bank is remembered and used by
  the snapshot, the closed pane and the diag.
- `[diag]` `bank slots:` says `measured at the bank` when the number came from there.

---

## 2026-12-03 — v0.7.19 — WarRoom 0.5.10: the button you click is the secure button

Four screenshots, and a chat log that told us exactly where using an item died.

- `[fix]` **right click uses items again — on the button itself.** A `:Click()` on a hidden secure
  button is not a hardware event, so the client ignored it (`secure refused (no item)`). Every slot
  button is now a `SecureActionButtonTemplate` and a filled personal slot is armed with
  `type2/item2/bag2/slot2`, so the client performs the use from the player's real click. The
  template's own `OnClick` is hooked rather than replaced, and the result is checked on the next
  tick before the cascade takes over.
- `[fix]` **the bank stops inventing slots.** `GetContainerNumSlots` reported 90 where the player
  owns 58, so half the bank grid answered *That item doesn't go in that container*. Free slots plus
  the readable items is the honest total; the pane and the saved snapshot both use it.
- `[fix]` **closing the bags at the bank closes the bank.** No more "the original bank UI opens upon
  close": the frame's alpha is restored and the frame hidden, and `OnHide` covers X and Escape.
- `[fix]` **Shift prices are measured even when the client will not measure.** The ruler font string
  was hidden and measured zero, so nothing wrapped and the text hung outside the box until the next
  hover. It is shown (transparent, off-screen) with an estimate fallback.
- `[diag]` `tooltip:` (ruler width, box width, wrapped lines), `bank slots:` (`main 90→58 · 40 free
  · …`), and `use item:` now names the secure *slot* buttons.
- `[tooling]` the stub models `GetContainerNumFreeSlots`, a client that claims more slots than it
  grants, hooks after scripts, and a FontString that measures zero while hidden.

---

## 2026-12-03 — v0.7.18 — WarRoom 0.5.9: a bank that stays open, four ways to drink a potion

Five screenshots, four complaints, and one pattern: the addon was guessing at state the client
already knows.

- `[fix]` **the bank frame is never hidden.** Hiding `BankFrame` ends the bank session on this
  client, so the pane showed a container that was already closed (`BANK · 32 slots`, empty) and
  `/wr bank` had silently become a snapshot. It is now left shown and invisible (alpha 0, mouse
  off): one window on screen, a live session underneath.
- `[fix]` **the bank state is read, not remembered.** `BankFrame:IsShown()` decides whether the pane
  is the live bank; a stuck `bankOpen` flag could no longer pretend a closed bank was open.
- `[fix]` **the bank fills itself in.** `BANKFRAME_OPENED` arrives before the items do, so the first
  draw was empty. A half-second ticker re-reads the bank while it is open (and on the bank's own
  update events) and redraws when the answer changes.
- `[fix]` **right click uses items again — by whichever of four mechanisms this client accepts.**
  `secure` (SecureActionButtonTemplate), `global` (`_G.UseContainerItem`), `namespace`
  (`C_Container`) and `byname` (`UseItemByName`) are tried in order; a use is only believed when
  the stack really goes down, and a mechanism that stays silent is dropped for the session instead
  of being retried behind a pop-up.
- `[fix]` **Shift prices stay inside the tooltip.** Our lines are wrapped to the width the box
  already has (measured with our own font string in the tooltip's font), so nothing is written
  outside the border — the box no longer has to grow at all.
- `[fix]` **the Rebuild button is gone**, since it did nothing visible; Reload is the button, and the
  Bags button moved into its place. `/wr rebuild` remains as a repair path.
- `[diag]` `/wr diag` now prints `use item:` (mechanism, count, refusals), `use api:` (which of the
  four exists here), `bank:` (`open · N items readable in M slots`, else the snapshot's age).
- `[fix]` **our window or the client's, never neither**: closing our bags while the bank is open hands
  the client's own bank window back (visible again), and the ticker leaves it alone while our window
  is closed.
- `[docs]` `/wr bank` now says which of the three things is on screen: the live bank, the snapshot
  and its age, or nothing yet with the one click that opens a bank.

---

## 2026-12-03 — v0.7.17 — WarRoom 0.5.8: items that can be drunk, a banker that opens the bank

Three reports. The first two were the same discovery made twice: this initiative client protects
more than it documents.

- `[fix]` **right click drinks and eats again.** `UseContainerItem` is protected here: calling it put
  *"WarRoom has been blocked from an action only available to the Blizzard UI"* on screen and the
  potion was never drunk. The use now goes through a hidden 1×1 `SecureActionButtonTemplate`
  (`type="item"`, plus `bag`/`slot` so it is the exact copy the player pointed at), clicked from
  inside the player's own right click. The raw call survives only as a fallback for clients with no
  secure template, and never again after a refusal.
- `[fix]` **the banker opens the bank again.** Gossip selection is protected on modern clients — it
  needs a hardware event, which an add-on answering `GOSSIP_SHOW` is not. WarRoom now auto-picks
  only where the client allows it (the classic shape), and on a modern client names the option to
  click; the player's click is the hardware event, and our bank window takes the screen the moment
  `BANKFRAME_OPENED` fires. If the client ever refuses, the refusal is remembered in
  `WarRoomDB.gossipBlocked` and the pop-up never returns.
- `[fix]` **a bank slot is never drunk.** Right clicking a bank slot now withdraws it (the same
  pick-up a left click uses) instead of trying to consume a banked potion.
- `[fix]` **a blocked action is data, not a mystery.** `ADDON_ACTION_BLOCKED`/`ADDON_ACTION_FORBIDDEN`
  are recorded (action name), printed once in words, and listed in `/wr diag` — so the pop-up stops
  repeating and the next report names itself.
- `[diag]` **`/wr diag` grew the three lines every bag report needs**: `use item:` (secure click, and
  how many times it was used), `banker gossip:` (auto-picked · player click · blocked), `bank:`
  (open · closed with snapshot age · no snapshot yet), and `blocked by client:` (nothing, or the
  names the client refused).
- `[tooling]` the stub grew a secure button (`Click()` records what would be consumed, with bag and
  slot), `InCombatLockdown`, and `Harness:FireBlocked`. The gossip tests now assert both shapes: a
  modern window is *not touched* and the player is told the option, a classic window is picked, and a
  refusal is recorded once and never repeated.

---

## 2026-12-03 — v0.7.16 — WarRoom 0.5.7: the bags move again, tooltips that stay in their box

Five reports and five screenshots. The chat log said it plainly: `WarRoom: this client has no
PickupContainerItem` on every click — the bags could *read* items and not *touch* them.

- `[fix]` **moving and using items works.** `PickupContainerItem`/`UseContainerItem` are not globals on
  this client; they live in `C_Container`. All container actions now go through
  `WR.ContainerAction`, which asks the namespace first and the globals second, and reports a real
  refusal in words. `/wr diag` prints which form each action resolved to.
- `[fix]` **the tooltip box follows its text.** A tooltip keeps its width and its background from the
  moment Blizzard drew it, so lines added on Shift were written outside the border until the next
  hover. The box is now re-laid out (`GameTooltip_CalculatePadding`, or a hide/show) the moment the
  lines change — pressing Shift is enough.
- `[fix]` **no more screen-wide tooltips.** The fitter walked all 40 text regions, so the *previous*
  long item decided the width: a fish tooltip came out as wide as the display. It now measures only
  `NumLines()` (capped at 460 px), and the duplicate item-name line is gone.
- `[fix]` **the bag icons under the money are gone** (asked twice): the footer is money on the left,
  free slots on the right, 16 pt, in a 62 px band.
- `[fix]` **`/wr bank` shows the snapshot's icons.** The snapshot now saves each item's icon with its
  link; a bank item the client has no texture for used to draw as an empty square.
- `[new]` **the shopping chips are drawn straight on the panel** (frame level +6, with a dark strip and
  SHOW/TYPE captions) instead of inside an invisible parent, and **`/wr shop <rare|epic|helm|all>`**
  does the same from chat — the fallback if a chip is ever not on screen.
- `[fix]` **starter gear is ignored from level 15**, and **shields / off-hand frills are no longer
  offered to a dual wielder** (they are class `Armor` with subclass `Shields`, which slipped past the
  armour-tier rule).
- `[fix]` **the banker opens the bank on a modern gossip window too** (`C_GossipInfo.GetOptions` /
  `SelectOption`, `GossipOptionButton`), and when no option matches the gossip it is written to
  `/wr diag` so the next report says what the NPC actually offered.
- `[tooling]` the stub models a modern client: no global container actions (only `C_Container`), modern
  gossip, stale tooltip line regions, `NumLines`. Harness 314 → **333 checks**.

## 2026-12-03 — v0.7.15 — WarRoom 0.5.6: shopping filters by quality and by equipment type

Request: *"shopping recommendation should have their own button where the person can select from
filter menus like All / Common / White / Uncommon / Rare / Epic … if i click on Rare it shows only rare
items i can buy sorted by price … and categories to separate different type of equipments."*

- `[new]` **two chip rows on the Shopping tab**: quality (*All · Common · Uncommon · Rare · Epic*) and
  category (*All · Armor · Weapon · Helm · Shoulder · Chest · Hands · Waist · Legs · Feet · Wrist ·
  Back · Neck · Ring · Trinket · Off-hand*). Click a chip to filter, click it again (or **All**) to
  clear; the two stack, and the active chip is lit.
- `[new]` **filters sort by price.** A filtered list is a shopping list — cheapest first. With no filter
  the list returns to the old ranking, item level gained per copper.
- `[new]` **the header names the filter** (`2 matching upgrades · Rare`), each chip's tooltip says how
  many items it would leave, and an empty result says "No Rare upgrade" instead of showing nothing.
- `[fix]` **trinkets, rings, necks and cloaks are no longer filtered out as wrong armour.** They are
  class `Armor` like a chest piece, so the armour-tier check rejected them for everyone; the tier now
  only applies to the body slots (head, shoulder, chest, waist, legs, feet, wrist, hands).
- `[fix]` chips are measured from the panel's width (2 rows at 740 px, 3 at the 520 px minimum) and the
  list is placed under them, so a resize never leaves the strip on top of the first row.
- `[data]` filters are saved in `WarRoomDB.shopFilters`; candidates stay cached per scan + level.
- `[tooling]` harness 297 → **314 checks** (chips exist and are on screen only on Shopping, no overlap
  or overflow, Rare → only rare items, price-sorted, trinket chip, chip toggles off, All clears,
  tooltip counts, trinket reachable at all), `run_harness.py` 47/47.
- `[docs]` decision **D43** plus the filter table in `docs/AUCTION.md`.

## 2026-12-03 — v0.7.14 — WarRoom 0.5.5: mail is a level-1 tier

Correction: *"You can use Mail from level 1. Plate is what comes at level 40."*

- `[fix]` **mail is no longer treated as a gated tier.** The gear profile carried a `MAIL_LEVEL = 40`
  constant (its clamp was dead code, so nothing was mis-sold, but the rule was wrong and would have
  bitten the next time it was touched). It is gone: warriors, paladins, hunters and shaman wear mail
  from level 1, and **plate at 40 is the only armour tier this game gates by level**.
- `[tooling]` harness 293 → **297 checks**: level 3 warrior → mail, 39 → mail, 40 → plate, hunter at 10
  → mail.
- `[docs]` decision **D42** records the rule so it is never re-derived wrongly.

## 2026-12-03 — v0.7.13 — WarRoom 0.5.4: prices that stay in the box, bags that answer, a character scan

Seven screenshots and one request: the hover prices fell off the tooltip, drag and right-click in the
new bag window still did nothing, right-clicking a banker no longer opened a bank, the bank snapshot's
items explained nothing on hover, the money and free-slot numbers were too small and too low, the
upgrade list needed real icons and a comparison, and the addon should be able to read whoever is
playing.

- `[fix]` **the tooltip grows instead of clipping.** A vanilla tooltip measures its width when Blizzard
  draws it; every price line we add afterwards was drawn outside the border. `WR:FitTooltip` measures
  the longest line after we add ours and widens the box to hold it, and `WR:UnfitTooltip` puts the
  client's own width back before the next item — so the box is snug again on the next hover.
- `[fix]` **the bags answer the mouse.** Drag and click no longer both pick the same stack up (the
  drag marks the slot and the click that follows it is ignored), the slots sit at a higher frame level
  than the window, and every client call goes through `BagCall`, which reports a refusal in chat
  instead of failing silently.
- `[fix]` **right-clicking a banker opens the bank.** The gossip option is chosen for you on
  `GOSSIP_SHOW` (bank keywords only, so no other NPC is touched), and `BANKFRAME_OPENED` now opens our
  window instead of Blizzard's.
- `[fix]` **a bank snapshot explains itself**: hovering a saved bank item shows that item's own
  tooltip (it used to ask the client about an empty bank slot and show nothing), plus its stack size
  and a line saying it is a snapshot. A filtered-out slot no longer keeps the previous item's link.
- `[fix]` **money and free space are 16pt, outlined, on their own band** above the bag bar, with the
  footer grown to fit them.
- `[new]` **Scan me** in the panel header (and `/wr scanchar`): reads name, class, level, spec and every
  worn slot, caches the gear profile, and re-renders the panel for that character.
- `[new]` upgrade rows carry their **real item icon** and open the item's **own tooltip on hover**, with
  the comparison repeated underneath (`+10 item level · worn: Old Helm · iLvl 20`); texture ids are
  accepted as numbers as well as paths.
- `[docs]` decisions **D39–D41**: a hover that does not fit is our bug; the bags own the mouse
  and the client is only asked; the addon reads the character, not the other way round.
- `[tooling]` stub models tooltip width/line regions, gossip options and `UnitClass`; harness 274 →
  **293 checks** (tooltip fits and grows, banker gossip picked, our bank on `BANKFRAME_OPENED`,
  snapshot hover, scan me, row hover + icons), `run_harness.py` still 47/47.

## 2026-12-03 — v0.7.12 — WarRoom 0.5.3: Rebuild survives a client that refuses the anchor

Report: pressing **Rebuild** gave `shell: UI.lua:833: Action[SetPoint] failed because[SetPoint would
result in anchor family connection]` and left no panel, so the player had to use Reload instead.

- `[fix]` **the panel anchors to `UIParent` by name**, never implicitly through its parent, and its
  anchors are cleared first — an implicit anchor is what the client was refusing.
- `[fix]` **Rebuild now heals itself**: if a stage still fails on the existing frame, the frame is
  thrown away (`DiscardFrame`: hide, detach, forget) and a brand-new one is built in its place, with
  the position saved first. A rebuild can no longer leave the player with nothing.
- `[fix]` **the dumping ground cannot drift into the panel's family**: if `WarRoomDump` has a parent
  other than `UIParent` it is re-parented before use.
- `[fix]` the failure is reported once, in words: "rebuilding from scratch (the client would not
  re-anchor the old frame)", and `/wr diag` records that it happened.
- `[tooling]` stub can mark a frame as un-anchorable (`frame.broken`); harness 262 → **269 checks**
  (refused anchor → fresh panel, old frame hidden, one panel on screen, explanation printed,
  anchors named).

## 2026-12-03 — v0.7.11 — WarRoom 0.5.2: the bags actually replace Blizzard's, and the bank remembers

Six reports and four screenshots, all about the bag window: Blizzard's own bag frames still appeared,
drag and drop did nothing, Shift did not take effect until you re-hovered, and the bank showed two
windows at once. Plus a new request: keep a **snapshot of the bank** so it can be read while out
farming.

- `[fix]` **Blizzard's bag windows are gone for good.** `ToggleBag`, `OpenBag`, `CloseBag` join the
  takeover (the bag-slot buttons call those, not `ToggleBackpack`), and every `ContainerFrame1..13`
  now has an `OnShow` hook that hides it and opens ours — overriding the key functions alone was not
  enough.
- `[fix]` **The bank is ours too**: `BankFrame:OnShow` is hijacked the same way, and the live bank
  pane opens in place of it. A `Bank slots…` button opens Blizzard's window purely for purchases and
  closes again.
- `[fix]` **Drag and drop works**: slots register for clicks and dragging; dragging out picks the
  stack up, dropping on a slot moves it, empty slots accept drops.
- `[fix]` **Shift works on the tooltip you are already looking at**: the `Set*Item` setters are
  wrapped so we remember what is on show, and a watcher redraws that tooltip the moment Shift changes.
- `[fix]` **The slot numbers are gone** (the 1–9 labels on the first row).
- `[new]` **Bank snapshot**: the bank's contents are saved whenever it is open, and `/wr bank` outside
  a bank opens the saved copy — labelled `BANK SNAPSHOT`, with its age, read-only.
- `[tooling]` stub grew frame hooks, Blizzard's bank window, bag-slot functions and a clearing
  tooltip; harness 248 → **262 checks**.

## 2026-12-02 — v0.7.10 — WarRoom 0.5.1: the price is the point (tooltip values actually render)

Report with two screenshots: `Vendor` and `Auction` appeared in the tooltip with **nothing after
them**, and "it's not fetching the scanned price info". The scan was fine — the price was being drawn
in a column the client threw away.

- `[fix]` **the tooltip no longer uses `AddDoubleLine`**. On this client the right-hand column is
  clipped to the width Blizzard gave the tooltip before we appended, so every value vanished. Each
  price is now a single coloured line (`Vendor 1s 25c`, `Auction 3s 99c`) that cannot be dropped.
- `[fix]` **the auction line always says something**: `3s 99c  7 on the AH · 5m ago`, or
  `no price yet  /wr scan · /wr ah import` — never a bare label.
- `[new]` **price source priority**: `manual > scan > import`. An Auctionator import that arrives at
  login can no longer overwrite a fresher scan (this was silently undoing scans).
- `[new]` **Auctionator's database is imported at login** when it exists on the client, instead of
  waiting for `/wr ah import`.
- `[new]` **`/wr price <itemID | link>`** prints exactly what we know: price, source, how many are
  listed, how old the scan is, vendor price, and how many are in the bags.
- `[tooling]` harness 238 → **248 checks** (values rendered as single lines, listings + age suffix,
  "no price yet", source priority in both directions, `/wr price`).

## 2026-12-02 — v0.7.9 — WarRoom 0.5.0: Bags, the Bagnon replacement

The player uploaded Bagnon and asked for the same behaviour. Bagnon is **All Rights Reserved**
(`## X-License: All Rights Reserved` in all five of its .toc files), so not one line of it is in
our zip: this is a clean-room implementation of what it does (D35), which is also what keeps WarRoom
a single addon the player can run with everything else disabled.

- `[new]` **`Bags.lua` — one window for the whole inventory.** Backpack + all four bags in a single
  12-column grid; the **bank pane** (bank slots and bank bags) appears underneath while the bank is
  open.
- `[new]` **It replaces the Blizzard bag frames**: `ToggleBackpack`, `OpenBackpack`, `CloseBackpack`,
  `OpenAllBags` and `CloseAllBags` are taken over, `ContainerFrame1..13` are hidden while the window is
  up, Escape closes it, and the position is saved (`WarRoomDB.bagsPosition`).
- `[new]` **Slot detail**: stack counts, quality-tinted backgrounds, junk desaturated, hover tooltip
  through `SetBagItem` so the Vendor/Auction lines from `Tooltip.lua` come along; left click picks up,
  right click uses.
- `[new]` **Search box** dims every slot that does not match; **money** and **free slots** are printed
  on the frame; the **bag bar** shows which bags are equipped.
- `[new]` `/wr bags` · `/wr bank`, and a **Bags** button in the panel header next to Reload/Rebuild.
- `[tooling]` stub grew container/pickup/money/Blizzard-window API; harness 211 → **238 checks**
  (open/close, Blizzard frames hidden, slot layout, counts, icons, junk greying, money, click
  actions, search dimming, B-key takeover, bank pane, saved position, both entry points).

## 2026-12-02 — v0.7.8 — WarRoom 0.4.8: names in front of the icons, and room to breathe

Report with two screenshots: "Texts behind the icons, also spacing is bad" — the name box was painted
by the panel (frame level 0) while the icons sat at +4, so every icon covered its own name.

- `[fix]` **the name box is now frame level +8**: in front of the icons, in front of the panel
  background. Nothing can paint over the text again.
- `[fix]` **the box sits above its icon with a 2 px gap**, not 10 px inside it, so the icon's face is
  never covered by its own name.
- `[fix]` **the strip spaces itself from the panel height**: step = (height − 48 − 40 − 10) / (n − 1),
  clamped to 46…64 px. A tall panel gets a 24 px gap between icons (was 6), a short one tightens
  instead of spilling past the bottom border — and the box slides down onto the icon's top edge rather
  than landing on the icon above it. Resizing re-spaces the strip.
- `[tooling]` harness 205 → **211 checks** (z-order, gap above the icon, even spacing, tight-panel
  behaviour).

## 2026-12-02 — v0.7.7 — WarRoom 0.4.7: one name per icon

The name was drawn twice — once in the box on the icon, once in the tooltip that the tab button
popped on hover, because the tooltip was showing `tab.label` (the same word) in the same border
texture. Report: "name appeared twice again, both inside the box."

- `[fix]` **tab hover no longer opens a tooltip**. The icon brightens and the name box moves to the
  hovered tab; nothing else duplicates the word. Leaving restores the active tab's name.
- `[fix]` **stale name boxes are killed on every build**: `Build` hides any leftover
  `WarRoomTabLabel*` frame first, so a half-failed rebuild can never leave two boxes on screen.
- `[tooling]` harness 201 -> **205 checks** (no tooltip copy of the name, exactly one name-box frame
  after hovering and after a rebuild).

## 2026-12-02 — v0.7.6 — WarRoom 0.4.6: Auctionator tooltips and a Shopping tab

Seventh report: the tab name should sit on top of its icon, tooltips should show vendor **and**
auction prices (with stack totals on Shift, like Auctionator), and a Shopping tab that turns the scan
into "what should I buy for this level".

- `[new]` **`Tooltip.lua`** — every item tooltip gets two Auctionator-style lines: `Vendor` (unit sell
  price) and `Auction` (our price book). Holding **Shift** swaps them for whole-stack totals
  (`Vendor x5 6s 25c`, `Auction x5 17s 25c`) using the count of that item across all bags. Hooking is
  `GameTooltip:HookScript("OnTooltipSetItem")`, with a wrapper fallback for clients without HookScript.
- `[new]` **Shopping tab** (`Auction.lua:ShoppingRows`) — from the scan, gear a level-27 warrior can
  wear within **±2 levels**, that beats the equipped item in its slot, ranked by **item level per
  copper**. Rows read `Bloodspattered Mail Helm L26 / 20s · +10 item level (yours: 20) · req 26`.
  On by default next to Auction; click a row to echo the item link into chat and search for it.
- `[fix]` **item names**: `ItemInfo` falls back to `C_Item.GetItemInfo`/`GetItemInfoInstant`, so
  scanned items show real names instead of `item:7422` on clients that hide the global.
- `[ui]` **tab names sit on top of their icons**, centred, on a 55%-transparent black box with a gold
  edge — the sketch layout, and it frees the panel's left column.
- `[tooling]` harness 189 -> **201 checks** (tooltip lines, Shift totals, shopping filters and ranking,
  label placement + transparency).

## 2026-12-02 — v0.7.5 — WarRoom 0.4.5: reload the UI (or just the panel) without the AddOns menu

Reported: applying a new build meant Menu → AddOns → deselect → reload → reselect → reload.

- `[new]` **`/wr reload`** (and `/wr reloadui`) calls `ReloadUI()` — the same as `/reload`, one command,
  and it works from the panel.
- `[new]` **Reload and Rebuild buttons** in the panel header. *Reload* re-reads every addon from disk
  (what you need after dropping in a new zip); *Rebuild* recreates just the War Room window in place,
  no UI reload.
- `[new]` **`/wr rebuild`** (alias `/wr refresh`) — parks the panel's children on a hidden frame and
  builds a fresh set on the same top-level frame, so the position and size survive and there is never
  a second `WarRoomFrame`. `UISpecialFrames` is registered once, not again per rebuild.
- `[tooling]` harness 179 -> **189 checks** (reload button + command, rebuild keeps one frame, keeps
  position, stays open, rows/tabs still react afterwards).

## 2026-12-02 — v0.7.4 — WarRoom 0.4.4: resizable panel, sane tab box, buttons the labels fit in

Sixth report: the tab-name box was a fixed 120 px block, the auction War Room tab still looked wrong,
button labels sat below their button art, the panel was still narrower than the auction window, and
long pages had no obvious scrolling.

- `[new]` **the panel is resizable**: drag the bottom-right corner (chat-frame grabber) or `/wr size
  <width> <height>`; the size is saved in `WarRoomDB.size`, `/wr size reset` clears it. `Layout()`
  re-flows the list, rows, scroll bar, action bar and status line on every resize or build.
- `[new]` **the panel matches the auction window's width** the first time the AH is opened
  (`MatchAuctionWidth`), unless the player has already dragged a size. Default is now **740×700**.
- `[fix]` **button labels inside their buttons**: `UI-Panel-Button-Up` is a 256×64 sheet — stretched
  without texcoords its face is drawn above the centre, so every label looked like it had fallen out.
  Buttons now crop with `SetTexCoord(0, 0.625, 0, 0.6875)` and centre the label at `0, -1`.
- `[fix]` **the auction War Room tab**: copies the neighbour's textures *and* measures its own label
  (`GetStringWidth`) so the tab is `label + 26` wide (at least the neighbour's width), with the label
  re-centred and clipped inside. Our fallback art gets the same texcoord crop.
- `[fix]` **the tab-name box hugs its text** — width = text width + 18 instead of a fixed 120.
- `[fix]` **the enabled tabs stack from the top** — with only Auction on it sits directly under the
  header (it used to be placed by its index, six slots down).
- `[ui]` text up again: header 20 px, row title 16 px, row detail 14 px, buttons 15 px, status/hint
  13 px, tab-name box 15 px.
- `[tooling]` harness 167 -> **179 checks** (resize + re-flow, size reset, AH width match, button
  texcoords and label centring, tab box sizing, top-of-strip placement).

## 2026-12-02 — v0.7.3 — WarRoom 0.4.3: a wide panel, tabs outside the border, real auction tab

Fifth live report: the War Room tab in the auction window was too small with text spilling out, the
icon tabs sat inside the panel, the panel was narrow with small text, and long pages could not be
scrolled.

- `[fix]` **auction War Room tab now matches the auction tabs** — it copies the neighbouring tab's
  normal/pushed/highlight textures, its height, and its label font (`GetFontString():GetFont()`), at
  `max(tab width, 96)`. Our panel-button skin was the thing that looked bolted on.
- `[ui]` **tabs moved outside the panel border** (left edge, `TOPLEFT` `-22`), character-pane style,
  with the tab's name in a **black box** beside the icon; the inside icon strip and the stray floating
  label are gone (one presentation, not two).
- `[new]` **tabs can be switched on and off**: `WarRoomDB.tabs`, `/wr tabs` (list), `/wr tabs <name>
  on|off`, `/wr tabs all`, `/wr tabs reset`. Default is **auction only** while the addon is built one
  tab at a time; the others are one command away and `/wr diag` lists what is on.
- `[ui]` **panel 680×640** (was 470×610) with 18 px header, 14/13 px rows, 14 px buttons, 12 px
  status — and row text starts at the same left edge on every line.
- `[new]` **scroll bar** (`UIPanelScrollBarTemplate`) beside the list, wired to the mouse wheel, with
  the range set from the row count; long pages are reachable without guessing.
- `[fix]` **"Item:8827" rows** — bag items whose `GetItemInfo` is not cached yet take their name from
  the item link (`|Hitem:...|h[Name]|h`), so the sell sheet reads like the item names.
- `[tooling]` harness 148 -> **167 checks** (tab style copy, tab toggles, black-box label, panel size,
  font sizes, wheel + scroll bar, link-derived names).

## 2026-12-02 — v0.7.2 — WarRoom 0.4.2: readable panel, side icon tabs, bag sync fixed

Reported from the live client (four screenshots): button labels falling out of their buttons,
text too small/dim to read, the auction "WarRoom" tab overlapping the auction tabs, every click
opening another unclosable panel, and "no items found in bags" on a character with full bags.

- `[fix]` **bag sync found nothing** — the shim only read `C_Container`'s `itemLink`, but the client
  (like retail) calls it **`hyperlink`**; and on the classic shape the link only comes from
  `GetContainerItemLink`. `ContainerItem` now reads `hyperlink` → `itemLink` → `GetContainerItemLink`,
  fills stack/quality from `GetContainerItemInfo`, falls back to `GetContainerItemID`, and still
  accepts a slot with no link at all. `ContainerSlots` falls back to the global API.
- `[fix]` **stale empty bag scan** — `BagItems` served a cached scan forever, so one empty read meant
  "No items found in bags" for the session. It rescans every time (≈120 slots) and `BAG_UPDATE`
  clears the cache. The empty state now says what was read: *scanned 6 bags · 84 slots · 0 items*.
- `[fix]` **stacked, unclosable panels** — `Show()` rebuilt the frame on every call and the old one
  stayed on screen. The panel is now a singleton (`Build` reuses it, `buildStage = "reuse"`), and
  `ShowTab` toggles: the same tab closes the panel, another tab switches to it.
- `[fix]` **auction WarRoom tab** — no longer a floating button over the tab strip: it scans the
  auction frame's own tabs and sits **to the right of the last one**, matching its height, and falls
  back to below/inside the window if no tab strip is found.
- `[new]` **side icon tabs** — the top text row is gone. Six icon buttons run down the right edge
  (character-pane style), dimmed except the active one, with the tab's name floating next to it on
  hover.
- `[ui]` **readability** — solid panel background (alpha 1), alternating dark row bands, `OUTLINE`
  fonts at 16/13/12/11 px, brighter grey, buttons widened to 82×24 with clipped, non-wrapping labels.
- `[tooling]` harness 131 -> **148 checks** (classic + modern container shapes, rescan after loot,
  singleton panel, tab toggle, icon tabs, floating names, AH tab next to the auction tabs).

## 2026-12-02 — v0.7.1 — WarRoom 0.4.1: font crash, movable panel, minimap icon off the map

- `[fix]` **`WarRoomHeader:SetText(): Font not set`** — the real cause of "nothing opens". Every
  fontstring was created as `CreateFontString(name, "OVERLAY")` with **no template**, and this client
  leaves such a string font-less, so the `header` build stage died. New `FontString()` helper in
  `UI.lua` creates with a template, then falls back to template-less + `SetFontObject` + `SetFont`.
  All seven panel fontstrings and the AH-button label go through it. The stub now models the failure
  (a fontstring with no font raises on `SetText`), so it cannot come back quietly.
- `[new]` **panel is draggable anywhere**: `OnDragStop` saves `WarRoomDB.position {point, relPoint, x, y}`,
  `Build` restores it, `/wr resetpos` returns it to the middle of the screen.
- `[fix]` **minimap icon no longer sits on the map**: the ring radius is `Minimap:GetWidth()/2 + 16`,
  i.e. outside the border, instead of a fixed 80.
- `[new]` **minimap icon drags freely anywhere on screen** (`WarRoomDB.minimapFree {x, y}` in UIParent
  coordinates); `/wr buttonpos` (or `/wr angle <deg>`) drops the free position and re-places it on the
  ring. `/wr angle` with no argument prints the angle and whether a free position is set.
- `[fix]` **AH button anchoring**: the old hardcoded `620,8` could land outside a resized
  `AuctionHouseFrame` — that is the missing "WarRoom tab". It now anchors **below** the frame when
  there is room, else inside its bottom-left/top-left edge, and checks it landed on screen.
- `[fix]` **a drag no longer counts as a click** — releasing the minimap button after placing it no longer
  opens/closes the panel underneath.
- `[docs]` `/wr diag` prints the panel position state alongside the minimap state.
- `[tooling]` harness 109 -> **131 checks** (every fontstring has a font, font-less fontstring raises,
  panel save/restore/reset, ring radius outside the map, free drag persists, `/wr buttonpos`,
  AH-button placement above/below the frame, drag-does-not-click).

## 2026-12-01 — v0.7.0 — WarRoom 0.4.0: our own auction scanner

- `[new]` **`Scan.lua`** — WarRoom scans the auction house itself. No other addon needed:
  `SendBrowseQuery` → `GetBrowseResults` → `HasFullBrowseResults`/`RequestMoreBrowseResults`, with
  `GetNumBrowseResults`/`GetBrowseResultInfo` as a fallback reader.
- `[data]` every listing collapses into the cheapest unit price + summed quantity per item, written to
  the price book as `source = "scan"` with `qty`, `listings`, `scannedAt`, plus `WarRoomDB.lastScan`
  (time/items/listings/pages).
- `[new]` **War Room button on `AuctionHouseFrame`** (created on `AUCTION_HOUSE_SHOW`) opening the
  Auction tab.
- `[new]` Auction tab leads with the scan state; bar is **Post · Scan · Import · Probe · List**.
- `[new]` `/wr scan`, `/wr ah scan`, `/wr ah scanstop`, `/wr ah status`.
- `[safety]` closing the AH ends the scan and keeps what it collected; every client call `pcall`-ed.
- `[tooling]` harness 90 -> **109 checks** (two-page scan, cheapest-price merge, quantity summing,
  finish-on-full, abort-on-close, AH button).

## 2026-12-01 — v0.6.1 — WarRoom 0.3.1: panel crash fix, minimap button

- `[fix]` **the blank panel + `ipairs` error**: `Build` is now split into named stages, each in its
  own `pcall`. A client API difference can no longer leave a half-built frame (which is what made
  `Refresh` see `tabs == nil`); the failing stage is printed and stored, and the frame is torn down.
  `Refresh` rebuilds instead of throwing when the panel is incomplete.
- `[new]` **minimap button**: left click toggles the panel, right click opens the Auction tab, drag
  moves it around the ring (`WarRoomDB.minimapAngle`), `/wr button` shows/hides, `/wr angle <deg>`.
- `[new]` `/wr diag` prints the last build stage, any build error and the minimap state.
- `[data]` probe result recorded in `docs/AUCTION.md`: every AH API the scan loop needs exists on
  Forever; `AUCTIONATOR_PRICE_DATABASE` is nil because the addon is not installed in the client.
- `[tooling]` harness 77 -> **90 checks** (minimap show/hide/right-click/angle, forced rebuild,
  build-stage reporting, frame re-read after rebuild).

## 2026-11-30 — v0.6.0 — WarRoom 0.3.0: real posting + Auctionator's real price DB

- `[data]` `_Forever_Addons/Auctionator.zip` (v357, All Rights Reserved) read for reference only:
  price-database shape and the client API it relies on. No code copied.
- `[new]` price import reads `AUCTIONATOR_PRICE_DATABASE` properly: realm -> itemID -> `{m,h,l,a}`,
  uses `m`, falls back to the newest history day, skips `__dbversion` and `p:` pet keys.
- `[new]` **real posting**: `ItemLocation:CreateFromBagAndSlot` + `C_AuctionHouse.PostItem` /
  `PostCommodity` + `CachePendingPost`, duration 12/24/48 via the client's 1/2/3.
- `[new]` `/wr ah post` · `postall` · `postbag` · `plan` · `duration`; bar Post now posts.
- `[fix]` prices are re-derived from the book on every bag access (a cached scan used to hide an
  import).
- `[tooling]` harness 62 -> **77 checks**: commodity vs item routing, durations, refused posts,
  pet-key skipping, newest-history fallback.
- `[docs]` `docs/AUCTION.md` rewritten with the parity table and the API provenance note.

## 2026-11-30 — v0.5.0 — WarRoom 0.2.0: the auction tab

- `[new]` WarRoom **Auction** tab: full bag sync (all bags, per-item aggregation, bound/grey flagged).
- `[data]` price book in `WarRoomDB.prices`; `/wr ah import` harvests Auctionator saved variables
  schema-agnostically (depth-6 walk, 12 known price field names).
- `[new]` sell sheet: market, undercut (1c), total, stack plan split at max stack; guided posting
  with honest fallback text; `/wr ah probe` for the frame/API names that unblock real posting.
- `[new]` shortcuts + `Bindings.xml` (toggle, auction tab, next move); action bar switches per tab.
- `[tooling]` harness 45 -> 62 checks; stub gained C_Container / GetItemInfo / NUM_BAG_SLOTS;
  zip builder includes `.xml`.
- `[docs]` `docs/AUCTION.md` with the Parity Gap table (shopping lists, scan undercutting, batch
  posting, graphs, commodity buying).
- `[note]` the Auctionator zip never arrived in `_Forever_Addons/` - the tab was built against the
  documented API and the harvester is schema-agnostic so it works once the file lands.

## 2026-11-30 — v0.4.0 — War Room, a second addon for the warrior

- `[new]` `addon/WarRoom/` (0.1.0): tabs Level / Next / Gear / Profs / Money, clickable rows,
  action bar, saved state, `/wr` commands, diagnostics.
- `[data]` `data/catalog/warrior_plan.json`: 12 milestones 27 → 40 + 6 tips, each tagged
  `armory` / `observed` / `classic`.
- `[tooling]` `scripts/build_warroom.py`; `build_addon_zip.py --addon`; refresh.sh 6 steps,
  runs both harnesses; `run_warroom.py` 45 checks.
- `[docs]` `docs/WARROOM.md` (roadmap + third-party addon policy), WarRoom README, VERSION 0.4.0.

## 2026-11-30 — v0.3.3 — Trunk contents, bags and the 5.7x auction gap

- `[data]` Stonescale Eel school: 3 eels in one catch + Mithril Bound Trunk (4th trunk pool family).
- `[data]` Journeyman's Backpack (14 slot) out of that trunk: vendor 62s 50c, **auction 3g 55s**.
- `[data]` `fishing.json` += `trunk_loot` (vendor + auction); `pool_rule` lists four pool families.
- `[model]` `trunk_loot` table; workbook += `TrunkLoot` sheet (16 sheets).
- `[tooling]` `FC:Money()`; Fish tab "Inside the trunks"; `/fw fish` prices bags vs vendor.
- `[docs]` `WRECKAGE.md` money section: ~43s average trunk, a bag is ~8 trunks.
- `[decision]` **D21** — trunk contents carry the profit; always record vendor *and* auction. 47/47.

## 2026-11-30 — v0.3.2 — Pools drop trunks (correction) + wreckage routes

- `[data]` armory re-checked: still level 27, same 12 equipped pieces, fishing pole in main hand
  and off hand empty — hash unchanged, so no new snapshot row.
- `[data]` **correction:** pools roll the zone's band and DO drop trunks in band-130+ water
  (Iron Bound Trunk from an Oily Blackmouth School in STV, player-observed). v0.3.1 claim retracted.
- `[data]` `fishing.json` += `pool_rule`, `trunk_routes` (6 routes with hub, travel, mobs, danger,
  boxes/hour).
- `[model]` `trunk_route` table; workbook += `TrunkRoutes` sheet (15 sheets total).
- `[tooling]` `build_addon_data.py` emits `Data.trunkRoutes` / `Data.poolRule`.
- `[data]` addon **0.2.1**: Fish tab and `/fw fish` lead with trunk routes.
- `[docs]` `docs/WRECKAGE.md` (new) — where to fish wreckage at 27, and the mount gold math.
- `[decision]` **D20** — pools inherit the zone band; corrects D19. Harness 41/41.

## 2026-12-02 — v0.3.1 — Fishing Book transcribed, boxes > catch rate

- `[data]` `data/catalog/fishing.json` — 58 zones from the in-game Fishing Book (screenshots),
  banded 1 / 55 / 130 / 205 / 212 / 280–380; 4 zones with real drop tables, 54 `todo`.
- `[model]` `fish_zone`, `fish_catch` tables and `v_box_zones` view (zones that ever dropped a
  trunk, with value/hour).
- `[xlsx]` `Fishing` sheet (58 editable rows, validation) + `FishDrops` sheet (drops + box zones).
- `[tooling]` `build_addon_data.py` emits `Data.fishing` + `Data.poolLoot`.
- `[data]` addon **0.2.0**: Fish tab + `/fw fish`; tabs narrowed to fit five.
- `[docs]` `FISHING.md` restructured: Part 1 Darkshore-vs-STV, Part 2 box ranking, Part 3 where
  boxes come from, Part 4 quiet pools (Job-5 answer preserved).
- `[decision]` **D19** — the Book's "Needs about" is the loot band, not the map level; observed
  Book data outranks classic recollection and is never overwritten.

## 2026-12-02 — v0.3.0 — Level 27 + fishing map

### Requested
- "What other zones can I find Floating Wreckage? Stopped fishing around Stranglethorn Vale
  coasts, too many people. Level 27, even a hunter my level runs faster on water. Need a
  lesser surrounded place."

### Data refresh (capture changed, hash-tracked)
- Level 23 → 27; Fury 14 → 18; all five professions advanced and both Gathering/Secondary
  caps trained to 225 except Blacksmithing.
- Head/chest/legs/shoulder replaced; **main hand is now the Strong Fishing Pole**, off hand
  empty.
- `snapshot` history: 2 rows (2026-11-27, 2026-12-02).

### Added
- `[data]` 12 `wreck-*` coastal pool rows in `farm_source`, each naming the zone, the
  subzone, the traffic level and the catch (Oily Blackmouth / Firefin Snapper / Stranglekelp).
- `[data]` items: Firefin Snapper, Stranglekelp, Strong Fishing Pole.
- `[data]` zones: Darkshore, Desolace, Dustwallow Marsh, Tanaris, Azshara, The Barrens.
- `[docs]` `docs/FISHING.md` — ranked zone table, Darkshore route, why pool catches ignore
  skill, and the "stop racing the hunter" note.
- `[data]` `data/snapshots.json` — append-only log; `parse_armory.py` appends on a changed
  capture, `build_db.py` loads it, so history survives rebuilds.

### Rewritten
- `[data]` `upgrade_plan.json` for level 27: real-weapon main hand and off-hand fill are now
  priorities 1-2; the Intellect bracer is priority 2; head/chest marked done.
- `[data]` `profession_plan.json` with the new levels; Blacksmithing flagged as the blocker
  (132/150, capped, Expert training unlearned).

### Fixed
- `[tooling]` `parse_armory.py` wrote new catalog items without `item_key` — six rows had to
  be repaired and the next `build_db.py` run would have failed on a NULL primary key.
- `[tooling]` snapshot history used to reset to a single row on every rebuild.
- `[addon]` version 0.1.2 so the zip name tracks the data build.

---

## 2026-11-27 — v0.2.2 — One-file install

### Requested
- "Make sure to have a downloadable zip file with the companion. I have to download file
  by file now and it's bad."

### Added
- `[tooling]` `scripts/build_addon_zip.py` → `release/ForeverCompanion-0.1.1.zip`
  (15.8 KB, 5 files, `ForeverCompanion/` at the archive root). Deterministic: fixed
  timestamps + sorted entries, so re-running the pipeline yields an identical sha256.
  Prints the hash and validates the archive.
- `[tooling]` `install-addon.bat` — Windows one-double-click install, default path or a
  path you pass in; picks the newest zip automatically so it survives version bumps.
- `[tooling]` `refresh.sh` step 5 packages the zip.
- GitHub Release **companion-v0.1.1** — landing page with the install steps and a direct
  link to the committed zip. The asset upload itself is blocked from this sandbox
  (`uploads.github.com` is not reachable), so attaching it is a 10-second manual step:
  release page → Edit → drop the zip in.
- `README.md` — download section at the top, with the raw GitHub link and the .bat.

### Fixed
- `[data]` `parse_armory.py` stamped `fetched_at` with the run date even when the armory
  capture had not changed, which would have made the snapshot look fresher than it was.
  It now keeps `capture_sha256` and only advances the date on a changed capture.

### Note
- Build stamps (`generatedAt`, `built_at`) follow the runner clock, which has rolled to
  2026-11-28 UTC; the armory capture itself is still the 2026-11-27 one and the data now
  records that correctly.

---

## 2026-11-27 — v0.2.1 — Companion v0.1.1: make it visible

### Reported
- Addon shows in the AddOn list and is enabled, but "not showing anything, not doing anything".

### Diagnosed
- Two independent causes, both plausible for a completely silent addon:
  1. `UnitLevel` read without a guard — a Midnight *secret value* aborts the
     `PLAYER_LOGIN` handler before the chat message, so nothing is ever printed.
  2. The first-open flag `everShown` was already set to true by v0.1.0 without a panel
     ever being shown, so the auto-open could never trigger.
- Also found: the close button check tested a non-existent global, and nothing offered a
  permanent on-screen entry point.

### Changed
- `addon/ForeverCompanion/Core.lua` — `SafeNumber` wrapper, `pcall` around every event and
  slash path with chat reporting, `autoOpened` flag, `/fw diag`, minimap sync, load banner.
- `addon/ForeverCompanion/UI.lua` — minimap button, close button fix, FULLSCREEN_DIALOG
  strata + toplevel, `RefreshPanel` wrapper, `ResetPosition`, guarded highlight textures.
- `addon/ForeverCompanion/ForeverCompanion.toc` — version 0.1.1.
- `tools/lua_harness/` — stub gains Minimap/GameTooltip/metadata/`issecretvalue`/
  `SetFrameLevel`; harness gains 6 checks (33 total).
- `addon/ForeverCompanion/README.md` — "When nothing appears" section.

---

## 2026-11-27 — v0.2.0 — In-game companion

Second build, same day as v0.1.0.

### Added
- `[tooling]` `addon/ForeverCompanion/` — WoW addon: `.toc` (Interface 16001), `Data.lua`
  (generated), `Core.lua` (state, plan, slash), `UI.lua` (panel with 4 tabs), `README.md`.
- `[tooling]` `scripts/build_addon_data.py` — compiles the JSON model into `Data.lua`;
  added as step 4 of `scripts/refresh.sh`.
- `[tooling]` `tools/lua_harness/` — `wow_stub.lua` (frame/fontstring/slash/API stubs) and
  `run_harness.py` (27 assertions). All pass.
- `[docs]` `docs/ADDONS.md` — verdicts for the 28 addon folders: what to keep, what to fold
  into the companion, and a 5-item fold-in backlog.
- `[tooling]` `requirements-dev.txt` — lupa for the harness.
- `[decision]` D8–D11: Interface 16001 / Mainline APIs, generated addon data, headless
  verification, big data addons stay separate.

### Research
- Confirmed Forever's client: **Interface 16001** (Forever 1.60.1, Midnight retail client,
  Lua 5.1, Mainline APIs). Classic-era addons do not load on it — this changed the whole
  implementation approach.
- Cross-checked a public Forever addon collection (tobarisu1/wow_forever_addons) for TOC
  conventions, event handling and the "secret values / closed combat log" constraints.
  The addon therefore avoids the combat log and `GetItemInfo` arithmetic entirely.

### Noted
- The addon is **untested in a real client**. The harness proves it loads, renders rows and
  that every command path runs; it cannot prove it looks right.

### Next
- One QoL fold-in from `docs/ADDONS.md` (map keybind or minimap drawer).
- In-game layout pass once the client has loaded v0.1.0 once.

---

## 2026-11-27 — v0.1.0 — Bootstrap

Initial build. Day 0 of the log.

### Added
- `[docs]` `docs/CONTEXT.md` — mission, canonical character facts, decisions D1–D7,
  refresh protocol, open questions, paste-ready Context Block, glossary.
- `[docs]` `docs/VERSION.md` — version log starting at v0.1.0.
- `[docs]` `docs/CHANGELOG.md` — this file.
- `[docs]` `docs/SCHEMA.md` — table-by-table reference, views, example queries, Excel↔JSON contract.
- `[tooling]` `scripts/jsonio.py` — one-record-per-line JSON writer so diffs stay small.
- `[model]` `sql/schema.sql` — 13 tables + 3 views (`v_slot_gaps`, `v_equipped_stat_totals`, `v_upgrades`).
- `[data]` `data/raw/us/mavo-music.md` — armory extraction captured 2026-11-27
  (profile portion verbatim; site chrome/articles trimmed).
- `[data]` `data/characters/us/mavo-music.json` — snapshot: level 23, Ally Human
  Warrior, Fury 14, 423 HP, 150 AP, 235 armor, 5 professions.
- `[data]` `data/catalog/items.json` — 12 equipped items (verified) + materials +
  candidate upgrades.
- `[data]` `data/catalog/sources.json` — 27 farm sources (drops, quests, crafts, vendor,
  plus gold/cloth/ore/fish routes).
- `[data]` `data/catalog/zones.json` — 11 zones for the 18–35 band with mining nodes.
- `[data]` `data/catalog/upgrade_plan.json` — 12 prioritized slot rows.
- `[tooling]` `scripts/parse_armory.py` — armory text → snapshot JSON.
- `[tooling]` `scripts/build_db.py` — JSON → SQLite (`data/wowf.db`), logs a snapshot row.
- `[tooling]` `scripts/export_xlsx.py` — SQLite → 12-sheet workbook (`data/wowf.xlsx`), 5 sheets
  editable (blue header) with dropdown validation for `verification` and `status`.
- `[tooling]` `scripts/import_xlsx.py` — workbook edits → JSON (merge, not clobber; blank cells
  do not churn; `--dry-run` and `--prune` supported).
- `[tooling]` `scripts/refresh.sh` — parse → build → export in one shot.
- `[decision]` D1–D7 recorded (JSON authoritative; verification tags; cadence; etc.).

### Verified
- Armory → JSON round-trip reproduces the hand-entered snapshot exactly.
- XLSX → JSON → DB → XLSX round-trip is idempotent ("No changes detected" on an untouched
  workbook); a single cell edit changes exactly one JSON field.
- `PRAGMA integrity_check` = ok; all views return expected rows.

### Noted
- Armory reports **item level 0** despite 12 equipped pieces — treated as an armory
  quirk; we rely on raw stats instead.
- Empty slots at snapshot: head, neck, tabard, ring 2, trinket ×2.
- All item IDs unknown (`item_id: null`); armory icon paths are file ids, not item ids.

### Next
- Verify the `classic`-tagged lvl 24–32 candidates in game.
- Add Blackfathom Deeps / Gnomeregan loot tables.
