# Group FU1: two follow-ups to groups O and V (#148, #181)

Branch `n110-FU1`, from `int-1.1.0` at `69544d54` (group O merged). Two owner decisions of 2026-12-05: O's open item 6 (the message inside Photo Details) and V's and SE's open question (the phone's card during a watch burst's delay). Plan: [1.1.0.md](../1.1.0.md). Design: [release-1.1.md](../../design/release-1.1.md), section 21 (#148) and 26.5 (#181).

## What changed

### #148: "Photos couldn't be opened." inside Photo Details

- **`NopeCore/PhotosOpenStatus.swift`:** `showsMessageInPhotoDetails` (public). Photo Details is a sheet over the place that opened it, and its Open in Photos is that place's request, so the line shows whenever either place holds the message and goes by that place's rules: Photos opens from either place, the next photo, the viewer closing (the viewer's message) or opening (the camera's). Unit test `photoDetailsShowsTheLineWhileTheMessageShows`.
- **`NopeUI/PhotoDetailsSheet.swift`:** `PhotoDetailsPhotosNotOpenedLine`, one row directly above Open in Photos in its section: string 148 from `PhotosNotOpenedMessage.text` (no new string), with the warning triangle drawn as Photo Details' other warning symbols (`SymbolLine`: the symbol in the warning color, the words in the page's text color; design 13.11). One static text element (`PhotoDetails.photosNotOpened`). It posts no announcement: `PhotosOpenWatcher` (O) announces each failure once, and it still runs under the sheet, so VoiceOver hears it once. Open in Photos in the sheet has the identifier `PhotoDetails.openInPhotos`, so the tests tell it from the viewer's.
- **The button stays in view.** The first run at the largest text size, right to left, found the line (217 points tall, three lines) pushing Open in Photos below the sheet's lower edge. The list is now inside a `ScrollViewReader` and scrolls to keep Open in Photos, with the line above it, in view when the line comes in (`NopeMotion.panel`, none with Reduce Motion). The UI tests assert the button is still hittable below the line.
- Photo Details over the camera (Last Photo's action) shows the same line for the camera's message.
- `docs/design/ACCESSIBILITY.md`, "What's in This Photo": the line in the VoiceOver order.

### #181: the phone's card names a watch burst's delay

- **`NopeCore/WatchBurstGuard.swift`:** `isCountingDownToBurst` (public get). The guard is kept for the app's life and is already in the camera's environment (`\.watchBurstGuard`), so the card reads it there.
- **`NopeCore/WatchCommandServer.swift` (CP2's file in this wave):** the server's `isCountingDownToBurst` reads the guard's, and `takeBurst(afterSeconds:)` sets the guard's around the countdown (3 lines, away from CP2's hunks).
- **`NopeUI/DriveControls.swift`:** `ModeCardState.burstCountdown(remaining:)`; `resolve` and `current` take `isCountdownToBurst`; the card says "Burst in 10s" with Cancel Timer. The self-timer's own countdown, in any mode, stays "Photo in 10s"; Astro's start delay stays Astro's. VoiceOver reads the card's words as it reads "Photo in 10s"; the seconds are announced as before. Unit tests `aWatchBurstsDelayNamesTheBurst`, `theBurstCountdownSaysBurstAndTheSeconds` (`DriveCardsTests`), `theGuardKnowsTheCountdownIsBeforeTheWatchsBurst` (`WatchBurstTests`).
- **`Localizable.xcstrings` (NopeUI):** new string "Burst in %@", with its translator comment, at Xcode's place for it (before "Burst Speed").
- **The watch's own screen** already names the burst: "Burst in 7 seconds" (`WatchText`, string 155, "Photo in %@ · Burst in %@"; `WatchBurstUITests`). Not changed.
- **Debug:** `-NopeSimulatedWatchBurst <0|3|10>` (`App/NopeApp/DebugTools/SimulatedWatchBurst.swift`) sends the watch's Start Burst through a `WatchCommandServer` with the app's guard each time the UI test posts `com.photivra.nope.debug.simulatedWatchBurst`. One `.task` line in `App/NopeApp/NopeApp.swift`.

## For the integrator (lines in other groups' files)

- **CP2, `Sources/NopeCore/WatchCommandServer.swift`:** the three lines above are on this branch; keep them when CP2 is merged (CP2's lines are in `sendStatusChanges`, `watchReachabilityChanged` and the two `resumeFromIdlePause` calls).
- **CP2, `App/NopeApp/NopeApp.swift`:** the `SimulatedWatchBurst` line is on this branch, in the `#if DEBUG` block after `SimulatedHardwareButton`; CP2's line is earlier in the file.
- **T2, `PhotoDetailsSheet.swift`:** the body's list is indented one level more (inside the `ScrollViewReader`), so T2's one-line edit there will need to be reapplied by hand.
- **T2:** the new line's triangle is a `SymbolLine` in Photo Details, so T2's `warningMark()` change there covers it; if T2 changes each call site instead, add `PhotoDetailsPhotosNotOpenedLine` (`PhotoDetailsSheet.swift`).
- **MW, `manual/en-US/whats-in-this-photo.md`** (or `last-photo.md`): when Open in Photos in Photo Details doesn't open Photos, the same message shows above the button, and goes as the viewer's does. **`manual/en-US/watch-burst.md`, "With a delay":** the iPhone's card says "Burst in 10s" during the countdown, with Cancel Timer.
- **`docs/TESTING.md`:** the Debug launch argument `-NopeSimulatedWatchBurst`.
- **`docs/api/`:** `PhotosOpenStatus.showsMessageInPhotoDetails`, `WatchBurstGuard.isCountingDownToBurst`, `LiveActivityStatusLine.burstIn`, `LiveActivityCoordinator.watchBurstGuard`, and the new parameter of `CameraModel.liveActivityContent`.
- **`CHANGELOG.md`** (1.1.0, under the #148 and #181 lines): "Photos couldn't be opened." also shows inside Photo Details; the iPhone's card and the Live Activity say "Burst in" during a watch burst's delay.
- **`scripts/ui-test-shards.txt`:** the four new UI tests are added on this branch, at the end, each in the least-loaded shard of each device at twice its local time with an "e".
- **Device check:** during a watch burst's delay, with Live Activity on, the Apple Watch's Smart Stack and Notification Center over the app show "Burst in" with the time left.
- **Device check:** VoiceOver hears "Photos couldn't be opened." once when Open in Photos fails inside Photo Details (XCTest can't hear announcements).

## Review

- **The Live Activity names the burst too.** The builder's open item said the Live Activity's "Photo in 0:07" could show during a watch burst's delay only while the app is off screen, where the countdown is cancelled. That is not so: the countdown is cancelled only in the background (`CameraModel.setInForeground`), and the activity starts with the countdown, so it is on screen while Notification Center or Control Center covers the app, and in the Apple Watch's Smart Stack. Fixed with the same words:
  - `NopeCore`: `LiveActivityStatusLine.burstIn`; `CameraModel.liveActivityContent(continuing:isInForeground:now:isCountdownToBurst:)` gives the delay the burst's kind, so the activity stays the burst's when the burst begins; `LiveActivityCoordinator.watchBurstGuard`, which the app sets (one line in `App/NopeApp/NopeApp.swift`, beside `liveActivities.observe`).
  - `App/Shared/SeriesActivity.swift` and `App/Shared/Localizable.xcstrings`: "Burst in %@", with its translator comment (the Live Activity's own catalog; the same words as the card's).
  - Unit tests: `statusLines`, `contentForEachRun` (`LiveActivityTests`), `theLiveActivityNamesTheBurstDuringTheWatchsDelay` (`WatchBurstTests`).
  - Not changed: the Debug gallery of Live Activities (`LiveActivityGallery`) has no example of the burst's countdown; its layout is the self-timer's countdown with the Burst title and symbol.
- Merged `int-1.1.0` at `800b64a2` (CP2 and K1) without conflicts; the three lines in `WatchCommandServer.swift` and the Debug line in `NopeApp.swift` are in place beside CP2's.

## Tests

On the final tree (`int-1.1.0` at `69544d54`), iOS 27.2 Simulators:

- Build for iOS 27.2 (`build-for-testing`, the app with its UI tests, and the package with coverage): succeeded.
- Unit tests with coverage: 2,365 tests pass (1,649 in 139 suites with 1 known issue from before, 399, 184, 74 and 59); `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 12,052/12,052 lines, 6,480/6,480 regions).
- UI, 36 tests (the 4 new ones; every Photo Details test; the viewer's #148, Photo Details and paging tests; every drive card test, including Timer's "Photo in"): iPhone 33 passed, 3 skipped (iPad only), 0 failed; iPad 35 passed, 1 skipped, 0 failed. No test needed its retry.
- The first run of the new tests found three test problems and one product problem, all fixed before the final run: the watch test didn't choose Burst on the strip; the list's cells scrolled away under the audit and on reopening, so the line was looked for off screen; and at the largest text size, right to left, the line pushed Open in Photos below the sheet (fixed in the sheet, above).
- check-architecture, check-security, check-localization, check-repo, check-manual, `scripts/ui-test-shards.sh check` and `scripts/test-ui-test-shards.sh`: pass.
- The watch app is not changed, so the watch tests were not run.

### The review's run

On the reviewed tree (this branch with `int-1.1.0` at `800b64a2` merged), iOS 27.2 Simulators:

- Build for iOS 27.2: succeeded.
- Unit tests with coverage: 2,426 tests pass (1,708 in 142 suites with 1 known issue from before, 401, 184, 74 and 59); `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 12,625/12,625 lines, 6,735/6,735 regions).
- UI, the same 36 tests: iPhone 32 passed, 3 skipped (iPad only), 1 failed; iPad 34 passed, 1 skipped, 1 failed. The four new tests pass on both.
- **The one failure is not this group's:** `testAstroCardsCoverage` fails the same way on iPhone and iPad, and on `int-1.1.0` at `800b64a2` alone (run once by itself there). After Stop Frames the Astro card doesn't return within the test's 10 seconds. Since group CP2, a series' frames are taken while earlier frames save; in the `astro` scenario a frame is taken at once and each save takes half a second, so the run is far ahead of its saves (frame 135 of 300 at Stop) and the card stays until they are all saved. It passed on this branch before CP2 was merged. For the integrator and CP2: give the `astro` scenario's frames a time to take, as `burst` has, or bound how many frames an Astro run lets wait; then run every test that launches `astro` (`AstroUITests`, `DriveCardsUITests`, `FocusBracketUITests`, `StatusLineUITests`, `LensPinchUITests`, `CameraShellUITests`, `BracketUITests`).
- check-repo, check-no-ai, check-localization, check-architecture, check-security, check-manual and `scripts/ui-test-shards.sh check`: pass.
