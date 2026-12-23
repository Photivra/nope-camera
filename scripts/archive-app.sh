#!/usr/bin/env bash
# Archives the App Store build of the app (issue #160; docs/RELEASING.md, "TestFlight from CI").
# Usage: scripts/archive-app.sh <archive-path> <build-number>
#   <archive-path>  where to write the archive, for example build/nope.xcarchive
#   <build-number>  CFBundleVersion, a positive whole number that App Store Connect hasn't seen
#                   for this version (the workflow uses the run number plus BUILD_NUMBER_OFFSET)
#
# The archive is made with signing turned off: this step runs without secrets, and the upload
# job signs it when it exports (scripts/export-and-upload.sh). It is Release, for generic iOS,
# with the App Store bundle identifier `com.photivra.nope`, set on the command line so no
# untracked Config/Local.xcconfig is needed. It records the source commit (issue #203): the tree
# must have no uncommitted changes (scripts/source-commit.sh), and the commit is passed as
# NOPE_SOURCE_COMMIT, with NOPE_SOURCE_MODIFIED=NO, into the Info.plist of every bundle.
# Config/BuildPaths.xcconfig is passed with -xcconfig, so the build machine's paths are mapped away
# in every target, the SwiftPM packages' included (issue #311). Then, on
# the archive:
#   1. a dSYM is made with `dsymutil` for each embedded framework that has none (C2PAC.framework,
#      issue #165: the framework Xcode embeds holds no code and no debug information, since the
#      C2PA library is linked into the app, whose dSYM has its symbols);
#   2. the checks of docs/RELEASING.md, "Check the archive": the bundle identifier and versions,
#      scripts/check-launch-screen.sh, scripts/check-app-store-id.sh and scripts/check-archive.sh
#      with the commit, which every bundle must carry; and scripts/check-no-networking.sh on every
#      binary in the archived app, so what is uploaded is checked and not only CI's own build of it.
# Run from the repository root. XCODEBUILD and DSYMUTIL name other commands, as the test does.
# Never turns on command tracing.
set -euo pipefail

archive="${1:?usage: archive-app.sh <archive-path> <build-number>}"
build="${2:?usage: archive-app.sh <archive-path> <build-number>}"
XCODEBUILD="${XCODEBUILD:-xcodebuild}"
DSYMUTIL="${DSYMUTIL:-xcrun dsymutil}"
bundle_identifier=com.photivra.nope

if ! [[ "$build" =~ ^[1-9][0-9]{0,8}$ ]]; then
  echo "archive: the build number must be a positive whole number, not '$build'"; exit 1
fi
version=$(sed -nE 's/^MARKETING_VERSION = ([0-9]+[.][0-9]+[.][0-9]+)$/\1/p' Config/Base.xcconfig)
[[ -n "$version" ]] || { echo "archive: no MARKETING_VERSION in Config/Base.xcconfig"; exit 1; }
[[ ! -e "$archive" ]] || { echo "archive: $archive already exists"; exit 1; }

source_settings=$(scripts/source-commit.sh) || { echo "archive: the source commit can't be read"; exit 1; }
commit=$(sed -n 's/^NOPE_SOURCE_COMMIT=//p' <<<"$source_settings")
modified=$(sed -n 's/^NOPE_SOURCE_MODIFIED=//p' <<<"$source_settings")
if [[ "$modified" != NO ]]; then
  echo "archive: the tree has uncommitted changes (git status --porcelain); commit or remove them, then archive"
  # The files, so a CI log names what to commit, remove or ignore.
  ${GIT:-git} status --porcelain || true
  exit 1
fi
[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || { echo "archive: no source commit"; exit 1; }

echo "==> archive NopeApp $version ($build), $bundle_identifier, commit $commit, signing off"
$XCODEBUILD archive -quiet \
  -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" -xcconfig Config/BuildPaths.xcconfig \
  NOPE_BUNDLE_IDENTIFIER="$bundle_identifier" CURRENT_PROJECT_VERSION="$build" \
  NOPE_SOURCE_COMMIT="$commit" NOPE_SOURCE_MODIFIED=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

app="$archive/Products/Applications/nope.app"
[[ -d "$app" ]] || { echo "archive: no $app"; exit 1; }

# 1. A dSYM for each embedded framework that has none.
mkdir -p "$archive/dSYMs"
while IFS= read -r framework; do
  name=$(basename "$framework" .framework)
  [[ -d "$archive/dSYMs/$name.framework.dSYM" ]] && continue
  echo "==> dSYM for $name.framework"
  $DSYMUTIL "$framework/$name" -o "$archive/dSYMs/$name.framework.dSYM"
done < <(find "$app" -type d -name '*.framework' -prune | LC_ALL=C sort)

# 2. The checks.
python3 -I - "$app/Info.plist" "$bundle_identifier" "$version" "$build" <<'PY'
import plistlib, sys
path, identifier, version, build = sys.argv[1:]
with open(path, "rb") as handle:
    info = plistlib.load(handle)
found = (info.get("CFBundleIdentifier"), info.get("CFBundleShortVersionString"), info.get("CFBundleVersion"))
if found != (identifier, version, build):
    print(f"archive: Info.plist has {found}, expected {(identifier, version, build)}")
    sys.exit(1)
print(f"archive: {identifier} {version} ({build})")
PY
scripts/check-launch-screen.sh "$app"
scripts/check-app-store-id.sh
scripts/check-archive.sh "$archive" --commit "$commit"
scripts/check-no-networking.sh "$app"
echo "==> $archive"
