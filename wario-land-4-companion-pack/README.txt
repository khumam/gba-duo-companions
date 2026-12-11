0.9.4 - A loading cover, and the name Wario Land 4 Companion Pack
- While the game boots and the first pictures are drawn, a plain cover (CSS and the shipped font only) hides the half-
  built screen; it lifts after the fourth finished update.
- The pack is now called "Wario Land 4 Companion Pack" (the pack id is unchanged, so it updates in place).

0.9.3 - No more blank flashes, tabs in each theme's colours
- An update that runs out of time (25 ms) or instructions no longer blanks the screen for a moment: the last finished
  screen stays up and the next update carries on. Drawing helpers pass time and memory errors on instead of turning
  them into empty pictures, and a room cut short is simply continued. Settings notes how often an update was skipped.
- Less work per update: picture descriptions are kept between updates, the text pictures are kept, and the scan for
  pictures makes no new strings.
- Every theme now colours the tab row: the bar, the buttons with their bevel, the selected tab (lighter, with the
  theme's gold edge) and the pixel corners. Rainbow keeps its four coloured tabs.

0.9.2 - Steadier animations, Catbat, a safety net, pixel corners, Rainbow first
- Animations: the companion updates 15 times a second; frames shorter than two updates were skipped or shown unevenly
  (the frantic spins on the loading screen and the jumpy coins). Every frame now lasts at least two whole updates.
  The loading screen's Normal Wario and the level-clear screen use his calm idle animation instead of the spin.
- Catbat (and one Spoiled Rotten frame) need more than the 32 pieces a picture can have: they are now drawn as up to
  four stacked layers, with nothing put together at run time (0.8.1's combining needed more of the app).
- Monsterpedia: the Apple (from Ringosuki's throw) and the Triangle block lock now have their ROM pictures.
- Loading: the recipes (art_rom.lua) are one block of text read only when a picture is first drawn; the pack loads
  far faster, well inside the app's 250 ms load limit. Rooms drawn for the map are kept for the 24 most recent.
- Safety net: if anything added since 0.8 fails, the page still shows instead of going blank.
- Stepped pixel corners on the main panels and the tabs. Rainbow is the starting theme.

0.9.1 - Pixel look and a Rainbow theme
- Every gradient is now drawn as hard colour bands, corners are square, buttons have a stepped pixel bevel and a hard
  drop shadow (pressed buttons sink 2px). The portrait frames keep their oval and arched shapes.
- Settings > Interface theme: Rainbow (red, orange, green and blue tabs, a rainbow stripe under the header, panels
  rimmed in rainbow colours).
- The loading screen's portrait backdrops are linear bands (the app doesn't draw radial gradients).

0.9.0 - The game's own interface, and a portrait wall
- Text: Jersey 10 (SIL Open Font License, assets/fonts) for body text; tab labels, page titles, the Monsterpedia
  names and the header title are drawn in WL4's own 8x16 text font from the ROM (ui080.lua), titles in gold.
- Header: Wario's idle animation in the game's bevelled silver frame (the hallway boss portrait frame, from the ROM),
  the stage name in the game's font and the passage below it. Tap it for one of Wario's routines.
- Panels: silver bevel rims in the frame's colours; the selected tab is navy with a gold edge.
- Loading screen: a mansion wall of gilt portraits (oval, arched, round and square frames drawn in CSS), each holding
  one of Wario's forms (and the Keyzer) animating from the ROM, under the title in the game's font.
- ROM addresses (US rev 0): font 0x738C18, HUD digits 0x68701C, interface sheet 0x6520C4, text palette 0x68671C.
  Gold text is the same palette recoloured at run time (app 1.0.5+; older apps draw it white).

0.8.1 - Fixes and rooms from the ROM
- Map: the Stage overview, room previews and the room view (when the live map isn't drawn) show the rooms again,
  now drawn from the player's ROM by roomart.lua: each room's layers (RLE), the tileset's map16 blocks, tiles,
  palette and the first frame of animated tiles, merged into one gfx.tilemap layer. A room is put together over a
  few updates ("Drawing the room..."). Six very wide rooms (over 128 blocks) can't be drawn in one map row and
  show a note instead; their markers still show.
- Keyzer: the still Keyzer (Play tab, map marker) put every piece on one palette (red and cyan key); it now uses
  its own animation frame. Shared sprites (Keyzer, coins, crystals) use the game's palette rule: banks 4-7 copied
  from 0x400A68 (the game's own palette load at 0801C246), so they need no palette bytes gathered at run time.
- Monsterpedia: Cractus, Cuckoo Condor (bird phase, animated), Catbat, Golden Diva and Magma drawn from their own
  animation data in the ROM (entity tables 0x78E800 behaviour / 0x78EBB0 tiles / 0x78ED74 palettes). Catbat (101
  pieces) and one Spoiled Rotten frame are put together from the ROM's tiles over a few updates: the engine draws at
  most 32 pieces per picture.
- Play: tap Wario's portrait (normal form) for one of his own idle routines from the game, picked at random:
  dumbbells, barbell, jump rope, flexing, workout, yawn and nap, spin.
- 1,175 of 1,239 sprite recipes now name one palette address; the rest (Wario forms whose two palettes sit apart
  in the ROM, darkened "missing" icons) gather their palette bytes at run time (app 1.0.5+).

0.8.0 - Engine graphics: no shipped pictures
Every sprite is now drawn from the player's own ROM by the GBADuo engine (gfx.sprite), and the pack ships no image files:
- art_rom.lua says where each picture's tiles, palettes and pieces are in the ROM (1,316 pictures, 1,227 recipes): the
  830 Wario poses and 108 idle/animation frames, 12 forms and 12 portraits, 115 enemy/object sprites, 219 enemy and
  item animation frames, and the HUD jewels, CD, coin and hearts. art.lua draws them and asks for them again on
  every update (the app's image cache drops old pictures even while shown).
- Each recipe was checked against the picture 0.7.3 shipped: same pixels after scaling, same canvas and padding.
- Missing-item (faded) pictures use the same ROM colours darkened, built at run time.
- Rims, trims, brick backdrops and the goals cloud are CSS (theme colours kept).
- The intro is a title over Wario's own idle animation; the level-clear screen a banner over his animation. The
  pyramid intro, logo, car and PERFECT animation were not from the ROM and are gone.
- The map is the live map only. The 1,356 static room pictures are gone; a room the live map can't draw shows
  "Live map not available in this room" with markers on top. The Debug atlas setting has nothing left to show.
- Three boss list icons (Cractus, Catbat, Golden Diva) had no ROM sprite and now show an empty slot.
- art/ (left out of the zip) holds the extraction notes and the scripts that build and verify art_rom.lua.
Needs the US ROM (AWAE rev 0). Tested offline on a stage-select state with the app's limits (worst update ~116k of
1,000,000 instructions, ~51 pictures per update of the 96 the cache holds). Not yet tested inside a level.

Koyote Lab Companion Pack 0.5.1 — QoL test build
AWAE revision 0; no memory writes, no ROM included. Requires GBADuo 1.0.3+ for zoom, formatVersion 4 for gameScript (1.0.4 recommended).
Design canvas: 538 x 468 dp, same as official Minish Cap stylesheet and GBADuo default.
PLAY / LOOT / MAP / ADV retained. Native pages route on escape/boss edge only; toggle Auto PLAY in ADV. MAP: pinch, drag, +/-/Fit, tap actors and doors, room browser, filters (door filter hides clickable labels, not the underlying ROM-derived door graphics), route suggestion (door graph only). Live art is an opt-in experimental layer view using RAM map grids; falls back to schematic. Original artwork and all 226 maps inherited. ADV: clean/brick theme, runtime ROM coin decode, Ambient and experimental Wide/XL. No save or ROM modifications.
Progress reads the loaded game collection table at 0x03000A68 (24 bytes per passage; 4 bytes per stage), high scores at 0x03000B10. Not a raw SRAM reader. A banked item is shown separately from current-run collection. ROM initialization confirms flag 3 means previously banked jewels/CDs; other unknown session flags remain unknown. Progress and flags require on-device validation.
Boss tips and candidate timer, not boss HP. No new boss sprites because original frames are not verified; no fabricated art. Live map uses background layers with shared dimensions; dynamic tiles are experimental, hidden/offscreen actors and terrain coin markers remain untracked. Wide edge matching can reject output. No automatic follow-on-zoom; Live room restores current room. Settings are session UI state, not persistent.
Sources: https://gbaduo.com/docs/pages ; https://gbaduo.com/docs/styling ; https://gbaduo.com/docs/lua ; https://gbaduo.com/docs/game-script ; https://github.com/khumam/gba-duo-companions/blob/main/zelda-the-minish-cap-companion/style.css ; https://github.com/lilDavid/warioland4/blob/master/include/score.h ; https://github.com/lilDavid/warioland4/blob/master/include/global_data.h ; https://github.com/lilDavid/warioland4/blob/master/asm/disasm_save_file.s ; https://github.com/wario-land/WL4Editor/blob/master/LevelComponents/Tileset.cpp ; https://pixelguides.org/wario-land-4/bosses/

0.5.2: 65 additional ROM sprite samples; blue/red crystal markers use live Layer 1/2 grids at ROM-derived candidate positions. D/P labels represent door/portal records, ? indicates actor art unavailable. Coin filter applies to both loose coins and crystals. Hidden drops, dynamically created tiles at other positions, and unmatched layer dimensions are not mapped. No game memory writes.

0.5.2: Map sprite expansion and live fixed crystal tracking. Original blue/red crystal artwork; common original coin icon for dropped coin denominations. D = door, P = portal, ? = unverified actor art (tap for ID). Crystal markers use validated live layer grids at ROM-derived candidate coordinates; unavailable data is not guessed. Four tabs and prior QoL unchanged.

0.5.3: Dedicated launch splash, with 12 original Wario form frames composited using integer nearest-neighbor scaling. Shows only during initial cutscene/demo/file-select/reset modes before stage selection or gameplay; latches off until the companion session is reloaded. PLAY displays a compact lobby between stages, with Collection and Options shortcuts and the most recently tracked collection if available. Original four-tab navigation, 538x468 reference canvas, assets, map logic and memory reads preserved. No ROM included.

0.5.4: Smash-inspired layered arrangement of the 12 existing ROM-derived portraits, with the supplied Wario Land 4 logo replacing both intro headings. Startup-only behavior and waiting subtitle retained. All gameplay features unchanged.


0.5.7 — Six-boss intro montage. Existing Wario portraits and exact supplied logo retained. Cuckoo Condor clock phase, Aerodent teddy, Spoiled Rotten and Catbat main body plus original Cractus head and Golden Diva mask. Full body reconstruction for the latter two and Catbat separate bat head remains pending. Startup and gameplay logic unchanged. All assets from original ROM or user-provided logo.

0.5.8 — Monsterpedia and terrain atlas. PLAY retains stage treasure; MONSTERPEDIA replaces LOOT; MAP includes tappable Puffy Wario Goals (cloud panel), ROM door/vortex art and 226 rebuilt schematic atlases with 6,459 unique initial breakable-cell positions in 152 rooms. Door art is representative, not a reconstruction of every doorway style. Exact static foreground metatiles are used where decodable; 58 initially mapped cells use the existing original crumbling-block actor as representative art. Verified live Layer 1/2 grids remove destroyed initial tiles via up to 160 horizontal clearing spans per room. Conditional blocks may require a particular action or form. Animated graphics, newly spawned blocks, hidden objects, and unsupported layer layouts are not comprehensively reconstructed; collision-only boundaries have no assumed sprite.
Monsterpedia: 73 entries (42 monsters, 6 bosses, 20 items/objects, 5 secrets); names mapped to documented primary sprite IDs, guide descriptions are summaries rather than official quotations. Locked entries show ??? until detected. Active room actors count as encounters, even if outside the visible game camera. Encounter progress is isolated by save slot within the companion session; saved jewel/CD/Keyzer and defeated-boss flags are recovered when available. No unsupported persistence API or game memory writes. Unverified art stays blank. Full treasure collection moved to ADV. Intro logo/car unchanged.
Sources: https://github.com/lilDavid/warioland4/blob/master/include/sprite.h ; https://github.com/lilDavid/warioland4 ; https://github.com/wario-land/WL4Editor ; https://pixelguides.org/wario-land-4/bosses/ ; https://gbaduo.com/docs/lua

0.5.9 — 226 original-art playable room atlases reconstructed from ROM map16 grids, tilesets, palettes and switch-off animated tile frames. Default original art retains live actor/crystal/door markers and schematic cleared-block masks. Atlas button cycles Original -> Atlas -> experimental Live art -> Original. Separate parallax, effects and exact dynamic replacement tiles not reconstructed. Intro uses higher-resolution supplied logo and a cleaned native-size car reference (lossless original file download blocked).

0.6.0 — Default Dynamic map uses current room's verified RAM grids, VRAM tiles and palette via gfx.layers. Live actors, door/crystal markers, zoom, room selection and filters share the same viewport. Map button cycles Dynamic → Static → Atlas → Dynamic. Static room preview/fallback crops only recorded outer padding; all 226 rooms retain all metatile cells. Display dimensions follow room aspect ratio, so exterior space remains where a room is not the same shape as the screen. Native dynamic mode disables schematic clearing overlays because actual tile replacements are rendered by the native API. Static fallback still uses the previous schematic clearing spans. Updates attempted at 5 Hz while the MAP page is active (pause holds last snapshot); rendering is not a full emulator screenshot. Parallax, mismatched grids, special effects, hidden/unloaded actors and all animation behavior remain limited.
Animated tiles in ADV is optional, OFF by default; GBADuo >=1.0.5 string-backed gfx.tilemap renders live graphics and palette bytes in supported, bounded rooms, with a 2.5 Hz refresh and automatic native layers fallback on unsupported versions/rooms. Real-device performance and rendering need validation.
Treasure icons: 30% opacity when missing, unconfirmed or not applicable; original unchanged full-color pixels for Found / Banked. HUD and PLAY jewels and PLAY Keyzer / CD; ADV saved jewels too. Map markers remain vivid for navigation.
Monsterpedia backup: the documented GBADuo pack API offers no verified durable storage facility; UI state resets at pack reload. The Discovery backup panel generates a 25-character WL1 code for the active save slot, encoding all 73 unlock bits plus checksum. Save the code externally, then restore it after reopening the pack; merge is monotonic and wrong-slot or damaged codes are rejected. The code stores discovery flags, not first encounter location; restored entries display Restored discovery. Prior session-only enemy sightings cannot be recovered automatically. No game memory or save writes.
Documentation: https://github.com/khumam/gba-duo/blob/main/docs-packs/companion-pages.md ; https://github.com/khumam/gba-duo/blob/main/docs-packs/game-script.md

0.6.1: Manual tabs are independent of room changes. MAP defaults to a 528x420 canvas with compact controls; Full hides navigation for 528x458, Tabs restores it. Fill stretches room artwork to the canvas; Aspect: Fit keeps proportions. HUD defaults off in MAP; use ADV HUD/HUD on MAP or MAP Controls. Goals are on PLAY. Monsterpedia is a fully unlocked reference catalogue. Marker filters hide overlays, not artwork baked into the original terrain.

0.6.2: Aspect-preserving Follow camera (default) or whole room, inspired by Metroid Fusion and Golden Sun. Native live and static fallback share camera coordinates; original art diagnostic outlines removed conservatively; atlas retained. Fixed corner zoom controls, separate compact title banner. Animated raw-byte path only on uncropped whole-room view.

0.6.3 — Animated Companion. Fully unlocked Monsterpedia now has tappable profiles, large centered original artwork, field guide, category-local Previous/Next, Back and animation toggle. 45 original ROM sequences / 273 distinct PNG frames; 32/73 animated catalogue entries. 11 Wario forms, Puffy goals, Keyzer (faded/full), dropped coin actors, gold HUD coin and matching map actor variants animate. Original car, frozen form, jewel/CD icons and unsupported boss/enemy frames remain static. All earlier maps and features preserved. Preview speed is adapted to 15 Hz. No save writes.

0.6.4 — Final adaptive exploration map. Original dynamic rendering is the single normal map; cleaned static room art is the automatic fallback. Default full map canvas, aspect-preserving camera, persistent zoom steps (−/+), Fit for the whole room, Center for Wario. For manual pan, use Fit and native pinch/drag. Native gesture callbacks are not exposed to Lua here; camera suspension on drag in Follow is not implemented. Stage remains room navigation; collision atlas is an ADV debug option. HUD can be enabled in full map via controls. Purple block is an intentional UI placeholder for missing actor/catalogue art, not a game sprite. No new game writes or animation extractions.

0.6.5 — Golden Pyramid Edition. Automatic six-passage palettes on PLAY; neutral MAP/ADV; gold archaeological Monsterpedia; escape/boss accents; original-room-art header strips; new sunset intro with existing logo/car. Neutral theme toggle in ADV. No changes to map geometry, animations, gameplay or ROM.

0.6.6: Normal Wario uses the original standing animation at its original 60 Hz frame timing sampled at 15 Hz. Common verified entry stone header with passage-specific accent border; Settings replaces ADV, raw panels removed; saved game progress collapsible. Prominent MAP Settings button and direct shortcut. Cuckoo Condor clock animation added; remaining four bosses static pending verified sprite assembly.

0.6.7 Golden Pyramid Refinement: uploaded GIF frames and retained logo, ROM idle Wario map marker, session theme cycling, gold settings and original flower/gold/stone decorative frames. GIF playback samples original elapsed time at 15Hz. Settings stays gold to preview selected theme via swatch. All previous gameplay features retained.

0.6.8: idle-only portraits for all 12 forms (stable original pose where no standing animation exists); live Wario OAM/tile-pointer lookup with pose+direction fallback; all decorative trim matches selected theme, opaque map settings and high-contrast goal Close. Original sprites not recolored. Native rendering needs Thor verification.


0.6.9 — Update pack. Added lobby/transition artwork using the supplied Wario driving, loading, and PERFECT animations. Added a short stage-clear celebration panel after leaving live gameplay. Reordered live pose facing logic to prefer horizontal movement before direction fallback so left/right map facing no longer gets stuck. No ROM included.

0.7.0 (Wario v13) — Map direction, right-facing portraits, and full-screen transitions.
Map: corrected reversed decoded sprite banks (0 = right, 1 = left), checks exact pointer matches against the requested bank, keeps direction through stationary actions, and uses direction-specific fallback poses. Original front-facing frames remain front-facing. Status/Goals: right-facing mirrored variants of all 23 existing idle images, retaining original animation timing and original files. Full-screen: stage-select driving, loading, and stage-exit PERFECT artwork now replace the dashboard, HUD, navigation and build strip on the 538 x 468 companion canvas, with existing outer trim. The launch pyramid remains unchanged. Original GIFs are retained unmodified; their six frames each are sampled at 15 Hz as PNGs, as with the intro. Driving/loading use a proportional cover crop; PERFECT uses original decorative pattern extensions to retain the whole title and character. Animation setting pauses these frames. PERFECT after stage exit remains inferred from game mode transitions, not a verified success flag. Read-only pack; no ROM included.


0.7.1 (Wario v14) — Removed driving and loading GIFs, their extracted frames, and their full-screen triggers. Stage selection and loading now show the normal companion lobby. Original pyramid intro remains unchanged. Replaced PERFECT with the user-supplied 498 x 448 GIF (11 frames, 50 ms each); original GIF retained byte-for-byte, all frames extracted at 538 x 468 using nearest-neighbor fill without cropping. Completion timing and mode detection remain as in 0.7.0. Map direction and right-facing portraits unchanged.

0.7.2 / v15: Golden Pyramid manual default; Auto removed, selected theme consistent across gameplay and settings. Warm brick backdrop and new pixel-beveled rims for cards, rows and controls. Removed player-facing art provenance/animation labels, actor IDs, unavailable boss HP, and redundant UI hints; retained gameplay information and all existing controls except duplicate animation toggle in Monsterpedia (still in Settings). Existing intro and completion frames unchanged.

v0.7.3 / Wario v16
- Classic Purple is now the first/default manual theme, using the existing purple brick artwork and a purple beveled rim. Other manual themes remain available; Auto remains removed.
- Game Goals in Settings opens a separate bounded progress page. Previous/Next pages show four entries each; Back returns to Settings. All 24 original stage/boss records remain available. No oversized stretched decorative frame surrounds the list; bosses no longer display empty jewel slots.
- Map room selection is now owned by Lua state rather than stale UI bindings. A live room/stage transition returns to the current room. Recenter and the Map Settings shortcut reset preview state. Inspections are hidden when the marker is outside the viewport or filtered. Paused native rendering uses matching camera geometry only; changed views use the original-art fallback until gameplay resumes. Actor selection tokens distinguish sprite slots.
- Existing game art, intro and PERFECT animation assets are unchanged. No ROM included or game memory writes.
