# Bags — one window, the way Bagnon does it

**Status: 0.5.2.** Opened with **B**, the panel's **Bags** button, or `/wr bags`.

Bagnon's `.toc` says `## X-License: All Rights Reserved` (Bagnon, BagBrother, Bagnon_Bank,
Bagnon_Config, Bagnon_GuildBank — every one of them). So nothing of Bagnon's is inside WarRoom: this is
the same behaviour, written from scratch against the vanilla container API. Their art, Lua and saved
data stay theirs (the standing third-party rule, D22).

## What it does — and what it deliberately does not

| Bagnon does | WarRoom 0.5.0 |
|---|---|
| One frame holding the backpack and all bags in a single grid | **yes** — 12 columns, backpack then bags 1–4 |
| Bank window (bank slots + bank bags) | **yes** — its own pane while the bank is open |
| Stack counts, quality-coloured slots, junk greyed | **yes** |
| Search box that dims what does not match | **yes** |
| Money and free-slot count on the frame | **yes** |
| Bag bar with the equipped bags | **yes** (icons from the player's bag slots) |
| Replaces Blizzard's bag frames, B opens it | **yes** — `ToggleBackpack`/`OpenBackpack`/`CloseBackpack`/`OpenAllBags`/`CloseAllBags`/`ToggleBag`/`OpenBag`/`CloseBag` are taken over, and every `ContainerFrame1..13` **and `BankFrame`** hides itself and opens ours |
| Bank window | **yes**, replacing Blizzard's (a `Bank slots…` button reopens theirs for purchases only) |
| Remembers the bank while you are away | **yes** — snapshot on every bank visit, `/wr bank` anywhere shows it read-only with its age |
| Remembers position | **yes** — `WarRoomDB.bagsPosition` |
| Sort / Clean Up | **no** — a vanilla 1.12 client has no server-side sort; moving items by hand would be a bot, not a UI |
| Offline data for other characters (BagBrother) | **no** — that needs a bank of saved variables from characters we have not added yet |
| Guild bank | **no** — no guild bank on this client |

## Controls

| input | result |
|---|---|
| Left click a slot | pick the stack up (`PickupContainerItem`) |
| Drag out / drop on a slot | same call on both ends — this is how items move |
| Right click a slot | use one (`UseContainerItem`) |
| Hover a slot | normal item tooltip **plus** Vendor / Auction prices, Shift for stack totals |
| Type in the search box | everything that does not match fades out |
| B / `/wr bags` / the panel's Bags button | open or close |
| Escape | close |
| Drag the frame | move it; the position is saved |

## How it is built

`addon/WarRoom/Bags.lua`, loaded after `Auction.lua` (it reuses `WR.ContainerSlots` and
`WR.ContainerItem`, the same shims the bag scan uses, so both always agree on what is in a slot).

- `WR:BagGroups()` — the bags (and bank bags when open) with their slot counts.
- `WR:BagLayout()` — every slot in reading order, each with its item or `nil`.
- `WR:BagsUpdate()` — positions the slot buttons, sets icons/counts/quality, money, free slots.
- `WR:OpenBags/CloseBags/ToggleBags` — the window; `WR:TakeOverBagKeys()` — the B key.

Nothing else in WarRoom depends on it: if `Bags.lua` fails to load, the panel still builds.

## Container actions — the client keeps them in C_Container (0.5.7)

Reading a slot and *moving* one are different APIs, and on this client they are in different
places: `C_Container.GetContainerItemInfo` answers, while `PickupContainerItem` and
`UseContainerItem` are **not globals at all**. The bag window printed
`this client has no PickupContainerItem` on every click because it only ever asked `_G`.

- `WR.ContainerAction(name, ...)` looks in `C_Container` first, then the globals, and returns
  `false, "missing"` when neither answers — which is reported once, in words, instead of a
  window that looks dead.
- Drag, drop, left click and right click all go through it. `/wr diag` prints which form each
  action resolved to, so the report "cannot move items" is answerable in one line.

## The footer is the numbers, nothing else (0.5.7)

The five bag icons along the bottom were removed: they only printed a slot count and the
player asked twice. Money (left) and free slots (right) are 16 pt, outlined, at the bottom of
a 62 px footer.

## The bank snapshot keeps its pictures (0.5.7)

A snapshot stores each item's icon alongside its link. A bank item that is not in the client's
item cache has no texture to look up later — that is why `/wr bank` showed empty squares for
items it could name.

## Using an item is a secure click, not an API call (0.5.8)

`UseContainerItem` is protected on this client. Calling it put *"WarRoom has been blocked from
an action only available to the Blizzard UI"* on screen and the potion was never drunk — while
moving the same item worked, because `PickupContainerItem` is not protected.

- **The legal use is a hidden secure button.** `WarRoomUseItem` is a 1×1
  `SecureActionButtonTemplate` at `type="item"`, invisible and mouse-transparent, shown (a
  hidden secure button can refuse the click the client is about to invent). The player's own
  right click sets `item` (link or `item:<id>`), `bag` and `slot`, then clicks it: the client
  performs the use itself, out of the exact slot the player pointed at.
- **`bag`/`slot` matter.** A link alone says *which item*; the pair says *which copy*, which is
  what charged, unique and stacked items need.
- **The old call is a fallback, not a plan.** It only runs when the client has no secure
  template at all, or in combat lockdown, and never again once the client has refused it.
- **`/wr diag` answers it**: `use item: secure click · 12 used`.

## A bank slot is a shelf, not a potion (0.5.8)

Right clicking a slot that belongs to the bank now *withdraws* the item (the same
`PickupContainerItem` left click uses) instead of trying to consume it. Nothing in a bank is
ever drunk or eaten.

## The banker: the player's click IS the hardware event (0.5.8)

Gossip selection is protected on modern clients: it must come from a hardware event, and an
add-on answering `GOSSIP_SHOW` is not one. WarRoom therefore:

- **auto-picks the deposit option only where the client allows it** (no `C_GossipInfo`), which
  is the classic shape it was written for;
- **on a modern client it reads the options and names the one to click** — one click, the bank
  opens, and our window takes the screen the instant `BANKFRAME_OPENED` fires;
- **stops for good if the client ever refuses**, remembering it in `WarRoomDB.gossipBlocked`,
  and says so once instead of showing the pop-up on every banker.

`/wr diag` prints `banker gossip:` (auto-picked · player click · blocked) and `bank:` (open ·
closed with snapshot age · no snapshot yet), so "the banker does nothing" and "the bank is a
photograph" are one-line diagnoses.
