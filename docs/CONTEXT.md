# CONTEXT — WoWF (WoW Forever) Character Mapping

> This file is the **always-growing context panel**. Read it first, in any session.
> It is not a summary of the code — it is the memory of *why* the repo exists.
> Never delete entries. Append, then correct.

Last updated: **2026-12-03** · Repo version: **v0.7.71 candidate** · Mavo Addondon **1.0.19** is the current renamed, unified package. Checker is bundled inside; the standalone Checker addon is optional. Legacy WarRoom saved variables and `/wr` commands remain compatible.

### Current Mavo Addondon acceptance state (1.0.19 candidate)

- The `MavoAddondon` folder/package replaces the old `WarRoom` install. Remove or disable the old folder before installing the renamed package to avoid loading both copies; saved settings are retained.
- Personal Bank layout is compact: bank slots and footer, divider, backpack slots, then the original money-left/backpack-free-right footer; slot buttons resize to fit.
- Guild Bank opens the shared pane with accessible tabs and secure native-handler right-click deposits/withdrawals. Auctionator completion refreshes Checker immediately with a `Finished processing … items` chat fallback.
- Verification: WarRoom **706/706**, standalone Checker **57/57**, Level XP **6/6**, Forever Companion **52/52** in headless simulations. Compact sizing and estimate persistence need live-client confirmation.
- Level XP uses one panel; percent and bold-yellow XP left share the top row. Percentage fill is bold light blue with rested XP and bold light purple without it; Well Fed adds a thin neon-yellow outline beneath the fill, keeping the fill color readable. Five larger colored level bands and bold silver counts remain below.
- Version 1.0.15 cleans zero XP entries and prevents auto-learn from overwriting positive manual mob XP, including when rested-pool math yields zero. The resize floor is 220x140 and default HUD height is 155.
- Version 1.0.16 infers base mob XP from observed player XP progression on dead-target XP updates, carries attribution across level-ups, subtracts rested-pool changes where available, uses a fallback rested multiplier when subtraction collapses, and independently removes the fixed +5% Well Fed kill bonus.
- Version 1.0.17 removes the positive-value guard: when a kill is successfully attributed and its normalized XP gain is measured, that live estimate replaces an existing manual estimate and refreshes the forecast and the open settings row.
- Version 1.0.18 renders the Well Fed percentage with a bold colored fill above normal-weight neon-yellow outline layers, so the rested-state fill color remains readable.
- Version 1.0.19 matches `UNIT_DIED` combat-log entries to the selected target GUID and queues its level before XP updates to improve kill registration; it also lets `0` clear a mob XP value, shows unknown forecast values in red, brightens/thickens the neon outline, and enlarges XP-left text. The handler is read-only; the blocked-action popup remains unroot-caused.
- Comparing bundled 1.0.9 and 1.0.10 archives shows `PLAYER_TARGET_CHANGED` and `COMBAT_LOG_EVENT_UNFILTERED` were added to LevelXP in 1.0.10. Version 1.0.14 removed both as version-correlated candidates; 1.0.19 reintroduces only read-only combat-log death capture for XP attribution, not the target-change event. The actual client callsite remains unproven. `/wr taint` remains available if the popup persists.
- Current candidate archive: `release/MavoAddondon-1.0.19.zip` · SHA-256 `b977e5d9c516ac0b94fc8037986323a55adc28325b33256e94df12b24fad6109`; `release/MavoAddondon-1.0.18.zip` is the prior release. `release/WarRoom-0.6.3.zip` is historical, while `release/Checker-0.2.5.zip` is the optional standalone Checker package.

### Historical WarRoom acceptance state (0.5.34)

- Candidate artifact: `release/WarRoom-0.5.34.zip` · SHA-256 `a2db0b7e29b859db5b53b2d003c466b18d6937ef23fdec3e8b510a4a3b784a45`.
- Latest live report confirms: scrolls are used; Craftsman's Writ right-click behavior is now working; food is consumed; Bright Baubles right-click works; switching the item after a bad attempt works; no extra black spaces; no error/chat spam or visible macro behavior. Bank placements now work properly.
- The user confirms the 0.5.33 WarRoom bank transfer route now works correctly. Record bank↔bag right-click transfer as live-accepted.
- Existing reports remain positive for item-use, visual behavior, and bank placements. `PurchaseBankTab()` remains protected and uncalled.
- **New live acceptance needed:** test 0.5.34 with Bright Baubles and a sharpening stone; confirm right-click opens the CharacterFrame so equipped gear can be selected, and that ordinary items do not unexpectedly open it.
- Harness tests (560/560 WarRoom, 47/47 general) simulate transfers and menu behavior; only the bank transfer behavior is live-confirmed.

---

## 1. Mission

Give the player a queryable model of their WoW Forever character so we can **predict**
what to equip next, **where** to get it, and **where** to farm (items, gold, ore, cloth,
fish) for maximum benefit at the current level — then keep that model fresh.

Two deliverables, one source of truth:

| Deliverable | Path | Role |
|---|---|---|
| SQLite DB | `data/wowf.db` | Queryable model (built, not hand-edited) |
| Excel workbook | `data/wowf.xlsx` | Human view + editable on the go |
| In-game addon | `addon/ForeverCompanion/` | Same plan, inside the client |
| Installable package | `release/ForeverCompanion-<ver>.zip` | One file to drop into AddOns (GitHub release asset too) |
| Canonical JSON | `data/characters/`, `data/catalog/` | Editable source of truth |

Rule: **JSON is authoritative → DB and XLSX are generated.** Edits made in Excel are
merged back into JSON with `scripts/import_xlsx.py`, never written to the DB directly.

---

## 2. Character (canonical facts)

| Fact | Value |
|---|---|
| Character | **Mavo Music** (Forever naming = First `Mavo` + Surname `Music`) |
| Key | `us/mavo-music` |
| Region | **US** — WoW Forever is US **or** EU only, no sub-realms |
| Mode | Normal (`forever`) |
| Faction / Race / Class | Alliance / Human / **Warrior** |
| Build | **Fury** (29 points); Arms 0, Protection 0. Key ranks: Cruelty 5/5, Unbridled Wrath 5/5, Furious Precision 3/3, Blood Craze 3/3, Dual Wield Specialization 5/5, Death Wish 1/1, Gore Drinker 2/2, Improved Whirlwind 2/2, Flurry 2/3 |
| Level / item level | **38 / 37** (Armory capture 2026-12-03; source reports last online Dec 19, 2026, an anomalous future timestamp) |
| Guild | `<Mustard Network>` |
| Professions | Mining 253/300 · Blacksmithing 240/300 · Cooking 237/300 · Fishing 236/300 · First Aid 225/300 |
| Weapons | Excavator's Brand (main hand) + Gloom Reaper of the Champion (off hand); Concealed Hand Crossbow and Razor Arrow equipped |
| Armory | https://wowarmory.gg/?region=us&forever=mavo-music |

Because Forever uses `First Surname`, the armory slug is unique **per region** — there is
no realm field and no numeric character id. **Identity = `region + slug`.**

---

## 3. Decisions log (append-only)

| # | Date | Decision | Why |
|---|---|---|---|
| D1 | 2026-11-27 | Canonical data lives in JSON; DB + XLSX are generated artifacts | Keeps diffs reviewable and lets Excel be a scratchpad without corrupting the model |
| D2 | 2026-11-27 | Item identity = `item_key` slug (name-based) + nullable `item_id` | The armory exposes icon file ids, not real item ids. Slugs work today; ids can be filled later |
| D3 | 2026-11-27 | Every row carries a `verification` field: `armory` / `classic` / `todo` | Separates what the armory proved from what is general Classic-Era knowledge that still needs in-game checking |
| D4 | 2026-11-27 | No numeric character id; key on `us/mavo-music` | The armory has none, and names are unique per region |
| D5 | 2026-11-27 | Rebuild cadence: after **every** user request, or after every **5** completed work units, whichever comes first | Keeps the model from drifting while levelling |
| D6 | 2026-11-27 | Every structural change bumps `VERSION.md` and appends `CHANGELOG.md` | Continuity across sessions — no "what did we do 10 days ago?" |
| D7 | 2026-11-27 | Armory fetch is manual/agent-driven (`data/raw/`), not a cron job | Sandbox + most CI networks can't reach `wowarmory.gg` |
| D8 | 2026-11-27 | Addon targets **Interface 16001** and Mainline APIs | Forever 1.60.1 runs on the Midnight client; Classic-era (1.12/11200) addons do not load |
| D9 | 2026-11-27 | The addon ships a **generated** `Data.lua`, never hand-edited | Same JSON feeds DB, workbook and addon — one source of truth |
| D10 | 2026-11-27 | Addon verification = headless Lua harness (`tools/lua_harness`) | No game client here; the harness proves boot/render/commands, not looks |
| D11 | 2026-11-27 | Big data addons (Questie, Bagnon, Auctionator) stay; the companion owns only the planning layer | Merging quest/auction databases is not worth the maintenance |
| D12 | 2026-11-27 | Treat Midnight "secret values" as absent; all unit reads go through `SafeNumber` | An unguarded `UnitLevel` comparison silently killed the login handler (v0.2.1) |
| D13 | 2026-11-27 | Every event/slash path is pcall-wrapped and reports failures in chat | A silent addon is undebuggable; the user sees one line instead of nothing |
| D14 | 2026-11-27 | The panel auto-opens once (`autoOpened`), plus a minimap button | "Enabled but nothing happened" was the actual first-run experience |
| D15 | 2026-11-27 | The addon ships as a reproducible zip (`release/`) + GitHub release asset | Downloading 5 files by hand from the repo is not an install path |
| D16 | 2026-11-27 | `fetched_at` only advances when the capture hash changes | A rebuild must never claim a fresher armory snapshot than we actually took |
| D17 | 2026-12-02 | Snapshot history lives in `data/snapshots.json`, appended by `parse_armory.py` | The `snapshot` table is rebuilt every run, so history stored only there is lost |
| D18 | 2026-12-02 | Fishing advice is data (`wreck-*` rows + `docs/FISHING.md`), not chat only | The question will come back at 35, 40 and 60; the pool map should persist |
| D19 | 2026-12-03 | Auctionator scan completion refreshes Checker immediately, with its finished-processing chat line as fallback; Guild Bank transfers use secure clicks on Blizzard's native item buttons | Event delivery and AH-close timing vary by client; invoking protected transfer APIs from addon Lua is unsafe, so completion hooks and hardware-driven native actions are the supported routes |
| D20 | 2026-12-03 | Rename the unified addon/package to Mavo Addondon starting at 1.0.0; preserve WarRoom's internal API, saved variables, and `/wr` commands for continuity | Renaming the addon folder cleanly separates installs; preserving existing state and command aliases avoids discarding player configuration during the upgrade |

---

## 4. Refresh protocol (do this every time)

1. Re-fetch the armory page (agent tool or `scripts/fetch_armory.sh` where network allows).
2. Save/extend the extraction in `data/raw/us/mavo-music.md`.
3. `python scripts/parse_armory.py` → rewrites `data/characters/us/mavo-music.json`.
4. `python scripts/build_db.py` → rebuilds `data/wowf.db` + appends a `snapshot` row.
5. `python scripts/export_xlsx.py` → rebuilds `data/wowf.xlsx`.
6. Append to `CHANGELOG.md`; bump `VERSION.md` if the schema/pipeline changed.
7. Commit + push + PR + merge so nothing is lost.

