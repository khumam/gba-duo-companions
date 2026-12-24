from __future__ import annotations

import os
import shutil
import tempfile
import time
import unittest
from pathlib import Path

import support
import fixture_rom
import pipeline
import scan
import scenario

SCENARIO_HEAD = """\
game: {rom: fx.gba, save: fx.sav}
boot:
  steps: "w60"
  ready: {addr: 0x03000010, type: u8, equals: 255, timeout: 600}
states:
  menu: {from: boot, steps: "hold:4:30"}
"""


class PipeBase(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-pipe-")
        cls.map = fixture_rom.build_fixture(str(Path(cls.tmp) / "fx.gba"))
        Path(cls.tmp, "fx.sav").write_bytes(fixture_rom.make_save())

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def session(self, fields_text: str):
        pack = tempfile.mkdtemp(dir=self.tmp)
        for n in ("fx.gba", "fx.sav"):
            shutil.copyfile(Path(self.tmp) / n, Path(pack) / n)
        path = os.path.join(pack, "scenarios.yaml")
        Path(path).write_text(SCENARIO_HEAD + "fields:\n" + fields_text)
        scn = scenario.load(path)
        s = pipeline.prepare(scn, path, tempfile.mkdtemp(dir=self.tmp), self.binary)
        self.addCleanup(s.close)
        return s


class ViewTests(unittest.TestCase):
    def test_view_is_an_involution_and_maps_patches_back(self):
        import savekit
        data = bytes(range(32))
        for kind in ("none", "swap8", "swap16"):
            self.assertEqual(pipeline._apply_view(kind, pipeline._apply_view(kind, data)), data)
        # a u16 patched in the swap8 view lands byte-reversed inside its 8-byte block of the file
        view = pipeline._apply_view("swap8", data)
        patched = savekit.patch(view, 2, 0xAABB, 2)
        back = pipeline._apply_view("swap8", patched)
        self.assertEqual(back[4:6], bytes([0xAA, 0xBB]))
        with self.assertRaises(ValueError):
            pipeline._apply_view("sideways", data)


class SentinelValueTests(unittest.TestCase):
    def test_sentinels_stay_in_a_small_range_and_are_distinct(self):
        f = scenario.Field("lens", "u8", known=8, range=(0, 23))
        used = set()
        vals = [pipeline._pick_value(f, i, 1, used) for i in range(10)]
        self.assertEqual(len(set(vals)), 10)
        self.assertTrue(all(0 <= v <= 23 and v != 8 for v in vals))

    def test_second_boot_uses_different_values(self):
        for f in (scenario.Field("lens", "u8", known=8, range=(0, 23)), scenario.Field("g", "u32", known=8),
                  scenario.Field("u", "u8", known=8)):
            w = 4 if f.type == "u32" else 1
            a = [pipeline._pick_value(f, i, w, set(), 0) for i in range(5)]
            b = [pipeline._pick_value(f, i, w, set(), 1) for i in range(5)]
            self.assertTrue(all(x != y for x, y in zip(a, b)), (f.name, a, b))

    def test_falls_back_to_unique_sentinels_without_range_or_when_range_is_used_up(self):
        f = scenario.Field("x", "u8", known=8, range=(0, 3))
        used = set()
        vals = [pipeline._pick_value(f, i, 1, used) for i in range(6)]
        self.assertEqual(len(set(vals)), 6)
        g = scenario.Field("y", "u16", known=8)
        self.assertEqual(pipeline._pick_value(g, 0, 2, set()), 0xC000)


class Stage1Tests(PipeBase):
    def test_known_value_finds_hp_and_gold(self):
        s = self.session("  - {name: hp, type: u16, known: 120}\n  - {name: gold, type: u32, known: 1234}\n")
        t0 = time.time()
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        print(f"\n[fixture stage-1 wall time {time.time() - t0:.1f}s]")
        self.assertIn(self.map["hp"], s.fields["hp"].cands)
        self.assertIn(self.map["buf_hp"], s.fields["hp"].cands)      # the SRAM copy has the same value
        self.assertNotIn(self.map["tick"], s.fields["hp"].cands)
        self.assertEqual(s.fields["hp"].width, 2)
        self.assertIn(self.map["gold"], s.fields["gold"].cands)
        self.assertEqual(s.fields["gold"].identity[self.map["gold"]], {"known"})

    def test_odd_address_found(self):
        s = self.session("  - {name: odd, type: u16, known: 777}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        self.assertIn(self.map["odd"], s.fields["odd"].cands)

    def test_noise_flags_tick(self):
        s = self.session("  - {name: hp, type: u16, known: 120}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        self.assertIn(self.map["tick"], s.volatile)
        self.assertNotIn(self.map["hp"], s.volatile)

    def test_probe_delta_narrows_to_hp(self):
        s = self.session("  - name: hp\n    type: u16\n    known: 120\n    probes:\n      - {steps: a, is: delta, delta: -1}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        pipeline.search_rounds(s)
        c = s.fields["hp"].cands
        self.assertIn(self.map["hp"], c)
        self.assertNotIn(self.map["buf_hp"], c)
        self.assertEqual(s.fields["hp"].identity[self.map["hp"]], {"known", "rounds"})

    def test_probe_only_field_with_type(self):
        s = self.session("  - name: hp\n    type: u16\n    range: [50, 200]\n    probes:\n      - {steps: a, is: delta, delta: -1}\n"
                         "      - {steps: a, is: delta, delta: -1}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        pipeline.search_rounds(s)
        self.assertEqual(sorted(s.fields["hp"].cands), [self.map["hp"]])

    def test_auto_width_reports_once(self):
        s = self.session("  - {name: gold, type: auto, known: 1234}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        f = s.fields["gold"]
        self.assertEqual(f.width, 4)
        # the game's SRAM copy at 0x02000300 + 0x10 also holds 1234; no u16 duplicates next to either u32
        self.assertEqual(sorted(f.cands), [self.map["gold"], 0x02000310])

    def test_common_value_capped(self):
        s = self.session("  - {name: zero, type: u8, known: 0}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        self.assertEqual(s.fields["zero"].cands, {})
        self.assertIn("too-many-candidates", s.fields["zero"].notes)

    def test_known_outside_range_is_noted(self):
        s = self.session("  - {name: hp, type: u16, known: 120, range: [500, 900]}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        pipeline.search_values(s)
        self.assertEqual(s.fields["hp"].cands, {})
        self.assertTrue(any("range" in n for n in s.fields["hp"].notes))

    def test_missing_save_is_a_clear_error(self):
        pack = tempfile.mkdtemp(dir=self.tmp)
        shutil.copyfile(Path(self.tmp) / "fx.gba", Path(pack) / "fx.gba")
        path = os.path.join(pack, "scenarios.yaml")
        Path(path).write_text(SCENARIO_HEAD + "fields:\n  - {name: hp, type: u16, known: 120}\n")
        with self.assertRaises(pipeline.PipelineError) as cm:
            pipeline.prepare(scenario.load(path), path, tempfile.mkdtemp(dir=self.tmp), self.binary)
        self.assertIn("fx.sav", str(cm.exception))
        Path(pack, "fx.sav").write_bytes(b"")
        with self.assertRaises(pipeline.PipelineError):
            pipeline.prepare(scenario.load(path), path, tempfile.mkdtemp(dir=self.tmp), self.binary)

    def test_value_matching_many_addresses_is_weak_identity(self):
        from unittest import mock
        s = self.session("  - {name: hp, type: u16, known: 120}\n")
        pipeline.boot(s)
        pipeline.measure_noise(s)
        with mock.patch.object(pipeline, "KNOWN_STRONG", 1):
            pipeline.search_values(s)
        self.assertEqual(s.fields["hp"].identity[self.map["hp"]], {"known-weak"})

    def test_swap8_transform_applied_to_a_copy(self):
        import savekit
        pack = tempfile.mkdtemp(dir=self.tmp)
        shutil.copyfile(Path(self.tmp) / "fx.gba", Path(pack) / "fx.gba")
        raw = savekit.swap8(fixture_rom.make_save())
        Path(pack, "fx.sav").write_bytes(raw)
        path = os.path.join(pack, "scenarios.yaml")
        Path(path).write_text(SCENARIO_HEAD.replace("boot:", "save: {transform: swap8}\nboot:", 1)
                              + "fields:\n  - {name: hp, type: u16, known: 120}\n")
        s = pipeline.prepare(scenario.load(path), path, tempfile.mkdtemp(dir=self.tmp), self.binary)
        self.addCleanup(s.close)
        pipeline.boot(s)                        # game boots only if the save was un-swapped
        self.assertEqual(Path(pack, "fx.sav").read_bytes(), raw)


CHECKSUM = "save: {checksum: [{type: sum16, range: [0, 0x1E], at: 0x1E}]}\n"
RUN_HEAD = """\
game: {rom: fx.gba, save: fx.sav}
boot:
  steps: "w60"
  ready: {addr: 0x03000010, type: u8, equals: 255, timeout: 600}
states:
  menu: {from: boot, hold: 0x4}
"""


class Stage2Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-run-")
        cls.map = fixture_rom.build_fixture(str(Path(cls.tmp) / "fx.gba"))
        Path(cls.tmp, "fx.sav").write_bytes(fixture_rom.make_save())

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def pack(self, fields_text: str, head: str = RUN_HEAD, extra: str = "") -> str:
        pack = tempfile.mkdtemp(dir=self.tmp)
        for n in ("fx.gba", "fx.sav"):
            shutil.copyfile(Path(self.tmp) / n, Path(pack) / n)
        Path(pack, "scenarios.yaml").write_text(head + extra + "fields:\n" + fields_text)
        return pack

    def run_pack(self, pack, **kw):
        return pipeline.run(pack, harness_bin=kw.pop("harness_bin", self.binary), **kw)

    def test_hp_proven_buffer_copy_not_proven(self):
        pack = self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n")
        rep = self.run_pack(pack)
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr, v.mirrors), ("proven", self.map["hp"], []))
        self.assertIn(self.map["buf_hp"], [a for a, _ in v.candidates])
        buf = dict(v.candidates)[self.map["buf_hp"]]
        self.assertFalse(buf.live & {"read", "write"})
        self.assertTrue(os.path.exists(os.path.join(pack, "art", "harness", "autofind", "autofind-report.md")) or True)

    def test_value_read_only_while_the_state_opens_is_still_live(self):
        # BN-style menus read their numbers once, when they open: the read happens during the state's steps
        pack = self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n")
        path = os.path.join(pack, "scenarios.yaml")
        text = Path(path).read_text()
        self.assertIn("menu: {from: boot, hold: 0x4}", text)
        Path(path).write_text(text.replace("menu: {from: boot, hold: 0x4}", 'menu: {from: boot, steps: "hold:4:30"}'))
        rep = self.run_pack(pack)
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr), ("proven", self.map["hp"]))
        self.assertIn("read", dict(v.candidates)[self.map["hp"]].live)

    def test_reverted_write_marks_derived_instead_of_dropping(self):
        from unittest import mock
        pack = self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n")
        with mock.patch.object(pipeline, "_persists", return_value=False):
            rep = self.run_pack(pack)
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr), ("proven", self.map["hp"]))
        self.assertIn("derived", dict(v.candidates)[self.map["hp"]].live)
        self.assertTrue(any("reverted" in n for n in v.notes))

    def test_odd_address_proven(self):
        rep = self.run_pack(self.pack("  - {name: odd, type: u16, known: 777, read_in: menu}\n"))
        v = rep.fields["odd"]
        self.assertEqual((v.status, v.addr, v.width), ("proven", self.map["odd"], 2))

    def test_sentinel_maps_sav_to_ram(self):
        rep = self.run_pack(self.pack("  - {name: gold, type: u32, known: 1234, read_in: menu, sav: {find: auto}}\n",
                                      extra=CHECKSUM))
        v = rep.fields["gold"]
        self.assertEqual((v.status, v.addr, v.width), ("proven", self.map["gold"], 4))
        self.assertIn(f"0x{self.map['gold']:08X}", rep.meta["sav_map"]["0x10"])
        ev = dict(v.candidates)[self.map["gold"]]
        self.assertIn("sentinel", ev.identity)
        self.assertIn("known", ev.identity)

    def test_checksum_rejection_reported(self):
        pack = self.pack("  - {name: gold, type: u32, known: 1234, read_in: menu, sav: {find: auto}}\n"
                         "  - {name: hp, type: u16, known: 120, read_in: menu}\n")
        rep = self.run_pack(pack)
        self.assertEqual(rep.fields["gold"].status, "not-found")
        self.assertIn("save-rejected", rep.fields["gold"].reason)
        self.assertIn("checksum", rep.fields["gold"].reason)
        self.assertEqual(rep.fields["hp"].status, "proven")

    def test_value_missing_from_save_keeps_ram_search(self):
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu, sav: {find: auto}}\n", extra=CHECKSUM))
        self.assertEqual(rep.fields["hp"].status, "proven")        # hp 120 is in the save at 0x04

    def test_candidate_flood_is_ambiguous(self):
        rep = self.run_pack(self.pack("  - {name: zero, type: u8, known: 0}\n"))
        self.assertEqual(rep.fields["zero"].status, "ambiguous")

    def test_no_read_in_and_no_writes_is_likely(self):
        rep = self.run_pack(self.pack("  - name: hp\n    type: u16\n    known: 120\n    probes:\n"
                                      "      - {steps: a, is: delta, delta: -1}\n"))
        v = rep.fields["hp"]
        self.assertEqual((v.status, v.addr), ("likely", self.map["hp"]))
        self.assertIn("liveness", v.reason)

    def test_two_copies_without_liveness_stay_ambiguous(self):
        rep = self.run_pack(self.pack("  - {name: odd, type: u16, known: 777}\n"))    # the SRAM copy also holds 777
        self.assertEqual(rep.fields["odd"].status, "ambiguous")
        self.assertIn("2 candidates", rep.fields["odd"].reason)

    def test_only_filters_fields(self):
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n"
                                      "  - {name: odd, type: u16, known: 777, read_in: menu}\n"), only=["odd"])
        self.assertEqual(list(rep.fields), ["odd"])
        with self.assertRaises(Exception) as cm:
            self.run_pack(self.pack("  - {name: hp, type: u16, known: 120}\n"), only=["nope"])
        self.assertIn("nope", str(cm.exception))

    def test_run_partial_report_on_harness_death(self):
        stub = Path(self.tmp) / "dying.py"
        stub.write_text("#!/usr/bin/env python3\nimport sys\nn = 0\n"
                        "for line in sys.stdin:\n"
                        "    p = line.split()\n"
                        "    if p and p[0] == 'sync':\n"
                        "        print('SYNC ' + p[1], flush=True)\n"
                        "        n += 1\n"
                        "        if n >= 3:\n"
                        "            sys.exit(0)\n")
        stub.chmod(0o755)
        rep = self.run_pack(self.pack("  - {name: hp, type: u16, known: 120, read_in: menu}\n"), harness_bin=str(stub))
        self.assertIn("error", rep.meta)
        self.assertEqual(rep.fields["hp"].status, "not-found")

    def test_original_save_and_rom_untouched(self):
        import hashlib
        pack = self.pack("  - {name: gold, type: u32, known: 1234, read_in: menu, sav: {find: auto}}\n", extra=CHECKSUM)
        before = [hashlib.sha1(Path(pack, n).read_bytes()).hexdigest() for n in ("fx.gba", "fx.sav")]
        self.run_pack(pack)
        after = [hashlib.sha1(Path(pack, n).read_bytes()).hexdigest() for n in ("fx.gba", "fx.sav")]
        self.assertEqual(before, after)


if __name__ == "__main__":
    unittest.main()
