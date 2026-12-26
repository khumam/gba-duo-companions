"""Where does the save sit in RAM? Many games copy the whole save into EWRAM/IWRAM at boot and play on that copy.
Finding the copy once maps every save offset to a RAM address (and back), for any game."""
from __future__ import annotations

import collections
from dataclasses import dataclass

import savekit
import scan

WINDOW = 16            # bytes of a save compared at a time
STEP = 32              # distance between windows
MIN_DISTINCT = 6       # a window needs this many different byte values to say anything
MAX_WINDOWS = 600
MAX_HOMES = 4          # a window found in more places than this is no evidence
MIN_VOTES = 6


@dataclass
class MapHit:
    layer: str         # the save.view layout in which the game keeps the copy
    offset: int        # first mapped byte of the view
    addr: int          # its RAM address
    length: int
    votes: int
    windows: int

    def addr_of(self, off: int):
        return self.addr + off - self.offset if self.offset <= off < self.offset + self.length else None

    def offset_of(self, addr: int):
        off = addr - self.addr + self.offset
        return off if self.offset <= off < self.offset + self.length else None

    def yaml(self) -> str:
        return (f"save:\n  view: {self.layer}\n  ram: {{offset: 0x{self.offset:X}, addr: 0x{self.addr:08X}, "
                f"length: 0x{self.length:X}}}")


def _homes(dump: scan.Dump, pattern: bytes) -> list:
    out = []
    for lo, hi in ((scan.IW_SIZE, scan.DUMP_SIZE), (0, scan.IW_SIZE)):
        i = dump.data.find(pattern, lo, hi)
        while i >= 0:
            out.append(i)
            if len(out) > MAX_HOMES:
                return out
            i = dump.data.find(pattern, i + 1, hi)
    return out


def _hit(view: bytes, dump: scan.Dump, layer: str):
    starts = [o for o in range(0, len(view) - WINDOW + 1, STEP) if len(set(view[o:o + WINDOW])) >= MIN_DISTINCT]
    if len(starts) > MAX_WINDOWS:
        starts = starts[::len(starts) // MAX_WINDOWS + 1]
    votes: dict = collections.defaultdict(list)             # dump offset - view offset -> view offsets
    for o in starts:
        homes = _homes(dump, view[o:o + WINDOW])
        if 0 < len(homes) <= MAX_HOMES:
            for h in homes:
                votes[h - o].append(o)
    out = []
    for delta, offs in votes.items():
        if len(offs) < MIN_VOTES:
            continue
        lo, hi = min(offs), max(offs) + WINDOW
        while lo > 0 and 0 <= lo - 1 + delta and view[lo - 1] == dump.data[lo - 1 + delta]:
            lo -= 1
        while hi < len(view) and hi + delta < len(dump.data) and view[hi] == dump.data[hi + delta]:
            hi += 1
        out.append(MapHit(layer, lo, dump.bus(lo + delta), hi - lo, len(offs), len(starts)))
    return out


def find_map(raw: bytes, dump: scan.Dump, layers: tuple = ("none", "swap8", "swap16")) -> list:
    """Every plausible home of the save in `dump`, best first. `raw` is the save as the game boots it; each layer is
    tried, plus the xor key its fill byte suggests."""
    specs = list(layers)
    guess = savekit.guess_view(raw)
    if guess.startswith("xor:") and guess not in specs:
        specs.append(guess)
    hits = []
    for spec in specs:
        hits += _hit(savekit.apply_layer(spec, raw), dump, spec)
    return sorted(hits, key=lambda h: -h.votes)


def best(hits: list):
    """The map to trust: the top hit, if no other home is nearly as good."""
    if not hits:
        return None
    if len(hits) > 1 and hits[1].votes * 2 > hits[0].votes:
        return None
    return hits[0]