One command for steps 3–5: `bash scripts/refresh.sh`.

---

## 5. Open questions (unresolved)

| # | Question | Impact |
|---|---|---|
| Q1 | WoW Forever item IDs — is there an API or datamine we can sync instead of name slugs? | Would let us join real drop tables |
| Q2 | Exact Forever realm rules for contested zones / dungeon access timings | Affects farm routing |
| Q3 | Are Forever's custom talents/items changing the lvl 20–32 BiS list vs Classic? | Upgrades are tagged `classic` until confirmed in game |
| Q4 | Does the armory expose bag/bank contents or bank gold? | Would improve gold forecasting |

---

## 6. Next actions

- [ ] Fold the small QoL addons into the companion (see `docs/ADDONS.md` backlog).
- [ ] Load v0.1.2 in the real client; expect the load banner + one auto-open.
- [ ] Re-equip a real weapon after fishing (D18 / plan `mainhand-real-weapon`).
- [ ] Train Expert Blacksmithing — it blocks the shoulder and bracer upgrades.
- [ ] Confirm Darkshore pool density on Forever and flip those rows to `confirmed`.
- [ ] Fill `item_id` for equipped items as they're confirmed in game.
- [ ] Verify the `classic`-tagged candidates in `data/catalog/upgrade_plan.json` (level 24–32 push).
- [ ] Add Blackfathom Deeps / Gnomeregan loot tables once item names are confirmed.
- [ ] Track gold-per-hour per farm route after a few sessions.

---

## 7. Context Block (paste this into a fresh chat)

```
PROJECT: WoWF — character mapping + farming prediction for WoW Forever.
REPO: MAVOmusic/WoWF, branch arena/ec9cc803-wowf.

CHARACTER: "Mavo Music" (Forever name = first+surname). Alliance Human Warrior,
level 23, Fury 14 (Cruelty 5, Unbridled Wrath 5, Furious Precision 3, Blood Craze 1),
guild <Mustard Network>, region US (no realm/sub-realm — key is us/mavo-music).
Professions: Mining 112/150, Blacksmithing 104/150, Cooking 150/150, Fishing 150/150,
First Aid 130/150. Armory: wowarmory.gg/?region=us&forever=mavo-music

PURPOSE: know what to equip next, where to get it, and where to farm (items, gold,
ore, cloth, fish) at the current level.

ARCHITECTURE: canonical JSON in data/characters + data/catalog → build_db.py →
data/wowf.db (SQLite) → export_xlsx.py → data/wowf.xlsx (editable). Excel edits are
merged back to JSON by import_xlsx.py. Never hand-edit the DB or XLSX-for-data.

TRUST RULES: every row has verification = armory (proven by armory) | classic
(general Classic-Era knowledge, NOT yet confirmed on WoWF) | todo. Never present
`classic` rows as fact; custom Forever content may differ.

IN-GAME: addon in addon/ForeverCompanion (Interface 16001, Mainline APIs, Lua 5.1).
Data.lua is GENERATED by scripts/build_addon_data.py from the same JSON; never hand-edit.
Verified headlessly by tools/lua_harness (stubbed WoW API), not in a real client.

CADENCE: re-fetch armory + rebuild after every request or every 5 work units.
Every change updates CHANGELOG.md; structural change bumps VERSION.md. Commit,
push, PR, merge — nothing lives only in the sandbox.
```

---

## D19 — Fishing loot follows the skill band, not the map (2026-12-02)

The in-game Fishing Book's "Needs about" column is a **loot band** (1 / 55 / 130 / 205 / 280+),
not a zone difficulty. Darkshore is band 1 and drops starter fish forever; Stranglethorn Vale is
band 130 and drops Iron Bound Trunk 4% + Mithril Bound Trunk 3%. Same-continent, similar-level
zones therefore do **not** share tables — Wetlands (55) and Swamp of Sorrows (130) prove that
even inside one band the tables differ.

Consequences encoded in the repo:
- `data/catalog/fishing.json` is the source of truth for every fish zone; `skill_needed` holds
  the band, `catches[]` the per-item percentages, `verification: observed` the Book readings.
- **Observed beats classic:** Book numbers are never overwritten by vanilla recollection. Unread
  zones stay `todo` rather than being filled with guesses.
- Money = boxes. Rank zones by box value/hour, never by catch rate; the Book's own aggregate row
  (Eastern Kingdoms, 94% catch, 0g 8s 47c/hr) shows a high catch rate can be worthless.
- Floating Wreckage pools drop reagents only and **never** trunks, and pool catches ignore skill.
  ~~This bullet is wrong — see **D20**.~~ Pools do drop trunks; they roll their zone's band.

## D20 — Pools roll the zone's band, so pools drop trunks in 130+ water (2026-11-30)

**Correction of D19's last bullet.** The player reported an **Iron Bound Trunk from an Oily
Blackmouth School in Stranglethorn Vale**, plus trunks from Floating Wreckage, and 6 gold from
selling the contents (potions, reagents, gear). Vanilla recollection said pools are reagent-only;
the player's own catches outrank it — same rule as D19: **observed beats classic**.

The rule that fits every observation so far: **a pool rolls its zone's loot band and then adds the
pool's own fish.** Trunks therefore exist in band-130+ water whether you fish a pool or open
water; band 1-55 pools (Darkshore, Wetlands, Ashenvale) still cannot produce one.

Consequences encoded in the repo:
- `fishing.json` gains `pool_rule` (summary, evidence, what counts as a trunk pool) and
  `trunk_routes` (six ranked routes with hub, travel, mob level, danger, boxes/hour, status).
- New table `trunk_route`, new workbook sheet **`TrunkRoutes`**, `Data.trunkRoutes` +
  `Data.poolRule` in the addon; the Fish tab and `/fw fish` lead with the routes.
- **`docs/WRECKAGE.md`** is the route guide (travel, danger at 27, gold math for the mount).
- Open question to record rather than guess: whether pools have a *higher* trunk chance than open
  water. Unknown until someone counts an hour on purpose.

## D21 — Trunk contents are the profit; bags go to the auction house (2026-11-30)

Observed: a Mithril Bound Trunk out of a **Stonescale Eel school** in Stranglethorn contained a
**Journeyman's Backpack (14 slot)** — **62s 50c** to a vendor, **3g 55s** on the auction house.
Same catch gave **3 Stonescale Eel** in one pool catch.

Consequences:
- Every fish-family pool carries trunks (wreckage, blackmouth, firefin, **stonescale eel**); the
  band gate is the only gate. `pool_rule.pool_types` has all four.
- **Bag drops dominate the hourly rate.** At 6g 3s/hr over ~14 trunks/hr the average trunk is
  ~43s; one bag at 3g 55s is ~8 trunks. Vendoring bags would throw away ~85% of their value.
- New `trunk_loot` table (+ `TrunkLoot` sheet, `Data.trunkLoot`) records trunk contents with
  **vendor and auction** value side by side, and the auction/vendor multiplier.
- A pool catch can be multi-fish (3 eels at once) — recorded in `pool_loot` as `observed`, so pool
  value per cast is higher than one fish.
- Rule for future entries: any drop out of a trunk gets `vendor_copper` + `auction_copper`, never a
  single "value" field. Vendor price is not market price.

## D22 — Two addons: ForeverCompanion stays, WarRoom is the warrior product (2026-11-30)

The player asked for a completely new, class-specific addon with a GUI, tabs, action buttons,
built one piece at a time with in-game feedback. That is `addon/WarRoom/` (v0.1.0): tabs
Level / Next / Gear / Profs / Money, clickable rows, action bar, `/wr` commands.

Decisions encoded:
- **Two addons, one pipeline.** `ForeverCompanion` is not deleted - it keeps the wide reference
  panel. WarRoom is narrower and action-oriented. Both read the same `data/catalog/*.json`; neither
  imports the other. `scripts/build_addon_zip.py --addon <Name>` packages both.
- **Third-party addons are reference, not source.** CurseForge zips may be unpacked and read, and
  the player's own observations from them are usable, but their Lua, textures and databases never go
  inside our zip - most are All Rights Reserved, and a merged addon cannot be maintained. Anything
  we transcribe is credited in the JSON `notes` and here.
