"""Tools for GBA .sav files: inspect, find, diff, patch, sentinels, markers, byte-swap, checksums.

Every function takes bytes and returns new bytes (or plain data); nothing writes to disk.
"""
from __future__ import annotations

import collections
import re
import zlib

KINDS = {512: "eeprom512", 8192: "eeprom8k", 32768: "sram32k", 65536: "flash64k", 131072: "flash128k"}
_ASCII = re.compile(rb"[\x20-\x7e]{4,}")
_WORDY = re.compile(r"^(?:[A-Z][a-z]+[ A-Za-z0-9]*|[A-Z0-9 ]+)$")  # looks like a name or label, not a reversed one


def _swap(data: bytes, n: int) -> bytes:
    out = bytearray(data)
    for i in range(0, len(data) - n + 1, n):
        out[i:i + n] = data[i:i + n][::-1]
    return bytes(out)


def swap8(data: bytes) -> bytes:
    """Reverse every 8-byte block (Legacy of Goku 1 saves); a trailing partial block is left alone."""
    return _swap(data, 8)


def swap16(data: bytes) -> bytes:
    """Swap the two bytes of every u16; a trailing odd byte is left alone."""
    return _swap(data, 2)


def _layer_steps(spec: str) -> list:
    """Parse "none", "swap8", "swap16", "xor:0x9F" and "+"-joined chains of them into [(name, arg)]."""
    if not isinstance(spec, str) or not spec:
        raise ValueError("empty save layer")
    steps = []
    for part in spec.split("+"):
        part = part.strip()
        if part in ("none", "swap8", "swap16"):
            steps.append((part, 0))
        elif part.startswith("xor:"):
            try:
                key = int(part[4:], 0)
            except ValueError:
                raise ValueError(f"bad xor key in {part!r}") from None
            if not 0 <= key <= 255:
                raise ValueError(f"xor key must be 0..255 (got {part!r})")
            steps.append(("xor", key))
        else:
            raise ValueError(f"unknown save layer {part!r} (none | swap8 | swap16 | xor:0xNN, joined with +)")
    return steps


def valid_layer(spec) -> bool:
    try:
        _layer_steps(spec)
    except ValueError:
        return False
    return True


def apply_layer(spec: str, data: bytes, inverse: bool = False) -> bytes:
    """Convert a save between the file on disk and the view its values are searched in. `inverse` goes back.
    Each step is its own inverse, so the inverse just runs the chain in reverse order."""
    steps = _layer_steps(spec)
    for name, arg in (reversed(steps) if inverse else steps):
        if name == "swap8":
            data = swap8(data)
        elif name == "swap16":
            data = swap16(data)
        elif name == "xor":
            data = bytes(b ^ arg for b in data)
    return data


def _strings(data: bytes) -> list:
    return [(m.start(), m.group().decode("ascii")) for m in _ASCII.finditer(data)]


def _wordy_score(data: bytes) -> int:
    return sum(len(t) for _, t in _strings(data) if _WORDY.match(t))


def guess_view(data: bytes) -> str:
    """Best guess of the layer that turns the file into readable values: "none", "swap8" or "xor:0xNN"."""
    if not data:
        return "none"
    counts = collections.Counter(data)
    key, count = counts.most_common(1)[0]
    plain = _wordy_score(data)
    if key == 0 and len(counts) > 1:
        # zero padding (a 64 KiB flash image around a 32 KiB save) hides the mask: look at the commonest other byte
        key, count = counts.most_common(2)[1]
        if count * 2 < len(data) - counts[0]:
            key = 0
    if key != 0 and count * 4 >= len(data):
        decoded = bytes(b ^ key for b in data)
        # a dominant non-zero fill byte is a masked zero fill; 0xFF is also plain erased flash, so it needs text proof
        if key != 0xFF or _wordy_score(decoded) > plain:
            return f"xor:0x{key:02X}"
    if _wordy_score(swap8(data)) > plain:
        return "swap8"
    return "none"


def read_view(raw: bytes, spec: str) -> bytes:
    """A save file in the view layout. When the layout starts with an xor layer the key is read from this very
    file: some games draw a new key every time they save, so a file the game wrote has its own."""
    parts = spec.split("+")
    if parts[0].startswith("xor:"):
        guess = guess_view(raw)
        if guess.startswith("xor:"):
            parts[0] = guess
    return apply_layer("+".join(parts), raw)


def inspect(data: bytes) -> dict:
    guess = guess_view(data)
    return {"size": len(data), "kind": KINDS.get(len(data), "unknown"), "swap_guess": guess == "swap8",
            "view_guess": guess, "strings": _strings(data)}


def find_value(data: bytes, value: int, width: int) -> list:
    if value < 0 or value >= 1 << (8 * width):
        return []
    pat = value.to_bytes(width, "little")
    out, i = [], data.find(pat)
    while i >= 0:
        out.append(i)
        i = data.find(pat, i + 1)
    return out


