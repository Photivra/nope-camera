#!/usr/bin/env bash
# No AI or machine-learning frameworks in the app (issue #216; AGENTS.md, "Code" and "Security
# checks"). Seconds, no build. Fails when:
#   - a file under Sources/, App/, Examples/, Tools/, Vendor/ or Config/, a package manifest, the Xcode
#     project, a build settings file (.xcconfig) or a module map imports or links Core ML, Vision,
#     Natural Language, Speech, Sound Analysis, Create ML or Foundation Models: any form of the
#     Swift import (attributes such as @preconcurrency or @_exported, an access level, a single
#     symbol such as `import class CoreML.MLModel`, several statements on a line, the name on the
#     next line or after a block comment), `canImport(...)` of one of them, the Objective-C
#     `@import` or header (in angle brackets or quotes), a `.framework` reference (also in a
#     string, as a path given to dlopen or Bundle), `-framework`, `-weak_framework` and the
#     linker's other framework flags (also split over lines, as in the project's OTHER_LDFLAGS),
#     `.linkedFramework(...)` and a module map's `link framework`;
#   - one of those files names `MLModel`, a Vision request (`VN…Request`) or a main class of
#     Natural Language, Speech or Sound Analysis (`NLTagger`, `SFSpeech…`, `SNAudio…Analyzer` and
#     the like), also inside a string, as a name given to NSClassFromString;
#   - the repository holds a model file or folder (.mlmodel, .mlpackage, .mlmodelc), anywhere.
# A name put together at run time can't be found by reading the source; the dependency rule
# (AGENTS.md, "Code") and the review are what stand against that.
# Names are matched as whole words, so VisionKit, AVSpeechSynthesizer or a variable such as
# isVisionOn are not flagged. scripts/check-archive.sh checks the linked frameworks of the built
# binaries, so the claim holds for what ships too.
#
# Two scopes (decision 211, question 5; AGENTS.md, "Security checks"). The check is the same in
# both; each scope reads its own files, and together they read every file listed above:
#   --scope package  the package's guarantee for every app built on it: Sources/, Vendor/, the
#                    package manifests (Package.swift, Package@swift-*.swift), and a module map or
#                    model file under Sources/ or Vendor/;
#   --scope app      Photivra Nope Camera's own rule: App/, Config/, Tools/, the Xcode project,
#                    any other build settings file or module map, and a model file anywhere else;
#                    and the example apps under Examples/, which hold the same rule.
# With no --scope, both run, one labeled pass after the other, and the check fails if either does.
# Usage, from the repository root: scripts/check-no-ai.sh [--scope package|app] [directory]
# The optional directory is checked instead of the current one.
set -euo pipefail

scope=""
if [[ "${1:-}" == "--scope" ]]; then
  [[ $# -ge 2 ]] || { echo "no-ai: --scope needs a value: package or app" >&2; exit 2; }
  scope=$2; shift 2
elif [[ "${1:-}" == --scope=* ]]; then
  scope="${1#--scope=}"; shift
  [[ -n "$scope" ]] || { echo "no-ai: --scope needs a value: package or app" >&2; exit 2; }
fi
case "$scope" in
  "")
    status=0
    "$BASH" "$0" --scope package "$@" || status=1
    "$BASH" "$0" --scope app "$@" || status=1
    exit "$status" ;;
  package | app) ;;
  *) echo "no-ai: unknown scope '$scope'; use --scope package or --scope app" >&2; exit 2 ;;
esac

root="${1:-.}"
cd "$root"

# Paths are passed NUL-separated and unquoted, so a name with other than ASCII letters is read too.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git ls-files -z -co --exclude-standard
else
  find . \( -type f -o -type d \) ! -path . -print0
fi | NO_AI_SCOPE="$scope" python3 -I -c '
import os, re, sys

scope = os.environ["NO_AI_SCOPE"]

