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
* **9-Slice Pixel Borders:** For retro/handheld themes, extract native frame corners at 1x resolution and render with `image-rendering: pixelated` and CSS `border-image` so corners stay razor-sharp.
* **Recessed Slots, Not Floating Cards:** Carve low-contrast recessed slots (`rgba(255, 255, 255, 0.03)`) into the unified surface. Never stack bordered cards inside bordered panels.

### 4. The 60 / 30 / 10 Contrast Budget
* **60% Quiet Surface:** Deep charcoal, dark navy, or muted ROM-sampled earth tone that recedes visually.
* **30% Subtle Structure:** Low-opacity hairline dividers, recessed slot wells, and dimmed/silhouette states for locked items (`35%–50%` opacity).
* **10% Active Signal:** **One** high-saturation accent color (electric cyan, 3DS gold, or crimson) reserved exclusively for the active cursor, equipped items, or critical alerts.

### 5. Fat-Thumb Ergonomics & Tactile Snap
* **3 to 5 Columns Max:** Keep interactive grids chunky (`3–5` columns wide) with generous internal padding (`10px–14px` around each sprite) so players never mis-tap mid-combat.
* **Outer Thumb Zones:** Place high-frequency interactive triggers along the outer left and right columns within natural thumb arc; reserve the center for passive telemetry.
* **Physical Travel & Pixel Cadence:** Give interactive tiles a `2px–3px` bottom bevel that physically depresses on `:active`. Use stepped transitions (`steps(2)`) for pixel-art interfaces or snappy `80ms–120ms` ease-out transitions for sleek vector slates.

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
  --slot-shadow: #120f0c;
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
  box-shadow: 0 3px 0 var(--slot-shadow), inset 0 1px 0 rgba(255, 255, 255, 0.12);
  display: grid;
  place-items: center;
  padding: 12px;
  transition: transform 0.06s steps(2), box-shadow 0.06s steps(2);
}

.tactile-slot:active,
.tactile-slot.is-equipped {
  transform: translateY(2px);
  box-shadow: 0 1px 0 var(--slot-shadow);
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
  box-shadow: 0 0 10px rgba(60, 211, 252, 0.45), inset 0 0 8px rgba(60, 211, 252, 0.25);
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
| `box-shadow: a, inset b` | one shadow only (multiple shadows are skipped); bake the bevel into the PNG |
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
- **The Settings gear is the same icon in every pack:** `skill/assets/cog.svg`, made into the pack's PNG with
  `python3 skill/tools/packkit/svgicon.py skill/assets/cog.svg PACK/assets/img/gear.png --color <the game's text colour>`
  (72 px, drop shadow), shown at about 32 px with `image-rendering: auto`.
- **No settings, no gear.** A pack with nothing to set (no `gameScript` for Wide / Ambient, no `memory-write` for
  the GAME CHANGES switch, no options of its own) leaves the gear out rather than show an empty page.

- The nav column (side plates, pillar slabs, menu rows) is **centred vertically** (`justify-content: center`), no
  `padding-top` pushing it toward the top.
- Plates are tall enough to hit with a thumb: about **25–28 ap** high, labels **8 ap** in Silkscreen or **14 ap** in
  Jersey (HoD `.nrow` 22 -> 25 ap, label 12 -> 14 ap; CotM `.nplate` 20 -> 28 ap, label 7 -> 8 ap).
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

- **Fonts stay the game's; sizes may follow PokeDaisy.** PokeDaisy uses one fixed font for every game; we don't:
  every pack keeps the font that matches its own game, so it still reads as that game. The **sizes** may come down to
  PokeDaisy's, which keeps more on screen without crowding. Measured on the Thor (`references/pokedaisy/`, 1 ap = 5
  device px), as **capital-letter height** so it works for any font:

  | Text | PokeDaisy cap height | Use |
  |---|---|---|
  | Page header | ~6.5 ap | 6–7 ap |
  | Tab labels, list rows, setting labels, values | ~5 ap | 5–5.5 ap |
  | Captions, secondary info (job, sub-line) | ~4 ap | 4–4.5 ap |
  | Hero numbers (a stat value, HP) | — | may stay bigger (7–9 ap) |

  **Never below 4 ap cap height** (about 9 dp): anything smaller isn't readable at a glance. Convert to `font-size` per
  font (cap height / the font's cap ratio: Jersey 10 about 0.6, Silkscreen and Press Start about 0.7), keep pixel
  fonts on whole device pixels, and check every page in `preview-pack.sh` and on the Thor before calling it done.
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
- **Empty states keep the shape.** An empty party shows its six empty recessed slots; an empty bag says "No items"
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

### Checklist for a pack's polish pass

1. Nav centred, plates >= 25 ap, labels readable at a glance; at most 5 page tabs + More + Settings; Settings in the nav.
2. Tabs are words or icons, open tab marked by the accent only (same width, no vertical jump).
3. Map cropped and filling its frame; markers still on the right cell.
4. Background calm; one accent colour for "current / equipped / alert".
5. Clean is the default if the pack has it.
5a. Empty states keep their slots / window and say what to do; spoilers behind HINT / ANSWER taps.
6. `skill/preview-pack.sh` with no warnings, every page next to the game's reference screens, overview regenerated
   (`tools/packkit/overview.sh`), then the Thor.
