# 3.3.0 (2026-11-24): the clean style is now a slate

Only the CLEAN style changed (the stone style is untouched). Design: `.idea/plans/mc-design4` in the app repo, after a
Sheikah-slate inventory reference. Sources: `art/clean.mjs`, `art/clean.src.css` (old clean style kept in `art/clean-v1/`),
tab glyphs from `art/clean_glyphs.py` (`assets/ui/cg-*.png`, drawn at the exact device size, `image-rendering: auto`).

- One flat near-black surface; top bar = five one-colour category glyphs (active white + name above + green line), Ezlo, and a fact
  box (rupees, kinstones, B and A, drag targets). Every page: master on the left, one inspector on the right holding the text,
  marked by one accent line; flat outlined buttons under the master.
- Map page: the ROM world map at 6x (416.5 x 333.2 dp), a narrow inspector (location, Link, hearts, WORLD / DUNGEON), Ezlo's line
  under both (tap = the hint). Gear: 5 x 4 grid, A / B tags on worn items, bomb / arrow / charm gauges, Set to A / Set to B.
  Kinstones: piece grid, alert, fused bar, colour tallies. Quest: elements, heart pieces, figurines, tiger scrolls, shells,
  errands; the inspector lists the six dungeons. Options: style, theme (Slate / Paper / Night), Wide view, Colour ambient,
  Game changes.
- Sizes: dp for 538 x 468; pixel art in whole device-pixel multiples (16 px sprite at 4x = 27.77 dp, 6x = 41.65, 8x = 55.54);
  grid cells 65.42 dp so five columns fill the 347.1 dp master exactly. The engine has no `grid-auto-rows`.
- `main.lua` adds clean-only fields at its end (`cleanFields`, only when the clean style is on): `items[].sel/onKey`,
  `pickOn/pickHelp/pickNone/pickNoEquip`, `kinstone.pieces[].sel`, `kinNone`, `quest.elements[].state`, `questDone`, `qNone`.
  New UI keys: `qName/qVal/qIcon/qPicked` (Quest inspector).
- Fonts: Nunito Sans SemiBold / Bold Italic (OFL, `assets/fonts/OFL-NunitoSans.txt`), static instances cut from the variable font.
- Previews: `assets/_preview/` holds icons rendered from the USA ROM for the preview kit only; keep it OUT of the release zip
  (with `art/`, `screenshoots/`, `NOTES.md`, `preview-data.json`). Not checked on a device yet.

## Dungeon automap

