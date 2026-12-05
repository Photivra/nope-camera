# Group W: UI test repairs (#141, #153, #146, #147, #151, #158, #164, #211)

Branch `n110-W`, from `int-1.1.0` at `69d2a0b` (groups B, C, D, I, J, L, M, MA, MS, MT, MW, N, P, S, T1 and V merged). Plan: [1.1.0.md](../1.1.0.md), 3.19, 3.23, 3.24, 3.28, 3.33, 3.38 (W's part), 3.60, 3.61 (#145); the rows of W in 5.4, 5.4c and 5.9. Measured on 2026-12-05 on a Mac running five groups' Simulators at once (load average up to about 600).

## What changed

### #141 and #153: the clipped-text finding in Settings

- Reproduced with the exception turned off: on the iPhone 17 Pro with iOS 26.5, `testDimAfterRow` and `testDimAfterRowAtTheLargestTextSizeAndRightToLeft` fail on "Text clipped" for the Dim After title (72 × 20 pt), its note and its Never note; on the iPhone 18 Pro with iOS 27.2 the findings come in some audits but not in all three a finding must survive, so the tests pass; on the iPad Air 11-inch (M4) with iOS 27.2, none in nine Settings and Keep Screen On tests. The Live Activity row was not reported in these runs.
- Candidates tried, each with an audit of only the clipped-text check on both iPhones: the row without `Group` and `fixedSize`; a `LabeledContent` with the menu's label hidden; the menu with its title only and the note as a separate text under it; a plain identifier instead of a container. All four were reported exactly where the row as built was (iOS 27.2) and nowhere where it wasn't (iOS 26.5, the row lower on the page). The same row is reported at one scroll position and not at another, so the cause is taken to be the audit's measurement, not the row. `DimAfterSettingRow.swift` is unchanged.
- So the plan's second branch: the exception stays, scoped by the finding's own text while the Settings page is open (`isDimAfterOrLiveActivityClippedText` and the new `isDimAfterOrLiveActivityRowText` in `NopeAppUITests.swift`), not by which rows are in the lazy list. That closes #153. New `testTheClippedTextExceptionMatchesOnlyTheRowsTexts` (`KeepScreenOnUITests.swift`) shows it doesn't match other texts (other clipped texts, longer labels starting with a title, part of a note). Evidence in `docs/TESTING.md`, "The clipped-text finding in Settings".

### #146: press and hold on iPad

- On the iPad Simulator a synthesized press locked focus at 1.6, 2, 2.5 and 3 s and ended as a tap at 1.2 s (on the element, on a coordinate of it, and as a press and drag to the same point). On the iPhone every 1.2 s form locked. The gesture code (`FocusAids.swift`) starts the half-second hold at the drag's first change; on the iPad Simulator that comes late. Why is not found; `FocusAids.swift` is unchanged.
- The silent `guard !isPad else { return }` is gone: the iPad press is 2 s, the iPhone's stays 1.2 s. Press and hold on an iPad stays a device check (25).

### #147: the source code link on iPad

- On `int-1.1.0` (group M's About screen) the test passed on the iPad as it was. It now scrolls inside the list with `scrollSettings` instead of swiping over the window, which on the iPad can land outside the popover. The `-skip-testing` line is removed from `build.yml`; the table row in `docs/TESTING.md` no longer names the skip.

### #151: the Burst speed menu on iOS 26

- On the iOS 26.5 Simulator the menu's choices are the buttons "Slow" (60 pt tall) and "Fast" (78 pt), and no element holds an explanation; the taller Fast row suggests the text is drawn. R12 had no iOS 26 device, so the plan's default: the test asserts the explanations on iOS 27 only, and each choice gets its explanation as its VoiceOver hint (`DriveStrip.swift`, one modifier, existing strings). Recorded as not checked on a device.

### #164: the two iOS 26.5 tests

- `testFastShutterPageWithManualControlsOn` and `testKeepScreenOnPresetRoundTrip` pass unchanged on the iPhone 17 Pro with iOS 26.5. The release run's result bundle was not kept (only the small per-test files, without the failure message), so the assertion that failed in CI is not known. The likely cause is the Settings helpers that the timing fixes changed; an assumption. No app difference on iOS 26 was found, so nothing in `CHANGELOG.md`.

### #211: the two tests that fail on `main`

- `testTooCloseSuggestsTheUltraWideAndNeverSwitchesByItself`: the cause is already recorded in `docs/TESTING.md` ("Timed readings…"): `main` sends 12 readings, `int-1.1.0` 120. Passes on the iPad and iPhones here.
- `testBurstLimitRow`: on `main` it fails in `chooseCopiesOption` at the menu's choice. On `int-1.1.0` (Settings rows tapped only below the navigation bar, `ee9501a`) it passes on the iPhone 18 Pro, the iPad and iOS 26.5. **It goes with SE:** plan 3.48 deletes `BurstLimitSettingUITests.swift`, which holds it on `int-1.1.0`, so no further change here.
- `main` itself is not changed by this branch; it gets both with the 1.1.0 release.

### #158: the flaky tests

| Test | Cause | Change |
| --- | --- | --- |
| `testPinnedReadoutStaysInCleanView` | Read the readout at once after Show Controls appeared; clean view lays the camera out again and the new overlays show the readout only with its first reading (the #182 pattern). Not reproduced | Waits up to 10 s for it |
| `testTooCloseSuggests…`, `testViewerNewPhotoWhileOpen` | Recorded by `fix-ui-timing` | None |
| `testHistogramAndReadoutShowWithTheManualControls`, `testHistogramIsNeverShownInFullAuto` | #182, fixed in 1.0.0 | None |
| `testKeepNightModeAfterAstroSetting` | Result bundle not kept; the `fix-ui-timing` change (rows tapped below the popover's bar) is the likely cause, unconfirmed | None |
| `testViewerZoomShowsPreviewHint` | Not found. Ruled out: the photo element is nearly the page's height on the iPad (716 × 1128 in 820 × 1180), so the drag, 65% of it, is well past the third of the page that closes the viewer | None |
| `testAPhotoNotSavedPointsToThePhone`, `testABusyPhoneTakesNothing` | Not run here (load); with the final run's repeats | None |
| The iOS 26 Simulator preparation failure | Group U's recovery is in; a downloaded runtime that went away is the recorded likely cause (3.38) | None |

**The 20-of-20 repeats (#158, #182) were not run:** the Mac was never idle (all five slots taken, load average about 600). They are deferred to the final local run (plan 5.6, item 6).

## The two failures on the 375-pt iPhone SE (diagnosis only; wave 3 camera layout)

Not run here (no SE Simulator in this group's set); from the code and group S's measurements (`notes-1.1/S.md`).

- **`testManualReadoutRow`** (ISO 53.5 pt beside 45.5 pt; 49.5 beside 48 on `int-1.1.0` without S): the test expects two rows of four equal cells below 402 pt, but `ReadoutRowLayout` keeps one row whenever the narrowest forms fit (design 25.2) and, where no equal share holds a value at the 4 pt inset, lets the longest value (ISO) grow past its share ("the flexible row"). At 375 pt the readouts are one row of about 48 pt cells, so the widths differ and the test's row-top check can't see the one-row layout. Either the test follows the layout's rule (equal widths only where an equal share holds), or the layout takes two rows at 375 pt; a design call for wave 3.
- **`testAstroCardsCoverage`** (42% > 25%): `coveredShare` divides the height from the card's top to the picture's bottom by the picture's height. The card and the readout row keep their point heights, while on a 375 × 667 screen the picture is smaller (scaled to leave room for the controls on the shorter screen); the quarter of BUILD-SPEC 3.5 was set on a 402 × 874 screen. Assumption until measured: the picture's frame on the SE is the factor; a layout or a rule for short screens is wave 3's.

## #145: the Space bar on iPad (not built)

Device check 35 is not recorded, so neither branch of 3.61 can be chosen. The two iPad skips stay, each an `XCTSkipIf` with its reason, and `docs/TESTING.md` keeps the open finding. See the open question in the report.

## Hand-offs

- **Integration:** `llms.txt` should list this file (`scripts/check-repo.sh` already fails on `int-1.1.0` for the other notes files). `CHANGELOG.md` for 1.1.0: "Each Burst speed has its explanation as its VoiceOver hint (issue #151)", only once the hint is heard with VoiceOver on a device (device check 25); no test reads hints, and on iOS 27 the explanation may then be read twice (label and hint).
- **Group P or whoever has `LiveActivityUITests.swift`:** `testLiveActivitySwitchAtTheLargestTextSize` fails on iOS 26.5 (`LiveActivityUITests.swift:241`): at the largest size the switch's label is "Live Activity" only, without the explanation, as `checkKeepNightModeRow` already allows for on 26.5 (`row(_:shows:)`). Not in a CI iOS 26 shard. Not W's file.
- **Group SE (wave 3):** `testBurstLimitRow` goes with `BurstLimitSettingUITests.swift` (#211 above).
- **Group R (wave 3):** the audit helpers in `NopeAppUITests.swift` changed here (`isDimAfterOrLiveActivityClippedText`).
- **The final local run:** the 20-of-20 repeats of 3.33 and 3.60 on the devices named there, and the watch tests' repeats on watchOS 27 and 26.

## Results

- Build for testing (iOS 27.2 SDK, `NopeApp` and `NopeWatch`): succeeds.
- Unit tests (NopeKit-Package, with `check-coverage.sh`): 1,947 pass, 0 fail; coverage 100%.
- W's UI tests, once each with the final tree (17 tests: the changed and affected Settings, Burst, Keep Screen On, Live Activity, focus, links and too-close tests, and the new exception test): iPhone 17 Pro, iOS 26.5: 17 pass; iPad Air 11-inch (M4), iOS 27.2: 17 pass; iPhone 18 Pro, iOS 27.2: 17 pass.
- `OverlayUITests` (pinned readout, the two histogram tests): 3 pass on the iPhone and 3 on the iPad, iOS 27.2.
- `scripts/ui-test-shards.sh check`, `test-ui-test-shards.sh`, `test-workflows.sh`, `test-run-all-tests.sh`: pass.
- Not run: the 20-of-20 repeats and the watch tests (deferred to the final run, above); no SE Simulator.
