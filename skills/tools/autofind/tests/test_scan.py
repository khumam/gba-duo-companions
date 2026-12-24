from __future__ import annotations

import unittest

import support  # noqa: F401
import scan
from scan import EWRAM, IWRAM, Dump


def blank() -> bytearray:
    return bytearray(scan.IW_SIZE + scan.EW_SIZE)


def put(buf: bytearray, addr: int, value: int, width: int) -> None:
    off = addr - IWRAM if addr >= IWRAM else scan.IW_SIZE + addr - EWRAM
    buf[off:off + width] = value.to_bytes(width, "little")


class ScanTests(unittest.TestCase):
    def test_find_unaligned_u16(self):
        b = blank()
        put(b, EWRAM + 0x201, 777, 2)
        self.assertEqual(Dump(bytes(b)).find(777, 2), [EWRAM + 0x201])

    def test_find_does_not_cross_region_end(self):
        b = blank()
        b[scan.IW_SIZE - 1] = 0x34   # last IWRAM byte
        b[scan.IW_SIZE] = 0x12       # first EWRAM byte
        self.assertEqual(Dump(bytes(b)).find(0x1234, 2), [])

    def test_u32_low_half_is_not_a_phantom_u16(self):
        b = blank()
        put(b, EWRAM + 0x100, 0x1234, 4)
        d = Dump(bytes(b))
        self.assertEqual(d.find(0x1234, 4), [EWRAM + 0x100])
        self.assertEqual(d.find(0x1234, 2), [EWRAM + 0x100])

    def test_read_and_bounds(self):
        b = blank()
        put(b, IWRAM + 0x10, 0xBEEF, 2)
        d = Dump(bytes(b))
        self.assertEqual(d.read(IWRAM + 0x10, 2), 0xBEEF)
        self.assertEqual(d.read(IWRAM + 0x11, 1), 0xBE)
        with self.assertRaises(ValueError):
            d.read(IWRAM + scan.IW_SIZE - 1, 2)
        with self.assertRaises(ValueError):
            d.read(0x04000000, 1)

    def test_find_bytes(self):
        b = blank()
        b[0x40:0x44] = bytes.fromhex("cc053205")
        self.assertEqual(Dump(bytes(b)).find_bytes(bytes.fromhex("cc053205")), [IWRAM + 0x40])

    def test_dump_must_have_the_harness_size(self):
        with self.assertRaises(ValueError):
            Dump(b"\x00" * 10)

    def test_narrow_delta(self):
        a, b = blank(), blank()
        put(a, EWRAM + 0x10, 120, 2)
        put(a, EWRAM + 0x20, 120, 2)
        put(b, EWRAM + 0x10, 115, 2)
        put(b, EWRAM + 0x20, 99, 2)
        cands = scan.equal_cands(Dump(bytes(a)), 120, 2)
        self.assertEqual(sorted(cands), [EWRAM + 0x10, EWRAM + 0x20])
        out = scan.narrow(cands, Dump(bytes(b)), 2, "delta", delta=-5)
        self.assertEqual(out, {EWRAM + 0x10: 115})

    def test_narrow_same_changed_up_down_equal(self):
        a, b = blank(), blank()
        for off, (x, y) in {0x10: (5, 5), 0x20: (5, 9), 0x30: (5, 2)}.items():
            put(a, EWRAM + off, x, 2)
            put(b, EWRAM + off, y, 2)
        cands = {EWRAM + 0x10: 5, EWRAM + 0x20: 5, EWRAM + 0x30: 5}
        d = Dump(bytes(b))
        self.assertEqual(sorted(scan.narrow(cands, d, 2, "same")), [EWRAM + 0x10])
        self.assertEqual(sorted(scan.narrow(cands, d, 2, "changed")), [EWRAM + 0x20, EWRAM + 0x30])
        self.assertEqual(sorted(scan.narrow(cands, d, 2, "up")), [EWRAM + 0x20])
        self.assertEqual(sorted(scan.narrow(cands, d, 2, "down")), [EWRAM + 0x30])
        self.assertEqual(sorted(scan.narrow(cands, d, 2, "equal", value=9)), [EWRAM + 0x20])

    def test_volatile_masks_counter(self):
        a, b = blank(), blank()
        put(a, EWRAM + 0x110, 7, 2)
        put(b, EWRAM + 0x110, 8, 2)
        vol = scan.volatile(Dump(bytes(a)), Dump(bytes(b)))
        self.assertEqual(vol, {EWRAM + 0x110})
        cands = {EWRAM + 0x10F: 1, EWRAM + 0x110: 7, EWRAM + 0x200: 3}
        self.assertEqual(sorted(scan.drop_volatile(cands, 2, vol)), [EWRAM + 0x200])

    def test_equal_cands_cap(self):
        with self.assertRaises(scan.TooManyCandidates) as cm:
            scan.equal_cands(Dump(bytes(blank())), 0, 1)
        self.assertGreater(cm.exception.count, 5000)

    def test_group_near_keeps_clustered_only(self):
        by = {"hp": [EWRAM + 0x100, EWRAM + 0x5000], "mp": [EWRAM + 0x102], "lone": [EWRAM + 0x9000]}
        out = scan.group_near({"hp": by["hp"], "mp": by["mp"]}, window=0x100)
        self.assertEqual(out, {"hp": [EWRAM + 0x100], "mp": [EWRAM + 0x102]})
        out = scan.group_near({"hp": [EWRAM + 0x100], "far": [EWRAM + 0x9000]}, window=0x100)
        self.assertEqual(out, {"hp": [EWRAM + 0x100], "far": [EWRAM + 0x9000]})  # would empty both: unchanged


if __name__ == "__main__":
    unittest.main()
