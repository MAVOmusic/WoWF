# VERSION LOG — WoWF Character Mapping

Semantic-ish versioning for the **data model + pipeline**, not for the character.
One entry per shipped increment. Newest first. Never delete.

---

## v0.7.82 — 2026-12-03 — "Mavo Addondon 1.0.29: class/spec-aware shopping picks"

**Status:** WarRoom 723/723, Checker 57/57, LevelXP and Forever Companion simulations pass; in-game visual behavior and real AH scan completeness remain unverified · **Addon:** Mavo Addondon 1.0.29
**Package:** `release/MavoAddondon-1.0.29.zip` · SHA-256 `a499998410f1d289959dc41bd76745d28ab5ad6305700ee23b67522c16411d42`

### Changed
- Replace the all-candidate Shopping list with two separate per-slot sections: BIS/highest item-level gain and Affordable/lowest-price positive upgrade. Existing rarity and equipment-category filters apply to both.
- Add per-character class/talent selectors, class-appropriate armor and weapon eligibility, build weapon preferences, and the red/white/green MAD header.
- Read the native Auction House scan's saved price book in Shopping; manual copy/paste remains only for the separate optional text export.

### Verification
- WarRoom harness: **723/723**; Checker: **57/57**; LevelXP preset/migration/package checks pass; Forever Companion: **52/52**. All are simulated-client checks, not in-game confirmation.

## v0.7.81 — 2026-12-03 — "Mavo Addondon 1.0.28: Fury dual-wield AH shortlist and tooltip stats"

**Status:** WarRoom 714/714, Checker 57/57, LevelXP 6/6; live AH tooltip behavior remains unverified · **Addon:** Mavo Addondon 1.0.28
**Package:** `release/MavoAddondon-1.0.28.zip` · SHA-256 `fcc98d02a3c2814f3702c3ac04a32ea93158a8b20d5681aff4e25010e0f99473`

### Added
- Filter the level 35–42 export to the user's Fury dual-wield relevant armor, accessories and one-hand melee weapons; exclude cloth/leather, two-handers, shields, staves and ranged weapons.
- Read tooltip lines as a fallback for clients without `GetItemStats`, covering weapon damage/speed and armor as well as numeric attributes.

### Verification
- Harness and package checks pending. Live AH tooltip cache behavior needs client testing.

---

## v0.7.80 — 2026-12-03 — "Mavo Addondon 1.0.27: copyable level 35–42 Warrior AH gear export"

**Status:** WarRoom harness 712/712; live AH/cache/export UI remains unverified · **Addon:** Mavo Addondon 1.0.27
**Package:** `release/MavoAddondon-1.0.27.zip` · SHA-256 `24c996d59a80875f2843fa984a45410d2c7adaaded712802b2415baef1ded8e0`

### Added
- Complete native AH scans now create a timestamped, tab-separated Warrior gear export with level requirement, item type/subtype, name, stats, and lowest observed price plus source label.
- The in-game copy window suggests `YYYY-MM-DD-HH-MM.txt`; `/wr ah export` reopens the latest snapshot. Since addons cannot create arbitrary files, the player copies and saves the text manually.

### Verification
- Metadata/cache completeness and copy/save workflow require live-client verification.

---

## v0.7.79 — 2026-12-03 — "Mavo Addondon 1.0.26 / Level XP 0.2.1: accurate scenario labels and Beta default"

**Status:** LevelXP and WarRoom simulations pass; live-client rest-pool/buff values and visual layout remain unverified · **Addons:** Mavo Addondon 1.0.26, Level XP 0.2.1
**Packages:** `release/MavoAddondon-1.0.26.zip` · SHA-256 `90161ac630a3c86a69def026f115c42d8ebbf29f19b81486451dc14a6cd5d59b`; `release/LevelXP-0.2.1.zip` · SHA-256 `118f482955beb553ab2e1af0874d0b731238f8d39f95fdd482ab19c7e36f2f9d`

### Changed
- Keep the remaining-XP summary common to Stable and Beta and make the rested-pool assumptions visible in each forecast heading.
- Default new and prior default-Stable installs to Beta once; retain an explicit Stable choice after migration.
- Ship updated integrated and standalone packages.

### Verification
- LevelXP harness covers Stable/Beta scenarios, old-default migration, food changes, standalone loading/minimap interactions, and archive contents.
- WarRoom harness: **707/707**. These are simulations, not live-client verification.

---

## v0.7.78 — 2026-12-03 — "Level XP 0.2.0: standalone package and minimap settings shortcut"

**Status:** LevelXP and WarRoom headless harnesses pass; live-client map placement and click behavior remain unverified · **Addon:** Level XP 0.2.0
**Package:** `release/LevelXP-0.2.0.zip` · SHA-256 `251d708f90f79bbb0426caf85ed88c1ab47a1a6229e945f0e7f1871e73ea80bf`

### Changed
- Ship a standalone Level XP folder with the XP calculator presets and its own `LevelXPDB` saved-variable namespace.
- Add a minimap book button that opens XP Settings on left-click and toggles the HUD on right-click.
- Keep the shared XP implementation compatible with both the bundled Mavo Addondon loader name and the standalone `LevelXP` addon name.

### Verification
- LevelXP harness: preset/math/migration checks plus standalone initialization, minimap interactions, and archive-member validation.
- WarRoom harness: **707/707**. Both harnesses are simulations; minimap placement still needs in-game verification.

---

## v0.7.77 — 2026-12-03 — "Mavo Addondon 1.0.25: protect baseline XP from bonus-tainted learning"

**Status:** LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations; live-client validation remains outstanding · **Addon:** Mavo Addondon 1.0.25
**Package:** `release/MavoAddondon-1.0.25.zip` · SHA-256 pending

### Changed
- Keep the clean screenshot XP matrix authoritative when a supported mob/player row is learned; bonus-bearing events cannot rewrite those defaults.
- Remove recognized bonus-multiplied values left by 1.0.24 while preserving unrelated explicit overrides, and show the rested pool amount in XP Settings.

### Verification
- All four addon harnesses pass; live-client behavior is not verified.

---

## v0.7.76 — 2026-12-03 — "Mavo Addondon 1.0.24: source XP presets from levels 1–59"

**Status:** LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations and package integrity pass; live-client modifier validation outstanding · **Addon:** Mavo Addondon 1.0.24
**Package:** `release/MavoAddondon-1.0.24.zip` · SHA-256 `0e58d8db03ad366912cc62b2b6831520b1594238d4765b7e240349ed37c5c9d6`

### Changed
- Embed 691 base mob-XP readings from the no-bonus calculator screenshots, per selected player level and mob level.
- Forecast from the currently detected food/sleeping-bag bonuses and available rested pool; show all modifier combinations in each row tooltip.
- Replace earlier estimates once with the screenshot baseline while preserving explicit future overrides/unknowns.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulated checks; deterministic Mavo Addondon ZIP integrity passes. Live-client modifier verification is not claimed.

---

## v0.7.75 — 2026-12-03 — "Mavo Addondon 1.0.23: remove taint-logged combat-log subscription"

**Status:** LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations and package integrity pass; live taint-popup verification remains outstanding · **Addon:** Mavo Addondon 1.0.23
**Package:** `release/MavoAddondon-1.0.23.zip` · SHA-256 `d422eb52f53d95e19705d6e2f72e4ecaea6249514352517d3c102870e7a7bd29`

### Changed
- Remove the exact `COMBAT_LOG_EVENT_UNFILTERED` registration named as blocked in the supplied taint log and remove its combat-log/GUID-cache auto-learning path.
- Retain conservative current-target XP learning only after the client reports that target dead at `PLAYER_XP_UPDATE`; preserve rested XP tracking across event order changes.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulated checks; deterministic addon ZIP integrity passes. No live-client popup verification is claimed.

---

## v0.7.74 — 2026-12-03 — "Mavo Addondon 1.0.22: align forecast band to calculator colors"

**Status:** simulations and package checks pass; live visuals and error attribution remain unverified · **Addon:** Mavo Addondon 1.0.22
**Package:** `release/MavoAddondon-1.0.22.zip` · SHA-256 `88e00b8d1a178a3339717588cca93d5cc2c74e5285c16cbc066eb98373d5fec4`

### Changed
- Use the calculator's seven-level window from player-2 through player+4; match the screenshot's yellow central five and orange upper two for levels 39–42.
- Clear the saved mob XP map on upgrade from data version 2 to 3, and leave unknown editable values at `0`; no XP presets are populated yet.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations. Live appearance, preset correctness, and recurring error source are not claimed.

---

## v0.7.73 — 2026-12-03 — "Mavo Addondon 1.0.21: clean XP learning band and compact HUD markers"

**Status:** simulations and package checks pass; live appearance/taint log remain unverified · **Addon:** Mavo Addondon 1.0.21
**Package:** `release/MavoAddondon-1.0.21.zip` · SHA-256 `b257e523aa0aa4e5d5bcdccd2dca5b969a8e67359766e405081408c11ed8effd`

### Changed
- Use seven consecutive forecast levels, compact their vertical spacing under the XP summary, and keep the final row clear of the HUD border.
- Clear saved mob XP estimates once on upgrade; show unknown settings as `0`, and retain values entered or learned afterward.
- Replace text glyph outlines with a tightly sized one-pixel yellow percentage box while Well Fed is active.
- Audit LevelXP for protected-action API calls; none found. The popup source remains unknown without client error/taint output.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations; live client behavior and appearance are not claimed.

---

## v0.7.72 — 2026-12-03 — "Mavo Addondon 1.0.20: more reliable XP attribution and forecast test rows"

**Status:** simulations and package checks pass; live kill timing and visual confirmation remain pending · **Addon:** Mavo Addondon 1.0.20
**Package:** `release/MavoAddondon-1.0.20.zip` · SHA-256 `495f987010f4eb64ad58ac478b069379e2f45798800b2f1fe85e07e8711d3318`

### Changed
- Keep XP update context briefly so a later matching death event can complete attribution; cache target levels by GUID through combat to support off-target deaths after a mob runs away.
- Add silver duplicate and orange higher-level test rows while retaining the five editable settings levels.
- Remove the clipping settings note and align percentage outline copies to the colored fill's font size.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations. Live client behavior remains unverified.

---

## v0.7.71 — 2026-12-03 — "Mavo Addondon 1.0.19: improve XP rows and kill capture"

**Status:** simulations and package checks pass; live kill timing and visual confirmation remain pending · **Addon:** Mavo Addondon 1.0.19
**Package:** `release/MavoAddondon-1.0.19.zip` · SHA-256 `b977e5d9c516ac0b94fc8037986323a55adc28325b33256e94df12b24fad6109`

### Changed
- Match read-only `UNIT_DIED` combat-log records to the selected target GUID and queue its level/bonus state before XP updates, with the existing XP-event dead-target check as fallback.
- Allow `0` in XP Settings to clear an estimate; display unknown mob XP as red **Unknown** in the forecast.
- Make the neon-yellow Well Fed outline brighter and thicker while keeping its normal-weight layers beneath the bold colored percentage fill. Increase XP-left typography.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations; 16-file ZIP integrity and `git diff --check` pass. No live UI/kill-capture claim.

---

## v0.7.70 — 2026-12-03 — "Mavo Addondon 1.0.18: keep Well Fed outline from obscuring percent"

**Status:** simulation checks pass; visual appearance still needs client confirmation · **Addon:** Mavo Addondon 1.0.18
**Package:** `release/MavoAddondon-1.0.18.zip` · SHA-256 `0f8bb8f1499615d1bddd39dd661ce9bf365d0197b68387665446501f99801c41`

### Changed
- Keep a bold blue/purple percentage fill on top of normal-weight neon-yellow outline glyphs while Well Fed is active.
- Place outline layers below the fill so the rested-state text color remains visible.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulation checks pass; 16-file ZIP integrity and `git diff --check` pass. No live visual test is claimed.

---

## v0.7.69 — 2026-12-03 — "Mavo Addondon 1.0.17: replace manual XP with live kill measurement"

**Status:** simulation checks pass; live target attribution still needs confirmation · **Addon:** Mavo Addondon 1.0.17
**Package:** `release/MavoAddondon-1.0.17.zip` · SHA-256 `d79710408a913ded32e1d1d27f85654cdc8e6a87e0f1e919a23ec087960b6bf9`

### Changed
- Let a successfully attributed, normalized kill XP measurement replace any existing manual estimate for that mob/player-level pair.
- Refresh the displayed forecast immediately so updated XP-per-mob values are reflected in mob counts.
- Add scenarios that seed manual Level 40/41 values of 4 and 5, then learn 530/554 from XP progression with rested XP and Well Fed active.

### Verification
- LevelXP 6/6, WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulations pass; the 16-file ZIP passes integrity validation and `git diff --check` passes. Live-client behavior is not claimed.

---

## v0.7.68 — 2026-12-03 — "Mavo Addondon 1.0.16: normalize kill XP auto-learning"

**Status:** harness and package checks pass; actual rested-pool semantics and kill attribution require live-client confirmation · **Addon:** Mavo Addondon 1.0.16
**Package:** `release/MavoAddondon-1.0.16.zip` · SHA-256 `6293e12ac893fdb63f5bfc60d2e0953edb6e646b517be6dce2fff7d41744f9d7`

### Changed
- Infer mob base XP from player XP progression when the selected target is dead, including across level-ups.
- Normalize measured rested XP when the rested-pool delta is available, with a rested multiplier fallback for client reports that collapse subtraction to zero; remove the independently detected fixed +5% Well Fed kill bonus.
- Preserve positive user-entered estimates; simulations learn level 40 = 530 XP and level 41 = 554 XP with rested XP and Well Fed active.

### Verification
- LevelXP 6/6 formatting groups plus auto-learn scenarios; WarRoom 706/706, Checker 57/57, Forever Companion 52/52 simulation checks pass. ZIP contains 16 files and passes integrity validation; no live-client test is claimed.

