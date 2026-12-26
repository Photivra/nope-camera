"""Which UI tests a change of test sources can affect, declaration by declaration (docs/TESTING.md,
"Draft pull requests and tests that already passed" and "A test-only fix after a failed run").
scripts/ui_test_plan.py and scripts/test_only_fix.py use it; it has no command line.

compare(root, before) compares the UI test sources as they were with those in `root` and returns, for
the iPhone and iPad tests ("app") and the watch tests ("watch"), two sets of Class/test:

- reached: every test that a changed declaration can affect: its own function, or anything it uses,
  however far down, in any file. A result of any other test holds for the changed sources too.
- own: the tests whose own code changed: the test itself, or what it uses in its own file that no
  other test file uses. A test in `reached` but not in `own` changed only through a shared helper.

Uses are found by name, as in scripts/affected_tests.py, so a test can be named without needing to be,
never the other way round. A type's use counts as a use of its setup and teardown methods, its other
overrides and its stored properties. Comments on lines of their own aren't code.

It raises ValueError when the tests can't be told apart: a changed file that isn't Swift, one outside
the UI tests that isn't known to be without effect on them, or a change to what a file holds outside a
named declaration (its imports, a compiler condition, an operator, a subscript, an enumeration's case).
"""

import fnmatch
import os
import re
import sys

# No __pycache__ beside the scripts: the Mac proof refuses a tree with untracked files.
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import affected_tests  # noqa: E402

FOLDERS = {"app": f"App/{affected_tests.TARGET}/", "watch": "App/NopeWatchUITests/"}
TYPES = ("class", "struct", "enum", "actor", "protocol", "extension")
# An attribute on a line of its own belongs to the declaration below it.
ATTRIBUTE = re.compile(r"^((?: {4})?@\w+(?:\([^)\n]*\))?)[ \t]*\n[ \t]*(?=\S)", re.M)
CONDITION = re.compile(r"^(?: {4})?#(?:if|elseif|else|endif)\b.*$", re.M)
# What the declaration pattern of affected_tests.py doesn't name.
UNNAMED = re.compile(r"^(?: {4})?(?:(?:\w+ )*subscript|(?:indirect )?case)\b.*$", re.M)


class Declaration:
    """One declaration of a file: a type's or an extension's opening lines, or a member."""

    def __init__(self, path, name, holder, kind, source):
        self.path, self.name, self.holder, self.kind, self.source = path, name, holder, kind, source
        self.is_test = kind == "func" and name.startswith("test") and holder != name
        self.uses = set(re.findall(r"\w+", source))


def read(path, text):
    """(the declarations of a UI test file, the text outside named ones)."""
    text = "\n".join(line.rstrip() for line in text.split("\n") if line.strip() and not line.lstrip().startswith("//"))
    text = ATTRIBUTE.sub(r"\1 ", text)
    starts = list(affected_tests.DECLARATION.finditer(text))
    found, holder, is_type = [], "", False
    loose = [text[:starts[0].start()] if starts else text, *CONDITION.findall(text), *UNNAMED.findall(text)]
    for match, following in zip(starts, [each.start() for each in starts[1:]] + [len(text)]):
        name, kind, source = match.group("name"), match.group("kind"), text[match.start():following]
        if not match.group("indent"):
            # A function or value at the top of the file is in no type.
            holder, is_type = (name, kind in ("class", "struct", "enum", "actor")) if kind in TYPES else ("", False)
        if kind == "init":
            name = holder
        elif not name:
            loose.append(source)
        elif match.group("indent") and holder and kind == "func" and (
                re.search(r"\boverride\b", source[:source.find("func")]) or name in ("setUp", "tearDown")):
            # Called by XCTest, so it is the type's: every type has one of the same name.
            name = f"{holder}.{name}"
        each = Declaration(path, name, holder, kind, source)
        found.append(each)
        # What a type runs or stores without naming it: its overrides, and its own stored properties.
        if match.group("indent") and ("." in name or is_type and kind in ("var", "let")):
            found.append(Declaration(path, holder, holder, "part", source))
    for each in found:
        if each.is_test:
            each.uses.add(each.holder)
    return found, loose


