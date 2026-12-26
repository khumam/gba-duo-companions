# The Eternal Duelist Soul

The reference is the USA game running in mGBA. The pack's windows are the game's own menu screens, built from the
ROM's tiles, sprites, palettes and fonts, at the game's pixel positions (1 game px = 5 device px on the Thor).

- **Deck Edit**: cobalt stone wall, card list in the game's font with the little card backs, art tucked under the
  stone frame, attribute and type icons, ATK / DEF, level stars, and the cyan Trunk / MainDeck / SideDeck strip with
  the box on its right.
- **Battle**: the field's sandstone, the striped Life Point counters, the hand with the finger cursor, then the
  selected card's art, name and kind.
- **Record**: the Duel Score screen with its portraits and green digits.
- **Calendar**: the game's board, month name, day marks, striped cursor, gold arrows and the event text on the wood.
- **Card view**: the card's frame and art at full size beside its text, with the owned copies underneath.
- **Tab bar**: navy with blue keys; the open page is yellow with an orange edge, like the game's selection.

The bar, the pager and the waiting screen are the pack's own, in the game's colours and font. Nothing from the game
is shipped: only the Jersey 10 font (search box and notices). `python3 art/layout.py` rewrites `layout.json`.
