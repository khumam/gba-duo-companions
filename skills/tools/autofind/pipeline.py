"""Search stages: prepare, boot, noise, values, rounds (part 1); sav sentinel, liveness, run (part 2)."""
from __future__ import annotations

import os
import shutil
import tempfile
from dataclasses import dataclass, field

import harnessio
import ramap
import report as report_mod
import savekit
import scan
import scenario as scn_mod
import verdict as verdict_mod

WIDTH = {"u8": 1, "u16": 2, "u32": 4}
CAP = 5000
LIVE_MAX = 64          # liveness is measured only for fields with at most this many candidates
BATCH = 150            # sentinel candidates per boot (a u8 has room for 222)
ROM_LO, ROM_HI = 0x08000000, 0x09FFFFFF
REJECT = "save-rejected: the game rejected the edited save: add a checksum recipe under save.checksum"
KNOWN_STRONG = 8       # a known value that matches more addresses than this is only weak identity
NEAR_MIN = 20          # group_near only trims fields that still have more candidates than this
ROUNDTRIP_MAX = 40     # addresses written per in-game Save
ROUNDTRIP_RUNS = 10    # in-game Saves per run (a chunk that stops the Save is halved and retried)
STRIDE_MIN = 3         # distinct field pairs one distance apart before it counts as a record stride
STRIDE_MAX = 0x1000    # largest record size looked for
STRIDE_MULTIPLES = (1,)        # partners must be this many records away (adjacent records only: A62 vs C4E is 3 away)
SHIFT_MIN = 3          # distinct saved/unsaved pairs needed to trust a live -> mirror distance


class PipelineError(Exception):
    pass


@dataclass
class FieldState:
    cands: dict = field(default_factory=dict)      # addr -> value in the boot dump
    width: int | None = None
    notes: list = field(default_factory=list)
    identity: dict = field(default_factory=dict)   # addr -> set of identity tokens
    live: dict = field(default_factory=dict)       # addr -> set of liveness tokens
    stable: dict = field(default_factory=dict)     # addr -> bool


@dataclass
class Session:
    scn: scn_mod.Scenario
    harness: harnessio.Harness
    workdir: str
    harness_bin: str
    prepared_save: str | None = None
    states: dict = field(default_factory=dict)
    boot_dump: scan.Dump | None = None
    volatile: set = field(default_factory=set)
    fields: dict = field(default_factory=dict)
    sav_map: dict = field(default_factory=dict)
    ram_map: object = None                         # ramap.MapHit: where the save sits in RAM
    ram_note: str | None = None
    stride: int | None = None                      # distance between repeated records (party members, slots)
    shift: int | None = None                       # live -> saved-mirror distance learned from the round trip
    extra: list = field(default_factory=list)      # more harnesses (sentinel boot) to close

    def close(self) -> None:
        for h in [self.harness] + self.extra:
            h.close()


def _read_save(scn: scn_mod.Scenario) -> bytes | None:
    path = scn.game.get("save")
    if not path:
        return None
    try:
        with open(path, "rb") as f:
            data = f.read()
    except OSError as e:
        raise PipelineError(f"cannot read save {path}: {e.strerror or e}")
    if not data:
        raise PipelineError(f"save file is empty: {path}")
    return data


def prepare(scn: scn_mod.Scenario, scn_path: str, workdir: str, harness_bin: str) -> Session:
    rom = scn.game["rom"]
    if not os.path.isfile(rom):
        raise PipelineError(f"ROM not found: {rom}")
    os.makedirs(workdir, exist_ok=True)
    data = _read_save(scn)
    save_path = None
    if data is not None:
        data = savekit.apply_layer(scn.save.transform, data)
        save_path = os.path.join(workdir, "prepared.sav")
        with open(save_path, "wb") as f:
            f.write(data)
    h = harnessio.Harness(harness_bin, rom, save_path, os.path.join(workdir, "main"))
    h.start()
    s = Session(scn, h, workdir, harness_bin, save_path)
    for f in scn.fields:
        s.fields[f.name] = FieldState()
    return s


def _state_order(scn: scn_mod.Scenario) -> list:
    done, order = {"boot"}, []
    pending = dict(scn.states)
    while pending:
        for name in [n for n, st in pending.items() if st.from_ in done]:
            order.append(name)
            done.add(name)
            del pending[name]
    return order


