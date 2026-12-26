"""Report files (json, markdown, gamedata fragment) and export into gamedata.json."""
from __future__ import annotations

import json
import os
from dataclasses import dataclass, field

from verdict import STATUSES, Verdict

OUT_SUB = os.path.join("art", "harness", "autofind")
_HINTS = {
    "ambiguous": "add a probe that changes only this field (for example spend, heal or equip) or a second known value",
    "not-found": "check the value is in range, the right state is booted, and the save is accepted (checksum recipe)",
}


@dataclass
class Report:
    fields: dict
    meta: dict = field(default_factory=dict)


def out_dir(pack_dir: str) -> str:
    return os.path.join(pack_dir, OUT_SUB)


def _type(v: Verdict) -> str | None:
    return {1: "u8", 2: "u16", 4: "u32"}.get(v.width)


def _evidence_text(v: Verdict, addr: int) -> str:
    for a, e in v.candidates:
        if a == addr:
            parts = sorted(e.identity) + sorted(e.live) + (["stable"] if e.stable else [])
            return ", ".join(parts) or "none"
    return "none"


def _as_json(rep: Report) -> dict:
    fields = {}
    for name, v in rep.fields.items():
        fields[name] = {
            "status": v.status, "addr": None if v.addr is None else f"0x{v.addr:08X}", "type": _type(v),
            "mirrors": [f"0x{a:08X}" for a in v.mirrors], "reason": v.reason, "notes": list(v.notes),
            "candidates": [{"addr": f"0x{a:08X}", "value": e.value, "identity": sorted(e.identity),
                            "live": sorted(e.live), "stable": e.stable} for a, e in v.candidates],
        }
    return {"meta": rep.meta, "fields": fields}


def markdown(rep: Report) -> str:
    counts = {s: sum(1 for v in rep.fields.values() if v.status == s) for s in STATUSES}
    lines = ["# autofind report", "", " · ".join(f"{s}: {n}" for s, n in counts.items()), ""]
    m = rep.meta.get("ram_map")
    if m:
        lines += [f"save in RAM: {m['view']}, file offset {m['offset']} at {m['addr']} ({m['length']} bytes)", ""]
    if rep.meta.get("record_stride"):
        lines += [f"records repeat every {rep.meta['record_stride']} (party members, slots): fields narrowed by it", ""]
    if rep.meta.get("mirror_shift"):
        lines += [f"saved copy sits {rep.meta['mirror_shift']} from the variable the game plays on", ""]
    if rep.meta.get("ram_note"):
        lines += [f"ram map: {rep.meta['ram_note']}", ""]
    if rep.meta.get("error"):
        lines += [f"**Run stopped early:** {rep.meta['error']}", ""]
    for name, v in rep.fields.items():
        lines.append(f"## {name}: {v.status}")
        if v.addr is not None:
            extra = f" (mirrors {', '.join(f'0x{a:08X}' for a in v.mirrors)})" if v.mirrors else ""
            lines.append(f"- address: 0x{v.addr:08X}{extra}, type {_type(v)}")
            lines.append(f"- evidence: {_evidence_text(v, v.addr)}")
        if v.reason:
            lines.append(f"- reason: {v.reason}")
        for n in v.notes:
            lines.append(f"- note: {n}")
        if v.status in ("ambiguous", "not-found"):
            for a, e in v.candidates[:20]:
                lines.append(f"  - candidate 0x{a:08X} = {e.value}: {_evidence_text(v, a) if e else ''}")
            lines.append(f"- next step: {_HINTS[v.status]}")
        lines.append("")
    return "\n".join(lines)


def _fragment(rep: Report, status_min: str = "likely") -> dict:
    allowed = ("proven",) if status_min == "proven" else ("proven", "likely")
    ram = {}
    for name, v in rep.fields.items():
        if v.status not in allowed or v.addr is None:
            continue
        value = next((e.value for a, e in v.candidates if a == v.addr), None)
        ram[name] = {"addr": f"0x{v.addr:08X}", "type": _type(v), "verified": v.status == "proven",
                     "note": f"autofind {v.status}: {_evidence_text(v, v.addr)}", "expect": value}
        if v.mirrors:
            ram[name]["note"] += "; mirrors " + ", ".join(f"0x{a:08X}" for a in v.mirrors)
    return {"ram": ram}


def write_report(pack_dir: str, rep: Report) -> list:
    out = out_dir(pack_dir)
    os.makedirs(out, exist_ok=True)
    files = []
    for fn, text in (("autofind-report.json", json.dumps(_as_json(rep), indent=2) + "\n"),
                     ("autofind-report.md", markdown(rep)),
                     ("gamedata.fragment.json", json.dumps(_fragment(rep), indent=2) + "\n")):
        p = os.path.join(out, fn)
        with open(p, "w", encoding="utf-8") as f:
            f.write(text)
        files.append(p)
    return files


def export_to_gamedata(pack_dir: str, rep: Report, status_min: str = "proven", force: bool = False) -> list:
    path = os.path.join(pack_dir, "gamedata.json")
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            gd = json.load(f)
    else:
        gd = {"specVersion": 1, "charsets": {}, "ram": {}, "rom": {}, "builds": []}
    ram = gd.setdefault("ram", {})
    notes = []
    for name, entry in _fragment(rep, status_min)["ram"].items():
        old = ram.get(name)
        if old and str(old.get("addr", "")).lower() != entry["addr"].lower() and not force:
            notes.append(f"{name}: gamedata.json has {old.get('addr')}, autofind found {entry['addr']}; kept (differs, use --force)")
            continue
        merged = dict(old or {})
        merged.update(entry)
        ram[name] = merged
        notes.append(f"{name}: {entry['addr']} {entry['type']} written")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(gd, f, indent=2)
        f.write("\n")
    return notes
