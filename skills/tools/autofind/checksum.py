"""Find a game's save checksum without knowing the game.

1. An oracle boots the game on a save and says whether the save was accepted: the RAM after boot must look like the
   unmodified save's boot, not like a boot without any save (a rejected save starts a new game).
2. `savekit.find_covered` flips single bits to learn which bytes the integrity check covers.
3. `savekit.solve_checksum` proposes recipes for those ranges; each one is proven by editing a covered byte, fixing
   the checksum with the recipe and checking that the oracle accepts the edited save.
"""
from __future__ import annotations

import os
import tempfile
from typing import Callable

import harnessio
import pipeline
import savekit
import scan
import scenario as scn_mod


class OracleError(Exception):
    pass


class Oracle:
    """accepts(view_bytes) -> True when the game boots the save as it booted the original."""

    def __init__(self, scn: scn_mod.Scenario, harness_bin: str, workdir: str | None = None, min_diff: int = 256,
                 on_boot: Callable[[], None] | None = None):
        self.scn, self.bin, self.min_diff, self.on_boot = scn, harness_bin, min_diff, on_boot
        self.workdir = workdir                  # where each boot's scratch directory goes (None: the system's temp)
        self.boots = 0
        raw = pipeline._read_save(scn)
        if raw is None:
            raise OracleError("the scenario has no game.save: nothing to find a checksum in")
        self.view = savekit.apply_layer(scn.save.view, savekit.apply_layer(scn.save.transform, raw))
        first = self._boot(self.view)
        if first is None:
            raise OracleError("the unmodified save does not reach the boot gate: check boot.steps / boot.ready")
        second = self._boot(self.view)
        self.stable = bytes(a == b for a, b in zip(first.data, second.data))     # bytes that did not change by themselves
        self.base = first
        blank = self._boot(None)
        if blank is None:
            # without a save the game never reaches the gate: the gate itself tells accepted from rejected
            self.threshold = 64
            return
        d_new = self._diff(blank)
        if d_new < self.min_diff:
            raise OracleError(f"booting without the save differs from booting with it in only {d_new} bytes: the boot "
                              f"steps do not reach a state where the save shows (need {self.min_diff})")
        self.threshold = d_new // 4

    def _boot(self, view: bytes | None):
        self.boots += 1
        if self.on_boot:
            self.on_boot()
        # one directory per boot, gone as soon as the dump is in memory: a search runs thousands of boots
        with tempfile.TemporaryDirectory(prefix="autofind-oracle-", dir=self.workdir) as wd:
            path = None
            if view is not None:
                path = os.path.join(wd, "in.sav")
                with open(path, "wb") as f:
                    f.write(savekit.apply_layer(self.scn.save.view, view, inverse=True))
            h = harnessio.Harness(self.bin, self.scn.game["rom"], path, os.path.join(wd, "h"))
            try:
                h.start()
                return pipeline._boot_only(h, self.scn)
            except harnessio.ReadyTimeout:
                return None
            finally:
                h.close()

    def _diff(self, other: scan.Dump) -> int:
        return sum(1 for a, b, ok in zip(self.base.data, other.data, self.stable) if ok and a != b)

    def accepts(self, view: bytes) -> bool:
        d = self._boot(view)
        return d is not None and self._diff(d) <= self.threshold


def discover(view: bytes, accepts: Callable[[bytes], bool], step: int | None = None, log=lambda m: None,
             samples: list | None = None) -> dict:
    """Covered ranges, recipe candidates and the recipes the game proved. Offsets are in view space.
    `samples`: other valid saves of the same game in the same view layout; a recipe must fit all of them,
    and they let a bytesum with any constant (and a field the probes stepped over) be found."""
    samples = samples or []
    step = step or max(0x100, len(view) // 64)
    spans = savekit.find_covered(view, accepts, step)
    log(f"covered ranges: {', '.join(f'0x{a:X}-0x{b:X}' for a, b in spans) or 'none'}")
    out = {"spans": spans, "candidates": [], "verified": [], "step": step}
    seen = set()

    def offer(r):
        key = repr(sorted(r.items(), key=lambda kv: kv[0]))
        if key not in seen and savekit.holds_in_all(r, samples):
            seen.add(key)
            out["candidates"].append(r)

    for lo, hi in spans:
        # the stored checksum is covered too (flipping it is rejected), so try the range without a field at either end
        for a, b in {(lo, hi), (lo, hi - 4), (lo, hi - 2), (lo + 4, hi), (lo + 2, hi)}:
            if b > a:
                for r in savekit.solve_checksum(view, a, b):
                    offer(r)
                if samples:
                    for r in savekit.solve_samples([view] + samples, [(a, b)]):
                        offer(r)
    if samples:
        log(f"{len(samples)} sample(s): a recipe has to fit every one of them")
    log(f"{len(out['candidates'])} recipe candidate(s) to prove")
    for r in out["candidates"]:
        if _proves(view, r, accepts, spans):
            out["verified"].append(r)
            log(f"proven: {r}")
    return out


def _proves(view: bytes, recipe: dict, accepts, spans: list) -> bool:
    """Edit covered bytes outside the checksum field, fix the checksum, expect the game to accept it twice."""
    try:
        at, size = savekit._field(view, recipe)
        lo, hi = recipe["range"]
    except (ValueError, KeyError):
        return False
    spots = [o for o in range(lo, hi) if not at <= o < at + size][:: max(1, (hi - lo) // 5)][:3]
    if not spots:
        return False
    for off in spots:
        mod = bytearray(view)
        mod[off] ^= 0x01
        fixed = savekit.fix_checksum(bytes(mod), recipe)
        if fixed == view or not accepts(fixed):
            return False
    return True
