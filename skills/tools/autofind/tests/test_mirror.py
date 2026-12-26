"""Live/mirror shift: games that save from a copy a fixed distance away from the variable they play on."""
from __future__ import annotations

import os
import shutil
import tempfile
import types
import unittest
from pathlib import Path

import support  # noqa: F401
import pipeline
import scan
import scenario


def state(cands: dict, carriers=(), width=2, notes=()):
    st = pipeline.FieldState(cands=dict(cands), width=width, notes=list(notes))
    st.identity = {a: ({"known", "sentinel"} if a in carriers else {"known"}) for a in cands}
    return st


class LearnShiftTests(unittest.TestCase):
    def test_a_constant_distance_between_saved_and_unsaved_copies_is_the_shift(self):
        fields = {"a": state({0x02000000: 1, 0x02000800: 1, 0x02000100: 1, 0x02000900: 1},
                             carriers={0x02000800, 0x02000900}),
                  "b": state({0x02000200: 7, 0x02000A00: 7}, carriers={0x02000A00})}
        self.assertEqual(pipeline.learn_shift(fields), (0x800, 3))

    def test_two_pairs_are_not_enough(self):
        fields = {"a": state({0x02000000: 1, 0x02000800: 1, 0x02000100: 1, 0x02000900: 1},
                             carriers={0x02000800, 0x02000900})}
        self.assertIsNone(pipeline.learn_shift(fields))

    def test_a_field_sharing_candidates_counts_its_pairs_once(self):
        both = dict(cands={0x02000000: 1, 0x02000800: 1, 0x02000100: 1, 0x02000900: 1}, carriers={0x02000800, 0x02000900})
        self.assertIsNone(pipeline.learn_shift({"a": state(**both), "b": state(**both)}))

    def test_unrelated_distances_give_no_shift(self):
        fields = {"a": state({0x02000000: 1, 0x02000800: 1, 0x02000100: 1, 0x02000B10: 1, 0x02000200: 1, 0x02000F20: 1},
                             carriers={0x02000800, 0x02000B10, 0x02000F20})}
        self.assertIsNone(pipeline.learn_shift(fields))

    def test_no_carriers_no_shift(self):
        self.assertIsNone(pipeline.learn_shift({"a": state({0x02000000: 1, 0x02000800: 1})}))


class NarrowTests(unittest.TestCase):
    def test_unsaved_copies_without_a_saved_partner_go_and_partners_are_marked(self):
        st = state({0x02000000: 1, 0x02000800: 1, 0x02003000: 1, 0x02000400: 1}, carriers={0x02000800})
        dropped = pipeline.narrow_by_shift(st, 0x800)
        self.assertEqual(sorted(st.cands), [0x02000000, 0x02000800])
        self.assertEqual(dropped, 2)
        self.assertIn("mirrored", st.identity[0x02000000])
        self.assertNotIn("mirrored", st.identity[0x02000800])

    def test_a_field_whose_values_never_reach_the_file_is_left_alone(self):
        st = state({0x02000000: 1, 0x02003000: 1})
        self.assertEqual(pipeline.narrow_by_shift(st, 0x800), 0)
        self.assertEqual(len(st.cands), 2)


class SeedTests(unittest.TestCase):
    def test_seeds_are_addresses_holding_the_value_at_both_ends_of_the_shift(self):
        raw = bytearray(scan.DUMP_SIZE)
        for a in (0x02000400, 0x02000C00, 0x02001000, 0x02002000):
            raw[scan.Dump.offset(a)] = 3
        self.assertEqual(pipeline.shift_seeds(scan.Dump(bytes(raw)), 3, 1, 0x800), [0x02000400])

    def test_the_end_of_ram_is_not_an_error(self):
        raw = bytearray(scan.DUMP_SIZE)
        raw[scan.Dump.offset(0x0203FFFF)] = 3
        self.assertEqual(pipeline.shift_seeds(scan.Dump(bytes(raw)), 3, 1, 0x800), [])


class FakeHarness:
    """Plays a game that saves from mirror addresses: a Save writes the last value put into each mirror into the file."""
    def __init__(self, workdir, original, mirror_offsets):
        self.workdir, self.orig, self.offsets, self.written = workdir, original, mirror_offsets, {}
        self.saves = 0

    def load_state(self, st):
        self.written = {}
        Path(self.workdir, "game.sav").write_bytes(self.orig)      # like the real harness: a state restores its save

    def cmd(self, text):
        for line in text.splitlines():
            _, a, b, _w = line.split()
            self.written[int(a, 16)] = int(b, 16)

    def steps(self, text):
        raw = bytearray(self.orig)
        for addr, off in self.offsets.items():
            if addr in self.written:
                raw[off] = self.written[addr]
                raw[off + 1] = self.written.get(addr + 1, raw[off + 1])
        Path(self.workdir, "game.sav").write_bytes(bytes(raw))
        self.saves += 1

    def run(self, n):
        pass


class PoisonHarness(FakeHarness):
    """Writing one of the poison addresses upsets the game: the Save never runs (the file stays as it was)."""
    def __init__(self, workdir, original, mirror_offsets, poison):
        super().__init__(workdir, original, mirror_offsets)
        self.poison, self.attempts = set(poison), 0

    def steps(self, text):
        self.attempts += 1
        if self.poison & set(self.written):
            return
        super().steps(text)


