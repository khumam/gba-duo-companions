# Mario & Luigi: Superstar Saga companion: build notes

v0.3.0, US (`A88E`, CRC32 F87EA3C3) and Europe (`A88P`, CRC32 170CC574). Needs app 1.0.5. Not yet tried on a device.

## The look

The game's own Select menu, drawn from the player's ROM at run time: the open suitcase, the two passports, Bros. Info's
notebook and round portrait window, the Items panel with the brothers' strip, the menu's number sprites, item icons,
cursor and font. Nothing of the game's art ships with the pack (`assets/_preview` is only for the offline preview).

240 x 216 game pixels on a 248 x 216 canvas (the game screen is 240 x 160; the extra 56 rows hold the tab bar and, on the
list pages, two more rows). 1 game px = 2.168 css px.

| Page | What | Taps |
|---|---|---|
| Menu | the two passports, coins, play time | a passport -> Bros. Info; the toad head -> Items; the other icons -> Bros. Info |
| Bros. | level, HP, BP, POW, DEF, SPEED, STACHE, EXP, NEXT, pants / badge / accessory | a piece of gear -> its description; the portrait -> the other brother |
| Items | items and beans, 8 rows, arrows to scroll, description bar | a row picks it; a brother's card uses it on them; the two pouches switch items / beans |
| Battle | live foes (HP; LV / DEF / SPEED in the bar), live brothers; opens by itself when a fight starts | a foe; a brother's card -> Bros. |
| Setup | Game Changes on / off | the row asks the app again |

## Files

`art.lua` (decompressor, palettes, sprites, tilemaps, text), `screens.lua` (where everything goes, per page), `main.lua`
(game data and actions), `art/layout.py` -> `layout.json`, `style.css` by hand. Sprite positions come from the game's
own OAM.

## ROM formats

**AlphaDream's compression** (read from the game's routine; `art.lua` `unpackBlock`). Header: `2 + (byte0 >> 6)` bytes,
holding the unpacked size. Then, per control byte `c`:

| `c` | What |
|---|---|
| `>= 0x80` | `len = (c & 31) + 1`; kind `c & 0x60`: `00` literals, `20` literals with a zero before each, `40` one byte repeated `len + 1` times, `60` zeros (`0xFF`: the next byte + 32 of them) |
| `< 0x80` | a match with the next byte `d`: distance `0x400 - ((c & 3) << 8 \| d)`, length `2 + (c >> 2)`; `7F FF` ends the stream |

