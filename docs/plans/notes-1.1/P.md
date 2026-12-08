# Group P: Model fixes (#149, #150, #154)

Branch `n110-P`, from `int-1.1.0` at `883a567` (T1 and group B merged). Plan: [1.1.0.md](../1.1.0.md), 3.26, 3.27, 3.30, 5.3 (row P and the conflict notes), 5.9 (the gap audit's row P) and section 6's rows for #149, #150 and #154; design: [release-1.1.md](../../design/release-1.1.md), section 21 (21.1 and 21.2), and the figure `release-1.1/small-changes.svg`, panel C; decisions 66 (a), 67 (a) and 68 (a). No research waits on this group (4.5): the wait's save allowance and margin are the design's provisional values until R3, and the Live Activity's margin is provisional until device check 23.

No setting, no flag, no Q tile.

## #154: a late hardware button release after a canceled hold

- **`Sources/NopeCore/ShutterHolds.swift`:** a press that the app ends while it is down (`releaseAll()`, and the new `cancel(_:)`) is recorded as canceled, and its release, however late, is `.stale`. A release with no press since the cancel is dropped too. A release that arrives before its press (`.early`) and a press that ends by its own release (`.current`, also repeated) are unchanged.
- **`Sources/NopeCore/CameraModel+Drive.swift`, the release handling only:** `hardwareButtonsTurnedOff()` cancels the hardware hold with `cancel(.hardware)` and then ends what the press started (`shutterCameUp(.cancelled, …)`), as before. Doc comments of it and of `cancelShutterHolds()` say that the late release takes no photo. Nothing else in the file changed.
- Why not "stale whenever the source isn't held", as 3.30 words it: a release with no press before it (`DriveTests.hardwareButtonStartsTheTimerInTimerMode`, `SessionPhotosTests.aReleaseAloneClosesTheViewerAndTakesNoPhoto`) and the system's own `.cancelled` followed by `.ended` (`DriveTests.hardwareButtonTakesAPhotoWhenReleased`) would then change, and 3.30 keeps the existing hold tests unchanged. Only the release of a press the app canceled is dropped, which is every cancel path of the issue.
- One existing assertion changed, because it asserted the bug: `BurstTests.holdsOfEverySourceEndTogether` expected the late release after `releaseAll()` to be `.current`; it is now `.stale`.

## #149: Siri and Shortcuts, a refused shot at zero and waits with a limit

- **`Sources/NopeCore/SelfTimer.swift`:** `CountdownEnd` (`.reachedZero`, `.canceled`) and `Countdown.lastEnd`, set before the action runs at zero and on a cancel of a running countdown, `nil` while one runs.
- **`Sources/NopeCore/ShortcutRequest.swift`:** two outcomes, `timerFinishedWithoutPhoto` (string 149) and `photoNotConfirmed` (string 150). `photosSaved` is 0 for both (its `default`).
- **`Sources/NopeCore/CameraModel+Shortcuts.swift`:**
  - The countdown's action records whether its photos began (`ShortcutShot`): a photo, a burst and an exposure bracket begin only when `canCapture`; a focus bracket also needs `canFocusBracket`. Refused = reached zero and not begun (design, 21.1). Camera stopped stays `cameraUnavailable(.notRunning)`; canceled stays `cancelled`.
  - Limits: the countdown's wait ends at its delay plus `shortcutWaitMarginSeconds` (10); the photos' wait at `shortcutPhotoWaitSeconds(photos:exposureSeconds:)`: for each planned photo its exposure plus `photoSaveAllowanceSeconds` (5), and the margin once. Both are the design's provisional values, marked for R3 beside the constants. The exposure (`longestPhotoExposureSeconds(bracketed:)`) is the manual shutter while manual controls are on and one is set; otherwise, and for a bracket's frames, the lens's longest (`Lens.exposureDurationRange.upperBound`); 0 when the lens reports none. Planned photos: one, the burst's count, an exposure bracket's frames, the watch's in-app bracket's frames, a focus bracket's frames.
  - With no delay the photos run in their own task (`takeWithinLimit`), so a wait that runs out ends the request and cancels nothing; a canceled camera screen still cancels the photos' task, as before.
  - After a wait runs out the request ends, so the inbox takes the next one: a photo request gets `busy` ("nope. is already taking a photo.") while the photo is still being taken, and a request that takes no photo is carried out.
- **`App/NopeApp/Intents/ShortcutDialog.swift`:** the two answers, in the Honesty table.
- **`Sources/NopeCore/CameraModel+Watch.swift` (group V's file, one switch):** the exhaustive `WatchResult` mapping would not compile without the two cases, so this branch maps `timerFinishedWithoutPhoto` to `.busy` (final, decision 68) and `photoNotConfirmed` to `.notSaved` for now. The second one is to be replaced by V's new result (below).
- **`App/NopeApp/DebugTools/SimulatedCameraLaunch.swift`:** scenario `slowCapture`: each photo takes 25 s, past the 15 s limit of one photo on the simulated lenses (no exposure range).
- `SimulatedShortcut.swift` needed no change: `-NopeSimulatedShortcut 0` and `0,0` with `slowCapture` give both test cases of the wait.

## #150: the Live Activity's stale date and out-of-date state

- **`Sources/NopeCore/LiveActivity.swift`:**
  - `LiveActivityContent.staleDate(sentAt:nextChange:leftScreenAt:)`, the design's table: a countdown's end + 30 s; running: the later of the next update (`minimumUpdateInterval`, 30 s) and the next expected change, + 30 s; saving: 60 s after each update; paused, a series that stops after a time: its end + 30 s; paused otherwise and saving paused: 10 minutes after the app left the screen (decision 66); ended: none. Constants `staleMarginSeconds` (30, provisional until device check 23), `savingStaleSeconds` (60), `unattendedStaleSeconds` (600).
  - `LiveActivityContent.staleCountLine` and `LiveActivityStaleCountLine` (strings 195 to 199): set number of photos (195); a timed series or a burst (196); astro or focus bracket frames (197); saving or saving paused (198); a self-timer, or any countdown (a start delay), with nothing saved (199). `nil` once ended.
  - `LiveActivityPresenting.start(_:staleDate:)` and `update(_:staleDate:)` carry the stale date; `end` has none.
- **`Sources/NopeCore/CameraModel+LiveActivity.swift`:** `liveActivityNextChange(at:)`: an interval series' next photo while it is still to come; otherwise the photo being taken, at the lens's longest exposure plus the save allowance. On the monotonic clock, so a clock change moves only its date.
- **`Sources/NopeCore/LiveActivityCoordinator.swift`:** each start and update carries the stale date; the moment the app left the screen is kept on the monotonic clock; the content is sent once more when the app leaves the screen (so a paused series' stale date counts from then, also when its phase doesn't change); a clock change works the stale date out again with the other dates. `minimumUpdateInterval` is now `nonisolated`, so the content (a `Sendable` struct) can read it.
- **`App/NopeApp/LiveActivity/SystemLiveActivities.swift`:** the stale date on `Activity.request` and `update` (`ActivityContent(state:staleDate:)`).
- **`App/Shared/SeriesActivity.swift`:** `SeriesActivityStaleDetails` (the triangle with "May be out of date" in the warning color, the red in Night Mode; the last count; the last sentence; no countdown, no progress bar), `SeriesActivityStaleSymbol` (labeled "Warning"); `SeriesActivityLockScreenView(content:isStale:)` (no Stop out of date; one VoiceOver element: title, "Warning", "May be out of date", the count, the last sentence); `SeriesActivityCompactCount(content:isStale:)` (the triangle, read as the same out-of-date lines). `SeriesActivityStyle.warning(_:)`.
- **`App/NopeControls/SeriesLiveActivity.swift`:** `context.isStale` to the Lock Screen view, the expanded region (out-of-date lines, the trailing triangle, no Stop) and the compact trailing part; minimal unchanged.
- **`App/NopeApp/DebugTools/LiveActivityGallery.swift`:** after the 19 current examples, the 11 that can go out of date (all but the ended ones) once more, drawn stale; each stale card is one element with the identifier `staleActivity`.

## Tests

- **Unit, new `Tests/NopeCoreTests/ShortcutLimitTests.swift`:** the limits' values and formula; the exposure (manual shutter, lens's longest, bracketed, no range); a burst's and the watch's bracket's limit (28 s for three photos of up to 1 s); a photo not taken in time answers `photoNotConfirmed`, Photos Saved 0, nothing canceled, then `busy` for a photo and `focusRangeSet` for a request that takes none, and the photo is saved later; the countdown's wait (delay + 10 s); the photo's wait after a countdown; an exposure bracket and a focus bracket not taken in time (no delay and after a delay); a focus bracket whose countdown wait runs out; a camera screen that goes away during the wait; refused at zero for a photo, a burst, an exposure bracket and a focus bracket (string 149, nothing captured); a canceled countdown keeps `cancelled`; the watch's mapping; `Countdown.lastEnd`.
- **Unit, new `Tests/NopeCoreTests/LiveActivityStaleTests.swift`:** the stale date for each row of the design's table (countdown, running between photos and during a long exposure, saving, a paused timed series, a paused series with a set number and saving paused, 10 minutes after the app left, ended); never before the next expected change and never `nil` while something is expected, for every kind and phase; the last count for each kind and phase; the next expected change; the coordinator's stale dates on start and update, the resend when the app leaves the screen, a paused series counted from the moment the app left, and the stale date worked out again after a clock change.
- **Unit, `Tests/NopeCoreTests/DriveTests.swift` (#154):** for each cancel path (buttons given back, app inactive, app in the background), the late release of a press that closed the viewer takes no photo and the next press does; the late release of a canceled press takes no photo; a late numbered on-screen release after the holds ended starts nothing; `ShutterHolds.cancel(_:)`.
- `FakeLiveActivities` (in `LiveActivityTests.swift`) records the stale dates.
- **UI:** `ShortcutUITests.testAPhotoNotConfirmedInTimeClaimsNothing` and `testAPhotoNotConfirmedInTimeSaysSoAndFreesTheNextRequest` (`slowCapture`); `NopeAppUITests.testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` (the out-of-date cards: their text, no Stop, one element each, audits in the default, largest text, right-to-left and Night Mode variants); `TakePhotoIntentUITests.testAPhotoNotConfirmedInTimeIsAResultWithNoPhotoSaved` (needs a signed build, as the other intent tests).
- **No UI test for string 149.** The refused shot at zero can't be arranged from the app: while a countdown runs every way to start a photo (the shutter, the hardware buttons, Siri, the watch, Start in Interval Settings) either cancels the countdown or is refused, and nothing else opens Compare. The unit tests reach it by marking a save in progress at the last second. Device check 24 already says "where that can be arranged".

- **Two existing tests repaired, `ShortcutUITests`:** `testARequestWithADelayCountsDownThenSaysThePhotoWasSaved` and `testACancelledCountdownSaysNoPhotoWasTaken` asked for a 30-second delay (`fix-ui-timing`, `1d714b3`, never run until now). Since #126 a delay over 10 seconds is answered when the timer starts ("Timer started, 30 seconds."), so both failed on the first run. They now use 10 seconds, the longest delay still answered after the photo.
- Three inbox tests in `ShortcutTests` (`stoppingDoesNotWaitBehindALongerRequest`, `aRequestLeftWaitingBehindAnotherSaysSo`, `aRequestTakenAtOnceDoesNotTimeOut`) let every timeout pass at once; with the new limits that also ended their photo waits, so they now let only the start timeout pass at once (`ShortcutTests.startTimeoutPassesAtOnce`).

## Strings (for the integrator; the catalogs are not edited here, 5.1)

| # | Catalog | Key (English) | Where |
| --- | --- | --- | --- |
| 149 | App Honesty table | The timer finished, but the photo couldn't be taken. No photo was taken. | `ShortcutDialog` |
| 150 | App Honesty table | nope. didn't finish taking the photo in time. Open nope. to see whether it was saved. | `ShortcutDialog` |
| 151 | `App/Shared/Honesty.xcstrings` | "May be out of date" and "Open nope. to check. Photos already saved are in Photos.": two keys, the label and the last sentence, with the count between them | `SeriesActivityText.staleLabel`, `staleClosing` |
| 195 | `App/Shared/Honesty.xcstrings` | %lld of %lld photos taken when last updated | `SeriesActivityText.staleCount` |
| 196 | `App/Shared/Honesty.xcstrings` | %lld photos taken when last updated (needs a plural variant: "1 photo taken when last updated") | same |
| 197 | `App/Shared/Honesty.xcstrings` | %lld of %lld frames taken when last updated | same |
| 198 | `App/Shared/Honesty.xcstrings` | %lld of %lld photos saved when last updated | same |
| 199 | `App/Shared/Honesty.xcstrings` | No photo saved when last updated | same |
| 256 | `App/Shared/Localizable.xcstrings` | Warning (the VoiceOver name of the out-of-date triangle; the design's 21.2 says VoiceOver reads "Warning"). Numbered after the design's last, 255, for the Honesty review | `SeriesActivityText.warningSymbol` |

String 194 (the watch) is V's. All of 149 to 151, 195 to 199 and 256 are read in the Honesty review; 149 to 151 and 195 to 199 are H strings for the Honesty review (decision 26); 151's wording was approved on 2026-11-29 (decision 67).

## Hand-offs

- **Group V (wave 1), the watch's lines for the two new outcomes** (plan 5.9, row P):
  1. `Sources/NopeCore/WatchMessages.swift`: a new `WatchResult` case for a wait that ran out (for example `notConfirmed`), coded like the others, so a watch app older than the phone app shows its "Update the app on your phone and watch" for it.
  2. `Sources/NopeCore/CameraModel+Watch.swift`: in `WatchResult.init(_ outcome:)`, replace this branch's `case .photoNotConfirmed: self = .notSaved` with the new case. Keep `.timerFinishedWithoutPhoto` in the `.busy` line (decision 68: "The camera was busy. No photo taken.").
  3. `App/NopeWatch/WatchText.swift`: string 194, "Can't confirm the photo. Check your phone.", shown as a warning with the triangle; the status line's text and its VoiceOver label, announced once as other results are.
  4. The watch's simulated phone: a scenario that answers with the new result.
  5. One watch UI test for it.
  6. `Tests/NopeCoreTests/ShortcutLimitTests.swift`, `theWatchSaysTheCameraWasBusyForAShotRefusedAtZero`: change the expectation for `photoNotConfirmed` from `.notSaved` to the new case (V's coverage test for the new mapping can live there or in `WatchTests`).
- **Groups E and F (wave 2), `CameraModel+Drive.swift`:** only `hardwareButtonsTurnedOff()` and two doc comments changed. `ShutterHolds.cancel(_:)` is the way to end one source's hold so its late release is dropped.
- **Group W (wave 2), `DriveTests.swift`:** P added a `HoldCancel` enum, `cancelHold(_:of:)` and four tests in a new "A late release after a canceled hold (issue #154)" section before "Burst"; the helper functions and the suite's attributes are untouched.
- **Integration:**
  - The strings above.
  - `scripts/ui-test-shards.txt`: the three new UI tests are added in this branch with estimated times (see "Runs").
  - `docs/api/`: `CountdownEnd`, `Countdown.lastEnd`, `ShortcutOutcome.timerFinishedWithoutPhoto` and `.photoNotConfirmed`, `LiveActivityContent.staleDate(sentAt:nextChange:leftScreenAt:)`, `staleCountLine`, the three stale constants, `LiveActivityStaleCountLine`, `LiveActivityPresenting`'s new signatures, `CameraModel.liveActivityNextChange(at:)`, and `LiveActivityCoordinator.minimumUpdateInterval` now `nonisolated`.
  - `docs/ARCHITECTURE.md` (the Live Activity paragraph): one sentence that each start and update carries a stale date and what the activity shows after it.
  - `docs/TESTING.md`: the `slowCapture` scenario in the list of simulated cameras; `TakePhotoIntentUITests` now has six tests (the "They cover" sentence).
  - A CHANGELOG line, for example: "Siri and Shortcuts say when a self-timer finished but the photo couldn't be taken, and stop waiting for a photo after a limit instead of without one. The Live Activity says it may be out of date when the app is no longer running to update it. A hardware button released after a canceled hold no longer takes a photo."
- **Device checks:** 23 (what iOS draws for a stale activity on the Lock Screen, in the Dynamic Island compact and expanded and in the Smart Stack; whether 30 s is the right margin; that Stop is gone) and 24 (a Siri timer refused at zero where it can be arranged; a volume button held to close the viewer and released after leaving the app: no photo; the watch shows "The camera was busy" for a timer shot refused at zero).

## Help topics affected (for MW)

- `manual/en-US/live-activity.md`, "Good to know": a line that when the app is no longer running to update it, the activity says it may be out of date, shows the last count it knew and has no Stop; opening the app shows what happened. Its `tests:` could add `LiveActivityStaleTests`.
- `manual/en-US/siri-and-shortcuts.md`, "Good to know": a line that a request waits a limited time for its photo; when the photo takes longer, Siri says so and the camera screen shows whether it was saved. And that a self-timer that ends while the camera can't take the photo says no photo was taken. Its `tests:` could add `ShortcutLimitTests`.
- `manual/en-US/self-timer.md` and `buttons.md`: no change (the hardware button fix restores the documented behavior).

## The design review (2026-11-29) and the owner's decision

Verdict: approve after F1 and F2. Fixed on this branch:

- **Owner decision: a ceiling under the system's timeout.** Each Siri, Shortcuts or watch request that takes photos waits at most `CameraModel.shortcutTotalWaitSeconds`, 20 s, from when the camera screen takes it (the camera's start, the countdown and the photos). Each wait's own limit (the formula above) is capped by what is left of it (`cappedWaitSeconds(_:secondsLeft:)`), so people always hear the app's own answer, string 150 when it runs out; the photos still finish and are saved. How the system's limit is known: Apple's documentation says an App Intent that runs in the background gets about 30 seconds ([LongRunningIntent](https://developer.apple.com/documentation/appintents/longrunningintent), the source already cited at `PhotoShortcut.longestDelayAnsweredAfterPhoto`), and this project measured it on the iOS 27.2 Simulator: Take Photo with a 40-second delay ended with the system's timeout after 31 seconds (`TakePhotoIntentUITests`, 2026-11-21). Twenty seconds leaves 10 of the 30 for what happens before the camera screen takes the request (the Assistant Access question, opening the app, a request queued behind another). R3 still tunes the values.
- **Changed by owner decision, 2026-12-07:** the Apple Watch's photo request has no whole-wait ceiling (`PhotoShortcut.waitsForTheResult`); each of its waits keeps its own limit (the exposure, 5 s save allowance per photo, 10 s margin). Siri and Shortcuts keep the 20-second ceiling (`ShortcutLimitTests.theWatchWaitsPastTheWholeWaitCeilingAndSiriDoesNot`; `notes-1.1/FX1.md`).
- **F1:** the running stale date is `max(nextUpdate + changeSeconds, nextChange) + margin`, where `changeSeconds` (`CameraModel.liveActivityChangeSeconds`) is the series' interval, or one frame's longest exposure and save allowance. A change of the counts within the 30 s minimum interval is skipped and not sent again, so a 30 s interval series could go stale while running; `aThirtySecondSeriesWithASkippedUpdateStaysCurrent` covers it.
- **F2:** the activity's symbol is hidden from VoiceOver out of date, so the title is read once; the UI test asserts the first card's whole label.
- **F3:** a clock change sends every shown activity again (its stale date is on the wall clock), not only one with dates; tested with a running burst (`anActivityWithoutDatesIsSentAgainForItsStaleDate`, which replaces `anActivityWithoutDatesIsNotSentAgain`).
- **F4:** the expanded Dynamic Island's trailing triangle is hidden from VoiceOver (`readsWhenStale: false`); the compact one keeps the full label. Not reachable from the gallery; to confirm in device check 23.
- **F5:** when the self-timer doesn't start (the camera became busy while a bracket request waited for its reading), the request answers `busy` (`startShortcutTimer`); tested.
- The out-of-date view has no progress bar: `testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` finds the bar in a current card's pixels and none in three out-of-date cards (the bars are hidden from VoiceOver, so they are found by their pixels).
- **Owner decision (2026-11-30):** the Dynamic Island's out-of-date triangles, compact and expanded, stay white (red in Night Mode), as built, not the warning color; to be checked again in device check 23. No code change.
- **Runs after the review's fixes (2026-11-30, slot 4):** unit tests with coverage, 1,673 tests pass, `check-coverage.sh` 100% (one run before showed `LensCatalog.swift` 51/52 regions, untouched here, and took an hour on a test whose wait predicate didn't match the capped wait; the predicate was fixed, and the run after was 100% in 14 s). `check-architecture.sh`, `check-security.sh`, `check-manual.sh`, `check-localization.sh`, `ui-test-shards.sh check`: pass. UI tests once each with `--only`: the 12 `ShortcutUITests` and 6 Live Activity and system-surface tests pass on "n110 slot4 iPhone" and "n110 slot4 iPad" (the out-of-date test, with the exact label and the progress-bar check, 327 s and 264 s); `NopeAppIntentsUITests` (signed Simulator build) 6 of 6 on both. The hardware-shutter viewer tests were not run again (no change since their pass).
- **F6** stays V's: the `.notSaved` placeholder for `photoNotConfirmed` on the watch must be replaced before the release (item 2 of V's list).

## Question for the design lead

- **The warning color on a light Lock Screen.** "May be out of date" is drawn in the warning color (`NopeColor.warning`, system orange), as 21.2 says. The gallery's accessibility audits pass in all four variants, but the gallery is not the real Lock Screen: orange text on a light Lock Screen background may be below 4.5:1. To confirm in device check 23; if it fails, a darker warning text color for light backgrounds is a design decision.

## Runs (2026-11-29, iOS 27.2 Simulator, Xcode 27.2, Simulator slot 5)

- `xcodebuild build-for-testing`, scheme `NopeApp` (app, extensions, watch app, both UI test bundles): passes, unsigned and with the Simulator's own signing (for `NopeAppIntentsUITests`).
- Unit tests, scheme `NopeKit-Package`, on "n110 slot5 iPhone", with coverage and the atomic counters: 1,669 tests pass (264, 56, 35, 1,185, 129). The first run had 8 failures, all fixed (above and commit `f5e0134`); the run after the fixes passed on its first try. `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,252/9,252 lines, 4,903/4,903 regions). One run before the last showed `HEIFReader.swift` 134/135 and `RAWDecoderOptions.swift` 18/19 regions (files this group didn't touch; the Mac's load average was about 27, three other groups testing); the next run, the same tree, was 100%.
- `scripts/check-architecture.sh`, `check-security.sh`, `check-manual.sh`, `check-localization.sh`, `ui-test-shards.sh check`: pass. `check-repo.sh`: fails only on `llms.txt` not listing the notes files (as for B). `check-docs.sh`: the DocC build reports only the existing `NopeMarkColors` link warnings in `DesignTokens.swift`; the comment check reports only the existing `NightModeSwitch.Colors.init` in `CameraStyle.swift`; `docs/api/` differs (integration).
- UI tests, once each with `scripts/run-ui-test-shard.sh --only` (no retry): every `ShortcutUITests` test (12), every `LiveActivityUITests` and `SystemSurfacesUITests` test (6), and the two hardware-shutter viewer tests (`testHardwareShutterClosesPhotoDetailsAndTheViewer`, `testViewerEscapeAndHardwareShutterClose`).
  - "n110 slot5 iPhone": 18 passed, 2 failed (the 30-second tests above); after the fix both passed on their run.
  - "n110 slot5 iPad": 19 passed, 1 skipped (`testViewerEscapeAndHardwareShutterClose`, iPhone only).
  - Times: the out-of-date gallery test 310 s (iPhone) and 260 s (iPad); the two wait tests 21 and 32 s, 20 and 32 s.
- `NopeAppIntentsUITests` (signed Simulator build, `-only-testing`): all 6 pass on the iPhone and on the iPad, the new one included (Photos Saved 0 after about 22 s).
- `scripts/ui-test-shards.txt`: the three new tests added with twice their local times, estimated ("e"), in the shards with the least time.
- Not run: the full shards and the watch tests (integration).