The live multi-floor dungeon map (`dungeon_map.lua`, `dungeon_data.lua`) is by [Sauce4117](https://github.com/Sauce4117), pull request 17.

# The Legend of Zelda: The Minish Cap companion — build notes

Sources: the [zeldaret/tmc](https://github.com/zeldaret/tmc) decompilation
(`include/save.h`, `include/player.h`, `include/item.h`, `include/area.h`,
`linker.ld`, `src/gameUtils.c`, `src/itemUtils.c`) and samurai goroh's code guide,
http://www.erick.guillen.com.mx/Codes/GBA%20The%20Legend%20of%20Zelda%20Minish%20Cap.txt.

- **One struct.** Everything the save file holds is `gSave` at `0x02002A40`, the
  same address in the US, EU and JP builds (`linker.ld` puts it outside the
  version `#if`s). The guide's addresses all land on its fields: rupees
  `0x02002B00` = gSave + 0xA8 (stats) + 0x18, A/B items `0x02002AF4/5`, bottles
  `0x02002AF6-9`. No Harvest Moon-style "stages".
- **Not loaded yet.** On the title screen and file select `gSave` holds leftovers,
  so `update()` returns `ready = false` until the file is initialized, not invalid,
  and has 3-20 whole hearts.
- **Inventory** is 2 bits per item id from gSave + 0xF2 (`GetInventoryValue`);
  non-zero = owned.
- **Dungeon items** bits are 1 = map, 2 = compass, 4 = big key (`HasDungeonMap`,
  `HasDungeonCompass`, `HasDungeonBigKey`); the guide agrees. Dungeon ids 1-6 are
  the `LVn_CLEAR` global flags (flag n + 1). Id 6 = Dark Hyrule Castle is a guess.
- **Location** reads `gRoomControls.area` (`0x03000BF4`); "you are here" uses
  `gArea.dungeon_idx` (`0x02033A93`) when the area has keys.

Not checked on a device yet:

- **Kinstone bag.** The decomp puts the counts at `0x02002B6B` (types[19] then
  amounts[19]); the guide says `0x02002B6A`. The script follows the decomp. The
  colour of each piece id past the gold ones (6E-75) is the usual split
  (3 red, 2 blue, 3 green) and isn't confirmed; each card shows its raw id.
- **File name** is read as ASCII; the game may use its own character table.
- **Figurines** count the set bits of gSave + 0xD0 (36 bytes).

## 2.0.0 — pause-menu redesign

Checked on the AYN Thor (EU ROM, early save):

- **Map position.** `gRoomTransition.player_status` (IWRAM `0x030010A0` + `0x0C`):
  `overworld_map_x/_y` at `0x030010C0/C2`, the spot the pause menu draws Link at
  (`pauseMenu.c`: `x * 160 / 0xF90`, `(y << 7) / 0xC60`), so the world map spans
  0..0xF90 x 0..0xC60. Minish Woods read 3442, 3072. It reads 0, 0 on the title and
  file select (`onMap` = false hides the marker), and only changes on a room change,
  not while walking inside one. `dungeon_map_x/_y` (`0x030010BC/BE`) is returned but
  not drawn yet.
- **Map hints.** `gSave.map_hints` (`0x02002A60`, u16): one bit per destination Ezlo
  marks on the pause map; hint #0 was set. Where each bit points comes from a ROM table
  (`gUnk_08128F58` in the US build), not found in the EU ROM yet, and what each hint
  means isn't documented.
- **Item icons** (`assets/icons`, mapped in `item_names.lua`): from the Zelda Dungeon
  wiki. None there for Fire Rod, Grab or Butter; Hyrule Map uses the dungeon map's icon;
  the tiger scrolls share one icon, and so do the three butterflies. Item 0x05 ("Sword")
  as the Picori Blade and the order of the three library books are guesses.
- **Taps.** Gear and quest items set `ui.itemName`; `main.lua` marks the match
  `selected` through the global `ui`.

Images: `assets/img/map-placeholder-6.png` is built from `map-placeholder.png` by
`art/map_placeholder.py` (run it again after editing the placeholder).

## 3.0.0, Minish-OS redesign

`main.lua` keeps every address above and returns the new layout's shape (see
`preview-data.json`). Checked on the AYN Thor (EU ROM, early save, Minish Village):
rupees 4/100, A = Small Shield, B = Smith's Sword, 0 kinstones, no dungeons cleared,
Link's marker in Minish Woods.

- **Map art follows the game's geography** (`art/minish-os.mjs`, `TERRAIN`), so the
  overworld position (x / 0xF90, y / 0xC60) lands on the right terrain. Dungeon marks
  and the MINISH view's portals are placed by hand on that art, not read from RAM.
- **Ezlo's hint** is generated from what the script reads (health, bombs, dungeon,
  next uncleared dungeon); the game keeps Ezlo's real lines in ROM text.
- **Kinstone alert** (`kinstone.ready`) stays off: no RAM flag for "an NPC nearby can
  fuse" has been found yet.
- **Engine:** write `flex: 1`, not `flex: 1 1 0`. The engine's `flex` shorthand
  rejects a unitless 0 basis and drops the whole declaration (browsers accept it).
