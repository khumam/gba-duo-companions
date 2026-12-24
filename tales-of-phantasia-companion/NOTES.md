# Tales of Phantasia companion (GBA, USA / Australia, game code AN8E)

v0.1.0, built 2026-12-22 (second pass the same day: ten pages). **Not device-tested.** Checked offline (`run.lua`), in the app engine (`preview-pack.sh`, no
warnings) and in the harness (heal writes replayed, new game without a save).

Look: the field menu's blue windows (light edge top / left, dark edge bottom / right, `#5AB5F7` fill), yellow labels,
white values, drawn from `art/ref/` screens. The game's own font is not shipped; Press Start 2P stands in.

## Pages
PARTY (field menu, four windows, tap a window = STATUS), STATUS (both status pages in one, tap the picture = next
character), EQUIP (slots with item names, roster on the left; tap a slot = pick list, tap the picture = next character), ITEMS (bag list, tap a row), OPTIONS (GAME CHANGES, HEAL PARTY, ALL RECIPES).
The menu column on PARTY is the game's own: Skill, Equip, Items, Strat, Form, Cooking, Status and Custom open their page (the first
five of those, plus Cooking and Custom, are sub-pages: the PARTY tab stays lit, tap the title window to go back). Title and Save are dimmed.
- SKILL: learned skills in the game's order, tap the picture / name for the next character, SC1..SC4 tag the four shortcut slots.
- STRAT: the five options of the chosen character (tap one = write), the four party windows with their current strategy.
- FORM: the formation picture (x positions) and the four LV / HP / TP windows.
- EQUIP pick list: the game's own list for that character and slot (Remove first when filled), only items the bag still holds, tap = equip. Acc2 uses the Acc1 list. Rhea has no list (NPC).
- COOKING: the 25 recipes, `????????` until cooked; the header number is the cursor row like the game's.
- CUSTOM: Msg Speed 1-5, Win Frame A / B, Win Color R / G / B with a swatch (tap to write).

## Nav and backdrop (2026-12-22)
Nav = "sliding track" (skills/ui-principle.md section 9, option 7): one game window (`nav-bar`) with PARTY STATUS EQUIP ITEMS
as words and a square gear segment behind a divider. The open page is a navy block with a yellow frame (`nav-seg-on`),
yellow label, and a small yellow notch above the bar (`nav-notch`); same box size in every state, nothing moves.
The bar sits at y 175 (centred in the 56 ap between the game picture and the screen bottom). Segments are 52 x 22 ap inside the 2 px window edge (x 6, 58, 110, 162), gear segment 26 x 22 at x 216.
The page backdrop behind the windows is now the menu blue `#16337a` (ui.py `BACK`, `.shell` in style.src.css), not black.

## RAM (IWRAM, the game's save mirror; save file offset 0x373 = 0x03000A5B)
Character record k = 0..6 (Cress, Mint, Arche, Claus, Chester, Suzu, Rhea), name N = `0x03000A6C + 0xA4 * k`. Found with
`scenarios.yaml` (autofind, stride 0xA4) and checked on three characters against the game screens.

| field | address |
|---|---|
| name (ASCII, 8 bytes) | N |
| level u8 | N - 0x0A |
| EXP u32 / NEXT u32 | N - 8 / N - 4 |
| max HP base / max HP / HP now (u16) | N + 8 / N + 0xA / N + 0xC |
| TP base / max TP / TP now (u16) | N + 0xE / N + 0x10 / N + 0x12 |
| STR, SZE, AGI, LCK (u16) | N + 0x14, 0x18, 0x1C, 0x22 |
| SLA (Cress) or ATT, THR (Cress only), DEF, ACC, EVA | N + 0x26, 0x28, 0x2A, 0x2C, 0x2E |
| equipment Wpn Body Shld Head Arm Acc1 Acc2 (u16 each, item index - 1, 0 = none) | N + 0x30 + 2 * slot |

