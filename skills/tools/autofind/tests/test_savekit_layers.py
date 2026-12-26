from __future__ import annotations

import random
import unittest
import zlib

import support  # noqa: F401
import savekit


def noisy(n: int, seed: int = 1) -> bytes:
    rnd = random.Random(seed)
    return bytes(rnd.randrange(256) for _ in range(n))


class LayerTests(unittest.TestCase):
    def test_layers_roundtrip_and_compose(self):
        data = noisy(64)
        for spec in ("none", "swap8", "swap16", "xor:0x9F", "xor:0x9f+swap8", "swap16+xor:5"):
            self.assertEqual(savekit.apply_layer(spec, savekit.apply_layer(spec, data)), data, spec)
        self.assertEqual(savekit.apply_layer("xor:0x9F", b"\x9f\x00\xff"), b"\x00\x9f\x60")
        self.assertEqual(savekit.apply_layer("xor:1+swap8", bytes(range(8))), bytes([7 ^ 1, 6 ^ 1, 5 ^ 1, 4 ^ 1, 3 ^ 1, 2 ^ 1, 1 ^ 1, 0 ^ 1]))

    def test_bad_layer_specs(self):
        for bad in ("xor", "xor:", "xor:0x100", "xor:zz", "rot13", "swap8+", ""):
            self.assertFalse(savekit.valid_layer(bad), bad)
            with self.assertRaises(ValueError):
                savekit.apply_layer(bad, b"abc")
        self.assertTrue(savekit.valid_layer("xor:0x9F"))

    def test_inspect_guesses_xor_key_from_the_fill_byte(self):
        plain = bytearray(0x400)
        plain[0x40:0x4B] = b"Lan Hikari\x00"
        raw = savekit.apply_layer("xor:0x9F", bytes(plain))
        info = savekit.inspect(raw)
        self.assertEqual(info["view_guess"], "xor:0x9F")
        self.assertFalse(info["swap_guess"])            # xor data must not be mistaken for a byte swap
        self.assertEqual(savekit.inspect(bytes(plain))["view_guess"], "none")
        self.assertEqual(savekit.inspect(noisy(0x400))["view_guess"], "none")

    def test_inspect_still_guesses_swap8(self):
        plain = bytearray(0x400)
        plain[0x40:0x4B] = b"Lan Hikari\x00"
        self.assertEqual(savekit.inspect(savekit.swap8(bytes(plain)))["view_guess"], "swap8")


class BytesumTests(unittest.TestCase):
    def test_bytesum_excludes_its_own_field_and_adds_a_constant(self):
        data = bytearray(noisy(0x200))
        r = {"type": "bytesum", "range": [0, 0x100], "at": 0x10, "size": 4, "add": 0x16}
        out = savekit.fix_checksum(bytes(data), r)
        expect = (sum(data[0:0x10]) + sum(data[0x14:0x100]) + 0x16) & 0xFFFFFFFF
        self.assertEqual(int.from_bytes(out[0x10:0x14], "little"), expect)
        self.assertTrue(savekit.check_checksum(out, r))
        self.assertFalse(savekit.check_checksum(savekit.patch(out, 0x80, out[0x80] ^ 1, 1), r))
        self.assertEqual(out[0x14:], bytes(data[0x14:]))     # nothing else touched

    def test_bytesum_field_outside_range(self):
        r = {"type": "bytesum", "range": [0, 0x40], "at": 0x40, "size": 2}
        d = noisy(0x80)
        self.assertTrue(savekit.check_checksum(savekit.fix_checksum(d, r), r))