---

## v0.7.67 — 2026-12-03 — "Mavo Addondon 1.0.15: safe XP learning and compact HUD"

**Status:** simulation checks pass; in-game resizing and auto-learn persistence need confirmation · **Addon:** Mavo Addondon 1.0.15
**Package:** `release/MavoAddondon-1.0.15.zip` · SHA-256 `445619ceeda01a43abad59c478a50c9279bd243a7d382f2b029f937628586c85`

### Changed
- Reject/clean zero XP estimates and preserve positive manual values from auto-learn.
- Compact the default HUD and lower resize minimum to 220x140 while enlarging mob estimate text.

### Verification
- WarRoom 706/706, Checker 57/57, Forever Companion 52/52, and Level XP 6/6 simulation checks pass; package verification to follow final build.

---

## v0.7.66 — 2026-12-03 — "Mavo Addondon 1.0.14: glyph outline and event bisect"

**Status:** simulation checks pass; removing the 1.0.10-added target-change/combat-log subscriptions is a version-correlated candidate, not live-confirmed · **Addon:** Mavo Addondon 1.0.14
**Package:** `release/MavoAddondon-1.0.14.zip` · SHA-256 `54be8649084a35db2035b88f21be3a30be5e6cafd4777b89651ba07b3f274829`

### Changed
- Align percentage and XP left on one line; bold yellow XP left. Replace the rectangle food badge with a true glyph outline around the percentage.
- Compare 1.0.9/1.0.10 archives and remove LevelXP's newly introduced target-change and combat-log subscriptions; retain limited learning from XP updates when the selected target is dead.

### Verification
- WarRoom 706/706, Checker 57/57, Forever Companion 52/52, Level XP 6/6 simulated checks pass. Popup-source and layout confirmation still need the client.

---

## v0.7.65 — 2026-12-03 — "Mavo Addondon 1.0.13: unified XP HUD and taint diagnostics"

**Status:** harness simulations pass; screenshot's blocked action remains unroot-caused until the client's taint log is available · **Addon:** Mavo Addondon 1.0.13
**Package:** `release/MavoAddondon-1.0.13.zip` · SHA-256 `1f7bf9efe2166cbbc5a6cbcfc2b7460ff0e33ce05ff81e50efd1c083c0f8fd97`

### Changed
- Combine the XP percent/remaining summary and five colored estimates into one centered panel.
- Style the percentage from rested-XP state and show a yellow outline for active Well Fed food.
- Add `/wr taint` capture steps. The generic popup names the addon, not its protected caller; do not claim the registration change fixed the remaining block.

### Verification
- WarRoom 705/705, Checker 57/57, Forever Companion 52/52, and Level XP 6/6 simulation checks pass; final package hash and archive integrity to be recorded after the build.

---

## v0.7.64 — 2026-12-03 — "Mavo Addondon 1.0.12: XP UI and blocked-event fix"

**Status:** code and simulations pass; live-client popup/layout/farm ranking validation pending · **Addon:** Mavo Addondon 1.0.12
**Package:** `release/MavoAddondon-1.0.12.zip` · SHA-256 `44a77c0e60ac5c124bcf9e8269fde278a456ecec77a283cc8e062b776d4f6589`

### Changed
- Remove the forbidden blocked-action event subscription that caused the popup at startup.
- Rebrand the visible main panel; add XP Settings entry, a draggable/closable settings panel, and a separate styled mob-estimate sidecar.
- Detect a +5% XP food buff from its tooltip; rank available farm bands using the live player level.

### Verification
- WarRoom 703/703, Checker 57/57, Forever Companion 52/52, and Level XP 6/6 simulated checks pass; package integrity and `git diff --check` pass. No live-client validation is claimed.

---

## v0.7.63 — 2026-12-03 — "Mavo Addondon 1.0.11: right-column Level XP layout"

**Status:** responsive HUD and polling changes pass simulation; live-client verification still pending · **Addon:** Mavo Addondon 1.0.11
**Package:** `release/MavoAddondon-1.0.11.zip` · SHA-256 `2db92972437844e3f4659f2c97d49046944b7ca28bcfcd2b6712af18b9667479`

### Changed
- Place the five per-level mob forecasts in a right-side column and retain remaining XP on the left.
- Adapt estimate row spacing and type size to the HUD's resizable height and width.
- Stop polling XP and power-bar layout every second; use game events instead.

### Verification
- WarRoom 697/697, Checker 57/57, Forever Companion 52/52, and Level XP 6/6 simulation checks pass; package integrity and `git diff --check` pass.
- No protected action call was found in the Level XP paths; the popup's exact source still needs the client taint log if it recurs.

---

## v0.7.62 — 2026-12-03 — "Mavo Addondon 1.0.10: Level XP mob forecast"

**Status:** implementation and harness checks pass; live-client layout and kill attribution still need in-game confirmation · **Addon:** Mavo Addondon 1.0.10
**Package:** `release/MavoAddondon-1.0.10.zip` · SHA-256 `fdb254f4fd94052a9c69adeda34c821dd048c72c0a4a61a9d17171286d8d5ce1`

### Added / changed
- Display ceiling-rounded mob counts for five levels centered on the player's level; update forecasts after XP changes.
- Save editable base XP values per mob level, character, and player level; optionally learn XP from matching target death events, subtract measured rested XP when available, and account for the active 5% food bonus.
- Add an anchored settings panel and retain resizable HUD geometry with room for the five estimate rows.

### Verification
- WarRoom 697/697, Checker 57/57, Forever Companion 52/52, and Level XP 6/6 simulated checks pass; package integrity passes.
- No live-client validation is claimed.

---

## v0.7.61 — 2026-12-03 — "Refresh Mavo Music Armory snapshot"

**Status:** data refresh complete; generated artifacts and harness checks pass · **Character:** level 38 · **Addons:** Forever Companion 0.2.3, Mavo Addondon 1.0.2
**Packages:** `release/ForeverCompanion-0.2.3.zip` · SHA-256 `4d424f463267327379ec5280185454a011db0afc07652682f4cc55c8c6ccd095`; `release/MavoAddondon-1.0.2.zip` · SHA-256 `d650e1e74ace01d4ab4dbcd3bf91a6987768f8c61cba5626bac77357243dc105`

### Added / changed
- Refresh the normalized capture and canonical profile, including 20 equipment records (18 equipped), all five professions, 29 Fury talents, and updated stats.
- Upsert 17 newly captured equipment items; append the level-38 snapshot; rebuild the SQLite database and addon data.
- Close level-27 upgrade-plan entries superseded by current gear and remove completed weapon/profession milestones from the current Warrior plan.

### Verification
- Checker 57/57, Forever Companion 52/52, Level XP 6/6, Mavo Addondon 662/662 simulated checks; database integrity is `ok`.
- No live-client validation is claimed. Armory's displayed Dec 19 last-online timestamp is retained verbatim but flagged as anomalous against the Dec 3 capture date.

---

## v0.7.60 — 2026-12-03 — "Mavo Addondon 1.0.0: renamed unified package"

**Status:** candidate; bundled Checker and core behavior simulation checks pass; renamed-folder startup and live-client UI/actions still need in-game confirmation · **Addon:** Mavo Addondon 1.0.0
**Package:** `release/MavoAddondon-1.0.0.zip` · SHA-256 `61812627e36534df45fd2e6ea8db7ce2f7d008a67687f419d9939e0a05995079`

### Added / changed
- Rename the addon folder/title/archive to MavoAddondon and reset the addon version line to 1.0.0.
- Preserve `WarRoomDB`, the XP saved-variable names, internal globals, and `/wr` command family for existing profiles and aliases.
- Keep Checker inside the unified addon; the standalone Checker folder/archive remains optional.

### Verification
- Mavo Addondon harness: **639/639**; Checker: **57/57**; Level XP: **6/6**; Forever Companion: **52/52**. All are simulations; renamed addon identity and embedded Checker loading are tested under `MavoAddondon`.
- No live-client validation is claimed.

---

## v0.7.59 — 2026-12-03 — "WarRoom 0.6.3 / Checker 0.2.5: Guild Bank transfers and compact inventory"

**Status:** candidate; WarRoom 636/636 and Checker 57/57 simulation checks pass; Guild Bank, layout, and Auctionator completion behavior still need live-client confirmation · **Addons:** WarRoom 0.6.3, Checker 0.2.5
**Packages:** `release/WarRoom-0.6.3.zip` · SHA-256 `306ff42da903bf1039ffbcae070549ce1cb5006ee5404deaaec8b13c41237307`; `release/Checker-0.2.5.zip` · SHA-256 `b26d3e553938cac033700c1526d94b5a8ace3865f162ee16ca5f3453b4929c21`

### Added / changed
- Reflow the bags pane to compact vertical spacing; show Personal Bank slots, bank label/free-slot footer, divider, then player bags and the original money/free-space footer. Resize actual slot buttons to fit.
- Open WarRoom's shared pane with the Guild Bank, expose viewable tabs, hide/restore Blizzard's window, and route right-click deposits/withdrawals through native secure item handlers.
- Refresh both Checker variants immediately on Auctionator completion, with the `Finished processing … items` chat fallback.

### Verification
- `python tools/lua_harness/run_warroom.py`: **636/636**.
- `python tools/lua_harness/run_checker.py`: **57/57**.
- Level XP **6/6** and Forever Companion **52/52**; harnesses are simulations, not live-client validation.

---

## LevelXP 0.1.9 — 2026-12-03 — "Match bar width and shrink below it"

**Status:** candidate; resize-minimum and responsive-font simulation pass; live resize still needs confirmation · **Addon:** Level XP 0.1.9
**Package:** `release/LevelXP-0.1.9.zip` · SHA-256 `d91fb26969c72196bdbfa16b75d979f6ad65e13ae297ee20f6c20711150049b2`

### Added / changed
- Default scale is 100% so the visible HUD width matches the power bar.
- Lower detached resize minimum to 72×30 and preserve responsive fonts; `/xp scale 30-200` remains available.
- Reset saved geometry and scale once on upgrade.

### Verification
- Headless test checks the initial power-bar match, 72 px minimum, full-HUD scale limits, and shrinking text in a small box.
- Awaiting live-client confirmation.

---

## LevelXP 0.1.8 — 2026-12-03 — "Responsive text and 30–200% scaling"

**Status:** candidate; scale/resize simulation passes; live-client behavior awaits confirmation · **Addon:** Level XP 0.1.8
**Package:** `release/LevelXP-0.1.8.zip` · SHA-256 `bc59245b528dcd8c2e94ab863b8950bc032ecf5a77c1e43d95161f9e552dfea2`

### Added / changed
- Expand `/xp scale` to 30–200%, with proportional scaling applied to the entire HUD.
- Recompute title, percentage, and remaining-XP font sizes from both frame dimensions on every resize, keeping text inside the resized panel.
- Render the percentage in neon green.

### Verification
- Headless simulation exercises both scale limits and checks that smaller boxes result in smaller fonts.
- Still requires live-client confirmation.

---

## LevelXP 0.1.7 — 2026-12-03 — "Increase and scale the full HUD"

**Status:** candidate; HUD scale and resize simulation pass; live-client resizing awaits confirmation · **Addon:** Level XP 0.1.7
**Package:** `release/LevelXP-0.1.7.zip` · SHA-256 `d8677c0594ef2e3451583b0f75eb9a05696f9bc3a4378c712049811538e57c7e`

### Added / changed
- Start at 150% overall scale, proportionally enlarging all panel elements.
- Make the bottom-right grip detach the panel and resize width and height; add `/xp scale 75-200` for whole-panel percentage scaling.
- Keep `/xp reset` attached to the player power bar at its matching base width.

### Verification
- Headless simulation checks rage-bar width matching, proportional scale changes, detachment, free resize, and XP text formatting.
- User screenshot confirms the current panel renders; new scale/resize behavior needs in-client confirmation.

---

## LevelXP 0.1.6 — 2026-12-03 — "Compact panel under the player power bar"

**Status:** candidate; XP and power-bar anchor simulation pass; live client layout checked by user · **Addon:** Level XP 0.1.6
**Package:** `release/LevelXP-0.1.6.zip` · SHA-256 `a7db73eb2767a061a53ba89fd84e9adbca1193bbde2f7c8d864f7094216ce0ff`

### Added / changed
- Match the frame-local texture and `GameFontNormalSmall` construction used by WarRoom's Fishing HUD.
- Default-anchor beneath `PlayerFrameManaBar`, sized to its live width; format percent and exact XP remaining on separate lines.
- Dragging detaches the panel; `/xp reset` returns it under the player power bar.

### Verification
- Headless test simulates a 136 px power bar and checks matching HUD width, anchor, and text.
- User screenshot confirms the previous HUD renders; this compact placement remains to be confirmed in game.

---

## LevelXP 0.1.5 — 2026-12-03 — "Rebuild using the Fishing HUD pattern"

**Status:** candidate; formatting and Fishing-style HUD simulation pass; live rendering unverified · **Addon:** Level XP 0.1.5
**Package:** `release/LevelXP-0.1.5.zip` · SHA-256 `bfc82e4b574e852d2d0541c2858976d412040982b31a6013cf1ce37ba757a75c`

### Added / changed
- Rebuild the visual layer to match `WR:BuildFishingHUD`: normal `UIParent` child, `HIGH` strata, frame-local `BACKGROUND`/`BORDER`/`ARTWORK` textures, `SetColorTexture`, and frame-local font strings.
- Reset saved layout to a visible top-center 520×100 HUD on upgrade.

### Verification
- Headless simulation checks layout construction and XP formatting; appearance still requires live-client confirmation.

---

## LevelXP 0.1.4 — 2026-12-03 — "Render HUD regions directly on UIParent"

**Status:** candidate; formatting and root-region simulation pass; live rendering still unverified · **Addon:** Level XP 0.1.4
**Package:** `release/LevelXP-0.1.4.zip` · SHA-256 `beb4165bd9c1f98a0e7cf3bf388da785a07fee220893e3fba19c8ec4536ac638`

