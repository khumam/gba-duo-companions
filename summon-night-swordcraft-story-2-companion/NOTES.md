# Summon Night: Swordcraft Story 2 companion — notes

v0.1.0, built 2026-12-07. **USA (BSKE) only. Not device-tested.** Not yet in `companions.json` / README.
Separate from the community SS1 pack (`summon-night-swordcraft-companion`, author Ress).

## Release

Weapon pictures pass byte strings to `gfx.decode` (app 1.0.5+; `pcall` fallback shows no picture):
set `recommendedAppVersion` (or `minAppVersion`) to 1.0.5.

## Pages

STATUS, EQUIP, SUPPORT, ITEM, WEAPON, more (bestiary / techniques / quest items), settings.
Write: ITEM → USE on an HP recovery item (behind GAME CHANGES). Alerts: level up, new weapon,
new item (quest items too), low HP, low DUR; tap opens the page.

## Build and check

Run from this folder:

    /usr/bin/python3 art/layout.py && python3 ../skill/tools/packkit/css.py .
    art/preview.sh ROM DUMP OUTDIR [pages...]

`art/layout.py` writes layout.json, art/style.src.css and assets/img. `assets/_preview/` holds
gfx mocks: leave it out of the release zip, with `art/`, `preview-data.json` and this file.
Game menu references: `art/ref/`. New game steps: `art/harness/newgame.steps` (Edgar),
`newgame-aera.steps` (Aera).

## Saves used

The first save supplied (`.13395.sav` / `.srm` / `.sps`) holds only zeros. Two good ones arrived later, both raw
8 KB EEPROM dumps despite their extensions (copy and rename to `.sav` to load):

- `ROMs/summon-night-swordcraft-story-2.13366.sps`: Aera Lv 91, Subterranean Bay Area 2 (partner Dinah)
- `ROMs/summon-night-swordcraft-story-2.18083.gsv`: Felix Lv 99, Workshop (partner Efreet)

Addresses were first found from a new game with written RAM, then re-checked against the game's screens on both
saves. That re-check found two bugs, now fixed: support slots read as item ids only, and negative AGL shown as 65492.

## RAM

Player block P = `0x02001000` (pointer at `0x03006894`). The save covers `0x02000000..+0x800`,
`P..+0x578` and `0x02001800..+0x964`.

| Offset | What | How checked |
|---|---|---|
| +0x00 | hero: 0 Edgar, 1 Aera | character select |
| +0x01 | level u8 | write → menu |
| +0x02 | rank u8 (names at ROM `0x084F324C`) | write 3 → "Famous"; 0, 1 (Amateur), 3 and 6 (Legend) seen |
| +0x04 | name, Shift-JIS fullwidth | dump |
| +0x1E / +0x20 | max HP / HP u16 | write → menu |
| +0x22 / +0x2C / +0x36 | ATK / DEF / AGL s16×5, order slot1, slot2, slot3, hand (cached by the game, never written) | Status screen |
| +0x40..0x42 | equipped weapon slot index, 0xFF none | Equipment screen |
| +0x43 | accessory item id, 0xFF none | Status screen |
| +0x4C / +0x50 | EXP / NEXT u32 | EXP write → screen |
| +0x54 / +0x56 / +0x70 | partner id (0xFF none) / name / MAG u16 | Support screen |
| +0x7C | support slots u8×4: bit 7 set = spell, low bits index the magic record at +0x80; else item id (shown if count > 0) | Support screen, both saves |
| +0x80+4i | magic ×16: [0] id, [2] cur, [3] max; empty when max 0 | Magic screen |
| +0xC0+24i | weapon slots ×35: +1 id (≥200 empty), +2 DUR, +3 max, +5 TEC, +0xC ATK, +0xE DEF, +0x10 AGL (s16; Ribbon Saber AGL -44) | Weapon screen |
| +0x408 | weapon order list u8×35 | |
| +0x42B+id | item count u8 | Item screen |
| +0x4FA | technique bits, bit n = weapon id n | Techniques screen |
| +0x514 | bestiary bits, bit n = entry n+1 | Bestiary screen |
| +0x524 | money u32 | write → menu |
| +0x528 | place name, Shift-JIS | menu footer |

