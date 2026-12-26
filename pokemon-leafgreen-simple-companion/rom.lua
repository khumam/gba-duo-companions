-- Every address the pack reads, for Pokemon LeafGreen (US / Europe) Rev 1. RAM is the same as FireRed's; the ROM
-- tables and code were found by matching FireRed Rev 1's bytes, or what its pointers lead to (see NOTES.md).

local function rom(a) return 0x08000000 + a end

local R = {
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
  CB2_OVERWORLD = rom(0x0565C9),
  RUN_COMMAND = rom(0x02E3C8), -- PlayerBufferRunCommand

  -- fonts: glyphs, then the width of each. A glyph is 8x8 tiles of 2 bits per pixel: the small font has two, one above
  -- the other; the others have four (two by two).
  FONT = {
    small = { glyphs = rom(0x1EAF4C), widths = rom(0x1EEF4C), tiles = 2 },
    normal = { glyphs = rom(0x1FF34C), widths = rom(0x20734C), tiles = 4 },
    male = { glyphs = rom(0x20F664), widths = rom(0x217664), tiles = 4 },
  },
  FRAMES = rom(0x4717D8), -- { tiles, palette } x 10: the OPTION screen's FRAME types
  STD_FRAME = rom(0x471398), STD_PAL = rom(0x471798), -- the plain grey frame of message boxes

  -- game tables
  SPECIES_NAMES = rom(0x245F2C), MOVE_NAMES = rom(0x2470E0),
  TYPE_NAMES = rom(0x24F1EC), ABILITY_NAMES = rom(0x24FC8C),
  ABILITY_DESCS = rom(0x24FB54), ITEMS = rom(0x3DAED4),
  BASE_STATS = rom(0x2547D0), NAT_DEX = rom(0x25203A),
  BATTLE_MOVES = rom(0x250C50), MOVE_DESCS = rom(0x488034),
  NATURES = rom(0x4638F0), TYPE_CHART = rom(0x24F09C),
  EXP_TABLES = rom(0x253B30), TM_MOVES = rom(0x45A29C),
  MAPSEC_NAMES = rom(0x3F1B58), REGION_GRID = rom(0x3F233C),

  -- pictures shared by several screens
  ICON_TILES = rom(0x3D364C), ICON_PALIDX = rom(0x3D3D2C), ICON_PALS = rom(0x3D35EC),
  FRONT_PICS = rom(0x2350F8), PALETTES = rom(0x237358), SHINY_PALETTES = rom(0x238118),
  ITEM_ICONS = rom(0x3D4140),

  -- party menu
  PARTY_TILES = rom(0xE82780), PARTY_MAP = rom(0xE82B30), PARTY_PAL = rom(0xE82A48),
  BOX_MAIN = rom(0x459C10), BOX_MAIN_NOHP = rom(0x459C56), BOX_WIDE = rom(0x459C9C),
  BOX_WIDE_NOHP = rom(0x459CD2), BOX_EMPTY = rom(0x459D08),
  BALL_TILES = rom(0xE82C68), BALL_PAL = rom(0xE82EFC),
  AIL_TILES = rom(0xE82F20), AIL_PAL = rom(0xE9BFA8),
  HELD_TILES = rom(0x459E3C), HELD_PAL = rom(0x459E7C),

  -- summary screen
  SUM_TILES = rom(0xE9A4E0), SUM_PAL = rom(0xE9B390), -- banks 0..4
  SUM_PAL_TEXT = rom(0x463150), SUM_PAL_PP = rom(0x463190), -- banks 7 and 8
  SUM_BG = rom(0x463618), SUM_BG_DETAIL = rom(0x463710), SUM_INFO = rom(0xE9B618),
  SUM_SKILLS = rom(0xE9B7D0), SUM_MOVES = rom(0xE9B9D0), SUM_DETAIL = rom(0xE9BB1C),
  SUM_BALL = rom(0xD01724), SUM_BALL_PAL = rom(0x2620AC),
  EXP_BAR = rom(0xE9B470), HP_BAR = rom(0xE9B538), BAR_PAL = rom(0xE9B5F8),
  HP_PAL_YELLOW = rom(0x46353C), HP_PAL_RED = rom(0x46355C),
  SUM_CURSOR_L = rom(0x4631D0), SUM_CURSOR_R = rom(0x4632FC),
  SUM_CURSOR_PAL = rom(0x4631B0),
  MENU_INFO = rom(0xE95E5C), MENU_INFO_PAL = rom(0xE95E3C), -- type pictures; also bank 6
  KEYPAD = rom(0x1EA75C), -- the button pictures of the hints

  -- bag screen
  BAG_TILES = rom(0xE8314C), BAG_MAP = rom(0xE83340), BAG_PAL = rom(0xE83634),
  BAG_PAL_FEMALE = rom(0xE83684), BAG_SPRITE = rom(0xE836AC),
  BAG_SPRITE_FEMALE = rom(0xE83E3C), BAG_SPRITE_PAL = rom(0xE845E0),
  ARROWS = rom(0x462DB8), ARROWS_PAL = rom(0x462D98),
  TEXT_PAL = rom(0x452B28), -- the menus' text colours

  -- TM CASE and BERRY POUCH
  CASE_TILES = rom(0xE84658), CASE_MAP = rom(0xE84AA4), CASE_FRONT = rom(0xE84BF0),
  CASE_PAL = rom(0xE84D30), CASE_PAL_FEMALE = rom(0xE84DA0), DISC = rom(0xE84E10),
  DISC_PAL = rom(0xE84FA0), DISC_PAL_OFFSET = rom(0x462CC8),
  HM_BADGE = rom(0xE99198), HM_PAL = rom(0x462C10),
  POUCH_TILES = rom(0xE85A50), POUCH_MAP = rom(0xE85CC4), POUCH_PAL = rom(0xE85C24),
  POUCH_PAL_FEMALE = rom(0xE85C74), POUCH_SPRITE = rom(0xE8568C),
  POUCH_SPRITE_PAL = rom(0xE85C9C),

  -- Pokedex
  DEX_TILES = rom(0x440120), DEX_PAL = rom(0x440374), DEX_BAR_PAL = rom(0x440554),
  DEX_BALL_PAL = rom(0xE95E1C), DEX_ENTRIES = rom(0x44E2E0),
  FOOTPRINTS = rom(0x43F95C),

  -- trainer card: front, back and backdrop maps; the colours by the number of stars; the trainers' pictures
  CARD = {
    tiles = rom(0xE99278), frontMap = rom(0x3CC59C), backMap = rom(0x3CC830),
    bgMap = rom(0x3CCD74), female = rom(0x3CD14C), badgePal = rom(0x3CD16C),
    starPal = rom(0x3CD1AC), badges = rom(0x3CD494), textPal = rom(0x471738),
    pals = {
      rom(0xE99218), rom(0x3CCE8C), rom(0x3CCF4C), rom(0x3CD00C),
      rom(0x3CD0CC),
    },
    -- entries 135 (boy) and 136 (girl) of the game's trainer picture tables
    pics = rom(0x2395C8 + 135 * 8), picPals = rom(0x239A68 + 135 * 8),
  },

  -- Town Map: the four regions' maps, the machine around them, the icons
  TOWN_MAP = {
    tiles = rom(0x3EF4C8), pal = rom(0x3EF188),
    maps = { rom(0x3F0748), rom(0x3F09A8), rom(0x3F0AB8), rom(0x3F0B9C) },
    frameTiles = rom(0x3F01DC), frameMap = rom(0x3F0CB8),
    icons = { rom(0x3EF3D0), rom(0x3EF448) }, iconPal = rom(0x35B9B8),
    cursor = rom(0x3EF38C), cursorPal = rom(0x3EF108),
    dot = rom(0x3F1784), dotPal = rom(0x3EF168),
  },

  -- battle screen: the textbox and its windows, the healthbox pictures, the player running (for RUN)
  BOX_TILES = rom(0xD00000), BOX_MAP = rom(0xD0051C), BOX_PAL = rom(0xD004D8),
  BOX_COLOURS = rom(0xD11B84), ELEMENT_COLOURS = rom(0xD11BA4), ELEMENTS = rom(0xD11BC4),
  STATUS_COLOURS = rom(0x2605AA), PARTY_BALLS = rom(0xD12404),
  OBJECT_INFO = rom(0x39FE00), OBJECT_PALETTES = rom(0x3A51A8),
  RUN_LITERAL = rom(0x02E40C), PLAYER_COMMANDS = rom(0x2508E8), -- see RUN_COMMAND

  -- the game's strings
  STR = {
    dexList = rom(0x415DE9), dashes = rom(0x415E12), pokemon = rom(0x415E3B),
    ht = rom(0x415E44), wt = rom(0x415E47), lbs = rom(0x415E4C),
    cancel = rom(0x415C1C), seen = rom(0x415C70),
    owned = rom(0x415C76),
    tmCase = rom(0x41657F), close = rom(0x416587), closeCase = rom(0x41658D),
    berryPouch = rom(0x4165B6), closePouch = rom(0x4165C2),
    closeBag = rom(0x4161A1),
    info = rom(0x419AC9), skills = rom(0x419AD6), moves = rom(0x419AE5),
    expPoints = rom(0x419AF9), nextLv = rom(0x419B05), somewhere = rom(0x419ABF),
    memoTrade = rom(0x41962E), memoFateful = rom(0x419664), memoMet = rom(0x4196CE),
    memoProbably = rom(0x41970C), memoHatched = rom(0x419760),
    eggDaycare = rom(0x4198E9), eggTraveler = rom(0x41991A), eggPlace = rom(0x41994E),
    eggTrade = rom(0x4199C4), eggLong = rom(0x4199F0), eggSome = rom(0x419A27),
    eggSoon = rom(0x419A5A), eggAlmost = rom(0x419A87),
  },
}

-- A ROM hack shares the game code but moves tables about. The words the game's own code and header keep for them
-- must still point where this release has them.
local ANCHORS = {
  { rom(0x000128), R.FRONT_PICS }, { rom(0x000144), R.SPECIES_NAMES },
  { rom(0x0001BC), R.BASE_STATS }, { rom(0x0001C8), R.ITEMS },
  { rom(0x011464), R.SPECIES_NAMES }, { rom(0x012768), R.BASE_STATS },
  { rom(0x09A8C0), R.ITEMS }, { rom(0x00E3EC), R.BATTLE_MOVES },
}

-- true, or false and why
function R.check()
  if mem.u32(0x080000AC) ~= 0x45475042 then
    return false, "This pack reads Pokemon LeafGreen (US / Europe) only."
  end
  if mem.u8(0x080000BC) ~= 1 then
    return false, "This pack reads LeafGreen Rev 1 (version 1.1) only."
  end
  for _, a in ipairs(ANCHORS) do
    if mem.u32(a[1]) ~= a[2] then
      return false, "This looks like a changed LeafGreen ROM. The pack reads the original game only."
    end
  end
  return true
end

return R
