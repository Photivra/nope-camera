"""Tests for scripts/changed_tests.py: small test sources before and after a change.

    python3 -I scripts/test_changed_tests.py
"""

import os
import shutil
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import changed_tests  # noqa: E402

UI = "App/NopeAppUITests/"
WATCH = "App/NopeWatchUITests/Watch.swift"
RULES = """full Tests/Shared.swift
none Tests/*
none scripts/ui-test-shards.txt
tests App/NopeAppUITests/* @self
full *
"""
FILES = {
    UI + "Base.swift": """import XCTest

final class Base: XCTestCase {
    let app = make()
    override func setUp() {
        prepare()
    }
    func prepare() {}
    func testBase() {}
}

func open(_ name: String) {
    measured()
}

struct Audit {
    var limit = 3
    init() {}
    func run() {}
}
""",
    UI + "One.swift": """import XCTest

extension Base {
    private func mine() {}
    static let names = ["a"]
    @MainActor
    func testOne() {
        open("one")
        mine()
    }
    func testNames() { use(Self.names) }
    func testAlone() {}
}
""",
    UI + "Two.swift": """import XCTest

final class Two: Parent {
    func testTwo() { Audit().run() }
}

class Parent: XCTestCase {
    func setUp() {}
}
""",
    "Tests/Shared.swift": "func measured() {}\n",
    "Tests/Other.swift": "func other() {}\n",
    "scripts/affected-tests-rules.txt": RULES,
    WATCH: "final class Watch: XCTestCase {\n    func testWatch() {}\n}\n",
}
IN_BASE = {"Base/testBase", "Base/testOne", "Base/testNames", "Base/testAlone"}


class Compare(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.root)
        for path, text in FILES.items():
            self.write(path, text)

    def write(self, path, text):
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8") as handle:
            handle.write(text)

    def change(self, path, old, new, group="app"):
        """(reached, own) of the group after one replacement in a file."""
        self.assertEqual(FILES[path].count(old), 1)
        self.write(path, FILES[path].replace(old, new))
        reached, own = changed_tests.compare(self.root, {path: FILES[path]})
        self.write(path, FILES[path])
        other = "app" if group == "watch" else "watch"
        self.assertEqual((reached[other], own[other]), (set(), set()))
        return reached[group], own[group]

    def test_a_changed_test_is_its_own(self):
        for old, new, test in (("testAlone() {}", "testAlone() { tap() }", "Base/testAlone"),
                               ("@MainActor", "@available(iOS 27, *)", "Base/testOne")):
            self.assertEqual(self.change(UI + "One.swift", old, new), ({test}, {test}))

    def test_a_helper_only_its_file_uses_counts_as_the_tests_own(self):
        self.assertEqual(self.change(UI + "One.swift", "mine() {}", "mine() { tap() }"), ({"Base/testOne"},) * 2)
        self.assertEqual(self.change(UI + "One.swift", '["a"]', '["b"]'), ({"Base/testNames"},) * 2)

    def test_a_shared_helper_reaches_its_users_and_is_no_tests_own(self):
        self.assertEqual(self.change(UI + "Base.swift", "    measured()", "    measured(1)"), ({"Base/testOne"}, set()))
        self.assertEqual(self.change("Tests/Shared.swift", "{}", "{ tap() }"), ({"Base/testOne"}, set()))
        self.assertEqual(self.change(UI + "Base.swift", "func run() {}", "func run() { tap() }"), ({"Two/testTwo"}, set()))

    def test_a_types_setup_stored_values_and_initializer_reach_the_tests_that_use_it(self):
        for old, new in (("        prepare()\n", "        prepare(1)\n"), ("prepare() {}", "prepare() { tap() }"), ("make()", "make(1)")):
            self.assertEqual(self.change(UI + "Base.swift", old, new)[0], IN_BASE)
        for old, new in (("limit = 3", "limit = 4"), ("init() {}", "init() { tap() }")):
            self.assertEqual(self.change(UI + "Base.swift", old, new), ({"Two/testTwo"}, set()))
        self.assertEqual(self.change(UI + "Two.swift", "setUp() {}", "setUp() { tap() }"), ({"Two/testTwo"},) * 2)

    def test_a_watch_test_is_apart(self):
        self.assertEqual(self.change(WATCH, "{}", "{ tap() }", "watch"), ({"Watch/testWatch"},) * 2)

    def test_comments_and_blank_lines_are_not_code(self):
        self.assertEqual(self.change(UI + "Base.swift", "func open(", "\n// Opens it.\nfunc open("), (set(), set()))

    def test_new_and_removed_files(self):
        self.write(UI + "New.swift", "import Vision\nfinal class New: XCTestCase {\n    func testNew() {}\n}\n")
        self.assertEqual(changed_tests.compare(self.root, {UI + "New.swift": None})[0]["app"], {"New/testNew"})
        os.remove(os.path.join(self.root, UI + "New.swift"))
        gone = "import Vision\nfunc other() {}\nfunc mine() {}\nfinal class Gone: XCTestCase {\n    func testGone() {}\n}\n"
        self.assertEqual(changed_tests.compare(self.root, {UI + "Gone.swift": gone})[0]["app"], {"Base/testOne"})

    def test_paths_without_effect(self):
        nothing = ({"app": set(), "watch": set()},) * 2
        self.assertEqual(changed_tests.compare(self.root, {}), nothing)
        self.assertEqual(changed_tests.compare(self.root, {"scripts/ui-test-shards.txt": "", "Tests/Other.swift": ""}), nothing)

    def test_what_cannot_be_told_apart_is_refused(self):
        for path in (UI + "Picture.png", "App/NopeUI/View.swift"):
            with self.assertRaisesRegex(ValueError, f"{path} can affect every UI test"):
                changed_tests.compare(self.root, {path: ""})
        for old, new in (("import XCTest\n", "import XCTest\nimport Vision\n"),
                         ("    func prepare", "    #if DEBUG\n    func prepare"),
                         ("    func prepare", "    static func == (a: Base, b: Base) -> Bool { true }\n    func prepare"),
                         ("    init() {}", "    subscript(index: Int) -> Int { 0 }\n    init() {}"),
                         ("    init() {}", "    case one\n    init() {}")):
            with self.assertRaisesRegex(ValueError, "changed outside its declarations"):
                self.change(UI + "Base.swift", old, new)

    def test_a_file_without_declarations(self):
        self.write(UI + "Empty.swift", "import XCTest\n")
        with self.assertRaisesRegex(ValueError, "changed outside"):
            changed_tests.compare(self.root, {UI + "Empty.swift": "import Vision\n"})


if __name__ == "__main__":
    unittest.main()
