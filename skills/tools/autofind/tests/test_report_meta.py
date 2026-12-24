from __future__ import annotations

import unittest

import support  # noqa: F401
import report


class MetaLinesTests(unittest.TestCase):
    def test_markdown_shows_where_the_save_sits_in_ram(self):
        rep = report.Report({}, {"ram_map": {"view": "xor:0x9F", "offset": "0x100", "addr": "0x02000000", "length": "0x7C14"}})
        md = report.markdown(rep)
        self.assertIn("save in RAM: xor:0x9F, file offset 0x100 at 0x02000000 (0x7C14 bytes)", md)

    def test_markdown_shows_the_ram_note(self):
        md = report.markdown(report.Report({}, {"ram_map": None, "ram_note": "the save has 2 copies in RAM"}))
        self.assertIn("ram map: the save has 2 copies in RAM", md)

    def test_markdown_shows_the_mirror_distance(self):
        md = report.markdown(report.Report({}, {"mirror_shift": "+0x800"}))
        self.assertIn("saved copy sits +0x800 from the variable the game plays on", md)

    def test_markdown_shows_the_record_stride(self):
        md = report.markdown(report.Report({}, {"record_stride": "0xA4"}))
        self.assertIn("records repeat every 0xA4", md)

    def test_markdown_without_map_has_neither_line(self):
        md = report.markdown(report.Report({}, {"ram_map": None}))
        self.assertNotIn("RAM", md)


if __name__ == "__main__":
    unittest.main()