### Added / changed
- Move the actual text, border, background, and XP bar textures to root `UIParent` regions, with the frame retained as a mouse/drag/resize controller.
- Reset the stored layout and visibility once more on upgrade.

### Verification
- Headless test confirms root regions are created and shown at login; client-specific render behavior is not simulated.
- Awaiting live-client confirmation.

---

## LevelXP 0.1.3 — 2026-12-03 — "Fix zero-size HUD in client"

**Status:** candidate; formatting and zero-size compatibility simulation pass; not verified in live client · **Addon:** Level XP 0.1.3
**Package:** `release/LevelXP-0.1.3.zip` · SHA-256 `382fcd578de3a8a40e566da9614e0d807dfe73dc10b362bf0c7f8dc0f41c7a55`

### Added / changed
- Use unnamed UI frames to avoid collisions with other global frame names.
- Apply geometry through `SetSize`, `SetWidth`, and `SetHeight`; reset saved placement and visibility once more on upgrade.
- Expand `/xp status` to display actual versus saved dimensions.

### Verification
- The LevelXP harness simulates an ineffective `SetSize` implementation and verifies the compatibility setters yield a 520×100 frame.
- Still needs confirmation in the live client.

---

## LevelXP 0.1.2 — 2026-12-03 — "Visible top-center HUD and layout diagnostics"

**Status:** candidate; formatting and HUD startup simulation checks pass; not verified in a live client · **Addon:** Level XP 0.1.2
**Package:** `release/LevelXP-0.1.2.zip` · SHA-256 `b07eea46c1396af7a76bea0d48d291c125816a4e73b7abafbc51d5792305dd27`

### Added / changed
- Pin the larger HUD to the top-center UI layer at `TOOLTIP` strata, explicitly set full alpha, and use `SetColorTexture` with a legacy texture fallback.
- Reset old saved position, dimensions, and visibility once on upgrade to guarantee a clean visible default.
- Add `/xp status` for frame visibility and dimensions.

### Verification
- `python3 tools/lua_harness/run_levelxp.py` passes formatting and HUD startup/migration checks in simulation.
- Still requires confirmation in the live client.

---

## LevelXP 0.1.1 — 2026-12-03 — "High-visibility bordered HUD"

**Status:** candidate; formatting and HUD simulation checks pass; not verified in a live client · **Addon:** Level XP 0.1.1
**Package:** `release/LevelXP-0.1.1.zip` · SHA-256 `c80fb5e63c08f9ba44454179cd5e72fc181d054134d85560c01a9104ee71b42f`

### Added / changed
- Replace the fragile one-pixel backdrop with an opaque, self-contained HUD with a thick cyan border, clear `LEVEL XP` header, live progress bar, and dialog-strata layering.
- On first load after upgrade, promote older saved dimensions to 460×92 and show the HUD once, resetting any stale hidden state. Later `/xp hide` choices remain saved.

### Verification
- `python3 tools/lua_harness/run_levelxp.py` passes formatting, visible-at-login, migration, border-texture, and current-XP-text checks in simulation.
- No in-client appearance or API behavior verification.

---

## v0.7.58 — 2026-12-03 — "Standalone Level XP display"

**Status:** candidate; Lua formatting and package smoke-tested; not verified in a live client · **Addon:** Level XP 0.1.0
**Package:** `release/LevelXP-0.1.0.zip` · SHA-256 `8e44d37a4a06879bb6a58e2a6fa9528ab817c3479227c3980223113fe3ce6400`

### Added / changed
- Add a separate minimal addon with a movable/resizable display showing rounded level progress and exact XP remaining (for example, `37% - (12,345 XP to level up)`).
- Persist display position, size, lock state, and visibility; add `/xp` commands for toggle, show/hide, lock/unlock, help, and reset.

### Verification
- `python3 tools/lua_harness/run_levelxp.py` passes normal, near-level, zero-XP, and unavailable-cap cases; package integrity checked.
- No in-client appearance or API behavior verification.

---

## v0.7.57 — 2026-12-03 — "WarRoom 0.5.47: immediate recast after bobber withdrawal"

**Status:** candidate; 622/622 WarRoom and 52/52 Forever Companion simulation checks pass; in-client behavior not verified · **Addon:** WarRoom 0.5.47
**Package:** `release/WarRoom-0.5.47.zip` · SHA-256 `f2e1abf2c71f65d8c7fced4388272db8e515d68ca05836b5645bd7a71ee4b070`

### Added / changed
- React to Blizzard's soft-interact target-change event to restore Ready/Cast immediately after the bobber disappears; retain the existing polling fallback for clients that do not emit that event.
- Keep the previous catch and 30-second timeout behavior intact. A quick recast after pulling the bobber or moving away no longer waits for the full detection grace period when the target-change event is available.

### Verification
- WarRoom harness: **622/622**; Forever Companion harness: **52/52**. Simulated only.
- Live client event behavior remains unverified.

---

## v0.7.56 — 2026-12-03 — "WarRoom 0.5.46: reset when the bobber is withdrawn"

**Status:** candidate; 621/621 WarRoom and 52/52 Forever Companion simulation checks pass; in-client behavior not verified · **Addon:** WarRoom 0.5.46
**Package:** `release/WarRoom-0.5.46.zip` · SHA-256 `f0c342a883e2f2454b3b5f0ef163e72dad4fa58b9996f7b703d18d736ea2e615`

### Added / changed
- Monitor the soft-interact target after a successful cast; when the bobber is no longer available after its spawn grace period, return the timer to Ready and restore the configured key to Cast.
- Keep the previous catch and 30-second timeout behavior intact. Releasing the key after a manual bobber withdrawal or moving out of interaction range no longer leaves it stuck on Catch.
- Confirmed `/fstack` identifies the misplaced target display as Blizzard's `TargetFrame` (`TargetFrame.xml`), not a WarRoom frame.

### Verification
- WarRoom harness: **621/621**; Forever Companion harness: **52/52**. Simulations only.
- The client still needs to confirm soft-interact bobber-loss behavior.

---

## v0.7.55 — 2026-12-03 — "WarRoom 0.5.45: Fishing interaction, catch state and counts"

**Status:** candidate; 619/619 WarRoom and 52/52 Forever Companion simulation checks pass; live client behavior not verified · **Addon:** WarRoom 0.5.45
**Package:** `release/WarRoom-0.5.45.zip` · SHA-256 `5a29f74980169133bfcd1b2f1e0cb0434ba75080cf52165e43a7f0fcb7110538`

### Added / changed
- Route catch interaction through `INTERACTTARGET` with temporary soft-interact settings and restore only settings WarRoom changed.
- Count catches from localized self-loot messages and confirmed bobber loot windows; update the HUD and Fishing-tab totals from the same session data.
- Reset the timer and catch binding to Ready/Cast after a catch or after the bobber timeout; suppress the native cast bar for the pending bobber and restore it on resolution.
- Apply lure and attempt pole casting within the same secure macro press; protected in-client behavior still requires verification.

### Verification
- WarRoom harness: **619/619**; Forever Companion harness: **52/52**. Simulated only.
- No in-client results have been claimed.

---

## v0.7.54 — 2026-12-03 — "WarRoom 0.5.44: live hotkey, lure stage and cast timer"

**Status:** candidate; 617/617 WarRoom and 52/52 Forever Companion simulation checks pass; live client behavior not verified · **Addon:** WarRoom 0.5.44
**Package:** `release/WarRoom-0.5.44.zip` · SHA-256 `24180b885125819c69a415f301bd8b4f55eeb2715751a475ed36d038c11978de`

### Added / changed
- Read the actual current binding(s) for the Cast control on HUD refresh, keep the key label accurate after external rebinding, and move catch-mode overrides to the live binding.
- When no lure enchant is active, make the first keypress apply the selected/best lure; after the enchant appears, change the same binding to cast Fishing. An existing lure skips the application stage.
- Start the bobber timer on Fishing spell success, with a short channel-stop fallback, and ensure each new cast starts a fresh countdown. Revert to Cast after catch/failure resolution.

### Verification
- WarRoom harness: **617/617**; Forever Companion harness: **52/52**. Simulated only.
- Client behavior still needs testing. WoW does not permit the addon to issue the second protected cast automatically from the lure-use keypress; when no lure is active, press the same key again after the lure is applied.

---

## v0.7.53 — 2026-12-03 — "WarRoom 0.5.43: one-key cast/catch and live countdown"

**Status:** candidate; 614/614 WarRoom and 52/52 Forever Companion simulation checks pass; live client behavior not verified · **Addon:** WarRoom 0.5.43
**Package:** `release/WarRoom-0.5.43.zip` · SHA-256 `2f8ba20c68e28f9a0105f8d460af72a3e70f146ae266cafc708168b5f2a9aeac`

### Added / changed
- Hide the native casting bar only during the initial Fishing line cast; show a `CASTING` state, then begin the custom green 30-second countdown once the channel completes. The bar drains green and turns red only at timeout.
- Show `Catch: <key>` after the bobber is ready and route that key to Interact With Mouseover; restore `Cast: <key>` after loot or recognized failure.
- Make the Cast macro strictly `/cast Fishing`; apply lure separately so the keypress can never be consumed using a lure instead of casting.
- Recognize Fishing spell ranks by spell name as well as spell ID.

### Verification
- WarRoom harness: **614/614**; Forever Companion harness: **52/52**. Simulated only.
- The exact in-client cast-bar globals, mouseover bobber interaction and protected key override still need user testing.

---

## v0.7.52 — 2026-12-03 — "WarRoom 0.5.42: Cast styling and bobber hotkey interaction"

**Status:** candidate; 612/612 WarRoom and 52/52 Forever Companion simulation checks pass; live rendering/protected actions not verified · **Addon:** WarRoom 0.5.42
**Package:** `release/WarRoom-0.5.42.zip` · SHA-256 `c0cce2c7edc66f90f05aa7980f60d3153d389fbdcbe3ff5dab9e91ce0aa6e74b`

### Added / changed
- Style Cast with the same dark bordered-box treatment as the other Fishing HUD boxes and show the configured key in its single-line label.
- While a cast is pending, override the selected key to interact with the bobber under the mouse instead of recasting; restore its normal Cast binding after loot, failure, or the 90-second safety expiry. Keep interaction mode after the 30-second visual meter expires because the bobber may remain available.
- Treat the yellow bite-window cue as an estimate; the addon cannot detect the splash itself.

### Verification
- WarRoom harness: **612/612**; Forever Companion harness: **52/52**. Simulated only.
- Live client rendering and protected action behavior still require in-game verification.

---

## v0.7.51 — 2026-12-03 — "WarRoom 0.5.41: fishing meter and four-box HUD"

**Status:** candidate; 609/609 WarRoom and 52/52 Forever Companion simulation checks pass; live layout/timing not verified · **Addon:** WarRoom 0.5.41
**Package:** `release/WarRoom-0.5.41.zip` · SHA-256 `1388f4323fd4c48e0eb5173085604a50cffeb76e56ee85b3c4d0da2af602570d`

### Added / changed
- Use four aligned boxes for Cast, lure, Fishing-food and Water Walking status/timers. Move ready/zone below the meter on the right; remove pole details and the bottom-right shortcut prompt.
- Drive a 30-second cast meter from fishing spell events: green draining bar, yellow estimated last-half bite window, red timeout; bright green after recorded catch.
- A true bobber-splash event is not exposed by the client's public addon API, so the yellow cue is an estimate, not guaranteed bite detection.

### Verification
- WarRoom harness: **609/609**; Forever Companion harness: **52/52**. Simulated only.

---

## v0.7.50 — 2026-12-03 — "WarRoom 0.5.40: full-width Cast control and timer rows"

**Status:** candidate; 606/606 WarRoom and 52/52 Forever Companion simulation checks pass; in-client rendering not verified · **Addon:** WarRoom 0.5.40
**Package:** `release/WarRoom-0.5.40.zip` · SHA-256 `abe7ffb04e352ed791e40e6ccb84d3835bd18b62af567a5bbbab41cc723632b5`

### Added / changed
- Stretch button state textures to the full clickable rectangle and constrain the short Cast label to a centered, single-line width.
- Separate fixed-width lure, pole and effect lines; show the lure name with its active countdown and keep food/water-walking durations right aligned.

### Verification
- WarRoom harness: **606/606**; Forever Companion harness: **52/52**. Simulated only.

---

## v0.7.49 — 2026-12-03 — "WarRoom 0.5.39: Fishing HUD cleanup and effect timers"

**Status:** candidate; 604/604 WarRoom and 52/52 Forever Companion simulation checks pass; client aura/action behavior not live-verified · **Addon:** WarRoom 0.5.39
**Package:** `release/WarRoom-0.5.39.zip` · SHA-256 `164c6c1fea4d39da732585c74646a2007b51e8f065d09dc40f94b8227c08c81b`

### Added / changed
- Keep a single short Cast button; remove the separate lure button and align status text on non-overlapping rows.
- Display main-hand lure enchant time remaining and retain the apply-if-missing-then-cast macro.
- Show right-aligned Fishing-food skill buffs and Water Walking auras with time left when detectable through client aura APIs.

### Verification
- WarRoom harness: **604/604**; Forever Companion harness: **52/52**. Simulated only.

---

## v0.7.48 — 2026-12-03 — "WarRoom 0.5.38: Fishing HUD startup and access fix"

**Status:** candidate; 603/603 WarRoom and 52/52 Forever Companion simulation checks pass; not live-client verified · **Addon:** WarRoom 0.5.38
**Package:** `release/WarRoom-0.5.38.zip` · SHA-256 `ec2667f13fd5aa68cd8ff58c92bad1e43397a36683e3425588ce71210f95f532`

### Added / changed
- Force the compact HUD visible on login, ignoring stale saved hidden-state values; print an initialization error if the HUD cannot be built.
- Add direct show/hide/toggle commands and make the bare fishing command open both the HUD and Fishing page. Hiding lasts only until next login.
- Guard resize calls for client API compatibility.

