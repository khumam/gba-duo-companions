from __future__ import annotations

import json
import os
import tempfile
import unittest

import support  # noqa: F401
import report
import verdict
from verdict import Evidence


def jload(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def text(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def wjson(path, obj):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f)


def ev(identity=("known",), live=("read",), stable=True, value=120) -> Evidence:
    return Evidence(set(identity), set(live), stable, value)


class VerdictTests(unittest.TestCase):
    def test_proven_requires_identity_live_stable(self):
        A = 0x02000100
        v = verdict.decide({A: ev()}, 2, "u16", [])
        self.assertEqual((v.status, v.addr, v.width, v.mirrors), ("proven", A, 2, []))
        for bad in (ev(identity=()), ev(live=()), ev(stable=False)):
            self.assertNotEqual(verdict.decide({A: bad}, 2, "u16", []).status, "proven")

    def test_persist_alone_is_not_liveness(self):
        v = verdict.decide({0x02000100: ev(live=("persist",))}, 2, "u16", ["liveness-unmeasurable"])
        self.assertEqual(v.status, "likely")

    def test_buffer_copy_not_proven(self):
        live, buf = 0x02000100, 0x02000304
        v = verdict.decide({live: ev(), buf: ev(live=())}, 2, "u16", [])
        self.assertEqual((v.status, v.addr, v.mirrors), ("proven", live, []))
        self.assertEqual(len(v.candidates), 2)

    def test_two_live_mirrors_merge(self):
        a, b = 0x02000100, 0x03000040
        v = verdict.decide({b: ev(), a: ev()}, 2, "u16", [])
        self.assertEqual((v.status, v.addr, v.mirrors), ("proven", a, [b]))

    def test_three_live_copies_are_proven_but_warned_about(self):
        v = verdict.decide({a: ev() for a in (0x100, 0x200, 0x300)}, 2, "u16", [])
        self.assertEqual(v.status, "proven")
        self.assertTrue(any("3 addresses" in n and "different known value" in n for n in v.notes))

    def test_two_live_copies_need_no_warning(self):
        v = verdict.decide({a: ev() for a in (0x100, 0x200)}, 2, "u16", [])
        self.assertEqual(v.notes, [])

    def test_writable_copy_is_preferred_as_the_address(self):
        derived, master = 0x02000100, 0x02000200
        v = verdict.decide({derived: ev(live=("read", "derived")), master: ev(live=("read", "persist"))}, 2, "u16", [])
        self.assertEqual((v.status, v.addr, v.mirrors), ("proven", master, [derived]))

    def test_two_live_with_different_values_ambiguous(self):
        v = verdict.decide({0x02000100: ev(value=1), 0x02000200: ev(value=2)}, 2, "u16", [])
        self.assertEqual(v.status, "ambiguous")

    def test_no_liveness_measurable_is_likely(self):
        A = 0x02000100
        v = verdict.decide({A: ev(live=())}, 2, "u16", ["liveness-unmeasurable"])
        self.assertEqual((v.status, v.addr), ("likely", A))
        self.assertEqual(verdict.decide({A: ev(live=())}, 2, "u16", []).status, "ambiguous")

    def test_two_equal_candidates_ambiguous(self):
        v = verdict.decide({0x02000100: ev(live=()), 0x02000200: ev(live=())}, 2, "u16", ["liveness-unmeasurable"])
        self.assertEqual((v.status, v.addr), ("ambiguous", None))
        self.assertIn("2 candidates", v.reason)

    def test_weak_known_is_not_identity(self):
        A = 0x02000100
        v = verdict.decide({A: ev(identity=("known-weak",))}, 1, "u8", [])
        self.assertEqual(v.status, "ambiguous")
        v = verdict.decide({A: ev(identity=("known-weak", "sentinel"))}, 1, "u8", [])
        self.assertEqual(v.status, "proven")

    def test_notes_are_kept_on_the_verdict(self):
        v = verdict.decide({0x02000100: ev()}, 2, "u16", ["0x02000200: written value was reverted"])
        self.assertEqual(v.notes, ["0x02000200: written value was reverted"])

    def test_candidate_flood_is_ambiguous_not_not_found(self):
        v = verdict.decide({}, None, "u8", ["too-many-candidates", "u8: 9000 addresses hold 0"])
        self.assertEqual(v.status, "ambiguous")
        self.assertIn("9000", v.reason)

    def test_fields_claiming_the_same_address_become_ambiguous(self):
        A, B = 0x02000100, 0x02000200
        v = {"now": verdict.decide({A: ev()}, 2, "u16", []), "max": verdict.decide({A: ev(), B: ev(live=())}, 2, "u16", []),
             "gold": verdict.decide({B: ev()}, 4, "u32", [])}
        out = verdict.separate(v)
        self.assertEqual((out["now"].status, out["max"].status), ("ambiguous", "ambiguous"))
        self.assertIn("max", out["now"].reason)
        self.assertIn("now", out["max"].reason)
        self.assertIn("different known", out["now"].reason)
        self.assertEqual((out["gold"].status, out["gold"].addr), ("proven", B))
        self.assertEqual(out["now"].candidates, v["now"].candidates)       # evidence stays visible

    def test_not_found_carries_reason(self):
        v = verdict.decide({}, None, "u16", ["save-rejected: add a checksum recipe"])
        self.assertEqual(v.status, "not-found")
        self.assertIn("save-rejected", v.reason)
        self.assertEqual(verdict.decide({}, None, "u16", []).status, "not-found")


def sample_report(tmp: str) -> report.Report:
    ok = verdict.Verdict("proven", 0x02000100, 2, [], [(0x02000100, ev())], "ok", ["note from the run"])
    lk = verdict.Verdict("likely", 0x02000104, 4, [], [(0x02000104, ev(live=(), value=1234))], "liveness-unmeasurable")
    amb = verdict.Verdict("ambiguous", None, None, [], [(0x02000200, ev()), (0x02000300, ev())], "2 candidates")
    nf = verdict.Verdict("not-found", None, None, [], [], "save-rejected")
    return report.Report({"hp": ok, "gold": lk, "mp": amb, "lens": nf}, {"pack": "x"})


class ReportTests(unittest.TestCase):
    def test_fragment_only_proven_and_likely(self):
        with tempfile.TemporaryDirectory() as d:
            files = report.write_report(d, sample_report(d))
            out = os.path.join(d, "art", "harness", "autofind")
            self.assertTrue(all(os.path.exists(f) for f in files))
            frag = jload(os.path.join(out, "gamedata.fragment.json"))
            self.assertEqual(sorted(frag["ram"]), ["gold", "hp"])
            self.assertEqual(frag["ram"]["hp"]["addr"], "0x02000100")
            self.assertEqual(frag["ram"]["hp"]["type"], "u16")
            self.assertTrue(frag["ram"]["hp"]["verified"])
            self.assertFalse(frag["ram"]["gold"]["verified"])
            self.assertEqual(frag["ram"]["hp"]["expect"], 120)
            md = text(os.path.join(out, "autofind-report.md"))
            self.assertIn("note from the run", md)
            for word in ("hp", "proven", "ambiguous", "not-found", "0x02000200"):
                self.assertIn(word, md)
            js = jload(os.path.join(out, "autofind-report.json"))
            self.assertEqual(js["fields"]["mp"]["status"], "ambiguous")

    def test_export_creates_gamedata_and_keeps_existing(self):
        with tempfile.TemporaryDirectory() as d:
            rep = sample_report(d)
            notes = report.export_to_gamedata(d, rep)
            gd = jload(os.path.join(d, "gamedata.json"))
            self.assertEqual(gd["specVersion"], 1)
            self.assertEqual(sorted(gd["ram"]), ["hp"])          # default status_min is proven
            report.export_to_gamedata(d, rep, status_min="likely")
            gd = jload(os.path.join(d, "gamedata.json"))
            self.assertEqual(sorted(gd["ram"]), ["gold", "hp"])
            self.assertIsInstance(notes, list)

    def test_export_does_not_overwrite_different_address(self):
        with tempfile.TemporaryDirectory() as d:
            gd = {"specVersion": 1, "charsets": {}, "ram": {"hp": {"addr": "0x02000999", "type": "u16"}}, "rom": {}, "builds": []}
            wjson(os.path.join(d, "gamedata.json"), gd)
            notes = report.export_to_gamedata(d, sample_report(d))
            kept = jload(os.path.join(d, "gamedata.json"))
            self.assertEqual(kept["ram"]["hp"]["addr"], "0x02000999")
            self.assertTrue(any("hp" in n and "differs" in n for n in notes))
            report.export_to_gamedata(d, sample_report(d), force=True)
            kept = jload(os.path.join(d, "gamedata.json"))
            self.assertEqual(kept["ram"]["hp"]["addr"], "0x02000100")


if __name__ == "__main__":
    unittest.main()
