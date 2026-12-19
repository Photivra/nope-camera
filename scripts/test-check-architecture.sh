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
case_tree fail "UI imports the viewfinder" Sources/NopeUI/V.swift "import NopeViewfinder"
case_tree fail "UI imports AVFoundation" Sources/NopeUI/V.swift "import AVFoundation"
case_tree fail "UI imports the signing module" Sources/NopeUI/V.swift "import NopeSigning"
case_tree pass "UI imports SwiftUI and NopeCore" Sources/NopeUI/V.swift "import SwiftUI
import NopeCore"
case_tree fail "attributed import is checked" Sources/NopeCore/A.swift "@preconcurrency import SwiftUI"
case_tree fail "symbol import is checked" Sources/NopeDevelop/A.swift "import struct SwiftUI.Color"
case_tree pass "signing imports C2PA and CryptoKit" Sources/NopeSigning/S.swift "import C2PA
import CryptoKit"
case_tree pass "signing imports the certificate packages" Sources/NopeSigning/S.swift "import X509
import SwiftASN1"
case_tree fail "signing imports UIKit" Sources/NopeSigning/S.swift "import UIKit"
case_tree pass "app target is unrestricted" Sources/NopeApp/App.swift "import SwiftUI
import AVFoundation"
case_tree fail "core reads Date()" Sources/NopeCore/A.swift "let started = Date()"
case_tree fail "core reads Date.now" Sources/NopeCore/A.swift "let started = Date.now"
case_tree fail "core passes Date.init" Sources/NopeCore/A.swift "let read: () -> Date = Date.init"
case_tree pass "core makes a fixed date" Sources/NopeCore/A.swift "let start = Date(timeIntervalSince1970: 0)"
case_tree pass "core names Date() in a comment" Sources/NopeCore/A.swift "    /// Never Date() here."
case_tree pass "the clock reads Date()" Sources/NopeCore/NopeClock.swift "let read = { Date() }"
case_tree pass "the interface reads Date.now" Sources/NopeUI/V.swift "let shown = Date.now"
case_tree fail "interface makes a Color" Sources/NopeUI/V.swift "let c = Color(white: 0.2)"
case_tree fail "interface makes an sRGB Color" Sources/NopeUI/V.swift "let c = Color(.sRGB, red: 1, green: 0, blue: 0)"
case_tree fail "interface names Color.white" Sources/NopeUI/V.swift "Text(\"a\").foregroundStyle(Color.white)"
case_tree fail "interface names a system UIColor" Sources/NopeUI/V.swift ".tint(Color(uiColor: .label))"
case_tree fail "interface writes .white" Sources/NopeUI/V.swift "Text(\"a\").foregroundStyle(.white)"
case_tree fail "interface writes .black.opacity" Sources/NopeUI/V.swift "shape.stroke(.black.opacity(0.6), lineWidth: 1)"
case_tree fail "interface writes a color in a ternary" Sources/NopeUI/V.swift "let c: Color = on ? .white : .gray"
case_tree fail "interface returns .teal" Sources/NopeUI/V.swift "static var fact: Color { .teal }"
case_tree fail "interface writes a color after a case" Sources/NopeUI/V.swift "case .solid: shape.fill(.black)"
case_tree fail "interface writes a color literal" Sources/NopeUI/V.swift "let c = #colorLiteral(red: 1, green: 0, blue: 0, alpha: 1)"
case_tree fail "interface writes a theme color by hand" Sources/NopeUI/V.swift "let c = NopeRGB(hex: 0xFF0000)"
case_tree pass "interface uses a token" Sources/NopeUI/V.swift "Text(\"a\").foregroundStyle(NopeColor.label)"
case_tree pass "interface uses Color.clear" Sources/NopeUI/V.swift "Color.clear.frame(width: 1, height: 1)"
case_tree pass "interface uses a semantic style" Sources/NopeUI/V.swift ".foregroundStyle(.primary).tint(.secondary)"
case_tree pass "interface names an enum case red" Sources/NopeUI/V.swift "        case .red: Text(\"Red\")"
case_tree pass "interface names a color in a comment" Sources/NopeUI/V.swift "    /// Drawn in .white, like Color(white: 1)."
case_tree pass "interface names a color after code" Sources/NopeUI/V.swift "let a = 1 // was .white"
case_tree pass "interface clamps a picked color" Sources/NopeUI/V.swift "let rgb = NopeRGB(clampingRed: r, green: g, blue: b)"
case_tree pass "interface draws a swatch" Sources/NopeUI/V.swift "Rectangle().fill(NopeColor.swatch(theme.background))"
case_tree pass "the tokens write colors" Sources/NopeUI/DesignTokens.swift "static var label: Color { .white }"
case_tree pass "the theme writes colors" Sources/NopeCore/NopeTheme.swift "public static let red = NopeRGB(hex: 0xA3120F)"
case_tree pass "a CameraColor is not a Color initializer" Sources/NopeUI/V.swift "CameraColor(NopeColor.fact)"
case_tree fail "interface lists colors" Sources/NopeUI/V.swift "let colors: [Color] = [.black, .clear]"
case_tree fail "interface writes a color after a case's colon" Sources/NopeUI/V.swift "        case .selected: .white"
case_tree fail "interface starts a line with a color" Sources/NopeUI/V.swift "            .white)"
case_tree fail "interface makes a qualified Color" Sources/NopeUI/V.swift "let c = SwiftUI.Color(white: 0.5)"
case_tree fail "interface makes a color with .init" Sources/NopeUI/V.swift "let c: Color = .init(white: 0.5)"
case_tree pass "interface compares a theme" Sources/NopeUI/V.swift "let isWhite = theme.identifier == .white"
case_tree pass "interface looks up a provided theme" Sources/NopeUI/V.swift "let t = NopeTheme.provided(.red)"
case_tree pass "interface draws a theme" Sources/NopeUI/V.swift "NopeThemeState.draw(.blue, isNightMode: false)"
case_tree pass "interface lists themes" Sources/NopeUI/V.swift "let order: [NopeTheme] = [.standard, .hotPink, .green]"
case_tree pass "interface annotates a theme" Sources/NopeUI/V.swift "let t: NopeTheme = .orange"
case_tree pass "interface qualifies a theme" Sources/NopeUI/V.swift "let t = NopeTheme.white"
case_tree pass "interface marks a line that is not a color" Sources/NopeUI/V.swift "let channel: Channel = .red // not-a-color"

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all architecture check tests passed"
