# Sword of Mana companion design

The approved mockup combines the Fenix status screen, the ring menu's wood and brass, and Popoi's parchment map. The backdrop is quiet indigo. Cream carries the main text, brass highlights the active control and key numbers, and the HP and MP bars use green and blue. All sprites and map visuals come from the active ROM through the Lua snapshot.

- **Status** uses an uneven two-panel layout. The name and level lead into the portrait, class, and vitals. The attributes, Next EXP, and Lucre sit below. The right-hand ledger lists all nine weapons and eight spirits with their levels. Spacing and fine rules separate the rows within each panel.
- **Weapons and Spirits** use a scrollable list and a wider detail panel. The selected ROM icon sits above the facts on a small, original pixel ring. Changing the selected row switches a nested detail page and preserves the list's scroll position.
- **Items** uses the same layout with live stock, effect text, and feedback from the Use action. Preparations supported by the pack are Chocolump, Honey Elixir, and Magic Walnut. Other items retain the in-game-menu instruction.
- **Map** gives the Notebook the full panel with the live room name over its lower-left edge and zoom keys at the lower right. The landmarks and player position share the zoom transform. The keys stay fixed and their 8×8 pixel symbols are centered.
- **Settings** presents Wide View, Color Ambient, and Game Changes as three rows with their current app states on the right. The gear stays the same size on every page.

Jersey 10 uses 26 dp for page headings, 29 dp for the character name, 18 dp for primary list entries, and 16–17 dp for secondary labels. The list viewport shows seven complete 44 dp rows at the reference size. Bottom tabs are 46 dp tall and the zoom keys are 44 × 44 dp. The native layout is designed for the Thor's 538 × 468 dp companion screen.

## Build and preview

Run `python3 art/design.py` and `python3 art/panels.py` from the pack folder, then compile CSS with `skill/tools/packkit/css.py`. The original frames are generated as fixed-size pixel corners joined by straight CSS rails.

To preview the live values, copy the pack to scratch storage. Run `skill/tools/packkit/run.lua` against a supported ROM and a harness RAM dump with `--page map`, decode the resulting `gfxmock` images with `gfxmock.py`, then render using `skill/preview-pack.sh`. The harness game-menu captures in [ref/harness](ref/harness) are design references. The overview uses a Mana Temple save replay rendered by the GBADuo engine at 1240 × 1079 px.