def boot(s: Session) -> None:
    b = s.scn.boot
    if b.steps:
        s.harness.steps(b.steps)
    if b.ready:
        s.harness.wait_ready(b.ready.addr, WIDTH[b.ready.type], b.ready.equals, b.ready.timeout)
    s.states["boot"] = s.harness.save_state("boot")
    for name in _state_order(s.scn):
        st = s.scn.states[name]
        s.harness.load_state(s.states[st.from_])
        if st.steps:
            s.harness.steps(st.steps)
        s.states[name] = s.harness.save_state(name)


def measure_noise(s: Session) -> None:
    s.harness.load_state(s.states["boot"])
    a = s.harness.dump("noise_a")
    s.harness.run(60)
    b = s.harness.dump("noise_b")
    s.boot_dump = a
    s.volatile = scan.volatile(a, b)


def _widths(f: scn_mod.Field) -> list:
    return [4, 2, 1] if f.type == "auto" else [WIDTH[f.type]]


def _in_range(f: scn_mod.Field, v: int) -> bool:
    return f.range is None or f.range[0] <= v <= f.range[1]


def _all_positions(d: scan.Dump, width: int) -> dict:
    out = {}
    for lo, hi in ((scan.IW_SIZE, scan.DUMP_SIZE), (0, scan.IW_SIZE)):
        for off in range(lo, hi - width + 1):
            out[d.bus(off)] = int.from_bytes(d.data[off:off + width], "little")
    return out


def search_values(s: Session) -> None:
    d = s.boot_dump
    for f in s.scn.fields:
        st = s.fields[f.name]
        if f.known is None:
            continue
        if not _in_range(f, f.known):
            st.notes.append(f"known {f.known} is outside range {list(f.range)}")
            continue
        for w in _widths(f):
            if f.known >= 1 << (8 * w):
                continue
            try:
                c = scan.equal_cands(d, f.known, w, CAP)
            except scan.TooManyCandidates as e:
                if "too-many-candidates" not in st.notes:
                    st.notes.append("too-many-candidates")
                st.notes.append(f"u{8 * w}: {e.count} addresses hold {f.known}; add probes or a rarer known value")
                continue
            c = scan.drop_volatile(c, w, s.volatile)
            if c:
                st.cands, st.width = c, w
                token = "known" if len(c) <= KNOWN_STRONG else "known-weak"
                st.identity = {a: {token} for a in c}
                break
    # fields whose candidates are many get trimmed by closeness to other fields' candidates
    by = {n: sorted(st.cands) for n, st in s.fields.items() if st.cands}
    if len(by) > 1:
        near = scan.group_near(by)
        for n, addrs in near.items():
            st = s.fields[n]
            if len(st.cands) > NEAR_MIN and addrs:
                st.cands = {a: st.cands[a] for a in addrs}
                st.identity = {a: st.identity[a] for a in addrs}


def search_rounds(s: Session) -> None:
    for f in s.scn.fields:
        if not f.probes:
            continue
        st = s.fields[f.name]
        if f.known is not None and not st.cands:
            continue                              # known search already failed; probes cannot revive it
        width = st.width or (WIDTH[f.type] if f.type != "auto" else None)
        if width is None:
            st.notes.append("probe-only fields need an explicit type (u8, u16 or u32)")
            continue
        start = f.read_in or "boot"
        positions = set(st.cands) if st.cands else set(_all_positions(s.boot_dump, width))
        positions = {a for a in positions if a not in s.volatile}
        if f.known is None and f.range:
            positions = {a for a in positions if _in_range(f, s.boot_dump.read(a, width))}
        for p in f.probes:
            s.harness.load_state(s.states[start])
            before = s.harness.dump("probe_before")
            s.harness.steps(p.steps)
            after = s.harness.dump("probe_after")
            cur = {a: before.read(a, width) for a in positions}
            kept = scan.narrow(cur, after, width, p.is_, p.value, p.delta)
            positions = set(kept)
            if not positions:
                break
        if len(positions) > CAP:
            st.notes.append("too-many-candidates")
            st.notes.append(f"probes left {len(positions)} addresses; add a sharper probe")
            st.cands, st.identity = {}, {}
            continue
        st.width = width
        st.cands = {a: s.boot_dump.read(a, width) for a in sorted(positions)}
        st.identity = {a: set(st.identity.get(a, set())) | {"rounds"} for a in st.cands}


# ---- part 2: .sav sentinels, liveness, run -------------------------------------------------------------------

def _apply_view(kind: str, data: bytes, inverse: bool = False) -> bytes:
    """Convert between the game-ready save file and the order its values are stored in (`inverse` goes back)."""
    try:
        return savekit.apply_layer(kind, data, inverse)
    except ValueError as e:
        raise ValueError(f"unknown save view {kind!r}: {e}") from None


