# Royal Chronicle 0.7.0: Lady Sia's own look

Only the presentation changed: every page, reading, action and setting of 0.6.1 works as before.

## Drawn from the player's ROM at run time (`siaui.lua`; nothing of the game's art is shipped)

| What | Where (Lady Sia USA, ALDE rev 0) |
|---|---|
| The game's 8 x 16 dialogue font | raw 4bpp, ASCII from `' '`, 64 bytes a glyph, from `0x083DC338` (slots: 1 outline, 4 fill, 5 highlight, 2 shade) |
| The double gold frame | corner, top-edge and left-edge tiles of the framed dialogue portrait at `0x080D1E74` (the game's RLE, decoded with `world.decompress`), flipped for the other sides |

- The backdrop (header box + content window, 240 x 208 GBA px = the 538 x 468 dp screen) and the stage name and tab
  labels in the game's font are `gfx.tilemap` pictures with byte-string tiles (GBA Duo 1.0.5+). On older apps, or
  with **Settings > Decorative rim** off, the stylesheet's CSS frames and a Jacquard title take over.
- Colours are Sia's own sprite palette (gold `#e8c818`, royal navy `#202888`, deep navy `#081058`, warm brown
  `#c87840`), sampled from a save state: the game builds its palettes at run time, so they are not in the ROM as such.
- The environment themes now tint the field and panels of the same royal look (Athorre Castle navy, Elven Garden
  green, Fire Realm ember, Air Kingdom twilight, Water Kingdom teal, Royal Plum purple); the gold frame stays.

## How they were found

A RetroArch save state (gpSP) in Castle: its sprite VRAM still held the last dialogue's portraits and text. The
portrait tiles matched the RLE block at `0x0D1E74` (64 x 64, gold double frame); the text tiles matched raw ROM around
`0x3DD000`, which turned out to be the font.

## Layout

`art/relayout.py` turns the 0.6.1 layout into this one: the brand and HUD rows and the Play page's own header move into
a screen header (Sia's live portrait, stage name, region, HUD), the tab labels become game-font pictures (text as
fallback), and the five pages sit in the frame's content window. Fonts: Jacquard 24 and Jersey 10 (SIL OFL 1.1,
`assets/fonts/OFL.txt`). The unused custom rim pictures (`assets/frame-*.png`) are gone; the rim switch now turns the
ROM frame on and off.

# 0.8.0

## Map (`world.lua`, `M.map`)

The map now shows the level's own art, whole. The game keeps every row of the current level in RAM: layer records at
`0x03006B10` (0x54 bytes each: +0 ROM header with width/height/tile count at +0x10/+0x12/+0x14, +8 row pointers,
+0x18/+0x1C scroll in 1/256 px, +0x3A tile base), rows as runs (bit 15 set: literal tile words follow; clear: a run of
the blank tile). The tiles are in VRAM (hardware records at `0x030069B0 + 0x38 n`: +4 tile address, +8 BG register).
Only the main layer is drawn (see 0.8.1). In the save state (Castle) the level is 150 x 40 tiles, 1200 x 320 px.

- Zooms: 2x and 1x around Sia, and **Level**: the whole level (up to 4096 px a side) letterboxed in the 480 x 264
  viewport. 0.6/0.7's third zoom asked for a 720 px picture, past the app's 512 px limit, and failed.
- A gold frame shows what the GBA screen shows (the camera, from the main layer's scroll).
- Markers are placed by the script for every zoom (Sia at her middle, others at their feet), inside the letterbox.
- The decoded level is cached and read again every 40 draws (broken blocks); the first decode is spread over two
  updates, and the map works on the update after the page's icons, so no update comes near the budget (worst
  ~500k on the Map page, ~230k for the whole level, measured offline with the app's own charges).
- If the level can't be read this way, the old schematic (`M.mapSchematic`) still draws.

## Borders

In 0.7 the ROM frame was drawn on top of everything, so any text that reached a gold line was painted over. Now the
frame is behind, every box keeps clear of its lines, and text clips inside its own box (with an ellipsis where it
must).

## Themes follow the game

**Auto** (the default) picks the theme from the stage being played (`STAGE_THEME` in `main.lua`: per region, stages
1-4, bonus, boss): stone navy for castles and fortifications, green for the village, forest and turtle village, ember
for fire, twilight for air and snow, teal for water and the seaport, plum for the library and the palace. The arrows in
Settings still pick a fixed theme; Auto comes first.

# 0.8.1

The map draws **one layer per `gfx.tilemap` call**, as the pack's earlier versions learned the hard way (several
layers in one call misbehave on devices): only the level's main layer, with the window cut out of the decoded level
first and passed with no cell offset, the same way the simple schematic map is built. The foreground details (a few
beams and edges drawn by a second layer) are left out. Every `gfx.tilemap` call in the pack now passes a single layer;
the offline test refuses more than one. Cost per update: ~210k at 1x, ~140k for the whole level.