def by_name(declarations):
    """{name: the sources of its declarations}. A test is named with its class."""
    found = {}
    for each in declarations:
        name = f"{each.holder}/{each.name}" if each.is_test else each.name
        found.setdefault(name, set()).add((each.holder, each.source))
    return found


def differing(before, after):
    """The names whose declarations aren't the same in both."""
    old, new = by_name(before), by_name(after)
    return {name for name in set(old) | set(new) if old.get(name) != new.get(name)}


def reaching(declarations, names):
    """The tests in declarations that are one of the names, or use one, however far down."""
    tests, left = set(), set(names)
    reached = set(left)
    waiting = list(declarations)
    while left:
        still, left = [], set()
        for each in waiting:
            name = f"{each.holder}/{each.name}" if each.is_test else each.name
            if name in reached or each.uses & reached:
                if each.is_test:
                    tests.add(name)
                elif name not in reached:
                    left.add(name)
            else:
                still.append(each)
        waiting = still
        reached |= left
    return tests


def shared_names(path, declarations):
    """The names the file declares that another file uses: a function where it is called, anything else
    where it is named. A private one can't be."""
    called, named = set(), set()
    for each in declarations:
        if each.path != path:
            named |= each.uses
            called |= set(re.findall(r"(\w+)\s*\(", each.source))
    found = set()
    for each in declarations:
        # An override is as shared as its type.
        base = each.holder if "." in each.name or each.kind == "part" else each.name
        private = re.search(r"\b(?:private|fileprivate)\b", each.source.split(base, 1)[0])
        if each.path == path and not each.is_test and not private and base in (
                called if each.kind == "func" and "." not in each.name else named):
            found.add(each.name)
    return found


def group_of(root, rules, path):
    """Which tests a changed path belongs to: "app", "watch", or None when it has no effect on them."""
    if path.endswith(".swift"):
        for group, folder in FOLDERS.items():
            if path.startswith(folder):
                return group
    kind = next((rule[0] for rule in rules if fnmatch.fnmatchcase(path, rule[1])), "full")
    if kind == "none":
        return None
    if path.startswith("Tests/") and path.endswith(".swift"):
        # A file of the package's tests that the iPhone and iPad UI tests are built with too.
        return "app"
    raise ValueError(f"{path} can affect every UI test")


def sources(root, rules):
    """{group: {path: text}} of the UI tests in root."""
    found = {group: affected_tests.swift_files(root, [folder.rstrip("/")], tests=True) for group, folder in FOLDERS.items()}
    for path, text in affected_tests.swift_files(root, ["Tests"], tests=True).items():
        if group_of(root, rules, path):
            found["app"][path] = text
    return found


def compare(root, before):
    """({group: reached}, {group: own}); `before` is {path: its earlier text, or None when it is new}
    for every changed path."""
    rules = affected_tests.read_rules(root)
    changed = {}
    for path, text in before.items():
        group = group_of(root, rules, path)
        if group:
            changed.setdefault(group, {})[path] = text
    now = sources(root, rules) if changed else {}
    reached, own = {group: set() for group in FOLDERS}, {group: set() for group in FOLDERS}
    for group, earlier in changed.items():
        after, was = [], []
        for path in sorted(set(now[group]) | set(earlier)):
            new, new_loose = read(path, now[group].get(path, ""))
            old, old_loose = read(path, earlier[path] or "") if path in earlier else (new, new_loose)
            if path in now[group] and earlier.get(path) is not None and old_loose != new_loose:
                raise ValueError(f"{path} changed outside its declarations")
            after += new
            was += old
        reached[group] = reaching(after, differing(was, after))
        for path in earlier:
            shared = shared_names(path, after)
            here = [each for each in after if each.path == path]
            names = differing([each for each in was if each.path == path], here) - shared
            own[group] |= reaching([each for each in here if each.is_test or each.name not in shared], names)
    return reached, own
