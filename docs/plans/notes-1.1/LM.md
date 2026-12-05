# Group LM: Light Meter (#184)

Branch `n110-LM`, from `int-1.1.0` at `69d2a0b` (group S merged). Plan: [1.1.0.md](../1.1.0.md), 3.58, 4.5 (R16), 5.4c, 5.9 (LM's row), 5.10, section 6's row for #184, decision 59 (built, on, opened from Pro Tools, no tile in Q); design: [release-1.1.md](../../design/release-1.1.md), section 36 and section 40, figure `release-1.1/light-meter.html`; strings 179 to 183, 246 to 248 and 293.

No setting, no flag, no Q tile. Nothing is written to a photo; no metadata changes (no metadata file or test was touched).

## Accuracy sentence: set later

**The page says "Readings are approximate." (string 293) with no number.** Device check 33, in the first sitting with the phone (decision 81), replaces it with string 247 (first or second form) by the thresholds of 4.4, or takes the feature out. The sentence is `LightMeterText.accuracy` in `Sources/NopeUI/LightMeterSheet.swift` and the `Honesty.xcstrings` key "Readings are approximate.". R16's second result (whether the reading follows manual values on the device) is also check 33: if it fails, the scale, For This Photo and strings 181 and 183 come out in code and string 248 is used (not built now).

## What is built

- **`Sources/NopeCore/LightMeter.swift`** (new)
  - `LightMeter`: EV at ISO 100 = log2(N²/t) − log2(ISO/100) + offset + bias. The bias is the exposure compensation the camera applies (`LightMeter.appliedBias`, from `DeviceControls`), added because `exposureTargetOffset` is measured from the biased target (`AVCaptureDevice.exposureTargetBias`, "the bias to be applied to the target exposure value"). The design's formula has no bias term; with no compensation they are the same. **Assumption from Apple's documentation, to be confirmed by device check 33** (a reading with compensation set should not move).
  - Inverse equations (shutter or aperture for an EV), the nearest marked third (`nearest(to:in:)`), the match tolerance (1/6 stop), the scale's ±3 limit.
  - Out of range: ISO and shutter both within 1/6 stop of the lens's highest (lowest) values and the offset more than 1/6 stop darker (brighter): "Too dark/bright to meter", no number.
  - Suggestions: one per value the person set (shutter, ISO, then aperture on a variable-aperture lens), the needed value snapped to the lens's control scale when reachable (within 1/6 stop of its range), otherwise the nearest marked third, shown without Use.
  - `MeterReading`, `MeterSuggestion`, `OtherCameraResult`, `LightMeterCalculator` (For Another Camera: ISO 25–6400, f/1–f/32, 1/8000–30 s in thirds; starts ISO 100, f/8, Shutter worked out; `LightMeterCalculator.session` keeps the choices for the process only, never stored).
  - `ManualControlsModel.meterReading`, `.showsMeterScale` (manual on, shutter or ISO set, a reading), `.meterSuggestions(for:)` (extension in this file; `ManualControlsModel.swift` not edited).
- **`Sources/NopeUI/MeterScale.swift`** (new): `MeterScale` under the readouts (−3…+3 in thirds, marker, "+1.3", "0" and teal within 1/6 stop, "+4.7 ›" beyond; line laid out left to right in every language; in Night Mode the match marker is white, so the night red, because teal multiplied by the night red is too dark); `MeterText` formatting and VoiceOver ("Meter, 1.3 stops over", "Meter, 2.0 stops under", "Matches the meter"; one decimal always so the plural reads correctly).
- **`Sources/NopeUI/LightMeterSheet.swift`** (new): the page, pushed in Pro Tools' navigation stack. Reading "EV 8.4" / "at ISO 100 · reflected light", Hold/Resume with "Held"; Metering (the same setting as Pro Tools); For This Photo (Now row, suggestions, Use with "Use 1/640 second"); For Another Camera (Film or Sensor ISO, segmented Calculate, the given value as a menu, the result large with "Nearest third of a stop. Exact: …." or the exact value alone outside the series); What This Measures (string 180) and the accuracy sentence. Camera not running: `SessionStatusView` and neither section. `.privacyCover(.lightMeter, …)`.
- **`ProToolsSheet.swift`:** the Light Meter row after Metering. The first section now always shows (it holds the row).
- **`ManualControlsView.swift`:** the scale under `ReadoutRowLayout` in `ManualReadoutRow`.
- **`ManualControlsList.swift`:** `MeterRow`, "Meter" with the number, the same VoiceOver words, last in the list at accessibility sizes.
- **Debug only:** `App/NopeApp/DebugTools/SimulatedMeterReading.swift` (new) and three scenarios in `SimulatedCameraLaunch.swift` (`lightMeter`, `lightMeterDark`, `lightMeterInterrupted`): simulated readings only; the page is reached through its real row.

## The live picture on the page

Built as designed (36.3): the page shows the live picture above the reading, with the metered area outlined, and it keeps running while the reading is held. The privacy cover is drawn over it.

- **No second preview layer.** Each capture session has one `AVCaptureVideoPreviewLayer` (`SharedPreviewLayer` in `App/NopeApp/Camera/CameraPreviewView.swift`). It moves to whichever host view came on screen last: the Light Meter page while it is open, and the camera screen's viewfinder again when the page closes. Moving a layer between views changes no capture connection. `CaptureSessionPreviewSource`, the session and the outputs are unchanged. `CameraScreen` gives its viewfinder to the page through the environment (`livePicture`, one line).
- **The outline** (`MeteredArea` in `NopeCore`) follows the rule the hardware follows. A tapped point that auto exposure follows replaces the region. Otherwise the outline follows Metering: the whole frame, or a square at the center for Center and Spot. The square shows where the camera meters, not how large the region is, because iOS does not report the size of its default region. Spot is drawn smaller than Center only to tell the two apart.
- **Night mode:** the picture on the page is red, like the rest of the page. The camera screen's Red Viewfinder setting does not apply here.
- **Device check (new):** on a device, open the Light Meter page and close it again several times, in portrait and landscape. The picture runs on the page, and the camera's viewfinder comes back upright, with tap to focus at the right point. The Simulator has no camera, so the UI tests see the simulated picture, not the shared layer.

## Hand-offs to the integrator

- **K:** the Honesty screen entry (string 189), heading "The Light Meter", last in the first section: string 180 then the accuracy sentence (the `Honesty.xcstrings` keys above).
- **CP (#179 idle pause):** never pause while the Light Meter page is open. The page has no flag in the model; CP can set one from `LightMeterSheet`'s `onAppear`/`onDisappear` or add a model property.
- **MW/MP:** the `light-meter` gate in `manual/gates.json` can move from pending; `Tests/NopeUITests/ManualCoverageTests.swift` now lists `sheet.lightMeter` in `awaitingScreens` (one line, needed because the new `LightMeterSheet` struct otherwise fails `everyPageSheetAndScreenHasATopic`); remove it when the topic claims the screen.
- **ML:** the page's "?" (`LightMeterSheet.swift`).
- **docs/api:** not regenerated: `scripts/check-docs.sh --write` stops on DocC warnings in other groups' files (`AboutScreen.swift`, `AccessibilitySettingsView.swift`, `DesignTokens.swift`, `DriveStrip.swift`, `EdgeFade.swift`, `PrivacyCover.swift`). LM's own files have no warnings. Regenerate at integration.
- **docs/ARCHITECTURE.md** (K's): add `LightMeter`, `MeterReading`, `MeterSuggestion`, `OtherCameraResult`, `LightMeterCalculator` to the `NopeCore` row.
- **llms.txt:** `scripts/check-repo.sh` already fails on the notes files not listed (S, T1, V, …); add LM.md with them.
- **`scripts/ui-test-shards.txt`:** the eleven new tests are added with estimated times.
- **Other groups' files touched for the picture:** `Sources/NopeUI/CameraScreen.swift` (one environment line) and `App/NopeApp/Camera/CameraPreviewView.swift` (the shared preview layer).

## Tests

Results on the Mac (iOS 27.2 SDK):

- Build for testing (generic iOS Simulator): passes.
- Unit tests: all pass (NopeCore 1,371, NopeCapture 345, NopeDevelop 152, NopeSigning 58, NopeUI 50); `scripts/check-coverage.sh` 100% for the four gated modules.
- `check-architecture`, `check-security`, `check-localization`, `check-manual`, `ui-test-shards check`: pass. `check-repo` fails only on notes files missing from llms.txt (see hand-offs).
- UI tests, iPhone simulator: the 10 `LightMeterUITests` pass; 137 affected existing tests: 131 passed, 6 skipped (iPad-only), 0 failed.
- UI tests, iPad simulator: 147 tests (10 new + 137 affected): 140 passed, 7 skipped (iPhone-only layouts), 0 failed.

Second round, after the live picture was added (coordinator, 2026-12-05):

- Build for testing: passes. Unit tests: all pass (NopeCore 1,372 with the new metered-area test); `check-coverage.sh` 100% (NopeCore 10,432/10,432 lines, 5,576/5,576 regions). `check-architecture`, `check-security`, `check-localization`, `check-manual`, `ui-test-shards check` (520 tests): pass.
- The 11 `LightMeterUITests` (10 + `testLightMeterPageShowsTheLivePicture`), iPhone: the first run failed 3. Two were "Text clipped" on What This Measures at the page's end, now that the taller page scrolls. Those findings on that section are set aside in the default-size audit after scrolling, and the section is audited at the largest size instead. The third was the privacy test: the cover's mark now sits over the reading, so the test checks the picture instead. All 3 fixed; on the rerun all passed. iPad: all 11 passed.
- The shared preview layer can only be exercised on a device (see "The live picture on the page").


## Code review (2026-12-05)

Checked: the EV arithmetic, its signs, the compensation term, the rounding to thirds and the exact value; the wording against strings 180 and 293; the shared preview layer; the audit exception; accessibility; the tests.

- **The arithmetic is correct** for the convention Apple documents: a positive `exposureTargetOffset` means the exposure is brighter than the target, so the scene's EV is the settings' EV plus the offset, plus the bias when the target is biased. The suggestions divide the shutter and the ISO by 2^offset and multiply the f-number by 2^(offset/2).
- **Changed: the exact shutter time under ten seconds has two decimals.** With one decimal, 0.76 s was written "Exact: 0.8 sec." under the nearest third "0.8 sec", so the exact value read as the rounded one.
- **Changed: a comment in `LightMeter.swift` named a calibration standard.** It now says that no calibration constant is applied and no standard's accuracy is claimed.
- **Changed: a preview host recounts the hosts only when its handle changes,** not on every SwiftUI update.
- **The shared preview layer.** Every close path returns the layer: the page's host leaves its window when the page is popped or Pro Tools closes, and the camera screen's host takes the layer when it is back in the window. Nothing changes a capture connection, so the rotation and the mirroring stay. The page's picture has the camera screen's shape, so a point converted while the page is open is the same point. No strong reference cycle: hosts are held weakly, and a layer view goes with its handle.
- **The audit exception stays, with its evidence in the test file.** With the standard audit the only finding is "Text clipped" on the What This Measures heading at the page's end on iPhone. It comes and goes between audits of the same unchanged screen, and never shows on iPad. The screen recording shows the heading whole. `testLightMeterAtTheLargestTextSize` now moves the heading above the list's lower fifth before its audit, because where the heading first comes into view the audit sets "Text clipped" aside, and the test passed there for the wrong reason.

**For device check 33 (added):**

- **"Too dark to meter" in full auto.** The rule needs the shutter within a sixth of a stop of the lens's longest time. Auto exposure's own longest time may be shorter than that, so in a dark room in full auto the page may show a number where the design expects the message. Record what the page shows there. If it shows a number, the rule needs the camera's own longest auto exposure time, which is a new read in `NopeCapture`.
- **Compensation:** with compensation set in auto, the reading should not move (already listed above as the bias assumption).
- **Night Mode:** the picture on the page is red on a device, as the rest of the page.

**Tests after the review's changes (Mac, iOS 27.2):** build for testing passes. Unit tests: 1,977 pass (NopeCore 1,372, NopeCapture 345, NopeDevelop 152, NopeSigning 58, NopeUI 50); `check-coverage.sh` 100% of lines and regions. The 11 `LightMeterUITests`: 11 pass on iPhone and 11 on iPad. `check-localization`, `check-architecture`, `check-security`: pass.

## Follow-up: "Too dark to meter" in full auto (branch `n110-LM2`)

The review found that "Too dark to meter" probably never shows in full auto, because auto exposure stops at its longest shutter (`AVCaptureDevice.activeMaxExposureDuration`), which is usually shorter than the lens's longest. Each camera reading now carries that limit (`ExposureReading.longestAutoShutter`, read in `SystemCaptureHardware`; one property read per reading). While auto exposure sets the exposure, the meter's dark end is that limit when it is shorter than the lens's. With a manual shutter, ISO priority or a lock (the exposure lock, or AE/AF lock at a point), the dark end stays at the lens's longest shutter. Unit tested (`darkEndInAuto`). Device check 33 should confirm "Too dark to meter" in a dark room in full auto.


**Review of the follow-up:** the limit is read with the other values of a reading; reading it needs no configuration lock (AVCaptureDevice.h: the property may be queried or key-value observed, and only setting it needs `lockForConfiguration`). A limit that is invalid, indefinite or not positive becomes `nil`, and an infinite one leaves the lens's end. With manual controls on, the app sets no limit of its own, so the value is the camera's default for the format. One change: AE/AF lock at a point is treated as a lock, as the exposure lock is. Whether auto exposure also stops at this limit in ISO priority is not confirmed on a device, so ISO priority keeps the lens's end; device check 33 should look at it.
