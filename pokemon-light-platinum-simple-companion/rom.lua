-- Light Platinum is a Ruby (AXVE 1.0) hack: the RAM is Ruby's and almost every table and picture sits at Ruby's
-- offset (the pack's ROM compare: 110 of 136 reads are byte-identical in the first bytes, the rest are the species
-- and move tables, palettes and the region map the hack changed). Every ROM address the pack reads is here.
-- Offsets are into the ROM. `at` takes Ruby's offset and ignores a second one, so this file keeps the shape it had in
-- the Ruby / Sapphire packs.

local function at(ruby)
  return 0x08000000 + ruby
end

local R = {}

-- ---- RAM (the save blocks do not move in these games) ---------------------------------------------------------------

R.SB1, R.SB2 = 0x02025734, 0x02024EA4
R.PARTY_COUNT, R.PARTY, R.ENEMY_PARTY = 0x03004350, 0x03004360, 0x030045C0
R.PLAYER_AVATAR, R.OBJECT_EVENTS = 0x0202E858, 0x030048A0
R.MAP_HEADER, R.BACKUP_LAYOUT = 0x0202E828, 0x03004870
R.MAIN = 0x03001770
-- the field's main loop: a ROM function (its address with the Thumb bit)
R.CB2_OVERWORLD = at(0x0543A5, 0x0543A9)

-- ---- text and windows -----------------------------------------------------------------------------------------------

R.BIG_GLYPHS, R.BIG_WIDTHS = at(0xEA2C44, 0xEA2DF0), at(0x1E6496, 0x1E6426)
R.SMALL_TILES, R.SMALL_MAP = at(0xEA6BC4, 0xEA6D70), at(0x1E5FF0, 0x1E5F80)
R.FRAMES = at(0x3761F0, 0x376180) -- 20 x { tiles, palette }: the OPTION menu's frame types

-- ---- names and tables -----------------------------------------------------------------------------------------------

R.SPECIES_NAMES, R.BASE_STATS = at(0x1F716C, 0x1F70FC), at(0x1FEC18, 0x1FEBA8)
R.MOVE_NAMES, R.BATTLE_MOVES, R.MOVE_DESCS = at(0x1F8320, 0x1F82B0), at(0x1FB12C, 0x1FB0BC), at(0x3C09D8, 0x3C0A30)
R.ABILITY_NAMES, R.ABILITY_DESCS = at(0x1FA248, 0x1FA1D8), at(0x1FA110, 0x1FA0A0)
R.ITEMS = at(0x3C5564, 0x3C55BC)
R.NATURES = at(0x3C1004, 0x3C105C)
R.NAT_DEX, R.HOENN_DEX = at(0x1FC516, 0x1FC4A6), at(0x1FC1E0, 0x1FC170)
R.EXP_TABLES = at(0x1FDF78, 0x1FDF08)
R.REGION_ENTRIES, R.REGION_GRID = at(0x3E73C4, 0x3E741C), at(0x3E6E50, 0x3E6EA8)
R.CONTEST_MOVES, R.CONTEST_EFFECTS, R.CONTEST_DESCS = at(0x3CF594, 0x3CF5EC), at(0x3D00AC, 0x3D0104), at(0x3CADD4, 0x3CAE2C)
R.TM_MOVES = at(0x376504, 0x376494)
R.DEX_ENTRIES = at(0x3B1858, 0x3B18B0)

-- ---- party menu -----------------------------------------------------------------------------------------------------

R.PARTY_TILES, R.PARTY_MAP, R.PARTY_PAL = at(0x904AC0), at(0x905010), at(0xE716A0) -- the hack drew its own party menu
R.HP_TILES, R.SIGN_TILES = at(0x905130), at(0xE71934)
R.AIL_TILES, R.AIL_PAL = at(0xE72860, 0xE72860), at(0xE72A50, 0xE72A50)
R.HELD_TILES, R.HELD_PAL = at(0x37657C, 0x37650C), at(0x3765BC, 0x37654C)
R.ICON_TILES, R.ICON_PALIDX, R.ICON_PALS = at(0x3BBD20, 0x3BBD78), at(0x3BC400, 0x3BC458), at(0xE966D8, 0xE966D8)

