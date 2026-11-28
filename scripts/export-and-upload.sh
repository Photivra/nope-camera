#!/usr/bin/env bash
# Signs, exports and uploads an archive to App Store Connect for TestFlight (issue #160;
# docs/RELEASING.md, "TestFlight from CI"). Runs only in the upload job of
# .github/workflows/testflight.yml, in the `app-store` environment.
# Usage: scripts/export-and-upload.sh <nope.xcarchive.tar> <sha256>
#   <nope.xcarchive.tar>  the archive job's artifact
#   <sha256>              the SHA-256 the archive job printed; the upload stops if it differs
#
# Reads from the environment, never from arguments (so no secret is on a command line that a
# process listing or a log could show):
#   ASC_KEY_ID, ASC_ISSUER_ID  the App Store Connect API key's ID and issuer ID
#   ASC_KEY_P8                 the key itself (the .p8 file's text)
#   ASC_TEAM_ID                the team the app belongs to
#   WORK_DIR                   a private folder for the key, the export options and the export;
#                              the runner's temporary folder by default
#
# The key is written to a file only the runner's user can read (mode 600, in a folder of mode
# 700), used by `xcodebuild -exportArchive` for cloud-managed signing and the upload, and
# removed by an EXIT trap whether the export passed or failed. The export options are written
# here at run time, so the repository holds no team ID. Never turns on command tracing and never
# prints a secret. XCODEBUILD names another command, as the test does.
set -euo pipefail
set +x

tarball="${1:?usage: export-and-upload.sh <nope.xcarchive.tar> <sha256>}"
expected="${2:?usage: export-and-upload.sh <nope.xcarchive.tar> <sha256>}"
XCODEBUILD="${XCODEBUILD:-xcodebuild}"
for name in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8 ASC_TEAM_ID; do
  if [[ -z "${!name:-}" ]]; then echo "upload: $name is not set (an app-store environment secret)"; exit 1; fi
done
# The IDs go into file names and a plist, so they must be plain identifiers.
[[ "$ASC_KEY_ID" =~ ^[A-Z0-9]{6,20}$ ]] || { echo "upload: ASC_KEY_ID isn't a key ID"; exit 1; }
[[ "$ASC_ISSUER_ID" =~ ^[0-9a-fA-F-]{36}$ ]] || { echo "upload: ASC_ISSUER_ID isn't an issuer ID"; exit 1; }
[[ "$ASC_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || { echo "upload: ASC_TEAM_ID isn't a team ID"; exit 1; }
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || { echo "upload: '$expected' isn't a SHA-256"; exit 1; }

actual=$(shasum -a 256 "$tarball" | cut -d ' ' -f 1)
if [[ "$actual" != "$expected" ]]; then
  echo "upload: the archive's SHA-256 is $actual, expected $expected; stopping"; exit 1
fi
echo "upload: archive SHA-256 $actual matches"

base="${WORK_DIR:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}}"
umask 077
work=$(mktemp -d "$base/upload.XXXXXX")
key="$work/private_keys/AuthKey_$ASC_KEY_ID.p8"
cleanup() { rm -rf "$work"; }
trap cleanup EXIT

mkdir -p "$work/private_keys"
chmod 700 "$work" "$work/private_keys"
printf '%s\n' "$ASC_KEY_P8" >"$key"
chmod 600 "$key"
unset ASC_KEY_P8

tar -xf "$tarball" -C "$work"
archive=$(find "$work" -maxdepth 1 -name '*.xcarchive' -type d | head -n 1)
[[ -n "$archive" ]] || { echo "upload: no .xcarchive in $tarball"; exit 1; }
scripts/check-archive.sh "$archive"

# Export options (xcodebuild -help, "Available keys for -exportOptionsPlist"): App Store Connect
# distribution, uploaded straight away, automatic signing with cloud-managed certificates, the
# build number kept as archived, and symbols uploaded.
python3 -I - "$work/ExportOptions.plist" "$ASC_TEAM_ID" <<'PY'
import plistlib, sys
options = {
    "method": "app-store-connect",
    "destination": "upload",
    "signingStyle": "automatic",
    "teamID": sys.argv[2],
    "manageAppVersionAndBuildNumber": False,
    "uploadSymbols": True,
}
with open(sys.argv[1], "wb") as handle:
    plistlib.dump(options, handle)
PY

echo "==> export and upload $(basename "$archive")"
$XCODEBUILD -exportArchive -archivePath "$archive" \
  -exportOptionsPlist "$work/ExportOptions.plist" -exportPath "$work/export" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$key" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
echo "upload: done; the build appears in App Store Connect, TestFlight, after processing"
