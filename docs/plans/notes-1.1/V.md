# Group V: Watch (#198, #170, #181, #171)

Branch `n110-V`, from `int-1.1.0` at `883a567` (T1 and group B merged); `int-1.1.0` at `2ea2af3` (group P) merged in on 2026-11-30. Plan: [1.1.0.md](../1.1.0.md), 3.42 to 3.44 and 3.65, the row of V in 5.4c and 5.9; design: [release-1.1.md](../../design/release-1.1.md), section 26 (26.2 to 26.8) and strings 152 to 168 and 250 to 254; figure `release-1.1/watch-status.html`. Decision 56 (a): layout A. Decision 84: no R19. No feature flag: everything is on once merged. The debug launch arguments only simulate a phone or a condition.

## What changed

### #198: the watch tests at the largest text size

- The size is applied by the first way of 26.8: the launch argument `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`. On the watchOS 27.2 Simulator (Apple Watch SE 3, 40 mm) the app reports `accessibility5` and the status line is taller than at the default size, so the second and third ways are not used. Not done: reading the category list from the Simulator's own Text Size screen; the proof below stands in for it.
- `launchAtTheLargestTextSize` (in `NopeWatchUITests.swift`) proves the size before each largest-size test: it launches at the default size, measures the status line, launches again at the largest size, and fails unless the status line is taller and the app reports `accessibility5`. In Debug builds the screen (`WatchScreen`) has the text size in use as its accessibility value (`TextSizeProof` in `RemoteShutterView.swift`).
- `scroll(to:in:)` counts a control as reached only when it exists and its frame is inside the window (1 pt for rounding), scrolls with the Digital Crown by about what is left of the control (a swipe flung past a 135 pt row at the largest size), with a slow swipe where the crown doesn't move the view, fails after ten tries and returns the count. The two named tests and `testARunningBurstAtTheLargestTextSize` assert at least one scroll to the last control on the 40 mm watch (window height 197 pt), as 26.8 says; on 49 mm the last control fits on the first screen in some states, so the assertion is not made there.
- Deliberate failing runs on 40 mm, watchOS 27.2, kept for the pull request:
  - Size argument removed (`largestTextSize = []`): both tests fail with `("large") is not equal to ("accessibility5") - the largest text size was not applied`.
  - Controls out of reach (`mostSwipes = 0`): both fail with `"WatchDelay" Button is reached by scrolling: frame (9.5, 207.5, 143.0, 56.5) in the window (0.0, 0.0, 162.0, 197.0) after 0 swipes` (and 157.5 for the Delay list test). Delay starts below the 197 pt window, which the 1.0.0 helper's `isHittable` did not see.
- `docs/TESTING.md`: a new section, "The watch tests at the largest text size (issue #198)", under the UI tests.

### #170: connect faster

- `NopeCore/WatchRetrySchedule.swift` (new): 1, 2, 4 s, then 5 s.
- `WatchRemote`: `clock` (a `NopeClock`, `.system` by default), `isActive`, `asksAgain`, `keepAsking()`. A failed or timed-out send (WatchConnectivity's own reply time-out, `WCError.messageReplyTimedOut`, arrives as a thrown error; no time-out of the app's own) shows Connecting; only the session reporting the phone unreachable shows "Can't reach your phone".
- `NopeWatchApp.swift`: `isActive` from the scene phase (inactive also with the wrist down), and `.task(id: remote.asksAgain) { await remote.keepAsking() }`.
- `WatchCommandServer.watchReachabilityChanged()` sends the current status (also when it is the one sent last) while `isServing` and the watch is reachable; `PhoneWatchSession` calls it from `activationDidCompleteWith` and `sessionReachabilityDidChange`.

### #181: Start Burst

