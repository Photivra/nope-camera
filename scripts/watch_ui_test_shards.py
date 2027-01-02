#!/usr/bin/env python3
"""The watch UI tests run in CI as shards (docs/TESTING.md, "The watch UI test shards"), like the
iPhone and iPad tests (scripts/ui-test-shards.sh). scripts/watch-ui-test-shards.txt lists every
test in App/NopeWatchUITests as `<shard> Class/test <seconds>`.

  scripts/watch_ui_test_shards.py check [root]      every watch test is listed exactly once,
                                                    every listed test exists, the shards are
                                                    1…n, and build.yml's watch jobs run n shards
  scripts/watch_ui_test_shards.py ids <n> [root]    shard n's tests as Target/Class/test,
                                                    comma-separated (after the check)
  scripts/watch_ui_test_shards.py count [root]      the number of shards
  scripts/watch_ui_test_shards.py times [root]      each shard's listed time in seconds

A test is a `func test…(` in a file of App/NopeWatchUITests; it belongs to the last `class` or
`extension` declared above it in its file. Attributes and modifiers before either, on the same
line, don't hide it. Exits 1 with the errors on stderr when the check
fails, 2 on a usage error.
"""
import glob
import os
import re
import sys

TARGET = "NopeWatchUITests"
LIST = os.path.join("scripts", "watch-ui-test-shards.txt")
WORKFLOW = os.path.join(".github", "workflows", "build.yml")
# The watch jobs that run one shard each: the tests, and the same tests on a second runner.
JOBS = ("ui-tests-watch-run", "ui-tests-watch-again")


# What may stand before a declaration on its line, other than `private` and `static`: XCTest runs no
# such function.
BEFORE = r"(?:(?:@[\w.]+(?:\([^)]*\))?|public|open|package|internal|final|override|nonisolated)\s+)*"


def found_tests(root):
    """Class/test of every test method in the watch UI test sources."""
    tests = set()
    for path in sorted(glob.glob(os.path.join(root, "App", TARGET, "*.swift"))):
        owner = None
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                if re.match(r"\s*//", line):
                    continue
                declared = re.match(BEFORE + r"(?:class|extension)\s+(\w+)", line)
                if declared:
                    owner = declared.group(1)
                    continue
                method = re.match(r"\s+" + BEFORE + r"func\s+(test\w*)\s*\(", line)
                if method:
                    if owner is None:
                        raise ValueError(f"{path}: {method.group(1)} is outside a class")
                    tests.add(f"{owner}/{method.group(1)}")
    return tests


def listed_tests(root):
    """[(shard, Class/test, seconds)] from the list; raises ValueError on a bad line."""
    rows = []
    with open(os.path.join(root, LIST), encoding="utf-8") as handle:
        for line in handle:
            text = line.strip()
            if not text or text.startswith("#"):
                continue
            parts = text.split()
            if len(parts) != 3 or not re.fullmatch(r"[1-9]\d*", parts[0]) or not re.fullmatch(r"\d+", parts[2]):
                raise ValueError(f"bad line in {LIST}: {text}")
            rows.append((int(parts[0]), parts[1], int(parts[2])))
    return rows


def workflow_jobs(root):
    """{job id: (name, matrix)} of the watch shard jobs in build.yml, or {} without it."""
    path = os.path.join(root, WORKFLOW)
    if not os.path.isfile(path):
        return {}
    jobs, current = {}, None
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            job = re.match(r"  ([A-Za-z0-9_-]+):\s*$", line)
            if job:
                current = job.group(1) if job.group(1) in JOBS else None
                if current:
                    jobs[current] = ["", ""]
                continue
            if current is None:
                continue
            name = re.match(r"    name:\s*(.*\S)", line)
            if name:
                jobs[current][0] = name.group(1)
            shard = re.match(r"\s+shard:\s*(.*\S)", line)
            if shard:
                jobs[current][1] = shard.group(1)
    return {job: tuple(value) for job, value in jobs.items()}


def check(root):
    """The errors of the list and the workflow, and the shard count."""
    errors = []
    try:
        found = found_tests(root)
        rows = listed_tests(root)
    except (OSError, ValueError) as error:
        return [str(error)], 0
    names = [name for _, name, _ in rows]
    errors += [f"{name} is listed more than once" for name in sorted({n for n in names if names.count(n) > 1})]
    errors += [f"{name} is in no shard: add it to {LIST}" for name in sorted(found - set(names))]
    errors += [f"{name} is listed but not found in App/{TARGET}" for name in sorted(set(names) - found)]
    shards = sorted({shard for shard, _, _ in rows})
    count = len(shards)
    if not shards or shards != list(range(1, count + 1)):
        errors.append("the watch shards must be numbered 1 to n without gaps")
    if not errors:
        jobs = workflow_jobs(root)
        want = "[" + ", ".join(str(n) for n in range(1, count + 1)) + "]"
        for job, (name, matrix) in sorted(jobs.items()):
            if not re.search(r"\}\}/%d(\s|$)" % count, name):
                errors.append(f"build.yml names the job {job} '{name}', but there are {count} watch shards")
            if matrix != want:
                errors.append(f"build.yml runs shards '{matrix}' in {job}, but {LIST} has shards {want}")
    return errors, count


def main(argv):
    """Runs a mode; returns the exit status."""
    if not argv or argv[0] not in ("check", "ids", "count", "times"):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    mode, rest = argv[0], argv[1:]
    shard = None
    if mode == "ids":
        if not rest or not re.fullmatch(r"[1-9]\d*", rest[0]):
            print("usage: watch_ui_test_shards.py ids <n> [root]", file=sys.stderr)
            return 2
        shard, rest = int(rest[0]), rest[1:]
    if len(rest) > 1:
        print("usage: too many arguments", file=sys.stderr)
        return 2
    root = rest[0] if rest else "."
    errors, count = check(root)
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    if errors:
        return 1
    rows = listed_tests(root)
    if mode == "check":
        print(f"Watch UI test shards checked: {len(rows)} tests in {count} shards")
    elif mode == "count":
        print(count)
    elif mode == "times":
        for n in range(1, count + 1):
            seconds = sum(s for k, _, s in rows if k == n)
            print(f"watch shard {n}: {seconds} s ({seconds / 60:.0f} min)")
    else:
        if shard > count:
            print(f"error: there are {count} watch shards", file=sys.stderr)
            return 1
        print(",".join(f"{TARGET}/{name}" for k, name, _ in rows if k == shard))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
