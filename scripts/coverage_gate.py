"""Reads `llvm-cov export -summary-only` JSON on stdin and enforces 100% coverage.

Arguments: the repository root, then the gated roots: a module name (`NopeCore`, read as
`Sources/NopeCore`) or a folder of the repository (`App/NopeUI/Logic`, the app's gated logic,
decision 209). Used by check-coverage.sh. A root that holds a Swift file (outside the exclusions) of which
the export reports nothing fails, so a wrong path can't pass by reading nothing. So does a single
file the export leaves out, unless it holds declarations only (has_code): a file that no measured
target compiles would otherwise pass unread.
"""
import json
import os
import re
import sys

root, arguments = sys.argv[1], sys.argv[2:]
roots = [argument if "/" in argument else f"Sources/{argument}" for argument in arguments]
with open(os.path.join(root, "scripts/coverage-exclusions.txt"), encoding="utf-8") as handle:
    excluded = {line.strip() for line in handle if line.strip() and not line.startswith("#")}

failures = []
for path in sorted(excluded):
    if not os.path.isfile(os.path.join(root, path)):
        failures.append(f"exclusion lists a missing file: {path}")


def gated_root(path):
    """The gated root that holds `path`, or None."""
    for candidate in roots:
        if path.startswith(candidate + os.sep):
            return candidate
    return None


def has_code(text):
    """Whether Swift source holds a body the compiler measures: a function, initializer, subscript
    or deinitializer with a body, or a property with one, outside a protocol. Requirements,
    enumerations of plain cases and stored properties are declarations."""
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    text = re.sub(r'"""(?:\\.|.)*?"""', '""', text, flags=re.S)
    text = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', text)
    text = re.sub(r"//[^\n]*", " ", text)
    while True:
        protocol = re.search(r"\bprotocol\s+\w+[^{}]*\{", text)
        if protocol is None:
            break
        end, depth = protocol.end(), 1
        while depth and end < len(text):
            depth += {"{": 1, "}": -1}.get(text[end], 0)
            end += 1
        text = text[:protocol.start()] + text[end:]
    function = r"(?:\bfunc\s+[^\s(<]+|\binit[?!]?|\bsubscript)\s*(?:<[^{}]*?>)?\s*\([^{}]*\{"
    return re.search(function + r"|\bdeinit\s*\{|\bvar\s+\w+\s*:[^={}\n]*\{", text) is not None


totals = {candidate: [0, 0, 0, 0] for candidate in roots}
reported = set()
for entry in json.load(sys.stdin)["data"][0]["files"]:
    path = os.path.relpath(os.path.realpath(entry["filename"]), os.path.realpath(root))
    owner = gated_root(path)
    if owner is None:
        continue
    reported.add(path)
    if path in excluded:
        print(f"excluded  {path}")
        continue
    summary = entry["summary"]
    lines, regions, branches = summary["lines"], summary["regions"], summary["branches"]
    total = totals[owner]
    total[0] += lines["covered"]; total[1] += lines["count"]
    total[2] += regions["covered"]; total[3] += regions["count"]
    for name, item in (("lines", lines), ("regions", regions), ("branches", branches)):
        if item["covered"] < item["count"]:
            failures.append(f"{path}: {item['covered']}/{item['count']} {name} covered")

for candidate in roots:
    swift_files = []
    for dirpath, _, names in os.walk(os.path.join(root, candidate)):
        for name in names:
            path = os.path.relpath(os.path.join(dirpath, name), root)
            if name.endswith(".swift") and path not in excluded:
                swift_files.append(path)
                if path not in reported:
                    with open(os.path.join(root, path), encoding="utf-8") as handle:
                        if has_code(handle.read()):
                            failures.append(f"{path}: has code, but the coverage report leaves it out")
                        else:
                            print(f"no code   {path} (declarations only)")
    if swift_files and not any(gated_root(path) == candidate for path in reported):
        failures.append(f"{candidate}: the coverage report holds none of its files")

for candidate, (lc, lt, rc, rt) in totals.items():
    name = candidate[len("Sources/"):] if candidate.startswith("Sources/") else candidate
    print(f"{name}: lines {lc}/{lt}, regions (branch arms) {rc}/{rt}")

if failures:
    print("\n".join(f"coverage: {failure}" for failure in failures))
    sys.exit(1)
print("coverage checks passed: 100% of lines and regions")
