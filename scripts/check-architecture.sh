#!/usr/bin/env bash
# Module import boundaries (AGENTS.md, "Architecture: interface separate from logic").
# Each module under Sources/ may import only the modules and frameworks in its allowlist. The
# app's interface, App/NopeUI (a framework target of the app's project, not part of the package;
# decision 209), is checked the same way as the module NopeUI. An attribute on an import, such as
# `@_spi(NopeInternals)`, or an access level, such as `internal import`, doesn't hide the module from
# this check. Every non-test target of App/
# uses only the package's stable tier (decision 196).
# Optional first argument: a directory to check instead of the repository root.
set -euo pipefail

root="${1:-.}"
cd "$root"
fail=0

# Module name -> allowed imports (space separated). Swift standard modules are always allowed.
allowed_for() {
  case "$1" in
    NopeCore)    echo "Foundation" ;;
    NopeCapture) echo "NopeCore NopeExceptionCatcher Foundation AVFoundation Photos CoreMedia CoreVideo CoreLocation CoreMotion" ;;
    NopeDevelop) echo "NopeCore Foundation CoreImage ImageIO CoreGraphics UniformTypeIdentifiers" ;;
    NopeSigning) echo "NopeCore Foundation CryptoKit Security C2PA X509 SwiftASN1" ;;
    NopeUI)      echo "NopeCore Foundation SwiftUI UniformTypeIdentifiers" ;;
    NopeViewfinder) echo "NopeCore NopeCapture Foundation SwiftUI UIKit AVFoundation CoreImage Metal" ;;
    NopeWatchLink)  echo "NopeCore Foundation WatchConnectivity" ;;
    *)           echo "*" ;;
  esac
}
always="Swift Observation os"

[[ -d Sources || -d App || -d Examples ]] || { echo "architecture checks passed (no Sources, App or Examples yet)"; exit 0; }

