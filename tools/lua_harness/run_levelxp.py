#!/usr/bin/env python3
"""Smoke-test LevelXP formatting without a live game client."""
from pathlib import Path

from lupa import LuaRuntime

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "LevelXP" / "LevelXP.lua"


def main() -> None:
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(
        "CreateFrame = function() "
        "return {RegisterEvent=function() end, SetScript=function() end} "
        "end; UIParent = {}; SlashCmdList = {}"
    )
    lua.execute(ADDON.read_text(encoding="utf-8"))
    formatter = lua.globals().LevelXP.Format

    cases = [
        (12_345, 20_000, "62% - (7,655 XP to level up)"),
        (999_999, 1_000_000, "100% - (1 XP to level up)"),
        (0, 1_000, "0% - (1,000 XP to level up)"),
        (20_000, 20_000, "100% - (0 XP to level up)"),
        (1, 0, "MAX LEVEL"),
        (None, None, "MAX LEVEL"),
    ]
    for current, maximum, expected in cases:
        actual = formatter(current, maximum)
        assert actual == expected, f"{current}/{maximum}: {actual!r} != {expected!r}"
    print(f"LevelXP formatting: {len(cases)}/{len(cases)} checks passed (simulation only)")


if __name__ == "__main__":
    main()
