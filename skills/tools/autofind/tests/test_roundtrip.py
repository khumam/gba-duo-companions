"""The in-game Save round trip: write into RAM, let the game save, read what it wrote."""
from __future__ import annotations

import os
import shutil
import tempfile
import unittest
from pathlib import Path

import support
import fixture_rom
import harnessio
import pipeline
import savekit
import scenario


class FixtureSavesTests(unittest.TestCase):
    def test_the_fixture_game_saves_on_b(self):
        binary = support.harness_binary()
        tmp = tempfile.mkdtemp(prefix="autofind-rt-")
        self.addCleanup(shutil.rmtree, tmp, ignore_errors=True)
        fixture_rom.build_fixture(str(Path(tmp, "fx.gba")))
        Path(tmp, "fx.sav").write_bytes(fixture_rom.make_save())
        h = harnessio.Harness(binary, str(Path(tmp, "fx.gba")), str(Path(tmp, "fx.sav")), str(Path(tmp, "w")))
        h.start()
        self.addCleanup(h.close)
        h.steps("w60")
        h.write(0x02000100, 0x09, 1)
        h.write(0x02000101, 0x03, 1)          # hp = 0x0309
        h.steps("b w30 w30")
        saved = Path(tmp, "w", "game.sav").read_bytes()
        self.assertEqual(saved[4:6], bytes([0x09, 0x03]))
        self.assertEqual(saved[0x10:0x14], (1234).to_bytes(4, "little"))
        self.assertTrue(savekit.check_checksum(saved, {"type": "sum16", "range": [0, 0x1E], "at": 0x1E}))


HEAD = """\
game: {rom: fx.gba, save: fx.sav}
boot:
  steps: "w60"
  ready: {addr: 0x03000010, type: u8, equals: 255, timeout: 600}
states:
  menu: {from: boot, hold: 0x4}
"""
SAVE_B = 'save: {menu: {steps: "b w30 w30"}}\n'


class FindRamMapTests(unittest.TestCase):
    def session(self, view, raw, dump, ram="auto"):
        import types
        tmp = tempfile.mkdtemp(prefix="autofind-map-")
        self.addCleanup(shutil.rmtree, tmp, ignore_errors=True)
        path = os.path.join(tmp, "prepared.sav")
        Path(path).write_bytes(raw)
        save = scenario.SaveSpec(view=view, ram=ram)
        return types.SimpleNamespace(scn=types.SimpleNamespace(save=save), boot_dump=dump, prepared_save=path,
                                     ram_map=None, ram_note=None)

    def test_two_equal_copies_are_listed_so_the_user_can_pick(self):
        from test_ramap import dump_with, noisy
        raw = noisy(0x1000, 9)
        s = self.session("none", raw, dump_with((0x02000400, raw), (0x02010000, raw)))
        pipeline.find_ram_map(s)
        self.assertIsNone(s.ram_map)
        self.assertIn("0x02000400", s.ram_note)
        self.assertIn("0x02010000", s.ram_note)

    def test_a_copy_in_another_layout_says_which_view_to_set(self):
        from test_ramap import dump_with, noisy
        view = noisy(0x400, 10) + bytes(0xC00)
        s = self.session("none", savekit.apply_layer("swap8", view), dump_with((0x02000400, view)))
        pipeline.find_ram_map(s)
        self.assertIsNone(s.ram_map)
        self.assertIn("set save.view to swap8", s.ram_note)

    def test_the_right_view_gives_the_map(self):
        from test_ramap import dump_with, noisy
        view = noisy(0x400, 10) + bytes(0xC00)
        s = self.session("swap8", savekit.apply_layer("swap8", view), dump_with((0x02000400, view)))
        pipeline.find_ram_map(s)
        self.assertEqual((s.ram_map.offset, s.ram_map.addr), (0, 0x02000400))


class RoundTripTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-rt-")
        cls.map = fixture_rom.build_fixture(str(Path(cls.tmp) / "fx.gba"))
        Path(cls.tmp, "fx.sav").write_bytes(fixture_rom.make_save())

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def pack(self, fields_text, extra=SAVE_B):
        pack = tempfile.mkdtemp(dir=self.tmp)
        for n in ("fx.gba", "fx.sav"):
            shutil.copyfile(Path(self.tmp) / n, Path(pack) / n)
        Path(pack, "scenarios.yaml").write_text(HEAD + extra + "fields:\n" + fields_text)
        return pack

    def run_pack(self, pack):
        return pipeline.run(pack, harness_bin=self.binary)

    def test_the_games_own_save_proves_the_live_address_without_any_checksum(self):
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n"))
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr), ("proven", self.map["hp"]))
        cands = dict(v.candidates)
        self.assertIn("sentinel", cands[self.map["hp"]].identity)
        self.assertNotIn("sentinel", cands[self.map["buf_hp"]].identity)    # the stale buffer copy never reached the file
        self.assertIn(self.map["buf_hp"], cands)                  # but it stays: the live variable may be the one that is not saved
        self.assertEqual(rep.meta["sav_map"], {"0x4": [f"0x{self.map['hp']:08X}"]})

    def test_hp_and_gold_in_one_save(self):
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n"
                                      "  - {name: gold, type: u32, known: 1234, read_in: menu}\n"))
        self.assertEqual([(rep.fields[n].status, rep.fields[n].addr) for n in ("hp", "gold")],
                         [("proven", self.map["hp"]), ("proven", self.map["gold"])])

    def test_steps_that_do_not_save_are_reported_and_cost_nothing(self):
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n",
                                      'save: {menu: {steps: "w30"}}\n'))
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr), ("proven", self.map["hp"]))
        self.assertTrue(any("did not change the save" in n for n in v.notes), v.notes)
        self.assertNotIn("sentinel", dict(v.candidates)[self.map["hp"]].identity)

    def test_a_ram_map_gives_the_expected_offset_and_the_mirror_inside_it_gets_no_sentinel(self):
        extra = 'save: {menu: {steps: "b w30 w30"}, ram: {offset: 0, addr: 0x02000300, length: 32}}\n'
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n", extra))
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr), ("proven", self.map["hp"]))
        self.assertNotIn("sentinel", dict(v.candidates)[self.map["buf_hp"]].identity)

    def test_auto_map_finds_nothing_in_a_tiny_save_and_says_so(self):
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n"))
        self.assertIsNone(rep.meta["ram_map"])

    def test_a_flood_of_candidates_is_rescued_by_the_save_copy_in_ram(self):
        from unittest import mock
        extra = 'save: {ram: {offset: 0, addr: 0x02000300, length: 32}}\n'
        with mock.patch.object(pipeline, "CAP", 1):
            rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120}\n", extra))
        v = rep.fields["hp"]
        self.assertEqual([a for a, _ in v.candidates], [self.map["buf_hp"]])
        self.assertTrue(any("save copy" in n for n in v.notes), v.notes)


if __name__ == "__main__":
    unittest.main()
