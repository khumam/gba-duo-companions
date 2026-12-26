---
name: dual-screen-companion-ui
description: Design and refactor Nintendo DS / 3DS-style dual-screen companion interfaces and game overlays. Eliminates cluttered "AI dashboard" layouts in favor of authentic, diegetic, tactile bottom-screen controls built for 0.2-second peripheral glances and thumb muscle memory.
---

# Dual-Screen Companion UI Skill

Use this skill whenever designing, auditing, or refactoring a second-screen companion UI, emulator touch overlay, or game HUD inspired by Nintendo DS, Nintendo 3DS, or minimalist diegetic game interfaces (e.g., *Ocarina of Time 3D*, *A Link Between Worlds*, *Castlevania: Dawn of Sorrow*, *Breath of the Wild*).

## Core Design Philosophy

A game companion screen is **not a web analytics dashboard**—it is a **tactile game controller**. Because the player's eyes stay locked on the primary screen 90% of the time, the companion screen must prioritize peripheral readability, spatial muscle memory, and physical button feel over dense information display.

---

## The 5 Non-Negotiable Rules

### 1. One Screen, One Job
* **80% Hero Widget Rule:** Dedicate at least 80% of the viewport to a single primary task (e.g., *either* an interactive Quick-Equip Grid *or* a Live Dungeon Map—never both fighting for space).
* **Chunky Edge Tabs:** One full-width bar of large, thumb-accessible tabs along the bottom (or side) edge: **up to 5 page tabs, then a More button and a Settings gear** (7 targets at most). Less-used pages live on the More page, never as extra tabs. *(Changed 2026-11-30 after PokeDaisy; previously "2–3 tabs".)*
* **Intentional Dead Space:** Leave breathing room around the outer perimeter to act as a visual frame that draws the eye immediately to interactive targets.

