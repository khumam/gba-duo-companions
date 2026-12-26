from __future__ import annotations

import random
import unittest

import support  # noqa: F401
import checksum
import savekit


def noisy(n, seed=1):
    r = random.Random(seed)
    return bytes(r.randrange(256) for _ in range(n))


def game_accepting(recipe, view, extra_cover=()):
    """A fake game: accepts a save iff its checksum field is right and everything outside the range is untouched."""
    def accepts(d):
        return savekit.check_checksum(d, recipe)
    return accepts


class DiscoverTests(unittest.TestCase):
    def test_finds_a_bn_style_checksum_end_to_end(self):
        r = {"type": "bytesum", "range": [0x100, 0x700], "at": 0x6F0, "size": 4, "add": 0x16}
        view = savekit.fix_checksum(noisy(0x1000, 11), r)
        log = []
        out = checksum.discover(view, game_accepting(r, view), step=0x100, log=log.append)
        self.assertEqual(out["spans"], [(0x100, 0x700)])
        self.assertIn(r, out["verified"])
        self.assertTrue(any("proven" in m for m in log))

    def test_checksum_after_the_data_crc32(self):
        import zlib
        d = bytearray(noisy(0x800, 12))
        d[0x400:0x404] = zlib.crc32(bytes(d[0x20:0x400])).to_bytes(4, "little")
        r = {"type": "crc32", "range": [0x20, 0x400], "at": 0x400}
        out = checksum.discover(bytes(d), game_accepting(r, bytes(d)), step=0x40)
        self.assertEqual(out["spans"], [(0x20, 0x404)])
        self.assertIn(r, out["verified"])

    def test_game_without_a_check_reports_no_ranges(self):
        out = checksum.discover(noisy(0x400, 13), lambda d: True, step=0x80)
        self.assertEqual((out["spans"], out["verified"]), ([], []))

    def test_unknown_algorithm_is_reported_not_invented(self):
        base = noisy(0x400, 14)
        out = checksum.discover(base, lambda d: d[0x10:0x200] == base[0x10:0x200], step=0x40)
        self.assertEqual(out["spans"], [(0x10, 0x200)])
        self.assertEqual(out["verified"], [])



class SampleTests(unittest.TestCase):
    R = {"type": "bytesum", "range": [0x100, 0x700], "at": 0x7F2, "size": 4, "add": 0x1234}

    def saves(self):
        return [savekit.fix_checksum(noisy(0x1000, seed), self.R) for seed in (21, 22, 23)]

    def test_one_save_cannot_tell_a_big_constant_from_luck(self):
        view = self.saves()[0]
        out = checksum.discover(view, game_accepting(self.R, view), step=0x100)
        self.assertEqual(out["spans"], [(0x100, 0x700)])        # the field at 0x7F2 sits between two probes
        self.assertEqual(out["verified"], [])

    def test_other_saves_of_the_game_find_it(self):
        view, *others = self.saves()
        log = []
        out = checksum.discover(view, game_accepting(self.R, view), step=0x100, samples=others, log=log.append)
        self.assertIn(self.R, out["verified"])
        self.assertTrue(any("sample" in m for m in log))

    def test_a_candidate_that_fails_on_another_save_is_dropped(self):
        small = dict(self.R, add=0x16)                           # a constant the single-save solver does find
        view, other = savekit.fix_checksum(noisy(0x1000, 24), small), noisy(0x1000, 99)   # `other` has no checksum
        out = checksum.discover(view, game_accepting(small, view), step=0x100, samples=[other])
        self.assertEqual(out["verified"], [])
        self.assertEqual(out["candidates"], [])


class OracleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        import os, shutil, tempfile
        from pathlib import Path
        import fixture_rom
        import scenario
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-oracle-")
        cls.map = fixture_rom.build_fixture(str(Path(cls.tmp) / "fx.gba"))
        Path(cls.tmp, "fx.sav").write_bytes(fixture_rom.make_save())
        Path(cls.tmp, "scenarios.yaml").write_text(
            "game: {rom: fx.gba, save: fx.sav}\nsave:\n  view: xor:0x5A\nboot:\n  steps: \"w60\"\n"
            "  ready: {addr: 0x03000010, type: u8, equals: 255, timeout: 600}\nfields:\n  - {name: hp, type: u16, known: 120}\n")
        cls.scn = scenario.load(os.path.join(cls.tmp, "scenarios.yaml"))
        cls.shutil = shutil

    @classmethod
    def tearDownClass(cls):
        cls.shutil.rmtree(cls.tmp, ignore_errors=True)

    def test_oracle_takes_the_original_and_refuses_a_bad_checksum(self):
        import fixture_rom
        o = checksum.Oracle(self.scn, self.binary)
        self.assertTrue(o.accepts(o.view))
        bad = savekit.apply_layer("xor:0x5A", fixture_rom.make_save(valid=False))
        self.assertFalse(o.accepts(bad))
        self.assertGreaterEqual(o.boots, 4)

    def test_view_is_the_decoded_file(self):
        import fixture_rom
        o = checksum.Oracle(self.scn, self.binary)
        self.assertEqual(o.view, savekit.apply_layer("xor:0x5A", fixture_rom.make_save()))

    def test_discover_finds_the_fixture_games_own_checksum_through_the_real_harness(self):
        import os
        import scenario
        from pathlib import Path
        # the fixture game sums the raw file, so its checksum lives in the plain view
        Path(self.tmp, "plain.yaml").write_text(Path(self.tmp, "scenarios.yaml").read_text().replace("  view: xor:0x5A\n", ""))
        o = checksum.Oracle(scenario.load(os.path.join(self.tmp, "plain.yaml")), self.binary)
        out = checksum.discover(o.view, o.accepts)
        self.assertEqual(out["spans"], [(0, 0x20)])
        self.assertIn({"type": "sum16", "range": [0, 0x1E], "at": 0x1E}, out["verified"])

    def test_the_boots_leave_nothing_in_the_temp_directory(self):
        # a search runs thousands of boots, each dumping the whole RAM: left behind they filled the disk (6 GB)
        import os, tempfile
        tmp = tempfile.mkdtemp(dir=self.tmp)
        before, tempfile.tempdir = tempfile.tempdir, tmp
        try:
            o = checksum.Oracle(self.scn, self.binary)
            self.assertTrue(o.accepts(o.view))
        finally:
            tempfile.tempdir = before
        self.assertEqual(os.listdir(tmp), [])

if __name__ == "__main__":
    unittest.main()