def _prepared_bytes(s: Session) -> bytes | None:
    if not s.prepared_save:
        return None
    with open(s.prepared_save, "rb") as f:
        return f.read()


def _pick_value(f: scn_mod.Field, i: int, width: int, used: set, shift: int = 0) -> int:
    """A value for candidate i: inside the field's range when it has one (the game may clamp), distinct from the
    others of this boot and from the known value; otherwise a unique sentinel pattern. `shift` gives the second
    confirmation boot different values."""
    cap = 1 << (8 * width)
    if f.range:
        lo, hi = f.range
        span = hi - lo + 1
        for k in range(span):
            v = lo + (i * 7 + 3 + shift * 11 + k) % span
            if v < cap and v not in used and v != f.known:
                used.add(v)
                return v
    room = 222 if width == 1 else 0x4000
    n = (i + shift * 101) % room
    v = savekit.sentinel(n, width)
    while v in used:
        n = (n + 1) % room
        v = savekit.sentinel(n, width)
    used.add(v)
    return v


def _boot_only(h: harnessio.Harness, scn: scn_mod.Scenario) -> scan.Dump:
    if scn.boot.steps:
        h.steps(scn.boot.steps)
    r = scn.boot.ready
    if r:
        h.wait_ready(r.addr, WIDTH[r.type], r.equals, r.timeout)
    return h.dump("boot_only")


def _sentinel_boot(s: Session, data: bytes, batch: list, n: int, shift: int = 0):
    """Patch one sentinel per item, boot a fresh harness on it. Returns [(addrs, value)] or None if rejected."""
    patched, used, vals = data, set(), []
    for i, (f, off, w) in enumerate(batch):
        v = _pick_value(f, i, w, used, shift)
        vals.append(v)
        patched = savekit.patch(patched, off, v, w)
    for recipe in s.scn.save.checksum:
        patched = savekit.fix_checksum(patched, recipe)
    path = os.path.join(s.workdir, f"sentinel{n}_{shift}.sav")
    with open(path, "wb") as fh:
        fh.write(_apply_view(s.scn.save.view, patched, inverse=True))
    h = harnessio.Harness(s.harness_bin, s.scn.game["rom"], path, os.path.join(s.workdir, f"sentinel{n}_{shift}"))
    try:
        h.start()
        d = _boot_only(h, s.scn)
    except harnessio.ReadyTimeout:
        return None
    finally:
        h.close()
    out = []
    for (f, off, w), v in zip(batch, vals):
        addrs = [a for a in d.find(v, w) if a not in s.volatile and s.boot_dump.read(a, w) != v]
        out.append((addrs, v))
    if not any(a for a, _ in out):
        return None
    return out


def search_sav(s: Session) -> None:
    sav_fields = [f for f in s.scn.fields if f.sav]
    if not sav_fields:
        return
    data = _prepared_bytes(s)
    if data is not None:
        data = _apply_view(s.scn.save.view, data)      # offsets, sentinels and checksums are all in view space
    items = []
    for f in sav_fields:
        st = s.fields[f.name]
        if data is None:
            st.notes.append("sav search needs game.save in the scenario")
            continue
        widths = [st.width] if st.width else _widths(f)
        off = f.sav.get("offset")
        if isinstance(off, int):
            items.append((f, off, widths[0]))
            continue
        for w in widths:
            if f.known is None or f.known >= 1 << (8 * w):
                continue
            offs = savekit.find_value(data, f.known, w)
            if offs:
                items += [(f, o, w) for o in offs[:BATCH]]
                break
        else:
            st.notes.append(f"known value {f.known} not found in the save (encoded or computed there?): RAM search only")
    batches = []
    for it in items:
        for b in batches:
            if len(b) < BATCH and all(it[1] + it[2] <= o or o + w <= it[1] for _, o, w in b):
                b.append(it)
                break
        else:
            batches.append([it])
    per_field: dict = {}
    for n, batch in enumerate(batches):
        res = _sentinel_boot(s, data, batch, n, 0)
        if res is not None:                            # a second boot with other values confirms each address
            res2 = _sentinel_boot(s, data, batch, n, 1)
            res = None if res2 is None else [(sorted(set(a1) & set(a2)), v1) for (a1, v1), (a2, _) in zip(res, res2)]
            if res is not None and not any(a for a, _ in res):
                res = None
        for k, (f, off, w) in enumerate(batch):
            if res is None:
                per_field.setdefault(f.name, None)
                continue
            addrs, _ = res[k]
            s.sav_map[off] = sorted(set(s.sav_map.get(off, [])) | set(addrs))
            cur = per_field.get(f.name) or {}
            for a in addrs:
                cur[a] = w
            per_field[f.name] = cur
    for name, found in per_field.items():
        st = s.fields[name]
        if found is None or not found:
            if found is None:
                st.notes.append(REJECT)
                st.cands, st.identity = {}, {}
            else:
                st.notes.append("no sentinel from the save showed up in RAM")
            continue
        width = next(iter(found.values()))
        if st.cands and st.width == width:
            both = {a: v for a, v in st.cands.items() if a in found}
            if both:
                for a in both:
                    st.identity[a] = set(st.identity.get(a, set())) | {"sentinel"}
                st.cands = both
                st.identity = {a: st.identity[a] for a in both}
                continue
            st.notes.append("known value and save sentinel point at different addresses; kept the sentinel ones")
        st.width = width
        st.cands = {a: s.boot_dump.read(a, width) for a in sorted(found)}
        st.identity = {a: {"sentinel"} for a in st.cands}