### 2. Murder the Text Labels
* **Zero Labels Under Grid Icons:** Never place text labels (e.g., "Health Potion", "Hookshot", "Poké Ball") beneath recognizable item sprites. **Exception: launcher tiles** (big icon tiles that open a page, like a More page's BOXES / NUZLOCKE / CARD) carry one short uppercase word under the icon.
* **Isolate Text to One Zone:** If item names or descriptions are needed, display them in *one* dedicated inspection pane or a temporary press-and-hold banner—never inside grid tiles.
* **Badges Over Sentences:** Replace verbose status strings (`"Equipped to Slot A"`, `"HP: 14 of 20"`) with compact corner badges (`A`, `B`, `L`, `R`, `14/20`). **Exception: Options / Settings pages**, where each setting may have one short grey caption line under it ("The pace with FF off, kept per game").

### 3. One Unified Physical Surface (No Nested Cards)
* **Diegetic Container:** Frame the entire viewport as a single physical artifact from the target game's universe (e.g., weathered parchment, carved stone tablet, Pokédex bezel, dark Sheikah slate).
* **Flat Pixel Art:** Use solid fills, hard pixel-aligned outlines, and sharp or stepped corners. Use the game palette and preserve sprite pixels with nearest-neighbor rendering. Do not use emboss, bevels, directional edge highlights, inset shadows, or drop shadows on pixel-art panels and controls, including in baked PNG frames.
* **Flat Slots:** Define slots with a quiet solid fill and a simple outline. Keep the surface visually unified.

* **Unequal Content Columns:** Use visibly different widths for side-by-side content panes. Give the primary pane more space, such as **2:1** for a list and its detail or **3:2** when both need room.
* **Distinct Panel Sizes Across the Page:** Give each standalone content box its own footprint. Check both horizontal rows and vertical stacks, including boxes separated by another section. Repeated controls such as navigation tabs, list rows and inventory slots use consistent sizing within their component.

### 4. The 60 / 30 / 10 Contrast Budget
* **60% Quiet Surface:** Deep charcoal, dark navy, or muted ROM-sampled earth tone that recedes visually.
* **30% Subtle Structure:** Low-opacity hairline dividers, flat slot fills, and dimmed/silhouette states for locked items (`35%–50%` opacity).
* **10% Active Signal:** **One** high-saturation accent color (electric cyan, 3DS gold, or crimson) reserved exclusively for the active cursor, equipped items, or critical alerts.

### 5. Fat-Thumb Ergonomics & Tactile Snap
* **3 to 5 Columns Max:** Keep interactive grids chunky (`3–5` columns wide) with generous internal padding (`10px–14px` around each sprite) so players never mis-tap mid-combat.
* **Compact type with generous tap targets:** Use the cap-height scale in section 6. Keep text compact within the control and size the hit area independently.
* **Outer Thumb Zones:** Place high-frequency interactive triggers along the outer left and right columns within natural thumb arc; reserve the center for passive telemetry.
* **Pixel Cadence:** Use an immediate fill or outline change for pressed and selected states. Keep bounds fixed so controls stay aligned.

---

## Anti-Patterns ("AI Slop" Checklist)

Reject and refactor any layout exhibiting these traits:
- [ ] **Information Dumps:** Displaying stats, inventories, maps, quest logs, and button hints all on one screen simultaneously.
- [ ] **Card-in-Card Nesting:** Wrapping every stat group in glowing borders, rounded SaaS cards, or heavy drop shadows.
- [ ] **Redundant Text:** Labeling self-explanatory game icons or writing full explanatory sentences in a HUD.
- [ ] **Equal-Weight Noise:** Giving inactive buttons bright borders, gradients, or neon glows so nothing stands out.
- [ ] **Tiny Touch Targets:** Cramming 7+ columns of tiny icons onto a touch viewport.

---

## Reference CSS Patterns

### Style A: Tactile 16-Bit / 3DS Handheld Frame
```css
:root {
  --surface-base: #1c1915;
  --slot-well: #2a241d;
  --slot-border: #4a3f33;
  --accent-active: #ffd84d; /* 3DS Selection Gold */
}

.companion-shell {
  image-rendering: pixelated;
  background-color: var(--surface-base);
  border: 12px solid transparent;
  border-image: url("assets/frame-9slice.png") 12 fill stretch;
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 10px;
  padding: 16px;
}

.tactile-slot {
  position: relative;
  aspect-ratio: 1 / 1;
  background: var(--slot-well);
  border: 2px solid var(--slot-border);
  display: grid;
  place-items: center;
  padding: 12px;
}

.tactile-slot:active,
.tactile-slot.is-equipped {
  background: #3d3325;
  border-color: var(--accent-active);
}

.tactile-slot.is-locked img {
  filter: brightness(0) invert(0.25);
  opacity: 0.45;
}

.slot-badge {
  position: absolute;
  top: 4px;
  right: 4px;
  font-size: 11px;
  font-weight: 800;
  color: var(--surface-base);
  background: var(--accent-active);
  padding: 1px 4px;
}
```

### Style B: Techno-Minimalist Slate (Sheikah / BotW)
```css
:root {
  --bg-canvas: #0b0d0c;
  --slot-bg: rgba(255, 255, 255, 0.03);
  --border-muted: rgba(226, 222, 211, 0.22);
  --text-warm: #eae4d3;
  --accent-cyan: #3cd3fc;
}

.slate-layout {
  display: grid;
  grid-template-columns: 1.4fr 1fr;
  background: var(--bg-canvas);
  color: var(--text-warm);
  font-family: "Nunito Sans", system-ui, sans-serif;
  font-style: italic;
}

.slate-grid {
  display: grid;
  grid-template-columns: repeat(5, 1fr);
  gap: 8px;
  padding: 16px;
}

.slate-slot {
  aspect-ratio: 1 / 1;
  background: var(--slot-bg);
  border: 1px solid var(--border-muted);
  display: grid;
  place-items: center;
  padding: 10px;
  transition: transform 0.1s ease, border-color 0.1s ease;
}

.slate-slot.is-selected {
  border: 2px solid var(--accent-cyan);
  background: rgba(60, 211, 252, 0.08);
}

.slate-inspector {
  border-left: 2px solid var(--accent-cyan);
  padding: 20px;
}
```

---

## Agent Audit & Refactoring Workflow

When asked to review or simplify an existing companion UI:
1. **Identify the Primary Job:** State the single main action of the screen and move secondary widgets into 2–3 edge tabs.
2. **Purge Text & Nested Containers:** Strip all text labels from grid tiles and remove borders/shadows from inactive containers.
3. **Sample the Game's Diegetic Identity:** Match the background material, palette, and border framing to an authentic in-universe object from the target game.
4. **Enforce Grid Ergonomics:** Resize touch targets to a 3–5 column layout with clear `:active` tactile feedback and a strict 60/30/10 contrast budget.
---

## In GBADuo packs: the rules made concrete

The rules above are general; this is how they land in a GBADuo pack, taken from the polish pass on the Castlevania
trilogy, Oracle of Ages and Minish Cap (companions commit `b0d40e0`, 2026-11-25). Read with `SKILL.md` (engine gotchas)
and `layout-snippets.md`. A polish pass changes **size, spacing and navigation only**: each pack keeps its own frames,
palette and fonts (its design identity). Do one pack as a pilot, show it, then the rest.

### The engine is not a browser: translate the CSS above

| Above | In a pack |
|---|---|
| `:active` for pressed | `:pressed` (`:active` is the *selected tab* in this engine) |
| `filter: brightness(0)` for locked | `opacity: 0.35`–`0.5`, or a darker `color` / ROM-drawn silhouette (`filter` is skipped) |
| `border-image` 9-slice | a frame PNG drawn at exactly its CSS size (`art/*.py`), as a background image or an `image` behind the content |
| `transition: ... steps(2)` | plain `transition` on `opacity`, `color`, `background-color`, `transform`, `width`, `height` |
| `px` everywhere | `ap` units from `art/style.src.css` (`tools/packkit/css.py`), so the layout scales to the screen |

### 1. Navigation: big, centred, every page one tap away

- The default nav is the **bottom tab bar** (PokeDaisy, 2026-11-30): one row across the full width, at most **5 page
  tabs + a More (grid) button + a Settings (gear) button**. All tabs are the same width; More and Settings are square
  icon buttons at the right end. Pages beyond 5 go on the More page as launcher tiles (see "Patterns from PokeDaisy").
  An L / R pager (FFTA) or side plates are still fine when they copy the game's own menu.
- **Every game gets its own nav style** (user, 2026-11-30). The rule fixes only the structure (<= 5 tabs, More, gear,
  the open tab marked by the accent); how the bar looks comes from that game's own menus: a command window with a
  selection band (Fire Emblem), leather straps (Mario & Luigi), the pause screen's plates (FFVI, Golden Sun), word
  pills in the menu's colour (Mother 3, Harvest Moon). Never paste one pack's bar into another. A pass may also change
  text sizes, fonts within the game's look, and spacing, not only the nav.
- The candidate nav styles with their trade-offs are in section 9 (catalogue); start there when a pack's bar feels generic.
- **The Settings gear is the same icon in every pack:** `skills/assets/cog.svg`, made into the pack's PNG with
  `python3 skills/tools/packkit/svgicon.py skills/assets/cog.svg PACK/assets/img/gear.png --color <the game's text colour>`
  (72 px, flat fill), shown at about 32 px with `image-rendering: auto`.
- **No settings, no gear.** A pack with nothing to set (no `gameScript` for Wide / Ambient, no `memory-write` for
  the GAME CHANGES switch, no options of its own) leaves the gear out rather than show an empty page.

- The nav column (side plates, pillar slabs, menu rows) is **centred vertically** (`justify-content: center`), no
  `padding-top` pushing it toward the top.
- Plates are tall enough to hit with a thumb: about **25–28 ap** high. Use the tab-label cap height in section 6,
  adjusting the nominal font size to the face. Keep the plate height when the font size comes down.
- **Options is a regular page in the nav** (its own slab / plate / tab), never a hidden plate somewhere else. It holds
  the style switch and the WIDE / COLOR / GAME CHANGES rows.
- A label too long for the plate gets a `long` class with a smaller font (`label.length > 6 ? "vslab long" : "vslab"`),
  not a wider plate: all plates stay the same size.

### 2. Tab bar: labels or icons, no jumping

- Tabs may be **short uppercase words** (PARTY, DEX, MAP, BAG, GUIDE; PokeDaisy) or **icons only**. With words, the
  open tab is marked by the **accent colour on its label** (PokeDaisy: red text, same plate), not a bigger plate.
  Words are the default up to 5 tabs; icons when the words don't fit.
- Icon-only tabs: the page name lives in the page header, not under the icon.
- Idle icon about **24 px at 50% opacity**, the open tab about **31 px at full opacity** with its accent underline.
- **Nothing moves when a tab opens**: the open tab keeps the idle width (no `.tab.on { width: ... }`), and idle tabs
  hold an empty underline-sized box (`.tab-line-space`) so the icon stays at the same height.
- An alert is a small dot in the tab's top-right corner (`.tab-dot`), not a label.

### 3. Maps fill their frame

- Crop the drawn map to its **content bounds**: the bounding box of every room / visited cell plus one column and row
  for the right and bottom walls (`gamemap.lua` `M.bounds`), so there's no empty margin inside the frame.
- Size the map box to exactly the cropped grid (`width` / `height` = cells x cell size, `flex-shrink: 0`) and centre it
  in the window; shrink the glyph / cell size rather than clip.
- Offset every marker (the "you are here" square, pins) by the crop origin, and hide it when it falls outside
  (`on = on and cx >= x0 and ...`).

### 4. Quiet surface (the 60%)

- Backgrounds are the game's own colour with a **gentle** gradient: 2–5 close stops (`#00006b -> #000063`), no slide
  into near-black at the bottom. Bands of the game's palette are fine if neighbouring bands are close in value.

### 5. Default look and switches

- When a pack has two styles (its identity style and a flat Clean one), it **starts in Clean** at every launch
  (`local clean = (ui.style ~= "stone")`); the identity style is one tap away on the Options page. UI state isn't
  remembered between launches.
- Text that only existed for a removed element goes with it: delete its `readability.css` letter-spacing lines too.

### 6. Patterns from PokeDaisy (2026-11-30)

Reference screens: `references/pokedaisy/` (bottom screen of the PokeDaisy companion app with Emerald, every tab and
sub-page). It is the best-feeling dual-screen companion we've seen; these patterns are now part of the principle.

- **Keep typography compact.** Use a face that matches the game and start at the lower end of the scale below.
  Use PokeDaisy's Thor measurements as size references (`references/pokedaisy/`, 1 ap = 5 device px).
  Measure **rendered capital-letter height**, since the same CSS `font-size` produces different apparent sizes in different fonts.

  | Text | Target cap height |
  |---|---|
  | Page title | 6–7 ap |
  | Tab labels, card names, list rows, setting labels and regular values | 5–5.5 ap |
  | Captions and secondary information | 4–4.5 ap |
  | One focal number, such as HP or LP | 7–9 ap |

  Treat the upper end of each range as its ceiling. Reserve 7–9 ap for one focal number on the page. Keep everyday
  labels and values at their own scale, even in wide panels. Use contrast and spacing to show hierarchy. Keep rendered
  cap height at **4 ap or higher** (about 9 dp on Thor), and size the button's tap target independently of its text.
  Convert to nominal `font-size` using the face's cap ratio (about 0.6 for Jersey 10 and 0.7 for Silkscreen and Press
  Start). Check at the Thor size and the smallest supported viewport in `preview-pack.sh`, including long names,
  large numbers and multi-line descriptions. Let text wrap or scroll at a readable size when it needs more room.
