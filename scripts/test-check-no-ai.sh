#!/usr/bin/env bash
# Tests for scripts/check-no-ai.sh (issue #216): each case builds a small tree and checks pass or
# fail: a passing tree, and a failing tree for each framework, each form of the import, MLModel, a
# Vision request, a linked framework and a model file.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-no-ai.sh"
failures=0

expect() { # expect pass|fail "name" dir
  local want=$1 name=$2 dir=$3 got
  if "$check" "$dir" >"$dir.out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else
    echo "FAIL $name (expected $want, got $got)"; sed 's/^/     /' "$dir.out"; failures=$((failures + 1)); fi
  rm -rf "$dir" "$dir.out"
}
# tree <path> <content>: a new tree with one file in it.
tree() {
  local d; d=$(mktemp -d)
  mkdir -p "$d/$(dirname "$1")"
  printf '%b' "$2" >"$d/$1"
  echo "$d"
}

expect pass "a clean tree" "$(tree Sources/NopeCore/A.swift 'import SwiftUI\nimport AVFoundation\n@preconcurrency import Photos\nlet isVisionOn = false\nlet title = "Speech"\nlet s = AVSpeechSynthesizer()\n')"
expect pass "VisionKit is not Vision" "$(tree App/NopeApp/A.swift 'import VisionKit\n')"
expect pass "a commented-out import" "$(tree App/NopeApp/A.swift '// import Vision\n')"
expect pass "an import in the tests, outside app code" "$(tree Tests/NopeCoreTests/A.swift 'import Vision\n')"

for framework in CoreML Vision NaturalLanguage Speech SoundAnalysis CreateML CreateMLComponents FoundationModels; do
  expect fail "import $framework" "$(tree Sources/NopeCore/A.swift "import $framework\n")"
done
for dir in Sources/NopeUI App/NopeApp App/NopeCaptureExtension Tools/StorePage/Sources; do
  expect fail "import Vision in $dir" "$(tree "$dir/A.swift" 'import Vision\n')"
done

# Each form of the import.
for line in '@preconcurrency import Vision' '@_exported import CoreML' '@_implementationOnly import Speech' \
  '@testable @preconcurrency import Vision' '@available(iOS 26, *) import Vision' \
  'internal import FoundationModels' 'public import NaturalLanguage' 'private import SoundAnalysis' \
  'import  \tVision' '  import Vision' 'import struct Vision.VNRectangleObservation' \
  'import class CoreML.MLFeatureValue' 'import func NaturalLanguage.foo' 'import enum FoundationModels.X' \
  'import SwiftUI; import Speech' 'import Vision.VNRequest'; do
  expect fail "the import form: $line" "$(tree Sources/NopeCore/A.swift "$line\n")"
done
expect fail "an import inside #if canImport" "$(tree Sources/NopeCore/A.swift '#if canImport(Vision)\nimport Vision\n#endif\n')"
expect fail "canImport of a framework" "$(tree Sources/NopeCore/A.swift '#if canImport(FoundationModels)\nlet on = true\n#endif\n')"
expect fail "the Objective-C @import" "$(tree App/NopeApp/A.m '@import Vision;\n')"
expect fail "the Objective-C header" "$(tree App/NopeApp/A.h '#import <CoreML/CoreML.h>\n')"

# Names.
expect fail "MLModel" "$(tree Sources/NopeCore/A.swift 'let m: MLModel? = nil\n')"
expect fail "MLModelConfiguration" "$(tree Sources/NopeCore/A.swift 'let c = MLModelConfiguration()\n')"
expect fail "a Vision request" "$(tree Sources/NopeCore/A.swift 'let r = VNDetectFaceRectanglesRequest()\n')"
expect fail "the Vision request handler" "$(tree Sources/NopeCore/A.swift 'let h = VNImageRequestHandler(cgImage: i)\n')"

# Linked frameworks.
expect fail "linkedFramework in Package.swift" "$(tree Package.swift 'linkerSettings: [.linkedFramework("Vision")]\n')"
expect fail "a framework in the Xcode project" "$(tree App/Nope.xcodeproj/project.pbxproj '\t\tA1 /* CoreML.framework in Frameworks */ = {isa = PBXBuildFile; };\n')"
expect fail "-framework in OTHER_LDFLAGS, split over lines" "$(tree App/Nope.xcodeproj/project.pbxproj 'OTHER_LDFLAGS = (\n\t"-framework",\n\tVision,\n);\n')"
expect fail "-weak_framework" "$(tree App/Nope.xcodeproj/project.pbxproj 'OTHER_LDFLAGS = "-weak_framework Speech";\n')"
expect pass "another framework in the Xcode project" "$(tree App/Nope.xcodeproj/project.pbxproj '\t\tA1 /* AVFoundation.framework in Frameworks */ = {isa = PBXBuildFile; };\nOTHER_LDFLAGS = (\n\t"-framework",\n\tPhotos,\n);\n')"

# Model files, anywhere in the repository.
expect fail "a .mlmodel file" "$(tree Sources/NopeCore/Resources/Faces.mlmodel 'x')"
expect fail "a .mlpackage folder" "$(tree App/NopeApp/Faces.mlpackage/Manifest.json '{}')"
expect fail "a compiled .mlmodelc folder" "$(tree Tests/Fixtures/Faces.mlmodelc/coremldata.bin 'x')"
expect fail "a model file in any letter case" "$(tree docs/Faces.MLModel 'x')"

if [[ $failures -ne 0 ]]; then echo "$failures no-AI check test(s) failed"; exit 1; fi
echo "all no-AI check tests passed"
