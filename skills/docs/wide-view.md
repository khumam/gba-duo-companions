---
title: Wide view
description: Paint more of the game's world beside the picture, for packs that support it.
---

**Wide view** draws the game's own 240x160 picture in the middle of a wider one and
paints the world beside it, read from the game's memory. On a wide screen you see the
cliffs, rivers and rooms the game keeps just off-screen, instead of black bars.

## Turn it on

Wide view is per game and is switched from the **companion screen**, not the quick menu:
tap the pack's **WIDE** (or **Wide**) button. Each tap steps through **OFF**, **ON** (wider)
and **XL** (taller as well, so the world also shows above and below a smaller picture). A game
remembers its choice.

If the pack has no Wide view, tapping it says so.

## Which games

A pack has to describe the game's world, so it only works where a pack does:

| Game | Pack | Needs GBA Duo |
| --- | --- | --- |
| Pokémon FireRed and LeafGreen (US) | all FireRed and LeafGreen packs | v0.1.9 |
| The Legend of Zelda: The Minish Cap | Minish Cap companion | v0.1.10 |
| Golden Sun (US) | Golden Sun companion | v0.1.11 |
| Pokémon Emerald, Ruby and Sapphire (US) | Emerald, Ruby and Sapphire companions | v0.1.12 |
| Pokémon Light Platinum and Unbound | Light Platinum and Unbound companions | v0.1.15 |
| Dragon Ball Z: The Legacy of Goku II (US) | Legacy of Goku II companion | v0.1.15 |
| Golden Sun: The Lost Age (US) | Lost Age companion | v0.1.15 |
| Mega Man Zero (US) | Mega Man Zero companion | v0.1.15 |
| Summon Night: Swordcraft Story (US) | Swordcraft Story companion (community) | v0.1.15 |
| Pokémon Monomyth | Monomyth companion | v1.0.3 |

Packs are made against one release of a game, so a different region or a ROM hack may not
line up. When that happens nothing breaks: the margins just stay black. A pack that knows it
can't read your copy says so on the companion screen and keeps Wide view off for it.

## Where to switch it

Most packs have a **WIDE VIEW** row on their **Settings** page, opened from the gear (⚙) on the
pack's tab bar. The Dragon Ball Z pack keeps it on
its **Options** page (tap **WIDE VIEW** to step through OFF, ON and XL).

## What you'll see

- The margins show **the map**: ground, water, walls, roofs. People and monsters aren't
  part of it, so they don't appear out there; they pop in when they walk onto the real picture.
  A pack can add **markers** on top of the margins: in FireRed, LeafGreen and Emerald, white
  dots for people, red for trainers, yellow for items and cyan for doors, hidden once an item
  is picked up or a trainer is beaten. The Minish Cap and Golden Sun draw nearby enemies and
  people as their real sprites as they walk toward the picture.
- **The map's edge.** Where the map ends, the wide picture stops scrolling and the game's picture slides
  toward that edge, so you never see empty space past the map. A room smaller than the picture stays
  centred with black around it. The Dragon Ball Z pack does this, as do the Pokémon packs and Golden Sun.
- **Sprites that stick out.** The Dragon Ball Z pack draws a character, enemy or object that is cut off by the
  edge of the game's picture whole, out into the margin, using the game's own sprite.
- Menus, battles and screens the pack doesn't describe keep black margins.
- GBA Duo checks every frame that the pack's description matches what the game drew. If it
  stops matching, for example while the game fades or changes screen, the margins hide
  after a moment and come back once it matches again. A wrong guess looks like "no wide
  view", never like garbage.
- The Minish Cap pack also hides the game's own hearts, rupees and buttons while the margins show, so
  they aren't drawn over the picture. That is a change to the game's memory, so the pack asks first
  (see [Packs can change games](/docs/settings#packs-can-change-games)).
- Wide view costs a few percent of one CPU core.

## Ambient (COLOR)

Some packs also have an **Ambient** button, often labelled **COLOR**. It gives the picture a
fuller look: a colour grade, softly darkened edges, and light that knows what is in front of
what, so sprites throw soft shadows, edges facing the sun catch light and clouds drift over open
ground. The pack sets the look and can change it by place, for example indoors or in a cave. It is
per game, like Wide view, and shows **N/A** when the pack has no look. Needs GBA Duo v0.1.12.

Pack makers: see [game.lua, Wide view and Ambient](/docs/game-script).