- **One surface, windows from the game.** A quiet game-coloured backdrop (Emerald's olive with fine horizontal
  stripes) and content in the **game's own text window**: cream fill, dark double border. Inside a window, rows are
  separated by **dashed hairlines**, never by nested boxes.
- **Two panes, not a dashboard.** A narrow left column (summary counts, filters, or a column of group buttons) and
  one wide right pane with the content (Dex, Guide, Settings). The left column is the page's own secondary nav: chunky
  stacked buttons, the open one in the accent colour.
- **One accent, used the same way everywhere.** Red for: the open tab, the selected group, section headings inside
  a window (TOWNS & CITIES, TO DO, COMPANION), and values (ON / OFF / 2x / BUTTONS). Everything else is dark ink on
  cream.
- **Settings rows.** Label on the left in caps, value right-aligned in the accent, a grey caption line under it, an
  optional small `NEW` badge after the label, a `>` at the right edge when the row opens a sub-page. Grouped by
  headings, with group buttons on the left.
- **Empty states keep the shape.** An empty party shows its six empty flat slots; an empty bag says "No items"
  inside its window; a feature that needs setup says what to do in one or two sentences with one big button
  (Nuzlocke: TURN ON; Achievements: where to sign in). Never a blank page.
- **Hero fills the frame.** The Map tab is the map edge to edge, with small overlay buttons in its corners (PLACES)
  and the current place in a game-style window on top (LITTLEROOT TOWN). Places opens as a list page with a back
  arrow in the header.
