# Sword of Mana pack (work in progress, started 2026-12-02)

ROMs: ../ROMs/Sword of Mana (USA, Australia).gba (AVSE), (Europe).gba (AVSP). Save: ../ROMs/sword-of-mana.12667.sav
(late save: hero "Fenix" Lv99 Ninja Master, 99999 Lucre; 64 KB, slot dir "S1" header).

## Harness recipe
art/som.base = title -> Continue -> slot -> Yes, ends in the Mana Temple field. art/som_run.sh STEPS... wraps play.py (copy ROM to /tmp/h/som.gba first).
Ring menu: `st` opens, `r` rotates: Items, Weapons, Accessories, Magic Rope, Spirits, Popoi's Notebook (world map), Status.
Status (q6) shows Lv/Class, HP/MP, Next EXP, POW DEF INT MND AGL, Lucre, 9 weapon levels, 8 spirit levels, L/R switches character.
zsh does not split $vars: run loops via bash -c.

## Earlier RAM research (superseded by the live mapping below)
- Strings are u16 with the char byte at ODD addresses (00 cc 00 cc ...), terminator ff. Hero name 0x0202102C, partner 0x02021038 (text "Fay" = 33 41 59, so a=0x41).
- 0x02021B6C / 0x02021BC0: load-screen slot summaries copied from SRAM (not live).
- 0x0202105C: counter (play time?), 0x02021064 u16 158 (= POW?) -- to verify.

## Save / RAM map (US), findings 2026-12-02
- SRAM: slot directory 0x0000-0x0FFF; slot data 0x4000 (2 slots x 2 banks of 0x2000: 0x4000, 0x6000, 0x8000, 0xA000), 0x1000 bytes used each.
- The slot is copied byte for byte into RAM: RAM = 0x02020BFC + (sav_off - 0x4000). So everything in the save is readable live at 0x02020BFC+.
- Slot offsets: 0x124 block (RAM 0x02020D20; also a working copy at 0x02003080): +0x18 u16[16] all 99 (levels?), +0x3A u16[6]
  (61,57,74,54,47,26), +0x58 u16[4] = 99. Names at +0x430 (hero) and +0x43C (partner), u16 chars at odd offsets, ff end.
  +0x330..0x42F: u16[128] default 0x3E8 with real values scattered (item table? unknown). +0x460: counters, u16 9E,A3.
- Live HP/MP u16 at 0x02002E02 + 0x2C*n: HP, maxHP, MP, maxMP (hero 543/543, 295/295; partner 340/340, 454/454).
- Writing bytes 0x02002E0A..E2B did NOT change the Status screen: weapon/spirit levels and POW/DEF/INT/MND/AGL are not there.
- Load-screen slot summaries at 0x02021B6C / 0x02021BC0 are not live.
- This initial pass had yet to identify the packed weapon levels, spirit levels, Lv, Next EXP, and derived stats.
- Status page layout (art/ref/q6.png) to copy: name plate + L/R, class plate, Lv, HP, MP, Next EXP, 5 stat plates, Lucre, 9 weapon rows, 8 spirit rows.

## Verified live mapping (AVSE Rev 0, CRC32 7F1EAC75)

- Main character index is bits 13–17 at `0x02020D24`. The two character blocks are at `0x020203F0 + 0x58 × index`. The name is at `0x0202102C + 0x10 × index` as 16-bit glyph codes. The active class ID is bits 3–9 of `0x02020D34`.
- The character block packs current HP at +0x08 bits 0–9, max HP at +0x1C bits 1–10, current MP at +0x0A bits 4–13, and max MP at +0x08 bits 10–19. The transient values at `0x02002E02` can lag behind a recovery item. The pack reads the same packed vitals as Status.
- Level is the low 7 bits of +0x02. Next EXP uses the game's cumulative threshold, the level adjustment at +0x04, and the 32-bit total at +0x50. The five attributes use the game's packed base and bonus fields and saturate at 255. See `main.lua` for the bit positions.
- Lucre is the low 17 bits of `0x02020D20`. The nine weapon levels and eight spirit levels are 7-bit fields in the character block. Spirit counts use nibbles at `0x02020D24` and `0x02020D28–0x02020D2A`, gated by the character's spirit flags. Recovery quantities are six consecutive halfwords from `0x02020D5A`.
- Verified against the original Status screen and a scratch run with distinct weapon and spirit levels, a level-3 EXP check, and altered HP/MP. On a copy of the save, using Chocolump raised HP from 256 to 336 and reduced the quantity from 61 to 60. A new level-1 character read correctly, and cold boot showed the waiting state.

## Europe Rev 0 (AVSP, CRC32 88E64A8A)

- The verified Europe ROM shifts the main party and actor blocks by 0x10. The gameplay bit layouts match USA/Australia Rev 0. Names are one-byte glyph codes starting at `0x0202103C`, with an 8-byte stride.
- The portrait, sprite and palette addresses differ. The script selects a region-specific table by game code and validates the exact matching checksum.
- Verified live level, HP, MP, Next EXP, stats and inventory values on a new character in the Europe ROM. All 24 decoded graphics were compared pixel-for-pixel with the USA/Australia version. The Europe render passed without warnings.

## Popoi’s Notebook world map

