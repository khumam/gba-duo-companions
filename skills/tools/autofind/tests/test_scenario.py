from __future__ import annotations

import json
import tempfile
import unittest
from pathlib import Path

import support  # noqa: F401  (puts the autofind folder on sys.path)
import miniyaml
import scenario

EXAMPLE = """\
version: 1
game: {rom: ROMs/Boktai (USA).gba, save: ROMs/Boktai (USA) (Sample).sav, variant: us}
save:
  transform: none            # none | swap8 | swap16
  checksum: []
boot:
  steps: "w900 st w150 st w150 a w200"
  ready: {addr: 0x03002A9E, type: u8, equals: 255, timeout: 1200}
states:
  field: {from: boot}
  menu-item: {from: field, steps: "sel w60"}
fields:
  - name: lifeNow
    type: u16
    known: 5000
    range: [1, 60000]
    read_in: menu-item
    probes:
      - {steps: "a", is: down}
  - name: gold
    type: u32
    known: 1234
    sav: {find: auto}
"""


def write(d: str, text: str, name: str = "scenarios.yaml") -> str:
    p = Path(d) / name
    p.write_text(text)
    return str(p)


class MiniYamlTests(unittest.TestCase):
    def test_parses_spec_example(self):
        doc = miniyaml.loads(EXAMPLE)
        self.assertEqual(doc["fields"][1]["known"], 1234)
        self.assertEqual(doc["boot"]["ready"]["addr"], 0x03002A9E)
        self.assertEqual(doc["boot"]["ready"]["addr"], 50342558)
        self.assertEqual(doc["fields"][0]["range"], [1, 60000])
        self.assertEqual(doc["states"]["menu-item"], {"from": "field", "steps": "sel w60"})
        self.assertEqual(doc["save"]["checksum"], [])
        self.assertEqual(doc["game"]["rom"], "ROMs/Boktai (USA).gba")

    def test_scalars_and_nesting(self):
        doc = miniyaml.loads("a: -5\nb: true\nc: null\nd: 'x # y'\ne:\n  - 1\n  - two\n  - {k: [1, 2]}\nf: bare words here\n")
        self.assertEqual(doc, {"a": -5, "b": True, "c": None, "d": "x # y", "e": [1, "two", {"k": [1, 2]}],
                               "f": "bare words here"})

    def test_list_of_maps_with_deeper_keys(self):
        doc = miniyaml.loads("xs:\n  - name: a\n    n: 1\n  - name: b\n    sub:\n      z: 2\n")
        self.assertEqual(doc, {"xs": [{"name": "a", "n": 1}, {"name": "b", "sub": {"z": 2}}]})

    def test_tab_indent_reports_line(self):
        with self.assertRaises(miniyaml.YamlError) as cm:
            miniyaml.loads("a: 1\nb:\n\t- 2\n")
        self.assertIn("3", str(cm.exception))

    def test_bad_flow_reports_line(self):
        with self.assertRaises(miniyaml.YamlError) as cm:
            miniyaml.loads("a: 1\nb: {x: 1\n")
        self.assertIn("2", str(cm.exception))