- Protocol version 2 (`WatchMessageCoding.version`): `WatchCommand.startBurst(delay:)`, `.stopBurst`; `WatchStatus.burstReady`, `.countingDownToBurst`, `.burstRunning(count:)`, `.burstSaving(count:)`; `WatchResult.savedBurst(WatchBurstSummary)` (saved, all signed, seconds, rate, ended by the lost link). A version 1 message gets "not understood". The design names these as fields of `PhoneUpdate`; they are carried in the status and the result instead, with the same content.
- `CameraModel+Watch.swift`: the burst statuses; `isWatchBurstMode` (Burst and the astro helper off, as `DriveIntent.startBurst` requires); `watchBurstResult(endedByLostLink:)` from `lastPressPhotos` and `drive.lastBurst`: none saved is Not saved, one is a photo, two or more a burst with the summary. A burst that failed after saving photos reports the saved photos, not "Not saved"; the phone shows the failure.
- `WatchCommandServer`: Start Burst is `model.send(.drive(.startBurst))`; a delay is counted down with `drive.countdown.run(seconds:)` (the self-timer; `SelfTimer.swift` and `CameraModel+Drive.swift` are not edited); the status during it is `countingDownToBurst`. A start outside Burst answers the existing "busy", with the camera unavailable "not taken"; the same check runs again when the delay ends. Stop is `send(.drive(.stopBurst))`.
- `NopeCore/WatchBurstGuard.swift` (new): `gracePeriod` = 5 s (provisional, device check 30); ends a watch-started burst with `drive.requestBurstStop()` when the watch stays out of reach for the period; reachable again within it cancels. `lastEndedBurst` and `endedByLostLink(_:)` keep the reason for the phone's card. `PhoneWatchSession.burstGuard` keeps one for the app's life and passes it to each server.
- Watch: the main button follows `WatchRemote.mainAction` (Take Photo, Start Burst, Stop, Cancel Timer); "Burst started" and "Burst ended. 12 photos saved." are announced; Stop is named "Stop Burst" for VoiceOver (input labels "Stop" and "Stop Burst").

### #171: one status at a time

- Layout A. The first-step check on the 40 mm Simulator: the bottom bar holds a labeled Delay item (the timer symbol and "Off", VoiceOver "Delay, Off"), so layout B is not used.
- `RemoteShutterView.swift` rewritten: the status line (`headline`, one element with a running burst's count in `title2` bold monospaced digits, `updatesFrequently`); the main button (`MainButtonStyle`: filled when usable, a dashed outline with the secondary label when not, an outline in every state with the wrist down); the instruction (`footnote`, secondary, hidden from VoiceOver, the button's hint); the bottom bar with Delay (pushes the Delay list) and the chip (symbol and age, `ViewThatFits` for "12 · now" or the age alone); at accessibility sizes no bottom bar and the last result and Delay as rows.
- New `LastResultSheet.swift`: title, age, result with its mark, and the lines of 26.7's table.
- `WatchRemote`: `lastResultTime`, `lastResultAge(at:)` (Just now, whole minutes, gone at 30 minutes), `Display.otherVersion` (different versions are the status, never the chip), `WatchResultPresentation` (mark and sheet lines, unit-tested in `NopeCore`).
- `WatchText.swift` rewritten with strings 152 to 168 and 250 to 254. `SimulatedPhone.swift`: the burst scenarios and `differentVersions`. `NopeWatchApp.swift`: `-NopeSimulatedLuminanceReduced` (Debug only).
- The chip and the main button keep the 1.0.0 identifiers `WatchResult` and `WatchShutter`, so the manual's controls (`watch.result`, `watch.shutter`) stay valid; Stop is `WatchStopBurst`.

## Tests

