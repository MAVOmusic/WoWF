# FISHING — quiet pools vs. money boxes

Two different questions, two different answers. Both are answered below; the numbers come
from the **in-game Fishing Book** (user screenshots, `observed 2026-12-02`), transcribed into
`data/catalog/fishing.json` — 58 zones, 5 loot bands.

**Rule that governs everything here:** the Fishing Book's "Needs about" number is the **loot
band of your fishing skill**, not the level of the map you stand in. Two level-30 zones can have
completely different tables. Nothing about the zone's mob level predicts what you catch.

---

## Part 1 — "Is Darkshore the same loot as Stranglethorn Vale?"

**No. Completely different tables.**

| | Darkshore | Stranglethorn Vale |
|---|---|---|
| Book "Needs about" | **1** | **130** |
| What you catch | starter fish only (Raw Brilliant Smallfish / Raw Longjaw Mud Snapper tier) | Rockscale Cod, Oily Blackmouth, Firefin Snapper, Stranglekelp, Spotted Yellowtail, Stonescale Eel |
| **Boxes** | **none** | **Iron Bound Trunk 4% + Mithril Bound Trunk 3%** |
| Book value / hour | not shown (starter band is not where money is) | **6g 3s 12c/hr** at 235 catches/hr |

Darkshore is a **band-1** zone: it is where the game teaches you to fish. **Pools roll the zone's
band too** (see Part 3), so Darkshore's wreckage cannot drop a trunk either — you have to be in
band-130 water, open water or pool, for trunks to exist at all. Stranglethorn is band-130 and trunk-drops about **7%**
of casts — roughly **13–16 boxes per hour** at the Book's catch rate.

That is why you made 6 gold there and nothing in Darkshore: the money is not the fish, it is the
**box items**. Band-1 water is a treadmill.

## Part 2 — Which zones actually pay (box ranking)

Ranked by box/hour, not by catch rate — a 100% catch zone that drops nothing valuable is worse
than an 82% zone that drops trunks.

| Rank | Zone | Band | Boxes | Book value | Status |
|---|---|---|---|---|---|
| **1** | **Stranglethorn Vale** | 130 | Iron Bound Trunk 4%, Mithril Bound Trunk 3% | **6g 3s 12c/hr**, 235/hr | `observed` |
| 2 | Dustwallow Marsh (west coast) | 130 | same band table expected | unknown | `todo` — **test it** |
| 3 | Desolace (west beach) | 130 | same band table expected | unknown | `todo` — test it |
| 4 | Arathi Highlands / Alterac / Badlands | 130 | same band table expected | unknown | `todo` — test it |
| 5 | Band-205 zones (Tanaris, Feralas, Hinterlands, Azshara, Un'Goro…) | 205 | higher-tier boxes expected | unknown | `todo` — **out of reach until 205 skill** |
| — | Wetlands | 55 | **none** (Raw Rainbow Fin Albacore 50, Firefin Snapper 50) | low | `observed` |
| — | Swamp of Sorrows | 130 | **none** — fish only (Mithril Head Trout 63, Bristle Whisker Catfish 38) | 89% catch, no boxes | `observed` |
| — | Darkshore and the other 18 starter zones | 1 | none | ~0 | `observed` |

**Important caveat, stated honestly:** the Book gives per-zone tables, and Wetlands and Swamp of
Sorrows prove that *same band ≠ same table*. So "band 130" is a strong hint, not a promise —
each zone has to be read off the Book before it can be trusted. Only Stranglethorn is confirmed
so far.

**The aggregate row is the proof that low bands are a waste of time:** "Eastern Kingdoms (all
zones)", needs 212, 94% catch, 210 catches/hr → **0g 8s 47c/hr**. Near-perfect catch rate,
almost no money. Fishing income is box income.

## Part 3 — Wreckage and fish pools DO drop trunks

**Corrected 2026-11-30 from the player's own catches.** An earlier version of this file claimed
pools never drop boxes. That was wrong:

> "Stranglethorn Vale gave the oily school which given trunk." — Oily Blackmouth School in STV
> produced an **Iron Bound Trunk**. Floating Wreckage in the same water produced trunks too, and
> the 6 gold came from selling what was inside them: potions, reagents, gear.

**The rule that fits every observation so far:** a pool rolls **its zone's loot band** and then
adds the pool's own fish. So:

