#!/usr/bin/env python3
# ruff: noqa: UP031, UP015, B904
"""packkit: declarative data spec, scaffold, builder and checker for GBA Duo companion packs.

New packs:
    python3 skills/tools/packkit/packkit.py new PATH --id ID --name NAME --game-code CODE [--variant us] [--version N]

Declare memory addresses and ROM tables in PACK/gamedata.json, then:
    python3 skills/tools/packkit/packkit.py build PACK
    python3 skills/tools/packkit/packkit.py check PACK [--rom ROM] [--dump DUMP] [--variant ID]

`build` writes PACK/gamedata.lua and refreshes PACK/packlib.lua (the vendored runtime) from
templates/packlib.lua. `check` is read-only: it validates the spec, checks the generated files are
current, and (with --rom / --dump) verifies the declared values against a real ROM and RAM dump.

See PACKKIT.md beside this file for the gamedata.json reference.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE_DIR = os.path.join(HERE, "templates")
PACKLIB_TEMPLATE = os.path.join(TEMPLATE_DIR, "packlib.lua")

VALUE_TYPES = {"u8": 1, "s8": 1, "u16": 2, "s16": 2, "u32": 4, "s32": 4}
SIGNED = {"s8", "s16", "s32"}
ADDR_KEYS = {"addr", "table", "ptrBase"}
ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]*$")
CODE_RE = re.compile(r"^[A-Za-z0-9_.-]+$")


class SpecError(Exception):
    pass


# --------------------------------------------------------------------------- helpers

def load_json(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError) as e:
        raise SpecError(str(e))


def write_if_changed(path, content):
    try:
        with open(path, "r", encoding="utf-8") as f:
            if f.read() == content:
                return False
    except FileNotFoundError:
        pass
    except OSError as e:
        raise SpecError("cannot read %s: %s" % (path, e))
    try:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(content)
    except OSError as e:
        raise SpecError("cannot write %s: %s" % (path, e))
    return True


def lua_byte_string(raw):
    """A Lua string literal whose bytes are exactly `raw`."""
    out = ['"']
    for b in raw:
        if b == 0x22:
            out.append('\\"')
        elif b == 0x5C:
            out.append("\\\\")
        elif b == 0x0A:
            out.append("\\n")
        elif b == 0x0D:
            out.append("\\r")
        elif b == 0x09:
            out.append("\\t")
        elif 32 <= b <= 126:
            out.append(chr(b))
        else:
            out.append("\\x%02X" % b)
    out.append('"')
    return "".join(out)


def lua_string(s):
    return lua_byte_string(s.encode("utf-8"))


def lua_addr(n):
    return "0x%08X" % n


def lua_num(n):
    return str(n)


# --------------------------------------------------------------------------- validation

def parse_int(v, what, errors):
    if isinstance(v, bool):
        errors.append("%s: expected an integer, got true/false" % what)
        return None
    if isinstance(v, int):
        return v
    if isinstance(v, str):
        try:
            return int(v, 0)
        except ValueError:
            errors.append("%s: %r is not an integer (use 123 or 0x7B)" % (what, v))
            return None
    errors.append("%s: expected an integer" % what)
    return None


def parse_byte(v, what, errors):
    n = parse_int(v, what, errors)
    if n is not None and not (0 <= n <= 0xFF):
        errors.append("%s: byte %d out of 0..255" % (what, n))
        return None
    return n


def parse_crc(v, what, errors):
    if isinstance(v, bool):
        errors.append("%s: expected a hex CRC32" % what)
        return None
    if isinstance(v, int):
        if not (0 <= v <= 0xFFFFFFFF):
            errors.append("%s: CRC32 out of range" % what)
            return None
        return v
    if isinstance(v, str):
        s = v.strip()
        if s.lower().startswith("0x"):
            s = s[2:]
        try:
            n = int(s, 16)
        except ValueError:
            errors.append("%s: %r is not a hex CRC32" % (what, v))
            return None
        if not (0 <= n <= 0xFFFFFFFF):
            errors.append("%s: CRC32 out of range" % what)
            return None
        return n
    errors.append("%s: expected a hex CRC32 string" % what)
    return None


def as_list(v):
    if isinstance(v, list):
        return v
    return [v]


def norm_charsets(raw, errors):
    out = {}
    if raw is None:
        return out
    if not isinstance(raw, dict):
        errors.append("charsets: expected an object")
        return out
    for name, c in raw.items():
        where = "charsets.%s" % name
        if not isinstance(name, str) or not re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", name):
            errors.append("%s: charset name must match [A-Za-z_][A-Za-z0-9_]*" % where)
            continue
        if name == "ascii":
            errors.append("%s: 'ascii' is built in; pick another name" % where)
            continue
        if not isinstance(c, dict):
            errors.append("%s: expected an object" % where)
            continue
        unknown = set(c) - {"base", "map", "term", "note"}
        if unknown:
            errors.append("%s: unknown key(s) %s" % (where, ", ".join(sorted(unknown))))
        base = c.get("base", "none")
        if base not in ("ascii", "none"):
            errors.append("%s.base: must be \"ascii\" or \"none\"" % where)
            base = "none"
        cmap = {}
        raw_map = c.get("map", {})
        if not isinstance(raw_map, dict):
            errors.append("%s.map: expected an object of byte -> text" % where)
        else:
            for k, v in raw_map.items():
                b = parse_byte(k, "%s.map key %r" % (where, k), errors)
                if not isinstance(v, str):
                    errors.append("%s.map[%r]: value must be a string" % (where, k))
                    continue
                if b is not None:
                    cmap[b] = v
        terms = []
        raw_term = c.get("term", [0])
        if not isinstance(raw_term, list):
            errors.append("%s.term: expected a list of byte values" % where)
        else:
            for t in raw_term:
                b = parse_byte(t, "%s.term" % where, errors)
                if b is not None and b not in terms:
                    terms.append(b)
        out[name] = {"base": base, "map": cmap, "term": terms}
    return out


def check_codec(name, charsets, where, errors):
    if name is None:
        return "ascii"
    if not isinstance(name, str):
        errors.append("%s.codec: expected a charset name" % where)
        return "ascii"
    if name != "ascii" and name not in charsets:
        errors.append("%s.codec: unknown charset %r (declare it under charsets)" % (where, name))
    return name


def norm_ram(fields, charsets, errors, where, warnings):
    out = {}
    if fields is None:
        return out
    if not isinstance(fields, dict):
        errors.append("%s: expected an object of field name -> spec" % where)
        return out
    allowed = {"addr", "base", "offset", "type", "count", "stride", "expect", "note", "verified"}
    for name, f in fields.items():
        p = "%s.%s" % (where, name)
        if not isinstance(name, str) or not re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", name):
            errors.append("%s: field name must match [A-Za-z_][A-Za-z0-9_]*" % p)
            continue
        if not isinstance(f, dict):
            errors.append("%s: expected an object" % p)
            continue
        unknown = set(f) - allowed
        if unknown:
            errors.append("%s: unknown key(s) %s" % (p, ", ".join(sorted(unknown))))
        typ = f.get("type")
        if typ not in VALUE_TYPES:
            errors.append("%s.type: must be one of %s" % (p, ", ".join(VALUE_TYPES)))
            typ = "u8"
        width = VALUE_TYPES[typ]
        count = parse_int(f.get("count", 1), "%s.count" % p, errors)
        if count is not None and count < 1:
            errors.append("%s.count: must be >= 1" % p)
            count = 1
        stride = parse_int(f.get("stride", width), "%s.stride" % p, errors)
        if stride is not None and stride < 1:
            errors.append("%s.stride: must be >= 1" % p)
            stride = width

        has_addr = "addr" in f
        has_base = "base" in f
        if has_addr == has_base:
            errors.append("%s: needs exactly one of addr or base" % p)
        addr = offset = base = None
        if has_addr:
            addr = parse_int(f["addr"], "%s.addr" % p, errors)
            if addr is not None and not (0 <= addr <= 0xFFFFFFFF):
                errors.append("%s.addr: out of 32-bit range" % p)
            if "offset" in f:
                errors.append("%s.offset: only valid together with base" % p)
        if has_base:
            if not isinstance(f["base"], str):
                errors.append("%s.base: expected the name of another ram field" % p)
            else:
                base = f["base"]
            offset = parse_int(f.get("offset", 0), "%s.offset" % p, errors) or 0

        expect = None
        if "expect" in f:
            raw_exp = as_list(f["expect"]) if (count or 1) > 1 else f["expect"]
            if (count or 1) > 1:
                if not isinstance(f["expect"], list) or len(f["expect"]) != count:
                    errors.append("%s.expect: expected a list of %d numbers" % (p, count))
                else:
                    vals = []
                    for j, ev in enumerate(raw_exp):
                        if isinstance(ev, bool) or not isinstance(ev, int):
                            errors.append("%s.expect[%d]: expected an integer" % (p, j))
                        else:
                            vals.append(ev)
                    expect = vals
            else:
                if isinstance(f["expect"], bool) or not isinstance(f["expect"], int):
                    errors.append("%s.expect: expected an integer for a scalar field" % p)
                else:
                    expect = f["expect"]

        out[name] = {
            "addr": addr,
            "base": base,
            "offset": offset,
            "type": typ,
            "count": count or 1,
            "stride": stride if stride is not None else width,
            "expect": expect,
        }

    # base references and cycles
    for name, f in out.items():
        if f["base"] is not None:
            b = f["base"]
            if b not in out:
                errors.append("%s.%s.base: %r is not a ram field" % (where, name, b))
            elif out[b]["count"] > 1:
                errors.append("%s.%s.base: %r is an array; base must be a scalar field" % (where, name, b))

    state = {}

    def visit(name, stack):
        if state.get(name) == 2:
            return
        if state.get(name) == 1:
            errors.append("%s.ram: base cycle: %s" % (where, " -> ".join(stack + [name])))
            return
        state[name] = 1
        b = out[name].get("base")
        if b and b in out:
            visit(b, stack + [name])
        state[name] = 2

    for name in out:
        visit(name, [])
    return out


def norm_rom(tables, charsets, errors, where, is_gb, warnings):
    out = {}
    if tables is None:
        return out
    if not isinstance(tables, dict):
        errors.append("%s: expected an object of table name -> spec" % where)
        return out
    kind_keys = {
        "string": {"addr", "codec", "max"},
        "ptrs": {"table", "count", "ptrSize", "ptrStride", "ptrBase", "targetOffset", "codec", "max"},
        "records": {"addr", "count", "size", "fields"},
        "table": {"addr", "type", "count", "stride"},
        "bytes": {"addr", "len"},
    }
    common = {"kind", "expect", "note", "verified"}

    def rom_addr(v, what):
        n = parse_int(v, what, errors)
        if n is None:
            return None
        if is_gb:
            if not (0 <= n <= 0x1000000):
                errors.append("%s: out of GB ROM range" % what)
        elif not (0x08000000 <= n < 0x0A000000):
            errors.append("%s: %s is outside the GBA ROM window 0x08000000-0x09FFFFFF" % (what, hex(n)))
        return n

    for name, r in tables.items():
        p = "%s.%s" % (where, name)
        if not isinstance(name, str) or not re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", name):
            errors.append("%s: table name must match [A-Za-z_][A-Za-z0-9_]*" % p)
            continue
        if not isinstance(r, dict):
            errors.append("%s: expected an object" % p)
            continue
        kind = r.get("kind")
        if kind not in kind_keys:
            errors.append("%s.kind: must be one of %s" % (p, ", ".join(kind_keys)))
            continue
        allowed = common | kind_keys[kind]
        if kind == "records":
            allowed = allowed - {"expect"}
        unknown = set(r) - allowed
        if unknown:
            errors.append("%s: unknown key(s) %s" % (p, ", ".join(sorted(unknown))))

        if kind == "string":
            addr = rom_addr(r.get("addr"), "%s.addr" % p) if "addr" in r else None
            if "addr" not in r:
                errors.append("%s.addr: required" % p)
            codec = check_codec(r.get("codec", "ascii"), charsets, p, errors)
            maxlen = parse_int(r.get("max", 64), "%s.max" % p, errors) or 64
            if maxlen < 1:
                errors.append("%s.max: must be >= 1" % p)
                maxlen = 64
            exp = r.get("expect")
            if exp is not None and not isinstance(exp, str):
                errors.append("%s.expect: expected a string" % p)
            out[name] = {"kind": kind, "addr": addr, "codec": codec, "max": maxlen, "expect": exp}

        elif kind == "ptrs":
            table = rom_addr(r.get("table"), "%s.table" % p) if "table" in r else None
            if "table" not in r:
                errors.append("%s.table: required" % p)
            count = parse_int(r.get("count"), "%s.count" % p, errors) if "count" in r else None
            if "count" not in r:
                errors.append("%s.count: required" % p)
            elif count is not None and count < 1:
                errors.append("%s.count: must be >= 1" % p)
            ptr_size = parse_int(r.get("ptrSize", 4), "%s.ptrSize" % p, errors) or 4
            if ptr_size not in (2, 4):
                errors.append("%s.ptrSize: must be 2 or 4" % p)
            ptr_stride = parse_int(r.get("ptrStride", ptr_size), "%s.ptrStride" % p, errors) or ptr_size
            if ptr_stride < ptr_size:
                errors.append("%s.ptrStride: must be >= ptrSize" % p)
            ptr_base = parse_int(r.get("ptrBase", 0), "%s.ptrBase" % p, errors) or 0
            target_offset = parse_int(r.get("targetOffset", 0), "%s.targetOffset" % p, errors) or 0
            codec = check_codec(r.get("codec", "ascii"), charsets, p, errors)
            maxlen = parse_int(r.get("max", 64), "%s.max" % p, errors) or 64
            if maxlen < 1:
                errors.append("%s.max: must be >= 1" % p)
                maxlen = 64
            exp = r.get("expect")
            if exp is not None:
                if not isinstance(exp, list) or not all(isinstance(x, str) for x in exp):
                    errors.append("%s.expect: expected a list of strings" % p)
                    exp = None
                elif count is not None and len(exp) != count:
                    errors.append("%s.expect: expected %d strings, got %d" % (p, count, len(exp)))
                    exp = None
            out[name] = {
                "kind": kind, "table": table, "count": count or 0, "ptrSize": ptr_size,
                "ptrStride": ptr_stride, "ptrBase": ptr_base, "targetOffset": target_offset,
                "codec": codec, "max": maxlen, "expect": exp,
            }

        elif kind == "records":
            addr = rom_addr(r.get("addr"), "%s.addr" % p) if "addr" in r else None
            if "addr" not in r:
                errors.append("%s.addr: required" % p)
            count = parse_int(r.get("count"), "%s.count" % p, errors) if "count" in r else None
            if "count" not in r:
                errors.append("%s.count: required" % p)
            elif count is not None and count < 1:
                errors.append("%s.count: must be >= 1" % p)
            size = parse_int(r.get("size"), "%s.size" % p, errors) if "size" in r else None
            if "size" not in r:
                errors.append("%s.size: required" % p)
            elif size is not None and size < 1:
                errors.append("%s.size: must be >= 1" % p)
            fields = {}
            raw_fields = r.get("fields")
            if not isinstance(raw_fields, dict) or not raw_fields:
                errors.append("%s.fields: expected a non-empty object" % p)
                raw_fields = {}
            for fname, rf in raw_fields.items():
                if not re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", fname or ""):
                    errors.append("%s.fields.%s: bad field name" % (p, fname))
                    continue
                if not isinstance(rf, dict):
                    errors.append("%s.fields.%s: expected an object" % (p, fname))
                    continue
                unk = set(rf) - {"offset", "type"}
                if unk:
                    errors.append("%s.fields.%s: unknown key(s) %s" % (p, fname, ", ".join(sorted(unk))))
                off = parse_int(rf.get("offset", 0), "%s.fields.%s.offset" % (p, fname), errors)
                if off is not None and off < 0:
                    errors.append("%s.fields.%s.offset: must be >= 0" % (p, fname))
                ftyp = rf.get("type")
                if ftyp not in VALUE_TYPES:
                    errors.append("%s.fields.%s.type: must be one of %s" % (p, fname, ", ".join(VALUE_TYPES)))
                    continue
                if off is not None and size is not None and off + VALUE_TYPES[ftyp] > size:
                    errors.append("%s.fields.%s: offset %d + width %d exceeds record size %d"
                                  % (p, fname, off, VALUE_TYPES[ftyp], size))
                fields[fname] = {"offset": off or 0, "type": ftyp}
            out[name] = {"kind": kind, "addr": addr, "count": count or 0, "size": size or 0, "fields": fields}

        elif kind == "table":
            addr = rom_addr(r.get("addr"), "%s.addr" % p) if "addr" in r else None
            if "addr" not in r:
                errors.append("%s.addr: required" % p)
            typ = r.get("type")
            if typ not in VALUE_TYPES:
                errors.append("%s.type: must be one of %s" % (p, ", ".join(VALUE_TYPES)))
                typ = "u8"
            count = parse_int(r.get("count"), "%s.count" % p, errors) if "count" in r else None
            if "count" not in r:
                errors.append("%s.count: required" % p)
            elif count is not None and count < 1:
                errors.append("%s.count: must be >= 1" % p)
            width = VALUE_TYPES[typ]
            stride = parse_int(r.get("stride", width), "%s.stride" % p, errors) or width
            if stride < width:
                errors.append("%s.stride: must be >= the value width (%d)" % (p, width))
            exp = r.get("expect")
            if exp is not None and (not isinstance(exp, list)
                                    or not all(isinstance(x, int) and not isinstance(x, bool) for x in exp)):
                errors.append("%s.expect: expected a list of integers" % p)
                exp = None
            out[name] = {"kind": kind, "addr": addr, "type": typ, "count": count or 0,
                         "stride": stride, "expect": exp}

        elif kind == "bytes":
            addr = rom_addr(r.get("addr"), "%s.addr" % p) if "addr" in r else None
            if "addr" not in r:
                errors.append("%s.addr: required" % p)
            length = parse_int(r.get("len"), "%s.len" % p, errors) if "len" in r else None
            if "len" not in r:
                errors.append("%s.len: required" % p)
            elif length is not None and length < 1:
                errors.append("%s.len: must be >= 1" % p)
            exp = r.get("expect")
            if exp is not None:
                if not isinstance(exp, str) or len(exp.replace(" ", "")) % 2 != 0:
                    errors.append("%s.expect: expected a hex byte string" % p)
                    exp = None
                else:
                    try:
                        bytes.fromhex(exp.replace(" ", ""))
                    except ValueError:
                        errors.append("%s.expect: expected a hex byte string" % p)
                        exp = None
            out[name] = {"kind": kind, "addr": addr, "len": length or 0, "expect": exp}

    return out


def norm_spec(raw, warnings, errors):
    """Validate and normalize gamedata.json. Returns the normalized spec or None on fatal errors."""
    if not isinstance(raw, dict):
        errors.append("gamedata.json: expected a JSON object")
        return None
    unknown = set(raw) - {"specVersion", "charsets", "ram", "rom", "builds", "note", "description"}
    if unknown:
        errors.append("gamedata.json: unknown top-level key(s) %s" % ", ".join(sorted(unknown)))
    if raw.get("specVersion") != 1:
        errors.append("specVersion: expected 1")
    charsets = norm_charsets(raw.get("charsets"), errors)
    top_ram = raw.get("ram", {})
    top_rom = raw.get("rom", {})
    if not isinstance(top_ram, dict):
        errors.append("ram: expected an object")
        top_ram = {}
    if not isinstance(top_rom, dict):
        errors.append("rom: expected an object")
        top_rom = {}
    raw_builds = raw.get("builds")
    if not isinstance(raw_builds, list) or not raw_builds:
        errors.append("builds: expected a non-empty list of build objects")
        return None

    builds = []
    seen_ids = set()
    for i, b in enumerate(raw_builds):
        w = "builds[%d]" % i
        if not isinstance(b, dict):
            errors.append("%s: expected an object" % w)
            continue
        unknown = set(b) - {"id", "gameCode", "version", "crc32", "probe", "ram", "rom", "note"}
        if unknown:
            errors.append("%s: unknown key(s) %s" % (w, ", ".join(sorted(unknown))))
        bid = b.get("id")
        if not isinstance(bid, str) or not ID_RE.match(bid):
            errors.append("%s.id: required, lowercase letters/digits/'-'" % w)
            bid = "build%d" % i
        elif bid in seen_ids:
            errors.append("%s.id: duplicate build id %r" % (w, bid))
        seen_ids.add(bid)
        where = "builds[%s]" % bid

        codes = []
        raw_codes = b.get("gameCode")
        if raw_codes is None:
            errors.append("%s.gameCode: required" % where)
        elif not isinstance(raw_codes, (str, list)):
            errors.append("%s.gameCode: expected a code or list of codes" % where)
        else:
            for c in as_list(raw_codes):
                if not isinstance(c, str) or not c or not CODE_RE.match(c):
                    errors.append("%s.gameCode: bad game code %r" % (where, c))
                elif c not in codes:
                    codes.append(c)

        versions = []
        if "version" in b:
            for v in as_list(b["version"]):
                n = parse_int(v, "%s.version" % where, errors)
                if n is not None and n < 0:
                    errors.append("%s.version: must be >= 0" % where)
                elif n is not None and n not in versions:
                    versions.append(n)

        crcs = []
        if "crc32" in b:
            for v in as_list(b["crc32"]):
                n = parse_crc(v, "%s.crc32" % where, errors)
                if n is not None and n not in crcs:
                    crcs.append(n)

        probe = []
        if "probe" in b:
            if not isinstance(b["probe"], list):
                errors.append("%s.probe: expected a list of signature checks" % where)
            else:
                for j, c in enumerate(b["probe"]):
                    pw = "%s.probe[%d]" % (where, j)
                    if not isinstance(c, dict):
                        errors.append("%s: expected an object {addr, bytes|text}" % pw)
                        continue
                    unk = set(c) - {"addr", "bytes", "text"}
                    if unk:
                        errors.append("%s: unknown key(s) %s" % (pw, ", ".join(sorted(unk))))
                    addr = parse_int(c.get("addr"), "%s.addr" % pw, errors)
                    if addr is not None and not (0 <= addr <= 0xFFFFFFFF):
                        errors.append("%s.addr: out of 32-bit range" % pw)
                    has_bytes = "bytes" in c
                    has_text = "text" in c
                    if has_bytes == has_text:
                        errors.append("%s: needs exactly one of bytes or text" % pw)
                        continue
                    if has_bytes:
                        hx = c["bytes"]
                        if not isinstance(hx, str):
                            errors.append("%s.bytes: expected a hex string" % pw)
                            continue
                        clean = hx.replace(" ", "")
                        if clean.lower().startswith("0x"):
                            clean = clean[2:]
                        if not clean or len(clean) % 2 != 0:
                            errors.append("%s.bytes: expected a non-empty, even-length hex string" % pw)
                            continue
                        try:
                            raw_bytes = bytes.fromhex(clean)
                        except ValueError:
                            errors.append("%s.bytes: invalid hex" % pw)
                            continue
                        probe.append({"addr": addr, "bytes": raw_bytes})
                    else:
                        text = c["text"]
                        if not isinstance(text, str) or text == "":
                            errors.append("%s.text: expected a non-empty string" % pw)
                            continue
                        probe.append({"addr": addr, "text": text})

        ram_raw = dict(top_ram)
        if "ram" in b:
            if not isinstance(b["ram"], dict):
                errors.append("%s.ram: expected an object" % where)
            else:
                ram_raw.update(b["ram"])
        rom_raw = dict(top_rom)
        if "rom" in b:
            if not isinstance(b["rom"], dict):
                errors.append("%s.rom: expected an object" % where)
            else:
                rom_raw.update(b["rom"])

        is_gb = any(c.startswith(("CGB-", "DMG-", "GB-")) for c in codes)
        ram = norm_ram(ram_raw, charsets, errors, "%s.ram" % where, warnings)
        rom = norm_rom(rom_raw, charsets, errors, "%s.rom" % where, is_gb, warnings)
        if not ram and not rom:
            warnings.append("%s: no ram or rom fields declared yet" % where)
        builds.append({
            "id": bid, "gameCode": codes, "version": versions, "crc32": crcs,
            "probe": probe, "ram": ram, "rom": rom, "is_gb": is_gb,
        })

    return {"specVersion": 1, "charsets": charsets, "builds": builds}


def load_spec(pack, warnings, errors):
    path = os.path.join(pack, "gamedata.json")
    if not os.path.isfile(path):
        errors.append("missing %s" % path)
        return None
    try:
        raw = load_json(path)
    except SpecError as e:
        errors.append("gamedata.json: %s" % e)
        return None
    return norm_spec(raw, warnings, errors)


# --------------------------------------------------------------------------- codegen

def render_gamedata(norm):
    L = []
    L.append("-- Generated by packkit build from gamedata.json -- do not edit by hand.")
    L.append("-- Edit gamedata.json and run: python3 skills/tools/packkit/packkit.py build PACK")
    L.append('return pack.require("packlib").new({')
    L.append("  specVersion = 1,")
    charsets = norm["charsets"]
    if not charsets:
        L.append("  charsets = {},")
    else:
        L.append("  charsets = {")
        for name in sorted(charsets):
            c = charsets[name]
            L.append("    %s = {" % name)
            L.append("      base = %s," % lua_string(c["base"]))
            if c["map"]:
                items = []
                for b in sorted(c["map"]):
                    items.append("[%s] = %s" % (str(b), lua_string(c["map"][b])))
                L.append("      map = { %s }," % ", ".join(items))
            else:
                L.append("      map = {},")
            L.append("      term = { %s }," % ", ".join(str(t) for t in c["term"]))
            L.append("    },")
        L.append("  },")

    L.append("  builds = {")
    for b in norm["builds"]:
        L.append("    {")
        L.append("      id = %s," % lua_string(b["id"]))
        L.append("      gameCode = { %s }," % ", ".join(lua_string(c) for c in b["gameCode"]))
        L.append("      version = { %s }," % ", ".join(str(v) for v in b["version"]))
        if b["crc32"]:
            L.append("      crc32 = { %s }," % ", ".join("0x%08X" % v for v in b["crc32"]))
        else:
            L.append("      crc32 = {},")
        if b["probe"]:
            L.append("      probe = {")
            for c in b["probe"]:
                if "bytes" in c:
                    L.append("        { addr = %s, bytes = %s }," % (lua_addr(c["addr"]), lua_byte_string(c["bytes"])))
                else:
                    L.append("        { addr = %s, text = %s }," % (lua_addr(c["addr"]), lua_string(c["text"])))
            L.append("      },")
        else:
            L.append("      probe = {},")

        if b["ram"]:
            L.append("      ram = {")
            for name in sorted(b["ram"]):
                f = b["ram"][name]
                if f["addr"] is not None:
                    parts = ["addr = %s" % lua_addr(f["addr"])]
                else:
                    base_lit = lua_string(f["base"]) if f["base"] else "nil"
                    parts = ["base = %s" % base_lit, "offset = %s" % lua_num(f["offset"])]
                parts.append("type = %s" % lua_string(f["type"]))
                if f["count"] > 1:
                    parts.append("count = %d" % f["count"])
                if f["stride"] != VALUE_TYPES[f["type"]]:
                    parts.append("stride = %d" % f["stride"])
                L.append("        %s = { %s }," % (name, ", ".join(parts)))
            L.append("      },")
        else:
            L.append("      ram = {},")

        if b["rom"]:
            L.append("      rom = {")
            for name in sorted(b["rom"]):
                r = b["rom"][name]
                parts = ["kind = %s" % lua_string(r["kind"])]
                if r["kind"] == "string":
                    parts += ["addr = %s" % lua_addr(r["addr"]), "codec = %s" % lua_string(r["codec"]),
                              "max = %d" % r["max"]]
                elif r["kind"] == "ptrs":
                    parts += ["table = %s" % lua_addr(r["table"]), "count = %d" % r["count"],
                              "ptrSize = %d" % r["ptrSize"], "ptrStride = %d" % r["ptrStride"],
                              "ptrBase = %s" % (lua_addr(r["ptrBase"]) if r["ptrBase"] >= 0x10000000 else str(r["ptrBase"])),
                              "targetOffset = %d" % r["targetOffset"], "codec = %s" % lua_string(r["codec"]),
                              "max = %d" % r["max"]]
                elif r["kind"] == "records":
                    parts += ["addr = %s" % lua_addr(r["addr"]), "count = %d" % r["count"],
                              "size = %d" % r["size"]]
                    field_parts = []
                    for fname in sorted(r["fields"]):
                        f = r["fields"][fname]
                        field_parts.append("%s = { offset = %d, type = %s }"
                                           % (fname, f["offset"], lua_string(f["type"])))
                    parts.append("fields = { %s }" % ", ".join(field_parts))
                elif r["kind"] == "table":
                    parts += ["addr = %s" % lua_addr(r["addr"]), "type = %s" % lua_string(r["type"]),
                              "count = %d" % r["count"], "stride = %d" % r["stride"]]
                elif r["kind"] == "bytes":
                    parts += ["addr = %s" % lua_addr(r["addr"]), "len = %d" % r["len"]]
                L.append("        %s = { %s }," % (name, ", ".join(parts)))
            L.append("      },")
        else:
            L.append("      rom = {},")
        L.append("    },")
    L.append("  },")
    L.append("})")
    L.append("")
    return "\n".join(L)


def read_packlib_template():
    try:
        with open(PACKLIB_TEMPLATE, "r", encoding="utf-8") as f:
            return f.read()
    except OSError as e:
        raise SpecError("cannot read %s: %s" % (PACKLIB_TEMPLATE, e))


# --------------------------------------------------------------------------- ROM / dump reading

class CheckError(Exception):
    pass


def rom_info(data):
    if len(data) < 0x150:
        raise CheckError("ROM is too small to have a header (%d bytes)" % len(data))
    if data[0x104:0x108] == b"\xce\xed\x66\x66":
        cgb = (data[0x143] & 0x80) != 0
        code = ("CGB-" if cgb else "DMG-") + data[0x13F:0x143].decode("latin-1")
        title_len = 15 if cgb else 16
        title = data[0x134:0x134 + title_len].split(b"\0", 1)[0].decode("latin-1").rstrip()
        return {"platform": "gbc" if cgb else "gb", "code": code, "version": data[0x14C],
                "crc32": zlib.crc32(data) & 0xFFFFFFFF, "title": title}
    if len(data) < 0xC0:
        raise CheckError("ROM is too small to have a GBA header (%d bytes)" % len(data))
    code = data[0xAC:0xB0].split(b"\0", 1)[0].decode("latin-1").rstrip()
    title = data[0xA0:0xAC].split(b"\0", 1)[0].decode("latin-1").rstrip()
    return {"platform": "gba", "code": code, "version": data[0xBC],
            "crc32": zlib.crc32(data) & 0xFFFFFFFF, "title": title}


class Rom:
    def __init__(self, data, is_gb):
        self.data = data
        self.is_gb = is_gb

    def offset(self, addr, n):
        base = 0 if self.is_gb else 0x08000000
        off = addr - base
        if off < 0 or off + n > len(self.data):
            raise CheckError("read 0x%X+%d is outside the ROM (size 0x%X)" % (addr, n, len(self.data)))
        return off

    def read(self, addr, n):
        off = self.offset(addr, n)
        return self.data[off:off + n]

    def u(self, addr, typ):
        width = VALUE_TYPES[typ]
        raw = self.read(addr, width)
        return int.from_bytes(raw, "little", signed=typ in SIGNED)

    def cstr(self, addr, codec, charsets, maxlen):
        if codec in (None, "ascii"):
            c = {"base": "ascii", "map": {}, "term": [0]}
        else:
            c = charsets[codec]
        cmap = c["map"]
        terms = set(c["term"])
        out = []
        terminated = False
        for i in range(maxlen):
            b = self.u(addr + i, "u8")
            if b in terms:
                terminated = True
                break
            if b in cmap:
                ch = cmap[b]
            elif c["base"] == "ascii" and 0x20 <= b <= 0x7E:
                ch = chr(b)
            else:
                ch = ""
            out.append(ch)
        return "".join(out), terminated


class Dump:
    def __init__(self, data, is_gb):
        self.data = data
        self.is_gb = is_gb

    def offset(self, addr, width):
        if self.is_gb:
            raise CheckError("GB/GBC RAM dumps are not supported by check --dump yet")
        if addr >= 0x03000000 and addr + width <= 0x03008000:
            return addr - 0x03000000
        if addr >= 0x02000000 and addr + width <= 0x02040000:
            return 0x8000 + (addr - 0x02000000)
        raise CheckError("read 0x%X+%d is outside GBA EWRAM/IWRAM" % (addr, width))

    def u(self, addr, typ):
        width = VALUE_TYPES[typ]
        off = self.offset(addr, width)
        if off + width > len(self.data):
            raise CheckError("dump is too short for 0x%X (need 0x%X bytes, have 0x%X)"
                             % (addr, off + width, len(self.data)))
        raw = self.data[off:off + width]
        return int.from_bytes(raw, "little", signed=typ in SIGNED)


def build_matches(b, info):
    return not (
        (b["gameCode"] and info["code"] not in b["gameCode"])
        or (b["version"] and info["version"] not in b["version"])
        or (b["crc32"] and info["crc32"] not in b["crc32"])
    )


def ram_addr(field, ram, dump):
    if field["addr"] is not None:
        return field["addr"]
    bf = ram[field["base"]]
    return dump.u(ram_addr(bf, ram, dump), bf["type"]) + field["offset"]


def ram_read(field, ram, dump):
    addr = ram_addr(field, ram, dump)
    if field["count"] == 1:
        return dump.u(addr, field["type"])
    return [dump.u(addr + i * field["stride"], field["type"]) for i in range(field["count"])]


# --------------------------------------------------------------------------- commands

def cmd_build(pack):
    errors, warnings = [], []
    norm = load_spec(pack, warnings, errors)
    for w in warnings:
        print("warning: %s" % w)
    if norm is None or errors:
        for e in errors:
            print("error: %s" % e, file=sys.stderr)
        return 1
    if not os.path.isfile(PACKLIB_TEMPLATE):
        print("error: missing template %s" % PACKLIB_TEMPLATE, file=sys.stderr)
        return 1
    gamedata = os.path.join(pack, "gamedata.lua")
    packlib = os.path.join(pack, "packlib.lua")
    changed_data = write_if_changed(gamedata, render_gamedata(norm))
    print(("wrote " if changed_data else "up to date: ") + gamedata)
    changed_lib = write_if_changed(packlib, read_packlib_template())
    print(("copied " if changed_lib else "up to date: ") + packlib)
    print("ok: %d build(s), %d ram field(s), %d rom table(s)" % (
        len(norm["builds"]),
        max(len(b["ram"]) for b in norm["builds"]),
        max(len(b["rom"]) for b in norm["builds"])))
    return 0


def check_manifest(pack, norm, warnings, errors):
    path = os.path.join(pack, "manifest.json")
    if not os.path.isfile(path):
        warnings.append("no manifest.json in %s" % pack)
        return
    try:
        m = load_json(path)
    except SpecError as e:
        errors.append("manifest.json: %s" % e)
        return
    variants = None
    match = m.get("match") if isinstance(m, dict) else None
    if isinstance(match, dict) and isinstance(match.get("variants"), list):
        variants = [v.get("id") for v in match["variants"] if isinstance(v, dict)]
    spec_ids = [b["id"] for b in norm["builds"]]
    if variants is None:
        if len(spec_ids) > 1:
            warnings.append("manifest.json has no match.variants (formatVersion 5); "
                            "game.variant will be nil and the first matching spec build wins")
        return
    for bid in spec_ids:
        if bid not in variants:
            warnings.append("spec build %r is not in manifest.json match.variants; it can never be selected" % bid)
    for vid in variants:
        if vid not in spec_ids:
            errors.append("manifest variant %r has no build in gamedata.json" % vid)


def cmd_check(args):
    pack = args.pack
    errors, warnings = [], []
    norm = load_spec(pack, warnings, errors)
    if norm is None or errors:
        for e in errors:
            print("error: %s" % e, file=sys.stderr)
        return 1
    check_manifest(pack, norm, warnings, errors)

    # generated code freshness
    gamedata = os.path.join(pack, "gamedata.lua")
    packlib = os.path.join(pack, "packlib.lua")
    expected_data = render_gamedata(norm)
    try:
        with open(gamedata, "r", encoding="utf-8") as f:
            if f.read() != expected_data:
                errors.append("gamedata.lua is stale; run: python3 skills/tools/packkit/packkit.py build %s" % pack)
    except FileNotFoundError:
        errors.append("missing gamedata.lua; run: python3 skills/tools/packkit/packkit.py build %s" % pack)
    expected_lib = read_packlib_template()
    try:
        with open(packlib, "r", encoding="utf-8") as f:
            if f.read() != expected_lib:
                errors.append("packlib.lua differs from the template; run: python3 skills/tools/packkit/packkit.py build %s" % pack)
    except FileNotFoundError:
        errors.append("missing packlib.lua; run: python3 skills/tools/packkit/packkit.py build %s" % pack)

    # Lua syntax check when luac is available
    luac = None
    for candidate in ("luac", "luac5.4", "luac5.5"):
        luac = shutil.which(candidate)
        if luac:
            break
    if luac and os.path.isfile(gamedata) and os.path.isfile(packlib):
        for f in (packlib, gamedata):
            r = subprocess.run([luac, "-p", f], capture_output=True, text=True)
            if r.returncode != 0:
                errors.append("%s does not compile: %s" % (f, (r.stderr or r.stdout).strip()))

    print("pack: %s" % pack)
    print("spec: %d build(s) [%s], %d charset(s)" % (
        len(norm["builds"]), ", ".join(b["id"] for b in norm["builds"]), len(norm["charsets"])))

    # ---- ROM verification
    selected = None
    rom = None
    is_gb = False
    if args.rom:
        data = None
        try:
            with open(args.rom, "rb") as f:
                data = f.read()
            info = rom_info(data)
        except (OSError, CheckError) as e:
            errors.append("rom: %s" % e)
            info = None
        if info is not None and data is not None:
            is_gb = info["platform"] in ("gb", "gbc")
            rom = Rom(data, is_gb)
            print("rom: %s %r code=%s version=%d crc32=0x%08X" % (
                info["platform"], info["title"], info["code"], info["version"], info["crc32"]))
            if args.variant:
                for b in norm["builds"]:
                    if b["id"] == args.variant:
                        selected = b
                        break
                if selected is None:
                    errors.append("rom: --variant %r is not a build id" % args.variant)
            else:
                for b in norm["builds"]:
                    if build_matches(b, info):
                        selected = b
                        break
            if selected is None:
                errors.append("rom: no build matches this ROM (code/version/crc32); check gameCode/variant in gamedata.json")
            else:
                print("build: %s" % selected["id"])

    if selected is not None and rom is not None:
        for name in sorted(selected["rom"]):
            r = selected["rom"][name]
            try:
                if r["kind"] == "string":
                    text, term = rom.cstr(r["addr"], r["codec"], norm["charsets"], r["max"])
                    if not term:
                        warnings.append("rom.%s: no terminator within max %d" % (name, r["max"]))
                    if r["expect"] is not None and text != r["expect"]:
                        errors.append("rom.%s: expected %r, got %r" % (name, r["expect"], text))
                    print("rom.strings.%s = %r" % (name, text))
                elif r["kind"] == "ptrs":
                    texts = []
                    for i in range(r["count"]):
                        at = r["table"] + i * r["ptrStride"]
                        raw = rom.u(at, "u16" if r["ptrSize"] == 2 else "u32")
                        if raw == 0:
                            texts.append("")
                            continue
                        target = r["ptrBase"] + raw + r["targetOffset"]
                        text, term = rom.cstr(target, r["codec"], norm["charsets"], r["max"])
                        if not term:
                            warnings.append("rom.%s[%d]: no terminator within max %d" % (name, i + 1, r["max"]))
                        texts.append(text)
                    if r["expect"] is not None and texts != r["expect"]:
                        for i, (want, got) in enumerate(zip(r["expect"], texts, strict=True), 1):
                            if want != got:
                                errors.append("rom.%s[%d]: expected %r, got %r" % (name, i, want, got))
                                break
                        else:
                            errors.append("rom.%s: expect length %d != count %d" % (name, len(r["expect"]), len(texts)))
                    sample = ", ".join(repr(t) for t in texts[:4])
                    more = " ..." if len(texts) > 4 else ""
                    print("rom.ptrs.%s: %d entries [%s%s]" % (name, len(texts), sample, more))
                elif r["kind"] == "records":
                    rom.offset(r["addr"], r["count"] * r["size"])
                    first = {}
                    for fname, f in sorted(r["fields"].items()):
                        first[fname] = rom.u(r["addr"] + f["offset"], f["type"])
                    print("rom.records.%s: %d x %d bytes, first=%s" % (name, r["count"], r["size"], first))
                elif r["kind"] == "table":
                    rom.offset(r["addr"], (r["count"] - 1) * r["stride"] + VALUE_TYPES[r["type"]])
                    vals = [rom.u(r["addr"] + i * r["stride"], r["type"]) for i in range(r["count"])]
                    if r["expect"] is not None and vals != r["expect"]:
                        errors.append("rom.%s: expect does not match ROM values" % name)
                    print("rom.table.%s: %d values, first=%s" % (name, len(vals), vals[:8]))
                elif r["kind"] == "bytes":
                    raw = rom.read(r["addr"], r["len"])
                    if r["expect"] is not None and raw != bytes.fromhex(r["expect"].replace(" ", "")):
                        errors.append("rom.%s: bytes do not match expect" % name)
                    print("rom.bytes.%s: %s" % (name, raw[:16].hex()))
            except CheckError as e:
                errors.append("rom.%s: %s" % (name, e))

    # ---- RAM dump verification
    if args.dump:
        if not args.rom:
            errors.append("--dump needs --rom (to pick the variant build)")
        elif selected is not None:
            try:
                with open(args.dump, "rb") as f:
                    dump_data = f.read()
                dump = Dump(dump_data, is_gb)
            except (OSError, CheckError) as e:
                errors.append("dump: %s" % e)
                dump = None
            if dump is not None:
                for name in sorted(selected["ram"]):
                    f = selected["ram"][name]
                    try:
                        val = ram_read(f, selected["ram"], dump)
                    except CheckError as e:
                        errors.append("ram.%s: %s" % (name, e))
                        continue
                    if f["expect"] is not None and val != f["expect"]:
                        errors.append("ram.%s: expected %r, got %r" % (name, f["expect"], val))
                    shown = val if not isinstance(val, list) or len(val) <= 16 else val[:16] + ["..."]
                    print("ram.%s = %r" % (name, shown))
        else:
            print("ram: skipped (no matching build)")

    for w in warnings:
        print("warning: %s" % w)
    if errors:
        for e in errors:
            print("error: %s" % e, file=sys.stderr)
        print("FAILED: %d error(s), %d warning(s)" % (len(errors), len(warnings)))
        return 1
    print("ok")
    return 0


SCAFFOLD_MAIN = """-- {name} companion pack.
--
-- Declare memory fields and ROM tables in gamedata.json, run packkit build after editing it,
-- then read them here through G (the build bound to the running ROM).
--
-- Examples:
--   local hp     = G:ram("hp")             -- scalar field
--   local party  = G:array("party")        -- array field
--   local name   = G:text("names", 1)      -- pointer-table entry
--   local rivals = G:texts("names")        -- whole decoded pointer table

