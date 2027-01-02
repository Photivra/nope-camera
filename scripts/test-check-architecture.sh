#!/usr/bin/env bash
# Tests for scripts/check-architecture.sh: each case builds a small tree and checks pass or fail.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-architecture.sh"
failures=0

case_tree() { # case_tree "want" "name" "path" "content"
  local want=$1 name=$2 path=$3 content=$4 d got
  d=$(mktemp -d); mkdir -p "$d/$(dirname "$path")"; printf '%s\n' "$content" >"$d/$path"
  if "$check" "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

case_tree pass "core imports Foundation" Sources/NopeCore/A.swift "import Foundation"
case_tree fail "core imports SwiftUI" Sources/NopeCore/A.swift "import SwiftUI"
case_tree fail "core imports AVFoundation" Sources/NopeCore/A.swift "import AVFoundation"
case_tree fail "core imports SwiftUI with an access level" Sources/NopeCore/A.swift "internal import SwiftUI"
case_tree fail "core imports SwiftUI with an attribute and an access level" Sources/NopeCore/A.swift "@preconcurrency public import SwiftUI"
case_tree fail "core imports one type of SwiftUI" Sources/NopeCore/A.swift "import struct SwiftUI.Color"
case_tree pass "core imports Foundation with an access level" Sources/NopeCore/A.swift "public import Foundation"
case_tree pass "core imports one type of Foundation" Sources/NopeCore/A.swift "import struct Foundation.Data"
case_tree fail "capture imports UIKit" Sources/NopeCapture/A.swift "import UIKit"
case_tree pass "capture imports AVFoundation" Sources/NopeCapture/A.swift "import AVFoundation"
case_tree pass "capture imports Core Location and Core Motion" Sources/NopeCapture/A.swift "import CoreLocation
import CoreMotion"
case_tree fail "capture imports WatchConnectivity" Sources/NopeCapture/A.swift "import WatchConnectivity"
case_tree pass "the viewfinder imports SwiftUI, UIKit, AVFoundation and capture" Sources/NopeViewfinder/V.swift "import SwiftUI
import UIKit
import AVFoundation
import NopeCapture
import NopeCore"
case_tree fail "the viewfinder imports the UI module" Sources/NopeViewfinder/V.swift "import NopeUI"
case_tree fail "the viewfinder imports Photos" Sources/NopeViewfinder/V.swift "import Photos"
case_tree pass "the viewfinder imports Core Image and Metal for its table mode" Sources/NopeViewfinder/V.swift "import CoreImage
import CoreImage.CIFilterBuiltins
import Metal"
case_tree fail "the viewfinder imports MetalKit" Sources/NopeViewfinder/V.swift "import MetalKit"
case_tree fail "the viewfinder imports ImageIO" Sources/NopeViewfinder/V.swift "import ImageIO"
case_tree fail "core imports Core Image for a color table" Sources/NopeCore/A.swift "import CoreImage"
case_tree pass "the watch link imports WatchConnectivity and NopeCore" Sources/NopeWatchLink/L.swift "import WatchConnectivity
import NopeCore"
case_tree fail "the watch link imports capture" Sources/NopeWatchLink/L.swift "import NopeCapture"
case_tree fail "the watch link imports SwiftUI" Sources/NopeWatchLink/L.swift "import SwiftUI"
case_tree fail "UI imports the viewfinder" App/NopeUI/V.swift "import NopeViewfinder"
case_tree fail "UI imports AVFoundation" App/NopeUI/V.swift "import AVFoundation"
case_tree fail "UI imports the signing module" App/NopeUI/V.swift "import NopeSigning"
case_tree pass "UI imports SwiftUI and NopeCore" App/NopeUI/V.swift "import SwiftUI
import NopeCore"
case_tree fail "UI imports UIKit" App/NopeUI/V.swift "import UIKit"
case_tree fail "UI in a subfolder imports UIKit" App/NopeUI/Logic/L.swift "import UIKit"
case_tree pass "the app target may import anything" App/NopeApp/A.swift "import UIKit
import NopeCapture"
case_tree fail "attributed import is checked" Sources/NopeCore/A.swift "@preconcurrency import SwiftUI"
case_tree fail "symbol import is checked" Sources/NopeDevelop/A.swift "import struct SwiftUI.Color"
case_tree pass "signing imports C2PA and CryptoKit" Sources/NopeSigning/S.swift "import C2PA
import CryptoKit"
case_tree pass "signing imports the certificate packages" Sources/NopeSigning/S.swift "import X509
import SwiftASN1"
case_tree fail "signing imports UIKit" Sources/NopeSigning/S.swift "import UIKit"
case_tree pass "app target is unrestricted" Sources/NopeApp/App.swift "import SwiftUI
import AVFoundation"
case_tree fail "an SPI import of a forbidden module is checked" Sources/NopeCore/A.swift "@_spi(Other) import SwiftUI"
case_tree pass "a package module imports the not-promised tier" Sources/NopeCapture/A.swift "@_spi(NopeInternals) import NopeCore"
case_tree pass "the app imports the package plainly" App/NopeApp/A.swift "import NopeCore
import NopeCapture"
case_tree fail "the app imports the not-promised tier" App/NopeApp/A.swift "@_spi(NopeInternals) import NopeCore"
case_tree fail "the interface imports the not-promised tier" App/NopeUI/V.swift "@_spi(NopeInternals) import NopeCore"
case_tree fail "the interface's logic imports the not-promised tier" App/NopeUI/Logic/L.swift "@_spi(NopeInternals) import NopeCore"
case_tree fail "the watch app uses a testable import" App/NopeWatch/W.swift "@testable import NopeCore"
case_tree fail "the Lock Screen camera imports the not-promised tier" App/NopeCaptureExtension/E.swift "@_spi(NopeInternals) import NopeCore"
case_tree fail "the controls import the not-promised tier" App/NopeControls/C.swift "@_spi(NopeInternals) import NopeWatchLink"
case_tree fail "shared app code uses a testable import" App/Shared/S.swift "@testable import NopeCore"
case_tree fail "an app declaration marked @_spi" App/NopeApp/A.swift "@_spi(NopeInternals) public struct Probe {}"
case_tree pass "the app names @_spi in a comment" App/NopeApp/A.swift "// The package marks its not-promised tier with @_spi(NopeInternals)."
case_tree pass "the app's unit tests import the not-promised tier" App/NopeAppUnitTests/T.swift "@_spi(NopeInternals) @testable import NopeCore"
case_tree pass "the UI tests use a testable import" App/NopeAppUITests/T.swift "@testable import NopeCore"
case_tree pass "the intents UI tests use a testable import" App/NopeAppIntentsUITests/T.swift "@testable import NopeCore"
case_tree pass "the watch UI tests import the not-promised tier" App/NopeWatchUITests/T.swift "@_spi(NopeInternals) import NopeCore"
case_tree pass "the Debug tools import the not-promised tier" App/NopeApp/DebugTools/D.swift "@_spi(NopeInternals) import NopeCore"
case_tree pass "the example app imports the package plainly" Examples/ExampleCamera/ExampleCamera/A.swift "import NopeCore
import NopeViewfinder"
case_tree fail "the example app imports the not-promised tier" Examples/ExampleCamera/ExampleCamera/A.swift "@_spi(NopeInternals) import NopeCore"
case_tree fail "the example app uses a testable import" Examples/ExampleCamera/ExampleCamera/A.swift "@testable import NopeCore"
case_tree pass "the example's tests import its own app module as testable" Examples/ExampleCamera/ExampleCameraTests/T.swift "@testable import ExampleCamera"
case_tree fail "the example's tests import a package module as testable" Examples/ExampleCamera/ExampleCameraTests/T.swift "@testable import NopeCore"
case_tree fail "the example's tests import the not-promised tier" Examples/ExampleCamera/ExampleCameraTests/T.swift "@_spi(NopeInternals) import NopeCore"
case_tree pass "the example names @_spi in a comment" Examples/ExampleCamera/ExampleCamera/A.swift "// Never @_spi(NopeInternals)."
case_tree fail "core reads Date()" Sources/NopeCore/A.swift "let started = Date()"
case_tree fail "core reads Date.now" Sources/NopeCore/A.swift "let started = Date.now"
case_tree fail "core passes Date.init" Sources/NopeCore/A.swift "let read: () -> Date = Date.init"
case_tree pass "core makes a fixed date" Sources/NopeCore/A.swift "let start = Date(timeIntervalSince1970: 0)"
case_tree pass "core names Date() in a comment" Sources/NopeCore/A.swift "    /// Never Date() here."
case_tree pass "the clock reads Date()" Sources/NopeCore/NopeClock.swift "let read = { Date() }"
case_tree pass "the interface reads Date.now" App/NopeUI/V.swift "let shown = Date.now"
case_tree fail "interface makes a Color" App/NopeUI/V.swift "let c = Color(white: 0.2)"
case_tree fail "interface makes an sRGB Color" App/NopeUI/V.swift "let c = Color(.sRGB, red: 1, green: 0, blue: 0)"
case_tree fail "interface names Color.white" App/NopeUI/V.swift "Text(\"a\").foregroundStyle(Color.white)"
case_tree fail "interface names a system UIColor" App/NopeUI/V.swift ".tint(Color(uiColor: .label))"
case_tree fail "interface writes .white" App/NopeUI/V.swift "Text(\"a\").foregroundStyle(.white)"
case_tree fail "interface writes .black.opacity" App/NopeUI/V.swift "shape.stroke(.black.opacity(0.6), lineWidth: 1)"
case_tree fail "interface writes a color in a ternary" App/NopeUI/V.swift "let c: Color = on ? .white : .gray"
case_tree fail "interface returns .teal" App/NopeUI/V.swift "static var fact: Color { .teal }"
case_tree fail "interface writes a color after a case" App/NopeUI/V.swift "case .solid: shape.fill(.black)"
case_tree fail "interface writes a color literal" App/NopeUI/V.swift "let c = #colorLiteral(red: 1, green: 0, blue: 0, alpha: 1)"
case_tree fail "interface writes a theme color by hand" App/NopeUI/V.swift "let c = NopeRGB(hex: 0xFF0000)"
case_tree pass "interface uses a token" App/NopeUI/V.swift "Text(\"a\").foregroundStyle(NopeColor.label)"
case_tree pass "interface uses Color.clear" App/NopeUI/V.swift "Color.clear.frame(width: 1, height: 1)"
case_tree pass "interface uses a semantic style" App/NopeUI/V.swift ".foregroundStyle(.primary).tint(.secondary)"
case_tree pass "interface names an enum case red" App/NopeUI/V.swift "        case .red: Text(\"Red\")"
case_tree pass "interface names a color in a comment" App/NopeUI/V.swift "    /// Drawn in .white, like Color(white: 1)."
case_tree pass "interface names a color after code" App/NopeUI/V.swift "let a = 1 // was .white"
case_tree pass "interface clamps a picked color" App/NopeUI/V.swift "let rgb = NopeRGB(clampingRed: r, green: g, blue: b)"
case_tree pass "interface draws a swatch" App/NopeUI/V.swift "Rectangle().fill(NopeColor.swatch(theme.background))"
case_tree pass "the tokens write colors" App/NopeUI/DesignTokens.swift "static var label: Color { .white }"
case_tree pass "the themes write colors" App/NopeUI/Logic/NopeTheme.swift "public static let red = NopeRGB(hex: 0xA3120F)"
case_tree pass "the skins' metals write colors" App/NopeUI/Configs/SkinConfig.swift "let steel = NopeRGB(hex: 0xD6D9DD)"
case_tree fail "another configuration file writes a color" App/NopeUI/Configs/CaptureConfig.swift "let steel = NopeRGB(hex: 0xD6D9DD)"
case_tree fail "another logic file writes a color" App/NopeUI/Logic/HelpScreen.swift "let c = NopeRGB(hex: 0xA3120F)"
case_tree pass "a CameraColor is not a Color initializer" App/NopeUI/V.swift "CameraColor(NopeColor.fact)"
case_tree fail "interface lists colors" App/NopeUI/V.swift "let colors: [Color] = [.black, .clear]"
case_tree fail "interface writes a color after a case's colon" App/NopeUI/V.swift "        case .selected: .white"
case_tree fail "interface starts a line with a color" App/NopeUI/V.swift "            .white)"
case_tree fail "interface makes a qualified Color" App/NopeUI/V.swift "let c = SwiftUI.Color(white: 0.5)"
case_tree fail "interface makes a color with .init" App/NopeUI/V.swift "let c: Color = .init(white: 0.5)"
case_tree pass "interface compares a theme" App/NopeUI/V.swift "let isWhite = theme.identifier == .white"
case_tree pass "interface looks up a provided theme" App/NopeUI/V.swift "let t = NopeTheme.provided(.red)"
case_tree pass "interface draws a theme" App/NopeUI/V.swift "NopeThemeState.draw(.blue, isNightMode: false)"
case_tree pass "interface lists themes" App/NopeUI/V.swift "let order: [NopeTheme] = [.standard, .hotPink, .green]"
case_tree pass "interface annotates a theme" App/NopeUI/V.swift "let t: NopeTheme = .orange"
case_tree pass "interface qualifies a theme" App/NopeUI/V.swift "let t = NopeTheme.white"
case_tree pass "interface marks a line that is not a color" App/NopeUI/V.swift "let channel: Channel = .red // not-a-color"

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all architecture check tests passed"
