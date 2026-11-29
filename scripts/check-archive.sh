#!/usr/bin/env bash
# Release check of an archive's embedded frameworks (issue #165; docs/RELEASING.md, "Check the
# archive").
# Usage: scripts/check-archive.sh <nope.xcarchive>
#
# Fails unless:
#   - every embedded framework's Info.plist has a MinimumOSVersion equal to the MinimumOSVersion
#     of the bundle that embeds it (the app, an extension or the watch app). App Store Connect
#     refuses an export otherwise ("The bundle ... does not support the minimum OS Version
#     specified in the Info.plist"), which is what stopped the 1.0.0 export;
#   - every embedded framework's binary has a dSYM in the archive's dSYMs folder with the same
#     UUIDs, so the upload has symbols for it ("The archive did not include a dSYM for the
#     C2PAC.framework" in 1.0.0). scripts/archive-app.sh makes the missing ones.
#
# Plists are read with Python's plistlib (binary or XML, on any runner). UUIDs are read with
# `dwarfdump --uuid` (Xcode); set DWARFDUMP to use another command, as the test does.
set -euo pipefail

archive="${1:?usage: check-archive.sh <nope.xcarchive>}"
[[ -d "$archive" ]] || { echo "check archive: $archive is not a folder"; exit 1; }

DWARFDUMP="${DWARFDUMP:-dwarfdump}" python3 -I - "$archive" <<'PY'
import os, plistlib, re, subprocess, sys

archive = sys.argv[1]
dwarfdump = os.environ["DWARFDUMP"]
failures = []

apps_dir = os.path.join(archive, "Products", "Applications")
apps = sorted(n for n in os.listdir(apps_dir) if n.endswith(".app")) if os.path.isdir(apps_dir) else []
if len(apps) != 1:
    print(f"check archive: expected one app in {apps_dir}, found {len(apps)}")
    sys.exit(1)
app = os.path.join(apps_dir, apps[0])

def read_plist(bundle):
    path = os.path.join(bundle, "Info.plist")
    try:
        with open(path, "rb") as handle:
            return plistlib.load(handle)
    except (OSError, plistlib.InvalidFileException) as error:
        failures.append(f"{os.path.relpath(path, archive)}: can't be read ({error})")
        return None

def uuids(binary):
    try:
        out = subprocess.run([dwarfdump, "--uuid", binary], capture_output=True, text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError) as error:
        failures.append(f"{os.path.relpath(binary, archive)}: dwarfdump --uuid failed ({error})")
        return set()
    return set(re.findall(r"UUID: ([0-9A-Fa-f-]{36})", out))

# The UUIDs every dSYM in the archive covers.
dsym_uuids = set()
dsyms_dir = os.path.join(archive, "dSYMs")
if os.path.isdir(dsyms_dir):
    for name in sorted(os.listdir(dsyms_dir)):
        dwarf = os.path.join(dsyms_dir, name, "Contents", "Resources", "DWARF")
        if os.path.isdir(dwarf):
            for binary in sorted(os.listdir(dwarf)):
                dsym_uuids |= uuids(os.path.join(dwarf, binary))

# Each framework is compared with the nearest bundle that embeds it.
checked = 0
for directory, subdirectories, _ in os.walk(app):
    subdirectories.sort()
    for name in list(subdirectories):
        if not name.endswith(".framework"):
            continue
        framework = os.path.join(directory, name)
        owner = directory
        while not owner.endswith((".app", ".appex")) and owner != app:
            owner = os.path.dirname(owner)
        framework_info, owner_info = read_plist(framework), read_plist(owner)
        if framework_info is None or owner_info is None:
            continue
        checked += 1
        relative = os.path.relpath(framework, archive)
        wanted = owner_info.get("MinimumOSVersion")
        found = framework_info.get("MinimumOSVersion")
        if wanted is None:
            failures.append(f"{os.path.relpath(owner, archive)}: no MinimumOSVersion")
        elif found != wanted:
            failures.append(f"{relative}: MinimumOSVersion {found or 'missing'}, but "
                            f"{os.path.basename(owner)} has {wanted}")
        executable = framework_info.get("CFBundleExecutable") or name[: -len(".framework")]
        binary = os.path.join(framework, executable)
        if not os.path.isfile(binary):
            failures.append(f"{relative}: no binary {executable}")
            continue
        missing = sorted(uuids(binary) - dsym_uuids)
        if missing:
            failures.append(f"{relative}: no dSYM in dSYMs/ for UUID {', '.join(missing)}")

for failure in failures:
    print(f"check archive: {failure}")
if failures:
    sys.exit(1)
print(f"check archive: {checked} embedded framework(s) match their bundle's MinimumOSVersion and have dSYMs")
PY