# ---- the save's copy in RAM, and the game saving by itself ------------------------------------------------------

def find_ram_map(s: Session) -> None:
    """Where does the game keep a copy of the save in RAM? Given in save.ram, or found by matching the booted RAM."""
    s.ram_map, s.ram_note = None, None
    spec = s.scn.save.ram
    if spec is None:
        return
    if isinstance(spec, dict):
        s.ram_map = ramap.MapHit(s.scn.save.view, spec["offset"], spec["addr"], spec["length"], 0, 0)
        return
    data = _prepared_bytes(s)
    if data is None:
        return
    layers = tuple(dict.fromkeys((s.scn.save.view, "none", "swap8", "swap16")))
    hits = ramap.find_map(data, s.boot_dump, layers)
    pick = ramap.best(hits)
    if pick is None:
        if hits:
            where = ", ".join(f"0x{h.addr:08X}" for h in hits[:4])
            s.ram_note = (f"the save has {len(hits)} copies in RAM ({where}): ram map not used; pick one with "
                          f"save.ram: {{offset, addr, length}}")
        return
    if pick.layer != s.scn.save.view:
        s.ram_note = (f"the game keeps its save in RAM as {pick.layer} but save.view is {s.scn.save.view}: "
                      f"set save.view to {pick.layer}")
        return
    s.ram_map = pick


def _mapped(s: Session, off: int, width: int):
    m = s.ram_map
    a = None if m is None else m.addr_of(off)
    return a if a is not None and m.addr_of(off + width - 1) is not None else None


def seed_from_map(s: Session) -> None:
    """A known value that matched too many RAM addresses: take the ones the save's own copy in RAM holds instead."""
    data = _prepared_bytes(s)
    if s.ram_map is None or data is None:
        return
    view = _apply_view(s.scn.save.view, data)
    for f in s.scn.fields:
        st = s.fields[f.name]
        if f.known is None or st.cands or "too-many-candidates" not in st.notes:
            continue
        for w in _widths(f):
            if f.known >= 1 << (8 * w):
                continue
            found = {}
            for off in savekit.find_value(view, f.known, w):
                a = _mapped(s, off, w)
                if a is not None and a not in s.volatile and s.boot_dump.read(a, w) == f.known:
                    found[a] = f.known
            if found:
                st.cands, st.width = found, w
                st.identity = {a: {"known-weak"} for a in found}
                st.notes = [n for n in st.notes if n != "too-many-candidates"]
                st.notes.append(f"{len(found)} candidate(s) seeded from the save copy in RAM "
                                f"(the known value matched too many addresses)")
                break


def _fresh(f: scn_mod.Field, i: int, width: int, used: set, avoid: bytes) -> int:
    """A sentinel value that the saved file did not hold before (so seeing it there means something)."""
    for shift in range(40):
        trial = set(used)
        v = _pick_value(f, i, width, trial, shift)
        if width == 1 or avoid.find(v.to_bytes(width, "little")) < 0:
            used.add(v)
            return v
    used.add(v)
    return v


def _roundtrip_chunks(s: Session, items: list) -> list:
    chunks = []
    for it in items:
        _, addr, w = it
        for ch in chunks:
            if len(ch) < ROUNDTRIP_MAX and all(addr + w <= a or a + ww <= addr for _, a, ww in ch):
                ch.append(it)
                break
        else:
            chunks.append([it])
    return chunks