- **Spoilers on demand.** The Guide lists hints with a right-aligned `HINT` / `ANSWER` tag; the text shows only when
  tapped. Use it for objectives and puzzle help (with the `?????????` rule for names not reached).
- **Detail pages.** A row opens a detail page with sub-tabs across the top (INFO / EVOLVE / AREA / MOVES), and big
  coloured square buttons in the bottom thumb corners: previous / next on the left, back on the right, with the
  position (`1 / 202`) between them.
- **Copy the game's own screens** when the game has one: the PC box and the Trainer Card are drawn as in the game.
- **The More page.** A grid of big launcher tiles (icon + one word: BOXES, NUZLOCKE, CARD, STATES, CHEEVOS) and a
  short note with a `TAB BAR` button that lets the player choose which pages sit on the bar.
- **Header status.** The Settings header shows the game and the battery (`EMERALD  76%`) at the right: one line,
  only on Settings.

### 7. Game-window bento (Tactics Ogre, 2026-12-01)

A status or detail page may be split into **2–4 windows of different sizes** on the quiet surface, when the game's own
screen is built that way (a data sheet, a status screen). It looks like a bento box, but it isn't the usual bento grid:
the windows are the game's own windows, and where each sits and how big it is comes from a real screen in `art/ref/`.
The Tactics Ogre pack's UNIT page is the first worked example (the game's Data screen).

