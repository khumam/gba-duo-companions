"""The Scrapbook's 19 pages: the photo rectangles of each, on the 240 x 160 game screen (measured on the
pages with every photo locked: the black inside each frame)."""
TL, TR = (20, 10, 100, 69), (140, 10, 220, 69)
BL, BR, BC = (20, 90, 100, 149), (140, 90, 220, 149), (80, 90, 160, 149)
FOUR, TALL, WIDE = [TL, TR, BL, BR], [(20, 10, 100, 150), (140, 10, 220, 150)], [(20, 10, 220, 149)]
RECTS = [FOUR, FOUR, FOUR, FOUR, [TL, BR], [TL, TR, BC], FOUR, [TL, TR, BC], TALL, WIDE,
         TALL, WIDE, WIDE, WIDE, WIDE, WIDE, [TL, BR], WIDE, WIDE]


def _digits(im):
    return [i for i, c in enumerate(im.getdata()) if min(c) > 225]


def page_is(shot, p, refs):
    """shot (240 x 160) really shows page p: its "n/19" matches the reference strip (art/harness/pagenums.png)."""
    a = set(_digits(shot.crop((206, 150, 236, 156))))
    b = set(_digits(refs.crop((6, 13 * p + 3, 36, 13 * p + 9))))
    return len(a ^ b) <= max(2, len(b) // 8)