def search_roundtrip(s: Session) -> None:
    """Write distinct values into every candidate, let the game save by itself (save.menu), read the file it wrote:
    a value that shows up in the file proves the address is saved state, and needs no checksum from us."""
    if s.scn.save.menu is None or _prepared_bytes(s) is None:
        return
    items = []
    for f in sorted(s.scn.fields, key=lambda f: len(s.fields[f.name].cands)):      # few candidates first
        st = s.fields[f.name]
        if st.cands and st.width:
            addrs = sorted(st.cands, key=lambda a: (s.ram_map is None or s.ram_map.offset_of(a) is None, a))
            items += [(f, a, st.width) for a in addrs]
    _roundtrip(s, items)


def _roundtrip(s: Session, items: list) -> None:
    menu = s.scn.save.menu
    data = _prepared_bytes(s)
    orig = _apply_view(s.scn.save.view, data)
    if not items:
        return
    chunks = _roundtrip_chunks(s, items)
    hits: dict = {}
    wrote = {f.name: None for f, _, _ in items}
    queue, runs = list(chunks), 0
    while queue and runs < ROUNDTRIP_RUNS:
        chunk = queue.pop(0)
        runs += 1
        s.harness.load_state(s.states[menu.from_])
        used, vals = set(), []
        for i, (f, addr, w) in enumerate(chunk):
            v = _fresh(f, i, w, used, orig)
            vals.append(v)
        s.harness.cmd("\n".join(f"wr {a + k:x} {b:x} 1" for (_, a, w), v in zip(chunk, vals)
                               for k, b in enumerate(_bytes_of(v, w))))
        s.harness.steps(menu.steps)
        s.harness.run(30)
        try:
            with open(os.path.join(s.harness.workdir, "game.sav"), "rb") as fh:
                raw = fh.read()
        except OSError:
            raw = data
        saved = raw != data
        for f, _, _ in chunk:
            wrote[f.name] = bool(wrote[f.name]) or saved
        if not saved:
            # the written values may have upset the game before it saved: try each half on its own
            if len(chunk) > 1:
                half = len(chunk) // 2
                queue[:0] = [chunk[:half], chunk[half:]]
            continue
        view = savekit.read_view(raw, s.scn.save.view)
        for (f, addr, w), v in zip(chunk, vals):
            pat = v.to_bytes(w, "little")
            expect = s.ram_map.offset_of(addr) if s.ram_map else None
            if expect is not None:
                offs = [expect] if view[expect:expect + w] == pat else []
            else:
                offs, i = [], view.find(pat)
                while i >= 0 and len(offs) <= 4:
                    if orig[i:i + w] != pat:
                        offs.append(i)
                    i = view.find(pat, i + 1)
                offs = offs if len(offs) <= 3 else []
            if offs:
                strong = f.known is not None and any(int.from_bytes(orig[o:o + w], "little") == f.known for o in offs)
                hits.setdefault(f.name, {})[addr] = strong
                for o in offs:
                    s.sav_map[o] = sorted(set(s.sav_map.get(o, [])) | {addr})
    for f in s.scn.fields:
        st = s.fields[f.name]
        if f.name not in wrote or not st.cands:
            continue
        if wrote[f.name] is False:
            st.notes.append("the Save steps did not change the save file: check save.menu, or the values written "
                            "stop the game from saving")
        elif f.name in hits:
            found = hits[f.name]
            # candidates that never reach the file stay: the game may save from a mirror and play on another copy
            for a in found:
                st.identity[a] = set(st.identity.get(a, set())) | {"sentinel" if found[a] else "saved"}
        elif wrote[f.name]:
            st.notes.append("no value written to a candidate reached the saved file: the game computes this value "
                            "when it saves, or the candidates are not it")
    if queue:
        for f, _, _ in [i for ch in queue for i in ch]:
            note = f"too many candidates for the Save round trip (stopped after {ROUNDTRIP_RUNS} Saves)"
            if note not in s.fields[f.name].notes:
                s.fields[f.name].notes.append(note)


