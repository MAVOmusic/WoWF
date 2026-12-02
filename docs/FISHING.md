# FISHING — where to find Floating Wreckage without the crowd

**Question (2026-12-02):** level 27 Alliance warrior, fishing 225/225, Stranglethorn Vale coasts
are packed to the point that a hunter of the same level outruns him between pools. Where else?

All rows below are `verification: classic` — vanilla-era knowledge, **not yet confirmed on
WoW Forever**. Pool density and spawn timers are server-side and may differ here.

---

## What a Floating Wreckage is

A coastal pool that shows up as debris on the water. Fishing it gives **Oily Blackmouth,
Firefin Snapper and Stranglekelp** — the two fish are Alchemy reagents, which is exactly why
other players are sitting on your beaches. Pool catches **ignore your fishing skill**, so
being capped at 225 costs you nothing; the only scarce resource is undisturbed pools.

Sibling pools to watch for on the same coast: *Oily Blackmouth School*, *Firefin Snapper
School*. Inland water is a different table entirely (*School of Fish*, *Sagefish*), so a lake
will not give you blackmouth.

---

## The short answer for you

| Rank | Zone | Why | Getting there |
|---|---|---|---|
| **1** | **Darkshore** (10-20, Alliance) | Long coast, 10-20 mobs, most Alliance players are in the Eastern Kingdoms so the shoreline is usually empty. Best traffic-to-safety ratio at 27. | Boat from Menethil Harbor |
| **2** | **Wetlands** (20-30, Alliance) | Coast west and north of Menethil has pools and almost nobody fishing them. Your two-minute commute from Stormwind. | Flight point / Menethil |
| **3** | **Ashenvale — Zoram Strand** | Remote contested coast; pairs with Blackfathom Deeps runs. | Darkshore → Ashenvale |
| 4 | **Desolace** west beach | The emptiest water in the 30s, but beach mobs are 30-35. Go at 30+. | Kalimdor |
| 5 | **Dustwallow Marsh** west coast | Quiet, but mobs 35-40. 35+. | Theramore |
| — | **Stranglethorn Vale** | Highest yield per lap on paper, lowest in practice right now. | where you are |
| ✗ | **The Barrens** east coast | Dense wreckage, Horde territory. Not an Alliance spot. | — |
| ✗ | **Azshara** | The quietest water in the game, but 45-55 mobs. Later. | — |
| ✗ | **Tanaris** | Busy around Steamwheedle, 40+. | — |

## Practical notes

- **Pools are the spawn, the coast is the map.** Pick a stretch of beach with no quest hub on
  it and walk the waterline; pools pop on a respawn timer, so a long quiet beach beats a short
  busy one even with fewer nodes visible at once.
- **A warrior cannot outrun a hunter, so stop racing.** With no speed boost until your level
  40 mount, the winning move is a zone where there is no one to race. Darkshore is that zone.
- **Darkshore route:** Auberdine is the only hub. Fish north along the beach first, then the
  southern stretch toward Ashenvale. Both are 10-20 mobs — you can kill anything that
  interferes with a 1019 HP, 1238 armor, 13.3% crit character.
- **Do not fish with the pole on and forget it.** The 2026-12-02 armory snapshot has the
  Strong Fishing Pole equipped as your main hand and the off hand empty — 5.7 dps against
  11+ for a real weapon. That is the single biggest damage loss on the character right now.
- **Bank the fish, don't vendor it.** Oily Blackmouth and Firefin Snapper feed Alchemy; price
  them on the auction house before dumping.

## Where the data lives

- Zones: `zone` table / `Zones` sheet — Darkshore, Desolace, Dustwallow, Tanaris, Azshara,
  The Barrens were added for this question.
- Pool rows: `farm_source` — keys `wreck-*`, one per coastal stretch, with a traffic note.
- In game: `/fw farm` lists the zones in your level band; the Farm tab shows the same.