```
 Tactics Ogre UNIT page             a varied 3-block page              a varied 4-block page
 +-----------------------------+    +------------------+----------+    +-------+---------------------+
 | < name / No.      class   > |    |                  |  narrow  |    | tall  |  wide strip         |
 +-----------------------------+    |   hero window    |  window  |    | side  +-----------+---------+
 | elem  Lv/EXP | STR  | HP/MP |    |   (2/3 width)    +----------+    | window|  window   | small   |
 +--------------+----+--+------+    |                  |  small   |    |       |  (wide)   |         |
 | EQUIP.            | TALENT  |    +------------------+----------+    +-------+-----------+---------+
 +-------------------+---------+
```

- **The layout comes from the game.** Copy each block's place and proportion from a reference screen. Never invent a
  grid just to fill space.
- **Set column weights by use.** Content columns use unequal widths, even when they have different heights. A
  list and its detail can use **2:1**, as in the Chain of Memories deck and card mockups. Use **3:2** when the
  secondary pane needs more room. Give the larger pane to the content the player reads or taps most.
- **Vary window footprints across the page.** Give stacked windows clearly different heights and use a mix of
  wide, narrow, tall and short windows as the content calls for. Each width-and-height combination belongs to one
  standalone content window per page.
- **Hierarchy:** a full-width strip for identity (name, class, place, < > stepping), a band for the main numbers, then
  1–2 lower windows for lists. The biggest window holds what is tapped most.
