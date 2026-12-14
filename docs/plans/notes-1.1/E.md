# Group E: shoot during a save (#129, step 3)

Branch `n110-E`, from `int-1.1.0` (`69d2a0b`, with group D merged). Plan: [1.1.0.md](../1.1.0.md), 3.5 (step 3), 4.5, 5.4 and 5.10, and #129's row in section 6; design: [release-1.1.md](../../design/release-1.1.md), 3.2 to 3.4 ("Step 3 (group E)"); decisions 8 (built) and 10 (two up to 12 MP, one above).

The rule: feedback at capture says a photo was taken; only a confirmed save says it was saved. Nothing here changes a file or a capture setting.

## What changed

### NopeCore

- New `SaveQueue.swift`:
  - `SaveQueue` (main actor, observable): the single photos the camera has returned whose results are not reported yet. Saves run one at a time in capture order (Photos and the viewer keep that order); results are reported in the same order, and never while the camera is taking the next photo, so `captureStatus` reads `.capturing` for as long as a photo is in the camera.
  - The limit (decision 10): `mostSmallPhotos` = 2 at sizes up to 12 MP, `mostLargePhotos` = 1 above (under 12.5 million pixels counts as 12 MP, so 4032 × 3024 is 12 MP and 5712 × 4284 is not). The waiting photos' own sizes and the next photo's size (the lens's chosen size, when it reports one) decide. After a memory warning (`CameraIntent.releasePhotoPreviews`, which the app already sends on `didReceiveMemoryWarningNotification`) the limit is 1 until the app next leaves the foreground ("fewer whenever the system reports memory pressure").
  - A failure is held until the photos behind it have their results; no photo is taken meanwhile. Then one message: the first failure's error, with `SaveFailureCount` (k of n) when several photos were waiting together. A press whose photo the camera never returned (a capture error behind a save) waits in the queue to report its failure in order and counts as one of the n; it is not counted on the spot.
  - New public `SaveFailureCount`.
- `CameraModel.swift`:
  - `saveQueue`, `saveFailures` (cleared when the next capture starts, like `failedBracket`).
  - `canCapture` is now also false while photos wait in the queue, so Siri, Shortcuts, the watch, the self-timer, brackets, focus brackets, bursts, series and the comparison shot start only when every save is done, as in 1.0.0.
  - New `canTakeNextPhoto`: `canCapture`, or, while photos wait, a plain single photo (Single mode, no bracket, focus bracket, comparison, astro, series or countdown) as soon as the camera has returned the last one, under the limit and with no failure held.
  - `capture()`: a single photo needs `canTakeNextPhoto`, a bracket or comparison shot `canCapture`. `save` goes through the queue and returns once this photo's own result is reported, so a caller that reads `captureStatus` afterwards (Siri, the interval series) reads its own photo's result. Capture errors and the blank-picture retry's failures go through `reportCaptureFailure`, at once when nothing waits (1.0.0), otherwise in turn. A saved photo sets `lastPressPhotos` to itself: each photo is its own press.
  - `pendingPhoto` is the newest returned photo; an earlier photo's confirmed save leaves it, and a new capture keeps it while others save. A failure for several photos shows the newest not saved.
  - Leaving the foreground drops the queue's previews too.
- `CameraModel+Drive.swift`: one line, `canPressShutter` reads `canTakeNextPhoto` in place of `canCapture`. Nothing else in the file changed; the burst and series save path is untouched, because a burst or series starts only when the queue is empty (`canCapture`).
- `CameraModel+Lens.swift` (outside the row, one line): `isTakingPhoto` is also true while photos wait in the queue. Without it, between an earlier photo's "Saved" and the next photo's result, the lens could change and the watch would read "not running" instead of busy. No group in wave 2 lists the file; the integrator may keep the line or move it.

### NopeUI

- `CaptureFeedback.swift`:
  - `LastPhotoSpot.showsSaving(_:runsFrames:photosSaving:)`: saving while photos wait behind the next one, or after an earlier one's result. `LastPhotoSpot.savingCount(_:)`: the count from 2.
  - `ThumbnailSlot(photosSaving:)` and `PendingPhotoTile(count:)`: from two photos the ring holds the count as a numeral in the system's number format, VoiceOver reads "Saving 2 photos" (string 10), and the Large Content Viewer shows the same words. Night Mode, the ring's color and the identifier "Saving…" are as D built them.
  - `FailureBanner(saveFailures:)` and `CaptureMessages.message(for:firstError:)`: string 12, "2 of 3 photos were not saved: the photo library couldn't add the photo.", with the plural in the catalog ("1 of 3 photos was not saved: …"). Try Again and Open Settings follow the first error, as for one photo.
  - `CaptureMessages.reason(for:)`: the clause after the colon for each error (new strings, below).
- `CameraReadyView.swift`: the shutter's `canPressShutter` now enables it while photos save under the limit (no change in this file for that); the spot's call gets `photosSaving` and the counted `isBusy`, and the banner gets `saveFailures` (three lines in the spot and banner calls, outside "the shutter part" of the row).
- `ShutterButton.swift`: no change needed. At the limit the shutter is disabled and reads "Take Photo", as during a 1.0.0 save; the design asks for no new words.

### Outside the row (Debug only)

- `App/NopeApp/DebugTools/SimulatedSaving.swift` (D's file from wave 1): with `-NopeSimulatedSaveSeconds`, a simulated add now fails at the end of its hold instead of at once, so a UI test can take the next photo while a save that will fail is still running. Without the argument nothing changes.

## Tests

- New `Tests/NopeCoreTests/SaveQueueTests.swift` (`QueueLibrary` holds or fails each add by number):
  - the queue: the limit at 12 MP and above, low memory until the app leaves, a press without a photo, saves taking turns and results waiting for the camera, a held failure;
  - the model: the next photo taken while the last saves, the second save waiting for the first, results and `sessionPhotos` in capture order, the shutter at the limit, the watch busy and the lens locked while photos wait; each photo reported saved once, only after its own save (the honesty test for step 3); 48 MP photos one at a time; low memory; only a plain single photo during a save (bracket, timer, burst, comparison); a failure in the middle ("1 of 2"), two failures ("2 of 2", the newest shown), a later failure alone (the 1.0.0 message); a capture failure behind a save, alone and counted with a failed save; the blank-picture retry behind a save (no picture, failed restart, comes back); leaving the app with photos pending; no saver.
- `Tests/NopeCoreTests/BurstTests.swift`: `aBurstWaitsForSinglePhotosStillSaving`.
- `Tests/NopeCoreTests/CaptureStatusTests.swift`: `StatusBackend` takes `startErrors`.
- `Tests/NopeCoreTests/CameraModelTests.swift` (outside the row): `theShutterIsDisabledWhileSaving` asserted that a press during a save takes nothing, which step 3 changes. It now takes the second photo during the save and checks that a press at the limit takes nothing. The test keeps its name.
- New `Tests/NopeUITests/SaveQueueSpotTests.swift`: the spot's rules, the count from 2, string 12 and its plural, every reason, the banner and the spot taking the counts.
- New `App/NopeAppUITests/SaveQueueUITests.swift`, 5 tests: `testTheNextPhotoIsTakenWhileTheLastSaves` (the counted spot, not a button, the shutter off at the limit, no "Saved", audit, then saved in turn), `testSeveralPhotosNotSavedAreReportedOnce` (string 12, the not-saved spot, audit, Dismiss), `testTheCountedSpotRightToLeft`, `testTheCountedSpotInNightModeIsAllRed`, `testTheCountedSpotAtTheLargestTextSize`.
- `App/NopeAppUITests/CaptureStatusUITests.swift` (D's): `testTheSpotSaysSavedOnlyAfterTheSave` asserted the shutter is disabled while the photo saves ("as in 1.0.0"); it now waits for the shutter to be enabled, which is step 3.
- `scripts/ui-test-shards.txt`: the five new tests, with twice their local times marked "e" (as group D did).

### Results

All on the Mac, Xcode with the iOS 27.2 SDK, Simulator slot 2:

- App: build-for-testing for the iOS Simulator succeeded.
- Unit tests (`NopeKit-Package`, iPhone, coverage on): 1,974 passed, 0 failed (344, 58, 50, 1,370, 152). `scripts/check-coverage.sh`: 100% of lines and regions in NopeCore, NopeCapture, NopeDevelop and NopeSigning.
- UI tests, the five new ones and the 69 existing ones that take, save or show a photo (capture status and the saving and not-saved spots, the shutter, Last Photo and the viewer), 74 in all, retry off:
  - iPhone: 72 passed, 2 skipped (iPad-only tests), 0 failed.
  - iPad: 70 passed, 4 skipped (iPhone-only tests), 0 failed.
- `check-architecture.sh`, `check-security.sh`, `check-localization.sh`, `check-manual.sh`, `ui-test-shards.sh check`: pass.

## Review fixes (2026-12-05)

Found in the review before the merge, fixed on this branch:

- **A result reported while the camera takes a photo.** `SaveQueue.waitForTurnToReport` checks its turn again after each wake. A woken result runs a moment later; when the next capture began in between, it reported during that capture, and `captureStatus` left `.capturing` with the camera still busy.
- **A capture starting under a held failure's report.** `canCapture` is false while `SaveQueue.holdsFailure`. Between the last photo's "saved" and the failure's report the queue is empty, so a capture could start and the failure then landed on it.
- **The shutter after a failed press.** While a press whose photo the camera never returned waits to report (`SaveQueue.holdsFailedPress`), no photo is taken: the design's "after a failure the shutter stays unavailable until the photos still pending have their results".
- **Time to finish in the background.** `isFinishingPhotos` is also true while photos wait in the queue. After an earlier photo's result the status is `.saved` while the next still saves; leaving the app then asked iOS for no time.
- **Siri, Shortcuts, the watch and the self-timer report their own photo.** While a photo one of them took is being taken or saved (`CameraModel.ownResultCaptures`), the shutter's next photo waits for the save, as in 1.0.0. Before, a shutter photo taken during that save could put its own result in `captureStatus` when the request read its answer (a request's photo that was saved answered "not saved" when the shutter's photo failed). This is the other half of the owner's decision of 2026-12-05 (question 1 below: as built): requests and the shutter's waiting photos never mix. Files outside the row: `CameraModel+Shortcuts.swift` and `CameraModel+LiveActivity.swift`, a few lines each.
- Tests: five new ones in `SaveQueueTests` (the one for the held failure sets the queue's state step by step, with no waiting on task order) and three more checks in `aCaptureFailureBehindASaveIsReportedAfterIt`.

## Strings added (for the owner's Honesty review)

| Design string | Key | Table | Where |
| --- | --- | --- | --- |
| 10 | Saving %lld photos | Honesty | The spot's VoiceOver name and Large Content Viewer words from two photos saving |
| 12 | %lld of %lld photos were not saved: %@ | Honesty | The banner for a failure of several photos; English value `%1$lld of %2$lld photos %#@verb@ not saved: %3$@`, "was" for one, "were" otherwise |
| 12, reason | Reason: nope. couldn't confirm the details. | Honesty | "nope. couldn't confirm that the photo holds only the details you chose." |
| 12, reasons | Reason: the camera is paused. / Reason: a photo wasn't taken. / Reason: the camera sent a blank picture. / Reason: the photo couldn't be developed. / Reason: nope. isn't allowed to add photos. / Reason: the photo library couldn't add the photo. / Reason: the camera wasn't ready for the bracket. / Reason: this version of the app can't save photos. | Localizable | The clause after the colon, each the reason of the error's existing sentence without "Not saved:" and without "Try again." (the design's own example is the photo library one) |

The design gives string 12 with "the first failure's reason after the colon" and one example; the other reasons are drafted from the existing failure sentences and need the owner's read with the other Honesty strings.

## Hand-offs

1. **Focus bracket (`CameraModel+FocusBracket.swift`).** Nothing needed: it starts only when `canCapture`, which is false while photos wait. Listed so a later change there keeps that guard.
2. **Siri, Shortcuts and the Apple Watch below the limit.** They read `canCapture`, so while a shutter photo saves they answer as during a 1.0.0 save (busy), not only at the limit. See the question below.
3. **`docs/TESTING.md`, device check 12** (Release, #129): with two photos waiting at 12 MP and one at the largest size, 50 photos at each, by pressing as fast as the shutter allows: no memory warning, no ended app, every photo in Photos in the order taken, each "Saved" once. Also by eye: the count in the ring, the shutter dimmed at the limit, a failure of several photos ("Open Settings" with Photos access turned off mid-run).
4. **`docs/api/`, `llms.txt`, `CHANGELOG.md`.** New public NopeCore API: `SaveQueue`, `SaveFailureCount`, `CameraModel.saveQueue`, `.saveFailures`, `.canTakeNextPhoto`; `canCapture`'s documentation changed. `check-docs.sh` was not run. CHANGELOG: the shutter is ready for the next photo while the last one saves (up to two waiting at 12 MP).
5. **`docs/ARCHITECTURE.md`**, data flow from capture to Photos: single photos go through `SaveQueue`, saved one at a time in capture order.
6. **Design, `release-1.1.md` 3.4, "Step 3 (group E)"** (integration): the limit as built (12 MP means under 12.5 million pixels; low memory gives one until the app leaves); a failed capture behind a save counts as one of the photos in string 12; brackets, bursts, series, the self-timer, Siri and the watch wait for every save.

## Help topics affected (for MW)

- `photo-not-saved`: a failure while other photos were saving says "2 of 3 photos were not saved: …" once, after the others have their results; the photos that were saved are in Photos.
- `last-photo`: the spot shows the newest photo saving, with the number of photos still saving in the ring from two; none can be opened until saved.
- `buttons` / `camera-screen` (the shutter): the shutter is ready for the next photo as soon as the camera has taken the last one; it waits when two photos (one at the largest sizes) are still saving.

## Questions for the owner

1. **Decided by the owner on 2026-12-05: as built.** **Siri, Shortcuts and the watch while a shutter photo saves.** Recommended: keep them as built, busy until every save is done, as in 1.0.0; the design's wording ("at the limit … answered as a press during a save is today") also allows letting them take a photo below the limit. Letting them would need their result to be read from their own photo while another photo's result may arrive first; the conservative choice avoids that in 1.1.0.