- **Live position.** `overworld_map_x/y` only refreshes on a room change
  (`gameUtils.c` `UpdatePlayerMapCoords` copies `gPlayerEntity` x/y into it, overworld
  areas only). In an overworld area (`gArea.areaMetadata` bit 0, `AR_IS_OVERWORLD`) Link's
  entity position is already in the pause map's units, so `main.lua` reads
  `gPlayerEntity` (IWRAM `0x03001160`, x/y high halves at `+0x2E`/`+0x32`) live there and
  falls back to the stored spot elsewhere. Checked on the Thor that the address tracks Link
  (Minish Village, area flags 0x00: 520,992 -> 555,872 after walking up and right). In Minish
  Woods (an overworld area) the map tracks him live: walking north moved him from
  3890,3071 to 3900,2902.
- **World map from the ROM.** The MAP panel shows the game's own pause-screen world map,
  built at runtime from the player's ROM with `gfx.tilemap` (app feature), so the pack
  ships none of it. Found by saving a state on the pause map screen: BG1 (char base
  0x0000, screen base 0xE000, palette banks 6-12) holds the whole map, every region, and
  its tiles, tilemap and palettes are stored raw in the ROM. EU (BZMP) addresses: tiles
  `0x08931DB0`, tilemap `0x08935DB0` (32 wide, the map is cells 5-24 x 1-16 = 160 x 128),
  palette banks 6-12 at `0x085B39D0`. Rebuilt from the ROM it matches the pause screen
  pixel for pixel; checked on the Thor. US/JP addresses come from the zeldaret/tmc
  decompilation (gGfx_94_0, gGfx_94_1, gPalette_2224; `assets/gfx.json` lists the US
  address and EU/JP offsets) and are in `rom_gfx.lua`; not checked on a US/JP ROM. An
  unknown release (or a hack with a new game code) falls back to the drawn map
  (`assets/ui/map-terrain.png`).
- Dungeon markers were moved to match the game's map (they were placed for the drawn one).
- **Item icons from the ROM.** Every item, quest item, element, tiger scroll, charm,
  bottle and gear icon is the pause screen's own sprite, drawn at runtime with
  `gfx.sprite` (app feature) in `rom_gfx.lua`. Item id -> `gSpriteAnimations_322[id]` ->
  frame -> `gSpriteFrames_322[frame]` first tile in `gSprite_082E68F4`, plus the frame's
  object list in `gFrameObjLists` (sprite 0x141 EU, 0x142 US/JP). Palette bank: absolute
  `high >> 4` when the object's flags bit 0 is set, else `3 + (high >> 4)` (the pause
  menu's base). The ammo counter object (flags 0x40 at -1,-4, tile 0) is skipped. All 75
  icons rebuilt from the EU ROM matched a reference render of the same data; on the Thor
  they match the pause screen.
- **Heart piece.** The Quest Status container, one 32x32 sprite per 0-3 pieces at
  `gGfx_91_2 + 0xC00 + pieces * 0x200`, palette `gPalette_2219` bank 0. Found on the EU
  screen at 2/4.
- **Still the pack's own art** (`assets/ui`, drawn in `art/minish-os.mjs`): kinstone pieces
  (their sprites use palettes set up at runtime per fusion), figurines, butterflies,
  Hyrule Map, Jabber Nut (no icon in the pause sprite table), and `item-unknown.png` for a
  known item on an unknown release.
- `gfx.*` is called every tick (cheap: the app caches by arguments); `rom_gfx.lua` only
  keeps the arguments, so an image the app dropped from its cache is drawn again.
- **Ezlo and the title logo from the ROM.** Ezlo (header button, hint bubble) is the
  EzloCap sprite (sprite 11 in `gSpritePtrs`, EU `0x08002A5C`), frame 44, over
  `gSprite_Link` with Link's OBJ palette (gPalette_0 + 14 * 32, bank 6 in a state saved
  while Ezlo talked). The waiting screen's logo is the title screen's 14 logo sprites
  (fixedTypeGfx_511-513, gPalette_3419/3421/3423); rebuilt from the EU ROM it matches a
  state saved on the title screen. JP has the Japanese logo, so it, and any unknown
  release, shows a "THE MINISH CAP" text title; Ezlo falls back to `assets/ui/cap.png`.
  `assets/img` is no longer used by the pack.

