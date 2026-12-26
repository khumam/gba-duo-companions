# Golden Sun companion: build notes

## 0.5.0, the game's menu windows (2026-12-13)

The pack looks like the game's own menu: its window frame, fill, font, Djinn orbs, pointing hand, item and Psynergy rows.
Nothing of the art is shipped; it is read from the player's ROM.

- **Files.** `art.lua` (the game's 256-tile UI set, palettes, font widths, a small canvas that builds 4bpp pictures),
  `screens.lua` (one function per window), `art/layout.py` (writes `layout.json`: a 248 x 216 game-pixel grid with the tap
  areas over the pictures; run `python3 -I art/layout.py` after changing it), `style.css`.
- **Pages.** Party (member windows, then Status / Item / Psynergy like the game's screens), Djinn, Map, Options, and a
  waiting window. Every row taps through to its ROM description.
- **No spoilers.** A Djinni not found yet is `?????????` in the list and in its description (the old pack dimmed the
  name). The counts (`2/7`) stay.
- **New game check:** `art/harness/newgame.steps` (`dump:title` waiting, `dump:field` ready).
- **ROM.** UI set: `AGFE` at `0x08682010`; other builds through the getter `01 4B 80 00 18 58 70 47` found in
  `0x08002000..0x08004000` (table pointer at `+8`, entry `0x13`). Pointing hand: `0x080310A4` (`AGFE` `0x080597F8`).
  Text bank messages: item description 118 + id, Psynergy description 1338 + id, Djinn description 1638 + (element x 20) +
  index, class name 1857 + class byte (`+0x129`). `AGFE`: 147, 2181, 2481, 2915.
- **Element Lv** on the Status window is 5 for the member's own element plus the Djinn set of that element (checked
  against the game: one of two Djinn set showed `1/2`, Lv 6).
- **Needs** GBADuo 1.0.5 or later (`gfx.decode` from byte strings). `probe()` refuses a ROM whose UI set is not found.
- **Checked** offline and on the app's script engine (releases 1.0.5 and 1.0.6): every page, stress states (15 items, 32
  Psynergy, all Djinn), a new game with no save (waiting on the name screen, ready in Isaac's room). Longest tick 10 ms.
- **Not checked:** the device (scrolling and taps), `AGSP` / `AGSJ` / `AGSI` ROMs (no English text bank there: names
  from the bundled tables, no descriptions or class names). Some Psynergy ids have no icon and show an empty slot.
- **Removed** with the old look: `readability.css`, `art/pixel_frames.py`, `art/make_preview_data.lua`,
  `preview-data.json`, `assets/ui/`, `assets/img/gear.png`, the Silkscreen font. `screenshoots/` still shows the old design.

## Inventory and Djinn lookup

On AGSE, the low nine bits of each inventory word resolve in the cartridge's English Huffman bank
(block pointers at `0x080736B8`, first item message 387). Checked all 191 named item IDs. Older
supported region codes use the bundled item table. Djinn names match all 28 entries in ROM order.
Ownership comes from each party member's masks at `+0xF8`, with Set flags at `+0x108`.
See [Golden Sun text format research](https://github.com/Penrim/Project-Golden-Singularity/blob/main/tools/gstext.py).

## 0.4.0, margin markers (`game.lua`)

NPCs and other actors that straddle the frame's edge are drawn in the Wide view's margins.

- **Actors.** The game keeps them in EWRAM from `0x02030EBC`, `0x70` bytes each, slot 0 the party leader: handler pointer
  +0x00, x +0x08, height +0x0C, y +0x10 (16.16, world pixel in the high half, the same space as the BG scroll), sprite block
  pointer +0x50. The picture's y is `y - height`. Leader handler `0x080135C0`, followers `0x080135F0`; `0x08013240`,
  `0x0809FE10`, `0x0809FECC` are other actors (NPCs, but also objects and effects, which are not told apart yet).
- **Sprites only while on screen.** The sprite block (IWRAM, `0x118` bytes) holds the OAM attribute 2 (+8) of the actor's picture
  only while the game has it loaded, otherwise a placeholder (tile 260, flags `0x80002000`). The game reuses its OBJ tile
  slots (two actors shared tile 296), so a remembered tile later shows another actor's pixels, and the ROM art is compressed.
  So a real sprite is drawn only when the game's own OAM has an entry with that tile at the predicted spot (the picture's
  top-left is `(x - 16, y - height - 30)` on screen); it supplies size, palette and flip. Entirely off screen draws nothing (the diamond placeholders are gone).
  The game draws its actors in OAM rotation/scale mode (attribute 0 bit 8), so those entries must be accepted.
- **Checked** on the Thor and against save states: positions and OAM matches for the party and Vale NPCs. Not checked:
  interiors (no Wide view there), other language ROMs, which actors are NPCs versus objects. A test that went wrong: caching a
  picture and drawing it later produced garbled tiles.
- **To do.** Real sprites for actors that never touched the screen need the compressed sprite art decoded from the ROM.


### Fresh game

The live membership and active-party flags at `0x02000040` and
`0x02000044` are available before the order list is written. Once
the field actor has a world position, valid character stats open the
Party page automatically. The preloaded names at the title or naming
screen are insufficient. A populated order list preserves party order
for continuing games.

## Verification 2026-12-12 (values vs the game's own screens)

Harness (`play.py`) with the local `Golden Sun (USA, Europe).gba` + `.sav` (Isaac L1, Garet joins) and the Thor save; each value
was written into RAM and the game's Status / Item / Psynergy screens were screenshotted next to the pack's `update()`.

- **Character block (0x02000500 + 0x14C x slot), all confirmed:** level `+0x0F` (u8, wrote 37 -> Lv 37), EXP `+0x124` (u32, 54321),
  max HP `+0x34`, max PP `+0x36`, HP `+0x38`, PP `+0x3A` (1000/1234, 400/567), ATK/DEF/AGI/LCK `+0x3C..+0x42`, element power/resist
  `+0x48` (Venus, Mercury, Mars, Jupiter; Power 201..204, Resist 301..304 shown in that column order), coins `0x02000014`.
- **Items `+0xD8`:** id `0x1FF`, equipped `0x200` (green E), broken `0x400` (red X), qty = bits 11-15 + 1 (7 Herbs, 30 Cookies) all match
  the Item screen; names come from the ROM bank and match the game's (Machete, Herb, Cotton Shirt, Padded Gloves, Cookie).
- **Psynergy (fixed):** the hand-made table (`psynergy_names.lua`, 63 ids) matched the ROM for every id it has, but the game has about
  190 more, which showed as "Psynergy N" with PP "—". Now `rom_text.lua` reads the name from the ROM text bank (message 819 + id on
  AGSE) and the PP from the ability table (`0x0807EE60`, 16-byte entries, PP in byte 1). Checked ids 8, 11, 126, 190, 192|0x8000
  against the battle Psynergy screen: names and PP (22, 32, 0, 39, 7) identical. PP 0 now shows "0" (Psy Drain is 0 in the game).
  The old table stays as the fallback for AGSP / AGSJ / AGSI (no bank profile).
- Djinn names: all 28 match the game's list in ROM order. **Not re-verified:** which bit/mask holds ownership (`+0xF8`) and Set
  (`+0x108`). The Djinn menu tab does not appear when those masks are written in an early save (the game gates it elsewhere), and
  no local save has a Djinn. Counts matched the game's save menu on a real ship save in the Lost Age pack (see its NOTES).
- Maps page: leader actor `0x02030EC4` (x/z/y 16.16) and BG scroll shadow `0x03001AD0` read sane values on the Vale field.
- Cost: 32 spells on one member: first `update()` ~310k instructions, then ~21k, under the 1M budget.
- Not checked: AGSP / AGSJ / AGSI ROMs (trusted by game code, no copies here), the Thor device.
