"""Generate original pixel corners and centered zoom symbols for this pack."""

from pathlib import Path
from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parents[1] / "assets/ui"
PALETTE = {
    'steel': ('#296188', '#f1f6fa', '#9bbbd3'),
    'key': ('#1d495d', '#e1edf4', '#719fb7'),
    'active': ('#bd8eab', '#f4dfec', '#e2b6ce'),
}


def decorate(node):
    """Add non-interactive art before a window or button's normal content."""
    if isinstance(node, list):
        for child in node:
            decorate(child)
    elif isinstance(node, dict):
        for child in tuple(node.values()):
            decorate(child)
        palette = frame_kind(node.get("class", "").split())
        if palette and "children" in node:
            node["class"] += " pixel-surface px-" + palette
            node["children"].insert(0, {"type": "box", "class": "px-chrome", "children": [
                {"type": "box", "class": "px-vertical"},
                {"type": "box", "class": "px-horizontal"},
                *({"type": "box", "class": f"px-corner {corner}"} for corner in ("nw", "ne", "sw", "se")),
            ]})


def frame_kind(classes):
    if "win" in classes:
        return "steel"
    if {"tab", "st", "zkey", "wait-open"}.intersection(classes):
        return "key"
    return None


def corner_atlas(face, edge, rim):
    corner = Image.new("RGBA", (4, 4))
    draw = ImageDraw.Draw(corner)
    colors = {"#": edge, "r": rim, "f": face}
    for y, row in enumerate(("..##", ".#rr", "#rff", "#rff")):
        for x, key in enumerate(row):
            if key in colors:
                draw.point((x, y), fill=colors[key])
    atlas = Image.new("RGBA", (8, 8))
    atlas.paste(corner, (0, 0))
    atlas.paste(corner.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (4, 0))
    atlas.paste(corner.transpose(Image.Transpose.FLIP_TOP_BOTTOM), (0, 4))
    atlas.paste(corner.transpose(Image.Transpose.ROTATE_180), (4, 4))
    return atlas


def zoom_symbols():
    for direction in ("in", "out"):
        icon = Image.new("RGBA", (8, 8))
        draw = ImageDraw.Draw(icon)
        draw.rectangle((0, 3, 7, 4), fill="#f4f9ff")
        if direction == "in":
            draw.rectangle((3, 0, 4, 7), fill="#f4f9ff")
        icon.save(ASSETS / f"zoom-{direction}.png")


if __name__ == "__main__":
    ASSETS.mkdir(parents=True, exist_ok=True)
    for name, colors in PALETTE.items():
        corner_atlas(*colors).save(ASSETS / f"pixel-{name}.png")
    zoom_symbols()