-- ---- summary --------------------------------------------------------------------------------------------------------

R.SUM_TILES, R.SUM_PAL = at(0xE72A78, 0xE72A78), at(0xE73468, 0xE73468)
R.SUM_INFO, R.SUM_EGG, R.SUM_SKILLS = at(0xE73508, 0xE73508), at(0xE74E88, 0xE74E88), at(0xE73D08, 0xE73D08)
R.SUM_BATTLE, R.SUM_CONTEST = at(0xE73E88, 0xE73E88), at(0xE74688, 0xE74688)
R.FRONT_PICS, R.PALETTES, R.SHINY_PALETTES = at(0x1E8354, 0x1E82E4), at(0x1EA5B4, 0x1EA544), at(0x1EB374, 0x1EB304)
R.CHIP_TILES, R.CHIP_PAL, R.CHIP_BANKS = at(0xE71D10, 0xE71D10), at(0xE726E4, 0xE726E4), at(0x3C11D8, 0x3C1230)
R.SUM_CURSOR_TILES, R.SUM_CURSOR_PAL = at(0xE7274C, 0xE7274C), at(0xE72848, 0xE72848)
R.MARK_TILES, R.MARK_PAL = at(0x3E4A14, 0x3E4A6C), at(0x3C131C, 0x3C1374)
R.BALL_SHEETS, R.BALL_PALS = at(0x20A92C, 0x20A8BC), at(0x20A98C, 0x20A91C)
R.SIGN_ID, R.SIGN_PP, R.SIGN_NO = at(0x3C133C, 0x3C1394), at(0x3C137C, 0x3C13D4), at(0x3C13BC, 0x3C1414)
R.A_BUTTON = at(0x3C147C, 0x3C14D4)

-- the game's own words
R.STR = {
  ATTACK = at(0x40F7C6, 0x40F822), DEFENSE = at(0x40F7CD, 0x40F829), SPATK = at(0x40F7D5, 0x40F831), SPDEF = at(0x40F7DD, 0x40F839), SPEED = at(0x40F7E5, 0x40F841),
  HP = at(0x40F7EB, 0x40F847), OT = at(0x40F7EF, 0x40F84B), TYPE = at(0x40F7F3, 0x40F84F), POWER = at(0x40F7F9, 0x40F855), ACCURACY = at(0x40F7FF, 0x40F85B),
  APPEAL = at(0x40F808, 0x40F864), JAM = at(0x40F80F, 0x40F86B), STATUS = at(0x40F813, 0x40F86F), EXP = at(0x40F81A, 0x40F876), NEXT = at(0x40F826, 0x40F882),
  RIBBONS = at(0x40F82F, 0x40F88B), SWITCH = at(0x40F841, 0x40F89D), INFO = at(0x40F87F, 0x40F8DB),
  TITLES = { [0] = at(0x40F848, 0x40F8A4), at(0x40F855, 0x40F8B1), at(0x40F864, 0x40F8C0), at(0x40F871, 0x40F8CD) },
  -- the egg: state, from about to hatch to a long time, and where it came from
  EGG_STATE = { at(0x40F91B, 0x40F977), at(0x40F8EE, 0x40F94A), at(0x40F8BB, 0x40F917), at(0x40F884, 0x40F8E0) },
  EGG_DAYCARE = at(0x42D133, 0x42D18F), EGG_PLACE = at(0x42D164, 0x42D1C0), EGG_TRADE = at(0x42D197, 0x42D1F3), EGG_SPRINGS = at(0x42D1C3, 0x42D21F),
  NATURE = at(0x42D0E7, 0x42D143), MET = at(0x42D0F3, 0x42D14F), EGG_MET = at(0x42D0FB, 0x42D157), TRADED = at(0x42D103, 0x42D15F),
  FATEFUL = at(0x42D118, 0x42D174),
}

