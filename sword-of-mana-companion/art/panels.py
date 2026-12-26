"""Draw the original pixel frame corners, detail ring and navigation ornaments."""
from pathlib import Path

from PIL import Image, ImageDraw

assets = Path(__file__).resolve().parents[1] / "assets/ui"
assets.mkdir(parents=True, exist_ok=True)


def frame_corners():
    # Each stair-step meets the straight CSS rails without stretching the art.
    for name, (fill, edge) in {
        "wood": ("#4e301f", "#d3a86b"),
        "ledger": ("#42291d", "#b08a5d"),
        "ink": ("#432c25", "#9e7653"),
        "active": ("#6c4327", "#ffdb8b"),
        "parchment": ("#efe1b7", "#c8a373"),
    }.items():
        corner = Image.new("RGBA", (5, 5))
        draw = ImageDraw.Draw(corner)
        for y, row in enumerate(("...++", "..+##", ".+###", "+####", "+####")):
            for x, pixel in enumerate(row):
                if pixel != ".":
                    draw.point((x, y), fill=edge if pixel == "+" else fill)
        for key, transform in {
            "nw": None, "ne": Image.Transpose.FLIP_LEFT_RIGHT,
            "se": Image.Transpose.ROTATE_180, "sw": Image.Transpose.FLIP_TOP_BOTTOM,
        }.items():
            tile = corner if transform is None else corner.transpose(transform)
            tile.save(assets / f"trim-{name}-{key}.png")


def detail_ring():
    ring = Image.new("RGBA", (70, 70))
    draw = ImageDraw.Draw(ring)
    corners = [(23, 2), (46, 2), (66, 22), (66, 46), (47, 66), (23, 66), (3, 46), (3, 23)]
    draw.line(corners + [corners[0]], fill="#b6855450")
    for x, y in ((35, 2), (66, 34), (35, 66), (3, 34)):
        draw.polygon([(x, y - 2), (x + 2, y), (x, y + 2), (x - 2, y)], fill="#e6b97788")
    ring.save(assets / "detail-ring.png")


def clasp():
    image = Image.new("RGBA", (14, 16))
    draw = ImageDraw.Draw(image)
    draw.polygon([(6, 0), (8, 0), (8, 3), (11, 4), (13, 7), (13, 8), (11, 11),
                  (8, 12), (8, 15), (6, 15), (6, 12), (3, 11), (1, 8), (1, 7), (3, 4), (6, 3)],
                 fill="#bd8451")
    draw.polygon([(7, 3), (11, 8), (7, 12), (3, 8)], fill="#e8ba72")
    draw.polygon([(7, 5), (9, 8), (7, 10), (5, 8)], fill="#fff0bc")
    image.save(assets / "menu-clasp.png")


def zoom_symbols():
    for direction in ("in", "out"):
        image = Image.new("RGBA", (8, 8))
        draw = ImageDraw.Draw(image)
        draw.rectangle((0, 3, 7, 4), fill="#fff2d4")
        if direction == "in":
            draw.rectangle((3, 0, 4, 7), fill="#fff2d4")
        image.save(assets / f"zoom-{direction}.png")


if __name__ == "__main__":
    frame_corners()
    detail_ring()
    clasp()
    zoom_symbols()
