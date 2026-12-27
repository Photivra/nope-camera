"""Tests for how scripts/affected_tests.py traces a String Catalog's changed texts to their screens
(docs/TESTING.md, "Run the tests a change affects"). scripts/test-affected-tests.sh runs them; its own
cases cover the rules. Nothing is built or run on a Simulator.

    python3 -I scripts/test_affected_tests.py
"""

import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import affected_tests  # noqa: E402

CATALOG = "App/NopeUIResources/Localizable.xcstrings"
TESTS = "App/NopeAppUITests"
RULES = """texts *.xcstrings
full App/NopeUI/Shared.swift
none App/NopeUI/Unseen.swift
tests App/NopeUI/Formats* Formats*
tests App/NopeUI/Viewer* Viewer*
tests App/NopeUI/Watch* @watch
full *
"""
FORMATS = '''import SwiftUI
struct FormatsView: View {
    // "Only in a comment"
    var body: some View {
        Text("RAW and HEIF are saved as two photos.", comment: "Formats")
        Text("\\(count) of \\(names["one"] ?? "none") saved")
        /* "Also only in a comment" */
    }
}
'''
VIEWER = 'struct ViewerView: View { var body: some View { Text("Nothing to see here"); Text("Shown twice") } }\n'
FORMATS_TESTS = '''import XCTest
extension NopeAppUITests {
    func testFormatsOpen() {}
}
'''
VIEWER_TESTS = '''import XCTest
final class ViewerUITests: XCTestCase {
    func testViewerOpens() {}
    func testViewerCloses() {}
}
'''
OTHER_TESTS = '''import XCTest
final class OtherUITests: XCTestCase {
    let hint = "label BEGINSWITH 'RAW and HEIF are'"
    override func setUp() { launch() }
    @MainActor
    private func checkHint() { find(hint) }
    func checkTwice() { checkHint(); checkHint() }
    func testNamesTheHintThroughHelpers() { checkTwice() }
    // func testCommentedOut() { checkHint() }
    func testNamesNothing() {}
}
struct Finder {
    init() { find("Shown twice") }
}
extension NopeAppUITests {
    func testFindsByType() { _ = Finder() }
}
'''


def catalog(texts, **more):
    """A String Catalog's text, of {key: entry}."""
    return json.dumps({"sourceLanguage": "en", "strings": texts, "version": "1.0", **more})


class Tree(unittest.TestCase):
    """A small repository with one commit, whose catalog each test changes."""

    texts = {"RAW and HEIF are saved as two photos.": {"comment": "Formats"}, "%lld of %@ saved": {}, "Nothing to see here": {}}

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = folder.name
        for path, text in {
                "scripts/affected-tests-rules.txt": RULES, CATALOG: catalog(self.texts), "App/NopeUI/FormatsView.swift": FORMATS,
                "App/NopeUI/ViewerView.swift": VIEWER, f"{TESTS}/FormatsUITests.swift": FORMATS_TESTS,
                f"{TESTS}/ViewerUITests.swift": VIEWER_TESTS, f"{TESTS}/OtherUITests.swift": OTHER_TESTS,
                "App/NopeWatchUITests/NopeWatchUITests.swift": 'let row = app.buttons["Try Again Now"]\n',
                "Sources/NopeCore/Core.swift": "enum Core {}\n"}.items():
            self.write(path, text)
        self.git("init", "-q")
        self.commit()

    def write(self, path, text):
        os.makedirs(os.path.dirname(os.path.join(self.root, path)), exist_ok=True)
        with open(os.path.join(self.root, path), "w", encoding="utf-8") as handle:
            handle.write(text)

    def git(self, *args):
        return subprocess.run(["git", "-C", self.root, "-c", "user.name=t", "-c", "user.email=t@example.com", *args], check=True,
                              capture_output=True, text=True).stdout.strip()

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "x")

    def change(self, add=None, remove=(), **more):
        """Changes the catalog's texts and returns select's answer, its reasons joined."""
        texts = {key: entry for key, entry in self.texts.items() if key not in remove}
        self.write(CATALOG, catalog({**texts, **(add or {})}, **more))
        mode, watch, ids, reasons = affected_tests.select(self.root, [CATALOG], "HEAD")
        return mode, watch, [each.split("/", 1)[1] for each in ids], "\n".join(reasons)

    def view(self, name, text, body="var body: some View"):
        self.write(f"App/NopeUI/{name}.swift", f'struct {name} {{ {body} {{ Text("{text}") }} }}\n')


