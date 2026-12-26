# Drill Dozer — style reference

Screens taken from the game (USA, V49E) in the headless harness with the player's save (File 1, complete), 3x.

| File | Screen | What the pack takes from it |
|---|---|---|
| `trailer-menu.png` | Red Dozer Trailer menu (Map / Equipment / Treasures / Save) | page order; the pale-blue bar with purple words = tab bar |
| `equipment.png`, `equipment-hardbit.png`, `equipment-help.png` | Equipment | red label pills + icon + light-blue value pills, energy tank pips, Jill art, "Red Dozer Trailer" tag |
| `treasures.png`, `treasure-detail.png`, `treasures-missing.png` | Treasures | white list window with green edge, orange number badges, big picture, dark-red text window, `???` for missing |
| `map.png`, `map-area2.png`, `map-stage.png` | Map | area / stage names |
| `title.png`, `file-select.png`, `stage-hud.png` | title, files, a stage | waiting card colours |
| `palette.png` | sampled colours | the `:root` tokens in `art/style.src.css` |

## Rules

- **Surface:** orange `#ffad18` with soft pink / peach rings sweeping in from the left (baked into `assets/ui/rings.png`).
- **Windows:** the red hero window (Jill), the peach stats window, white list windows with a green edge, the dark-red
  message window with cream text at the bottom of every page, as in the game.
- **Pills:** red label pill with white letters + the item icon from the ROM + light-blue value pill.
- **Accent:** the blue title tag (`#398cc6`): page tag, open tab, chosen treasure / stage, alert banner.
- **Bento (ui-principle 7):** Equipment = tall hero (86 ap) + stats window + an uneven pair (Treasures 3 : Stages 2);
  Treasures = list window + narrower detail window. No twins.
- **No spoilers:** missing treasures show `?` and `???????????` (no picture), as the game hides them.
