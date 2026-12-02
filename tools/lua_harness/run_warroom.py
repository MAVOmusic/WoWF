#!/usr/bin/env python3
"""Headless smoke test for the WarRoom addon.

Loads the real Lua files against tools/lua_harness/wow_stub.lua, fires the
events a client would fire, drives every slash command and asserts on what the
panel actually renders. Catches nil calls, bad API usage and plan-logic bugs.

    .venv/bin/python tools/lua_harness/run_warroom.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import lupa

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ADDON = ROOT / "addon" / "WarRoom"
STUB = HERE / "wow_stub.lua"
FILES = ["Data.lua", "Core.lua", "UI.lua"]

failures: list[str] = []
count = 0


def check(label: str, condition: bool, detail: str = "") -> None:
    global count
    count += 1
    if condition:
        print(f"  ok    {label}")
    else:
        failures.append(label)
        print(f"  FAIL  {label}" + (f"  [{detail}]" if detail else ""))


def main() -> int:
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUB.read_text(encoding="utf-8"))
    harness = lua.globals().Harness
    harness.addonVersion = "0.1.0"
    # Real clients pass ("<AddonName>", privateTable) as varargs to every addon file.
    loader = lua.eval("function(source, name, ns) local chunk = assert(load(source, '@' .. name))"
                      " return chunk(ns, nil) end")

    print("Load")
    for name in FILES:
        path = ADDON / name
        if not path.exists():
            sys.exit(f"missing {path}")
        try:
            loader(path.read_text(encoding="utf-8"), name, "WarRoom")
        except lupa.LuaError as exc:
            sys.exit(f"{name} failed to load: {exc}")
        check(f"{name} loads", True)

    data = lua.globals().WarRoomData
    wr = lua.globals().WarRoom
    check("Data.lua exposes milestones", len(data.milestones) > 0,
          f"{len(data.milestones)} milestones")
    check("Data.lua exposes 18 equipment slots", len(data.equipment) == 18)
    check("Data.lua exposes money routes", len(data.moneyRoutes) >= 4)
    check("Data.lua exposes professions", len(data.professions) == 5)

    print("\nEvents")
    harness.FireEvent(harness, "ADDON_LOADED", "WarRoom")
    check("ADDON_LOADED initialises the saved variables",
          lua.eval("type(WarRoomDB)") == "table")
    harness.ResetChat(harness)
    harness.FireEvent(harness, "PLAYER_LOGIN")
    text = harness.GetChatText(harness)
    check("PLAYER_LOGIN prints the ready line", "ready" in text.lower(), text[:80])
    frame = lua.globals().WarRoomFrame
    check("panel is built on login", frame is not None)
    check("panel starts hidden", frame.IsShown(frame) is False)

    print("\nPanel")
    lua.execute("WarRoom:Toggle()")
    check("toggle shows the panel", frame.IsShown(frame) is True)
    done, total = wr.Progress(wr)
    check("12 milestones counted", (done, total) == (0, 12), f"{done}/{total}")

    for index in range(1, 6):
        check(f"tab {index} exists", lua.globals()[f"WarRoomTab{index}"] is not None)

    title = lua.globals().WarRoomRow1Title
    check("row font strings are registered", title is not None)
    check("level tab renders its header row", "Fastest route" in (title.GetText(title) or ""),
          str(title.GetText(title))[:60])
    detail = lua.globals().WarRoomRow2Detail
    check("milestone rows carry an action", len(detail.GetText(detail) or "") > 10)

    print("\nTicking")
    lua.execute('WarRoom:SetTab("level")')
    harness.ResetChat(harness)
    fired = harness.FireScript(harness, "WarRoomRow2", "OnClick", "LeftButton")
    check("row click script fires", fired is True, str(fired))
    text = harness.GetChatText(harness)
    check("clicking a row marks it done", "done:" in text.lower(), text[:80])
    check("progress moved to 1/12", wr.Progress(wr) == (1, 12), str(wr.Progress(wr)))
    harness.FireScript(harness, "WarRoomRow2", "OnClick", "LeftButton")
    check("clicking again reopens it", wr.Progress(wr) == (0, 12), str(wr.Progress(wr)))
    harness.FireScript(harness, "WarRoomRow2", "OnClick", "RightButton")
    check("right click skips", lua.eval('WarRoomDB.skipped["weapon-swap"]') is True)
    harness.FireScript(harness, "WarRoomReset", "OnClick")
    check("reset button clears the flags",
          wr.Progress(wr) == (0, 12) and lua.eval("next(WarRoomDB.skipped)") is None,
          str(wr.Progress(wr)))

    print("\nSlash commands")
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("next")')
    text = harness.GetChatText(harness)
    check("/wr next names the first milestone", "fishing pole" in text.lower(), text[:80])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("done weapon-swap")')
    check("/wr done <key> works", wr.IsDone(wr, "weapon-swap") is True)
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("next")')
    text = harness.GetChatText(harness)
    check("/wr next advances to the second milestone",
          "blacksmithing" in text.lower(), text[:80])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("gear")')
    text = harness.GetChatText(harness)
    check("/wr gear lists equipment and empty slots", "Head:" in text and "empty:" in text,
          text[:120])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("profs")')
    text = harness.GetChatText(harness)
    check("/wr profs flags a capped skill", "capped" in text.lower() and "132/150" in text,
          text[:80])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("money")')
    text = harness.GetChatText(harness)
    check("/wr money lists trunk routes", "stranglethorn" in text.lower(), text[:80])
    check("/wr money prices trunk loot", "3g 55s" in text, text[-80:])

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("diag")')
    text = harness.GetChatText(harness)
    check("/wr diag reports the version", "0.1.0" in text, text[:80])
    check("/wr diag reports the panel state", "panel" in text.lower())

    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("nonsense")')
    check("unknown command says so", "unknown command" in harness.GetChatText(harness).lower())

    print("\nTabs")
    fired = harness.FireScript(harness, "WarRoomTab3", "OnClick")
    check("tab click script fires", fired is True, str(fired))
    check("gear tab persists the selection", lua.eval("WarRoomDB.tab") == "gear")
    gear_title = lua.globals().WarRoomRow1Title
    check("gear tab renders", "wearing" in (gear_title.GetText(gear_title) or "").lower(),
          str(gear_title.GetText(gear_title))[:60])
    harness.FireScript(harness, "WarRoomTab5", "OnClick")
    money_title = lua.globals().WarRoomRow1Title
    check("money tab renders", "trunk routes" in (money_title.GetText(money_title) or "").lower(),
          str(money_title.GetText(money_title))[:60])

    print("\nSecret values (Midnight client)")
    harness.returnSecret = True
    harness.ResetChat(harness)
    lua.execute('SlashCmdList["WARROOM"]("status")')
    text = harness.GetChatText(harness)
    check("status survives a secret UnitLevel", "27" in text, text[:80])
    check("level falls back to the snapshot", wr.Level(wr) == 27, str(wr.Level(wr)))
    harness.returnSecret = False

    print("\nClose/refresh")
    lua.execute("WarRoom:Toggle()")
    check("toggle hides the panel", frame.IsShown(frame) is False)
    lua.execute("WarRoom:Show()")
    check("show re-opens it", frame.IsShown(frame) is True)

    print(f"\n{count - len(failures)}/{count} checks passed")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