### Verification
- WarRoom harness: **603/603**; Forever Companion harness: **52/52**. Simulated only.

---

## v0.7.47 — 2026-12-03 — "WarRoom 0.5.37: resizable Cast/Catch Fishing HUD"

**Status:** candidate; 600/600 WarRoom and 52/52 Forever Companion simulation checks pass; live-client action/binding behavior still needs testing · **Addon:** WarRoom 0.5.37
**Package:** `release/WarRoom-0.5.37.zip` · SHA-256 `9ee5ec1556ae8365383ccdcf74b8afd02ab8a7dec4aa2f345d5f040eb500c51a`

### Added / changed
- Enlarge the compact HUD, make it user-resizable with a saved size and slash command, remove decorative item icons, and label the two buttons as Cast / Auto Lure.
- When no main-hand temporary enchant is active, have the secure Cast macro apply the best available lure to slot 16 before casting; expose a separate Apply Best Lure action.
- After cast, temporarily bind the chosen hotkey to WoW's Interact With Mouseover action. Hover the bobber and press the same key to catch; loot, failure, loot-window close or timeout restores casting.
- Keep WoW protected-action limits: the on-screen button casts but cannot click a world bobber; the catch part is done by the key while the bobber is under the pointer.

### Verification
- WarRoom harness: **600/600**; Forever Companion harness: **52/52**. Simulated only. Live-client confirmation remains outstanding.

---

## v0.7.46 — 2026-12-03 — "WarRoom 0.5.36: compact Fishing control and catch tracking"

**Status:** candidate; 594/594 WarRoom and 52/52 Forever Companion simulation checks pass; not verified in the live WoW client · **Addon:** WarRoom 0.5.36
**Package:** `release/WarRoom-0.5.36.zip` · SHA-256 `2999fc1a3860935d76e66f491c38bf99f89297e6e422e671ef90e7753fae7e48`

### Added / changed
- Add an always-on compact, draggable control with Fishing skill/progress, zone, session counters, pending-bite timer, equipped pole and best-known lure status.
- Add native secure cast and lure buttons plus configurable hotkeys. Ctrl+F is assigned only if it is free. WoW's protected-action model still requires player clicks; applying a lure may require the follow-up target click on the pole.
- Count Fishing cast events from SENT/START/CHANNEL_START/SUCCEEDED and extend linked self-loot attribution to 90 seconds. Keep generic item-link tracking, including unfamiliar fish IDs, one catch per cast.

### Verification
- WarRoom harness: **594/594**; Forever Companion harness: **52/52**. Simulated only. The reported in-client missed catch requires a client-side retest; no client is available in this workspace.

---

## v0.7.45 — 2026-12-03 — "WarRoom 0.5.35: first live Fishing HUD"

**Status:** candidate; event tracking, gear/lure actions and panel rendering simulated, not live-client verified · **Addon:** WarRoom 0.5.35
**Package:** `release/WarRoom-0.5.35.zip` · SHA-256 `38dcfb5824548ba645dcd280213859a76ab3f89f0e9755f9949e7f0e8f719790`

### Added / changed
- Add Fishing as a default WarRoom tab with nine subtabs: HUD, Smart Gear, Master Chef, Catch Journal, Stats & Goals, Field Guide, Audio & Loot, Masteries/Places, and More.
- Track player Fishing spell casts and linked self-loot into per-session, lifetime, per-item, per-zone, and 12-session history records. One fishing cast counts as at most one catch even when loot arrives in separate messages.
- Read live Fishing/Cooking skills; scan recognized poles, Fishing gear and lure items; recommend catalogued bonuses, let the player select/use lures or request an out-of-combat equip, and block gear actions in combat.
- Import independently authored Fishing reference pages from `data/catalog/forever_fishing.json`. Crafting, voice audio and global auto-loot modification remain out of scope for this initial WarRoom increment.

### Verification
- WarRoom harness: **587/587** checks; Forever Companion harness: **52/52** checks. Simulated only; live-client Fishing events and protected item actions still need user testing.

---

## v0.7.44 — 2026-12-03 — "Forever Companion 0.2.3: Forever Fishing reference tabs"

**Status:** candidate; factual reference summaries and UI smoke-tested, not live-client verified · **Addon:** Forever Companion 0.2.3
**Package:** `release/ForeverCompanion-0.2.3.zip` · SHA-256 `2234df1265770c57988a7aa034508464fee35b96bb11315165aff8dcb719e863`

### Added / changed
- Add a generated Forever Fishing reference catalog with nine topic pages covering one-button casting/recast, fishing gear/lures, Master Chef and camps, catch journal/mastery, stats/goals, field guide, audio/loot, masteries/locations, and related features.
- Add the Fishing top-level tab with topic subtabs and a Zone Data subtab that retains the prior fishing/wreckage panel.
- Store the independently authored reference model in `data/catalog/forever_fishing.json`; source code, original documentation, artwork, and UI from the supplied addon are not incorporated.

### Verification
- The Lua harness passes **52/52** checks, including rendering each Fishing subtab and retaining the Zone Data view. This is simulated, not live-client acceptance.

---

## v0.7.43 — 2026-12-03 — "WarRoom 0.5.34: open character panel for target items"

**Status:** candidate; bank transfers live-confirmed, CharacterFrame behavior awaits live test · **Addon:** WarRoom 0.5.34
**Package:** `release/WarRoom-0.5.34.zip` · SHA-256 `a2db0b7e29b859db5b53b2d003c466b18d6937ef23fdec3e8b510a4a3b784a45`

### Fixed / changed
- After secure `/use`, inspect the client's enchanting/item-targeting state. If active and out of combat,
  show `CharacterFrame` with `ShowUIPanel` so the equipped weapon/gear can be selected.
- Do not toggle an already-open CharacterFrame. Ordinary consumables do not open it; no item IDs are
  hard-coded. Fall back to the older `SpellCanTargetItem` predicate if needed.
- Preserve the existing secure item-use and live-accepted bank transfer routes.

### Evidence and acceptance gate
- The user confirmed all existing behavior, including bank right-click transfers, works correctly.
- The harness tests Bright Baubles, a sharpening stone, already-open menu behavior, and a normal
  consumable: **560/560 WarRoom + 47/47 general** (simulated only).
- Verify in the live client that Baubles and a sharpening stone open CharacterFrame, and that normal
  consumables do not unexpectedly open it.

---

## v0.7.42 — 2026-12-03 — "WarRoom 0.5.33: secure native bank-transfer candidate"

**Status:** candidate; native Blizzard transfer behavior confirmed by user, WarRoom proxy not live-verified · **Addon:** WarRoom 0.5.33
**Package:** `release/WarRoom-0.5.33.zip` · SHA-256 `6c2dc911b62caae8a307286b97f4ea61d2f941145103cfeab6e6033c36b6ff9a`

### Fixed / changed
- Bank slot right-click uses a secure macro `/click` to an addon-owned proxy created from
  `ContainerFrameItemButtonTemplate`. No direct protected item-transfer API is called.
- Transfer diagnostics require both the source stack to decrease/disappear and the intended
  destination-side count of that item to increase. Failure/no-op remains explicitly unverified.
- The harness simulates bag→bank and bank→bag, partial-stack merge, and a full target on both sides.

### Evidence and acceptance gate
- The user confirmed right-click transfers in the native client bank UI work in both directions.
- WarRoom's proxy implementation still needs live verification: test an actual destination change
  for bag→bank and bank→bag, including a stack. Do not count pickup, use, unchanged contents, or
  harness-only moves as acceptance.
- **556/556 WarRoom + 47/47 general harness checks pass** (simulated only).

---

## v0.7.41 — 2026-12-03 — "WarRoom 0.5.32: stable bank rows, quiet exact-slot use"

**Status:** partially live-verified; bank right-click transfer unresolved · **Addons:** ForeverCompanion 0.2.2 +
**WarRoom 0.5.32**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.32.zip`
**WarRoom sha256:** `1cd59b9d6809ca99238ff461da60d7de8b73e6cba93d5b59aac214146247007a`

### Fixed / changed
- Stable 48-slot main bank + purchased empty 12-slot bank bag `#7`; the container order no longer
  changes when item counts change. Phantom 16-slot responses from other IDs and decoy container `-1`
  are excluded from the verified client layout and snapshot.
- Closing only WarRoom's bank pane keeps Blizzard's `BankFrame` transparent and mouse-disabled for
  the remainder of the bank visit. It is restored on `BANKFRAME_CLOSED`/logout, not pane close.
- Explicit item use uses a fixed exact bag/slot secure macro; unchanged item slots are diagnosed
  quietly without adaptive `/use` spelling changes or chat spam.
- While banking, right-click transfer is **reported unavailable**, not emulated by `/use` or pickup.
  The client has not exposed a safe transfer route. Drag/drop and left-pickup remain available.

### Live evidence and remaining acceptance gate
- The latest user live report confirms scroll use, Craftsman's Writ right-click behavior, food
  consumption, Bright Baubles right-click behavior, item switching after a bad attempt, no extra
  black spaces, no error/chat spam or visible macro behavior, and stable bank placements.
- **Bank right-click transfer remains unresolved/in question.** Do not infer success from stable slot
  placement; confirm an actual move to the intended destination in each direction.
- Bank-slot purchases remain unproven; protected `PurchaseBankTab()` is not called.
- 549/549 WarRoom + 47/47 general harness checks are simulated only and are separate from the live
  evidence above.

---

## v0.7.40 — 2026-12-03 — "WarRoom 0.5.31: the bank stays alive, and /use starts with the name"

**Status:** live candidate (not live-accepted) · **Addons:** ForeverCompanion 0.2.2 +
**WarRoom 0.5.31**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.31.zip`
**WarRoom sha256:** `384799e9ecd628a7e55200c15c400a5a377dd8d534a7ccfccd13e368b74278e8`

### Fixed
- **The bank opening.** 0.5.30's direct `BankFrame:Hide()` ended the live bank session, so neither
  bank window opened. BankFrame now stays shown and is made transparent with the mouse off; its
  curtain is not created. Alpha and mouse are restored on pane close, `Bank slots…`, bank close,
  and logout. The bank containers stay readable and there is no black side block.
- **The first `/use` spelling.** The plain item name is now first (`/use <name>`), avoiding the
  raw link's `Unknown macro option`. The exact slot, `item:<id>`, and link remain fallbacks.
- **The purchase limitation is stated with the new cost.** The alpha hide can taint Blizzard's
  own Purchase button; `bank purchase:` says so. `PurchaseBankTab()` remains protected and is
  never called.

### Verified
- 545/545 WarRoom checks + 47/47 general checks (simulated; **not** live acceptance).
- Bag-bar/micro-menu exclusions and the 108-slot bank layout remain unchanged.

---

## v0.7.39 — 2026-12-03 — "WarRoom 0.5.30: hide the bank, leave the bag bar, eat on click one"

**Status:** live-rejected bank hide · **Addons:** ForeverCompanion 0.2.2 +
**WarRoom 0.5.30**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.30.zip`
**WarRoom sha256:** `83d013fe28b390726536c33ba57fe3bae605705f6dfde1d0aadbfc6feaa264c0`

### Fixed
- **The bottom-right black cover.** `BagsBar`, `MicroButtonAndBagsBar`, and
  `ContainerFrameBagsBar` are no longer curtain candidates; they are not the backpack. Numeric
  `ContainerFrame` matching also stops `UIWidgetTopCenterContainerFrame` from being covered.
- **The Blizzard bank window and its black side block.** `BankFrame` is now hidden directly while
  WarRoom's bank pane is open, instead of being left visible beside a curtain. It is restored on
  pane close, `Bank slots…`, and logout; `BANKFRAME_CLOSED` does not show it again.
- **The first-click food failure.** The live client rejected `/use <item link>` as an unknown
  macro option, then ate with `/use bag slot`. The slot form is now first, with `item:<id>` and
  link as fallbacks, so the first right click is the one that eats.

### Verified
- 545/545 WarRoom checks + 47/47 general checks (simulated; **not** live acceptance).
- Bank snapshots, the 108-slot layout, and the protected-purchase limitation are unchanged.

---

## v0.7.38 — 2026-12-03 — "WarRoom 0.5.29: the black screen was one rectangle too many"

**Status:** live-rejected presentation · **Addons:** ForeverCompanion 0.2.2 +
**WarRoom 0.5.29**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.29.zip`
**WarRoom sha256:** `115e34b38ce6f455b0a56e65d20a2831f5525ad82c977656c89a0037dc436132`

### Fixed
- **The black layer over the game.** The old curtain took the union of a client window and every
  visible descendant. A screen-sized child or children in opposite corners made that union the
  whole screen. Curtains now cover bounded regions: screen-sized targets contribute their
  children, nearby children merge, separate panels stay separate, and no single curtain exceeds
  60% of the screen.
- **The residual Blizzard bank window.** Top-level discovery matches bank/bag/backpack/
  container-frame names anywhere in the name, so `BlizzardBank...` is covered. WarRoom's own
  frames are never candidates. Client bank/bag frames are still only read, never hidden, shown,
  faded, moved, written to, or hooked.

### Added
- **`/wr curtains` and `/wr windows`** — live curtain geometry and visible top-level window
  geometry for a live report that does not depend on guessing from screenshots.

### Verified
- 544/544 WarRoom checks + 47/47 general checks (simulated; **not** live acceptance).
- Secure item use (food live-confirmed in 0.5.28), X-close, the 108-slot bank layout, and the
  protected-purchase limitation are unchanged.

---

## v0.7.37 — 2026-12-03 — "WarRoom 0.5.28: the pane was never built, and the key was
not ours"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.28**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.28.zip`
**WarRoom sha256:** `af7f43136895b1fa598675933d5a58f9ee1468b046420f532773cd7fbf57d144`

