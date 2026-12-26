#!/usr/bin/env python3
"""Generate the LoG1 pack's clean backgrounds (inpainted from art/ref/*_1x.png), orb.png,
layout.json and style.css. Run from the repo root: python3 tools/gen_layout.py"""
import json
import os
import shutil

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PACK = os.path.join(ROOT, 'dragon-ball-z-legacy-of-goku-companion')
UI = os.path.join(PACK, 'assets/ui')
ART = os.path.join(PACK, 'art/ref')
FONT = os.path.join(PACK, 'assets/fonts')
FONT_SRC = os.path.join(ROOT, 'castlevania-circle-of-the-moon-companion/assets/fonts/PressStart2P-Regular.ttf')


def rgb(im, x, y):
    p = im.getpixel((x, y))
    assert isinstance(p, tuple), (x, y, p)
    return p[:3]


def istext(p):
    r, g, b = p
    dark = r < 60 and g < 60 and b < 60
    gold = r > 150 and g >= 150 and b < 80
    white = r > 200 and g > 200 and b > 200
    orange = r > 200 and 90 <= g < 150 and b < 60
    return dark or gold or white or orange


def orbtest(p):
    return p[0] >= 50


def inpaint(im, box, test=istext):
    """Replace test-matching pixels in box with the nearest non-matching pixel of the same row."""
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            if not test(rgb(im, x, y)):
                continue
            left = x - 1
            while left >= 0 and test(rgb(im, left, y)):
                left -= 1
            right = x + 1
            while right < im.width and test(rgb(im, right, y)):
                right += 1
            if left >= 0 and (x - left) <= (right - x):
                im.putpixel((x, y), im.getpixel((left, y)))
            elif right < im.width:
                im.putpixel((x, y), im.getpixel((right, y)))


def rows_from(dst, src, y0, y1, x0=10, x1=230):
    for y in range(y0, y1):
        for x in range(x0, x1):
            dst.putpixel((x, y), src.getpixel((x, y)))


def load(n):
    return Image.open(os.path.join(ART, n + '_1x.png')).convert('RGB')


def ui_path(n):
    return os.path.join(UI, n)


def make_backgrounds():
    menu, quests, save, opt, cr = load('menu'), load('inventory_empty'), load('save'), load('options'), load('c1')

    bg = menu.copy()
    rows_from(bg, quests, 20, 31)
    rows_from(bg, quests, 41, 66)
    for box in [(30, 30, 98, 32), (30, 40, 140, 41), (30, 55, 180, 56)]:
        inpaint(bg, box)
    for box in [(12, 85, 112, 146), (157, 86, 228, 146)]:
        inpaint(bg, box)
    inpaint(bg, (14, 85, 28, 99), orbtest)
    bg.save(ui_path('bg_main.png'))

    bl = quests.copy()
    rows_from(bl, menu, 31, 40)
    inpaint(bl, (60, 79, 182, 89))
    inpaint(bl, (12, 126, 70, 136))
    inpaint(bl, (14, 125, 28, 139), orbtest)
    bl.save(ui_path('bg_list.png'))

    bs = save.copy()
    inpaint(bs, (12, 84, 140, 148))
    inpaint(bs, (38, 101, 52, 115), orbtest)
    bs.save(ui_path('bg_save.png'))

    bo = opt.copy()
    inpaint(bo, (12, 84, 140, 148))
    inpaint(bo, (14, 85, 28, 99), orbtest)
    bo.save(ui_path('bg_options.png'))

    bc = cr.copy()
    inpaint(bc, (12, 118, 224, 138))
    bc.save(ui_path('bg_credits.png'))

    ob = menu.crop((16, 88, 24, 96)).convert('RGBA')
    for y in range(8):
        for x in range(8):
            p = ob.getpixel((x, y))
            assert isinstance(p, tuple), (x, y, p)
            if p[2] > 200 and p[0] < 50:
                ob.putpixel((x, y), (0, 0, 0, 0))
    ob.save(ui_path('orb.png'))


# layout --------------------------------------------------------------------
css_ids = {}
counter = [0]


def cls(c):
    ids = []
    for tok in c.split():
        if tok not in css_ids:
            counter[0] += 1
            css_ids[tok] = counter[0]
        ids.append(f'p{css_ids[tok]}')
    return ' '.join(ids)


