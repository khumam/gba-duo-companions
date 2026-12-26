# Chain of Memories companion

The screen is the game's pause menu carried onto the second display. Each page is the matching menu screen:
slanted title plate with the cobalt rail, teal windows with pill labels, Review Decks' tabbed deck windows and
card tray, Map Cards' value strips and coloured description window, the striped World Map, and the battle HUD's
crown cards and black value discs. References: `art/ref/`.

- 248 x 216 grid, one unit per game pixel. Art is drawn at 1x, sprites at whole multiples.
- The game shades with bands and bevels, so this pack does too (a deliberate exception to the flat-fill rule).
- Font: original 7 px pixel caps with a one-pixel shadow.
- Bottom tabs are the menu's pointed pills: red when chosen, navy otherwise, dim Battle outside a fight.
  The order is Status, Decks, Cards, Map, Battle.
- ROM art (Sora, cards, mini cards, map tiles, the card hand) is drawn at run time; `assets/` holds only
  original drawings.
