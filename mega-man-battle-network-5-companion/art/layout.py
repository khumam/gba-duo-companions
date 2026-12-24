"""Builds layout.json: live values on top of art/ui.py's backgrounds, on the same 248 x 216 grid.
The design is the approved mockup (2026-12-23): Folder is version B, with the chip card on the left.

    python3 art/layout.py

Keys under art the game draws from its ROM (chip icons, card art, faces) are bound through data, never shipped."""
import json
from pathlib import Path

from geometry import *  # noqa: F401,F403

PACK = Path(__file__).resolve().parents[1]
AP = 2.168
CAP = 5     # a text box starts this far above its capitals (font 20ap, line 16ap)


def px(v):
    return f"{v * AP:.3f}".rstrip("0").rstrip(".") + "px" if v else "0"


def at(x, y, w=None, h=None):
    s = {"position": "absolute", "left": px(x), "top": px(y)}
    if w is not None:
        s["width"] = px(w)
    if h is not None:
        s["height"] = px(h)
    return s


def node(kind, cls, children=(), **kw):
    n = {"type": kind}
    if cls:
        n["class"] = cls
    if children:
        n["children"] = list(children)
    n.update(kw)
    return n


def box(cls, *children, **kw):
    return node("box", cls, children, **kw)


def text(value, x, y, w=None, cls="thin", **kw):
    """y is the top row of the capitals."""
    return node("text", cls, text=value, style=at(x, y - CAP, w), **kw)


def image(src, x, y, w, h, **kw):
    if not src.startswith(("$", "{")):
        src = f"asset:ui/{src}.png"
    return node("image", "", src=src, style=at(x, y, w, h), **kw)


def button(label, x, y, w, on_click, h=16, **kw):
    """A menu button: the chosen one is lime, the others khaki."""
    return box("btn tap", text(label, 0, 1, w, "thin center btn-t"), style=at(x, y, w, h), onClick=on_click, **kw)


def lst(cls, items, template, x, y, w, h):
    return node("list", cls, items=items, template=template, style=at(x, y, w, h))


def navigate(page):
    return {"navigate": page}


def page(name, *children):
    return box(f"page pg-{name}", image(f"$art.{name}", 0, 0, W, H), *children)


def card(p):
    """The chip card: picture, element, attack and the game's description."""
    return [
        image(f"${p}.picture", 21, 23, 56, 48, visibleIf=f"${p}.picture"),
        image(f"${p}.el", 38, 72, 14, 14, visibleIf=f"${p}.el"),
        text("{%s.atk}" % p, 53, 74, 28, "bold right"),
        box("desc", node("text", "thin ink wrap", text="{%s.desc}" % p), style=at(12, 89, 74, 49)),
    ]


def chip_row(extra, key="slot"):
    """A folder / pack row: cursor, icon, name, element, code, then the right hand column."""
    return box("row chip",
               image("cursor", 0, 2, 10, 11, visibleIf="$on"),
               image("$icon", 19, 0, 16, 16, visibleIf="$icon"),
               text("{name}", 34, 3, 66, "bold"),
               image("$el", 99, 1, 14, 14, visibleIf="$el"),
               text("{code}", 115, 3, 9, "bold"),
               *extra,
               onClick={"set": {key: "{slot}"}})


def page_folder():
    row = chip_row([
        image("$mb1", 126, 1, 6, 6, visibleIf="$mb1"), image("$mb2", 132, 1, 6, 6, visibleIf="$mb2"),
        image("mb", 126, 8, 12, 6),
    ])
    x, y, w, h = FROWS
    return page(
        "folder",
        *card("chip"),
        text("{folderName}", 106, 20, 68, "bold"),
        image("$art.etag", 184, 20, 38, 12, visibleIf="$folderEq"),
        lst("scroll", "$folder", row, x, y, w, h),
        button("Fl.1", 8, 155, 26, {"set": {"folder": "1"}}, classIf={"on": "$f1on"}),
        button("Fl.2", 35, 155, 26, {"set": {"folder": "2"}}, classIf={"on": "$f2on"}),
        button("Fl.3", 62, 155, 26, {"set": {"folder": "3"}}, classIf={"on": "$f3on"}, visibleIf="$hasF3"),
        button("Pack", 8, 173, 80, navigate("pack"), visibleIf="$plainPack"),
        button("Pack", 8, 173, 39, navigate("pack"), visibleIf="$canEquip"),
        button("Equip", 49, 173, 39, {"call": "equipFolder", "args": ["{fno}"]}, visibleIf="$canEquip"),
    )


