#!/usr/bin/env bash
# Captures the user manual's pictures (docs/design/manual-1.1.md, sections 11.2 and 20.5;
# docs/TESTING.md, "The manual's pictures"). It runs the picture tests (ManualShotsUITests.swift
# on the iPhone Simulator, ManualShotsWatchUITests.swift on the watch Simulator), exports their
# attachments from the result bundles, checks each test's `shows` and `whole` against
# manual/shots.json, crops each picture, removes its metadata, and writes:
#
#   manual/shots/<name>.png                               the lossless crop
#   Sources/NopeUI/Resources/Manual/images/<name>.heic    the app's copy (sips, 780 pixels wide
#                                                         for a full-width iPhone crop, never enlarged)
#   manual/shots/manifest.json                            each file's SHA-256, crop and HEIC quality, and
#                                                         the app version
#   <work>/review.html                                    each picture at the reader's size, for the
#                                                         look of 20.5, rule 4 (not committed)
#
#   scripts/capture-manual-shots.sh [--only name,name] [--out DIR] [--dry-run] [--still PATH]
#        [--device NAME] [--watch NAME] [--os VERSION] [--watch-os VERSION]
#        [--derived DIR] [--skip-build] [--work DIR] [--quality PERCENT]
#
#   --only      the pictures to capture (names of shots.json); all by default
#   --out DIR   write the folders above under DIR, not into the repository (a trial)
#   --dry-run   run the tests and check every crop against its capture; write nothing
#   --still     the still for the viewfinder (-NopeSimulatedViewfinderImage); by default the
#               store's still, store/screenshots/source/viewfinder-creek.heic; --still none
#               shows the simulated picture
#   --device, --watch, --os, --watch-os
#               the Simulators, by name (default: the models of shots.json, iOS and watchOS 27.2);
#               each must be the model shots.json names
#   --derived   the DerivedData folder (default <work>/DerivedData)
#   --skip-build  use the build already in --derived
#   --work      where the result bundles, the exported attachments and review.html go
#               (default a new temporary folder)
#   --quality   the HEIC quality sips starts at, in percent (default 70). A copy over the 60 KB
#               budget is written again 5 lower, then 1 lower once within 10% of the budget, down
#               to 20, at the same width; one still over 60 KB at 20 fails the capture (crop it
#               tighter; the budget is not raised). The quality used is in the manifest.
#
# Run it on an idle Mac after the last change to a pictured screen, then scripts/check-manual.sh.
# It exits non-zero when a picture asked for was not captured, or its test failed.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
only='' out='' dry=0 still='' device='' watch='' os=27.2 watch_os=27.2 derived='' skip_build=0 work='' quality=70
usage() { sed -n '16,20p' "$0" >&2; exit 2; }
while [[ $# -gt 0 ]]; do
  case $1 in
    --only) only=${2:?}; shift 2 ;;
    --out) out=${2:?}; shift 2 ;;
    --dry-run) dry=1; shift ;;
    --still) still=${2:?}; shift 2 ;;
    --device) device=${2:?}; shift 2 ;;
    --watch) watch=${2:?}; shift 2 ;;
    --os) os=${2:?}; shift 2 ;;
    --watch-os) watch_os=${2:?}; shift 2 ;;
    --derived) derived=${2:?}; shift 2 ;;
    --skip-build) skip_build=1; shift ;;
    --work) work=${2:?}; shift 2 ;;
    --quality) quality=${2:?}; shift 2 ;;
    *) usage ;;
  esac
done
[[ $quality =~ ^[0-9]+$ && $quality -ge 1 && $quality -le 100 ]] || { echo "error: --quality is 1 to 100" >&2; exit 2; }
[[ -n $still ]] || still=$root/store/screenshots/source/viewfinder-creek.heic
[[ $still != none ]] || still=''
if [[ -n $still ]]; then
  [[ -f $still ]] || { echo "error: the still $still is not a file" >&2; exit 2; }
  still=$(cd "$(dirname "$still")" && pwd)/$(basename "$still")
fi
work=${work:-$(mktemp -d "${TMPDIR:-/tmp}/manual-shots.XXXXXX")}
mkdir -p "$work"
work=$(cd "$work" && pwd)
derived=${derived:-$work/DerivedData}
dest=${out:-$root}
if [[ -n $out ]]; then mkdir -p "$out"; dest=$(cd "$out" && pwd); fi

