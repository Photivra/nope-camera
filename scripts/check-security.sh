#!/usr/bin/env bash
# Fast security checks for every pull request (seconds, no build).
# - Banned code: networking, web views, analytics or ads SDKs, unguarded logging,
#   unsafe memory APIs and loads from a URL outside allowlisted files, background modes.
# - Dependency, entitlement and privacy manifest allowlists.
# - Assistant entry points (issue #82): listed, gated, no indexing, links or schemas.
# - Debug tools: every Swift file in a DebugTools folder is one #if DEBUG block, and every
#   "-Nope…" launch argument is at least 16 bytes.
# - Leave less behind (issue #135): intent parameter types, user activities and search, scene
#   state, the pasteboard and drag sources, log values, crash messages, on-screen error text,
#   and mailto: links.
#
# Two scopes (decision 211, question 5; AGENTS.md, "Security checks"). Every file the checks read
# belongs to one scope, and together the two scopes read every file they read before the split:
#   --scope package  Sources/, Vendor/, the package manifests and the root Package.resolved:
#                    the package's guarantees for every app built on it. Rules 1 (no network, no
#                    analytics or advertising SDKs, no print), 2 (the unsafe list), 3 (the
#                    dependency list) and 13 (private logs) are those guarantees. The other rules
#                    are Photivra Nope Camera's own; this scope still runs them over the package's
#                    code, as before the split.
#   --scope app      everything else: App/, Config/, Tools/, the Xcode project and its
#                    Package.resolved, and the example apps under Examples/ with their projects,
#                    which hold the same rules: Photivra Nope Camera's own rules, with the package's
#                    guarantees held over the app's code too. The entries of
#                    security/allowed-networking.txt (files under Tools/) are checked here.
# With no --scope, both run, one labeled pass after the other, and the check fails if either does.
# Usage, from the repository root: scripts/check-security.sh [--scope package|app] [directory]
# The optional directory is checked instead of the current one.
set -euo pipefail

scope=""
if [[ "${1:-}" == "--scope" ]]; then
  [[ $# -ge 2 ]] || { echo "security: --scope needs a value: package or app" >&2; exit 2; }
  scope=$2; shift 2
elif [[ "${1:-}" == --scope=* ]]; then
  scope="${1#--scope=}"; shift
  [[ -n "$scope" ]] || { echo "security: --scope needs a value: package or app" >&2; exit 2; }
fi
case "$scope" in
  "")
    status=0
    "$BASH" "$0" --scope package "$@" || status=1
    "$BASH" "$0" --scope app "$@" || status=1
    exit "$status" ;;
  package) label="security [package: Sources/, Vendor/, Package.swift]" ;;
  app) label="security [app: App/, Examples/, Config/, Tools/, the Xcode projects]" ;;
  *) echo "security: unknown scope '$scope'; use --scope package or --scope app" >&2; exit 2 ;;
esac

root="${1:-.}"
cd "$root"
fail=0
report() { echo "$label: $1"; fail=1; }

# The package's paths, relative to the root: what --scope package reads.
package_paths='^(Sources/|Vendor/|Package(@swift-[0-9.]+)?\.(swift|resolved)$)'

# Keeps the paths on stdin (relative to the root, with or without a leading ./) that belong to
# this run's scope.
scoped() {
  if [[ "$scope" == package ]]; then
    sed 's|^\./||' | grep -E "$package_paths" || true
  else
    sed 's|^\./||' | grep -vE "$package_paths" || true
  fi
}

# The folders no app is built from: the package's tests, documents, scripts, this policy folder,
# and the test bundles of the app, the example apps, the host tools and Android. Each is named by its
# place in the repository, so a folder of the same name inside the app's or the package's code is
# still read.
not_shipped='^((Tests|docs|scripts|security|\.github)/|App/[A-Za-z]+Tests/|Examples/[^/]+/[A-Za-z]+Tests/|Tools/[^/]+/Tests/|android/([^/]+/)*src/(test|androidTest)/)'

# Source and config files, excluding the folders above, in both scopes.
all_files() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then git ls-files; else find . -type f | sed 's|^\./||'; fi |
    grep -E '\.(swift|kt|kts|java|m|mm|h|c|xml|gradle|plist|entitlements|xcprivacy)$' |
    grep -vE "$not_shipped" || true
}

# The files of all_files() in this run's scope.
files() { all_files | scoped; }

# The files of this run's scope with a line that matches an extended regex, found with one grep over
# all of them, so a rule reads only those.
files_with() { # files_with <regex>
  files | while IFS= read -r f; do if [[ -f "$f" ]]; then printf '%s\0' "$f"; fi; done |
    xargs -0 grep -lE -- "$1" /dev/null 2>/dev/null || true
}

