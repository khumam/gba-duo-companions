"""Writes layout.json, art/style.src.css and the fixed pictures (windows, headings, labels) in assets/img/.

    /usr/bin/python3 art/layout.py && python3 ../skill/tools/packkit/css.py .     (from the pack folder)

Everything is placed on the approved mockup's 248 x 216 grid. Pictures are drawn at 5 px per grid unit (the Thor's own
pixels). Game art (icons, weapon pictures, the hammer cursor) is not here: main.lua draws it from the player's ROM.
"""
import json
import os
import random

from PIL import Image, ImageDraw, ImageFont

ART = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.dirname(ART)
IMG = os.path.join(PACK, "assets", "img")
FONT = os.path.join(PACK, "assets", "fonts", "Jersey10-Regular.ttf")
A = 5
INK, MID, WOOD, WOOD2, PAPER, PAPER2, LIT = "#5a3908", "#846321", "#ad8c42", "#a58439", "#decea5", "#d6c694", "#efdfb5"

css, seen = [], {}


def font(ap):
    return ImageFont.truetype(FONT, int(ap * A))


def at(x, y, w=None, h=None, extra=""):
    """A class that puts a node at x, y (relative to its window) with an optional size."""
    key = (x, y, w, h, extra)
    if key not in seen:
        name = "p%d" % len(seen)
        rule = "position: absolute; left: %gap; top: %gap;" % (x, y)
        if w is not None:
            rule += " width: %gap;" % w
        if h is not None:
            rule += " height: %gap;" % h
        css.append(".%s { %s %s}" % (name, rule, extra))
        seen[key] = name
    return seen[key]


def png(name, im):
    im.save(os.path.join(IMG, name + ".png"))
    return "asset:img/" + name + ".png"


def wood():
    im = Image.new("RGB", (248 * A, 216 * A), WOOD)
    d = ImageDraw.Draw(im)
    rnd = random.Random(7)
    for _ in range(2600):
        x, y = rnd.randrange(248), rnd.randrange(216)
        d.rectangle([x * A, y * A, (x + rnd.randrange(2, 7)) * A - 1, y * A + A - 1], fill=WOOD2)
    png("wood", im)