# 0.8.2 - the companion went blank after the first stage

**Cause.** The Castle is one of the game's smallest levels (150 x 40 tiles). The ROM's level table goes up to
750 x 120 and 960 x 40. 0.8 read the whole level in one update, which on those levels is 8-15 times the Castle's
work, far past the app's per-update limit (1,000,000 instructions and 25 ms, `script.c`). Past that limit the app
drops the pack's whole screen for that update. The read never finished, so it failed again every update. The Sia
portrait had a smaller version of the same risk: each new animation frame was decoded in one go, and the ROM's
largest frames cost several times a normal one.

**Fix: a work allowance per update.** `main.lua` gives `world.lua` 120,000 instructions' worth of decoding each update
(`world.tick`). Every decoder asks for its estimated cost first (`spend`) and waits for a later update when it's spent.
- **Level map:** read a few rows per update (up to 5,000 cells; about 2.6 s for the biggest level at 15 updates/s,
  0.3 s for the Castle), with "Reading the level... n%" meanwhile. After that it's re-read 1,200 cells per update, so
  broken blocks still show, with no periodic full re-read. An update never both reads and draws the map.
- **Whole-level view:** takes every k-th tile when the level is wider than the app's 256-cell map stride or bigger than
  ~8,000 cells (a 960-wide level failed outright before). The picture is capped at ~60,000 px.