- **One job per window**, named by the game's own tag style (`EQUIP.`, `TALENT`, `WAR FUNDS`): a label, not a sentence.
- **Windows never nest.** Inside a window, rows are split by spacing or hairlines, never by boxes.
- **Selection is light, not colour:** the chosen tile or tab is the lit version of the window, the rest dimmed. Any second
  accent is only for alerts.
- **Fixed rhythm:** one gap (3 ap), one edge and corner style, and window heights that fit whole rows, so nothing is cut mid-line.
- **Not for every page.** List pages stay "two panes" (one list window + one detail window, also unequal widths). Use the
  bento for status / detail / summary pages: a unit's data sheet, the hero's sheet, a trainer card, an army overview.

- **Full windows.** Give each window enough real content for its size. Use the cap-height scale in section 6, and add
  a relevant second line, sprite or value where there is room (the code name's place in the list, "4 weapons, 18/19 stars",
  "LIFE 5 / 16"). A label stranded in a corner above a large empty area reads as unfinished.
- **Size each window to its contents.** Let short lists, details, and empty states end after their last row.
  Keep roomy windows for content that needs it, and scroll long lists within the available height.
  Review each window in populated and sparse states. Use meaningful game data or artwork where it helps.

#### 7b. A big window gets big content (2026-12-01)

Use the extra room in a tall or wide window for meaningful content at the compact type scale. Add a sprite of who
it belongs to (the Felicity Bank's Persian beside the savings, the leader's sprite beside the rank), a total, the best
or latest entry ("Best Azzurro Lv. 94"), or a count of what's inside ("Members 1"). Mega Man Zero's STATUS page is the model:
the portrait, CODE NAME with its place in the list, PLAY TIME with the weapon count under it. Look at every window in the
render: if a third of it is empty floor, it isn't done. (Mystery Dungeon BASE, 2026-12-01: Bank and the rank window had a
small number over blank space.)

```
 before                               after
 +-------------------+--------+       +-------------------+---------+
 |  (sprite)         | Money  |       | (sprite)  Leader  | Money   |
 |                   | 0      |       |           Giallo  | 0       |
 |  Lucario Rank     +--------+       |  Lucario Rank     +---------+
 |  16025 pts        | Bank   |       |  16,025 pts       | Bank (P)|
 |  [##########]     | 87910  |       |  [##########]     | 87,910  |
 |                   |        |       |  Top rank         | Total.. |
 +-------------------+--------+       +-------------------+---------+
```

#### 7c. Distinct content panel sizes across a page

Avoid 1:1 content columns and duplicate width-and-height combinations among standalone content panels anywhere on a
page. Apply the same check to both horizontal rows and vertical stacks. Navigation tabs, list rows and icon slots
are repeated components and keep consistent sizing.
- In a vertical stack, **break the rhythm**: turn one of the full-width boxes into an uneven pair side by side (the list
  2 : the description 3), so the stack alternates strip / pair / strip.
- If two boxes in a stack must keep the same direction, they **differ in the other dimension**: stacked full-width boxes
  get clearly different heights (not 38 vs 34 ap, more like 1 : 2); side-by-side boxes get different widths (3 : 2, 2 : 1).
- An alert banner counts: when it shows, it is one more full-width strip, so the boxes above it should be pairs.
- Consecutive pairs mirror their weights (hero 5 : stats 4, then moves 2 : text 3) so the seams don't line up into a grid.

```
 before (Mystery Dungeon TEAM + alert)     after
 +---------------+-----------+             +---------------+-----------+
 | hero          | stats     |             | hero          | stats     |
 +---------------+-----------+             +---------+-----+-----------+
 | moves (2 x 2, full width) |             | moves   | move's text      |
 +---------------------------+             | (list)  | (wider)          |
 | move's text (full width)  |             |         |                  |
 +---------------------------+             +---------+------------------+
 | alert: Lucario Rank!      |             | alert: Lucario Rank!       |
 +---------------------------+             +----------------------------+
```

### 8. The game's own sprites (2026-12-01)