class PoisonedSaveTests(unittest.TestCase):
    def build(self, poison, mirrors):
        tmp = tempfile.mkdtemp(prefix="autofind-poison-")
        self.addCleanup(shutil.rmtree, tmp, ignore_errors=True)
        sav = bytearray(0x100)
        for off, v in ((0x10, 5000), (0x50, 9)):
            sav[off:off + 2] = v.to_bytes(2, "little")
        Path(tmp, "prepared.sav").write_bytes(bytes(sav))
        Path(tmp, "game.sav").write_bytes(bytes(sav))
        h = PoisonHarness(tmp, bytes(sav), mirrors, poison)
        fields = [scenario.Field("a", "u16", known=5000, range=(1, 9999)),
                  scenario.Field("junk", "u16", known=9, range=(1, 9999))]
        fs = {"a": state({0x02000800: 5000}), "junk": state({0x02000400: 9, 0x02000500: 9, 0x02000600: 9, 0x02000700: 9})}
        save = scenario.SaveSpec(view="none", ram=None, menu=scenario.State("boot", "b"))
        return types.SimpleNamespace(scn=types.SimpleNamespace(save=save, fields=fields), harness=h, states={"boot": object()},
                                     boot_dump=None, prepared_save=str(Path(tmp, "prepared.sav")), fields=fs, ram_map=None,
                                     ram_note=None, sav_map={}, volatile=set(), shift=None)

    def test_a_write_that_stops_the_game_saving_does_not_hide_the_good_addresses(self):
        s = self.build(poison={0x02000500}, mirrors={0x02000800: 0x10, 0x02000700: 0x50})
        pipeline.search_roundtrip(s)
        self.assertIn("sentinel", s.fields["a"].identity[0x02000800])
        self.assertIn("sentinel", s.fields["junk"].identity[0x02000700])
        self.assertNotIn("sentinel", s.fields["junk"].identity[0x02000500])
        self.assertLessEqual(s.harness.attempts, pipeline.ROUNDTRIP_RUNS)

    def test_a_save_that_never_runs_is_noted_within_the_budget(self):
        s = self.build(poison={0x02000800, 0x02000400, 0x02000500, 0x02000600, 0x02000700}, mirrors={})
        pipeline.search_roundtrip(s)
        self.assertTrue(any("did not change the save file" in n for n in s.fields["a"].notes))
        self.assertLessEqual(s.harness.attempts, pipeline.ROUNDTRIP_RUNS)


class SearchMirrorTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="autofind-mirror-")
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        sav = bytearray(0x100)
        for off, v in ((0x10, 5000), (0x20, 5000), (0x30, 77), (0x40, 3)):
            sav[off:off + 2] = v.to_bytes(2, "little")
        self.orig = bytes(sav)
        Path(self.tmp, "prepared.sav").write_bytes(self.orig)
        Path(self.tmp, "game.sav").write_bytes(self.orig)
        raw = bytearray(scan.DUMP_SIZE)
        for addr, v in ((0x02000000, 5000), (0x02000800, 5000), (0x02000100, 5000), (0x02000900, 5000),
                        (0x02000200, 77), (0x02000A00, 77), (0x02003000, 77),
                        (0x02000400, 3), (0x02000C00, 3), (0x02001000, 3), (0x02002000, 3)):
            o = scan.Dump.offset(addr)
            raw[o:o + 2] = v.to_bytes(2, "little")
        self.dump = scan.Dump(bytes(raw))
        fields = [scenario.Field("a", "u16", known=5000, range=(1, 9999)),
                  scenario.Field("b", "u16", known=77, range=(1, 9999)),
                  scenario.Field("c", "u16", known=3, range=(1, 9999))]
        fs = {"a": state({0x02000000: 5000, 0x02000800: 5000, 0x02000100: 5000, 0x02000900: 5000}),
              "b": state({0x02000200: 77, 0x02000A00: 77, 0x02003000: 77}),
              "c": state({}, notes=["too-many-candidates"])}
        mirrors = {0x02000800: 0x10, 0x02000900: 0x20, 0x02000A00: 0x30, 0x02000C00: 0x40}
        self.h = FakeHarness(self.tmp, self.orig, mirrors)
        save = scenario.SaveSpec(view="none", ram=None, menu=scenario.State("boot", "b w30"))
        self.s = types.SimpleNamespace(scn=types.SimpleNamespace(save=save, fields=fields), harness=self.h,
                                       states={"boot": object()}, boot_dump=self.dump, prepared_save=str(Path(self.tmp, "prepared.sav")),
                                       fields=fs, ram_map=None, ram_note=None, sav_map={}, volatile=set(), shift=None)

    def run_stages(self):
        pipeline.search_roundtrip(self.s)
        pipeline.search_mirror(self.s)

    def test_the_shift_is_learned_and_kept_on_the_session(self):
        self.run_stages()
        self.assertEqual(self.s.shift, 0x800)

    def test_a_flooded_field_is_seeded_from_pairs_and_proven_through_the_save(self):
        self.run_stages()
        c = self.s.fields["c"]
        self.assertEqual(sorted(c.cands), [0x02000400, 0x02000C00])
        self.assertNotIn("too-many-candidates", c.notes)
        self.assertIn("sentinel", c.identity[0x02000C00])
        self.assertNotIn("sentinel", c.identity[0x02000400])
        self.assertTrue(any("0x800" in n for n in c.notes))

    def test_unsaved_strays_are_dropped_and_live_partners_marked(self):
        self.run_stages()
        self.assertNotIn(0x02003000, self.s.fields["b"].cands)
        self.assertIn("mirrored", self.s.fields["a"].identity[0x02000000])

    def test_without_a_shift_nothing_changes(self):
        self.s.fields["a"].cands = {0x02000000: 5000, 0x02000800: 5000}
        self.s.fields["b"].cands = {0x02000A00: 77}
        pipeline.search_roundtrip(self.s)
        pipeline.search_mirror(self.s)
        self.assertIsNone(self.s.shift)
        self.assertIn("too-many-candidates", self.s.fields["c"].notes)


if __name__ == "__main__":
    unittest.main()
