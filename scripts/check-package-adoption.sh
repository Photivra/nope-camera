#!/usr/bin/env bash
# What an outside project relies on when it adopts the package (docs/PACKAGE.md, "Dependencies"
# and "The checks"). Seconds, no build, no network.
#
#   scripts/check-package-adoption.sh [root]
#
# <root> is the repository root by default. It fails when:
# 1. a Package.resolved in the repository pins a different package, version or revision than the
#    root Package.resolved, so the app, the example app, the outside-consumer project and the
#    package's tests build with the same tested versions;
# 2. a dependency in Package.swift is required by an exact version, a branch or a revision (an
#    exact requirement conflicts with other packages in an app's graph), its range doesn't hold
#    the tested version, or its lower bound is below the version in
#    security/dependency-floors.txt, which keeps each dependency at or above the version that
#    fixes its published advisories (issue #409);
# 3. THIRD_PARTY.md doesn't name a pinned package with its tested version;
# 4. the quick start in docs/BUILDING-YOUR-OWN-CAMERA.md differs from the copy the
#    outside-consumer project compiles
#    (Tools/PackageConsumer/Sources/PackageConsumer/QuickStart.swift);
# 5. .spi.yml is larger than the Swift Package Index reads (1,500 bytes) or its documentation
#    targets aren't the package's library products;
# 6. docs/UPGRADING.md has no section for the version in Config/Base.xcconfig, from 1.3 on;
# 7. a Swift sample in the guide, or in its short form in NopeCore's documentation, isn't a run of
#    whole lines of one Swift file in Examples/ or Tools/PackageConsumer/, which CI compiles. The
#    indentation may differ, and a line "// …" in a sample stands for lines left out;
# 8. docs/PACKAGE.md's list of the stable tier's top-level declarations, or a module's count, isn't
#    what scripts/package-api-baseline.txt records.
set -euo pipefail

root="${1:-.}"
[[ -d $root ]] || { echo "check-package-adoption: no such directory: $root" >&2; exit 2; }

python3 -I - "$root" <<'PY'
import json, os, re, sys

root = sys.argv[1]
failures = []


def read(path):
    try:
        with open(os.path.join(root, path), encoding="utf-8") as handle:
            return handle.read()
    except OSError:
        failures.append(f"missing: {path}")
        return ""


def number(text):
    return tuple(int(part) for part in text.split("."))


# 1. Every Package.resolved pins what the root one pins.
def pins(path):
    try:
        entries = json.loads(read(path) or "{}").get("pins", [])
        return {p["identity"]: (p["location"], p["state"]["revision"], p["state"]["version"]) for p in entries}
    except (ValueError, KeyError, TypeError):
        failures.append(f"{path} can't be read as a Package.resolved with a version for each pin")
        return {}


skipped = {".build", ".git", "_site", "node_modules", "build"}
resolved = []
for folder, names, files in os.walk(root):
    names[:] = [n for n in names if n not in skipped and not n.startswith("DerivedData")]
    if "Package.resolved" in files:
        resolved.append(os.path.relpath(os.path.join(folder, "Package.resolved"), root))
tested = pins("Package.resolved")
for path in sorted(resolved):
    if path != "Package.resolved" and pins(path) != tested:
        failures.append(f"{path} pins other packages, versions or revisions than Package.resolved")
consumer = "Tools/PackageConsumer/Package.resolved"
if consumer not in resolved:
    failures.append(f"missing: {consumer} (the outside-consumer project would build with the newest versions)")

# 2. Package.swift: ranges that hold the tested version and stay at or above each floor.
manifest = re.sub(r"(?m)^[ \t]*//.*$", "", read("Package.swift"))
floors = {}
for line in read("security/dependency-floors.txt").splitlines():
    fields = line.split()
    if fields and not fields[0].startswith("#"):
        floors[fields[0]] = fields[1]
version = r'"(\d+\.\d+\.\d+)"'
declared = re.findall(r'\.package\(\s*url:\s*"([^"]+)"\s*,((?:[^()]|\([^()]*\))*)\)', manifest)
if not declared:
    failures.append("Package.swift declares no dependency by its address")
for address, requirement in declared:
    identity = re.sub(r"\.git$", "", address.rstrip("/").rsplit("/", 1)[-1]).lower()
    requirement = " ".join(requirement.split())
    major = re.fullmatch(rf"(?:from:\s*{version}|\.upToNextMajor\(from:\s*{version}\))", requirement)
    minor = re.fullmatch(rf"\.upToNextMinor\(from:\s*{version}\)", requirement)
    span = re.fullmatch(rf"{version}\s*\.\.<\s*{version}", requirement)
    if major:
        lower = number(major.group(1) or major.group(2))
        upper = (lower[0] + 1, 0, 0)
    elif minor:
        lower = number(minor.group(1))
        upper = (lower[0], lower[1] + 1, 0)
    elif span:
        lower, upper = number(span.group(1)), number(span.group(2))
    else:
        failures.append(f"Package.swift requires {identity} by '{requirement}': use a version range (from:, .upToNextMinor(from:) or a half-open range)")
        continue
    if identity not in tested:
        failures.append(f"Package.resolved has no pin for {identity}")
    elif not lower <= number(tested[identity][2]) < upper:
        failures.append(f"Package.swift's range for {identity} doesn't hold the tested version {tested[identity][2]}")
    if identity not in floors:
        failures.append(f"security/dependency-floors.txt has no line for {identity}")
    elif lower < number(floors[identity]):
        failures.append(f"Package.swift allows {identity} below {floors[identity]} (security/dependency-floors.txt)")

