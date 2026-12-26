from __future__ import annotations

import hashlib
import os
import shutil
import stat
import tempfile
import unittest
from pathlib import Path

import support
import fixture_rom
import harnessio
import scan


class HarnessIOTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-io-")
        cls.rom = str(Path(cls.tmp) / "fx.gba")
        cls.map = fixture_rom.build_fixture(cls.rom)
        cls.save = str(Path(cls.tmp) / "fx.sav")
        Path(cls.save).write_bytes(fixture_rom.make_save())

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def harness(self, save: str | None = None, **kw) -> harnessio.Harness:
        wd = tempfile.mkdtemp(dir=self.tmp)
        h = harnessio.Harness(self.binary, self.rom, self.save if save is None else save, wd, **kw)
        self.addCleanup(h.close)
        h.start()
        return h

    def stub(self, body: str) -> str:
        p = Path(self.tmp) / f"stub{len(os.listdir(self.tmp))}.py"
        p.write_text("#!/usr/bin/env python3\nimport sys, time\n" + body)
        p.chmod(p.stat().st_mode | stat.S_IEXEC)
        return str(p)

    def test_start_dump_size(self):
        h = self.harness()
        h.run(60)
        d = h.dump("a")
        self.assertIsInstance(d, scan.Dump)
        self.assertEqual(d.read(self.map["hp"], 2), 120)
        self.assertEqual(d.read(self.map["gold"], 4), 1234)

    def test_wait_ready_scene(self):
        h = self.harness()
        used = h.wait_ready(self.map["scene"], 1, 255, 120)
        self.assertLessEqual(used, 120)
        bad = Path(self.tmp) / "bad.sav"
        bad.write_bytes(fixture_rom.make_save(valid=False))
        h2 = self.harness(save=str(bad))
        with self.assertRaises(harnessio.HarnessError):
            h2.wait_ready(self.map["scene"], 1, 255, 90)

    def test_steps_press_a_decrements_hp(self):
        h = self.harness()
        h.run(60)
        h.steps("a")
        self.assertEqual(h.dump("b").read(self.map["hp"], 2), 119)

    def test_save_state_roundtrip(self):
        h = self.harness()
        h.run(60)
        h.steps("a")
        st = h.save_state("s1")
        h.steps("a")
        self.assertEqual(h.dump("c").read(self.map["hp"], 2), 118)
        h.load_state(st)
        self.assertEqual(h.dump("d").read(self.map["hp"], 2), 119)
        with self.assertRaises(harnessio.HarnessError):
            h.load_state(str(Path(self.tmp) / "missing.ss"))

    def test_read_write(self):
        h = self.harness()
        h.run(60)
        h.write(self.map["hp"], 0x1234, 2)
        self.assertEqual(h.read(self.map["hp"], 2), b"\x34\x12")

    def test_original_save_untouched(self):
        before = hashlib.sha1(Path(self.save).read_bytes()).hexdigest()
        h = self.harness()
        h.run(60)
        h.steps("st")
        h.close()
        self.assertEqual(hashlib.sha1(Path(self.save).read_bytes()).hexdigest(), before)

    def test_old_binary_message(self):
        wd = tempfile.mkdtemp(dir=self.tmp)
        h = harnessio.Harness(self.stub("time.sleep(30)\n"), self.rom, None, wd, start_timeout=1.0)
        with self.assertRaises(harnessio.HarnessError) as cm:
            h.start()
        self.assertIn("rebuild", str(cm.exception))
        self.assertIsNotNone(h.proc.poll())

    def test_timeout_kills_process(self):
        body = ("first = sys.stdin.readline()\n"
                "tag = first.split()[1]\n"
                "print('SYNC ' + tag, flush=True)\n"
                "time.sleep(30)\n")
        wd = tempfile.mkdtemp(dir=self.tmp)
        h = harnessio.Harness(self.stub(body), self.rom, None, wd, timeout=1.0, start_timeout=2.0)
        h.start()
        with self.assertRaises(harnessio.HarnessError) as cm:
            h.cmd("run 1")
        self.assertIn("timed out", str(cm.exception))
        self.assertIsNotNone(h.proc.poll())

    def test_watch_report_parses(self):
        h = self.harness()
        h.run(60)
        h.watch([(self.map["tick"], self.map["tick"] + 2, "w"), (self.map["hp"], self.map["hp"] + 2, "r")])
        h.run(10)
        stats = {s.id: s for s in h.watch_report()}
        self.assertGreaterEqual(stats[0].writes, 9)
        self.assertEqual(stats[0].reads, 0)
        self.assertTrue(0x08000000 <= stats[0].write_pcs[0] < 0x09000000)
        self.assertEqual(stats[1].reads, 0)
        h.watch_clear()
        self.assertEqual(h.watch_report(), [])


if __name__ == "__main__":
    unittest.main()