### Fixed
- **A saved `leaveClientBags` trial flag is cleared after SavedVariables load.** 0.5.27 reset it
  at file scope, before the client replaced the table with the saved one, so B and the bank were
  still the client's. `InitDB()` now clears it and `bagsClientReset = 3`; the bag watcher runs
  the reset on `ADDON_LOADED` and takes the bag keys afterwards.
- **`/wr bags` and `/wr bag` are always the way back to WarRoom's pane**, clearing client mode
  and rewrapping the bag keys before toggling.
- **Secure slot buttons are built out of combat before the first B press.** The watcher builds
  on login/entering world and `PLAYER_REGEN_ENABLED`; a combat request defers the build instead
  of caching a button whose `SetAttribute` was refused.
- **The secure-template error is evidence.** `SecureButton` records the actual `CreateFrame` or
  `SetAttribute` error rather than the generic "no SecureActionButtonTemplate" guess.

### Added
- **`secure templates` in `/wr diag`** — combat state and create/attribute results for the
  secure-looking templates, so the next live report distinguishes "missing" from "refused in
  combat" and from "created but cannot hold an attribute".

### Verified
- 535/535 WarRoom checks + 47/47 general checks (simulated; **not** live acceptance).
- The bank layout and bank-purchase limitation are unchanged.

---

## v0.7.36 — 2026-12-03 — "WarRoom 0.5.27: the macro runs on the right edge, and the
client's windows stay away"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.27**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.27.zip`
**WarRoom sha256:** `6dc575d061d983a4c6be636a355bc6b401c50482813cf4e5568de323c7cfe95a`

### Fixed
- **The right-click macro is armed for both attribute pairs and both right edges.** Both
  `type`/`macrotext` and `type2`/`macrotext2` carry it, `RightButtonDown` and `RightButtonUp` are
  registered, and `useOnKeyDown = false`. The cvar can choose which edge runs it; it cannot skip
  the macro. The left button remains unregistered.
- **The macro is one `/use`, not three**: the item's link, then the exact bag/slot, then the next
  spelling only if the previous one ran and did not consume. The probe is the second line, so the
  diagnostic can distinguish "the client did not run the macro" from "the macro ran and `/use` did
  nothing".
- **B toggles and the red X stays closed.** Client globals are restored while the client's own
  close functions run (every path: `CloseAllBags`, `CloseBackpack`, `CloseBag`), and a dismissed
  pane is never reopened by the ticker. A client window the close functions cannot put away is
  covered instead.
- **The original bank UI is covered, not written to.** The curtain takes the client's own strata,
  goes above the highest child, covers tabs/bag bars outside the window rectangle, and follows it.
  `BankFrame` is never hidden, shown, faded, moved or hooked — which is what ends the bank session
  or taints its Purchase button.

### Added
- **`bank purchase:` in `/wr diag`** — `PurchaseBankTab()` is protected, WarRoom never calls it,
  and the supported route is the client's own Purchase button after `Bank slots…`. A client that
  blocks its own button is reported as not allowing bank-slot purchases.
- **`bag keys:` in `/wr diag`** — how many bag-key globals are WarRoom's, how many client
  originals are saved, whether the pane was dismissed, and whether a client bag window is still on
  screen.

### Verified
- 531/531 WarRoom checks + 47/47 general checks (simulated client; **not** live acceptance).
- Bank layout unchanged: 108 slots = 48 carried + 48 bank + the bought empty 12-slot bag; `-1`
  stays hidden.

---

## v0.7.35 — 2026-12-03 — "WarRoom 0.5.26: the right click is our own secure button"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.26**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.26.zip`
**WarRoom sha256:** `9271bfed36a0de288b5557f97e43c710ebfa9a1f2fab0afc56c825ae4e65c05a`

### Fixed
- **The right click is WarRoom's own secure slot button.** `type = "macro"` on the slot the
  player actually clicks, registered for `RightButtonUp` only. 0.5.25 armed `type2` and hooked
  our handler after the client's; the probe proved the client never ran that macro.
- **The left button still picks the item up** — it is not registered for clicks, and an insecure
  `OnMouseUp` does the `PickupContainerItem`.
- **The client's bank UI no longer sits on top of ours at the bank**: `BankFrame` and the bag
  windows are hidden while the pane is the bank, and restored on pane close, bank close and
  logout.

### Added
- **The honest use verdict.** `/wr diag` now distinguishes "the client did not run the armed
  macro — this client does not permit addon-driven item use" from "the client ran the armed
  macro, but its `/use` did nothing".
- **`bank window:` in `/wr diag`** — which client windows are hidden and that they are restored
  on close.

---

## v0.7.34 — 2026-11-27 — "WarRoom 0.5.25: the bank's phantom container"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.25**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.25.zip`

### Fixed
- **The phantom 32 bank slots are gone**: a bank container with nothing in it is not drawn (the
  client's `-1` answers 32 free slots and refuses deposits).
- **An empty but real bank bag is drawn**: a bag the client answers free slots for is part of the
  bank even with nothing inside it.
- **`/wr use` no longer pops the block window**: it reports instead, and `/wr use force` is the form
  that tries the protected API mechanisms (once each).

### Added
- **The armed macro reports itself** (`/click WarRoomSecureProbe` as its first line), so
  `/wr diag` can say whether the client ran it — and it also carries `/use <bag> <slot>`, the oldest
  form of the command.

---

## v0.7.33 — 2026-11-27 — "WarRoom 0.5.24: the secure action was armed into a replaced script"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.24**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.24.zip`

### Fixed
- **The secure action finally runs.** `SecureActionButtonTemplate` executes its attributes from its
  *own* OnClick script; WarRoom had been setting its handler over that script since 0.5.16, which
  left every armed action inert (`type2 = "item"`, then `type2 = "macro"`). The click is hooked now,
  so the client performs `/use <item link>` and our handler only reads the result afterwards.
- **`/wr use` no longer re-raises a block** the client has already popped: the mechanism is reported
  as skipped with the action it was blocked on.
- `/wr diag` reports whether the slot buttons are secure and how our click is attached.

---

## v0.7.32 — 2026-11-27 — "WarRoom 0.5.23: the client's own macro wording"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.23**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.23.zip`

### Fixed
- **The armed macro is the item's link** (`/use |cff…|Hitem:…|h[Name]|h|r`), not `/use item:<id>`,
  which this client's older macro engine does not resolve.
- **The stock bag window that opened over ours**: this client opens a *combined* bag frame, which
  the hide loop never covered. It is now hidden and closed with the client's own close functions.
- **The bag key originals are saved once** — the second takeover saved our own wrapper, so "close
  the client's bags" closed our pane.
- **The bank is drawn in the client's order** (the container with the items first): `80 slots ·
  48 + 32` instead of 32 empty slots at the top of a filled bank.
- `FindClientButton` no longer mistakes a mail attachment button for a bag item button.

---

## v0.7.31 — 2026-11-27 — "WarRoom 0.5.22: the right click is the player's"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.22**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.22.zip`

### Fixed
- **Right click uses the item, as the client**: every bag slot is a secure action button armed with
  `/use item:<id>`, so a real click is the client's own macro and not an addon call — no protected
  API call of ours, no "blocked" pop-up. A click the client ignores is reported in its own words.
- **`BANK 80 slots · 32 + 48 in bank bags`**: a bank-bag container that repeats the player's own
  bags (80%+ of their items) is not a bag, and a bank bag only counts when the client says one was
  bought (`GetBankBagSlotCount`). `/wr diag` prints both facts per container.

---

## v0.7.30 — 2026-11-27 — "WarRoom 0.5.21: the bank bag the window does not draw, and a bag window the client can keep"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.21**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.21.zip`

### Fixed
- **`BANK 80 slots` for a bank with no bank bags**: a bank-bag slot is counted only when the
  client's own bank window draws an item button for it, or when the container holds an item. A
  texture, an item link, a claimed size and a free-slot count are all invented for locked slots on
  this client, and no longer add up to a bag.
- `/wr diag` gained a per-bank-bag line and the count of item buttons the client's window draws.

### Added
- `/wr bags client` — the client's own bag window opens, untouched, and WarRoom's pane follows it.
  Untouched client frames are the prerequisite for right click being allowed to use an item.

---

## v0.7.29 — 2026-11-27 — "WarRoom 0.5.20: the client's own button, and a trial that answers"

**Status:** shipped · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.20**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.20.zip`

### Fixed
- **`BANK 80 slots` is gone**: a bank *visit* starts at `BANKFRAME_OPENED`, not at `IsShown()`. The
  pane used to be laid out in the gap between them, where the client still claims 80 slots for a bank
  of 32. The drawn row count is also part of the bank signature now, so a stale caption corrects
  itself within half a second instead of standing.
- **A fourth way in**: press the client's own item button (`ContainerFrame<bag+1>Item<slot>`)
  instead of guessing an API's shape.

### Added
- `/wr use` — one item, every way in, what this client answers to each (and what
  `C_Container.UseContainerItem` returns).
- `/wr use openbag` — keep the client's own bag window open, for clients that only accept a use
  while it is.

---

## v0.7.28 — 2026-11-27 — "WarRoom 0.5.19: the API first, from the click itself"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.19**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.19.zip`

### Fixed
- **Right-click uses the item**: `C_Container.UseContainerItem` first, called inside the click the
  player made, then `UseContainerItem`, then `UseItemByName`, then Blizzard's handler. The 0.5.18
  order ran the handler (and its shims) first, which tainted the addon and got the API call refused.
- **No more taint**: nothing is written into `AuctionHouseFrame`, `MerchantFrame`, `ItemButtonUtil`,
  `C_*` tables, `BankUtil_*` or `BankFrame` — the shims that did it are deleted.
- **The slot button carries no secure action**: this client ignored the armed `type2="item"`, so the
  click handler is ours again on every client, and each action happens exactly once.
- **`BANK 80 slots` was a stale caption**: a bank bag needs a link or contents (a texture alone is
  not evidence), and the drawn slot count is now part of the bank signature the ticker watches.
  `/wr diag` prints `pane N slots` beside the measured number.

### Noted
- `PurchaseBankTab()` stays untouched: WarRoom never writes into the client's bank window, and
  never did after 0.5.18 removed the last hook and the `GetActiveBankType` write.

---

## v0.7.27 — 2026-11-27 — "WarRoom 0.5.18: the client does the use, and never touch the bank window"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.18**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.18.zip`

### Fixed
- **The client performs the use**: the slot button is a secure action button armed
  `type2="item"` / `item="<bag> <slot>"`. Insecure `UseContainerItem` is blocked outright on this
  client (`this client protects UseContainerItem()`), so this is the only door.
- **The secure click is verified**: the stack is noted on `OnMouseUp` and checked a frame later; if it
  did not move, the cascade takes the item.
- **Blizzard's bank window is never touched** (no alpha, no hide, no show) — that taint was why
  `PurchaseBankTab()` was blocked and slots could not be bought.
- **A bank bag needs a real equipped bag** (an item link, not just a texture), and a container that
  repeats another container's items is a mirror: no more `BANK 80 slots` for a 32-slot bank.

### Added
- **A view per bag kind** (`bags`, `bank`, `guild`): columns, scale and place, all separate.
  `/wr bagviews`, `/wr bagviews bank columns 16`, `/wr bagviews reset`.

---

## v0.7.26 — 2026-11-27 — "WarRoom 0.5.17: the branch that kills the handler, muted"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.17**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.17.zip`

### Fixed
- **The auction branch no longer kills the right click.** On this client the handler died at
  `ContainerFrame.lua:1554` (`AuctionHouseFrame:SetPostItem`) before it could use the item; the
  auction and merchant windows are muted for the length of the call and restored afterwards.
- **The handler's other dependencies are supplied when missing** (`BankUtil_IsAccountBankDepositRefundable`,
  `ItemButtonUtil`, `C_ItemSocketInfo`, `C_MountJournal`, `C_GameRules`, `C_Spell`), and the bank type
  it reads from the bank window.
- **The five-argument `C_Container.UseContainerItem` shape** is tried, and the stack is checked in the
  same click, so a silent no-op falls through instead of being believed.
- **A second button shape** — the client's own `ContainerFrameItemButtonTemplate` — when a plain
  button is ignored.

---

## v0.7.25 — 2026-11-27 — "WarRoom 0.5.16: the overlay goes, the click comes back"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.16**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.16.zip`

### Fixed
- **No secure overlay**: it swallowed the left click and the drag, so the bag could not be used at
  all. The slot button keeps every click; the right click runs the four-mechanism cascade.
- **A use is believed only when the stack moves**, and the report is one line, once.
- **Bank bags are drawn only when a bag is equipped there** (Bagnon's `ContainerIDToInventoryID` +
  `GetInventoryItemTexture`), so `/wr bankslots 58` is exactly 58 cells and `auto` stops claiming
  90 / 114 / 116.

---

## v0.7.24 — 2026-12-03 — "WarRoom 0.5.15: the secure button must not be ours to script"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.15**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.15.zip`

### Fixed
- **A script-free secure overlay does the right click** (`type2="item"` + plain `item`/`bag`/`slot`):
  a single insecure script on a secure frame taints it, which is what defeated every earlier attempt.
- **Bank bags are shown only when they hold an item**, so a pinned bank is exactly its size (58, not
  116).

---

## v0.7.23 — 2026-12-03 — "WarRoom 0.5.14: use an item the way Bagnon does"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.14**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.14.zip`

### Fixed
- **Using an item calls `ContainerFrameItemButton_OnClick`** — Blizzard's own bag-slot handler, the
  call Bagnon makes on this client — and checks the slot in the same click.
- **A right-click macro is armed with `macrotext` as well as `macrotext2`** (FrameXML reads the plain
  name).
- **The bank is found, not assumed**: containers `-1/-3/-5/-6/-2` are probed for the one holding the
  items, which is what `bank size: … + 0 items` was pointing at.

---

