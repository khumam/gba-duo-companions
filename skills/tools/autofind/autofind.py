#!/usr/bin/env python3
"""autofind: find and prove GBA RAM addresses from a pack's scenarios.yaml. See AUTOFIND.md."""
from __future__ import annotations

import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import checksum  # noqa: E402
import harnessio  # noqa: E402
import pipeline  # noqa: E402
import report  # noqa: E402
import savekit  # noqa: E402
import scenario  # noqa: E402

TEMPLATE = """\
# autofind scenario: how to find this game's values, and what was already tried.
# Run:  python3 -I skills/tools/autofind/autofind.py run <this pack>
# Guide: skills/tools/autofind/AUTOFIND.md   Example: skills/tools/autofind/scenarios.example.yaml
game: {{rom: {rom}, save: {save}{variant}}}
save:
  transform: none            # none | swap8 | swap16 (see: autofind sav inspect <save>)
  checksum: []               # e.g. [{{type: sum16, range: [0x0, 0x7FC], at: 0x7FC}}] when the game checks the save
boot:
  steps: ""                  # play.py steps that reach the game's field/menu, e.g. "w900 st w150 a w200"
  # ready: {{addr: 0x03000000, type: u8, equals: 255, timeout: 1200}}   # wait for a RAM flag instead of blind frames
states: {{}}                   # named states: menu-item: {{from: boot, steps: "sel w60", hold: 0x4}}
fields: []                   # one entry per value, for example:
  # - name: hp
  #   type: u16              # u8 | u16 | u32 | auto
  #   known: 120             # the value shown in game (or read from the save)
  #   range: [1, 999]
  #   read_in: menu-item     # a state where the game itself reads the value
  #   probes: [{{steps: a, is: down}}]
  #   sav: {{find: auto}}      # also locate it in the .sav and map it with sentinels
"""


def _fail(msg: str) -> int:
    print(f"autofind: {msg}", file=sys.stderr)
    return 2


def _read(path: str) -> bytes:
    with open(path, "rb") as f:
        return f.read()


def _num(text: str) -> int:
    return int(text, 0)


def _cmd_init(a) -> int:
    pack = a.pack
    target = os.path.join(pack, "scenarios.yaml")
    if os.path.exists(target):
        return _fail(f"{target} already exists; edit it or delete it first")
    if not os.path.isdir(pack):
        return _fail(f"{pack} is not a folder")
    variant = ""
    mf = os.path.join(pack, "manifest.json")
    if os.path.isfile(mf):
        try:
            with open(mf, encoding="utf-8") as f:
                variants = (json.load(f).get("match") or {}).get("variants") or []
            if variants and variants[0].get("id"):
                variant = f", variant: {variants[0]['id']}"
        except (ValueError, OSError):
            pass
    rel = lambda p: os.path.relpath(p, pack) if p else "path/to/game.gba"  # noqa: E731
    rom, save = rel(a.rom), (rel(a.save) if a.save else "path/to/game.sav")
    with open(target, "w", encoding="utf-8") as f:
        f.write(TEMPLATE.format(rom=rom, save=save, variant=variant))
    print(f"wrote {target}")
    if a.rom and os.path.isfile(a.rom):
        head = _read(a.rom)[0xA0:0xB0]
        print(f"ROM: title {head[:12].decode('ascii', 'replace').strip(chr(0))!r}, game code {head[12:16].decode('ascii', 'replace')!r}")
    if a.save and os.path.isfile(a.save):
        info = savekit.inspect(_read(a.save))
        print(f"save: {info['kind']} ({info['size']} bytes), looks byte-swapped: {info['swap_guess']}")
    return 0


def _report_text(pack: str) -> str:
    p = os.path.join(report.out_dir(pack), "autofind-report.md")
    if not os.path.isfile(p):
        raise scenario.ScenarioError(f"no report yet in {pack}: run 'autofind run {pack}' first")
    with open(p, encoding="utf-8") as f:
        return f.read()


def _cmd_run(a) -> int:
    only = [x for x in (a.fields or "").split(",") if x] or None
    rep = pipeline.run(a.pack, only=only, harness_bin=a.harness)
    report.write_report(a.pack, rep)
    sys.stdout.write(report.markdown(rep))
    if rep.meta.get("error"):
        print(f"autofind: {rep.meta['error']}", file=sys.stderr)
        return 2
    if a.strict and any(v.status != "proven" for v in rep.fields.values()):
        return 1
    return 0


