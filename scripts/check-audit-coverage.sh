#!/usr/bin/env bash
# Checks the audit coverage table in docs/TESTING.md ("Audit coverage"; issue #157,
# docs/design/release-1.1.md, 22.1): the table between the markers
# `<!-- audit-coverage:start -->` and `<!-- audit-coverage:end -->` lists one audited state per row
# (screen, state, text size, layout, appearance, device, checks, and the test that audits it).
#
#   scripts/check-audit-coverage.sh [root]
#
# The rules:
#   1. every test the table names exists in App/NopeAppUITests/ or App/NopeWatchUITests/, and its
#      body, or a helper it calls, calls an audit helper;
#   2. every test that calls an audit helper is named in at least one row, so no audit runs
#      unlisted;
#   3. no two rows are the same state (the same columns but the test), so an audit that was meant
#      to be removed as a duplicate is seen;
#   4. every row of scripts/audit-coverage-baseline.txt (the table as first written, without the
#      test's name) is still in the table: each state audited before is still audited, with the
#      same checks, by some test. A row leaves the baseline only in a commit that says why;
#   5. the checks column (issue #236) starts with "all" or is "contrast only", and it doesn't
#      claim a check the test never runs: when every audit call in the test's body passes
#      `checksContrast: false` (or `checksDynamicType: false`), each of its rows names contrast
#      (or Dynamic Type) among what it sets aside; when every call passes `false` or `!isPad`,
#      each of its iPad and "both" rows does. A row that is "contrast only" can't belong to a test
#      that never checks contrast.
#   6. a test that scripts/ui-test-shards.txt runs on iPhone only (its iPad shard is "-", issue
#      #332) neither audits (in its body or a helper) nor, in its own body, checks the device
#      idiom or size class (`isPad`, `userInterfaceIdiom`, a size class) or turns the device
#      (`XCUIDevice.shared.orientation`): every screen and state is audited on iPad, and a test
#      whose own steps differ on iPad or turn the device keeps its iPad run. Shared helpers that
#      adapt to the device (opening Settings as a popover on iPad, for example) don't count: nearly
#      every test calls one.
#
# An audit helper is a function of the same test folder that calls `performAccessibilityAudit` or
# `performCompleteAccessibilityAudit`, or another audit helper. A test belongs to the last `class`
# or `extension` declared above it in its file, as in scripts/ui-test-shards.sh.
set -euo pipefail

root=${1:-.}
[[ -f $root/docs/TESTING.md ]] || { echo "error: $root/docs/TESTING.md not found" >&2; exit 1; }
[[ -f $root/scripts/audit-coverage-baseline.txt ]] || { echo "error: $root/scripts/audit-coverage-baseline.txt not found" >&2; exit 1; }

python3 - "$root" <<'PY'
import glob, os, re, sys

root = sys.argv[1]
errors = []

def blank(text):
    """The text with comments and string literals blanked, so braces and names in them don't count."""
    out, i, n = [], 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
        elif text.startswith('"""', i):
            j = text.find('"""', i + 3)
            j = n if j < 0 else j + 3
        elif text[i] == '"':
            j, depth = i + 1, 0
            while j < n and text[j] != "\n":
                if text.startswith("\\(", j):
                    depth += 1
                    j += 2
                    continue
                if text[j] == "\\":
                    j += 2
                    continue
                if depth and text[j] == "(":
                    depth += 1
                elif depth and text[j] == ")":
                    depth -= 1
                elif text[j] == '"' and not depth:
                    j += 1
                    break
                j += 1
        else:
            out.append(text[i])
            i += 1
            continue
        out.append(re.sub(r"[^\n]", " ", text[i:j]))
        i = j
    return "".join(out)

declaration = re.compile(
    r"^(?:(?:final|private|fileprivate|public|internal)\s+)*(class|extension|struct|enum)\s+([A-Za-z_]\w*)"
    r"|\bfunc\s+([A-Za-z_]\w*)\s*[(<]", re.M)

