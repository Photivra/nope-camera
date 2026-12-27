#!/usr/bin/env python3
"""Unit tests of the translator comment check, scripts/catalog_comments.py (issue #290). Run by
scripts/test-check-localization.sh. Standard library only."""
import contextlib
import importlib.util
import io
import json
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("catalog_comments", ROOT / "scripts" / "catalog_comments.py")
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)

VALUE = check.VALUE


def found(source):
    """The strings with a comment in a source, without their line numbers."""
    return [string[1:] for string in check.commented_strings(source)]


def text(literal):
    """The text the reader gives a string literal."""
    return check.Reader(literal).tokens()[0][1]


class Strings(unittest.TestCase):
    def test_every_form_of_a_string_with_a_comment(self):
        for source, expected in [
            ('Text("Off", comment: "A state.")', ("Localizable", "Off", "A state.")),
            ('String(localized: "Off", bundle: .module, comment: "A state.")', ("Localizable", "Off", "A state.")),
            ('Text("Off", tableName: "Honesty", comment: "A state.")', ("Honesty", "Off", "A state.")),
            ('LocalizedStringResource("k", defaultValue: "Off", table: "Honesty", comment: "C.")', ("Honesty", "k", "C.")),
            ('Text("\\(count) of \\(all)", comment: "C.")', ("Localizable", f"{VALUE} of {VALUE}", "C.")),
        ]:
            with self.subTest(source):
                self.assertEqual(found(source), [expected])

    def test_both_choices_of_a_condition(self):
        self.assertEqual(found('Text(isOn ? "On" : "Off", comment: "C.")'),
                         [("Localizable", "Off", "C."), ("Localizable", "On", "C.")])

    def test_a_string_inside_another_strings_value_and_in_a_closure(self):
        self.assertEqual(found('"\\(String(localized: "On", comment: "C."))"; row { [Text("Off", comment: "D.")] }'),
                         [("Localizable", "Off", "D."), ("Localizable", "On", "C.")])

    def test_the_line_of_a_string(self):
        self.assertEqual(check.commented_strings('\n\nText(\n"On", comment: "C.")')[0][0], 3)

    def test_calls_without_a_literal_comment_are_not_strings_with_one(self):
        self.assertEqual(found('Text("On"); f(); func f(key: String, comment: StaticString) {}'), [])

    def test_code_in_comments_is_not_read(self):
        self.assertEqual(found('// Text("A", comment: "B")\n/* /* */ Text("A", comment: "B") */ // end'), [])


class Literals(unittest.TestCase):
    def test_escapes(self):
        self.assertEqual(text(r'"a\n\t\r\"\'\\\u{201C}"'), "a\n\t\r\"'\\“")

    def test_raw_strings(self):
        self.assertEqual(text(r'#"a "b" \n \#n\#(c)"#'), f'a "b" \\n \n{VALUE}')

    def test_multi_line_strings(self):
        self.assertEqual(text('"""\n    One "two"\n      three \\\n    four\n    """'), 'One "two"\n  three four')
        self.assertEqual(text('""""""'), "")

    def test_source_that_cannot_be_read(self):
        for source in ['Text("a"', '"a', '/* a', r'"\q"', r'"\u12"']:
            with self.subTest(source), self.assertRaises(check.SourceError):
                check.commented_strings(source)


class Patterns(unittest.TestCase):
    def test_values_and_percent_signs_read_the_same_in_code_and_catalog(self):
        for code, key in [(f"{VALUE} of {VALUE}", "%1$lld of %2$@"), (f"{VALUE}% on", "%lld%% on"), ("50% on", "50% on"),
                          (f"{VALUE} s", "%.1f s")]:
            with self.subTest(key):
                self.assertEqual(check.pattern(code, in_code=True), check.pattern(key, in_code=False))


class Check(unittest.TestCase):
    def run_check(self, sources, comments):
        """The status and output for Swift files by path, and the catalog's comments by key."""
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            for path, source in sources.items():
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_text(source, encoding="utf-8")
            if comments is not None:
                catalog = root / "App/NopeUIResources/Localizable.xcstrings"
                catalog.parent.mkdir(parents=True)
                entries = {key: {"comment": comment} if comment else {} for key, comment in comments.items()}
                catalog.write_text(json.dumps({"strings": entries}), encoding="utf-8")
            output = io.StringIO()
            with contextlib.redirect_stdout(output):
                status = check.main(folder)
            return status, output.getvalue()

    def assert_passes(self, sources, comments):
        self.assertEqual(self.run_check(sources, comments), (0, "catalog comment checks passed\n"))

    def assert_fails(self, sources, comments, *parts):
        status, output = self.run_check(sources, comments)
        self.assertEqual(status, 1)
        for part in parts:
            self.assertIn(part, output)

    def test_the_same_comment_passes(self):
        self.assert_passes({"App/NopeUI/A.swift": 'Text("\\(n) On", comment: "C.")', "App/NopeUI/notes.md": "("},
                           {"%lld On": "C.", "No use with a comment": "D."})

    def test_another_comment_fails(self):
        self.assert_fails({"App/NopeUI/A.swift": 'Text("On", comment: "C.")'}, {"On": "D."},
                          "App/NopeUI/A.swift:1", "'On'", "code:    C.", "catalog: D.", "1 failure.")

    def test_a_missing_catalog_comment_string_or_catalog_fails(self):
        source = {"App/NopeUI/A.swift": 'Text("\\(n) On", comment: "C.")'}
        self.assert_fails(source, {"%@ On": ""}, "is not the one in")
        self.assert_fails(source, {}, "'%@ On' is not in App/NopeUIResources/Localizable.xcstrings")
        self.assert_fails(source, None, "'%@ On' is not in")

    def test_every_use_has_its_comment_in_the_catalog_in_any_order(self):
        sources = {"App/NopeUI/A.swift": 'Text("On", comment: "C.")\nText("On", comment: "C.")',
                   "App/NopeUI/B.swift": 'Text("On", comment: "D.")'}
        self.assert_passes(sources, {"On": "D.\nC."})
        self.assert_fails(sources, {"On": "C."}, "A.swift:1, App/NopeUI/B.swift:1", "C. | D.")

    def test_a_file_that_cannot_be_read_fails(self):
        self.assert_fails({"App/NopeUI/A.swift": "("}, {}, "A.swift: can't read the source: no closing )")

    def test_a_folder_without_catalogs_fails_only_when_it_has_strings(self):
        self.assert_passes({"Sources/New/A.swift": 'Text("On")'}, None)
        self.assert_fails({"Sources/New/A.swift": 'Text("On", comment: "C.")'}, None, "Sources/New/A.swift: has strings")

    def test_build_folders_are_not_read(self):
        self.assert_passes({"App/.build/A.swift": "("}, None)


if __name__ == "__main__":
    unittest.main()
