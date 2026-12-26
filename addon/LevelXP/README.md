# Level XP 0.2.1

Standalone World of Warcraft Forever (Interface 16001) XP HUD and mob-kill estimator. It runs without Mavo Addondon or other addon dependencies.

## Install

1. Copy the `LevelXP` folder into `World of Warcraft\\_forever_\\Interface\\AddOns\\` (or extract `release/LevelXP-0.2.1.zip` there).
2. Enable **Level XP** at the character-selection screen and `/reload` if needed.
3. A small book button appears beside the minimap. **Left-click** it to open XP Settings; **right-click** it to show or hide the HUD.

If Mavo Addondon is installed too, use only one copy of the XP HUD; disable or remove the standalone Level XP addon to avoid duplicate HUDs.

## Features

- XP progress, remaining XP, and a seven-row mob-level forecast.
- **Beta is the default.** `N` is the no-rested estimate and `R` is the fully-rested estimate for each mob level. The heading labels these scenarios; hover a row for the details.
- **Stable** preserves the single estimate based on your live rested pool. Both versions show the same XP remaining to level; their mob counts differ because their rested-pool assumptions differ.
- Detected Well Fed (+5%) and sleeping-bag (+3%) bonuses apply to both Beta estimates and refresh as the buffs change. Stable uses the actual available rested pool; Beta’s rested column assumes enough pool to cover that forecast. The one-time update changes previous default-Stable installations to Beta; a later explicit Stable choice stays saved.
- Bundled base mob-XP presets, editable per-character XP values, and optional automatic learning from confirmed XP gains.
- Drag the HUD to move it; drag the lower-right grip to resize. `/xp` toggles the HUD, and `/xp settings` opens settings.

## Slash commands

- `/xp` or `/xp toggle` — toggle the HUD
- `/xp show` / `/xp hide`
- `/xp settings` — open XP Settings
- `/xp lock` / `/xp unlock`
- `/xp scale 30-200`
- `/xp reset` — reset position and size
- `/xp status` / `/xp help`

This addon is a standalone package of the LevelXP component. Its saved settings use `LevelXPDB`.