- **Sprites (portrait, icons):** frames over 12,288 px or 8,192 bytes are refused for good (Sia's biggest is 10,304 px),
  broken ones are remembered rather than retried, and the pixel loop uses integer and bitwise operations (2.5 times
  faster). Icons retry each update until all five are drawn.
- **Schematic fallback:** it now draws from the rows already read and does no reading of its own. Outside a level
  (another display mode), the map waits instead of drawing anything.
- Costs measured offline (per-instruction count plus the app's charges for reads and drawing): the worst update
  anywhere is ~295k (the very first update of a session). On the biggest levels: ~250k for the whole-level view,
  ~130k at 1x and 2x. 370 of the ROM's largest Sia frames run through the portrait stay under ~190k.
- The offline test now applies the app's `gfx.tilemap` limits: stride 1-256, a source up to 4096 px, a 1 MB map,
  and a picture up to 512 px. It also caches images the way the app does.

# 0.9.0 - pixel map, real sprites, enemies told apart

## The pixel map

The map is drawn the way the Metroid and Castlevania packs draw theirs: as plain pixel shapes rather than artwork.
Its shapes come from what Sia actually collides with, not from the level art:
- **Collision source:** the game's own test (`0802964C`) gives each tile a collision id (byte `[layer +0x0C][tile]`).
  Ids 4 and up have an 8x8 mask at `[0x03001E24] + 8·id`. Ids 0-3 are passable.
- **Pixel by pixel:** at 2x and 1x the map draws those masks one pixel at a time, with the tile's flips. Solid pixels
  are royal blue. A pale gold line marks every surface Sia can stand on, and a light blue line outlines walls and
  undersides. Scenery she walks through (the castle's back wall) is dim behind, and empty space is night navy.
- **Building it:** tiles are built as they are needed (an atlas of at most 1,024), within the per-update allowance.
  When the allowance runs out, a cell shows as a plain block until a later update draws its outline.
- **Whole-level view:** one block per cell (every k-th cell on big levels), built a few rows per update.
- **ART button:** switches back to the 0.8 level-art map. Both styles draw a single layer per call.

## Real sprites

Every object on the map is its own current animation frame from the ROM, in its palette and flipped as in the game,
at the level's scale at 2x and 1x and a little larger on the whole-level view. A ring in its kind's colour sits under
it: gold for Sia, red for enemies, green for gems, light blue for prisoners, orange dashes for hazards. Hearts, magic
and extra lives show without a ring. The legend counts what is in view.

## Who is an enemy

0.8 marked every actor in the level as an enemy except gems and prisoners. That included moving platforms, levers,
bridge planks, invisible trigger zones and people to talk to (the hooded figure in the Castle is one of these). 0.9
works it out from the ROM instead:
- **Initial state:** a spawned object's first state function comes from the table at `0x083DBA5C`, indexed by the
  type id at descriptor `+0x0A`. That is the routine `08029C6E` uses.
- **Hurt Sia:** a type counts as harmful if its state machine (followed through the state changes stored at
  actor `+0x28`) reaches code that takes a heart from Sia. That code is `08024CF0` (`HP 0x03001E08` minus 1) and the
  contact-damage helpers that call it.
- **Hittable:** separately, a type counts as hittable if its state machine reaches Sia's sword check (`0801B204`).
- **Reviewed by eye:** the 50 types that hurt Sia or can be hit were checked on sprite sheets. Creatures are
  `ENEMY_DESC` (21 types). Harmful things that aren't creatures are `HAZARD_DESC`: falling rocks, spikes, rolling
  wheels and similar. Breakables such as barrels and chests are left out, along with all other scenery.
- **Spawned at run time:** an object that isn't in the level spawn lists (a boss's minions, say) is marked an enemy
  the first time it is in a state that can hurt Sia (`HURT_STATE`, 114 functions). That is remembered for its type.

## Cost

The 64 actor slots are read in one go. Worst update measured offline: ~370k, on the first map draw. Normal updates
are ~150-200k on the map and ~60k elsewhere. The biggest level (750 x 120) takes about 5 s to read the first time.

# 0.9.1 - tabs keep their text, pixel map only, Explore

## Tab text disappearing

The app keeps its last 96 pictures and drops the oldest when a new one arrives, whether or not it is still on
screen (`image_cache_store` in `script.c`; a cache hit doesn't count as use). The pack drew the tab labels, title,
gold frame, HUD icons and sprites once and reused the picture names. After about 96 newer pictures (the map and Sia's
animation make them quickly), the inactive tabs pointed at pictures that were gone. Now every picture keeps its
drawing, and the pack asks the app for it again each update. That costs only the hashing when the picture is still
cached, and redraws it when it was dropped (`siaui.text`, `siaui.backdrop`, `world.renderFrame`; icons and portrait
every update). The offline test now drops pictures the way the app does. After 500 updates of play, no picture on
screen is missing.

## Pixel map only

The Art option is gone. The map has three modes:
- **2X and 1X:** follow Sia.
- **EXPLORE:** the whole level inside the app's zoomable box (`"zoom": {"min":1,"max":16,"state":"mapz"}`). Pinch to
  zoom; once zoomed in, drag with one finger to move around. The − / + / FIT buttons step the zoom; FIT shows the
  whole level again.

## How Explore is built

- **Pieces:** the level is cut into pieces of at most 256 x 256 picture px (24 at most), each one gfx.tilemap call
  with one layer. They are pixel-exact when the whole level fits in about 1.2 Mpx. Bigger levels draw 2-3 level px a
  picture px, one block per cell.
- **Building:** a piece is built a few rows an update, within the allowance, and appears as soon as it is done. The
  Castle takes about 2 s, the biggest level about 6 s. Four pieces are asked for again each update, so the app keeps
  them.
- **Objects:** Sia, enemies, gems, prisoners and the GBA-screen frame sit inside the box and move with the map. The
  script reads the zoom (`ui.mapz`, set when the fingers lift) and sizes the sprites so they show at true size once
  zoomed in that far, never under half size and never over 1.5x. Ring and frame lines stay 2 px on screen.

## Cost

Worst update: about 335,000 instructions (building the biggest level). Explore at rest is about 110,000.
