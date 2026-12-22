# Long UI sweeps: what each checks, and what can go (issue #331)

Status: **approved by the maintainer on 2026-12-17 (S1, S2 and S3).** S2 is built for the light
setting only; see "S2 as built" below.

The times are the estimates in `scripts/ui-test-shards.txt` (twice a local run; issue #335
replaces them with measured runner times), so every saving below is an estimate too.

## The 24 tests listed at 300 s or more on iPhone

| Test | iPhone s | iPad s | Audited states in the coverage table |
|---|---|---|---|
| `NopeAppUITests/testSettingsPagesHaveNoClippedTextAtTheLargestSize` | 2400e | 510e | 1 |
| `NopeAppUITests/testShutterSoundAccessibilityRowGrowsAtEveryTextSize` | 1450e | 890e | 0 |
| `NopeAppUITests/testSettingsPagesHaveNoClippedTextSidewaysAtTheLargestSize` | 932e | 2e | 1 |
| `NopeAppUITests/testSettingsPagesHaveNoClippedTextAtTheDefaultSize` | 826e | 774e | 1 |
| `NopeAppUITests/testNoticesAndTrademarksOpenScrollAndPassTheAudit` | 693e | 503e | 4 |
| `NopeAppUITests/testSettingsAtTheLargestTextSizeInTheLightSetting` | 668e | 593e | 20 |
| `NopeAppUITests/testSettingsAtTheLargestTextSize` | 647e | 587e | 19 |
| `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` | 629e | 514e | 8 |
| `NopeAppUITests/testManualControlsNightMode` | 599e | 28e | 2 |
| `NopeAppUITests/testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode` | 542e | 469e | 3 |
| `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` | 533e | 406e | 19 |
| `NopeAppUITests/testSettingsPagesHaveNoClippedTextSidewaysAtTheDefaultSize` | 458e | 2e | 1 |
| `OverlapUITests/testMatrixLandscapeLeft` | 452e | 432e | 0 |
| `OverlapUITests/testMatrixPortrait` | 448e | 368e | 0 |
| `NopeAppUITests/testPinchSettingPassesAccessibilityAudits` | 431e | 62e | 2 |
| `NopeAppUITests/testFeedbackAtTheLargestTextSize` | 410e | 315e | 3 |
| `NopeAppUITests/testNightBarsInSettings` | 392e | 572e | 0 |
| `NopeAppUITests/testMeterScaleIsNotMirroredAndNightMode` | 378e | 86e | 3 |
| `NopeAppUITests/testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize` | 366e | 332e | 2 |
| `NopeAppUITests/testRateOrReviewAtTheLargestTextSize` | 340e | 311e | 1 |
| `NopeAppUITests/testFilesRowsStayDrawnWhileTheirMenusAreOpen` | 338e | 360e | 0 |
| `NopeAppUITests/testLockScreenCopyNoticeAtTheLargestTextSize` | 306e | 107e | 2 |
| `NopeAppUITests/testSettingsRootRowsDoNotChange` | 304e | 296e | 0 |
| `NopeAppUITests/testViewerColumnLayout` | 300e | 10e | 6 |

Together: 14842 s on iPhone.

## What overlaps

The coverage table in docs/TESTING.md ("Audit coverage") lists each audited state as screen,
state, text size, layout, appearance and device. Read against it:

1. **The upright clipped-text sweeps** (`testSettingsPagesHaveNoClippedTextAtTheLargestSize`,
   `…AtTheDefaultSize`: 3,226 s iPhone, 1,284 s iPad) open every Settings page and the Quick
   Start guide in the light setting, upright, left to right, and audit each at its top and its
   foot with every check but Dynamic Type (contrast off after a scroll). At the largest size they
   also check that no title or button is narrower than its longest word. At the same text size,
   layout and appearance, other tests already audit the top of every page but three with every
   check that the sweep makes, Text clipped included (list below): only Presets (at the largest
   size), Shooting Modes and the Quick Start guide have no other audit in that combination.
2. **Settings at the largest size in three appearances**: `testSettingsAtTheLargestTextSize`
   (dark), `testSettingsAtTheLargestTextSizeInTheLightSetting` (light) and
   `testNightModeSettingsScreensAtTheLargestTextSize` (Night Mode) audit the same eight
   screens and states with every check (1,848 s iPhone, 1,586 s iPad). The appearance changes colors,
   not layout or text, so only the contrast check can find something in one appearance that it
   doesn't in another. This is an assumption to confirm in the first run after the change: an
   appearance-only difference in Dynamic Type, clipping, labels or hit areas would show as a new
   finding in the dark run.
