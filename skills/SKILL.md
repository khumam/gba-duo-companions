---
name: gbaduo-companion-pack-design
description: Use when adding a companion for a new game (from the player's ROM and save: headless harness, screenshots of the game's menus, memory map with the autofind address finder, ROM text and tables), or when creating, restyling or reviewing any GBADuo companion pack (manifest.json, layout.json, style.css, main.lua, assets) for a GBA/GBC game — choosing a visual style, building the screen layout, making it interactive (tap-to-detail, popups, equip, settings pills), adding Wide view / Ambient / markers through game.lua (metatile, layered and chunked 8bpp worlds, map-edge clamp, margin sprites), fitting any screen size, or deciding where sprites and icons come from (shipped PNGs, the player's ROM at runtime via gfx.*, or art drawn in code). Distilled from the Pokémon, Zelda Minish Cap, Golden Sun and Mega Man Zero packs and the app's current engine docs.
---

# GBADuo Companion Pack Design

## Overview

A pack is a screen description for the Thor's second display (~538 × 468 dp, landscape).
`layout.json` is structure, `style.css` is look, `main.lua` reads game memory and returns
the values to show, `game.lua` (optional) improves the game's own picture (Wide view, Ambient
colour, HUD hiding), `assets/` holds fonts and images. This skill is the general method; it was
derived by reading the finished packs side by side and tracks the engine docs
(the GBA Duo app repo's `docs-packs/*.md`, the source of truth when they disagree).

**A good pack is attractive, interactive and alive**: it looks like the game's own menu, every tile
answers a tap, the numbers move, and the picture beside it can be widened and graded by the pack.
Aim for all three, not just a read-only stat sheet.

**Core principle: take the look from the game itself.** Every good pack copies one
screen of its game (FireRed's Bag window, Golden Sun's save list, Minish Cap's pause
menu) and rebuilds it in CSS. The sprites then come from the same source, so UI and art
agree. Generic "dark dashboard" packs read as foreign next to the game.

## Files in this skill (all one level, read as needed)

| File | Read it when |
|---|---|
| `pack-anatomy.md` | Starting a pack: folder layout, manifest, the Lua → layout contract, build pipeline, per-pack comparison |
| `sprites-and-assets.md` | Deciding where every image comes from and how to size/style it (the three strategies, CSS recipes, `gfx.*` API, fallbacks) |
| `visual-styles.md` | Picking or analysing a look: palettes, fonts, frames, nav, per-game style recipes |
| `ui-principle.md` | Designing or polishing any pack's screen: the dual-screen companion rules (one job per screen, no labels under icons, one surface, 60/30/10 contrast, fat-thumb targets) and, at the end, how they land in a GBADuo pack (centred big nav, icon-only tabs that don't jump, cropped maps, calm backgrounds, Clean by default, the game-window bento with no 1:1 twin windows and full windows, the game's own sprites on every main page) with a polish checklist |
| `layout-snippets.md` | Writing `layout.json`: skeleton, hero plaque, stat plaque, icon rows, owned/locked, settings pills, tap-to-popup |
| `interactive-and-game-script.md` | Making it interactive and alive: detail pages, popups, equip, reserved actions (WIDE / COLOR / permission), `game.lua` (`wide`, `ambient`, markers, HUD), memory writes, responsive CSS, limits, plus lessons from the Golden Sun and Emerald packs |
| `docs-site-and-simulator.md` | The public docs page map, the browser simulator vs `preview-pack.sh`, and details the docs state that are easy to miss (snapshot built-ins, sandbox, `values`, hardcore mode, version gates) |
| `docs/*.md` | A copy of the public GBA Duo docs, bundled in this skill: `first-pack`, `layout`, `styling`, `pages`, `lua`, `game-script`, `wide-view`, `settings`, `install`, `games`, `import-packs`, `index`. The full engine reference; read the one matching the feature, don't load all |
| `theme-forest.css`, `art-kit-forest.mjs` | The ornate fantasy-forest design system (parchment/gold/moss, SVG→PNG art kit) |
| `preview-pack.sh`, `PreviewRender.kt` | Render every page with the app's real engine on this Mac (no device), then analyse the PNGs |
| `overview-sheet.py` | Tile a pack's screenshots into one labelled overview PNG (how to make it: "Overview sheet" below) |
| `tools/` | `README.md` first: the toolkit (harness/play.py, ramdiff, textfind, gfxfind, packkit/run.lua, css.py, overview.sh), `autofind/` (one command that finds and proves addresses, see `autofind/AUTOFIND.md`) and finding addresses (`log()`, `gba-harness.c`, `ramsearch.py`, store/DMA/BIOS tracing), and the generators run on finished packs: `navkit.py` / `navkit_pokemon.py` (movable nav + Options row), `pixel_theme.py` / `apply_pixel_css.py` (Pokémon pixel-art restyle) |

Engine details (selectors, properties, units, script limits) are in `docs/` (a bundled copy of the public docs; see
`docs-site-and-simulator.md` for the page map) and in the GBA Duo app repo's
`docs-packs/`; read them when a
property or hook isn't covered here, and don't duplicate them.

## Workflow (the recipe every new pack follows)

Tools for each step are in `tools/` (`tools/README.md`, section 0). The Castlevania trilogy, Zelda: A Link to the
Past, FFVI and Metroid packs are worked examples (each pack's `NOTES.md` lists its addresses and how they were found).

1. **Get the ROM and, ideally, a late-game save** from the player (they put them in `~/Downloads/rom`). **The save
   is only for searching memory addresses**; the pack must never depend on it (see "Live, never save-gated" below). Build the
   harness (`tools/harness/build.sh`), boot with the save (`tools/harness/play.py`) and write a `base.steps` that
   reaches the field. A late save shows every item, list and menu filled in; an early one leaves gaps you'll have
   to fill by writing RAM.
2. **Screenshot the game's own menu screens**, every page and sub-page, into `art/ref/`. The pack is built **like
   these screens**: same panels, same order, same colours, same labels and fonts as close as the bundled fonts get.
   Sample the palette from the frames (`:root` tokens). Put the reference next to your render before calling it done.
3. **Map the memory**: run `tools/autofind` first ("Finding addresses with autofind" below), then do by hand only what
   it could not prove (`tools/README.md` steps 3-6): the save block, every value the menus show, the ROM's name and
   stat tables, the EXP curve. Prove each address by writing it and screenshotting the game's screen.
4. **Pages = the game's menu pages, in the game's order**, cycled by left / right plates at the bottom
   (`< PREV | PAGE + pips | NEXT >`, like the Pokemon / FFVI packs), plus a page the game has elsewhere when it
   helps (the castle / world map from the SELECT or L map screen). Build `layout.json` from `art/layout.py`, CSS
   from `art/style.src.css` in `ap` units (248 x 216 grid, nav at 190ap; `tools/packkit/css.py`), art from
   `art/ui.py` (Pillow, original pixel art in the sampled palette, sized in whole ap per pixel).
5. **Make it interactive and alive** (the player asked for this on every pack):
   - every row is tappable and opens its detail or links to the page that owns it (an enemy's soul -> Soul Set);
   - taps that change the game where safe (`memory-write`, formatVersion 3): equip, set souls / cards / books,
     use healing items, toggle relics / abilities, rebind buttons, a quick HEAL; update the game's derived totals
     too when the game only recomputes them in its own menu, or say so on screen;
   - live alerts: a banner when a soul / card / relic / item is found or a level gained (diff the flags tick to tick,
     ignore big jumps from loading a save), tap to open it;
   - previews like the game's (before -> after stats when picking gear).
6. **No spoilers**: names of bosses not beaten, items / upgrades not found, Dark-World-style places not reached and
   "next objective" lines are shown as `?????????` (one fixed length) until earned. Read ROM text, never ship it.
7. **Verify** offline (`tools/packkit/run.lua`: `update()` per page, `--act` for writes), replay the writes in the
   harness and screenshot the game's screens, then `skills/preview-pack.sh` (no warnings) and look at every page next
   to `art/ref/`.
8. **Overview + notes**: `tools/packkit/overview.sh PACK pages` writes `overview/<pack-id>-overview.png` (repo
   convention); include alert / state variants as extra tiles. Write `NOTES.md` (ROM / RAM tables, what was checked
   where, what's not done). Not device-tested = say so.
9. **Release** (when the player asks): bump `version`, zip without `art/`, `screenshoots/`, `NOTES.md`,
   `scenarios.yaml`, `preview-data.json`; add to `companions.json` and the README; set `minAppVersion` for newer features.

### Finding addresses with autofind (step 3, every new pack)

One command finds and proves RAM addresses (u8/u16/u32) from a `scenarios.yaml` at the pack root; the file is also the
record of how each value was found, so the next agent (or a second region) does not start over. Full reference:
`tools/autofind/AUTOFIND.md`; example: `tools/autofind/scenarios.example.yaml`. Run from this repo's root with
`python3 -I skills/tools/autofind/autofind.py`, harness at `/tmp/h/gba-harness` (build it first).

1. `init <pack> --rom ... --save ...` writes the template. Fill it from what the **game's screen shows**: `boot.steps`
   and `boot.ready` (a RAM gate that means "playing", never a save flag), `states` (the menu that shows the value:
   `from` + `steps`), and `fields` (`name`, `type` u8/u16/u32, `known` = the number on screen, `range`, `read_in`).
   Take `known` from screenshots of the menu you booted into; give `range` that **contains** `known`.
2. `run <pack>` (about 10 s). Read the report: `proven` (identity + the game reads it + a write sticks, stable),
   `likely`, `ambiguous` (several candidates, or two fields share one value), `not-found`. A field says what to add:
   a second `known`, a `probes` action that changes only that field (spend, heal, equip), a different `read_in`.
3. If the game saves in a way you can drive, add `save.menu` (`from: boot`, the button `steps` of START > Save > Yes,
   found with `play.py` screenshots). autofind then writes a different value into every candidate, lets the game save
   itself and reads the `.sav`: a value that lands in the file at the offset that held `known` is identity proof
   without any checksum. Other `save` keys: `view` (`sav inspect FILE` says `swap8` / `xor:0xNN`), `ram` (auto: it
   finds where the game keeps a copy of the save in RAM and uses it to cut floods; set `{offset, addr, length}` when
   the report lists several copies), `checksum` (`sav checksum-find <pack>` asks the game when a patched save is
   rejected).
4. Mirrors: games often save from a copy a fixed distance from the variable they play on (Boktai +0x800, Mega Man
   Battle Network 5 zenny `0x0200299C` and `0x020060CC`). The report lists both; **write both** in the pack's writes,
   read the one that moves live. autofind learns that distance and prints it (`saved copy sits +0x800 ...`).
5. `export <pack>` merges the proven fields into `gamedata.json`; `--status likely` includes the likely ones. What stays
   `ambiguous` goes back to the manual tools, with the candidate list as the start, not from zero.
6. Keep `scenarios.yaml` in the pack folder (it is excluded from the release zip, like `NOTES.md`) and copy the proven
   addresses and the report's open items into `NOTES.md`.

Party / slot games: list the same field for two neighbouring members (Arche and Claus level, HP, ...). autofind learns
the record stride from the fields it proves and uses it to settle the ones that share a value (all level 26), Tales of
Phantasia needed that. Keep `known` values different per member where the game shows different ones.

Checks that bit: two fields with the same `known` (HP = max HP) cannot be told apart by values, give them different
values or a probe; an HP the game recomputes on save never reaches the `.sav` (BN5), so a save round trip proves
zenny / items, not HP; derived values show `derived` (writes revert), read-only is fine for display; per-game
details (Save-menu steps, key, view) belong in that pack's `scenarios.yaml`, never in the tool.

### Lessons from the 2026-11 packs (engine and tooling)

| Problem | Fix |
|---|---|
| `"$list.0.field"` (index in a binding path) shows nothing | return plain fields from Lua (`orb1`, `pend0`) |
| A box sized only by `bindStyle` height collapses (map cells drew as lines) | fixed `height` in CSS, or a child box that has the height; `left` / `top` / `width` from `bindStyle` work |
| An image placed inside a list ignores `bindStyle` left/top | use a `box` for positioned list items |
| Silkscreen has no `%` (shows `Z`), no arrows | put numbers with `%` in Jersey; write arrows as `v > < ^` |
| A text outside `.page` (an overlay banner) falls back to the system font | set `font-family` on the overlay itself |
| An image whose PNG size differs from its CSS box is letterboxed / offset | draw every frame PNG at exactly its CSS size (generate windows from layout.py) |
| `preview-pack.sh --data` with a relative path renders nothing | pass an absolute path |
| Preview data merged from several pages: a later page's defaults overwrite an earlier page's state | keep per-page keys distinct, or render that page from its own data file |
| 16-bit write to an odd address goes one byte early | write the bytes singly |
| Harness `keys` leaves the key held for later `run`s | always release (`keys 0 1`); `play.py` does it |
| Game recomputes stats only in its own menu | after a gear write also write the totals with the game's formula (checked against its arrows), else say "pause to refresh" or keep that page read-only |
| A worn item is / isn't counted in the bag | check per game (Aria counts it, CotM doesn't) before adjusting counts |
| The game ignores the player's save (title shows New Game only) | read the SRAM directory: slots may be marked empty while the data is intact (Fire Emblem); rebuild the entries + checksums in a scratch copy, never in the player's file |
| ROM-drawn icons have the wrong colours | one sheet can use several palettes (FE items vs weapon / affinity symbols): match an icon's on-screen colours to ROM palettes (fire-emblem NOTES.md) |
| Previews can't show `gfx:` images | `run.lua` records gfx calls, `packkit/gfxmock.py` draws them into `assets/_preview` |
| `preview-pack.sh` clicks a map's - / + zoom keys as if they were the nav (a nav with only 2 buttons ties with them), so the map renders zoomed | pass `--nav <nav container class>` (e.g. `--nav navbar`); parts of the container that aren't buttons are skipped |
| Names that aren't in any text table (Knight of Lodis: `0x81 nn` in the name = a picture of the whole name in ROM) | find the draw routine (Thumb `cmp rX, #0x81` near the name table's literal), read its glyph index + tile base, draw each name with `gfx.sprite` (one 8x16 part per column) and size the image with `bindStyle` width from Lua |
| An icon's OBJ palette isn't in any table | page through the game's own lists in the harness, dumping OAM (`vram:`) each page, match each icon's tiles to the ROM and record the palette bank per id (Knight of Lodis `ICON_BANK`) |
| A game's text is compressed (Battle Network 2 mail headers are one LZ77 block) | `lz77(addr)` in Lua returns the block as a string; `run.lua` implements it for offline tests. Find the block by scanning every 0x10 header in the ROM for an encoded phrase (decompress without the gfx `size % 32` rule) |
| A value the menu shows never changes when written (BN2 ATTACK / RAPID / CHARGE) | it's a copy the game rebuilds from other state: read it for display, don't offer a write |
| A pack's art is compressed in a format the app can't read (PMD AT4PX portraits, RGBA palettes) | unpack it in Lua and pass `tiles` / `palette` to `gfx.decode` / `gfx.sprite` as byte strings (app 1.0.5+, `pcall` fallback); run.lua carries them as `hex:` for gfxmock.py |
| A world map bigger than 256 px in a format the app can't read (PMD: AT-packed tiles + two 64 x 64 maps) | unpack it in Lua a slice a tick (budget!), then draw 240 x 160 quarters with `gfx.tilemap` from byte strings (app 1.0.5+), each layer its own image (base `opaque`), placed in a fixed-size box; dots as positioned boxes in a list that is itself `position: absolute` over the whole map (a list with no height makes `top: %` collapse) |
| A live dungeon / automap in RAM (PMD: 56 x 32 tiles with visited flags) | build a 4bpp picture in Lua (one cell = 4 x 4 px, edges where a neighbour isn't walkable), `gfx.decode` it from a string only when the tiles' signature changes; entities as positioned dots; copy the game's own map rules from the decomp (what shows when) |
| A whole-area map the game keeps in RAM as plain BG tilemaps (Battle Network: map struct + block of 3 u16 tilemaps, tiles in VRAM) | find it by tracing who writes the BG's IWRAM/VRAM buffer (`play.py raw:watch_LO_HI` + `raw:wdump`, then capstone), draw it with `gfx.tilemap{ layers, scale }`; check the field is up by finding a piece of the BG buffer in the RAM tilemap (menus that reuse the BGs fail it); `play.py vram:` now saves `.io` and `run.lua --vram` serves VRAM / palette / I/O, `gfxmock.py --ram --vram` draws it |
| `run.lua` says nothing about the 1M-instruction budget | `--ticks N` runs update() N times and prints each tick's cost the way the app counts it (mem.read and gfx mock work excluded) |
| A face built from a sprite sheet (FE portraits) | `gfx.decode` the whole sheet, then show blocks of it in `overflow: hidden` boxes with negative offsets |

## Live, never save-gated (every pack, learned 2026-12-02)

The player's `.sav` exists to **find memory addresses**, nothing else. The people using the pack start a brand-new
game with no save file, and a pack that shows data only after the first save looks broken (stuck waiting screen,
empty pages on OPEN). Rules:

1. **The pack is live from the moment the game starts.** It runs from the first frame and switches the waiting
   screen to the pages **as soon as the data shows up in RAM**. The waiting screen is only for "the game has no data
   yet" (title, file select, intro before the game builds its state), never for "the player hasn't saved".
2. **Never gate on a save.** Don't make `ready` depend on a stamp or flag that only a save or a load writes:
   `"ROCKMANEXE2"` / `"TOGQST02"` style magic strings, a "file loaded" flag (Drill Dozer's `INGAME` is 0 in a new
   game), a checksum, the SRAM mirror, or a save-slot index. Gate on **sanity of live values** instead: HP > 0 and
   <= max, a roster with at least one plausible unit, a party whose names and HP read as valid. Also don't over-check
   fields that hold flag bits in a new game (FF2's hero id byte is `0x41` / `0x88` there): check the name and HP.
3. **Test the new-game case every time**, with **no `--save`**: `play.py --rom game.gba --out run w600 st ...` through
   the title, file select, "New Game" and the first scene, `dump:` at the title and at every step after it, then
   `run.lua ROM dump.bin`. Required: **waiting at the title, ready once the game is playing**. Then repeat with the
   player's save to check a Continue still works. Put the new-game steps in `art/harness/newgame.steps`.
4. If a value truly isn't in RAM until the first save (Drill Dozer's file block), show the honest default (zeros,
   full energy) once the game is clearly running (latch "started" on a scene counter that leaves 0), not the waiting screen.
5. Write the new-game result in the pack's `NOTES.md` (what the title and the intro read), next to the address table.

## Previewing without the device

`skills/preview-pack.sh <pack-dir>` runs the **actual** `gbaduo` engine (CssParser,
StyleResolver, CompanionTree, CompanionScreen) under Robolectric at the Thor's size
(1240 × 1080 px, 369 dpi = 538 × 468 dp; renders 1079 px tall from dp rounding), so layout, fonts, CSS
and sprites look the way they do on the device. Needs JDK 17 and a checkout of the
[GBA Duo app repo](https://github.com/khumam/gba-duo) (`--app DIR` or `$GBADUO_APP_DIR`; the script's default is a sibling folder named `gbaduo`); ~25 s after the first run. It copies
`PreviewRender.kt` into the app's tests for the run and deletes it again (app repo stays clean).

```sh
skills/preview-pack.sh golden-sun-companion                       # → golden-sun-companion/preview/
skills/preview-pack.sh pokemon-firered-minimal-companion --pages battle,detail --no-tall
skills/preview-pack.sh zelda-the-minish-cap-companion --nav dock --data preview-data.json --out /tmp/z
```

| Output | Meaning |
|---|---|
| `screen-<n>.png` | Page after clicking nav button *n*, at device size |
| `screen-<page>.png` | `--pages` entries: pages the script opens itself (battle, detail), shown with the same data |
| `tall-<n>.png` | Same on a 538 × 1400 dp canvas: shows overflow and what is clipped |
| `report.txt` | CSS / layout / tree / `ui` warnings, nav button count, image sizes |

Rules for a faithful preview:

- `preview-data.json` must mirror `update()`'s return, **including every state** you style
  (low HP, locked, empty list, selected row). Use a second file (`--data`) per state.
- The nav is auto-detected as the biggest group of tappable siblings; pass `--nav <class>`
  when that guesses wrong (report.txt shows the count: Golden Sun 3, Zelda 4, FireRed 6).
- `gfx:` images (ROM-drawn) can't render without a ROM: put `asset:` fallbacks in the preview
  data (Zelda then shows its `?` placeholders) and verify those on the device.
- Fonts and `asset:` images come from the pack folder, so this also catches 404ing `@font-face`
  paths and a wrong `src`.
- Keep `preview/` out of the release zip (`-x 'preview/*'`).

### Overview sheet (all pages on one image)

For a review, give the person one sheet per pack instead of a pile of PNGs: every page as a labelled tile in a
grid, 3 across, page name above each tile. `skills/overview-sheet.py` makes it.

1. Render the pages you want. `--pages` takes the page names from the layout (`pages` widget), and the nav
   auto-detect can miss, so list them. Render `--no-tall` unless you need the tall shots:
   `skills/preview-pack.sh <pack> --out /tmp/<pack> --no-tall --pages map,party,detail,bag,dex,battle`
2. Copy the PNGs into one folder named after the page, dropping `screen-`, skipping the numbered ones the kit
   writes for the pager (`screen-0.png` ...): `screen-dex.png` becomes `shots/dex.png`.
3. A state the kit can't reach by navigation (a typed search, a hint bubble, a popup) is a second render with a
   copy of the data file: put the state in the data (the entries that match, `searching: true`) and set the UI keys
   with `"ui": {"set": {"dexQuery": "mu"}}`, then `--data <that file> --pages dex` and save it as `dex-search.png`.
   Note `ui` in a data file must be the `{"set": {...}}` form, or the page renders empty.
4. `python3 skills/overview-sheet.py shots --out shots-overview.png`. Options: `--order a,b,c` (tile order,
   default map, party, detail, bag, dex, dex-search, trainer, options, battle, battle-detail; pages not listed
   are added alphabetically), `--cols 3`, `--tile 420x366` (keep the Thor's 1240:1080 ratio).

Read the sheet before handing it over: a blank tile means the data file lacks what that page binds, not that the
pack is broken (this caught an empty Summary page once). When removing the scratch renders, guard the variables
(`rm -rf "${S:?}/${p:?}"`): Claude Code blocks an `rm -rf $VAR` that could expand to `/`.

### Analysing the render (checklist)

Open each PNG (Read tool, or compare with the Thor screenshot in `screenshoots/`) and check:

1. Warnings: `report.txt` empty of `WARN`. Unknown property/value = silent no-op on device.
2. Clipping and overflow at the bottom/right edges; compare `screen-*` to `tall-*`.
3. Text: not wrapped or truncated, readable contrast, font actually loaded (not the fallback).
4. Sprites: crisp (integer scale), centred in slots, no stretched aspect ratio.
5. States: selected nav item, locked/owned, low HP, empty list each look intentional.
6. Spacing consistent across pages (same padding, gaps, header height).
7. Fidelity to the reference game screen: put them side by side.

## Design rules that held across all packs

The polish rules from the 2026-11-25 pass (nav, tab bar, maps, background, default style) are in `ui-principle.md`,
section "In GBADuo packs": check a pack against its checklist before calling it done.

- **Attractive first glance.** One focal hero per page (the map, the party leader, the equipped
  items), a consistent frame/header height, and a clear accent colour for "current"/"owned".
- **Every tile is tappable or obviously not.** If it looks like a button it opens something
  (detail page, popup, equip) and has a `:pressed` style; static info uses a flat style.
- **Offer the app's features.** If the pack has `wide()` it needs a WIDE pill; with `ambient()`,
  a COLOR pill; with `memory-write`, a GAME CHANGES pill (reserved actions, no Lua needed).
- **Adapt to the screen.** Grids with `repeat(auto-fill, minmax())`, sizes with `clamp()`, and an
  `@media (orientation: portrait)` rule for the nav. Don't hard-code 538 px.
- **One screen, 3–7 pages.** A persistent nav (bottom tab bar, right-side dock, or header
  tabs) switches pages; each page is one job (party, bag, map, quest).
- **Waiting screen first.** `ready=false` until the save is loaded (title screens hold
  garbage in RAM). Show game title + short line, never an empty screen.
- **Show what's missing.** Locked/unowned items stay visible at 0.25–0.55 opacity or as
  an empty socket; owned ones get colour or a gold rim.
- **Numbers distinct from labels:** a second font/weight, colour, or a text-shadow.
- **Tokens, not literals.** Declare colours in `:root`; per-item colours via
  `bindStyle: {"--c": "{color}"}` and `var(--c)` in CSS.
- **State as classes.** `classIf` for `on`, `low`, `down`, `locked`, `selected`;
  never rebuild structure per state.
- **Fonts: the game's face, PokeDaisy's sizes.** Each pack uses the font that matches its game; sizes follow the
  cap-height table in `ui-principle.md` (labels ~5 ap, headers ~6.5 ap, never below 4 ap). Pixel fonts keep
  `white-space: nowrap` and whole device pixels.
- **Sprites are pixel art:** `image { image-rendering: pixelated }` and sized in whole
  device pixels (see `sprites-and-assets.md`). Smooth art (SVG-rendered) opts out with
  `image-rendering: auto`.
- **Fonts:** one `.ttf` per `@font-face`, path relative to the pack root. Reused so far:
  Jersey 10 (all three packs), Press Start 2P, Silkscreen. Declaring one file under two
  family names is the cheap way to get a "bold" slot.

## Engine gotchas seen in these packs

| Gotcha | Fix |
|---|---|
| `flex: 1 1 0` drops the whole declaration | write `flex: 1` |
| `background-size: 100% 100%` falls back to bitmap size | fixed px size, or `cover`/`contain` |
| `background-color` plus a gradient on `.hero` etc. | gradient goes in `background` / `background-image`; colour is the fallback |
| `button` ignores a `text` attribute | give it a `text` child |
| No `@keyframes`, filters, radial gradients, pseudo-elements, multiple shadows/backgrounds | bake into PNG, one `box-shadow`; move things with `transition` + a class from `classIf` |
| `min(50%, 300px)` drops the declaration (can't mix `%` and px) | `calc()` or `clamp()` with px, or `min(50%, 80%)` |
| `padding` in `%`, `grid-template-areas`, sibling combinators, attribute selectors | not supported: use px/`gap`, row-major grid, extra classes |
| A tap on a hidden / `opacity: 0` box falls through | intended; fade popups with `opacity` + `pointer-events` |
| Writes work only inside an `onClick` action (or `frame()` for HUD-style hooks) | do the write in `actions.*`; `update()` can't write |
| A wrong `wide()` world just hides the margins | log `view.match` behind a `DEBUG` flag; calibrate camera lag |
| Absolute-positioned ornaments land on the wrong box | parent needs `position: relative` |
| Layout can't compare values | compute booleans/strings in Lua (`navParty`, `hasWild`, `low`) |
| `gfx.*` result gone after cache eviction | call it every tick; keep only the args in Lua |
| 8-digit hex in CSS | CSS order `#rrggbbaa`, not Android `#aarrggbb` |
| `gameScript` / `memory-write` need newer manifests | `formatVersion` 4 for `gameScript`, 3 for `permissions`; older apps refuse the pack |

## Common mistakes

- **Waiting for a save.** `ready` that needs a magic string, "file loaded" flag or any value a save writes: the pack
  stays on the waiting screen in a new game (hit Drill Dozer, MMBN2/3, Tactics Ogre, FF Dawn of Souls). See "Live, never save-gated".
- Hunting addresses by hand before running `tools/autofind`: it proves most fields in seconds and records how in
  `scenarios.yaml`. Search by hand only what its report leaves `ambiguous` / `not-found`.
- Copying the forest theme onto a game that doesn't look like a forest. The forest
  system (`theme-forest.css`) is one example; the method is "sample the game's UI".
- Shipping third-party sprites when the ROM can draw them (legal risk, bigger zip).
  Prefer `gfx.*` when the addresses are findable; ship PNGs only when they aren't
  (FireRed's PokeAPI sprites are the existing exception, credited in the README).
- Guessing addresses for another region. EU/US/JP differ; keep a table keyed by
  `game.code .. "." .. game.version` and fall back to drawn art for unknown codes.
- No `probe()`. Any ROM sharing the game code (other revisions, translations, romhacks)
  then gets garbage numbers. Define `probe()` to return `false, "why"` for builds the pack
  can't read; the app shows that message and keeps game.lua off. See `docs/lua.md#probe`.
  It needs an app release with `game`/`probe` (set `minAppVersion`; older apps have no
  `game` global).
- A read-only pack with no detail pages, popups or settings: the player sees numbers they could
  read in the game. Add at least one tap-through and the WIDE/COLOR pills if the pack supports them.
- Adding `wide()` / `ambient()` but no button for it (the app has no menu entry for them).
- Heavy `ambient()` grades (strong tint, vignette > 0.4) that fight the game's palette.
- Writing `layout.json` by hand when it repeats (dock on every page): generate it from
  `art/layout.mjs`, as the Pokémon packs do.