# 3. THIRD_PARTY.md names each pinned package with its tested version.
third_party = read("THIRD_PARTY.md")
for identity, (_, _, tested_version) in sorted(tested.items()):
    row = re.search(rf"(?mi)^\|\s*{re.escape(identity)}\b[^|]*\|\s*([^|]*)\|", third_party)
    if not row or not re.match(rf"{re.escape(tested_version)}(\s|$)", row.group(1).strip()):
        failures.append(f"THIRD_PARTY.md doesn't list {identity} at {tested_version} (Package.resolved)")

# 4. The guide's quick start is the compiled copy.
def between(text, start, end, name):
    match = re.search(rf"(?ms)^{re.escape(start)}[ \t]*\n(.*?)^{re.escape(end)}[ \t]*$", text)
    if not match:
        failures.append(f"{name} has no '{start}' … '{end}' part")
    return match.group(1) if match else ""


compiled_path = "Tools/PackageConsumer/Sources/PackageConsumer/QuickStart.swift"
compiled = between(read(compiled_path), "// quick-start:begin", "// quick-start:end", compiled_path)
guide_path = "docs/BUILDING-YOUR-OWN-CAMERA.md"
# The guide is also a page of the site, whose build refuses HTML comments, so the code is found by its
# heading: the first Swift block under "## Quick start".
shown = re.search(r"(?ms)^## Quick start\n(.*?)(?=^## |\Z)", read(guide_path))
fence = re.search(r"(?ms)^```swift\n(.*?)^```$", shown.group(1)) if shown else None
if not shown:
    failures.append(f"{guide_path} has no 'Quick start' section")
elif compiled and (not fence or fence.group(1) != compiled):
    failures.append(f"{guide_path}'s quick start differs from {compiled_path}: copy the lines between its markers into the guide's section")

# 5. .spi.yml: within the Swift Package Index's size limit, documenting every library product.
spi = read(".spi.yml")
if len(spi.encode("utf-8")) > 1500:
    failures.append(".spi.yml is larger than 1,500 bytes, the most the Swift Package Index reads")
products = re.findall(r'\.library\(\s*name:\s*"([^"]+)"', manifest)
targets = re.search(r"documentation_targets:\s*\[([^\]]*)\]", spi)
documented = [name.strip() for name in targets.group(1).split(",")] if targets else []
if spi and sorted(documented) != sorted(products):
    failures.append(f".spi.yml's documentation_targets {documented} aren't Package.swift's library products {products}")

# 6. The upgrade guide has a section for the version being built, from 1.3 on.
marketing = re.search(r"(?m)^MARKETING_VERSION\s*=\s*(\d+)\.(\d+)\.\d+\s*$", read("Config/Base.xcconfig"))
if not marketing:
    failures.append("Config/Base.xcconfig has no MARKETING_VERSION")
elif (int(marketing.group(1)), int(marketing.group(2))) > (1, 2):
    name = f"{marketing.group(1)}.{marketing.group(2)}"
    if not re.search(rf"(?m)^## .* to {re.escape(name)}\s*$", read("docs/UPGRADING.md")):
        failures.append(f"docs/UPGRADING.md has no section '## … to {name}' for this version")

# 7. Each Swift sample of the guide is copied from a file that CI compiles.
def stripped(text):
    return [line.strip() for line in text.splitlines()]


sources = []
for top in ("Examples", "Tools/PackageConsumer"):
    for folder, names, files in os.walk(os.path.join(root, top)):
        names[:] = [n for n in names if n not in skipped and not n.startswith("DerivedData")]
        for name in files:
            if name.endswith(".swift"):
                sources.append(stripped(read(os.path.relpath(os.path.join(folder, name), root))))


def is_copied(part):
    return any(lines[start:start + len(part)] == part
               for lines in sources for start in range(len(lines) - len(part) + 1))


for path in (guide_path, "Sources/NopeCore/NopeCore.docc/BuildingYourOwnCamera.md"):
    text = read(path)
    for sample in re.finditer(r"(?ms)^```swift\n(.*?)^```$", text):
        first = text.count("\n", 0, sample.start()) + 2
        parts, part = [], []
        for line in stripped(sample.group(1)) + ["// …"]:
            if line == "// …":
                parts.append(part)
                part = []
            else:
                part.append(line)
        if not all(is_copied(part) for part in parts if part):
            failures.append(f"{path}:{first}: this sample isn't copied from a Swift file in Examples/ or Tools/PackageConsumer/")

# 8. PACKAGE.md lists the stable tier's top-level declarations.
stable = {}
for line in read("scripts/package-api-baseline.txt").splitlines():
    fields = line.split("\t")
    if len(fields) == 3 and fields[0] != "Package.swift" and "/" not in fields[1] and not fields[2].startswith(":"):
        stable.setdefault(fields[0], set()).add(fields[1])
section = re.search(r"(?ms)^### The stable tier, by top-level declaration\n(.*?)(?=^##|\Z)", read("docs/PACKAGE.md"))
listed = {}
for module, count, names in re.findall(r"(?m)^- \*\*(\w+)\*\* \((\d+)\): (.*)$", section.group(1) if section else ""):
    listed[module] = (int(count), set(re.findall(r"`([^`]+)`", names)))
for module in sorted(stable.keys() | listed.keys()):
    count, names = listed.get(module, (0, set()))
    recorded = stable.get(module, set())
    if names != recorded:
        failures.append(f"docs/PACKAGE.md's stable tier of {module}: missing {sorted(recorded - names)}, not stable {sorted(names - recorded)}")
    elif count != len(recorded):
        failures.append(f"docs/PACKAGE.md says {module} has {count} stable top-level declarations; it has {len(recorded)}")

for failure in failures:
    print(f"check-package-adoption: {failure}")
sys.exit(1 if failures else 0)
PY
