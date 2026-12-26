# Mega Man Battle Network 2 — style reference

Screens taken from the game (Europe, AM2P) in the headless harness with the player's save, 3x. The pack copies
them; check every page next to them before calling a change done.

| File | Screen | What the pack takes from it |
|---|---|---|
| `pet-menu.png` | START: the PET menu | the page order (Folder, Subchips, Library, MegaMan, Mail, Key Items, Network), the tab words |
| `folder.png`, `folder-menu.png`, `folder2-equipped.png` | Folder | Fldr1 / Fldr2 with the orange E, chip rows: icon, name, element square, code, MB |
| `library.png`, `library-unseen.png` | Library | chip card (name, picture, element + attack, text), numbered rows with red stars, `?` for unseen |
| `megaman.png`, `megaman-style.png` | MegaMan | HP box with green rim, STYLE + version, ATTACK / RAPID / CHARGE green pips on slate |
| `mail.png`, `mail-read.png` | Mail | sender + subject rows, newest first |
| `key-items.png`, `subchips.png` | Key Items, Subchips | names in columns, note window under the list, `5/5` counts |
| `network.png`, `title.png` | Network, title | Chips total |
| `palette.png` | sampled colours | the `:root` tokens in `art/style.src.css` |

## Rules

- **Surface:** the PET's dark slate `#313939` with a fine grid (`#4a5a63`, 8 px), never a gradient.
- **Title bar:** slate `#5a6b6b`, cream lettering `#e7e7ad` centred, one orange tag at the right (`PA.Memo` style).
- **Windows:** cream `#fff7ce`, rows alternate with `#efe7c6`, dark edge, 2 px corners. The chip card is the dark
  box with the picture (64 x 56, 1:1), as on the Library screen.
- **Accent:** the green arrow cursor (`#21ad10` / `#52ef21`) marks the chosen row and the open tab; the power pips
  use the same green. Orange only for the title tag and the folder's E mark.
- **Elements:** a small square in the element's colour (none = black, Heat orange-red, Aqua blue, Elec yellow,
  Wood green), as the Folder screen shows them.
- **Art from the ROM:** chip icons, pictures and every name / text are read from the player's ROM at run time.
