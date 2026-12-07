# Level XP

A compact WoW Forever XP HUD that sits directly beneath the player's rage/energy/mana bar and matches its width. The percentage and exact XP remaining are split onto two readable lines, for example:

```text
37% - (12,345 XP to level up)
```

Targets Interface 16001 (Forever 1.60.1 / Midnight client).

## Install

Copy the `LevelXP` folder into the game's `Interface/AddOns` folder, or extract `release/LevelXP-0.1.6.zip` there. The result should be:

```text
.../_forever_/Interface/AddOns/LevelXP/LevelXP.toc
```

Enable **Level XP** at character select, then `/reload` or restart if newly installed. On first load, it anchors below `PlayerFrameManaBar` (the player power bar) and sizes itself to that bar's width. Updating to this version resets the previous position and layout once. Dragging detaches it from the power bar; `/xp reset` reattaches it.

## Use

- The compact panel is the same width as the player power bar; the XP percentage and exact remaining XP use two lines.
- Drag the display to move it away from the power bar.
- Drag the bottom-right corner to resize it. While power-bar-anchored, its width stays matched to the bar.
- `/xp` toggles the display.
- `/xp show` or `/xp hide`
- `/xp lock` / `/xp unlock` to prevent or allow moving/resizing.
- `/xp reset` reattaches below the player power bar at matching width.
- `/xp status` reports visibility, size, anchor, and layout version.
- `/xp help` lists commands.

The display updates on XP/level events and checks once per second as a fallback. Position, size, lock state, and visibility persist between sessions. It reads the player's XP using `UnitXP("player")` and `UnitXPMax("player")`. At max level (or when the client reports no XP cap), it displays `MAX LEVEL`.

The addon's layout and behavior have not been verified inside a live client; harness checks can validate the Lua calculations and event wiring, not in-game presentation.