-- ---- the bag --------------------------------------------------------------------------------------------------------

R.BAG_TILES, R.BAG_MAP = at(0xE76728, 0xE76728), at(0xE77004, 0xE77004)
R.BAG_PAL_BOY, R.BAG_PAL_GIRL = at(0xE76F94, 0xE76F94), at(0xE76FCC, 0xE76FCC)
R.BAG_SHEET_BOY, R.BAG_SHEET_GIRL, R.BAG_SPRITE_PAL = at(0xE75024, 0xE75024), at(0xC11390), at(0xE76700, 0xE76700)
R.BAG_ARROWS, R.BAG_ARROWS_PAL = at(0x3E5808, 0x3E5860), at(0x3E5948, 0x3E59A0) -- up, down, left, right
R.BAG_ROUND, R.BAG_ROUND_PAL = at(0x3C172C, 0x3C1784), at(0x3C170C, 0x3C1764)
R.BAG_CURSOR_LEFT, R.BAG_CURSOR_MID, R.BAG_CURSOR_RIGHT = at(0x42EA1C, 0x42EA78), at(0x42EADC, 0x42EB38), at(0x42EA9C, 0x42EAF8)
R.STR.CLOSE_BAG, R.STR.RETURN_TO, R.STR.THE_FIELD = at(0x40E6E4, 0x40E73F), at(0x40E75C, 0x40E7B8), at(0x40E6EE, 0x40E749)

-- ---- the Pokedex ----------------------------------------------------------------------------------------------------

R.DEX_TILES = at(0xE86758, 0xE86758)
R.DEX_LIST_FRAME, R.DEX_LIST_BACK = at(0xE96738, 0xE96738), at(0xE9C6DC, 0xE9C6DC)
R.DEX_ENTRY_TABS, R.DEX_ENTRY_BACK = at(0xE96ACC, 0xE96ACC), at(0xE96BD4, 0xE96BD4)
R.DEX_UI = at(0xE874C8, 0xE874C8)
R.DEX_HOENN_PAL, R.DEX_NAT_PAL = at(0xE87AF4, 0xE87AF4), at(0x39F73C, 0x39F584)
R.DEX_MARKS = at(0x39FA7C, 0x39F8C4) -- "No", then the caught ball: two tiles each
R.FOOTPRINTS = at(0x3B4EE4, 0x3B4F3C)

-- ---- the trainer card -------------------------------------------------------------------------------------------------

R.CARD_TILES = at(0xE8B4E0, 0xE8B4E0)
R.CARD_FRONT, R.CARD_BACK, R.CARD_STRIPES = at(0xE8CAC0, 0xE8CAC0), at(0xE8CFC0, 0xE8CFC0), at(0xE8D9C0, 0xE8D9C0)
R.CARD_PALS = at(0xE8C8E0, 0xE8C8E0) -- three palettes for each number of stars
R.CARD_GIRL_PAL, R.CARD_BADGE_PAL, R.CARD_STAR_PAL = at(0x3B5F0C, 0x3B5F64), at(0x3B5F2C, 0x3B5F84), at(0x3B5F4C, 0x3B5FA4)
R.CARD_BADGES = at(0x3B5AB8, 0x3B5B10)
R.CARD_TEXT_PAL, R.CARD_RED_PAL = at(0x1E66B2, 0x1E6642), at(0x3B5F6C, 0x3B5FC4)
R.TRAINER_PIC_BOY, R.TRAINER_PIC_GIRL = at(0x91F1B0), at(0x91F530)
R.TRAINER_PAL_BOY, R.TRAINER_PAL_GIRL = at(0xE5A028, 0xE5A028), at(0xE5A050, 0xE5A050)
R.STR.CARD_TITLE, R.STR.CARD_HOF, R.STR.CARD_LINK = at(0x42C8DC, 0x42C938), at(0x42C8EC, 0x42C948), at(0x42C8FF, 0x42C95B)
R.STR.CARD_TOWER, R.STR.CARD_CONTESTS = at(0x42C924, 0x42C980), at(0x42C943, 0x42C99F)
R.STR.CARD_POKEBLOCKS, R.STR.CARD_TRADES = at(0x42C959, 0x42C9B5), at(0x42C96A, 0x42C9C6)

