# Bags — one window, the way Bagnon does it

**Status: Mavo Addondon 1.0.0 candidate; simulation passes, Guild Bank and revised layout still need live-client confirmation.**
Opened with **B**, the panel's **Bags** button, or `/wr bags`. Harness: **639/639 Mavo Addondon checks** (simulated).
Personal-bank right-click transfers are live-confirmed from earlier versions. This change adds an
interactive Guild Bank pane and the compact Personal Bank → backpack layout; these new behaviors
have not been validated in game. Transfers use secure clicks on Blizzard's native item buttons and
are reported only after source and destination counts change.

> **Right click, 0.5.34 candidate.** Away from banking, the fixed secure `/use <bag> <slot>` path is
> preserved. After the client reports an enchantment/item-targeting state, WarRoom opens the
> CharacterFrame with `ShowUIPanel` (idempotently, not by toggling the Character Micro Button) so the
> player can select equipped gear. It does not open the panel for ordinary consumables and skips the
> helper in combat. The harness covers Bright Baubles, a sharpening stone, keeping an already-open
> panel open, and not opening it for a normal consumable. This new behavior still needs live testing.
> The accepted bank `/click` route remains unchanged: it uses the client's item-button template and
> verifies both source decrease and destination increase. If no secure slot action is available, use
> the native bank UI or drag/drop. BankFrame stays shown but transparent/mouse-disabled until
> `BANKFRAME_CLOSED` or logout.

Bagnon's `.toc` says `## X-License: All Rights Reserved` (Bagnon, BagBrother, Bagnon_Bank,
Bagnon_Config, Bagnon_GuildBank — every one of them). So nothing of Bagnon's is inside WarRoom: this is
the same behaviour, written from scratch against the vanilla container API. Their art, Lua and saved
data stay theirs (the standing third-party rule, D22).

## What it does — and what it deliberately does not

| Bagnon does | Mavo Addondon 1.0.0 candidate |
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
| Guild bank | **yes** — on `GUILDBANKFRAME_OPENED`, use the shared pane, show viewable tabs, hide the Blizzard window, and allow secure right-click deposits/withdrawals through native item handlers |

## Controls

| input | result |
|---|---|
| Left click a slot | pick the stack up (`PickupContainerItem`) |
| Drag out / drop on a slot | same call on both ends — this is how items move |
| Right click a backpack item while Guild Bank is open | securely deposit it into the first available guild slot through Blizzard's native item buttons |
| Right click a Guild Bank item | securely withdraw it through the native Guild Bank item-button handler |
| Right click another inventory slot | use/eat one (secure `type`/`macrotext` + `type2`/`macrotext2`, released edge) |
| Hover a slot | normal item tooltip **plus** Vendor / Auction prices, Shift for stack totals |
| Type in the search box | everything that does not match fades out |
| B / `/wr bags` / the panel's Bags button | open or close |
| Escape | close; the pane stays closed until reopened |
| B while ours is open | close WarRoom **and** the client's bag windows |
| Red X | close WarRoom; the client's bags do not come back behind it |
| Drag the frame | move it; the position is saved |

## 0.6.3 layout and Guild Bank behavior

The live Personal Bank pane is ordered top-to-bottom as search, bank slot grid, a compact footer
row with **Personal Bank** at left and bank free slots at right, a divider, backpack/character-bag
slots, then money at bottom-left and backpack free slots at bottom-right. Slot buttons themselves
shrink to fit the saved width and height so text and grid do not overlap. The bank and backpack
footers stay separate; the bank count no longer replaces the original money/free-space row.

When the Guild Bank opens, WarRoom opens this same pane with its own saved `guild` view settings,
creates buttons for viewable guild tabs, and sets the Blizzard Guild Bank frame transparent and
mouse-disabled while retaining it for Blizzard's secure item actions. Right-clicking a personal-bag
item deposits it into the first empty accessible guild slot; right-clicking a guild item withdraws
it. The test harness verifies the generated `/click` macros and frame restoration, but it cannot
prove the client's live protected-action behavior. Left-click/drag is not the guild-transfer route;
use the secure right-click actions.

Auctionator's explicit scan-completion event remains preferred; Checker also recognizes its
`Auctionator: Finished processing … items` completion chat line and refreshes immediately without
waiting for the Auction House to close.

## How it is built

`addon/MavoAddondon/Bags.lua`, loaded after `Auction.lua` (it reuses `WR.ContainerSlots` and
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

## The bank frame is never hidden (0.5.9)

*"Right clicked on banker, nothing happened… it registers items to `/wr bank` — still cannot
interact with my personal bank."* Two bugs under one report, and they fed each other:

- **Hiding `BankFrame` ends the bank session.** The pane then shows the container the client has
  already closed: `BANK · 32 slots` with nothing in it, and a `/wr bank` that had quietly turned
  into a photograph. The frame is now left **shown and invisible** (alpha 0, mouse off), so the
  session — and the slot data — survives, and the player still sees one window.
- **`bankOpen` was a memory, not a fact.** If `BANKFRAME_CLOSED` never arrived, the addon believed
  the bank was open forever. The state now comes from the client: `BankFrame:IsShown()`.
- **The bank fills in after the frame opens.** `BANKFRAME_OPENED` fires before the client has put
  the items in the containers, so the first draw was empty and stayed empty. A half-second ticker
  re-reads the bank while it is open (signature: items readable / slots) and redraws only when the
  answer changed. `BANK_BAG_UPDATE`, `PLAYERBANKSLOTS_CHANGED` and `BAG_UPDATE_DELAYED` are
  registered too, where the client has them.
- **`/wr bank` says which of the three things you are looking at**: the live bank, the snapshot (and
  how old), or nothing yet (right-click a banker, click the deposit option).
- **Our window or the client's, never neither**: closing our bags while the bank is open gives the
  client's own bank window back (alpha 1), and the ticker does not take it away again while our
  window is closed.

## Four ways to use an item, and the one that works is remembered (0.5.9)

*"The previous version I could replace belt with right click. Now that is blocked too and use still
not working."* One mechanism was replaced by another instead of by a cascade, and the diag showed
`use item: secure click · 0 used` — a secure button that existed but was never clicked, so every
right click fell through to the protected API.

- **`secure`** a real `SecureActionButtonTemplate` (`type="item"`, `item`, `bag`, `slot`) clicked
  from the player's own click. Only used if the client's template can really store attributes
  (probe written and read back).
- **`global`** `_G.UseContainerItem`, **`namespace`** `C_Container.UseContainerItem`,
  **`byname`** `_G.UseItemByName`.
- **A use is believed only when the stack goes down.** The click is followed by a check on the next
  tick: if a stackable is still the same size, that mechanism did nothing here, it is dropped and
  the next one is tried — once per session, with one line in chat, instead of a pop-up per click.
- **`/wr diag`** prints `use item:` (which mechanism, how many times, what was refused) and
  `use api:` (which of the four this client actually has).

## The tooltip lines wrap to the box (0.5.9)

*"Shifting on icon still not fixed."* The client fixes a tooltip's width when Blizzard draws the
item; asking it to re-lay out the box works on some builds and not on this one, so prices were
still written outside the border.

- **Our lines are wrapped to the width the box already has**, measured with a font string of our
  own set to the tooltip's font. Colour survives the wrap (the code is re-opened on each drawn
  line), and no part of a line can be wider than the box.