Bag: 4-bit counts from `0x03000F9C`, item index k at nibble k - 1 (low nibble first), max 15 (checked against 14 counts shown by the Items menu).
Party: 4 u16 at `0x03000F80`, record number + 1 in the game's party order, 0 = empty ([1,2,3,4] in the player's save, [1,0,0,0] in a
new game). Formation x of each member: record + 0x41 (Cress A0, Mint 50, Arche 40, Claus 20; the game draws x + about 26), copy at `0x03000F8C`.
More record fields (relative to the name N): strategy N + 0x40 (index into the character's own list, see below), learned skills N + 0x44 .. N + 0x67
(sparse bytes, skill id, in the game's list order), the four shortcut slots N + 0x68 .. N + 0x6B (skill id, 0xFF none).
Strategy lists (ROM names at `0x0824C5D3`, 12 in a row): Cress At Once, Moderation, Counter, Do Not Use, Guard; Mint Heal, Support, Moderate, No Magic, Guard;
Arche / Claus Full Magic, Save Magic, Long Range, No Magic, Guard. Checked in the game: Cress 0 -> 1 -> 4, Mint 1; Chester / the others use Cress's list (not seen).
Cooking: bit r of the byte at `0x03001638 + r // 8` = recipe r known (25 recipes; names at ROM `0x0825716E`). Writing FF FF FF 01 shows 25/25 in the game.
Custom (tail of the save mirror): message speed `0x03001654` (1..5), window frame `0x03001678` (0 = TypA, 1 = TypB), window colour R G B
`0x03001668 .. 0x0300166A` (0..31, writing G = 0 turned the game's windows purple). Display Typ / Battle Rank / Encounters / Targets / Combo Rslts probably sit in
`0x03001679 .. 0x0300167D`, but the order did not prove out, so the pack leaves them out.

## ROM
Item list order (the game's Items list): u16 x 402 at `0x0300109C` = item index - 1 in the order the bag got them, trailing zeros; the pack follows it and appends anything missing.
Skill names: 113 u16 offsets at `0x0824D31C` (skill id = table index), text after them. Item names: 403 u16 offsets at `0x0825726A` (item index = table index), text after them at `0x08257590`. Party sprites (16 x 32
standing frame, drawn with `gfx.sprite`): LZ77 blocks `0x083B394C` Chester (tile 8, pal `0x0823D990`), `0x083BFF24` Suzu (8, `0x0823DC70`), `0x083DC88C` Rhea (8, `0x083A72AE`), found by matching the field menu's OBJ VRAM (party array hacked to [5,6,7,1]) to ROM blocks; `0x083B6724` Cress (tile 8), `0x083BCE14` Mint (8), `0x083B0C94` Arche (16, 32 wide),
`0x083B95B0` Claus (8); palettes `0x0823DA30`, `0x0823DB70`, `0x0823D8B0`, `0x0823DAD0`. Names of the other characters show a drawn chip.
The UI object sheet (hand cursor, E badge, digits) is the LZ77 block `0x0864E61C`, loaded at OBJ VRAM `0x06010000`.

## Verified writes
HEAL PARTY writes HP now and TP now (N + 0xC, N + 0x12) to their maxima. The same writes replayed in the harness showed full HP / TP
in the game's field menu (2283 / 1783 / 1650 / 1641). STRAT: Cress -> 4 showed Guard and Mint -> 1 showed Support on the game's Strat screen.
ALL RECIPES (FF FF FF 01) showed 25/25 and the late names in the game's Cooking list. Custom: Msg Speed 3 lit the 3, frame 0 lit TypA, G = 0 recoloured the windows.
Harness `wr:` reads the value as hex. Live alerts: level up, new skill, new recipe (small steps only).

## Equip pick list
The game builds its filtered, stat-sorted list in RAM: 8-byte entries (u32 item id, u32 packed stat, sorted descending) at 0x03000228,
true length = the u8 at 0x02002B58 (the buffer is not cleared; 0x02002AB4 is stale for Claus Arm). main.lua carries a frozen copy
(`EQL[record][slot]`, ids in the game's order) captured by opening every character x slot in the game with a full bag. Lists are per character,
Acc2 = Acc1. Equipment u16 = item id = table index - 1 (0 empty). Worn items are NOT in the bag counts. The bag (nibbles at 0x03000F9C) and the order list
(u16 x 402 at 0x0300109C, item id in acquisition order, 0-terminated; the game removes an entry when the count hits 0 and appends on gain) are kept in step:
new item -1 (entry removed at 0), old item +1 (entry appended from 0). Refuses when the old item's count is already 15.
Verified in the real game after replaying the writes: the game's Equip pick list shows Gungnir 2 in place of Ranseur (and Halberd etc. in the right order), the
Items list shows no stray rows.
Derived stats: the game recomputes SLA / THR / DEF / ACC / EVA (N+0x26 / 28 / 2A / 2C / 2E) only when it equips something itself (opening its menus does not),
so `recompute(n)` redoes them after every pick. Item records are 32 bytes at ROM 0x002078B8 + id * 32 (id = equipment value): +12 / +14 u16 slash / thrust attack, +16 DEF,
+20 EVA, +21 ACC (+9..10 holds the who-can-equip flags, not used). Formulas: SLA = STR (N+0x14) + weapon +12, THR = STR + weapon +14 (cap 9999, no weapon = STR),
DEF = SIZE (N+0x18) + sum of +16 over slots 2..7, ACC = AGI (N+0x1C) + 100 + sum of +21, EVA = AGI + 30 + sum of +20 over all slots, each capped at 9999.
Checked on all 7 records of 5 dumps (field menu, new game, hacked party, two states the game equipped itself): 35/35 exact. Pack vs game for the same equip (Arche
Star Broom: 674 / 674 / 23 / 141 / 61 both; Cress Acc1 Elven Cape: DEF 42 EVA 86 both). Per-item stat preview is still not shown.

## New game (no save)
Title and file select read as waiting. After the intro the roster is Cress alone (all eight records hold defaults from the first
frame, which is why the party array decides who is shown). Steps in `art/harness/newgame.steps`.

## Open
- Equip: the per-slot stat preview (before -> after), the Best command (Auto Equip / Max Slash / Max Thrust); Rhea's list; stale-risk if a ROM mod changes the lists. Item descriptions and icons (not plain text in the ROM), Skill dots (attack / support), the skill detail.
- Form: the game also lets you swap positions; the pack only shows them. The game draws Arche higher up; the pack puts everyone on the lawn.
- Custom: Display Typ, Battle Rank, Button Cfg, Volume, Encounters, Targets, Combo Rslts (bytes found, order not proven). Title and Save are not pages.
- The game's header number in Cooking is the cursor row; the pack keeps that and shows the cooked count beside it.
- The full-body status portraits are 8bpp OBJ art; `gfx.*` draws 4bpp only. The status picture is the 16 x 32 party sprite at 2x.
- Only the party (four) is shown; a joined member outside it is not read.
- THR is shown for Cress only; other fighters' attack row (Chester, Claus) not checked.
- Bag order in the game's list is acquisition order (list of ids at `0x0300109C`); the pack lists by item index.