# The pictures asked for, by device, and the Simulator models shots.json names.
plan=$(python3 -I - "$root/manual/shots.json" "$only" <<'PY'
import json, shlex, sys
shots = json.load(open(sys.argv[1]))
wanted = [n for n in sys.argv[2].split(",") if n] or list(shots["shots"])
unknown = [n for n in wanted if n not in shots["shots"]]
if unknown:
    sys.exit("error: not in manual/shots.json: " + ", ".join(unknown))
for kind in ("iphone", "watch"):
    names = [n for n in wanted if shots["shots"][n]["device"] == kind]
    print(f"{kind}_names=" + shlex.quote(",".join(names)))
    print(f"{kind}_model=" + shlex.quote(shots["devices"].get(kind, "").split(",")[0].strip()))
PY
)
eval "$plan"
device=${device:-$iphone_model}
watch=${watch:-$watch_model}

echo "Work folder: $work"
[[ -n $still ]] || echo "note: no --still: the pictures show the simulated picture, not the store's still"

# The udid of a Simulator by name and OS, which must be the model shots.json names.
udid_of() { # udid_of <name> <platform: iOS|watchOS> <os> <model>
  xcrun simctl list devices available -j | python3 -I -c '
import json, subprocess, sys
name, platform, version, model = sys.argv[1:5]
types = {t["identifier"]: t["name"] for t in json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devicetypes", "-j"]))["devicetypes"]}
prefix = "com.apple.CoreSimulator.SimRuntime.%s-%s" % (platform, version.replace(".", "-"))
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if runtime == prefix or runtime.startswith(prefix + "-"):
        for device in devices:
            if device["name"] == name:
                kind = types.get(device["deviceTypeIdentifier"], device["deviceTypeIdentifier"])
                if kind != model:
                    sys.exit(f"error: {name} is a {kind}; manual/shots.json takes pictures on a {model}")
                print(device["udid"]); sys.exit()
sys.exit(f"error: no {platform} {version} Simulator named {name}")
' "$1" "$2" "$3" "$4"
}

# The capture settings of shots.json on a booted Simulator: the status bar at 9:41 with a full
# battery, the dark appearance and the default text size. Undone by restore.
capture_settings() { # capture_settings <udid>
  xcrun simctl bootstatus "$1" -b >/dev/null
  xcrun simctl status_bar "$1" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularMode active --cellularBars 4 --dataNetwork wifi 2>/dev/null \
    || xcrun simctl status_bar "$1" override --time 9:41 2>/dev/null || true
  xcrun simctl ui "$1" appearance dark 2>/dev/null || true
  xcrun simctl ui "$1" content_size large 2>/dev/null || true
}
restore() { # restore <udid>
  xcrun simctl status_bar "$1" clear 2>/dev/null || true
  xcrun simctl ui "$1" appearance light 2>/dev/null || true
}

# Runs one device's picture tests; failures are reported, and the pictures that passed are used.
failed_tests=0
run_tests() { # run_tests <scheme> <udid> <target/class> <names> <result bundle>
  local scheme=$1 udid=$2 class=$3 names=$4 result=$5 args=() name test
  IFS=, read -r -a list <<<"$names"
  for name in "${list[@]}"; do
    test=testManualShot$(python3 -I -c 'import sys; print("".join(p.capitalize() for p in sys.argv[1].split("-")))' "$name")
    args+=("-only-testing:$class/$test")
  done
  rm -rf "$result"
  if ! TEST_RUNNER_NOPE_MANUAL_STILL="$still" xcodebuild test-without-building -project "$root/App/NopeCamera.xcodeproj" \
      -scheme "$scheme" -destination "id=$udid" -derivedDataPath "$derived" -resultBundlePath "$result" \
      CODE_SIGNING_ALLOWED=NO "${args[@]}" >"$result.log" 2>&1; then
    failed_tests=1
    echo "warning: some $scheme picture tests failed; see $result.log" >&2
    grep -E "error: -\[|Test Case .* failed" "$result.log" | head -40 >&2 || true
  fi
  [[ -d $result ]] || return 0
  mkdir -p "$work/attachments"
  xcrun xcresulttool export attachments --path "$result" --output-path "$work/attachments/$scheme" >/dev/null
}

cd "$root"
if [[ -n $iphone_names ]]; then
  phone=$(udid_of "$device" iOS "$os" "$iphone_model")
  if ((!skip_build)); then
    echo "Building the app and its UI tests"
    xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeApp -destination "id=$phone" \
      -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO >"$work/build-iphone.log" 2>&1 \
      || { echo "error: the build failed; see $work/build-iphone.log" >&2; exit 1; }
  fi
  # Boots it and launches the app once, so no test waits for a first launch.
  app=$(find "$derived/Build/Products" -maxdepth 2 -path '*-iphonesimulator/*.app' ! -name '*-Runner.app' | head -1)
  "$root/scripts/prepare-simulator.sh" "platform=iOS Simulator,name=$device,OS=$os" "$app" -NopeSimulatedCamera allow >/dev/null
  capture_settings "$phone"
  trap 'restore "$phone"' EXIT
  echo "Running the iPhone picture tests on $device"
  run_tests NopeApp "$phone" NopeAppUITests/NopeAppUITests "$iphone_names" "$work/iphone.xcresult"
  restore "$phone"
fi
if [[ -n $watch_names ]]; then
  watch_udid=$(udid_of "$watch" watchOS "$watch_os" "$watch_model")
  if ((!skip_build)); then
    echo "Building the watch app and its UI tests"
    xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeWatch -destination "id=$watch_udid" \
      -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO >"$work/build-watch.log" 2>&1 \
      || { echo "error: the watch build failed; see $work/build-watch.log" >&2; exit 1; }
  fi
  "$root/scripts/prepare-simulator.sh" "platform=watchOS Simulator,name=$watch,OS=$watch_os" \
    "$derived/Build/Products/Debug-watchsimulator/NopeWatch.app" -NopeSimulatedPhone ready >/dev/null
  capture_settings "$watch_udid"
  trap 'restore "$watch_udid"' EXIT
  echo "Running the watch picture tests on $watch"
  run_tests NopeWatch "$watch_udid" NopeWatchUITests/NopeWatchUITests "$watch_names" "$work/watch.xcresult"
  restore "$watch_udid"
fi
trap - EXIT

# Crops, strips, encodes and records each picture (or, with --dry-run, only checks the crops).
status=0
python3 -I - "$root" "$dest" "$work" "$iphone_names,$watch_names" "$dry" "$quality" <<'PY' || status=1
import glob, hashlib, html, json, os, re, struct, subprocess, sys, zlib
root, dest, work, names, dry, quality = sys.argv[1], sys.argv[2], sys.argv[3], [n for n in sys.argv[4].split(",") if n], sys.argv[5] == "1", int(sys.argv[6])
PICTURE_BYTES_MAX = 60 * 1024  # each app copy (manual_tool.py's PICTURE_BYTES_MAX; owner only, never raised here)
QUALITY_FLOOR = 20
shots = json.load(open(os.path.join(root, "manual/shots.json")))["shots"]
APP_IMAGES = "Sources/NopeUI/Resources/Manual/images"
# The app's copy: 780 pixels for a full-width iPhone crop (two pixels a point of the widest
# phone column, design 11.2); narrower crops keep the same scale; nothing is enlarged.
APP_WIDTH = 780
# The PNG chunks kept: the image and its color. Text, dates and every other chunk go.
KEEP = {b"IHDR", b"PLTE", b"IDAT", b"IEND", b"tRNS", b"sRGB", b"iCCP", b"gAMA", b"cHRM"}

def png_chunks(data):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    at = 8
    while at < len(data):
        length, kind = struct.unpack(">I4s", data[at:at + 8])
        yield kind, data[at:at + 12 + length]
        at += 12 + length

def png_size(data):
    for kind, chunk in png_chunks(data):
        if kind == b"IHDR":
            return struct.unpack(">II", chunk[8:16])

def stripped(data):
    return data[:8] + b"".join(chunk for kind, chunk in png_chunks(data) if kind in KEEP)

# The exported attachments: each test's "manual-shot.<name>.png" and ".json".
found = {}
for manifest in glob.glob(os.path.join(work, "attachments", "*", "manifest.json")):
    folder = os.path.dirname(manifest)
    for test in json.load(open(manifest)):
        for item in test.get("attachments", []):
            # xcresulttool names it "manual-shot.<name>.png_0_<UUID>.png" or without the inner extension.
            match = re.match(r"manual-shot\.([a-z0-9-]+?)(\.png|\.json)?_\d+_", item.get("suggestedHumanReadableName", ""))
            kind = os.path.splitext(item.get("exportedFileName", ""))[1].lstrip(".")
            if match and kind in ("png", "json"):
                found.setdefault(match.group(1), {})[kind] = os.path.join(folder, item["exportedFileName"])

problems, written, sizes = [], [], {}
manifest_path = os.path.join(dest, "manual/shots/manifest.json")
try:
    manifest = json.load(open(manifest_path))
except (OSError, ValueError):
    manifest = {"shots": {}}
version = re.search(r"^MARKETING_VERSION\s*=\s*(\S+)", open(os.path.join(root, "Config/Base.xcconfig")).read(), re.M).group(1)
for name in names:
    files = found.get(name, {})
    if set(files) != {"png", "json"}:
        problems.append(f"{name}: not captured (its test failed or didn't run)")
        continue
    record = json.load(open(files["json"]))
    entry = shots[name]
    if record.get("shows") != entry.get("shows"):
        problems.append(f"{name}: the test shows {record.get('shows')}, shots.json {entry.get('shows')}")
    if record.get("whole") != entry.get("whole"):
        problems.append(f"{name}: the test's whole is {record.get('whole')!r}, shots.json's {entry.get('whole')!r}")
    if record.get("device") != entry["device"]:
        problems.append(f"{name}: taken on {record.get('device')}, shots.json says {entry['device']}")
    data = open(files["png"], "rb").read()
    width, height = png_size(data)
    scale = width / record["screen"]["width"]
    if abs(height / record["screen"]["height"] - scale) > 0.02:
        problems.append(f"{name}: the capture {width}×{height} is not the screen {record['screen']}")
        continue
    c = record["crop"]
    crop = {"x": round(c["x"] * scale), "y": round(c["y"] * scale), "width": round(c["width"] * scale), "height": round(c["height"] * scale)}
    crop["width"] = min(crop["width"], width - crop["x"])
    crop["height"] = min(crop["height"], height - crop["y"])
    if crop["x"] < 0 or crop["y"] < 0 or crop["width"] <= 0 or crop["height"] <= 0:
        problems.append(f"{name}: the crop {crop} is outside the capture {width}×{height}")
        continue
    if dry:
        print(f"ok   {name}: crop {crop['width']}×{crop['height']} at {crop['x']},{crop['y']} of {width}×{height}")
        continue
    temp = os.path.join(work, "crops")
    os.makedirs(temp, exist_ok=True)
    full = os.path.join(temp, f"{name}.full.png")
    open(full, "wb").write(data)
    cut = os.path.join(temp, f"{name}.cut.png")
    subprocess.run(["sips", "-c", str(crop["height"]), str(crop["width"]), "--cropOffset", str(crop["y"]), str(crop["x"]),
                    full, "--out", cut], check=True, capture_output=True)
    png = stripped(open(cut, "rb").read())
    if png_size(png) != (crop["width"], crop["height"]):
        problems.append(f"{name}: sips cut {png_size(png)}, not {crop['width']}×{crop['height']}")
        continue
    png_path = os.path.join(dest, "manual/shots", f"{name}.png")
    heic_path = os.path.join(dest, APP_IMAGES, f"{name}.heic")
    os.makedirs(os.path.dirname(png_path), exist_ok=True)
    os.makedirs(os.path.dirname(heic_path), exist_ok=True)
    open(png_path, "wb").write(png)
    app_width = max(1, round(crop["width"] * min(1.0, APP_WIDTH / width)))
    # The app's copy fits the 60 KB budget by quality, never by width: from --quality down by 5, then by 1 once
    # the step before was within 10% of the budget, to QUALITY_FLOOR. Still over at the floor is a failure.
    def encode(q):
        subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", str(q), "--resampleWidth", str(app_width),
                        png_path, "--out", heic_path], check=True, capture_output=True)
        return open(heic_path, "rb").read()
    q = quality
    heic = encode(q)
    while len(heic) > PICTURE_BYTES_MAX and q > QUALITY_FLOOR:
        q = max(QUALITY_FLOOR, q - (1 if len(heic) <= PICTURE_BYTES_MAX * 1.1 else 5))
        heic = encode(q)
    if len(heic) > PICTURE_BYTES_MAX:
        problems.append(f"{name}: the app's copy is {len(heic)} bytes at quality {q}, over the {PICTURE_BYTES_MAX // 1024} KB "
                        f"budget at the floor; crop it tighter (the budget is not raised)")
    manifest.setdefault("shots", {})[name] = {"png": hashlib.sha256(png).hexdigest(), "heic": hashlib.sha256(heic).hexdigest(),
                                              "crop": crop, "quality": q}
    sizes[name] = (len(png), len(heic), app_width, round(crop["height"] * app_width / crop["width"]), q)
    written.append(heic_path)