- Unit (`NopeKit-Package`, iOS 27.2 Simulator, coverage with the atomic counters; last run on "iPhone 18 Pro" in slot 1 after the `notConfirmed` result): 1,667 tests pass (264, 56, 35, 1,183, 129); `scripts/check-coverage.sh`: 100% (NopeCore 9,309/9,309 lines, 4,977/4,977 regions). New: `WatchRetryTests` (8), `WatchBurstTests` (22); `WatchTests` updated for version 2 and extended (the age, each result's mark and lines, different versions).
- `scripts/check-architecture.sh`, `check-security.sh`, `check-manual.sh`, `check-localization.sh`, `ui-test-shards.sh check`: pass.
- `build-for-testing`: `NopeApp` (generic iOS Simulator, with the watch app) and `NopeWatch` (generic watchOS Simulator): pass.
- Watch UI tests (`NopeWatchUITests`, 41 tests in four files): see "Results" below.
- Phone UI tests: none affected (no phone screen changed; `PhoneWatchSession` has no UI test).

## Strings (the watch's catalog, `App/NopeWatch/Localizable.xcstrings`)

Every string of the watch is new or reworded (the 1.0.0 sentences with "nope." are gone): 152 to 168 and 250 to 254, as written in the design. Additions the design's tables don't number, each from the approved figure or a form of a numbered string:

- "Last photo" and "Last burst": the row titles at the largest sizes (panel 29).
- "%lld photos saved · %@": string 165 without the rate, for a burst of two photos (the rate needs three).
- "%@ ago" is used with the short age in the row ("2 min ago", panel 29) and the spelled-out one in the sheet ("1 minute ago", panel 10).
- "%lld photos" and "Saving %lld photo(s)…" have plural variants (a running count can be 1).

Not a catalog string: 167 ("Dimmed. %@"). The button is disabled, so VoiceOver says "dimmed" itself, and the hint is the instruction alone; a "Dimmed." in the hint would be read twice. Not checked with VoiceOver on a device.

## Hand-offs

- **Group P (done here, in the merge of `int-1.1.0`):** P's switch in `WatchResult.init(_ outcome:)` keeps `.timerFinishedWithoutPhoto` → `.busy` (decision 68) and maps `.photoNotConfirmed` → `.notConfirmed` (string 194); `ShortcutLimitTests.theWatchSaysTheCameraWasBusyForAShotRefusedAtZero` expects it. Also built here: string 194, the scenario `notConfirmed` and `testAPhotoNotConfirmedPointsToThePhone`.
- **Group J's `IntentContentTests.swift`:** its exhaustive switches did not compile on `int-1.1.0` with P's two `ShortcutOutcome` cases, nor here with the new watch cases; both are added (the outcomes, `WatchResult.savedBurst`, `.notConfirmed`, `.notInBurst`, the four burst statuses, `startBurst` and `stopBurst`), each with a sample that passes its check.
- **Group SE (burst card, wave 3):** string 168 under the summary when `burstGuard.endedByLostLink(model.drive.lastBurst)`, announced once after the summary. The guard is `PhoneWatchSession.burstGuard` (app target); `NopeApp.swift` has to pass it to the camera screen (J's in wave 1, O's in wave 3). Also: during a watch burst's delay the phone's card reads "Photo in 10s" (`timerCountdown`), because the countdown is the self-timer's; whether it should say the burst is a question for the design.
- **Group SE (`WatchTests`):** the Burst Limit cases: `theWatchShutterTakesOnePhotoInBurstWithABurstLimit` (unchanged) and, with the limit gone, Start Burst from the watch is no longer a limited burst.
- **Group W (wave 2):** the watch UI test files changed a lot here (helpers `scroll(to:in:)`, `launchAtTheLargestTextSize`, `checkSheet`, the pixel helpers).
- **MW (manual):** `watch-remote.md` names `watch.result`, which is now the chip; the gated `watch-status` and `watch-burst` topics can use `watch.stopBurst`, `watch.delay`, `watch.result` and `watch.screen`. Tests to cite: `WatchStatusUITests`, `WatchBurstUITests`, `WatchRetryTests`, `WatchBurstTests`.
- **Design / integration:** redraw `docs/design/watch.html` and `screens/watch-*` (26.7, "Comps to redraw at integration"); the test screenshots carry the figure names (`watch-burst-running`, `watch-burst-sheet-lost-link`, …). Not redrawn here.
- **Integration:** `docs/api/` (new public `NopeCore` symbols: `WatchRetrySchedule`, `WatchBurstGuard`, `WatchBurstSummary`, `WatchResultPresentation`, `WatchRemote` additions); the `NopeCore.docc` topic list; `llms.txt` lists this file; a CHANGELOG line for each issue; `docs/TESTING.md`, "Apple Watch on a device", gets device checks 29 and 30.
- **On a device (checks 29 and 30):** the 2 s connection target, Always On redraws, the grace period, VoiceOver's reading of the disabled button, and the haptics.

## The owner's decisions (2026-11-30), after the design lead's review

1. **40 mm, the states that didn't fit** (Camera access is off, Can't reach your phone, Camera not available, the link lost during a burst): layout A with a compact fit. On the smallest watch (column at most 170 pt wide), at the default text sizes, for a state whose main button can't be used and that has an instruction, the column's gaps are 4 pt (not 8) and the button 44 pt tall (not 56); if it is still short, the rest scrolls. Measured on 40 mm (Debug fit flag, content height in the height between the bars): with the compact fit the four warning states fit; the link lost during a burst is 137 pt in 124 pt, 13 pt short, so its rest scrolls (the test allows this on 40 mm only). On 49 mm every state fits at the default size.
2. **The chip:** "Just now", or "now" (string 251) where it doesn't fit (`ViewThatFits`); VoiceOver still says "just now".
3. **A bracket unsigned by choice:** plain with the info mark, as built. For integration: correct the bracket row of 26.7's table ("By the reason", as the burst row).
4. **Start Burst when the phone has left Burst:** "No photo taken." (string 164), a new result `WatchResult.notInBurst`, only for the `.ready` case of `init?(refusingBurst:)`; the busy states keep "busy".
5. **A partly saved failed burst** reports the saved photos: as built.
6. **String 167 is dropped:** as built. For integration: mark 167 unused in the design's string list; confirm VoiceOver's reading of the disabled button at device check 29.
7. **String 194 as the last result** (the chip), not the status line: as built.
8. **The new unnumbered strings are approved:** "Last photo", "Last burst", "%lld photos saved · %@" (165 without the rate), and the plural forms of "%lld photos" and "Saving %lld photos…". For integration: number them for the Honesty review.

