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

**[WarRoom-0.5.47.zip](https://github.com/MAVOmusic/WoWF/raw/main/release/WarRoom-0.5.47.zip)** — Fishing uses soft-target interaction instead of mouseover, records catches from self-loot or bobber loot confirmation, and returns to Ready/Cast when the catch resolves, the bobber disappears from soft-interact range, or its timer expires. The original cast bar is suppressed while the bobber is pending. The lure macro attempts application and pole cast in one keypress. WarRoom and Forever Companion harnesses pass; this is simulation coverage only, and in-client behavior still needs verification. Existing bank transfer behavior remains user-confirmed. See [`addon/WarRoom/README.md`](addon/WarRoom/README.md) and [`docs/BAGS.md`](docs/BAGS.md).

**[ForeverCompanion-0.2.3.zip](https://github.com/MAVOmusic/WoWF/raw/main/release/ForeverCompanion-0.2.3.zip)** — the reference panel, including Forever Fishing reference subtabs; contains the `ForeverCompanion/` folder. Both addons install side by side.

**Checker** — a standalone, read-only AH helper for Craftsman's Writ full-order costs, Waylaid Crate fills, Blacksmithing estimates, and resale leads. It now imports Auctionator's current-realm price summary and refreshes when Auctionator reports updated prices; Checker no longer runs its own AH scan. Build/install independently with `python3 scripts/build_addon_zip.py --addon Checker`; see [`addon/Checker/README.md`](addon/Checker/README.md). Auctionator provides minimum-price and day-level quantity summaries, so multi-unit totals remain estimates, not exact offer-depth calculations.

**[LevelXP-0.1.9.zip](release/LevelXP-0.1.9.zip)** — an XP HUD anchored below the player's power bar at matching width by default. The corner grip now shrinks to 72 px and resizes the full panel with responsive text. `/xp scale 30-200` scales proportionally; percentage is neon green. `/xp reset` reattaches below the power bar.

Windows, from a copy of this repo (uses the newest zip and extracts it into the client):

```bat
install-addon.bat
```

Or by hand: unzip so you end up with
`...\World of Warcraft\_forever_\Interface\AddOns\ForeverCompanion\ForeverCompanion.toc`.

Rebuild the zip after any addon change with `python3 scripts/build_addon_zip.py`
(or just run `scripts/refresh.sh`, which packages it as its last step).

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
| Package WarRoom / default addon zip | `python3 scripts/build_addon_zip.py` |
| Package Checker independently | `python3 scripts/build_addon_zip.py --addon Checker` |
| Test Forever Companion headlessly | `python3 tools/lua_harness/run_harness.py` |
| Test Level XP formatting | `python3 tools/lua_harness/run_levelxp.py` (format logic only) |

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
addon/LevelXP/                     standalone movable/resizable XP readout  (/xp)
data/catalog/forever_fishing.json  independent factual reference model for Fishing subtabs
addon/WarRoom/                     WarRoom: plans / Auction / Shopping / live Fishing HUD  (/wr)
release/ForeverCompanion-*.zip     packaged addon, ready to drop into AddOns
release/LevelXP-*.zip              standalone XP readout, ready to drop into AddOns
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