def diff(a: bytes, b: bytes) -> list:
    """(start, length) of changed blocks; changes at most 4 bytes apart are merged."""
    if len(a) != len(b):
        raise ValueError(f"sizes differ: {len(a)} vs {len(b)}")
    blocks = []
    for i, (x, y) in enumerate(zip(a, b)):
        if x == y:
            continue
        if blocks and i - blocks[-1][1] <= 4:
            blocks[-1][1] = i
        else:
            blocks.append([i, i])
    return [(s, e - s + 1) for s, e in blocks]


def patch(data: bytes, offset: int, value: int, width: int) -> bytes:
    if offset < 0 or offset + width > len(data):
        raise ValueError(f"offset {offset:#x} + {width} is outside the {len(data)}-byte save")
    if value < 0 or value >= 1 << (8 * width):
        raise ValueError(f"{value} does not fit in {width} byte(s)")
    out = bytearray(data)
    out[offset:offset + width] = value.to_bytes(width, "little")
    return bytes(out)


def tag(index: int) -> int:
    """A u16 that is unique for each index mod 65536 (0x9E37 is odd, so the map is a bijection)."""
    return (index * 0x9E37 + 1) & 0xFFFF


def markers(data: bytes, lo: int, hi: int) -> bytes:
    if lo % 2 or hi % 2 or lo < 0 or hi > len(data) or lo > hi:
        raise ValueError("markers need an even, in-range [lo, hi)")
    out = bytearray(data)
    for off in range(lo, hi, 2):
        out[off:off + 2] = tag(off // 2).to_bytes(2, "little")
    return bytes(out)


def sentinel(i: int, width: int) -> int:
    """A distinctive value for candidate number i (u8 has room for only 222 of them)."""
    if width == 1:
        if i >= 0xDE:
            raise ValueError("a u8 sentinel has room for 222 candidates; split into batches")
        return 0x21 + i
    if width == 2:
        if i >= 0x4000:
            raise ValueError("too many u16 sentinels")
        return 0xC000 | i
    if width == 4:
        return 0xC0DE0000 | (i & 0xFFFF)
    raise ValueError(f"bad width {width}")


def _bytesum(data: bytes, r: dict) -> tuple:
    """BN-style: sum of every byte of the range (the checksum field itself left out) + a constant, in a u16 / u32."""
    lo, hi = r["range"]
    at, size = r["at"], r.get("size", 4)
    if size not in (2, 4):
        raise ValueError("bytesum size must be 2 or 4")
    if lo < 0 or hi > len(data) or lo > hi:
        raise ValueError("checksum range is outside the save")
    if at < 0 or at + size > len(data):
        raise ValueError("checksum location is outside the save")
    total = sum(data[lo:hi])
    if lo < at + size and at < hi:
        total -= sum(data[max(lo, at):min(hi, at + size)])
    return at, size, (total + r.get("add", 0)) & ((1 << (8 * size)) - 1)


def _recipe(data: bytes, r: dict):
    lo, hi = r["range"]
    at = r["at"]
    size = 4 if r["type"] in ("sum32", "crc32") else 2
    word = 4 if r["type"] == "sum32" else 2
    if r["type"] not in ("sum16", "sum32", "crc32"):
        raise ValueError(f"unknown checksum type {r['type']!r}")
    if lo < 0 or hi > len(data) or lo > hi:
        raise ValueError("checksum range is outside the save")
    if r["type"] != "crc32" and (hi - lo) % word:
        raise ValueError(f"{r['type']} range length must be a multiple of {word}")
    if at < 0 or at + size > len(data):
        raise ValueError("checksum location is outside the save")
    if lo < at + size and at < hi:
        raise ValueError("checksum location lies inside its own range")
    return lo, hi, at, size, word


def _compute(data: bytes, r: dict) -> int:
    if r.get("type") == "bytesum":
        return _bytesum(data, r)[2]
    lo, hi, _, size, word = _recipe(data, r)
    if r["type"] == "crc32":
        return zlib.crc32(data[lo:hi]) & 0xFFFFFFFF
    total = sum(int.from_bytes(data[i:i + word], "little") for i in range(lo, hi, word))
    return total & ((1 << (8 * size)) - 1)


def _field(data: bytes, r: dict) -> tuple:
    if r.get("type") == "bytesum":
        at, size, _ = _bytesum(data, r)
        return at, size
    _, _, at, size, _ = _recipe(data, r)
    return at, size


def fix_checksum(data: bytes, recipe: dict) -> bytes:
    at, size = _field(data, recipe)
    out = bytearray(data)
    out[at:at + size] = _compute(data, recipe).to_bytes(size, "little")
    return bytes(out)


def check_checksum(data: bytes, recipe: dict) -> bool:
    at, size = _field(data, recipe)
    return int.from_bytes(data[at:at + size], "little") == _compute(data, recipe)


def solve_checksum(data: bytes, lo: int, hi: int) -> list:
    """Every recipe that makes a stored value in `data` equal a checksum of data[lo:hi]: bytesum (u32 + constant
    0..0xFF, u16 exact), sum16, sum32 and crc32. Candidates only: prove each one against the game."""
    found = []
    n = len(data)
    total = sum(data[lo:hi])
    for size in (4, 2):
        for at in range(0, n - size + 1, 2):
            stored = int.from_bytes(data[at:at + size], "little")
            inside = lo < at + size and at < hi
            t = total - (sum(data[max(lo, at):min(hi, at + size)]) if inside else 0)
            add = (stored - t) & ((1 << (8 * size)) - 1)
            if add <= (0xFF if size == 4 else 0):
                found.append({"type": "bytesum", "range": [lo, hi], "at": at, "size": size, "add": add})
    word_sums = {}
    for kind, word in (("sum16", 2), ("sum32", 4)):
        if (hi - lo) % word == 0:
            word_sums[kind] = (sum(int.from_bytes(data[i:i + word], "little") for i in range(lo, hi, word))
                               & ((1 << (8 * word)) - 1), word)
    crc = zlib.crc32(data[lo:hi]) & 0xFFFFFFFF
    for at in range(0, n - 1, 2):
        if lo < at + 4 and at < hi:
            continue
        for kind, (value, size) in word_sums.items():
            if at + size <= n and int.from_bytes(data[at:at + size], "little") == value:
                found.append({"type": kind, "range": [lo, hi], "at": at})
        if at + 4 <= n and int.from_bytes(data[at:at + 4], "little") == crc:
            found.append({"type": "crc32", "range": [lo, hi], "at": at})
    return found


def holds_in_all(recipe: dict, views: list) -> bool:
    """Is the recipe right in every one of these saves (each already in the layout the recipe is written for)?"""
    try:
        return all(check_checksum(v, recipe) for v in views)
    except ValueError:
        return False


def solve_samples(views: list, ranges: list, limit: int = 40) -> list:
    """bytesum recipes (any constant, u16 / u32 field anywhere) that fit EVERY one of several valid saves of the
    same game. One save cannot tell a constant from luck; two or more can. Candidates only: prove each against
    the game. `views` all have the same length; `ranges` are the (lo, hi) spans to try."""
    if len(views) < 2:
        return []
    n = len(views[0])
    if any(len(v) != n for v in views):
        raise ValueError("all samples must be the same size")
    prefix = []
    for v in views:
        acc, run = [0], 0
        for c in v:
            run += c
            acc.append(run)
        prefix.append(acc)
    found = []
    for lo, hi in ranges:
        if not 0 <= lo < hi <= n:
            continue
        for size in (4, 2) if len(views) >= 3 else (4,):       # two saves cannot rule out a u16 by luck
            mod = 1 << (8 * size)
            for at in range(0, n - size + 1):
                inside = lo < at + size and at < hi
                totals = [pf[hi] - pf[lo] - ((pf[min(hi, at + size)] - pf[max(lo, at)]) if inside else 0)
                          for pf in prefix]
                if len(set(t % mod for t in totals)) < 2:
                    continue                    # the saves agree on the sum: nothing to tell a constant from luck
                adds = {(int.from_bytes(v[at:at + size], "little") - t) % mod for v, t in zip(views, totals)}
                if len(adds) == 1:
                    found.append({"type": "bytesum", "range": [lo, hi], "at": at, "size": size, "add": adds.pop()})
                    if len(found) >= limit:
                        return found
    return found


def find_covered(data: bytes, accepts, step: int = 0x100) -> list:
    """Which byte ranges of the save does the game's integrity check cover? `accepts(save_bytes) -> bool` boots
    the game on a save and says whether it was taken. Flips one bit every `step` bytes (rejected = covered), then
    bisects each edge down to the byte. Returns [(lo, hi), ...]; raises ValueError if `data` itself is rejected."""
    if not accepts(data):
        raise ValueError("the unmodified save is not accepted by the game")
    n = len(data)
    cache: dict = {}

    def covered(off: int) -> bool:
        if off not in cache:
            mod = bytearray(data)
            mod[off] ^= 0x01
            cache[off] = not accepts(bytes(mod))
        return cache[off]

    probes = list(range(0, n, step))
    if probes[-1] != n - 1:
        probes.append(n - 1)
    spans, start = [], None
    prev = None
    for off in probes:
        state = covered(off)
        if prev is None:
            if state:
                start = 0
        elif state != covered(prev):
            lo, hi = prev, off          # the first byte with the new state is in (prev, off]
            while hi - lo > 1:
                mid = (lo + hi) // 2
                if covered(mid) == state:
                    hi = mid
                else:
                    lo = mid
            if state:
                start = hi
            else:
                spans.append((start, hi))
                start = None
        prev = off
    if start is not None:
        spans.append((start, n))
    return spans
