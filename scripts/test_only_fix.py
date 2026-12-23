"""Decides whether a commit is a test-only fix after a failed run, and which UI tests it reruns
(issue #329; docs/TESTING.md, "A test-only fix after a failed run").

    python3 -I scripts/test_only_fix.py failed <results.jsonl>...
    python3 -I scripts/test_only_fix.py decide <base commit> <head commit> <failed tests file> [--root DIR]

`failed` reads the per-test results of a finished run (the `<result>-results.jsonl` files that
scripts/run-ui-test-shard.sh and scripts/run-watch-ui-tests.sh write) and prints each test that
failed, or passed only on a second try ("flaky": a test that passes only on a second try counts as
a failure), one `Target/Class/test` per line. It exits 1, printing why, when the run can't be a
base: a file that is missing, empty or not JSON lines, or a test that was cut short
("interrupted"), which means the run didn't finish.

`decide` prints, one per line:

    targeted=true|false
    why=<reason>
    ids=<Target/Class/test,...>   the UI tests to run on the head (targeted=true)
    watch=true|false              whether the watch UI tests run (targeted=true)

The head is a test-only fix of the base, and targeted, only when all of these hold; anything
else, a failing git call included, is targeted=false, so the full suite runs:

- the base's run failed (the failed tests file names at least one test);
- every path the head changes is a test source (TEST_SOURCES);
- the base and the head have the same content key without the test sources
  (scripts/ui-content-key.sh --without-tests), so they build the same app;
- every failed test is defined (`func <name>(`) in a file the head changes;
- scripts/affected_tests.py doesn't choose the whole suite for the changed paths (a changed
  helper that other test files use runs everything);
- every failed test runs again on the head: among the chosen UI tests, with the watch tests, or as
  a unit test. A failed test that none of these runs, such as one of another UI test target, needs
  the full run.

The tests to run are the ones scripts/affected_tests.py chooses for the changed paths and every
failed UI test (NopeAppUITests); the watch tests run when it chooses them or one of them failed.
The unit tests always run in full.
"""

import fnmatch
import json
import os
import re
import subprocess
import sys

# No __pycache__ beside the scripts: the Mac proof refuses a tree with untracked files.
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import affected_tests  # noqa: E402

# Where the unit tests are, which always run in full.
UNIT_TESTS = ("Tests/*", "App/NopeAppUnitTests/*")
# The paths a test-only fix may change. scripts/ui-content-key.sh --without-tests leaves out the
# same paths.
TEST_SOURCES = (
    "Tests/*",
    "App/NopeAppUITests/*",
    "App/NopeAppIntentsUITests/*",
    "App/NopeWatchUITests/*",
    "scripts/ui-test-shards.txt",
    "scripts/audit-coverage-baseline.txt",
)
FAILED = ("failed", "flaky")


def failed_tests(paths):
    """Returns the failed tests of a finished run, or raises ValueError when it can't be a base."""
    failed = set()
    for path in paths:
        try:
            with open(path, encoding="utf-8") as handle:
                lines = [line for line in handle if line.strip()]
        except OSError as error:
            raise ValueError(f"{path} can't be read ({error.strerror})") from error
        if not lines:
            raise ValueError(f"{path} has no results")
        last = {}
        for line in lines:
            try:
                row = json.loads(line)
                last[row["test"]] = row["result"]
            except (ValueError, KeyError, TypeError) as error:
                raise ValueError(f"{path} has a line that isn't a result") from error
        for test, result in sorted(last.items()):
            if result == "interrupted":
                raise ValueError(f"{test} was cut short in {path}, so the run didn't finish")
            if result in FAILED:
                failed.add(test.replace("()", ""))
    return sorted(failed)


def is_test_source(path):
    """Whether a test-only fix may change the path."""
    return any(fnmatch.fnmatchcase(path, pattern) for pattern in TEST_SOURCES)


def defined_in(root, test, paths):
    """Whether the test's function is defined in one of the paths (as they are in root)."""
    name = test.rsplit("/", 1)[-1]
    pattern = re.compile(rf"\bfunc\s+{re.escape(name)}\s*\(")
    for path in paths:
        full = os.path.join(root, path)
        if not path.endswith(".swift") or not os.path.isfile(full):
            continue
        with open(full, encoding="utf-8") as handle:
            if pattern.search(handle.read()):
                return True
    return False


