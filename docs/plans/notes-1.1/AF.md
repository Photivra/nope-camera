# Group AF: an astro run keeps one frame waiting to be saved

Branch `n110-AF`, from `int-1.1.0` at `88d01e36`. Fixes the failure of `testAstroCardsCoverage` on iPhone and iPad reported in [FU1.md](FU1.md), "The review's run". Plan: [1.1.0.md](../1.1.0.md), 3.56.

## Root cause: the app, not the scenario

Group CP's save buffer (`SaveBufferPolicy`, 3.56 part 2) was applied to every run of `CameraModel.takeFrames`, the astro run included. The buffer's depth is one sixteenth of the device's memory divided by a frame's bytes. The rules say otherwise for Astro:

- plan 3.56, part 5: "Astro (only saving and signing can overlap)";
- `docs/design/BURST.md`, decision 12: "The waiting buffer and the pacing are off for Astro", and part E: "the astro run still holds one".

On the Simulator a frame is a few bytes, so the depth was in the hundreds: the `astro` scenario took a frame at once and saved each in half a second, and was 135 frames ahead at Stop. On a device the depth is a few frames of a full-resolution RAW, and an astro frame's exposure (the lens's longest shutter, about a second) can be shorter than its develop, read-back, signature and save. So after Stop Frames a person could wait several seconds for frames already taken, while the card still read "Frame N of M" with Stop Frames, a running state, because the design has no saving state for the Astro card. The scenario's timing was only the case that showed it; changing the scenario would have hidden it.

## What changed

- **`Sources/NopeCore/CameraModel+Drive.swift`, `takeFrames`:** an astro run (`pausesWithCamera`) uses `SaveBufferPolicy.fewestFrames` (1), as in 1.0.0; a burst keeps the memory-bound depth. One frame saves while the next is taken (part 5's overlap), so Stop Frames starts no new frame and leaves at most one save to finish besides the last frame's own, as 1.0.0 shipped. No new card state and no new words.
- **`Sources/NopeCore/SaveQueue.swift`:** `SaveBufferPolicy`'s documentation says so.
- **Unit test** `anAstroRunKeepsOneFrameWaitingToBeSaved` (`AstroTests`): with 64 GB of memory and the first save held, the run takes 2 frames and no third; a stop then ends it with both saved.

## For the integrator

- `docs/design/BURST.md`, "The saving buffer (part 2, decision 4)", says so (added in review).
- No string, catalog, manual or CHANGELOG change: the astro run behaves as in 1.0.0.

## Tests

On this branch, iOS 27.2 Simulators (slot 1):

- Build for iOS 27.2 (`build-for-testing` of the app with its UI tests, and of the package with coverage): succeeded.
- Unit tests with coverage: 2,427 tests pass (1,709 in 142 suites with 1 known issue from before, 401, 184, 74 and 59); the coverage gate: 100% of lines and regions (NopeCore 12,630/12,630 lines, 6,737/6,737 regions).
- UI, every test that launches the `astro` or `focusShort` scenario (10: `testAstroCardsCoverage`, `testAstroFramesShowProgressAndStop`, `testAstroFramesPauseWhenLeavingAndContinueOnReturn`, `testAstroFromStrip`, `testBracketSavedCardAndViewerChip`, `testFocusBracketEndCards`, `testFocusBracketPausesAndContinues`, `testFocusBracketRunsAndStops`, `testPinchDoesNothingWithAstroQOrADialOpen`, `testNoPillRepeatsManualControlsOrTheDriveStrip`): iPhone 10 passed, iPad 10 passed, 0 failed, no retry.
- check-repo, check-no-ai and check-architecture: pass.

## The review

- `anAstroRunKeepsOneFrameWaitingToBeSaved` fails on the code before this change (the run takes more than 2 frames) and passes with it.
- Unit tests with coverage: 2,427 pass; 100% of lines and regions.
- UI, the Astro, Astro night mode and drive card tests and the ones above (28): iPhone 27 passed, iPad 26 passed and 1 skipped (`testDriveCardsSideways`, iPhone only). `testKeepNightModeAfterAstroSetting` failed on both: the audit after scrolling left the Keep Night Mode After Astro row under the navigation bar (iPhone: the tap landed on the bar) or out of the list (iPad: no row to tap), so the switch never flipped. It is a Settings test that takes no photo, and not caused by this change. The test now brings the switch back into view before it flips it; with that it and its largest-text test pass on iPhone and iPad.
- check-repo, check-no-ai and check-architecture: pass.
