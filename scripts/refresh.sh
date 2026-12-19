#!/usr/bin/env bash
# Rebuild the whole pipeline from the armory capture.
#   1. parse the raw armory capture  -> data/characters/*.json (+ items.json upsert)
#   2. rebuild the SQLite model     -> data/wowf.db
#   3. rebuild the Excel workbook   -> data/wowf.xlsx
#   4. compile the addon snapshot   -> addon/ForeverCompanion/Data.lua
#   5. package both addons          -> release/ForeverCompanion-<v>.zip + MavoAddondon-<v>.zip
set -euo pipefail
cd "$(dirname "$0")/.."

PY="${PY:-python3}"
if [ -x ".venv/bin/python" ]; then PY=".venv/bin/python"; fi

echo "==> 1/6 parse armory capture"
"$PY" scripts/parse_armory.py "$@"

echo "==> 2/6 build database"
"$PY" scripts/build_db.py

echo "==> 3/6 export workbook"
"$PY" scripts/export_xlsx.py

echo "==> 4/6 compile addon data"
"$PY" scripts/build_addon_data.py
"$PY" scripts/build_warroom.py

echo "==> 5/6 package addon zips"
"$PY" scripts/build_addon_zip.py
"$PY" scripts/build_addon_zip.py --addon MavoAddondon

echo
echo "==> 6/6 harnesses"
if [ -x ".venv/bin/python" ]; then
  .venv/bin/python tools/lua_harness/run_harness.py | tail -1
  .venv/bin/python tools/lua_harness/run_warroom.py | tail -1
else
  echo "  (skipped: no .venv — python3 -m venv .venv && .venv/bin/pip install openpyxl lupa)"
fi

echo "Reminder: append to docs/CHANGELOG.md and bump docs/VERSION.md if the model changed."