- **No invented levels.** Every milestone carries `verification`: `armory` (read off the capture),
  `observed` (player's own report), `classic` (vanilla knowledge, unverified on Forever). The addon
  shows the tag, so a wrong level is visible rather than silent.
- **Build order is negotiated, not assumed:** step 1-4 (shell, levelling plane, gear, professions +
  money) are done; waypoints and the talent planner need data that does not exist yet, so they wait
  for the player's input instead of being guessed.

## D23 — The auction tab is our own code, and prices come from saved variables (2026-11-30)

The player asked for a tab that does "exactly what Auctionator does" in the auction house.

Decisions encoded:
- **No Auctionator code, no Auctionator frames.** The tab is written against the documented client
  API (`C_Container`, `GetItemInfo`) and our own price book. Auctionator's Lua is never copied.
- **Prices are read from the player's own saved variables at runtime**, schema-agnostically: a
  depth-6 walk of `Auctionator` / `AuctionatorDB` / `Auctionator_Config` / `AuctionatorShoppingList`
  accepting any `itemID -> price` shape. That survives their version changes, and it is the player's
  data, not their code.
- **Bag sync must be exhaustive**, because a missed bag is a missed sale: bags `0..NUM_BAG_SLOTS+1`,
  `C_Container` first and the legacy 11-value `GetContainerItemInfo` second, stacks aggregated per
  item ID, item ID parsed from the link as a last resort.
- **No guessed automation.** Posting tries `ClickAuctionSellItemButton` in both known signatures and
  says so when it cannot place the item; `/wr ah probe` exists to collect the frame names that make
  real posting and scanning possible. A silent wrong post is worse than an honest prompt.
- Parity gaps are written down, not implied: shopping lists, scan-based undercutting, batch posting,
  price graphs, commodity purchase (`docs/AUCTION.md`).

## D24 — Auctionator's zip: what may be read from it, and what was (2026-11-30)

`_Forever_Addons/Auctionator.zip` is Auctionator v357, **All Rights Reserved** (plusmouse,
borjamacare). It was unpacked outside the addon tree and read for exactly two things:

1. **The shape of its price database** — `AUCTIONATOR_PRICE_DATABASE[realm][itemID] = {m,h,l,a}`,
   with `m` the last seen minimum buyout. Our reader uses that shape against the player's own saved
   variables.
2. **Which client API it relies on** — `ItemLocation:CreateFromBagAndSlot`,
   `C_AuctionHouse.PostItem` / `PostCommodity`, `CachePendingPost`, `SendSearchQuery`,
   `StartCommoditiesPurchase`. Those are Blizzard functions; we call them from our own code.

Not done, on purpose: no Lua copied, no textures, no databases, no frames re-used, no strings. The
zip stays out of our release artifacts and lives only as reference under `_Forever_Addons/`.

Consequence for future work: when an addon's *behaviour* is the target (as here), the honest path is
"same API, own implementation", and the parity gap is written down (`docs/AUCTION.md`) instead of
being implied away.

## D25 — A half-built frame is worse than no frame (2026-12-01)

The 0.3.0 panel could fail part-way through construction: `frame` was set, `tabs` never was, and
every later `Refresh` died on `ipairs(nil)`. The user saw an empty box plus a Lua error.

Rule from now on: **panel construction is staged, and a stage failure must destroy the panel.**
- `Build` = `shell`, `header`, `tabs`, `rows`, `actionbar`, `finish`, each inside its own `pcall`.
- On failure: store `buildStage` + `buildError`, print them once, hide and drop the frame.
- `Refresh` treats an incomplete panel as "rebuild", never as a crash site.
- `/wr diag` always prints the last stage and error, so a client difference is one paste away.

Corollary: every optional client feature (minimap button, textures, tooltips) is `pcall`-wrapped and
degrades to "not created", never to "addon broken".

## D38 — A rebuild may throw the frame away; it may never leave the player with nothing (2026-12-03)

*"That is the error message when i click on rebuild. Cannot use rebuild so still need to reload
everything."* — `shell: Action[SetPoint] failed because[SetPoint would result in anchor family
connection]`.

- **Anchors are named, never implicit.** The panel clears its points and anchors to `UIParent`
  explicitly; an implicit anchor through the parent is what this client refused after a rebuild.
- **The rebuild has a second life.** If a stage still fails on the existing frame, `DiscardFrame`
  hides it, detaches it, forgets every reference and `Build` makes a fresh one — after saving the
  position. A rebuild that produces "no panel" is worse than one that produces a new object.
- **The dumping ground is not trusted**: `WarRoomDump` is re-parented to `UIParent` if it has drifted,
  because a dump inside the panel's family is exactly how these anchor cycles start.
- **Failures are said out loud** in chat, and `/wr diag` records that a rebuild-from-scratch happened,
  so the same report can be recognised next time.

## D37 — If the client draws it, we hide it; and the bank is data, not a place (2026-12-03)

*"Main bag menu still exist when I click on the bag… Bank has the main screen and the new bag
screen… cannot drag anything… pressing shift on an item inside the bag not giving info."*

- **Overriding the key functions is not enough.** The bag-slot buttons call `ToggleBag`, the bank has
  its own `BankFrame`, and anything can `Show()` a `ContainerFrame`. So: take over the functions
  (`ToggleBackpack`, `OpenBackpack`, `CloseBackpack`, `OpenAllBags`, `CloseAllBags`, `ToggleBag`,
  `OpenBag`, `CloseBag`) **and** hook `OnShow` on every `ContainerFrame` and on `BankFrame` to hide it
  and open ours. Two windows is the bug.
- **Buying bank slots stays Blizzard's job** — our bank pane carries a `Bank slots…` button rather
  than pretending `BuyBankSlot` belongs to us.
- **Moving items is `PickupContainerItem` on both ends**: `OnDragStart` to pick up, `OnReceiveDrag` to
  drop. A grid that only handles clicks is not a bag window.
- **Shift has to work on the tooltip already on screen**, so the `Set*Item` setters are wrapped to
  remember their arguments and a watcher redraws the tooltip when the key changes.
- **The bank is also data.** Its contents are snapshotted while it is open, so `/wr bank` on the road
  shows the last known bank, clearly labelled `BANK SNAPSHOT` with its age and read-only — a stale
  picture of a real bank, never a fake live one.

## D36 — A price the player cannot read is not a price (2026-12-02)

*"It not fetching the scanned price info from the auctionator… I need to know real time from scanned
data whenever I do fish or find an item how much is in auction."*

- The data was there; the **display** was not. `AddDoubleLine` puts its right column at the tooltip's
  right edge, and this client keeps the width it had when Blizzard drew the tooltip, so the value fell
  outside the frame. **One `AddLine` per price**, coloured, is the rule now.
- **Never a bare label.** A line either carries a number with its freshness (`3s 99c  7 on the AH ·
  5m ago`) or says `no price yet` with the command that fixes it.
- **Sources are ranked**: `manual(4) > scan(3) > auctionator(2)`. An import arriving at login used to
  overwrite fresher scan prices — that is what "not fetching the scan" felt like from the player side.
- Auctionator's database, when the client has one, is **imported at login**; a scan still wins.
- `/wr price <itemID|link>` prints the whole story of one item so a bad number can be diagnosed
  without guesswork.

## D35 — Bagnon is the behaviour to match, never the code to copy (2026-12-02)

*"Do exact the same thing Bagnon does. If no all rights reserved you can just literally insert it
into our addon and make it work."*

- The condition is checked, and it fails: Bagnon, BagBrother, Bagnon_Bank, Bagnon_Config and
  Bagnon_GuildBank all declare `## X-License: All Rights Reserved`. **Nothing from them is inserted.**
- What we do instead is match the **behaviour** in our own `Bags.lua`: one grid for backpack + bags,
  bank pane while open, counts, quality tint, junk greyed, search, money, free slots, bag bar,
  saved position, and the B key taken over so Blizzard's container frames never show.
