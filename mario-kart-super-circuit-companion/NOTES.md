# Mario Kart: Super Circuit companion: notes

Started 2026-12-06. USA (AMKE) ROM only; ROMs/ has NO save for this game (the zip holds only the ROM), so everything is
mapped from a fresh game driven by the harness (art/harness/*.steps, run.sh/sheet.sh/seq.py/df.py helpers).

## Menu flow (art/ref/)
Title (START) -> CHOOSE A GAME (Mario GP / Time Trial / Quick Run; Quick Run + SELECT = settings LAPS 3|5, ITEMS ON|OFF,
COINS ON|OFF) -> cc (50/100/150) -> CHOOSE A CHARACTER (8 + Random; press A twice) -> CHOOSE A CUP (Mushroom, Flower,
Lightning, Star, Special locked) -> race. Time Trial: TRIAL / RECORDS, track list shows BEST RECORD + BEST LAP + GHOST DATA.

## RAM (proven by diffing menu/race dumps)
| Address | What |
|---|---|
| 0x03000010 | mode 0 GP, 1 Time Trial, 2 Quick Run |
| 0x03000014 | cc 0 50, 1 100, 2 150 |
| 0x03000038 | character 0 Mario 1 Luigi 2 Peach 3 Toad 4 Yoshi 5 DK 6 Wario 7 Bowser |
| 0x0300001D | cup (in race) 0 Mushroom 1 Flower 2 Lightning 3 Star |
| 0x03000008 | course id in race (0,4,8,12 for each cup's first race) |
| 0x0202A454 | generic menu cursor (mode / cc / any list) |
| 0x03002C6E / 70 / 72 | Quick Run settings screen: laps (0=3, 1=5) / items (1=OFF) / coins (1=OFF) (UI copy, write test pending) |
| 0x030023B4 / C0 | player rank, 0 based (7 = 8th), candidate |
| 0x030023A0 | frame counter since race load (countdown included) |
| 0x02032BE4 | records, 40 courses x 0x20: 5 x (u16 tag, u16 centiseconds) then best lap (tag, cs); default Peach Circuit 5800 / lap 1900 (matches Time Trial screen) |

## Sprite sources (ROM, LZ77, drawn as 1D OBJ; found with oamsrc.py/spr2.py)
- Character faces: ROM LZ77 block 0xB8... (OAM tile 0x120/0x180 banks 2/4 in char screen), cup icons + trophy resolved; palettes per OAM bank.
- Mode bubbles / cc mushrooms: OAM tiles 0x1E0/0x220/0x260 (64x64) match LZ77 blocks near 737928, 741256, 742276, 743376, 744532, 745588.
- Still open: silver/bronze trophy palettes, track preview pictures (mockup crops them from screenshots only), '?' icon.

## Page list (every game menu screen -> companion page)
| Game screen | Pack page |
|---|---|
| Title / Choose a Game / cc | START (modes, 50/100/150, now playing) |
| Quick Run SELECT settings | SETTINGS gear: laps, items, coins |
| Choose a Character | RACERS |
| Choose a Cup (+ Special, Extra) | CUPS (trophies, ranks, 4 courses each) |
| Time Trial: Choose a Track, RECORDS, ghost | RECORDS (best record + lap, 40 courses) |
| Race HUD (lap, time, rank, coins, item) | RACE |
| Waiting | WAITING (before a mode is picked) |
| Not captured yet | GP results/standings, trophy ceremony, pause menu |



## Built 2026-12-06 (v0.1.0, not device-tested, not committed)
Files: manifest.json (AMKE, memory-write), art/layout.py -> layout.json, art/style.src.css -> style.css (css.py), main.lua,
art/ui.py (nav icons), assets/img (gear, n-*.png), assets/fonts (Jersey). Preview: art/states.json + run.lua + gfxmock +
art/preview_patch.py (patches the live-race values, the states share one dump). Overview: overview/mario-kart-super-circuit-companion-overview.png.

More RAM facts (all proven in the harness):
| Address | What |
|---|---|
| 0x03000019 | scene: 0 logo/title, 4 Choose a Game..Character, 1 cup menu + race. The ready gate (with records sane); never a save |
| 0x02032BA8 | trophies, 30 bytes, index cup*3+cc (cups 0-4 GP, 5-9 Extra): 0 gold,1 silver,2 bronze,FF none; zero-fill of cups 0-3 unlocks Special (verified on the cup screen, names Lakeside Park / Broken Pier / Bowser Castle 4 / Rainbow Road) |
| 0x02032BC6 | ranks, 30 bytes same index: 0..7 = 3 star, 2 star, 1 star, A..E (order guessed from K0-K8 shots, not verified), 8 none |
| 0x030023A0 | u16 frames since race load; HUD clock = (frame - 285) * 100/60 cs (checked at 3'56 and 13'56) |
| 0x030023C0 | place, 0 = 1st; 0x03003D10 coins |
ROM art: faces are LZ77 32x32 OBJ blocks at 0x7E274 Mario, 0x7F0FC Luigi, 0x7FABC Peach, 0x80B04 Toad, 0x81510 Yoshi, 0x82538 DK,
0x833C0 Wario, 0x84380 Bowser, palettes 0x7E228 / 0x7EF30 / 0x7FA70 / 0x8092C / 0x814C4 / 0x824EC / 0x83374 / 0x84334;
cup icons: lz77(0xB7720) five 512-byte icons, palettes 0xB75C0 + 0x20 n.
New game: title = waiting (scene 0), Choose a Game = ready, no save used. Replay of unlockSpecial writes shows the Special Cup.

Not done / unverified: lap number, held item, Extra-cup access flag, silver/bronze rank letters, Quick Run items/coins writes
in a race (laps write verified), Extra course names (SNES list from memory, Special names confirmed), track preview pictures
and mode bubble sprites (CSS bubbles instead), GP results/standings/trophy ceremony/pause screens.

## Lap / item mapping attempt (2026-12-06, harness)
- Kart struct array 0x03003D00 + 0x1A0*i (player = 0). +0xC9 and +0xFF are NOT the lap: all 7 karts step 0x80..0x83 in sync every ~1800 frames after the start (start-sequence/camera phase, saturates at 0x83). Writing them does not move the HUD "Lap n/3" (tested 0x81 and u16 0x5081, HUD stays 1/3). Do not use for lap.
- No store hits to +0xC8..CA while racing before the sync steps; lap still unmapped.
- Blind and chase-the-AI autopilots (/tmp/mk/auto.py) stay off track (REVERSE sign) so no real lap crossing yet; HUD stayed Lap 1/3 after 4:34.
- Next: need a real lap crossing (teleport player to AI position/heading just before the line, or scripted path), then diff dumps; same for held item (HUD item box).

### Update: lap counter found (read-only)
- Re-run with no input, whole kart array sampled every 150 frames: +0xC9 (copy at +0xFF) of every AI kart steps 0x80 (start line) -> 0x81 (~30 s) -> 0x82 -> 0x83 (finish), one lap per ~1800 frames. So lap = byte - 0x7F, 4 = finished; player 0x7F->0x80 at the start line matches HUD "Lap 1/3". My earlier "in sync" reading was wrong (all karts lap at similar pace).
- HUD digit does not follow a write or a cloned struct (the game redraws it only from its own line-cross event), so the write proof failed; shown read-only as "LAP n OF 3" on the RACE page. +0xA5 steps once at lap 3 start (final-lap flag candidate).
- +0x124 u16 is constant per kart (1 player, 2 kart 1): not lap.

### Held item attempt (2026-12-06): not mapped
- Sampled all kart structs every 30 frames over 15000 frames: only weak candidate is +0x70 (values 0/2/6/7/8 on some AI karts, brief). Writing 2/6/7/1 into the player's +0x70 did not change the HUD item box; cloning AI karts 4-6 onto the player showed an empty box too. Unproven, NOT used in main.lua.
- The player never picked up a box (off-track driving, mirrored position does not trigger pickups). Need a real pickup on the start straight, then diff player struct + OAM.
