"""Chooses the UI tests a change can affect (docs/TESTING.md, "Run the tests a change affects").

    python3 -I scripts/affected_tests.py select <base> [--root DIR]
    python3 -I scripts/affected_tests.py select --paths FILE [--root DIR]
    python3 -I scripts/affected_tests.py check [--root DIR]

`select` reads the changed paths (`git diff --name-only <base>...HEAD`, plus uncommitted and
untracked files, or one path per line from FILE), gives each the first rule in
scripts/affected-tests-rules.txt that matches it, and prints, one per line:

    mode=full|some|none     full: the whole UI suite; some: the tests below; none: no UI tests
    watch=true|false        whether the watch UI tests run (always true with mode=full)
    count=<n>               the number of iPhone and iPad UI tests chosen (mode=some)
    ids=<Target/Class/test,...>   the chosen tests, for scripts/run-ui-test-shard.sh --only
    why <path>: <reason>    one line per changed path

Anything unexpected is a full run: a path no rule names, a rule that can't be read, a failing git
call. `check` validates the rules: every line has a known kind, and every UI test file pattern
matches at least one file in App/NopeAppUITests.
"""

import fnmatch
import os
import re
import subprocess
import sys

TARGET = "NopeAppUITests"
RULES = "scripts/affected-tests-rules.txt"
KINDS = ("full", "none", "tests")


def read_rules(root):
    """Returns the rules as (kind, pattern, [file patterns]), or raises ValueError."""
    rules = []
    with open(os.path.join(root, RULES), encoding="utf-8") as handle:
        for number, line in enumerate(handle, 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            words = line.split()
            if words[0] not in KINDS:
                raise ValueError(f"{RULES} line {number}: unknown kind '{words[0]}'")
            if len(words) < 2:
                raise ValueError(f"{RULES} line {number}: no path pattern")
            if words[0] == "tests" and len(words) < 3:
                raise ValueError(f"{RULES} line {number}: a tests rule names no test files")
            if words[0] != "tests" and len(words) > 2:
                raise ValueError(f"{RULES} line {number}: only a tests rule takes test files")
            rules.append((words[0], words[1], words[2:]))
    if not rules:
        raise ValueError(f"{RULES} has no rules")
    return rules


def ui_tests(root):
    """Returns {file name: [Class/test, ...]} for App/NopeAppUITests, as scripts/ui-test-shards.sh
    finds them: each `func test…(` belongs to the last class or extension declared above it."""
    folder = os.path.join(root, "App", TARGET)
    found = {}
    before = r"(?:(?:@[\w.]+(?:\([^)]*\))?|public|open|package|internal|final|override|nonisolated)\s+)*"
    declaration = re.compile("^" + before + r"(?:class|extension)\s+([A-Za-z_][A-Za-z0-9_]*)")
    test = re.compile(r"^\s+" + before + r"func\s+(test[A-Za-z0-9_]*)\s*\(")
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".swift"):
            continue
        current, tests = "", []
        with open(os.path.join(folder, name), encoding="utf-8") as handle:
            for line in handle:
                if line.lstrip().startswith("//"):
                    continue
                match = declaration.match(line)
                if match:
                    current = match.group(1)
                    continue
                match = test.match(line)
                if match and current:
                    tests.append(f"{current}/{match.group(1)}")
        found[name] = tests
    return found


def shared_helpers(root, name):
    """Returns the helpers defined in the UI test file `name` that another UI test file uses: a
    function or type other than a test or the setup and teardown methods. A change to such a file can break the tests of
    every file that calls it, so it runs everything."""
    folder = os.path.join(root, "App", TARGET)
    path = os.path.join(folder, name)
    if not os.path.isfile(path):
        return []
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    # Functions and types that another file can reach: a private or fileprivate one can't be
    # called from another file, and a property or local constant is too common a word to match on.
    # Only declarations at the top of the file or one level in (members of a type or extension):
    # a function nested inside a test is that test's own.
    declaration = re.compile(r"^(?P<mods>(?:(?: {4})?@\w+[^\n]*\n)?(?: {4})?(?:(?:public|internal|private|fileprivate|static|final|override|nonisolated|@MainActor|mutating)\s+)*)(?P<kind>func|class|struct|enum)\s+(?P<name>[A-Za-z_][A-Za-z0-9_]*)", re.M)
    # A function counts as used where it is called; a type, where it is named.
    defined = {m.group("name"): m.group("kind") == "func" for m in declaration.finditer(text)
               if not re.search(r"\b(?:private|fileprivate)\b", m.group("mods"))}
    defined = {d: called for d, called in defined.items()
               if not d.startswith("test") and d not in ("setUp", "tearDown", "setUpWithError", "tearDownWithError")}
    if not defined:
        return []
    used = set()
    for other in os.listdir(folder):
        if other == name or not other.endswith(".swift"):
            continue
        with open(os.path.join(folder, other), encoding="utf-8") as handle:
            other_text = handle.read()
        used |= {d for d, called in defined.items()
                 if re.search(rf"\b{re.escape(d)}\s*\(" if called else rf"\b{re.escape(d)}\b", other_text)}
    return sorted(used)