def text(t, x, y, extra=''):
    # y = top of the game's ink+outline band; PressStart2P ink is 1px taller, so shift up 1.
    return {"type": "text", "class": cls('t ' + extra), "text": t, "style": {"left": f"{x}px", "top": f"{y - 1}px"}}


def rtext(t, y):
    # right-aligned value inside the stats panel; the game's digits end at x = 224
    e = text(t, 160, y, 'right')
    e["style"]["width"] = '64px'
    return e


def title(t):
    e = text(t, 10, 33)
    e["class"] += ' ' + cls('center')
    e["style"]["width"] = '220px'
    return e


def img(src, x=0, y=0, extra='full', bind=None):
    e = {"type": "image", "class": cls(extra), "src": src, "style": {"left": f"{x}px", "top": f"{y}px"}}
    if bind:
        e["bindStyle"] = bind
    return e


def call(name, *args):
    return {"type": "button", "class": cls('hot'), "onClick": [{"call": name, "args": [str(a) for a in args]}]}


def nav(page):
    return {"type": "button", "class": cls('hot'), "onClick": [{"navigate": page}]}


def btn(x, y, w, h, oc):
    if isinstance(oc, dict):
        b = {"type": "button", "class": cls('hot'), "onClick": [oc]}
    else:
        b = call(*oc) if isinstance(oc, tuple) else nav(oc)
    b["style"] = {"left": f"{x}px", "top": f"{y}px", "width": f"{w}px", "height": f"{h}px"}
    return b


def empty_note(t, field):
    e = text(t, 10, 81, 'center')
    e["style"]["width"] = '220px'
    e["visibleIf"] = '$' + field
    return e


def exit_row():
    return [img('asset:ui/orb.png', 16, 127, 'orb'), text('Exit', 33, 129), btn(12, 126, 80, 10, 'main')]


def page(name, children):
    return {"name": name, "child": {"type": "box", "class": cls('page'), "children": children}}


