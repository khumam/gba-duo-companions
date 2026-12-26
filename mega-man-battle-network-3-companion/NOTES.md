# Mega Man Battle Network 3 companion (Blue and White): notes

## 2026-12-07: White added, new pages (not released, version 0.1.4; not device-tested)

One pack for A3XE, A3XP, A6BE, A6BP. Same RAM; ROM tables per version (`BLUE` / `WHITE` in main.lua):

| Table | Blue | White |
|---|---|---|
| chip names / descriptions | `087043EC` `08704E14` / `087052F4` `08707660` | `08704A00` `08705428` / `08705908` `08707C74` |
| item names / item texts | `08711CAC` / `08712318` | `087122C0` / `0871292C` |
| mail headers / icon palette | `087E8BAC` / `086A65D4` | `087E8FBC` / `086A64C8` |
| Navi Cust program names (0xE7-ended, in id order from id 1) | `087EB00D` | `087EB41D` |

| RAM | What | Proven |
|---|---|---|
| `02001882` | equipped folder, game slot: Fldr1 0, third (borrowed) 1, Fldr2 2 | game shows EQUIPPED after the pack's writes (White, Blue); game writes 1 for the third folder |
| `02001897` | Regular memory, MB | "Fldr1 46MB" |
| `0200189C` / `0200189D + slot` | REG position (0-29, FF none): current copy / per folder | red REG frame in the game (White, Blue) |
| `02005778-7A` | Buster Attack / Speed / Charge, 0 = LV1 (read only) | writes showed LV 2/3/4; Blue screen matches |
| `02001300` | 25 x 8: +0 = program id * 4 + variant | "BugStop" under the cursor |
| `02001D90` | Navi Cust 5 x 5, row by row: record + 1 | grid shape matches both versions |
| `020019C0 + 101` | SubChip limit per kind (the game's screen shows this minus 4 as "SubMem") | White: 8, screen x4 |

Writes (behind GAME CHANGES): `equipFolder(f)` (slot + that folder's REG into `0200189C`), `setReg(f, k)` (Fldr1 / Fldr2,
Standard chip, MB within Regular memory. Stricter than the game: this save's Fldr1 REG is FullCust, a Mega chip, so
the game does allow some; which ones was not checked), `useSub` (replayed on White: HP 500 + 50 = 550 on the SubChip screen, MiniEnrg x4 -> x3).

The game's own "Use folder" changes `02001882` and `0200189C` only (RAM diff, plus two counter bytes at `02001DD0`):
the pack writes the same. Equip / REG checked on the Folder screen, not in a battle. Blue Navi Cust grid compared cell
by cell with the game (the red tint on the game's screen is its blinking highlight). More's MAP tile shows the area map.

New-game check, no save (`art/harness/newgame.steps`, White USA): title = waiting; Virus Lab = ready (HP 100, 0z,
Fldr1 30 chips, no Fldr2, no mail, no programs, buster LV1).

Library tabs by Library No.: Standard 1-200, Mega 201-285, Giga 286-307, P.A. 308+.

Character slots show the pack's own emblem (`assets/ui/emblem.png`); no character art is drawn.

Not done: mail body text; chip code change and pack counts; owned-but-not-installed programs and their texts; the game's
program colours (the pack uses its own and says so); Navi Cust bugs; learned styles and charge-shot name; place names;
Comm. and Save (left out on purpose). Europe ROMs checked offline with the USA dumps only. The "Not done / open" list
further down is from v0.1.0: equipped folder, buster levels, programs and the Library split are done now, and the
White (Europe) .sav is not empty (it is a working Blue save that White USA also loads).

v0.1.0, 2026-12-01. USA (A3XE) and Europe (A3XP): every ROM table sits at the same address in both, and the USA save on
the Europe ROM gives byte-identical RAM and pack output. Built from `ROMs/Mega Man Battle Network 3 - Blue Version (USA)
(Wii U Virtual Console).sav` (7 stars: HP 1000, AquaCust, 39 mails, 43 key items). The Europe .sav in ROMs is an empty
file (the game starts a new one). **Not device-tested.** One write action (subchip use) behind GAME CHANGES (`memory-write`), so there is a Settings gear.

Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py . && python3 ../skill/tools/packkit/readability.py .`
Style reference: `art/ref/`.

## Harness

`play.py --rom us.gba --save us.sav  w600 st w200 a w600` reaches the field (Undernet 7). START opens the PET; `d` x n + `a`
(Chipfolr 0, SubChip 1, Library 2, MegaMan 3, E-mail 4, Key Item 5, Comm. 6). Comm. asks to save first: don't.

## RAM (save block 1:1 from 0x02000000)

| Address | What | Proven by |
|---|---|---|
| `0x02001E00` | "ROCKMANEXE3 20021002" | ready check |
| `0x02000330` | Library seen bits, MSB first | zeroing 0x02000300-7F -> "0/0"; byte 0x330 = 0x7F (id 0 MegaBstr unseen) |
| `0x02001410` / `0x02001500` / `0x02001488` | Fldr1 / Fldr2 / ApprFldr: 30 x (u16 id, u16 code) | match all three Folder screens |
| `0x02001881` | style: type<<3 \| element; name = item 128 + 5*type + element | write 0x11 -> ElecCust on screen |
| `0x020018A0/A2` | HP / max | 1000/1000 |
| `0x020018F4` / `0x020018F8` | Zenny / BugFrags (u32) | 14870 / 16 |
| `0x020019C0 + id` | item counts: key items 0-95 (43 = the screen's "/43"), HPMemory 96 (45), RegUP 98-100, SubMem 101 (= subchip limit 8), subchips 112-117 (8 each) | Key Item, SubChip screens |
| `0x020051A0` | received mail ids, oldest first, 0x80 = end | newest 36 "Custom Style", numbered 39 like the screen |

## ROM

| Address | What |
|---|---|
| `0x08011514` | chips, 32 bytes: +2 element, +5 rarity, +6 MB, +8 attack, +10 Library No., +16 icon, +20 picture, +24 palette |
| `0x087043EC` / `0x08704E14` | chip names ids 0-255 / 256+ |
| `0x087052F4` / `0x08707660` | chip descriptions |
| `0x08711CAC` | item names (key items, subchips, styles) |
| `0x087E8BAC` | LZ77 mail headers: per mail id four fields (from, to, subject, next list sender) |
| `0x086A65D4` | chip icon palette |
| charset | space 00, digits 01-0A, A-Z 0B-24, a-z 25-3E, 3F -, 42 :, 43 +, 47 !, 48 ?, 4B ,, 4D ., 50 ', 58-5B V2-V5, 61 pad |

## Interactive (2026-12-01)

- Folder: Fldr1 / Fldr2 / ApprFldr switch; tap a chip -> card with picture, code, attack, element, description.
- Library: tap a seen chip -> its card (unseen ones stay `?`).
- E-mail: tap a mail -> HEADER window with From / To / Subject (from the LZ77 header block).
- Key Item: tap any key item or subchip -> its text from the game's own Key Item / SubChip screens (LZ77 `0x08712318`;
  the text starts after the entry's last `F7 xx` or `EE 02 xx xx` layout code). MiniEnrg / FullEnrg get a USE button
  while HP is below max: HP +50 / max, count - 1 (writes `0x020018A0` u16 and `0x020019C0 + id`). Replayed in the harness:
  FullEnrg at HP 500 -> SubChip screen shows 1000/1000 and FullEnrg x7; MiniEnrg at 500 -> 550, x7.
  Not checked inside a battle (the battle keeps its own HP copy); use it on the field / in the PET.
- Alerts: a yellow banner above the tab bar for a new mail ("New mail from Dad: ...") or newly seen chip data; tap opens
  E-mail / Library. Ignored on the first tick and when more than two arrive at once (loading a save).
- Settings (gear): GAME CHANGES (the app's `writePermission`).

## Not done / open

- Equipped folder: equipping Fldr2 in the game changed nothing in the save block diff (the "EQUIPPED" tag isn't shown).
- Pack counts: the 18-byte pack records exist (sum 925 = "Chips held"), but their base couldn't be pinned (code letters per
  chip unknown), so no owned counts / Chips held.
- MegaBuster levels (built from the Navi Customizer when the screen opens), style version (LV2), NaviCust programs.
- Library is one list by Library No. (the game splits Standard / Mega / Giga); key item and mail texts (LZ77 / scripts).
- Device test on the Thor.

## Map (2026-12-01, needs app 1.0.5)

A MAP page: the whole area Lan / MegaMan is in, from the game's own map data, the GBA screen's frame and a marker,
pinch / - + zoom (1-4x). Battle Network's field engine (same code in BN1-3, traced in the harness: the routine that
fills BG2's buffer at IWRAM 0x03001000 reads the whole area from EWRAM):

| Address | What |
|---|---|
| `0x0200C700` | map struct: u8 width, u8 height (tiles), +4 / +6 s16 camera tile relative to the area's middle, +8 ROM pointer (per area), +0xC pointer to the tilemap block |
| block +4 / +8 / +0xC | u32 offsets of three u16 tilemaps, width x height each (entries exactly as the BG wants them) |
| BG1-3 control | `1d03 3e02 3f05` in the field (char base from each), tiles in VRAM, BG palette RAM |

- Area seen: 144 x 120 (Undernet 7); all three tilemaps -> BG1-3. 2026-12-12: tilemap 1 is drawn again (`backdropOnly()` in main.lua skips it only when it is the net's full-fill stripe pattern: every cell set, 16 or fewer tile ids; decided once per area): in real-world areas (Virus Lab, new game) BG1 holds the floor and room shell, without it only the walls showed; in the net (Undernet 7, 17280 of 17280 cells, 9 ids) drawing it painted a grey 86 x 86 px block, so it is skipped there. Camera middle in map pixels = ((camX + width / 2) x 8, (camY + height / 2) x 8); the
  camera follows Lan / MegaMan, so that is the marker (the frame is the 240 x 160 screen around it).
- Drawn with `gfx.tilemap{ layers = ..., scale = n }` (app change 2026-12-01: layered + shrunk tilemaps, up to 512 px
  out), scale = the smallest that fits 512. Only while BG2's IWRAM buffer holds a piece of the area's BG2 tilemap: the
  PET's menu overlay passes (field tiles stay), its sub-screens (Folder...) and battles don't, and the page keeps the last
  map with a "PET open" tag.
- Cost (run.lua --ticks): ~0.13M instructions a tick on the page (reading the BG2 tilemap for the check); first draw +
  ~0.37M charged by the app.
- Regions: USA and Europe (US save on both).
- Place names: names exist: u16 offset table at ROM 0x087CB3F0, 243 entries; area 0x02001884 / sub-area 0x02001885 (0x94, 6 = "Undernet 7", entry 220 + 6; net areas look like 200 + 5 x (area - 0x90) + sub); the real-world / homepage mapping is in code (the PET prints entry 0xF0, a script fed with area + sub-area), not mapped yet.
- Not device-tested; areas checked: the one the save stands in, plus a PET overlay and the Folder screen.

## Redesign 2026-12-06 (mockup: art/mockup-v2.png)
- `art/layout.py` rebuilt with a `PACK = 3` constant; `art/layout.base.py` / `layout.base.json` / `style.base.css` / `style.src.base.css` are the pre-redesign backups.
- `art/style.src.css` has the shared redesign block plus pack extras; build: `python3 art/layout.py` then `python3 -I skill/tools/packkit/css.py PACK`.
- Same look as BN1 (cream / slate windows, grid background kept). Map pointer is a plain circle. `assets/ui/mm-face.png` copied from BN1.
- Data: no address changed. Mail reader shows no body text (the pack has none). Not device-tested.

### Map check 2026-12-12 (BN1-4 pass)

- Struct literal `0x0200C700` sits once in each of the four ROMs (US/EU, Blue/White) at the same boot routine spot (+0x504).
- Captures drawn through the app's real `gfx.tilemap` (scratch driver) and checked against the harness screenshot: Undernet 7 (Blue US save) and Virus Lab (White US new game, 60 x 52). The frame/marker land on the screenshot; camera offsets within a few px.
