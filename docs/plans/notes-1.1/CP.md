# Group CP notes (1.1.0): capture speed (#179, #104)

Wave 3, plan 3.56, 5.4c and 5.10; design release-1.1.md, 37.2 to 37.4. Built in two parts: the
first, in files no wave 2 group touches, is on this branch now; the second, in the model's files,
waits for groups E, G and SE to be merged into `int-1.1.0` (this file, "What waits").

## Built in the first part

### Zero shutter lag and overlapping requests (part 1; decision 58; design 37.4)

- `CapturePolicy.swift`
  - `ProcessingSwitches.fastCapturePrioritization`, always `false`: Apple says it may "reduce
    capture quality" during rapid captures (`AVCapturePhotoOutput.h`); design 37.4, rule 4.
  - `ProcessingSwitches.bayerRAWSession`: `leastProcessing` with zero shutter lag and responsive
    capture asked for. `CapturePolicy.sessionConfiguration(for:)` uses it for a lens with Bayer
    RAW; the processed fallback keeps `leastProcessing` (rule 2). Every photo's own settings are
    unchanged (`.speed`, Bayer RAW only, no processed image).
  - `CapturePolicy.zeroShutterLag(requested:supported:refused:)` (rule 1) and
    `responsiveCapture(requested:zeroShutterLagOn:supported:)` ("Responsive capture is only
    supported when zero shutter lag is enabled").
  - `CapturePolicy.isSingleUnprocessedFrame(_:plan:bracketFrameCount:)` (rule 3) on a new
    `DeliveredPhotoReport`: RAW, a Bayer pixel format (not ProRAW), no processed image, no
    deferred proxy, no virtual-device fusion, no content-aware distortion correction, no fast
    capture prioritization, `expectedPhotoCount` 1 (or the bracket's frame count) and the right
    `sequenceCount`. Checked for every photo of a RAW plan, with zero shutter lag on or off.
  - `ZeroShutterLagRefusals`: a camera with a refused photo has zero shutter lag off until the app
    is closed.
  - `CapturePolicy.zeroShutterLagMayApply(...)`: the label of the timing signpost (not a guard).
    Off for brackets and manual exposure (the header); off when the flash fired, which comes from
    Apple's WWDC23 session "Create a more responsive camera experience", not the header, and is
    confirmed by device check 39.
- `SystemCaptureHardware.swift` (coverage-excluded, device-checked)
  - `applyZeroShutterLag`: fast capture off, responsive off, zero shutter lag by the rule, then
    responsive capture by the rule with its support read after zero shutter lag was set.
  - `PhotoCaptureDelegate` checks each photo with `isSingleUnprocessedFrame` before anything is
    written. A refused photo fails the capture (`CaptureError.captureFailed`, the existing
    fail-closed path) and `refuseZeroShutterLag(for:)` turns zero shutter lag and responsive
    capture off on the running session.
  - Overlap needs no new hardware call: `capture` already waits for `captureReadiness == .ready`
    (Apple: "Capturing only when the output is ready limits the number of requests inflight"),
    delegates are kept per request, and the backend actor accepts a second `capturePhoto` while
    one waits. The model starts overlapping requests in the second part.
- Prepared settings reused: a test shows each photo's settings ask for the same format, size and
  prioritization as the prepared ones, for every flash mode and with and without silence.

### Group D's hand-off 2: the exposure event

`PhotoCaptureDelegate.photoOutput(_:willCapturePhotoFor:)` sends `CaptureEvent.exposureStarted`
for each photo of the single photo and the bracket (not the comparison photo), so the model's
exposure marking now works on a device (device check 4). The overlap of the second part uses the
same event.

### Measuring (device checks 28 and 39)

Signposts in Points of Interest, every build: "Capture readiness", "Capture" (ends "zero shutter
lag on" or "off"), "Exposure started", "Photo delivered", "File with metadata", "Reference RAW
data", "RAW clipping". No values (`scripts/check-security.sh` passes). `docs/TESTING.md`,
"Capture timing", has the table and the method of both checks.

### The viewfinder rate (part 6), rule and hardware, not wired

- New `NopeCore/PreviewRate.swift`: `PreviewRate` (`full`, `reduced`), `PreviewRateRule`
  (reduced after 10 s untouched, 3 s at serious heat or in Low Power Mode; always full during a
  series, a countdown or with a control in use; `timeUntilReduced` for a single wait), and
  `PreviewRateBackend`.
- New `NopeCapture/PreviewFrameRate.swift`: the frame duration (half the format's default rate,
  inside `videoSupportedFrameRateRanges`, never past `activeVideoMaxFrameDuration`, which bounds
  auto exposure and is never changed), the "nothing moves" condition (full while the camera
  reports `isAdjustingExposure` or `isAdjustingFocus`), `PreviewRateHardware`, and
  `AVFoundationCaptureBackend: PreviewRateBackend`.
- `SystemCaptureHardware`: applies it, observes adjusting while reduced, and goes back to the
  full rate before every capture (single, bracket, comparison) and at every configure and
  teardown, so the lower rate never applies to a photo. Assumption, checked by device check 28:
  a photo taken right after the lower rate has the same exposure as one at the full rate.
- 10 s, 3 s and the factor 2 are provisional tool settings; device check 28 may change them.

### The idle pause, rule only (design 37.2, 37.3; decision 73)

New `NopeCore/IdlePause.swift`: 3 minutes; blockers (countdown, series, saving, watch in use,
Compare, Light Meter, assistive technology), which restart the idle time; `update(at:blockers:)`
gives pause or resume (an assistive technology turned on while paused resumes);
`resume(at:by:)` says whether the camera starts and whether the input is used up (a touch is; a
watch, Siri or Shortcuts request isn't, and is carried out). See the open question on Voice
Control below.

### Tests

`Tests/NopeCaptureTests/CaptureSpeedTests.swift` (rules 1 to 3, refusals, prepared settings, the
frame duration, the backend forwarding), `Tests/NopeCoreTests/IdlePauseTests.swift` (the pause and
the preview rate rule); `CapturePolicyTests` updated for `bayerRAWSession` and the new switch.

## What waits for E, G and SE

Each item names the file, the change and its tests. "Merged" means in `int-1.1.0`.

1. **SE merged: `CameraModel+Drive.swift`, the burst loop (part 1, overlap).** After SE's removal
   of the limited start, at Fast only: start frame n + 1 as soon as frame n's
   `CaptureEvent.exposureStarted` arrives (or its photo returns, whichever is first), with at most
   two requests in flight; the hardware's readiness wait decides when each one actually starts.
   Each frame keeps its own request, result and order; a stop (release, an error, storage) starts
   no new request and lets the ones in flight finish and save. Slow keeps its start-to-start
   schedule and doesn't overlap. A new `NopeCore/CaptureQueue.swift` holds the bookkeeping (in
   flight, order, stop) as a value; new `CaptureQueueTests`; `BurstTests` for the order and the
   summary's measured rate.
2. **Every mode (part 5), `CameraModel+Drive.swift` and `CameraModel.swift`.** Single: unchanged
   but for zero shutter lag. Timer and Interval: the preview rate goes to full when a countdown
   starts (`PreviewRateRule` already says full during a countdown). Bracket: the native bracket
   call, unchanged. Astro: no overlapping captures; only saving and signing overlap (item 4).
3. **E merged: `SaveQueue.swift` (part 2, the deeper buffer).** Extend E's queue, not a second
   one: its depth is the smaller of a memory bound (each RAW frame's byte size against a share of
   `ProcessInfo.physicalMemory`) and the storage check E already makes; when it is full the burst
   waits for a slot and never drops a frame. A `SaveBufferPolicy` value with its tests in
   `CaptureQueueTests`.
4. **G merged: `PhotoSaver.swift` (part 3, signing off the critical path).** Sign each frame in its
   own save task while the next frame is taken; the frame is reported saved and signed only when
   its signature is written; a failed signature is that frame's result; the burst is finished
   only when every frame's save has ended. The burst card's "saving" count covers it (design
   37.3: no "signing" state). Tests: no frame reported signed before its signature is written; a
   failed signature is only that frame's.
5. **G merged: `PhotoSaver.swift` (part 4, #104).** No screen-size preview while the app is not in
   the foreground (the model passes the scene's state; the preview is skipped and the viewer's
   existing thumbnail fallback shows). What "on demand" means for a burst's previews is an open
   question below.
6. **Save and sign signposts.** `NopeCore` can't import `os`, so a `CaptureTimingMarks` protocol
   in `NopeCore` (begin and end of "Save", "Sign", "Read back") with an `OSSignposter`
   implementation in the App target, as `SignpostedPreviewer` does. `docs/TESTING.md`, "Capture
   timing", gains the three rows.
7. **`CameraModel.swift`: the idle pause.** The model owns an `IdlePause`, notes activity (a touch
   reported by the camera screen, a photo, a hardware press, a watch request), computes the
   blockers from the drive state, pending saves, the watch, Compare, the Light Meter page and the
   assistive technologies (passed in by the App target from `UIAccessibility`), waits for
   `deadline` with its clock, stops the session with a new session status case, and resumes as
   `resume(at:by:)` says. A touch that resumes is used up. `SessionStatus.swift` gains the case
   (plan 5.9: the pause is one more case of `SessionStatusView`, so `CameraPausedView.swift` is
   probably not needed); `CameraScreen.swift` gets CP's one line; strings 190, 245 and 291 in the
   catalogs; the manual topic `camera-paused`; `IdlePauseTests` gains the model's cases;
   new `CameraPausedUITests.swift` with audits at the largest text size, in Night Mode and right
   to left. `SimulatedCaptureBackend` (D's file) needs nothing for the pause.
8. **`CameraModel.swift` and `LiveViewModel.swift`: the preview rate and the live aids (part 6).**
   The model computes `PreviewRateRule.rate` from its activity, series and control state, heat and
   Low Power Mode, and calls `PreviewRateBackend.setPreviewRate` when it changes, waiting once with
   `timeUntilReduced`. `LiveViewModel` asks for no frame analysis while the aids are covered (a
   sheet, Compare) or the app is inactive. `SimulatedCaptureBackend` conforms to
   `PreviewRateBackend` and records the rates for the tests (D's file, one small addition).
9. **The fixture test (3.56).** With `SimulatedCaptureBackend`: the RAW bytes and the metadata of
   a frame are identical with overlap, the deeper buffer, background signing and the preview rate
   on and off.
10. **Documents in the same pull request.** `docs/PRIVACY.md`, "Processing" (zero shutter lag and
    responsive capture are now on for Bayer RAW sessions where offered, with the single-frame
    check); `docs/ARCHITECTURE.md` (the `CapturePolicy` line); `docs/research/capture-and-file-settings.md`
    (the row for zero shutter lag and responsive capture, and the list of where zero shutter lag
    doesn't apply, which design 37.4 asks for); `docs/design/BURST.md` and a new `docs/POWER.md`
    (the method, the numbers come from device check 28); the Honesty string 290 for zero shutter
    lag (built only if rule 1 can be true on a supported iPhone: device check 39 says).

## For the integrator

- **The live readout:** where the output turns zero shutter lag and responsive capture on, the
  "Processing Off" line no longer lists them, because it lists what the output reports
  (`SystemLiveView.processingOn`). That follows from decision 58; no wording was changed.
- **Memory:** zero shutter lag and responsive capture use "additional memory" (Apple). Device check
  28 records the memory peak of a RAW burst with them on.

## Review of the first part (2026-12-05)

Fixed on this branch:

- **Compare's second photo.** It is a `.quality` photo the phone processes, taken on the same
  photo output, so with the session's zero shutter lag on it would have applied to a processed,
  possibly multi-frame photo (design 37.4: off wherever iOS would merge or process frames).
  `SystemCaptureHardware.setPhotoPipeline` turns zero shutter lag and responsive capture off with
  the prioritization change and puts the session's switches back after the photo, by the same
  rule as at configure. `CaptureSpeedTests.theComparisonPhotoNeverAsksForZeroShutterLag`.
- **The viewfinder rate's default.** The lower rate was measured from the fastest rate the format
  supports; where a format's default is slower than that, "half" could have been the default or
  faster. It now reads the camera's own default (`activeVideoMinFrameDuration` at the full rate).
- **The teardown** stops observing the removed camera's adjusting.
- **Voice Control** (the owner's answer of 2026-12-05): `IdlePause`'s comments and tests say that
  only VoiceOver and Switch Control block the pause. The rule's code needed no change.
- **Documents now, not with the second part,** because the behavior changes with this part:
  `docs/PRIVACY.md` ("Processing"), `docs/ARCHITECTURE.md`,
  `docs/research/capture-and-file-settings.md` and `CHANGELOG.md` say that zero shutter lag and
  responsive capture are on for a Bayer RAW session, and what is not checked on a device yet.
  Item 10 above keeps `BURST.md`, `POWER.md` and string 290.

- **A UI test outside the group's files.** `testComparisonShotShowsBothPicturesAndTheirDetails`
  failed on the iPhone Simulator, twice, once alone: after the audit the list was below Show
  Value, and the helper only dragged one way. `ComparisonUITests.swift` now drags back as well.
  Nothing of this group's runs in the Simulator's Compare view; the change is for the integrator
  to keep.

For the second part:

- **String 290 before release.** Zero shutter lag is on in this part without its Honesty entry.
  The second part adds strings 290 and 291 (plan 6, "Accepted when").
- **The lower viewfinder rate and zero shutter lag together.** With zero shutter lag the photo can
  be a frame from before the press, exposed while the lower rate was applied, and a longer frame
  duration lets auto exposure choose a longer shutter. Going back to the full rate at the request
  doesn't change that frame. Before item 8 wires `setPreviewRate`, device check 28 compares the
  shutter and ISO of a photo taken at the lower rate with one at the full rate, with zero shutter
  lag on; if they differ, the lower rate isn't used on a session with zero shutter lag on.
- **The idle time after a block** counts from the last `update(at:blockers:)` made while blocked,
  so the model calls `update` when a blocker ends, not only at `deadline`.
- **Voice Control's "Resume"** and a keyboard activation of the message's button are
  `ResumeCause.touch`: they resume and are used up.
- **`AVCapturePhoto.pixelBuffer`.** A RAW photo without one is refused (not Bayer). Device check 39
  confirms that every Bayer RAW photo has one; otherwise no RAW photo would be accepted.

## Open questions for the owner

Both were answered by the owner on 2026-12-05: 1 (a) and 2 (a) (plan, decision 73 as changed, and
3.56, part 4).

1. **Voice Control can't be detected.** iOS lets an app ask whether VoiceOver
   (`UIAccessibility.isVoiceOverRunning`) and Switch Control (`isSwitchControlRunning`) are
   running, but has no public way to ask about Voice Control (UIKit's `UIAccessibility.h` in the
   iOS 27.2 SDK has the first two only). Decision 73 asks that the camera never pause while Voice
   Control runs. (a) **Recommended:** the pause skips VoiceOver and Switch Control as decided;
   with Voice Control the camera can pause, and the message's Voice Control name "Resume"
   (string 245) resumes it by voice; the manual's topic says so. (b) Build no idle pause at all.
   (c) Pause only with no assistive technology the app can detect and only after a longer period.
2. **What "on demand" means for a burst's previews (#104).** The app has add-only access to Photos
   and can't read a saved photo back, and "Photos never linger" and "Release RAW buffers as soon
   as each photo is saved" (AGENTS.md) rule out keeping the files to make previews later.
   (a) **Recommended:** keep a preview for every frame, but make a burst frame's preview at the
   screen's size instead of up to 3072 pixels, and the last frame's at full size; nothing else
   changes in the viewer. (b) No preview for burst frames but the last; the others show the
   existing "only the thumbnail is left" fallback. (c) Keep the frames in memory until the burst
   ends and make the previews then (against the two AGENTS.md rules above).

## Built in the second part (branch `n110-CP2`)

From `int-1.1.0` at 70ea1f16. Items 1 to 5 and 7 to 10 of "What waits" are built; item 6 is not
(below).

- **Overlap (item 1).** `NopeCore/CaptureQueue.swift`: `CaptureQueue` (at most two in flight; Fast
  only, not Slow, astro or a run of one), `CaptureAttempt`, and the model's wait for
  `CaptureEvent.exposureStarted` or the request's return. `CameraModel+Drive.swift`,
  `takeFrames`: the next request starts after that wait unless the run is to stop; a frame that
  returned an error first starts nothing; a held burst overlaps only after its first photo, so a
  tap still takes one photo (`DriveModel.isHeldBurst`, `stopsAfterFrameInFlight`). A stop lets the
  request in flight finish and save.
- **The buffer (item 3).** `SaveQueue.swift`: `SaveBufferPolicy` (1/16 of
  `ProcessInfo.physicalMemory`, one frame after low memory). Storage counts every frame not yet
  saved (`stopReason(notYetSaved:)`). Saves that have ended are recorded at once (`SaveEnded`), so
  the saved count moves and a failed save stops the run; every frame taken is still saved.
- **Signing (item 4).** `FrameRun.save`: each frame's own `saveReturningFiles` (development,
  read-back, signature), chained after the one before, so saves run one at a time in order. No
  change to `PhotoSaver.swift` was needed.
- **Previews (item 5, part 4 first half).** A single photo and each burst frame saved while the app
  is in the background get no preview (`makesPreview`); the viewer says "Preview Not Kept", as for a
  released one (`keepInSession(previewWasSkipped:)`).
- **The idle pause (item 7).** `SessionStatus.pausedWhileIdle`; `CameraModel+IdlePause.swift`
  (`runIdleRules(pauseAfter:)`, one loop with one clock wait plus observation, no polling; the
  blockers; a block, or the camera not running, restarts the idle time when it ends, as the
  reviewer asked); intents `resumeCamera`, `setAssistiveTechnologyRunning`,
  `setLightMeterOpen`; `NopeUI/CameraPausedView.swift` (the touch layer, VoiceOver and Switch
  Control from the environment, the rules' task); `SessionStatusView` (the message as a button:
  strings 190 and 245, hint); Honesty strings 290 and 291; manual topic `camera-paused` behind its
  gate. Watch and Siri requests resume first (`WatchCommandServer`, `cameraProblem`).
- **Preview rate and live aids (item 8).** The model asks a `PreviewRateBackend` for the rule's
  rate. `PreviewFrameRate.applied` keeps the full rate while zero shutter lag is on: the
  reviewer's question about a pre-press frame at the lower rate can't be answered in the
  Simulator, so it is device check 28 (`docs/TESTING.md`). `LiveViewModel.setResting` stops the
  analysis in the background, in Compare and while paused. `SimulatedCaptureBackend` needed no
  change: the model tests use their own fake.
- **Burst preview sizes (part 4, second half; integrator's follow-up).** "Screen-size" is the
  device screen's long side in pixels (`UIScreen.nativeBounds`), a technical definition of the
  owner's decision of 2026-12-05. `NopeCore/BurstPreviewSize.swift`: each frame's size (that long
  side, at most 3072; 3072 when unknown), the last frame's (3072), and a preview's decoded bytes,
  which `bufferBytes(of:previewLongestSide:)` counts in the 1/16-of-memory cap.
  `PhotoPreviewing.preview(of:maximumPixelSize:)` (the old `preview(of:)` is an extension at
  3072); `PhotoSaver.saveReturningFiles(previewPixelSize:)` and `preview(of:maximumPixelSize:)`;
  `FrameRun` keeps the newest frame's files while its previews are smaller, and after the burst
  `giveLastFrameAFullSizePreview` makes the last frame's 3072 preview off the main actor
  (`SessionPhotos.replacePreview(of:with:)`). The app sets `CameraModel.screenPixelSize` from
  `App/NopeApp/Camera/ScreenPixelSize.swift`. Astro series keep 3072 previews.
- **Fixture test (item 9).** `CaptureQueueTests.everyFrameKeepsItsRAWBytesAndTags`.
- **Documents (item 10).** `docs/design/BURST.md`, section 9; new `docs/POWER.md` (in `llms.txt`);
  `docs/TESTING.md`, "Capture timing"; `CHANGELOG.md`.
- **Tests.** New `CaptureQueueTests`, `IdleRulesTests`, `CameraPausedUITests` (5 tests, added to
  `scripts/ui-test-shards.txt` with estimated times). `DriveTests.aFrameThatCantBeSavedEndsTheBurst`
  now expects every frame taken before the failure was noticed to be saved (the count depends on
  the save's timing with the buffer). `BurstUITests`: the summary waits match the final card, not
  the "Saving: 8 of 17 photos saved" progress before it, and the end-at-50 card gets 60 s, since
  the last saves now end after the last photo.
- **The rules' wait.** `IdleRuleWaiter` watches from before the rules run and keeps a wake that
  comes while they run, so a change during a pass (for example a block ending while the rules
  wait on the backend) isn't missed until the next timed wake.

### Review of the second part (2026-12-05)

Fixed on this branch:

- **A resume while the camera still stops.** The idle pause set its status, then turned the light
  off and stopped the session. A touch, a watch or a Siri request in between started the camera,
  and the pause's stop then arrived after that start: the camera was stopped while the status
  said it ran. The stop is now kept in `CameraModel.idlePauseStop`, and `startSession()` waits
  for it (`IdleRulesTests.aResumeWhileTheCameraStillStopsStartsItAfterTheStop`).
- **Previews of frames that waited in the buffer.** Whether a burst frame's save makes a preview
  was decided when the photo returned. With the deeper buffer, frames taken in the foreground and
  saved after the app left it still got previews. It is now decided when the save starts, as for a
  single photo (`CaptureQueueTests.aFrameWhoseSaveStartsInTheBackgroundGetsNoPreview`).
- **The Lock Screen camera's buffer.** The buffer's bound is a share of the device's memory, but
  the Lock Screen camera is an extension, whose memory limit is not the app's and is not
  measured; a frame waiting in memory is lost if the system ends the extension. It keeps one
  frame waiting there, as in 1.0.0 (`CameraModel.keepsOneBurstFrameWaiting`, set in
  `App/NopeCaptureExtension/NopeCaptureExtension.swift`; device check 28 measures it).
- **UI tests the plan lists.** `CameraPausedUITests` gains
  `testNoPauseDuringABurstOrItsSaves` and `testNoPauseWhileCompareIsOpen` (two lines in
  `scripts/ui-test-shards.txt`, estimated times).

Not changed, for the record:

- The Voice Control name "Resume" (string 245) is set with `accessibilityInputLabels`, which a
  UI test can't read. It is checked by hand in device check 28 (`docs/TESTING.md`, "The idle
  pause").
- While the camera is paused under a sheet (Settings stays open for 3 minutes), the sheet's
  controls work as before and the camera resumes with the next touch on the camera screen.

### Not built

- **Item 6, the Save, Sign and Read-back signposts.** Accepted as an integrator hand-off, for after
  O and SE merge. They need an `OSSignposter` in the App target passed in through `NopeApp.swift`,
  which groups O and SE are changing now. For the integrator or a later part: a
  `CaptureTimingMarks` protocol in `NopeCore`, the App's implementation, three rows in
  `docs/TESTING.md`, "Capture timing".

### For the integrator

Lines in files outside the group's list:

- `CameraModel+Astro.swift` (SE): `.pausedWhileIdle` added to `seriesShouldPause`'s exhaustive
  switch (the pause can't happen during a series, which blocks it). `LensPinch.swift`: the same
  case. Both are applied on this branch, merged with SE's versions from `int-1.1.0` at 7344d51c.
- `LightMeterSheet.swift` (LM): `onAppear`/`onDisappear` send `setLightMeterOpen`.
- `HonestyScreen.swift`: entries 290 (after "Before an App Gets the RAW") and 291 (after "Keep
  Screen On").
- `CameraScreen.swift`: one line, `.cameraIdlePause(model)`.
- `NopeApp.swift` (O, SE): one `.task` that sets `model.screenPixelSize`.
- `App/NopeApp/DebugTools/PreviewCost.swift`, `SimulatedSaving.swift`: the previewers take
  `maximumPixelSize`. `Sources/NopeDevelop/ImageIOPreviewer.swift`: the same, capped at its own
  size.
- `WatchCommandServer.swift`, `CameraModel+Shortcuts.swift`: resume before a request.
- `App/NopeApp/DebugTools/SimulatedShortcut.swift`: `-NopeSimulatedShortcutAfter <seconds>`
  delays the simulated request (Debug only).
- `scripts/ui-test-shards.txt` (SE also edits it): five lines; replace the estimates with CI's
  times.
- UI tests that watched a burst run under `slowSaving` now use the `burst` scenario (photos
  taken at 0.4 s each), since frames no longer wait for each save:
  `DriveCardsUITests.testBurstCardShowsCountAndStops`,
  `NopeAppUITests.testBurstRunsUntilStoppedAndSavesEachFrame`,
  `LevelHapticUITests.testLevelBecomesLevelUnderASheetAndDuringABurst` and
  `LensPinchUITests.testPinchDoesNothingDuringACountdownBurstOrIntervalSeries`; the
  `slowSaving` comment in `SimulatedCameraLaunch.swift` says so.
- `CameraModel+Share.swift`: one DocC link follows `saveReturningFiles`'s new
  `previewPixelSize:` parameter.
- `manual/gates.json`: `camera-paused` stays pending; flip it to shipped at the release step, as for
  `light-meter`.
