# Golden Sun: The Lost Age companion: build notes

Cloned from `golden-sun-companion` 0.4.0 (2026-11-08). Game code `AGFE` (US/Europe).

## 0.2.0, the game's menu windows (2026-12-13)

Same design and files as `golden-sun-companion` 0.5.0 (see its NOTES for the ROM addresses of the UI set, the hand and
the text messages): `art.lua`, `screens.lua`, `rom_text.lua`, `style.css` and `art/layout.py` are identical copies
(`layout.py` picks 18 Djinn per element from the folder name). `main.lua` keeps the Lost Age addresses below.

- Unfound Djinn are `?????????`. New game check: `art/harness/newgame.steps`.
- **Needs** GBADuo 1.0.5 or later. Removed with the old look: `readability.css`, `art/pixel_frames.py`, `assets/ui/`,
  `assets/img/gear.png`, the Silkscreen font.
- **Checked** offline and on the app's script engine (releases 1.0.5 and 1.0.6): every page, stress states (8 members,
  all 72 Djinn), Jenna's class "Flame User" matches the game.
- **New game, no save:** waiting on the name screen and through the prologue cutscene; ready as soon as the player can
  walk Jenna in the Venus Lighthouse (no menu or save needed).
- **Not checked:** the device (scrolling and taps), other region ROMs. Felix, Sheba and Piers have no portrait (their
  initial is shown). Some Psynergy ids (Fume, 60) have no icon.

## Checked (against a Lost Age save from the Thor, `GOLDEN_SUN_B [AGFE-726BB764]`)

- Save/EWRAM header is 0x10 bytes; the party order list (0x0200001C), coins (0x02000014) are where Golden Sun has them.
- Character blocks start at **0x02000520** (Isaac), 0x14C apart, 8 slots: Isaac, Garet, Ivan, Mia, Felix, Jenna, Sheba, Piers.
  Every field offset inside a block (level, HP/PP, stats, elements, items, spells, djinn, EXP) decodes sanely.
- Djinn bit order per element keeps Golden Sun's first seven (Isaac held Flint/Granite/Quartz, Gust/Kite).

## Inventory and Djinn lookup

- Item names come from the AGFE English Huffman bank (block pointers `0x080A9F54`, first item message 608).
  Checked all 371 named item IDs, including previously unnamed Mysterious Card and Lash Pebble.
  Bundled item icons are used when the decoded name matches the corresponding icon's name.
- The 72 collectable Djinn use bits 0–17 in each element mask. ROM names start at message 1747,
  with a stride of 20 messages per element. Party order starts at `0x0200001C` and can list eight
  members after the reunion. Imported blocks before the reunion do not count as present.
- The ship save's four active characters have 20 Djinn (4 Venus, 6 Mercury, 4 Mars, 6 Jupiter),
  matching the game's save menu. Tested the highest bit and the reserve roster with replayed RAM.
- See [Golden Sun text format research](https://github.com/Penrim/Project-Golden-Singularity/blob/main/tools/gstext.py).

## Not checked yet

- Psynergy still uses the original Golden Sun name table. Unknown spells show "Psynergy N".
- Maps / Wide view: only the Venus Lighthouse forest scene was checked (see "Verification 2026-12-12"); the app hides the margins
  when the rebuilt picture does not match the game's.
- Portraits exist for Isaac, Garet, Ivan, Mia, Jenna only.


### Fresh game

The live membership and active-party flags at `0x02000040` and
`0x02000044` are available before the order list is written. Once
the field actor has a world position, valid character stats open the
Party page automatically. The preloaded names at the title or naming
screen are insufficient. A populated order list preserves party order
for continuing games.

## Verification 2026-12-12 (values vs the game's own screens)

Harness with the Thor save `GOLDEN_SUN_B [AGFE-726BB764]` (Jenna L5, prologue, 200 coins) and RAM writes.

- **Confirmed vs Status / Item screens:** Jenna block at `0x02000520 + 5 x 0x14C`: level 5, EXP 297, HP 65/65, PP 45/45, ATK 31, DEF 19,
  AGI 31, LCK 3, element power 76 77 104 78 and resist 86 87 114 88 (Venus, Mercury, Mars, Jupiter), items Wooden Stick (E),
  One-Piece Dress (E), Padded Gloves (E), Herb x3, coins 200. Only Jenna is listed (prologue rule).
- **Psynergy (fixed):** id 60 is "Fume" (PP 6), not in the Golden Sun table, so it showed "Psynergy 60". Names now come from the AGFE
  text bank (message 1447 + id) and PP from the ability table (`0x080B7C1C`, 12-byte entries, PP in byte 1). Checked ids 60, 45
  on the battle Psynergy screen and 61, 62, 196, 220, 238 by writing them (Serpent Fume 14, Dragon Fume 35, Planet Diver 7, Life
  Leech 0, Shining Star 0): all match. The 63-id table in `psynergy_names.lua` agrees with the ROM for every entry (same ids as GS).
- **Djinn names:** the 72 names decode from the ROM (18 per element, stride 20 messages) and match the game's list in order.
  Ownership / Set masks (`+0xF8` / `+0x108`) not re-verified (no Djinn in the save; the menu tab is gated elsewhere).
- **Maps + Wide view (fixed 2026-12-12, one scene only):** the Lost Age keeps the same 128x128 u32 grid (`0x02010000`, id = cell & 0xFFF) and
  metatile table (`0x02020000`) as Golden Sun, but the BG scroll shadow is at `0x03001120` (BG1 at +4) and the actor array at
  `0x02032AEC` (slot 0 = leader; x `+8`, z `+0xC`, y `+0x10`, 16.16, same offsets as Golden Sun; `main.lua` `LEADER = 0x02032AF4`).
  The three layers sit in the grid as BG3 at (0,0), BG2 beside it (start x = BG2 scroll - BG3 scroll) and BG1 below it (start y =
  BG1 scroll - BG3 scroll). `areaMap()` and `wide()` now take each layer's start from the scroll differences, so they read
  both this arrangement and Golden Sun's side-by-side one (Golden Sun code path re-run: same map, same player dot).
  Checked on the Venus Lighthouse forest path (Thor save, Jenna): the rebuilt area (512 x 544 px) matches the game's frame (0.9 % of
  pixels differ, all Jenna), at two camera positions; Maps renders with the app's own C code (400k instructions the first tick, 6k after).
  **Unverified:** other scenes (the block size comes from the scroll differences, so it should follow, but only this one scene was
  reachable; if a scene breaks the Wide gate just hides the margins), cave / town / world map scenes, EU ROM.
  **Markers are off in the Wide view:** the sprite-block pointer is not at actor `+0x50` here (0 for Jenna) and Kraden, who is on screen beside Jenna in the
  prologue dialog, was not found in slots 1+ of the array at `0x02032AEC`; match OAM tile numbers with actor structs before bringing markers back.
  **Layout limits:** both functions accept only the two arrangements seen (blocks side by side; BG1 below BG3 with BG2 beside it) and give
  "No map here" / hide the margins otherwise, e.g. a scene with all three blocks stacked vertically (maps wider than 64 columns) would need a third case.
  The Maps page also stays on while the game's own menu screens (Psynergy / Item / Status) are open: the field BGs are intact underneath, so it draws the true area.
- Cost: with 32 spells on one member the first `update()` is ~340k instructions (ticks after that ~18k), under the 1M budget.
- Not checked: Felix / Sheba / Piers blocks (no save past the reunion).
