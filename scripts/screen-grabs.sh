#!/usr/bin/env bash
# This branch only: takes the pictures of ScreenGrabsUITests (or the watch's tests) on one new Simulator.
set -euo pipefail
here=$PWD
mkdir -p products grabs/raw
scripts/wait-for-simulator-runtimes.sh || true
# The device type by its name, or the only one that contains it.
type=$(xcrun simctl list devicetypes -j | python3 -I -c '
import json, sys
want = sys.argv[1].lower()
types = json.load(sys.stdin)["devicetypes"]
found = [t for t in types if t["name"].lower() == want] or [t for t in types if want in t["name"].lower()]
if not found:
    sys.exit("error: no device type " + want + " among: " + ", ".join(t["name"] for t in types))
print(found[-1]["identifier"])' "$TYPE")
# The newest runtime that can run this device type: iPhone Duo has a runtime of its own.
runtime=$(xcrun simctl list runtimes -j | python3 -I -c '
import json, sys
platform, device = sys.argv[1:]
found = [r for r in json.load(sys.stdin)["runtimes"] if r["isAvailable"] and r["platform"] == platform
         and device in [t["identifier"] for t in r.get("supportedDeviceTypes", [])]]
if not found:
    sys.exit("error: no runtime for " + device)
print(max(found, key=lambda r: [int(x) for x in r["version"].split(".")])["identifier"])' "$PLATFORM" "$type")
udid=$(xcrun simctl create "Grab $ID" "$type" "$runtime")
echo "$ID: $type on $runtime, $udid"
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b >/dev/null
only=()
if [[ $PLATFORM == watchOS ]]; then
  tar -xzf watch.tgz -C products
  for t in $TESTS; do only+=("-only-testing:NopeWatchUITests/NopeWatchUITests/$t"); done
else
  tar -xzf phone.tgz -C products
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularMode active --cellularBars 4 --dataNetwork wifi || true
  xcrun simctl ui "$udid" appearance dark
  xcrun simctl ui "$udid" content_size large
  still=$here/store/screenshots/source/viewfinder-creek.heic
  stills=$here/stills
  mkdir -p "$stills"
  width=$(sips -g pixelWidth "$still" | awk '/pixelWidth/{print $2}')
  height=$(sips -g pixelHeight "$still" | awk '/pixelHeight/{print $2}')
  crop() { sips -s format jpeg -c "$2" "$1" "$still" --out "$stills/$3.jpg" >/dev/null; }
  sips -s format jpeg "$still" --out "$stills/photo.jpg" >/dev/null
  crop $((height * 9 / 16)) "$height" video
  crop "$width" $((width * 3 / 4)) photo-wide
  crop "$width" $((width * 9 / 16)) video-wide
  # An iPhone held sideways keeps its interface upright, so the camera's picture lies on its side.
  for kind in photo video; do sips -r 90 "$stills/$kind-wide.jpg" --out "$stills/$kind-sideways.jpg" >/dev/null; done
  sips -g pixelWidth -g pixelHeight "$stills"/*.jpg
  export TEST_RUNNER_NOPE_GRAB_STILLS=$stills
  if [[ -z $TESTS ]]; then TESTS=$(grep -oE 'testGrab[0-9A-Za-z]+' App/NopeAppUITests/ScreenGrabsUITests.swift | sort -u); fi
  for t in $TESTS; do only+=("-only-testing:NopeAppUITests/NopeAppUITests/$t"); done
fi
if [[ $ID == *duo-open* ]]; then
  scripts/open-duo.sh "$here/grabs" "$udid" "Grab $ID"
  export TEST_RUNNER_NOPE_GRAB_OPEN=1
fi
run=$(find products -maxdepth 1 -name '*.xctestrun' | head -1)
status=0
xcodebuild test-without-building -xctestrun "$run" -destination "id=$udid" -parallel-testing-enabled NO \
  -resultBundlePath result.xcresult "${only[@]}" >grabs/log.txt 2>&1 || status=$?
grep -E "error: -\[|Test Case .*(passed|failed)|Grab [0-9]" grabs/log.txt | tail -150 || true
xcrun xcresulttool export attachments --path result.xcresult --output-path grabs/raw
ls grabs/raw | wc -l
echo "xcodebuild: $status"