| Block (US; Europe's is +0x19D0) | Address | What |
|---|---|---|
| ui | `0x08A57A88` | number sprites, labels, icons, coin tin, pouches |
| portraits, cursor, stache, frame | `0x08A6373C`, `0x08A62D00`, `0x08A59C08`, `0x08A6323C` | Bros. Info's portraits and small sprites |
| char1, char2 | `0x08A5BED8`, `0x08A5D80C` | window tiles (char1's first 0x3800 bytes, then char2) |
| case, passports, strip, list, infoM, infoL, notes, notesL | `0x08A5E0B0` ... `0x08A5F2F8` | tilemaps, 32 entries a row |

Palettes: BG banks 0-6 `0x08A5DCF0`, 7-11 `0x088CA6C8`, 14 (text) `0x08A5DEB0`, 15 `0x083B8F24`; OBJ banks in
`art.lua` `objPalette`. Font: widths (a nibble per character) `0x0851E120` / EU `0x0851FAF0`, glyphs
`0x0851E1A0` / EU `0x0851FB70` (24 bytes each from ASCII 0, 8 x 12, an opacity and a shadow plane per four rows). A
glyph's outline reaches one pixel past its advance.

The portrait window is a circle, centre (40, 47), radius 29 (the game moves WIN0 every scanline); `art.lua` clears the
sprite pixels outside it.

## RAM and names

| What | Address (US) | Notes |
|---|---|---|
| Mario stat block | EWRAM `0x02004840` (Luigi `+0x3C`) | `+0x1C` EXP (u32, low 24 bits), `+0x26` HP, `+0x2A` max HP, `+0x2C` BP, `+0x30` max BP, `+0x34` POW, `+0x38` SPEED, `+0x3C` DEF, `+0x40` STACHE. A mirror at `0x02001E90` is not what the menu reads; writing the header (`+0x00..0x1A`) of the live copy crashes the game. |
| Gear worn | stat block `+0x49` badge, `+0x4A` pants, `+0x4B` accessory | `0xFF` = nothing. The game's id is not the name table's row: `main.lua` `GEAR` maps it. |
| Gear names / descriptions | pants `0x083BDBB4`, badge `0x083BCDF4`, accessory `0x083BEA14` (EU +0x1994) | 8 bytes an entry: name pointer, description pointer |
| Level / NEXT | ROM `0x083BAEB2` (Mario, entry 0 = level 2), `0x083BB34A` (Luigi, entry 0 = level 1) | 12-byte entries, EXP first; read byte by byte (the address is not 4-aligned) |
| Coins | `0x020048E0` (u16) | |
| Play time | IWRAM `0x03000370`, frames | |
| Items | `0x020048E2`, a quantity byte each in the menu's order | shown when 1-99 |
| Beans | `0x02004902`, four bytes | |
| Item / bean names | pointer tables `0x083BB7F4`, `0x083BCCD4` | name, description; EU +0x1994 |

## Battle (A88E and A88P)

IWRAM `0x03000FDC` holds the low 16 bits of the live battler array address in EWRAM. It reads zero in the field.
The screen registers may change during combat, so the pack uses this address to follow the encounter.
The array has eight records of 0x130 bytes, with foes in slots 0–5, Mario in 6, and Luigi in 7.

| Offset | What |
|---|---|
| +0xEC | Enemy type ID (u16) |
| +0xF4 / +0xF5 | Slot index / level (u8 each) |
| +0xF6 / +0xF8 | Current / max HP (u16, the raw counter can include 5000 for scripted bosses) |
| +0xFC / +0xFE | Current / max BP for the brothers |
| +0x102 / +0x108 | POW / STACHE for the brothers |
| +0x104 / +0x106 | Live DEF / SPD (u16, including enemies with SPD above 255) |

Names use the English pointer chain from the 44-byte enemy table records at `0x08500A9C` (US)
and `0x0850246C` (EU). All 189 IDs resolve, including the literal `????` entries. Enemy attack power
varies by move, so the detail panel shows the enemy's level.
Checked Cackletta, Piranha Bean, Fawful, and Bowletta with local US battle snapshots and Bowletta in EU.
The transition and solo-brother cases were also exercised by replaying those RAM snapshots.

References: [MUGG's battle viewer](https://tasvideos.org/HomePages/MUGG/MLSSLuaScript) and
[jdaster64's battle struct findings](https://tasvideos.org/Forum/Topics/17444?CurrentPage=17&Highlight=387946&PageSize=25&Sort=CreateTimestamp).

## Checked (2026-12-13, offline)

- Every page rendered with the app's engine and compared with the game's screens (USA); EU reads the same values.
- Using items: the writes replayed in the game, whose own menu then showed the new HP and counts.
- New game without a save: waiting at the title, ready from Mario's house on.
- Cost per tick with the app's gfx charges: at most about 500k of the 1M budget; load about 1.4M of 5M.
  (`skills/tools/packkit/run.lua` reloads a module at every `pack.require` and leaves out the gfx charges, so its
  `--ticks` numbers are not the app's.)
- Battle page: with a hand-made battle record in a RAM dump (names from the ROM), not a real fight after this redesign.

## Not done

- Device test.
- Boots, hammer and hand powers under the gear, Key Items and the Beanbean Map are not mirrored (flags not found).
- Blends are read from the item array; the count of a freshly mixed one is unverified, and they have no icon.
- Gear is read only.

## Build and preview

    python3 art/layout.py
    cd mario-luigi-superstar-saga-companion
    lua ../skills/tools/packkit/run.lua ROM DUMP --preview preview-data.json --states states.json
    python3 -I ../skills/tools/packkit/gfxmock.py ROM preview-data.json
    ../skills/preview-pack.sh . --data $PWD/preview-data.json --pages pass,info,items,battle,settings --no-tall

RAM dumps: `art/harness/base.steps` (with a save) and `newgame.steps` (without), run with `tools/harness/play.py`.
Zip for release: manifest.json layout.json style.css main.lua art.lua screens.lua.
