# Group O: the Last Photo viewer (#140, #143, #148, #196)

Branch `n110-O`, from `int-1.1.0` at `edbee091`. Plan: [1.1.0.md](../1.1.0.md). Design: [release-1.1.md](../../design/release-1.1.md), sections 17 (#143 and #196), 20 (#140) and 21 (#148), and the figure `release-1.1/viewer-close.svg`.

## What changed

### #196: a canceled or sideways swipe never leaves the viewer shifted or dimmed

Built on the released fix `fff3991`, already in `int-1.1.0`.

- **`NopeUI/PhotoViewer.swift`:**
  - `PhotoViewerFacts.dismissOffset(translation:isZoomed:layout:reduceMotion:)` is the viewer's offset as a pure function of the drag. It is zero unless the drag goes down, and always zero while zoomed, in the scrolling layout and with Reduce Motion.
  - `PhotoViewerFacts.closesOnRelease(translation:predictedEnd:pageHeight:isZoomed:)` is the release rule: past a third of the page by travel or by predicted end, never while zoomed.
  - The offset is `@GestureState` with `NopeMotion.panel` in its reset transaction, so the system clears it when the drag ends for any reason. A release that closes keeps the offset (`closingOffset`) while the viewer fades, so the photo doesn't jump back first.
  - The swipe is turned off while zoomed, in the scrolling layout, and from the moment a simulated cancel turns it off until the finger lifts.
- **`ViewerDragSimulation`** and `\.viewerDragSimulation` (public, NopeUI) are set from the Debug launch arguments `-NopeSimulatedZoomDuringDrag <points>` and `-NopeSimulatedDragCancel <points>` (`App/NopeApp/DebugTools/SimulatedViewerDrag.swift`).

### #143: Close goes exactly where Last Photo was

- **`NopeUI/CaptureFeedback.swift`:** `ThumbnailSlot` writes Last Photo's frame in the window to a `LastPhotoFrameHolder` (`CameraLayout.swift`) that `PhotoViewerCover` puts in the camera's environment. Only the viewer reads it, so a new frame redraws the viewer and not the camera.
- **`NopeUI/CameraLayout.swift`:** `viewerClosePlacement(lastPhoto:in:layout:isRightToLeft:)` returns a `ViewerClosePlacement`:
  - `.stacked(leadingInset:rowHeight:)`: Close at Last Photo's leading inset, in a row centered on Last Photo's middle;
  - `.column(width:closeTop:)`: Close at Last Photo's place in the column;
  - `nil` when the frames don't fit the rule (and in the scrolling layout), and the viewer keeps its own layout.
- **`PhotoViewer.swift`:** `PhotoViewerScreen` reads the frame and measures its own frame in the window, so the placement holds on iPad, sideways, right to left and in the Lock Screen camera.
  - Stacked: Photo Details, Share… and Open in Photos stay trailing. When they don't fit on one line they take two lines (Photo Details and Share…, then Open in Photos), which fit inside the smallest row, then one line each.
  - Column: the other actions sit above Close and scroll if the column is too short.
  - G's "Share isn't available" line (string 106) moved from under the controls to above the actions, with the new message, so Close never moves for a message.

### #148: say so when Photos does not open

- **`NopeCore/PhotosOpenStatus.swift`** (new): the status. The place that asked (the viewer or the camera) says "Photos couldn't be opened." until Photos opens from either place, the next photo, the viewer closing (the viewer's message) or opening (the camera's), or Dismiss on the camera's banner. Nothing leaves on a timer.
- **`App/NopeApp/NopeApp.swift`:** Open in Photos and Open Photos record the answer of `UIApplication.open`'s completion. In Debug, `-NopeSimulatedPhotosOpen fail,open` gives the answers in order, the last one repeating (`DebugTools/SimulatedPhotosOpen.swift`). The Lock Screen camera has no Open in Photos and gets no status.
- **`PhotoViewer.swift`:** a small view of its own (`PhotosOpenWatcher`) takes the message away on the next photo and announces each failure, so a change to the session's photos doesn't redraw the camera and the viewer.
- **`NopeUI/CaptureFeedback.swift`:** `PhotosNotOpenedMessage` (the viewer's line and the camera's banner, with the warning outline and symbol; Night Mode red) and `CameraPhotosNotOpenedBanner`. `\.photosOpenStatus` (public). Each failure is announced once.
- **`Honesty.xcstrings`:** "Photos couldn't be opened." with its translator comment.

### #140: Photo Details on iPad (owner's choice B, 2026-12-05)

- **`PhotoViewer.swift`:** in a regular-width window, while Photo Details is open as the system sheet, the viewer's facts and buttons are hidden (`hidden()`, as when a tap hides the controls); only the photo stays behind the sheet. iOS ignores accessibility hiding on the view under a sheet, so this is what keeps text VoiceOver can't reach from showing beside it.
- **The 1.0.0 audit exception is removed:** `isViewerTextBesideIPadDetails` in `NopeAppUITests.swift` and its entry in `docs/TESTING.md`. `testDetailsOnIPad` and `testDetailsSideways` audit the open sheet without it; new `testIPadDetailsHidesTheViewersFactsAndButtons` (upright and sideways: the photo stays, Close, Photo Details and the facts are gone, the audit passes, Close returns after Done).
- `ACCESSIBILITY.md`, "Last Photo viewer": a line for it.

### The sideways hang (`testDetailsSideways`, on `int-1.1.0` since #175/#176)

- **Cause:** the iPhone camera laid out sideways under the viewer. `SystemBarsModifier` remembered an inset of 62 points for the sideways window size from a measurement taken during the turn ("with the bar showing", so the larger is kept), then added 18 points (62 less the current 44) above the camera. With that padding it measured a different size (874 by 409, top 35), where it remembered 35 and added nothing, which measured 874 by 402 again: one layout pass that never ended. Logged in the app on the iPhone 17 Pro simulator, iOS 27.2; it hung on a build of `edbee091` too.
- **Fix, `NopeCore/SystemBarsRule.swift`:** `KeptTopInset.keptInset(borrowing:)` keeps no inset in a vertically compact window: iOS shows no status bar there, so there is nothing to keep. Unit test `compactHeightKeepsNothing`. `testDetailsSideways` passes.

### Night Mode's bars in the viewer (Z's hand-off, #176)

- `.systemBars(SystemBarsRule.bars(on: .viewer, …))` replaces the viewer's `persistentSystemOverlays` line. The viewer doesn't show the status bar in Night Mode; Night Mode's own time and battery show in red. `testViewerNightModeIsAllRed` now counts the top band too.

### Docs

- `docs/design/ACCESSIBILITY.md`, "Last Photo viewer": the canceled and sideways swipe in the input table; "Photos couldn't be opened." in the VoiceOver order; Close is where Last Photo is.

## For the integrator (lines in other groups' files)

- **CV, `Sources/NopeUI/CameraReadyView.swift`:** one line after the `FailureBanner` in `warningsAndBanner`: `CameraPhotosNotOpenedBanner()`. It is on this branch; keep it when CV's file is merged.
- **MW, `manual/en-US/last-photo.md`:** Close is where Last Photo was; "Photos couldn't be opened." and when it goes; a canceled swipe returns the viewer.
- **`docs/api/`:** the new public `PhotosOpenStatus`, `EnvironmentValues.photosOpenStatus`, `ViewerDragSimulation` and `EnvironmentValues.viewerDragSimulation`.
- **`llms.txt`:** the same.
- **`scripts/ui-test-shards.txt`:** the new UI tests (`PhotoViewerUITests`): `testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus`, `testViewerCloseIsWhereLastPhotoWas`, `testLockScreenViewerCloseIsWhereLastPhotoWas`, `testViewerSwipeInterruptedByAPinchStaysInPlace`, `testViewerCanceledSwipeReturnsTheViewerAndItsDimming`, `testViewerSidewaysDragStaysInPlace`, `testPhotosCouldNotBeOpenedInTheViewerAndOnTheCamera`, `testPhotosCouldNotBeOpenedInNightModeIsRed`.
- **`docs/TESTING.md`:** the three Debug launch arguments above.
- **`docs/design/screens/`:** the viewer figures, for the moved Close and the message line.
- **Design pass, `docs/design/release-1.1.md`:** amend section 20 (the system sheet is kept; on iPad the viewer's facts and buttons hide while Photo Details is open, in place of the card); section 21 (the camera's "Photos couldn't be opened." banner has Dismiss); section 7.7 (G's string 106 sits above the actions with the other messages, not under the controls, so Close never moves). All three are owner decisions of 2026-12-05.

## Open

1. Decided 2026-12-05: #140 option B (built); the banner's Dismiss and G's line above the actions are kept (design amendments above).
2. In the column the messages sit above the buttons, centered, and the buttons scroll when they don't fit (recommended: as built).
3. **For R: the viewer's audit in Night Mode with a battery reading** (iPhone only). Test `testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus` (`PhotoViewerUITests.swift`), launched with `noRAW`, signing on, Night Mode in the viewer and `-NopeSimulatedDeviceStatus battery45`; `try audit(night)` with the viewer open failed with "Potentially inaccessible text: no element". Without the battery argument (simulated clock only) the same audit passes, and so does the camera's with both. The viewer's tree shows the indicator as one element, "5:16 PM, battery 45 percent", with the time and "45%" as its children. The test doesn't audit for now (a comment says why); `testViewerNightModeIsAllRed` audits the viewer in Night Mode without a battery reading.
4. `testAuditBehindIPadSettingsLeavesTheCameraInPlace` (iPad) failed on this branch and on `edbee091`; with int-1.1.0 at `7a0d0c7f` merged (its #177 test fix) it passes.
5. Not testable here: the announcement (XCTest can't hear it); a drag that turns sideways mid-way (XCTest drags in one straight line; unit tests cover the rule); iPhone sideways against the camera's column (the camera turns with the device).

## Tests

On the final tree (int-1.1.0 at `7a0d0c7f` merged):

- Build for iOS 27.2 (`build-for-testing`, UI tests included): succeeded.
- Unit tests with coverage: 1616 tests in 135 suites and 167 tests in 24 suites passed (1 known issue, from before); `scripts/check-coverage.sh`: 100% of lines and regions.
- UI, 92 tests (the new ones; every test in PhotoViewer, PhotoDetails, SystemBars, ShareCopy, PrivacyCover, CameraSpacing and WhenSharing; every viewer test): iPhone 84 passed, 8 skipped (iPad-only), 0 failed; iPad 87 passed, 5 skipped (iPhone-only, and #145's open finding), 0 failed. `testDetailsSideways` passes on both.
- `scripts/ui-test-shards.sh check` (603 tests) and `scripts/test-ui-test-shards.sh` pass; group O's 9 new tests are in the shards with estimated times. Group Z's 12 SystemBars tests were already listed (with CV's merge).
- check-architecture, check-security, check-localization, check-manual: pass.

## Review (2026-12-05)

Reviewed with `int-1.1.0` at `70ea1f16` merged.

### Found and fixed

- **#143, the actions at the larger text sizes.** At extra extra extra large text on a 402-point-wide iPhone the three actions take one line each (the two-line form doesn't fit beside Close at Last Photo's inset). The row had Last Photo's fixed height, so the three lines ran out of it: Photo Details was drawn over the caption (its top at 719 pt, the photo's element ending at 735 pt) and Open in Photos reached into the bottom safe area. The row now grows upward when the actions need more height, and Close keeps its place. New `testViewerActionsAtTheLargestRowTextSizeLeaveCloseInPlace` (failed before the fix).
- **#196, a drag that turns sideways** returned the viewer in one step. It now returns with `NopeMotion.panel`, as the design says (17.1): `PhotoViewerFacts.turnsAwayFromDown(from:to:)` sets the animation of that one change of the gesture's state. Unit test `aDragThatTurnsAwayFromDownReturnsWithTheMotion`. The motion itself is a device check.
- **#148, the place of the message.** The place was read when the button was tapped. If the viewer closed before iOS answered, the viewer's message would have shown the next time the viewer opened. The place is now read when iOS answers.
- **#140, New Photo and Photo Not Saved beside Photo Details on iPad.** These two buttons aren't hidden by a tap, so they stayed beside the sheet when a photo arrived while Photo Details was open. They are hidden with the other buttons now, and return when it closes. New `testIPadDetailsHidesNewPhotoUntilItCloses`.
- **#140, VoiceOver focus after Done on iPad.** Photo Details in the viewer is hidden while the sheet is open, so the system has no button to return focus to. The viewer now moves focus to Photo Details when the sheet has closed in a regular-width window (`ACCESSIBILITY.md`, "What's in This Photo"). XCTest can't read VoiceOver focus: a device check (25).
- **Tests added to the existing ones:** Dismiss on the camera's banner and the second failure after it (`testPhotosCouldNotBeOpenedInTheViewerAndOnTheCamera`); the camera's banner in Night Mode (`testPhotosCouldNotBeOpenedInNightModeIsRed`, without the banner's rounded corners, where the viewfinder's picture shows).
- `llms.txt` lists this file (`scripts/check-repo.sh` failed without it). The two new UI tests are in the shards.

- **The viewer's audit in Night Mode with a battery reading ("Open", 3).** The viewer's screen was the modal element and Night Mode's time and battery sat outside it. The modal trait is now set outside the bars (`PhotoViewerCover`), a fix found in group R's review, and `testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus` audits again.

### Checked, no change

- `KeptTopInset.keptInset`: only a vertically compact window changes, which is never an iPad's. The SystemBars and camera spacing tests pass on both devices.
- "Photos couldn't be opened." is set only from the open call's answer, and nothing removes it on a timer.
- Open in Photos inside Photo Details: a failure there is announced at once, and its message shows in the viewer (or on the camera) after Done. See "Open", 6.

### Open, added

6. Open in Photos inside Photo Details: should "Photos couldn't be opened." also show inside the sheet? Today the sheet covers the message until Done (recommended: show the same line in the sheet, above its Open in Photos button, in a later change; the announcement is made today).

### Tests after the review

On the final tree (`int-1.1.0` at `7344d51c` merged):

- Build for iOS 27.2 (`build-for-testing`, UI tests included): succeeded.
- Unit tests with coverage: 1647 tests in 139 suites and 184 tests in 26 suites passed (1 known issue, from before); `scripts/check-coverage.sh`: 100% of lines and regions.
- UI, 94 tests (the 92 above and the two new ones): iPhone 85 passed, 9 skipped (iPad-only), 0 failed; iPad 88 passed, 6 skipped, 0 failed; no test needed its retry.
- `scripts/ui-test-shards.sh check` (618 tests), check-architecture, check-security, check-localization, check-repo and check-manual: pass.