def functions(folder):
    """(class, name, body) of every function in the folder's Swift files."""
    found = []
    for path in sorted(glob.glob(os.path.join(root, folder, "*.swift"))):
        text = blank(open(path, encoding="utf-8").read())
        owner = None
        for match in declaration.finditer(text):
            if match.group(1):
                # A test's owner is a class or an extension at the start of a line.
                if match.group(1) in ("class", "extension"):
                    owner = match.group(2)
                continue
            start = text.find("{", match.end())
            if start < 0:
                continue
            depth, end = 0, start
            while end < len(text):
                if text[end] == "{":
                    depth += 1
                elif text[end] == "}":
                    depth -= 1
                    if depth == 0:
                        break
                end += 1
            found.append((owner, match.group(3), text[start:end + 1]))
    return found

def calls(body, names):
    return any(re.search(r"(?<![\w])" + re.escape(name) + r"\s*[({]", body) for name in names)

def call_arguments(body, names):
    """The argument text of each call in the body to one of the names."""
    found = []
    for match in re.finditer(r"(?<![\w])(" + "|".join(re.escape(name) for name in names) + r")\s*\(", body):
        depth, end = 0, match.end() - 1
        while end < len(body):
            if body[end] == "(":
                depth += 1
            elif body[end] == ")":
                depth -= 1
                if depth == 0:
                    break
            end += 1
        found.append(body[match.end():end])
    return found

def setting(arguments, label):
    """How one audit call sets a check: "off", "off on iPad", or "on" (left out, true, or a value
    the check can't read)."""
    value = re.search(r"\b" + label + r"\s*:\s*([^,]+)", arguments)
    if not value:
        return "on"
    value = value.group(1).strip()
    if value == "false":
        return "off"
    if value in ("!isPad", "UIDevice.current.userInterfaceIdiom != .pad"):
        return "off on iPad"
    return "on"

# test -> {check: "off" | "off on iPad"} for the checks no audit call of the test runs.
never_checked = {}
existing, auditing = set(), set()
# Tests whose own body checks the idiom or size class, or turns the device (rule 6).
device_bound = set()
device_pattern = re.compile(r"(?<![\w])(isPad|userInterfaceIdiom|horizontalSizeClass|verticalSizeClass|sizeClass)(?![\w])|\.orientation\s*=")
for folder in ("App/NopeAppUITests", "App/NopeWatchUITests"):
    found = functions(folder)
    helpers = {"performAccessibilityAudit", "performCompleteAccessibilityAudit"}
    changed = True
    while changed:
        changed = False
        for owner, name, body in found:
            if name.startswith("test") or name in helpers:
                continue
            if calls(body, helpers):
                helpers.add(name)
                changed = True
    for owner, name, body in found:
        if not name.startswith("test") or owner is None:
            continue
        existing.add(f"{owner}/{name}")
        if device_pattern.search(body):
            device_bound.add(f"{owner}/{name}")
        if calls(body, helpers):
            auditing.add(f"{owner}/{name}")
            audit_calls = call_arguments(body, helpers)
            skipped = {}
            for check, label in (("contrast", "checksContrast"), ("Dynamic Type", "checksDynamicType")):
                settings = {setting(arguments, label) for arguments in audit_calls}
                if settings == {"off"}:
                    skipped[check] = "off"
                elif settings and settings <= {"off", "off on iPad"}:
                    skipped[check] = "off on iPad"
            never_checked[f"{owner}/{name}"] = skipped

# The table.
lines = open(os.path.join(root, "docs/TESTING.md"), encoding="utf-8").read().splitlines()
try:
    first = lines.index("<!-- audit-coverage:start -->")
    last = lines.index("<!-- audit-coverage:end -->")
except ValueError:
    print("error: docs/TESTING.md has no audit coverage table (<!-- audit-coverage:start --> … <!-- audit-coverage:end -->)", file=sys.stderr)
    sys.exit(1)
