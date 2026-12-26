from __future__ import annotations

import contextlib
import io
import json
import os
import shutil
import tempfile
import unittest
from pathlib import Path

import support
import autofind
import fixture_rom
import savekit

FIELDS = """\
game: {rom: fx.gba, save: fx.sav}
boot:
  steps: "w60"
  ready: {addr: 0x03000010, type: u8, equals: 255, timeout: 600}
states:
  menu: {from: boot, hold: 0x4}
fields:
  - {name: hp, type: u16, known: 120, read_in: menu}
  - {name: gold, type: u32, known: 1234, read_in: menu}
  - {name: odd, type: u16, known: 777, read_in: menu}
"""


def call(*argv: str):
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = autofind.main(list(argv))
    return code, out.getvalue(), err.getvalue()


class CliTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-cli-")
        cls.map = fixture_rom.build_fixture(str(Path(cls.tmp) / "fx.gba"))
        Path(cls.tmp, "fx.sav").write_bytes(fixture_rom.make_save())

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def pack(self, scenario: str = FIELDS) -> str:
        pack = tempfile.mkdtemp(dir=self.tmp)
        for n in ("fx.gba", "fx.sav"):
            shutil.copyfile(Path(self.tmp) / n, Path(pack) / n)
        if scenario:
            Path(pack, "scenarios.yaml").write_text(scenario)
        return pack

    def test_init_creates_and_refuses_overwrite(self):
        pack = self.pack("")
        Path(pack, "manifest.json").write_text(json.dumps({"match": {"variants": [{"id": "us"}]}}))
        code, out, _ = call("init", pack, "--rom", str(Path(pack, "fx.gba")), "--save", str(Path(pack, "fx.sav")))
        self.assertEqual(code, 0)
        text = Path(pack, "scenarios.yaml").read_text()
        self.assertIn("variant: us", text)
        self.assertIn("sram32k", out)
        self.assertIn("fx.gba", text)
        import scenario
        scenario.load(os.path.join(pack, "scenarios.yaml"))         # the template itself must be loadable
        before = text
        code, _, err = call("init", pack)
        self.assertEqual(code, 2)
        self.assertIn("already exists", err)
        self.assertEqual(Path(pack, "scenarios.yaml").read_text(), before)

    def test_run_fixture_end_to_end(self):
        pack = self.pack()
        code, out, err = call("run", pack, "--harness", self.binary)
        self.assertEqual(code, 0, err)
        self.assertEqual(out.count(": proven"), 3)
        md = Path(pack, "art", "harness", "autofind", "autofind-report.md").read_text()
        self.assertEqual(md.count(": proven\n"), 3)
        frag = json.loads(Path(pack, "art", "harness", "autofind", "gamedata.fragment.json").read_text())
        self.assertEqual(sorted(frag["ram"]), ["gold", "hp", "odd"])
        self.assertEqual(frag["ram"]["gold"]["type"], "u32")
        code, again, _ = call("report", pack)
        self.assertEqual(code, 0)
        self.assertEqual(again, md)
        self.assertEqual(out, md)

    def test_run_strict_exit_code(self):
        pack = self.pack(FIELDS.replace("known: 777", "known: 31337"))
        code, _, _ = call("run", pack, "--harness", self.binary)
        self.assertEqual(code, 0)
        code, out, _ = call("run", pack, "--harness", self.binary, "--strict")
        self.assertEqual(code, 1)
        self.assertIn("not-found", out)

    def test_fields_option_limits_run(self):
        pack = self.pack()
        code, out, _ = call("run", pack, "--harness", self.binary, "--fields", "odd")
        self.assertEqual(code, 0)
        self.assertIn("## odd: proven", out)
        self.assertNotIn("## hp", out)

    def test_scenario_error_exit_2(self):
        code, _, err = call("run", self.pack(""), "--harness", self.binary)
        self.assertEqual(code, 2)
        self.assertIn("scenarios.yaml", err)
        code, _, err = call("run", self.pack("fields:\n\t- name: x\n"), "--harness", self.binary)
        self.assertEqual(code, 2)
        self.assertIn("line", err)

    def test_old_harness_message_exit_2(self):
        stub = Path(self.tmp) / "mute.py"
        stub.write_text("#!/usr/bin/env python3\nimport sys, time\ntime.sleep(30)\n")
        stub.chmod(0o755)
        pack = self.pack()
        import harnessio
        orig = harnessio.Harness.__init__

        def quick(self, *a, **k):
            k["start_timeout"] = 1.0
            orig(self, *a, **k)
        harnessio.Harness.__init__ = quick
        try:
            code, _, err = call("run", pack, "--harness", str(stub))
        finally:
            harnessio.Harness.__init__ = orig
        self.assertEqual(code, 2)
        self.assertIn("rebuild", err)

    def test_export_merges_into_gamedata(self):
        pack = self.pack()
        self.assertEqual(call("run", pack, "--harness", self.binary)[0], 0)
        code, out, _ = call("export", pack)
        self.assertEqual(code, 0)
        gd = json.loads(Path(pack, "gamedata.json").read_text())
        self.assertEqual(sorted(gd["ram"]), ["gold", "hp", "odd"])
        self.assertEqual(gd["ram"]["hp"]["addr"], f"0x{self.map['hp']:08X}")
        self.assertIn("hp", out)

    def test_export_without_report_is_an_error(self):
        code, _, err = call("export", self.pack())
        self.assertEqual(code, 2)
        self.assertIn("run", err)

    def test_sav_patch_refuses_same_path(self):
        p = Path(self.tmp) / "p.sav"
        p.write_bytes(bytes(32768))
        code, _, err = call("sav", "patch", str(p), str(p), "--at", "4", "--value", "5", "--width", "2")
        self.assertEqual(code, 2)
        self.assertIn("differ", err)
        self.assertEqual(p.read_bytes(), bytes(32768))
        out_path = Path(self.tmp) / "p2.sav"
        code, _, _ = call("sav", "patch", str(p), str(out_path), "--at", "4", "--value", "5", "--width", "2",
                          "--fix-checksum", json.dumps({"type": "sum16", "range": [0, 0x1E], "at": 0x1E}))
        self.assertEqual(code, 0)
        data = out_path.read_bytes()
        self.assertEqual(data[4:6], b"\x05\x00")
        self.assertTrue(savekit.check_checksum(data, {"type": "sum16", "range": [0, 0x1E], "at": 0x1E}))

    def test_sav_inspect_find_diff_swap_markers(self):
        p = Path(self.tmp) / "i.sav"
        raw = bytearray(32768)
        raw[0x28:0x2D] = b"Djang"
        raw[0x100:0x102] = (777).to_bytes(2, "little")
        p.write_bytes(bytes(raw))
        code, out, _ = call("sav", "inspect", str(p))
        self.assertEqual(code, 0)
        self.assertIn("sram32k", out)
        self.assertIn("Djang", out)
        code, out, _ = call("sav", "find", str(p), "777", "--width", "2")
        self.assertIn("0x100", out)
        q = Path(self.tmp) / "i2.sav"
        call("sav", "patch", str(p), str(q), "--at", "0x100", "--value", "778", "--width", "2")
        code, out, _ = call("sav", "diff", str(p), str(q))
        self.assertIn("0x100", out)
        sw = Path(self.tmp) / "sw.sav"
        self.assertEqual(call("sav", "swap8", str(p), str(sw))[0], 0)
        self.assertEqual(sw.read_bytes(), savekit.swap8(bytes(raw)))
        mk = Path(self.tmp) / "mk.sav"
        self.assertEqual(call("sav", "markers", str(p), str(mk), "--lo", "0", "--hi", "64")[0], 0)
        self.assertEqual(mk.read_bytes()[2:4], savekit.tag(1).to_bytes(2, "little"))

    def test_sav_find_in_swapped_view(self):
        p = Path(self.tmp) / "v.sav"
        raw = bytearray(64)
        raw[8:10] = (5000).to_bytes(2, "little")
        p.write_bytes(savekit.swap8(bytes(raw)))             # the file holds the block-reversed bytes
        code, out, _ = call("sav", "find", str(p), "5000", "--width", "2")
        self.assertNotIn("0x8 ", out + " ")
        code, out, _ = call("sav", "find", str(p), "5000", "--width", "2", "--view", "swap8")
        self.assertIn("0x8 u16", out)

    def test_unknown_command_and_missing_file(self):
        code, _, err = call("sav", "inspect", str(Path(self.tmp) / "nope.sav"))
        self.assertEqual(code, 2)
        self.assertIn("nope.sav", err)


if __name__ == "__main__":
    unittest.main()
