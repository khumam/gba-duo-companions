#!/usr/bin/env python3
"""Generate the menu: numbered tabs, stepped book, score windows and map-paper ground."""
import json
from pathlib import Path
P=Path(__file__).resolve().parents[1]
def box(c,children=(),**kw): return dict(type="box",**{"class":c},children=list(children),**kw)
def txt(c,text,**kw): return dict(type="text",**{"class":c},text=text,**kw)
def img(c,src,**kw): return dict(type="image",**{"class":c},src=src,**kw)
def btn(c,on,children,**kw): return dict(type="button",**{"class":c},onClick=on,children=children,**kw)
def lst(c,path,tpl): return dict(type="list",**{"class":c},items=path,template=tpl)
def grow(): return box("grow")

def status_icon(src, name="", fallback=None, rom="$art.rom", drawn="$art.drawn"):
    # A 16x16 icon from the status screen's BG sheet: four 8x8 tiles, each a window on the decoded sheet.
    # Which tiles is CSS (.gi-<name> / .c-<name>); the sheet is one gfx key.
    q=lambda n: box("gq gq"+str(n),[img("gs",src)])
    kids=[box("gi-rom",[box("gr",[q(1),q(2)]),box("gr",[q(3),q(4)])],visibleIf=rom)]
    if fallback: kids.append(img("gi-fb",fallback,visibleIf=drawn))
    return box("gi"+(" gi-"+name if name else ""),kids)

def hud_star(src, cls="", **kw):
    # The HUD's smiling star: a 16x16 window on the decoded 256x256 OBJ sheet.
    return box("oc "+cls,[img("os",src)],**kw)

NAV=[("collection",lambda: status_icon("$art.status","flowers","asset:ui/flowers.png")),
     ("scores",lambda: status_icon("$art.status","stars","asset:ui/stars.png")),
     ("items",lambda: img("nav-sprite","$art.egg"))]

def nav(page):
    # The game's item bar: black framed boxes, the open one in the green cursor frame. Icon only, same size.
    return box("navbar",[btn("nav-key"+(" active" if name==page else ""),{"navigate":name},[
        box("nav-frame",[icon()])]) for name,icon in NAV])

def tabs():
    return lst("world-tabs","$worlds",btn("world-tab",{"set":{"world":"{id}","level":0}},[
        txt("world-label","{label}")],classIf={"selected":"$selected","locked":"$locked"}))

def page(name,kids,world_tabs=False):
    color="pink" if name=="scores" else "lime"
    emblem=dict(NAV)[name]()
    book=box("book "+name,[
        img("book-frame","asset:ui/frame-"+color+".png"),
        tabs() if world_tabs else box("book-tab",[emblem]),
        box("book-body",kids)
    ])
    return box("page",[book,nav(name)])

collection=page("collection",[
    box("head",[txt("title","{current}"),grow(),box("badge",[txt("badge-text","{location}")])]),
    box("live",[
        box("hero-tag",[txt("hero-tag-text","{heroLabel}")]),
        box("hero-row",[txt("score-num","{liveScore}"),txt("score-den","/100")])]),
    # The game's Select status screen: black panel, STARS / COINS / FLOWERS icons, white numbers.
    lst("counters","$counters",btn("counter",{"set":{"counter":"{id}"}},[
        box("counter-icon",[status_icon("$sheet",fallback="$icon",rom="$rom",drawn="$drawn")]),
        box("counter-nums",[txt("counter-value","{value}"),txt("counter-max","/{max}")])
    ],classIf={"full":"$full","selected":"$selected","c-stars":"$isStar","c-coins":"$isCoin","c-flowers":"$isFlower"})),
    box("hint",[txt("hint-text","{hint}",visibleIf="$inLevel"),txt("hint-text","Enter a level to count.",visibleIf="$onMap")])
])
scores=page("scores",[
    box("head",[txt("title","SCORE"),grow(),txt("small","{worldTitle}")]),
    lst("levels","$levels",btn("level",{"set":{"level":"{id}"}},[
        box("level-window",[txt("level-score","{score}")]),txt("level-label","{label}"),
        box("perfect-star",[hud_star("$hud")],visibleIf="$perfect"),
        img("glove","asset:ui/glove.png",visibleIf="$selected")
    ],classIf={"selected":"$selected","perfect":"$perfect","locked":"$locked"})),
    box("score-footer",[
        box("score-detail",[txt("detail-title","{selectedLevel}"),grow(),
            box("badge",[txt("badge-text","{selectedStatus}")]),txt("detail-score","{selectedScore}")]),
        box("summary",[
            txt("sum-text","{total} PTS"),grow(),
            hud_star("$art.hud","sum-star",visibleIf="$art.rom"),txt("sum-text","{perfect}")])])
],True)
items=page("items",[
    box("head",[txt("title","ITEM BOX"),grow(),box("badge",[txt("badge-text","{itemCount}")])]),
    # The game's item bar frames: black box, white rim; the picked one wears the green cursor frame.
    lst("slots","$slots",btn("slot",{"set":{"item":"{slot}"}},[
        img("item-icon","$icon",visibleIf="$known"),img("glove","asset:ui/glove.png",visibleIf="$selected")
    ],classIf={"selected":"$selected","empty":"$empty"})),
    box("item-info",[txt("item-name","{itemName}"),txt("item-desc","{itemDesc}")])
])
root=box("main",[
    box("waiting",[img("wait-egg","$art.egg"),txt("wait-title","YOSHI'S ISLAND"),txt("wait-text","Enter a level or open the world map.")],visibleIf="$waiting"),
    box("ready",[{"type":"pages","class":"stage","state":"page","initial":"collection","pages":[{"name":n,"child":v} for n,v in [("collection",collection),("scores",scores),("items",items)]]},
        btn("toast",{"set":{"dismiss":"{alertId}"},"navigate":"collection"},[txt("toast-text","{alert}")],visibleIf="$showAlert")],visibleIf="$ready")
],id="screen")
(P/"layout.json").write_text(json.dumps(root,indent=1)+"\n")
