---
title: Import companion packs
description: Download a companion pack and give a game its second-screen companion.
---

A companion pack is what a game shows on the second screen. Each pack is made for
specific games, and each game remembers the pack you chose for it.

## Get a pack inside GBA Duo

The quickest way: in your library, select the game and press **Y**. The second screen shows its
packs as cards: the packs on your device, the packs on the web, and a last card to import one from a
file. Move with ◀ ▶, read a card's details with ▲ ▼, press **A** to use the pack (downloading it first
if needed), **X** to reload the list, and **B** to go back to the clock. A card says **✓ in use**,
**↓ download** or **↑ update**. Without a connection the shelf shows the list it saved last time.

Or by touch: In your library, tap **⋮** next to the game, then **Companion pack ›
Get from the web…**. GBA Duo lists the packs made for that game (and other versions of
it), downloads the one you pick and installs it. Packs already installed say
**installed**, newer ones say **update available**, and a pack that needs a newer
GBA Duo says so. Every download is checked against the pack list before it's installed.

## Or download a pack yourself

Packs live in the packs page,
[browse all packs](https://gbaduo.com/packs). On your device:

1. Open the [packs page](https://gbaduo.com/packs).
2. Download the `.zip` for your game. Don't unzip it.

Each pack on the packs page says which GBA Duo version it needs. Most run on **v0.1.15** or newer,
but the newest packs are made for **v1.0.4**: on an older version their maps don't zoom, and they
may not scale to your screen. Update GBA Duo first (**Settings › About › Check for updates**).

## Import it

If you downloaded the `.zip` yourself:

1. In your GBA Duo library, tap **⋮** next to the game.
2. Under **Companion pack**, tap **Import pack…** and pick the `.zip` you downloaded.
3. Start the game. The companion shows on the other screen.

To switch packs, or pick **None** to turn the companion off, use the same **⋮**
menu at any time.

Packs marked **can modify the game** can change the game's memory from a tap. They
only do it if you allow it: see [Packs can change games](/docs/settings#packs-can-change-games).

## Available packs

Please check at [packs page](https://gbaduo.com/packs)

Packs match games by the 4-letter game code in the ROM header. Many packs support several
regions (often the US and European releases). A pack made for another region of the same game
still shows up, tagged **other region**: picking it asks first, because its numbers may be wrong
there. If the pack can change the game, keep a backup of your save before you try it. Packs made
for one patched ROM (hacks) only show up for that ROM.

If a pack can't read your copy of the game (another region, revision or a patched ROM), the
companion screen says so instead of showing wrong numbers.

## The pack doesn't show up

- Check the game's region against the detail of each pack description. A pack for another region
  shows up tagged **other region**.
- Make sure you imported the `.zip` itself, not a folder or a re-zipped folder.
  If you zip a pack yourself, `manifest.json` must be at the root of the zip.
- If import fails, GBA Duo shows "Could not import pack" with the reason.

Want a pack for another game?
[Open an issue](https://github.com/khumam/gba-duo-companions/issues), or
[make your own](/docs/first-pack).
