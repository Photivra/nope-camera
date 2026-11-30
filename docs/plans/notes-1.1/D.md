# Group D: capture status (#129, steps 1 and 2)

Branch `n110-D`, from `int-1.1.0` (`8e402377`). Plan: [1.1.0.md](../1.1.0.md), 3.5, 4.5, 5.3 and 5.9; design: [release-1.1.md](../../design/release-1.1.md), section 3 and 40; decisions 9, 11, 12 and 71. Step 3 (shooting during a save) is group E's.

The rule: feedback at capture says a photo was taken; only a confirmed save says it was saved. Nothing here changes a file or a capture setting.

## The design review and the owner's decisions (2026-11-29)

The design lead's review: merge. The owner decided, and this branch now does:

1. **The spot is unchanged from the press until the camera returns the photo** (design 3.2 and 3.4): no ring and no "Last photo, saving" while a single photo or a bracket is being taken; it keeps the last photo or Open Photos, then goes straight to the preview. `LastPhotoSpot.showsSaving(_:runsFrames:)` is the rule: saving while `.saving`, and while `.capturing` only when a burst, focus bracket or astro run takes its frames. The tap behavior chosen: the last photo's thumbnail stays a button that opens the viewer, as in 1.0.0 (a save that ends while the viewer is open is already handled, issue #68's failure-in-the-viewer case); Open Photos stays in place but is disabled for that moment, because leaving for Photos would stop the camera before the photo is returned. In practice the moment is the exposure plus the camera's processing, a fraction of a second except for long exposures.
2. **A slow-saving bracket is announced in the plural**, "Photos taken. Saving." (new string, Honesty table); single photos keep "Photo taken. Saving." (`PendingPhoto.isBracket`).
3. **A single tap in Burst mode stays a one-photo burst**: no dimming and no preview, as for any burst. No change.
4. **Focus bracket and astro show the neutral Saving tile, like bursts.** The former hand-off for their previews is dropped; the design's 3.4 ("Bracket, focus bracket, interval and astro") is amended at integration (hand-off 4).

Review fixes:

- **Finding 1:** when the failure's message closes (Dismiss, or any way the banner clears), the camera screen calls the new `CameraModel.dropNotSavedPhoto()`, which clears a not-saved pending photo and keeps one that is still saving. It is called from the view directly for now; the intent for it is hand-off 9.
- **Finding 2:** the ring over a preview is the fixed white `NopeColor.pictureGuide` in every theme; the neutral tile keeps `NopeColor.label`.
- **Nits:** the over-long doc comment and code lines are wrapped; `.accessibilityIgnoresInvertColors()` is on the preview image only.
- **Test:** `testTheNotSavedSpotInNightModeIsAllRed`.

## What changed

### NopeCore

- `CaptureEvent.exposureStarted`: the camera's own "will capture" moment for a photo (`photoOutput(_:willCapturePhotoFor:)`), sent through the backend's event stream once per photo, a bracket's and a burst's frames included.
- `CapturedPhoto.preview: PhotoThumbnail?`: the camera's own small preview of the photo, in memory only, never in `data` and never saved. `nil` when the camera delivers none.
- New `PendingPhoto.swift`:
  - `PendingPhoto`: the returned photo that is not saved yet (`.saving`) or whose save failed (`.notSaved`), with its number, its preview (or `nil` for the neutral tile) and whether a slow save is announced (`false` for an interval or astro photo: series have no per-photo speech). `announcesSaving(after:)` is the 1-second rule (decision 11). The model reads no clock for it, so the capture timings of Photo Details are as in 1.0.0.
  - `CaptureDimming`: the dimming rule as a pure function of the exposure times and whether a burst runs. `minimumSpacing` is 0.5 s (never twice within 0.5 s, so never more than two in any second); nothing dims while a burst runs (decision 71).
