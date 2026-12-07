"""Writes layout.json: Mario Kart: Super Circuit companion, built from the game's menu windows (art/ref/, mockup art/mockup.png).

    python3 art/layout.py        (from the pack folder)

Pages follow the game's menus: START (Choose a Game + cc), RACERS (Choose a Character), CUPS (Choose a Cup + trophies),
RECORDS (Time Trial: Choose a Track), RACE (live HUD) and a Settings gear (Quick Run SELECT screen + game changes).
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))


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


def lst(cls, items, template, **kw):
    n = {"type": "list", "class": cls, "items": items, "template": template}
    n.update(kw)
    return n


def head(t, right=None):
    kids = [text("ttl", t), box("grow")]
    if right:
        kids.append(text("count", right))
    return box("top", kids)


def page(cls, kids):
    return box("page " + cls, [box("ring")] + kids)


# ---- pages ------------------------------------------------------------------------------------------------------------

def page_start():
    def bub(cls, line1, line2, key, nav):
        return button("bubwin " + cls, [box("bub", [text("bub-t", line1), text("bub-t", line2)], classIf={"on": "$" + key})],
                      [{"navigate": nav}], classIf={"on": "$" + key})
    ccs = [button("ccp", [text("ccp-t", n)], [{"set": {"ccSel": str(i)}}, {"navigate": "cups"}], classIf={"on": "$cc%d" % i})
           for i, n in enumerate(["50", "100", "150"])]
    return page("start", [
        head("CHOOSE A GAME", "{modeName}"),
        box("srow1", [
            bub("big", "MARIO", "GP", "isGp", "cups"),
            box("scol", [bub("sm", "TIME", "TRIAL", "isTt", "records"), bub("sm", "QUICK", "RUN", "isQr", "race")]),
        ]),
        box("w ccwin", [box("ccrow", ccs), text("lab", "ENGINE CLASS")]),
        button("w nowin", [box("nowface", [image("nowimg", "$face")]),
                           box("nowtxt", [text("now-n", "{charName}"), text("lab l", "{cupName}  -  {courseName}")])],
               [{"navigate": "racers"}]),
    ])


def page_racers():
    tile = button("rtile", [image("rimg", "$img")], [{"set": {"racer": "{i}"}}], classIf={"on": "$on", "cur": "$cur"})
    return page("racers", [
        head("CHOOSE A CHARACTER", "{curName}"),
        box("rsplit", [
            box("w rhero", [box("rbig", [image("rbig-i", "$rsel.img")]), text("now-n", "{rsel.name}"),
                            text("lab", "{rsel.sub}")]),
            lst("rgrid", "$racers", tile),
        ]),
    ])


def page_cups():
    cup = button("cuprow", [image("cupi", "$img", visibleIf="$known"), box("cupi s", [text("cupi-t", "S")], visibleIf="$special"),
                            text("cup-n", "{name}"), box("grow"), text("cup-t", "{trophy}")],
                 [{"set": {"cup": "{i}"}}], classIf={"on": "$on", "lock": "$lock"})
    pill = box("cpill", [text("cpill-t", "{name}")])
    ccs = [button("ccp s", [text("ccp-t", n)], [{"set": {"ccSel": str(i)}}], classIf={"on": "$cc%d" % i}) for i, n in enumerate(["50", "100", "150"])]
    ccs.append(button("ccp s x", [text("ccp-t", "EXTRA")], [{"set": {"extra": "{extraNext}"}}], classIf={"on": "$extra"}))
    return page("cups", [
        head("CHOOSE A CUP", "{ccName}"),
        box("csplit", [
            box("cuplist", [lst("cups", "$cups", cup)]),
            box("w cdetail", [box("ccrow s", ccs), text("big2", "{csel.name}"),
                              box("ctro", [text("ctro-t", "{csel.trophy}"), text("ctro-r", "{csel.rank}")]),
                              lst("cpills", "$csel.courses", pill)]),
        ]),
    ])


def page_records():
    strip = button("rcup", [image("rcup-i", "$img", visibleIf="$known"), box("cupi s", [text("cupi-t", "S")], visibleIf="$special")],
                   [{"set": {"recCup": "{i}"}}], classIf={"on": "$on"})
    row = box("rec", [box("recname", [text("recname-t", "{name}")]),
                      box("rv", [text("rv-l", "BEST RECORD"), text("rv-t", "{best}")]),
                      box("rv", [text("rv-l", "BEST LAP"), text("rv-t", "{lap}")])], classIf={"odd": "$odd"})
    return page("records", [
        head("CHOOSE A TRACK", "{recSet}"),
        box("rstrip", [lst("rcups", "$recCups", strip), box("grow"),
                       button("extra", [text("extra-t", "EXTRA")], [{"set": {"extra": "{extraNext}"}}], classIf={"on": "$extra"})]),
        box("w recs", [lst("recl", "$recRows", row)]),
    ])


def page_race():
    return page("race", [
        head("{cupName}", "{ccName}"),
        box("rbento", [
            box("w posw", [text("pos", "{pos}"), text("lab", "{posSub}")]),
            box("rcol", [
                box("w timew", [text("lab l", "TIME"), text("time", "{time}")]),
                box("rrow", [
                    box("w coinw", [text("big2", "{coins}"), text("lab", "COINS")]),
                    box("w coursew", [text("course-n", "{courseName}"), text("lab", "{raceSub}")]),
                ]),
            ]),
        ]),
        box("w racerw", [box("nowface s", [image("nowimg", "$face")]), text("now-n", "{charName}"), box("grow"), text("lab", "{modeName}")]),
    ])


def page_settings():
    def seg(label, key, opts):
        buttons = [button("seg-b", [text("seg-t", o[0])], [{"call": o[1]}], classIf={"on": "$%s%d" % (key, i)}) for i, o in enumerate(opts)]
        return box("setrow", [text("set-l", label), box("seg", buttons)])
    def btn(label, call, red=False):
        return button("gbtn" + (" red" if red else ""), [text("gbtn-t", label)], [{"call": call}])
    return page("settings", [
        head("SETTINGS"),
        box("w qrwin", [text("lab l", "QUICK RUN"),
                        seg("LAPS", "setLaps", [("3", "laps3"), ("5", "laps5")]),
                        seg("ITEMS", "setItems", [("ON", "itemsOn"), ("OFF", "itemsOff")]),
                        seg("COINS", "setCoins", [("ON", "coinsOn"), ("OFF", "coinsOff")])]),
        box("w gcwin", [text("lab l", "GAME CHANGES"),
                        box("gbtns", [box("gbrow", [btn("UNLOCK SPECIAL CUP", "unlockSpecial"), btn("ALL GOLD TROPHIES", "allGold")]),
                                      btn("CLEAR TROPHIES", "clearTrophies", True)]),
                        text("lab l", "{msg}")]),
    ])


PAGES = [("start", "M3 11l9-8 9 8v10H3z", page_start), ("racers", "", page_racers), ("cups", "", page_cups),
         ("records", "", page_records), ("race", "", page_race), ("settings", "", page_settings)]
NAV = [("start", "asset:img/n-start.png"), ("racers", "asset:img/n-racers.png"), ("cups", "asset:img/n-cups.png"),
       ("records", "asset:img/n-records.png"), ("race", "asset:img/n-race.png")]


def tabbar():
    tabs = [button("ntab", [image("ntab-i", src)], [{"navigate": pid}], classIf={"on": "$nav_" + pid}) for pid, src in NAV]
    tabs.append(button("ngear", [image("ngear-i", "asset:img/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [
        text("w1", "MARIO KART: SUPER CIRCUIT"),
        text("w2", "GBA Duo companion pack"),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": fn()} for pid, _, fn in PAGES]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