def learn_shift(fields: dict):
    """Games often save from a copy a fixed distance from the variable they play on (Boktai: +0x800). Pairs of an
    address that reached the file and one that did not give that distance. -> (delta, pairs) or None."""
    pairs = set()
    for st in fields.values():
        saved = [a for a, t in st.identity.items() if t & {"sentinel", "saved"}]
        if not saved:
            continue
        pairs |= {(n, m) for n in st.cands if n not in saved for m in saved}
    votes: dict = {}
    for n, m in pairs:
        votes[m - n] = votes.get(m - n, 0) + 1
    ranked = sorted(votes.items(), key=lambda kv: -kv[1])
    if not ranked or ranked[0][1] < SHIFT_MIN or (len(ranked) > 1 and ranked[1][1] * 2 > ranked[0][1]):
        return None
    return ranked[0]


def narrow_by_shift(st: FieldState, delta: int) -> int:
    """In a field whose values reach the file, an unsaved copy only counts when its saved partner sits `delta` above
    it: the partner is what the game saves, this is the variable it plays on. Returns how many were dropped."""
    saved = {a for a, t in st.identity.items() if t & {"sentinel", "saved"}}
    if not saved:
        return 0
    drop = [a for a in st.cands if a not in saved and a + delta not in saved]
    for a in st.cands:
        if a not in saved and a + delta in saved:
            st.identity[a] = set(st.identity.get(a, set())) | {"mirrored"}
    for a in drop:
        del st.cands[a]
        st.identity.pop(a, None)
    return len(drop)


def shift_seeds(d: scan.Dump, value: int, width: int, delta: int) -> list:
    out = []
    for a in d.find(value, width):
        try:
            if d.read(a + delta, width) == value:
                out.append(a)
        except ValueError:
            continue
    return out


def search_mirror(s: Session) -> None:
    """Use the live/mirror distance the round trip revealed: drop unsaved strays, and give fields that matched
    thousands of addresses only the pairs that sit that far apart, then prove those through the Save too."""
    found = learn_shift(s.fields)
    if found is None:
        return
    delta, votes = found
    s.shift = delta
    label = f"live/mirror distance {'+' if delta >= 0 else '-'}0x{abs(delta):X} ({votes} pairs reached the save)"
    for st in s.fields.values():
        dropped = narrow_by_shift(st, delta) if st.cands else 0
        if dropped:
            st.notes.append(f"{label}: dropped {dropped} copy(ies) that are neither saved nor mirrored")
    items, nearby = [], {n: sorted(st.cands) for n, st in s.fields.items() if st.cands}
    for f in s.scn.fields:
        st = s.fields[f.name]
        if f.known is None or st.cands or "too-many-candidates" not in st.notes:
            continue
        for w in _widths(f):
            if f.known >= 1 << (8 * w):
                continue
            live = [a for a in shift_seeds(s.boot_dump, f.known, w, delta) if a not in s.volatile]
            if len(live) * 2 > ROUNDTRIP_MAX * ROUNDTRIP_RUNS and nearby:
                live = scan.group_near({**nearby, f.name: live}).get(f.name, live)
            if not live:
                continue
            addrs = sorted(set(live) | {a + delta for a in live})
            st.cands, st.width = {a: f.known for a in addrs}, w
            st.identity = {a: {"known-weak"} for a in addrs}
            st.notes = [n for n in st.notes if n != "too-many-candidates" and not n.startswith(("u8:", "u16:", "u32:"))]
            st.notes.append(f"{label}: {len(live)} pair(s) of {f.known} that far apart")
            items += [(f, a, w) for a in addrs]
            break
    if items:
        _roundtrip(s, items)
        for f, _, _ in items:
            narrow_by_shift(s.fields[f.name], delta)


def learn_stride(anchors: dict):
    """Lists of characters, items or enemies repeat one struct at a fixed distance. Fields already pinned to one
    address (anchors: name -> address) pairwise show it: the same distance between several field pairs.
    -> (stride, pairs) or None."""
    votes: dict = {}
    names = sorted(anchors)
    for i, x in enumerate(names):
        for y in names[i + 1:]:
            d = abs(anchors[x] - anchors[y])
            if 0 < d <= STRIDE_MAX:
                votes[d] = votes.get(d, 0) + 1
    ranked = sorted(votes.items(), key=lambda kv: -kv[1])
    if not ranked or ranked[0][1] < STRIDE_MIN or (len(ranked) > 1 and ranked[1][1] >= ranked[0][1]):
        return None
    return ranked[0]


