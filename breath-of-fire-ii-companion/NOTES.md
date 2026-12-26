# Breath of Fire II companion (0.1.0, USA + Europe)

**Status 2026-12-07: reads and writes live data on both regions, previews rendered from real RAM dumps. Not run on a device
since these changes; not in `companions.json` / README. No Wide view: it would need an app change (see "Wide view").**

## ROM / save
| What | Where |
|---|---|
| USA ROM | `ROMs/Breath of Fire II (USA).gba`, game code `AB2E` (header 0xAC) |
| EU ROM | `ROMs/Breath of Fire II (Europe).gba`, game code `AB2P`. Same RAM; every ROM address the pack uses is **+0x100** (`SHIFT` in main.lua). Booted with the USA save and from a new game |
| Save | `ROMs/Breath of Fire II (USA).sav` — Continue starts at a Dragon God shrine dialog, party Ryu / Nina / Katt / Bleu, all Lv 99 (a late/test save, useful only for finding addresses) |
| BoF1 pack | `breath-of-fire-companion` (code `ABFE`, blue/purple dark theme) already exists; not touched. BoF2 does **not** copy its look: BoF2's own menu is a light flat blue with white text |

## How the game's menu was captured (`art/harness`, `art/ref`)
1. `art/harness/base.steps` (Continue → field, closes the shrine dialog with B), harness built with `skill/tools/harness/build.sh`.
2. **SELECT opens the field menu** (A only talks to whoever is in front). `art/harness/menu.steps` = `w60 sel w60`.
3. Menu order: ITEM SPEL EQIP STAT FORM OPTN SAVE EXIT. Shots in `art/ref/`: `menu`, `item-use`, `item-discard`, `spell-who`, `spell-list`, `equip-who`, `equip-list`, `equip-slots`, `stat-who`, `stat-1`, `stat-2`, `form-switch`, `form-mode`, `options` (3x PNGs of the game screen).
4. **Map: no map screen found.** Tried START, L, R on the field and the menu: nothing. The field menu has no map entry. A map page is therefore **not in the mockup**; it needs the world map found in the ROM/RAM first (not captured, not investigated).
5. `art/ref/` shots come from the Lv 99 save; spells/items shown there are late-game, so the preview data does not copy their names except the generic ones (Cure 1/2, Antini, Smoke, T.Puppy).

