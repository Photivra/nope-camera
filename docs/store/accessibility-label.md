# Accessibility Nutrition Label answers

Status: **draft.** No feature may be declared yet: no pass by hand has been done on a device.
The app's screens are audited in UI tests (the evidence is below), and the pass is written step by
step in [`docs/TESTING.md`](../TESTING.md), "Accessibility pass by hand (1.2.0, issue #320)". The
maintainer runs it once every 1.2.0 change is in `int-1.2.0`. This page lists the answer the project
aims for and the evidence each answer needs. Declare a feature in App Store Connect only when every
item in its evidence column is done for that device. Record each manual pass and each declared
feature in [`store/accessibility-status.json`](../../store/accessibility-status.json) too: the site's
accessibility page reads it, and its build fails if the page would name a feature the file doesn't
hold.

## Apple's rule

Apple lets an app declare a feature only if people can complete **all of the app's common
tasks** with it, on each device type, answered separately per device. Common tasks include the
app's primary function, the first launch experience and settings
([Overview of Accessibility Nutrition Labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels)).
For Photivra Nope Camera the common tasks are:

1. First launch: the welcome screen and the camera permission.
2. Take a photo, including the first save (the Photos add-only permission) and the result
   ("Saved and signed", or what went wrong).
3. Switch lens, and understand a lens without RAW.
4. Change privacy settings: the master switch, each item, signing, formats.
5. Read the Honesty screen and the last photo's details.

## Answers

Same answers for iPhone and iPad, each tested on its own device. The Apple Watch has the same
targets, except Voice Control, which Apple doesn't offer as a label for it (the overview linked
above). The table is the target; the evidence is in the next section, and the rows of the pass by
hand that each feature needs are in the last one.

| Feature | Target | Evidence required before declaring |
|---|---|---|
| VoiceOver | Yes | Labels, values and hints on every element; tasks 1 to 5 done with VoiceOver only in the manual release pass; viewfinder and result announcements tested |
| Voice Control | Yes | Every control reachable by its visible name ("Take photo", "Settings"); tasks 1 to 5 done by voice in the manual pass |
| Larger Text | Yes | Every screen at the largest accessibility size with no clipped or truncated essential text; UI tests at that size for every screen |
| Dark Interface | Yes | Every screen dark whatever the device's setting (since 1.3.0), except in a light theme the person chooses; checked in the device's light setting in UI tests |
| Differentiate Without Color Alone | Yes | Every status has text or a symbol (RAW badge, fallback badge, switch states, warnings); tested with the setting on |
| Sufficient Contrast | Yes | Text 4.5:1 and icons 3:1, including over the viewfinder; audits pass with Increase Contrast on |
| Reduced Motion | Yes | Crossfades instead of slides, no animated badges, with Reduce Motion on; tested |
| Captions | Not applicable | The app has no audio or video content of its own, and doesn't play the videos it records: its viewer shows a video's first frame, and the video plays in Photos (1.3.0) |
| Audio Descriptions | Not applicable | The app has no video content of its own and plays no video |

## Evidence from the automated tests (issue #321)

