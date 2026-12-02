# War Room

Warrior war room — what to do next, in what order, with buttons that act.

## Install

1. Put the `WarRoom` folder into `World of Warcraft\_retail_\Interface\AddOns\`
   (or unzip `release/WarRoom-<version>.zip` there — it already contains the folder).
2. **Restart the client** (a new addon is not picked up by `/reload`).
3. Type `/wr`.

## The panel

| Tab | What it shows |
|---|---|
| **Level** | The 27 → 40 plan in order, with tips |
| **Next** | The single next move: where, what, why |
| **Gear** | Every slot from the last armory capture; empty slots marked |
| **Profs** | Skill / cap, capped skills flagged, the next step |
| **Money** | Trunk routes by boxes/hour, and what trunks are worth |

**Left-click a row** = mark it done. **Right-click** = skip it. The action bar does the same for the
next open milestone, plus `Next`, `Reset` and `Help`. Progress is saved per character in `WarRoomDB`.

## Commands

| Command | Does |
|---|---|
| `/wr` | open / close the panel |
| `/wr next` | print the single next move |
| `/wr level` · `gear` · `profs` · `money` | the same content in chat |
| `/wr done <n\|key>` · `skip <n\|key>` | tick something off without the panel |
| `/wr reset` | clear done/skipped |
| `/wr status` | character, data build, progress |
| `/wr diag` | versions, data counts, panel state — paste this when reporting a bug |

## Files

- `WarRoom.toc` — load order: Data → Core → UI, `## Interface: 16001`
- `Core.lua` — saved state, plan logic, slash commands, events (every handler in `pcall`)
- `UI.lua` — the panel: tab strip, 16-row list, action bar
- `Data.lua` — **generated** by `scripts/build_warroom.py`, never edited by hand

Every claim in the data carries a `verification` tag: `armory` (read off the capture),
`observed` (seen in game by the player), `classic` (vanilla knowledge, not yet re-tested here).