- The box therefore never has to grow on Shift — it only has to be tall enough, which the client
  does by itself.

## Rebuild is gone; Reload is the button (0.5.9)

The Rebuild button did nothing anyone could see, so it was removed and the Bags button took its
place next to Reload. `/wr rebuild` still exists as a repair path for support, but the panel no
longer offers it.

## The slot button is the secure button (0.5.10)

*"Still cannot consume food"*, with a chat log that named every step: `secure refused (no item)`,
`global refused (missing)`, `namespace did nothing`, `byname refused (missing)`.

- **A `:Click()` on a hidden secure button is not a hardware event.** The client ignored it and the
  use never happened, which is why `use item: secure click · 0 used` appeared for two releases.
- **The button the player clicks is now the secure button.** Every slot is created with
  `SecureActionButtonTemplate`; a filled personal slot is armed with `type2="item"`, `item2`,
  `bag2`, `slot2` (button 2 is the right button) so the client performs the use from a real click.
  The arming is skipped in combat lockdown, where attributes are frozen, and for bank slots, which
  withdraw rather than use.
- **The template's `OnClick` must be hooked, never replaced.** `SecureActionButtonTemplate`
  installs the handler that performs the action; `SetScript` would throw it away. Our handler is
  added with `HookScript`, and it only *checks* the result.
- **Cross-checked on the next tick**: a stack that stays the same size means even the secure click
  was ignored, and the cascade (global, namespace, byname) takes over.

## The bank's slot count is what the player owns (0.5.10)

*"I have 58 slots not 90 in bank… it generates more slots on open"* — and dragging into the extra
ones answered *That item doesn't go in that container.*

- **`GetContainerNumSlots` can report the maximum the client supports**, not what was bought.
  `GetContainerNumFreeSlots` does not: free slots plus the items actually readable is the honest
  total, and a bank container is **only ever shrunk to it**, never grown.
- The snapshot uses the same count, so a saved bank no longer stores phantom slots either.
- `/wr diag` prints `bank slots: main 90→58 · 40 free · 0 bank bags · 0 slots` — the claim and the
  truth side by side.

## Closing the bags at the bank closes the bank (0.5.10)

*"Closing bag with x while in bank opens the original bank UI upon close."* Handing the client's
window back was the wrong courtesy: `CloseBank` saves the snapshot, restores the frame's alpha and
hides it, so the window the player closed is the window that closes — and `OnHide` covers Escape
and the X button, not just `CloseBags`.

## Tooltip text is measured even when the client will not measure (0.5.10)

*"The text on pressing shift still falls off until hovering to other item then back."* The ruler
that wraps our price lines was created **hidden**, and a hidden font string measures as zero on this
client — so nothing wrapped, the frame grew, and the box stayed where it was until the next hover.

- The ruler is now shown, transparent and out of the way.
- If it still cannot measure, a per-character estimate takes over.
- The box width falls back to the widest line the client has already drawn, and `/wr diag` prints
  `tooltip: ruler 84px · box 200px · wrapped 3 lines`.

## The armed action is a macro, not an item attribute (0.5.11)

0.5.10 armed the slot with `type2="item"`; this client answered `secure slot did nothing (stack
unchanged)` and the container API did nothing either.

- **`type="item"` is implemented by FrameXML**, on top of `UseContainerItem` / `UseItemByName` — the
  exact functions `/wr diag` reported as missing. A button whose action is defined in Lua that the
  client does not have cannot work, however secure it is.
- **A macro is the client's own code.** The slot is armed with `type2="macro"` and
  `macrotext2="/use <item name>"` (falling back to `/use item:<id>`, then `/use <bag> <slot>`), so a
  right click runs the same command the player would type — and it runs as a hardware event.
- The macro is *the* use: the addon does not call a use function behind it, which is why one click
  consumes exactly one item. If the client ignores even the macro, the stack is unchanged on the
  next tick and the API cascade takes over as before.

## A closed bank cannot be measured (0.5.11)

`bank slots: main 32→32 · 32 free` while the same bank reported 58 at the banker: `GetContainerNumFreeSlots`
answers for a container the client has stopped tracking.

- The honest size is measured **while the bank is open**, remembered per container, and used by
  everything that asks later — the snapshot, the closed pane, and `/wr diag`.
- `/wr diag` says which it is: `main 90→58 · 40 free · measured at the bank`.

## Ask every source, then believe the smallest (0.5.12)

The pane's own caption settled the last of it: `BANK 90 slots`, while `/wr diag` a minute later said
`main 32→32`. Two numbers from one bank means we were reading **one** source and calling it the
truth.

- **`C_Container.GetContainerNumSlots` was asked first, and its answer was final.** On this client the
  shim answers the maximum the client supports; the classic global knows what was bought. We now ask
  both, every time.
- **The bank is the container that lies, so it takes the *smaller* answer**; a personal bag takes the
  larger, where the risk is a source that forgot a bag, not one that invents slots.
- **Free slots plus readable items still wins when it is available** — that is the actual size of the
  container — capped by the largest answer any source gave, so a nonsense free-slot number cannot
  invent a container twice the size of the biggest one the client admits to.
- `/wr diag` now prints the disagreement itself: `bank slots: main 90→58 · sources C 90 · global 58 →
  58 · 40 free`, and the caption above the grid reads `BANK 58 slots`.