def page_pack():
    row = chip_row([text("{count}", 124, 3, 16, "thin lime right")], "pk")
    x, y, w, h = FROWS
    tabs = [button(label, 96 + 24 * i, 19, 23, {"set": {"sort": key}}, h=13, classIf={"on": "$so_" + key})
            for i, (label, key) in enumerate((("ID", "id"), ("ABC", "abc"), ("Cd", "code"), ("Atk", "atk"),
                                              ("MB", "mb"), ("Qty", "qty")))]
    return page(
        "pack",
        *card("chip"),
        *tabs,
        lst("scroll", "$pack", row, x, y, w, h),
        text("{packMore}", 8, 160, 80, "thin center"),
        button("< Folder", 8, 173, 80, navigate("folder")),
    )


def page_library():
    row = box("row lib",
              image("cursor", 0, 2, 10, 11, visibleIf="$on"),
              text("{no}", 8, 3, 23, "bold right"),
              image("$icon", 34, 0, 16, 16, visibleIf="$icon"),
              text("{name}", 48, 3, 66, "bold"),
              image("$stars", 112, 5, 30, 6, visibleIf="$stars"),
              onClick={"set": {"lib": "{id}"}})
    x, y, w, h = LROWS
    return page(
        "library",
        *card("lchip"),
        text("{libName}", 100, 19, 68, "bold"),
        text("{libCount}", 174, 17, 50, "digits center"),
        lst("scroll", "$library", row, x, y, w, h),
        button("Std", 8, 155, 22, {"set": {"libTab": "1"}}, classIf={"on": "$lt1"}),
        button("Mega", 31, 155, 28, {"set": {"libTab": "2"}}, classIf={"on": "$lt2"}),
        button("Giga", 60, 155, 28, {"set": {"libTab": "3"}}, classIf={"on": "$lt3"}),
    )


def cells(x, y, size):
    tex = node("image", "cell-tex", src="$tex", visibleIf="$tex")
    cell = box("cell", box("cell-in", tex, bindStyle={"background-color": "{color}"}), bindStyle={"background-color": "{edge}"})
    return lst(f"grid5 g{size}", "$cells", cell, x, y, 5 * size, 5 * size)


def page_megaman():
    rec = box("row rec5", text("{name}", 0, 3, 66, "bold"), text("{mine}", 67, 3, 59, "bold right"))
    bx, by = 140, 29
    return page(
        "megaman",
        text("{hpText}", HPBOX_MM[0], HPBOX_MM[1], HPBOX_MM[2], "digits center"),
        image("$naviArt", 33, 36, 40, 48, visibleIf="$naviArt"),
        *[text(t, bx, by + 15 * i, 96, "thin") for i, t in
          enumerate(("Attack LV {atkLv}", "Speed  LV {spdLv}", "Charge LV {chgLv}"))],
        cells(8, 87, 20),
        image("ncline", 7, 132, 101, 9, visibleIf="$hasNavi"),
        lst("rows", "$records5", rec, 112, 108, 126, 80),
        box("tap", style=at(*NCBOARD), onClick=navigate("navicust")),
        box("tap", style=at(*TIMES), onClick=navigate("records")),
    )


def page_mail():
    row = box("row mail",
              box("mail-bg", classIf={"odd": "$odd"}, style=at(8, 0, 148, 16)),
              image("cursor", 0, 2, 10, 11, visibleIf="$on"),
              text("{subject}", 16, 3, 136, "thin ink"),
              onClick={"set": {"mail": "{id}"}})
    return page(
        "mail",
        image("$mail.face", 23, 21, 40, 48, visibleIf="$mail.face"),
        text("{mail.sender}", 16, 78, 56, "thin center"),
        lst("scroll", "$mails", row, 82, 16, 156, 80),
        box("scroll mbody", node("text", "thin ink wrap", text="{mail.body}"), style=at(20, 103, 210, 82)),
    )


def page_items():
    sub = box("row sub",
              image("cursor", 0, 2, 10, 11, visibleIf="$on"),
              text("{name}", 12, 3, 66, "bold"),
              image("$c1", 80, 5, 6, 6, visibleIf="$c1"), image("slash", 86, 5, 6, 6, visibleIf="$c1"),
              image("$c2", 92, 5, 6, 6, visibleIf="$c2"),
              onClick={"set": {"item": "{id}"}})
    key = box("row key",
              image("cursor", 2, 1, 10, 11, visibleIf="$on"),
              text("{name}", 16, 1, 90, "thin"),
              onClick={"set": {"item": "{id}"}})
    return page(
        "items",
        lst("scroll", "$subs", sub, 7, 17, 99, 96),
        text("{hpText}", HPBOX_IT[0], HPBOX_IT[1], HPBOX_IT[2], "digits center"),
        box("desc", node("text", "thin wrap", text="{sel.desc}"), style=at(122, 43, 108, 42)),
        button("Use {sel.name}", *USEBTN[:3], {"call": "useSub", "args": ["{sel.id}"]}, classIf={"on": "$sel.canUse"},
               visibleIf="$sel.canUse"),
        lst("scroll grid2", "$keys", key, 18, 130, 214, 57),
    )