- The map is a 28 × 16 tile crop of a 32 × 32 tilemap. It uses the original LZ77 tiles, terrain palette, and per-revision ROM tables. The Notebook selects one of 19 terrain variants by scanning its story flags in priority order.
- The 32 landmark definitions supply their sprite type and world coordinates. A separate list of story flags determines which landmarks appear. The three landmark sprites and the player marker use the original OBJ palette.
- The Notebook’s room-name offset table is at `0x08D50C18` for AVSE or `0x08D88640` for AVSP. AVSE strings use two-byte big-endian glyphs, and AVSP strings use single-byte glyphs. The map heading falls back to Popoi’s Notebook when the room has no valid map position or decoded label.
- The current room is the upper 14 bits of `0x020003B4` (AVSE) or `0x020003C4` (AVSP). The ROM room table gives a world position, with one entry per room. Values outside the visible 28 × 16 grid hide the marker.
- Checked a Mana Temple save on USA/Australia and a new character on Europe. The late save renders variant 17 and 30 landmarks, with the marker at map pixel (56, 8). The Europe snapshot renders variant 0 and places the marker at (112, 16).

## Wide, Ambient, and interactions

- The field renderer hydrates two or three 4bpp 8 × 8 tile grids at `0x02014A00 + 12` (AVSE) or `0x02014A10 + 12` (AVSP). Layer records are 0x2A80 bytes apart and grid rows are 90 cells wide. The record carries the room dimensions, shadow camera and VRAM screenblock pointer. The script unwraps each BG scroll register against the shadow camera, sorts the layers by hardware priority, carries the room’s alpha settings into its margins, and clamps Wide/XL to the room.
- Wide uses GBADuo’s direct-tile layer support (`game.wideTileGrid`). Older app builds report Wide View as N/A. Color Ambient supplies a mild, warm grade during supported gameplay scenes. Wide retains the field and its margins during dialogue. Its seam check masks the dialogue layer's opaque pixels, and Ambient retains its field grade. Full-screen menus still use the regular view.
- Map zoom uses the native zoomable box, keeping the land and the markers on the same transform.
- Use restores 80 HP for Chocolump, full HP for Honey Elixir, or 80 MP for Magic Walnut to the active character, clamped to the maximum. It consumes one item with permission in a live field and preserves adjacent packed bits. The three condition or revival items are used through the game's own menu.

- Wide uses the current room header pointer at field base + 0x7F8C. The camera's reference layer is in byte 0x0B (high two bits), and x, y, width, and height are bytes 0x0C–0x0F in tile units. Mana Temple 1F clamps to x = 8–312 even though the graphics grid is 480 px wide.

## Weapons, Armour, and owned recovery items

- The top-screen references were captured from the Fenix save under Status → Weapons List and Status → Armor List, and from the Recovery Items ring. See `art/ref/harness/weapons-list.png`, `armour-list.png`, and `items-owned.png`.
- Weapon slots are eight-byte records at `0x02020A80` (AVSE) or `0x02020A90` (AVSP). The item ID selects a ROM record and a localized name. The owner is in the sixth byte. The four equipped armour indices and accessory ID are packed into the active actor at offsets `0x17–0x1C`. Armour records start 0x600 bytes after the weapon slots.
- Physical and elemental totals combine the base ROM stats with packed tempering bonuses. Remaining tempers subtract the record's temper count from the ROM limit. Accessories use their five attribute bonuses.
- Recovery rows use the same live counts as the Use action. When a selected stack reaches zero, the next available entry is selected, with an empty state when all six stacks are gone.
- Checked the late-save weapon and armour stats against the game screens, a Bronze Sword with modified elemental power in the US harness, and the starter inventory plus empty recovery bag in the Europe RAM snapshot.

## Pane weights and waiting copy (ui-principle 7c, 2026-12-06)

Waiting subtitle is now "GBA Duo companion pack" (art/design.py and layout.json). The Status hero | ledger pair went from
1.17 : 1 to 1.3 : 1 (`.hero`, with `.level-ledger` padding 10px 5px, gap 4px so "Salamander" still fits next to its count).
Weapons, Armour, Spirits and Items already use list 41% : detail 59%. Rendered with the real engine from a USA ROM dump
(Status, Weapons, Spirits, Items); Armour, Map and Settings were not rendered after the change.

## Redesign 2026-12-06 (art/mockup-v2.png, applied)
- Nav is 5 tabs + gear: Status, Arms, Spirits, Items, Map. Armour has no tab: Arms and Armour pages share a Weapons | Armour segment row (the Arms tab stays lit on both). The old layout/CSS/generator are art/layout.base.json, art/design.base.py, art/style.base.css.
- Status is a bento: portrait + big Lv + HP/MP bars, attribute column, 5x2 weapon icon grid and 4x2 spirit grid (no text labels), NEXT EXP / LUCRE strip. The header shows the hero's name. Spirits page has the detail first (292) and the list second (196). Items detail adds the active character's HP / MP and a solid brass Use button.
- Lua untouched: same snapshot fields and addresses. Build: `python3 art/design.py && python3 ../skill/tools/packkit/css.py .`; overview: `python3 art/render.py` (needs /tmp/h/som.gba + /tmp/h/som/field.bin from `art/som_run.sh dump:field`).
- Not built from the mockup: partner (Fay) pager and Party HP window (snapshot only has the active character), Accessory segment (accessories live in the Armour list), OPEN button. Not device-tested.