local data = pack.require("gamedata")
local G = data:forGame(game)

function probe()
  if not G then return false, data:unsupported(game) end
  return G:probe()
end

function update(ui)
  if not G then return {{ ready = false, waiting = true }} end

  return {{
    ready = true,
    waiting = false,
    value = "—",
  }}
end
"""

SCAFFOLD_LAYOUT = {
    "type": "box",
    "class": "screen",
    "children": [
        {
            "type": "box",
            "class": "waiting",
            "visibleIf": "$waiting",
            "children": [
                {"type": "text", "class": "title", "text": "@NAME@"},
                {"type": "text", "class": "sub", "text": "Load a save to begin."},
            ],
        },
        {
            "type": "box",
            "class": "main",
            "visibleIf": "$ready",
            "children": [
                {
                    "type": "box",
                    "class": "header",
                    "children": [{"type": "text", "class": "title", "text": "@NAME@"}],
                },
                {
                    "type": "box",
                    "class": "panel",
                    "children": [
                        {"type": "text", "class": "label", "text": "VALUE"},
                        {"type": "text", "class": "value", "text": "{value}"},
                    ],
                },
            ],
        },
    ],
}

SCAFFOLD_CSS = """/* Starter styles. Replace with the game's own UI once art/ref/ is captured.
   Sizes are px on the 538 x 468 screen; newer packs style in `ap` units in
   art/style.src.css and build style.css with skills/tools/packkit/css.py. */