class Selection(Tree):
    """The tests a changed catalog runs."""

    def assert_everything(self, answer, reason):
        self.assertEqual((answer[0], answer[2]), ("full", []))
        self.assertIn(reason, answer[3])
        self.assertIn("so everything runs", answer[3])

    def test_a_new_text_runs_the_tests_of_its_screen(self):
        self.view("FormatsHint", "Turn on Combine to keep one photo.")
        answer = self.change({"Turn on Combine to keep one photo.": {}})
        self.assertEqual(answer[:3], ("some", False, ["NopeAppUITests/testFormatsOpen"]))
        self.assertIn('App/NopeUI/FormatsHint.swift (for the text "Turn on Combine', answer[3])

    def test_a_changed_text_runs_the_tests_of_its_screen_and_those_that_name_it(self):
        key = "RAW and HEIF are saved as two photos."
        answer = self.change({key: {"localizations": {"en": {"stringUnit": {"value": "Two photos."}}}}})
        self.assertEqual(answer[:3], ("some", False, ["NopeAppUITests/testFormatsOpen", "OtherUITests/testNamesTheHintThroughHelpers"]))

    def test_a_reworded_text_is_looked_up_before_and_after(self):
        """The old wording was on the viewer, and the new one is on the formats page."""
        self.write("App/NopeUI/ViewerView.swift", VIEWER.replace("Nothing to see here", "Shown twice"))
        self.view("FormatsNew", "Nothing is here to see")
        answer = self.change({"Nothing is here to see": {}}, remove=["Nothing to see here"])
        self.assertEqual(answer[2], ["NopeAppUITests/testFormatsOpen", "ViewerUITests/testViewerCloses", "ViewerUITests/testViewerOpens"])

    def test_a_text_with_placeholders_is_found(self):
        answer = self.change({"%lld of %@ saved": {"localizations": {}}})
        self.assertEqual(answer[:3], ("some", False, ["NopeAppUITests/testFormatsOpen"]))

    def test_a_translators_comment_runs_nothing(self):
        answer = self.change({"Nothing to see here": {"comment": "The empty viewer"}})
        self.assertEqual(answer[:3], ("none", False, []))
        self.assertIn("files that hold its changed texts: 0;", answer[3])

    def test_a_test_that_uses_a_type_whose_initializer_names_the_text_runs(self):
        answer = self.change({"Shown twice": {}})
        self.assertIn("NopeAppUITests/testFindsByType", answer[2])

    def test_a_watch_text_runs_the_watch_tests(self):
        self.view("WatchRow", "Asleep")
        self.assertEqual(self.change({"Asleep": {}})[:3], ("some", True, []))
        self.view("ViewerRow", "Try Again Now")
        self.assertTrue(self.change({"Try Again Now": {}})[1])

    def test_a_text_that_is_not_in_the_code_runs_everything(self):
        self.assert_everything(self.change({"Built from " + "parts " * 20: {}}), "isn't in the code as it is")
        self.assert_everything(self.change({"Only in a comment": {}}), "isn't in the code as it is")

    def test_a_removed_text_that_was_not_in_the_code_runs_everything(self):
        self.texts = {**self.texts, "Built from parts": {}}
        self.change()
        self.commit()
        self.assert_everything(self.change(remove=["Built from parts"]), "isn't in the code as it is")

    def test_a_text_in_a_file_without_a_view_runs_everything(self):
        self.view("FormatsText", "Words for any screen", body="var words: String")
        self.assert_everything(self.change({"Words for any screen": {}}), "which draws no screen itself")

    def test_a_text_on_a_shared_or_unnamed_view_runs_everything(self):
        self.view("Shared", "On every screen")
        self.assert_everything(self.change({"On every screen": {}}), "shared (App/NopeUI/Shared.swift)")

    def test_a_text_in_a_file_no_test_covers_runs_nothing(self):
        self.view("Unseen", "Never on a screen")
        self.assertEqual(self.change({"Never on a screen": {}})[0], "none")

    def test_a_text_that_every_tests_setup_names_runs_everything(self):
        self.write(f"{TESTS}/OtherUITests.swift", OTHER_TESTS.replace("launch()", 'launch("Nothing to see here")'))
        self.assert_everything(self.change({"Nothing to see here": {"localizations": {}}}), "OtherUITests's setUp names one of them")

    def test_more_than_texts_runs_everything(self):
        self.assert_everything(self.change(version="1.1"), "more than its texts changed")

    def test_an_unknown_earlier_catalog_runs_everything(self):
        self.write("App/NopeUIResources/New.xcstrings", catalog({}))
        self.assert_everything((*affected_tests.select(self.root, ["App/NopeUIResources/New.xcstrings"], "HEAD")[:3],
                                "\n".join(affected_tests.select(self.root, ["App/NopeUIResources/New.xcstrings"], "HEAD")[3])),
                               "couldn't be compared")
        self.write(CATALOG, "not a catalog")
        self.assertEqual(affected_tests.select(self.root, [CATALOG], "HEAD")[0], "full")
        self.assertEqual(affected_tests.select(self.root, [CATALOG])[0], "full")

    def test_the_command_compares_with_the_base(self):
        base = self.git("rev-parse", "HEAD")
        self.change({"%lld of %@ saved": {"localizations": {}}})
        self.commit()
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(affected_tests.main(["select", base, "--root", self.root]), 0)
        self.assertIn("mode=some\n", out.getvalue())
        self.write("paths", CATALOG)
        with contextlib.redirect_stdout(io.StringIO()) as out:
            affected_tests.main(["select", "--paths", os.path.join(self.root, "paths"), "--root", self.root])
        self.assertIn("mode=full\n", out.getvalue())
        self.assertIn("its earlier texts aren't known", out.getvalue())

    def test_a_tree_without_watch_tests(self):
        self.assertEqual(affected_tests.swift_files(self.root, ["App/Missing"]), {})