if not dry and written:
    # The HEIC encoder writes only technical tags (its color space, light levels and the source's size); any
    # other metadata fails the capture.
    allowed = {"ColorModel", "ContentLightLevelInfo", "Depth", "Orientation", "PixelHeight", "PixelWidth", "PrimaryImage",
               "ProfileName", "HasAlpha", "{Exif}", "{TIFF}", "{HEIF}"}
    allowed_exif = {"ColorSpace", "PixelXDimension", "PixelYDimension"}
    allowed_tiff = {"Orientation", "TileLength", "TileWidth"}
    swift = os.path.join(work, "properties.swift")
    open(swift, "w").write('''import Foundation
import ImageIO
for path in CommandLine.arguments.dropFirst() {
    let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] ?? [:]
    var keys = properties.keys.map { $0 }
    for (group, value) in properties { if let inner = value as? [String: Any] { keys += inner.keys.map { "\\(group).\\($0)" } } }
    print(path + "\\t" + keys.sorted().joined(separator: ","))
}
''')
    out = subprocess.run(["xcrun", "swift", swift] + written, check=True, capture_output=True, text=True).stdout
    for line in out.splitlines():
        path, keys = line.split("\t")
        for key in filter(None, keys.split(",")):
            group, _, inner = key.partition(".")
            ok = (key in allowed) if not inner else (group == "{Exif}" and inner in allowed_exif) or (group == "{TIFF}" and inner in allowed_tiff) or group == "ContentLightLevelInfo"
            if not ok:
                problems.append(f"{os.path.basename(path)}: metadata {key} is left in the app's copy")
    manifest["appVersion"] = version
    manifest["shots"] = dict(sorted(manifest["shots"].items()))
    open(manifest_path, "w").write(json.dumps(manifest, indent=2) + "\n")
    # The review page (20.5, rule 4): each picture at the size the reader draws it, which is
    # half the app copy's pixels in points.
    rows = []
    for name in names:
        if name not in sizes:
            continue
        entry = shots[name]
        _, heic, w, h, q = sizes[name]
        rows.append(f'''<section><h2>{html.escape(name)} <small>({html.escape(entry.get("topic", ""))}, {heic // 1024} KB, quality {q})</small></h2>
<img src="{html.escape(os.path.join(dest, "manual/shots", name + ".png"))}" width="{w // 2}" alt="">
<p><b>State.</b> {html.escape(entry["state"])}<br><b>Crop.</b> {html.escape(entry["crop"])}<br><b>Shows.</b> {html.escape(", ".join(entry["shows"]))}</p>
<p>1. Is the thing the step names the most prominent thing in the picture? 2. Can its label be read at arm's length on the smallest supported iPhone? 3. Does it make its point with the caption covered?</p></section>''')
    open(os.path.join(work, "review.html"), "w").write("<!doctype html><meta charset=utf-8><title>Manual pictures</title>"
        "<style>body{background:#000;color:#ddd;font:15px -apple-system;max-width:420px;margin:2em auto}img{display:block;border:1px solid #333}</style>"
        + "\n".join(rows))
    total = sum(s[1] for s in sizes.values())
    for name, (png_bytes, heic_bytes, w, h, q) in sizes.items():
        print(f"{name}: PNG {png_bytes // 1024} KB, HEIC {heic_bytes // 1024} KB ({heic_bytes} bytes) at {w}×{h}, "
              f"quality {q}{' (the floor)' if q == QUALITY_FLOOR else ''}")
    print(f"{len(sizes)} picture(s) written to {dest}; app copies {total // 1024} KB in all; review: {os.path.join(work, 'review.html')}")
for problem in problems:
    print("error: " + problem, file=sys.stderr)
sys.exit(1 if problems else 0)
PY
if ((failed_tests)); then status=1; fi
exit $status
