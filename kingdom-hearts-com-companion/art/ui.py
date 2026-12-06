"""Generate the pack's angular pixel trim and battle floor."""
from pathlib import Path

from PIL import Image, ImageDraw


output = Path(__file__).resolve().parents[1] / "assets" / "ui"
output.mkdir(parents=True, exist_ok=True)

plate = Image.new("RGBA", (90, 16))
draw = ImageDraw.Draw(plate)
draw.polygon([(0, 1), (82, 1), (89, 8), (82, 14), (0, 14)], fill="#c0d0ed")
draw.polygon([(0, 2), (81, 2), (87, 8), (81, 13), (0, 13)], fill="#172f70")
draw.line([(0, 12), (81, 12), (86, 8)], fill="#355dd8")
plate.save(output / "heading-plate.png")

rail = Image.new("RGBA", (8, 35))
ImageDraw.Draw(rail).line([(0, 17), (7, 17)], fill="#3266ea")
rail.save(output / "heading-rail.png")

halo = Image.new("RGBA", (38, 28))
draw = ImageDraw.Draw(halo)
draw.ellipse((1, 8, 36, 24), fill="#233577")
draw.ellipse((5, 11, 32, 21), fill="#3154ba")
halo.save(output / "card-halo.png")

floor = Image.new("RGB", (24, 14), "#714c41")
draw = ImageDraw.Draw(floor)
for y, offset in ((0, 0), (7, 6)):
    for x in range(offset - 12, 24, 12):
        draw.polygon([(x + 1, y + 1), (x + 10, y + 1), (x + 11, y + 2),
                      (x + 11, y + 4), (x + 9, y + 5), (x + 2, y + 5),
                      (x, y + 4), (x, y + 2)], fill="#795145")
        draw.line([(x + 2, y + 1), (x + 8, y + 1)], fill="#845a4b")
floor.save(output / "brick.png")