class Swift(unittest.TestCase):
    """Reading Swift's string literals."""

    def test_literals(self):
        for source, expected in {
                r'"a \"quoted\" word"': ['a "quoted" word'],
                r'"one\ntwo\tthree\u{2026}\\"': ["one\ntwo\tthree\u2026\\"],
                r'"\(f(a, "b")) left"': ["b", "\0 left"],
                '"""\n    One\n      two \\\n    three\n    """': ["One\n  two three"],
                '"open\n"next"': ["open", "next"],
                '// "no"\n"yes" /* "no" */ "too" /* "open': ["yes", "too"],
                '// "no"': []}.items():
            with self.subTest(source):
                self.assertEqual(affected_tests.swift_strings(source), expected)

    def test_a_catalogs_placeholders(self):
        self.assertEqual(affected_tests.plain("%1$@ of %lld, %.1f, 5%%"), "\0 of \0, \0, 5%")

    def test_naming_a_text(self):
        texts = {"On", "Signing is off in Settings", "\0 photos taken"}
        for literal, named in {"On": True, "Only": False, "Signing is off": True, "Signing": False,
                               "label CONTAINS 'off in Settings'": True, "It says: Signing is off in Settings.": True,
                               "\0 photos taken, \0 missed": True, "\0": False}.items():
            with self.subTest(literal):
                self.assertEqual(affected_tests.names_text(literal, texts), named)


if __name__ == "__main__":
    unittest.main()
