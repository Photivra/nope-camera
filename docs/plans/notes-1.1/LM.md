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

## Open question (not built)

**The live picture on the page.** The design draws the reading "over the live picture with the metered area outlined" (36.3). Pro Tools is a full-screen cover over the camera, so the page would need a second `AVCaptureVideoPreviewLayer`. `CaptureSessionPreviewSource` keeps only the last connected layer for rotation and tap-to-focus point conversion, and `CameraScreen` documents that a new preview layer froze the camera; a second layer would need changes in `NopeCapture`, `CameraScreen`/`CameraReadyView` (not LM's files) and a device check. Built without the picture; the privacy cover is still applied to the page. **Recommended:** ship 1.1.0 without the live picture (the reading is the camera's own; no outline), and drop it from the design, or move it to a later release with its own device check.

## Hand-offs to the integrator

- **K:** the Honesty screen entry (string 189), heading "The Light Meter", last in the first section: string 180 then the accuracy sentence (the `Honesty.xcstrings` keys above).
- **CP (#179 idle pause):** never pause while the Light Meter page is open. The page has no flag in the model; CP can set one from `LightMeterSheet`'s `onAppear`/`onDisappear` or add a model property.
- **MW/MP:** the `light-meter` gate in `manual/gates.json` can move from pending; `Tests/NopeUITests/ManualCoverageTests.swift` now lists `sheet.lightMeter` in `awaitingScreens` (one line, needed because the new `LightMeterSheet` struct otherwise fails `everyPageSheetAndScreenHasATopic`); remove it when the topic claims the screen.
- **ML:** the page's "?" (`LightMeterSheet.swift`).
- **docs/api:** not regenerated: `scripts/check-docs.sh --write` stops on DocC warnings in other groups' files (`AboutScreen.swift`, `AccessibilitySettingsView.swift`, `DesignTokens.swift`, `DriveStrip.swift`, `EdgeFade.swift`, `PrivacyCover.swift`). LM's own files have no warnings. Regenerate at integration.
- **docs/ARCHITECTURE.md** (K's): add `LightMeter`, `MeterReading`, `MeterSuggestion`, `OtherCameraResult`, `LightMeterCalculator` to the `NopeCore` row.
- **llms.txt:** `scripts/check-repo.sh` already fails on the notes files not listed (S, T1, V, …); add LM.md with them.
- **`scripts/ui-test-shards.txt`:** the ten new tests are added with estimated times.

## Tests

Results on the Mac (iOS 27.2 SDK):

- Build for testing (generic iOS Simulator): passes.
- Unit tests: all pass (NopeCore 1,371, NopeCapture 345, NopeDevelop 152, NopeSigning 58, NopeUI 50); `scripts/check-coverage.sh` 100% for the four gated modules.
- `check-architecture`, `check-security`, `check-localization`, `check-manual`, `ui-test-shards check`: pass. `check-repo` fails only on notes files missing from llms.txt (see hand-offs).
- UI tests, iPhone simulator: the 10 `LightMeterUITests` pass; 137 affected existing tests: 131 passed, 6 skipped (iPad-only), 0 failed.
- UI tests, iPad simulator: 147 tests (10 new + 137 affected): 140 passed, 7 skipped (iPhone-only layouts), 0 failed.