Every pack shows **graphics drawn from the player's ROM**: the hero's portrait or sprite, the party, items, weapons,
icons, the map. They are what makes a companion look like *that* game and not a recoloured template; a page of text
windows in the right colours is still generic. Pages without a single sprite from the game are not done.

- **At least one real game graphic on every main page,** and the focal one on the hero / detail window: the selected
  character's portrait, the equipped weapon's icon, the item's icon in its row, the rank badge.
- **Drawn at runtime from the ROM** with `gfx.*` (or from VRAM / OAM while the game shows it), never shipped as PNGs.
  Pixel-perfect, whole-number scale, the game's own palette.
- **When the art is compressed in a format the engine can't read** (Mystery Dungeon's AT4PX portraits, RGBA palettes),
  find out first and say so: decode it offline to prove it works, then add engine support (or read it from VRAM when the
  game has it loaded) rather than leaving the pack without sprites. Drawn originals are a stopgap, and NOTES.md says so.
- **Missing or not-yet-earned things** stay as a silhouette or `?` in the same slot (no spoilers), so the grid keeps
  its shape.

### 9. Nav style catalogue (Tales of Phantasia mockups, 2026-12-22)

The bottom bar of a pack should not be a generic row of plates (section 1: every game gets its own nav style). These are
the candidates mocked up for Tales of Phantasia, with the game's window palette (window `#5ab4f6`, edge `#d8ffff` top /
left and `#2f6fd0` bottom / right, selected navy `#2e5dbb`, label yellow `#fff35a`, Press Start 2P). Pick the one that
copies something **that game's own menu already shows**, then redraw it in that game's palette. All keep the structure
from section 1: <= 5 page tabs + a square gear, the open tab marked by colour, every page one tap away.

