"""Drives one long-lived gba-harness process: commands, sync, dumps, savestates, watch ranges."""
from __future__ import annotations

import importlib.util
import os
import queue
import shutil
import subprocess
import threading
import time
from dataclasses import dataclass, field
from pathlib import Path

import scan

_PLAY = Path(__file__).resolve().parents[1] / "harness" / "play.py"
_play_mod = None


def _play():
    global _play_mod
    if _play_mod is None:
        spec = importlib.util.spec_from_file_location("autofind_play", _PLAY)
        _play_mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(_play_mod)
    return _play_mod


class HarnessError(Exception):
    pass


class ReadyTimeout(HarnessError):
    """The game never reached its ready condition (for example it rejected an edited save)."""


@dataclass
class WatchStat:
    id: int
    reads: int
    writes: int
    read_pcs: list = field(default_factory=list)
    write_pcs: list = field(default_factory=list)


class Harness:
    def __init__(self, binary: str, rom: str, save: str | None, workdir: str, timeout: float = 120.0,
                 start_timeout: float = 5.0):
        self.binary, self.rom, self.save, self.workdir = binary, rom, save, workdir
        self.timeout, self.start_timeout = timeout, start_timeout
        self.proc: subprocess.Popen | None = None
        self.q: queue.Queue = queue.Queue()
        self.n = 0

    def __enter__(self) -> "Harness":
        self.start()
        return self

    def __exit__(self, *exc) -> None:
        self.close()

    def start(self) -> None:
        os.makedirs(self.workdir, exist_ok=True)
        rom = os.path.join(self.workdir, "game.gba")
        shutil.copyfile(self.rom, rom)
        if self.save:
            shutil.copyfile(self.save, os.path.join(self.workdir, "game.sav"))
        self.proc = subprocess.Popen([self.binary, rom], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.DEVNULL, text=True, cwd=self.workdir)
        threading.Thread(target=self._pump, args=(self.proc, self.q), daemon=True).start()
        try:
            self._roundtrip("", self.start_timeout)
        except HarnessError:
            self.close()
            raise HarnessError("harness is too old or not responding: rebuild with skills/tools/harness/build.sh")

    @staticmethod
    def _pump(proc, q) -> None:
        try:
            for ln in proc.stdout:
                q.put(ln.rstrip("\n"))
        except ValueError:
            pass
        q.put(None)

    def close(self) -> None:
        p = self.proc
        if p is None:
            return
        if p.poll() is None:
            p.kill()
        try:
            p.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass
        for s in (p.stdin, p.stdout):
            try:
                s.close()
            except Exception:
                pass

    def _roundtrip(self, text: str, timeout: float) -> list:
        if self.proc is None or self.proc.poll() is not None:
            raise HarnessError("harness is not running")
        self.n += 1
        tag = f"S{self.n}"
        try:
            self.proc.stdin.write((f"{text}\n" if text else "") + f"sync {tag}\n")
            self.proc.stdin.flush()
        except (BrokenPipeError, OSError):
            raise HarnessError("harness exited")
        out, deadline = [], time.monotonic() + timeout
        while True:
            try:
                ln = self.q.get(timeout=max(0.0, deadline - time.monotonic()))
            except queue.Empty:
                self.close()
                raise HarnessError(f"harness timed out after {timeout:g}s on: {(text.splitlines() or ["start"])[0][:60]}")
            if ln is None:
                raise HarnessError("harness exited")
            if ln == f"SYNC {tag}":
                return out
            out.append(ln)

    def cmd(self, line: str) -> list:
        """Send one or more harness command lines; return the output lines before the sync."""
        return self._roundtrip(line, self.timeout)

    def run(self, frames: int) -> None:
        self.cmd(f"run {frames}")

    def steps(self, text: str) -> list:
        """Run play.py-style steps (a, w60, hold:80:200, wr:..., dump:...); returns the harness output."""
        play = _play()
        out_dir = os.path.join(self.workdir, "out")
        os.makedirs(out_dir, exist_ok=True)
        try:
            cmds, _ = play.compile_steps(play.expand(text.split(), self.workdir), out_dir)
        except SystemExit as e:  # play.py exits on a bad step
            raise HarnessError(f"bad step in {text!r}: {e.code}")
        return self.cmd("\n".join(cmds)) if cmds else []

    def dump(self, name: str) -> scan.Dump:
        path = os.path.join(self.workdir, f"{name}.bin")
        self.cmd(f"dump {path}")
        return scan.Dump.load(path)

    def save_state(self, name: str) -> str:
        path = os.path.join(self.workdir, f"{name}.ss")
        self.cmd(f"ss {path}")
        return path

    def load_state(self, path: str) -> None:
        """Load a state. Note: the harness also takes the state's own save data."""
        if "LOADFAIL" in self.cmd(f"load {path}"):
            raise HarnessError(f"cannot load state {path}")

    def read(self, addr: int, n: int) -> bytes:
        if n == 0:
            return b""
        for ln in reversed(self.cmd(f"rd {addr:x} {n}")):
            if len(ln) == 2 * n and all(c in "0123456789abcdef" for c in ln):
                return bytes.fromhex(ln)
        raise HarnessError(f"no data read at {addr:#x}")

    def write(self, addr: int, value: int, width: int) -> None:
        self.cmd(f"wr {addr:x} {value:x} {width}")

    def watch(self, ranges: list) -> None:
        """Replace the watch ranges: (lo, hi, mode) with mode 'r', 'w' or 'rw'; ids are the list positions."""
        lines = ["wclear"] + [f"wset {i} {lo:x} {hi:x} {mode}" for i, (lo, hi, mode) in enumerate(ranges)]
        self.cmd("\n".join(lines))

    def watch_report(self) -> list:
        stats = []
        for ln in self.cmd("wreport"):
            if not ln.startswith("W "):
                continue
            parts = ln.split()
            st = WatchStat(int(parts[1]), int(parts[2]), int(parts[3]))
            if len(parts) > 4 and parts[4] != "-":
                for item in parts[4].split(","):
                    pc = int(item[1:].split(":")[0], 16)
                    (st.read_pcs if item[0] == "r" else st.write_pcs).append(pc)
            stats.append(st)
        return stats

    def watch_clear(self) -> None:
        self.cmd("wclear")

    def wait_ready(self, addr: int, width: int, equals: int, timeout_frames: int) -> int:
        used = 0
        while True:
            if int.from_bytes(self.read(addr, width), "little") == equals:
                return used
            if used >= timeout_frames:
                raise ReadyTimeout(f"{addr:#x} did not reach {equals} within {timeout_frames} frames")
            self.run(30)
            used += 30
