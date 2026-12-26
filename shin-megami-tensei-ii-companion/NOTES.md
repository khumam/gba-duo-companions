# Shin Megami Tensei II (GBA) v0.1.0

Japanese A5TJ v0, CRC32 AF40CC99. Requires GBADuo 1.0.7 with input.confirm for battle taps.

- STATUS cycles members with L/R. EQUIP cycles humans.
- COMP opens ROSTER from the lower bar. Tap a member for STATUS.
- MAGIC defaults to a member with MP. Tap the name to cycle members.
- MAGIC and ITEM use L/R to scroll. Tap FIELD or ALL to toggle filtering.
- CHANGE previews a swap when two positions are tapped. Tap the prompt to reset.
- BATTLE opens on encounter entry and returns on exit if still selected.
  L/R inspects enemies. Party slots link to STATUS on COMP and BATTLE.

Enable Settings > Packs can change games and allow the pack when asked.
Tap FIGHT, TALK, ESCAPE or AUTO on the four-row native battle prompt.
Release physical controls first. Physical input cancels the queued A press.
The game handles all outcomes and further choices. FIGHT opens the character
commands. The remaining companion pages only read game memory.

Each tap checks the encounter flag, three menu counts, matching cursor copies
and the rendered command glyphs. The sole write is the selected index 0–3 at
03006498 (one byte). If input.confirm() refuses, restore the old index.
On success the app holds A for four frames. No direct writes to save data.
Verified the four results by replaying the cursor write and A in mGBA.
Tested native script dispatch on four cursor states and four post-command
snapshots with permission on/off and indices -1 through 4 (96 cases).

The PNGs contain native UI layers captured from the local game with variable
fields hidden. Room, moon, compass, field counters, menu command labels and
initial highlights in these layers are fixed. Outside the main BATTLE prompt, use the game for commands.
Party and enemy graphics rely on the current VRAM, palettes and OAM. Other
scenes may reuse these buffers. The sample comparisons do not verify other
locations, special conditions, every animation or physical devices.

## Required comparison after each visual change

Regenerate layout.json with python3 art/layout.py and style.css with the
companion skill's tools/packkit/css.py . Keep main.lua as the runtime source.
Use same-frame mGBA captures, RAM, VRAM, palette and OAM dumps for each page.
Run the pack with run.lua --vram PREFIX and render each page in the 1240px
Android preview. Match the native gfx decoder's earlier-part priority and
5-bit color expansion. Select member 4 for the demon reference in this set.

Run python3 art/compare.py --refs DIR --renders DIR --out DIR with Pillow.
Inputs are refNAME.png and screen-NAME.png for status, demon, equip, battle,
comp, magic, item and change. Inspect the side-by-side comparison.png.
Repeat until the script exits successfully. It checks the native 240x160
panel at 5 bits per channel, excluding companion controls and the roster.
Keep personal captures and dumps outside the ZIP.

## Memory and graphics notes

Hex addresses. IWRAM 030046C0 + 80 per member, IDs 0–3 humans and 4–15 demons.
Offsets 00 name, 08 EXP, 0C index, 0D level, 0F membership, 10 condition,
12 species, 18/1A HP, 1C/1E MP, 20 gear, 28 base attributes, 40 effective
attributes, 48..56 combat values, 5D skills. 030050E0 formation (FF empty),
03005183 capacity, 03005198 Macca, 0300519C MAG, 030051A4 clock,
030051AC inventory (ID and count as halfwords). The title creates a preset
party, so wait for the clock. No save flags are required.

EWRAM 0203CB98 enemy count, 0203CB9E encounter state, 0203CBA0 enemy records
with the same 80 stride. Results retain stale records after the flag clears.
OBJ VRAM 06011200 and palette 05000220 provide battle command poses.

ROM 08198B74 gear, 08198EB4 item base indexed by global ID, 0819B9F4 spells,
0819CB74 demons, 081A5C34 races, 081A60B4 next level table. 0815ED88 points
to Japanese 2bpp glyph banks. 081AF7B8 holds small names, 081A85B8 the
neutral pose, 081B5870 a compressed icon sheet, 0872C774 the demon sprite
directory. The sprite decoder unpacks Huffman then LZ and repacks 2D OBJ
parts into contiguous tiles.