## Battle

A battle keeps its own HP and writes it to +0x20 when it ends (seen: battle 3964 while +0x20 stayed 3980; writing
+0x20 mid-battle changed nothing on screen; after the win +0x20 became 3961). So `u32 [0x03002D04]` gates USE: it
holds `0x08003A29` in field, menus, dialogue and new game, and `0x03002DB1` during two separate random battles.
Any other value disables USE (fail closed). While in battle the pack's HP is the value from before the fight, and
low HP / DUR alerts only fire after it.

All-zero magic records turn the game's own Magic screen black, so test states need valid records.

Gate ("playing"): level 1..99, 0 < max HP ≤ 9999, HP ≤ max, name and place start with byte `0x82`.

## ROM

| Table | Address / stride | Fields |
|---|---|---|
| items (200) | `0x084E0B28` / 0x84 | +0 name, +0x23 icon, +0x28 price, +0x30 HP, +0x32 DUR, +0x3A desc; ids 0-49 recover, 50-99 material, 100-149 equipment, 150-199 quest |
| weapons (200) | `0x084E7248` / 0x84 | +0x22 type (Sword, Axe, Spear, Knuckle, Drill; 40 each), +0x2A ATK, +0x2C DEF, +0x2E AGL, +0x30 DUR, +0x38 desc |
| magic (40) | `0x084EDF98` / 0x70 | +0 name, +0x22 icon, +0x26 desc |
| monsters (123) | `0x084F4984` / 0xB8 | +0x22 Lv, +0x24 HP, +0x26 ATK, +0x28 DEF, +0x2A AGL |
| icons 16×16 4bpp | `0x0894980C` + i×0x80 | palette `0x0894CA8C` + 32 × u8[`0x084F091C` + i]; icons 0..4 are the weapon types |
| cursor | `0x089A332C`, palette `0x089A376C` | |
| weapon pictures | from `0x089A5C7C`, index = weapon id | BIOS RLE "CG4 " blocks; 64×64 tiles at +0x30, palettes at +0x830 (first used) |

Code: setvar `0x080268B4`, getvar `0x08026908`, item count `0x080734B4`, weapon id of slot `0x0807330C`.

## Verified

- **Write:** `useItem(1)` offline produced HP = 254 and Kicker Potion count 2 → 1; the same bytes
  replayed in the harness showed HP 254/254 and x1 on the game's screen. Full HP, no stock and
  non-HP items write nothing.
- **New game, no save:** waiting at boot, title, menu, character select, name entry and intro;
  pages open at the first dialogue and on the field. Checked with Edgar and Aera.
- **Real saves:** status, equip, support, magic, item, weapon, bestiary count and technique counts match the
  game's screens on both. `useItem` writes replayed after a battle: HP 3961 → 3980, Kicker Potion 99 → 98 on screen.
- **Alerts** and `openAlert` / OPEN / `openSupport`: offline only.
- **Render:** all pages and empty states, no preview warnings.
  `../overview/summon-night-swordcraft-story-2-companion-overview.png`.
- **Budget** (`run.lua --ticks`): heaviest first tick ~133k instructions (item page, full late-game bag); all 200 weapon pictures
  decode, the worst ~97k (limit 1M).

## Differences from the approved mockup

- STATUS shows "weapons n / 35" instead of the MAP tool line (map tool value not found).
- SUPPORT's slot window is titled EQUIPMENT, as in the game (it holds spells and items).
- EQUIP's bottom slot is the accessory (+0x43), not "Hand".
- Weapon pictures use the ROM's first palette; the mockup's blue tint came from test data.
- The third list on the more page is titled QUEST.

## Not done / unverified

- Not run on a device.
- Battle gate checked on random battles in one dungeon; boss and story battles not reached. The fade into a battle
  (about a second) still reads as field.
- Forge, shop and other special screens not checked against the battle pointer: if one changes it, USE shows
  "IN BATTLE" there (harmless, but wrong).
- DUR restore items cannot be used from the pack; equipment is read-only.
- Weapon element palettes ignored.
- Rank names Pro, Master and Hero not seen on screen.
- Map tool (the game's MAP icon) not found, so STATUS shows the weapon count instead.
- No EU / JP support.
