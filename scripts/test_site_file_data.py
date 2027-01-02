#!/usr/bin/env python3
"""Unit tests of the builder of /file-data/, scripts/site_file_data.py. Run by
scripts/test-check-site.sh. Standard library only."""
import importlib.util
import json
import pathlib
import tempfile
import types
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("site_file_data", ROOT / "scripts" / "site_file_data.py")
data = importlib.util.module_from_spec(spec)
spec.loader.exec_module(data)

SWIFT = '''
    nonisolated static func title(of item: MetadataItem) -> LocalizedStringResource {
        switch item {
        case .location: LocalizedStringResource("Location", table: "Honesty")
        case .dateAndTime: LocalizedStringResource("Date and Time Taken", table: "Honesty")
        }
    }

    static func explanation(of item: MetadataItem) -> LocalizedStringResource {
        switch item {
        case .location: LocalizedStringResource("Latitude.", table: "Honesty")
        }
    }
'''
LIST = {
    "format": 1,
    "photos": {
        "allowed": [
            {"name": "ImageWidth", "directory": "primary", "tag": "0x0100", "formats": ["raw"], "kept": "always"},
            {"name": "GPSLatitude", "directory": "gps", "tag": "0x0002", "formats": ["raw", "heif", "jpeg"], "switches": ["location"]},
        ],
        "leftOut": {"tags": [{"name": "BodySerialNumber", "directory": "exif", "tag": "0xA431"}],
                    "blocks": ["jpeg:COM"], "imageIODictionaries": ["{IPTC}"], "directories": ["gps"]},
    },
    "videos": {
        "allowed": [{"key": "com.apple.quicktime.location.ISO6709", "switches": ["location"]},
                    {"key": "a.b<c>", "kept": "at a high frame rate"}],
        "leftOut": {"keys": ["com.apple.quicktime.content.identifier"]},
    },
}
LABELS = {"photos": "Photos", "videos": "Videos", "photoTags": "Photo tags", "photoParts": "Other parts", "videoKeys": "Video entries"}


class Titles(unittest.TestCase):
    def test_the_titles_are_the_apps_and_not_the_explanations(self):
        self.assertEqual(data.switch_titles(SWIFT), {"location": "Location", "dateAndTime": "Date and Time Taken"})

    def test_a_file_without_the_titles_stops_the_build(self):
        for swift in ("struct Other {}", "static func title(of item: MetadataItem) {\n    }\n"):
            with self.assertRaisesRegex(data.FileDataError, "titles can't be read"):
                data.switch_titles(swift)


class Items(unittest.TestCase):
    def test_a_photo_tag_names_its_place_and_its_formats_unless_all_have_it(self):
        raw, every = LIST["photos"]["allowed"]
        self.assertEqual(data.photo_item(raw), '<li><code>ImageWidth</code> <span class="text-muted">TIFF 0x0100 · DNG</span></li>')
        self.assertEqual(data.photo_item(every), '<li><code>GPSLatitude</code> <span class="text-muted">GPS 0x0002</span></li>')
        self.assertIn("Exif 0xA431</span>", data.photo_item(LIST["photos"]["leftOut"]["tags"][0]))

    def test_a_video_key_is_escaped_and_says_what_keeps_it(self):
        switched, kept = LIST["videos"]["allowed"]
        self.assertEqual(data.video_item(switched), "<li><code>com.apple.quicktime.location.ISO6709</code></li>")
        self.assertEqual(data.video_item(kept), '<li><code>a.b&lt;c&gt;</code> <span class="text-muted">at a high frame rate</span></li>')

    def test_an_empty_list_has_no_heading(self):
        self.assertEqual(data.listing("Photos", []), "")
        self.assertEqual(data.listing("Photos", [data.code_item("{IPTC}")]), "<h3>Photos</h3><ul><li><code>{IPTC}</code></li></ul>")


class Sections(unittest.TestCase):
    def test_each_entry_is_in_its_list(self):
        lists = data.sections(LIST, data.switch_titles(SWIFT), LABELS)
        self.assertIn("ImageWidth", lists["always"])
        self.assertIn("<h3>Videos</h3><ul><li><code>a.b&lt;c&gt;", lists["always"])
        self.assertNotIn("GPSLatitude", lists["always"])
        self.assertTrue(lists["switched"].startswith("<h3>Location</h3><ul><li><code>GPSLatitude"))
        self.assertIn("location.ISO6709", lists["switched"])
        self.assertNotIn("Date and Time Taken", lists["switched"])
        self.assertIn("<h3>Photo tags</h3><ul><li><code>BodySerialNumber", lists["leftOut"])
        self.assertIn("<h3>Other parts</h3><ul><li><code>jpeg:COM</code></li><li><code>{IPTC}</code></li></ul>", lists["leftOut"])
        self.assertIn("<h3>Video entries</h3><ul><li><code>com.apple.quicktime.content.identifier", lists["leftOut"])

    def test_a_switch_without_a_title_stops_the_build(self):
        with self.assertRaisesRegex(data.FileDataError, "names the switches location, which"):
            data.sections(LIST, {"dateAndTime": "Date and Time Taken"}, LABELS)


class Build(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        (self.root / "docs").mkdir()
        (self.root / "App/NopeUI").mkdir(parents=True)
        (self.root / "out").mkdir()
        (self.root / data.SOURCE).write_text(json.dumps(LIST), encoding="utf-8")
        (self.root / data.TITLES).write_text(SWIFT, encoding="utf-8")
        self.filled = {}

        def fail(message):
            raise SystemExit(message)

        def fill(template, values):
            self.filled.update(values, template=template)
            return "main"

        self.site = types.SimpleNamespace(
            ROOT=self.root, DOC="doc", META_DL="dl", fail=fail, fill=fill, page_text=str,
            texts=lambda page, source: dict(page["text"]), plain=lambda entry: entry["md"], md=lambda entry: entry["md"],
            check_last_updated=lambda *arguments: self.filled.update(checked=arguments),
            last_change=lambda path, extract=None: path)
        self.page = {"lastUpdated": "2026-12-30", "title": {"md": "T"}, "description": {"md": "D"}, "text": dict(LABELS)}

    def test_the_page_and_the_data_file_are_built(self):
        page = data.build(self.site, self.root / "out", self.page, "1.3.0")
        self.assertEqual(page, {"title": "T", "description": "D", "main": "main"})
        self.assertEqual((self.root / "out/file-data.json").read_bytes(), (self.root / data.SOURCE).read_bytes())
        self.assertEqual((self.filled["template"], self.filled["versionValue"], self.filled["lastUpdatedValue"]),
                         ("file-data.html", "1.3.0", "2026-12-30"))
        self.assertIn("ImageWidth", self.filled["always"])
        self.assertEqual(self.filled["checked"], (data.CONTENT, "2026-12-30", [data.CONTENT, data.SOURCE]))

    def test_a_list_the_page_cannot_show_stops_the_build(self):
        (self.root / data.TITLES).write_text(SWIFT.replace("case .location", "case .place"), encoding="utf-8")
        with self.assertRaisesRegex(SystemExit, "names the switches location"):
            data.build(self.site, self.root / "out", self.page, "1.3.0")
        self.assertFalse((self.root / "out/file-data.json").exists())

    def test_llms_gets_one_line_under_its_heading(self):
        page = {"llmsHeading": {"md": "Data"}, "llmsData": {"md": "The list"}, "llmsDataLine": {"md": "As JSON."}}
        self.assertEqual(data.llms_lines("https://example.org", page),
                         ["", "## Data", "", "- [The list](https://example.org/file-data.json): As JSON."])


if __name__ == "__main__":
    unittest.main()
