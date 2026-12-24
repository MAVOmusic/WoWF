# WoWF — WoW Forever character mapping & farming planner

A queryable model of **Mavo Music** (US · Alliance · Human · Fury Warrior · level 23) that
answers three questions at any level:

1. **What do I equip next?** → `UpgradePlan` sheet / `v_upgrades` view
2. **Where do I get it?** → `FarmSources` + `Zones` sheets / `farm_source`, `zone` tables
3. **Where do I farm for gold, ore, cloth and fish?** → same tables, plus `ProfessionPlan`
4. **Where do I fish wreckage for trunks?** → [`docs/WRECKAGE.md`](docs/WRECKAGE.md), `TrunkRoutes` sheet, `/fw fish`

Outputs: a **SQLite database** (for queries), an **Excel workbook** (for reading and editing
on the go), an **in-game addon** (the same plan inside the client), and canonical **JSON**
(the actual source of truth).

---

## Download the addon

**[MavoAddondon-1.0.22.zip](https://github.com/MAVOmusic/WoWF/raw/main/release/MavoAddondon-1.0.22.zip)** — the renamed, unified addon with Professions and Levelling/Gold main tabs, workbook references, and a compact resizable Level XP panel. The percent and bold yellow XP-left values share one line; the bold blue/purple percentage stays visible inside a tight one-pixel neon-yellow box around the percent while Well Fed is active; XP left is larger, and unknown mob rows say Unknown in red. Kill auto-learning estimates base mob XP from observed XP gains, normalizing rested XP and the fixed +5% Well Fed kill bonus; a valid measured kill replaces even a manually entered estimate. Checker is bundled inside; the standalone Checker addon is not required. Remove/disable the old `WarRoom` folder before installing to avoid duplicate copies; saved variables and `/wr` commands are preserved. Version 1.0.17 lets successful live XP measurements replace manual estimates; 1.0.18 separated the colored percentage fill from its neon outline; 1.0.19 adds target-death combat-log capture, makes zero clear an XP estimate, and enlarges XP-left text. Version 1.0.20 retains XP updates until the matching death record arrives and caches targeted mob levels by GUID during combat. Version 1.0.21 introduced the tight yellow percentage box and clean-start XP settings. Version 1.0.22 displays the calculator band from player-2 through player+4 (37–43 at level 39), uses yellow for player-2 through player+2 and orange for the two higher levels, and clears prior XP values on upgrade while leaving settings at `0`/unknown. The target-change event subscription remains disabled; read-only combat-log events cache current target GUID/level context and allow a later UNIT_DIED event to match even if the target has changed. The blocked-action popup remains unroot-caused; use `/wr taint` if it recurs. Harness coverage is simulation-only. See [`addon/MavoAddondon/README.md`](addon/MavoAddondon/README.md) and [`docs/BAGS.md`](docs/BAGS.md).

**[ForeverCompanion-0.2.3.zip](https://github.com/MAVOmusic/WoWF/raw/main/release/ForeverCompanion-0.2.3.zip)** — the reference panel, including Forever Fishing reference subtabs; contains the `ForeverCompanion/` folder. Both addons install side by side.

**Checker** is embedded in Mavo Addondon's Auction tab: BS Profit, AH → Vendor, Vendor → AH, Writs, and Crates use Auctionator price summaries. It does not run its own AH scan; imported prices update immediately after Auctionator signals a completed full or incremental scan, or manually with `/wr import now`. Ordinary database updates from searches do not trigger the automatic import. Disable automatic imports with `/wr import off`. Auctionator's minimum-price and day-level quantity summaries make multi-unit totals estimates, not exact offer-depth calculations. The standalone Checker addon source remains available for compatibility.

The Level XP HUD is included in Mavo Addondon and shown by default. It displays rounded-up mob counts for seven consecutive levels from two below through four above the character (Level 37–43 at level 39); the settings panel has five editable levels. On upgrade, prior saved mob XP values are cleared once so all settings begin at `0` (unknown) and fresh learning is visible. New manual or measured values persist normally; entering `0` clears an estimate. Kill learning pairs player XP progression with a matching target-death event and level, uses rested-pool changes when available, and normalizes automatic Well Fed detection. While Well Fed is active, a one-pixel yellow box fits tightly around the blue/purple percentage. Unknown forecast rows are labeled red. `/wr xp show|hide|toggle` controls HUD visibility. Estimates and auto-learning are simulation-tested but still require confirmation in the live client.

Windows, from a copy of this repo (uses the newest zip and extracts it into the client):

```bat
install-addon.bat
```

Or by hand: unzip so you end up with
`...\World of Warcraft\_forever_\Interface\AddOns\ForeverCompanion\ForeverCompanion.toc`.

Rebuild the unified addon zip after changes with `python3 scripts/build_addon_zip.py --addon MavoAddondon`
(or run `scripts/refresh.sh`, which packages both ForeverCompanion and Mavo Addondon).

## Quickstart

```bash
pip install -r requirements.txt        # only openpyxl is needed

bash scripts/refresh.sh                # parse armory capture → DB → XLSX
python3 -c "import sqlite3; ..."       # or just open data/wowf.xlsx
```

| Task | Command |
|---|---|
| Refresh everything | `bash scripts/refresh.sh` |
| Parse a new armory capture | `python3 scripts/parse_armory.py` |
| Rebuild the database | `python3 scripts/build_db.py` |
| Rebuild the workbook | `python3 scripts/export_xlsx.py` |
| Apply your Excel edits | `python3 scripts/import_xlsx.py` (add `--dry-run` first) |
| Compile addon data | `python3 scripts/build_addon_data.py` |
| Package Mavo Addondon (version from its TOC) | `python3 scripts/build_addon_zip.py --addon MavoAddondon` |
| Test Forever Companion headlessly | `python3 tools/lua_harness/run_harness.py` |
| Test merged Level XP HUD formatting | `python3 tools/lua_harness/run_levelxp.py` (simulation only) |

## Files

```
docs/CONTEXT.md      ← read this first: mission, character facts, decisions, context block
docs/VERSION.md      ← what shipped in each version
docs/CHANGELOG.md    ← dated, append-only history (never loses a checkpoint)
docs/SCHEMA.md       ← table-by-table reference + example queries
sql/schema.sql       ← the model

data/raw/us/mavo-music.md          armory capture (the only external input)
data/characters/us/mavo-music.json canonical character snapshot
data/catalog/items.json            item catalog: equipped, materials, candidates
data/catalog/sources.json          item → zone → mob/quest/craft
data/catalog/zones.json            zones by level band + mining nodes
data/catalog/upgrade_plan.json     prioritised slot plan
data/catalog/profession_plan.json  next step per profession
data/wowf.db                       generated SQLite database
data/wowf.xlsx                     generated workbook (16 sheets)

addon/ForeverCompanion/            reference panel: Next / Gear / Farm / Fishing / Profs  (/fw)
addon/MavoAddondon/LevelXP.lua          merged optional movable/resizable XP readout  (/wr xp)
data/catalog/forever_fishing.json  independent factual reference model for Fishing subtabs
addon/MavoAddondon/                Mavo Addondon 1.0.1: plans / Auction / Shopping / Fishing / Professions / Levelling-Gold  (/wr)
release/ForeverCompanion-*.zip     packaged addon, ready to drop into AddOns
install-addon.bat                  Windows: extract the zip into the client
tools/lua_harness/                 headless WoW API stub + addon smoke test

scripts/                           parse_armory · build_db · export_xlsx · import_xlsx
                                   build_addon_data
```

## The addon

`addon/ForeverCompanion` is one small panel that shows the same plan as the workbook:
what to equip next, where to get it, where to farm in your level band, and the next step
for each profession. It targets **Interface 16001** — Forever 1.60.1 runs on the Midnight
client with Mainline APIs, so Classic-era (1.12) addons do not load.

```bat
install-addon.bat
```

or, if you prefer copying the folder directly:

```
xcopy /E /I /Y addon\ForeverCompanion "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\ForeverCompanion"
```

Details, commands and design constraints: [`addon/ForeverCompanion/README.md`](addon/ForeverCompanion/README.md).
Which of your 28 existing addon folders to keep: [`docs/ADDONS.md`](docs/ADDONS.md).
Where to fish without a crowd: [`docs/FISHING.md`](docs/FISHING.md).

The addon's `Data.lua` is **generated** by `scripts/build_addon_data.py` from the character,
plan, fishing, and Forever Fishing JSON catalogs. It is smoke-tested headlessly (52 assertions)
because there is no game client here — that proves it boots and renders, not how it looks in game.

## Data trust rule

Every row carries a `verification` value:

| Value | Meaning |
|---|---|
| `armory` | Read directly off the armory — proven for this character |
| `classic` | General Classic-Era knowledge, **not yet confirmed on WoW Forever** |
| `confirmed` | You checked it in game |
| `todo` | Placeholder (e.g. "any quest neck") |

WoW Forever has custom content, so `classic` rows are hypotheses. Never quote them as facts.

## Refresh cadence

Per `docs/CONTEXT.md` (decision D5): re-fetch the armory and rebuild after **every user
request**, or after every **5** completed work units — whichever comes first. Every
structural change bumps `docs/VERSION.md` and appends to `docs/CHANGELOG.md`.

## Refreshing the armory capture

`wowarmory.gg` is not reachable from every sandbox/CI network, so the capture lives in
`data/raw/us/mavo-music.md` in a fixed, parseable layout. Open the armory page, copy the
profile block into that file keeping the same headings, and run `scripts/refresh.sh`.