def qualified(root, test, paths):
    """The test as Target/Class/test. A run's results name a UI test Class/test (the
    xcresult's form), while xcodebuild's -only-testing needs the target too: it is the
    App/<Target> folder of the changed file that defines the test. A test with three parts,
    or one no changed App file defines, is returned as it is."""
    if test.count("/") != 1:
        return test
    for path in paths:
        parts = path.split("/")
        if len(parts) > 2 and parts[0] == "App" and defined_in(root, test, [path]):
            return f"{parts[1]}/{test}"
    return test


def decide(root, changed, failed, same_app):
    """Returns (targeted, why, ids, watch) for a head that changes `changed` after a run whose
    failed tests are `failed`; `same_app` says whether the keys without tests are equal."""
    if not failed:
        return False, "the base's run has no failed test, so it isn't a failed run", [], True
    if not changed:
        return False, "the head changes nothing", [], True
    others = [path for path in changed if not is_test_source(path)]
    if others:
        return False, f"{others[0]} is not a test source", [], True
    if not same_app:
        return False, "the content key without tests differs from the base's", [], True
    missing = [test for test in failed if not defined_in(root, test, changed)]
    if missing:
        return False, f"{missing[0]} failed but the head doesn't change its file", [], True
    mode, watch, ids, _ = affected_tests.select(root, changed)
    if mode == "full":
        return False, "a changed file is used by other test files, so everything runs", [], True
    failed = [qualified(root, test, changed) for test in failed]
    prefix = affected_tests.TARGET + "/"
    ids = sorted(set(ids) | {test for test in failed if test.startswith(prefix)})
    watch = watch or any(test.startswith("NopeWatchUITests/") for test in failed)
    unit = [path for path in changed if any(fnmatch.fnmatchcase(path, pattern) for pattern in UNIT_TESTS)]
    for test in failed:
        if test not in ids and not test.startswith("NopeWatchUITests/") and not defined_in(root, test, unit):
            return False, f"{test} failed and wouldn't run again", [], True
    return True, f"a test-only fix of {len(failed)} failed test(s)", ids, watch


def content_key_without_tests(root, commit):
    """The commit's content key without the test sources. Raises on a failure."""
    return subprocess.run(["scripts/ui-content-key.sh", "--without-tests", commit], cwd=root,
                          check=True, capture_output=True, text=True).stdout.strip()


def changed_paths(root, base, head):
    """The paths that differ between two commits. Raises on a git failure."""
    out = subprocess.run(["git", "-C", root, "diff", "--name-only", "-z", "--no-renames", base, head],
                         check=True, capture_output=True, text=True).stdout
    return sorted(path for path in out.split("\0") if path)


def main(argv):
    args = list(argv)
    root = "."
    if "--root" in args:
        index = args.index("--root")
        root = args[index + 1]
        del args[index:index + 2]
    if args[:1] == ["failed"] and len(args) >= 2:
        try:
            tests = failed_tests(args[1:])
        except ValueError as error:
            print(f"error: {error}", file=sys.stderr)
            return 1
        for test in tests:
            print(test)
        return 0
    if args[:1] == ["decide"] and len(args) == 4:
        base, head, failed_file = args[1:]
        try:
            with open(failed_file, encoding="utf-8") as handle:
                failed = sorted({line.strip() for line in handle if line.strip()})
            changed = changed_paths(root, base, head)
            same_app = content_key_without_tests(root, base) == content_key_without_tests(root, head)
        except (OSError, subprocess.CalledProcessError) as error:
            targeted, why, ids, watch = False, f"the commits couldn't be compared ({error})", [], True
        else:
            targeted, why, ids, watch = decide(root, changed, failed, same_app)
        print(f"targeted={'true' if targeted else 'false'}")
        print(f"why={why}")
        print(f"ids={','.join(ids)}")
        print(f"watch={'true' if watch else 'false'}")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
