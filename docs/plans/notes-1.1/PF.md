# Group PF: the camera moved behind a sheet when the keyboard rose

Branch `n110-PF`, from `int-1.1.0` at `4051f9d8`. A bug fix for 1.1.0, reported by the maintainer: after tapping Save Current Settings in Presets, the screen jittered and the background behind the sheet changed.

## The cause

Reproduced on the iPhone 18 Pro Simulator (402 × 874 points, iOS 27.2) with the simulated white viewfinder, from both entry points (Settings › Presets and the Presets item in Q), in the light and dark settings and in Night Mode, with screenshots taken every 60 ms after the tap.

- **The camera behind the sheet moved, not the sheet.** The Save Preset page focuses its name field as it appears, so the keyboard rises during the push. The camera screen under the sheet then had only the height above the keyboard to lay out in (484 points instead of 778). The camera is taller than that, so SwiftUI centered it in that space: the camera's frame went from y 62 to y −82 (logged with `onGeometryChange` in a test build). Over about 120 ms the camera's status row ("RAW") passed through the band above the sheet, then the white picture filled that band, dimmed to gray, where the camera's black had been. In Night Mode the night status time left the band and the gray, non-red picture showed in its place. Closing the keyboard moved it back.
- **Ruled out:** the pushed page's background. The page is the same color as the list in every case sampled (`#F2F2F7` light, `#1C1C1E` dark, `#000000` Night Mode, from the sheet and from Settings). The sheet's top edge stays where it is during the push.
- **Any keyboard raised in a sheet over the camera** should move it the same way, such as the search fields in Settings and Help (an assumption from the cause; not checked separately).
- `ignoresSafeArea(.keyboard)` on the camera's stack alone did not stop the move (checked: the frame still went to y −82).

## The fix

- **`NopeUI/CameraScreen.swift`:** the camera's stack sits in a `GeometryReader` that ignores the keyboard's safe area. The reader takes the space it is offered and holds the camera at its top, and the camera keeps its own size, so nothing behind the sheet is laid out again: the camera's frame stays at y 62, 778 points tall, with the keyboard up. After the fix, the band above the sheet stays black (red time in Night Mode) throughout, from both entry points, light, dark and Night Mode.
- No change to the Presets pages. The keyboard still rises with the push for a new name, as before; Rename still doesn't focus the field.

## The test

`testPresetsFromTheTrayInNightMode` (`PresetsUITests.swift`) now also taps Save Current Settings with the white viewfinder behind the sheet, checks the software keyboard is on screen and the sheet's top hasn't moved, and checks that the band above the sheet has as many light pixels as before (none on iPhone). Without the fix it fails: 25,484 light pixels in the band against 0. With the fix it passes.

The check needs the software keyboard. A Simulator that has seen a hardware keyboard keeps it minimized (`HardwareKeyboardLastSeen` in the device's `com.apple.keyboard.preferences` domain); the test then fails with a message that says so, instead of passing without checking. The slot 1 iPhone had that flag set during this work; `xcrun simctl spawn <device> defaults write com.apple.keyboard.preferences HardwareKeyboardLastSeen -bool false` brought the keyboard back.

## For the integrator

- **`CHANGELOG.md`** (1.1.0, Fixed): "The camera behind a sheet no longer moves when the keyboard opens in the sheet, for example for a preset's name or a search. It moved up, and its picture showed above the sheet."
- **`docs/TESTING.md`:** the note on `HardwareKeyboardLastSeen` above, where the Simulator notes are, if wanted. The night search tests (`NightSearchUITests`) also assume the software keyboard.
- **`scripts/ui-test-shards.txt`:** `testPresetsFromTheTrayInNightMode` takes about 4 seconds longer; its estimate is left as it is.
- **`docs/api/`, `manual/`, string catalogs:** no change (no new symbol, no visible change other than the fix, no new string).

## Tests

On the final tree, iOS 27.2 Simulators (slot 1: iPhone 18 Pro, iPad Air 11-inch M4), 53 UI tests: every test in `PresetsUITests`, `CameraSpacingUITests`, `CameraShellUITests`, `SystemBarsUITests`, `LaunchHandOffUITests` and `NightSearchUITests`, since the change is in the camera screen's layout and the night search tests use the keyboard.

- iPad: 48 passed, 5 skipped (iPhone only), 0 failed.
- iPhone: 46 passed, 6 skipped (iPad only), 1 failed: `testEveryTagNightSearchField`, at its first step (`scrollDetails` didn't reach the RAW (DNG) row of Photo Details, before any keyboard), while the Mac's load average was 50 to 70. Run once alone afterwards (load about 11): passed. It is reported here as a load failure, not fixed; the test doesn't involve the camera's layout under a keyboard.
- The build for testing and the launch screen checks: pass. One comment in `CameraScreen.swift` was reworded after that build (comment only).
- check-repo, check-localization, check-no-ai, check-architecture, check-security: pass. check-docs: pass (the DocC build, 100% documentation coverage, `docs/api/` matches).
- The unit tests were not run: the change is in a SwiftUI view (`NopeUI`), which has no unit tests and is outside the coverage gate.

## Open question

- The keyboard still rises during the push to Save Preset, as before and as in the system's own apps. Option (a), recommended: keep it. Option (b): focus the field only once the push has finished, so the page arrives first and the keyboard follows; no longer needed for the fix.

## Review items (Fable, approved at a78c3233)

1. **`CameraScreen.swift`:** the stack is framed to the geometry reader's size, so content larger than a small window (Split View, Stage Manager) stays centered, as before the reader; `ignoresSafeArea(.keyboard)` kept. The band check still fails without the fix (15,678 light pixels against 0) and passes with it.
2. **`scripts/run-ui-test-shard.sh`:** after `bootstatus`, `HardwareKeyboardLastSeen` is written `false` (a failure doesn't stop the run). Finding: the effect could not be confirmed either way. Writing `true`, alone or with `AutomaticMinimizationEnabled` `true`, with or without a reboot, did not hide the software keyboard on the slot 1 iPhone (the band test passed each time), so the hidden keyboard seen earlier came from something the preferences alone don't reproduce. Writing `false` without a reboot left the keyboard shown. The line is kept as a harmless reset; it is not proven to fix that state.
3. **`PresetsUITests.swift`:** the band is the upper half of the space above the list's bar, and the sheet's bar must stay below it, instead of the exact sheet-top equality, so a sheet that settles a little differently on another iPad size passes.

Tests after the review items (load average 25 to 55):

- `PresetsUITests` on iPhone: 4 passed. On iPad: 3 passed, 1 failed: `testPresetsSaveApplyUndoRenameAndDelete` at `savePreset` (the Presets bar didn't come back within 5 seconds after Save). The run's recording shows the keyboard closing and opening again around the Save tap, with the Settings popover moving with it, so the tap likely missed. Run once alone afterwards: passed. The same test passed on iPad in the run on `a78c3233`. Reported as a load failure, not fixed; worth watching in the final run.
- `scripts/test-ui-test-shards.sh`: the first run, during a build, reported 1 failed case (its output wasn't kept); a second run passed all 208.
- check-repo, check-localization, check-no-ai: pass. check-docs: pass.
