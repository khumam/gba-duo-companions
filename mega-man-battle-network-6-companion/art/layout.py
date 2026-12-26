"""Builds layout.json: live values on top of art/ui.py's backgrounds, on the same 248 x 216 grid.
The design is the approved mockup (2026-12-23): Folder is version A, the game's three folder tabs on top.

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


def card(p, rect):
    """The chip card: picture, code, element, attack and the game's description."""
    x, y, _, h = rect
    return [
        image(f"${p}.picture", x + 13, y + 5, 56, 48, visibleIf=f"${p}.picture"),
        image(f"${p}.el", x + 30, y + 54, 14, 14, visibleIf=f"${p}.el"),
        text("{%s.code}" % p, x + 14, y + 57, 10, "bold yellow"),
        text("{%s.atk}" % p, x + 42, y + 57, 27, "bold right"),
        box("desc", node("text", "thin ink wrap cd", text="{%s.desc}" % p), style=at(x + 5, y + 67, 73, h - 75)),
    ]


def mb(x):
    return [image("$mb1", x, 1, 6, 6, visibleIf="$mb1"), image("$mb2", x + 6, 1, 6, 6, visibleIf="$mb2"),
            image("mb", x, 8, 12, 6, visibleIf="$mb2")]


def chip_row(icon_x, name_w, el_x, extra, key="slot", marks=()):
    """A folder / pack row: cursor, icon, name, element, code, then the right hand column."""
    return box("row chip", *marks,
               image("cursor", 0, 2, 10, 11, visibleIf="$on"),
               image("$icon", icon_x, 0, 16, 16, visibleIf="$icon"),
               text("{name}", icon_x + 17, 3, name_w, "bold", classIf={"long": "$long"}),
               image("$el", el_x, 1, 14, 14, visibleIf="$el"),
               text("{code}", el_x + 15, 3, 9, "bold"),
               *extra,
               onClick={"set": {key: "{slot}"}})


def folder_tab(i):
    x = FTAB_X[i - 1]
    has = f"$f{i}has"
    return [
        image("ftab", x, FTAB_Y, FTAB_W, FTAB_H, visibleIf=has),
        image("fsel", x - 2, FTAB_Y - 2, FTAB_W + 4, FTAB_H + 4, visibleIf=f"$f{i}on"),
        text("{f%dname}" % i, x, FTAB_Y + 14, FTAB_W, "bold center", visibleIf=has),
        image("etag", x + 16, FTAB_Y - 4, 38, 11, visibleIf=f"$f{i}eq"),
        box("tap", style=at(x, FTAB_Y - 2, FTAB_W, FTAB_H + 2), onClick={"set": {"folder": str(i), "slot": "0"}},
            visibleIf=has),
    ]


