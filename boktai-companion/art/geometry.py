"""Positions that art/ui.py (the baked windows) and art/layout.py (the live parts) must agree on, in game pixels
on the 248 x 216 screen. 4 px of margin all round; a left column, a right column, the nav under both."""

LEFT, LEFT_END = 4, 105          # left column, inclusive
RIGHT, RIGHT_END = 108, 243      # right column, inclusive
BOTTOM = 188                     # last row of the content; the nav sits below it
HUD_DY = 29                      # the game's HUD (clock, life, gun energy) moved down to end at BOTTOM

# WEAPON wheel plates: (x, y, width, height)
WHEEL = {"battery": (27, 16, 62, 13), "frame": (60, 29, 45, 13), "grenade": (27, 42, 62, 13), "lens": (4, 29, 48, 13)}

# nav: plates drawn NAV_H high at NAV_Y, tapped over TAP_H rows from TAP_Y
NAV_Y, NAV_H, TAP_Y, TAP_H = 194, 18, 190, 26
NAV_PLATES = {"item": 4, "weapon": 78, "map": 152}
NAV_W, GEAR_X, GEAR_W = 70, 226, 18
