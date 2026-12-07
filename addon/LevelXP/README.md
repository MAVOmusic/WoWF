# Level XP

A tiny standalone WoW Forever addon that displays current-level XP progress and the exact XP remaining, for example:

```text
37% - (12,345 XP to level up)
```

Targets Interface 16001 (Forever 1.60.1 / Midnight client).

## Install

Copy the `LevelXP` folder into the game's `Interface/AddOns` folder, or extract `release/LevelXP-0.1.0.zip` there. The result should be:

```text
.../_forever_/Interface/AddOns/LevelXP/LevelXP.toc
```

Enable **Level XP** at character select, then `/reload` or restart if newly installed.

## Use

- Drag the display to move it.
- Drag the bottom-right corner to resize it.
- `/xp` toggles the display.
- `/xp show` or `/xp hide`
- `/xp lock` / `/xp unlock` to prevent or allow moving/resizing.
- `/xp reset` restores the default position and size.
- `/xp help` lists commands.

The display updates on XP/level events and checks once per second as a fallback. Position, size, lock state, and visibility persist between sessions. It reads the player's XP using `UnitXP("player")` and `UnitXPMax("player")`. At max level (or when the client reports no XP cap), it displays `MAX LEVEL`.

The addon's layout and behavior have not been verified inside a live client; harness checks can validate the Lua calculations and event wiring, not in-game presentation.