frameworks = r"(?:CoreML|Vision|NaturalLanguage|Speech|SoundAnalysis|CreateML[A-Za-z]*|FoundationModels)"
attribute = r"@[A-Za-z_]+(?:\([^)]*\))?\s+"
access = r"(?:public|package|internal|fileprivate|private)\s+"
kind = r"(?:typealias|struct|class|enum|protocol|let|var|func)\s+"
# The import is read over the whole text: Swift allows the name on the line after `import`.
import_rule = re.compile(r"(?:^|;|\*/)[ \t]*(?:" + attribute + r")*(?:" + access + r")?import\s+(?:" + kind + r")?`?(" + frameworks + r")\b", re.M)
line_rules = [
    (re.compile(r"\bcanImport\(\s*(" + frameworks + r")\s*\)"), "checks canImport({})"),
    (re.compile(r"@import\s+(" + frameworks + r")\b"), "imports {} (Objective-C)"),
    (re.compile(r"#\s*(?:import|include)\s*[<\"](" + frameworks + r")/"), "includes the {} header"),
    (re.compile(r"\b(" + frameworks + r")\.framework\b"), "links {}.framework"),
    (re.compile(r"\blinkedFramework\(\s*\"(" + frameworks + r")\""), "links {} (linkedFramework)"),
    (re.compile(r"\blink\s+framework\s+\"(" + frameworks + r")\""), "links {} (module map)"),
    (re.compile(r"\b(MLModel[A-Za-z]*)\b"), "names {} (Core ML)"),
    (re.compile(r"\b(VN[A-Za-z]*Request[A-Za-z]*)\b"), "names {} (Vision)"),
    (re.compile(r"\b(NL(?:Tagger|Tokenizer|Embedding|ContextualEmbedding|Model|LanguageRecognizer|Gazetteer)[A-Za-z]*)\b"), "names {} (Natural Language)"),
    (re.compile(r"\b(SF(?:Speech|Transcription)[A-Za-z]+)\b"), "names {} (Speech)"),
    (re.compile(r"\b(SN(?:Audio(?:Stream|File)Analyzer|Classif[A-Za-z]+|[A-Za-z]+Request))\b"), "names {} (Sound Analysis)"),
]
# -framework, -weak_framework and the other framework flags of the linker (-needed_framework,
# -reexport_framework, -lazy_framework, -upward_framework), with the name on the same line or
# split over lines and quotes.
flag_rule = re.compile(r"-(?:[a-z]+_)?framework[\s\",=]+(" + frameworks + r")\b")
model = re.compile(r"(?:^|/)([^/]+\.(?:mlmodel|mlpackage|mlmodelc))(?:/|$)", re.I)

manifest = re.compile(r"Package(?:@swift-[0-9.]+)?\.swift")

def in_package(path):
    return path.startswith(("Sources/", "Vendor/")) or bool(manifest.fullmatch(path))

def in_scope(path):
    if scope == "package":
        return in_package(path)
    return not in_package(path) and (path.startswith(("App/", "Examples/", "Tools/", "Config/"))
                                     or path.endswith((".pbxproj", ".xcconfig", ".modulemap")))

failures, models = [], set()
for path in sys.stdin.buffer.read().decode("utf-8", "surrogateescape").split("\0"):
    path = path[2:] if path.startswith("./") else path
    if not path:
        continue
    match = model.search(path)
    if match and in_package(path) == (scope == "package"):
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
    for rule, message in ((import_rule, "imports {}"), (flag_rule, "links {} (linker flag)")):
        for hit in rule.finditer(text):
            number = text.count("\n", 0, hit.start(1)) + 1
            failures.append(f"{path}:{number}: {message.format(hit.group(1))}")
for path in sorted(models):
    failures.append(f"{path}: a machine-learning model in the repository")

label = {"package": "no-ai [package: Sources/, Vendor/, Package.swift]",
         "app": "no-ai [app: App/, Examples/, Config/, Tools/, the Xcode project]"}[scope]
for failure in failures:
    print(f"{label}: {failure}")
if failures:
    if scope == "package":
        print(f"{label}: the package imports and links no AI or machine-learning framework and holds no model, for every app built on it (AGENTS.md, \"The package\x27s guarantees\")")
    else:
        print(f"{label}: Photivra Nope Camera adds no AI image processing and bundles no machine-learning model (AGENTS.md, \"Photivra Nope Camera\x27s own rules\")")
    sys.exit(1)
print(f"{label}: no AI or machine-learning framework imported or linked, and no model file")
'
