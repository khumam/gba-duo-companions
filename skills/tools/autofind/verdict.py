"""Evidence to verdict. Deterministic, no weights.

Identity tokens: sentinel (the .sav patch showed up here), known (the value matched), rounds (probes narrowed to it).
Liveness tokens: read (a ROM instruction loaded it while the game was in read_in), write (a ROM instruction stored it
during play). "persist" (a written value stayed) and "derived" (the game put the old value back: it computes or mirrors this
copy) are recorded but are not liveness: a dead save-buffer copy also persists. Reads are fine on a derived copy, but
writes only stick on a persisting one, so that one is preferred as the address.
"""
from __future__ import annotations

from dataclasses import dataclass, field

STATUSES = ("proven", "likely", "ambiguous", "not-found")
LIVENESS = {"read", "write"}
STRONG = {"sentinel", "known", "rounds", "strided-unique"}   # "known-weak" (a value that matched very many addresses) is not identity


@dataclass
class Evidence:
    identity: set
    live: set
    stable: bool
    value: int


@dataclass
class Verdict:
    status: str
    addr: int | None
    width: int | None
    mirrors: list = field(default_factory=list)
    candidates: list = field(default_factory=list)
    reason: str = ""
    notes: list = field(default_factory=list)


def _is_live(e: Evidence) -> bool:
    return bool(e.live & LIVENESS)


def decide(cands: dict, width: int | None, declared_type: str, notes: list) -> Verdict:
    items = sorted(cands.items())
    listing = items
    if not items and "too-many-candidates" in notes:
        return Verdict("ambiguous", None, None, [], listing, "; ".join(n for n in notes if n != "too-many-candidates"), list(notes))
    if not items:
        return Verdict("not-found", None, None, [], listing, "; ".join(notes) or "no candidate found", list(notes))
    eligible = [(a, e) for a, e in items if e.identity & STRONG and e.stable]
    live = [(a, e) for a, e in eligible if _is_live(e)]
    if live:
        values = {e.value for _, e in live}
        if len(values) == 1:
            addrs = [a for a, _ in sorted(live, key=lambda x: ("persist" not in x[1].live, x[0]))]   # writable first
            notes = list(notes)
            if len(addrs) >= 3:
                notes.append(f"{len(addrs)} addresses all hold this value and are read: copies of one variable, or several "
                             f"variables with the same value (party members, slots); give each a different known value "
                             f"or a probe before writing them all")
            return Verdict("proven", addrs[0], width, addrs[1:], listing, "identity + liveness + stable", notes)
        return Verdict("ambiguous", None, width, [], listing, f"{len(live)} live candidates hold different values", list(notes))
    if len(eligible) == 1 and "liveness-unmeasurable" in notes:
        return Verdict("likely", eligible[0][0], width, [], listing, "identity + stable; liveness could not be measured", list(notes))
    if len(items) == 1:
        why = "no liveness evidence (read or write by game code)"
        if not eligible:
            why = "missing identity or stability evidence"
        return Verdict("ambiguous", None, width, [], listing, why, list(notes))
    return Verdict("ambiguous", None, width, [], listing, f"{len(items)} candidates, none proven", list(notes))


def separate(verdicts: dict) -> dict:
    """Two fields cannot own the same address: both become ambiguous (equal values, e.g. life now and max)."""
    claims: dict = {}
    for name, v in verdicts.items():
        if v.status in ("proven", "likely") and v.addr is not None:
            for a in [v.addr] + list(v.mirrors):
                claims.setdefault(a, []).append(name)
    clash: dict = {}
    for names in claims.values():
        if len(names) > 1:
            for n in names:
                clash.setdefault(n, set()).update(x for x in names if x != n)
    out = {}
    for name, v in verdicts.items():
        if name in clash:
            others = ", ".join(sorted(clash[name]))
            why = (f"same address as {others}: the values cannot tell them apart; give them different known values, "
                   f"a probe that changes only one, or a sav.offset for each")
            out[name] = Verdict("ambiguous", None, v.width, [], v.candidates, why, list(v.notes))
        else:
            out[name] = v
    return out
