#!/usr/bin/env python3
"""Unit tests of store/screenshots/tools/compose.py (#286), with small synthetic captures and the
site's own fonts and wordmark. Run by scripts/test-compose-screenshots.sh. Needs Pillow."""
import contextlib
import io
import json
import pathlib
import runpy
import sys
import tempfile
import unittest
import unittest.mock

from PIL import Image

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import compose  # noqa: E402

ROOT = compose.ROOT
FONTS = ROOT / "site/assets/fonts"
WORDMARK = (ROOT / "site/assets/wordmark.svg").read_text(encoding="utf-8")


def capture(width=200, height=430):
    """A capture as the Simulator's masked screenshot has it: grey screen, transparent corners."""
    image = Image.new("RGBA", (width, height), (90, 90, 90, 255))
    for x in range(10):
        for y in range(10):
            image.putpixel((x, y), (0, 0, 0, 0))
    return image


def quiet(function, *args):
    with contextlib.redirect_stdout(io.StringIO()) as out:
        result = function(*args)
    return result, out.getvalue()


class WrapTests(unittest.TestCase):
    measure = staticmethod(len)

    def test_a_line_that_fits_stays_whole(self):
        self.assertEqual(compose.wrap(self.measure, "No RAW", 10), ["No RAW"])

    def test_two_lines_are_balanced(self):
        # Greedy would give "Unprocessed RAW." / "One frame."; balanced keeps the longer line short.
        self.assertEqual(compose.wrap(self.measure, "Unprocessed RAW. One frame.", 16),
                         ["Unprocessed", "RAW. One frame."])

    def test_three_lines_stay_greedy(self):
        self.assertEqual(compose.wrap(self.measure, "aa bb cc dd ee", 5), ["aa bb", "cc dd", "ee"])

    def test_a_word_wider_than_the_line_gets_its_own_line(self):
        self.assertEqual(compose.wrap(self.measure, "Cryptographically signed", 5),
                         ["Cryptographically", "signed"])


class GeometryTests(unittest.TestCase):
    def test_baseline_follows_the_css_line_box(self):
        self.assertAlmostEqual(compose.baseline(0, 100, 1.0), (1.0 - 1.20995) / 2 * 100 + 96.875)

    def test_every_path_command_is_read(self):
        polygons = compose.path_polygons("M0 0 L10 0 V10 H0 Z M0 0 Q5 5 10 0", 2, 1, 1, steps=2)
        self.assertEqual(polygons[0], [(1, 1), (21, 1), (21, 21), (1, 21)])
        self.assertEqual(polygons[1], [(1, 1), (11.0, 6.0), (21.0, 1.0)])

    def test_a_repeated_command_and_a_second_moveto_start_new_points_and_polygons(self):
        polygons = compose.path_polygons("M0 0 L1 0 2 0 M5 5 L6 5", 1, 0, 0)
        self.assertEqual(polygons, [[(0, 0), (1, 0), (2, 0)], [(5, 5), (6, 5)]])

    def test_nonzero_fill_fills_overlaps_once_and_leaves_holes_open(self):
        outer = [(0, 0), (10, 0), (10, 10), (0, 10)]
        hole = [(3, 3), (3, 7), (7, 7), (7, 3)]  # opposite winding: a hole
        mask = compose.fill_nonzero([outer, hole], 12, 12)
        self.assertEqual(mask.getpixel((1, 5)), 255)
        self.assertEqual(mask.getpixel((5, 5)), 0)
        overlap = compose.fill_nonzero([outer, [(2, 2), (8, 2), (8, 8), (2, 8)]], 12, 12)
        self.assertEqual(overlap.getpixel((5, 5)), 255)

    def test_the_wordmark_is_drawn_in_its_colors(self):
        canvas = Image.new("RGB", (400, 200), (0, 0, 0))
        compose.draw_wordmark(canvas, WORDMARK, 200, 40, 120)
        colors = {color for _, color in canvas.getcolors(400 * 200)}
        self.assertIn((0x40, 0xC8, 0xE0), colors)  # the period's teal


