"""Generate original repeating textures for the cobalt deck and stone duel screens."""
from pathlib import Path

from PIL import Image, ImageDraw

output = Path(__file__).resolve().parents[1] / "assets" / "ui"
output.mkdir(parents=True, exist_ok=True)

deck = Image.new("RGB", (24, 24), "#0c368e")
draw = ImageDraw.Draw(deck)
draw.polygon([(0, 1), (7, 1), (12, 6), (12, 11), (6, 17), (0, 17)], fill="#0d409e")
draw.polygon([(12, 1), (18, 1), (23, 6), (23, 16), (18, 21), (12, 21),
              (9, 18), (15, 12), (15, 6)], fill="#11317b")
draw.line([(0, 1), (7, 1), (12, 6), (12, 11)], fill="#1a53ac")
draw.line([(0, 18), (7, 18), (12, 13)], fill="#08286f")
deck.save(output / "deckfield.png")

field = Image.new("RGB", (20, 20), "#665037")
draw = ImageDraw.Draw(field)
for y, offset in ((0, 0), (5, 4), (10, 7), (15, 2)):
    draw.line([(0, y), (19, y)], fill="#735a3d")
    for x in range(offset, 20, 10):
        draw.line([(x, y + 1), (x, y + 4)], fill="#584630")
        draw.line([(x + 2, y + 2), (x + 5, y + 2)], fill="#6e563a")
field.save(output / "duelfield.png")

# Small, hard-edged tile surfaces. Alternating plates and corner rivets repeat
# seamlessly so long panels keep the same grain as the compact controls.
def panel_tile(name, base, light, dark, glint):
    tile = Image.new("RGB", (24, 16), base)
    brush = ImageDraw.Draw(tile)
    for top, offset in ((0, 0), (8, 12)):
        for column in range(-24, 48, 24):
            x = column + offset
            brush.line((x, top, x + 20, top), fill=light)
            brush.line((x + 21, top + 1, x + 22, top + 1), fill=light)
            brush.line((x + 23, top + 2, x + 23, top + 5), fill=dark)
            brush.line((x + 3, top + 7, x + 22, top + 7), fill=dark)
            brush.line((x, top + 6, x + 2, top + 6), fill=dark)
            brush.line((x + 4, top + 3, x + 6, top + 3), fill=glint)
            brush.point((x + 17, top + 5), fill=light)
    tile.save(output / f"panel-{name}.png")


panel_tile("blue", "#102957", "#163262", "#0e234a", "#1b3a6d")
panel_tile("inset", "#112041", "#17294e", "#0d1936", "#1a3057")
panel_tile("active", "#174786", "#20538f", "#113971", "#275f9d")
panel_tile("jade", "#193a3d", "#204548", "#143034", "#295253")
panel_tile("sand", "#ebd692", "#f4e1a6", "#deca83", "#f8e6ab")
