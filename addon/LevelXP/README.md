# Level XP

A standalone WoW Forever addon with a high-contrast, cyan-bordered HUD pinned to the top-center UI layer. It displays current-level XP progress and exact XP remaining, for example:

```text
37% - (12,345 XP to level up)
```

Targets Interface 16001 (Forever 1.60.1 / Midnight client).

## Install

Copy the `LevelXP` folder into the game's `Interface/AddOns` folder, or extract `release/LevelXP-0.1.4.zip` there. The result should be:

```text
.../_forever_/Interface/AddOns/LevelXP/LevelXP.toc
```

Enable **Level XP** at character select, then `/reload` or restart if newly installed. The bordered HUD appears at the top-center of the screen, above other UI layers. Updating from an earlier version resets its saved position, size, and hidden state once. The visible header, text, border, and progress textures are now attached directly to `UIParent` instead of being children of the control frame; the frame remains only for drag/resize input. It is created without a reusable global name and its dimensions use individual setters. If you hide it later, use `/xp show` to bring it back.

## Use

- Drag the display to move it.
- Drag the bottom-right corner to resize it.
- `/xp` toggles the display.
- `/xp show` or `/xp hide`
- `/xp lock` / `/xp unlock` to prevent or allow moving/resizing.
- `/xp reset` restores the top-center position and large default size.
- `/xp status` reports whether the frame is shown and its dimensions.
- `/xp help` lists commands.

The display updates on XP/level events and checks once per second as a fallback. Position, size, lock state, and visibility persist between sessions. It reads the player's XP using `UnitXP("player")` and `UnitXPMax("player")`. At max level (or when the client reports no XP cap), it displays `MAX LEVEL`.

The addon's layout and behavior have not been verified inside a live client; harness checks can validate the Lua calculations and event wiring, not in-game presentation.
