# UI test audit (issue #273): pilot on the Appearance area

Status: pilot, 2026-12-15. One area of the UI tests audited by reading the code, to see how the
method of issue #273 works before the whole suite is done. Nothing here has run on a Simulator
yet; every saving below is from the CI time estimates in `scripts/ui-test-shards.txt` (twice the
local time), not a measurement.

## Scope of the pilot

The 28 tests in `App/NopeAppUITests/Appearance*.swift` (all in the class `NopeAppUITests`) and
the 10 tests of `MeasuredContrastTests`, which measure the contrast helper the Appearance tests
use. Listed time: 2,390 s on iPhone and 2,482 s on iPad, about 4% of the suite's 60,797 s and
54,666 s.

Each test was read, with the unit tests that cover the same behavior (`NopeThemeTests`,
`AppearanceTests`, `DesignTokensTests`, `QuickPanelTests`) and the audit coverage table in
`docs/TESTING.md`.

## Result

| Class | Tests |
|---|---|
| keep | 21 of the 28 Appearance tests |
| merge | 3 |
| one device | 2, and the 10 `MeasuredContrastTests` |
| one device and trim | 1 |
| trim (fewer launches in the same test) | 1 |
| move to a unit test | 0 |
| remove | 0 |

No test in this area could move to a unit test: the theme logic and its contrast already have unit
tests (`NopeThemeTests`, `DesignTokensTests`), and what the UI tests add is what the running app
draws.

Possible saving (CI estimates):

| | iPhone | iPad |
|---|---|---|
| Every change below | about 280 s (12%) | about 1,190 s (48%) |
| Without the two changes that remove iPad baseline rows | about 280 s (12%) | about 360 s (15%) |

## Changes, with the reason for each

| Test | Class | Reason | Saving (iPhone / iPad, s) |
|---|---|---|---|
| `testSettingsScreensPassAccessibilityAuditsInTheLightSetting` | one device (iPhone) | On iPad it audits with `checksContrast: !isPad` and no Dynamic Type, so it runs the same checks as `testSettingsScreensPassAccessibilityAudits` in dark: no check left depends on light or dark. Removes 11 iPad rows of the audit coverage baseline (allowed: owner decision, 2026-12-15, below). | 0 / 235 |
| `testSettingsAtTheLargestTextSizeInTheLightSetting` | one device (iPhone) for the Settings pass | On iPad its Settings pass sets contrast aside, as `testSettingsAtTheLargestTextSize` (dark) does, so the two are the same checks. The first audit, Camera Access Is Off, checks contrast on both devices and stays. Removes 11 iPad rows of the baseline, as above. | 0 / up to 593 |
| `testSettingsFollowTheDarkSetting` | merge into `testSettingsOpenInTheSettingChangedUnderTheCamera` | Both launch, pass first run and open Settings. One launch in dark can check first run and Settings in dark, then change to light under the camera, then back to dark. | 17 / 17 |
| `testAppearanceCustomColorsAndClosing` | merge into `testAppearanceColorRowsFollowACustomColorPickedInTheSheet` | Same simulated pick (`background:#204060`); the second already checks that a pick selects Custom. The swipe-to-close and the tile's value move to its end. Its audit row ("custom colors picked") moves with it. | 41 / 55 |
| `testPresetsSaveAndApplyTheLook` | one device (iPhone), trim | The Undo and Factory Defaults steps repeat `AppearanceTests.applyingAPresetAppliesItsLookAndUndoReturnsTheEarlierOne` and `factoryDefaultsReturnsToStandard`; the step that needs the app (the open Presets sheet takes White's rows at once) has no device layout in it. No audit row. | about 25 / 71 |
| `testNightModeStaysRedInTheWhiteTheme` | merge into `testNightModeOverAThemeEqualsNightModeOverStandard` | That test already launches in Night Mode over White, opens Q and checks the camera and Q are the same pixels as over Standard (so red on black). Only the audit of Q is new: it moves into that test's White pass, and its baseline row (Q, Night Mode, White theme) moves with it. | 24 / 26 |
| `testWarningsAndStopAreFilledMarksOutsideStandard` | trim to Standard and White | Nine launches, one per theme. The fill and ink are fixed colors in every theme (`NopeMarkColors`; `NopeThemeTests.theFilledMarksHaveTheirFixedColorsAndContrast`), so after Standard (outline) and one other theme (filled) the other seven repeat the same branch. White, the lightest background, stays. No audit row. | about 173 / 177 |
| `MeasuredContrastTests` (10) | one device (iPhone) | They draw their own images and launch no app; the Simulator's device doesn't change them. They stay in the UI test target because `MeasuredContrast` lives there. | 0 / 14 |

The other 21 are kept: each checks something only the running app shows (pixels drawn in a theme,
sheets following a theme chosen while open, gestures on Q, the Lock Screen camera, iPad
landscape). `testQuickTilesStayFixedWhenHeldDraggedOrSwiped` tests Q, not Appearance, and moves to
the Q class in the split.

## What the pilot found about the method

1. **Reading is enough to classify, not to apply.** The classification of 38 tests (about 4% of the suite)
   took under an hour of reading. At that rate, an estimate, the whole suite is about two days of
   reading before any run.
2. **The largest savings are audits that one device repeats, and the audit coverage baseline
   (issue #157, `scripts/audit-coverage-baseline.txt`) blocks them by design.** Rule 4 of
   `scripts/check-audit-coverage.sh` keeps every iPad row. Dropping a row needs a commit that says
   why and an owner decision. In this area that is 828 of the 1,190 s on iPad.
3. **Few tests move to unit tests in an area that already has unit tests.** Moves are more likely
   in areas whose checks are strings, layout fractions or formatting (the issue's examples).
4. **Trims inside a test are a class the issue doesn't name.** Loops over every theme are the
   biggest single saving after the audits; they keep the test and cut launches.
5. **Nothing can be verified in the cloud.** Applying the changes needs the owner's Mac: the
   changed tests, `scripts/check-audit-coverage.sh`, `scripts/ui-test-shards.sh check`, and the
   fault check of issue #273 step 3 (revert a fix and see the changed test fail).

## Next steps

- Decided by the owner, 2026-12-15: an iPad audit row may leave the baseline when the iPad run
  sets aside the only check that differs between it and a row that stays (contrast here). The
  commit that removes it names the row it duplicates.
- Apply this area's changes on the Mac, with before and after times.
- Audit the next area, starting with the tests that loop over themes, devices or settings.
