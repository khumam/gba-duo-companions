"""Harness protocol tests: sync, watch ranges, load/store/multiple hooks, old commands."""
from __future__ import annotations

import queue
import shutil
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

import support
import fixture_rom


class Proc:
    def __init__(self, binary: str, rom: str, save: bytes | None, workdir: str):
        shutil.copyfile(rom, Path(workdir) / "game.gba")
        if save is not None:
            (Path(workdir) / "game.sav").write_bytes(save)
        self.p = subprocess.Popen([binary, str(Path(workdir) / "game.gba")], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, cwd=workdir)
        self.n = 0
        self.q: queue.Queue = queue.Queue()
        threading.Thread(target=self._pump, daemon=True).start()

    def _pump(self):
        for ln in self.p.stdout:
            self.q.put(ln.rstrip("\n"))
        self.q.put(None)

    def line(self, timeout: float = 4.0) -> str:
        try:
            ln = self.q.get(timeout=timeout)
        except queue.Empty:
            raise AssertionError("harness gave no reply (old binary without the command?)")
        if ln is None:
            raise AssertionError("harness closed")
        return ln

    def send(self, *lines: str) -> list[str]:
        self.n += 1
        tag = f"T{self.n}"
        self.p.stdin.write("\n".join(lines) + f"\nsync {tag}\n")
        self.p.stdin.flush()
        out = []
        while True:
            ln = self.line()
            if ln == f"SYNC {tag}":
                return out
            out.append(ln)

    def hex(self, addr: int, n: int) -> bytes:
        lines = [x for x in self.send(f"rd {addr:x} {n}") if x and all(c in "0123456789abcdef" for c in x)]
        return bytes.fromhex(lines[-1])

    def close(self):
        self.p.kill()
        self.p.wait()
        self.p.stdin.close()
        self.p.stdout.close()


class HarnessTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = support.harness_binary()
        cls.tmp = tempfile.mkdtemp(prefix="autofind-h-")
        cls.rom = str(Path(cls.tmp) / "fx.gba")
        cls.map = fixture_rom.build_fixture(cls.rom)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def start(self, save: bytes | None = None) -> Proc:
        d = tempfile.mkdtemp(dir=self.tmp)
        pr = Proc(self.binary, self.rom, fixture_rom.make_save() if save is None else save, d)
        self.addCleanup(pr.close)
        return pr

    def test_sync_roundtrip(self):
        pr = self.start()
        pr.p.stdin.write("sync A1\n")
        pr.p.stdin.flush()
        self.assertEqual(pr.line(), "SYNC A1")

    def test_boot_loads_sram(self):
        pr = self.start()
        pr.send("run 120")
        self.assertEqual(pr.hex(self.map["hp"], 2), (120).to_bytes(2, "little"))
        self.assertEqual(pr.hex(self.map["gold"], 4), (1234).to_bytes(4, "little"))
        self.assertEqual(pr.hex(self.map["odd"], 2), (777).to_bytes(2, "little"))
        self.assertEqual(pr.hex(self.map["scene"], 1), b"\xff")

    def test_checksum_rejection(self):
        pr = self.start(fixture_rom.make_save(valid=False))
        pr.send("run 120")
        self.assertEqual(pr.hex(self.map["hp"], 2), b"\x00\x00")
        self.assertEqual(pr.hex(self.map["scene"], 1), b"\x00")

    def wreport(self, pr: Proc) -> dict[int, tuple[int, int, list[str]]]:
        res = {}
        for ln in pr.send("wreport"):
            if ln.startswith("W "):
                _, i, r, w, *rest = ln.split()
                res[int(i)] = (int(r), int(w), rest[0].split(",") if rest and rest[0] != "-" else [])
        return res

    def test_store_watch_counts_game_writes(self):
        pr = self.start()
        pr.send("run 60", f"wset 0 {self.map['tick']:x} {self.map['tick'] + 2:x} w", "run 10")
        r, w, pcs = self.wreport(pr)[0]
        self.assertGreaterEqual(w, 9)
        self.assertEqual(r, 0)
        self.assertTrue(pcs and pcs[0].startswith("w08"), pcs)

    def test_load_watch_only_when_select_held(self):
        pr = self.start()
        pr.send("run 60", f"wset 1 {self.map['hp']:x} {self.map['hp'] + 2:x} r", "run 30")
        self.assertEqual(self.wreport(pr)[1][0], 0)
        pr.send("keys 4 30", "keys 0 1")
        reads, _, pcs = self.wreport(pr)[1]
        self.assertGreaterEqual(reads, 25)
        self.assertTrue(pcs[0].startswith("r08"), pcs)

    def test_stm_is_counted(self):
        pr = self.start()
        pr.send("run 60", "wset 2 02000300 02000320 w", "keys 8 6", "keys 0 1", "run 10")
        self.assertGreaterEqual(self.wreport(pr)[2][1], 1)

    def test_wclear_stops_counting(self):
        pr = self.start()
        pr.send("run 60", f"wset 0 {self.map['tick']:x} {self.map['tick'] + 2:x} w", "run 10", "wclear", "run 10")
        self.assertEqual(self.wreport(pr), {})

    def test_old_commands_still_work(self):
        pr = self.start()
        pr.send("run 60", f"watch {self.map['tick']:x} {self.map['tick'] + 2:x}", "run 10")
        out = pr.send("wdump")
        self.assertTrue(any(ln.startswith("PC 08") for ln in out), out)
        pr.send("dump " + str(Path(self.tmp) / "d.bin"))
        self.assertEqual((Path(self.tmp) / "d.bin").stat().st_size, 0x48000)


if __name__ == "__main__":
    unittest.main()
