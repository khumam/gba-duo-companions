# Mega Man Battle Network 3 Blue — style reference

Screens taken from the game (USA, A3XE) in the headless harness with the player's save, 3x.

| File | Screen | What the pack takes from it |
|---|---|---|
| `pet-menu.png` | START: the PET menu | page order (Chipfolr, SubChip, Library, MegaMan, E-mail, Key Item, Comm.) |
| `folder.png`, `folder-menu.png`, `folder-edit.png`, `pack.png`, `appr-folder.png` | Chip Folder | grey title strip with white capitals, silver list, icon + name + element + code + yellow MB, Fldr1 / Fldr2 / ApprFldr, chip card |
| `library.png` | Library | numbered rows with yellow stars, chip card with picture, code / number + attack |
| `megaman.png`, `navi-customizer.png` | MegaMan | dark grid with teal lines (the pack's backdrop), HP box, style name |
| `email.png`, `email-read.png` | E-mail | numbered mails newest first, sender + subject |
| `key-item.png`, `subchip.png` | Key Item, SubChip | item names, subchip counts |
| `network.png`, `title.png` | Comm., title | |
| `palette.png` | sampled colours | the `:root` tokens in `art/style.src.css` |

## Rules

- **Surface:** the MegaMan / Navi Customizer screen's dark grey `#5a5a5a` with a teal grid (`#4a7a63`, 8 px).
- **Title strip:** grey `#7b7b7b`, white capitals at the left ("CHIP FOLDER"), orange tag at the right like "EQUIPPED".
- **Panels:** silver `#adadad`, alternate rows `#a0a0a0`, white lettering with a near-black shadow, as the game outlines it.
  Chip text goes in a white "NAVIGATOR"-style window with dark text and a small dark label.
- **Accent:** the green arrow cursor on the chosen row. Yellow only for MB and counts, orange only for the title tag.
- **Tab bar:** Battle Network 1's (user, 2026-12-01): slate panel, orange top edge, yellow open word + green cursor.
- **Art from the ROM:** chip icons (BG palette bank 7 of the Folder screen), pictures and all text.
