"""Value search over harness RAM dumps: IWRAM (0x03000000, 32 KiB) then EWRAM (0x02000000, 256 KiB)."""
from __future__ import annotations

IWRAM, EWRAM = 0x03000000, 0x02000000
IW_SIZE, EW_SIZE = 0x8000, 0x40000
DUMP_SIZE = IW_SIZE + EW_SIZE
RULES = ("changed", "same", "up", "down", "equal", "delta")


class TooManyCandidates(Exception):
    def __init__(self, count: int):
        super().__init__(f"{count} candidates")
        self.count = count


class Dump:
    def __init__(self, data: bytes):
        if len(data) != DUMP_SIZE:
            raise ValueError(f"dump is {len(data)} bytes, expected {DUMP_SIZE:#x} (IWRAM + EWRAM)")
        self.data = bytes(data)

    @classmethod
    def load(cls, path: str) -> "Dump":
        with open(path, "rb") as f:
            return cls(f.read())

    @staticmethod
    def offset(addr: int) -> int:
        if IWRAM <= addr < IWRAM + IW_SIZE:
            return addr - IWRAM
        if EWRAM <= addr < EWRAM + EW_SIZE:
            return IW_SIZE + addr - EWRAM
        raise ValueError(f"{addr:#x} is not in IWRAM/EWRAM")

    @staticmethod
    def bus(offset: int) -> int:
        return IWRAM + offset if offset < IW_SIZE else EWRAM + offset - IW_SIZE

    @staticmethod
    def _region_end(off: int) -> int:
        return IW_SIZE if off < IW_SIZE else DUMP_SIZE

    def read(self, addr: int, width: int) -> int:
        off = self.offset(addr)
        if off + width > self._region_end(off):
            raise ValueError(f"{addr:#x}+{width} leaves its memory region")
        return int.from_bytes(self.data[off:off + width], "little")

    def find_bytes(self, pattern: bytes) -> list:
        out = []
        for lo, hi in ((IW_SIZE, DUMP_SIZE), (0, IW_SIZE)):  # EWRAM (0x02..) sorts before IWRAM (0x03..)
            i = self.data.find(pattern, lo, hi)
            while i >= 0:
                out.append(self.bus(i))
                i = self.data.find(pattern, i + 1, hi)
        return out

    def find(self, value: int, width: int) -> list:
        if value < 0 or value >= 1 << (8 * width):
            return []
        return self.find_bytes(value.to_bytes(width, "little"))


def equal_cands(d: Dump, value: int, width: int, cap: int = 5000) -> dict:
    addrs = d.find(value, width)
    if len(addrs) > cap:
        raise TooManyCandidates(len(addrs))
    return {a: value for a in addrs}


def narrow(c: dict, d: Dump, width: int, rule: str, value: int | None = None, delta: int | None = None) -> dict:
    if rule not in RULES:
        raise ValueError(f"unknown rule {rule!r}")
    out = {}
    for addr, old in c.items():
        try:
            v = d.read(addr, width)
        except ValueError:
            continue
        ok = {"changed": v != old, "same": v == old, "up": v > old, "down": v < old,
              "equal": v == value, "delta": delta is not None and v - old == delta}[rule]
        if ok:
            out[addr] = v
    return out


def volatile(a: Dump, b: Dump) -> set:
    return {Dump.bus(i) for i, (x, y) in enumerate(zip(a.data, b.data)) if x != y}


def drop_volatile(c: dict, width: int, vol: set) -> dict:
    return {a: v for a, v in c.items() if not any(a + k in vol for k in range(width))}


def group_near(by_field: dict, window: int = 0x100) -> dict:
    out = {}
    for name, addrs in by_field.items():
        others = [x for n, xs in by_field.items() if n != name for x in xs]
        kept = [a for a in addrs if any(abs(a - o) <= window for o in others)]
        out[name] = kept if kept else list(addrs)
    return out
