#!/usr/bin/env bash
# Release check of an archive's bundles and embedded frameworks (issues #165, #203 and #216;
# docs/RELEASING.md, "Check the archive").
# Usage: scripts/check-archive.sh <nope.xcarchive> [--commit <hash>]
#   --commit <hash>  the commit the archive was built from (scripts/archive-app.sh passes it;
#                    by hand, `git rev-parse HEAD` of the tree that was archived)
#
# Fails unless:
#   - every bundle in the archive (the app, each extension and the watch app: every .app and
#     .appex) records the same source commit, unmodified: NopeSourceCommit is 40 lowercase
#     hexadecimal characters and NopeSourceModified is NO. With --commit, that commit must be the
#     one given. A build started from Xcode records none, so its archive fails here; make the
#     release archive with scripts/archive-app.sh or the command in docs/RELEASING.md;
#   - every embedded framework's Info.plist has a MinimumOSVersion equal to the MinimumOSVersion
#     of the bundle that embeds it (the app, an extension or the watch app). App Store Connect
#     refuses an export otherwise ("The bundle ... does not support the minimum OS Version
#     specified in the Info.plist"), which is what stopped the 1.0.0 export;
#   - every embedded framework's binary has a dSYM in the archive's dSYMs folder with the same
#     UUIDs, so the upload has symbols for it ("The archive did not include a dSYM for the
#     C2PAC.framework" in 1.0.0). scripts/archive-app.sh makes the missing ones;
#   - no binary in the archive (each bundle's executable, each embedded framework and dylib)
#     links an AI or machine-learning framework: Core ML, Vision, Natural Language, Speech,
#     Sound Analysis, Create ML or Foundation Models (issue #216; scripts/check-no-ai.sh checks
#     the source). A bundle without its executable fails too, since it can't be checked.
#
# Plists are read with Python's plistlib (binary or XML, on any runner). UUIDs are read with
# `dwarfdump --uuid` and linked libraries with `otool -L` (Xcode); set DWARFDUMP and OTOOL to use
# other commands, as the test does.
set -euo pipefail

usage="usage: check-archive.sh <nope.xcarchive> [--commit <hash>]"
archive="${1:?$usage}"
expected_commit=""
if [[ $# -gt 1 ]]; then
  [[ $# -eq 3 && "$2" == "--commit" ]] || { echo "$usage"; exit 1; }
  expected_commit="$3"
  [[ "$expected_commit" =~ ^[0-9a-f]{40}$ ]] || {
    echo "check archive: --commit '$expected_commit' is not 40 lowercase hexadecimal characters"; exit 1; }
fi
[[ -d "$archive" ]] || { echo "check archive: $archive is not a folder"; exit 1; }

DWARFDUMP="${DWARFDUMP:-dwarfdump}" OTOOL="${OTOOL:-otool}" python3 -I - "$archive" "$expected_commit" <<'PY'
import os, plistlib, re, subprocess, sys

archive, expected_commit = sys.argv[1], sys.argv[2]
dwarfdump = os.environ["DWARFDUMP"]
otool = os.environ["OTOOL"]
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

# The AI and machine-learning frameworks no binary may link (issue #216).
ml_link = re.compile(r"/(CoreML|Vision|NaturalLanguage|Speech|SoundAnalysis|CreateML[A-Za-z]*|FoundationModels)\.framework/")
linked_checked = 0
def check_links(binary):
    global linked_checked
    relative = os.path.relpath(binary, archive)
    try:
        out = subprocess.run([otool, "-L", binary], capture_output=True, text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError) as error:
        failures.append(f"{relative}: otool -L failed ({error})")
        return
    linked_checked += 1
    for name in sorted(set(ml_link.findall(out))):
        failures.append(f"{relative}: links {name}.framework, an AI or machine-learning framework (AGENTS.md, \"Code\")")

# The UUIDs every dSYM in the archive covers.
dsym_uuids = set()
dsyms_dir = os.path.join(archive, "dSYMs")
if os.path.isdir(dsyms_dir):
    for name in sorted(os.listdir(dsyms_dir)):
        dwarf = os.path.join(dsyms_dir, name, "Contents", "Resources", "DWARF")
        if os.path.isdir(dwarf):
            for binary in sorted(os.listdir(dwarf)):
                dsym_uuids |= uuids(os.path.join(dwarf, binary))

# Every bundle records the same source commit, unmodified, and with --commit the one given
# (issue #203). Frameworks are not ours to stamp, so only .app and .appex bundles are read.
bundles = [app]
for directory, subdirectories, _ in os.walk(app):
    subdirectories.sort()
    bundles += [os.path.join(directory, name) for name in subdirectories if name.endswith((".app", ".appex"))]
commits, infos = {}, {}
for bundle in bundles:
    relative = os.path.relpath(bundle, archive)
    info = infos[bundle] = read_plist(bundle)
    if info is None:
        continue
    commit = info.get("NopeSourceCommit")
    modified = info.get("NopeSourceModified")
    if not isinstance(commit, str) or not commit:
        failures.append(f"{relative}: no NopeSourceCommit (a build started from Xcode records none)")
        continue
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        failures.append(f"{relative}: NopeSourceCommit '{commit}' is not 40 lowercase hexadecimal characters")
        continue
    if modified != "NO":
        failures.append(f"{relative}: NopeSourceModified is {modified!r}, not 'NO': built from a tree with uncommitted changes")
    if expected_commit and commit != expected_commit:
        failures.append(f"{relative}: NopeSourceCommit {commit}, but the archive was built from {expected_commit}")
    commits.setdefault(commit, []).append(relative)
for bundle in bundles:
    info = infos[bundle] or {}
    executable = info.get("CFBundleExecutable") or os.path.splitext(os.path.basename(bundle))[0]
    binary = os.path.join(bundle, executable)
    if os.path.isfile(binary):
        check_links(binary)
    else:
        failures.append(f"{os.path.relpath(bundle, archive)}: no executable {executable}, so its linked frameworks can't be checked")
if len(commits) > 1:
    failures.append("the bundles record different commits: " +
                    "; ".join(f"{commit} in {', '.join(names)}" for commit, names in sorted(commits.items())))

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
        check_links(binary)
        missing = sorted(uuids(binary) - dsym_uuids)
        if missing:
            failures.append(f"{relative}: no dSYM in dSYMs/ for UUID {', '.join(missing)}")

for directory, subdirectories, names in os.walk(app):
    subdirectories.sort()
    for name in sorted(names):
        if name.endswith(".dylib"):
            check_links(os.path.join(directory, name))

for failure in failures:
    print(f"check archive: {failure}")
if failures:
    sys.exit(1)
print(f"check archive: {len(bundles)} bundle(s) record commit {next(iter(commits))}, unmodified"
      + ("" if expected_commit else " (no --commit given: not compared with a commit)"))
print(f"check archive: {checked} embedded framework(s) match their bundle's MinimumOSVersion and have dSYMs")
print(f"check archive: {linked_checked} binary(ies) link no AI or machine-learning framework")
PY
