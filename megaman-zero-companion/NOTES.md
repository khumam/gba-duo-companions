# Mega Man Zero companion: notes

0.5.0, rebuilt from scratch 2026-12-01 (design, layout, CSS, art and main.lua; `game.lua` Wide view kept as it was).
AZCE (USA / Europe). Built from `ROMs/Mega Man Zero (USA, Europe).gba` + `Mega Man Zero (USA) (Wii U Virtual Console).sav`
(file 1 Lv.S 3:56'36; file 2 Lv.F, cleared once = New Game+). **Not device-tested.**
The 0.4.2 files are backed up in the session scratchpad (`mmzbak/`); git has them too.

Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py . && python3 ../skill/tools/packkit/readability.py .`

## Harness

`play.py --rom z.gba --save z.sav  w900 st w200 a w300 a w300 x60a w200 x60a w200 d w30 d w30 a w120 x6a w300`:
CONTINUE, file 1, through the ending-of-mission scene, save to the empty 3rd slot (the harness works on a copy), field.
START = pause (STATUS); R / L cycle OPTION / ELF LIST. `d` at the title picks NEW GAME (don't).

## RAM

| Address | What | Proven by |
|---|---|---|
| `0x0202B600` | Zero's entity; +0x0C vtable 0x08598000-0x0859A000 while a stage (or the base) runs; +0x2C life (16 = full) | 0.1 notes, dump |
| `0x0202A560` | the loaded file, save-slot layout (save offset = RAM offset); `0x02022B20` points at +0x70 | save bytes match |
| +0x70 | lives ("ZERO x8") | zeroing -> x0; write 4 -> x4 |
| +0x78 | play time, u32 frames | counter +600 / 600 frames; 852205 = 3:56'43 |
| `0x0202B674` | the run's copy (same layout); the pause screen reads these | zero-scan with the pause screen open |
| +0xA4 | rank 0 F .. 6 S | 0 -> LEVEL F |
| +0xA5 | code name, index from the END of the ROM list | 0 -> HUNTER (5 = IMMORTAL) |
| +0xB4 | weapons owned (bits) | zeroing the group hid MAIN / SUB / ELEMENT |
| +0xB6 / +0xB7 | MAIN / SUB weapon 0 Buster 1 Saber 2 Rod 3 Boomerang | writes switch pause screen + HUD |
| +0xC0..C3 | weapon levels; stars = level + base (Buster +2 of 4, Saber +3 of 7, Rod +1 of 5, Boomerang +1 of 3) | each value 0..4 written and read off the stars |
| `0x0202B79E` | crystals u16 | write 57 -> CRYSTAL 57 |

## ROM

| Address | What |
|---|---|
| `0x080C9120` | 20 code names, ASCII ("MASTER" .. "HUNTER") |
| `0x082F5A94` + pal `0x082FDB34` | Zero's pause portrait, 2D sheet 32 tiles a row, 7 x 4 tiles |

## Interactive

ARSENAL: tap a weapon -> detail; SET MAIN / SET SUB (memory-write behind GAME CHANGES) write MAIN / SUB, swapping when the
weapon sits in the other slot, as the game does (replayed in the harness: pause screen + HUD follow). MISSION: live life
bar, this run's time / hits / lowest life, RESET RUN. Alerts: rank up, extra life. Settings: WIDE VIEW, GAME CHANGES.

## Open

- Equipped element (+0xC4/C5 writes didn't move it) and elements owned; ELF LIST (three tabs of elves, names/texts are
  in a custom font, the save keeps bitfields at +0x80 / +0xD0); max life with Nurse elves (shown as max(16, seen)).
- Weapon icons are original art (the ROM's icon sheet layout wasn't worked out).
- Device test; Wide view unchanged from 0.4.2.

## 2026-12-01: fuller windows

The player found the bento windows empty. Same windows, colours and layout; inside them: values 22-32 ap and centred,
plus a second line of real data: code-name rank ("TITLE 15 OF 20"), weapons and stars owned under PLAY TIME, a crystal
icon, stars beside MAIN / SUB, bigger weapon rows and detail (big stars, "EQUIPPED AS MAIN"), stage state + LIFE
beside the lives on MISSION, and a subtitle on RESET RUN.
