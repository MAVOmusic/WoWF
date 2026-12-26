# Level XP 0.2.0

Standalone World of Warcraft Forever (Interface 16001) XP HUD and mob-kill estimator. It runs without Mavo Addondon or other addon dependencies.

## Install

1. Copy the `LevelXP` folder into `World of Warcraft\\_forever_\\Interface\\AddOns\\` (or extract `release/LevelXP-0.2.0.zip` there).
2. Enable **Level XP** at the character-selection screen and `/reload` if needed.
3. A small book button appears beside the minimap. **Left-click** it to open XP Settings; **right-click** it to show or hide the HUD.

If Mavo Addondon is installed too, use only one copy of the XP HUD; disable or remove the standalone Level XP addon to avoid duplicate HUDs.

## Features

- XP progress, remaining XP, and a seven-row mob-level forecast.
- **Stable** preserves the single live-pool estimate. **Beta** shows separate normal and fully-rested kill estimates per mob level. Switch versions in XP Settings.
- Detected Well Fed (+5%) and sleeping-bag (+3%) bonuses are included in both Beta scenarios and refresh as the buffs change. Stable uses the actual available rested pool; Beta’s rested column assumes enough rested pool to cover the forecast.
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
