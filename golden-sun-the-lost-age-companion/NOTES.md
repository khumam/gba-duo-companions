# Golden Sun: The Lost Age companion: build notes

Cloned from `golden-sun-companion` 0.4.0 (2026-11-08). Game code `AGFE` (US/Europe).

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
- `game.lua` addresses (map grid, BG scroll shadow, actors, leader handler) are Golden Sun's; the app hides the margins
  when they don't match the game's picture. The Maps page reads `LEADER` (0x02030EC4) in `main.lua`.
- Portraits exist for Isaac, Garet, Ivan, Mia, Jenna only.


### Fresh game

The live membership and active-party flags at `0x02000040` and
`0x02000044` are available before the order list is written. Once
the field actor has a world position, valid character stats open the
Party page automatically. The preloaded names at the title or naming
screen are insufficient. A populated order list preserves party order
for continuing games.