while IFS= read -r f; do
  if [[ "$f" == App/NopeUI/* ]]; then module=NopeUI; else module=$(echo "$f" | cut -d/ -f2); fi
  allowed=$(allowed_for "$module")
  [[ "$allowed" == "*" ]] && continue
  while IFS= read -r imp; do
    name=$(echo "$imp" | sed -E 's/^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+((struct|class|enum|protocol|func|var|let|typealias)[[:space:]]+)?([A-Za-z0-9_]+).*/\7/')
    if ! grep -qw -- "$name" <<<"$allowed $always"; then
      echo "architecture: $f imports $name, which $module may not import"; fail=1
    fi
  done < <(grep -E '^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]' "$f" || true)
done < <(find Sources App/NopeUI -name '*.swift' -type f 2>/dev/null | sort)

# The app uses only the package's stable tier (decision 196, as changed by decision 209). Every
# non-test target of App/ (the app, the Lock Screen camera, the controls, the watch app and the
# NopeUI framework) imports the package's modules with a plain import: a line with `@_spi(` or
# `@testable import` fails, so the not-promised tier (`@_spi(NopeInternals)`, docs/PACKAGE.md)
# and internal declarations stay out of reach. Allowed only in the test bundles and in
# App/NopeApp/DebugTools/, which is compiled only in Debug builds and drives the simulated
# backend. Comment lines are not read.
app_exempt='^App/(NopeAppUnitTests|NopeAppUITests|NopeAppIntentsUITests|NopeWatchUITests|NopeApp/DebugTools)/'
while IFS= read -r f; do
  [[ "$f" =~ $app_exempt ]] && continue
  while IFS= read -r hit; do
    echo "architecture: $f:${hit%%:*} reaches past the package's stable tier (@_spi or @testable import); App/ uses only the stable tier (docs/PACKAGE.md)"
    fail=1
  done < <(sed -E 's#//.*##' "$f" | grep -nE '@_spi[[:space:]]*\(|@testable[[:space:]]+import' || true)
done < <(find App -name '*.swift' -type f 2>/dev/null | sort)

# The example apps (Examples/; issue #206, part 5) are the measure of the stable tier: they use the
# package as an outside project would, so no file of theirs, tests included, reaches the
# not-promised tier (`@_spi(`) or the package's internal declarations (`@testable import` of a
# Nope module). A test target (a folder whose name ends in Tests) may use `@testable import` of
# the example's own app module. Comment lines are not read.
while IFS= read -r f; do
  while IFS= read -r hit; do
    line=${hit%%:*}; text=${hit#*:}
    if [[ "$text" =~ @_spi[[:space:]]*\( ]] || [[ "$text" =~ @testable[[:space:]]+import[[:space:]]+Nope ]] ||
       ! [[ "$f" =~ ^Examples/([^/]+/)*[A-Za-z0-9_]*Tests/ ]]; then
      echo "architecture: $f:$line reaches past the package's stable tier (@_spi or @testable import); an example uses only the stable tier (docs/PACKAGE.md)"
      fail=1
    fi
  done < <(sed -E 's#//.*##' "$f" | grep -nE '@_spi[[:space:]]*\(|@testable[[:space:]]+import' || true)
done < <(find Examples -name '*.swift' -type f 2>/dev/null | sort)

# One clock source (issue #107): NopeCore reads the wall clock only through NopeClock, so a
# deadline or a duration can't be measured on a clock the person's time setting moves.
while IFS= read -r hit; do
  echo "architecture: $hit reads the wall clock directly; use NopeClock (date for dates, now for time)"; fail=1
done < <(find Sources/NopeCore -name '*.swift' -type f ! -name NopeClock.swift -print0 2>/dev/null | sort -z |
  xargs -0 grep -HnE '(^|[^A-Za-z0-9_.])Date(\(\)|\.now\b|\.init\b)' 2>/dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true)

# Color literals (issue #138): every color of the interface is a design token, so every screen
# follows the theme without being edited again. In App/NopeUI, only DesignTokens.swift, the
# themes, Logic/NopeTheme.swift (moved from NopeCore by decision 209), and the skins' metals,
# Configs/SkinConfig.swift (issue #449), write a color. Flagged: a Color, UIColor,
# CGColor or NSColor initializer, also qualified (SwiftUI.Color(...)); `.init(white:)` and the other
# color initializers written as `.init`; a named system color (Color.white, UIColor.label;
# Color.clear, which draws nothing, is allowed); a named color written as `.white`, `.black`,
# `.teal` and so on at the start of a line or after `(`, `[`, `,`, `?`, `:`, `=`, `{` or `return`;
# `#colorLiteral`; and a NopeRGB value written by hand.
#
# Not read: comment lines and the end of a line after `//`; a line marked `// not-a-color`; the
# pattern of a `case` up to its colon (an enum case such as a sensor channel's `.red`; what follows
# the colon is read); a comparison (`== .white`, `!= .red`); and the theme identifiers that share a
# color's name (`.red`, `.white`) where they are plainly themes: inside a call of a NopeTheme type
# (`NopeTheme.provided(.red)`, `NopeThemeState.draw(.blue, ...)`), after a `: NopeTheme` annotation
# (`let t: NopeTheme = .orange`), and in a list that also names a theme no color shares a name with
# (`[.standard, .hotPink, .green]`). Anywhere else, qualify the identifier (NopeTheme.white,
# NopeTheme.Identifier.red).
named='white|black|red|gray|grey|teal|orange|yellow|green|blue|pink|purple|cyan|mint|indigo|brown'
color_pattern="(^|[^A-Za-z0-9_])(Color|UIColor|CGColor|NSColor)[[:space:]]*\\(|(^|[^A-Za-z0-9_])(Color|UIColor)\\.[a-z]"
color_pattern+="|[.]init[[:space:]]*\\([[:space:]]*(white|red|hue|uiColor|cgColor|nsColor|[.]sRGB|[.]displayP3|[.]linearSRGB)"
color_pattern+="|(^|[[(,?:={]|return)[[:space:]]*\\.($named)([^A-Za-z0-9_]|$)|#colorLiteral|NopeRGB[[:space:]]*\\((hex|red):"
theme_only='standard|hotPink|purpleAndYellow|custom'
while IFS= read -r f; do
  case "$f" in App/NopeUI/DesignTokens.swift | App/NopeUI/Logic/NopeTheme.swift | App/NopeUI/Configs/SkinConfig.swift) continue ;; esac
  while IFS= read -r hit; do
    echo "architecture: $f:${hit%%:*} writes a color; use a token of NopeColor (DesignTokens.swift). A theme's identifier passes when qualified (NopeTheme.white, NopeTheme.Identifier.red); a line that is not a color can be marked // not-a-color"
    fail=1
  done < <(sed -E \
      -e 's#.*//[[:space:]]*not-a-color.*##' \
      -e 's#//.*##' \
      -e 's/^[[:space:]]*case[[:space:]][^:]*:/:/' \
      -e 's/Color[.]clear//g' \
      -e 's/[=!]=[[:space:]]*[.][A-Za-z_]+//g' \
      -e 's/NopeTheme[A-Za-z.]*[[:space:]]*\([^)]*\)//g' \
      -e 's/:[[:space:]]*NopeTheme([.]Identifier)?[?]?[[:space:]]*=[[:space:]]*[.][A-Za-z_]+//g' \
      -e "s/\\[[^]]*[.]($theme_only)([^A-Za-z0-9_][^]]*)?\\]//g" \
      "$f" | grep -nE -- "$color_pattern" || true)
done < <(find App/NopeUI -name '*.swift' -type f 2>/dev/null | sort)

if [[ $fail -ne 0 ]]; then exit 1; fi
echo "architecture checks passed"
