#!/usr/bin/env bash
# Tests for scripts/check-no-ai.sh (issue #216): each case builds a small tree and checks pass or
# fail: a passing tree, and a failing tree for each framework, each form of the import, MLModel, a
# Vision request, a linked framework and a model file. Most cases run with no --scope, so both
# scopes run; the cases at the end give each scope, the package's and Photivra Nope Camera's, a
# passing and a failing tree (decision 211, question 5).
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-no-ai.sh"
failures=0

expect() { # expect pass|fail "name" dir [check options...]
  local want=$1 name=$2 dir=$3 got
  shift 3
  if "$check" "$@" "$dir" >"$dir.out" 2>&1; then got=pass; else got=fail; fi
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
for dir in App/NopeUI App/NopeApp App/NopeCaptureExtension Tools/StorePage/Sources; do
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
expect fail "the name on the line after import" "$(tree Sources/NopeCore/A.swift 'import\n  Vision\n')"
expect fail "an import after a block comment" "$(tree Sources/NopeCore/A.swift '/* x */ import CoreML\n')"
expect fail "a name in backticks" "$(tree Sources/NopeCore/A.swift 'import `Vision`\n')"
expect fail "an import in the vendored wrapper" "$(tree Vendor/c2pa-swift/Sources/C2PA/A.swift 'import Vision\n')"
expect fail "an import in a versioned package manifest" "$(tree Package@swift-6.2.swift 'import CoreML\n')"
expect fail "an import inside #if canImport" "$(tree Sources/NopeCore/A.swift '#if canImport(Vision)\nimport Vision\n#endif\n')"
expect fail "canImport of a framework" "$(tree Sources/NopeCore/A.swift '#if canImport(FoundationModels)\nlet on = true\n#endif\n')"
expect fail "the Objective-C @import" "$(tree App/NopeApp/A.m '@import Vision;\n')"
expect fail "the Objective-C header" "$(tree App/NopeApp/A.h '#import <CoreML/CoreML.h>\n')"
expect fail "the Objective-C header in quotes" "$(tree App/NopeApp/A.h '#include "Vision/Vision.h"\n')"
expect fail "a framework path in a string, as for dlopen" "$(tree Sources/NopeCore/A.swift 'let h = dlopen("/System/Library/Frameworks/Vision.framework/Vision", RTLD_NOW)\n')"
expect fail "a Vision request named in a string" "$(tree Sources/NopeCore/A.swift 'let c: AnyClass? = NSClassFromString("VNDetectFaceRectanglesRequest")\n')"

# Names.
expect fail "MLModel" "$(tree Sources/NopeCore/A.swift 'let m: MLModel? = nil\n')"
expect fail "MLModelConfiguration" "$(tree Sources/NopeCore/A.swift 'let c = MLModelConfiguration()\n')"
expect fail "a Vision request" "$(tree Sources/NopeCore/A.swift 'let r = VNDetectFaceRectanglesRequest()\n')"
expect fail "the Vision request handler" "$(tree Sources/NopeCore/A.swift 'let h = VNImageRequestHandler(cgImage: i)\n')"
expect fail "a Natural Language class" "$(tree Sources/NopeCore/A.swift 'let c: AnyClass? = NSClassFromString("NLTagger")\n')"
expect fail "a Speech class" "$(tree Sources/NopeCore/A.swift 'let c: AnyClass? = NSClassFromString("SFSpeechRecognizer")\n')"
expect fail "a Sound Analysis class" "$(tree Sources/NopeCore/A.swift 'let c: AnyClass? = NSClassFromString("SNAudioStreamAnalyzer")\n')"
expect fail "a Sound Analysis request" "$(tree Sources/NopeCore/A.swift 'let c: AnyClass? = NSClassFromString("SNClassifySoundRequest")\n')"
expect pass "names that only start alike" "$(tree Sources/NopeCore/A.swift 'let a = NLevels, b = SFSymbol, c = SNRatio, d = VNDocumentCameraViewController.self\n')"

# Linked frameworks.
expect fail "linkedFramework in Package.swift" "$(tree Package.swift 'linkerSettings: [.linkedFramework("Vision")]\n')"
expect fail "a framework in the Xcode project" "$(tree App/Nope.xcodeproj/project.pbxproj '\t\tA1 /* CoreML.framework in Frameworks */ = {isa = PBXBuildFile; };\n')"
expect fail "-framework in OTHER_LDFLAGS, split over lines" "$(tree App/Nope.xcodeproj/project.pbxproj 'OTHER_LDFLAGS = (\n\t"-framework",\n\tVision,\n);\n')"
expect fail "-weak_framework" "$(tree App/Nope.xcodeproj/project.pbxproj 'OTHER_LDFLAGS = "-weak_framework Speech";\n')"
expect fail "-needed_framework" "$(tree App/Nope.xcodeproj/project.pbxproj 'OTHER_LDFLAGS = "-needed_framework CoreML";\n')"
expect fail "a linker flag in a build settings file" "$(tree Config/Base.xcconfig 'OTHER_LDFLAGS = $(inherited) -framework Vision\n')"
expect fail "link framework in a module map" "$(tree Vendor/X/module.modulemap 'module X {\n  link framework "CoreML"\n}\n')"
expect pass "another framework in the Xcode project" "$(tree App/Nope.xcodeproj/project.pbxproj '\t\tA1 /* AVFoundation.framework in Frameworks */ = {isa = PBXBuildFile; };\nOTHER_LDFLAGS = (\n\t"-framework",\n\tPhotos,\n);\n')"

# Model files, anywhere in the repository.
expect fail "a .mlmodel file" "$(tree Sources/NopeCore/Resources/Faces.mlmodel 'x')"
expect fail "a .mlpackage folder" "$(tree App/NopeApp/Faces.mlpackage/Manifest.json '{}')"
expect fail "a compiled .mlmodelc folder" "$(tree Tests/Fixtures/Faces.mlmodelc/coremldata.bin 'x')"
expect fail "a model file with a name outside ASCII" "$(tree 'Sources/NopeCore/Resources/Fäces.mlmodel' 'x')"
expect fail "an import in a folder with a name outside ASCII" "$(tree 'Sources/Nöpe/A.swift' 'import Vision\n')"
expect fail "a model file in any letter case" "$(tree docs/Faces.MLModel 'x')"

# The two scopes. The package's scope reads Sources/, Vendor/ and the package manifests; the app's
# reads App/, Config/, Tools/ and the Xcode project. Each passes a clean tree, fails its own
# import, and does not read the other's files.
expect pass "package scope: a clean package" "$(tree Sources/NopeCore/A.swift 'import Foundation\n')" --scope package
expect fail "package scope: an import in Sources/" "$(tree Sources/NopeCore/A.swift 'import Vision\n')" --scope package
expect fail "package scope: an import in Vendor/" "$(tree Vendor/c2pa-swift/Sources/C2PA/A.swift 'import CoreML\n')" --scope package
expect fail "package scope: linkedFramework in Package.swift" "$(tree Package.swift 'linkerSettings: [.linkedFramework("Vision")]\n')" --scope package
expect fail "package scope: a model file in Sources/" "$(tree Sources/NopeCore/Resources/Faces.mlmodel 'x')" --scope package
expect pass "package scope: does not read App/" "$(tree App/NopeUI/A.swift 'import Vision\n')" --scope package
expect pass "app scope: a clean app" "$(tree App/NopeUI/A.swift 'import SwiftUI\n')" --scope app
expect fail "app scope: an import in App/" "$(tree App/NopeUI/A.swift 'import Vision\n')" --scope app
expect fail "app scope: a linker flag in Config/" "$(tree Config/Base.xcconfig 'OTHER_LDFLAGS = -framework CoreML\n')" --scope app
expect fail "app scope: a model file outside the package" "$(tree docs/Faces.mlmodel 'x')" --scope app
expect pass "app scope: does not read Sources/" "$(tree Sources/NopeCore/A.swift 'import Vision\n')" --scope app
expect pass "app scope: a clean example app" "$(tree Examples/ExampleCamera/ExampleCamera/A.swift 'import SwiftUI\nimport NopeCore\n')" --scope app
expect fail "app scope: an import in an example app" "$(tree Examples/ExampleCamera/ExampleCamera/A.swift 'import Vision\n')" --scope app
expect fail "no scope: fails when only the package fails" "$(tree Sources/NopeCore/A.swift 'import Vision\n')"
expect fail "no scope: fails when only the app fails" "$(tree App/NopeUI/A.swift 'import Vision\n')"
expect pass "--scope=app is read like --scope app" "$(tree Sources/NopeCore/A.swift 'import Vision\n')" --scope=app
expect fail "an unknown scope" "$(tree App/NopeUI/A.swift 'import SwiftUI\n')" --scope everything
expect fail "--scope with no value" "$(tree App/NopeUI/A.swift 'import SwiftUI\n')" --scope=

if [[ $failures -ne 0 ]]; then echo "$failures no-AI check test(s) failed"; exit 1; fi
echo "all no-AI check tests passed"