class ScenarioTests(unittest.TestCase):
    def load(self, text: str, name: str = "scenarios.yaml"):
        d = tempfile.mkdtemp()
        self.addCleanup(lambda: __import__("shutil").rmtree(d, ignore_errors=True))
        return scenario.load(write(d, text, name)), d

    def test_save_view_loads_and_validates(self):
        with tempfile.TemporaryDirectory() as d:
            scn = scenario.load(write(d, EXAMPLE.replace("transform: none", "transform: none\n  view: swap8")))
        self.assertEqual((scn.save.transform, scn.save.view), ("none", "swap8"))
        self.expect_error(EXAMPLE.replace("transform: none", "view: sideways"), "view")

    def test_save_ram_map_and_menu(self):
        base = EXAMPLE.replace("transform: none            # none | swap8 | swap16", "transform: none")
        scn, _ = self.load(base)
        self.assertEqual((scn.save.ram, scn.save.menu), ("auto", None))
        scn, _ = self.load(base.replace("transform: none", "transform: none\n  ram: none"))
        self.assertIsNone(scn.save.ram)
        scn, _ = self.load(base.replace("transform: none", "transform: none\n  ram: {offset: 0x100, addr: 0x02000000, length: 0x7C14}"))
        self.assertEqual(scn.save.ram, {"offset": 0x100, "addr": 0x02000000, "length": 0x7C14})
        scn, _ = self.load(base.replace("transform: none", 'transform: none\n  menu: {from: field, steps: "st w60 a w300"}'))
        self.assertEqual((scn.save.menu.from_, scn.save.menu.steps), ("field", "st w60 a w300"))
        for bad in ("ram: sideways", "ram: {offset: 0x100}", "ram: {offset: 1, addr: 0x08000000, length: 4}",
                    "ram: {offset: 1, addr: 0x02000000, length: 0}", "menu: {from: nowhere, steps: a}", "menu: {from: boot}"):
            with self.assertRaises(scenario.ScenarioError, msg=bad):
                self.load(base.replace("transform: none", "transform: none\n  " + bad))

    def test_state_hold_keys(self):
        text = EXAMPLE.replace('menu-item: {from: field, steps: "sel w60"}', 'menu-item: {from: field, steps: "sel w60", hold: 0x4}')
        with tempfile.TemporaryDirectory() as d:
            scn = scenario.load(write(d, text))
        self.assertEqual(scn.states["menu-item"].hold, 4)
        self.assertIsNone(scn.states["field"].hold)
        self.expect_error(EXAMPLE.replace('menu-item: {from: field, steps: "sel w60"}',
                                          'menu-item: {from: field, hold: lots}'), "hold")

    def test_valid_file_loads(self):
        scn, d = self.load(EXAMPLE)
        self.assertEqual(scn.fields[0].type, "u16")
        self.assertEqual(scn.fields[0].range, (1, 60000))
        self.assertEqual(scn.fields[0].probes[0].is_, "down")
        self.assertEqual(scn.states["menu-item"].from_, "field")
        self.assertEqual(scn.boot.ready.equals, 255)
        self.assertTrue(scn.game["rom"].startswith(d))

    def expect_error(self, text: str, *needles: str):
        with self.assertRaises(scenario.ScenarioError) as cm:
            self.load(text)
        for n in needles:
            self.assertIn(n, str(cm.exception))

    def test_field_without_identity_source_rejected(self):
        self.expect_error(EXAMPLE + "  - name: mystery\n    type: u8\n", "mystery")

    def test_sav_find_needs_known(self):
        self.expect_error(EXAMPLE + "  - name: nosee\n    type: u8\n    sav: {find: auto}\n", "nosee", "known")

    def test_unknown_type_rejected(self):
        self.expect_error(EXAMPLE.replace("type: u16", "type: u64"), "lifeNow", "type")

    def test_read_in_must_name_a_state(self):
        self.expect_error(EXAMPLE.replace("read_in: menu-item", "read_in: nowhere"), "lifeNow", "nowhere")

    def test_state_cycle_rejected(self):
        self.expect_error(EXAMPLE.replace("field: {from: boot}", "field: {from: menu-item}"), "cycle")

    def test_bad_transform_rejected(self):
        self.expect_error(EXAMPLE.replace("transform: none", "transform: rot13"), "transform")

    def test_probe_rule_needs_its_argument(self):
        self.expect_error(EXAMPLE.replace("is: down", "is: delta"), "lifeNow", "delta")

    def test_duplicate_field_names_rejected(self):
        self.expect_error(EXAMPLE + "  - name: gold\n    type: u8\n    known: 1\n", "gold", "duplicate")

    def test_json_scenario_loads(self):
        doc = miniyaml.loads(EXAMPLE)
        d = tempfile.mkdtemp()
        self.addCleanup(lambda: __import__("shutil").rmtree(d, ignore_errors=True))
        p = Path(d) / "scenarios.json"
        p.write_text(json.dumps(doc))
        self.assertEqual(scenario.load(str(p)).fields[1].name, "gold")


if __name__ == "__main__":
    unittest.main()