## The design lead's review: fixes

- **F1 (honesty):** a watch burst that doesn't begin no longer reports an earlier press's photos. The server answers "busy" when a held press has a burst prepared (Start Burst would be ignored), and clears `lastPressPhotos` before Start Burst, so a burst that doesn't begin reports none ("Not saved"). Test: `aBurstThatDoesNotBeginReportsNoEarlierPhotos`.
- **F2:** `WatchRemote` stops treating a burst as the watch's when an update arrives with no burst under way and nothing awaited (its result was lost). Test in `aLostLinkDuringTheWatchsBurstSaysTheBurstEnds`.
- **F3:** "Burst started" is announced only when the display goes from Burst ready or the burst's countdown to the running burst, not when the burst shows again after the link came back.
- **F5:** Debug builds report whether the column fits without scrolling and its measures (the `WatchScreen` value, "large, fits, content 84 in 124"; on watchOS the scroll container is already the height between the bars) and whether the chip's words are cut short (the chip's value, "whole" or "cut"). The state tests assert at the default size that the column fits and the chip is whole, on each watch; the link lost during a burst too.
- **F6:** `testEveryStateAtTheLargestTextSize` asserts the reported size in each launch.
- **F7:** `scroll(to:in:)` waits for the element before it counts scrolls.
- **F8:** `docs/TESTING.md` says what Debug builds report differently.
- **F9:** the rows at the largest sizes no longer replace the Buttons' accessibility elements.
- **F4, the first thing device check 30 measures:** `WCSession.isReachable` may turn false when the wrist drops or the watch app goes to the background, so the guard could end a watch-started burst 5 s after the wrist drops, though the person is near. Check 30 first measures whether lowering the wrist during a burst makes the watch unreachable on a device, and how soon; if it does, the grace period or the guard's trigger is decided from that.

