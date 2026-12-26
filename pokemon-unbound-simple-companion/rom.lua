-- Every address the pack reads from Pokemon Unbound 2.1.1 (a FireRed 1.0 hack on CFRU). RAM keeps FireRed's layout;
-- the bag moved out of the save block. ROM tables the hack repointed are read through its header pointers. Each was
-- checked against the game's own screens (see NOTES.md).

local function ptr(a) return mem.u32(0x08000000 + a) end

local R = {
  -- RAM
  PARTY_COUNT = 0x02024029, PARTY = 0x02024284, ENEMY_PARTY = 0x0202402C,
  SB1_PTR = 0x03005008, SB2_PTR = 0x0300500C,
  SB1_MONEY = 0x290, SB1_FLAGS = 0x0EE0, SB1_VARS = 0x1000, SB1_STATS = 0x1200,
  FLAGS_EXT = 0x0203B174, VARS_EXT = 0x0203B374,
  DEX_SEEN = 0x0202583C, DEX_CAUGHT = 0x020258B9, DEX_COUNT = 809,
  PLAYER_OBJECT = 0x02036E38, MAP_HEADER = 0x02036DFC, MAIN = 0x030030F0,
  -- battle
  MONS = 0x02023BE4, COUNT = 0x02023BCC, TYPE_FLAGS = 0x02022B4C, PARTY_INDEXES = 0x02023BCE,
  BUFFER_A = 0x02022BC4, BUFFER_B = 0x020233C4, EXEC_FLAGS = 0x02023BC8, CONTROLLER_FUNCS = 0x03004FE0,
  ACTION_CURSOR = 0x02023FF8, MOVE_CURSOR = 0x02023FFC,

  -- the bag's pockets: { address, slots } of { u16 item, u16 quantity }
  POCKETS = {
    items = { 0x0203BB20, 450 }, key = { 0x0203C228, 75 }, balls = { 0x0203C354, 50 },
    tms = { 0x0203C41C, 128 }, berries = { 0x0203C61C, 75 },
  },

  MESSAGE = 0x0202298C, -- gDisplayedStringBattle
  BAG_POCKET = 0x0203AD02, -- where the Cube opens: 0 items, 1 key items, 2 balls (read in the game's own bag)

  -- code
  CB2_OVERWORLD = 0x080565B5,
  RUN_COMMAND = 0x0802E3B4, -- PlayerBufferRunCommand
  RUN_LITERAL = 0x0802E3F8, PLAYER_COMMANDS = 0x0825089C, -- see RUN_COMMAND

  -- fonts: the same glyphs as FireRed 1.0
  FONT = {
    small = { glyphs = 0x081EAF00, widths = 0x081EEF00, tiles = 2 },
    normal = { glyphs = 0x081FF300, widths = 0x08207300, tiles = 4 },
    male = { glyphs = 0x0820F618, widths = 0x08217618, tiles = 4 },
  },
  FRAMES = 0x08471E8C, STD_FRAME = 0x08471A4C, STD_PAL = 0x08471E4C,

  -- game tables, from the header pointers
  SPECIES_NAMES = ptr(0x144), MOVE_NAMES = ptr(0x148), BASE_STATS = ptr(0x1BC), ABILITY_NAMES = ptr(0x1C0),
  ITEMS = ptr(0x1C8), BATTLE_MOVES = ptr(0x1CC),
  NAT_DEX = 0x09A41FEC, ABILITY_DESCS = 0x0896DE04, MOVE_DESCS = 0x0899F194, NATURES = 0x08463E60,
  MAPSEC_NAMES = 0x083F1CAC,

  -- the battle screen: textbox tiles / map / palette, the healthbox's colours and element tiles, the status badges'
  -- colours, the trainer's row of balls, and the type chart (3 bytes: attacker,
  -- defender, x10; Unbound's holds Fairy and the Gen VI changes)
  BOX_TILES = 0x08D00000, BOX_MAP = 0x08D0051C, BOX_PAL = 0x08D004D8,
  BOX_COLOURS = 0x08D11B84, ELEMENT_COLOURS = 0x08D11BA4, ELEMENTS = 0x08D11BC4,
  STATUS_COLOURS = 0x0826055A, PARTY_BALLS = 0x08D12404,
  TYPE_CHART = 0x089619C0,

  -- pictures shared by several screens
  ICON_TILES = ptr(0x138), ICON_PALIDX = ptr(0x13C), ICON_PALS = 0x083D3740,
  FRONT_PICS = ptr(0x128), PALETTES = ptr(0x130), SHINY_PALETTES = ptr(0x134),
  ITEM_ICONS = 0x0825A554,

  -- summary screen
  SUM_TILES = 0x08E9A460, SUM_PAL = 0x08E9B310, -- banks 0..4
  SUM_PAL_INFO = 0x08B21264, -- bank 6: the type pictures and the ink
  SUM_PAL_TEXT = 0x084636C0, SUM_PAL_PP = 0x08463700, -- banks 7 and 8 (8 is the header's and the moves' ink)
  SUM_BG = 0x08463B88, SUM_BG_DETAIL = 0x08463C80,
  SUM_INFO = 0x08E9B598, SUM_SKILLS = 0x08E9B750, SUM_MOVES = 0x08E9B950, SUM_DETAIL = 0x08E9BA30,
  SUM_EGG = 0x08E9BBCC,
  MENU_INFO = 0x08B1EE64, -- type pictures
  CATEGORY = 0x08AC9B20, -- physical, special, status: 3 x 2 tiles each
  GRADES = 0x08830340, -- the sixteen IV grades E- .. S, 2 tiles each
  HEART = 0x08AC9620, HEART_PAL = 0x08AC9664,
  BALL_SHEETS = 0x08A6EEE0, BALL_PALS = 0x08A6EE00, -- per ball: { pointer, size/tag }
  EXP_BAR = 0x08E9B3F0, HP_BAR = 0x08E9B4B8, BAR_PAL = 0x08E9B578,
  HP_PAL_YELLOW = 0x08463AAC, HP_PAL_RED = 0x08463ACC,
  SUM_CURSOR = 0x08E9B188, SUM_CURSOR_PAL = 0x08463720,
  SHINY_STAR = 0x08463B64, SHINY_STAR_PAL = 0x08463B44,
  CURED = 0x08463B20, CURED_PAL = 0x08463B00, -- the dot after Pokerus is cured
  GMAX = 0x08AC94E8, GMAX_PAL = 0x08AC9548,
  AIL_TILES = 0x08E9BF48, AIL_PAL = 0x08E9BF28,
  KEYPAD = 0x081EA710, -- the button hints: A, B, L (2 tiles), R (2), START (3), SELECT (3), the D-pad
  -- the Pokedex: backdrop tiles (packed; the game draws the paper tile itself), the list's and the bars' palettes (the
  -- bars' last colour is the purple), the ball's colours, the entries by national number (36 bytes: category, height,
  -- weight, text) and the Borrius order (498 species ids)
  DEX_TILES = 0x08440274, DEX_PAL = 0x084406E0, DEX_BAR_PAL = 0x084408C0, DEX_BALL_PAL = 0x08E95D9C,
  DEX_ENTRIES = 0x09A357CC, BORRIUS = 0x09A3F398, BORRIUS_COUNT = 498,
  EXP_TABLES = 0x08253AE4,

  -- party menu: backdrop, 14 x 5 slot box tilemaps (normal, egg, empty), sprites
  PARTY_TILES = 0x088001D0, PARTY_MAP = 0x088008E0, PARTY_PAL = 0x08800470,
  BOX = 0x0845A180, BOX_NOHP = 0x0845A1C8, BOX_EMPTY = 0x0845A210,
  PARTY_BALL = 0x08E82BE8, PARTY_BALL_PAL = 0x08E82E7C, -- closed, then open
  PARTY_AIL = 0x08E82EA0, PARTY_AIL_PAL = 0x08E830A4,
  HELD = 0x0845A3AC, HELD_PAL = 0x0845A3EC,

  -- the bag ("the Cube"): window, cube sprite (frames: Balls 1, Items 2, Key Items 3), scroll arrows
  BAG_TILES = 0x08EF1B68, BAG_MAP = 0x08EF1DF0, BAG_PAL = 0x08EF1F28,
  CUBE = 0x08EF283C, CUBE_PAL = 0x08EF2F44,
  ARROWS = 0x08463328, ARROWS_PAL = 0x08463308,
  SELECT_BADGE = 0x08452F80, -- 24 x 16
  REGISTERED = 0x3D24, -- the SELECT item, in save block 1

  -- TM Case and Berry Pouch
  CASE_TILES = 0x08EF3234, CASE_MAP = 0x08EF342C, CASE_PAL = 0x08EF354C,
  POUCH_TILES = 0x08EF1868, POUCH_MAP = 0x08EF1A28, POUCH_PAL = 0x08EF1B30,
  POUCH_SPRITE = 0x08EF2400, POUCH_SPRITE_PAL = 0x08EF2814,
  HM_BADGE = 0x08E99118, -- 16 x 16
  TM_MOVES = 0x09A42B2A, -- move of TM / HM number 1..128 (HMs from 121)
  LEARNSETS = 0x09650484, -- 16 bytes a species: bit (number - 1)

  -- the game's strings
  -- the trainer card: art, the player's picture and the colours chosen for the player
  CARD = {
    tiles = 0x09FDA2BC, front = 0x09FDA820, backTiles = 0x09FDAA4C, back = 0x09FDB2AC,
    pal0 = 0x09FDAA2C, pals = 0x09FB76B4, star = 0x09FDB5E0, starPal = 0x09FDB624,
    pics = 0x0823957C, picPals = 0x08239A1C, months = 0x09FE6BF8,
    skin = 0x08A694DC, hair = 0x08A694F0, cloth = 0x08B2A170, trim = 0x08B2A138, cloth2 = 0x08B2A1F0,
    trim2 = 0x08B2A1A8,
    badges = { { 0x09FC31FC, 0x000, 0x09FC351C }, { 0x09FC31FC, 0x200, 0x09FC351C }, { 0x09FC31FC, 0x400, 0x09FC351C },
      { 0x09FC3544, 0x000, 0x09FC3724 }, { 0x09FC31FC, 0x600, 0x09FC351C }, { 0x09FC374C, 0x000, 0x09FC385C },
      { 0x09FC3544, 0x200, 0x09FC3724 }, { 0x09FC3880, 0x000, 0x09FC3960 } },
  },

  -- the start menu's bar, which the pack uses for its tab row: tiles and map, bank 13's palette (all packed), the
  -- sheet of icons (32 x 32 each, packed) and the cube / box that follow it, and the icons' own colours
  START_BAR = {
    tiles = 0x08B1BBE0, map = 0x08B1BCE8, pal = 0x08B1BDC0, sheet = 0x08B1B3B8, more = 0x08B1BA60, iconPal = 0x08B1BA40,
  },

  -- the town map: its art, its grid of places, and the routine that places the player's head
  TOWN_MAP = {
    tiles = 0x0842D7D0, map = 0x083F089C, frameTiles = 0x083F0330, frameMap = 0x083F0E0C, pal = 0x083EF2DC,
    cursor = 0x083EF4E0, cursorPal = 0x083EF25C, dot = 0x08EF3D24, dotPal = 0x08EF3D50,
    icons = { { 0x08EF3E24, 0x08EF3EA8 }, { 0x08EF3D70, 0x08EF3E04 } }, -- boy, girl: tiles, palette
    grid = 0x083F2490, visitFlags = 0x09FB4594, -- u16 per section from 0x57
    position = 0x09EC1E00, cursorPtr = 0x020399E4, regionMapPtr = 0x020399D4,
  },

  -- the Settings menu: backdrop (tiles, map, palette), the three pages' titles, the rows' tables (12 bytes: name,
  -- values, description), the pools of the lists, the "Frame" word
  SETTINGS = {
    tiles = 0x09FC2E2C, map = 0x09FC2F90, pal = 0x09FC3088,
    titles = { 0x09F4DB6A, 0x09F4DB88, 0x09F4DB7A }, general = 0x09FB3788, battle = 0x09FB3930,
    overworld = 0x09FB3CC4, wild = 0x09FB3B74, trainer = 0x09FB3A7C, frame = 0x08419E0A,
  },

  STR = {
    info = 0x08419C1D, skills = 0x08419C2A, moves = 0x08419C39,
    memoTrade = 0x08419782, memoFateful = 0x084197B8, memoMet = 0x08419822, memoProbably = 0x08419860,
    memoEgg = 0x08419B18, memoHatched = 0x084198B4, eggLong = 0x08419B44, eggSome = 0x08419B7B, eggSoon = 0x08419BAE,
    eggAlmost = 0x08419BDB,
    closeBag = 0x084162F5,
    tmCase = 0x084166D3, close = 0x084166DB, closeCase = 0x084166E1,
    berryPouch = 0x0841670A, closePouch = 0x08416716,
  },
}

-- Another ROM with the same game code (FireRed itself, another hack) keeps these words elsewhere.
local ANCHORS = {
  { 0x000128, 0x09A1D5B4 }, { 0x000144, 0x0966A98C }, { 0x000148, 0x08A40A10 }, { 0x0001BC, 0x099E0C9C },
  { 0x0001C8, 0x08876200 }, { 0x0001CC, 0x08A769AF },
}

-- true, or false and why
function R.check()
  if mem.u32(0x080000AC) ~= 0x45525042 or mem.u8(0x080000BC) ~= 0 then
    return false, "This pack reads Pokemon Unbound only."
  end
  for _, a in ipairs(ANCHORS) do
    if mem.u32(0x08000000 + a[1]) ~= a[2] then
      return false, "The pack reads Pokemon Unbound 2.1.1. This ROM is a different game or version."
    end
  end
  return true
end

return R
