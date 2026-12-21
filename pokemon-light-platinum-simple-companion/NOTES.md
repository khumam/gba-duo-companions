# Pokémon Light Platinum — simple pack (0.1.0)

Second-screen copy of the game's own menus (party, summary, bag, Pokédex + entry, trainer card, PokéNav region map,
option) plus a battle "command centre". Built 2026-12-20/21 from the Ruby simple pack. **Not device-tested.** Written
for the US ROM `Pokemon - Light Platinum (U).gba` (header `POKEMON RUBYAXVE`, CRC32 `4b04b0c7`). Whether the user
meant this ROM by "pokemon platinum" was an assumption (DS Platinum cannot run in the app).

## What Light Platinum is, for this pack
A Ruby hack that keeps Ruby's code and RAM layout.
- RAM: identical to Ruby (gPlayerParty 0x03004360, count 0x03004350, gEnemyParty 0x030045C0, SB1 0x02025734,
  SB2 0x02024EA4, gMapHeader 0x0202E828, gBattleMons 0x02024A80, ...). `rom.lua` uses Ruby's offsets only.
- ROM assets: 110 of 136 reads are byte-identical to Ruby. Tables/palettes/strings differ in place (names, base stats,
  moves, items, dex text, region grid + entries, map palette, trainer palettes, ...) and the pack just reads them.
- Pictures that **moved**: PARTY_TILES 0x904AC0, PARTY_MAP 0x905010, HP_TILES 0x905130, BAG_SHEET_GIRL 0xC11390,
  TRAINER_PIC_BOY/GIRL 0x91F1B0/0x91F530, MAP_TILES 0x7F8E10, MAP_MAP 0x7F9BE0 (found by comparing the pointer
  tables of the two ROMs; script in this session, 2026-12-20). MAP_PAL keeps its address (0x3E5D60), new content.
- `R.check()`: game code AXVE, revision 0, anchors, and species 252 must be TURTWIG (so plain Ruby is refused:
  "This pack reads Pokemon Light Platinum only, not Ruby."). Manifest `match` also pins gameCode + crc32.
- Species 252-276 (Ruby's unused slots) hold Gen 4/5 Pokémon; tables keep Ruby's size. Item table valid to 376.
- Pokédex: regional list counts numbers <= 202 only (HOENN_DEX at 0x1FC1E0). **National mode was never observed**
  (writing SB2+0x1A=0xDA, +0x19=1, +0x1B=0xB9 did not switch the game's list), so the pack keeps Ruby's logic and the
  386 national limit; dex entry text exists for 1-386 only.
- "Seen" is kept in three copies (SB2+0x5C, SB1+0x938, SB1+0x3A8C); the game opens/counts only when they agree.
  Owned: SB2+0x28 (one copy). The pack reads SB2+0x5C only.
- Start-menu entries are gated by SYS flags shifted by -0x60 from Ruby: flags 0x800-0x803 (byte SB1+0x1220+0x100 = 0x0F)
  show POKéDEX / POKéMON / POKéNAV. The region map's hidden sections keep Ruby's flags 0x848/0x849 (the code at
  0xFB984/0xFB99C is byte-identical).
- The region map is LP's own art. REGION_GRID (0x3E6E50) and REGION_ENTRIES (0x3E73C4) were rewritten in place, so the
  map code works unchanged; the tap areas (`SPOTS` in `art/layout.py`) were regenerated from LP's grid (bounding box of
  each section id, big first, small on top).

## Checked (real script.c host build, `GBADUO_HOST_TEST`, not Robolectric alone)
- probe true on LP, false on Ruby. Load 613k instructions. Per first tick: party 540k, submenu 180-610k, summary tabs
  360-420k, bag 330-420k, dex 530k, entry 490k, card 340k, map 350k, option 770k (8 ms), battle command 620k (9 ms),
  moves 660k (10 ms). All under 1M / 25 ms.
- Every `gfx:` key `update()` returns is bound in layout.json (party, submenu, summary x4, bag, dex, entry x2, card,
  map, option, battle command + moves, summary-from-battle).
- Actions: slot (swap writes 200 B), switch, pocket, bagRow, bagScroll, dexRow, dexJump, dexNext, dexPage, spot, flip,
  next, peek, back, ball; battle setAction 0-3 and setMove each write 17 B on a real wild-battle dump
  (Bidoof vs Chimchar, command menu and move list); option speed/scene/style/button/frame write 1-2 B, sound is read
  only. Unknown action errors cleanly.
- One verified game write: the bytes the pack writes for TEXT SPEED FAST + BATTLE SCENE OFF + STYLE SET + BUTTON LR
  (u16 0x0602 at SB2+0x14, byte 1 at SB2+0x13) put the game's own OPTION window on exactly those values (harness shot).
- New game, no .sav (`art/harness/newgame.steps`): waiting at the title and the speech, ready from the naming screen on.
- Pixel diff against harness screenshots (tolerance 7): party 704 px left (slot sprites in another animation phase,
  a few glyph edges), bag 644 px, option 1846 px of which most are the two extra rows (GAME CHANGES / WIDE VIEW replace
  the game's CANCEL on purpose). Card 160 px. Summary was compared by eye only (the INFO shot I had was mid-fade).
- LP's message-window text is bluish, not Ruby's grey: ink #52525a, shadow #a5a5ad (Ruby pack: #4a4a4a / #d6d6ce).
  Changed in window, party, bag, dex, option and battle; option's two grey inks are #2f2e32 / #5d5c61. Found because the
  first party diff covered whole glyphs. LP's own palette sits at ROM 0xE0D22C (shadow 0x5694, ink 0x2D4A).
  Summary and the other pages' own palettes were left as in Ruby.

## Bug found on the way (fixed here)
`party.lua` appended to the table `G.enc("Do what with ")` returns (cached), so the submenu prompt grew by the nickname
every tick. Fixed by copying. **The Ruby and Sapphire simple packs still have the same lines (party.lua:243).**

## Forcing a wild battle in the LP bedroom (harness)
`wr:0202E828=082930B4:4` (layout ptr), SB1 map `wr:02025738=0:1 wr:02025739=10:1`, metatile 0x300D into the backup map
(base 0x02029828, u16, stride 25, rows 3-7), then walk `hold:10:14 w6 hold:20:14 w6` until "Wild WURMPLE appeared!".

## Not done / open
- Device test on the Thor. The battle command centre is the pack's own layout (not a copy of a game screen), so there
  is nothing to diff it against; it was checked for content and writes only.
- National-dex behaviour (see above). Summary page Contest-move names were not diffed against LP.
- No Wide view check on LP (game.lua is the Ruby one, unchanged).
- Listed in companions.json / README as 0.1.0 (release prep 2026-12-21).
