# Mega Man Battle Network 2 companion: notes

v0.1.0, 2026-12-01. Europe (AM2P) and USA (AE2E). Built from `ROMs/Mega Man Battle Network 2 (Europe).gba` + `.sav`
(4-star save: HP 920, AquaGuts V2, 31 mails, 299 chips, Library 261/260). **Not device-tested.** One write (subchip USE) behind
GAME CHANGES (`memory-write`) in a Settings gear. The power values stay read-only (a copy the game rebuilds).

Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py . && python3 ../skill/tools/packkit/readability.py .`
Style reference: `art/ref/` (screens + `STYLE.md` + `palette.png`).

## Harness

`play.py --rom eu.gba --save eu.sav  w600 st w200 a w600` reaches Lan's room. START opens the PET; `d` x n + `a` opens
a page (Folder 0, Subchips 1, Library 2, MegaMan 3, Mail 4, Key Items 5, Network 6). Network asks to save first: don't.
The EU save also loads on the USA ROM (title shows CONTINUE).

## RAM (the save block is 1:1 in EWRAM from 0x02000000)

| Address | What | Proven by |
|---|---|---|
| `0x02001198` | "ROCKMANEXE2 20011016" | magic, ready check (the title screen already has the save in RAM) |
| `0x02000060` | Library seen bits, MSB first (id n = byte n>>3, bit 0x80>>(n&7)) | 0xBF -> Cannon "?", 0xFD -> CrossGun "?"; zeroing the block -> 5/260 |
| `0x02000AB0` | Folder 1: 30 x (u16 id, u16 code 0=A..25=Z, 26=*); Folder 2 at +120 | matches both Folder screens |
| `0x02000DC2` | equipped folder (0 / 1) | Use Fldr2 in game |
| `0x02000DC1` | style: (version-1)<<6 \| type<<3 \| element; name = item 128 + 5*type + element | AquaGuts V2 = 0x4B -> NormStyl 0 in game |
| `0x02000DD4..6` | ATTACK, RAPID, CHARGE for the current style, 0-based | 9/0/4 = 10/1/5 pips; style change -> 4/3/... ; writes ignored (derived) |
| `0x02000E34` | Zenny u32 | 23130 |
| `0x02000E80 + id` | item counts: key items 0-91, subchips 112-117, styles 128-153 (= version); `0x02000EE5` subchip limit | Key Items + Subchips screens |
| `0x02000DE0/E2` | live HP / max HP: what the PET menu shows | writing 500 here -> PET 500/920; writing 0x02001130 alone changed nothing |
| `0x02001130/32` | the save file's HP copy | kept equal by the pack's writes |
| `0x020011B0` | pack: 271 x 18 bytes (6 code counts, then 6 u16) | sum 299 = Network "Chips" |
| `0x02003980` | received mail ids, oldest first, 0x80 = empty | newest = Center "City NetBatt." as on screen |

## ROM (Europe; USA identical except chip records at 0x0800E454)

| Address | What |
|---|---|
| `0x0800E460` | chips, 32 bytes: +2 element (1 Elec 2 Heat 3 Aqua 4 Wood), +5 rarity 0-4, +6 MB, +8 u16 attack, +10 u16 Library No., +16 icon, +20 picture 64x56, +24 picture palette |
| `0x08728570` / `0x08728FC4` | chip names ids 0-255 / 256+ (u16 offsets from the table start, 0xE7 ends) |
| `0x0872942C` / `0x0872B8F4` | chip descriptions (`EC 00 00 F1 02` text `EB F1 03 E7`, `E8` line break) |
| `0x08733874` / `0x08733D68` | item names / descriptions (key items, subchips, styles) |
| `0x087D8D90` | LZ77: mail headers, "Sender(10)Subject" per mail id |
| `0x086C0CE8` | chip icon palette |
| charset | space 00, digits 01-0A, a-z 0B-24, A-Z 25-3E, 3F "V2", 40 "V3", 41 -, 45 ?, 46 +, 4A !, 4E ,, 50 ., 53 ' |

## Interactive (2026-12-01)

- Folder (Fldr1 / Fldr2, tap a chip -> card), Library (tap -> card, unseen `?`).
- Mail: tap a mail -> From / Subject / number under the list.
- Items: tap any key item or subchip -> its text; MiniEnrg / FullEnrg get USE while HP is below max (HP +50 / max on both
  HP copies, count - 1 at `0x02000E80 + id`). Replayed in the harness: MiniEnrg at 500 -> PET 550/920, Subchips MiniEnrg 4/5.
  Not checked inside a battle; meant for the field / PET.
- Alerts: banner above the tab bar for a new mail or newly seen chip data; tap opens Mail / Library.
- Settings (gear): GAME CHANGES (`writePermission`).

## Not done / open

- Mail bodies (per-mail script tables near 0x08794xxx; no id -> script pointer found yet), so Mail lists headers only.
- MegaMan's LV (not stored; changing 0x02000EE0, likely HP memories, moved it 92 -> 67), Network W/L.
- Chip code lists per chip (pack counts are per code, but the code letters per chip weren't found), folder editing.
- Library count shows standard chips up to No. 260 (the game says 261/260 with a secret chip seen).
- Device test on the Thor.

## Map (2026-12-01, needs app 1.0.5)

A MAP page: the whole area Lan / MegaMan is in, from the game's own map data, the GBA screen's frame and a marker,
pinch / - + zoom (1-4x). Battle Network's field engine (same code in BN1-3, traced in the harness: the routine that
fills BG2's buffer at IWRAM 0x03001000 reads the whole area from EWRAM):

| Address | What |
|---|---|
| `0x0200C1F0` | map struct: u8 width, u8 height (tiles), +4 / +6 s16 camera tile relative to the area's middle, +8 ROM pointer (per area), +0xC pointer to the tilemap block |
| block +4 / +8 / +0xC | u32 offsets of three u16 tilemaps, width x height each (entries exactly as the BG wants them) |
| BG1-3 control | `1d03 3e02 3f05` in the field (char base from each), tiles in VRAM, BG palette RAM |

- Area seen: 52 x 42 (Lan's room); three tilemaps -> BG1, BG2, BG3. Camera middle in map pixels = ((camX + width / 2) x 8, (camY + height / 2) x 8); the
  camera follows Lan / MegaMan, so that is the marker (the frame is the 240 x 160 screen around it).
- Drawn with `gfx.tilemap{ layers = ..., scale = n }` (app change 2026-12-01: layered + shrunk tilemaps, up to 512 px
  out), scale = the smallest that fits 512. Only while BG2's IWRAM buffer holds a piece of the area's BG2 tilemap: the
  PET's menu overlay passes (field tiles stay), its sub-screens (Folder...) and battles don't, and the page keeps the last
  map with a "PET open" tag.
- Cost (run.lua --ticks): ~0.13M instructions a tick on the page (reading the BG2 tilemap for the check); first draw +
  ~0.37M charged by the app.
- Regions: Europe and USA (EU save on both).
- Place names: names exist: u16 offset table at ROM 0x087D0058 (USA), 193 entries ("Lan's Room", "Penthouse"); which entry the PET picks is computed in code, not mapped yet.
- Not device-tested; areas checked: the one the save stands in, plus a PET overlay and the Folder screen.

## Redesign 2026-12-06 (mockup: art/mockup-v2.png)
- `art/layout.py` rebuilt with a `PACK = 2` constant; `art/layout.base.py` / `layout.base.json` / `style.base.css` / `style.src.base.css` are the pre-redesign backups.
- `art/style.src.css` has the shared redesign block plus pack extras; build: `python3 art/layout.py` then `python3 -I skill/tools/packkit/css.py PACK`.
- Same look as BN1 (cream / slate windows, grid background kept). Map pointer is a plain circle. `assets/ui/mm-face.png` copied from BN1.
- Data: no address changed. Mail reader shows no body text (the pack has none). Not device-tested.

### Map check 2026-12-12 (BN1-4 pass)

- Struct literal `0x0200C1F0` sits once in the US and the EU ROM (US 0x4e0, EU 0x4e4), so the address is the same in both.
- Drawn through the app's real `gfx.tilemap` and compared with the harness screenshot: the 52 x 42 room (EU save). All three tilemaps (BG1-3) are drawn, bottom first, as in the game. BG control `1d03 3e02 3f05` held in the real-world areas seen; no cyberworld capture exists for this pack (jack-in not reached), so the field gate is unverified there. The BN3 net-backdrop guard (`backdropOnly()`, skips a full-fill BG1 tilemap) is copied here too; the areas seen render byte-identical with and without it.