- Two Bagnon features are refused rather than faked: **Clean Up** (no server-side sort exists on a
  1.12 client — an addon that moves items by hand would be automation, not UI) and **offline data for
  other characters** (BagBrother's job, needs saved variables we do not have).
- The window is independent of the panel: `Bags.lua` failing must never take the panel down, and the
  panel still builds when the bags are closed.

## D34 — The icon column owns the vertical rhythm (2026-12-02)

*"Texts behind the icons, also spacing is bad. Fix this."*

- The name box is drawn at **frame level +8** — above the icons (+4) and the panel. Text is never
  behind a control again: level, not luck.
- Names sit **above** their icon with a 2 px gap; an icon's face is never covered by its own label.
- **Spacing is computed, not fixed**: step = (panel height − 48 − 40 − 10) / (enabled − 1), clamped
  46…64. Tall panel → 24 px gaps; short panel → the box slides onto the icon top instead of hitting
  the icon above. `Layout` re-runs the strip, so resizing re-spaces it.

## D33 — One name per icon, and the tooltip is not a second copy (2026-12-02)

*"Now name appeared twice again, both inside the box. Fix this."*

- The name box on the icon is the **only** place a tab's name is written. The old `OnEnter` tooltip
  printed the same word in the same `UI-Tooltip-Border` frame, which reads as two boxes.
- Hover means **brighten the icon and move the one box**; leaving restores the active tab's name.
- `Build` hides any stale `WarRoomTabLabel*` before it creates the current one, so a partial rebuild
  can never leave a second box behind.

## D32 — Prices belong on the tooltip, upgrades belong in a tab (2026-12-02)

*"I need you to have what Auctionator has… always fetch and update info on all items i have in
inventory… make it so this works too… we should have it so would be cool to get from scan results
which items i should buy to upgrade on my level."*

- **The tooltip is where a price is asked for.** `Tooltip.lua` adds `Vendor` and `Auction` to any item
  tooltip, and **Shift** swaps units for whole-stack totals from the bag count. Hooking uses
  `HookScript("OnTooltipSetItem")`; clients without it get the `Set*Item` wrapper. Our prices come from
  our own scan, never from another addon being installed.
- **A shopping list is a filter over the scan, not new data.** `ShoppingRows` keeps items that are
  armour/weapons a warrior can wear, within **±2 levels**, that beat the equipped slot's item level,
  and ranks them by **item level per copper**. It is a tab (on by default) so the scan has a payoff
  beyond the sell sheet.
- **A label belongs to its icon.** Tab names sit **on top of the icon**, centred, on a ~55% black box
  (the player's sketch) instead of hanging in the panel's left column.
- **Names come from wherever the client keeps them**: `GetItemInfo` → `C_Item.GetItemInfo` →
  `GetItemInfoInstant` → the item link. "item:7422" in a row is a bug, not a display choice.

## D31 — Reloading is the player's tool, not a hidden ritual (2026-12-02)

*"Is there a way to reload GUI without going into Menu > Addons > Deselect > Reload > Reselect >
Reload? Need a command or a button."*

- **A build is only usable once it is loaded.** `/reload` re-reads addon files from disk, so shipping a
  new zip should cost one keystroke — `/wr reload` (→ `ReloadUI()`) and a **Reload** button in the
  header. Never make the player walk the AddOns menu for a code change.
- **Two different things, two controls.** *Reload* = whole client UI (picks up new files). *Rebuild* =
  the War Room panel only (`/wr rebuild`), which is what you want when the window itself is confused.
- **A rebuild must not duplicate the panel.** `Rebuild` parks every child on a hidden `WarRoomDump`
  frame, clears the globals it is about to reuse, then builds on the **same** top-level frame: the
  position, size and single-instance rule all survive, and `UISpecialFrames` is registered once.
- **Guard the re-entry**: the rebuild flag must be set *while* `Build` runs, or `Build` takes its
  "reuse" path, `Refresh` sees an empty panel and asks for another build — an infinite loop (found by
  the harness as a stack overflow at `Layout`).

## D30 — Size the panel to the window it serves, and let the player drag it (2026-12-02)

The sixth report, in the player's words: *"Box should be the size the text inside… GUI is still not
the same width as the auction… make the gui resizable"*.

- **Match the host's geometry.** The panel's width defaults to `AuctionHouseFrame:GetWidth()` the first
  time the AH window is seen (`MatchAuctionWidth`) — 740 px until then. If the player drags the
  corner, that wins (`WarRoomDB.size`) and we stop matching.
- **Everything below the header is laid out from the frame's size.** `Layout()` runs on build, on
  `/wr size`, on `OnSizeChanged` and after a corner drag: list width, row width, scroll bar placement,
  action-bar button widths and the status line all derive from the current width/height. Nothing is
  positioned from a constant again.
- **Crop the Blizzard button art.** `UI-Panel-Button-Up` is a 256×64 sheet; stretched into a 120×30
  button without `SetTexCoord(0, 0.625, 0, 0.6875)` the drawn face sits in the upper half and the
  label looks like it fell out. Same for the auction tab when we fall back to our own art.
- **A box is as big as its text.** The tab-name box measures the string (`GetStringWidth`) and adds
  18 px; a fixed 120 px slab next to a 50 px word is just clutter.
- **Stack the tabs that are ON.** Placement follows the enabled order, so a single enabled tab sits
  directly under the header instead of at its original index.
- **Rows are cheap**: 40 created once, only `#list` shown, content height = `#list × row height`, so
  scroll ranges are always exact after any resize.

## D29 — One tab at a time, outside the border, in the host's own skin (2026-12-02)

The next report after the 0.4.2 drop: *"war room tab background in auction is too small, text falling
off… icon tabs are inside the gui… make the gui wider… add scroll to it"*, plus a request to be able to
switch tabs off.

- **Match the host's widgets, don't invent one.** Our auction tab copies the neighbouring tab's
  textures (`GetNormalTexture():GetTexture()`), height, and label font, and takes
  `max(tab width, 96)` so the word "War Room" fits. A gold panel-button next to Buy/Sell/Auctions is a
  billboard saying "another addon".
- **Tabs live outside the frame**, like the character pane: icons straddle the left border
  (`TOPLEFT -22`), the name sits in a black box beside the icon, and only *one* presentation exists —
  no inside strip plus outside label.
- **Tabs are switchable.** `WarRoomDB.tabs` + `DEFAULT_TABS = { ah = true }`, `/wr tabs <name> on|off`.
  While the addon is built one tab at a time, a disabled tab is hidden but its data stays reachable by
  command; nothing is deleted.
- **Size for the window it lives beside.** 680×640 panel, 18 px header, 14/13 px rows: 470 wide with
  11 px text was a keyhole next to the auction house.
- **Give long pages a scroll bar**, not just a wheel: `UIPanelScrollBarTemplate`, range from the row
  count, kept in sync both ways.
- **A name is in the link.** `|Hitem:12345:0:0:0|h[Name]|h` — when `GetItemInfo` has nothing cached,
  parse the link instead of rendering "Item:12345".

## D28 — Read the bag API the client actually has; one panel, ever (2026-12-02)

The 0.4.1 panel opened, and then four new reports arrived together: labels spilling out of buttons,
text too small/faint, the auction "War Room" tab overlapping the auction tabs, a new unclosable panel
per click, and "no items found in bags" on a character with full bags.

- **`C_Container.GetContainerItemInfo` returns `hyperlink`, not `itemLink`.** Reading one field name is
  how a full character reads as empty. `ContainerItem` accepts `hyperlink` → `itemLink` →
  `GetContainerItemLink`, fills stack/quality from `GetContainerItemInfo`, falls back to
  `GetContainerItemID`, and accepts an itemID with no link. The harness now models both container
  shapes (`Harness.setContainerApi("modern"|"legacy")`) so a one-shape shim fails a test.
- **A cache that can be empty must not be trusted.** `BagItems` rescans (≈120 slots) and `BAG_UPDATE`
  clears the cache; the empty state prints what was actually read.
- **A panel is a singleton.** `Build` never creates a second frame — that is what put a new unclosable
  window on screen per click — and `ShowTab` toggles when the tab is already showing.
- **Tabs belong in the host window's tab strip.** Scan the auction frame's children for buttons whose
  name contains "Tab", take the rightmost, anchor to its RIGHT, match its height. Never float a button
  over Blizzard's tabs at a guessed coordinate.
- **Icons beat a text strip** for a merged window: side icon buttons, dimmed unless active, with the
  name floating beside the icon (the character pane's pattern). Text is `OUTLINE`, 16/13/12/11 px, on
  a solid background with alternating row bands — 0.92 alpha over the world was unreadable.

## D27 — Fontstrings need a font, and both windows must move (2026-12-02)

The player reported *"not opening, error out"* with `WarRoomHeader:SetText(): Font not set`, plus the
minimap icon sitting *inside* the map and no way to move the panel out of the middle of the screen.

- **Never create a fontstring without a template.** `CreateFontString(name, "OVERLAY")` is font-less on
  this client and raises on `SetText`; one such string aborted the `header` stage and with it the whole
  panel. `UI.lua`'s `FontString()` helper is the only way text is created: template → template-less →
  `SetFontObject` → `SetFont(STANDARD_TEXT_FONT, size, "")`. The harness stub raises the same error for
  a font-less string, so the bug is a test failure, not a screenshot.
- **Player-placed beats computed.** The panel saves `WarRoomDB.position` on `OnDragStop` and restores it
  on every build; `/wr resetpos` is the escape hatch. The minimap button saves `WarRoomDB.minimapFree`
  in UIParent coordinates on drag; the ring (`Minimap:GetWidth()/2 + 16`, angle from `minimapAngle`) is
  only the default, and `/wr buttonpos` / `/wr angle <deg>` returns to it.
- **Never hardcode a position inside a Blizzard frame.** `AuctionHouseFrame` is resized here, so the AH
  button tries below → inside-bottom → inside-top, keeping the first placement that measures on screen.
  A missing button is a positioning bug until proven otherwise.

## D26 — WarRoom scans the auction house itself; no other addon is a dependency (2026-12-01)

The player's requirement: *"Would make no sense to have an addon turned on we don't want to use to get
info. The whole goal is to have our addon do things when we want it to."*

So the scanner is ours:
- `SendBrowseQuery({searchString="", sorts={}, filters={}, itemClassFilters={}})`
- results via `GetBrowseResults()` (fallback `GetNumBrowseResults`/`GetBrowseResultInfo`)
- paging via `HasFullBrowseResults()` / `RequestMoreBrowseResults()`
- per item: cheapest unit price (commodity `minPrice`, else `buyoutAmount / totalQuantity`),
  summed quantity, listing count, timestamp
- stored as `source = "scan"` in the same price book the manual entries and Auctionator imports use

Rules that came out of it:
- **A scan must be interruptible and non-destructive**: closing the AH finishes the scan and keeps
  what was collected; `/wr ah scanstop` does the same.
- **Data without provenance is a bug**: every price says where it came from — `scan`, `auctionator`,
  `manual` — and when it was seen.
- **The button belongs where the work happens**: a War Room button on `AuctionHouseFrame`, not only in
  our panel.
- Importing Auctionator prices stays supported but optional. Nothing in the workflow requires another
  addon to be installed, running, or scanning.

## 8. Glossary

| Term | Meaning here |
|---|---|
| WoWF | WoW Forever — private server with custom content (custom talents like Spearing Strike, Bloodthrill) |
| Forever naming | First name + Surname character naming, unique per region |
| `verification` | Provenance tag (see D3) |
| `priority` (1–5) | 1 = do immediately, 5 = ignore until later levels |
| `gap` | Empty or weak slot relative to level |

## D39 — A hover that does not fit is our bug, not the client's (2026-12-03)

*"Info falls off from the box… We should have the look like on the second image."*

- **The client measures a tooltip once.** On this client the box keeps the width Blizzard chose when
  the item was drawn; anything added later is painted outside the border. So after our price lines are
  in, `WR:FitTooltip` measures the longest line (over the tooltip's own `TextLeftN`/`TextRightN`
  regions) and grows the box to hold it.
- **The box is not left stretched.** `WR:UnfitTooltip` runs at the start of every wrapped `Set*Item`
  and restores the client's width, so the next hover is snug again. A permanently wide tooltip is its
  own kind of bug.
- **Never `AddDoubleLine` for a price.** One line, one string: the right-hand column of a double line is
  clipped on this client, and a price nobody can read is the same as no price.
- **The same rule covers every tooltip we build**: item rows and bag slots call `FitTooltip` too, so a
  tooltip whose lines we wrote ourselves cannot fall off either.

## D40 — The bags own the mouse; the client only gets asked (2026-12-03)

*"Still cannot drag anything from the new backpack or right click drink/eat/use."*

- **One action per gesture.** A drag lifts the item in `OnDragStart` and marks the slot (`dragged`); the
  `OnClick` that follows the drag is ignored, then the mark is cleared on `OnDragStop` and on every
  `BagsUpdate`. Picking up twice put the stack straight back and looked like a dead window.
- **Slots are above their window** (`SetFrameLevel(frame + 3)`) and re-assert `EnableMouse`, so nothing
  the panel draws later can swallow the click.
- **Every container call goes through `BagCall`**, which names the failure in chat once every few
  seconds (`client refused to pick up bag 0 slot 3`) instead of returning silently. A silent refusal is
  indistinguishable from a dead addon, and it is what cost us three reports.
- **Right-clicking a banker is a bank.** On `GOSSIP_SHOW` the deposit option is chosen for the player —
  matched on bank keywords only, so no other NPC is touched — and `BANKFRAME_OPENED` opens *our* window.
- **A snapshot is a picture, and says so**: saved items hover from their stored link (the live slot is
  empty, which is why hovering showed nothing), with stack size and an explicit "bank snapshot" line.

## D41 — Scan me: the addon reads the character, not the other way round (2026-12-03)

- **One button, one truth.** `WR:ScanCharacter()` (panel header **Scan me**, `/wr scanchar`) reads name,
  class, level, spec and all 18 worn slots, stores them in `WarRoomDB.character` / `.equipment`, throws
  away the gear profile and the shopping cache, and re-renders.
- **Live first, scan second.** `WR:Equipped(slot)` asks the client, then falls back to the scan — a
  paper doll that hides a slot must not be read as an empty slot.
- **Why it matters:** the panel is meant to be handed to a friend at any level. Anything hardcoded to
  level 27 / fury warrior is a bug (see D-level gear rules in `Auction.lua`), and every cache that
  depends on the character has to be dropped the moment the character changes.

## D42 — Mail is a level-1 tier; plate at 40 is the only armour gate (2026-12-03)

*"You can use Mail from level 1. Plate is what comes at level 40."*

- **Never treat mail as a high-level tier.** Warriors, paladins, hunters and shaman wear mail from
  level 1. The only armour tier this game gates by level is **plate, at 40** (below 40 those classes
  wear mail).
- **The tier table says what is best, the level says what is allowed.** `ARMOR_BEST` gives the class's
  best tier; the single clamp is `best == 4 and level < 40 → 3`. Anything else is invented.
- **Cloth/leather classes are un-gated** (priest/mage/warlock = cloth, druid/rogue = leather) — a rogue
  does not upgrade to mail at any level.
- **Why it mattered here:** a dead `MAIL_LEVEL = 40` clamp looked harmless while it did nothing, which
  is exactly the kind of rule that gets wired up correctly to the wrong intent later.

## D43 — The shopping list is a list, so let the player narrow it (2026-12-03)

*"Shopping recommendation should have their own button where the person can select from filter menus
like All / Common / Uncommon / Rare / Epic … if I click on Rare it shows only rare items i can buy
sorted by price … and categories to separate different type of equipments."*

- **Two independent filters, one list.** Quality (client ids: 1 Common, 2 Uncommon, 3 Rare, 4 Epic —
  **not** 0-based naming) and category (slot name, plus the `Armor` and `Weapon` buckets). They stack,
  and each chip toggles: on, off, or **All**.
- **A filter changes the ordering, not just the rows.** Unfiltered, the list is a *recommendation* and
  stays ranked by item level per copper. Filtered, it is a *shopping list* and is ordered by price,
  cheapest first. Two different questions, two different orders.
- **Filtering must not cost a scan.** Candidates are cached per scan + level; the filters are applied
  on top, so a chip click is pure Lua and never re-reads the price book.
- **The chips are part of the layout.** Their height is subtracted from the list's view height and the
  list is placed under them, at every panel size, and they re-flow (7–9 per row) instead of clipping.
- **Only body slots have an armour tier.** Neck, ring, trinket and cloak are class `Armor` in this
  client's data; gating them by cloth/leather/mail/plate hid every trinket from the list. `BODY_SLOTS`
  is the map of slots that really do have a tier.
- **The state is remembered** in `WarRoomDB.shopFilters`: a list the player tuned survives `/reload`.

## D44 — `x and nil or y` is always y (2026-12-03)

The "All" quality chip was created with `local value = index == 1 and nil or (index - 1)`, so All
carried `0` and filtered for *Poor* items. In Lua `nil and x or y` is `y` by construction. **Never
express "nil here, a value there" with `and/or`** — use an `if`. The same trap had already been
recorded for the panel code and it was walked into again in a new file; the harness check ("All clears
the quality filter") is what caught it.

## D45 — The client's container actions are not globals (2026-12-03)

*"Still cannot move, cannot use items."* — the chat log answered it: `WarRoom: this client has no
PickupContainerItem`, on every click, while the same window could read every slot perfectly.

- **Reading and acting are different APIs.** `C_Container.GetContainerItemInfo` answers happily on this
  client, but `PickupContainerItem` / `UseContainerItem` do not exist as globals at all. Every container
  action therefore goes through `WR.ContainerAction`, which asks the namespace, then the globals.
- **"Missing" must be distinguishable from "refused".** The shim returns `false, "missing"` when the
  client has neither form, and the bag window says so once with a pointer to `/wr diag` instead of
  printing it on every click.
- **`/wr diag` names the resolution** (`containers: C_Container.PickupContainerItem · global
  UseContainerItem`), so the next "cannot move items" report is a one-line diagnosis.
- **The stub starts in the modern shape** — no global actions at all — so the harness would have caught
  this, and will catch it again if a shim regresses to `_G` only.

## D46 — A tooltip measures its own lines, and its box is re-laid out after ours (2026-12-03)

Two reports, one root: the tooltip's geometry is the client's, not ours.

- **Measure `NumLines()`, never a fixed 40.** The client keeps its text regions between items, so walking
  all of them let a previously hovered long item set the width — a fish tooltip came out as wide as the
  screen. Cap the growth as well (460 px), or "fit the text" becomes "a wall of text".
- **The frame's width is not the box's width.** Growing the frame leaves the border where the client drew
  it, so Shift showed words outside the box until the next hover. After changing the lines, ask the
  client to re-lay out (`GameTooltip_CalculatePadding`, else hide/show) — the same thing a re-hover does,
  just immediately.
- **Never write the item's name ourselves when the client already did.** The duplicate `Rockscale Cod`
  line was ours; the name is only added when the tooltip is empty.

## D47 — A protected action is done by a secure click, never by trying harder (2026-12-03)

*"Can move item in bag but cannot consume. Bagnon does not have this issue."* — moving worked because
`PickupContainerItem` is unprotected; using did not, and the client said why with a pop-up: *WarRoom
has been blocked from an action only available to the Blizzard UI.*

- **A refusal is a fact about the API, not a bug to retry.** The fix is a different mechanism: a hidden
  1×1 `SecureActionButtonTemplate` with `type="item"`, clicked from inside the player's own click, so
  the hardware event is real and the *client* performs the use.
- **`item` alone is not enough.** `item` (a link or `item:<id>`) says which item; `bag`/`slot` say which
  copy. Charged, unique and stacked items need the pair.
- **A secure button is shown and invisible, not hidden.** Alpha 0 plus `EnableMouse(false)`; a hidden
  protected button can refuse the click the client is about to invent.
- **Keep the raw call only as a fallback** (no secure template, or combat lockdown), and drop it for
  good once `ADDON_ACTION_BLOCKED` has named it.

## D48 — Gossip is protected: the player's click is the hardware event (2026-12-03)

*"Banker just not opening the bank so cannot move out anything."*

- **Auto-selecting gossip from `GOSSIP_SHOW` cannot work on a modern client.** Selection requires a
  hardware event; an event handler is not one. Trying it produces the same blocked pop-up and no bank.
- **So: auto-pick where the client allows it** (no `C_GossipInfo` — the classic shape this code was
  written for), and **name the option where it does not**. One click from the player, then
  `BANKFRAME_OPENED` fires and our window takes the screen.
- **Record the refusal, do not repeat it.** `WarRoomDB.gossipBlocked` is persisted, so a client that
  blocks it is asked once, ever.
- **A bank slot is a shelf.** Right click there withdraws; nothing in a bank is ever drunk or eaten.
- **Diag lines exist to end the conversation**: `use item:`, `banker gossip:`, `bank:`,
  `blocked by client:` — every one of them answers a report that would otherwise need a screenshot.

## D49 — Read the client's state; never remember it (2026-12-03)

*"Right clicked on banker, nothing happened… it registers items to `/wr bank` — still cannot
interact with my personal bank."*

- **`bankOpen` was a flag we set and trusted.** When `BANKFRAME_CLOSED` did not arrive, the pane kept
  showing a bank that had closed: `BANK · 32 slots`, empty, with `/wr bank` turning into a snapshot
  behind the player's back. The truth is `BankFrame:IsShown()`; a flag is only a fallback for clients
  that have no frame.
- **Hiding `BankFrame` ends the session on this client.** Bagnon-style "hide the Blizzard frame" is
  wrong here: the frame stays shown and is made invisible (alpha 0, mouse off). One window visible,
  one session alive.
- **A window that opens on an event opens before its data arrives.** `BANKFRAME_OPENED` fires, the
  containers are still empty, and nothing re-read them. Anything drawn from a container needs a
  re-read: events first, then a tick while it is open.
- **Say which of the three things is on screen.** `/wr bank` now names the live bank, the snapshot and
  its age, or "no bank yet, click the deposit option" — the difference between "it did not open" and
  "this is a photograph" is the whole report.

## D50 — A protected action needs a cascade, not a replacement (2026-12-03)

*"The previous version I could replace belt with right click. Now that is blocked too and use still
not working."* 0.5.8 replaced the protected call with one mechanism (a secure click) and, when the
client ignored that mechanism, fell straight back to the protected call — `use item: secure click ·
0 used` was the whole diagnosis.

- **There is more than one way to use an item**: a secure `type="item"` click, `_G.UseContainerItem`,
  `C_Container.UseContainerItem`, `UseItemByName`. Which one a given client honours cannot be known
  from the client's name or build.
- **Verify the effect, not the call.** A use that "succeeded" and left the stack untouched did
  nothing. Check the slot on the next tick: the stack went down ⇒ that mechanism works and is kept;
  unchanged ⇒ drop it for the session and try the next.
- **One pop-up per mechanism per session is the budget.** Never retry something the client has
  already refused on every click; say it once in chat, record it in `/wr diag`.
- **A secure button is only real if attributes can be read back.** `CreateFrame` with a template the
  client does not implement returns a plain frame; probe `SetAttribute`/`GetAttribute` before
  trusting it.

## D51 — Wrap our tooltip lines to the box instead of growing it (2026-12-03)

*"Shifting on icon still not fixed."* The client fixes a tooltip's width when Blizzard draws the item;
re-laying out the box works on some builds and not on this one, so the price was drawn outside the
border however the frame was resized.

- **Measure with our own ruler**: a hidden font string on `UIParent` set to the tooltip's own font.
  Its `GetStringWidth` is the same maths the client used for the box.
- **Wrap, do not widen.** No part of a line may be wider than the box already is, so the box never
  has to change — only its height, which the client grows by itself.
- **Colour survives the wrap**: the colour code is re-opened at the start of each drawn line, and the
  width is measured on the plain words so codes never count against the room.

## D52 — The button the player clicks must be the secure button (2026-12-03)

`secure refused (no item)` / `namespace did nothing` / `byname refused (missing)` — three mechanisms,
three failures, one cause:

- **A simulated `:Click()` is not a hardware event.** A hidden `SecureActionButtonTemplate` clicked
  from our own code is *not* what the client accepts for a protected action; the player's own click
  on a secure button is. So the slot buttons are created with the template, and the arming is per
  mouse button (`type2`/`item2`/`bag2`/`slot2` for the right button).
- **Never `SetScript("OnClick")` on a secure button.** The template installs the handler that
  performs the action; replacing it silently disables the whole mechanism. Use `HookScript`.
- **Verify anyway.** The secure click is checked on the next tick exactly like an API call: a stack
  that did not shrink means this client ignored it too, and the cascade gets its turn.
- **Attributes freeze in combat lockdown** — skip the arming rather than fight it.

## D53 — A container that lies about its size gets shrunk, never trusted (2026-12-03)

*"I have 58 slots not 90 in bank… it generates more slots on open"*, plus *That item doesn't go in
that container* from the phantom half of the grid.

- **`GetContainerNumSlots` can report a maximum**, not what was purchased. `GetContainerNumFreeSlots`
  reports reality, so the honest total is `free + readable items` — and a container is only ever
  **shrunk** to that, never grown, so a client that answers honestly is unaffected.
- **Apply it to the container that lies.** Personal bags matched the client exactly; only the bank
  needed it. Wholesale clamping would have hidden real slots somewhere else.
- **Snapshots use the same count**, or the bug is saved to disk and comes back out of the bank.
- **Say both numbers in `/wr diag`** (`main 90→58 · 40 free`): the claim and the truth, one line.

## D54 — Measuring text needs a visible string (2026-12-03)

*"The text on pressing shift still falls off until hovering to other item then back."*

- **A hidden font string measures as zero on this client**, so every width check returned nil and
  nothing wrapped — the price was added at full length, the frame grew, and the client's box did not
  follow until the next hover redrew it.
- **Show it, make it transparent, put it out of the way.** `SetAlpha(0)` and an off-screen point
  keep it invisible while the client still lays it out and can measure it.
- **Never let "cannot measure" mean "do not wrap"**: fall back to an estimate (`characters × size ×
  0.5`), because a line wrapped one word early is readable and a line drawn outside the box is not.
- **The box width has a fallback too** — the widest line the client has already drawn — so a tooltip
  frame that reports no width still gets wrapped text.

## D55 — A secure attribute is only as good as the Lua that implements it (2026-12-03)

`type2="item"` was armed on the button the player clicks, the click was real, and the item still was
not used: `secure slot did nothing (stack unchanged)`.

- **The `item` action is FrameXML code**: it looks up `item`/`bag`/`slot` and calls `UseContainerItem`
  or `UseItemByName`. On a client where `/wr diag` reports both as missing, the attribute is a
  description of a call nobody can make — being secure does not supply the function.
- **A macro is the client's own code path.** `/use <item name>` is parsed and executed by the client
  from the secure button, with no addon function in between and no API to be missing.
- **Therefore: arm the macro.** `type2="macro"` + `macrotext2="/use …"`, with `/use item:<id>` and
  `/use <bag> <slot>` as fallbacks for names the client will not parse.
- **Do not also call a use function** behind the macro: one click must consume one item, and the
  next-tick stack check is what decides whether a fallback is needed at all.

## D56 — Measure a container only while the client is tracking it (2026-12-03)

`bank slots: main 32→32 · 32 free` from the same bank that reported 58 at the banker.

- **`GetContainerNumFreeSlots` for a closed bank is not a smaller truth, it is noise.** The client
  stops tracking the container, so free slots come back as whatever the last session left.
- **Measure at the bank, remember the number, use it everywhere else** — snapshot, closed pane, diag.
- **Never let a second, worse measurement overwrite a good one**: a "shrink" derived from noise is
  how a 58-slot bank becomes a 32-slot pane.

## D57 — Ask every source; believe the smallest when the container is the bank (2026-12-03)

`BANK 90 slots` in the pane and `main 32→32` in the diag, from the same bank, minutes apart.

- **"First source that answers" is not a policy, it is a coin flip.** `C_Container` was asked first
  and its answer was returned untouched even when a second, better-informed function existed.
- **Containers do not fail symmetrically.** A shim invents slots (the maximum it supports); a classic
  function under-reports (the base size) or answers nonsense for a container the client stopped
  tracking. So: bank → smallest positive answer, personal bags → largest, and a *measured* size
  (`free + readable items`) beats both when the client will give it.
- **A ceiling, not a size.** The largest claim is only used to reject a nonsense free-slot number;
  it can never become the grid.
- **Say the disagreement out loud** in `/wr diag` (`sources C 90 · global 58 → 58`): a number that
  disagrees with the pane is how this bug survived three releases.

## D58 — When the client will not say how big a container is, infer it (2026-12-03)

One session, one bank, three answers: 90 (window opening), 32 (a moment later), 58 (the player's own
bank window). Every API on this client lies, so asking better is not the fix.

- **Evidence beats claims.** Free slots + readable items is the size; the highest slot holding an item
  is a floor nothing can argue with; the largest claim any source made is only a ceiling.
- **Scan past the claim.** Insisting on the claimed size is why a bank with an item in slot 58 was
  drawn 32 wide — the proof was in slots we refused to look at.
- **Keep following the container.** A size read once, at open, is a snapshot of a container the client
  is still filling in: the ticker re-measures and re-lays out.
- **Give the player the last word.** `/wr bankslots <n>` (per character, saved) pins the grid for a
  client that cannot be reasoned with; `/wr bankslots auto` returns to the inference. A number the
  player can set is better than a number they have to argue with us about.

## D59 — The client's own click handler beats every API we can guess (2026-12-03)

Four releases of use-mechanisms failed on this client; Bagnon works on it. Bagnon's vanilla source
calls `ContainerFrameItemButton_OnClick("RightButton")` and nothing else.

- **Blizzard's handler is the client's own code**: bag from the parent frame's ID, slot from the
  button's ID, then whatever a right click in the default bag window does. No function to be missing,
  no protection to be argued with, because it *is* the client acting.
- **Therefore build the frame it expects** — one hidden parent per bag, one hidden button per slot —
  and call it with `this` set, trying the `self`-style call as well for newer clients.
- **It is synchronous.** Verify by looking at the slot immediately; if nothing moved, fall through in
  the same click instead of starting a timer and a dialogue with the player.
- **A secure macro needs both attribute names.** `type` is read per mouse button, `macrotext` is not:
  arming only `macrotext2` produced a right-click macro with no text.

## D60 — The bank is a container, and the container id is a fact to be discovered (2026-12-03)

`bank slots: main 32→32 · 32 free` with `bank size: 32 free + 0 items` — a bank that answered for
size and had nothing readable, while its window was full.

- **`-1` is the bank on Blizzard's clients, not on every client.** A custom bank window can keep its
  items elsewhere, so probe the plausible ids and believe the one with items.
- **Probe when the container can change** (bank opening) and again while it is open: the client fills
  a bank in over a second or two, and a container chosen before that is chosen on no evidence.
- **Say the probe out loud** (`bank probe: -1 32/0 · -3 58/23 → using -3`): a size with no items behind
  it was the clue that took four releases to be believable.

## D61 — A secure button with a script of ours is a dead secure button (2026-12-03)

Four releases of "secure" mechanisms, all reported `did nothing`, all with a hardware click behind
them.

- **Taint**: any insecure script on a secure frame taints it, and a tainted secure button performs no
  protected action — silently, with no error to read. `HookScript("OnClick", …)` on the slot button
  (0.5.10) and `SetScript("OnClick", …)` before it were each enough to make the secure action a no-op.
- **Therefore the secure button is a separate frame with no script at all**: an overlay registered for
  right clicks only, with `EnableMouseMotion(false)` so tooltips stay on the button beneath. It is
  armed and shown by us, and never touched by us on click.
- **Arm it with `type2="item"` and the plain `item`/`bag`/`slot` names** — FrameXML reads `type` per
  mouse button but the item unmodified — and `type="item"` ends in the container function the client
  has, unlike `/use`, which needs `UseItemByName` (missing here).
- **Accept that a secure click cannot be logged.** Read it from the bags instead: a stack that went
  down while none of our mechanisms ran is a secure use (`using secure item` in the diag).

## D62 — A container the client merely claims is not a container (2026-12-03)

`/wr bankslots 58` drew **116** slots: containers 5–9 answered with sizes that were really the
personal bags', and every one of them became a row.

- **Evidence, again**: a bank bag exists if it holds an item. No item, no row — otherwise the client's
  invented size is drawn and the player has slots that accept nothing (the original complaint).
- **The pinned number is exact**, on the main container only; bank bags add to it only when they are
  demonstrably real.

## D63 — An overlay over the slot is a bug, however secure it is (2026-11-27)

0.5.15's script-free `SecureActionButtonTemplate` overlay did nothing on the right click **and took
the left click and the drag with it**: the player could no longer move items in the bag or consume
anything at all. A click that does nothing and says nothing is worse than a click that reports what
it tried.

- **The slot button is the addon's own button**, with `WR.secureSlots == false` from the moment it is
  created: no secure child, no `type="item"` attributes, no second frame over the icon.
- The right click runs the cascade `blizzard → global → namespace → byname` (the namespace stage also
  tries the 4-argument Mainline shape), and nothing is claimed until the stack actually moves.
- An item that leaves the bags by another door — Blizzard's window, a macro, the auction house — is
  found in the bags and reported as `using the game itself`; that check now runs on every update,
  not only when a secure button exists.

## D64 — A bank bag exists when a bag is equipped in it, not when a container answers (2026-11-27)

Pinning the main bank to 56 still drew **114** slots: `BankBagHasItems` was not enough, because on this
client containers 5–9 answer with the *personal* bags' contents — the scan found "items" in a bank bag
that does not exist. This is the rule Bagnon uses, and it needs no item reads at all:

- `ContainerIDToInventoryID(bag)` gives the bank bag's inventory slot; `GetInventoryItemTexture("player",
  invID)` is non-nil only when a bag is really there.
- `true` → the bank bag is part of the bank and is drawn; `false` → the client is inventing it, whatever
  size it claims and whatever the scan finds; `nil` (API missing) → fall back to the item scan.
- The rule is applied in all three places a bank bag could otherwise sneak in: the grid, the saved
  snapshot, and the `bank bags · slots` count in `/wr diag`.

## D65 — Blizzard's handler has to survive its own first four hundred lines (2026-11-27)

The player's 0.5.16 log named the killer:
`use: blizzard refused (.../Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1554: attempt to call a
nil value)`. On the live Mainline source that line is `AuctionHouseFrame:SetPostItem(itemLocation)` —
the auction branch, which runs **before** the use path. This client has an `AuctionHouseFrame` that
answers `IsShown()` and has no `SetPostItem`, so nothing ever reached the item.

- **Mute the branch, do not skip the function**: the auction house and the merchant answer "not open"
  for exactly the length of the call, then get their own methods back. A right click in our pane means
  *use* — never sell, never post — so muting is also the honest answer.
- **Supply the other dependencies only when missing** (`BankUtil_IsAccountBankDepositRefundable`,
  `ItemButtonUtil.*`, `C_ItemSocketInfo`, `C_MountJournal`, `C_GameRules`,
  `C_Spell.TargetSpellIsEnchanting`), and the bank type the handler reads from the bank window. Any one
  of them missing stops the item being used, and each one is a round trip to the player to discover.
- **Restore everything after the call.** The muted-method list is kept as a list, not a map: the first
  version stored nil values in a table and `pairs` skipped them, which left `SetPostItem` muted for the
  rest of the session.
- **Two button shapes**: a plain `CreateFrame("Button")`, then one created from the client's own
  `ContainerFrameItemButtonTemplate`. Some clients only behave for the second.

## D66 — A use is believed only when the stack moves, in the same click (2026-11-27)

`C_Container.UseContainerItem(bag, slot)` returns without error on this client and does nothing. The
Mainline shape is five arguments — `UseContainerItem(bagID, slotIndex, unit, bankType,
isReagentBankOpen)` — and the short calls are a silent no-op.

- The namespace stage now walks shapes: `(bag, slot)`, `(bag, slot, nil, bankType, false)`,
  `(bag, slot, nil, nil, false)`, checking the slot between each. The first shape that moves the stack
  wins the click; a shape that returns cleanly and changes nothing is a no-op, not a success.
- The shapes are closures rather than argument tables: `{ bag, slot, nil, bankType, false }` has a nil
  hole and `#` on it is not a length anyone can rely on.
- A mechanism that was *seen* to work is remembered immediately (third return value), so no frame of
  waiting and no chance for the external-use tracker to claim the use for `the game itself`. Counting a
  use forgets the bag baseline for exactly that reason.

## D67 — Insecure code can never use an item on this client; the secure button can (2026-11-27)

The 0.5.17 log settled it: `this client protects UseContainerItem()`. Not "the arguments were wrong"
— the function is protected from insecure code, so every shape of the call, every wrapper, every
guard, is refused. The only path left is the one Blizzard designed for addons: a
`SecureActionButtonTemplate` button, clicked by the player, where the **client** performs the action.

- **One button, not an overlay.** The slot button *is* the secure action button. A separate secure
  overlay (0.5.15) sits on top and takes the left click and the drag with it; one button cannot.
- **The arming is the whole trick.** `SECURE_ACTIONS.item` reads the `item` attribute first and parses
  it with `SecureCmdItemParse`, whose only container-slot form is `"<bag> <slot>"`. A link or
  `item:<id>` sends the client to `UseItemByName`, which this client does not have — that is why
  0.5.15's overlay did nothing. Arm `type2="item"` + `item="0 5"`, and set `bag`/`slot` too.
- **`type1` stays empty**: a left click is a pick-up, and no secure action picks anything up. The
  left click is handled on `OnMouseUp`, which the secure click path does not use.
- **Verify, never assume**: the stack is noted in `OnMouseUp` (which runs before the client's secure
  click) and checked a frame later; if it did not move, the cascade runs and the player is told.

## D68 — A tainted bank window is a bank you cannot enlarge (2026-11-27)

`this client protects PurchaseBankTab()` was WarRoom's doing: fading Blizzard's bank window
(`SetAlpha(0)`, `EnableMouse(false)`) tainted it, so its own Purchase button became an addon action
and the client blocked it.

- **Blizzard's bank window is never touched**: no alpha, no mouse, no hide, no show, no move, no
  `CloseBank()`. The pane opens beside it instead.
- The cost is one extra window at the banker. That window is where the Purchase button lives, so it is
  the price of being able to buy slots at all. `/wr` no longer closes the bank either.
- The same rule applies to the shop row: it explains where the Purchase button is, and touches nothing.

## D69 — A view per bag kind, and a bank bag has to prove itself twice (2026-11-27)

Bagnon keeps a separate frame — and separate settings — for the backpack, the bank and the guild
bank. This pane is one frame but three views: `db.bagViews[kind]` holds `columns`, `scale` and
`position` for `bags`, `bank` and `guild`, and the pane takes the shape of the kind it is showing.
`/wr bagviews` reports them, `/wr bagviews bank columns 16` changes one, `/wr bagviews reset` puts
them all back.

The same round turned up a second bank-bag lie: `BANK 80 slots` for a 32-slot bank, from one container
claiming 48 slots. The texture test was not enough (this client answers with a bag texture for empty
bank slots), so a bank bag now needs **an item link** (`GetInventoryItemLink`) — and, failing that, a
container whose contents are not simply a copy of the bank's or a personal bag's. Two independent
tests, because the client lies in two independent ways.

## D70 — The use API goes first, and the click is the hardware event (2026-11-27)

0.5.18's report ended the secure-button theory: the slot button was armed exactly as Blizzard's
`SECURE_ACTIONS.item` documents (`type2="item"`, `item="0 2"`) and the client performed nothing with
it — no use, no error, no pop-up. A secure action on a frame an addon made is not a click this client
acts on. The API call that followed *was* refused, though, and that refusal was ours to explain:

- **Taint is a thing an addon does to itself.** The cascade ran Blizzard's handler first, and stood in
  for the client's machinery while it did: `AuctionHouseFrame.SetPostItem` muted, `MerchantFrame`
  muted, `ItemButtonUtil.MarkItemSelectionFromBag` and friends invented, `C_ItemSocketInfo`,
  `C_MountJournal`, `C_GameRules`, `BankUtil_*` supplied, `BankFrame.GetActiveBankType` written, `this`
  reassigned. Each one is a write into something Blizzard owns. A tainted addon is exactly what
  `blocked from an action only available to the Blizzard UI` means, so every later call — including
  the plain `UseContainerItem` — was refused.
- **So the plain API is called first, before anything is touched**: `C_Container.UseContainerItem`, then
  `UseContainerItem`, then `UseItemByName`, and Blizzard's handler only when the client offers nothing
  else. It runs inside `OnClick`, so the use is answered by the click itself; no ticker ever calls a
  protected function, because a call outside a hardware event is refused anyway.
- **No secure action is armed**, and the slot has exactly one click handler. `OnClick` is ours even on
  a button created from `SecureActionButtonTemplate`, which also removes the 0.5.18 double path
  (`OnMouseUp` noting the stack *and* the client's secure click acting).
- If every way in is refused, the player is told once, in words, and `/wr diag` lists what the client
  answered — the addon never suggests opening Blizzard's bag window as the answer, because that is not
  an answer.

## D71 — A caption may not outlive the measurement it came from (2026-11-27)

`BANK 80 slots` in a visit where `/wr diag` measured `main 32 → 32 · 0 bank bags` was not a second
measurement disagreeing with the first: it was the *same* pane, laid out in the frame or two after the
bank opened, when this client still answers the maximum (90) and still hands out a bag texture for a
bank-bag slot with no bag behind it. Two fixes, and one of them is the general rule:

- **A bare texture is not evidence.** A bank bag is drawn only when its equipped bag has a *link* (an
  item with a name) or the container holds items that are not another container's contents copied over.
- **The drawn number belongs in the signature the ticker watches.** `BankTick` re-measures every half
  second and re-lays out when the *items* change — which missed a size change on a bank with no items
  in it. The row count is part of the signature now, so the caption follows the measurement within
  half a second instead of standing until the next bag event.
- `/wr diag` prints `pane N slots` — the number the pane actually drew — beside the measured total, so
  a caption and a diag line can never tell two stories again without one of them saying so.

## D72 — Three silences are not an answer: a trial command, and the client's own button (2026-11-27)

0.5.19 wrote `not used yet · refused: blizzard` and that was all it could say, because the cascade
tries mechanisms until one works and "did nothing" from three of them is indistinguishable from
"was refused" to a player reading a chat line. Facts from the same session: `C_Container.UseContainerItem`
exists and answers **nothing** to three shapes of the call; `UseContainerItem` raises a block;
`UseItemByName` is missing; Blizzard's `ContainerFrameItemButton_OnClick` dies on a nil call at
`ContainerFrame.lua:155x`; the hotbar works; a third-party bag addon works.

- **`/wr use` is the report that ends the guessing**: one item, every way in on its own, and for each
  — used it / did nothing / raised *this* / made the client pop a block over *this*. It also prints
  what `C_Container.UseContainerItem` *returns*, because a client that refuses quietly usually says so
  in its return values. It is a command, not something that happens during play, so it never spams.
- **The client's own button is a mechanism**, not a fallback: `ContainerFrame<bag+1>Item<slot>` is a
  button the client made, on a frame the client made, wired to the client's own handler with the
  client's own state. Guessing an API's shape is what has failed five releases running.
- **The last untested theory is "the bag must be open"**: our pane hides the client's own bag frames,
  and some clients only accept a use while the bag is open in their window. `/wr use openbag` keeps
  them on screen (and stops the OnShow hook from hiding them again) so the theory can be tested by one
  command rather than another release.

## D73 — A caption laid out in the gap between the event and the frame (2026-11-27)

`pane 80 slots` beside `main 32 → 32` was the whole diagnosis, and it was ours. `RealSlots` decides
whether to measure by asking `BankIsOpen()`, which reads `BankFrame:IsShown()`. `BANKFRAME_OPENED`
arrives **before** `IsShown()` starts answering true, and in that gap `RealSlots` fell back to
"remembered, else the client's own claim" — which on this client is 80 for a bank of 32. The pane was
laid out in exactly that gap, once, and nothing re-laid it out because the signature only watched
items (a bank with no items in it never changes).

- **A visit starts at the event**: `WR.bankVisit` is set by `BANKFRAME_OPENED` and cleared by
  `BANKFRAME_CLOSED`, and `RealSlots` measures on either signal.
- **The drawn count is part of the signature**, so a caption can never outlive the measurement that
  produced it by more than half a second — and `/wr diag` prints `pane N slots` so a difference is
  visible instead of being argued about.

## D74 — A number every source agrees on can still be a lie (2026-11-27)

For a bank-bag slot this client has not sold the player, it hands out a texture, an item link, a
claimed size **and** a free-slot count, and they agree. 0.5.20 took the link as proof and drew 48
slots of bank bags for a bank of 32, while the client's own window — in the same screenshot — drew
all seven bag slots locked.

- **The window outranks the API.** `WR:ClientBankBagButtons()` reads the client's own bank window
  (item buttons by bag id) and a slot with no button there is not a bag, whatever the API says.
- **Without a window, only an item counts.** An item in the container is the one answer an empty
  slot cannot invent; link, size and free count all can.
- **The evidence goes on screen.** `/wr diag` prints a line per bank-bag slot with each source's
  answer and `counted`/`skipped`, so the next 80 is explained by the line, not by another round.

## D75 — Writing into Blizzard's frames is the thing that forbids the use (2026-11-27)

The trial's result was six silences, and none of them was about the shape of the call: WarRoom had
been hiding `ContainerFrame1..13` on every update and hooking each one's `OnShow` since the "main bag
menu still exists" fix. Hiding them means their item buttons are never built (`no button
ContainerFrame1Item1`), and addon writes into those frames are the documented cause of
`ADDON_ACTION_FORBIDDEN` on item use until `/reload` (TitanBag, Seek, Bagnon, warband-bank taint
reports).

- **A mode with no touch at all**: `/wr bags client` gives the bag keys back, hooks nothing, hides
  nothing, and lets our pane follow the client's own window on a read-only half-second check.
- **The default stays our window**, because taking the client's bag window away is what makes our
  pane the bag UI; the switch is one command and it is printed in `/wr help`.
- **The next measurement decides**: if use works with the client's window and not without it, the
  default flips in 0.5.22 and the pane is drawn beside the client's window rather than over it.

## D76 — The only click a protected client accepts is one it delivers itself (2026-11-27)

Two secure attempts failed for two different reasons, and only the second one was the client's:
`type2 = "item"` with `item = "<bag> <slot>"` resolves through `UseItemByName`, which this client
does not have; and pressing the client's own item button from our handler is our code, whatever the
button belongs to. Both failures looked like "the client refuses" and neither was.

- **The right button of every bag slot is armed with `macrotext2 = "/use item:<id>"`**, a secure
  action, so the use runs as the client for a hardware click. Nothing of ours asks for a protected
  action, so there is no block pop-up to explain away.
- **A silent click is reported as a silent click** (`the client's own /use did nothing`), and the
  API is *not* tried after it: that call is precisely what pops the block.
- **`/wr bags client` stays, but it is no longer what using an item needs.** Its four bag frames
  coming back was 0.5.21's cost to the player for a theory that did not hold.

## D77 — Two numbers that agree can both be the bags again (2026-11-27)

`#6 48s 0 free 48 items` was read as "a full bank bag". It was the player's own bags, unioned,
handed out under a bank-bag id — no single container matches it, which is why the per-container
mirror check walked past it.

- **Compare against the union**: `BankBagRepeatsBags` counts everything in the player's bags into a
  multiset and a container that is 80%+ of it is not a bank bag.
- **Ask whether a bag was bought**: `GetBankBagSlotCount()` answering 0 means the seven slots in the
  client's own window are the locked ones and the extra container is the rest of the bank. The pane
  then draws the same total without inventing a split.

## D78 — A silent secure action is a wording problem before it is a client problem (2026-11-27)

`2 slot buttons armed` and a right click that did nothing looked like "this client will not run a
secure action from an addon frame". It was the macro text: `/use item:<id>` is a modern form, and
this client's macro engine is older. The armed text is now the item's **link**, which every version
of the game resolves.

- **The armed text goes in `/wr diag` verbatim**, with any refusal from `SetAttribute`, so the next
  silent click can be read rather than guessed.
- **The stock window was a different frame**: `ContainerFrame1..13` is not what this client opens —
  it opens a *combined* bag frame. Hide the frame that is actually shown, and close it with the
  client's own `CloseAllBags`.
- **Save the originals once.** A second takeover that saves `_G[name]` again saves *our* wrapper, and
  the "original close" then closes our own pane.

## D79 — A secure action lives in a script, and scripts can be replaced (2026-11-27)

Three versions blamed the client for not running a secure action. The client was never asked:
`SecureActionButtonTemplate` executes `type`/`macrotext` from the OnClick script it installs at
creation, and `button:SetScript("OnClick", ours)` replaces exactly that script.

- **Hook, never set**, on a secure slot button: the client's action runs first, ours after.
- **The stub now encodes the rule** (`SetScript` on a secure button disables its action), so the
  mistake cannot be reintroduced silently.
- **A block is remembered with the mechanism that caused it**, and neither a click nor `/wr use`
  raises the same block window twice — the pop-up is the player's screen, and repeating it is the
  bug, not the report.

## D80 — A container that answers is not a container that can be used (2026-11-27)

`-1` answers 32 slots and 32 free and refuses every deposit; the bank's real storage is another
48-slot container, and the bank bags the player buys are further containers that answer with their
own free-slot counts. Drawing `-1` because it answered put 32 unusable slots at the top of a filled
bank; skipping an empty 12-slot bank bag because it held nothing made a bag the player had just
bought invisible.

- **An empty container is not drawn.** One item is proof a container is real; a free-slot count on
  its own is not (it is what the decoy answers).
- **A bank *bag* with free slots is drawn** even when empty — free + used is the size, and a bag
  slot that was not bought answers nothing at all on this client.

## D81 — A macro can tell you whether it ran (2026-11-27)

A secure action that does nothing has two possible causes — the client never ran the macro, or the
macro ran and its `/use` did nothing — and they need opposite fixes. A macro line `/click
WarRoomSecureProbe` settles it: the probe is a button of ours, so if it fires, the client ran the
macro.

- **The armed text is `<probe> /use <link> /use <bag> <slot>`**, the last line being the oldest form
  of the command, for the exact slot the player clicked.
- **`/wr use` never calls a protected API unless asked**: `/wr use force` is the form that tries the
  mechanisms, once each, because every one of them pops the client's block window.

## D82 — The right click has to be the secure button, not a hook on somebody else's (2026-12-03)

0.5.25 armed `type2 = "macro"` on our slot button and hooked our handler after the client's
secure OnClick. The probe said `the client has not run it yet`: the macro never ran at all. The
click was landing on the client's own item button, whose secure action is the client's `/use` —
and a hook on that button can only ever run the client's action.

- **Our pane slot is the secure button the player right-clicks.** `type = "macro"`, `macrotext =
  "/click WarRoomSecureProbe\n/use <link>\n/use <bag> <slot>"`, `RegisterForClicks("RightButtonUp")`.
  The client performs our macro for the player's own click; no protected API is called by us.
- **Only the right button is registered.** Registering the left would run the same macro on
  pick-up, so the left is an insecure `OnMouseUp` and nothing else. `SetScript("OnClick")` on a
  secure button is still forbidden — it removes the template's action.
- **The probe is the arbiter, per click.** `NoteSecureUse` records whether the probe fired for
  that click. If it did not, the honest verdict is `this client does not permit addon-driven item
  use`; if it did and the slot did not move, the macro ran and its `/use` did nothing. No more
  macro forms are invented to explain a client that was never asked.

## D83 — The client's bank window is hidden, and never left hidden (2026-12-03)

The player asked for our pane to be the only bank window. Hiding a client window is a write, so
the rule is: hide only what was actually on screen, remember exactly that, and give it back.

- **Hide `BankFrame` and the bag windows while our pane is the bank**, and only then (the bank
  visit starts with `BANKFRAME_OPENED`, not with a frame that happens to be shown).
- **`BankIsOpen` follows the events while we hold the frame hidden.** `IsShown()` would be our
  own doing, so `BANKFRAME_OPENED`/`BANKFRAME_CLOSED` are the truth during the visit.
- **Restore on pane close, bank close, and `PLAYER_LOGOUT`.** On bank close `BankFrame` is left
  to the client (it has put it away); the bag windows are shown again. The `Bank slots…` button
  is the explicit door back to the client's window for a purchase, and it is not hidden again
  until the pane is reopened.
- **The harness models the client's secure template and click routing**: `type`/`macrotext` runs,
  `type2` is ignored, `RegisterForClicks` gates the click, and `/click` presses a plain button.


## D84 — The secure action is armed on the edge the client delivers (2026-12-03)

0.5.26 was rejected live: the probe did not fire, B showed the original backpack, the red X did not
stay closed, and the bank UI stayed on screen. The first cause is the secure edge. A secure action
button performs its action on the edge chosen by `useOnKeyDown` — the `ActionButtonUseKeyDown` cvar
unless the button says otherwise. Registering only `RightButtonUp` while the client fires on
key-down means the click arrives and the macro does not run.

- **Both attribute pairs are set**: `type`/`macrotext` and `type2`/`macrotext2`, with
  `useOnKeyDown = false`, so a right-button release is the action edge on either secure template.
- **Both right edges are registered** (`RightButtonDown`, `RightButtonUp`). A client that honours
  `useOnKeyDown = false` runs the action on release; one that ignores it has the down edge
  registered as well. The cvar chooses the edge, never whether the macro runs. The left stays an
  insecure `OnMouseUp` pick-up; `SetScript("OnClick")` is still forbidden.
- **One `/use` per click.** The macro is the probe plus one `/use`. Three `/use` lines would eat
  three food. The spelling rotates only when the probe proves the macro ran and the slot did not
  move: `link` → `slot` → `id`. If the probe did not fire, the answer is "the client did not run
  the armed action", not another macro form.
- `secure action:` in `/wr diag` prints the live attributes, the registered edge, the cvar and the
  last verdict; the verdict is evidence, not a claim of success.

## D85 — B is a toggle, and the red X is a decision (2026-12-03)

The client's bag key functions call each other through globals. WarRoom took those globals, so a
saved client `CloseAllBags` called our wrapper, reopened our pane and left the client window up.

- **Save the client functions once, and restore them while they run.** `CloseClientBags` puts the
  saved originals back (a no-op for a name that has none), calls every close path, then restores
  the wrappers. A client `CloseAllBags` that calls `CloseBag` cannot re-enter WarRoom.
- **A client window the close functions cannot put away is covered, not left there.** The curtain
  is ours; the client frame is only read. `client:Show()` is never used as a restore because it
  would reopen a window the player deliberately closed.
- **`CloseBags` is the player's dismissal.** The ticker closes a client bag window that appears, but
  it never reopens our pane behind the red X. `OpenBags` is the deliberate way back.
- **`CloseBackpack` does not call `CloseBags` when the key is ours.** It hides Blizzard's backpack
  and returns; on login it no longer turns the saved-open pane off.

## D86 — A curtain covers what is named and what is drawn (2026-12-03)

A curtain fixed at `HIGH + 100` is not enough for a client that puts its bank in `DIALOG` or
higher, and a frame rectangle does not include tabs or bag bars that stick out of it.

- **Strata is read, not assumed.** The curtain takes the target's strata and the highest strata/
  level among its descendants, plus one step; the ticker re-checks the target's own strata.
- **The covered rectangle is the union of the target and its visible descendants.** Anchoring two
  points to the client frame can lose the tabs; the curtain uses the measured union on `UIParent`.
- **Windows are discovered by name as well as from the known lists.** `Bank*`, `ContainerFrame*`,
  `Backpack*`, `Bags*` top-level windows are covered when shown; the explicit list still covers the
  known shapes. `BankFrame` is never hidden, faded, moved, written to, or hooked.
- **The curtain is ours**, so showing, moving and hiding it is safe. Its `OnUpdate` hides it when
  the target is gone; position is refreshed ten times a second, strata every tick.

## D87 — A protected purchase is reported, not disguised (2026-12-03)

`PurchaseBankTab()` is protected on this client, and every path to it from an addon ends in the
block window. D49/D68 already rule out the tricks that would make it callable (hiding the bank
window ends the session; fading it taints the button).

- **WarRoom never calls `PurchaseBankTab()`, never clicks the client's Purchase button, and never
  prints the protected-call-in-chat workaround.**
- **The supported route is the player's own click.** `Bank slots…` reveals the client's bank
  window; the player clicks its Purchase button and then the confirmation's Yes. The dialog is the
  client's, on a hardware click, and that is the one path this client permits.
- **`bank purchase:` reports the state**: protected/callable, whether the client window is covered
  or visible, and — if the client blocked its own button this session — that this client does not
  allow bank-slot purchases. No claim of a fix without that evidence.

## D88 — SavedVariables load after the file scope (2026-12-03)

The 0.5.27 live report was `bank window: bags left to the client (/wr bags client)`, `bag keys:
the client's bag keys 0/8 wrapped`, and `slot buttons not secure`. The first two were one bug and
the third was a different one.

- **A reset at file scope writes into a table the client replaces.** `BagsOnLoad()` runs while the
  addon file is read, before `ADDON_LOADED`; `WarRoomDB` at that moment is not the saved table.
  Clearing `leaveClientBags` there looked correct in the harness and did nothing live. The reset
  is now in `InitDB()`, which runs on `ADDON_LOADED` and `PLAYER_LOGIN`, and the bag watcher takes
  the keys only after that reset.
- **`/wr bags` and `/wr bag` force WarRoom mode.** A saved trial is not allowed to make the addon
  look absent, and the player always has a command that clears `leaveClientBags`, rewraps the
  keys, and opens the pane.
- **Secure slot buttons are created and armed out of combat.** `SecureActionButtonTemplate`
  buttons are protected; a `SetAttribute` refused in lockdown leaves a plain button forever.
  The watcher builds the frame on login/entering world and on `PLAYER_REGEN_ENABLED`, before the
  first B press. A B press in combat defers the build; it does not cache a broken button.
- **A secure-template failure keeps its own error.** `CreateFrame` and `SetAttribute` errors are
  recorded, and `secure templates` in `/wr diag` probes the likely templates with the combat
  state. Missing, refused, and attribute-less are three different diagnoses.


## D89 — A curtain is a region, not the bounding box of everything (2026-12-03)

0.5.28 was live-tested: food use and the red X work. The bag and bank panes do not: both put a
black layer over the game, and Blizzard's main bank window remained visible. The black layer was
D86's recursive union. A screen-sized child, or small children in opposite corners, made one
curtain the size of the screen.

- **A curtain is bounded and regional.** A screen-sized target is covered from its visible
  children; nearby children merge; panels in different corners get separate curtains; no single
  curtain exceeds 60% of the screen. The client frame is still only read.
- **Bank window discovery is not prefix-only.** `bank`, `bag`, `backpack`, and `containerframe`
  match anywhere in a top-level name, so `BlizzardBank...` is covered. `WarRoom...` is always
  excluded. Matching is still name-based so chat, action bars, and unrelated windows are not
  blacked out.
- **`/wr curtains` and `/wr windows` are the live evidence.** They print cover geometry and
  top-level window names/geometry, which turns the next black-screen report into a measurement
  rather than a guess. This is simulated-harness work until the player confirms it in the
  client.
- **Do not undo the working paths.** Food consumption is live-confirmed in 0.5.28, X-close is
  live-confirmed, the 108-slot bank layout (including the real empty 12-slot bank bag) must stay,
  and `PurchaseBankTab()` remains protected and uncalled.


## D90 — Hide the bank, leave the bag bar, eat on click one (2026-12-03)

The 0.5.29 live report included the requested `/wr windows` and `/wr curtains` output. It made
the three remaining failures concrete:

- **The bottom-right black cover was the bag bar and micro menu.** `BagsBar` and
  `MicroButtonAndBagsBar` are not the backpack; they are now never curtain candidates.
  `ContainerFrameBagsBar` is excluded too, and `ContainerFrame` discovery is numeric-only so
  `UIWidgetTopCenterContainerFrame` is not mistaken for a bag.
- **A curtain beside the bank is not a hidden bank.** `BankFrame` is hidden directly while our
  bank pane is open, and restored on pane close, `Bank slots…`, and logout. `BANKFRAME_CLOSED`
  does not show it again. The visit still comes from the bank events, and the snapshot is saved
  before restore. This is the player's explicit live request; it replaces the old
  curtain-only rule for the bank.
- **The first food click was the macro form, not a missing assignment.** The live client printed
  `Unknown macro option` for the item-link form and ate on the next click with `/use bag slot`.
  Fresh sessions now arm the slot form first; `item:<id>` and link remain fallbacks. The addon
  arms the secure button itself; no manual macro assignment is needed.

545/545 WarRoom checks and 47/47 general checks are simulated only. Live acceptance is still the
player's test: bags without the bottom-right cover, bank with only WarRoom's pane, and food eaten
on the first right click.


## D91 — The bank stays shown, and the first `/use` is the item's name (2026-12-03)

0.5.30 was live-tested. The backpack curtain is gone. The direct `BankFrame:Hide()` was not a
fix: the bank session ended, and neither bank window opened. That is the D49 behaviour, now
confirmed live on this client.

- **BankFrame stays shown.** While WarRoom's bank pane is open, BankFrame is alpha 0 with the
  mouse off, and no curtain is created for it. The session and containers stay alive, there is no
  black side block, and alpha/mouse are restored on pane close, `Bank slots…`, bank close, and
  logout. The cost is the D68 taint of the client's own Purchase button; `bank purchase:` says
  that plainly rather than claiming a clean purchase route. `PurchaseBankTab()` stays protected
  and uncalled.
- **The first `/use` is the plain item name.** The raw link printed `Unknown macro option`, and
  `/use bag slot` did nothing for a targeting enchant. `/use <name>` is the oldest macro form;
  the exact slot, `item:<id>`, and link remain fallbacks. No manual macro assignment exists.
- **Not every item is a consumable test.** Bright Baubles is a targeting/enchantment item, and a
  healing potion at full health can stay put. A secure macro that ran is not proof of a bug; the
  live item test is food/drink, or a potion after taking damage.

545/545 WarRoom checks and 47/47 general checks are simulated only. Live acceptance is still the
player's test: bags without the bottom-right cover, a bank that opens with only WarRoom's pane,
and food eaten on the first right click.