## The bank cannot be smaller than its last item (0.5.13)

The client's answers, all from one session: **90** at the moment the window opens, **32** a moment
later, **58** in the player's own bank window. No function on this client reports the true size, so
the size is no longer asked for — it is inferred:

- **free slots + readable items** is the size, capped by the largest claim any source made;
- **the highest slot that actually holds an item outranks everything**: a bank cannot be smaller
  than the last thing you put in it, and that is the number this client cannot fake;
- the scan reaches past the claim (up to 200 slots) precisely so a bank that claims 32 while holding
  an item in slot 58 is drawn 58 wide.

`/wr diag` now prints the reasoning, not just the number:

```
bank slots: main 32→58 · 40 free · 0 bank bags · 0 slots
bank size: 32 free + 20 items · last item in 58 · honest 58
```

### When the client still lies: pin it

```
/wr bankslots 58     -- draw exactly 58 slots, whatever the client says
/wr bankslots auto   -- back to the inference
```

The pin is saved per character, is what the pane, the snapshot and the diag all use, and beats every
other rule — including an inference that would shrink the bank.

The grid also **follows the bank**: the ticker re-measures while the window is open, so a bank that
fills in a moment after opening no longer keeps the size it had when it was empty.

## Use an item the way Blizzard's bags do (0.5.14)

The player pointed at Bagnon, which works on this client. Bagnon does not guess at a use API at
all — it calls **`ContainerFrameItemButton_OnClick`**, Blizzard's own bag-slot click handler:

```lua
ContainerFrameItemButton_OnClick("RightButton")   -- this: a button whose parent is the bag
```

- That function reads the **bag from the parent frame's ID** and the **slot from the button's ID**,
  then does whatever the client does for a right click in the default bag window — use it, equip it,
  drink it — with every protection the client has, because it *is* the client.
- So WarRoom builds one hidden parent frame per bag (`SetID(bag)`) and one hidden button per slot
  (`SetID(slot)`), and calls the handler with `this` pointing at it. Both call shapes are tried
  (`this`-style for the old clients, `self`-style for the newer ones).
- **It runs synchronously**, so the slot is checked immediately: if the item did not move, the same
  click falls through to the secure button and then the API cascade. No "trying another way" message
  for a client whose handler works.

`blizzard` is now the first mechanism in the cascade, and `/wr diag` names it in `use item:`.

## Which container the bank is (0.5.14)

`bank slots: main 32→32 · 32 free` together with `bank size: 32 free + 0 items` was the tell: the
client answered for the bank but **not one bank item was readable**, while the bank window was full.
On a client whose bank is a custom window the items can live in another container.

- WarRoom probes `-1`, `-3`, `-5`, `-6` and `-2`, counts what is readable in each, and uses the one
  with items — `-1` unless something else has more.
- The probe runs when the bank opens and every few seconds while it is open, so a bank that fills in
  late is not read from the wrong container for the whole session.
- `/wr diag` prints the probe: `bank probe: -1 32/0 · -3 58/23 · -5 0/0 → using -3`.

## The secure button must not be ours to script (0.5.15)

`use: secure slot did nothing (stack unchanged)` survived three attempts, and the reason is the
taint model, not the attribute names:

- **One insecure script on a secure frame taints it**, and a tainted secure button performs no
  protected action — silently. Hooking the slot button's `OnClick` (0.5.10–0.5.14) was enough to
  make every secure click a no-op, whatever it was armed with.
- **So the secure button is now a separate overlay**: a script-free
  `SecureActionButtonTemplate` button laid over the slot, `RegisterForClicks("RightButtonUp")` and
  `EnableMouseMotion(false)`. It has no `OnClick`, no `OnEnter`, nothing of ours — it exists to be
  clicked by the player and nothing else. Tooltips, drag and left click stay on the button
  underneath, which only registers left clicks.
- **`type2="item"` with the plain `item`/`bag`/`slot` attributes** is the arming: FrameXML reads
  `type` per mouse button but the item itself unmodified (the same trap that made `macrotext2`
  useless on its own), and `type="item"` ends in the container function the client does have —
  unlike `/use`, which needs `UseItemByName`, which this client does not have at all.
- **A secure click cannot be reported by a script**, so it is found in the bags: a stack that went
  down while none of our mechanisms was running is a secure use, and `/wr diag` says
  `using secure item`.

## Bank bags have to prove they exist (0.5.15)

Pinning the bank to 58 drew **116** slots: the client answered for bank-bag containers 5–9 with
sizes that were really the personal bags', and each was added to the grid.

- A bank bag is drawn **only if it holds an item**. An empty container the client merely claims
  exists is not part of the bank, and `BANK 58 slots` now means exactly 58 cells.

## The overlay goes, the click comes back (0.5.16)

0.5.15's answer to the taint problem made the bags unusable: *"Now cannot move items in bag again or
consume"*. The script-free secure button sat **over** the slot and the client delivered the left
click and the drag to it too, and the right click it was armed for did nothing.

- **There is no overlay.** The slot button is the addon's own button (`WR.secureSlots == false`), with
  the icon, the tooltip, the drag, the pick-up and the right click all on it.
- **The right click walks the cascade** `blizzard → global → namespace → byname`. The namespace stage
  tries `C_Container.UseContainerItem(bag, slot)` and then the 4-argument Mainline shape, because on
  that client the short call can be a silent no-op.
- **Nothing is claimed until the stack moves**: the winner is remembered only when the slot's count
  really went down, and a mechanism that does nothing is dropped with one line, once — no
  `secure slot did nothing`, no `blizzard refused` in chat.
