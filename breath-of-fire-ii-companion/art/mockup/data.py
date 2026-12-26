#!/usr/bin/env python3
"""Writes preview-data.json and art/states/*.json (fake mid-game values; screen crops are preview art only)."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))
P = lambda n: "asset:_preview/" + n + ".png"
ico = {"party": P("i-ryu"), "status": P("i-sword"), "items": P("i-bag"), "spells": P("i-heart"), "form": P("i-shield")}

M = [  # name, lv, hp, maxhp, ap, maxap, exp, por
    ("Ryu", 18, 142, 151, 38, 40, "18,204", "p-ryu"),
    ("Nina", 17, 96, 108, 52, 60, "15,870", "p-nina"),
    ("Katt", 17, 22, 140, 10, 24, "15,330", "p-katt"),
    ("Bleu", 15, 0, 96, 71, 80, "9,412", "p-bleu"),
]


def member(i, sel=False, swap=False):
    n, lv, hp, mh, ap, ma, ex, por = M[i]
    return {"slot": i, "name": n, "lv": lv, "hp": hp, "hpPct": "%d%%" % round(100 * hp / mh), "ap": ap, "apPct": "%d%%" % round(100 * ap / ma), "exp": ex, "xpPct": ["62%", "35%", "80%", "20%"][i],
            "por": P(por), "low": 0 < hp / mh < 0.25, "ko": hp == 0, "sel": sel, "swapSel": swap, "pos": i + 1}


def base(page, **over):
    d = {"waiting": False, "ready": True, "ico": ico, "zenny": "12,236", "partyN": 4, "hasAlert": False, "alertText": "",
         "party": [member(i, sel=(i == 0)) for i in range(4)], "_writePermLabel": "ALLOWED", "_writePerm": 1, "_wideLabel": "OFF", "_wide": 0, "_ambientLabel": "ON", "_ambient": 1,
         "nav_" + page: True,
         # status
         "sel": {**member(0), "maxHp": 151, "maxAp": 40, "low": False},
         "prevWho": 3, "nextWho": 1,
         "stats": [{"l": "STRNGTH", "v": 61}, {"l": "STAMINA", "v": 48}, {"l": "AGILITY", "v": 52}, {"l": "WISDOM", "v": 33}, {"l": "LUCK", "v": 40}],
         "derived": [{"l": "OFFENSE", "v": 112}, {"l": "DEFENSE", "v": 96}, {"l": "VIGOR", "v": 44}, {"l": "COND", "v": "EXCLNT"}],
         "drops": [{"src": "asset:ui/drop.png" if i < 5 else "asset:ui/drop-off.png"} for i in range(7)],
         "noPick": True, "picking": False,
         "equip": [{"k": "wpn", "tag": "WPN", "name": "SteelSD", "icon": P("i-sword"), "empty": False, "sel": False},
                   {"k": "shd", "tag": "SHD", "name": "WoodSH", "icon": P("i-shield"), "empty": False, "sel": False},
                   {"k": "arm", "tag": "ARM", "name": "ChainAR", "icon": P("i-armor"), "empty": False, "sel": False},
                   {"k": "hlm", "tag": "HLM", "name": "LeathHT", "icon": P("i-helm"), "empty": False, "sel": False},
                   {"k": "etc1", "tag": "ETC", "name": "FastShoe", "icon": P("i-shoe"), "empty": False, "sel": False},
                   {"k": "etc2", "tag": "ETC", "name": "- none -", "icon": P("i-blank"), "empty": True, "sel": False}],
         "pickTag": "WPN", "pickName": "Pick a weapon",
         "cands": [{"k": "wpn", "id": 1, "name": "BronzeSD", "icon": P("i-sword"), "delta": "OFF -14", "down": True, "up": False, "worn": False},
                   {"k": "wpn", "id": 2, "name": "SteelSD", "icon": P("i-sword"), "delta": "worn", "down": False, "up": False, "worn": True},
                   {"k": "wpn", "id": 3, "name": "FlameSD", "icon": P("i-sword"), "delta": "OFF +9", "down": False, "up": True, "worn": False}],
         # items
         "itemCount": "9 / 60",
         "items": [{"key": i, "name": n, "qtyTxt": "x%d" % q, "icon": P("i-bag"), "sel": i == 0}
                   for i, (n, q) in enumerate([("Herb", 9), ("Antdt", 4), ("Vitamin", 3), ("Cure", 2), ("Acorn", 5), ("Shell", 1),
                                               ("Charm", 2), ("Smoke", 1), ("Worm", 6)])],
         "selItem": {"key": 0, "name": "Herb", "qty": 9, "icon": P("i-bag"), "desc": "Restores some HP to one ally."},
         # spells
         "spells": [{"k": 0, "name": "Cure 1", "icon": P("i-heart"), "apCost": 3, "cant": False, "locked": False, "sel": False},
                    {"k": 1, "name": "Cure 2", "icon": P("i-heart"), "apCost": 6, "cant": False, "locked": False, "sel": True},
                    {"k": 2, "name": "Antini", "icon": P("i-clock"), "apCost": 4, "cant": False, "locked": False, "sel": False},
                    {"k": 3, "name": "T.Puppy", "icon": P("i-puppy"), "apCost": 55, "cant": True, "locked": False, "sel": False},
                    {"k": 4, "name": "?????????", "icon": P("i-blank"), "apCost": "?", "cant": False, "locked": True, "sel": False},
                    {"k": 5, "name": "?????????", "icon": P("i-blank"), "apCost": "?", "cant": False, "locked": True, "sel": False}],
         "selAp": "52/60",
         "spInfo": {"name": "Cure 2", "icon": P("i-heart"), "apCost": 6, "lv": 6, "desc": "Restores a good amount of HP to one ally."},
         # form
         "order": [member(i, swap=(i == 1)) for i in range(4)],
         "modes": [{"k": 0, "name": "NORMAL", "on": "ON", "sel": True}, {"k": 1, "name": "SCRAMBLE", "on": "", "sel": False},
                   {"k": 2, "name": "DEFENSE", "on": "", "sel": False}, {"k": 3, "name": "PARALLEL", "on": "", "sel": False}],
         "modeDesc": "How the party lines up when a fight starts. Tap a mode to switch."}
    d["order"][1]["swapSel"] = False
    d.update(over)
    return d


def tgt_party(): return [{**member(i), "hp": M[i][2]} for i in range(4)]


out = {
    "party": base("party"),
    "status": base("status"),
    "items": base("items"),
    "spells": base("spells", party=[member(i, sel=(i == 1)) for i in range(4)]),
    "form": base("form"),
    "settings": base("settings"),
    "waiting": base("party", waiting=True, ready=False),
    "party-alert": base("party", hasAlert=True, alertText="Nina reached Lv 17", dot_status=True),
    "status-pick": base("status", noPick=False, picking=True,
                        equip=[], ),
    "form-swap": base("form", order=[{**member(0)}, {**member(1), "swapSel": True}, {**member(2)}, {**member(3)}]),
    
}
os.makedirs(os.path.join(here, "states"), exist_ok=True)
for k, v in out.items():
    json.dump(v, open(os.path.join(here, "states", k + ".json"), "w"), indent=1)
json.dump(out["party"], open(os.path.join(here, "..", "preview-data.json"), "w"), indent=1)
print("ok", len(out))
