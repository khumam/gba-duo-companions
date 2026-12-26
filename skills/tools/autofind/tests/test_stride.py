"""Record stride: party members, inventory slots and enemy tables repeat one struct at a fixed distance."""
from __future__ import annotations

import types
import unittest

import support  # noqa: F401
import pipeline
import verdict
from verdict import Evidence
from test_mirror import state

STRIDE = 0xA4


def anchor(addr, width=2, token="known"):
    st = pipeline.FieldState(cands={addr: 1}, width=width)
    st.identity = {addr: {token}}
    return st


def party_addrs():
    """arche / claus HP, max HP, next EXP: three pairs one stride apart, plus an unrelated field."""
    return {"archeHp": 0x03000BC0, "clausHp": 0x03000BC0 + STRIDE, "archeMax": 0x03000BBE, "clausMax": 0x03000BBE + STRIDE,
            "archeNext": 0x03000BB0, "clausNext": 0x03000BB0 + STRIDE, "other": 0x02000100}


def party(extra=()):
    f = {n: anchor(a) for n, a in party_addrs().items()}
    f.update(extra)
    return f


class LearnStrideTests(unittest.TestCase):
    def test_the_distance_repeated_across_field_pairs_is_the_stride(self):
        self.assertEqual(pipeline.learn_stride(party_addrs()), (STRIDE, 3))

    def test_two_pairs_are_not_enough(self):
        f = party_addrs()
        for n in ("archeNext", "clausNext"):
            del f[n]
        self.assertIsNone(pipeline.learn_stride(f))

    def test_scattered_fields_have_no_stride(self):
        f = {f"f{i}": 0x02000000 + i * i * 0x137 for i in range(8)}
        self.assertIsNone(pipeline.learn_stride(f))


class NarrowStrideTests(unittest.TestCase):
    def two(self, a_cands, b_cands):
        sa, sb = state(a_cands, width=1), state(b_cands, width=1)
        for st in (sa, sb):
            st.identity = {a: {"known-weak"} for a in st.cands}
        return {"archeLv": sa, "clausLv": sb}

    def test_candidates_with_a_partner_one_stride_away_in_another_field_stay(self):
        f = self.two({0x03000BAA: 26, 0x03000A62: 26, 0x02005243: 26}, {0x03000C4E: 24, 0x02001014: 24})
        pipeline.narrow_by_stride(f, STRIDE)
        self.assertEqual(sorted(f["archeLv"].cands), [0x03000BAA])
        self.assertEqual(sorted(f["clausLv"].cands), [0x03000C4E])

    def test_a_single_survivor_pair_is_strong_identity(self):
        f = self.two({0x03000BAA: 26, 0x02005243: 26}, {0x03000C4E: 24, 0x02001014: 24})
        pipeline.narrow_by_stride(f, STRIDE)
        self.assertIn("strided-unique", f["archeLv"].identity[0x03000BAA])
        self.assertIn("strided-unique", f["clausLv"].identity[0x03000C4E])

    def test_several_survivors_get_only_the_weak_token(self):
        f = self.two({0x03000BAA: 26, 0x03000BB0: 26}, {0x03000C4E: 24, 0x03000C54: 24})
        pipeline.narrow_by_stride(f, STRIDE)
        self.assertEqual(len(f["archeLv"].cands), 2)
        self.assertIn("strided", f["archeLv"].identity[0x03000BAA])
        self.assertNotIn("strided-unique", f["archeLv"].identity[0x03000BAA])

    def test_only_the_adjacent_record_counts(self):
        f = self.two({0x03000A62: 26, 0x03000BAA: 26}, {0x03000C4E: 24, 0x02001014: 24})   # A62 is three records away
        pipeline.narrow_by_stride(f, STRIDE)
        self.assertEqual(sorted(f["archeLv"].cands), [0x03000BAA])

    def test_without_any_partner_nothing_is_dropped(self):
        f = self.two({0x02005243: 26, 0x02005300: 26}, {0x02001014: 24, 0x02001100: 24})
        self.assertEqual(pipeline.narrow_by_stride(f, STRIDE), 0)
        self.assertEqual(len(f["archeLv"].cands), 2)

    def test_the_same_field_cannot_support_itself(self):
        f = {"lv": state({0x03000BAA: 26, 0x03000BAA + STRIDE: 26}, width=1)}
        self.assertEqual(pipeline.narrow_by_stride(f, STRIDE), 0)
        self.assertEqual(len(f["lv"].cands), 2)

    def test_proven_single_addresses_are_never_touched(self):
        f = party()
        before = {n: dict(st.cands) for n, st in f.items()}
        pipeline.narrow_by_stride(f, STRIDE)
        self.assertEqual({n: dict(st.cands) for n, st in f.items()}, before)


class SearchStrideTests(unittest.TestCase):
    def session(self, weak=()):
        """Anchors must be proven by the verdict: strong identity, read, stable, one address, no mirrors."""
        fields, scn_fields = {}, []
        for n, a in party_addrs().items():
            st = anchor(a, token="known-weak" if n in weak else "known")
            st.live, st.stable = {a: {"read"}}, {a: True}
            fields[n] = st
            scn_fields.append(types.SimpleNamespace(name=n, type="u16"))
        for n, cands in (("archeLv", {0x03000BAA: 26, 0x03000A62: 26, 0x02005243: 26}),
                         ("clausLv", {0x03000C4E: 24, 0x02001014: 24})):
            st = state(cands, width=1)
            st.identity = {a: {"known-weak"} for a in cands}
            st.live, st.stable = {a: {"read"} for a in cands}, {a: True for a in cands}
            fields[n] = st
            scn_fields.append(types.SimpleNamespace(name=n, type="u8"))
        return types.SimpleNamespace(fields=fields, stride=None, scn=types.SimpleNamespace(fields=scn_fields))

    def test_the_stage_learns_narrows_and_remembers_the_stride(self):
        s = self.session()
        pipeline.search_stride(s)
        self.assertEqual(s.stride, STRIDE)
        self.assertEqual(sorted(s.fields["archeLv"].cands), [0x03000BAA])
        self.assertTrue(any("0xA4" in n for n in s.fields["archeLv"].notes))

    def test_only_proven_fields_are_anchors(self):
        s = self.session(weak={"clausNext"})          # weak identity: not proven: only two pairs remain
        pipeline.search_stride(s)
        self.assertIsNone(s.stride)

    def test_no_stride_leaves_everything_alone(self):
        s = self.session()
        for n in ("archeHp", "clausHp", "archeNext", "clausNext", "archeMax", "clausMax"):
            del s.fields[n]
        s.scn.fields = [f for f in s.scn.fields if f.name in s.fields]
        pipeline.search_stride(s)
        self.assertIsNone(s.stride)
        self.assertEqual(len(s.fields["archeLv"].cands), 3)


class VerdictTests(unittest.TestCase):
    def test_a_unique_strided_candidate_that_is_read_is_proven(self):
        v = verdict.decide({0x03000C4E: Evidence({"known-weak", "strided", "strided-unique"}, {"read"}, True, 24)}, 1, "u8", [])
        self.assertEqual(v.status, "proven")

    def test_a_weak_strided_candidate_alone_is_not(self):
        v = verdict.decide({0x03000C4E: Evidence({"known-weak", "strided"}, {"read"}, True, 24)}, 1, "u8", [])
        self.assertNotEqual(v.status, "proven")


if __name__ == "__main__":
    unittest.main()