- **A use from any other door** (Blizzard's window, a macro, the auction house) is read from the bags
  on every update and reported by `/wr diag` as `using the game itself`.

## A bank bag exists when a bag is equipped in it (0.5.16)

The item scan was not evidence enough: containers 5–9 answered with the personal bags' contents, so
`BankBagHasItems` said "yes" for banks the player does not have and `/wr bankslots 56` drew 114 cells.
Bagnon's rule needs no item reads:

```lua
local invID = ContainerIDToInventoryID(bag)          -- bank bag → inventory slot
local texture = GetInventoryItemTexture("player", invID)
-- texture ~= nil  → a bag is really there: part of the bank
-- texture == nil  → the client is inventing the container: not drawn, not counted
```

- `true` draws the bank bag, `false` never does, and `nil` (a client without the texture API) falls
  back to the item scan.
- The same gate applies to the saved bank snapshot and to the `bank bags · slots` figure in the diag,
  so no phantom container can inflate a count anywhere.
- `/wr bankslots 58` is exactly 58 cells; `auto` no longer wanders to 90, 114 or 116.

## The handler dies in the auction branch before it uses anything (0.5.17)

```
use: blizzard refused (…/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1554: attempt to call a nil value)
```

Line 1554 of the client's own handler is `AuctionHouseFrame:SetPostItem(itemLocation)`, and it runs
**before** the use path. This client has an `AuctionHouseFrame` that answers `IsShown()` and no
`SetPostItem`, so every right click died there and the item was never used.

- The auction house and merchant windows are answered "not open" for the length of the call and put
  back exactly as they were found — a right click in our pane means *use*, never sell or post.
- The rest of the handler's modern globals are supplied when the client lacks them
  (`BankUtil_IsAccountBankDepositRefundable`, `ItemButtonUtil`, `C_ItemSocketInfo`, `C_MountJournal`,
  `C_GameRules`, `C_Spell.TargetSpellIsEnchanting`), and `BankFrame` gets a bank type if it cannot
  answer `GetActiveBankType()`.
- If the plain button is ignored, the handler is called again on a button made from the client's own
  `ContainerFrameItemButtonTemplate`.

## `UseContainerItem` has five arguments on Mainline, and short calls are a no-op (0.5.17)

The handler ends in

```lua
C_Container.UseContainerItem(self:GetBagID(), self:GetID(), nil, BankFrame:GetActiveBankType(), isReagentBankOpen)
```

so the namespace stage walks both shapes and checks the slot between them:

| shape | what it is |
| --- | --- |
| `(bag, slot)` | the classic call, still first |
| `(bag, slot, nil, bankType, false)` | Blizzard's own Mainline call |
| `(bag, slot, nil, nil, false)` | the same without a bank type |

A shape that returns cleanly and leaves the stack alone is a no-op and the next one is tried **in the
same click**; a shape that moves the stack wins the click and is remembered immediately.

## The client performs the use, and the arming is the whole trick (0.5.18)

```
WarRoom: this client protects UseContainerItem(). WarRoom stops trying it (that is what the pop-up was)
```

Protected from insecure code means *every* argument shape is refused — the five-argument call, the
short call, Blizzard's handler, all of it. What is left is the mechanism Blizzard provides for addons:
a `SecureActionButtonTemplate` button, clicked by the player, where the client runs the action itself.

- **The slot button is that button.** Not an overlay: an overlay sits on top of the icon and takes the
  left click and the drag with it (that is what 0.5.15 did). One button per slot, armed per slot.
- **Arm it as a container slot**: `type2="item"`, `item = "<bag> <slot>"`, plus `bag` and `slot`.
  `SECURE_ACTIONS.item` parses the `item` attribute with `SecureCmdItemParse`, and the only
  container-slot form it knows is the two numbers. A link or `item:<id>` makes the client call
  `UseItemByName`, which this client does not have — a secure click that does nothing at all.
- **`type1` stays empty**, because a left click is a pick-up and no secure action picks anything up.
  Left click, drag, drop and the tooltip stay ours; the right click is the client's.
- **Check it, do not believe it**: `OnMouseUp` runs before the client's secure click, so the stack is
  noted there and compared a frame later. Unchanged means the client ignored its own action: the
  cascade runs, and the player is told once which mechanism took over.

## Blizzard's bank window is never touched (0.5.18)

```
WarRoom: this client protects PurchaseBankTab(). WarRoom stops trying it (that is what the pop-up was)
```

That one was ours: fading the client's bank window (`SetAlpha(0)`, `EnableMouse(false)`) tainted it,
and a tainted bank window turns its own Purchase button into an addon action — which the client blocks.
The window is now left exactly as the client made it, which also means it stays on screen at the
banker. That is the window with the Purchase button in it, so it is the price of being able to buy
slots at all.

## A bank bag has to prove itself twice (0.5.18)

`BANK 80 slots` for a bank of 32 with no bank bag in it: one container claimed 48 slots and answered
`GetInventoryItemTexture` with a bag texture. Two independent tests now, because the client lies in
two independent ways:

| test | what it catches |
| --- | --- |
| `GetInventoryItemLink("player", invID)` | a bank slot with no bag in it that still answers with a texture |
| contents identical to the bank or a personal bag | a container that is just another container's items under a new number |

A bank bag that passes both is drawn with its own size; one that fails either is not drawn, not
snapshotted, and not counted in `/wr diag`.

## A view per bag kind (0.5.18)

Bagnon keeps a frame — and settings — per bag kind; this pane keeps a *view* per kind:

```
/wr bagviews                       columns, scale and place for bags · bank · guild
/wr bagviews bank columns 16       the bank is wider than the backpack
/wr bagviews scale 1.1             the current kind
/wr bagviews guild scale 0.9
/wr bagviews reset                 all three back to 12 columns, scale 1, default place
```

The pane takes the shape of the kind it is showing, so opening the bank at the banker is a bank-shaped
pane, and the wallet on the road is a backpack-shaped one.

## The API first, from the click itself (0.5.19)

0.5.18 armed the slot button as a secure `item` action and the client performed nothing with it
(`secure slot did not use the item`), then refused the fallback API call
(`this client protects UseContainerItem()`). Both readings were right, and one caused the other.

```
right click → C_Container.UseContainerItem → UseContainerItem → UseItemByName → Blizzard's handler
              ↑ the click the player made is the hardware event the client wants
```

- **The plain API is called first**, before anything is touched. `OnClick` is ours on every client —
  the button may be made from `SecureActionButtonTemplate`, but no `type`/`item`/`macrotext` is ever
  armed on it, so the client has no action to run and there is no second path to double-use an item.
- **Nothing Blizzard owns is written into.** The old cascade ran Blizzard's handler first and helped
  it along: `AuctionHouseFrame.SetPostItem` and `MerchantFrame` muted, `ItemButtonUtil`,
  `C_ItemSocketInfo`, `C_MountJournal`, `C_GameRules` and `BankUtil_*` supplied, `BankFrame`'s
  `GetActiveBankType` written, `this` reassigned. Each of those taints the addon, and a tainted addon
  is what `blocked from an action only available to the Blizzard UI` means — the pop-up was our own
  doing, and it refused the very call that would have worked.
- **Blizzard's handler is the last resort, called as-is.** If it cannot run on this client, `/wr diag`
  shows its error (`Unavailable/ContainerFrame.lua:1554: attempt to call a nil value`) and the player
  is told once, in words. No shims, no muting, no "open Blizzard's bag window instead".
- **A click that did nothing is reported, not retried later.** Every mechanism is tried *inside* the
  click; a use attempted from the ticker is a use outside a hardware event, which a protected client
  refuses anyway.

## The caption follows the measurement, not the client's first answer (0.5.19)

`BANK 80 slots` in a visit where `/wr diag` measured `main 32 → 32 · 0 bank bags` was one pane and one
measurement, taken a moment apart: right after the window opens this client still claims 90 slots and
still answers `GetInventoryItemTexture` for a bank-bag slot with no bag in it.

- **A bare texture is no longer evidence.** A bank bag is drawn only when its equipped bag has a link
  (an item with a name) or its container holds items that are not another container's copied over.
- **The row count is part of the bank signature** the half-second ticker watches, so a caption laid out
  from the client's first answer corrects itself within half a second.
- **`/wr diag` prints `pane N slots`** beside the measured number — the number the caption drew — so the
  two can never disagree without saying so.

## /wr use — the report that answers "why did my right click do nothing" (0.5.20)

`not used yet · refused: blizzard` is the most a cascade can say while it is trying things. `/wr use`
says what actually happened, one mechanism at a time, on one item:

```
use trial: Scroll of Intellect at bag 0 slot 1
  namespace    · did nothing (no error, stack unchanged)
  global       · this client protects UseContainerItem()
  clientbutton · used it
  ...
```

- **`did nothing`** — the call returned cleanly and the stack never moved. That is the client refusing
  quietly, and it is the shape of failure that has no error to read.
- **`the client popped a block: <action>`** — `ADDON_ACTION_BLOCKED` arrived during that attempt, which
  means the client refused it and told the user so.
- **`returned …`** — the namespace call's return values, printed separately, because a client that
  refuses quietly often explains itself there.
- **`open bag first`** — the same use attempted with the client's own bag window open. Some clients
  only accept a use while the bag is open in *their* window, and our pane hides those frames.

`/wr use openbag` turns "keep the client's bag window open" on and off. When it is on, our pane stops
hiding `ContainerFrame1…5` and the client's OnShow hook stops taking the screen back — so the window
sits behind the pane instead of being replaced by it. If the trial says the use works with the window
open, that is the price of using items at all on that client.

## The fourth way in: the client's own button (0.5.20)

```
clientbutton · ContainerFrame<bag+1>Item<slot>:Click("RightButton")
```

Five releases have been spent guessing the shape of a use API on a client that answers all of them
with silence. A bag addon that works on that client does not call an API at all: it presses the button
the client made, on the frame the client made, so the client runs its own code with its own state.
That is now a mechanism like any other — tried in the click, verified by the stack, remembered when it
works.

## The bank visit starts at the event, not at IsShown (0.5.20)

`pane 80 slots` beside `main 32 → 32` in the same diag line was the diagnosis: the pane had been laid
out in the gap between `BANKFRAME_OPENED` and `BankFrame:IsShown()` answering true, where `RealSlots`
has nothing measured to go on and takes the client's word — 80, for a bank of 32.

- `WR.bankVisit` is set by the event and cleared by `BANKFRAME_CLOSED`; `RealSlots` measures on either
  signal, so the first layout is already a measurement.
- The drawn row count is part of the bank signature, so the caption cannot outlive the measurement
  that produced it by more than the half-second tick.
- `/wr diag` prints `pane N slots` beside the measured number: if they ever differ, the report says so
  instead of the two being argued about in a screenshot.

## 0.5.21 — what a bank-bag slot is, and what "the client's own button" cost

`BANK 80 slots` was 32 + 48, and the 48 came from **one** bank-bag slot passing `BankBagExists`.
On this client a bank-bag slot the player has not bought still answers with a texture, an *item
link* (`GetInventoryItemLink("player", ContainerIDToInventoryID(bag))`), a claimed size and a
free-slot count — and the client's own bank window draws that slot **locked**. Every API answer
agrees with every other API answer and all of them are wrong, so no combination of API answers can
settle it.

Two things can:

1. **The client's own bank window.** `WR:ClientBankBagButtons()` walks `BankFrame` (read-only, depth
   4) collecting item buttons by their bag id. If the window draws item buttons at all, a bank bag
   exists only if it has one of them — the window is the only thing that knows a slot is locked.