## v0.7.22 — 2026-12-03 — "WarRoom 0.5.13: the bank cannot be smaller than its last item"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.13**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.13.zip`

### Fixed
- **The bank's size is inferred from evidence**, not asked for: free slots + readable items, and
  never fewer than the last slot holding an item — on a client that answers 90, then 32, for a bank
  of 58.
- **The grid follows the bank while it is open**, and `/wr bankslots <n>` pins the size when a client
  lies about everything (`/wr bankslots auto` undoes it).
- `/wr diag` explains the number in one line (`bank size: … last item in 58 · honest 58`).

---

## v0.7.21 — 2026-12-03 — "WarRoom 0.5.12: the smallest answer is the container"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.12**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.12.zip`

### Fixed
- **The bank grid is the size of the bank**: every slot source is compared and the smaller positive
  answer wins, so a shim claiming 90 no longer draws 32 cells nobody can use.
- **An under-reporting source cannot shrink a bank that has items**, and **no free-slot answer never
  means the claimed maximum**.
- `/wr diag` prints which source claimed what, so the next report is one line.

---

## v0.7.20 — 2026-12-03 — "WarRoom 0.5.11: the use is a macro"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.11**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.11.zip`

### Fixed
- **Using an item right-clicks through a macro** (`/use <name>`), so the client performs the action
  itself on clients where the container use functions do not exist at all.
- **One click consumes one item** — no second, invisible use behind the macro.
- **The bank keeps the size it had while open**: a closed bank is never re-measured.

---

## v0.7.19 — 2026-12-03 — "WarRoom 0.5.10: the button you click is the secure button"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.10**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.10.zip`

### Fixed
- **Using an item is a secure click on the slot the player clicked** (the template's OnClick hooked,
  not replaced), verified on the next tick before the API cascade takes over.
- **The bank grid and snapshot use the slots the player owns**, not the maximum the client claims.
- **Closing the bags at the bank closes the bank**, including via Escape and the X button.
- **Shift price lines are measured and wrapped** even on clients that measure hidden font strings
  as zero; the tooltip never has to grow, so nothing is drawn outside it.

---

## v0.7.18 — 2026-12-03 — "WarRoom 0.5.9: a bank that stays open, four ways to drink a potion"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.9**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.9.zip`

### Fixed
- **The client's bank frame is never hidden** — it is left shown and invisible, so the bank session
  (and its slot data) survives while our window is the only one on screen.
- **The bank pane knows whether it is live**: the state comes from `BankFrame:IsShown()`, not from a
  flag that could stick.
- **The bank fills itself in**: a ticker re-reads it while open, so the empty first draw is gone.
- **Right click uses items through whichever of four mechanisms the client accepts**, believed only
  when the stack goes down; a silent refusal is dropped for the session.
- **Shift prices wrap to the tooltip's own width**, so nothing is drawn outside the border.
- **The Rebuild button is removed**; Reload is the button and Bags took its place.

---

## v0.7.17 — 2026-12-03 — "WarRoom 0.5.8: items that can be drunk, a banker that opens the bank"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.8**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.8.zip`

### Fixed
- **Right click drinks, eats and uses**: the use is a hidden secure `type="item"` click (with `bag`
  and `slot`) instead of the protected `UseContainerItem` call that triggered the Blizzard pop-up.
- **The banker opens the bank**: gossip selection is protected on modern clients, so the player's
  click is what opens it — WarRoom names the option, never re-tries after a refusal, and its own bank
  window takes over on `BANKFRAME_OPENED`.
- **Bank slots withdraw, they are never consumed.**
- **`/wr diag`** prints `use item:`, `banker gossip:`, `bank:` and `blocked by client:`.

---

## v0.7.16 — 2026-12-03 — "WarRoom 0.5.7: the bags move again"

**Status:** current · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.7**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.7.zip`

### Fixed
- **Dragging and right-click use work**: container actions are resolved through `C_Container` first
  (they are not globals on this client); `/wr diag` says which form each one resolved to.
- **Tooltip boxes follow their text** — re-laid out as soon as our lines change, so Shift is immediate.
- **Tooltips are no longer screen-wide**: only the tooltip's own lines are measured (460 px cap), and the
  duplicate item-name line is gone.
- **The bag bar under the money is removed**; money and free slots are 16 pt in a 62 px footer.
- **`/wr bank` draws the snapshot's icons** (the icon is saved with each snapshot item).
- **Starter gear is ignored from level 15**; **shields and off-hand frills** are no longer offered to a
  dual wielder.
- **The banker opens the bank on modern gossip windows** too; unmatched gossip is written to `/wr diag`.

### Added
- The shopping chips are drawn directly on the panel with a backing strip and captions, and
  **`/wr shop <rare|epic|helm|all>`** sets the same filter from chat.

### Tooling
- Stub models a modern client (namespace-only container actions, modern gossip, stale tooltip regions);
  harness 314 → **333 checks**, `run_harness.py` 47/47.

---

## v0.7.15 — 2026-12-03 — "WarRoom 0.5.6: shopping filters by quality and type"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.6**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.6.zip`

### Added
- **Quality chips** (All / Common / Uncommon / Rare / Epic) and **category chips** (All, Armor, Weapon,
  Helm, Shoulder, Chest, Hands, Waist, Legs, Feet, Wrist, Back, Neck, Ring, Trinket, Off-hand) on the
  Shopping tab; click to filter, click again to clear; the two stack and the active chip is lit.
- A filtered list is **sorted by price, cheapest first**; the header names the filter and the count, and
  each chip's tooltip says how many items it would leave.

### Fixed
- **Trinkets, rings, necks and cloaks are offered again** — they are class `Armor`, and the armour-tier
  check was rejecting them; the tier now applies only to body slots.
- Chips re-flow on resize and the list is placed under them (2 rows at default width, 3 at minimum).

### Tooling
- Harness 297 → **314 checks**; `run_harness.py` 47/47.

---

## v0.7.14 — 2026-12-03 — "WarRoom 0.5.5: mail from level 1, plate at 40"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.5**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.5.zip`

### Fixed
- **Armour tiers corrected**: mail is a level-1 tier for warriors, paladins, hunters and shaman; the
  only level gate on armour is **plate at 40**. The stray `MAIL_LEVEL = 40` rule is gone.

### Tooling
- Harness 293 → **297 checks** (level 3 → mail, 39 → mail, 40 → plate, hunter 10 → mail).

---

## v0.7.13 — 2026-12-03 — "WarRoom 0.5.4: readable prices, working bags, Scan me"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.4**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.4.zip`

### Fixed
- **Tooltips no longer clip**: the box is measured after our price lines are added and widened to fit,
  then restored to the client's width before the next item.
- **Bags are interactive**: drag marks the slot so the following click does not put the stack back,
  slots are above the window in frame level, and a client refusal is reported instead of ignored.
- **Right-clicking a banker opens our bank**: the deposit gossip option is chosen automatically and
  `BANKFRAME_OPENED` opens our window.
- **Bank snapshots explain themselves on hover** (item tooltip, stack size, "bank snapshot" line), and
  a search-filtered slot can no longer keep a stale link.
- **Money and free slots** are 16pt, outlined, on their own band with a taller footer.

### Added
- **Scan me** button + `/wr scanchar`: name, class, level, spec, worn gear → the panel refits itself.
- Upgrade rows show the item's **real icon** and open its **own tooltip on hover**, comparison included.

### Tooling
- Harness 274 → **293 checks**; `run_harness.py` 47/47.

---

## v0.7.12 — 2026-12-03 — "WarRoom 0.5.3: Rebuild always gives you a panel"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.3**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.3.zip`

### Fixed
- **Rebuild failure** (`SetPoint would result in anchor family connection`): the panel is now
  anchored to `UIParent` explicitly after clearing its points.
- **Self-healing rebuild**: if the client still refuses, the frame is discarded and a fresh one is
  built, position preserved — the player never ends up with no panel.
- `WarRoomDump` is forced back under `UIParent` if anything moved it, so the panel's family stays
  clean.
- The event is explained in chat and recorded for `/wr diag`.

### Tooling
- Harness 262 → **269 checks**.

---

## v0.7.11 — 2026-12-03 — "WarRoom 0.5.2: nothing but our bags, and a bank that remembers"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.2**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.2.zip`

### Fixed
- Blizzard's bag frames can no longer appear: `ToggleBag`/`OpenBag`/`CloseBag` taken over, and every
  `ContainerFrame` hides itself and opens ours.
- Blizzard's bank window is replaced the same way, with a `Bank slots…` door back for purchases.
- Drag and drop between slots works (drag out to pick up, drop to move).
- Shift updates the tooltip that is already open instead of needing a re-hover.
- The 1–9 slot numbers are gone.

### New
- **Bank snapshot**: saved whenever the bank is open; `/wr bank` anywhere shows the last known bank,
  labelled and read-only.

### Tooling
- Harness 248 → **262 checks**.

---

## v0.7.10 — 2026-12-02 — "WarRoom 0.5.1: the tooltip price actually renders"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.1**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.1.zip`

### Fixed
- **Vendor/Auction values were invisible**: the tooltip drew them with `AddDoubleLine`, whose right
  column this client clips. Every price is now one coloured `AddLine` string.
- **No more bare labels**: the auction line reads `3s 99c  7 on the AH · 5m ago`, or explicitly
  `no price yet`.

### New
- **Source priority** `manual > scan > import`, so an Auctionator import at login cannot undo a scan.
- **Auctionator prices are taken at login** when its database is installed.
- **`/wr price <itemID | link>`**: price, source, listings, scan age, vendor price, bag count.

### Tooling
- Harness 238 → **248 checks**.

---

## v0.7.9 — 2026-12-02 — "WarRoom 0.5.0: Bags, the Bagnon replacement"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.5.0**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.5.0.zip`

### New
- **A bag window that replaces Bagnon**: every bag and the backpack in one 12-column grid, the bank
  pane while the bank is open, stack counts, quality tint, junk greyed, search filter, money and free
  slots, the equipped bag bar, saved position.
- **It owns the bag UI**: B (and every `ToggleBackpack`/`OpenAllBags` caller) opens it, Blizzard's
  `ContainerFrame1..13` never appear, Escape closes it.
- `/wr bags` · `/wr bank` · a **Bags** button in the panel header.

### Not done, on purpose
- No Clean Up / sort: a vanilla 1.12 client has no server-side sort, and moving items by hand is not a
  UI feature.
- No offline data for other characters, no guild bank — this client has neither.

### Licence note
Bagnon, BagBrother and their sub-addons are **All Rights Reserved**; none of their code or art is in
this zip (D35, D22). The behaviour was re-implemented from the API.

### Tooling
- Harness 211 → **238 checks**.

---

## v0.7.8 — 2026-12-02 — "WarRoom 0.4.8: names in front of the icons"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.8**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.8.zip`

### Fixed
- **The tab name is no longer painted behind its icon.** The box lives at frame level +8, the icons at
  +4, so the text is always on top.
- **The box sits above the icon** (2 px gap) instead of 10 px inside it.
- **Even spacing**: the icon column now spaces itself from the panel height — 24 px gaps between icons
  on a tall panel (was 6 px), tightening to 46 px steps on a short one so the strip never spills past
  the bottom border. The name box slides onto the icon's top edge only when the strip is tight.

### Tooling
- Harness 205 → **211 checks**.

---

## v0.7.7 — 2026-12-02 — "WarRoom 0.4.7: one name per icon"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.7**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.7.zip`

### Fixed
- **The tab name is drawn once.** Hovering a tab used to pop a tooltip with the same word in the same
  border texture as the name box, so the icon showed "Auction" twice. Tab tooltips are gone; hovering
  brightens the icon and moves the single name box.
- **No stale name box can survive a build** — `Build` hides any leftover `WarRoomTabLabel*` frame
  before creating the new one.

### Tooling
- Harness 201 → **205 checks**.

---

## v0.7.6 — 2026-12-02 — "WarRoom 0.4.6: prices in the tooltip, a shopping list from the scan"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.6**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.6.zip`

### New
- **Auctionator-style tooltips** (`Tooltip.lua`): `Vendor` and `Auction` unit prices on any item
  tooltip; hold **Shift** for whole-stack totals (`Vendor x5`, `Auction x5`) using the bag count.
- **Shopping tab**: from the scanned price book, gear the player can wear at level ±2 that beats the
  equipped slot, ranked by **item level gained per copper**. Shows the price, the gain, the current
  item level and the required level; clicking a row echoes the item link to chat.
- Auction and Shopping are the two tabs on by default (`/wr tabs` still switches the rest).

### Fixed
- **Real item names on scanned items**: `ItemInfo` now tries `GetItemInfo`, `C_Item.GetItemInfo` and
  `C_Item.GetItemInfoInstant`, so rows no longer fall back to `item:7422` when the global is hidden.

### Changed
- **Tab names moved on top of their icons**, centred, on a 55%-transparent black box — matches the
  sketch and keeps the panel's left column free.

### Tooling
- Harness 189 → **201 checks**.

---

## v0.7.5 — 2026-12-02 — "WarRoom 0.4.5: reload without leaving the game"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.5**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.5.zip`

### New
- **`/wr reload`** / **`/wr reloadui`** — `ReloadUI()`, the same as `/reload`, from the panel or chat.
- **Reload** and **Rebuild** buttons in the panel header (next to the close button).
  - *Reload* re-reads every addon from disk — the one you want after installing a new zip.
  - *Rebuild* recreates only the War Room window, in place, with no UI reload.
- **`/wr rebuild`** (alias `/wr refresh`): the panel's children are parked on a hidden frame and a
  fresh set is built on the same top-level frame, so position and size survive and there is never a
  second `WarRoomFrame`.

### Tooling
- Harness 179 → **189 checks**.

---

## v0.7.4 — 2026-12-02 — "WarRoom 0.4.4: drag it bigger, everything re-flows"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.4**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.4.zip`