- `CameraModel`:
  - `pendingPhoto`: set when the camera returns a single photo (the blank-picture retry, the comparison shot's own photo and each interval photo included) or a bracket (its newest frame). It is settled from `captureStatus`'s `didSet`, so every path is covered, including the files of other groups: a confirmed save, `.idle` or a new capture clears it; a failure marks it not saved and drops the preview on `.metadataNotAllowed`; a failure after the press saved some photos (a bracket stopped part-way) clears it, so Last Photo shows the saved frames as in 1.0.0. A burst's, focus bracket's and astro run's frames set none, so the spot shows the neutral tile while `captureStatus` is busy, as the design says for a burst.
  - The preview is dropped when the app leaves the foreground, and a photo returned in the background keeps none.
  - `dropNotSavedPhoto()`: clears a not-saved pending photo when the interface closes the failure's message (review finding 1).
  - `exposureDimmings`: counts the exposures the rule lets dim the picture; an interface dims each time it grows.
  - `captureStatus`, `sessionPhotos` and `lastPressPhotos` keep their 1.0.0 meaning: nothing unsaved enters them.
- `SimulatedCaptureBackend`: sends `exposureStarted` for each photo and bracket frame it takes (not for a failed capture), and returns `placeholderPreview` (4 × 3, warm orange) unless created with `deliversPreview: false`.
- `CaptureBackend`: the documentation of `events` and `capturePhoto(_:)`.

### NopeCapture

- `AVFoundationCaptureBackend`: documentation only. It passes the hardware's events through, `exposureStarted` included. Its photos carry no preview until the hardware asks for one (hand-off 1), so on a device the spot shows the neutral Saving tile, the design's fallback.

### NopeUI

- `CaptureFeedback.swift`:
  - `LastPhotoSpot.showsSaving(_:runsFrames:)`: the spot is unchanged until a photo is returned (owner decision 1).
  - `LastPhotoSpot`: new cases `.savingPreview` and `.notSaved(hasPreview:)`; `.saving` is the neutral tile. `content(...)` takes `pending` and `showsFailure`, both defaulted, so the 1.0.0 tests are unchanged. The not-saved state lasts exactly as long as the failure's message.
  - `ThumbnailSlot` takes `pending` and `showsFailure` and draws each state.
  - New `PendingPhotoTile`: the preview dimmed 60% or the neutral tile; the system's ring while saving, the warning triangle (`CameraStyle.warning`) in the middle after a failure. One element, "Last photo, saving" or "Last photo, not saved", with no button trait and no hint. Its identifier while saving is "Saving…", 1.0.0's spinner identifier, which `NopeAppUITests.tearDown` waits on.
  - New `PictureDimming`: black over the picture only, 0 to 75% and back in 0.1 s; with Reduce Motion one 0.1 s hold with no animation steps.
- `CameraReadyView.swift`: the spot gets `model.pendingPhoto` and whether the banner shows; `PictureDimming` is an overlay of the viewfinder layer, inside its one accessibility element and the picture's frame, below the focus square, the overlays and the status; `announceSlowSave()` posts "Photo taken. Saving." at low priority when the same photo is still saving 1 second after the view first saw it.
- Colors are tokens: `NopeColor.viewfinderPlaceholder` (fixed black) for both dimmings, `controlFill`, `stripIdle`, `label`. No literal; the color lint passes.

### Outside the row (one file, Debug only)

- `App/NopeApp/DebugTools/SimulatedSaving.swift`: `-NopeSimulatedSaveSeconds <n>` holds each simulated add open, so the UI tests can see and audit a photo that is still saving. The plan lists this file for no group. It is under `#if DEBUG`, like the other launch arguments. The design lead may move it into `SimulatedCameraLaunch.swift` at integration instead.

## Tests

- New `Tests/NopeCoreTests/CaptureStatusTests.swift`, with its own `StatusBackend` (exposure event before return, a preview per photo, a hold after the exposure, brackets and the comparison shot):
  - the dimming rule: the 0.5 s spacing, at most two in any second for a photo every 0.1 s, never in a burst at any spacing, only a dimming is recorded;
  - `PendingPhoto`: the 1-second rule, failure with and without the preview;
  - the order of events (exposure, returned, saved), with the fake clock, a held capture and a held save, and the honesty test: while the save is held, `captureStatus` is `.saving`, nothing is in `sessionPhotos` or `lastPressPhotos`, the watch reads `.busy`, and Siri's Take Photo has not answered; after the release Siri answers `.saved` once;
  - exposure, returned, failed; the metadata failure drops the preview; no saver; a camera with no preview; nothing pending when no photo is returned;
  - every path: the blank-picture retry, a bracket (its newest frame, one dimming for three frames), a bracket that stops part-way (its saved frame shows, nothing pending), the comparison shot (only the app's photo), a burst (no preview, no dimming), an interval photo (pending, not announced), spaced and quick single photos;
  - closing the message drops a not-saved photo and keeps one that is saving; a bracket's pending photo is marked as a bracket;
  - leaving the app drops the preview, and a photo taken in the background has none;
  - the simulated camera: exposures, previews, no preview, no exposure for a failed capture.
- New `Tests/NopeCaptureTests/CaptureStatusBackendTests.swift`: the exposure event passes through in order; a hardware photo has no preview.
- New `Tests/NopeUITests/CaptureStatusSpotTests.swift`: `LastPhotoSpot.showsSaving` (unchanged until the photo returns), the bracket's plural announcement, `LastPhotoSpot.content` for every new state (the preview, the neutral tile, not saved exactly as long as the message, clean view), the words never say "Saved", the design's values.
- New `App/NopeAppUITests/CaptureStatusUITests.swift`, 8 tests, in `scripts/ui-test-shards.txt` (twice the local times, marked "e"):
  - `testTheSpotSaysSavedOnlyAfterTheSave`: preview, not a button, no element says "Saved", audit, then one "Saved" and the button;
  - `testABurstShowsTheNeutralTile`;
  - `testAFailedSaveIsMarkedUntilTheMessageIsDismissed`: string 11, not a button, the preview kept, audit, Dismiss brings back the saved photo;
  - `testAMetadataFailureKeepsNoPreview`: the neutral tile with the mark, audit, Dismiss brings back Open Photos;
  - `testTheSavingSpotRightToLeft`, `testTheSavingSpotInNightModeIsAllRed`, `testTheNotSavedSpotInNightModeIsAllRed`, `testTheSavingSpotAtTheLargestTextSize`.
  - Not a UI test: Reduce Motion. No UI test here can turn it on in the Simulator; the dimming's Reduce Motion form and the system ring's reduced form are for device check 4.

### Results

On the iOS 27.2 Simulator (Xcode 27.2), Simulator slot 2, at `5d7c7be` (code) with the shard times added after:

- `xcodebuild build-for-testing`, scheme `NopeApp`: passes on iPhone 18 Pro and iPad Air 11-inch (M4) (the slot's devices of those models).
- Unit tests with coverage and the atomic counters (TESTING.md, "Unit tests and coverage"): 1,653 tests pass (259, 56, 35, 1,172 and 131). `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,105/9,105 lines and 4,850/4,850 regions in the passing run).
- `scripts/check-architecture.sh`, `scripts/check-security.sh`, `scripts/check-manual.sh`, `scripts/check-localization.sh`, `scripts/ui-test-shards.sh check`: pass. `scripts/check-repo.sh`: fails only on `llms.txt` not listing the notes files (this one included).
- UI tests, once each with `scripts/run-ui-test-shard.sh --only` (no retry): the 7 new tests and the tests of the screens touched: every test of `DeviceFeedbackUITests.swift`, `PhotoViewerUITests.swift` and `CameraShellUITests.swift`; the save-failure tests of `NopeAppUITests.swift` (`testCaptureFailureIsExplained`, `testMetadataRejectionSavesNothingAndSaysSo`, `testPhotosAccessDeniedIsExplained`, `testSignedFileThatFailsTheCheckSavesUnsignedAndSaysSo`, `testSigningFailureSavesUnsignedAndSaysSo`, `testSaveStatesAtTheLargestTextSize`, `testBlankPictureExplainsRestartingTheDevice`); `testBracketFromStripInFullAuto`, `testBracketSavedCardAndViewerChip`, `testBracketStoppedPartWayShowsTheSavedFrame`, `testBracketNightMode`; `testBurstTapTakesOnePhoto`. 63 tests: iPhone 61 passed, 2 skipped (iPad-only); iPad 59 passed, 4 skipped (iPhone-only). No failure.

After the design review and the owner's decisions, at `5513c97`, Simulator slot 2 (the slot's iPhone 18 Pro and iPad Air 11-inch (M4) devices, iOS 27.2):

- `build-for-testing` (NopeApp): passes on both devices.
- Unit tests with coverage and the atomic counters: 1,656 tests pass (261, 56, 35, 1,173 and 131); `scripts/check-coverage.sh`: 100% of lines and regions.
- The same UI tests plus `testTheNotSavedSpotInNightModeIsAllRed`, 64 tests, once each: iPhone 62 passed, 2 skipped (iPad-only); iPad 60 passed, 4 skipped (iPhone-only). No failure.
- `scripts/check-architecture.sh`, `scripts/check-localization.sh`, `scripts/ui-test-shards.sh check`: pass.

Fixed along the way (each a fault, fixed, not rerun):

- The first unit run: one more read of the model's clock when a photo returned changed the capture timings under the tests' stepping clocks (`theCaptureIsTimed`, the comparison's delay). The model now reads no clock for the pending photo. Two arms of the simulated backend were uncovered; a test covers them.
- The first UI run (iPhone, slot 3): the dimming view, a sibling in the picture's stack, was an element without a description for the audits at the largest text size and sideways (5 tests); it is now inside the viewfinder's one element. A bracket stopped part-way showed "not saved" over its saved frame (`testBracketStoppedPartWayShowsTheSavedFrame`); a press that saved some photos now shows them, as in 1.0.0. Two expectations of the new tests were wrong (the unsigned burst's sentence; the spot's frame at the largest size is 69 points, not 52; the test now checks it stays under the shutter's 76).

## Strings added (for the owner's Honesty review)

All in `Sources/NopeUI/Resources/Honesty.xcstrings`, English only, appended at the end of the table:

| Design string | Key | Where |
| --- | --- | --- |
| 8 | Last photo, saving | The spot's VoiceOver name while the photo saves |
| 9 | Photo taken. Saving. | Low-priority VoiceOver announcement when a save runs past 1 second; never shown as text |
| 11 | Last photo, not saved | The spot's VoiceOver name after a failed save |
| — (owner, 2026-11-29) | Photos taken. Saving. | The plural of 9, for an exposure bracket whose save runs past 1 second |

Strings 10 and 12 are group E's. "Saving…" in `Localizable.xcstrings` is no longer used by the app (the spot's 1.0.0 spinner label); integration can remove it.

## Hand-offs

1. **The camera's preview (C's `PhotoSettingsFactory.swift` and `SystemCaptureHardware.swift`; `CaptureHardware.swift`, which no wave-1 group lists).** Ask for a small `previewPhotoFormat` (BGRA, about the spot's size times the screen scale) for single photos and brackets, never for a burst's frames; turn `AVCapturePhoto.previewPixelBuffer` into an upright RGBA `PhotoThumbnail` (CoreVideo only; NopeCapture may not import ImageIO); add `preview: PhotoThumbnail?` to `HardwarePhoto`; pass it in `AVFoundationCaptureBackend.capturePhoto` and `captureBracket` (`preview: photo.preview`). The burst path needs a way to say "no preview", for example a flag on `CaptureRequest` (C's file) that `CameraModel+Drive.swift`'s burst request sets. Until then the spot shows the neutral tile on a device. Device check 4 decides whether the preview stays.
2. **The exposure event (C's `SystemCaptureHardware.swift`).** In each photo capture delegate, `photoOutput(_:willCapturePhotoFor:)` yields `.exposureStarted` on the hardware's `continuation`. One line in each delegate that takes the app's own photos (the single photo and the bracket); the comparison's phone-processed photo needs none. Until then a device doesn't dim the picture.
3. **`SimulatedCameraLaunch.swift` (P's in wave 1).** A scenario or argument that creates the simulated backend with `deliversPreview: false`, for a UI test of the neutral tile on a single photo; the burst test covers the tile today.
4. **Design amendment, `docs/design/release-1.1.md` 3.4 (integration).** "Bracket, focus bracket, interval and astro" becomes: an exposure bracket and an interval photo show the newest returned frame's preview, as saving; a focus bracket and an astro run show the neutral Saving tile while they run, like a burst (owner, 2026-11-29). Also in 3.2: the spot is unchanged until the camera returns the photo, and a bracket's slow save is announced as "Photos taken. Saving.".
5. **`NopeAppUITests.tearDown` (W's).** It waits for the identifier "Saving…", which the saving spot keeps. W may rename it to a neutral identifier in both places.
6. **A token for the dimming (B's `DesignTokens.swift`, `docs/design/tokens.md`).** Both dimmings use `NopeColor.viewfinderPlaceholder` (fixed black). A named `captureDimming` token would read better.
7. **`docs/TESTING.md`.** Device check 4's steps for this build: the dimming by eye for one photo, a Slow and a Fast burst (no dimming), a 1 s exposure, an interval series; the neutral tile on a device until hand-off 1; VoiceOver once for a quick save and twice for a slow one.
8. **`docs/api/`, `llms.txt`, `CHANGELOG.md`.** The new public NopeCore types (`PendingPhoto`, `CaptureDimming`) and members; `check-docs.sh` was not run.
9. **`CameraIntent.swift` (integration).** One intent for closing the failure's message, for example `case dismissFailure`, whose handling calls `dropNotSavedPhoto()`; the camera screen then sends it instead of calling the method. Until then `CameraReadyView` calls the public method directly.

## Help topics affected (for MW)

- `photo-not-saved` ("Good to know", `#saving`): the spot no longer shows a spinner. While saving it shows the photo dimmed with a ring (or a plain tile), and it can't be opened; after a failure it is marked with a warning triangle until the message is dismissed, then the last saved photo returns. The index entry "Spinner, beside the shutter" changes with it.
- `last-photo`: the thumbnail appears only once the photo is saved, and a photo still saving can't be opened.
- `last-photo` also: while a photo is being taken the spot is unchanged, and Open Photos waits until the camera has returned the photo.
- `camera-screen`: the picture dims briefly when the camera takes the photo (not during a burst).
- `buttons` and `larger-text`, if they describe the spot's spinner.

## Decisions for the owner or the design lead

- **The held-save launch argument** is in `SimulatedSaving.swift`, a file outside the row that no wave-1 group lists. Keep it there, or move it into `SimulatedCameraLaunch.swift` at integration.
- **Reduce Motion** has no UI test. Is the device check enough, or should a later group add a Reduce Motion launch override for UI tests?
