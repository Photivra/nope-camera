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
#   - no resource bundle (.bundle) names a CFBundleExecutable: it holds no code, and App Store
#     Connect refuses the upload ("Unexpected CFBundleExecutable Key", error 90535), as it did for
#     the first 1.2.0 upload, whose NopeUIResources.bundle had the key Xcode adds by default
#     (EXECUTABLE_NAME is empty for that target);
#   - no binary in the archive (each bundle's executable, each embedded framework and dylib)
#     links an AI or machine-learning framework: Core ML, Vision, Natural Language, Speech,
#     Sound Analysis, Create ML or Foundation Models (issue #216; scripts/check-no-ai.sh checks
#     the source). A bundle without its executable fails too, since it can't be checked;
#   - no binary holds an absolute path from a home folder of the build machine: `/Users/`, or the
#     home folder of the account running the check when it is elsewhere (issue #311: build 8 of
#     1.1.0 held 181 swift-crypto source paths that named the build account). Release builds map
#     them away (Config/Base.xcconfig, "Build machine paths"; scripts/archive-app.sh). The message
#     shows each path with its user name replaced by <name>;
#   - every bundle and embedded framework whose binary uses a required-reason API declares that
#     category in its own PrivacyInfo.xcprivacy, with reasons from Apple's list for it, and
#     declares no category its binary doesn't use (issue #314; docs/SECURITY_AUDIT.md, check 6).
#     Uses are read from the binary: the imported symbols (`nm -u`, every architecture) and the
#     Objective-C selectors systemUptime, activeInputModes and fileModificationDate. stat, fstat,
#     fstatat and lstat are file timestamps; statfs, statvfs, fstatfs and fstatvfs are disk
#     space; the getattrlist family is on both of Apple's lists, so it needs both.
#
# Plists are read with Python's plistlib (binary or XML, on any runner). UUIDs are read with
# `dwarfdump --uuid`, linked libraries with `otool -L` and imported symbols with `nm -u -arch all`
# (Xcode); set DWARFDUMP, OTOOL and NM to use other commands, as the test does.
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

DWARFDUMP="${DWARFDUMP:-dwarfdump}" OTOOL="${OTOOL:-otool}" NM="${NM:-nm}" python3 -I - "$archive" "$expected_commit" <<'PY'
import os, plistlib, re, subprocess, sys

archive, expected_commit = sys.argv[1], sys.argv[2]
dwarfdump = os.environ["DWARFDUMP"]
otool = os.environ["OTOOL"]
nm = os.environ["NM"]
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

# No absolute path from a home folder of the build machine (issue #311). A user name is shown as
# <name>, so a CI log doesn't repeat it.
home = os.environ.get("HOME", "").rstrip("/")
home_prefixes = [b"/Users/"]
if home and not home.startswith("/Users/"):
    home_prefixes.append(home.encode() + b"/")
home_path = re.compile(b"(?:" + b"|".join(re.escape(p) for p in home_prefixes) + b")[^\\x00-\\x1f\\x7f]*")
paths_checked = 0
def check_paths(binary):
    global paths_checked
    relative = os.path.relpath(binary, archive)
    try:
        with open(binary, "rb") as handle:
            data = handle.read()
    except OSError as error:
        failures.append(f"{relative}: can't be read for build machine paths ({error})")
        return
    paths_checked += 1
    found = sorted(set(home_path.findall(data)))
    if found:
        example = re.sub(r"^/Users/[^/]*", "/Users/<name>", found[0].decode("utf-8", "replace"))
        if home and not home.startswith("/Users/"):
            example = example.replace(home, "<home>")
        failures.append(f"{relative}: holds {len(found)} absolute path(s) from a home folder of the build "
                        f"machine, for example {example} (issue #311)")

