-- Every address the pack reads, for both releases of Pokemon FireRed (US / Europe): 1.0 and Rev 1. RAM is the same in
-- both; ROM tables and code moved a little. Each pair was proven by the bytes at it (see NOTES.md).

local REV1 = mem.u8(0x080000BC) == 1

local function rom(r1, r0) return 0x08000000 + (REV1 and r1 or r0) end

local R = {
  REV1 = REV1,

  -- RAM (pret/pokefirered)
  PARTY_COUNT = 0x02024029, PARTY = 0x02024284, ENEMY_PARTY = 0x0202402C,
  SB1_PTR = 0x03005008, SB2_PTR = 0x0300500C,
  PLAYER_OBJECT = 0x02036E38, MAP_HEADER = 0x02036DFC, MAIN = 0x030030F0,
  -- battle
  MONS = 0x02023BE4, COUNT = 0x02023BCC, TYPE_FLAGS = 0x02022B4C, PARTY_INDEXES = 0x02023BCE,
  BUFFER_A = 0x02022BC4, BUFFER_B = 0x020233C4, EXEC_FLAGS = 0x02023BC8, CONTROLLER_FUNCS = 0x03004FE0,
  ACTION_CURSOR = 0x02023FF8, MOVE_CURSOR = 0x02023FFC,
  BAG_POCKET = 0x0203AD02, -- gBagMenuState.pocket: where the bag opens (0 items, 1 key items, 2 balls)
  MESSAGE = 0x0202298C, -- gDisplayedStringBattle

  -- code
  CB2_OVERWORLD = rom(0x0565C9, 0x0565B5),
  RUN_COMMAND = rom(0x02E3C8, 0x02E3B4), -- PlayerBufferRunCommand

  -- fonts: glyphs, then the width of each. A glyph is 8x8 tiles of 2 bits per pixel: the small font has two, one above
  -- the other; the others have four (two by two).
  FONT = {
    small = { glyphs = rom(0x1EAF70, 0x1EAF00), widths = rom(0x1EEF70, 0x1EEF00), tiles = 2 },
    normal = { glyphs = rom(0x1FF370, 0x1FF300), widths = rom(0x207370, 0x207300), tiles = 4 },
    male = { glyphs = rom(0x20F688, 0x20F618), widths = rom(0x217688, 0x217618), tiles = 4 },
  },
  FRAMES = rom(0x471EEC, 0x471E8C), -- { tiles, palette } x 10: the OPTION screen's FRAME types
  STD_FRAME = rom(0x471AAC, 0x471A4C), STD_PAL = rom(0x471EAC, 0x471E4C), -- the plain grey frame of message boxes

  -- game tables
  SPECIES_NAMES = rom(0x245F50, 0x245EE0), MOVE_NAMES = rom(0x247104, 0x247094),
  TYPE_NAMES = rom(0x24F210, 0x24F1A0), ABILITY_NAMES = rom(0x24FCB0, 0x24FC40),
  ABILITY_DESCS = rom(0x24FB78, 0x24FB08), ITEMS = rom(0x3DB098, 0x3DB028),
  BASE_STATS = rom(0x2547F4, 0x254784), NAT_DEX = rom(0x25205E, 0x251FEE),
  BATTLE_MOVES = rom(0x250C74, 0x250C04), MOVE_DESCS = rom(0x488748, 0x4886E8),
  NATURES = rom(0x463EC0, 0x463E60), TYPE_CHART = rom(0x24F0C0, 0x24F050),
  EXP_TABLES = rom(0x253B54, 0x253AE4), TM_MOVES = rom(0x45A86C, 0x45A80C),
  MAPSEC_NAMES = rom(0x3F1D1C, 0x3F1CAC), REGION_GRID = rom(0x3F2500, 0x3F2490),

  -- pictures shared by several screens
  ICON_TILES = rom(0x3D3810, 0x3D37A0), ICON_PALIDX = rom(0x3D3EF0, 0x3D3E80), ICON_PALS = rom(0x3D37B0, 0x3D3740),
  FRONT_PICS = rom(0x23511C, 0x2350AC), PALETTES = rom(0x23737C, 0x23730C), SHINY_PALETTES = rom(0x23813C, 0x2380CC),
  ITEM_ICONS = rom(0x3D4304, 0x3D4294),

  -- party menu
  PARTY_TILES = rom(0xE82700, 0xE82700), PARTY_MAP = rom(0xE82AB0, 0xE82AB0), PARTY_PAL = rom(0xE829C8, 0xE829C8),
  BOX_MAIN = rom(0x45A1E0, 0x45A180), BOX_MAIN_NOHP = rom(0x45A226, 0x45A1C6), BOX_WIDE = rom(0x45A26C, 0x45A20C),
  BOX_WIDE_NOHP = rom(0x45A2A2, 0x45A242), BOX_EMPTY = rom(0x45A2D8, 0x45A278),
  BALL_TILES = rom(0xE82BE8, 0xE82BE8), BALL_PAL = rom(0xE82E7C, 0xE82E7C),
  AIL_TILES = rom(0xE82EA0, 0xE82EA0), AIL_PAL = rom(0xE9BF28, 0xE9BF28),
  HELD_TILES = rom(0x45A40C, 0x45A3AC), HELD_PAL = rom(0x45A44C, 0x45A3EC),

  -- summary screen
  SUM_TILES = rom(0xE9A460, 0xE9A460), SUM_PAL = rom(0xE9B310, 0xE9B310), -- banks 0..4
  SUM_PAL_TEXT = rom(0x463720, 0x4636C0), SUM_PAL_PP = rom(0x463760, 0x463700), -- banks 7 and 8
  SUM_BG = rom(0x463BE8, 0x463B88), SUM_BG_DETAIL = rom(0x463CE0, 0x463C80), SUM_INFO = rom(0xE9B598, 0xE9B598),
  SUM_SKILLS = rom(0xE9B750, 0xE9B750), SUM_MOVES = rom(0xE9B950, 0xE9B950), SUM_DETAIL = rom(0xE9BA9C, 0xE9BA9C),
  SUM_BALL = rom(0xD01724, 0xD01724), SUM_BALL_PAL = rom(0x2620CC, 0x26205C),
  EXP_BAR = rom(0xE9B3F0, 0xE9B3F0), HP_BAR = rom(0xE9B4B8, 0xE9B4B8), BAR_PAL = rom(0xE9B578, 0xE9B578),
  HP_PAL_YELLOW = rom(0x463B0C, 0x463AAC), HP_PAL_RED = rom(0x463B2C, 0x463ACC),
  SUM_CURSOR_L = rom(0x4637A0, 0x463740), SUM_CURSOR_R = rom(0x4638CC, 0x46386C),
  SUM_CURSOR_PAL = rom(0x463780, 0x463720),
  MENU_INFO = rom(0xE95DDC, 0xE95DDC), MENU_INFO_PAL = rom(0xE95DBC, 0xE95DBC), -- type pictures; also bank 6
  KEYPAD = rom(0x1EA780, 0x1EA710), -- the button pictures of the hints

  -- bag screen
  BAG_TILES = rom(0xE830CC, 0xE830CC), BAG_MAP = rom(0xE832C0, 0xE832C0), BAG_PAL = rom(0xE835B4, 0xE835B4),
  BAG_PAL_FEMALE = rom(0xE83604, 0xE83604), BAG_SPRITE = rom(0xE8362C, 0xE8362C),
  BAG_SPRITE_FEMALE = rom(0xE83DBC, 0xE83DBC), BAG_SPRITE_PAL = rom(0xE84560, 0xE84560),
  ARROWS = rom(0x463388, 0x463328), ARROWS_PAL = rom(0x463368, 0x463308),
  TEXT_PAL = rom(0x4530F8, 0x453098), -- the menus' text colours

  -- TM CASE and BERRY POUCH
  CASE_TILES = rom(0xE845D8, 0xE845D8), CASE_MAP = rom(0xE84A24, 0xE84A24), CASE_FRONT = rom(0xE84B70, 0xE84B70),
  CASE_PAL = rom(0xE84CB0, 0xE84CB0), CASE_PAL_FEMALE = rom(0xE84D20, 0xE84D20), DISC = rom(0xE84D90, 0xE84D90),
  DISC_PAL = rom(0xE84F20, 0xE84F20), DISC_PAL_OFFSET = rom(0x463298, 0x463238),
  HM_BADGE = rom(0xE99118, 0xE99118), HM_PAL = rom(0x4631E0, 0x463180),
  POUCH_TILES = rom(0xE859D0, 0xE859D0), POUCH_MAP = rom(0xE85C44, 0xE85C44), POUCH_PAL = rom(0xE85BA4, 0xE85BA4),
  POUCH_PAL_FEMALE = rom(0xE85BF4, 0xE85BF4), POUCH_SPRITE = rom(0xE8560C, 0xE8560C),
  POUCH_SPRITE_PAL = rom(0xE85C1C, 0xE85C1C),

  -- Pokedex
  DEX_TILES = rom(0x4402E4, 0x440274), DEX_PAL = rom(0x440538, 0x4404C8), DEX_BAR_PAL = rom(0x440718, 0x4406A8),
  DEX_BALL_PAL = rom(0xE95D9C, 0xE95D9C), DEX_ENTRIES = rom(0x44E8B0, 0x44E850),
  FOOTPRINTS = rom(0x43FB20, 0x43FAB0),

  -- trainer card: front, back and backdrop maps; the colours by the number of stars; the trainers' pictures
  CARD = {
    tiles = rom(0xE991F8, 0xE991F8), frontMap = rom(0x3CC760, 0x3CC6F0), backMap = rom(0x3CC9F4, 0x3CC984),
    bgMap = rom(0x3CCF38, 0x3CCEC8), female = rom(0x3CD310, 0x3CD2A0), badgePal = rom(0x3CD330, 0x3CD2C0),
    starPal = rom(0x3CD370, 0x3CD300), badges = rom(0x3CD658, 0x3CD5E8), textPal = rom(0x471E4C, 0x471DEC),
    pals = {
      rom(0xE99198, 0xE99198), rom(0x3CD050, 0x3CCFE0), rom(0x3CD110, 0x3CD0A0), rom(0x3CD1D0, 0x3CD160),
      rom(0x3CD290, 0x3CD220),
    },
    -- entries 135 (boy) and 136 (girl) of the game's trainer picture tables
    pics = rom(0x2395EC + 135 * 8, 0x23957C + 135 * 8), picPals = rom(0x239A8C + 135 * 8, 0x239A1C + 135 * 8),
  },

  -- Town Map: the four regions' maps, the machine around them, the icons
  TOWN_MAP = {
    tiles = rom(0x3EF68C, 0x3EF61C), pal = rom(0x3EF34C, 0x3EF2DC),
    maps = { rom(0x3F090C, 0x3F089C), rom(0x3F0B6C, 0x3F0AFC), rom(0x3F0C7C, 0x3F0C0C), rom(0x3F0D60, 0x3F0CF0) },
    frameTiles = rom(0x3F03A0, 0x3F0330), frameMap = rom(0x3F0E7C, 0x3F0E0C),
    icons = { rom(0x3EF594, 0x3EF524), rom(0x3EF60C, 0x3EF59C) }, iconPal = rom(0x35B9D8, 0x35B968),
    cursor = rom(0x3EF550, 0x3EF4E0), cursorPal = rom(0x3EF2CC, 0x3EF25C),
    dot = rom(0x3F1948, 0x3F18D8), dotPal = rom(0x3EF32C, 0x3EF2BC),
  },

  -- battle screen: the textbox and its windows, the healthbox pictures, the player running (for RUN)
  BOX_TILES = rom(0xD00000, 0xD00000), BOX_MAP = rom(0xD0051C, 0xD0051C), BOX_PAL = rom(0xD004D8, 0xD004D8),
  BOX_COLOURS = rom(0xD11B84, 0xD11B84), ELEMENT_COLOURS = rom(0xD11BA4, 0xD11BA4), ELEMENTS = rom(0xD11BC4, 0xD11BC4),
  STATUS_COLOURS = rom(0x2605CA, 0x26055A), PARTY_BALLS = rom(0xD12404, 0xD12404),
  OBJECT_INFO = rom(0x39FE20, 0x39FDB0), OBJECT_PALETTES = rom(0x3A51C8, 0x3A5158),
  RUN_LITERAL = rom(0x02E40C, 0x02E3F8), PLAYER_COMMANDS = rom(0x25090C, 0x25089C), -- see RUN_COMMAND

  -- the game's strings
  STR = {
    dexList = rom(0x415FAD, 0x415F3D), dashes = rom(0x415FD6, 0x415F66), pokemon = rom(0x415FFF, 0x415F8F),
    ht = rom(0x416008, 0x415F98), wt = rom(0x41600B, 0x415F9B), lbs = rom(0x416010, 0x415FA0),
    cancel = rom(0x415DE0, 0x415D70), seen = rom(0x415E34, 0x415DC4),
    owned = rom(0x415E3A, 0x415DCA),
    tmCase = rom(0x416743, 0x4166D3), close = rom(0x41674B, 0x4166DB), closeCase = rom(0x416751, 0x4166E1),
    berryPouch = rom(0x41677A, 0x41670A), closePouch = rom(0x416786, 0x416716),
    closeBag = rom(0x416365, 0x4162F5),
    info = rom(0x419C8D, 0x419C1D), skills = rom(0x419C9A, 0x419C2A), moves = rom(0x419CA9, 0x419C39),
    expPoints = rom(0x419CBD, 0x419C4D), nextLv = rom(0x419CC9, 0x419C59), somewhere = rom(0x419C83, 0x419C13),
    memoTrade = rom(0x4197F2, 0x419782), memoFateful = rom(0x419828, 0x4197B8), memoMet = rom(0x419892, 0x419822),
    memoProbably = rom(0x4198D0, 0x419860), memoHatched = rom(0x419924, 0x4198B4),
    eggDaycare = rom(0x419AAD, 0x419A3D), eggTraveler = rom(0x419ADE, 0x419A6E), eggPlace = rom(0x419B12, 0x419AA2),
    eggTrade = rom(0x419B88, 0x419B18), eggLong = rom(0x419BB4, 0x419B44), eggSome = rom(0x419BEB, 0x419B7B),
    eggSoon = rom(0x419C1E, 0x419BAE), eggAlmost = rom(0x419C4B, 0x419BDB),
  },
}

-- A ROM hack shares the game code but moves tables about. The words the game's own code and header keep for them
-- must still point where these two releases have them.
local ANCHORS = {
  { rom(0x000128, 0x000128), R.FRONT_PICS }, { rom(0x000144, 0x000144), R.SPECIES_NAMES },
  { rom(0x0001BC, 0x0001BC), R.BASE_STATS }, { rom(0x0001C8, 0x0001C8), R.ITEMS },
  { rom(0x011464, 0x011450), R.SPECIES_NAMES }, { rom(0x012768, 0x012754), R.BASE_STATS },
  { rom(0x09A8EC, 0x09A8D8), R.ITEMS }, { rom(0x00E3EC, 0x00E3D8), R.BATTLE_MOVES },
}

-- true, or false and why
function R.check()
  if mem.u32(0x080000AC) ~= 0x45525042 or mem.u8(0x080000BC) > 1 then
    return false, "This pack reads Pokemon FireRed (US / Europe) only."
  end
  for _, a in ipairs(ANCHORS) do
    if mem.u32(a[1]) ~= a[2] then
      return false, "This looks like a changed FireRed ROM. The pack reads the original game only."
    end
  end
  return true
end

return R
