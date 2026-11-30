# Group I notes: the privacy cover (#136)

Branch `n110-I`, from `int-1.1.0` (8e402377). Plan sections 3.13, 4.5 (R10: "as designed", the
cover whenever the scene is not active), 5.1, 5.3, 5.9 and 6 (#136); design
`docs/design/release-1.1.md`, section 10 and figure `release-1.1/settings-copy-and-cover.svg`,
panel B (both on `plan-1.1.0`); the theme tokens of `docs/plans/notes-1.1/T1.md`.

## What is built

- **`Sources/NopeCore/PrivacyCoverRule.swift`** (new): when the cover shows, as one pure function,
  `PrivacyCoverRule.showsCover(on:phase:)`. Screens: `camera`, `viewer`, `photoDetails`,
  `comparison`, `share` (#132, group G), `lightMeter` (#184, group LM) and `settings`. Every
  screen but `settings` is covered while the scene is `inactive` or `background`; nothing is
  covered while it is `active`. `share` and `lightMeter` are in the rule now so that G and LM
  call `.privacyCover(.share, …)` and `.privacyCover(.lightMeter, …)` without editing this file.
- **`Sources/NopeUI/PrivacyCover.swift`** (new):
  - `PrivacyCover`: `NopeColor.privacyCover` (black) with the launch mark (`StartMark`, the
    launch screen's paths) at `NopeSize.startMark`, centered in what it covers (the window, for
    the camera, the viewer and Compare). No text. Fixed tokens only, so no theme changes it
    (design 10.2). Night Mode through `nightModeStyle`: black stays black, the mark is the night
    red. Hidden from assistive technologies (decision 46), takes touches, not inverted by Smart
    Invert.
  - `PrivacyCoverModifier` / `.privacyCover(_:isNightMode:)`: reads `scenePhase`, maps it to the
    rule (a phase a later SDK adds counts as not active: fails closed), and draws the cover with
    animations disabled, so it appears and goes at once (10.2, 10.3 Reduce Motion).
  - `EnvironmentValues.simulatesInactiveScene`: set only by the Debug hook below.
- **Where it is drawn:**
  - `CameraScreen.swift`: last in the body's chain, so it is above everything the camera draws
    (`CameraReadyView`, `CaptureFeedback`, D's early preview, the Last Photo spot, the series
    screen's dimming). The camera behind Settings and the camera's other sheets is covered by it
    (10.2); Settings itself is not. The Lock Screen camera shows `CameraScreen`, so it gets the
    same cover.
  - `PhotoViewer.swift`: the viewer's overlay replaced (its `scenePhase` property, used only there,
    removed).
  - `PhotoDetailsSheet.swift`: `PhotoDetailsCover` removed and replaced. The sheet still forgets
    revealed values in the background.
  - `ComparisonScreen.swift`: `ComparisonHiddenView` and its words removed and replaced.
  - Capture is not touched: the cover is only drawn.
- **Debug hook (UI tests only):** new `App/NopeApp/DebugTools/SimulatedSceneInactive.swift`.
  With `-NopeSimulatedSceneInactive`, a test posts `com.photivra.nope.debug.simulatedSceneInactive`
  or `…simulatedSceneActive` with `notify_post` (the pattern of `SimulatedHardwareButton`), and
  the app sets `simulatesInactiveScene`. It simulates the condition only; it switches no feature.
  It is wired with one line in `App/NopeApp/NopeApp.swift`'s Debug block, next to
  `SimulatedAppStore.Override()` (see hand-offs).

## Tests

- Unit, new `Tests/NopeCoreTests/PrivacyCoverTests.swift`: the rule for every screen and every
  scene phase.
- UI, new `App/NopeAppUITests/PrivacyCoverUITests.swift` (in `scripts/ui-test-shards.txt`):
  - `testPrivacyCoverHidesTheCameraAndTheLastPhoto`: with a photo in the Last Photo spot and the
    yellow simulated picture, the screenshot of the covered camera is black everywhere but the
    mark, with no pixel of the picture; a tap through the cover on the shutter takes no photo and
    one on Last Photo opens no viewer; when the scene is active again the picture is back and the
    shutter and Last Photo are hittable at the frames they had.
  - `testPrivacyCoverInNightModeIsOnlyBlackAndRed`: the same, with no pixel that isn't black or
    red.
  - `testPrivacyCoverHidesTheCameraBehindSettings`: no pixel of the picture around the Settings
    sheet or popover; Settings itself stays uncovered.
  - `testPrivacyCoverHidesTheViewer`, `testPrivacyCoverHidesPhotoDetails`: in normal and Night
    Mode; Close or Done takes no tap through the cover.
  - `testPrivacyCoverHidesTheComparison`.
  - `testPrivacyCoverHidesTheLockScreenCamera` (`-NopeSimulatedLockScreenCamera`).
- Not testable on the Simulator, left to device check 17 and the release's manual pass: the
  system's snapshot itself; VoiceOver focus after the cover goes (the tests check that the
  elements keep their place and frames, which is what keeps the focus); Control Center and system
  alerts over the camera; Split View and Stage Manager.

## Test results (local, iOS 27.2 Simulator, Xcode 27.2; each test run once)

- `build-for-testing`, scheme `NopeApp`: passed on iPhone 18 Pro and on iPad Air 11-inch (M4).
- Unit tests, scheme `NopeKit-Package`, iPhone 18 Pro, with coverage and the atomic counters:
  1,628 tests pass (253, 56, 35, 1,155 and 129), the four new `PrivacyCoverTests` included.
  `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,049/9,049 lines,
  4,815/4,815 regions).
- New UI tests (`scripts/run-ui-test-shard.sh --only`): 7 of 7 pass on iPhone 18 Pro and 7 of 7
  on iPad Air 11-inch (M4). Shard times in `scripts/ui-test-shards.txt` are twice the local times,
  marked "e".
- Existing UI tests of the screens touched (every test in `PhotoViewerUITests.swift`,
  `PhotoDetailsUITests.swift` and `ComparisonUITests.swift`, 36 per device):
  - iPad: 34 pass, 2 skipped by design (iPhone-only: `testViewerEscapeAndHardwareShutterClose`,
    `testViewerSideways`).
  - iPhone: 33 pass, 2 skipped by design (iPad-only: `testDetailsOnIPad`, `testViewerOnIPad`),
    1 fails: `testDetailsGroupsInOrder`, `PhotoDetailsUITests.swift:179` (`pairing.exists`: after
    `scrollDetailsBack` the "In Photos" row sits under the navigation bar and the scroll stops).
    **Not caused by this group:** the same test fails at the same line on the base build (T1's
    build of `int-1.1.0`'s code, without these changes), run once as a control. It passed in the
    1.0.0 proof runs. See hand-offs.
- `scripts/check-architecture.sh` (with the color lint), `scripts/check-security.sh`,
  `scripts/check-manual.sh`: pass. `scripts/check-repo.sh`: fails only on `llms.txt` not listing
  the `docs/plans/notes-1.1/` files, this one included.
- `scripts/ui-test-shards.sh check`: passes (445 tests).

## Review round (Fable: merge; owner decisions on the review)

- **Decision (a), the cover only on photo screens:** the rule gained `Screen.cameraAccess` and
  `PrivacyCoverRule.screen(for: CameraState)`: the camera screen is `camera` while the camera
  starts or is ready (the states drawn in `ScreenAppearance.camera`) and `cameraAccess` on first
  run, camera access declined and no camera, which are never covered. `CameraScreen` passes
  `screen(for: model.state)`. Unit tests: each camera state in `PrivacyCoverTests`, and
  `PrivacyCoverModifierTests` (new, `Tests/NopeUITests`) checks the rule agrees with
  `ScreenAppearance.of` for every state. New UI test `testPrivacyCoverLeavesFirstRunUncovered`:
  first run's Continue still takes a tap with the scene simulated inactive, and the ready camera
  after it is covered.
- **Decisions (b), (c), (d):** as built: the Photo Details mark centered in the sheet, the cover
  black under Smart Invert, the Debug line in `NopeApp.swift`.
- **Review fixes:**
  - The camera test now proves no photo is taken through the cover: after the scene is active
    again it opens the viewer, whose photo reads "Photo" (one photo; two would read "Photo 2 of
    2"), and stays so for 3 seconds.
  - `PrivacyCoverModifierTests.eachScenePhaseMapsToTheRulesPhase` covers `phase(of:)`.
  - Night Mode variants for Compare and the Lock Screen camera.
  - `makeSceneInactive` and `makeSceneActive` take no app parameter and wait (up to 10 s, every
    0.3 s) until the screen shows the cover or is back, read from screenshots or hittability,
    instead of a fixed 3 s.
  - A comment on `.transaction(value: phase)`: why animations are off.
  - `testPrivacyCoverHidesTheCameraBehindSettings` says its real check is on iPad.
- **`testDetailsGroupsInOrder` on iPhone (failed on `int-1.1.0` too), fixed in
  `PhotoDetailsUITests.swift`:**
  - Logged run first. The list's position read differently after every drag, so the stop on "the
    same position twice" was not what ended it. The pairing row was in view during a held drag,
    and gone by the assertion: the list kept moving after the drag was released.
  - `scrollDetailsBack` now waits until the screen is still before it checks the element, and
    stops when a drag no longer changes the screen (the stop rule of `scrollSheet`), not on the
    list's first row, since Photo Details' rows have no identifiers.
  - With that, the next assertion failed: "12-bit · lossless" is the Files group's first row,
    above the pairing row, and was above the view once the pairing row was reached. The test now
    scrolls back to that first row, then checks the HEIF row and the pairing row under it.

### Review round results (slot 2: `n110 slot2 iPhone` and `n110 slot2 iPad`, iOS 27.2)

- `build-for-testing` NopeApp: passed on both devices.
- Unit tests with coverage and the atomic counters: 1,632 pass (255, 56, 35, 1,157 and 129).
  `check-coverage.sh`: 100% of lines and regions (NopeCore 9,055/9,055 lines, 4,820/4,820
  regions).
- UI, once per device: `PrivacyCoverUITests` (8), `PhotoDetailsUITests` (14),
  `testFirstStartAtTheLargestTextSizeAndRightToLeft`, `testFirstStartIndicatorEndsAndStaysGone`,
  `testFirstRunEndsTheFirstStart`, `testAstroFramesPauseWhenLeavingAndContinueOnReturn`,
  `testFocusBracketPausesAndContinues` (27 per device).
  - iPhone: 24 pass, 1 skipped by design (`testDetailsOnIPad`), 2 failed:
    `testPrivacyCoverHidesTheCameraAndTheLastPhoto` (the test expected "Photo 1 of 1"; one photo
    reads "Photo") and `testDetailsGroupsInOrder` (the row above, as described).
  - iPad: 26 pass, 1 failed: `testPrivacyCoverHidesTheCameraAndTheLastPhoto` (the same label).
  - After the two test fixes, both tests were run once more on each device: 2 of 2 pass on iPhone
    and 2 of 2 on iPad. These were fixes, not reruns of an unchanged test.
- `check-architecture.sh`, `check-security.sh`, `check-manual.sh`: pass. `check-repo.sh`: only the
  notes files missing from `llms.txt`. `ui-test-shards.sh check`: passes (446 tests).

## Strings

- **Added:** none (the plan and the design: no copy).
- **Removed:** "Comparison hidden while nope. is in the background" (`Localizable.xcstrings`,
  the old compare cover's words). The catalog is not edited here (5.1); at integration it is
  stale and should be removed.

## Hand-offs

- **`App/NopeApp/NopeApp.swift` (group J's file in wave 1):** one Debug-only line,
  `.modifier(SimulatedSceneInactive.Override())`, added after `.modifier(SimulatedAppStore.Override())`
  in `cameraScreen`'s `#if DEBUG` block. J's change is the sweep call at launch; the two should
  merge without conflict. Needed by the UI tests; nothing else in the file changed.
- **G (#132, wave 2):** the share step and summary are not built yet. Add
  `.privacyCover(.share, isNightMode: …)` to their screen and a case to `PrivacyCoverUITests.swift`
  (the share step and the summary, normal and Night Mode). If device check 17 shows the share sheet
  in the snapshot, the design's fallback (a neutral header, and dismissing an open sheet when the
  scene stops being active) is G's.
- **LM (#184):** `.privacyCover(.lightMeter, isNightMode: …)` on the Light Meter sheet.
- **T2 (#138, the Appearance setting):** the plan's UI case "under a theme other than Standard,
  the cover stays black with the mark" needs a theme to choose, which T2 adds. Add it to
  `PrivacyCoverUITests.swift` then (the cover reads only fixed tokens: `privacyCover`, `mark`,
  `markPeriod`, `nightInk`).
- **B (owns `DesignTokens.swift` in wave 1):** `NopeColor.privacyCoverLabel` is no longer used
  (only the removed compare words used it); remove it with its row in `additional` and its line in
  `DesignTokensTests`. The comment on `privacyCover` ("the viewer and Compare") can say "every
  screen that can show a photo (`PrivacyCover`)".
- **Integration:** `docs/api/` (new `PrivacyCoverRule`, `PrivacyCover`, `PrivacyCoverModifier`,
  `simulatesInactiveScene`; removed `PhotoDetailsCover`, `ComparisonHiddenView`); `llms.txt` lists
  this file; `docs/TESTING.md`'s cover lines (2729, 2800) name "the cover" and stay true.
- **`PhotoDetailsUITests.swift`** is edited in the review round (`scrollDetailsBack` and
  `testDetailsGroupsInOrder`, above); no group lists it.
- **`PhotoDetailsUITests.testDetailsHiddenInAppSwitcher`** still passes, but its
  `PhotoDetails.cover` check is now always true: the cover is hidden from assistive technologies
  and has no identifier. The new tests check the cover by screenshot. The line can be removed by
  whoever next edits that file.
- **After device check 17:** `docs/PRIVACY.md` says the viewer's and Photo Details' contents are
  hidden from the snapshot; a sentence for the camera screen (the live picture and the Last Photo
  spot) is added only once the check shows it, as the plan's acceptance row says.

## Help topics affected (for MW)

None needs a change: no topic describes the old covers or their words (`compare` and
`last-photo` say nothing about the app switcher). If MW wants a sentence on the cover, it waits for
device check 17, like the PRIVACY.md sentence.

## Decisions for the owner or the design lead

Settled on the review (the owner): (a) the cover only on photo screens, built; (b) the Photo
Details mark centered in the sheet, as built; (c) black under Smart Invert, as built; (d) the
Debug line in `NopeApp.swift` stays. Nothing is open.
