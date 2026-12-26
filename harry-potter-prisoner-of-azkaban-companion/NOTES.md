# Harry Potter and the Prisoner of Azkaban companion: notes

v0.1.0, built 2026-12-07. ROM BHTE (USA / Europe, 8 languages). Not device-tested, not released.

## Pages
Status/Equip (gear picker with before -> after stats, field spell, objective behind HINT), Items (use potion),
Folio Universitas (cards, detail + combo), Folio Bruti (weakness bars), Settings, Waiting.
Left out: Save Game, Connectivity, Help.
Differs from the mockup: one "Card & Combo" button (mockup had two), full item / gear names instead of short ones.

## RAM (IWRAM, live)
| Address | What |
|---|---|
| 0x030024F4 + 0x48*m | party (Harry, Hermione, Ron): +0 SP, +2 MP, +4 exp to next, +6 level-1, +7 spell level, +0x1C max SP, +0x1E max MP, +0x22 255-agility, +0x26 100-def, +0x27 100-mdef |
| 0x03003834 + 6*m | worn: belt, accessory, gloves, boots, hat, robe (0xFF none) |
| 0x030037B0 + id | bag counts (worn items not counted) |
| 0x03003180 | Sickles u32 |
| 0x03003190 + i | Folio Bruti (68): 0 unknown, 1 seen, 3 scanned |
| 0x030031D8 + 10*cat + i | cards owned (51) |
| 0x030027B9 | objective: string 2340 + value |
| 0x0300338C..8E | actors in party; actor 0,3,4,5 Harry, 1,6 Hermione, 2,7 Ron |
| 0x0300338F | field spell, index into the ROM table below |
| 0x030033C0 / C4 / C8 | text data, offsets, Huffman tree (current language) |

Ready = Harry's max SP in 1..999, SP <= max, MP <= max, level <= 99, text pointer in ROM.

## ROM
- Items 0x08060EE4, 79 x 52 bytes: +0 name id, +4 palette, +8 tiles, +12 header, +24 category, +28 wearer mask
  (1 Harry, 4 Hermione, 2 Ron), +36 def / potion type, +40 agi / potion amount, +48 magic def.
- Def = sum floor(def/2); MDef = sum mdef; Agi = (255 - level row byte 6) + sum agi.
- Level rows (12 bytes): Harry 0x0804FE50, Hermione 0x080507B0, Ron 0x08050300.
- Creature art 0x0804E6B4 (32 bytes), stats 0x0804F410 (24 bytes; effectiveness +10,+12,+11,100,+13,100,+15,+14).
- Field spells 0x08060BAC (9 x 8: spell, member, needed spell level). HUD icons 0x08060B2C (16 bytes per spell).
- Strings: cards 1042+, bios 1093+, combos 1144+ / 1160+, spells 1176+, creatures 1186+ / 1254+, party 2284+,
  objectives 2340+. Font codes above 0x7F are the game's own, not Latin-1 (GLYPH in main.lua).
- Graphics wrappers: 0x30 = RLE behind a second header, 0x70 = the game's LZ + RLE.

## Writes (behind GAME CHANGES)
| Action | Writes | Checked on the game's screen (scratch copy) |
|---|---|---|
| use potion | SP or MP + amount (cap max), bag - 1 | SP 100 -> 120 on Status, Wiggenweld x20 in Items |
| equip / remove | slot byte, bag counts, +0x22 / +0x26 / +0x27 | Fireball gloves: Def 69, Agi 51, M.Def 40; remove arrows 62 / 48 / 40 |
| field spell | 0x0300338F | wrote 1 (Lumos); R then moved to Diffindo. HUD redraws only after the next switch |

The potion check replayed the pack's two writes; a live tap in the app is not tested. Writes during a magical
encounter are not tested (the encounter state was not looked at).

## Checks (headless)
- New game, no .sav (art/harness/newgame.steps): waiting on language / title, ready on the field (Lv 1, SP 30).
- Late save: Lv 28, Exp 5,227, Def 71 / Agi 52 / MDef 40, cards 39/51, creatures 28/68, as the game shows.
- Party: writing Hermione / Ron into the actor slots made the game's picker show them.
- Unwearable gear is hidden (the game lists it in orange and A does nothing, e.g. Potions Gloves for Harry).
- Alerts (stubbed memory): new card, scan, level up, dismiss, 40-tick timeout, silent on bulk change and when off.
- Writes refused: message in the header, nothing written.
- Cost per tick at most ~375k of 1M (while the pips unpack), ~170k after.
- French: status, items, cards, creatures rendered from a French new game, accents correct, nothing overflows.
  Other languages: character codes collected (all in the font), pages not rendered. Pack labels stay English.
- Item icons are cropped with gfx.sprite (falls back to gfx.decode); previews draw gfx calls with gfxmock.py, so the
  app's own gfx path has not run yet.

## Art
- Items and creatures come from the player's ROM.
- Heroes, card faces and the Crabbe / Draco / Goyle / Lupin creature entries are original emblems (no portraits).
- Folio Bruti spell marks and card pips also come from the ROM, through a third packer (a pucrunch variant the game
  runs from IWRAM, code in ROM around 0x08000720, entry copied to 0x03002ACC). Header: table size n, first escape,
  extra offset bits, escape bits; n bytes of run table; then a 32-bit-word bitstream. `puDecoder` in main.lua.
  - marks: block 0x08DEEDD4 (416 B), 8x8 tiles at +0xA0, palettes 0x08DEE71E + 32*bank, banks 8,8,5,7,9,5,7,9
  - pips: block 0x08DEF5F4 (16032 B), lit tile +0x3D60 (palette 0x08DEF062), unlit +0x1020 (palette 0x08DEF042,
    only colours 13 / 14; the rest is panel). Unpacked a slice a tick: pips appear ~3 s after the pack starts.
  - checked: the first folio block unpacks byte for byte to what the game puts in VRAM; the pip tile matches VRAM.
  - assets/img/pip-*.png and sp1..8.png are only stand-ins until unpacked.
- Creature 53 shows "?" (not in the game).

## Build / preview
    python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py .
    art/preview.sh ROM FIELD_DUMP OUT_DIR     # renders + overview/<pack-id>-overview.png