class SolveTests(unittest.TestCase):
    def test_solve_finds_bytesum_with_constant(self):
        r = {"type": "bytesum", "range": [0, 0x300], "at": 0x2F0, "size": 4, "add": 0x22}
        data = savekit.fix_checksum(noisy(0x400, 3), r)
        found = savekit.solve_checksum(data, 0, 0x300)
        self.assertIn(r, found)

    def test_solve_finds_crc32_and_sum16_after_the_range(self):
        d = bytearray(noisy(0x200, 4))
        d[0x100:0x104] = zlib.crc32(bytes(d[0:0x100])).to_bytes(4, "little")
        self.assertIn({"type": "crc32", "range": [0, 0x100], "at": 0x100}, savekit.solve_checksum(bytes(d), 0, 0x100))
        e = bytearray(noisy(0x200, 5))
        e[0x1FE:0x200] = (sum(int.from_bytes(e[i:i + 2], "little") for i in range(0, 0x100, 2)) & 0xFFFF).to_bytes(2, "little")
        self.assertIn({"type": "sum16", "range": [0, 0x100], "at": 0x1FE}, savekit.solve_checksum(bytes(e), 0, 0x100))

    def test_solve_returns_nothing_for_random_data(self):
        self.assertEqual(savekit.solve_checksum(noisy(0x400, 9), 0, 0x300), [])


class RangeTests(unittest.TestCase):
    def test_xor_guess_survives_a_zero_padded_second_half(self):
        # a 64 KiB flash image whose 32 KiB save sits in the first half: zeros are the commonest byte, the mask is next
        save = bytearray(noisy(0x8000, 7))
        for i in range(0x1000, 0x6000):
            save[i] = 0
        file = bytes(b ^ 0x16 for b in save) + bytes(0x8000)
        self.assertEqual(savekit.guess_view(file), "xor:0x16")
        plain = noisy(0x8000, 8) + bytes(0x8000)
        self.assertEqual(savekit.guess_view(plain), "none")

    def test_samples_find_a_field_and_constant_that_one_save_cannot(self):
        r = {"type": "bytesum", "range": [0x10, 0x100], "at": 0x200, "size": 4, "add": 0x1234}
        views = [savekit.fix_checksum(noisy(0x300, seed), r) for seed in (31, 32)]
        self.assertIn(r, savekit.solve_samples(views, [(0x10, 0x100)]))
        self.assertEqual(savekit.solve_samples(views[:1], [(0x10, 0x100)]), [])      # luck and constant look alike

    def test_samples_of_unrelated_data_find_nothing(self):
        views = [noisy(0x300, 41), noisy(0x300, 42), noisy(0x300, 43)]
        self.assertEqual(savekit.solve_samples(views, [(0x10, 0x100)]), [])

    def test_samples_must_be_the_same_size(self):
        with self.assertRaises(ValueError):
            savekit.solve_samples([noisy(0x300, 1), noisy(0x200, 2)], [(0x10, 0x100)])

    def test_holds_in_all_checks_every_view(self):
        r = {"type": "sum16", "range": [0, 0x10], "at": 0x10}
        good = savekit.fix_checksum(noisy(0x20, 5), r)
        self.assertTrue(savekit.holds_in_all(r, [good, good]))
        self.assertFalse(savekit.holds_in_all(r, [good, noisy(0x20, 6)]))

    def test_covered_range_found_to_the_byte(self):
        base = noisy(0x1000, 7)
        lo, hi = 0x3F3, 0x6A1

        def accepts(d: bytes) -> bool:
            return d[lo:hi] == base[lo:hi]

        self.assertEqual(savekit.find_covered(base, accepts, step=0x100), [(lo, hi)])

    def test_two_regions_and_a_baseline_that_is_not_accepted(self):
        base = noisy(0x800, 8)
        spans = [(0x10, 0x90), (0x500, 0x7F0)]
        ok = lambda d: all(d[a:b] == base[a:b] for a, b in spans)  # noqa: E731
        self.assertEqual(savekit.find_covered(base, ok, step=0x40), spans)
        with self.assertRaises(ValueError):
            savekit.find_covered(base, lambda d: False, step=0x40)

    def test_nothing_covered_means_no_checksum(self):
        self.assertEqual(savekit.find_covered(noisy(0x400), lambda d: True, step=0x80), [])


if __name__ == "__main__":
    unittest.main()
