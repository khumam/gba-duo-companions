"""The Battle Network MAP page body, shared by the three packs (2026-12-01)."""


def box(cls, children=(), **kw):
    n = {"type": "box", "class": cls, "children": list(children)}
    n.update(kw)
    return n


def text(cls, t, **kw):
    n = {"type": "text", "class": cls, "text": t}
    n.update(kw)
    return n


def image(cls, src, **kw):
    n = {"type": "image", "class": cls, "src": src}
    n.update(kw)
    return n


def button(cls, children, on_click, **kw):
    n = {"type": "button", "class": cls, "onClick": on_click, "children": list(children)}
    n.update(kw)
    return n


def map_body():
    """The area as one picture in the PET's window: the GBA screen's frame and a marker where Lan / MegaMan is."""
    stage = box("map-stage", [
        image("map-img", "$map.img", classIf={"smooth": "$map.smooth"}),
        box("map-view", bindStyle={"left": "{map.vX}%", "top": "{map.vY}%", "width": "{map.vW}%", "height": "{map.vH}%"}),
        box("map-me", [box("map-me-dot")], bindStyle={"left": "{map.meX}%", "top": "{map.meY}%"}),
    ], visibleIf="$hasMap", bindStyle={"width": "{map.boxW}px", "height": "{map.boxH}px", "background-color": "{map.backdrop}"})
    return box("map-win", [
        box("map-zoom", [stage,
                         text("map-note", "Walk around the field: the area you're in is drawn here.", visibleIf="$noMap"),
                         text("map-note", "Update GBA Duo (1.0.5 or newer) to see the map.", visibleIf="$mapFailed")],
            zoom={"min": 1, "max": 4, "state": "mapZoom"}),
        box("map-paused", [text("map-paused-t", "PET open: last map")], visibleIf="$mapPaused"),
        box("map-keys", [
            button("map-key", [text("map-key-t", "-")], {"zoom": "out", "state": "mapZoom"}),
            button("map-key", [text("map-key-t", "+")], {"zoom": "in", "state": "mapZoom"}),
        ]),
    ])


CSS = """
/* ---- MAP: the area from the game's own map data, the GBA screen's frame, a marker on Lan / MegaMan ---------------- */
.map-win { flex: 1; min-height: 0; position: relative; margin: 6px; background-color: #182121; border: 2px solid #5a6b6b;
  border-radius: 4px; }
.map-zoom { flex: 1; min-height: 0; overflow: hidden; align-items: center; justify-content: center; }
.map-stage { position: relative; flex-shrink: 0; }
.map-img { position: absolute; left: 0; top: 0; width: 100%; height: 100%; object-fit: fill; }
.map-img.smooth { image-rendering: auto; }
.map-view { position: absolute; border: 2px solid #fff7ce; border-radius: 2px; }
.map-me { position: absolute; width: 18px; height: 18px; transform: translate(-9px, -9px); align-items: center; justify-content: center;
  border-radius: 9px; background-color: #ef845288; }
.map-me-dot { width: 9px; height: 9px; border-radius: 5px; background-color: #ffe000; border: 2px solid #292929; }
.map-note { width: 300px; white-space: normal; text-align: center; font-size: 22px; color: #fff7ce; }
.map-paused { position: absolute; left: 8px; top: 8px; height: 28px; padding: 0 10px; justify-content: center; background-color: #4a5a63;
  border: 2px solid #ef8452; border-radius: 4px; }
.map-paused-t { font-size: 18px; color: #fff7ce; }
.map-keys { position: absolute; right: 8px; bottom: 8px; flex-direction: row; gap: 6px; }
.map-key { width: 36px; height: 36px; padding: 0; margin: 0; align-items: center; justify-content: center; background-color: #4a5a63;
  border: 2px solid #21ad10; border-radius: 4px; }
.map-key:pressed { background-color: #21ad10; }
.map-key-t { font-size: 28px; color: #fff7ce; }
"""