def window_png(w, h):
    """Parchment with a brown edge and a one-unit drop shadow (the png is w+1 x h+1)."""
    name = "win-%dx%d" % (w, h)
    im = Image.new("RGBA", ((w + 1) * A, (h + 1) * A), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([A, A, (w + 1) * A - 1, (h + 1) * A - 1], fill=MID)
    d.rectangle([0, 0, w * A - 1, h * A - 1], fill=PAPER, outline=MID, width=7)
    rnd = random.Random(w * 31 + h)
    for _ in range(int(w * h / 45)):
        x, y = 2 + rnd.random() * (w - 12), 2 + rnd.random() * (h - 5)
        d.rectangle([int(x) * A, int(y) * A, (int(x) + rnd.randrange(3, 9)) * A - 1, int(y) * A + A - 1], fill=PAPER2)
    png(name, im)
    return name


def words(text, size, fill="#ffffff", stroke=7):
    """Outlined lettering (the game's headings); returns (asset, width, height) in grid units."""
    f = font(size)
    box = f.getbbox(text, stroke_width=stroke)
    w, h = (box[2] - box[0] + 4) // A + 1, (box[3] - box[1] + 4) // A + 1
    im = Image.new("RGBA", (w * A, h * A), (0, 0, 0, 0))
    ImageDraw.Draw(im).text((-box[0], -box[1]), text, font=f, fill=fill, stroke_width=stroke, stroke_fill=INK)
    name = "t-%s-%d" % ("".join(c if c.isalnum() else "_" for c in text.lower()), int(size))
    return png(name, im), w, h


def box(cls, children=(), **kw):
    n = {"type": "box", "class": cls, "children": list(children)}
    n.update(kw)
    return n


def T(cls, t, **kw):
    n = {"type": "text", "class": cls, "text": t}
    n.update(kw)
    return n


def I(cls, src, **kw):
    n = {"type": "image", "class": cls, "src": src}
    n.update(kw)
    return n


def B(cls, children, on_click, **kw):
    n = {"type": "button", "class": cls, "onClick": on_click, "children": list(children)}
    n.update(kw)
    return n


def L(cls, items, template, **kw):
    n = {"type": "list", "class": cls, "items": items, "template": template}
    n.update(kw)
    return n


def text(x, y, t, size, w=None, cls="", **kw):
    extra = "font-size: %gap; " % size
    if w is not None:
        extra += "overflow: hidden; "
    return T((at(x, y, w, None, extra) + " " + cls).strip(), t, **kw)


def right(xr, y, t, size, cls="", w=80, **kw):
    return text(xr - w, y, t, size, w, cls + " right", **kw)


def mid(xc, y, t, size, cls="", w=100, **kw):
    return text(xc - w / 2, y, t, size, w, cls + " center", **kw)


def label(x, y, t, size=9):
    src, w, h = words(t, size, stroke=4)
    return I(at(x, y, w, h), src)


def win(x, y, w, h, children, title=None, cls="", **kw):
    name = window_png(w, h)
    pos = at(x, y, w + 1, h + 1, 'background-image: url("assets/img/%s.png"); background-size: %gap %gap; ' % (name, w + 1, h + 1))
    kids = list(children)
    out = [box("win " + pos + " " + cls, kids, **kw)]
    if title:
        src, tw, th = words(title.upper(), 13)
        out.append(I(at(x + 3, y - 5, tw, th), src, **{k: v for k, v in kw.items() if k == "visibleIf"}))
    return out


def dash(x, y, w, **kw):
    return box("dash " + at(x, y, w, 1), [], **kw)


def bar(x, y, w, h, value, cls="", **kw):
    n = {"type": "bar", "class": (cls + " " + at(x, y, w, h)).strip(), "value": value, "max": 1}
    n.update(kw)
    return n


def slot(cls, src, has, eq=None):
    kids = [I("slot-i", src, visibleIf=has)]
    if eq:
        kids.append(box("emark", [T("emark-t", "E")], visibleIf=eq))
    return box(("slot " + cls).strip(), kids, classIf={"has": has})


def cursor():
    return box("cur", [I("cur-i", "$cursor", visibleIf="$on")])


def stat_line(x, y, name, value, w, size=13):
    return [label(x, y + 2, name, 10), right(x + w, y, value, size), dash(x, y + 12, w)]


# ---- pages --------------------------------------------------------------------------------------------------------
def page_status():
    top = [label(6, 8, "LV"), right(27, 5, "{lv}", 15, w=18), label(6, 20, "HP"), bar(21, 21, 92, 6, "$hpRatio", "hp"),
           right(113, 7, "{hpText}", 13, w=75), label(127, 8, "EXP"), right(235, 6, "{exp}", 12),
           label(127, 20, "NEXT"), right(235, 18, "{next}", 12)]
    table = [text(6, 5, "{name}", 13, 48), box("redline " + at(86, 25, 19, 1.4, "background-color: var(--red); "), [])]
    for i in range(4):
        cx = 59 + i * 29
        if i:
            table.append(text(cx - 9, 7, str(i), 15))
        table.append(slot(at(cx, 7), "$c%dicon" % (i + 1), "$c%dhas" % (i + 1)))
    for j, (n, key) in enumerate([("ATK", "atk"), ("DEF", "def"), ("AGL", "agl"), ("DUR", "dur"), ("TEC", "tec")]):
        y = 29 + j * 16.5
        table.append(label(7, y, n, 10))
        for i in range(4):
            table.append(mid(67 + i * 29, y - 1, "{c%d%s}" % (i + 1, key), 13, "" if i == 1 else "mid", w=26))
        table.append(dash(6, y + 13, 160))
    crest = [I(at(10, 4, 46, 46), "asset:img/emblem.png"), mid(33, 51, "{rank}", 11, w=62)]
    money = [label(6, 5, "MONEY"), right(60, 15, "{money}", 14, w=56), dash(6, 30, 54), right(60, 32, "{owned}", 9, "mid", w=56)]
    return [*win(3, 8, 242, 32, top, "Status"), *win(3, 44, 172, 114, table), *win(179, 44, 66, 66, crest),
            *win(179, 114, 66, 44, money), *win(3, 162, 242, 21, [mid(121, 4.5, "{place}", 12, w=234)])]


def page_equip():
    row = B("row eqrow", [
        cursor(), T("r-num", "{k}"), slot("", "$icon", "$has"),
        box("eq-col", [T("eq-name", "{name}"), box("eq-line", [T("eq-dur mid", "{dur}"),
            {"type": "bar", "class": "eq-bar", "value": "$ratio", "max": 1, "visibleIf": "$has"}])]),
    ], [{"set": {"eq": "{k}"}}], classIf={"sel": "$on"})
    css.append(".eqrow { height: 33ap; padding: 0 1ap; }")
    css.append(".eq-col { flex: 1; min-width: 0; margin-left: 4ap; gap: 2ap; justify-content: center; }")
    css.append(".eq-name { font-size: 12ap; overflow: hidden; }")
    css.append(".eq-line { flex-direction: row; align-items: center; justify-content: space-between; height: 9ap; }")
    css.append(".eq-dur { font-size: 9ap; }")
    css.append(".eq-bar { width: 40ap; height: 4ap; }")
    left = [box(at(3, 9, 144, 99), [L("rows", "$eqRows", row)]),
            text(21, 111, "Accessory", 9, cls="mid"), slot(at(21, 122), "$accIcon", "$accHas"),
            text(43, 125, "{accName}", 12, 100)]
    pic = box("black " + at(10, 18, 68, 38), [I("pic", "$eqSel.pic.src", bindStyle={
        "width": "{eqSel.pic.w}", "height": "{eqSel.pic.h}", "left": "{eqSel.pic.x}", "top": "{eqSel.pic.y}"},
        visibleIf="$eqSel.pic")])
    detail = [mid(44, 4, "{eqSel.name}", 11, w=82), pic]
    for j, (n, key) in enumerate([("ATK", "atk"), ("DEF", "def"), ("AGL", "agl"), ("TEC", "tec")]):
        detail += [label(6, 60 + j * 8.5, n, 8.5), right(82, 58.5 + j * 8.5, "{eqSel.%s}" % key, 11)]
    durw = [label(6, 5, "DUR LEFT"), mid(44, 17, "{eqSel.left}", 28, w=80)]
    return [*win(3, 8, 150, 150, left, "Equipment"), *win(157, 8, 88, 96, detail), *win(157, 108, 88, 50, durw),
            *win(3, 162, 242, 21, [text(6, 4.5, "{eqSel.desc}", 11.5, 232)])]


def page_support():
    who = [I(at(14, 12, 48, 48), "asset:img/emblem.png"), mid(38, 66, "{partner}", 14, w=72), mid(38, 82, "{partnerSub}", 9, "mid", w=72)]
    mag = [label(6, 5, "MAG", 11), mid(38, 20, "{mag}", 34, w=70)]
    row = B("row suprow", [T("r-num", "{k}"), slot("", "$icon", "$has"), T("r-name", "{name}"), T("r-count", "{count}")],
            [{"call": "openSupport", "args": ["{k}"]}], classIf={"dimrow": "$empty"})
    css.append(".suprow { height: 22.5ap; padding: 0 1ap 0 4ap; }")
    css.append(".dimrow .r-name { color: var(--dim); }")
    items = [box(at(3, 8, 156, 93), [L("rows", "$supports", row)])]
    spell = B("row magrow", [slot("", "$icon", "$has", "$eq"), T("r-name", "{name}"), T("r-count", "{count}")],
              [{"set": {"magic": "{id}"}}], classIf={"sel": "$on", "dimrow": "$off"})
    css.append(".magrow { height: 16ap; padding: 0 1ap 0 3ap; border-bottom-width: 0; }")
    css.append(".magrow .slot { width: 16ap; height: 16ap; background-size: 16ap 16ap; }")
    css.append(".magrow .slot.has { border-width: 0; }")
    magic = [box(at(3, 6, 156, 48), [L("rows", "$magics", spell)]), text(6, 56, "{magicNote}", 9, 150, "mid right")]
    return [*win(3, 8, 76, 104, who, "Support"), *win(3, 116, 76, 67, mag), *win(83, 8, 162, 104, items, "Equipment"),
            *win(83, 116, 162, 67, magic, "Magic")]


def page_item():
    row = B("row itrow", [cursor(), slot("", "$icon", "$icon", "$eq"), T("r-name", "{name}"), T("r-count", "{count}")],
            [{"set": {"item": "{id}"}}], classIf={"sel": "$on"})
    css.append(".itrow { height: 23ap; padding: 0 1ap; }")
    lst = [box(at(3, 8, 151, 139), [L("rows", "$items", row)]),
           mid(78, 70, "No items yet.", 13, "mid", w=140, visibleIf="$noItems")]
    typ = [mid(40, 10, "{sel.type}", 13, w=76)]
    eff = [text(6, 11, "{sel.kind}", 14), right(76, 8, "{sel.amount}", 17, w=55),
           dash(6, 26, 69, visibleIf="$sel.has"), mid(40, 28, "-", 28, "mid", w=60, visibleIf="$noItems"),
           text(5, 30, "{sel.who}", 8, 28, "mid", visibleIf="$sel.hpItem"), right(78, 29, "{sel.change}", 10, w=52, visibleIf="$sel.hpItem"),
           bar(6, 43, 69, 5, "$sel.ratio", "hp", visibleIf="$sel.hpItem"),
           text(6, 53, "{sel.maxText}", 9, 40, "mid", visibleIf="$sel.hpItem"),
           right(76, 52, "{sel.gain}", 11, "gain", w=30, visibleIf="$sel.hpItem")]
    css.append(".gain { color: var(--red); }")
    use = [B("btn " + at(164, 124, 81, 34), [T("btn-t", "USE")], [{"call": "useItem", "args": ["{sel.id}"]}], visibleIf="$sel.canUse"),
           box("btn off " + at(164, 124, 81, 34), [T("btn-t", "HP FULL")], visibleIf="$sel.full"),
           box("btn off " + at(164, 124, 81, 34), [T("btn-t", "USE")], visibleIf="$sel.noUse"),
           box("btn off " + at(164, 124, 81, 34), [T("btn-t", "IN BATTLE")], visibleIf="$sel.battle")]
    foot = [text(6, 4.5, "{sel.desc}", 11.5, 162), right(235, 6, "{sel.note}", 9, "mid", w=70)]
    return [*win(3, 8, 157, 150, lst, "Item"), *win(164, 8, 81, 26, typ, "Type"), *win(164, 43, 81, 76, eff, "Effect"), *use,
            *win(3, 162, 242, 21, foot)]


def page_weapon():
    row = B("row wprow", [cursor(), slot("", "$icon", "$icon", "$eq"), T("r-name", "{name}")],
            [{"set": {"wslot": "{slot}"}}], classIf={"sel": "$on"})
    css.append(".wprow { height: 23ap; padding: 0 1ap; }")
    lst = [box(at(3, 8, 144, 139), [L("rows", "$weapons", row)]),
           mid(75, 70, "No weapons yet.", 13, "mid", w=130, visibleIf="$noWeapons")]
    badge = win(111, 3, 40, 12, [mid(20, 1, "{weaponCount}", 10, w=38)])
    pic = box("black " + at(6, 6, 76, 48), [I("pic", "$wsel.pic.src", bindStyle={
        "width": "{wsel.pic.w}", "height": "{wsel.pic.h}", "left": "{wsel.pic.x}", "top": "{wsel.pic.y}"},
        visibleIf="$wsel.pic")])
    det = [pic]
    for j, (n, key) in enumerate([("ATK", "atk"), ("DEF", "def"), ("AGL", "agl")]):
        det += stat_line(6, 57 + j * 13, n, "{wsel.%s}" % key, 76)
    det += [label(6, 100, "DUR", 10), right(82, 98, "{wsel.dur}", 11), bar(6, 111, 76, 4, "$wsel.durRatio"),
            label(6, 119, "TEC", 10), right(82, 117, "{wsel.tec}", 11), bar(6, 130, 76, 4, "$wsel.tecRatio", "tec"),
            text(5, 138, "{wsel.cmp}", 9, 80, "blue")]
    css.append(".blue { color: var(--blue); }")
    det = [box(at(0, 0, 88, 150), det, visibleIf="$wsel.has"),
           mid(44, 68, "-", 28, "mid", w=60, visibleIf="$noWeapons")]
    return [*win(3, 8, 150, 150, lst, "Weapon"), *badge, *win(157, 8, 88, 150, det),
            *win(3, 162, 242, 21, [text(6, 4.5, "{wsel.desc}", 11.5, 232)])]


def page_more():
    left = []
    for i, (cat, name, line, line2, ic, on) in enumerate([
            ("quest", "Quest Items", "{questCount}", None, "$questIcon", "$questOn"),
            ("tech", "Techniques", "{techCount}", "{techCount2}", "$techIcon", "$techOn"),
            ("best", "Bestiary", "{seenCount}", None, "$bestIcon", "$bestOn")]):
        y = 4 + i * 53
        kids = [box(at(3, 12, 16, 16), [I("cur-i", "$cursor", visibleIf=on)]), text(22, 8, name, 17),
                text(22, 28, line, 10, 108, "mid"), I(at(110, 8, 16, 16), ic)]
        if line2:
            kids.append(text(22, 38, line2, 10, 108, "mid"))
        left.append(B("catrow " + at(2, y, 132, 50), kids, [{"set": {"cat": cat, "row": "-1"}}], classIf={"sel": on}))
        if i:
            left.append(dash(6, y - 2, 124))
    css.append(".catrow { background-color: transparent; border-width: 0; border-radius: 0; padding: 0; margin: 0; }")
    css.append(".catrow.sel, .catrow:pressed { background-color: var(--lit); }")
    row = B("row bsrow", [T("r-no", "{no}", visibleIf="$no"), I("r-ico", "$icon", visibleIf="$icon"), T("r-name", "{name}")],
            [{"set": {"row": "{id}"}}], classIf={"sel": "$on", "unseen": "$unseen"})
    css.append(".bsrow { height: 17ap; }")
    css.append(".bsrow .r-name { font-size: 11ap; margin-left: 2ap; }")
    css.append(".r-ico { width: 16ap; height: 16ap; flex-shrink: 0; margin-left: 2ap; }")
    kind = B("btn kind " + at(8, 8, 82, 13), [T("kind-t", "{kindName}")], [{"set": {"kind": "{nextKind}", "row": "-1"}}], visibleIf="$isTech")
    css.append(".kind-t { font-size: 11ap; }")
    rightw = [box(at(3, 8, 92, 119), [L("rows", "$rows", row)], visibleIf="$notTech"),
              box(at(3, 24, 92, 102), [L("rows", "$rows", row)], visibleIf="$isTech"), kind,
              dash(5, 133, 88), text(5, 136, "{foot}", 9.5, 89, "mid wrap footw")]
    css.append(".footw { height: 26ap; }")
    src, tw, th = words("COMMAND", 13)
    quest_t = [words("QUEST", 13), words("TECHNIQUES", 13), words("BESTIARY", 13)]
    titles = [I(at(150, 13, w, h), s, visibleIf=v) for (s, w, h), v in zip(quest_t, ["$isQuest", "$isTech", "$isBest"])]
    return [*win(3, 18, 138, 165, left), I(at(6, 13, tw, th), src), *win(147, 18, 98, 165, rightw), *titles]


def page_settings():
    row = B("setrow " + at(8, 14, 226, 44), [
        box("set-text " + at(0, 4, 170, 40), [T("set-l", "GAME CHANGES"),
            T("set-c", "Lets USE on the Item page heal with an item, as the game's menu does.")]),
        T(at(170, 10, 56, None, "font-size: 15ap; ") + " right", "{_writePermLabel}"),
    ], {"call": "writePermission", "args": ["toggle"]})
    return [*win(3, 18, 242, 68, [row]), I(at(6, 13, words("SETTINGS", 13)[1], words("SETTINGS", 13)[2]), words("SETTINGS", 13)[0])]


PAGES = [("equip", "EQUIP", page_equip), ("support", "SUPPORT", page_support), ("item", "ITEM", page_item),
         ("weapon", "WEAPON", page_weapon), ("status", "STATUS", page_status)]


def navbar():
    out, x = [], 3
    for pid, name, _ in PAGES:
        out.append(B("nav " + at(x, 188, 40, 25), [T("nav-t", name)], [{"navigate": pid}], classIf={"on": "$nav_" + pid}))
        x += 41.5
    for pid, icon in (("more", "more"), ("settings", "gear")):
        out.append(B("nav " + at(x, 188, 18, 25), [I("nav-i", "asset:img/%s.png" % icon)], [{"navigate": pid}],
                     classIf={"on": "$nav_" + pid}))
        x += 19.5
    return box("navbar " + at(0, 0, 248, 216, "pointer-events: auto; "), out)


def waiting():
    inner = [mid(94, 8, "SUMMON NIGHT", 23, w=182), mid(94, 29, "SWORDCRAFT STORY 2", 17, w=182),
             mid(94, 52, "GBA Duo companion pack", 11, "mid", w=182)]
    openb = B("btn " + at(94, 150, 60, 22), [T("btn-t", "OPEN")], [{"set": {"openEarly": "1"}}])
    return box("waiting", [*win(30, 70, 188, 68, inner), openb], visibleIf="$waiting")


def build():
    names = [("status", page_status)] + [(p, f) for p, _, f in PAGES if p != "status"] + [("more", page_more), ("settings", page_settings)]
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, fn in names]
    alert = B("alert", [T("alert-t", "{alert.text}"), T("alert-v", "VIEW >")], [{"call": "openAlert"}], visibleIf="$alertOn")
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, alert, *navbar()["children"]], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


