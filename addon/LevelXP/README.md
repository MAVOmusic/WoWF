# Level XP

A WoW Forever XP HUD below the player's rage/energy/mana bar. It defaults to 100% full-HUD scale so its width matches the power bar; the bottom-right grip resizes width and height after detaching, and `/xp scale 30-200` sets the whole panel proportionally. The percentage and exact XP remaining are split onto two lines:

```text
37% - (12,345 XP to level up)
```

Targets Interface 16001 (Forever 1.60.1 / Midnight client).

## Install

Copy the `LevelXP` folder into the game's `Interface/AddOns` folder, or extract `release/LevelXP-0.1.9.zip` there. The result should be:

```text
.../_forever_/Interface/AddOns/LevelXP/LevelXP.toc
```

Enable **Level XP** at character select, then `/reload` or restart if newly installed. On first load, it anchors below `PlayerFrameManaBar` and uses the bar's width as its base size, at 100% scale. The resizer allows widths down to 72 px after detaching. Updating to this version resets the previous position and layout once. Dragging or using the resize grip detaches it; `/xp reset` reattaches it.

## Use

- The default 100% panel width matches the player power bar. `/xp scale` changes the whole panel proportionally.
- Drag the display to move it away from the power bar.
- Drag the bottom-right corner to detach and resize both width and height; text and title font sizes automatically adjust to stay inside the box.
- The whole-number percentage is neon green.
- `/xp scale 30` through `/xp scale 200` scales the entire HUD proportionally.
- `/xp` toggles the display.
- `/xp show` or `/xp hide`
- `/xp lock` / `/xp unlock` to prevent or allow moving/resizing.
- `/xp reset` reattaches below the player power bar at matching width.
- `/xp status` reports visibility, size, anchor, and layout version.
- `/xp help` lists commands.

The display updates on XP/level events and checks once per second as a fallback. Position, size, lock state, and visibility persist between sessions. It reads the player's XP using `UnitXP("player")` and `UnitXPMax("player")`. At max level (or when the client reports no XP cap), it displays `MAX LEVEL`.

The addon's layout and behavior have not been verified inside a live client; harness checks can validate the Lua calculations and event wiring, not in-game presentation.