def changed_paths(root, base):
    """The paths changed since <base>, committed or not. Raises on a git failure."""
    def git(*args):
        return subprocess.run(["git", "-C", root, *args], check=True, capture_output=True,
                              text=True).stdout.split("\0")
    paths = set(git("diff", "--name-only", "-z", "--no-renames", f"{base}...HEAD"))
    paths |= set(git("diff", "--name-only", "-z", "--no-renames", "HEAD"))
    paths |= set(git("ls-files", "-z", "--others", "--exclude-standard"))
    return sorted(p for p in paths if p)


def select(root, paths):
    """Returns (mode, watch, ids, reasons) for the changed paths."""
    reasons = []
    try:
        rules = read_rules(root)
        tests_by_file = ui_tests(root)
    except (OSError, ValueError) as error:
        return "full", True, [], [f"* : {error}"]
    files, watch, full = set(), False, False
    for path in paths:
        rule = next((r for r in rules if fnmatch.fnmatchcase(path, r[1])), None)
        if rule is None:
            full = True
            reasons.append(f"{path}: no rule names it, so everything runs")
            continue
        kind, pattern, targets = rule
        if kind == "full":
            full = True
            reasons.append(f"{path}: shared ({pattern}), so everything runs")
        elif kind == "none":
            reasons.append(f"{path}: no UI tests ({pattern})")
        else:
            chosen = set()
            for target in targets:
                if target == "@watch":
                    watch = True
                elif target == "@self":
                    if path.startswith(f"App/{TARGET}/"):
                        helpers = shared_helpers(root, os.path.basename(path))
                        if helpers:
                            full = True
                            reasons.append(f"{path}: other UI test files use its {', '.join(helpers[:3])}"
                                           f"{' and more' if len(helpers) > 3 else ''}, so everything runs")
                            break
                        chosen.add(os.path.basename(path))
                else:
                    chosen |= {name for name in tests_by_file if fnmatch.fnmatchcase(name, target)}
            if full and not chosen and "@self" in targets:
                continue
            files |= chosen
            listed = ", ".join(sorted(chosen)) or "none"
            reasons.append(f"{path}: {pattern} -> {listed}{' and the watch tests' if '@watch' in targets else ''}")
    if full:
        return "full", True, [], reasons
    ids = sorted({f"{TARGET}/{t}" for name in files for t in tests_by_file.get(name, [])})
    if not ids and not watch:
        return "none", False, [], reasons
    return "some", watch, ids, reasons


def check(root):
    """Returns a list of problems with the rules."""
    try:
        rules = read_rules(root)
    except (OSError, ValueError) as error:
        return [str(error)]
    names = ui_tests(root).keys()
    problems = []
    for kind, pattern, targets in rules:
        for target in targets:
            if target in ("@self", "@watch"):
                continue
            if not any(fnmatch.fnmatchcase(name, target) for name in names):
                problems.append(f"{RULES}: '{target}' (for {pattern}) matches no file in App/{TARGET}")
    if rules[-1][:2] != ("full", "*"):
        problems.append(f"{RULES}: the last rule must be 'full *'")
    return problems


def main(argv):
    args = list(argv)
    root = "."
    if "--root" in args:
        index = args.index("--root")
        root = args[index + 1]
        del args[index:index + 2]
    if args[:1] == ["check"] and len(args) == 1:
        problems = check(root)
        for problem in problems:
            print(f"error: {problem}", file=sys.stderr)
        if not problems:
            print(f"Affected-tests rules checked: {len(read_rules(root))} rules")
        return 1 if problems else 0
    if args[:1] == ["select"] and len(args) in (2, 3):
        if args[1] == "--paths" and len(args) == 3:
            with open(args[2], encoding="utf-8") as handle:
                paths = [line.strip() for line in handle if line.strip()]
        elif len(args) == 2:
            try:
                paths = changed_paths(root, args[1])
            except (OSError, subprocess.CalledProcessError) as error:
                print("mode=full\nwatch=true\ncount=0\nids=")
                print(f"why * : the changed paths couldn't be read ({error}), so everything runs")
                return 0
        else:
            print(__doc__, file=sys.stderr)
            return 2
        mode, watch, ids, reasons = select(root, paths)
        print(f"mode={mode}")
        print(f"watch={'true' if watch else 'false'}")
        print(f"count={len(ids)}")
        print(f"ids={','.join(ids)}")
        for reason in reasons:
            print(f"why {reason}")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
