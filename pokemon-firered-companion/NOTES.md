# Notes
## Rev 1 (1.1) support (2026-11-30, not device-tested)
- The "(USA, Europe)" cartridge exists as 1.0 and Rev 1 (header version byte 0 / 1); the pack now reads both (`REV1` in main.lua
  and entities.lua, a `…1` entry in town_map.lua's RELEASES).
- RAM: identical. Every RAM address the pack reads is used the same number of times by the game's code in both revisions.
- ROM, Rev 1 vs 1.0: base stats, battle moves, wild headers, object graphics/palettes and Town Map tiles/palette/maps +0x70;
  game-code callbacks (return-from-battle, PlayerBufferRunCommand, CB2_Overworld) +0x14; Pokédex entries +0x60 on FireRed,
  +0x70 on LeafGreen. FireRed checked against a 1.0 dump ("Pkmn FireRed v1.0 (Cleaned)", CRC 7845FBDD, the pack's 1.0 data
  at the pack's addresses); LeafGreen Rev 1 checked against FireRed Rev 1 (base stats, moves, dex categories/heights/weights,
  wild map ids, palettes, Town Map tiles, callback code all byte-equal).
- Offline: FireRed new games in 1.0 and Rev 1 give identical pack output on every page (only the random trainer ID differs);
  LeafGreen Rev 1 is ready on every page with no script errors (it used to stay on the waiting screen).

## ROM icons (2026-12-07)
- Item icons: 24x24 LZ77 tiles+palette table at 0x3D4304, 376 entries (`pokemon-mockups/rom-icons.py`, finder `find-item-table.py`), index = item id; written to assets/items/<id>.png. Unused slots (the "?" picture) skipped. Not device-tested.
- Badges: Kanto badge tiles 0x3CD658 (colours tinted by hand, ROM palette not located).

## Background (2026-12-07)
All pages share the base `.page` stripe background; the per-page overrides for map, party, detail and battle were removed from style.css.
