# Tactics Ogre: The Knight of Lodis — style reference

Screens in this folder were taken from the game (USA, ATOE) in the headless harness with the player's save, 3x.
The pack copies them; check every page next to them before calling a change done.

| File | Screen | What the pack takes from it |
|---|---|---|
| `organize.png`, `organize-mp.png` | Organize (R > Organize on the world map) | ARMY page: grid of unit slots, the chosen one lit, the others dimmed; vertical blue HP gauge; "MEMBER" tag |
| `data-screen.png`, `data-emblems.png` | START: DATA on a unit | UNIT page: name / class / No., Lv + EXP, STR INT AGI, HP / MP bars, EQUIP. and TALENT windows with POW |
| `item-list.png` | Organize > Item | ITEMS page: kind tabs, rows icon + name + PHYSICAL + EQP./ALL (equipped count in red) |
| `spell-list.png` | Organize > Spell | SPELLS page: element dot + name + POW + EQP./ALL |
| `supply-list.png` | Organize > Expendables | SUPPLY page |
| `world-map.png` | World map | status bar: place, WAR FUNDS ... GOTH |
| `ring-menu.png`, `class-change.png`, `load-slots.png`, `title.png` | other menus | waiting card, colours |
| `palette.png` | sampled colours | the `:root` tokens in `art/style.src.css` |

## Rules

- **Surface:** olive cloth `#6f7346` brushed with short `/` strokes (`#807f46`, `#63673d`). Quiet, never a gradient.
- **Windows:** pale-yellow parchment `#ffff8c` with `#dee78c` strokes and a few `#ffffef` lit pixels, 1 px ink edge
  `#101008`, 3 px rounded corners, a 1 px cloth-dark drop to the lower right. No window inside a window.
- **Tags:** every window is named by a black chip (`EQUIP.`, `TALENT`, `POW`, `WAR FUNDS`) in bold caps
  (Silkscreen Bold here), light text.
- **Selection = light:** the chosen unit / item / tab is lit parchment with an ink edge; everything else is the
  dimmed slot `#a5ad63`. That light is the one accent. Gold `#f7f739` only for the Lv. / EXP labels and the alert.
- **Text:** ink on parchment. Names and numbers in Jersey 10 (the closest to the game's tall face), labels in
  Silkscreen Bold. HP blue `#5263ff`, MP pink `#ff94b5`, SP green, with an ink shadow, as the game draws them.
- **Art from the ROM, 1:1:** item icons (16 x 16) and the long names the game draws as pictures ("Circlet of Wisdom")
  come from the player's ROM at run time, one GBA pixel = 1 ap, never scaled by a fraction.
