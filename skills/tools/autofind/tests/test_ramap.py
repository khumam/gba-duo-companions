from __future__ import annotations

import random
import unittest

import support  # noqa: F401
import ramap
import savekit
import scan


def noisy(n, seed=1):
    r = random.Random(seed)
    return bytes(r.randrange(256) for _ in range(n))


def dump_with(*placements, seed=5):
    """A fake RAM dump: sparse noise, plus (bus address, bytes) placed into it."""
    data = bytearray(scan.DUMP_SIZE)
    r = random.Random(seed)
    for _ in range(4000):
        data[r.randrange(len(data))] = r.randrange(256)
    for addr, blob in placements:
        off = scan.Dump.offset(addr)
        data[off:off + len(blob)] = blob
    return scan.Dump(bytes(data))


class FindMapTests(unittest.TestCase):
    def test_finds_where_the_save_sits_in_ewram(self):
        view = noisy(0x2000, 2)
        hits = ramap.find_map(view, dump_with((0x02001000, view)))
        self.assertEqual((hits[0].layer, hits[0].offset, hits[0].addr), ("none", 0, 0x02001000))
        self.assertAlmostEqual(hits[0].length, 0x2000, delta=0x40)

    def test_a_save_with_a_header_maps_from_the_payload(self):
        view = noisy(0x3000, 3)
        hits = ramap.find_map(view, dump_with((0x02002000, view[0x100:0x2100])))
        h = hits[0]
        self.assertEqual(h.addr - h.offset, 0x02002000 - 0x100)       # one delta, whatever the edges
        self.assertAlmostEqual(h.offset, 0x100, delta=0x40)
        self.assertAlmostEqual(h.length, 0x2000, delta=0x80)

    def test_names_the_layer_the_game_stores_it_in(self):
        view = noisy(0x400, 4) + bytes(0x600)               # real saves are mostly zero fill: that is what shows the key
        masked = savekit.apply_layer("xor:0x9F", view)
        hit = ramap.find_map(masked, dump_with((0x02000400, view)))[0]
        self.assertEqual((hit.layer, hit.offset, hit.addr), ("xor:0x9F", 0, 0x02000400))
        swapped = savekit.apply_layer("swap8", view)
        hit = ramap.find_map(swapped, dump_with((0x03000100, view)))[0]
        self.assertEqual((hit.layer, hit.addr), ("swap8", 0x03000100))

    def test_no_copy_no_map(self):
        self.assertEqual(ramap.find_map(noisy(0x1000, 6), dump_with()), [])

    def test_mostly_zero_save_gives_no_false_map(self):
        sparse = bytes(0x1000)[:0x100] + b"\x12\x34" + bytes(0xE00)
        self.assertEqual(ramap.find_map(sparse, dump_with()), [])

    def test_best_refuses_two_equally_good_homes(self):
        view = noisy(0x1000, 7)
        hits = ramap.find_map(view, dump_with((0x02000400, view), (0x02010000, view)))
        self.assertEqual(len(hits), 2)
        self.assertIsNone(ramap.best(hits))
        self.assertEqual(ramap.best(hits[:1]), hits[0])

    def test_address_and_offset_convert_both_ways(self):
        h = ramap.MapHit("none", 0x100, 0x02000000, 0x7C14, 50, 60)
        self.assertEqual(h.addr_of(0x2A9C), 0x0200299C)
        self.assertEqual(h.offset_of(0x0200299C), 0x2A9C)
        self.assertIsNone(h.offset_of(0x03000000))
        self.assertIsNone(h.addr_of(0x20))                            # before the mapped part
        self.assertIsNone(h.addr_of(0x100 + 0x7C14))                   # one past the end

    def test_yaml_snippet(self):
        h = ramap.MapHit("xor:0x9F", 0x100, 0x02000000, 0x7C14, 50, 60)
        self.assertEqual(h.yaml(), "save:\n  view: xor:0x9F\n  ram: {offset: 0x100, addr: 0x02000000, length: 0x7C14}")


if __name__ == "__main__":
    unittest.main()