## Dungeon tab (WORLD / DUNGEON)

In a dungeon (`gArea.areaMetadata` bit 1) the MAP panel shows WORLD / DUNGEON tabs and opens
on DUNGEON. Not checked on a device yet (no save inside a dungeon); the script ran against the
EU ROM with faked RAM, and the icons were rebuilt from that ROM.

- **Dungeon items.** Per dungeon id: `gSave.dungeonKeys` (`0x02002E9C`, small keys held) and
  `gSave.dungeonItems` (`0x02002EAC`): bit 0 map, bit 1 compass, bit 2 big key
  (`gameUtils.c` `HasDungeonMap/Compass/BigKey`; save.h's comment lists the bits wrongly).
- **Floors.** `gDungeonFloorMetadatas` (common.c, hard-coded in `main.lua`): floor count, top
  floor's number, boss floor's number, where 3 = 1F, 4 = 2F, 2 = B1. Link's floor row is
  `dungeon_map_y >> 11` (`0x030010BE`, 0 = top floor). With the compass the boss's floor is
  marked until the dungeon is cleared, like the pause menu (which also hides it in Dark Hyrule
  Castle after a local flag; the pack doesn't).
- **Icons.** The item sprite table only has placeholder swords for 0x50-0x53. The dungeon map
  page draws them with sprite 0x143 (EU, 0x144 US/JP) over `fixedTypeGfx_521` (EU
  `0x085C2470`, US `0x085C2F60`, JP `0x085C2C00` inferred from the hearts' JP offset), palette
  banks 4 (map), 0 (compass), the big key's own 1; the small key uses 4.
- **Tab memory.** The layout can't compare values, so the WORLD tab stores the current visit
  number in `ui.mapWorldAt` and `main.lua` shows WORLD only while that matches. Each new
  dungeon entry bumps the visit, so it opens on DUNGEON again.
- **The dungeon map itself isn't drawn.** Unlike the world map it isn't stored in the ROM as a
  picture: the pause menu paints it into RAM (`gDungeonMap`, `0x0201AEE0`) from per-room 2-bit
  masks (`gMapData` + `DungeonLayout.mapDataOffset`), room positions (`gAreaRoomHeaders`) and
  visited flags, and gameplay reuses that buffer. Drawing it needs an app call that takes
  pixels from the script (e.g. `gfx.bitmap`).
- **Link's marker** (world map, dungeon floor list, quest page) is the pause world map's own
  head sprite: DrawDirect sprite 0x1FA (EU) frame 0x59, OBJ tile 0x240 (the object's high byte
  adds 0x200), which the map screen's gfx group 93 fills from `gGfx_94_3` + 0x800 (EU
  `0x08936CB0`, US `0x08939EE0`, JP `0x08939B80` inferred). Coloured with Link's palette
  (gPalette_0 + 14 * 32). The pause palette tables put a placeholder (magenta) palette in OBJ
  bank 7, so the colours here are picked, not read from the screen; check on the device.

## 3.1.0, Wide view (`game.lua`)

Addresses from zeldaret/tmc (`linker.ld`, `map.h`, `room.h`), the same in every build: `gRoomControls`
`0x03000BF0` (origin +6/+8, scroll +0xA/+0xC, room size in px +0x1E/+0x20), `gMapTop` `0x0200B650`,
`gMapBottom` `0x02025EB0` (`bgSettings*` +0, `mapData` +4 with a row stride of 64, `tileIndices`
+0x6004, `subTiles` +0x7004). Each layer's tile data sits at its BG's character base, read from
`bgSettings->control`. World pixel of the screen = scroll - origin.

Checked on the AYN Thor (EU ROM): outdoors by Deepwood Shrine the seam match is 0.999 (the wide margins
are seamless). Indoors in the first Deepwood room it was 0.82: sprites (pots) on the frame's edge
columns count as a mismatch, so the margins hide there. Not checked: dungeons, house interiors with
a small room, room transitions, cave/dark rooms, minish-sized (shrunk) maps, the US and JP builds.

Walking: the hardware BG scroll registers trail the game's own `gScreen.bgN` offsets (and the room scroll)
by about a pixel while the camera moves, so `game.lua` adds that difference to the camera. Before it,
the seam match fell to ~0.55 on most frames while Link walked and the margins flickered to black; after
it, 15 isolated bad frames over a 48-step walk, none in a row (the gate needs 4).

## 3.2.0, margin markers with sprites (`game.lua`)

Enemies and NPCs outside the frame are drawn in the Wide view's margins. Source: zeldaret/tmc (`entity.h`,
`asm/src/intr.s` `arm_DrawEntities`, `data/gfx/sprite_ptrs.s`).

- **Entities.** `gEntities` is `0x03001160`, 80 slots of `0x88` bytes (slot 0 is `gPlayerEntity`): kind +8 (3 enemy,
  7 NPC), position x/y/z in the high half of +0x2C/+0x30/+0x34, `spriteIndex` (s16 +0x12), `frameIndex` (+0x1E, 0xFF =
  none), palette (+0x1A), `spriteVramOffset` (u16 +0x60), sprite offset (s8 +0x62/+0x63). Checked on the Thor: slot 0 is
  Link and three kind-3 slots are the enemies below the first Hyrule Town field screen.
- **Sprite.** `gFrameObjLists[spriteIndex][frame]` is a count byte then 5 bytes a piece (x, y, shape/size/flip, tile,
  tile high), the same list the game turns into OAM. Pieces become markers: tiles at OBJ VRAM `0x06010000`, palette bank
  from `0x05000200`. The frames are already in OBJ VRAM while the entity is loaded, so they read live off screen.
- **ROM address.** `gFrameObjLists` is `0x082F3460` in the EU ROM (found from the literal pool of `arm_sub_080B27F4`,
  header word 0x7FC); `0x082F3D74` is the decomp's (USA) address and is NOT checked on a device. The script checks the
  header word and draws nothing for an unknown build (no diamond placeholders any more).
- **Gotcha.** `spriteSettings.draw` (+0x18, 2 bits) is 0 while an entity is off screen: do not gate on it.
- **NPCs are several parts.** `spriteAnimation[2]` (s8 +0x28) picks what an entity draws: 0 its own sprite, > 0 up to four
  parts in `gUnk_020000C0 + n * 0x40` (0x10 bytes each, stop at the first one whose flags bit 0 is off: flags, frame +1,
  sprite index u16 +2, flip +4, palette +5, x/y offset s8 +6/+7, tile offset +8; flags bit 1 = draw the entity at +0xC
  instead, its own sprite only), < 0 a piece list at +0x64. Only drawing the entity's own sprite gave NPCs a head and no
  body. The main-sprite path was compared with the game's OAM for Link (positions, sizes, tiles, palette bank all equal);
  the parts path follows `arm_DrawEntities` but has not been seen on a real NPC yet.
- **HUD hidden.** `frame()` writes `gHUD.hideFlags` (`0x0200AF01`, include/ui.h) = 0xDF while the Wide view shows a room,
  so hearts, rupees, buttons and keys are not drawn over the picture (the spin attack charge bar stays). Needs
  `"permissions": ["memory-write"]`, so the app asks once per pack and game (and again whenever `game.lua` changes).
  Side effect: the game disables the Select-for-Ezlo hint while any hide flag is set. Writes only happen when wide() ran in
  the last 3 frames (that RAM is something else on the title screen) and the value is put back to 0 when the view stops.
- **Not done.** Vertical flip (the engine has none), objects (pots, signs) and doors, the other builds' addresses.
