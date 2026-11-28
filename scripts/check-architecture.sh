#!/usr/bin/env bash
# Module import boundaries (AGENTS.md, "Architecture: interface separate from logic").
# Each module under Sources/ may import only the modules and frameworks in its allowlist.
# Optional first argument: a directory to check instead of the repository root.
set -euo pipefail

root="${1:-.}"
cd "$root"
fail=0

# Module name -> allowed imports (space separated). Swift standard modules are always allowed.
allowed_for() {
  case "$1" in
    NopeCore)    echo "Foundation" ;;
    NopeCapture) echo "NopeCore Foundation AVFoundation Photos CoreMedia CoreVideo" ;;
    NopeDevelop) echo "NopeCore Foundation CoreImage ImageIO CoreGraphics UniformTypeIdentifiers" ;;
    NopeSigning) echo "NopeCore Foundation CryptoKit Security C2PA X509 SwiftASN1" ;;
    NopeUI)      echo "NopeCore Foundation SwiftUI" ;;
    *)           echo "*" ;;
  esac
}
always="Swift Observation os"

[[ -d Sources ]] || { echo "architecture checks passed (no Sources yet)"; exit 0; }

while IFS= read -r f; do
  module=$(echo "$f" | cut -d/ -f2)
  allowed=$(allowed_for "$module")
  [[ "$allowed" == "*" ]] && continue
  while IFS= read -r imp; do
    name=$(echo "$imp" | sed -E 's/^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+(struct|class|enum|protocol|func|var|let|typealias)?[[:space:]]*([A-Za-z0-9_]+).*/\3/')
    if ! grep -qw -- "$name" <<<"$allowed $always"; then
      echo "architecture: $f imports $name, which $module may not import"; fail=1
    fi
  done < <(grep -E '^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]' "$f" || true)
done < <(find Sources -name '*.swift' -type f | sort)

# One clock source (issue #107): NopeCore reads the wall clock only through NopeClock, so a
# deadline or a duration can't be measured on a clock the person's time setting moves.
while IFS= read -r hit; do
  echo "architecture: $hit reads the wall clock directly; use NopeClock (date for dates, now for time)"; fail=1
done < <(find Sources/NopeCore -name '*.swift' -type f ! -name NopeClock.swift -print0 2>/dev/null | sort -z |
  xargs -0 grep -HnE '(^|[^A-Za-z0-9_.])Date(\(\)|\.now\b|\.init\b)' 2>/dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true)

# Color literals (issue #138): every color of the interface is a design token, so every screen
# follows the theme without being edited again. In Sources/NopeUI, only DesignTokens.swift writes a
# color; the theme's colors are in Sources/NopeCore/NopeTheme.swift. Flagged: a Color, UIColor,
# CGColor or NSColor initializer; a named system color (Color.white, UIColor.label; Color.clear,
# which draws nothing, is allowed); a named color written as `.white`, `.black`, `.teal` and so on
# after `(`, `,`, `?`, `:`, `=`, `{` or `return`; `#colorLiteral`; and a NopeRGB value written by
# hand. Comment lines, the end of a line after `//`, and the pattern of a `case` up to its colon
# (an enum case such as a sensor channel's `.red`) are not read.
named='white|black|red|gray|grey|teal|orange|yellow|green|blue|pink|purple|cyan|mint|indigo|brown'
color_pattern="(^|[^A-Za-z0-9_.])(Color|UIColor|CGColor|NSColor)[[:space:]]*\\(|(^|[^A-Za-z0-9_])(Color|UIColor)\\.[a-z]"
color_pattern+="|([(,?:={]|return)[[:space:]]*\\.($named)([^A-Za-z0-9_]|$)|#colorLiteral|NopeRGB[[:space:]]*\\((hex|red):"
while IFS= read -r f; do
  [[ "$f" == Sources/NopeUI/DesignTokens.swift ]] && continue
  while IFS= read -r hit; do
    echo "architecture: $f:${hit%%:*} writes a color; use a token of NopeColor (DesignTokens.swift)"; fail=1
  done < <(sed -E -e 's#//.*##' -e 's/^[[:space:]]*case[[:space:]][^:]*://' -e 's/Color[.]clear//g' "$f" |
    grep -nE -- "$color_pattern" || true)
done < <(find Sources/NopeUI -name '*.swift' -type f 2>/dev/null | sort)

if [[ $fail -ne 0 ]]; then exit 1; fi
echo "architecture checks passed"