.screen {
  padding: 18px;
  display: flex;
  flex-direction: column;
  gap: 12px;
  background: #101216;
  color: #f4f4f4;
}

.waiting, .main {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.waiting {
  align-items: center;
  justify-content: center;
  text-align: center;
}

.title {
  font-size: 26px;
  font-weight: 700;
  letter-spacing: 1px;
}

.sub {
  font-size: 15px;
  letter-spacing: .5px;
  color: #9aa4b2;
}

.header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.panel {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
  background: #181c24;
  border: 1px solid #303848;
  border-radius: 10px;
}

.label {
  font-size: 13px;
  letter-spacing: 1px;
  color: #9aa4b2;
}

.value {
  font-size: 34px;
  font-weight: 700;
}
"""

SCAFFOLD_NOTES = """# {name} — notes

- Pack id: `{id}`
- Game code: `{code}`{version_note}

## Verified on device
(record what you proved on hardware here)

## Addresses
Declared in `gamedata.json`; `packkit check --rom ROM --dump DUMP` reads them offline.

## UI reference
Harness screenshots live in `art/ref/` (design reference only; never shipped).

## TODO
- Screenshot every menu into `art/ref/`
- Replace the starter layout/style with the game's own UI
- Add memory fields to `gamedata.json` and prove each one in the harness
"""


def cmd_new(args):
    pack = args.path
    if not ID_RE.match(args.id) or len(args.id) > 64:
        print("error: --id must be lowercase letters, digits and '-' (max 64 chars)", file=sys.stderr)
        return 1
    if not ID_RE.match(args.variant):
        print("error: --variant must be lowercase letters, digits and '-'", file=sys.stderr)
        return 1
    if not CODE_RE.match(args.game_code):
        print("error: --game-code looks invalid", file=sys.stderr)
        return 1
    name = args.name or args.id
    if os.path.exists(pack):
        try:
            nonempty = (not os.path.isdir(pack)) or bool(os.listdir(pack))
        except OSError as e:
            print("error: cannot inspect %s: %s" % (pack, e), file=sys.stderr)
            return 1
        if nonempty:
            print("error: %s already exists and is not empty" % pack, file=sys.stderr)
            return 1

    variant = {"id": args.variant, "gameCode": args.game_code}
    if args.version is not None:
        variant["version"] = args.version

    manifest = {
        "id": args.id,
        "name": name,
        "version": "0.1.0",
        "author": args.author or "",
        "formatVersion": 5,
        "match": {"variants": [variant]},
        "tickHz": 4,
        "layout": "layout.json",
        "styles": ["style.css"],
        "script": "main.lua",
    }
    build = {"id": args.variant, "gameCode": [args.game_code]}
    if args.version is not None:
        build["version"] = args.version
    spec = {
        "specVersion": 1,
        "charsets": {},
        "ram": {},
        "rom": {},
        "builds": [build],
    }

    ref_dir = os.path.join(pack, "art", "ref")
    try:
        os.makedirs(ref_dir, exist_ok=True)
    except OSError as e:
        print("error: cannot create %s: %s" % (ref_dir, e), file=sys.stderr)
        return 1
    write_if_changed(os.path.join(pack, "manifest.json"), json.dumps(manifest, indent=2) + "\n")
    write_if_changed(os.path.join(pack, "gamedata.json"), json.dumps(spec, indent=2) + "\n")
    write_if_changed(os.path.join(pack, "main.lua"), SCAFFOLD_MAIN.format(name=name))
    layout_text = json.dumps(SCAFFOLD_LAYOUT, indent=2).replace("@NAME@", json.dumps(name)[1:-1])
    write_if_changed(os.path.join(pack, "layout.json"), layout_text + "\n")
    write_if_changed(os.path.join(pack, "style.css"), SCAFFOLD_CSS)
    write_if_changed(os.path.join(pack, "preview-data.json"),
                     json.dumps({"ready": True, "waiting": False, "value": "READY"}, indent=2) + "\n")
    version_note = ("\n- Version: %d" % args.version) if args.version is not None else ""
    write_if_changed(os.path.join(pack, "NOTES.md"),
                     SCAFFOLD_NOTES.format(name=name, id=args.id, code=args.game_code, version_note=version_note))
    write_if_changed(os.path.join(pack, "art", "ref", ".gitkeep"), "")

    print("created pack at %s" % pack)
    rc = cmd_build(pack)
    if rc != 0:
        return rc
    print("next: python3 skills/tools/packkit/packkit.py check %s --rom <ROM>" % pack)
    return 0


def main():
    ap = argparse.ArgumentParser(description="Scaffold, build and check declarative GBADuo companion packs.")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_new = sub.add_parser("new", help="create a new pack scaffold")
    p_new.add_argument("path")
    p_new.add_argument("--id", required=True, help="pack id (lowercase letters, digits, '-')")
    p_new.add_argument("--name", help="display name (defaults to --id)")
    p_new.add_argument("--author", default="")
    p_new.add_argument("--game-code", required=True, help="4-letter GBA code (e.g. BPRE) or CGB-XXXX")
    p_new.add_argument("--variant", default="us", help="variant id for manifest match.variants (default: us)")
    p_new.add_argument("--version", type=int, help="ROM header version byte to pin (optional)")
    p_new.set_defaults(func=cmd_new)

    p_build = sub.add_parser("build", help="write gamedata.lua and refresh packlib.lua from gamedata.json")
    p_build.add_argument("pack")
    p_build.set_defaults(func=cmd_build)

    p_check = sub.add_parser("check", help="validate gamedata.json, generated files, ROM tables and RAM fields")
    p_check.add_argument("pack")
    p_check.add_argument("--rom", help="ROM file to verify ROM tables and select the build")
    p_check.add_argument("--dump", help="RAM dump from play.py dump:NAME (needs --rom)")
    p_check.add_argument("--variant", help="force a spec build id instead of matching the ROM")
    p_check.set_defaults(func=cmd_check)

    args = ap.parse_args()
    try:
        rc = args.func(args.pack) if args.func is cmd_build else args.func(args)
    except SpecError as e:
        print("error: %s" % e, file=sys.stderr)
        rc = 1
    sys.exit(rc)


if __name__ == "__main__":
    main()