2. **An item in the container.** When the window cannot be read yet, a bank bag counts only if
   `GetContainerItemInfo`/`C_Container.GetContainerItemInfo` answers for it. An empty slot cannot
   produce an item.

`/wr diag` now prints one line per bank-bag slot (`#5 48s 48 free 0 items link counted`) and the
number of item buttons the client's window draws, so the next disagreement is readable.

### `/wr bags client` — leaving the window to the client

The use trial's six silences had one thing in common: WarRoom had already *written* into frames
Blizzard owns — `ContainerFrame1..13:Hide()` on every update, an `OnShow` `HookScript` on each, and
`ToggleBackpack`/`OpenBag`/`CloseBag` replaced with ours. Those are the documented ingredients of
"an addon opened my bags and now no item can be used until `/reload`" (TitanBag, Seek, Bagnon
reports, 2024–2026). With the client's frames hidden by us, the client's item buttons were never
created either — `no button ContainerFrame1Item1`, exactly as the trial said.

`/wr bags client` stops all of it: bag keys given back, no hiding, no hooks. The client's window
opens (its buttons, its code path) and our pane opens with it and closes with it, on a half-second
tick that only reads `ContainerFrame1:IsShown()`. `/wr bags client` again takes the window back.

---

## 0.5.22 — the right click belongs to the player, not to us

0.5.21 gave the client's bag window back so its buttons would be the client's. The player got the
four frames back and a pop-up anyway: pressing the client's button *from our code* is still our
code, and the protected action inside it is still refused.

What a locked-down client does accept is a macro, run by a **hardware click on a secure button**.
That click is not addon code, so the client performs the action itself:

```lua
-- on every bag slot button, which is a SecureActionButtonTemplate
button:SetAttribute("type2", "macro")
button:SetAttribute("macrotext2", "/use item:<id>")   -- the right button only
```

- **`type2`/`macrotext2`** — the right button; the left button stays ours (pick up, drag, link).
- **Why `type = "item"` never worked** (0.5.16–0.5.18): the secure item action resolves through
  `UseItemByName`, and this client has no `UseItemByName` at all. The macro engine it does have.
- **After the click** WarRoom looks at the slot: gone or one smaller means the use happened
  (`use: secure`); unchanged means the client ran its own `/use` and nothing moved, which is
  reported as exactly that — and no API call is made behind the player's back to "fix" it. That
  call is the pop-up.
- **`/wr use`** still walks every API mechanism, because that is the report the player asked for;
  its first line now says what a real right click does (`the client's own /use item:<id>`).

## 0.5.23 — the wording of the macro, the window that actually opens, and the bank's order

Three separate answers from one session, none of them about the client refusing anything.

- **`/use item:<id>` is a modern macro form.** The secure action ran and the client's older macro
  engine resolved nothing, which looked exactly like "the client ignores the click". The armed text
  is now the item's own link (`/use |cff…|Hitem:…|h[Name]|h|r`), the form a player gets by
  shift-clicking an item into a macro, and one every client understands.
- **The stock bag window was never `ContainerFrame1`.** This client opens a *combined* bag frame
  ("Backpack" with a search box). The hide loop covered `ContainerFrame1..13` only, so the stock
  window came up next to ours. It is now hidden too (`ContainerFrameCombinedBags`, `BackpackFrame`,
  …) and closed with the client's own `CloseAllBags`/`CloseBackpack`.
- **The bag-key originals are saved once.** `TakeOverBagKeys` saved `_G[name]` on *every* call, so
  the second call saved our own wrapper as "the original", and calling the original closed our pane.
- **The bank is drawn in the client's order.** The client's window draws one grid with the container
  that holds the items at slot 1; our pane drew container ids, so `-1` (32 slots, empty) came first
  and the player saw 32 empty slots above a bank that is filled. Holders are now ordered "has items
  first", and the caption reads `80 slots · 48 + 32`.
- **`FindClientButton` requires a container window.** `OpenMailAttachmentButton1` answers `GetBagID`
  and lives in `_G`, so the scan reported it as the bag's item button. Names must now contain
  `Container` or `Bank`.

## 0.5.24 — the secure action was armed into a script we had replaced

```lua
-- 0.5.16 → 0.5.23, every slot button
button:SetScript("OnClick", onClick)   -- ← this deleted the secure action executor
```

`SecureActionButtonTemplate` runs its attributes from **its own OnClick script**. Replacing that
script is not "adding a handler": it is removing the only code path that executes a secure action.
So `type2 = "item"` (0.5.16–0.5.18) and `type2 = "macro"` (0.5.22–0.5.23) were armed, printed by
`/wr diag`, accepted by `SetAttribute` — and never run. Three reads of "this client refuses" were
really a client that was never asked.

```lua
-- 0.5.24
button:HookScript("OnClick", onClick)  -- the client acts first; we look at the result after
```

- **Plain buttons** (a client with no secure template) still get `SetScript`, and `/wr diag` says
  which one it is.
- **`/wr use` keeps its memory of blocks**: the mechanism that made the client pop "blocked" is
  stored with the action and reported as `skipped` next time rather than popping the window again.
- **The harness models the rule**: `SetScript("OnClick", …)` on a secure button in the stub now
  disables the secure action, so a regression fails the suite instead of the player's click.

## 0.5.25 — the container that answers and cannot be used, and a macro that reports itself

**The bank.** This client's bank stores its items in one 48-slot container, plus bank bags that are
really bought (12 slots). The `-1` container answers "32 slots, 32 free" and refuses every deposit:
it is a decoy that made a filled bank start with 32 empty slots.

- **An empty bank container is not drawn**, however many slots it claims;
  `/wr diag` says `container -1 holds nothing: not drawn`.
- **An empty bank bag the client answers free slots for *is* drawn** — the player's new 12-slot bag
  was invisible until something was moved into it.

**The use.** Four versions could not tell "this client ignores secure actions" from "the macro ran
and its `/use` line did nothing". Now the armed macro says which:

```
/click WarRoomSecureProbe        <- a button of ours: if it fires, the client ran the macro
/use |cff…|Hitem:…|h[Name]|h|r
/use <bag> <slot>                <- the oldest form of the command, for the slot that was clicked
```

`/wr diag` then reports `the client ran the armed macro` (or `the client has not run it yet`).

**`/wr use`** no longer calls a protected API unless asked: plain `/wr use` reports what it knows and
what the right click runs; `/wr use force` tries each mechanism once and records what the client
answers. The block window is the player's screen, not a diagnostic.

## 0.5.26 — the right click is our own secure button, and the bank is ours alone

**The use.** 0.5.25 armed `type2 = "macro"` on our slot and hooked our click after the client's.
The diag said `the client has not run it yet`, and the probe inside the macro is what made that
sentence mean something: the client never executed the macro at all. The click was landing on the
client's own item button, whose secure action is the client's `/use` — which does nothing here.

So the slot the player actually right-clicks is now the secure button:

```lua
button:SetAttribute("type", "macro")
button:SetAttribute("macrotext", "/click WarRoomSecureProbe\n/use <link>\n/use <bag> <slot>")
button:RegisterForClicks("RightButtonUp")   -- the left is ours, on mouse-up
button:SetScript("OnMouseUp", onMouseUp)    -- pick-up; never SetScript("OnClick")
button:HookScript("OnClick", onSecureClick) -- look at the result, never replace the action
```

Only the right button is registered, so the macro cannot run on pick-up. `OnMouseUp` is a raw
mouse event, not the secure action. The client's own item button is no longer in the path.

`/wr diag` now says which of the two failures happened:

- `the client did not run the armed macro — this client does not permit addon-driven item use`
  (the probe did not fire: the honest verdict, instead of another macro form);
- `the client ran the armed macro, but its /use did nothing (the slot is unchanged)`;
- `the client ran the armed macro` and the item was consumed.