def fixed_art():
    wood()
    # empty equipment slot: the game's two-tone checker
    im = Image.new("RGB", (17 * A, 17 * A), "#bd9c6b")
    d = ImageDraw.Draw(im)
    d.rectangle([5, 5, 42, 42], fill="#ad8442")
    d.rectangle([43, 43, 79, 79], fill="#ad8442")
    d.rectangle([0, 0, 84, 84], outline=MID, width=3)
    png("slot", im)
    im = Image.new("RGBA", (4 * A, A), (0, 0, 0, 0))
    ImageDraw.Draw(im).rectangle([0, 0, 11, 2], fill="#a89060")
    png("dash", im)
    # original anvil-and-hammer crest (no character art)
    k = 10
    im = Image.new("RGBA", (46 * k, 46 * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([k, k, 45 * k, 45 * k], outline=MID, width=2 * k)
    for pts in ([(-15, 4), (15, 4), (9, 9), (5, 9), (5, 13), (10, 17), (-10, 17), (-5, 13), (-5, 9), (-11, 9)],
                [(-3, -15), (11, -15), (11, -7), (-3, -7)], [(2, -7), (6, -7), (-4, 3), (-8, 3)]):
        d.polygon([((23 + a) * k, (23 + b) * k) for a, b in pts], fill=INK)
    png("emblem", im)
    im = Image.new("RGBA", (13 * A, 13 * A), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in (0, 1):
        for j in (0, 1):
            d.rectangle([(1 + i * 6) * A, (1 + j * 6) * A, (1 + i * 6) * A + 22, (1 + j * 6) * A + 22], fill=INK)
    png("more", im)


if __name__ == "__main__":
    fixed_art()
    layout = build()
    with open(os.path.join(PACK, "layout.json"), "w") as f:
        json.dump(layout, f, indent=1, ensure_ascii=True)
        f.write("\n")
    base = open(os.path.join(ART, "style.base.css")).read()
    rules = list(dict.fromkeys(css))
    with open(os.path.join(ART, "style.src.css"), "w") as f:
        f.write(base + "\n/* placed by art/layout.py */\n" + "\n".join(rules) + "\n")
    print("ok")