### New
- **Resizable panel**: grabber in the bottom-right corner, or `/wr size 900 760`; `/wr size reset`
  goes back to the default. `WarRoomDB.size` remembers it. Every resize re-flows the list width,
  the visible rows, the scroll bar range, the action bar buttons and the status line.
- **Width matches the auction window** the first time the AH opens (`MatchAuctionWidth`), unless a
  size was already chosen by hand. Default size 740×700.
- Text up again: 20 px header, 16 px row titles, 14 px row detail, 15 px buttons, 13 px status.

### Fixed
- **Labels sit inside their buttons**: the panel-button texture is cropped
  (`SetTexCoord(0, 0.625, 0, 0.6875)`) and labels are centred at `0, -1` — the "text fell out of the
  box" look was the uncropped 256×64 sheet drawing its face above the middle.
- **Auction War Room tab** is sized from its own measured label (`+26 px`, at least the neighbour's
  width), with the label re-centred, clipped and word-wrap off; our fallback art gets the same crop.
- **Tab-name box** is as wide as its text (+18) instead of a fixed 120 px block.
- **Enabled tabs stack from the top**: with only Auction on, its icon is directly under the header.
- Rows are created once (40) and only as many as the list needs are shown, so a taller panel simply
  shows more of them.

### Tooling
- Harness 167 → **179 checks**.

---

## v0.7.3 — 2026-12-02 — "WarRoom 0.4.3: wide panel, tabs outside, a real auction tab"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.3**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.3.zip`

### Changed
- Panel **680×640** (was 470×610): header 18 px, rows 14/13 px, action buttons 14 px, status 12 px.
  Wide enough to sit comfortably next to the auction window it belongs to.
- **Tabs outside the border**: icons on the left edge (`TOPLEFT -22`), the active tab's name in a
  black box beside the icon, hover swaps the box's name. The duplicate inside strip is gone.
- **Only the Auction tab is on by default** (`DEFAULT_TABS = { ah = true }`). `/wr tabs` lists them,
  `/wr tabs <name> on|off` switches one, `/wr tabs all` and `/wr tabs reset` do the bulk cases;
  `/wr diag` reports what is on.

### Fixed
- **Auction War Room tab styled like the neighbours**: same height, same normal/pushed/highlight
  textures, same label font, width `max(tab width, 96)` — no more small foreign button with text
  spilling out of it.
- **"Item:8827" rows**: names come from the item link when `GetItemInfo` has nothing cached yet.

### New
- **Scroll bar** beside the list (`UIPanelScrollBarTemplate`, arrows) wired to the mouse wheel, with
  its range set from the row count on every refresh.

### Tooling
- Harness 148 → **167 checks**.

---

## v0.7.2 — 2026-12-02 — "WarRoom 0.4.2: readable, side tabs, and the bags are read"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.2**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.2.zip`

### Fixed
- **Bag sync read nothing**: `C_Container.GetContainerItemInfo` returns the link as `hyperlink`, not
  `itemLink`, and the classic API only returns it from `GetContainerItemLink`. Both shapes (and a slot
  with no link at all) are read now; `ContainerSlots` falls back to the global function.
- **Stale bag sheet**: `BagItems` rescans every render and `BAG_UPDATE` drops the cache, so loot shows
  up immediately instead of "No items found in bags" until a `/reload`.
- **Stacked panels**: `Build` is a singleton and `ShowTab` toggles. Clicking the auction tab twice
  closes the panel; clicking it from another tab switches instead of creating a second frame.
- **Auction tab placement**: our tab sits to the right of the auction window's own last tab, at the
  same height, discovered by scanning the frame's children; below/inside the window as a fallback.

### New / changed
- **Side icon tabs** down the right edge with a floating name (character-pane pattern) instead of the
  top text strip; the active icon is bright with a gold edge, the rest are dimmed.
- **Readability pass**: solid background, alternating row bands, `OUTLINE` text at 16/13/12/11 px,
  brighter grey, 82×24 action buttons with labels that can no longer overflow.
- Bag sync row reports what was read (`N kinds · P priced · U unpriced`, `X bags, Y slots read`).

### Tooling
- Harness 131 → **148 checks**: modern vs classic container shapes, rescan after loot, one-panel
  singleton, tab toggle, icon tabs and floating names, AH tab next to the auction tab strip.

---

## v0.7.1 — 2026-12-02 — "WarRoom 0.4.1: it opens, and it goes where you put it"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.1**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.1.zip`

### Fixed
- **`Font not set` crash on `/wr`** — fontstrings created without a template have no font on this
  client, so the `header` stage aborted the whole panel. A `FontString()` helper now always ends up
  with a font (`SetFontObject`, then `SetFont(STANDARD_TEXT_FONT, size)`); all panel text and the
  AH-button label use it.
- **Minimap icon sat on top of the map** — the ring radius now comes from `Minimap:GetWidth()/2 + 16`.
- **No War Room button on the auction window** — the AH button is no longer pinned at a fixed `620,8`;
  it tries *below the frame*, then the frame's bottom-left, then bottom-left +28, then top-left, and
  keeps the first placement that lands on screen.

### New
- **Panel drags anywhere**, position saved in `WarRoomDB.position`; `/wr resetpos` recentres it.
- **Minimap icon drags anywhere on screen**, saved in `WarRoomDB.minimapFree` (UIParent coordinates);
  `/wr buttonpos` puts it back on the ring. Releasing a drag does not toggle the panel.
- `/wr angle` with no argument reports the angle and whether a free position is set; `/wr diag`
  reports the panel position too.

### Tooling
- Harness 109 → **131 checks**; the stub now fails any `SetText` on a fontstring without a font.

---

## v0.7.0 — 2026-12-01 — "WarRoom 0.4.0: it scans the auction itself"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.4.0**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.4.0.zip`

### New
- **Own auction scanner** (`Scan.lua`): full browse via `C_AuctionHouse.SendBrowseQuery`, results read
  from `GetBrowseResults` (fallback `GetBrowseResultInfo`), paged with
  `HasFullBrowseResults`/`RequestMoreBrowseResults`. Per item: cheapest unit price, summed quantity,
  listing count, scan time — stored as `source = "scan"`, plus a `WarRoomDB.lastScan` summary.
- **War Room button on the auction house frame**, created on `AUCTION_HOUSE_SHOW`, opens the tab.
- Auction tab row 1 = scan state (*scanning… / 312 items · 1 980 listings · 14 min ago*);
  bar = **Post · Scan · Import · Probe · List**.
- Commands: `/wr scan`, `/wr ah scan`, `/wr ah scanstop`, `/wr ah status`.

### Behaviour
- A commodity listing without `minPrice` is priced as `buyoutAmount / totalQuantity`.
- Zero-quantity listings are skipped; duplicates collapse to the cheapest.
- Closing the auction house ends the scan and keeps everything collected so far.
- Every call is `pcall`-wrapped; a refused browse is reported.

### Tooling
- Harness 90 → **109 checks**: two-page scan, cheapest-price merge across pages, quantity summing,
  finish-when-full, abort-on-close, AH button creation and click, scan metadata.

---

## v0.6.1 — 2026-12-01 — "WarRoom 0.3.1: the panel builds, and lives on the minimap"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.3.1**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.3.1.zip`

### Fixed
- `/wr` opened an **empty panel** and printed `render failed: ... ipairs (table expected, got nil)`.
  Cause chain: `Build` could fail part-way (a client API difference) leaving `frame` set but `tabs`
  nil, and every later `Refresh` then crashed on `ipairs(tabs)`.
  Now `Build` runs as six named stages (`shell`, `header`, `tabs`, `rows`, `actionbar`, `finish`),
  each in its own `pcall`; a failure prints the stage, stores it for `/wr diag`, and tears the frame
  down instead of leaving a husk. `Refresh` rebuilds when the panel is incomplete.

### New
- **Minimap button** (`Minimap.lua`): left click toggles the panel, right click opens the Auction
  tab, drag moves it around the ring (angle saved), tooltip, `/wr button`, `/wr angle <degrees>`.
- `/wr diag` reports the last build stage, any build error, and the minimap state.

### Data
- In-game probe confirms the full modern AH surface on Forever (`PostItem`, `PostCommodity`,
  `SendSearchQuery`, `SendBrowseQuery`, `PlaceBid`, `StartCommoditiesPurchase`,
  `GetAvailablePostCount`, `ItemLocation`, both sell frames). `AUCTIONATOR_PRICE_DATABASE` is nil
  because the addon is not installed in the game client.

### Tooling
- Harness 77 -> **90 checks**: minimap behaviour, forced rebuild, build-stage reporting, and the
  frame re-read after a rebuild (the old harness held a stale frame reference).

---

## v0.6.0 — 2026-11-30 — "WarRoom 0.3.0: it actually posts now"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.3.0**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.3.0.zip`

### Input
- `_Forever_Addons/Auctionator.zip` arrived (Auctionator v357, Interface 16001 among others,
  **All Rights Reserved**). Read for reference only — price-database shape and API surface.

### Prices
- `AUCTIONATOR_PRICE_DATABASE` reader: realm → itemID → `{ m, h, l, a }`; `m` preferred, newest
  `h`/`l` day as fallback, `__dbversion` and `p:<id>` battle-pet keys skipped, old layouts still
  covered by the heuristic walk.

### Posting
- `ItemLocation:CreateFromBagAndSlot` + `C_AuctionHouse.PostCommodity` (stackables) /
  `PostItem` (everything else), `AuctionHouseFrame.*SellFrame:CachePendingPost` for the
  confirmation step, duration `1/2/3` = 12/24/48 h (`/wr ah duration`).
- No price → no post. Client refusal → reported. Commodity/item routing via
  `GetItemCommodityStatus`.
- Commands: `post`, `postall`, `postbag`, `plan`, `duration`. The bar's **Post** posts the selected
  item's first stack.

### Fixes / tooling
- Bag entries re-derive market/post/total from the price book on every access (a cached scan could
  hide a fresh import).
- Harness 77 checks (was 62); stub gained `ItemLocation`, `C_AuctionHouse`, `AuctionHouseFrame`,
  `Enum.AuctionHouseCommodityStatus`, and a post recorder.

### Docs
- `docs/AUCTION.md` rewritten: what works, the exact code path, the parity table
  (scan undercutting, shopping lists, graphs, commodity buying still open).

---

## v0.5.0 — 2026-11-30 — "Auction tab: bag sync, price book, sell sheet"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.2.0**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.2.0.zip`

### New: Auction tab (WarRoom 0.2.0)
- **Full bag sync**: every bag (`0 .. NUM_BAG_SLOTS + 1`), `C_Container` with the legacy
  `GetContainerNumSlots` / `GetContainerItemInfo` fallback (11-value order), stacks aggregated per
  item ID, item ID parsed from the link when that is all the client returns. Bound and grey items
  marked unsellable.
- **Price book** in `WarRoomDB.prices`: `/wr ah import` walks `Auctionator`, `AuctionatorDB`,
  `Auctionator_Config`, `AuctionatorShoppingList` up to 6 levels for any `itemID -> price` shape
  (plain number or a table with `mr`/`market`/`ppu`/`price`/`buyout`/`min`/`max`/...), so a schema
  change in their addon does not break ours.
- **Sell sheet**: per item — count, market, undercut (market - 1c), total, and a stack plan that
  splits at the item's max stack (25 of a 20-stack item -> `20 + 5`).
- **Guided posting** (`/wr ah post <itemID>`, or click a row): prints the exact stack + buyout and
  tries the public `ClickAuctionSellItemButton` in both known signatures, reporting honestly when the
  client offers no way to place the item.
- **`/wr ah probe`**: prints which auction frames and APIs exist (and the first two levels of the AH
  frame tree) — the input needed to finish posting and scanning.
- **Shortcuts + key bindings**: `/wr ah`, `ah list`, `ah import`, `ah probe`, `ah post`, `ah price`;
  `Bindings.xml` with toggle / open auction tab / print next move.
- Action bar is now context aware: **Post · Import · Probe · List · Help** on the Auction tab.

### Tooling
- Harness 45 -> **62 checks** (fake bags, fake Auctionator tables, stack math, undercut, tab render,
  bar switching, every auction command). Stub gained `C_Container`, `GetItemInfo`, `NUM_BAG_SLOTS`.
- `build_addon_zip.py` now includes `.xml` (needed for `Bindings.xml`).

### Docs
- `docs/AUCTION.md` — what works, what does not, why, and the exact gap to Auctionator parity
  (shopping lists, scan-based undercutting, batch posting, price graphs, commodity purchase).

---

## v0.4.0 — 2026-11-30 — "War Room: a second, class-specific addon"

**Status:** superseded · **Addons:** ForeverCompanion 0.2.2 + **WarRoom 0.1.0**
**Packages:** `release/ForeverCompanion-0.2.2.zip`, `release/WarRoom-0.1.0.zip`

### New product
- `addon/WarRoom/` — a separate addon for the warrior, built around actions instead of tables.
  Tabs **Level · Next · Gear · Profs · Money**; left-click = done, right-click = skip; action bar
  Done / Skip / Next / Reset / Help; saved state per character in `WarRoomDB`.
- `data/catalog/warrior_plan.json` — 12 milestones for 27 → 40 (weapon discipline, capped
  professions, Fray Island Berserker Stance and Whirlwind Weapon at 30, SM runs, Whirlwind at 36,
  mount money, Plate Mail and the mount at 40) + 6 leveling tips. Every entry carries
  `verification` (`armory` / `observed` / `classic`).
- `scripts/build_warroom.py` — compiles character + plan + professions + zones + fishing money data
  into `WarRoomData` (`addon/WarRoom/Data.lua`).

### Tooling
- `scripts/build_addon_zip.py --addon <Name>` — packages any folder under `addon/`.
- `scripts/refresh.sh` now 6 steps and ends by running **both** harnesses.
- `tools/lua_harness/run_warroom.py` — new headless suite, 45 checks (load, events, panel render,
  row clicks, all slash commands, tab switching, secret `UnitLevel`, show/hide).