## Design (taken from `art/ref`)
- Windows (game: flat blue `#3486c9 → #4d91c4`, deepened in the pack for contrast), thin white rule `#f5f2f6`, dark ring; white text; selection band `#c684c6` (sampled from ITEM/USE and TimeWarp rows); spells that can't be cast `#c6a55a`; GUTS droplets `#00e7ff` / `#086be7` (drawn in `assets/ui/drop*.png`, original art); black label chips (HP, AP, EXP, LV) in Silkscreen Bold; text Jersey 10.
- (Mockup notes; see "What each page does" for the current behaviour.)
- Pages follow the menu's commands, 5 icon-only tabs (no labels) + gear: **PARTY** (the menu's portrait list; tap a member → STATUS), **STATUS** (the stat sheet `stat-2`: strip, stats | derived pair, six gear slots; tap a slot → candidates with OFF/DEF delta, i.e. EQIP lives here), **ITEMS** (list 5 : detail 3, USE ON a member), **SPELLS** (member strip with AP, list 3 : detail 2, tan = can't cast now, `?????????` = not learned), **FORM** (order list 5 : mode 4 + tip, tap two to swap), gear = **GAME CHANGES** (memory-write).
- No spoilers: unlearned spells are `?????????`; no boss / shaman / town names in the mockup.
- One-job pages, bento windows of different footprints, every row a button with `:pressed` (pink band), alert banner for live events (`party-alert` tile).
- Open tab = full-colour icon + pink underline (nothing moves); idle icons 50%.

## What each page does
- PARTY: HP / AP / level, zenny; tap a member -> STATUS.
- STATUS: stat sheet; tap a gear slot -> its name and ROM description. **Gear is read only.**
- ITEMS: bag merged per item, ROM description; USE on Herb / HelpBL / Extract only (the chip says USE IN GAME for the rest,
  IN BATTLE during a fight; targets greyed when they can't take it).
- SPELLS: list per member with ROM AP cost ("ALL" for the dragon forms 48..54; 55 G.Drgn and 79 Anfini show 0, as in the game), tan = not enough AP, description on tap.
  Nothing is cast from the pack. The game greys spells by where you are (Exit only in dungeons, battle spells only in
  battle); the pack's tan means only "not enough AP". The prologue children have no list ("No spells yet.").
- FORM: tap a mode to set the formation; tap two members to swap them.
- Alerts (level up, knocked out) are tracked per character id, so an order swap raises none (checked on dumps from
  before and after a swap in the game's menu, with different levels).
- Art: portraits (9 characters + young Ryu 9 and young Bow 10) and icons are drawn from the player's ROM. `assets/_preview/` is preview only (gfxmock output and
  the first mockup's screenshot crops): leave it out of the release zip with `art/`, `preview-data.json` and this file.

## Wide view and Ambient
- Manifest `formatVersion` 4, `gameScript: game.lua`; OPTN has COLOR and GAME CHANGES.
- **COLOR:** one fixed gentle grade (`ambient.lua`). Not tried on a device or in the emulator.
- **No Wide view** (pill and `wide()` removed 2026-12-07 at the user's request). Looked into 2026-12-07 (one
  dungeon room, USA); **a pack alone cannot do it with app 1.0.6**:
  - Field map = BG2 (bottom) + BG0 (top), 4bpp, char base `0x06004000`, 64x32 screenblock rings, shared scroll; BG1/BG3 empty.
  - The ring holds correct map beyond the screen, but it wraps and is two 32-wide screenblocks. `tileSize = 8` layers need
    one linear grid without wrap, and 3 layers can't cover 2 backgrounds x 2 blocks.
  - EWRAM `0x02000018` / `0x0200081E` mirror BG2's two screenblocks (same limits). No whole-map tile buffer in GBA format found.
  - Metatile quads are in ROM (around `0x08257000`) in SNES entry format (hflip 0x4000, vflip 0x8000, palette bits 10-12,
    priority 0x2000); the app reads GBA entries only. The map's metatile id grid and the camera were not found.
  - Needs an app change (read SNES-format entries, then find the id grid; or a wrapping screenblock layer that shows the
    ring, at most 512x256).

## Writes (all behind GAME CHANGES, all refused during a battle)
| Tap | Writes | Checked in the game |
|---|---|---|
| USE Herb / HelpBL / Extract | record +4 HP (+40 / +100 / max); one from the last stack; at 0 the slot is id 0, qty 0 (no gap closing) | game's own ITEM use: +40, full, empty slot left in place; HelpBL +100 replayed and seen in the menu |
| Formation mode | u8 `0x02006875` = 0..3 | menu shows the written layout; a battle used it |
| Swap two members | both 0x38 blocks from `0x020069FC + 0x38*k` (name + record) and the two order arrays `0x02006876`, `0x0200687A` | same bytes the game's ORDER > MANUAL changes; replayed: menu, FORM and a whole battle correct |

- After a swap the walking sprites keep the old leader until the game menu is opened and closed (the FORM tip says so).
- The game's own item use also sets record +1 to 1; the pack doesn't (meaning unknown, HP and bag match).
- A full IWRAM + EWRAM diff of the game's own swap against the pack's writes leaves only sprite, graphics and temporary
  buffers; no other party data.

## Battle
`u32 [0x030012B0]` = `0x08001029` on the field, in menus, in dialogue, at the title and on a new game; `0x080010FD` from the
first battle frame through the victory text (same on Europe). Any other value disables writes. Code check: only one
routine stores this pointer (`0x08001310`: mode 0 -> field, otherwise battle), so the world map and towns use the field
value (not visited in the harness). The fade into a battle was not checked. In a battle the game keeps
its own HP: writing the party record changed nothing on screen. Checked on random battles in one dungeon only.

## RAM map (USA AB2E, found 2026-12-07 with the Lv 99 save; all in EWRAM)
| What | Address | Proof |
|---|---|---|
| Party records | `0x02006A00 + 0x38*k` (k = party order; 9 records, first 4 active) | HP written -> menu shows it |
| record +2 / +3 | character id (Ryu 0, Katt 3, Nina 4, Bleu 8) / level | |
| +4 / +6 / +8 / +A | HP / max HP / AP / max AP (u16) | |
| +0D / +0E / +10(u16) | STRENGTH / STAMINA / AGILITY | each set to 10 -> STAT page shows it |
| +12 | condition: <0x40 POOR, <0x80 OK, <0xC0 GOOD, else EXCLNT | |
| +14..+1F | six u16 gear words, low byte = item id: WPN, SHD, ARM, HLM, ETC, ETC | ids match the ROM name table for Ryu's gear |
| +20 / +22 / +24 | OFFENSE / DEFENSE / VIGOR (u16, stored, not recomputed) | |
| +26 / +27 | WISDOM / LUCK | |
| +29 | GUTS, droplets = value >> 5 (0..7) | |
| +2C | EXP u32 | |
| name | 4 bytes at `0x069FC + 0x38*k` (same table as the ROM text) | |
| Zenny | `0x02006870` u32 | 1,223,623 on screen |
| Party order | `0x02006876`, 4 character ids, 0xFF empty; 0xFF-filled while naming a new game | used as the "game is running" gate |
| Bag | `0x0200687E`, 48 x (item id, qty), stacks of 9, id 0 empty | USE on HelpBL: stack 9 -> 8, Katt HP +100 |
| Play time | hours `0x02006E8A`, minutes `0x02006E8C`, seconds `0x02006E8D`, frames `0x02006E8E` | +10 s per 600 frames; forced minute carry raised the hour. Not shown by the pack |
| Spell lists | `0x02006BF4 + 0x20 * characterId` (ids 0..8), spell ids, 0 ends | all four members' lists match the SPEL screen |

ROM text (USA): charset uppercase `0x2A+`, lowercase `0x48+`, digits `0x20+`, space `0x02`, apostrophe `0x62`; strings end in 0. Item names `0x0813BD6C` (256, id = index, equipment ids 92..253), spell names `0x0813CCE4` (id = index), map names after the item table (`0x0813C...`, not used yet), pointer table to messages at `0x0818C040`.

Formation `0x02006875`, second order array `0x0200687A`, loop pointer `0x030012B0`.

ROM (USA; Europe = +0x100):

| Table | Address | Fields |
|---|---|---|
| spell records | `0x08196B68` + 16*id | name 8, AP cost u8 at +8, description index u8 at +10 |
| item records | `0x082846E8` + 16*id | name 8, u16 price (+8), description index u8 at +10 |
| description pointers | `0x0818BCB4` + 4*index | zero-terminated; 0x03 line break, 0x06 nn = name of character nn |
| portraits 32x32 4bpp | `0x08384DB0` + 0x200*id (ids 0..10), see `POR` in main.lua | palettes are built at run time, embedded |

Spell AP and descriptions compared with the SPEL screen (about 18 spells), item descriptions with the ITEM screen
(about 10 items).

## New game (no save)
Waiting through the logo, title, slot pick, naming, options, the GAME START menu and the opening flash-forward (which holds
the default roster, HP 20/24); pages open at the first dialogue in the house (Ryu Lv 1, 24/24). The prologue hero is character id **9** (young Ryu). Steps:
`art/harness/newgame.steps` (USA and Europe).

## Seen, not handled
- Nina in the test save is fused with a shaman: at very low HP the game undoes it while walking (portrait, max AP and HP
  change). The pack always draws the base portrait, also for fused forms.

- **Icons (2026-12-07):** the menu copies a compact 8x8 icon sheet at ROM `0x0837B570` into OBJ tiles 913..927, 944..959, 976..983 (sheet index = tile-913 / tile-929 / tile-945), one shared palette (OBJ bank 8, built at run time, embedded in main.lua). `ITEM_TILE` (id -> tile, found by writing each gear id 1..253 into Ryu's gear words with the right type byte and reading the OAM tile) and `SPELL_TILE` (spell ids 1..79 written into Ryu's spell list, OAM tiles read in row-major order). Tiles 976..979 are frame filler = "no icon" (many early weapons have none, shown blank). All consumables use the bag icon (913). Gear word high byte: 0x11 weapon, 0x21 shield/armor/helm, 0x09 accessory.

## Not done
- Not run on a device with this version; COLOR untested; no Wide view.
- Equip from the pack: item records hold more fields (+12 type, +13 looks like a who-can-wear mask, +14 a power value) but
  none is proven and OFFENSE / DEFENSE don't follow a simple sum, so gear stays read only.
- Other items and field spells can't be used from the pack; play time not shown; reserve members (only the active 4 are shown);
  world map, Shaman and Township pages.
- Boss and story battles, shops and other special screens not checked against the battle pointer.

## Rebuild
```
python3 art/layout.py && python3 ../skill/tools/packkit/css.py .
art/preview.sh ROM FIELD_DUMP TITLE_DUMP OUTDIR     # renders every page + overview from real dumps
```
`art/mockup/` is the first mockup's invented data and shots (not used).

## Design feedback round 1 (2026-12-09)
No black fills: labels are light blue text, bar tracks are a mid blue (the thin dark window outline stays). PARTY with one
member shows a big card (portrait x2, LV, EXP, HP / AP over max). STATUS arrows are `assets/ui/prev.png` / `next.png`.
Nav icons 16ap, centred. `art/preview.sh` now takes a one-member (new game) dump as 4th argument.