# 1. Banned code. The Adjust and Segment SDK names are matched as whole words, so camera APIs
#    such as isAdjustingExposure and semantic segmentation mattes aren't flagged.
#    StoreKit and the system review prompt are banned too: the app never asks for a rating; its
#    only App Store link is About's Rate or Review (docs/store/STORE-PAGE-PLAN.md, section 12).
#    Any import form (extra spaces, `import struct StoreKit.X`, `@preconcurrency`), the
#    Objective-C header, `canImport(StoreKit)` and `RequestReviewAction` count.
banned='URLSession|NSURLConnection|URLRequest|NSURLDownload|AsyncImage|\.resourceBytes\b|\bNW[A-Z]|\bnw_[a-z]|import[[:space:]]+([a-z]+[[:space:]]+)?(Network|WebKit|MultipeerConnectivity|CloudKit|GameKit|GroupActivities)\b|\bNetService|\bCKContainer\b|\bMC(Session|PeerID|NearbyService)|CFNetwork|CFSocket|CFHost|CFStream|SocketPort|(^|[^A-Za-z0-9_.])(socket|getaddrinfo|gethostbyname)\(|ASWebAuthenticationSession|WKWebView|SFSafariViewController|android\.permission\.INTERNET|java\.net\.|HttpURLConnection|okhttp|retrofit|android\.webkit|Firebase|Crashlytics|Sentry|Amplitude|Mixpanel|\bSegment\b|AppsFlyer|\b(Adjust|AdjustSdk|ADJConfig)\b|GoogleMobileAds|FBSDK|FacebookCore|TelemetryDeck|import[[:space:]]+([a-z]+[[:space:]]+)?StoreKit\b|<StoreKit/|canImport\(StoreKit\)|RequestReviewAction|requestReview|SKStoreReviewController|\bprint\(|\bNSLog\(|\bdebugPrint\('
#    A file listed in security/allowed-networking.txt (tools outside the app) may use URLSession
#    and its URLRequest; every other banned API still applies to it.
#    Each entry must name an existing file under Tools/ (never the app, its extensions or the
#    watch app); any other entry fails the check.
allowed_networking=$(grep -vE '^\s*(#|$)' security/allowed-networking.txt 2>/dev/null || true)
[[ "$scope" == app ]] || allowed_networking=""
while IFS= read -r entry; do
  [[ -n "$entry" ]] || continue
  if ! [[ "$entry" =~ ^Tools/([A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]+$ ]] || [[ "/$entry/" == */../* || "/$entry/" == */./* ]]; then
    report "security/allowed-networking.txt: '$entry' is not a file under Tools/"
  elif [[ ! -f "$entry" ]]; then
    report "security/allowed-networking.txt: '$entry' names a file that doesn't exist"
  fi
done <<<"$allowed_networking"
while IFS= read -r f; do
  [[ -f "$f" ]] || continue
  if hits=$(grep -nE "$banned" "$f"); then
    if grep -qxF "$f" <<<"$allowed_networking"; then
      hits=$(grep -nE "$banned" "$f" | while IFS= read -r h; do
        rest=$(sed -E 's/URLSession|URLRequest//g' <<<"${h#*:}")
        grep -qE "$banned" <<<"$rest" && echo "$h"
      done || true)
    fi
    [[ -z "$hits" ]] && continue
    while IFS= read -r h; do report "banned API in $f:$h"; done <<<"$hits"
  fi
done < <(files_with "$banned")

#    A read from a URL (`Data(contentsOf:)` and the initializers like it, an image source, a media
#    asset) opens a file or a network address, whichever the URL holds, and the call doesn't say
#    which. So it is allowed only in the files security/allowed-url-loads.txt lists, each with why
#    its URLs are files. The writing and collection methods that take `contentsOf:` aren't reads.
allowed_loads=$(grep -vE '^\s*(#|$)' security/allowed-url-loads.txt 2>/dev/null || true)
url_load='\bcontentsOf:|CGImageSourceCreateWithURL|CGDataProvider\((url:|withURL)|XMLParser\(contentsOf|\bAV(URL)?Asset\(url:|\bAVPlayer(Item)?\(url:'
while IFS= read -r f; do
  [[ "$f" == *.swift && -f "$f" ]] || continue
  grep -qxF "$f" <<<"$allowed_loads" && continue
  if hits=$(sed -E -e 's|^[[:space:]]*//.*||' -e 's/\.(append|insert|write|replaceSubrange)\([[:space:]]*contentsOf://g' "$f" | grep -nE "$url_load"); then
    while IFS= read -r h; do report "a load from a URL in $f:$h (not in security/allowed-url-loads.txt)"; done <<<"$hits"
  fi
done < <(files_with "$url_load")

# 2. Unsafe memory APIs only in allowlisted files: the pointer types, and the calls that read, write
#    or rebind memory through a pointer whose type the line doesn't name.
allowed_unsafe=$(grep -vE '^\s*(#|$)' security/allowed-unsafe.txt 2>/dev/null || true)
unsafe_api='\bUnsafe(Mutable)?(Raw)?(Buffer)?Pointer\b|\bOpaquePointer\b|\bUnmanaged\b|unsafeBitCast|unsafeDowncast|unsafelyUnwrapped|\bwithUnsafe[A-Z]|\.load\((fromByteOffset|as):|\.loadUnaligned\(|\.storeBytes\(|\.assumingMemoryBound\(|\.bindMemory\(|\.withMemoryRebound\(|CVPixelBufferGetBaseAddress|CMBlockBufferGetDataPointer'
while IFS= read -r f; do
  [[ "$f" == *.swift && -f "$f" ]] || continue
  if grep -qE "$unsafe_api" "$f" && ! grep -qxF "$f" <<<"$allowed_unsafe"; then
    report "Unsafe pointer API in $f (not in security/allowed-unsafe.txt)"
  fi
done < <(files_with "$unsafe_api")

# 3. Dependencies: Swift Package.resolved identities must be allowlisted.
allowed_deps=$(grep -vE '^\s*(#|$)' security/allowed-dependencies.txt 2>/dev/null || true)
while IFS= read -r resolved; do
  while IFS= read -r id; do
    [[ -z "$id" ]] && continue
    grep -qxF "$id" <<<"$allowed_deps" || report "dependency '$id' in $resolved is not in security/allowed-dependencies.txt"
  done < <(grep -oE '"identity"[[:space:]]*:[[:space:]]*"[^"]+"' "$resolved" | sed -E 's/.*"([^"]+)"$/\1/')
done < <(find . -name Package.resolved -not -path './.build/*' 2>/dev/null | scoped)
#    The declarations too: a package manifest or an Xcode project can name a package before any
#    Package.resolved pins it. A package named by its address or registry id must be on the list; a
#    binary library is downloaded only from this repository's own releases, with its checksum.
manifests_and_projects=$({ git ls-files 2>/dev/null || find . -type f | sed 's|^\./||'; } |
  grep -E '(^|/)(Package(@swift-[0-9.]+)?\.swift|project\.pbxproj)$' | scoped || true)
while IFS=$'\t' read -r kind f value; do
  case "$kind" in
    package) grep -qxF "$value" <<<"$allowed_deps" || report "dependency '$value' declared in $f is not in security/allowed-dependencies.txt" ;;
    problem) report "$f $value" ;;
  esac
done < <([[ -z "$manifests_and_projects" ]] || tr '\n' '\0' <<<"$manifests_and_projects" | python3 -I -c '
import os, re, sys
releases = "https://github.com/Photivra/nope-camera/releases/download/"
def identity(address):
    return re.sub(r"\.git$", "", address.rstrip("/").rsplit("/", 1)[-1]).lower()
for path in sys.stdin.buffer.read().decode("utf-8", "surrogateescape").split("\0"):
    if not os.path.isfile(path):
        continue
    with open(path, encoding="utf-8", errors="replace") as handle:
        text = re.sub(r"^[ \t]*//.*$", "", handle.read(), flags=re.M)
    if path.endswith(".pbxproj"):
        for address in re.findall(r"repositoryURL\s*=\s*\"?([^\";]+)", text):
            print("package", path, identity(address), sep="\t")
        continue
    for label, value in re.findall(r"\.package\(\s*(?:name:\s*\"[^\"]*\"\s*,\s*)?(url|id):\s*(\"[^\"\\]*\")?", text):
        if value:
            print("package", path, identity(value[1:-1]), sep="\t")
        else:
            print("problem", path, f"declares a package whose {label} is not a plain string", sep="\t")
    for target in re.findall(r"\.binaryTarget\((.*?)\)", text, flags=re.S):
        address = re.search(r"\burl:\s*(\"[^\"\\]*\")?", target)
        if address and not (address.group(1) or "").startswith("\"" + releases):
            print("problem", path, "downloads a binary library from outside this repository\x27s releases", sep="\t")
        if address and not re.search(r"\bchecksum:\s*\"[0-9a-f]{64}\"", target):
            print("problem", path, "downloads a binary library without a checksum", sep="\t")
')

# 4. Entitlements: every key must be allowlisted.
allowed_ent=$(grep -vE '^\s*(#|$)' security/allowed-entitlements.txt 2>/dev/null || true)
while IFS= read -r ent; do
  while IFS= read -r key; do
    grep -qxF "$key" <<<"$allowed_ent" || report "entitlement '$key' in $ent is not in security/allowed-entitlements.txt"
  done < <(grep -oE '<key>[^<]+</key>' "$ent" | sed -E 's|</?key>||g')
done < <(find . -name '*.entitlements' 2>/dev/null | scoped)

# 5. Privacy manifest: required once an Xcode project exists (the app's scope, which finds one
#    anywhere in the repository); no tracking, no tracking domains (each manifest in its scope).
#    find stops at its first match (-print -quit) and its output is tested in the shell: piped
#    into `grep -q`, find got a broken pipe once grep stopped reading, and under pipefail a
#    tree with many manifests (a build folder's copies) failed the check.
if [[ -n "$(find . -maxdepth 3 -name '*.xcodeproj' -print -quit 2>/dev/null)" ]]; then
  if [[ "$scope" == app ]] && [[ -z "$(find . -name PrivacyInfo.xcprivacy -print -quit 2>/dev/null)" ]]; then
    report "no PrivacyInfo.xcprivacy found"
  fi
  manifests=$(find . -name PrivacyInfo.xcprivacy 2>/dev/null | scoped)
  while IFS= read -r m; do
    [[ -z "$m" ]] && continue
    tr -d ' \t\n' <"$m" | grep -q '<key>NSPrivacyTracking</key><false/>' || report "$m must declare NSPrivacyTracking false"
    if tr -d ' \t\n' <"$m" | grep -qE '<key>NSPrivacyTrackingDomains</key><array>[^<]*<string>'; then
      report "$m must not list tracking domains"
    fi
  done <<<"$manifests"
fi

# 6. Assistant entry points (issue #82): every App Intent, entity, query, App Shortcuts
#    provider and control is listed in security/assistant-entry-points.txt with its kind; a
#    gated intent's type calls the Assistant Access check (gate.answer) and requires an unlocked
#    device; results carry a sentence and at most a number; no URL scheme, search indexing,
#    donation, user activity or assistant schema exists. A conformance added in an extension
#    (`extension Name: AppIntent`) counts as a declaration of Name; its checks read the
#    extension's body. Declarations are read over the whole file, so attributes, any access level
#    and a conformance on a later line are found. A protocol that refines one of these, or a
#    typealias of one, would hide what conforms to it, so neither is allowed.
entry_list=$(grep -vE '^\s*(#|$)' security/assistant-entry-points.txt 2>/dev/null || true)
entry_protocols='[A-Za-z]*Intent|(Indexed|Transient|Unique|File|URLRepresentable)?(App)?Entity|EntityQuery|(Entity(String|Property)|EnumerableEntity|UniqueAppEntity|IntentValue)Query|DynamicOptionsProvider|AppShortcutsProvider|AppIntentsPackage|ControlWidget'
entry_banned='NSUserActivity|CoreSpotlight|CSSearchableItem|IndexedEntity|IntentDonationManager|\.donate\(|onOpenURL|CFBundleURLTypes|@AssistantIntent|@AssistantEntity|@AssistantEnum|@AppIntent\(schema|@AppEntity\(schema|@AppEnum\(schema|ShowsSnippetView|OpensIntent|Transferable'
# The declarations in a Swift file that adopt one of the protocols: "<line>:<keyword>:<name>".
entry_declarations() { # entry_declarations <file>
  grep -qE "\b($entry_protocols)\b" "$1" || return 0
  python3 -I - "$1" "$entry_protocols" <<'PY'
import re, sys
path, protocols = sys.argv[1:]
with open(path, encoding="utf-8", errors="replace") as handle:
    text = handle.read()
def blank(match):
    return re.sub(r"[^\n]", " ", match.group())
text = re.sub(r"/\*.*?\*/", blank, text, flags=re.S)
text = re.sub(r"(?<![:\"])//[^\n]*", blank, text)
names = re.compile(r"\b(?:" + protocols + r")\b")
declaration = re.compile(
    r"\b(struct|class|enum|actor|extension|protocol)\s+`?([A-Za-z_][A-Za-z0-9_.]*)`?\s*(?:<[^{]*?>)?\s*:([^{]*)\{")
found = []
for match in declaration.finditer(text):
    # What follows `where` constrains a generic type; it adopts nothing.
    if names.search(re.split(r"\bwhere\b", match.group(3))[0]):
        found.append((match.start(), match.group(1), match.group(2).rsplit(".", 1)[-1]))
for match in re.finditer(r"\btypealias\s+`?([A-Za-z_][A-Za-z0-9_]*)`?\s*=([^\n;]*)", text):
    if names.search(match.group(2)):
        found.append((match.start(), "typealias", match.group(1)))
for start, keyword, name in sorted(found):
    print(text.count("\n", 0, start) + 1, keyword, name, sep=":")
PY
}
while IFS= read -r f; do
  [[ -f "$f" ]] || continue
  if hits=$(grep -nE "$entry_banned" "$f" | grep -vE '^[0-9]+:[[:space:]]*//' |
    grep -vF '.onOpenURL { url in ScreenRequest.shared.requestPictureStyleImport(url) }'); then
    while IFS= read -r h; do report "assistant entry point not allowed in $f:$h (docs/design/assistant-access.md, 7.4)"; done <<<"$hits"
  fi
  [[ "$f" == *.swift ]] || continue
  if hits=$(grep -nE 'ReturnsValue<' "$f" | grep -vE 'ReturnsValue<Int>'); then
    while IFS= read -r h; do report "an intent result other than a sentence and a number in $f:$h"; done <<<"$hits"
  fi
  while IFS= read -r decl; do
    [[ -z "$decl" ]] && continue
    IFS=: read -r line keyword name <<<"$decl"
    if [[ "$keyword" == protocol || "$keyword" == typealias ]]; then
      report "the $keyword $name in $f:$line stands for an assistant entry point; name the system's protocol where it is adopted"; continue
    fi
    kind=$(awk -v n="$name" '$1 == n { print $2 }' <<<"$entry_list")
    if [[ -z "$kind" ]]; then report "$name in $f is not in security/assistant-entry-points.txt"; continue; fi
    if [[ "$kind" == takes-photos || "$kind" == changes ]]; then
      body=$(awk -v start="$line" 'NR >= start { print } NR > start && /^}/ { exit }' "$f")
      grep -q 'gate\.answer(' <<<"$body" || report "$name in $f doesn't run the Assistant Access check (gate.answer) in perform()"
      grep -q 'authenticationPolicy.*\.requiresAuthentication' <<<"$body" || report "$name in $f doesn't require an unlocked device (authenticationPolicy)"
    fi
  done < <(entry_declarations "$f")
done < <(files_with "$entry_banned|ReturnsValue<|\b($entry_protocols)\b")

# 7. Debug tools (UI-test scenarios, the simulated viewfinder still, the tag check): every Swift
#    file in a DebugTools folder is one `#if DEBUG` block, so none of it is compiled into Release.
#    The first non-blank line is `#if DEBUG` and the last is its `#endif`; nothing else is at
#    depth 0, and the outer block has no `#else` or `#elseif`, whose branch would be compiled into
#    Release. Conditions nested inside the block are allowed. A directive is `#if`, `#elseif`,
#    `#else` or `#endif` followed by anything but a letter, digit or underscore (`#else//x`,
#    `#elseif(!DEBUG)`). A file with a block comment or a multi-line string fails, since a
#    directive inside one can't be told from a real one. CI also checks the Release binaries
#    for their launch arguments (section 8).
while IFS= read -r f; do
  [[ "$f" == */DebugTools/*.swift && -f "$f" ]] || continue
  if ! problem=$(awk '
    /^[[:space:]]*$/ { next }
    index($0, "/*") || index($0, "\"\"\"") {
      print "line " NR " has a block comment or a multi-line string"; failed = 1; exit 1
    }
    {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      sub(/[[:space:]]+$/, "", line)
      seen++
      if (seen == 1) {
        if (line != "#if DEBUG") { print "the first line is not #if DEBUG"; failed = 1; exit 1 }
        depth = 1; next
      }
      if (depth == 0) { print "line " NR " is outside the #if DEBUG block"; failed = 1; exit 1 }
      if (line ~ /^#if([^A-Za-z0-9_]|$)/) { depth++; next }
      if (line ~ /^#(else|elseif)([^A-Za-z0-9_]|$)/) {
        if (depth == 1) { print "line " NR " has " line " in the #if DEBUG block"; failed = 1; exit 1 }
        next
      }
      if (line ~ /^#endif([^A-Za-z0-9_]|$)/) { depth--; next }
    }
    END {
      if (failed) exit 1
      if (seen == 0) { print "the file is empty"; exit 1 }
      if (depth != 0) { print "the #if DEBUG block is not closed"; exit 1 }
    }
  ' "$f"); then
    report "$f is a Debug tool but isn't one #if DEBUG ... #endif block: $problem"
  fi
done < <(files)

# 8. Debug launch arguments are long enough to be found in a binary. Optimized Swift keeps a
#    string literal of 15 UTF-8 bytes or fewer inside the instructions, not in the string
#    section, so `strings` can't print it and CI's Release search (`-Nope[A-Z]`,
#    .github/workflows/build.yml) would miss it. Every "-Nope…" literal in app code is at least
#    16 bytes, which makes that search cover every launch argument.
while IFS= read -r f; do
  [[ -f "$f" ]] || continue
  while IFS= read -r hit; do
    [[ -z "$hit" ]] && continue
    literal=${hit#*:}; literal=${literal#\"}; literal=${literal%\"}
    bytes=$(LC_ALL=C awk -v s="$literal" 'BEGIN { print length(s) }')
    if (( bytes < 16 )); then
      report "launch argument \"$literal\" in $f:${hit%%:*} is $bytes bytes; use 16 or more so the Release binary search can find it"
    fi
  done < <(grep -noE '"-Nope[^"\\]*"' "$f" || true)
done < <(files)

# 9-16. Leave less behind (issue #135; docs/plans/1.1.0.md, 3.12), and mail links (issue #144).
#    App code is every file of files() outside Tools/ (host tools, which are not shipped). A
#    comment line is not read. Each rule greps all the files at once, so the script stays fast.
app_list=$(files | grep -vE '^Tools/' | while IFS= read -r f; do [[ -f "$f" ]] && echo "$f"; done || true)
app_swift=$(grep -E '\.swift$' <<<"$app_list" || true)

# The lines of the files that match an extended regex, as "<file>:<line>:<text>", comment lines
# left out.
matches() { # matches <regex> <file list>
  [[ -n "$2" ]] || return 0
  tr '\n' '\0' <<<"$2" | xargs -0 grep -HnE -- "$1" 2>/dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true
}

# The files of a list with a line that matches an extended regex.
matching_files() { # matching_files <regex> <file list>
  [[ -n "$2" ]] || return 0
  tr '\n' '\0' <<<"$2" | xargs -0 grep -lE -- "$1" 2>/dev/null || true
}

# The calls in Swift files whose start matches an extended regex: one line per call,
# "<file>\t<line>\t<the call's text from the match to its closing parenthesis, on one line>".
# Every match on a line is read, and a call may run over several lines. Parentheses are counted
# as written, so a string literal with an unpaired parenthesis ends a call early or late; the
# app's strings have none. Comment lines are skipped.
calls() { # calls <regex> <file list>
  local found; found=$(matching_files "$1" "$2")
  [[ -n "$found" ]] || return 0
  tr '\n' '\0' <<<"$found" | CALL_RE="$1" xargs -0 awk '
    function call_text(i, start,   s, out, n, k, c, j) {
      s = substr(lines[i], start); out = ""; n = 0
      for (k = i; k <= count; k++) {
        if (k > i) s = " " lines[k]
        for (j = 1; j <= length(s); j++) {
          c = substr(s, j, 1); out = out c
          if (c == "(") n++
          else if (c == ")") { n--; if (n == 0) return out }
        }
      }
      return out
    }
    function process(   i, s, offset, m, last, j) {
      for (i = 1; i <= count; i++) {
        s = lines[i]; offset = 0
        while (match(s, ENVIRON["CALL_RE"])) {
          # The call is the match up to its last "(", then that parenthesis to its close, so
          # `Logger(...).info(...)` is read to the end of `info`.
          m = substr(s, RSTART, RLENGTH); last = 0
          for (j = 1; j <= length(m); j++) if (substr(m, j, 1) == "(") last = j
          print name "\t" i "\t" substr(m, 1, last - 1) call_text(i, offset + RSTART + last - 1)
          offset += RSTART + RLENGTH - 1; s = substr(s, RSTART + RLENGTH)
        }
      }
    }
    FNR == 1 && NR > 1 { process() }
    FNR == 1 { count = 0; name = FILENAME }
    { count++; lines[count] = ($0 ~ /^[[:space:]]*\/\//) ? "" : $0 }
    END { if (count > 0) process() }
  '
}

# The expressions interpolated (`\(...)`) in the text of each call: one line per expression,
# "<file>\t<line>\t<expression>".
interpolations() { # reads calls() output on stdin
  awk -F '\t' '{
    s = $3
    while ((i = index(s, "\\(")) > 0) {
      s = substr(s, i + 2); n = 1; expr = ""
      for (j = 1; j <= length(s) && n > 0; j++) { c = substr(s, j, 1); if (c == "(") n++; else if (c == ")") n--; if (n > 0) expr = expr c }
      print $1 "\t" $2 "\t" expr; s = substr(s, j)
    }
  }'
}

# Names that point at a file, a path or an identifier, in an interpolated expression.
revealing='[Pp]ath|[Uu][Rr][Ll]|[Ff]ile[Nn]ame|[Ii]dentifier|[Uu][Uu][Ii][Dd]'

# 9. Intent parameters: every `@Parameter` has a type on a short list: Int, Double, Bool, an
#    entity listed in security/assistant-entry-points.txt (a preset, shown by its name), or one
#    of the app's own `AppEnum` enumerations, written as a type annotation (a parameter whose
#    type is only inferred fails). No string, file, URL, date or measurement can be asked for,
#    so nothing about a photo can be handed to an action or kept in its history.
entities=$(awk '$2 == "entity" { print $1 }' <<<"$entry_list")
# The app's enumerations are read in both scopes, so a parameter may name one from either.
all_swift=$(all_files | grep -vE '^Tools/' | grep -E '\.swift$' | while IFS= read -r f; do [[ -f "$f" ]] && echo "$f"; done || true)
app_enums=$(matches 'enum[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:[^{]*\bAppEnum\b' "$all_swift" |
  sed -E 's/^[^:]+:[0-9]+:.*enum[[:space:]]+([A-Za-z_][A-Za-z0-9_]*).*/\1/')
allowed_parameter_types=$(printf '%s\n' Int Double Bool $entities $app_enums)
while IFS=$'\t' read -r f line type; do
  [[ -z "$f" ]] && continue
  grep -qxF "$type" <<<"$allowed_parameter_types" && continue
  report "intent parameter of type '$type' in $f:$line; allowed: Int, Double, Bool, a listed entity or an AppEnum of the app"
done < <(found=$(matching_files '@Parameter' "$app_swift"); [[ -z "$found" ]] || tr '\n' '\0' <<<"$found" | xargs -0 awk '
  FNR == 1 { waiting = 0 }
  /^[[:space:]]*\/\// { next }
  /@Parameter/ { waiting = FNR }
  waiting && /(^|[[:space:]])var[[:space:]]+[A-Za-z_][A-Za-z0-9_]*/ {
    t = $0
    if (t !~ /(^|[[:space:]])var[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:/) { print FILENAME "\t" waiting "\t(no type annotation)"; waiting = 0; next }
    sub(/.*(^|[[:space:]])var[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:[[:space:]]*/, "", t)
    sub(/[[:space:]]*(=|\{).*$/, "", t); sub(/[[:space:]]+$/, "", t); sub(/\?$/, "", t)
    print FILENAME "\t" waiting "\t" t; waiting = 0
  }')

# 10. System search, Siri suggestions and Handoff: no user activity type in an Info.plist or the
#     project's build settings, and no activity, search-eligibility or continuation API. Rule 6
#     already bans NSUserActivity, CoreSpotlight, CSSearchableItem, IndexedEntity and donations.
settings_files=$({ grep -E '\.plist$' <<<"$app_list"; { git ls-files 2>/dev/null || find . -type f | sed 's|^\./||'; } |
  grep -E '\.(pbxproj|xcconfig)$' | scoped; } | grep -vE '^Tools/' | sort -u || true)
while IFS= read -r h; do if [[ -n "$h" ]]; then report "user activity types (Handoff, search) in $h"; fi; done < <(matches 'NSUserActivityTypes' "$settings_files")
activity_banned='isEligibleForSearch|isEligibleForHandoff|isEligibleForPrediction|isEligibleForPublicIndexing|\.userActivity\(|onContinueUserActivity|continueUserActivity|CSSearchableIndex|CSSearchableItemAttributeSet|contentAttributeSet|handlesExternalEvents|associateAppEntity'
while IFS= read -r h; do if [[ -n "$h" ]]; then report "a user activity or search indexing in $h"; fi; done < <(matches "$activity_banned" "$app_swift")

# 11. Saved scene state: no scene storage and no state restoration, so the system keeps no copy
#     of what was on screen between launches.
restoration_banned='SceneStorage|stateRestorationActivity|restorationIdentifier|restorationClass|encodeRestorableState|decodeRestorableState|shouldSaveSecureApplicationState|shouldRestoreSecureApplicationState|shouldSaveApplicationState|shouldRestoreApplicationState|restoreUserActivityState|UIStateRestoring|UIViewControllerRestoration'
while IFS= read -r h; do if [[ -n "$h" ]]; then report "saved scene state in $h"; fi; done < <(matches "$restoration_banned" "$app_swift")

# 12. Clipboard and drag: pasteboard APIs only in the one wrapper, which sets every item to this
#     device only and to expire (UIPasteboard.OptionsKey.localOnly, .expirationDate); none exists
#     in 1.1.0 (decision 4, 2026-11-18). No drag source anywhere: a drag carries its data on a
#     pasteboard. Naming the share sheet's Copy action to exclude it (`.copyToPasteboard`) is
#     allowed. Selectable text, whose Copy the system offers, only on About (the license texts,
#     which hold no photo data) and for the example under the empty Copyright Line field (fixed
#     text with the current year, none of the person's own; the maintainer's request of
#     2026-12-27).
pasteboard_wrapper=App/NopeApp/LocalPasteboard.swift
pasteboard_banned='UIPasteboard|NSPasteboard|PasteButton|UIPasteControl|\.copyable\(|\.cuttable\(|\.pasteDestination\(|\.onCopyCommand\(|\.onCutCommand\(|\.onPasteCommand\('
drag_banned='\.onDrag\b|\.draggable\b|\.itemProvider[[:space:]]*(\{|\()|UIDragInteraction|itemsForBeginning|UIDragItem|NSDraggingSource'
if grep -qxF "$pasteboard_wrapper" <<<"$app_swift"; then
  grep -q 'localOnly' "$pasteboard_wrapper" && grep -q 'expirationDate' "$pasteboard_wrapper" ||
    report "$pasteboard_wrapper must set every pasteboard item to this device only (localOnly) and to expire (expirationDate)"
fi
while IFS= read -r h; do
  if [[ -n "$h" && "${h%%:*}" != "$pasteboard_wrapper" ]]; then report "pasteboard API outside $pasteboard_wrapper in $h"; fi
done < <(matches "$pasteboard_banned" "$app_swift")
while IFS= read -r h; do if [[ -n "$h" ]]; then report "a drag source in $h"; fi; done < <(matches "$drag_banned" "$app_swift")
selectable_text_files=$'App/NopeUI/AboutScreen.swift\nApp/NopeUI/CopyrightLineField.swift'
while IFS= read -r h; do
  if [[ -n "$h" ]] && ! grep -qxF "${h%%:*}" <<<"$selectable_text_files"; then
    report "selectable text (the system's Copy) outside About and the Copyright Line field in $h"
  fi
done < <(matches '\.textSelection\([[:space:]]*\.enabled[[:space:]]*\)' "$app_swift")

# 13. Logs: every interpolated value in a log call is marked private, none is marked public, and
#     no interpolated expression names a path, a file name or an identifier. An os_log or
#     os_signpost format specifier is `%{private}` or `%{sensitive}`. Log calls are: a log method
#     (trace, debug, info, notice, warning, error, critical, fault, log) on a receiver named
#     `…log` or `…logger` or on `Logger(...)` itself; any of those method names, on any receiver,
#     in a file that imports os or OSLog; os_log and os_signpost; and OSSignposter's intervals
#     and events.
log_levels='(trace|debug|info|notice|warning|error|critical|fault|log)\('
log_call="([A-Za-z_][A-Za-z0-9_]*\\.)*[A-Za-z_]*[Ll]og(ger)?\\.$log_levels|Logger\\([^)]*\\)\\.$log_levels|(^|[^A-Za-z0-9_])os_(log|signpost)\\(|\\.(beginInterval|endInterval|emitEvent|beginAnimationInterval)\\("
os_files=$(matching_files '^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+(os|OSLog)([[:space:]]|$)' "$app_swift")
log_calls=$({ calls "$log_call" "$app_swift"; calls "\\.$log_levels" "$os_files"; } | sort -u)
while IFS=$'\t' read -r f line call; do
  [[ -z "$f" ]] && continue
  if grep -qE 'privacy:[[:space:]]*\.public|%\{public\}' <<<"$call"; then report "a log value marked public in $f:$line"; fi
  if [[ "$call" =~ os_(log|signpost)\( ]]; then
    while IFS= read -r spec; do
      [[ -z "$spec" ]] && continue
      [[ "$spec" =~ ^%\{(private|sensitive) ]] || report "an os_log format specifier that isn't %{private} in $f:$line: $spec"
    done < <(sed 's/%%//g' <<<"$call" | grep -oE '%(\{[^}]*\})?[-+ #0-9.]*(hh|h|ll|l|q|z|t|j|L)?[@dDiuUxXoOfeEgGcCsSpaAF]' || true)
  fi
done <<<"$log_calls"
while IFS=$'\t' read -r f line expr; do
  [[ -z "$f" ]] && continue
  if ! grep -qE 'privacy:[[:space:]]*\.(private|sensitive)' <<<"$expr"; then report "a log value not marked private in $f:$line: \\($expr)"; fi
  value=$(sed -E 's/,[[:space:]]*privacy:[[:space:]]*\.[A-Za-z]+(\([^)]*\))?//' <<<"$expr")
  if grep -qE "$revealing" <<<"$value"; then report "a log value that names a path, a file or an identifier in $f:$line: \\($expr)"; fi
done < <(interpolations <<<"$log_calls")

# 14. Crash and assertion messages: fatalError, preconditionFailure and assertionFailure take no
#     message or a plain string literal, and precondition and assert a condition and at most a
#     literal: no interpolation, no error text, no variable, so a crash report holds no photo
#     detail, path or identifier. `Swift.fatalError(...)` counts too. `try!`, whose crash message
#     is the error's description, only where listed below, with why it can't fail.
crash_call='(^|[^A-Za-z0-9_.])(Swift\.)?(fatalError|precondition|preconditionFailure|assert|assertionFailure)\('
while IFS=$'\t' read -r f line problem; do
  [[ -n "$f" ]] && report "a crash or assertion message that isn't a plain literal in $f:$line: $problem"
done < <(calls "$crash_call" "$app_swift" | awk -F '\t' '
  function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
  {
    text = $3; open = index(text, "("); name = substr(text, 1, open - 1)
    sub(/^.*[^A-Za-z]/, "", name)
    inner = substr(text, open + 1, length(text) - open - 1)
    n = 0; depth = 0; quoted = 0; arg = ""
    for (i = 1; i <= length(inner); i++) {
      c = substr(inner, i, 1)
      if (quoted) { arg = arg c; if (c == "\\") { i++; arg = arg substr(inner, i, 1) } else if (c == "\"") quoted = 0; continue }
      if (c == "\"") { quoted = 1; arg = arg c; continue }
      if (c == "(" || c == "[" || c == "{") depth++
      if (c == ")" || c == "]" || c == "}") depth--
      if (c == "," && depth == 0) { args[++n] = trim(arg); arg = ""; continue }
      arg = arg c
    }
    if (trim(arg) != "") args[++n] = trim(arg)
    k = (name == "precondition" || name == "assert") ? 2 : 1
    message = (n >= k && args[k] !~ /^(file|line):/) ? args[k] : ""
    if (message != "" && message !~ /^"([^"\\]|\\[^(])*"$/) print $1 "\t" $2 "\t" message
    delete args
  }')
# Each `try!` allowed, as "<file>|<the code after try!>": encoding values that can't fail.
allowed_try='Sources/NopeCore/SettingsPresets.swift|try! PropertyListSerialization.data(fromPropertyList: [String: Any](), format: .binary, options: 0)
Sources/NopeCore/FactorySettings.swift|try! PropertyListSerialization.data(fromPropertyList: store.allValues, format: .binary, options: 0)
Sources/NopeCore/WatchMessages.swift|try! JSONEncoder().encode(envelope)
Sources/NopeSigning/ContentCredentialsManifest.swift|try! encoder.encode(self)
Sources/NopeCore/PictureStyleBackup.swift|try! encoder.encode(Settings(version: encodingVersion, styles: entries))'
while IFS= read -r h; do
  [[ -z "$h" ]] && continue
  file=${h%%:*}; text=${h#*:*:}; ok=0
  while IFS='|' read -r allowed_file allowed_code; do
    [[ "$file" == "$allowed_file" && "$text" == *"$allowed_code"* ]] && ok=1
  done <<<"$allowed_try"
  if [[ $ok -eq 0 ]]; then report "try! outside its allowlist in $h; handle the error, or list why it can't fail"; fi
done < <(matches 'try!' "$app_swift")

# 15. On-screen errors: the interface shows fixed sentences from the catalogs. In the app's own
#     code (not the vendored C2PA library, whose error text the app never shows) outside the Debug
#     tools, no system error text (localizedDescription and its kin, String(describing:) and
#     String(reflecting:)) is read, and no interface string interpolates an error, a path, a file
#     name or an identifier.
interface_swift=$(grep -vE '(^Vendor/|/DebugTools/)' <<<"$app_swift" || true)
while IFS= read -r h; do
  if [[ -n "$h" ]]; then report "system error text in $h; show a fixed sentence from the catalog"; fi
done < <(matches 'localized(Description|FailureReason|RecoverySuggestion)\b|String\((describing|reflecting):' "$interface_swift")
ui_string_call='(^|[^A-Za-z0-9_])(Text|Label|Button|LocalizedStringResource|LocalizedStringKey|IntentDialog|Section|LabeledContent|TextField|Toggle|Picker|Menu|Link|NavigationLink)\(|String\(localized:|\.(navigationTitle|accessibilityLabel|accessibilityValue|accessibilityHint|alert|confirmationDialog|help)\('
while IFS=$'\t' read -r f line expr; do
  if [[ -n "$f" ]] && grep -qE "$revealing|[Ee]rror" <<<"$expr"; then
    report "an interface string that shows an error, a path or an identifier in $f:$line: \\($expr)"
  fi
done < <(calls "$ui_string_call" "$interface_swift" | interpolations)

# 16. Mail links (issue #144): a `mailto:` address only in the one value that builds Send
#     Feedback's draft.
mail_builder=Sources/NopeCore/FeedbackMessage.swift
while IFS= read -r h; do
  if [[ -n "$h" && "${h%%:*}" != "$mail_builder" ]]; then report "a mailto: address outside $mail_builder in $h"; fi
done < <(matches 'mailto:' "$app_list")

# 17. File import (issue #362; AGENTS.md, "Prevention first"): the person picks picture style
#     files with the system Files picker in Settings > LUTs, picks tables for the Log
#     video preview with it in Settings > Video > Viewfinder Look (issue #393; decision V33 of
#     2026-12-22), or opens a .cube file in the app from another app (the maintainer's decision
#     of 2026-12-22), and nowhere else. The one
#     opened-URL handler is in the app's scene and hands the URL to ScreenRequest, which takes
#     only local .cube files; the one document type is the app's .cube type, declared in its
#     Info.plist, copied into the app rather than opened in place. No other file importer,
#     document picker, opened URL, document type, drop target or document browser.
import_screen=App/NopeUI/PictureStylesSettingsView.swift
table_import_screen=App/NopeUI/ViewfinderLookSettingsView.swift
open_scene=App/NopeApp/NopeApp.swift
open_plist=App/NopeApp-Info.plist
cube_type=com.photivra.nope.cube
import_banned='\.fileImporter\b|UIDocumentPickerViewController|UIDocumentBrowserViewController|\.onOpenURL\b|DocumentGroup\b|\.dropDestination\b|\.onDrop\b|UIDropInteraction|CFBundleDocumentTypes|LSSupportsOpeningDocumentsInPlace|UTImportedTypeDeclarations'
while IFS= read -r h; do
  [[ -z "$h" ]] && continue
  file=${h%%:*}
  if [[ ( "$file" == "$import_screen" || "$file" == "$table_import_screen" ) && "$h" == *".fileImporter"* ]]; then continue; fi
  if [[ "$file" == "$open_scene" && "$h" == *".onOpenURL { url in ScreenRequest.shared.requestPictureStyleImport(url) }"* ]]; then continue; fi
  if [[ "$file" == "$open_plist" && "$h" =~ \<key\>(CFBundleDocumentTypes|LSSupportsOpeningDocumentsInPlace|UTImportedTypeDeclarations)\</key\> ]]; then continue; fi
  report "file import outside the Files pickers of LUTs and Viewfinder Look and the .cube Open in in $h"
done < <(matches "$import_banned" "$app_list")
# The Info.plist's document types and imported types name only the .cube type, by its one
# extension, and the app never opens a document in place.
if [[ -f "$open_plist" ]] && grep -qE 'CFBundleDocumentTypes|UTImportedTypeDeclarations' "$open_plist"; then
  doc_check=$(python3 -I - "$open_plist" "$cube_type" <<'PY'
import plistlib, sys
path, cube = sys.argv[1], sys.argv[2]
with open(path, "rb") as f:
    info = plistlib.load(f)
problems = []
for doc in info.get("CFBundleDocumentTypes", []):
    if doc.get("LSItemContentTypes") != [cube]:
        problems.append("a document type other than " + cube)
for decl in info.get("UTImportedTypeDeclarations", []):
    tags = decl.get("UTTypeTagSpecification", {})
    if decl.get("UTTypeIdentifier") != cube or tags != {"public.filename-extension": ["cube"]}:
        problems.append("an imported type other than " + cube + " for .cube")
if info.get("UTExportedTypeDeclarations"):
    problems.append("an exported type")
if info.get("LSSupportsOpeningDocumentsInPlace") is not False:
    problems.append("documents opened in place (LSSupportsOpeningDocumentsInPlace must be false)")
print("\n".join(problems))
PY
)
  while IFS= read -r problem; do
    [[ -n "$problem" ]] && report "$open_plist declares $problem"
  done <<<"$doc_check"
fi

# 18. No picture style ships (issue #362, decision PS11): no .cube file outside the tests. The
# developer example apps under Examples/ are other apps built on the package, which may supply
# their own tables (decision 203), so they are left out.
cube_files() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then git ls-files; else find . -type f | sed 's|^\./||'; fi |
    grep -iE '\.cube$' | grep -vE "$not_shipped" |
    grep -vE '^Examples/' | scoped || true
}
while IFS= read -r f; do
  [[ -n "$f" ]] && report "a .cube file would ship: $f; the app bundles no picture style"
done < <(cube_files)
# The app's own tables for previewing Log video (issue #393; the maintainer's decision of
# 2026-12-24) are the files security/allowed-preview-tables.txt lists, byte for byte.
preview_tables() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then git ls-files; else find . -type f | sed 's|^\./||'; fi |
    grep -iE '\.previewtable$' | grep -vE "$not_shipped" | scoped || true
}
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  sum=$(python3 -I -c 'import hashlib, sys; print(hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest())' "$f")
  grep -qxF "$sum  $f" security/allowed-preview-tables.txt 2>/dev/null ||
    report "a color table that isn't in security/allowed-preview-tables.txt: $f"
done < <(preview_tables)

# 19. No background modes (AGENTS.md, "Prevention first"): no Info.plist or build setting declares
#     one, and no code schedules background work. `beginBackgroundTask`, the short extension that
#     finishes a save the person started, isn't a background mode.
while IFS= read -r h; do if [[ -n "$h" ]]; then report "a background mode in $h"; fi; done < <(matches '(UI|WK)BackgroundModes|BGTaskSchedulerPermittedIdentifiers' "$settings_files")
background_banned='\bBG(Task|AppRefresh|Processing|ContinuedProcessing|HealthResearch)[A-Za-z]*\b|import[[:space:]]+([a-z]+[[:space:]]+)?BackgroundTasks\b|\.backgroundTask\(|setMinimumBackgroundFetchInterval|scheduleBackgroundRefresh|WKExtendedRuntimeSession'
while IFS= read -r h; do if [[ -n "$h" ]]; then report "background work in $h"; fi; done < <(matches "$background_banned" "$app_swift")

if [[ $fail -ne 0 ]]; then exit 1; fi
echo "$label: security checks passed"