| Water | Band | Trunks? |
|---|---|---|
| Any pool — wreckage, blackmouth, firefin, **stonescale eel** — in **band 130+** water | 130+ | **yes** |
| Same pools in **band 1–55** water (Darkshore, Wetlands, Ashenvale…) | 1–55 | **no** — starter/reagent table only |
| Open water, band 130+ | 130+ | yes (STV: ~7% of catches) |

Consequences:

- **Trunk hunting = getting into band 130+ water, then fishing pools.** Pools are the better
  target because a pool cast still rolls the band table *and* pays blackmouth/firefin on top.
- **Band-1 water is a treadmill no matter what you fish there** — pool or open water.
- Reagents are not the goal in themselves; they are what trivially funds itself while you chase
  trunks. Sell Blackmouth/Firefin as oils, not as fish, if you can.
- **A pool catch can be several fish at once** — a Stonescale Eel school gave 3 eels in a single
  catch (observed 2026-11-30).
- **The trunk contents are the real money, and bags are the spike:** a Mithril Bound Trunk gave a
  **Journeyman's Backpack** (14 slot) — 62s 50c to a vendor, **3g 55s** on the auction house. See
  `docs/WRECKAGE.md` for the maths.
- Honest gap: nobody has measured whether pool casts have a **higher** trunk chance than open
  water. That is worth one hour of counting.

Where to go with that rule, for a level-27 Alliance warrior: **[`docs/WRECKAGE.md`](WRECKAGE.md)**.

## Part 4 — Quiet pools without the crowd (the Job-5 answer, still valid)

Vanilla-era knowledge (`verification: classic`, not re-tested on Forever) — pool density and
respawn timers are server-side and may differ here.

| Rank | Zone | Why | Getting there |
|---|---|---|---|
| **1** | **Darkshore** (10-20, Alliance) | Long coast, 10-20 mobs, most Alliance players are in the Eastern Kingdoms so the shoreline is usually empty. Best traffic-to-safety ratio at 27. | Boat from Menethil Harbor |
| **2** | **Wetlands** (20-30, Alliance) | Coast west and north of Menethil has pools and almost nobody fishing them. Two-minute commute from Stormwind. | Flight point / Menethil |
| **3** | **Ashenvale — Zoram Strand** | Remote contested coast; pairs with Blackfathom Deeps runs. | Darkshore → Ashenvale |
| 4 | **Desolace** west beach | The emptiest water in the 30s, but beach mobs are 30-35. Go at 30+. | Kalimdor |
| 5 | **Dustwallow Marsh** west coast | Quiet, but mobs 35-40. 35+. | Theramore |
| — | **Stranglethorn Vale** | Highest yield per lap on paper, lowest in practice right now (contested by other fishers). | where you are |

## Practical notes

- **Pools are the spawn, the coast is the map.** Pick a stretch of beach with no quest hub on it
  and walk the waterline; pools pop on a respawn timer, so a long quiet beach beats a short busy
  one even with fewer nodes visible at once.
- **A warrior cannot outrun a hunter, so stop racing.** No speed boost until the level-40 mount;
  the winning move is water where there is no one to race.
- **You are at 225/225, so every band-130 zone is open to you.** The bottleneck is knowing which
  zone is worth standing in — that is what `fishing.json` is for.
- **Do not fish with the pole equipped while you fight.** The 2026-12-02 snapshot has the Strong
  Fishing Pole as main hand and an **empty off hand** — 5.7 dps vs 11+ for a real weapon. Swap it
  out before pulling.
- **Bank the fish, don't vendor it.** Oily Blackmouth and Firefin Snapper feed Alchemy; price them
  on the auction house before dumping.

## Where the data lives

- `data/catalog/fishing.json` — 58 zones, `skill_needed` (book band), `water`, `continent`,
  `catches[]`, `catch_rate`, `value_per_hour`, `catches_per_hour`, `verification`; plus
  `pool_loot` and a `bands_note` explaining bands-not-maps.
- DB: `fish_zone`, `fish_catch` tables, view **`v_box_zones`** (zones that ever dropped a trunk,
  with value/hour).
- Workbook: **`Fishing`** sheet (58 rows, editable, validated column I) and **`FishDrops`** sheet
  (every drop row + the box-zone block).
- In game: **`/fw fish`** or the **Fish** tab — box zones first, then pools, then the untested list.