def _cmd_report(a) -> int:
    sys.stdout.write(_report_text(a.pack))
    return 0


def _load_fragment(pack: str) -> report.Report:
    """Rebuild a Report from the JSON report so export works without re-running."""
    p = os.path.join(report.out_dir(pack), "autofind-report.json")
    if not os.path.isfile(p):
        raise scenario.ScenarioError(f"no report in {pack}: run 'autofind run {pack}' first")
    with open(p, encoding="utf-8") as f:
        js = json.load(f)
    import verdict
    fields = {}
    width = {"u8": 1, "u16": 2, "u32": 4}
    for name, d in js["fields"].items():
        cands = [(int(c["addr"], 16), verdict.Evidence(set(c["identity"]), set(c["live"]), c["stable"], c["value"]))
                 for c in d["candidates"]]
        fields[name] = verdict.Verdict(d["status"], None if d["addr"] is None else int(d["addr"], 16),
                                       width.get(d["type"]), [int(x, 16) for x in d["mirrors"]], cands, d["reason"], d.get("notes", []))
    return report.Report(fields, js.get("meta", {}))


def _cmd_export(a) -> int:
    rep = _load_fragment(a.pack)
    for line in report.export_to_gamedata(a.pack, rep, a.status, a.force):
        print(line)
    return 0


def _cmd_checksum_find(a) -> int:
    scn = scenario.load(pipeline._find_scenario(a.pack))
    binary = a.harness or os.environ.get("GBADUO_HARNESS") or "/tmp/h/gba-harness"
    try:
        oracle = checksum.Oracle(scn, binary)
    except checksum.OracleError as e:
        return _fail(str(e))
    print(f"view: {scn.save.view}; the game rejects a save that boots like a new game "
          f"(accept limit {oracle.threshold} differing bytes)", file=sys.stderr)
    samples = []
    for path in a.sample or []:
        raw = savekit.apply_layer(scn.save.transform, _read(path))
        # an xor key can change with every save the game writes: read each sample with its own key
        view = savekit.guess_view(raw) if scn.save.view.startswith("xor:") else scn.save.view
        if view != scn.save.view:
            print(f"sample {path}: view {view}", file=sys.stderr)
        sample = savekit.apply_layer(view, raw)
        if len(sample) != len(oracle.view):
            return _fail(f"sample {path} is {len(sample)} bytes, the save is {len(oracle.view)}")
        samples.append(sample)
    out = checksum.discover(oracle.view, oracle.accepts, a.step, log=lambda m: print(m, file=sys.stderr),
                            samples=samples)
    print(f"boots: {oracle.boots}")
    if not out["spans"]:
        print("no byte of the save is covered by a check: edits are accepted as they are")
        return 0
    for lo, hi in out["spans"]:
        print(f"covered: 0x{lo:X}-0x{hi:X} ({hi - lo} bytes)")
    if not out["verified"]:
        print(f"no recipe proven ({len(out['candidates'])} candidate(s) tried): the algorithm is not one of "
              f"bytesum / sum16 / sum32 / crc32 over one range, see AUTOFIND.md")
        return 2
    print("add to scenarios.yaml (offsets are in the save.view layout):\nsave:\n  checksum:")
    for r in out["verified"]:
        items = ", ".join(f"{k}: {json.dumps(v)}" for k, v in r.items())
        print(f"    - {{{items}}}")
    return 0