### Policy recorded
- `docs/WARROOM.md` — the build roadmap (step 1-4 done, waypoints/talents next) and the rule for
  third-party addons: read them as reference and use the player's own observations, never ship their
  code or databases inside our zip.

---

## v0.3.3 — 2026-11-30 — "What comes out of the trunk"

**Status:** superseded · **Addon version:** 0.2.2 · **Package:** `release/ForeverCompanion-0.2.2.zip`

### Observed (player)
- **Stonescale Eel school** in Stranglethorn: **3 Stonescale Eel in one catch** + a **Mithril Bound
  Trunk**. Fourth confirmed trunk-carrying pool family.
- That trunk contained a **Journeyman's Backpack (14 slot)**: vendor **62s 50c**, auction **3g 55s**
  (5.7x).

### Data
- `fishing.json`: `pool_rule.pool_types` now lists all four families + `fish_families` note;
  `pool_loot` gains Stonescale Eel (`observed`, multi-fish note); new **`trunk_loot`** block with
  vendor and auction values.
- New table `trunk_loot`; `build_db.py` reports `trunk_loot 1`.

### Workbook (16 sheets)
- New **`TrunkLoot`** sheet: item, bag slots, source trunk, vendor, auction, multiplier, status.

### Addon 0.2.2
- `Data.trunkLoot`; `FC:Money()` formats copper as gold/silver/copper.
- Fish tab gains **"Inside the trunks"**; `/fw fish` prints the same with vendor vs auction.

### Docs
- `FISHING.md` Part 3: four pool families, multi-fish catches, bag spike.
- `WRECKAGE.md`: the ~43s average trunk vs a 3g 55s bag, and why bags go to the AH.

---

## v0.3.2 — 2026-11-30 — "Pools drop trunks: correction + wreckage routes"

**Status:** superseded · **Addon version:** 0.2.1 · **Package:** `release/ForeverCompanion-0.2.1.zip`

### Correction (player-observed, outranks classic)
- **Pools DO drop trunks.** An Oily Blackmouth School in Stranglethorn Vale produced an Iron Bound
  Trunk; Floating Wreckage produced trunks too, and the 6 gold came from the contents.
- Rule recorded (`pool_rule`): a pool rolls **its zone's band** and then adds its own fish. Band
  1-55 pools cannot produce a trunk; band 130+ pools can.
- v0.3.1's "pools never drop boxes" wording is retracted everywhere (docs, addon, tab detail).

### Data
- `fishing.json`: `pool_rule` block + **`trunk_routes`** (6 routes: zone, band, water, pool types,
  Alliance hub, travel, mob level, danger 1-5, boxes/hour, value/hour, priority, status).
- New table `trunk_route`, loaded by `build_db.py` (`trunk_routes 6`).

### Workbook (15 sheets)
- New **`TrunkRoutes`** sheet: the ranked routes plus the pool-rule note.

### Addon 0.2.1
- `Data.trunkRoutes` + `Data.poolRule`.
- **Fish tab** now leads with trunk routes (zone, band, water, mobs, boxes/hr, travel), then the
  measured tables, then the untested band-130 zones, then pool loot.
- `/fw fish` prints the same route list and the corrected pool line.

### Docs
- **`docs/WRECKAGE.md`** (new): where a level-27 Alliance warrior fishes wreckage, route ranking
  with travel and danger, the trunk-per-hour levers, and the mount gold math (~16 h at STV rates).
- `docs/FISHING.md` Part 3 rewritten as "Wreckage and fish pools DO drop trunks".

---

## v0.3.1 — 2026-12-02 — "The Fishing Book, as data" (superseded by v0.3.2)

**Status:** superseded · **Addon version:** 0.2.0 · **Package:** `release/ForeverCompanion-0.2.0.zip`

### Data
- **`data/catalog/fishing.json` (new):** 58 zones transcribed from the in-game Fishing Book
  (user screenshots, `observed 2026-12-02`). Each zone carries `skill_needed` (the Book's
  "Needs about" — the **loot band**), `water`, `continent`, `catch_rate`, `value_per_hour`,
  `catches_per_hour`, `catches[]` with per-item percentages, `verification`, `notes`.
- Bands recorded: **1** (19 zones), **55** (9), **130** (7), **205** (13), plus the Book's
  aggregate row "Eastern Kingdoms (all zones)" at 212, and the Outland 280–380 band.
- Only 4 zones have real tables so far (Stranglethorn Vale, Swamp of Sorrows, Wetlands,
  Eastern Kingdoms aggregate); the other 54 are `todo` with the band's expected behaviour.
- `pool_loot` (Oily Blackmouth, Firefin Snapper, Stranglekelp) and `bands_note` (loot follows
  the skill band, not the map) live in the same file.

### Model
- New tables `fish_zone`, `fish_catch`; new view **`v_box_zones`** = zones that ever dropped a
  trunk, with value/hour, ordered by money.
- `build_db.py` loads `fishing.json` and reports `fish_zones` / `fish_catches`.

### Workbook
- New **`Fishing`** sheet — 58 editable rows, dropdown validation on the verification column,
  numeric fields for skill/catch-rate/catches-per-hour.
- New **`FishDrops`** sheet — every per-zone drop row, followed by the box-zone block.

### Addon 0.2.0
- `Data.fishing` and `Data.poolLoot` emitted by the generator.
- New **Fish** tab (5th) — box zones ranked by value/hour, the pool loot list, and the
  "band 130, untested" to-do list.
- `/fw fish` (alias `/fw fishing`) prints the same thing to chat.

### Docs
- `docs/FISHING.md` rewritten around **boxes** instead of quiet pools; the quiet-pool ranking
  is kept as Part 4. Explains why Darkshore and Stranglethorn are different tables.

---

## v0.3.0 — 2026-12-02 — "Level 27 + fishing map"

**Status:** current · **Addon version:** 0.1.2 · **Package:** `release/ForeverCompanion-0.1.2.zip`

### Data (new armory capture, 2026-12-02)
- Level **23 → 27**; Fury points **14 → 18** (Blood Craze 2, Dual Wield Spec 2, Improved Execute 1).
- Professions: Mining 156/225, Blacksmithing 132/150, Cooking 225/225, Fishing 225/225,
  First Aid 140/150.
- Gear changes: Banded Helm of the Beast (head gap closed), Shining Silver Breastplate,
  Malleable Chain Leggings, Sterling Silver Shoulders — and the **Strong Fishing Pole**
  equipped in the main hand with the off hand empty.
- Upgrade plan rewritten for 27: pole/off-hand and the Intellect bracer are now priorities 1-2.

### Added
- **Fishing data**: 12 `wreck-*` pool rows (one per coastal stretch, each with a traffic note),
  items for Firefin Snapper, Stranglekelp and the Strong Fishing Pole, and 6 new zones
  (Darkshore, Desolace, Dustwallow Marsh, Tanaris, Azshara, The Barrens).
- **`docs/FISHING.md`** — the ranked answer to "where do I fish that isn't Stranglethorn".
- **`data/snapshots.json`** — append-only capture log, so history survives a DB rebuild
  (the snapshot table previously reset to one row every time).

### Fixed
- `parse_armory.py` appended new catalog items **without their `item_key`**, which would
  have crashed `build_db.py` on the next run. Repaired the six affected rows.
- Parser now understands `+N Fishing Skill` and `Fishing Lure +N`.
- Snapshot history is loaded from JSON instead of being scraped from the DB being deleted.

### Verified
- 33/33 harness assertions (secret-value fallback now compares against the live snapshot
  level instead of a hardcoded 23).

---

## v0.2.2 — 2026-11-27 — "One-file install"

**Status:** current · **Addon version:** 0.1.1 · **Package:** `release/ForeverCompanion-0.1.1.zip`

### Added
- **`scripts/build_addon_zip.py`** — packages the addon into
  `release/ForeverCompanion-<version>.zip` with a top-level `ForeverCompanion/` folder,
  a fixed timestamp and sorted entries, so the same version always produces the same
  bytes (verified: identical sha256 across two full pipeline runs). Integrity-tested with
  `zipfile.testzip()`, prints sha256.
- **`install-addon.bat`** — Windows: finds the newest `release\ForeverCompanion-*.zip`,
  extracts it into `%ProgramFiles(x86)%\World of Warcraft\_forever_\Interface\AddOns`,
  or into any path passed as the first argument.
- `refresh.sh` is now 5 steps; packaging is the last one.
- GitHub Release `companion-v0.1.1` is the landing page; it links the committed zip
  (`/raw/main/release/...`) because uploading a release *asset* needs `uploads.github.com`,
  which this build sandbox cannot reach. Manual step if you want the asset attached:
  open the release page → Edit → drag the zip in.

### Fixed
- **Snapshot dates were being faked.** `parse_armory.py` stamped `fetched_at` with today's
  date on every run, even when the armory capture had not changed. It now stores
  `capture_sha256` and only advances the date when the raw capture actually differs.

### Verified
- Zip round-trip: extract into a clean directory → `ForeverCompanion/ForeverCompanion.toc`
  at the archive root, 5 files, `testzip()` clean.
- Harness still 33/33.

---

## v0.2.1 — 2026-11-27 — "Companion v0.1.1: make it visible"

**Status:** current · **Addon version:** 0.1.1

Reported symptom: addon enabled in the list, nothing on screen, nothing in chat.

### Fixed
- **Secret-value crash path.** `UnitLevel` was read unguarded; on the Midnight client a
  secret value would abort the whole `PLAYER_LOGIN` handler before any message printed —
  exactly the reported "does nothing" symptom. All unit reads now go through
  `FC.SafeNumber` (pcall + `issecretvalue` + tonumber fallback to the snapshot level).
- **Silent failures.** Event and slash handlers are wrapped in `pcall` and print the error.
- **Auto-open never fired.** v0.1.0 set `everShown` at login without ever showing the
  panel, so the first-open check could never be true. Replaced with a new `autoOpened` flag.
- **Close button never created.** The code tested a global (`UIPanelCloseButton`) that does
  not exist; it is a template *string*. Now created inside pcall.
- Panel raised to `FULLSCREEN_DIALOG` + toplevel so it is not buried behind other windows.

### Added
- **Minimap button** (`/fw button`) so there is always a visible entry point.
- **`/fw diag`** — version, client build, data state, plan counts, panel state, last error.
- **`/fw resetpos`** — recover a panel dragged off-screen.
- **Load banner** at login: "v0.1.1 loaded · N step(s) open" — proves the addon runs.

### Verified
- Harness extended to 33 assertions: auto-open, minimap button, `/fw diag`, `/fw resetpos`,
  and a simulated **secret `UnitLevel`** that must not break login.

---

## v0.2.0 — 2026-11-27 — "In-game companion"

**Status:** current · **Character level:** 23 · **Addon version:** 0.1.0

### What this version adds
- **Forever Companion addon** (`addon/ForeverCompanion/`): one panel, four tabs
  (Next / Gear / Farm / Profs), slash command `/fw`, saved tick-offs, level-drift warning.
  Targets Interface **16001** (Forever 1.60.1 / Midnight client, Mainline APIs, Lua 5.1).
- **Data compiler** (`scripts/build_addon_data.py`): JSON → `Data.lua`, runs as step 4 of
  `refresh.sh`. The addon can never drift from the DB.
- **Headless harness** (`tools/lua_harness/`): stubbed WoW API + 27 assertions covering
  load, events, every slash command, tick-off persistence, level drift, live-vs-snapshot
  gear and empty slots.
- **`docs/ADDONS.md`**: keep / fold verdict for the 28 addon folders in the client.

### Known limitations
- The addon has **not been run in a real client** (no game here). Layout, fonts and
  backdrop behaviour are unverified; logic and API surface are harness-tested.
- Panel is chat-and-list only: no minimap button, no tooltips, no keybinds yet.
- `GetItemInfo` is deliberately avoided (Midnight "secret values"); live gear is read by
  parsing `GetInventoryItemLink`.

### Next version target (v0.3.0)
- One QoL fold-in from the backlog (map keybind or minimap drawer).
- In-game feedback pass and layout fixes.

---

## v0.1.0 — 2026-11-27 — "Bootstrap: character mapping"

**Status:** current · **Character level:** 23 · **Armory snapshot:** 2026-11-27

### What exists in this version
- Repo scaffold: `docs/`, `sql/`, `data/`, `scripts/`.
- SQLite model (`sql/schema.sql`): 13 tables (character, stats, item, item_stat,
  equipment, talents, professions, farm_source, zone, upgrade_plan, profession_plan,
  snapshot, meta) + 3 views.
- Parsed armory snapshot for `us/mavo-music` (level 23 Alliance Human Fury Warrior).
- Item catalog: 12 equipped items (armory-verified) + materials + candidate upgrades.
- Farm-source table: 27 rows, item → zone → mob/quest/craft, plus gold/cloth/ore/fish routes.
- Zone table: 15 zones for the level 1–45 band with mining nodes.
- Upgrade plan: 12 slot rows with priority + target + confidence.
- Excel export (12 sheets) with 5 editable catalog/plan sheets.
- Excel import that merges edits back into JSON.
- `refresh.sh` one-shot rebuild pipeline.

### Known limitations
- No real WoW Forever item IDs (armory exposes icon file ids only) → `item_id` nullable.
- Candidate upgrades tagged `classic` have not been confirmed on WoWF.
- No bag/bank/gold data source exists yet.
- Item level reported as `0` by the armory; computed stats only, no ilvl average.

### Next version target (v0.2.0)
- Verify level 24–32 candidates in game and flip `verification` → `confirmed`.
- Add Blackfathom Deeps + Gnomeregan loot tables.
- Add gold-per-hour tracking per farm route.

---

## Version rules
- **MAJOR** — model redesign that invalidates previous snapshots.
- **MINOR** — new table, new sheet, new data domain (e.g. loot tables, gold log).
- **PATCH** — data refresh, correction, new rows in existing tables.
