#!/usr/bin/env bash
# No AI or machine-learning frameworks in the app (issue #216; AGENTS.md, "Code" and "Security
# checks"). Seconds, no build. Fails when:
#   - a file under Sources/, App/ or Tools/, Package.swift or the Xcode project imports or links
#     Core ML, Vision, Natural Language, Speech, Sound Analysis, Create ML or Foundation Models:
#     any form of the Swift import (attributes such as @preconcurrency or @_exported, an access
#     level, a single symbol such as `import class CoreML.MLModel`, several statements on a line),
#     `canImport(...)` of one of them, the Objective-C `@import` or header, a `.framework`
#     reference, `-framework` or `-weak_framework` (also split over lines, as in the project's
#     OTHER_LDFLAGS) and `.linkedFramework(...)`;
#   - one of those files names `MLModel` or a Vision request (`VN…Request`);
#   - the repository holds a model file or folder (.mlmodel, .mlpackage, .mlmodelc), anywhere.
# Names are matched as whole words, so VisionKit, AVSpeechSynthesizer or a variable such as
# isVisionOn are not flagged. scripts/check-archive.sh checks the linked frameworks of the built
# binaries, so the claim holds for what ships too.
# Run from the repository root. Optional first argument: a directory to check instead.
set -euo pipefail

root="${1:-.}"
cd "$root"

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git ls-files -co --exclude-standard
else
  find . \( -type f -o -type d \) ! -path . | sed 's|^\./||'
fi | python3 -I -c '
import re, sys

frameworks = r"(?:CoreML|Vision|NaturalLanguage|Speech|SoundAnalysis|CreateML[A-Za-z]*|FoundationModels)"
attribute = r"@[A-Za-z_]+(?:\([^)]*\))?\s+"
access = r"(?:public|package|internal|fileprivate|private)\s+"
kind = r"(?:typealias|struct|class|enum|protocol|let|var|func)\s+"
line_rules = [
    (re.compile(r"(?:^|;)\s*(?:" + attribute + r")*(?:" + access + r")?import\s+(?:" + kind + r")?(" + frameworks + r")\b"), "imports {}"),
    (re.compile(r"\bcanImport\(\s*(" + frameworks + r")\s*\)"), "checks canImport({})"),
    (re.compile(r"@import\s+(" + frameworks + r")\b"), "imports {} (Objective-C)"),
    (re.compile(r"#\s*(?:import|include)\s*<(" + frameworks + r")/"), "includes the {} header"),
    (re.compile(r"\b(" + frameworks + r")\.framework\b"), "links {}.framework"),
    (re.compile(r"\blinkedFramework\(\s*\"(" + frameworks + r")\""), "links {} (linkedFramework)"),
    (re.compile(r"\b(MLModel[A-Za-z]*)\b"), "names {} (Core ML)"),
    (re.compile(r"\b(VN[A-Za-z]*Request[A-Za-z]*)\b"), "names {} (Vision)"),
]
# -framework and -weak_framework, with the name on the same line or split over lines and quotes.
flag_rule = re.compile(r"-(?:weak_)?framework[\s\",=]+(" + frameworks + r")\b")
model = re.compile(r"(?:^|/)([^/]+\.(?:mlmodel|mlpackage|mlmodelc))(?:/|$)", re.I)

def in_scope(path):
    return path.startswith(("Sources/", "App/", "Tools/")) or path == "Package.swift" or path.endswith(".pbxproj")

failures, models = [], set()
for path in sys.stdin.read().splitlines():
    match = model.search(path)
    if match:
        models.add(path[: match.end(1)])
    if not in_scope(path):
        continue
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            text = handle.read()
    except (IsADirectoryError, FileNotFoundError):
        continue
    for number, line in enumerate(text.splitlines(), 1):
        for rule, message in line_rules:
            for hit in rule.finditer(line):
                failures.append(f"{path}:{number}: {message.format(hit.group(1))}")
    for hit in flag_rule.finditer(text):
        number = text.count("\n", 0, hit.start()) + 1
        failures.append(f"{path}:{number}: links {hit.group(1)} (linker flag)")
for path in sorted(models):
    failures.append(f"{path}: a machine-learning model in the repository")

for failure in failures:
    print(f"no-ai: {failure}")
if failures:
    print("no-ai: the app adds no AI image processing and bundles no machine-learning model (AGENTS.md, \"Code\")")
    sys.exit(1)
print("no-ai: no AI or machine-learning framework imported or linked, and no model file")
'