def page_navicust():
    part = box("row part",
               image("cursor", 0, 2, 10, 11, visibleIf="$on"),
               box("swatch", style=at(10, 4, 7, 7), bindStyle={"background-color": "{color}"}),
               text("{name}", 20, 3, 74, "bold"),
               onClick={"set": {"ncp": "{n}"}})
    return page(
        "navicust",
        cells(12, 41, 24),
        # the colour legend over the grid, inside the frames art/ui.py draws
        *[box("swatch", style=at(BIGBOARD[0] + 8 + 13 * i, BIGBOARD[1] + 9, 10, 5),
              bindStyle={"background-color": "{leg%d}" % (i + 1)}) for i in range(4)],
        image("ncline-big", 11, 96, 122, 9, visibleIf="$hasNavi"),
        lst("scroll", "$parts", part, 142, 21, 96, 99),
        box("desc", node("text", "thin wrap", text="{part.desc}"), style=at(144, 140, 92, 46)),
        button("< MegaMan", 8, 173, 127, navigate("megaman")),
    )


def page_records():
    row = box("row rec",
              text("{name}", 1, 3, 70, "bold"),
              text("{mine}", 70, 3, 60, "bold center"),
              text("{rs}", 140, 3, 62, "bold center"),
              text("{atk}", 200, 3, 24, "bold right"),
              )
    return page(
        "records",
        lst("scroll", "$records", row, 8, 29, 232, 144),
        button("< MegaMan", 156, 174, 82, navigate("megaman"), h=15),
    )


def page_settings():
    return page(
        "settings",
        text("ALERTS", 28, 36, 130, "bold"),
        text("Mail and chip data.", 28, 52, 160, "thin"),
        button("{alertsLabel}", 186, 34, 36, {"set": {"alerts": "{alertsNext}"}}, classIf={"on": "$alertsOn"}),
        text("GAME CHANGES", 28, 71, 130, "bold"),
        text("Allow USE and EQUIP.", 28, 86, 150, "thin"),
        button("{_writePermLabel}", 186, 69, 36, {"call": "writePermission", "args": ["toggle"]}),
        box("desc", node("text", "thin ink wrap", text="Reads the game live, no save needed. Changes work on the field and the PET menu."), style=at(20, 122, 210, 60)),
    )


PAGES = [("folder", page_folder), ("library", page_library), ("megaman", page_megaman), ("mail", page_mail),
         ("items", page_items), ("pack", page_pack), ("navicust", page_navicust), ("records", page_records),
         ("settings", page_settings)]


def rail():
    out = [box("tap tabhit", box(f"tabp t-{name}", classIf={"on": "$nav_" + name}, style=at(1, 4, TAB_W, TAB_H)),
               style=at(TAB_X + TAB_STEP * i - 1, RAIL_Y, TAB_STEP, H - RAIL_Y), onClick=navigate(name))
           for i, name in enumerate(TABS)]
    out.append(box("tap tabhit", box("tabp gear", classIf={"on": "$nav_settings"}, style=at(1, 4, GEAR_W, TAB_H)),
                   style=at(GEAR_X - 1, RAIL_Y, W - GEAR_X + 1, H - RAIL_Y), onClick=navigate("settings")))
    return box("rail", *out, style=at(0, 0, W, H))


def banner(flag, to):
    return box("banner tap", text("{alertText}", 0, 3, 210, "thin ink center tight"), style=at(4, TAB_Y, 214, TAB_H),
               onClick=navigate(to), visibleIf=flag)


def waiting():
    return box("waiting",
               image("$art.waiting", 0, 0, W, H),
               text("{title}", 16, 66, 216, "bold ink center"),
               text("GBA Duo companion pack", 16, 90, 216, "thin ink center"),
               button("OPEN", 96, 118, 56, {"set": {"openEarly": "1"}}, classIf={"on": "$waiting"}),
               visibleIf="$waiting")


def build():
    pages = node("box", "stage", [{"type": "pages", "class": "stage",
                                   "pages": [{"name": n, "child": fn()} for n, fn in PAGES]}])
    ready = box("ready", pages, rail(), banner("$alertMail", "mail"), banner("$alertLib", "library"),
                visibleIf="$ready")
    # .pm: Team ProtoMan's colours (style.src.css)
    return box("shell", box("main", waiting(), ready, id="screen", classIf={"pm": "$pm"}), classIf={"pm": "$pm"})


if __name__ == "__main__":
    out = PACK / "layout.json"
    out.write_text(json.dumps(build(), indent=1) + "\n")
    print("wrote", out)
