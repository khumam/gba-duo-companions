from __future__ import annotations

import unittest
import zlib

import support  # noqa: F401
import savekit


class SaveKitTests(unittest.TestCase):
    def test_swap8_is_involution_and_partial_tail(self):
        data = bytes(range(21))
        once = savekit.swap8(data)
        self.assertEqual(once[:8], bytes(range(7, -1, -1)))
        self.assertEqual(once[16:], data[16:])
        self.assertEqual(savekit.swap8(once), data)

    def test_swap16_swaps_byte_pairs(self):
        self.assertEqual(savekit.swap16(b"\x01\x02\x03\x04\x05"), b"\x02\x01\x04\x03\x05")

    def test_find_value_unaligned(self):
        data = bytearray(64)
        data[5:7] = (777).to_bytes(2, "little")
        self.assertEqual(savekit.find_value(bytes(data), 777, 2), [5])
        self.assertEqual(savekit.find_value(bytes(data), 70000, 2), [])

    def test_diff_merges_close_changes(self):
        a = bytearray(64)
        b = bytearray(64)
        b[10] = 1
        b[12] = 1      # within 4 bytes of the first change: one block
        b[40] = 9
        self.assertEqual(savekit.diff(bytes(a), bytes(b)), [(10, 3), (40, 1)])
        with self.assertRaises(ValueError):
            savekit.diff(b"ab", b"abc")

    def test_patch_width_and_bounds(self):
        data = bytes(16)
        out = savekit.patch(data, 4, 0x1234, 2)
        self.assertEqual(out[4:6], b"\x34\x12")
        self.assertEqual(data, bytes(16))  # input untouched
        with self.assertRaises(ValueError):
            savekit.patch(data, 15, 1, 2)
        with self.assertRaises(ValueError):
            savekit.patch(data, 0, 256, 1)

    def test_markers_unique(self):
        out = savekit.markers(bytes(0x8000), 0, 0x8000)
        words = [int.from_bytes(out[i:i + 2], "little") for i in range(0, 0x8000, 2)]
        self.assertEqual(len(set(words)), len(words))
        self.assertEqual(words[3], savekit.tag(3))
        part = savekit.markers(bytes(64), 16, 32)
        self.assertEqual(part[:16], bytes(16))
        self.assertEqual(part[32:], bytes(32))
        with self.assertRaises(ValueError):
            savekit.markers(bytes(64), 1, 32)

    def test_sentinel_capacity_and_ranges(self):
        self.assertEqual(savekit.sentinel(0, 1), 0x21)
        self.assertEqual(savekit.sentinel(0xDD, 1), 0xFE)
        with self.assertRaises(ValueError):
            savekit.sentinel(0xDE, 1)
        self.assertEqual(savekit.sentinel(5, 2), 0xC005)
        self.assertEqual(savekit.sentinel(5, 4), 0xC0DE0005)

    def test_fix_checksum_roundtrip_sum16_and_crc32(self):
        data = bytearray(64)
        sum16 = {"type": "sum16", "range": [0, 0x1E], "at": 0x1E}
        out = savekit.fix_checksum(bytes(data), sum16)
        self.assertTrue(savekit.check_checksum(out, sum16))
        patched = savekit.patch(out, 4, 120, 2)
        self.assertFalse(savekit.check_checksum(patched, sum16))
        fixed = savekit.fix_checksum(patched, sum16)
        self.assertTrue(savekit.check_checksum(fixed, sum16))
        self.assertEqual(int.from_bytes(fixed[0x1E:0x20], "little"), 120)
        crc = {"type": "crc32", "range": [0, 32], "at": 32}
        out = savekit.fix_checksum(bytes(data), crc)
        self.assertEqual(int.from_bytes(out[32:36], "little"), zlib.crc32(bytes(32)))
        self.assertTrue(savekit.check_checksum(out, crc))
        s32 = {"type": "sum32", "range": [0, 8], "at": 8}
        out = savekit.fix_checksum(savekit.patch(bytes(16), 0, 5, 4), s32)
        self.assertEqual(int.from_bytes(out[8:12], "little"), 5)

    def test_checksum_recipe_errors(self):
        with self.assertRaises(ValueError):
            savekit.fix_checksum(bytes(64), {"type": "sum16", "range": [0, 7], "at": 8})   # odd length
        with self.assertRaises(ValueError):
            savekit.fix_checksum(bytes(64), {"type": "sum16", "range": [0, 8], "at": 4})   # at inside range
        with self.assertRaises(ValueError):
            savekit.fix_checksum(bytes(8), {"type": "sum16", "range": [0, 8], "at": 8})    # at past the end

    def test_inspect_kinds_by_size(self):
        for size, kind in ((512, "eeprom512"), (8192, "eeprom8k"), (32768, "sram32k"), (65536, "flash64k"),
                           (131072, "flash128k"), (1000, "unknown")):
            self.assertEqual(savekit.inspect(bytes(size))["kind"], kind)

    def test_inspect_finds_name_and_swap(self):
        data = bytearray(256)
        data[0x28:0x2E] = b"Django"
        info = savekit.inspect(bytes(data))
        self.assertIn((0x28, "Django"), info["strings"])
        self.assertFalse(info["swap_guess"])
        swapped = savekit.inspect(savekit.swap8(bytes(data)))
        self.assertTrue(swapped["swap_guess"])

    def test_inputs_not_mutated(self):
        data = bytes(range(32))
        keep = bytes(data)
        savekit.swap8(data)
        savekit.swap16(data)
        savekit.patch(data, 0, 1, 1)
        savekit.markers(data, 0, 8)
        savekit.fix_checksum(data, {"type": "sum16", "range": [0, 8], "at": 8})
        self.assertEqual(data, keep)


if __name__ == "__main__":
    unittest.main()
