"""Where things sit on the pack's 248 x 216 grid (one unit per game pixel). ui.py draws the windows here and
layout.py puts the live values on top."""

W, H = 248, 216
RAIL_Y = 190                                  # the lime rail the tabs sit on
TABS = ("folder", "library", "megaman", "mail", "items")
TAB_X, TAB_STEP, TAB_W, TAB_Y, TAB_H = 4, 43, 40, 194, 18
GEAR_X, GEAR_W = 222, 22

CARD = (8, 18, 80, 135)                       # chip card: x, y, w, h
FPANEL = (93, 18, 148, 163)                   # folder / pack window: 9 rows of 16
FROWS = (90, 34, 146, 144)
LPANEL = (93, 16, 148, 172)                   # library window
LROWS = (96, 33, 144, 144)

HPBOX_MM = (10, 17, 84, 15)
BUSTER = (133, 17, 108, 76)
NCBOARD = (7, 86, 101, 102)                   # MegaMan page: the small NaviCust grid (20 px cells)
TIMES = (109, 94, 132, 94)

MAILTOP = (7, 15, 234, 82)
MAILBOX = (7, 98, 234, 90)

SUBPANEL = (8, 16, 100, 98)
HPBOX_IT = (133, 19, 84, 15)
DESCBOX = (116, 39, 118, 48)
USEBTN = (116, 92, 117, 16)
KEYSTRIP = (7, 115, 234, 13)
KEYPANEL = (16, 128, 217, 60)

BIGBOARD = (8, 18, 127, 152)                  # NaviCust page: 24 px cells
PARTS = (139, 18, 102, 102)
INFO = (139, 124, 102, 64)