**The bank window.** At the bank our pane is the only window: `BankFrame`,
`ContainerFrameCombinedBags` and the bag frames are hidden, and exactly the ones that were on
screen are remembered. They come back when our pane closes, when the bank closes, and on
`PLAYER_LOGOUT`; `BankFrame` is left to the client when the bank closes, because the client has
put it away. `Bank slots…` gives the client's window back for a purchase, and it stays back until
the pane is opened again. `bank window:` in `/wr diag` says what is hidden and that it is
restored on close.

**Harness.** The stub models the client's secure template: `type`/`macrotext` runs, `type2` is
ignored, `RegisterForClicks` decides whether a click reaches OnClick, every macro line runs, and
`/click` can press a plain button. 497/497 + 47/47.


## 0.5.27 — the right-edge macro, bag ownership, and a covered client UI

**This is the live-candidate section; no live result is claimed here.**

**The use.** The slot button sets both attribute pairs and both right edges:

```lua
button:SetAttribute("type", "macro")
button:SetAttribute("macrotext", "/use <one form>\n/click WarRoomSecureProbe")
button:SetAttribute("type2", "macro")
button:SetAttribute("macrotext2", "/use <one form>\n/click WarRoomSecureProbe")
button:SetAttribute("useOnKeyDown", false)
button:RegisterForClicks("RightButtonDown", "RightButtonUp")
```

The macro has one `/use`, so a click cannot eat three food. The probe follows it and proves the
macro ran. If the probe ran but the slot did not move, the next click tries the next spelling
(`link` → `slot` → `id`). If the probe did not run, `/wr diag` says the client did not run the
armed action; it does not invent another macro form. `/wr diag` prints the edge status as
`RightButtonDown+Up with useOnKeyDown=false`.

**The bags.** `CloseClientBags` restores the saved client globals while `CloseAllBags`,
`CloseBackpack` and `CloseBag` run, then puts WarRoom's wrappers back. That is what stops the
client's `CloseAllBags` calling our wrapper and reopening the pane. B toggles; the red X sets
`bagsDismissed`, and the half-second tick closes a client bag window that appears without
reopening WarRoom. A client window the close functions cannot put away is covered by our curtain.

**The bank.** `BankFrame` is never hidden, shown, faded, moved or hooked. It is covered by a frame
of ours that takes its strata, goes above the highest child (tabs may be higher than the window),
and covers the union of the window and its visible children (tabs/bag bars stick out). Known
windows and any shown top-level `Bank*`, `ContainerFrame*`, `Backpack*` or `Bags*` window are
covered. Closing the pane, closing the bank, and `PLAYER_LOGOUT` remove the curtains; the client
frames were never changed, so there is nothing to "restore" by writing to them.

**Bank-bag slots.** `PurchaseBankTab()` is protected. `bank purchase:` in `/wr diag` says so and
says that WarRoom never calls it. `Bank slots…` reveals the client's own window; the player clicks
its Purchase button and then Yes. If the client blocks its own button, the diag says this client
does not allow bank-slot purchases — there is no addon route.

**Layout.** The bank layout remains 108 slots: 48 carried + 48 bank + the bought empty 12-slot
bank bag; container `-1` is not drawn and the empty bag is.

**Harness.** The stub models the secure template's edge selection, both attribute pairs,
`GetChildren` in both shapes, a bank tab in a higher strata, name-discovered bank windows, the
client close functions calling through globals, and a macro that runs without consuming. 531/531
+ 47/47. This is simulated evidence; the acceptance step is `/wr diag` and screenshots from the
client.


## 0.5.28 — the pane is built before B, and a saved trial cannot hide it

The 0.5.27 live screenshot showed `bank window: bags left to the client (/wr bags client)`,
`bag keys: the client's bag keys 0/8 wrapped`, and `slot buttons not secure`. Two separate
causes:

1. **The reset ran before the saved variables existed.** `BagsOnLoad()` runs at file scope. It
   cleared `leaveClientBags` in the temporary `WarRoomDB`; the client then replaced that table
   with the saved one, so the old trial came back. The reset now lives in `InitDB()` and runs on
   `ADDON_LOADED` (and `PLAYER_LOGIN`), before the watcher takes the bag keys. `/wr bags` and
   `/wr bag` also clear client mode and rewrap the keys, so the player always has a way back.
2. **The secure buttons were first built lazily, possibly in combat.** `SecureActionButtonTemplate`
   buttons must be created and armed out of combat. The watcher now builds the frame on
   login/entering world and on `PLAYER_REGEN_ENABLED`. If B is pressed in combat before the
   frame exists, the build is deferred until combat ends rather than leaving a plain button that
   can never use an item.

`secure templates` in `/wr diag` now probes `SecureActionButtonTemplate`,
`SecureHandlerClickTemplate`, `SecureHandlerBaseTemplate`, `ActionButtonTemplate`, and
`ContainerFrameItemButtonTemplate`, and prints the combat state plus each template's
create/attribute result. `SecureButton` also keeps the real `CreateFrame`/`SetAttribute` error,
so "missing template", "refused in combat", and "created but cannot hold an attribute" are no
longer the same sentence.

Harness: 535/535 + 47/47, still simulated. The live check remains `/wr diag` plus screenshots.


## 0.5.29 — the black screen was one rectangle too many, and the bank is a region

The 0.5.28 live report kept the working parts (food is consumed from WarRoom, X closes) and
rejected the presentation: `/wr bags`/B and the bank put a black layer over the game, and the
banker also left Blizzard's main bank window on screen.

**The black layer.** D86 covered the union of the target and every visible descendant. One
screen-sized child — or small children in opposite corners — made that union the whole screen,
so one curtain painted the game black. The replacement never unions the screen:

- a screen-sized target contributes its visible children, not its own rectangle;
- nearby children are merged into a region, while panels in different corners stay separate
  curtains;
- one curtain can cover at most 60% of the screen, and a screen-sized child is never used as a
  rectangle;
- a normal window keeps its own rectangle and absorbs only nearby tabs/bag bars.

**The bank.** Name discovery now matches `bank`, `bag`, `backpack` and `containerframe` anywhere
in a top-level window's name, not only at the start, so a client window called
`BlizzardBank...` cannot be left on screen. WarRoom's own `WarRoom...` frames are explicitly
excluded from cover candidates.

**Evidence in the client.** `/wr curtains` prints each curtain's target, strata/level and
rectangle; `/wr windows` lists visible top-level windows with geometry. Those two reports answer
"which rectangle went black" and "what is the bank window called" without guessing from a
screenshot.

