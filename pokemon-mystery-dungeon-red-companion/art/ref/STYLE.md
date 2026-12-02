# Pokémon Mystery Dungeon: Red Rescue Team: style reference (2026-12-01)

Screens from the European ROM (B24P) in the headless harness with the player's save (team Leoni, Italian), 3x.

| File | Screen | What the pack takes from it |
|---|---|---|
| `main-menu.png` | base menu (B) | navy window + rounded pink frame with a black edge, the menu words, cyan points |
| `team-member-menu.png`, `identikit-stats.png`, `identikit-features.png` | Squadra > member | the title tab on the window's top edge, stat rows ("Attacco/Difesa 60/ 42"), yellow type names |
| `moves.png` | Mosse | green move names, the underline that links moves |
| `toolbox.png`, `toolbox-after-store.png` | Strumenti | the green-framed Toolbox ("Portastrumenti A") |
| `iq-skills.png`, `others.png`, `team-base.png` | IQ list, Altro, the base room | the base's dark red floor = the pack's surface |
| `title.png`, `continue-summary.png` | title, Continua | the blue-framed variant (not used) |
| `palette.png` | sampled colours | `:root` in `art/style.src.css` |

## Rules

- Surface: the base floor `#4a1810`. Windows: navy `#214a6b`, 2 ap pink frame `#ff73c6`, 4 ap corners, 1 ap black edge.
- A page title is the game's title tab: a small window sitting on the top edge of the window below.
- Text white (Jersey 10); numbers cyan, type names yellow, moves green, held items green, notes orange: the game's colours.
- Accent: cyan + the white cursor triangle mark the open tab and the chosen row, as the cursor does in the game.
- Words come from the game's language (EN / DE / FR / IT / ES), names and texts from the ROM.
- Bento (ui-principle 7): TEAM = hero 4 : stats 5, then full-width moves and message; ITEMS = Toolbox 2 : Storage 3;
  BASE = rank column 3 : money / bank / friends column 2, jobs 2 : play time 3.