def narrow_by_stride(fields: dict, stride: int, skip=()) -> int:
    """Between two still-ambiguous fields (say the levels of two party members) a candidate needs a partner one stride
    away in the other field. Drops the rest when some candidate has a partner. Returns how many."""
    open_ = {n: st for n, st in fields.items() if len(st.cands) > 1 and n not in skip}
    gaps = {stride * k for k in STRIDE_MULTIPLES}
    keep = {}
    for n, st in open_.items():
        others = [b for m, o in open_.items() if m != n for b in o.cands]
        keep[n] = {a for a in st.cands if any(abs(a - b) in gaps for b in others)}
    dropped = 0
    for n, st in open_.items():
        if not keep[n]:
            continue
        for a in [a for a in st.cands if a not in keep[n]]:
            del st.cands[a]
            st.identity.pop(a, None)
            dropped += 1
        token = "strided-unique" if len(st.cands) == 1 else "strided"
        for a in st.cands:
            st.identity[a] = set(st.identity.get(a, set())) | {token, "strided"}
    return dropped


def search_stride(s: Session) -> None:
    """After liveness: fields proven to one address (no mirrors) reveal the record stride; fields still open are
    narrowed by it and may then be proven by the final verdict."""
    anchors = {n: v.addr for n, v in _verdicts(s, []).items() if v.status == "proven" and v.addr is not None and not v.mirrors}
    found = learn_stride(anchors)
    if found is None:
        return
    stride, votes = found
    s.stride = stride
    before = {n: len(st.cands) for n, st in s.fields.items()}
    narrow_by_stride(s.fields, stride, skip=set(anchors))
    for n, st in s.fields.items():
        if len(st.cands) < before[n]:
            st.notes.append(f"records repeat every 0x{stride:X} ({votes} field pairs): kept {len(st.cands)} of "
                            f"{before[n]} candidates that have a partner one record away in another field")


def _bytes_of(value: int, width: int) -> list:
    return list(value.to_bytes(width, "little"))


def _write_value(h: harnessio.Harness, addr: int, value: int, width: int) -> None:
    for k, b in enumerate(_bytes_of(value, width)):      # byte by byte: 16/32-bit writes at odd addresses misplace
        h.write(addr + k, b, 1)


def _alt_values(f: scn_mod.Field, cur: int, width: int) -> list:
    lo, hi = f.range if f.range else (0, (1 << (8 * width)) - 1)
    return [v for v in (cur + 1, cur - 1) if lo <= v <= hi and 0 <= v < 1 << (8 * width)]


def _persists(s: Session, f: scn_mod.Field, addr: int, width: int, cur: int) -> bool:
    for v in _alt_values(f, cur, width):
        s.harness.load_state(s.states["boot"])
        _write_value(s.harness, addr, v, width)
        s.harness.run(30)
        if int.from_bytes(s.harness.read(addr, width), "little") == v:
            return True
    return False


def _watched(s: Session, state: str, hold: int | None, ranges: list, mode: str, frames: int) -> list:
    """Run `frames` in `state` with watch ranges; returns WatchStat per range (same order).
    For a read watch the state's own steps are replayed from its parent with the watch already on: many menus read
    their numbers once, while they open, and never again."""
    out = []
    spec = s.scn.states.get(state)
    replay = mode == "r" and spec is not None and bool(spec.steps)
    for lo in range(0, len(ranges), 60):
        chunk = ranges[lo:lo + 60]
        s.harness.load_state(s.states[spec.from_ if replay else state])
        s.harness.watch([(a, a + w, mode) for a, w in chunk])
        if replay:
            s.harness.steps(spec.steps)
        s.harness.cmd(f"keys {hold or 0:x} 1")
        s.harness.run(frames)
        stats = {x.id: x for x in s.harness.watch_report()}
        s.harness.watch_clear()
        s.harness.cmd("keys 0 1")
        out += [stats.get(i) for i in range(len(chunk))]
    return out


def _rom_pcs(pcs: list) -> bool:
    return any(ROM_LO <= p <= ROM_HI for p in pcs)


