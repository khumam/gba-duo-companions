"""scenarios.yaml model: load, validate, and turn into dataclasses."""
from __future__ import annotations

import json
import os
from dataclasses import dataclass, field

import miniyaml
import savekit

TYPES = ("u8", "u16", "u32", "auto")
RULES = ("changed", "same", "up", "down", "equal", "delta")
CHECKSUMS = ("sum16", "sum32", "crc32", "bytesum")


class ScenarioError(Exception):
    pass


@dataclass
class Probe:
    steps: str
    is_: str
    value: int | None = None
    delta: int | None = None


@dataclass
class Field:
    name: str
    type: str = "auto"
    known: int | None = None
    range: tuple | None = None
    read_in: str | None = None
    probes: list = field(default_factory=list)
    sav: dict | None = None


@dataclass
class SaveSpec:
    transform: str = "none"      # file on disk -> the file the game must boot from
    view: str = "none"           # game-ready file -> the order values are stored in (EEPROM saves: swap8)
    checksum: list = field(default_factory=list)
    ram: object = "auto"         # "auto" (look for the save's copy in RAM), None (no copy) or {offset, addr, length}
    menu: object = None          # State: the steps that make the game save by itself (an in-game Save menu)


@dataclass
class Ready:
    addr: int
    type: str = "u8"
    equals: int = 0
    timeout: int = 1200


@dataclass
class Boot:
    steps: str = ""
    ready: Ready | None = None


@dataclass
class State:
    from_: str = "boot"
    steps: str = ""
    hold: int | None = None     # keys held while checking this state (a scene that reads only while a key is down)


@dataclass
class Scenario:
    path: str
    game: dict
    save: SaveSpec
    boot: Boot
    states: dict
    fields: list


def _err(path: str, msg: str, name: str | None = None) -> ScenarioError:
    where = f"{path}: field '{name}': " if name else f"{path}: "
    return ScenarioError(where + msg)


def _int(path, v, what, name=None):
    if isinstance(v, bool) or not isinstance(v, int):
        raise _err(path, f"{what} must be an integer", name)
    return v