-- ---- the region map ---------------------------------------------------------------------------------------------------

R.MAP_TILES, R.MAP_MAP, R.MAP_PAL = at(0x7F8E10), at(0x7F9BE0), at(0x3E5D60)
R.FOOT_TILES, R.FOOT_MAP = at(0xE88D4C, 0xE88D4C), at(0xE99FB0, 0xE99FB0)
R.FOOT_PAL, R.FOOT_PAL2 = at(0xE89628, 0xE89628), at(0xE89648, 0xE89648)
R.TITLE_TILES, R.TITLE_PAL = at(0xE88A88, 0xE88A88), at(0xE88A68, 0xE88A68)
R.MAP_CURSOR, R.MAP_CURSOR_PAL = at(0x3E5AF0, 0x3E5B48), at(0x3E5AD0, 0x3E5B28)
R.HEAD_BOY, R.HEAD_BOY_PAL = at(0x3E5C40, 0x3E5C98), at(0x3E5C20, 0x3E5C78)
R.HEAD_GIRL, R.HEAD_GIRL_PAL = at(0x3E5CE0, 0x3E5D38), at(0x3E5CC0, 0x3E5D18)

-- ---- the battle screen ------------------------------------------------------------------------------------------------

R.BOX_TILES, R.BOX_PAL = at(0xD00000, 0xD00000), at(0xD004E0, 0xD004E0) -- the textbox
R.BOX_COLOURS, R.ELEMENT_COLOURS, R.ELEMENTS = at(0xD1212C, 0xD1212C), at(0xD1214C, 0xD1214C), at(0xD1216C, 0xD1216C) -- the healthbox
R.STATUS_COLOURS = at(0xE903F8, 0xE903F8)
R.TYPE_CHART = at(0x1F9720, 0x1F96B0)
R.OBJECT_INFO, R.OBJECT_PALETTES = at(0x36DC58, 0x36DBE8), at(0x37377C, 0x37370C)
-- PlayerBufferRunCommand, the word of its literal pool that names its table, and that table
R.RUN_COMMAND, R.RUN_LITERAL, R.PLAYER_COMMANDS = at(0x02C014, 0x02C014), at(0x02C058, 0x02C058), at(0x1FAD98, 0x1FAD28)

-- ---- checking the ROM -----------------------------------------------------------------------------------------------

-- words the game's own code holds: each must point at the table above, so a changed ROM is refused
local ANCHORS = {
  { at(0x00D324, 0x00D324), R.FRONT_PICS }, { at(0x00FA58, 0x00FA58), R.SPECIES_NAMES }, { at(0x010B64, 0x010B64), R.BASE_STATS },
  { at(0x0A98F0, 0x0A98F0), R.ITEMS }, { at(0x00CA54, 0x00CA54), R.BATTLE_MOVES }, { at(0x040954, 0x040954), R.PALETTES },
}

-- the name of species 252 ("TURTWIG") in the table above: Ruby holds "?" there, so this tells Light Platinum apart
local TURTWIG = "\xCE\xCF\xCC\xCE\xD1\xC3\xC1\xFF"

function R.check()
  if mem.u32(0x080000AC) ~= 0x45565841 then return false, "This pack reads Pokemon Light Platinum (US) only." end
  if mem.u8(0x080000BC) ~= 0 then return false, "This pack reads the first release of Light Platinum only." end
  for _, a in ipairs(ANCHORS) do
    if mem.u32(a[1]) ~= a[2] then return false, "This Light Platinum ROM is changed: the pack cannot read it." end
  end
  if mem.read(R.SPECIES_NAMES + 11 * 252, 8) ~= TURTWIG then return false, "This pack reads Pokemon Light Platinum only, not Ruby." end
  return true
end

return R
