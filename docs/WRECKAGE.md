# WRECKAGE — where a level-27 Alliance warrior fishes for trunks

**The question (2026-11-30):** *"As an Alliance Human Warrior where to fish for wreckages? I need
more trunks than this — we're way far from guild tab, mount cost and so on."*

**Latest observation (2026-11-30):** a **Stonescale Eel school** in Stranglethorn gave **3 Stonescale
Eel plus a Mithril Bound Trunk**, and that trunk contained a **Journeyman's Backpack (14 slot)** —
62s 50c to a vendor, **3g 55s** on the auction house. Two lessons: every fish-family pool carries
trunks, and the money is in what comes *out* of the box.

**The rule that decides everything:** a pool rolls **its zone's loot band**. Trunks exist only in
**band 130+** water (`data/catalog/fishing.json` → `pool_rule`). Wreckage and fish schools in
Darkshore, Wetlands or Ashenvale cannot give you a trunk no matter how many you open.

So the hunt is: **band-130 water → fish every pool on the coast → open the trunks → sell the
contents.** You already proved this works in Stranglethorn (Iron Bound Trunk out of an Oily
Blackmouth School).

---

## Your constraints, stated plainly

| Fact | Value | Effect on this plan |
|---|---|---|
| Level | 27 | Band-130 zones are 30–37 mobs: you can stand in the water, you cannot farm the beach |
| Fishing | 225/225 | Every band-130 zone is open; band 205 unlocks at 205 skill too, but those zones are 40+ mobs |
| Gear | 1019 HP, 1238 armor, 13.3% crit | You survive one pull, not two |
| Weapon | Strong Fishing Pole, **off hand empty** | 5.7 dps while equipped — put the pole away before you fight, or you lose the fight |
| Mount | none until 40 | Travel time is real; pick one zone and stay |
| Gold | near zero | Fishing is the income, so downtime = no income |

## The routes, ranked

| # | Zone (band) | Alliance hub & travel | Mobs | Danger | Boxes/hr | Status |
|---|---|---|---|---|---|---|
| **1** | **Stranglethorn Vale** (130) — coast from the Rebel Camp beach south to the Bloodsail camp | Stormwind → Duskwood → STV north gate → Rebel Camp, ~3 min to water | 30-37 | medium | **13-16 boxes/hr**, **6g 3s 12c/hr** | **measured** |
| **2** | **Arathi Highlands** (130) — Faldir's Cove and the west waterline | Menethil → Thandol Span → Refuge Pointe → west to the cove | 30-37 | medium | unknown | `todo` — **next trip** |
| **3** | **Dustwallow Marsh** (130) — west beach off Theramore | Menethil → **boat** → Theramore, water is right there | 35-40 | high | unknown | `todo` |
| 4 | **Desolace** (130) — west beach off Nijel's Point | Theramore → Barrens → Thousand Needles → Desolace (long, Horde country) | 30-36 | high | unknown | `todo` |
| 5 | **Alterac Mountains** (130) — Lordamere shore | Menethil → Southshore → north along the lake | 30-40 | high | unknown | `todo` |
| — | Band 205 (Tanaris, Hinterlands, Feralas, Azshara) | after 40, with the mount | 40-55 | — | better tier | later |
| ✗ | Darkshore, Wetlands, Ashenvale, any band 1-55 water | easy, safe | low | none | **zero** — wrong band | skip for money |

### Why Stranglethorn stays #1 even though it is contested

It is the only zone with a measured number, and 6g 3s 12c/hr is the ceiling of everything the
Fishing Book reports — the next best row in the whole Book is 8 silver. A quiet zone with an
unmeasured table is a gamble; the crowded zone with 13-16 trunks an hour is a known wage.

### Why Arathi is the one worth testing

Same band, same coast type, an Alliance flight point at Refuge Pointe, and the water around
Faldir's Cove is a literal shipwreck — exactly the geography that holds wreckage. It is also a
fraction of STV's fishing traffic. One hour there with the Book open tells you whether it matches.

## Maximising trunks per hour (the levers that actually move)

1. **Fish pools, not empty water.** A pool cast rolls the band table *and* pays blackmouth /
   firefin. Same trunk chance, more value per cast. Walk the waterline; do not stand still.
2. **Never fight with the pole equipped.** 5.7 dps against 30+ mobs is a death, and a death is two
   minutes plus a corpse run. Swap to a real weapon before the pull.
3. **Opens are worth more than the trunk — and bags are the jackpot.** Observed: Journeyman's
   Backpack (14 slot) out of a Mithril Bound Trunk — **62s 50c vendor vs 3g 55s auction (5.7x)**.
   One bag is worth about eight trunks at the average yield. So: bags → AH always, greens → AH if
   the market is thin, Blackmouth/Firefin → **oil** if you can, Rumsey Rum → AH, greys → vendor.
   Stonescale Eel is the raider reagent (Stonescale Oil → Flask of the Titans) — price it on the AH
   before dumping it; you cannot use it yourself without Alchemy 250.
4. **Empty bags are lost trunks.** With 16-slot bags you cap out fast on a good hour. Bank fish,
   keep trunks, vendor greys — every full-bag minute is zero income.
5. **Band 205 later, not now.** At 225 fishing you can *fish* Tanaris tomorrow; you cannot survive
   its beach at 27. It becomes the better farm at 40, alongside the mount.

## The money math (and why the mount is 15+ hours away)

Vanilla-era prices, `verification: classic` — check the Forever vendors:

| Item | Classic cost |
|---|---|
| Riding training (level 40) | 10g |
| Normal mount | 100g (90g at Honored with your own faction) |
| **Total** | **~100-110g** |

At the measured STV rate of **6g 3s/hr**, 100g is about **16 hours of fishing**. Spread over the
~14 trunks an hour that is roughly **43 silver per trunk** on average — which is exactly why one
bag at 3g 55s is a visible spike, and why posting bags instead of vendoring them moves the hourly
number more than any fishing technique does. That is the honest
number, and it is why "more trunks than this" matters: the only ways to beat it are more trunks per
hour (pool uptime, band 205) or selling the box contents well (bags and oils on the AH, not the
vendor).

Guild bank tab: not a vanilla feature — Forever is a retail-client server, so the price is set by
the server and is not something I can quote. Check the guild vendor in-game before budgeting.

## What to record after each trip

The Book is the source of truth, so one hour of fishing = one row of data:

1. Zone + band + water type.
2. Book catch % and **value / hour** for that zone.
3. **Trunk count** in that hour (this is the number that ranks zones, not the catch %).
4. Whether the trunks came from **pools or open water** — still an open question worth counting.

Then update `data/catalog/fishing.json` (`trunk_routes` + the zone's `catches[]`,
`verification: observed`) and the Book row stops being a guess.

## Where this lives in the repo

- `data/catalog/fishing.json` → `pool_rule` (pool rolls the band) + `trunk_routes` (this ranking).
- DB: `trunk_route` table; workbook: **`TrunkRoutes`** sheet.
- In game: **`/fw fish`** or the **Fish** tab — trunk routes first, then measured tables, then pools.
