"""Decides whether a change qualifies as a hot release, and which UI tests its CI run needs
(issue #384; docs/TESTING.md, "Hot release runs").

    python3 -I scripts/hot_release.py decide <base commit> <head commit> [--root DIR]
    python3 -I scripts/hot_release.py check [--root DIR]

`decide` prints, one per line:

    hot=true|false
    why=<reason>
    matrix=<JSON>          the UI test jobs: {"include": [{"device", "part", "ids"}, ...]}
    watch=true|false       whether the watch UI tests run (all of them, or none)
    note_iphone=<text>     what the iPhone check ran and skipped; note_ipad and note_watch likewise

The change is what the head has changed since it left the base. It qualifies only when all of
these hold; anything else, a failing git call included, is hot=false, so the full suite runs:

- scripts/hot-release-rules.txt, as the base commit has it, allows every changed path. Config/Base.xcconfig is allowed when
  only MARKETING_VERSION and CURRENT_PROJECT_VERSION change in it;
- MARKETING_VERSION is a later patch version of the base's MAJOR.MINOR;
- scripts/affected_tests.py doesn't choose the whole suite for the changed paths: a hot run is then
  no shorter than the full one.

The UI tests are the smoke tests (scripts/ui-smoke-tests.txt) and the ones affected_tests.py
chooses, on each device that scripts/ui-test-shards.txt gives them, in parts of about
PART_SECONDS each by the times in that list.

`check` validates the rules: every line is a rule, and every pattern but a refusal matches a file.
"""

import fnmatch
import json
import math
import os
import re
import subprocess
import sys

# No __pycache__ beside the scripts: the Mac proof refuses a tree with untracked files.
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import affected_tests  # noqa: E402
import shard_times  # noqa: E402

RULES = "scripts/hot-release-rules.txt"
SHARDS = "scripts/ui-test-shards.txt"
SMOKE = "scripts/ui-smoke-tests.txt"
VERSION_FILE = "Config/Base.xcconfig"
VERSION_LINE = re.compile(r"^(MARKETING_VERSION|CURRENT_PROJECT_VERSION) = ([0-9.]+)$", re.M)
# The devices of build.yml's UI shards, with their names in ui-test-shards.txt's columns.
DEVICES = (("iphone", "iPhone 18 Pro"), ("ipad", "iPad Air 11-inch (M4)"))
# An hour of tests in a job leaves room in its 150 minutes for the setup and for one second run
# after an infrastructure failure.
PART_SECONDS = 3600


class NotHot(Exception):
    """The change doesn't qualify; the message says why."""


def read_rules(root, commit=None):
    """Returns the rules as (allowed, pattern), or raises NotHot: a commit's, or the checkout's."""
    rules = []
    try:
        if commit:
            text = git(root, "show", f"{commit}:{RULES}")
        else:
            with open(os.path.join(root, RULES), encoding="utf-8") as handle:
                text = handle.read()
    except (OSError, subprocess.CalledProcessError) as error:
        raise NotHot(f"{RULES} can't be read") from error
    for number, line in enumerate(text.splitlines(), 1):
        words = line.split()
        if not words or words[0].startswith("#"):
            continue
        if len(words) != 2 or words[0] not in ("allow", "refuse"):
            raise NotHot(f'{RULES} line {number} isn\'t "allow <pattern>" or "refuse <pattern>"')
        rules.append((words[0] == "allow", words[1]))
    if not rules:
        raise NotHot(f"{RULES} has no rules")
    return rules


def allowed(rules, path):
    """Whether the first rule that matches the path allows it; a path no rule names isn't."""
    return next((allow for allow, pattern in rules if fnmatch.fnmatchcase(path, pattern)), False)


def shown(path):
    """The path on one line of plain ASCII: a path is the pull request's own text."""
    return json.dumps(path)


def version(text):
    """MARKETING_VERSION as (major, minor, patch), or raises NotHot."""
    values = [value for name, value in VERSION_LINE.findall(text) if name == "MARKETING_VERSION"]
    if len(values) != 1 or not re.fullmatch(r"\d+\.\d+\.\d+", values[0]):
        raise NotHot(f"{VERSION_FILE} has no single MARKETING_VERSION of the form MAJOR.MINOR.PATCH")
    return tuple(int(part) for part in values[0].split("."))


def check_version(base, fork, head):
    """Raises NotHot unless the head's version file is the fork's with a later patch version than
    the base's. Each argument is the text of the file at that commit."""
    if VERSION_LINE.sub(r"\1", fork) != VERSION_LINE.sub(r"\1", head):
        raise NotHot(f"{VERSION_FILE} changes more than the version and the build number")
    old, new = version(base), version(head)
    if new[:2] != old[:2] or new[2] <= old[2]:
        names = [".".join(map(str, each)) for each in (old, new)]
        raise NotHot(f"a hot release is a later patch version, and this goes from {names[0]} to {names[1]}")


