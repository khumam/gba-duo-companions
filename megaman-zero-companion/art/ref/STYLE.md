# Mega Man Zero — style reference (rebuild 2026-12-01)

Screens from the game (AZCE) in the headless harness with the player's save (file Lv.S 3:56'36), 3x.

| File | Screen | What the pack takes from it |
|---|---|---|
| `pause-status.png`, `pause-main-select.png`, `pause-element-select.png`, `weapon-stars.png` | pause: STATUS | dark brown grid floor, gold-edged plates (MAIN / SUB / ELEMENT), silver ZERO / LEVEL plates, black icon slots, the green chosen plate, weapon names + stars, the message bar |
| `pause-elf-list.png`, `elf-detail.png` | pause: ELF LIST | teal panels (not used yet: elves are an open item) |
| `pause-option.png` | pause: OPTION | |
| `stage-hud.png` | in a stage | the vertical life bar = MISSION's life column |
| `file-select.png`, `title.png` | | |
| `palette.png` | sampled colours | `:root` in `art/style.src.css` |

## Rules

- Surface: `#291008` with a `#3d200c` grid every 8 px. Windows: dark fill, 1 px gold edge, square corners.
- Labels: Silkscreen Bold capitals in light gold; values in Jersey 10, white with a dark shadow; plate values navy.
- Accent: the pause screen's green (chosen weapon, MAIN badge, open tab). Gold-brown for SUB. Red only for low life.
- Bento (ui-principle 7): STATUS = hero (portrait 2x + uneven ZERO / LEVEL plates) + equip window, beside code name /
  play time / crystal of three different heights; MISSION = tall life bar + uneven 3:2 / 2:3 stat pairs.
- Art: Zero's portrait is drawn from the player's ROM (`gfx.sprite`); weapon icons are original pixel art (`art/ui.py`).