def _cmd_sav(a) -> int:
    c = a.sav_cmd
    if c == "inspect":
        info = savekit.inspect(_read(a.file))
        print(f"size: {info['size']} bytes\nkind: {info['kind']}\nlooks byte-swapped (swap8): {info['swap_guess']}")
        print(f"suggested save.view: {info['view_guess']}")
        for off, text in info["strings"][:40]:
            print(f"  0x{off:X}: {text}")
    elif c == "find":
        data = _read(a.file)
        data = savekit.apply_layer(a.view, data)
        widths = [1, 2, 4] if a.width == "all" else [int(a.width)]
        value = _num(a.value)
        for w in widths:
            for off in savekit.find_value(data, value, w):
                print(f"0x{off:X} u{8 * w}")
    elif c == "checksum-find":
        return _cmd_checksum_find(a)
    elif c == "diff":
        for start, n in savekit.diff(_read(a.file), _read(a.other)):
            print(f"0x{start:X} +{n}")
    elif c == "patch":
        if os.path.abspath(a.out) == os.path.abspath(a.file):
            return _fail("OUT must differ from FILE (the original is never modified)")
        data = savekit.patch(_read(a.file), _num(a.at), _num(a.value), int(a.width))
        if a.fix_checksum:
            data = savekit.fix_checksum(data, json.loads(a.fix_checksum))
        with open(a.out, "wb") as f:
            f.write(data)
        print(f"wrote {a.out}")
    elif c == "markers":
        if os.path.abspath(a.out) == os.path.abspath(a.file):
            return _fail("OUT must differ from FILE")
        data = _read(a.file)
        with open(a.out, "wb") as f:
            f.write(savekit.markers(data, _num(a.lo), len(data) if a.hi is None else _num(a.hi)))
        print(f"wrote {a.out}")
    elif c == "swap8":
        if os.path.abspath(a.out) == os.path.abspath(a.file):
            return _fail("OUT must differ from FILE")
        with open(a.out, "wb") as f:
            f.write((savekit.swap16 if a.sixteen else savekit.swap8)(_read(a.file)))
        print(f"wrote {a.out}")
    return 0


def _parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(prog="autofind", description=__doc__)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("init", help="write a scenarios.yaml template at the pack root")
    p.add_argument("pack")
    p.add_argument("--rom")
    p.add_argument("--save")
    p = sub.add_parser("run", help="search every field in scenarios.yaml and print the report")
    p.add_argument("pack")
    p.add_argument("--fields", help="comma-separated field names")
    p.add_argument("--harness", help="gba-harness binary (default $GBADUO_HARNESS or /tmp/h/gba-harness)")
    p.add_argument("--strict", action="store_true", help="exit 1 unless every field is proven")
    p = sub.add_parser("report", help="reprint the last report")
    p.add_argument("pack")
    p = sub.add_parser("export", help="merge proven fields of the last report into gamedata.json")
    p.add_argument("pack")
    p.add_argument("--status", choices=("proven", "likely"), default="proven")
    p.add_argument("--force", action="store_true", help="overwrite a different address already in gamedata.json")
    s = sub.add_parser("sav", help="save-file tools")
    ss = s.add_subparsers(dest="sav_cmd", required=True)
    p = ss.add_parser("inspect")
    p.add_argument("file")
    p = ss.add_parser("find")
    p.add_argument("file")
    p.add_argument("value")
    p.add_argument("--width", default="all", choices=("all", "1", "2", "4"))
    p.add_argument("--view", default="none",
                   help="search the file in this layout: none | swap8 | swap16 | xor:0xNN, joined with + "
                        "(EEPROM saves are usually swap8; `sav inspect` suggests one)")
    p = ss.add_parser("checksum-find", help="find the save checksum by asking the game (needs scenarios.yaml)")
    p.add_argument("pack")
    p.add_argument("--step", type=lambda x: int(x, 0), help="bytes between probes (default size/64, at least 0x100)")
    p.add_argument("--sample", action="append", metavar="SAVE",
                   help="another valid save of the same game (repeat it); the checksum has to fit all of them")
    p.add_argument("--harness")
    p = ss.add_parser("diff")
    p.add_argument("file")
    p.add_argument("other")
    p = ss.add_parser("patch")
    p.add_argument("file")
    p.add_argument("out")
    p.add_argument("--at", required=True)
    p.add_argument("--value", required=True)
    p.add_argument("--width", required=True, choices=("1", "2", "4"))
    p.add_argument("--fix-checksum", help='JSON recipe, e.g. \'{"type":"sum16","range":[0,30],"at":30}\'')
    p = ss.add_parser("markers")
    p.add_argument("file")
    p.add_argument("out")
    p.add_argument("--lo", default="0")
    p.add_argument("--hi")
    p = ss.add_parser("swap8")
    p.add_argument("file")
    p.add_argument("out")
    p.add_argument("--16", dest="sixteen", action="store_true", help="swap bytes of each u16 instead")
    return ap


def main(argv: list | None = None) -> int:
    args = _parser().parse_args(argv)
    handler = {"init": _cmd_init, "run": _cmd_run, "report": _cmd_report, "export": _cmd_export, "sav": _cmd_sav}[args.cmd]
    try:
        return handler(args)
    except (scenario.ScenarioError, pipeline.PipelineError, harnessio.HarnessError) as e:
        return _fail(str(e))
    except (OSError, ValueError) as e:
        return _fail(str(e))


if __name__ == "__main__":
    sys.exit(main())