## Results

All on watchOS 27.2 Simulators unless named, from this branch's `build-for-testing`, each test once (no retry), 2026-11-29 and 30, with up to five groups sharing the Mac.

| Watch | Tests | Result |
| --- | --- | --- |
| Apple Watch SE 3 (40 mm, 162 × 197 pt) | all 41 | 41 passed |
| Apple Watch Ultra 4 (49 mm, 205 × 251 pt) | all 41 | 40 passed; `testABusyPhoneTakesNothing` failed at launch: "Simulator device failed to launch com.photivra.nope.dev.watchkitapp … Application info provider (FBSApplicationLibrary) returned nil". The same launch error hit `testABurstEndedByTheLostLinkSaysWhyInTheSheet` in the run before. No test step of the app ran; both passed when run again alone (other slots busy, load average about 13). Recorded as a Simulator launch failure, not fixed in code; to watch in the final run |
| Apple Watch Series 9 (41 mm, made for this run on watchOS 27.2, deleted after) | all 41 before the last helper change; then the 8 the change touches | 41 passed, then 8 passed |
| Apple Watch SE 3 (40 mm), watchOS 26.5 | `testTheLargestTextSizeScrollsToEveryControl`, `testTheDelayListAtTheLargestTextSize` | 2 passed |

The first 40 mm run found, and this branch fixed: bottom bar items reported half a point past the window (the 1 pt tolerance), and a swipe flinging past the 135 pt last result row at the largest size (the crown). The first 49 mm run found the "at least one scroll" assertion failing on 49 mm, where Delay fits (now asserted on 40 mm only, as 26.8 says), and the Delay list not moved by the crown (the slow swipe fallback).

Not run: the watch tests on the 46 mm watch of CI, and the full suite on watchOS 26 (only the two named tests); both are in the final local run.

### After the review (2026-11-30), on the merged tree

- Unit tests (iPhone 18 Pro, iOS 27.2, slot 1), with the merge of `int-1.1.0` at `2ea2af3`: 1,830 pass (288, 56, 35, 1,299, 152); `check-coverage.sh`: 100% (NopeCore 9,751/9,751 lines, 5,190/5,190 regions).
- `build-for-testing` NopeApp and NopeWatch; `check-architecture`, `check-security`, `check-manual`, `check-localization`, `ui-test-shards.sh check` (481 tests): pass.
- Watch UI tests, all 41, once each:
  - 40 mm, watchOS 27.2: 41 passed (load average 7 to 15). After the last change (the text size's name in the Debug value, for `check-security.sh`): the three tests that read it passed again.
  - 49 mm, watchOS 27.2: 40 passed; `testABurstNotAllSignedSaysWhy` failed with "Application … is not running", and again when run alone. The Simulator's log shows the app was not crashed but ended by the system: `installcoordinationd` asked runningboard to terminate `com.photivra.nope.dev.watchkitapp` "for uninstallation" at 07:23:38, during the test (the paired iPhone Air Simulator was shut down). The cause of the uninstall wasn't found. The same test passed on 49 mm in the run before the review fixes, and on 40 mm in every run. **Open, for the final local run:** run it on 49 mm with the Mac otherwise idle.
  - Earlier in the day on 49 mm, under load (average 24 to 30), `testEveryStateShowsOneStatusAndNothingIsCut` failed in several runs at different states while the app sat on its launch screen; it passed in the full run at load 7 to 15. Recorded as load; to be watched in the final run.
- Not run after the review: 41 mm and watchOS 26 (they passed before the review fixes); the 46 mm watch of CI.
- `int-1.1.0` has moved on since (`57ef8cc`, group S, and `4a9c69e`, P's outcomes in `IntentContentTests`). That commit and this branch both add P's two outcomes to `IntentContentTests.swift`, in the same lines: take either at integration (this branch also adds the watch cases there).