The bank layout is unchanged: 108 slots (48 carried + 48 bank + the bought empty 12-slot bank
bag), container `-1` is not drawn, and the empty bag is. The bank-purchase limitation is also
unchanged: `PurchaseBankTab()` is protected, WarRoom never calls it, and the only supported route
is the player's own click after `Bank slots…`.

Harness: **544/544 + 47/47**, simulated. New regressions cover separate corner curtains for a
screen-sized container, a never-full-screen rectangle bound, `BlizzardBank...` discovery, and
WarRoom self-exclusion. The live check remains `/wr diag`, `/wr curtains`, `/wr windows`, and
screenshots from the client; green simulated checks are not live acceptance.


## 0.5.30 — hide the bank itself, leave the bag bar alone, and eat on click one

The 0.5.29 live report came with `/wr windows` and `/wr curtains` output. It answered the three
remaining questions:

- **The bottom-right black cover was `BagsBar`/`MicroButtonAndBagsBar`.** WarRoom was painting
  over the bag bar and micro menu even though neither is the backpack. Those windows are now
  explicitly excluded, along with `ContainerFrameBagsBar`. A widget whose name merely ends in
  `ContainerFrame` is no longer mistaken for a bag either; numeric `ContainerFrame1..13` and the
  known bag names are still covered/closed.
- **The bank was still two windows, with a black block beside it.** Covering `BankFrame` left its
  art on screen and painted only the area around it. The bank window is now hidden directly while
  WarRoom's bank pane is open, then restored on pane close, `Bank slots…`, and logout. The
  `BANKFRAME_CLOSED` path does not show it again. Bank snapshots still save before restore.
- **The first food click was the wrong macro spelling.** 0.5.29 armed `/use <item link>` first;
  the live client answered `Unknown macro option: <item name>`. The next click used
  `/use <bag> <slot>` and ate. Fresh sessions now arm `/use bag slot` first, with `item:<id>` and
  the link as fallbacks. No manual macro assignment is needed or requested.

Harness: **545/545 + 47/47**, simulated. New regressions cover the bag-bar/micro-menu exclusion,
the `UIWidgetTopCenterContainerFrame` false positive, direct BankFrame hide/restore/logout, and
the first-click `/use bag slot` form. Live acceptance remains a separate step.


## 0.5.31 — the bank stays alive, and the first `/use` is the item's name

The 0.5.30 live result was mixed:

- **The backpack curtain is gone.** The bag-bar/micro-menu exclusions stay.
- **Directly hiding `BankFrame` closed the bank.** No WarRoom bank and no Blizzard bank opened.
  The client still owns BankFrame's shown state now. While WarRoom's bank pane is open, the frame
  is made transparent (`SetAlpha(0)`, mouse off) and BankFrame's curtain is not created at all.
  The bank session and its containers stay alive, and the black side block is gone. Alpha and
  mouse are restored on pane close, `Bank slots…`, bank close, and logout. This is the D68 trade:
  the alpha write can taint the client's own Purchase button, and `bank purchase:` now says so
  instead of implying that the route is clean.
- **The first item-use spelling is the plain name.** `/use Bright Baubles` and
  `/use Lesser Healing Potion` are the oldest macro form and avoid the raw link's
  `Unknown macro option`. The exact slot, `item:<id>`, and raw link remain fallbacks. No manual
  macro assignment is needed.

Two live test conditions matter: Bright Baubles is a targeting/enchantment item, and a healing
potion used at full health can stay in its slot. Those are not evidence that the secure macro
did not run. The test is a normal food/drink item, or a potion after taking damage.

Harness: **545/545 + 47/47**, simulated. The bank tests now assert the session-safe contract:
BankFrame stays shown, alpha is 0 while WarRoom is the bank, no bank curtain exists, and alpha is
restored on close, purchase release, and logout.


## 0.5.32 — stable 48+12 mapping, quiet exact-slot use, and honest bank transfer limits

The live screenshots for 0.5.31 exposed that a secure `/use` was being mistaken for a bank move:
Craftsman's Writ opened its quest, Bright Baubles produced `Unknown macro option: Bright Baubles`,
and the pane showed 64 bank slots (`48 + 16`) while the accepted model is 48 main slots plus the
purchased 12-slot bag #7. Changing item counts also let the filled-first sort reorder the bank
containers underneath the grid.

- **Bank row order is now identity-stable.** It is main storage first, then the purchased bank bag
  by ID. The verified 48-slot main store stays visible when empty; the bought 12-slot bag #7 is
  drawn even when it has no items. The 32-slot/-1 decoy and phantom 16-slot responses from other
  bank-bag IDs are excluded from the verified 48+12 layout and from snapshots. The bottom mapping
  stays `main 1..48`, then `bag 7 slot 1..12` even as items move.
- **Closing WarRoom's bank does not expose Blizzard's bank.** Pane close saves a snapshot but leaves
  BankFrame transparent/mouse-disabled for the still-open client visit. The bank frame is restored
  only on `BANKFRAME_CLOSED`/logout; the addon does not show the Blizzard frame after that event.
- **Item-use behavior received positive live confirmation.** The user reports scrolls used, Craftsman's
  Writ right-click behavior working, food consumed, Bright Baubles right-click working, and item
  switching working after a bad attempt. They report no macro behavior, error/chat messages, or extra
  black spaces. This confirms those flows on the tested client, beyond the simulated checks.
- **Bank placements received positive live confirmation.** The latest report says placements now work
  properly. The user separately says bank right-click is still in question, so do not infer that
  right-click bank↔bag transfer is verified; confirm the actual item and destination in both
  directions before marking that criterion accepted.
- **Purchasing remains honestly limited.** `PurchaseBankTab()` is protected, not called, and no
  client-supported purchase route has been verified. This candidate is not live-accepted.

Harness: **549/549 + 47/47** (simulated only). Tests cover fixed row identity, exact 48+12 mapping,
exclusion of the screenshot's phantom 16-slot container, silent unchanged clicks, and keeping the
client bank hidden when only WarRoom's pane is closed. The live report now confirms item-use flows,
visual cleanup and bank placements; bank right-click transfers remain the open live check.

Package: `release/WarRoom-0.5.32.zip` · SHA-256:
`1cd59b9d6809ca99238ff461da60d7de8b73e6cba93d5b59aac214146247007a`.