class ComposeTests(unittest.TestCase):
    def entry(self, **extra):
        return dict({"id": "honesty", "caption": "No network. No analytics.", "sets": ["iphone"]}, **extra)

    def test_an_image_has_the_set_size_and_no_transparency(self):
        for name, layout in compose.SETS.items():
            image = compose.compose(self.entry(second="Check it in App Privacy Report."), layout, capture(), FONTS, WORDMARK)
            self.assertEqual(image.size, layout["size"], name)
            self.assertEqual(image.mode, "RGB")

    def test_the_duo_sets_are_the_ipad_layout_scaled(self):
        ipad = compose.SETS["ipad-13"]
        for name in ("duo-outer", "duo-inner"):
            duo = compose.SETS[name]
            ratio = duo["size"][0] / ipad["size"][0]
            self.assertEqual(duo["family"], "duo", name)
            self.assertEqual(duo["band"], ipad["band"], name)
            for key in ("top", "gap", "first_gap", "bottom", "wordmark_top", "wordmark_after"):
                self.assertEqual(duo[key], round(ipad[key] * ratio), f"{name} {key}")

    def test_the_screen_fills_the_height_under_the_caption(self):
        layout = compose.SETS["iphone-large"]
        image = compose.compose(self.entry(), layout, capture(), FONTS, WORDMARK)
        width, height = layout["size"]
        # The screen's grey reaches the bottom margin, and its outline is drawn beside it.
        self.assertEqual(image.getpixel((width // 2, height - layout["bottom"] - 5)), (90, 90, 90))
        self.assertEqual(image.getpixel((width // 2, height - layout["bottom"] + 1)), compose.OUTLINE)

    def test_the_first_image_carries_the_wordmark_lockup(self):
        layout = compose.SETS["ipad-13"]
        plain = compose.compose(self.entry(), layout, capture(), FONTS, WORDMARK)
        lockup = compose.compose(self.entry(wordmark=True), layout, capture(), FONTS, WORDMARK)
        teal = (0x40, 0xC8, 0xE0)
        self.assertFalse(any(color == teal for _, color in plain.getcolors(10 ** 7)))
        self.assertTrue(any(color == teal for _, color in lockup.getcolors(10 ** 7)))

    def test_a_capture_too_wide_to_fit_stops(self):
        with self.assertRaises(SystemExit) as stop:
            compose.compose(self.entry(), compose.SETS["iphone-large"], capture(2000, 400), FONTS, WORDMARK)
        self.assertIn("doesn't fit", str(stop.exception))


class ComposeSetTests(unittest.TestCase):
    captions = {"images": [
        {"id": "camera", "caption": "Unprocessed RAW. One frame.", "wordmark": True, "sets": ["iphone", "ipad"]},
        {"id": "no-raw-lens", "caption": "No RAW on this lens? It says so.", "sets": ["iphone"]},
        {"id": "honesty", "caption": "No network. No analytics.", "sets": ["iphone", "ipad"]},
    ]}

    def test_images_are_numbered_in_caption_order_for_their_set(self):
        with tempfile.TemporaryDirectory() as folder:
            raw, out = pathlib.Path(folder, "raw"), pathlib.Path(folder, "out")
            raw.mkdir()
            for name in ("camera", "no-raw-lens", "honesty", "honesty@summary"):
                capture().save(raw / f"{name}.png")
            written, _ = quiet(compose.compose_set, self.captions, "ipad-13", raw, out, FONTS, WORDMARK)
            self.assertEqual([p.relative_to(out).as_posix() for p in written],
                             ["01-camera.png", "02-honesty.png", "alternates/02-honesty-summary.png"])

    def test_the_duo_inner_display_is_numbered_on_from_the_outer(self):
        captions = {"images": [dict(e, sets=["duo"]) if e["id"] != "no-raw-lens" else e for e in self.captions["images"]]}
        with tempfile.TemporaryDirectory() as folder:
            raw, out = pathlib.Path(folder, "raw"), pathlib.Path(folder, "out")
            raw.mkdir()
            for name in ("camera", "no-raw-lens", "honesty"):
                capture().save(raw / f"{name}.png")
            for name in ("duo-outer", "duo-inner"):
                quiet(compose.compose_set, captions, name, raw, out, FONTS, WORDMARK)
            self.assertEqual(sorted(p.name for p in out.iterdir()),
                             ["01-camera.png", "02-honesty.png", "03-camera.png", "04-honesty.png"])

    def test_an_image_without_a_capture_is_skipped(self):
        with tempfile.TemporaryDirectory() as folder:
            raw, out = pathlib.Path(folder, "raw"), pathlib.Path(folder, "out")
            raw.mkdir()
            capture().save(raw / "honesty.png")
            written, printed = quiet(compose.compose_set, self.captions, "iphone-large", raw, out, FONTS, WORDMARK)
            self.assertEqual([p.name for p in written], ["01-honesty.png"])
            self.assertIn("skip camera: no capture", printed)

    def test_main_reads_the_captions_file_and_its_defaults(self):
        with tempfile.TemporaryDirectory() as folder:
            raw, out = pathlib.Path(folder, "raw"), pathlib.Path(folder, "out")
            raw.mkdir()
            capture().save(raw / "honesty.png")
            captions = pathlib.Path(folder, "captions.json")
            captions.write_text(json.dumps(self.captions), encoding="utf-8")
            quiet(compose.main, ["--set", "iphone-large", "--raw", str(raw), "--out", str(out), "--captions", str(captions)])
            self.assertEqual(sorted(p.name for p in out.iterdir()), ["01-honesty.png"])

    def test_the_script_runs_from_the_command_line(self):
        with tempfile.TemporaryDirectory() as folder:
            raw, out = pathlib.Path(folder, "raw"), pathlib.Path(folder, "out")
            raw.mkdir()
            arguments = ["compose.py", "--set", "ipad-13", "--raw", str(raw), "--out", str(out)]
            with unittest.mock.patch.object(sys, "argv", arguments):
                quiet(runpy.run_path, str(pathlib.Path(compose.__file__)), None, "__main__")
            self.assertTrue(out.is_dir())

    def test_the_committed_captions_cover_every_composed_store_picture(self):
        captions = json.loads((ROOT / "store/screenshots/captions/en-US.json").read_text(encoding="utf-8"))
        # The iPhone Duo's group holds its set twice: the outer display's pictures, then the inner's.
        for group, family, displays in (
            ("IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE", "iphone", 1), ("IPAD_13_PROFILE", "ipad", 1), ("IPHONE_DUO_PROFILE", "duo", 2),
        ):
            ids = [e["id"] for e in captions["images"] if family in e["sets"]] * displays
            expected = [f"{n:02d}-{image_id}.png" for n, image_id in enumerate(ids, start=1)]
            committed = sorted(p.name for p in (ROOT / "store/screenshots/en-US" / group).glob("*.png"))
            self.assertEqual(committed, expected, group)


if __name__ == "__main__":
    unittest.main()