Brought up to date on 2026-12-16 from the tests on `int-1.2.0` (1.1.0 plus the 1.2.0 testing
work). The automated tests cover the rules; no row replaces the manual pass with each assistive
technology (#320), which every feature still needs before it is declared.

| Setting | What the tests check | Tests | Not automated, and why |
|---|---|---|---|
| VoiceOver | Every screen and state passes `performAccessibilityAudit()` (labels, traits, hit areas, Dynamic Type, contrast, clipped text): 1,370 rows in `scripts/audit-coverage-baseline.txt`, kept by `scripts/check-audit-coverage.sh`. The viewfinder's value names the lens and format; the result says Saved, Saved and signed, or what went wrong | Audit coverage table in `docs/TESTING.md`; `StatusLineTests.theViewfinderSaysTheLensAndTheFormat`, `.theFormatNameNamesTheSavedFiles`; `NopeAppUITests.testPermissionCaptureAndFallbackPassAccessibilityAudits` (viewfinder value, Saved and signed); `FirstTapUITests` | Spoken order and announcements as heard: the manual pass |
| Voice Control | That each control's spoken name is its visible name | none | XCTest can't read `accessibilityInputLabels` (no `XCUIElement` property holds them) and they are view modifiers, not model data, so no unit test can reach them. The manual pass (#320) says each visible name |
| Larger Text | Every Settings page swept for clipped text at the default and largest sizes, upright and sideways; about 100 UI tests at the largest accessibility size (camera states, sheets, Help, the viewer, Photo Details) | `NopeAppUITests.testSettingsPagesHaveNoClippedTextAtTheLargestSize`, `testSettingsAtTheLargestTextSize`, the `…AtTheLargestTextSize…` tests; `ShutterSoundTests.theAccessibilityRowsTitleAndValueGrowAtEveryTextSize` (unit test) and the `…GrowsAtEveryTextSize` UI tests | none |
| Dark Interface | First run, the camera and its sheets, Settings, Presets, Camera Access Is Off and Help are dark in the device's light setting; bar buttons measured | `NopeAppUITests.testEveryScreenIsDarkInTheLightSetting`, `testCameraSheetsStayDarkInTheLightSetting`, `testBarButtonsWithStandard`; `ScreenAppearanceTests` (unit tests) | none |
| Differentiate Without Color | With the setting on, the false color bands show their patterns (as in Night Mode), and no two bands share one; every status has words or a symbol (the audits name each element) | `AccessibilitySettingsTests.differentiateWithoutColorShowsTheBandPatterns`, `.everyBandIsToldApartWithoutItsColor`; `NopeAppUITests.testFalseColorAndZebrasInNightMode` (the patterns drawn) | The setting itself can't be turned on from a UI test (no launch argument or XCTest API); the drawing it selects is the Night Mode drawing, which is UI tested. The manual pass turns it on |
| Sufficient Contrast | Audits check contrast on every screen; theme colors 7:1 for text; text over the picture 4.5:1, measured over white and black scenes; disabled text 3:1 (4.5:1 with Increase Contrast); the solid backings with Increase Contrast or Reduce Transparency | `DesignTokensTests`, `NopeThemeTests`, `OverlayContrastTests.materialsTurnSolid`; `OverlayContrastUITests`; `NopeAppUITests.testShowControlsWithIncreaseContrastIsWhite`, `testNoticeFormsOnTheCameraPassAudits` (the Increase Contrast samples of the button gallery) | Increase Contrast can't be turned on from inside a UI test (`docs/TESTING.md`, the overlay contrast measurements); the galleries draw its forms instead. A whole-app audit with the setting on needs the Simulator setting set before the run (assumption: `xcrun simctl ui <device> increase_contrast enabled`, to be confirmed on the Mac) |
| Reduce Motion | Panels crossfade, the selection doesn't slide, the viewer fades instead of following the finger | `DesignTokensTests.reduceMotionCrossfadesAndStopsSliding`; `PhotoViewerTests` (dismiss offset with Reduce Motion) | The setting can't be turned on from a UI test; the rules are unit tested where the views read them. The manual pass turns it on |
| Reduce Transparency | Every material over the picture is the solid panel | `NopeAppUITests.testOverlaysAreSolidWithReduceTransparency` (simulated with `-NopeSimulatedReduceTransparency YES`); `OverlayContrastTests.materialsTurnSolid`; `EdgeFadeTests` | none |

An accessibility failure is a release blocker (AGENTS.md, "Accessibility"), so the target
is every applicable feature. If a feature misses its evidence at release, the answer for
that feature is left undeclared, never "Yes".

## Items added to 1.0.0 on 2026-11-18

None is built yet. Each adds evidence to the table above before any feature is declared:

| Issue | Effect on the answers | Evidence to add |
|---|---|---|
| #82 Assistant Access | No change to the common tasks; Siri and Shortcuts are an extra route, not a replacement for any control. The new Settings › Privacy › Assistant Access page is part of task 4. Confirmations are the system's `requestConfirmation` sheet; the line under it ("You can change this in nope › Settings › Privacy.") must be read by VoiceOver | UI tests with audits for the page at the largest text size, in dark mode and right to left (as the issue lists); VoiceOver and Voice Control on the page in the manual pass; a confirmation read by VoiceOver on a device |
| #87 Spanish (in the backlog) | Every answer holds in each language that ships. Longer Spanish text is the main risk for Larger Text | UI tests in Spanish at the largest accessibility size for the camera and every settings screen; the manual pass repeated for tasks 1 to 5 in Spanish on one device |
| #88 Red search field in Night Mode | Sufficient Contrast and VoiceOver: the field is drawn by the app, so it must keep the search field trait, the "Search Settings" label, Dynamic Type and right to left | Audits in Night Mode with search shown; the all-red pixel check; Increase Contrast with Night Mode on |
| #90 Focus bracketing | Part of task 2 when used. Its card and Bracket Settings follow `docs/design/BRACKETING.md`, section 6 | UI tests with audits (largest text, right to left, Night Mode); VoiceOver announces each frame and the end of the series |
| #95 Pinch to switch lenses | No change: a gesture only, with no VoiceOver action, and the lens buttons stay the accessible route for task 3. Pinch is off at the largest text sizes | A UI test that task 3 is done with the lens buttons with Pinch set to Off; Voice Control names the lens buttons |
| #97 Keep the screen on | No change to the answers. A new switch on a Settings page (task 4) | UI tests with audits for the row; the row is found by Settings search; VoiceOver reads its footer |
| Rate or Review row (`docs/store/STORE-PAGE-PLAN.md`, section 12) | No change to the answers. One link at the end of About (part of settings), shown once the app has an App Store ID; it opens the App Store, which is outside the app's declared features | UI tests with audits (`RateOrReviewUITests.swift`): default and largest text sizes, right to left, night mode (all red), search; on iPad the same tests. Its VoiceOver hint and Voice Control name in the manual pass |

## What the pass by hand covers (1.2.0)

The rows are in [`docs/TESTING.md`](../TESTING.md), "Accessibility pass by hand (1.2.0, issue #320)".
A feature may be declared for a device when its rows passed there and the evidence above is
complete. Not run yet.

| Feature | iPhone and iPad | Apple Watch |
|---|---|---|
| VoiceOver | VO-1 to VO-24, VV-1 to VV-8, VV-19 | AW-1 to AW-5, VV-18 |
| Voice Control | VC-1 to VC-11, VV-9, VV-10 | Not offered by Apple |
| Larger Text | DS-1, DS-2, DS-11, VV-13 | AW-6 |
| Dark Interface | DS-10, DS-12 | None: watchOS draws apps on black |
| Differentiate Without Color Alone | DS-7, VV-14 | AW-8 |
| Sufficient Contrast | DS-5, DS-6, DS-11, DS-12, VV-16 | AW-6 |
| Reduced Motion | DS-8, VV-17 | AW-7 |

Switch Control (SC-1 to SC-6, VV-11), Full Keyboard Access (KB-1 to KB-6, VV-12), Bold Text, Button Shapes and
Smart Invert have no label of their own. AGENTS.md requires them, so a failure there still blocks
the release.

What 1.2.0 adds to the common tasks:

| Issue | Effect on the answers | Rows |
|---|---|---|
| #259 Moving the overlays | A drag, so it needs another way: the Move actions | VO-19, VC-9, SC-6, DS-8 |
| #362 Picture styles | A swipe on the picture, so it needs another way: Next LUT and Previous LUT, and Settings | VO-20, DS-1 to DS-8 |
| #297, #302 Front view and one-lens label | Task 3: a lens with nothing to choose is read as text | VO-8 |
| A lens without RAW: its button shows only its number from 1.3.0 on, and the format line says Processed | Task 3: the button's hint still says why | VO-7, VC-10 |
| #258, #327 Closing the steady hint; Last Photo empties | Task 2: focus after something disappears | VO-12, VO-21, VC-11 |
| Remove All Optional Details turns nothing on; Fewest Details | Task 4 | VO-13 |
| #256 Light Meter works out the ISO | None on the common tasks | VO-22 |
| #257, #298 Dark themes and names | Sufficient Contrast | VO-23, DS-12 |
| #260 Dim After | The camera stops when the screen dims | VO-24, KB-4 |

## Accessibility URL

Optional. When the 1.0 pass is done, a short page describing support for each feature (for
example in the repository) can be linked.