| # | Name | Look | Open tab is marked by | Cost / watch out |
|---|------|------|-----------------------|------------------|
| 1 | Command window | one shared window, words spread across it (the game's "Equip Remve Best" header) | yellow word + glove pointer at its left | closest to the game; glove sprite only on the open tab |
| 2 | Icon plates | one plate per tab, icon only | navy plate + yellow icon | no labels (section 2: name goes in the page header); less readable at a glance |
| 3 | Folder tabs | tabs hang from the page window above | tab fuses with the page (same colour, no seam), others darker | shows the page relation best; needs the page window's bottom edge open |
| 4 | Raised plates | separate plates, the open one taller | navy fill + gold corner diamonds | busiest; the taller plate breaks "nothing moves" (section 2): draw all plates at the tall height and show idle ones in a shorter frame instead |
| 5 | Page cycler | `<` title window with page pips `>` + gear | the title shows the page, pips show the position | only for a short page list; no direct jump |
| 7 | Sliding track | one window, segments inside | navy block + gold frame + pointer notch above | like 1 but the open tab is unmistakable |
| 9 | Plain text bar | no plates, words on a navy strip | gold underline | lightest; least "game" |
| 10 | Category strip | icon cells in one bar (the Items page's category row), page name on the right | gold cursor box around the cell | **recommended for ToP**: copies a real game element; no labels under icons because the name sits in the bar |
| 11 | Ring buttons | round plates (the pendant) | navy fill + double gold / cyan ring | round = smaller tap area, keep >= 25 ap; bake the circles as PNG |
| 12 | Chevron chain | arrow-shaped segments pointing right (command ribbon) | navy + gold edge | `clip-path` does not exist in the engine: draw the chevrons in `art/ui.py` as one PNG per state; check "STATUS" fits |
| 13 | Skit bubbles | rounded speech-bubble tabs | white bubble + navy text + tail toward the page | highest contrast, furthest from the game's windows |
| 14 | Key caps | bevelled raised keys | pressed (navy, gold rim) | the pressed key moves: make both states the same box size and swap PNGs, never shift the layout |
| 15 | Gauge tabs | plate with a thin HP-style bar under the word | full gold bar | needs enough plate height for word + bar (>= 28 ap) |

Used so far: ToP = 7 Sliding track. Boktai = "Solar tabs" (short plate, icon beside a four-cell gauge like the solar gauge, the open
plate orange with a full yellow gauge). Battle Network 4 = "PET rail" (icon plates on a coloured strip like the PET menu's left
rail, the open plate cream with a blue frame; icons are 16 x 16 PNGs). The last two are not in the table: they are the same
recipe (copy an element of that game's menu) applied to Boktai and Battle Network.

Rejected on 2026-12-22 (kept so nobody redraws them): **6 Rune diamonds** (rotated squares waste the tap area and cost
art) and **8 Side rail** (moves the nav to the left edge: every page layout has to shift, not worth it).

How to use: (1) look at the game's own menu and name the element a nav could copy (a header command row, an item
category strip, folder-like tabs, a ribbon); (2) take the matching row, draw it in the game's palette with `art/ui.py` in
whole ap, plates the same size in every state; (3) show the mockup to the user before building (feedback: offer mockups
for nav changes); (4) record the choice and why in the pack's NOTES.md.

### Waiting and first launch

- Every official pack shows a Waiting screen until there is usable live game state. Use the game title and the exact subtitle **GBA Duo companion pack**. Keep save and load instructions out of the subtitle.
- **One layout for every official pack's Waiting screen (2026-12-06).** Centre two lines on the page, nothing else
  except the pack's existing OPEN button below them:
  1. the game's name in CAPITALS, in the pack's own title font and accent colour;
  2. under it the exact line `GBA Duo companion pack`, in the pack's body font, muted colour.
  - **Solid background** (the page behind it is one flat colour or a gradient): the two lines sit directly on the
    page, **no box**.
  - **Textured background** (stripes, fabric, wall, pixel pattern): put the same two lines in **one box** filled
    with a colour from the pack's palette (its panel / window colour, with the pack's usual border). Never more than
    one box, never an icon, ball, logo picture, dots or pill inside it.
  - **Same size everywhere:** the game name is 28 px (line height 31 px) and the subtitle 18 px in every pack, whatever
    the font. Only the font family and colours differ.
  - Same text everywhere: no per-game taglines ("Dragon Warrior's Companion"), no hints, no save or setup text. A
    long name wraps to two centred lines of the same size rather than shrinking. Region or variant words that are
    part of the title (EMERALD VERSION, THE LOST AGE) stay in line one.
  - The name comes from the ROM's own title, not the pack's marketing name; the text is plain, so the same layout
    renders in every pack and a new pack copies it as is.
- Switch to the main screen automatically as soon as a valid session or a gameplay mode with usable data appears. Read live emulator memory on every update. A save file, save stamp, checksum, or completed first save must never be required for readiness.
- Verify a cold title screen, then start a new game without loading or creating a save and check that the companion opens once the live data is available. Repeat with Continue when a save fixture is available.

### Checklist for a pack's polish pass

1. Nav centred, plates >= 25 ap, labels readable at a glance; at most 5 page tabs + More + Settings; Settings in the nav.
2. Tabs are words or icons, open tab marked by the accent only (same width, no vertical jump).
3. Map cropped and filling its frame; markers still on the right cell.
4. Background calm; one accent colour for "current / equipped / alert".
5. Clean is the default if the pack has it.
5a. Empty states keep their slots / window and say what to do; spoilers behind HINT / ANSWER taps.
5b. Use the game's reference screen, with unequal content columns such as 2:1 or 3:2 and one job per window. Fill
    larger windows with more real game data or a larger game sprite (7b).
5e. Type stays within the cap-height ceilings in section 6. Check long names and values at supported sizes, and verify
    that navigation and button hit areas stay generous when labels are compact.
5d. Each standalone content panel has a distinct footprint across the page. Check horizontal and vertical layouts
    at supported sizes, including conditional panels like alerts (7c).
5c. Every main page shows at least one graphic drawn from the game (portrait, sprite, icon); drawn originals only as a
    stopgap noted in NOTES.md.
6. `skills/preview-pack.sh` with no warnings, every page next to the game's reference screens, overview regenerated
   (`tools/packkit/overview.sh`), then the Thor.