def load(path: str) -> Scenario:
    try:
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
    except OSError as e:
        raise ScenarioError(f"{path}: cannot read: {e}")
    try:
        doc = json.loads(text) if path.endswith(".json") else miniyaml.loads(text)
    except (ValueError, miniyaml.YamlError) as e:
        raise ScenarioError(f"{path}: {e}")
    if not isinstance(doc, dict):
        raise _err(path, "top level must be a map")
    base = os.path.dirname(os.path.abspath(path))

    game = dict(doc.get("game") or {})
    if not game.get("rom"):
        raise _err(path, "game.rom is required")
    for k in ("rom", "save"):
        if game.get(k):
            game[k] = os.path.normpath(os.path.join(base, str(game[k])))

    sv = doc.get("save") or {}
    transform = sv.get("transform", "none")
    if not savekit.valid_layer(transform):
        raise _err(path, f"save.transform must be none | swap8 | swap16 | xor:0xNN, joined with + (got {transform!r})")
    view = sv.get("view", "none")
    if not savekit.valid_layer(view):
        raise _err(path, f"save.view must be none | swap8 | swap16 | xor:0xNN, joined with + (got {view!r})")
    checks = sv.get("checksum") or []
    for c in checks:
        if not isinstance(c, dict) or c.get("type") not in CHECKSUMS or "range" not in c or "at" not in c:
            raise _err(path, "each save.checksum needs type (sum16|sum32|crc32|bytesum), range [lo, hi] and at")
    ram = sv.get("ram", "auto")
    if ram == "none":
        ram = None
    elif isinstance(ram, dict):
        if not all(isinstance(ram.get(k), int) and not isinstance(ram.get(k), bool) for k in ("offset", "addr", "length")):
            raise _err(path, "save.ram needs integer offset, addr and length")
        if ram["length"] <= 0 or ram["offset"] < 0 or not (0x02000000 <= ram["addr"] < 0x02040000 or 0x03000000 <= ram["addr"] < 0x03008000):
            raise _err(path, "save.ram: addr must be in EWRAM or IWRAM, length > 0, offset >= 0")
        ram = {"offset": ram["offset"], "addr": ram["addr"], "length": ram["length"]}
    elif ram != "auto":
        raise _err(path, "save.ram must be auto, none or {offset, addr, length}")
    save = SaveSpec(transform, view, checks, ram)
    menu_raw = sv.get("menu")

    b = doc.get("boot") or {}
    ready = None
    if b.get("ready"):
        r = b["ready"]
        if "addr" not in r or "equals" not in r:
            raise _err(path, "boot.ready needs addr and equals")
        if r.get("type", "u8") not in ("u8", "u16", "u32"):
            raise _err(path, "boot.ready.type must be u8, u16 or u32")
        ready = Ready(_int(path, r["addr"], "boot.ready.addr"), r.get("type", "u8"),
                      _int(path, r["equals"], "boot.ready.equals"), _int(path, r.get("timeout", 1200), "boot.ready.timeout"))
    boot = Boot(str(b.get("steps") or ""), ready)

    states = {}
    for name, st in (doc.get("states") or {}).items():
        st = st or {}
        hold = st.get("hold")
        if hold is not None and (isinstance(hold, bool) or not isinstance(hold, int)):
            raise _err(path, f"state '{name}': hold must be a key mask (integer)")
        states[name] = State(str(st.get("from", "boot")), str(st.get("steps") or ""), hold)
    for name, st in states.items():
        seen = {name}
        cur = st.from_
        while cur != "boot":
            if cur not in states:
                raise _err(path, f"state '{name}' starts from undefined state '{cur}'")
            if cur in seen:
                raise _err(path, f"states form a cycle at '{cur}'")
            seen.add(cur)
            cur = states[cur].from_

    if menu_raw is not None:
        if not isinstance(menu_raw, dict) or not menu_raw.get("steps"):
            raise _err(path, "save.menu needs steps (the button steps that save the game)")
        origin = str(menu_raw.get("from", "boot"))
        if origin != "boot" and origin not in states:
            raise _err(path, f"save.menu starts from undefined state '{origin}'")
        save.menu = State(origin, str(menu_raw["steps"]))

    fields, names = [], set()
    for raw in doc.get("fields") or []:
        name = str(raw.get("name", ""))
        if not name:
            raise _err(path, "every field needs a name")
        if name in names:
            raise _err(path, "duplicate field name", name)
        names.add(name)
        typ = raw.get("type", "auto")
        if typ not in TYPES:
            raise _err(path, f"type must be one of {', '.join(TYPES)} (got {typ!r})", name)
        known = raw.get("known")
        if known is not None:
            _int(path, known, "known", name)
        rng = raw.get("range")
        if rng is not None:
            if not (isinstance(rng, list) and len(rng) == 2 and all(isinstance(x, int) for x in rng) and rng[0] <= rng[1]):
                raise _err(path, "range must be [lo, hi] with lo <= hi", name)
            rng = (rng[0], rng[1])
        read_in = raw.get("read_in")
        if read_in is not None and read_in != "boot" and read_in not in states:
            raise _err(path, f"read_in names an undefined state '{read_in}'", name)
        probes = []
        for p in raw.get("probes") or []:
            rule = p.get("is")
            if rule not in RULES or not p.get("steps"):
                raise _err(path, f"each probe needs steps and is: one of {', '.join(RULES)}", name)
            if rule == "equal" and p.get("value") is None:
                raise _err(path, "probe 'equal' needs value", name)
            if rule == "delta" and p.get("delta") is None:
                raise _err(path, "probe 'delta' needs delta", name)
            probes.append(Probe(str(p["steps"]), rule, p.get("value"), p.get("delta")))
        sav = raw.get("sav")
        if sav is not None:
            if sav.get("find") == "auto" and known is None:
                raise _err(path, "sav.find: auto needs known (the value to look for in the save)", name)
            if sav.get("find") != "auto" and not isinstance(sav.get("offset"), int):
                raise _err(path, "sav needs find: auto or an integer offset", name)
        if known is None and not probes and not (sav and isinstance(sav.get("offset"), int)):
            raise _err(path, "needs an identity source: known, probes or sav.offset", name)
        fields.append(Field(name, typ, known, rng, read_in, probes, sav))
    return Scenario(path, game, save, boot, states, fields)