def check_liveness(s: Session) -> None:
    clean2 = None
    if any(st.cands for st in s.fields.values()):
        h = harnessio.Harness(s.harness_bin, s.scn.game["rom"], s.prepared_save, os.path.join(s.workdir, "reboot"))
        try:
            h.start()
            clean2 = _boot_only(h, s.scn)
        except harnessio.ReadyTimeout:
            clean2 = None
        finally:
            h.close()
    for f in s.scn.fields:
        st = s.fields[f.name]
        if not st.cands:
            continue
        w = st.width
        st.stable = {a: clean2 is not None and clean2.read(a, w) == v for a, v in st.cands.items()}
        st.live = {a: set() for a in st.cands}
        if len(st.cands) > LIVE_MAX:
            st.notes.append(f"{len(st.cands)} candidates: too many to measure liveness; add probes")
            continue
        for a in list(st.cands):
            if _persists(s, f, a, w, st.cands[a]):
                st.live[a].add("persist")
            else:
                st.live[a].add("derived")
                st.notes.append(f"0x{a:08X}: written value was reverted: the game derives or mirrors it "
                                f"(reads are fine, writes will not stick)")
        addrs = sorted(st.cands)
        ranges = [(a, w) for a in addrs]
        if f.read_in:
            hold = s.scn.states[f.read_in].hold if f.read_in in s.scn.states else None
            for a, stat in zip(addrs, _watched(s, f.read_in, hold, ranges, "r", 30)):
                if stat and stat.reads > 0 and _rom_pcs(stat.read_pcs):
                    st.live[a].add("read")
        for a, stat in zip(addrs, _watched(s, "boot", None, ranges, "w", 120)):
            if stat and stat.writes > 0 and _rom_pcs(stat.write_pcs):
                st.live[a].add("write")
        if not any(st.live[a] & {"read", "write"} for a in addrs):
            st.notes.append("liveness-unmeasurable")


def _find_scenario(pack_dir: str) -> str:
    for n in ("scenarios.yaml", "scenarios.json"):
        p = os.path.join(pack_dir, n)
        if os.path.isfile(p):
            return p
    raise scn_mod.ScenarioError(f"no scenarios.yaml in {pack_dir} (create one with: autofind init {pack_dir})")


def _verdicts(s: Session, names: list) -> dict:
    out = {}
    for f in s.scn.fields:
        st = s.fields[f.name]
        cands = {a: verdict_mod.Evidence(set(st.identity.get(a, set())), set(st.live.get(a, set())),
                                         bool(st.stable.get(a, False)), v) for a, v in st.cands.items()}
        out[f.name] = verdict_mod.decide(cands, st.width, f.type, st.notes)
    return verdict_mod.separate(out)


STAGES = (("boot", boot), ("noise", measure_noise), ("ram-map", find_ram_map), ("values", search_values),
          ("save-copy", seed_from_map), ("rounds", search_rounds), ("roundtrip", search_roundtrip),
          ("mirror", search_mirror), ("sav", search_sav), ("liveness", check_liveness), ("stride", search_stride))


def run(pack_dir: str, only: list | None = None, harness_bin: str | None = None) -> report_mod.Report:
    path = _find_scenario(pack_dir)
    scn = scn_mod.load(path)
    if only:
        unknown = [n for n in only if n not in {f.name for f in scn.fields}]
        if unknown:
            raise scn_mod.ScenarioError(f"unknown field(s) {', '.join(unknown)}; scenario has "
                                        f"{', '.join(f.name for f in scn.fields)}")
        scn.fields = [f for f in scn.fields if f.name in only]
    binary = harness_bin or os.environ.get("GBADUO_HARNESS") or "/tmp/h/gba-harness"
    workdir = tempfile.mkdtemp(prefix="autofind-")
    meta = {"pack": os.path.basename(os.path.abspath(pack_dir)), "scenario": path, "rom": scn.game["rom"],
            "save": scn.game.get("save"), "stages": []}
    s = None
    try:
        s = prepare(scn, path, workdir, binary)
        for name, fn in STAGES:
            fn(s)
            meta["stages"].append(name)
    except harnessio.HarnessError as e:
        if s is None:
            raise
        meta["error"] = f"stopped in stage after {meta['stages'][-1] if meta['stages'] else 'start'}: {e}"
    finally:
        if s is not None:
            s.close()
        shutil.rmtree(workdir, ignore_errors=True)
    meta["ram_map"] = None if s.ram_map is None else {"view": s.ram_map.layer, "offset": f"0x{s.ram_map.offset:X}",
                                                      "addr": f"0x{s.ram_map.addr:08X}", "length": f"0x{s.ram_map.length:X}"}
    if s.ram_note:
        meta["ram_note"] = s.ram_note
    if s.stride is not None:
        meta["record_stride"] = f"0x{s.stride:X}"
    if s.shift is not None:
        meta["mirror_shift"] = f"{'+' if s.shift >= 0 else '-'}0x{abs(s.shift):X}"
    meta["sav_map"] = {f"0x{o:X}": [f"0x{a:08X}" for a in addrs] for o, addrs in sorted(s.sav_map.items())}
    return report_mod.Report(_verdicts(s, []), meta)
