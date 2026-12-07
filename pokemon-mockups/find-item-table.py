#!/usr/bin/env python3
"""Finds the item icon table of a Gen-3 ROM: 8-byte entries {ptr to LZ77 24x24 4bpp tiles (0x120 bytes), ptr to LZ77 palette (0x20)}.
    python3 -I pokemon-mockups/find-item-table.py ROM...        prints entry count, first and last valid entry offsets"""
import sys, struct, re

def heads(rom, pat):
    return {m.start() for m in re.finditer(re.escape(pat), rom, flags=re.S)}

def find(rom):
    T = heads(rom, b"\x10\x20\x01\x00"); P = heads(rom, b"\x10\x20\x00\x00")
    n = len(rom); valid = []
    for i in range(0, n - 8, 4):
        a, b = struct.unpack_from("<II", rom, i)
        if a - 0x08000000 in T and b - 0x08000000 in P: valid.append(i)
    if not valid: return None
    best = (0, 0, 0); s = last = valid[0]; cnt = 1
    for c in valid[1:]:
        if c - last <= 40 and (c - last) % 8 == 0: cnt += 1
        else:
            if cnt > best[0]: best = (cnt, s, last)
            s, cnt = c, 1
        last = c
    if cnt > best[0]: best = (cnt, s, last)
    return best

if __name__ == "__main__":
    for p in sys.argv[1:]:
        r = find(open(p, "rb").read())
        print(p.split("/")[-1], None if not r else "count=%d first=0x%X last=0x%X" % r, flush=True)
