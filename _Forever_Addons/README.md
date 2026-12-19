# `_Forever_Addons` — raw intake of the addons I actually run

Drop-in area. Paste addon folders here **exactly as they are in `Interface\AddOns`**, and we work
through them one at a time.

This folder is **reference only**. Nothing in here is copied into `addon/MavoAddondon` or
`addon/ForeverCompanion` — see the third-party rule in [`docs/WARROOM.md`](../docs/WARROOM.md) (D22):
their Lua, textures and databases stay theirs; we transcribe the *data* we need and credit it.

## How to paste

1. One subfolder per addon, named exactly as in game: `_Forever_Addons/Questie/`, `_Forever_Addons/TomTom/`…
2. Keep the `.toc` file — it tells me the name, version, `## Interface:` and which files load.
3. If an addon is huge (say 50 MB+, or thousands of files), zip it instead:
   `_Forever_Addons/SomeAddon.zip`. Same information, a fraction of the upload time.
4. Sub-folders of sub-addons (`Addon/Addon_Options/`) can come along, or not — the main folder is
   what matters.

## What is worth more than the addon code

**`SavedVariables`.** Those files hold *your* data — the routes you have taken, the prices you have
seen, the quests you have finished:

```
World of Warcraft\_retail_\WTF\Account\<ACCOUNT>\SavedVariables\<AddOnName>.lua
```

Paste those too (or zip that folder). They are small, they are yours, and they are the only honest
source for "what this server actually does" — the same reason the Fishing Book transcription beat
every wiki table.

## What I do with each addon

For every folder that lands here I will note:

| Field | Why |
|---|---|
| Name + version + `## Interface:` | whether it is built for Forever's client (16001) |
| `## SavedVariables:` | what data the addon owns |
| Big data files (`.lua` tables, `.csv`, `.json`) | candidates for transcription |
| What our addon could do with it | and what we would have to re-derive ourselves |

Then you tell me which ones matter, and we build the piece.

## Current contents

| File | What it is | What we took from it |
|---|---|---|
| `Auctionator.zip` | Auctionator v357 (All Rights Reserved, plusmouse/borjamacare) | the price-database shape (`AUCTIONATOR_PRICE_DATABASE`, `{m,h,l,a}`) and the client API surface it uses — see D24 and `docs/AUCTION.md`. No code copied. |
