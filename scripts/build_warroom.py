#!/usr/bin/env python3
"""Compile the warrior plane into addon/MavoAddondon/Data.lua.

Mavo Addondon is the warrior-facing addon: same idea as ForeverCompanion (a read-only
snapshot so the addon needs no live data), but organised around the class and
around actions instead of around tables.

Run after any data change:  python3 scripts/build_warroom.py
(it is a step of scripts/refresh.sh)
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

from build_addon_data import lua_str, lua_val, table  # noqa: E402

CHARACTER = ROOT / "data" / "characters" / "us" / "mavo-music.json"
ITEMS = ROOT / "data" / "catalog" / "items.json"
ZONES = ROOT / "data" / "catalog" / "zones.json"
PROF_PLAN = ROOT / "data" / "catalog" / "profession_plan.json"
FISHING = ROOT / "data" / "catalog" / "fishing.json"
FOREVER_FISHING = ROOT / "data" / "catalog" / "forever_fishing.json"
WARRIOR = ROOT / "data" / "catalog" / "warrior_plan.json"
OUT = ROOT / "addon" / "MavoAddondon" / "Data.lua"
VERSION = "0.1.0"

SLOT_LABEL = {
    "head": "Head", "neck": "Neck", "shoulder": "Shoulder", "back": "Back",
    "chest": "Chest", "shirt": "Shirt", "tabard": "Tabard", "wrist": "Wrist",
    "hands": "Hands", "waist": "Waist", "legs": "Legs", "feet": "Feet",
    "ring1": "Ring 1", "ring2": "Ring 2", "trinket1": "Trinket 1",
    "trinket2": "Trinket 2", "main_hand": "Main Hand", "off_hand": "Off Hand",
}
SLOT_ORDER = list(SLOT_LABEL)


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def build() -> str:
    char_doc = load(CHARACTER)
    char = char_doc["character"]
    items = {i["item_key"]: i for i in load(ITEMS)["items"]}
    zones_doc = load(ZONES)
    prof_doc = load(PROF_PLAN)
    fishing_doc = load(FISHING) if FISHING.exists() else {}
    forever_fishing_doc = load(FOREVER_FISHING) if FOREVER_FISHING.exists() else {"source": {}, "pages": []}
    warrior_doc = load(WARRIOR) if WARRIOR.exists() else {"milestones": [], "tips": []}

    equipped = {}
    for entry in char_doc.get("equipment", []):
        equipped[entry["slot"]] = entry.get("item_key")

    equipment = []
    for slot in SLOT_ORDER:
        key = equipped.get(slot)
        item = items.get(key) if key else None
        equipment.append({
            "slot": slot,
            "label": SLOT_LABEL[slot],
            "item": item["name"] if item else None,
            "reqLevel": item.get("req_level") if item else None,
            "armor": item.get("armor") if item else None,
            "empty": item is None,
        })

    professions = []
    for p in prof_doc["professions"]:
        capped = (p.get("current") or 0) >= (p.get("cap") or 0) > 0
        professions.append({
            "name": p.get("profession"),
            "current": p.get("current"),
            "cap": p.get("cap"),
            "band": p.get("band"),
            "next": p.get("next_action"),
            "materials": p.get("materials"),
            "zone": p.get("zone"),
            "capped": capped,
            "verification": p.get("verification"),
        })

    zones = []
    for z in zones_doc["zones"]:
        if z.get("faction") not in ("Alliance", "Both", None):
            continue
        if (z.get("level_max") or 0) < 27 or (z.get("level_min") or 0) > 40:
            continue
        zones.append({
            "name": z.get("name"),
            "min": z.get("level_min"),
            "max": z.get("level_max"),
            "continent": z.get("continent"),
            "bestFor": z.get("best_for"),
            "mining": z.get("mining_nodes"),
            "verification": z.get("verification"),
        })
    zones.sort(key=lambda z: (z["min"] or 0, z["name"] or ""))

    routes = []
    for route in sorted(fishing_doc.get("trunk_routes", []), key=lambda r: r.get("priority") or 99):
        routes.append({
            "zone": route.get("zone_name"), "skill": route.get("skill_needed"),
            "water": route.get("water"), "boxes": route.get("trunks_per_hour"),
            "value": route.get("value_per_hour"), "travel": route.get("travel"),
            "mobs": route.get("mob_level"), "danger": route.get("danger"),
            "verification": route.get("verification"),
        })

    fishing_reference = {
        "source": forever_fishing_doc.get("source") or {},
        "pages": [
            {"id": page["id"], "label": page["label"], "rows": page.get("rows", [])}
            for page in forever_fishing_doc.get("pages", [])
        ],
    }

    loot = []
    for item in sorted(fishing_doc.get("trunk_loot", []),
                       key=lambda x: -(x.get("auction_copper") or 0)):
        loot.append({"item": item.get("item"), "slots": item.get("slots"),
                     "vendor": item.get("vendor_copper"), "auction": item.get("auction_copper")})

    milestones = []
    for m in warrior_doc.get("milestones", []):
        milestones.append({k: m.get(k) for k in
                           ("key", "level", "title", "where", "action", "why",
                            "priority", "verification")})
    milestones.sort(key=lambda m: (m.get("priority") or 99))

    generated = (char.get("fetched_at") or datetime.now(timezone.utc).strftime("%Y-%m-%d"))[:10]
    blocks = [
        "-- Data.lua — GENERATED FILE, do not edit by hand.",
        "-- Source: data/characters + data/catalog  ->  scripts/build_warroom.py",
        f"-- Generated: {generated}",
        "",
        "WarRoomData = {",
        f"  generatedAt = {lua_str(generated)},",
        f"  version = {lua_str(VERSION)},",
        "  character = {",
        f"    name = {lua_str(char.get('display_name'))},",
        f"    level = {lua_val(char.get('level'))},",
        f"    class = {lua_str(char.get('class'))},",
        f"    race = {lua_str(char.get('race'))},",
        f"    faction = {lua_str(char.get('faction'))},",
        f"    guild = {lua_str(char.get('guild'))},",
        f"    spec = {lua_str(warrior_doc.get('class') == 'Warrior' and 'Fury')},",
        f"    armory = {lua_str(char.get('source_url'))},",
        f"    fetchedAt = {lua_str(char.get('fetched_at'))},",
        f"    lastOnline = {lua_str(char.get('last_online'))},",
        "  },",
        f"  specNote = {lua_str(warrior_doc.get('spec_note'))},",
        "  milestones = " + table(milestones) + ",",
        "  tips = " + table(warrior_doc.get("tips", [])) + ",",
        "  equipment = " + table(equipment) + ",",
        "  professions = " + table(professions) + ",",
        "  zones = " + table(zones) + ",",
        "  moneyRoutes = " + table(routes) + ",",
        "  fishingReference = " + lua_val(fishing_reference) + ",",
        "  trunkLoot = " + table(loot) + ",",
        "}",
        "",
    ]
    return "\n".join(blocks)


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    text = build()
    OUT.write_text(text, encoding="utf-8")
    print(f"Wrote {OUT.relative_to(ROOT)} ({len(text) / 1024:.1f} KB, "
          f"{len(text.splitlines())} lines)")


if __name__ == "__main__":
    main()