header = ["Screen", "State", "Text size", "Layout", "Appearance", "Device", "Checks", "Test"]
rows = []
for number, line in enumerate(lines[first + 1:last], first + 2):
    if not line.strip():
        continue
    cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
    if cells == header or all(re.fullmatch(r":?-+:?", cell) for cell in cells):
        continue
    if len(cells) != 8 or not all(cells):
        errors.append(f"docs/TESTING.md line {number}: a row needs 8 filled columns: {line}")
        continue
    test = re.fullmatch(r"`([A-Za-z_]\w*/test\w*)`", cells[7])
    if not test:
        errors.append(f"docs/TESTING.md line {number}: the test is not `Class/testName`: {cells[7]}")
        continue
    if cells[3] not in ("left to right", "right to left"):
        errors.append(f"docs/TESTING.md line {number}: the layout is not \"left to right\" or \"right to left\": {cells[3]}")
    if cells[5] not in ("iPhone", "iPad", "both", "watch"):
        errors.append(f"docs/TESTING.md line {number}: the device is not iPhone, iPad, both or watch: {cells[5]}")
    rows.append((number, tuple(cells[:7]), test.group(1)))
if not rows:
    errors.append("docs/TESTING.md: the audit coverage table has no rows")

named = {test for _, _, test in rows}
# 1. Every named test exists and audits.
for test in sorted(named):
    if test not in existing:
        errors.append(f"{test} is in the audit coverage table but is not a test in App/NopeAppUITests or App/NopeWatchUITests")
    elif test not in auditing:
        errors.append(f"{test} is in the audit coverage table but calls no audit helper")
# 2. Every auditing test is named.
for test in sorted(auditing - named):
    errors.append(f"{test} runs an accessibility audit but is in no row of the audit coverage table (docs/TESTING.md)")
# 3. No two rows are the same state.
seen = {}
for number, key, test in rows:
    if key in seen:
        errors.append(f"docs/TESTING.md line {number}: the same state as line {seen[key][0]} ({seen[key][1]} and {test}): {' | '.join(key)}")
    else:
        seen[key] = (number, test)
# 4. Every baseline row is still in the table.
for number, line in enumerate(open(os.path.join(root, "scripts/audit-coverage-baseline.txt"), encoding="utf-8"), 1):
    line = line.rstrip("\n")
    if not line.strip() or line.startswith("#"):
        continue
    key = tuple(cell.strip() for cell in line.split("|"))
    if len(key) != 7:
        errors.append(f"scripts/audit-coverage-baseline.txt line {number}: a row needs 7 columns: {line}")
    elif key not in seen:
        errors.append(f"scripts/audit-coverage-baseline.txt line {number}: no longer audited: {line}")

# 5. The checks column is well formed and claims no check the test never runs.
for number, key, test in rows:
    checks = key[6]
    if not (checks.startswith("all") or checks.startswith("contrast only")):
        errors.append(f"docs/TESTING.md line {number}: the checks don't start with \"all\" or \"contrast only\": {checks}")
        continue
    for check, how in never_checked.get(test, {}).items():
        if how == "off on iPad" and key[5] not in ("iPad", "both"):
            continue
        named_aside = checks.startswith("all") and check.lower() in checks.lower()
        if not named_aside:
            where = "" if how == "off" else " on iPad"
            errors.append(
                f"docs/TESTING.md line {number}: {test} never checks {check}{where}, but the row's checks don't set it aside: {checks}")

# 6. A test that runs on iPhone only neither audits nor depends on the device.
shard_list = os.path.join(root, "scripts/ui-test-shards.txt")
iphone_only = set()
if os.path.exists(shard_list):
    for line in open(shard_list, encoding="utf-8"):
        fields = line.split()
        if len(fields) == 5 and not line.lstrip().startswith("#") and fields[1] == "-":
            iphone_only.add(fields[2])
for test in sorted(iphone_only & auditing):
    errors.append(f"{test} runs on iPhone only (scripts/ui-test-shards.txt) but runs an accessibility audit, which every screen and state needs on iPad too")
for test in sorted(iphone_only & device_bound):
    errors.append(f"{test} runs on iPhone only (scripts/ui-test-shards.txt) but checks the device idiom or size class, or turns the device, so it needs its iPad run")

for error in errors:
    print(f"error: {error}", file=sys.stderr)
if errors:
    sys.exit(1)
print(f"audit coverage: {len(rows)} rows, {len(named)} tests, every baseline row audited")
PY