3. **The Shutter Sound row at every text size** (`testShutterSoundAccessibilityRowGrowsAtEveryTextSize`,
   1,450 s iPhone, 890 s iPad) has no audit. It launches the app nine times, once per text size,
   to show that the row's title and value grow at each size: the measurement behind the audit
   exception `isMeasuredShutterSoundRowFinding`, which was reported on iPad only.
4. **The sideways sweeps** (`…SidewaysAtTheLargestSize`, `…SidewaysAtTheDefaultSize`, iPhone only)
   have no overlap: no other test audits the Settings pages sideways. They stay.

The other tests in the list (Notices and Trademarks, the Live Activity layouts, manual controls
in Night Mode, the Honesty limits, the overlap matrices and the rest) each audit states that no
other test audits in the same combination, from the table. They stay as they are in this
change; they are candidates for the next step once the times are measured (issue #335).

## Proposed changes

| # | Change | Removed from UI tests | Where the check is still made | Estimated saving |
|---|---|---|---|---|
| S1 | The upright clipped-text sweeps audit only the page tops no other test audits in their combination (Presets at the largest size, Shooting Modes, the guide), and every page's foot. They still open every page, and at the largest size still check every title and button against its longest word and the measured texts. | The audit of the top of twelve pages at the largest size and thirteen at the default size, on both devices | Each page's own test, named per page below, with the same checks or more | estimate: up to half of 3,226 s iPhone and 1,284 s iPad (the tops are about half the audits; the feet stay) |
| S2 | Of the three largest-size Settings tests, the dark one keeps every check; the light and Night Mode ones run a contrast-only audit of each state (as the Button Gallery's rows already do). | Every check but contrast in light and Night Mode at the largest size | `testSettingsAtTheLargestTextSize` (dark), same pages and states | estimate: a third to half of 1,315 s iPhone and 999 s iPad, depending on how much of an audit's time is contrast (to be measured) |
| S3 | The row's growth at each text size becomes a unit test: the Accessibility page's Shutter Sound row (`NopeUI`) is laid out at each of the nine text sizes and its title and value are checked to grow, without the app. One UI check stays, on iPad at the largest size, where the finding was reported, and attaches the screenshot. | Eight of the nine launches, on both devices, and the iPhone run | Unit test in `Tests/NopeUITests`, and the iPad UI check | about 1,450 s iPhone and 700 s iPad |

S3 rests on the unit test reproducing what the UI test measures. If a hosting controller's
layout of the row doesn't grow the way the running app's does, S3 is dropped and the test stays
as it is.

Every audited state that leaves a test is still in the coverage table under the test that
still audits it, so `scripts/check-audit-coverage.sh` keeps holding. Two kinds of baseline row
change, each in a commit that says why (the baseline's own rule): S1 splits each upright sweep's
row ("each page at its top and foot") into the page tops it keeps and the feet; S2 changes the
checks column of the light and Night Mode rows at the largest size to "contrast only". S3 changes
no audited row.

**Not reached by this proposal:** the issue's "no combination checked by two UI tests". Many
other combinations are audited by more than one test (the Settings list's top at the default
size by about forty), mostly as the first screen on the way to the state a test is about. Taking
those out needs each test to skip an audit it passes through, a larger change, best judged on
measured times (issue #335).

## S1: each page top at the sweeps' combination, and the test that already audits it

Light setting, upright, left to right; "both" means iPhone and iPad.


### Largest text size

- Settings: `testDimAfterRowAtTheLargestTextSizeAndRightToLeft`, `testFastShutterNoteLargestTextAndRightToLeft`, `testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft` and 4 more
- Settings › Presets: **none: the sweep keeps this audit**
- Settings › Formats: `testPairedWithRAWAtTheLargestTextSize`, `testSettingsAtTheLargestTextSizeInTheLightSetting`
- Settings › HEIF and JPEG Copies: `testSettingsAtTheLargestTextSizeInTheLightSetting`
- Settings › Photo Size: `testPhotoSizeAtTheLargestTextSize`, `testPhotoSizeIsDimmedWithItsReasonDuringACountdown`
- Settings › Details in Each Photo: `testHelpControlsPassAudits`, `testLocationStatesAtTheLargestTextSize`, `testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft` and 1 more
- Settings › When Sharing: `testWhenSharingInNightModeAtTheLargestTextSizeAndRightToLeft`
- Settings › Assistant Access: `testAssistantAccessPageAtTheLargestTextSize`
- Settings › Fast Shutter: `testFastShutterNoteLargestTextAndRightToLeft`, `testFastShutterSettingPassesAudits`
- Settings › Shooting Modes: **none: the sweep keeps this audit**
- Settings › Viewfinder Overlays: `testOverlaySettingsAtTheLargestTextSize`
- Settings › Accessibility: `testSettingsAtTheLargestTextSizeInTheLightSetting`
- Settings › Honesty: `testSettingsAtTheLargestTextSizeInTheLightSetting`
- Settings › About and Licenses: `testFeedbackAtTheLargestTextSize`, `testSettingsAtTheLargestTextSizeInTheLightSetting`
- Quick Start guide: **none: the sweep keeps this audit**

### Default text size

- Settings: `testDimAfterRow`, `testFastShutterRowSaysWhereItIsUsed`, `testGuideOpensFromSettingsAndNotFromAbout` and 17 more
- Settings › Presets: `testDeletePresetAsksFirst`, `testPresetNoticesAreNoteLines`, `testPresetsSaveApplyUndoRenameAndDelete`
- Settings › Formats: `testFormatSheetOpensSettings`, `testPairedWithRAWAppearsOnlyWithAllThreeFormats`, `testSettingsScreensPassAccessibilityAuditsInTheLightSetting`
- Settings › HEIF and JPEG Copies: `testCopiesPageWithRAWOnly`, `testSettingsScreensPassAccessibilityAuditsInTheLightSetting`
- Settings › Photo Size: `testPhotoSizeIsDimmedWithItsReasonDuringACountdown`, `testPhotoSizeOfALensWithoutRAW`
- Settings › Details in Each Photo: `testDeclinedLocationStaysOffAndSaysHowToAllowIt`, `testDetailsInEachPhotoPage`, `testHelpControlsPassAudits` and 3 more
- Settings › When Sharing: `testWhenSharingRowAndPageOfferThreeChoices`
- Settings › Assistant Access: `testAssistantAccessPageDefault`, `testAssistantAccessPageOn`
- Settings › Fast Shutter: `testFastShutterPageExplainsWhereItIsUsed`, `testFastShutterPageWithManualControlsOn`, `testFastShutterSettingPassesAudits`
- Settings › Shooting Modes: **none: the sweep keeps this audit**
- Settings › Viewfinder Overlays: `testOverlaySettingsAndManualTools`, `testSettingsRowsAndManualTools`
- Settings › Accessibility: `testSettingsScreensPassAccessibilityAuditsInTheLightSetting`
- Settings › Honesty: `testLockScreenCopyCardScrollsWithTheList`, `testSettingsScreensPassAccessibilityAuditsInTheLightSetting`
- Settings › About and Licenses: `testBuiltFromCommitNotRecorded`, `testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore`, `testGuideOpensFromSettingsAndNotFromAbout` and 2 more
- Quick Start guide: **none: the sweep keeps this audit**

## S2 as built

Only the light setting runs the contrast check alone. Night Mode keeps every check: on iPad,
Settings in Night Mode is a sheet rather than the popover (`testChooseDetailsTextGrowsAtEveryTextSize`
says so), so Night Mode changes layout, not only colors, and the premise of S2 doesn't hold
there.

In the light setting the contrast check is off on iPad (the popover) and after a scroll, as in
every Settings audit, so those states now have no audit in the light setting: their eleven rows
leave the coverage table and the baseline, and the dark run's rows of the same states remain.
The eight iPhone rows at each page's top change from "all" to "contrast only". The camera's
Camera Access Is Off screen keeps its full audit.

## S1 as built

Read again with the checks each other audit makes (not only its type), and with the sweep's lens
without RAW, the upright sweeps keep the top audits of:

- the Settings list (it shows Photo Size only for a lens without RAW, which the other tests at
  these sizes don't use) and Formats (its choices depend on the lens's RAW), at both sizes;
- Shooting Modes, at both sizes, and Presets at the largest size (no other audit there);
- When Sharing at the largest size: its other audit there is after a scroll, without contrast.

Every page's foot and the guide are still audited, and every page is still opened, with its
measured texts and, at the largest size, its word widths checked. At the largest size the other
pages' tops rely on S2: the light run checks their contrast, the dark run every other check.
`NopeAppUITests/clippedTextTopsAuditedHere(largest:)` holds the list.

## S3 as built

`ShutterSoundTests.theAccessibilityRowsTitleAndValueGrowAtEveryTextSize` (`Tests/NopeUITests`)
lays out the row's title and value, each alone in the row's own layout, and the whole row at its
ideal size and in a 320-point column, at the nine sizes from Large to the largest, and checks
that each is larger at each size than at the one before. The UI test is now
`testShutterSoundAccessibilityRowAtTheLargestTextSizeOnIPad`: one launch, on iPad only, which
checks that both texts are in the row and at least one body line high at the largest size, and
attaches the screenshot and the sizes. Its shard times (1 s iPhone, 100 s iPad) are estimates
until it is measured.