## Audit 2026-12-21 (harness, JP ROM + the player's .sav)

Checked against the game's own screens, same state (file 2: アレフ LV59, ヒロコ, 11 demons):

- Status / equip / item / COMP numbers match: HP 674, EXP 347052, 258/166/278/147/99/119/9/17 and the six stats,
  Macca 417221 (the `t` counter), MAG 99453, ヒロコ 370/393, ウルズ 520/286, スサノオ 988/988 290/290,
  item list 傷薬 x04, ディスポイズン x81, 魔石 x52, 金丹 x12, マッスルドリンコ x52.
- Gating: clock 0 on boot, disclaimer, title, load list and load prompt -> waiting. New game (no .sav) -> ready from the
  first dialogue scene (Okamoto in the arena). Loaded save -> ready. `update()` runs every page without error;
  tick cost ~24k instructions (first tick ~125k).
- Changed: manifest is formatVersion 5 with `match.variants` (`jp`); `gamedata.json` (+ generated `gamedata.lua`,
  `packlib.lua`) declares the scalar RAM fields and the next-level table, so `packkit check --rom --dump` verifies them;
  `main.lua` reads those through `G`; the waiting screen has an OPEN button (`ui.openEarly`) that opens the pages with the
  preset party the title builds (works from the title on, not from the very first boot frames when no party exists).
- Not changed: member struct offsets, ROM graphics tables, VRAM reads and the battle write stay as literals in `main.lua`
  (listed above under Memory and graphics notes).

### Harness recipe (JP ROM; the .sav autoloads when it sits next to the ROM, so use a clean folder for a new game)

Load file 2 (LV59): `w600 w300 w300 st w100 w300 st w100 w300 a w200 a w200 d w30 a w100 u w30 a w600 w300`.
(Title menu defaults to LOAD GAME with a save, NEW GAME without; first `a` opens the list, second dismisses the
message, the cursor starts on file 1, `d` = file 2, `u` picks YES.) File 3 = ホーク LV8. New game: same start, then
`a w200 a w200 st w200` repeated walks the Okamoto arena dialogue. Field menu: `a` = tab bar, `r` moves tab, `a` opens it.

## Battle audit 2026-12-21 (harness, FILE2 walked into an encounter in the dungeon)

- Encounter state matches the gate: enemy count 2, state 1, cursor 0x03006498 = 0, 0x03006488 = 0x00040004, 0x03006490 = 4,
  menu glyph tiles present. HUD, command box, moon, enemy pips and party HP/MP match the game frame side by side.
- **Bug fixed:** `enemyFrame()` built `gfx.sprite` parts without `bank`; the app raises "number expected" for a missing
  integer `bank`, so the whole `update()` failed in every encounter. Parts now carry `bank=0`.
- Write replayed live (`wr:03006498=N:1` then `a`): TALK -> game says "Alef's party talks to the demon", ESCAPE -> "ran away",
  AUTO -> "everyone is fighting hard" and the party icons switch to auto. `run.lua` has no `input.confirm`, so
  `--act battleCommand()` can't prove this offline; use the harness.
- Selecting another foe (ROM portrait path) runs without error.
- Harness encounter recipe: after the load steps, repeat `u w25 u w25 r w25 u w25 l w25` three times, then `w120`
  (random encounter, Hawk-free FILE2 dungeon).

## Open items

- Battle back-drop is the pack's static dungeon art, not the live corridor (the game's own picture is on the other screen).
- FIGHT write (index 0) not replayed separately: 0 is the cursor's default, so the write changes nothing before A.
- Japanese ROM only; no US / EU release exists for this port.
- First release is 0.1.0 (2026-12-21): catalog entry, README row, zip without `art/` and `NOTES.md`. The older test
  zips `shin-megami-tensei-ii-companion-0.1.0..0.4.0.zip` in the repo root are gitignored scratch builds, never upload them.
- Not device-tested.