def smoke_tests(root):
    """The smoke tests, as Class/test."""
    with open(os.path.join(root, SMOKE), encoding="utf-8") as handle:
        return {line.split()[0] for line in handle if line.strip() and not line.strip().startswith("#")}


def parts(tests, seconds=PART_SECONDS):
    """Splits {test: seconds} into lists of about `seconds`, the longest test first, each into the
    part with the least time."""
    count = max(1, math.ceil(sum(tests.values()) / seconds))
    lists, totals = [[] for _ in range(count)], [0] * count
    for name in sorted(tests, key=lambda each: (-tests[each], each)):
        index = totals.index(min(totals))
        lists[index].append(name)
        totals[index] += tests[name]
    return [sorted(each) for each in lists if each]


def choose(root, paths):
    """Returns (matrix, watch, notes) for the changed paths, or raises NotHot."""
    # Without the base, a changed String Catalog counts as able to affect every screen: a hot release
    # takes no change to interface text (docs/TESTING.md, "Hot release runs").
    mode, watch, ids, reasons = affected_tests.select(root, paths)
    if mode == "full":
        whole = next(reason for reason in reasons if "everything runs" in reason or reason.startswith("*"))
        raise NotHot(f"the change can affect every screen ({json.dumps(whole)})")
    chosen = smoke_tests(root) | {each.split("/", 1)[1] for each in ids}
    listed = {line["name"]: line for line in shard_times.read_list(os.path.join(root, SHARDS)) if isinstance(line, dict)}
    unlisted = sorted(chosen - set(listed))
    if unlisted:
        raise NotHot(f"{unlisted[0]} isn't in {SHARDS}")
    include, notes = [], {}
    for column, device in DEVICES:
        every = {name for name, line in listed.items() if line[column] is not None}
        tests = {name: listed[name]["seconds"][column][0] for name in chosen & every}
        if not tests:
            raise NotHot(f"no UI test is chosen for {device}")
        for number, names in enumerate(parts(tests), 1):
            joined = ",".join(f"{affected_tests.TARGET}/{name}" for name in names)
            include.append({"device": device, "part": number, "ids": joined})
        notes[column] = (f"{len(tests)} of {len(every)} UI tests ran on {device}: the smoke tests and the tests "
                         f"this change can affect. Skipped: {len(every) - len(tests)}.")
    notes["watch"] = ("Every watch UI test ran." if watch
                      else "Every watch UI test was skipped: this change can't affect the watch app.")
    return {"include": include}, watch, notes


def git(root, *args):
    """The output of a git command. Raises on a failure."""
    return subprocess.run(["git", "-C", root, *args], check=True, capture_output=True, text=True).stdout


def decide(root, base, head):
    """Returns (matrix, watch, notes) for the head, or raises NotHot."""
    # The base's rules, so a change to them counts only once it is merged.
    git(root, "rev-parse", "--verify", "--quiet", f"{base}^{{commit}}")
    rules = read_rules(root, base)
    fork = git(root, "merge-base", base, head).strip()
    changed = sorted(path for path in git(root, "diff", "--name-only", "-z", "--no-renames", fork, head).split("\0") if path)
    refused = [path for path in changed if path != VERSION_FILE and not allowed(rules, path)]
    if refused:
        raise NotHot(f"{RULES} doesn't allow {shown(refused[0])}"
                     + (f" and {len(refused) - 1} more" if len(refused) > 1 else ""))
    check_version(*(git(root, "show", f"{commit}:{VERSION_FILE}") for commit in (base, fork, head)))
    return choose(root, [path for path in changed if path != VERSION_FILE])


def check(root):
    """Returns a list of problems with the rules."""
    try:
        rules = read_rules(root)
    except NotHot as error:
        return [str(error)]
    files = [path for path in git(root, "ls-files", "-z").split("\0") if path]
    return [f"{RULES}: 'allow {pattern}' matches no file" for allow, pattern in rules
            if allow and not any(fnmatch.fnmatchcase(path, pattern) for path in files)]


def main(argv):
    args = list(argv)
    root = "."
    if "--root" in args[:-1]:
        index = args.index("--root")
        root = args[index + 1]
        del args[index:index + 2]
    if args == ["check"]:
        problems = check(root)
        for problem in problems:
            print(f"error: {problem}", file=sys.stderr)
        if not problems:
            print(f"Hot release rules checked: {len(read_rules(root))} rules")
        return 1 if problems else 0
    if args[:1] == ["decide"] and len(args) == 3:
        hot, why, matrix, watch, notes = True, "", {"include": []}, False, {}
        try:
            matrix, watch, notes = decide(root, args[1], args[2])
        except (NotHot, shard_times.InputError) as error:
            hot, why = False, str(error)
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            hot, why = False, f"the change couldn't be read ({type(error).__name__})"
        print(f"hot={'true' if hot else 'false'}")
        print(f"why={why}")
        print(f"matrix={json.dumps(matrix)}")
        print(f"watch={'true' if watch else 'false'}")
        for name in ("iphone", "ipad", "watch"):
            print(f"note_{name}={notes.get(name, '')}")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
