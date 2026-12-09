"""Original pixel art in the game's menu colours: the tab-bar gear's neighbours, card pips, the hexagon emblems that
stand in for people (heroes, card faces, boss entries) and the eight battle-spell marks.

    python3 art/ui.py        (from the pack folder; the gear: skill/tools/packkit/svgicon.py)
"""
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "img")


def hexagon(w, h, fill, edge):
    s = 4
    im = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = [(w / 2, 0), (w - 1, h * .26), (w - 1, h * .74), (w / 2, h - 1), (0, h * .74), (0, h * .26)]
    pts = [(x * s, y * s) for x, y in pts]
    d.polygon(pts, fill=fill)
    d.line(pts + pts[:2], fill=edge, width=2 * s, joint="curve")
    return im.resize((w, h), Image.LANCZOS)


def pip(on):
    rows = ["...o...", "..oao..", ".oaaao.", "oaabaao", "oabbbao", "oaabaao", ".ooooo."]
    if on:
        pal = {"o": "#c86a08", "a": "#f7c531", "b": "#fff6a8"}
    else:
        pal = {"o": "#3a1d14", "a": "#5c564e", "b": "#5c564e"}
    im = Image.new("RGBA", (7, 7), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((x, y), tuple(int(pal[ch][i:i + 2], 16) for i in (1, 3, 5)) + (255,))
    return im


# 8x8 marks for Flipendo, Verdimillious, Incendio, Petrificus Totalus, Wingardium Leviosa, Spongify, Diffindo, Glacius
SPELLS = [
    ("#1878d0", "#d8f4ff", ["..###...", ".#...#..", ".....#..", "....#...", "...#....", "..#.#...", ".#.#.#..", "........"]),
    ("#18902c", "#c8ff9c", ["......#.", ".....##.", "....##..", "...##...", "..##....", ".##.....", ".#...#..", "........"]),
    ("#702878", "#ffb040", ["....#...", "...##...", "..###...", "..##.#..", ".###.##.", ".######.", "..####..", "........"]),
    ("#b0a018", "#fffbd0", ["..####..", ".#....#.", "#..##..#", "#.#..#.#", "#.#..#.#", "#..##..#", ".#....#.", "..####.."]),
    ("#4858c8", "#e0e8ff", [".....##.", "....###.", "...###..", "..###...", ".###....", ".##.....", "#.......", "........"]),
    ("#8a5a30", "#f0c878", ["........", ".######.", ".#....#.", ".#.##.#.", ".#.##.#.", ".#....#.", ".######.", "........"]),
    ("#487818", "#f0f850", ["#.....#.", ".#...#..", "..#.#...", "...#....", "..#.#...", "##...##.", "##...##.", "........"]),
    ("#2048a8", "#a8d8ff", ["....#...", ".#..#..#", "..#.#.#.", "...###..", ".######.", "...###..", "..#.#.#.", ".#..#..#"]),
]


def spell(bg, fg, rows):
    im = Image.new("RGBA", (8, 8), bg)
    d = ImageDraw.Draw(im)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                d.point((x, y), fill=fg)
    for corner in ((0, 0), (7, 0), (0, 7), (7, 7)):
        im.putpixel(corner, (0, 0, 0, 0))
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fill, edge in (("on", "#4a2c1c", "#f7c531"), ("off", "#c9a878", "#a88458")):
        for size, (w, h) in (("s", (24, 26)), ("m", (40, 44)), ("l", (64, 70)), ("xl", (120, 132)), ("c", (72, 80))):
            hexagon(w, h, fill, edge).save(os.path.join(OUT, "hex-%s-%s.png" % (name, size)))
    pip(True).save(os.path.join(OUT, "pip-on.png"))
    pip(False).save(os.path.join(OUT, "pip-off.png"))
    for i, s in enumerate(SPELLS):
        spell(*s).save(os.path.join(OUT, "sp%d.png" % (i + 1)))
    print("wrote", OUT)