def make_layout():
    main = [img('asset:ui/bg_main.png'),
            text('Level:', 34, 25), text('{mLevel}', 92, 25), text('Experience:', 34, 41), text('{mExp}', 132, 41),
            text('To Next Level:', 34, 57), text('{mNext}', 150, 57),
            text('HP:', 161, 89), rtext('{mHp}', 97), text('Ki:', 161, 105), rtext('{mKi}', 113),
            text('Time:', 161, 129), text('{mTime}', 161, 137),
            img('asset:ui/orb.png', 16, 88, 'orb', bind={"top": "{orbY}px"})]
    for i, r in enumerate(['Quests', 'Inventory', 'Attacks', 'Save', 'Options', 'Credits', 'Exit']):
        main.append(text(r, 33, 89 + 8 * i))
        main.append(btn(12, 87 + 8 * i, 136, 8, ('mainRow', i)))

    quests_p = [img('asset:ui/bg_list.png'), title('Quests Completed')] + exit_row() + [empty_note('None Completed', 'qEmpty')]
    for i in range(9):
        quests_p.append(text(f'{{q{i}}}', 48, 48 + 8 * i))
    quests_p += [btn(12, 46, 216, 36, ('qScroll', '{qtop}', -1)), btn(12, 82, 216, 36, ('qScroll', '{qtop}', 1))]

    inv_p = [img('asset:ui/bg_list.png'), title('Inventory List')] + exit_row() + [empty_note('Empty', 'invEmpty')]
    for i in range(9):
        n = text(f'{{n{i}}}', 24, 48 + 8 * i, 'right')
        n["style"]["width"] = '24px'
        inv_p.append(n)
        inv_p.append(text(f'{{i{i}}}', 56, 48 + 8 * i))
    inv_p += [btn(12, 46, 216, 36, ('iScroll', '{itop}', -1)), btn(12, 82, 216, 36, ('iScroll', '{itop}', 1))]

    atk_p = [img('asset:ui/bg_list.png'), title('Attacks List')] + exit_row()
    for i in range(3):
        atk_p.append(text(f'{{a{i}}}', 48, 57 + 17 * i))

    save_p = [img('asset:ui/bg_save.png'), text('Save Game', 33, 89),
              img('asset:ui/orb.png', 40, 104, 'orb', bind={"top": "{saveOrbY}px"}),
              text('Slot 1', 57, 105), text('Slot 2', 57, 113), text('Exit', 57, 137),
              btn(12, 103, 128, 8, ('saveRow', 0)), btn(12, 111, 128, 8, ('saveRow', 1)), btn(12, 135, 128, 8, ('saveRow', 2)),
              {"type": "box", "class": cls('msgbox'), "style": {"left": "16px", "top": "25px", "width": "222px", "height": "42px"},
               "visibleIf": "$saveMsg", "children": [text("Saving happens in the", 11, 7, 'white'), text("game's own Save menu.", 11, 19, 'white')]},
              btn(16, 25, 222, 42, ('saveDone',))]

    opt_p = [img('asset:ui/bg_options.png'), img('asset:ui/orb.png', 16, 88, 'orb', bind={"top": "{oOrbY}px"}),
             text('Text Speed', 33, 89), text('{tspd}', 49, 99), text('Music Volume', 33, 105), text('{mvol}', 49, 113),
             text('SFX Volume', 33, 121), text('{svol}', 49, 129), text('Exit', 33, 137)]
    for i in range(4):
        opt_p.append(btn(12, 87 + 16 * i, 128, 8, ('optRow', i, '{osel}')))

    cr_p = [img('asset:ui/bg_credits.png'), text('Developed by:', 17, 122), text('Webfoot Technologies, Inc.', 17, 130),
            btn(10, 82, 220, 68, 'main')]

    wait_open = btn(155, 100, 76, 40, {"set": {"openEarly": "1"}})
    wait = {"type": "box", "class": cls('page'), "visibleIf": "$waiting", "children": [
        img('asset:ui/bg_main.png'),
        text('Start or load', 33, 89), text('a game to see', 33, 97), text('live data', 33, 105),
        text('OPEN', 183, 113),
        wait_open]}
    layout = {"type": "box", "id": "screen", "class": "stage", "children": [
        wait,
        {"type": "box", "class": cls('page'), "visibleIf": "$ready", "children": [
         {"type": "pages", "class": "stagepages", "initial": "main",
          "pages": [page('main', main), page('quests', quests_p), page('inventory', inv_p), page('attacks', atk_p),
                    page('save', save_p), page('options', opt_p), page('credits', cr_p)]}]}]}
    try:
        with open(os.path.join(PACK, 'layout.json'), 'w') as f:
            json.dump(layout, f, indent=1)
    except OSError as e:
        raise SystemExit(f'cannot write layout.json: {e!r}') from e

    cssmap = {
        'full': 'position: absolute; left: 0; top: 0; width: 240px; height: 160px;',
        't': 'position: absolute; font-family: "PressStart2P"; font-size: 8px; line-height: 8px; color: #ffcc00; '
             'text-shadow: 1px 0 0 #000, -1px 0 0 #000, 0 1px 0 #000, 0 -1px 0 #000; white-space: pre;',
        'orb': 'position: absolute; width: 8px; height: 8px;',
        'hot': 'position: absolute; background: transparent; border: 0; padding: 0; margin: 0;',
        'center': 'text-align: center;',
        'right': 'text-align: right;',
        'white': 'color: #ffffff;',
        'msgbox': 'position: absolute; background: #0044e8; border: 2px solid #fff; box-shadow: 0 0 0 3px #000;',
        'page': 'position: absolute; left: 0; top: 0; width: 240px; height: 160px;',
    }
    assert set(css_ids) == set(cssmap), set(css_ids) ^ set(cssmap)
    try:
        with open(os.path.join(PACK, 'style.css'), 'w') as f:
            f.write('@font-face { font-family: "PressStart2P"; src: url("assets/fonts/PressStart2P-Regular.ttf"); font-display: block; }\n'
                'html, body { margin: 0; padding: 0; background: #000; }\n* { box-sizing: border-box; }\n'
                '.stage { position: relative; width: 240px; height: 160px; background: #000; overflow: hidden; }\n'
                    '.stagepages { position: absolute; left: 0; top: 0; width: 240px; height: 160px; }\n')
            for k, i in css_ids.items():
                f.write(f'.p{i} {{ {cssmap[k]} }}\n')
    except OSError as e:
        raise SystemExit(f'cannot write style.css: {e!r}') from e
    return len(css_ids)


def main():
    try:
        shutil.copy(FONT_SRC, FONT)
        make_backgrounds()
        print('classes', make_layout())
    except (OSError, AssertionError) as e:
        raise SystemExit(f'gen_layout failed: {e!r}') from e


if __name__ == '__main__':
    main()