# Required-reason APIs (issue #314; Apple, "Describing use of required reason API"): the symbols
# and selectors that mark each category, and the reasons Apple lists for it.
reason_symbols = {
    "_stat": {"FileTimestamp"}, "_fstat": {"FileTimestamp"}, "_fstatat": {"FileTimestamp"},
    "_lstat": {"FileTimestamp"}, "_stat64": {"FileTimestamp"}, "_fstat64": {"FileTimestamp"},
    "_lstat64": {"FileTimestamp"},
    "_getattrlist": {"FileTimestamp", "DiskSpace"}, "_getattrlistbulk": {"FileTimestamp"},
    "_fgetattrlist": {"FileTimestamp", "DiskSpace"}, "_getattrlistat": {"FileTimestamp", "DiskSpace"},
    "_NSFileCreationDate": {"FileTimestamp"}, "_NSFileModificationDate": {"FileTimestamp"},
    "_NSURLContentModificationDateKey": {"FileTimestamp"}, "_NSURLCreationDateKey": {"FileTimestamp"},
    "_statfs": {"DiskSpace"}, "_statvfs": {"DiskSpace"}, "_fstatfs": {"DiskSpace"}, "_fstatvfs": {"DiskSpace"},
    "_statfs64": {"DiskSpace"}, "_fstatfs64": {"DiskSpace"},
    "_NSFileSystemFreeSize": {"DiskSpace"}, "_NSFileSystemSize": {"DiskSpace"},
    "_NSURLVolumeAvailableCapacityKey": {"DiskSpace"},
    "_NSURLVolumeAvailableCapacityForImportantUsageKey": {"DiskSpace"},
    "_NSURLVolumeAvailableCapacityForOpportunisticUsageKey": {"DiskSpace"},
    "_NSURLVolumeTotalCapacityKey": {"DiskSpace"},
    "_mach_absolute_time": {"SystemBootTime"},
    "_OBJC_CLASS_$_NSUserDefaults": {"UserDefaults"},
}
reason_selectors = {
    b"systemUptime": "SystemBootTime", b"activeInputModes": "ActiveKeyboards",
    b"fileModificationDate": "FileTimestamp",
}
reason_codes = {
    "FileTimestamp": {"DDA9.1", "C617.1", "3B52.1", "0A2A.1"},
    "SystemBootTime": {"35F9.1", "8FFB.1", "3D61.1"},
    "DiskSpace": {"85F4.1", "E174.1", "7D9E.1", "B728.1"},
    "ActiveKeyboards": {"3EC4.1", "54BD.1"},
    "UserDefaults": {"CA92.1", "1C8F.1", "C56D.1", "AC6B.1"},
}
prefix = "NSPrivacyAccessedAPICategory"
reasons_checked = 0
def check_reasons(bundle, binary):
    global reasons_checked
    relative = os.path.relpath(bundle, archive)
    try:
        out = subprocess.run([nm, "-u", "-arch", "all", binary], capture_output=True, text=True, check=True).stdout
        with open(binary, "rb") as handle:
            data = handle.read()
    except (OSError, subprocess.CalledProcessError) as error:
        failures.append(f"{os.path.relpath(binary, archive)}: nm -u failed ({error})")
        return
    used = {}
    for symbol in set(out.split()):
        for category in reason_symbols.get(symbol, ()):
            used.setdefault(category, set()).add(symbol.lstrip("_"))
    for selector, category in reason_selectors.items():
        if re.search(b"(?<![A-Za-z0-9_:])" + selector + b"\\x00", data):
            used.setdefault(category, set()).add(selector.decode())
    declared = {}
    manifest = os.path.join(bundle, "PrivacyInfo.xcprivacy")
    if os.path.isfile(manifest):
        try:
            with open(manifest, "rb") as handle:
                types = plistlib.load(handle).get("NSPrivacyAccessedAPITypes", [])
            for entry in types:
                declared[entry["NSPrivacyAccessedAPIType"]] = entry.get("NSPrivacyAccessedAPITypeReasons", [])
        except (OSError, plistlib.InvalidFileException, AttributeError, KeyError, TypeError) as error:
            failures.append(f"{relative}/PrivacyInfo.xcprivacy: can't be read ({error})")
            return
    elif used:
        failures.append(f"{relative}: no PrivacyInfo.xcprivacy, but its binary uses " +
                        ", ".join(f"{c} ({', '.join(sorted(used[c]))})" for c in sorted(used)))
        return
    reasons_checked += 1
    for category in sorted(used):
        if prefix + category not in declared:
            failures.append(f"{relative}: uses {', '.join(sorted(used[category]))}, but its privacy manifest "
                            f"doesn't declare {prefix}{category}")
    for name, reasons in sorted(declared.items()):
        category = name[len(prefix):] if name.startswith(prefix) else name
        if category not in reason_codes:
            failures.append(f"{relative}: its privacy manifest declares {name}, not a required-reason category")
            continue
        if category not in used:
            failures.append(f"{relative}: its privacy manifest declares {name}, but its binary doesn't use it")
        wrong = [r for r in reasons if r not in reason_codes[category]] if isinstance(reasons, list) else [repr(reasons)]
        if not reasons or wrong:
            failures.append(f"{relative}: {name} needs reasons from Apple's list for it, not "
                            f"{', '.join(map(str, wrong)) or 'none'}")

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
        check_paths(binary)
        check_reasons(bundle, binary)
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
        check_paths(binary)
        check_reasons(framework, binary)
        missing = sorted(uuids(binary) - dsym_uuids)
        if missing:
            failures.append(f"{relative}: no dSYM in dSYMs/ for UUID {', '.join(missing)}")

resource_bundles = 0
for directory, subdirectories, names in os.walk(app):
    subdirectories.sort()
    for name in subdirectories:
        bundle = os.path.join(directory, name)
        if not name.endswith(".bundle") or not os.path.exists(os.path.join(bundle, "Info.plist")):
            continue
        resource_bundles += 1
        named = (read_plist(bundle) or {}).get("CFBundleExecutable")
        if named is not None:
            failures.append(f"{os.path.relpath(bundle, archive)}: names a CFBundleExecutable ({named!r}), but a "
                            "resource bundle holds no code; App Store Connect refuses it (error 90535)")
    for name in sorted(names):
        if name.endswith(".dylib"):
            check_links(os.path.join(directory, name))
            check_paths(os.path.join(directory, name))

for failure in failures:
    print(f"check archive: {failure}")
if failures:
    sys.exit(1)
print(f"check archive: {len(bundles)} bundle(s) record commit {next(iter(commits))}, unmodified"
      + ("" if expected_commit else " (no --commit given: not compared with a commit)"))
print(f"check archive: {checked} embedded framework(s) match their bundle's MinimumOSVersion and have dSYMs")
print(f"check archive: {resource_bundles} resource bundle(s) name no executable")
print(f"check archive: {linked_checked} binary(ies) link no AI or machine-learning framework")
print(f"check archive: {paths_checked} binary(ies) hold no absolute path from a home folder")
print(f"check archive: {reasons_checked} bundle(s) and framework(s) declare exactly the required-reason APIs they use")
PY
