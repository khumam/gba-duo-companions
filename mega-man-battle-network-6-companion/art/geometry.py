"""Where things sit on the pack's 248 x 216 grid (one unit per game pixel). ui.py draws the windows here and
layout.py puts the live values on top."""

W, H = 248, 216
RAIL_Y = 190                                  # the rail the tabs sit on
TABS = ("folder", "library", "megaman", "mail", "items")
TAB_X, TAB_STEP, TAB_W, TAB_Y, TAB_H = 4, 43, 40, 193, 20
GEAR_X, GEAR_W = 222, 22

# Folder page (mockup A): three folder tabs, card and Pack button left, list right
FTAB_X, FTAB_Y, FTAB_W, FTAB_H = (13, 89, 165), 18, 70, 28
FCARD = (8, 49, 80, 120)
FPANEL = (93, 49, 150, 138)
FROWS = (96, 66, 144, 112)                    # 7 rows of 16

CARD = (8, 18, 80, 135)                       # chip card on Pack / Library
PPANEL = (8, 18, 150, 169)                    # pack window
PROWS = (11, 37, 144, 144)
PCARD = (163, 18, 80, 135)
LPANEL = (93, 18, 150, 169)
LROWS = (96, 37, 144, 144)

HPBOX_MM = (10, 17, 86, 15)
NAVIBOX = (10, 35, 86, 56)
BUSTERS = (131, 27, 110, 15, 17)              # x, y, w, h, step
NCBOARD = (8, 95, 92, 92)                     # MegaMan page: the small NaviCust grid (20 px cells)
NCCELLS = (14, 101)
STATBOX = (106, 95, 137, 73)
TIMES = (106, 172, 137, 16)

MAILTOP = (7, 17, 234, 73)
MAILROWS = (11, 21, 226, 66)
MAILBOX = (6, 93, 236, 95)

SUBPLATES = (7, 44, 104, 16)                  # x, y, w, step
HPBOX_IT = (20, 24, 86, 15)
DESCBOX = (122, 18, 120, 75)     # the Use button lies over its bottom edge
USEBTN = (126, 71, 112, 16)
KEYSTRIP = (122, 94, 120, 13)
KEYPANEL = (122, 109, 120, 78)

BIGBOARD = (8, 34, 108, 108)                  # NaviCust page: 24 px cells
BIGCELLS = (14, 40)
PARTS = (130, 18, 112, 102)
INFO = (6, 146, 236, 42)