def page_folder():
    w = FROWS[2]
    row = chip_row(9, 66, 96, mb(124), marks=(image("mark-reg", 0, 0, w, 16, visibleIf="$reg"),
                                              image("mark-tag", 0, 0, w, 16, visibleIf="$tag")))
    x, y, _, _ = FPANEL
    cx, cy, cw, ch = FCARD
    by = cy + ch + 3
    return page(
        "folder",
        *[n for i in (1, 2, 3) for n in folder_tab(i)],
        *card("chip", FCARD),
        text("{folderName}", x + 8, y + 6, 80, "bold"),
        text("{regMem}", x + 96, y + 6, 46, "bold right yellow"),
        lst("scroll", "$folder", row, *FROWS),
        button("Pack", cx, by, cw, navigate("pack"), visibleIf="$plainPack"),
        button("Pack", cx, by, cw // 2 - 1, navigate("pack"), visibleIf="$canEquip"),
        button("Equip", cx + cw // 2 + 1, by, cw // 2 - 1, {"call": "equipFolder", "args": ["{fno}"]},
               visibleIf="$canEquip"),
    )


def page_pack():
    row = chip_row(9, 63, 89, [*mb(113), text("{count}", 126, 3, 17, "bold right")], "pk")
    cx, cy, cw, ch = PCARD
    tabs = [button(label, 12 + 24 * i, 20, 22, {"set": {"sort": key, "pkPage": "0"}}, h=14, classIf={"on": "$so_" + key})
            for i, (label, key) in enumerate((("ID", "id"), ("ABC", "abc"), ("Cd", "code"), ("Atk", "atk"),
                                              ("MB", "mb"), ("Qty", "qty")))]
    return page(
        "pack",
        *card("chip", PCARD),
        *tabs,
        lst("scroll", "$pack", row, *PROWS),
        button("{packMore}", cx, cy + ch + 2, cw, {"set": {"pkPage": "{packNext}", "pk": "0"}}, h=14,
               visibleIf="$morePages"),
        button("< Folder", cx, 170, cw, navigate("folder")),
    )


def page_library():
    row = box("row lib",
              image("cursor", 0, 2, 10, 11, visibleIf="$on"),
              text("{no}", 6, 3, 21, "bold right"),
              image("$icon", 30, 0, 16, 16, visibleIf="$icon"),
              text("{name}", 47, 3, 66, "bold", classIf={"long": "$long"}),
              image("$stars", 113, 5, 30, 6, visibleIf="$stars"),
              onClick={"set": {"lib": "{id}"}})
    x, y, _, _ = LPANEL
    cx, cy, cw, ch = CARD
    return page(
        "library",
        *card("lchip", CARD),
        text("{libName}", x + 8, y + 6, 70, "bold"),
        text("{libCount}", x + 95, y + 3, 50, "digits center"),
        lst("scroll", "$library", row, *LROWS),
        text("No data yet.", x, 90, 150, "thin center", visibleIf="$noLib"),
        button("Std", cx, 170, 22, {"set": {"libTab": "1", "lib": "0"}}, classIf={"on": "$lt1"}),
        button("Mega", cx + 23, 170, 29, {"set": {"libTab": "2", "lib": "0"}}, classIf={"on": "$lt2"}),
        button("Giga", cx + 53, 170, 27, {"set": {"libTab": "3", "lib": "0"}}, classIf={"on": "$lt3"}),
    )


def board(x, y, span, big, line):
    """The memory map at its three sizes (4x4, 5x4, 5x5), each with the command line over its third row."""
    out = []
    for w, h, size in ((4, 4, span // 4), (5, 4, span // 5), (5, 5, span // 5)):
        flag = f"$nc{w}{h}"
        top = y + (span - size * h) // 2
        tex = node("image", "cell-tex", src="$tex", visibleIf="$tex")
        cell = box(f"cell c{size}", box("cell-in", tex, bindStyle={"background-color": "{color}"}),
                   bindStyle={"background-color": "{edge}"})
        grid = lst(f"grid g{size}", "$cells", cell, x, top, size * w, size * h)
        grid["visibleIf"] = flag
        out.append(grid)
        out.append(image(line, x, top + size * 2 + (size - 9) // 2, big, 9, visibleIf=flag))
    return out


def page_megaman():
    bx, by, bw, bh, step = BUSTERS
    nx, ny, nw, _ = NAVIBOX
    cx, cy = NCCELLS
    sx, sy, sw, _ = STATBOX
    stats = []
    for i, (label, key) in enumerate((("Reg.Mem", "regMem"), ("MegaChip", "megaMax"), ("GigaChip", "gigaMax"))):
        top = sy + 18 + 17 * i
        stats += [text(label, sx + 10, top, 70, "thin"), text("{%s}" % key, sx + sw - 54, top, 44, "bold right")]
    return page(
        "megaman",
        text("{hpText}", HPBOX_MM[0], HPBOX_MM[1] + 1, HPBOX_MM[2], "digits center"),
        image("$naviArt", nx + (nw - 40) // 2, ny + 4, 40, 48, visibleIf="$naviArt"),
        *[text(t, bx, by + step * i + 3, bw, "bold center") for i, t in
          enumerate(("Attack LV {atkLv}", "Speed LV {spdLv}", "Charge LV {chgLv}"))],
        *board(cx, cy, 80, 80, "ncline"),
        *stats,
        box("tap", style=at(*NCBOARD), onClick=navigate("navicust")),
        button("Delete Time", TIMES[0], TIMES[1], TIMES[2], navigate("records"), h=TIMES[3]),
    )


def page_navicust():
    part = box("row part",
               image("cursor", 0, 2, 10, 11, visibleIf="$on"),
               box("swatch", style=at(11, 4, 7, 7), bindStyle={"background-color": "{color}"}),
               text("{name}", 21, 3, 82, "bold"),
               onClick={"set": {"ncp": "{n}"}})
    x, y, w, h = PARTS
    cx, cy = BIGCELLS
    ix, iy, iw, _ = INFO
    return page(
        "navicust",
        *board(cx, cy, 96, 96, "ncline-big"),
        *[box("swatch", style=at(13 + 13 * i, 21, 8, 7), bindStyle={"background-color": "{leg%d}" % (i + 1)})
          for i in range(4)],
        lst("scroll", "$parts", part, x + 3, y + 4, w - 6, h - 8),
        box("desc scroll", node("text", "thin ink wrap", text="{part.desc}"), style=at(ix + 8, iy + 14, iw - 16, 26)),
        button("< MegaMan", x + 2, y + h + 6, w - 4, navigate("megaman")),
    )


def page_records():
    row = box("row rec",
              text("{name}", 1, 3, 70, "bold", classIf={"long": "$long"}),
              text("{mine}", 70, 3, 60, "bold center"),
              text("{rs}", 136, 3, 62, "bold center"),
              text("{atk}", 202, 3, 25, "bold right"),
              )
    return page(
        "records",
        lst("scroll", "$records", row, 8, 27, 232, 144),
        text("No records yet.", 8, 90, 232, "thin center", visibleIf="$noRecords"),
        button("< MegaMan", 156, 173, 82, navigate("megaman"), h=15),
    )


def page_mail():
    row = box("row mail",
              image("cursor", 0, 2, 10, 11, visibleIf="$on"),
              text("{subject}", 13, 3, 116, "thin"),
              text("{from}", 134, 3, 90, "thin teal"),
              onClick={"set": {"mail": "{id}"}})
    x, y, w, h = MAILBOX
    return page(
        "mail",
        lst("scroll", "$mails", row, *MAILROWS),
        text("No mail yet.", 16, 46, 216, "thin center", visibleIf="$noMails"),
        text("{mail.sender}", x + w - 96, y + 1, 90, "thin right tight"),
        box("scroll mbody", node("text", "thin ink wrap", text="{mail.body}"), style=at(x + 9, y + 15, w - 16, h - 21)),
    )


def page_items():
    sx, sy, sw, step = SUBPLATES
    sub = box("row sub",
              image("cursor", 0, 2, 10, 11, visibleIf="$on"),
              text("{name}", 11, 3, 66, "bold"),
              image("$c1", 79, 4, 6, 6, visibleIf="$c1"), image("slash", 85, 4, 6, 6, visibleIf="$c1"),
              image("$c2", 91, 4, 6, 6, visibleIf="$c2"),
              onClick={"set": {"item": "{id}"}})
    key = box("row key",
              image("cursor", 0, 1, 10, 11, visibleIf="$on"),
              text("{name}", 14, 3, 96, "thin"),
              onClick={"set": {"item": "{id}"}})
    dx, dy, dw, dh = DESCBOX
    kx, ky, kw, kh = KEYPANEL
    return page(
        "items",
        text("{hpText}", HPBOX_IT[0], HPBOX_IT[1] + 1, HPBOX_IT[2], "digits center"),
        lst("scroll", "$subs", sub, sx, sy, sw, 6 * step),
        box("desc scroll", node("text", "thin wrap tight cd", text="{sel.desc}"), style=at(dx + 6, dy, dw - 9, 76)),
        button("Use {sel.name}", *USEBTN[:3], {"call": "useSub", "args": ["{sel.id}"]}, classIf={"on": "$sel.canUse"},
               visibleIf="$sel.canUse"),
        lst("scroll", "$keys", key, kx + 3, ky + 4, kw - 6, kh - 8),
    )


def page_settings():
    return page(
        "settings",
        text("ALERTS", 28, 36, 130, "bold"),
        text("Mail and chip data.", 28, 52, 160, "thin"),
        button("{alertsLabel}", 186, 34, 36, {"set": {"alerts": "{alertsNext}"}}, classIf={"on": "$alertsOn"}),
        text("GAME CHANGES", 28, 74, 130, "bold"),
        text("Allow USE and EQUIP.", 28, 89, 150, "thin"),
        button("{_writePermLabel}", 186, 72, 36, {"call": "writePermission", "args": ["toggle"]}),
        box("desc", node("text", "thin ink wrap", text="Reads the game live, no save needed. USE and EQUIP rest during battles."), style=at(16, 130, 216, 50)),
    )


PAGES = [("folder", page_folder), ("library", page_library), ("megaman", page_megaman), ("mail", page_mail),
         ("items", page_items), ("pack", page_pack), ("navicust", page_navicust), ("records", page_records),
         ("settings", page_settings)]


def rail():
    out = [box("tap tabhit", box(f"tabp t-{name}", classIf={"on": "$nav_" + name}, style=at(1, TAB_Y - RAIL_Y, TAB_W, TAB_H)),
               style=at(TAB_X + TAB_STEP * i - 1, RAIL_Y, TAB_STEP, H - RAIL_Y), onClick=navigate(name))
           for i, name in enumerate(TABS)]
    out.append(box("tap tabhit", box("tabp gear", classIf={"on": "$nav_settings"}, style=at(1, TAB_Y - RAIL_Y, GEAR_W, TAB_H)),
                   style=at(GEAR_X - 1, RAIL_Y, W - GEAR_X + 1, H - RAIL_Y), onClick=navigate("settings")))
    return box("rail", *out, style=at(0, 0, W, H))


def banner(flag, to):
    return box("banner tap", text("{alertText}", 0, 5, 236, "thin ink center tight"), style=at(6, TAB_Y, 236, TAB_H),
               onClick=navigate(to), visibleIf=flag)


def waiting():
    return box("waiting",
               image("$art.waiting", 0, 0, W, H),
               text("{title}", 20, 72, 208, "bold center"),
               text("GBA Duo companion pack", 20, 92, 208, "thin center"),
               button("OPEN", 96, 118, 56, {"set": {"openEarly": "1"}}, classIf={"on": "$waiting"}),
               visibleIf="$waiting")


def build():
    pages = node("box", "stage", [{"type": "pages", "class": "stage",
                                   "pages": [{"name": n, "child": fn()} for n, fn in PAGES]}])
    ready = box("ready", pages, rail(), banner("$alertMail", "mail"), banner("$alertLib", "library"),
                visibleIf="$ready")
    return box("shell", box("main", waiting(), ready, id="screen"))


if __name__ == "__main__":
    out = PACK / "layout.json"
    out.write_text(json.dumps(build(), indent=1) + "\n")
    print("wrote", out)
