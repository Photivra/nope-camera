# UA: the longest UI tests that can be unit tests (#273)

## Decision and what moved

The maintainer's decision of 2026-12-21: move only `testSettingsRootRowsDoNotChange`; the eight
shorter tests below stay UI tests.

- **The model.** `App/NopeUI/Logic/SettingsRootRows.swift` holds the groups and rows of the
  Settings list in order. A row is shown when `SettingsSearch.Availability.offers(_:)` offers it,
  the answer search already used, and the Assistant Access row is always shown (read only in the
  Lock Screen camera). `SettingsScreen` draws each group with `ForEach` over these rows; each row's
  view is unchanged.
- **The unit tests,** `App/NopeAppUnitTests/SettingsRootRowsTests.swift`, cover every check of the
  UI test: the rows it checked on the Simulator are shown in its order; the rows depend only on the
  availability, which holds no setting, so Night Mode, Sign Each Photo or any other switch can't
  make a row appear or disappear; no row belongs to a page (Remove All Optional Details is on
  Details in Each Photo) and no Manual Controls identifier exists. They also check every row's
  order with everything and nothing offered, and that each row that comes and goes follows only
  its own availability.
- **What a unit test doesn't hold:** that the running app on the Simulator computes the
  availability the "denied" scenario expects. The Settings audits and the clipped-text sweeps
  still open every row of the list on both devices.
- **Spot check** (on the Mac, 2026-12-21, Xcode 27.3, iOS 27.2 Simulator): with `.formats` and
  `.copies` swapped in `SettingsRootRows.all`, 3 of the 8 tests fail: `everyRowInOrder`,
  `theSimulatorsRowsInOrder` and `theRowsEveryDeviceHas`.
- **Runs on the Mac at `ff18a035`:** the app's unit tests, 709 in 92 suites, pass, with
  `SettingsRootRows.swift` at 100% (lines 17/17, regions 9/9). The 108 UI tests of the 13 files
  that use Settings pass on the iPhone 18 Pro and the iPad Air 11-inch (M4) Simulators: 105
  passed and 3 skipped by design on each device, none failed, no retries.
- **Saving:** 332 s on iPhone and 396 s on iPad in the listed times.

Reading of 2026-12-21, for the maintainer's approval before any test changes (issue #273, scope 2;
`docs/plans/1.2.0.md`, 3.17). No test code has changed. Nothing here ran on a Simulator; the
reading is of the code on the head of pull request #368 (`6c119390`).

## How the tests were read

- **Ranked** by iPhone plus iPad seconds in `scripts/ui-test-shards.txt` (836 tests, 95,504 s in
  all; the 100 longest are 44,509 s, 47%).
- **Each test's body and every UI-test helper it calls, five calls deep,** were searched for a
  check that needs the running app: an accessibility audit (`audit`, `performAccessibilityAudit`),
  pixels, contrast or a screenshot. The screenshot in `settle()` and the scroll helpers is a wait
  for a still screen, not a check, and was not counted.
- **Every test left after that was read by hand** for the other checks that need the app
  (frames and layout, Dynamic Type growth, gestures, sheets, popovers, menus, the share sheet,
  the keyboard and search field, navigation, the app going to the background).

## Result

Of the 100 longest tests, 92 audit or measure pixels, and 7 of the other 8 check layout or
navigation. One can move: `testSettingsRootRowsDoNotChange` (728 s), and only after the root
list of Settings is drawn from a list in `NopeUI` that a unit test can read (today the rows are
written out in `SettingsScreen`'s body).

Further down, the tests whose checks are values, strings or states are short, and each also
checks that a row or link is shown on its screen, which a unit test of the value doesn't:

| Rank | Test | s | Checks | Unit-test home |
|---:|---|---:|---|---|
| 14 | `testSettingsRootRowsDoNotChange` | 728 | root rows in order, none comes or goes when Night Mode or Sign Each Photo changes, no Manual Controls or Remove All switch | a root-row list in `NopeUI` (new), `SettingsSearchTests` |
| 140 | `testRateOrReviewIsHiddenWithoutAnAppStoreID` | 163 | no Rate or Review row, footer or "App Store" without an ID; search doesn't list it | `AboutScreen.rateURL(appStoreID:)`, `SettingsSearch` |
| 293 | `testACancelledQuestionChangesNothing` | 88 | the answer's words; the session line "Switch Lens. Asked, canceled." | `AssistantAccess` (NopeCore), the session line's text |
| 389 | `testAnUpperCaseCommitIsNotRecorded` | 70 | "Not recorded", not a link, no full commit, the footer | `BuildInfo` (NopeCore) |
| 398 | `testPrivacyPolicyIsAnHTTPSLink` | 68 | the link's address and label | `AboutScreen.privacyPolicyAddress` |
| 447 | `testSourceCodeIsAnHTTPSLink` | 60 | the link's address, "Opens in your browser" | `AboutScreen.sourceAddress` |
| 604 | `testWithNeverAnActionRunsWithoutAsking` | 41 | the answer's words; "Switch Lens. Ran without asking." | `AssistantAccess` (NopeCore) |
| 608 | `testPinchSettingIsAbsentWithOneRearLens` | 41 | no Pinch row, search doesn't list it | `SettingsSearch` visibility |
| 654 | `testHonestyScreenSaysTheComparisonPhotoIsNeverSaved` | 36 | the statement is on the Honesty screen | `HonestyLimitsCatalogTests` |

Together these nine are 1,295 s, about 1.4% of the listed run. Without the first, 567 s (0.6%).

## The eight without an audit or pixel check, in the 100 longest

| Rank | Test | s | Kept by |
|---:|---|---:|---|
| 14 | `testSettingsRootRowsDoNotChange` | 728 | can move (above) |
| 59 | `testAssistantAccessTitleGrowsAtEveryTextSize` | 306 | measured frames at every text size |
| 60 | `testGuidePageNumberGrowsAtEveryTextSize` | 300 | measured frames at every text size |
| 76 | `testSettingsListLearnMoreAtMostThreeInEachGroupAndBackKeepsTheScroll` | 247 | the list's scroll position after Back |
| 79 | `testDetailsSwitchTextsGrowAtEveryTextSize` | 243 | measured frames at every text size |
| 83 | `testEverySettingsPageHelpOpensItsTopic` | 240 | navigation: each "?" is in the bar and pushes its topic |
| 88 | `testChooseDetailsTextGrowsAtEveryTextSize` | 224 | measured frames at every text size |
| 91 | `testLockScreenCopyCardLeavesThePresetNamePages` | 220 | navigation, and the notice's frames and 44-point target |

Other tests between rank 100 and 500 with no audit or pixel check stay for layout (frames,
targets), gestures (pinch, slide, swipe), the share sheet and files left behind, the search field
and keyboard, navigation, text selection, or the app going to the background. Two check search
words that `SettingsSearchTests` could hold (`testSettingsSearchFindsTheFeedbackRows`,
`testSettingsSearchFindsKeepScreenOn`), but each also checks that choosing the result scrolls
to the row, so they stay whole.

## The 100 longest, and what keeps each

| Rank | Test | iPhone + iPad s | Kept by |
|---:|---|---:|---|
| 1 | `testSettingsPagesHaveNoClippedTextAtTheLargestSize` | 2345 | accessibility audit (`sweepSettingsForClippedText`) |
| 2 | `testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` | 2174 | accessibility audit (`checkOutOfDateLayouts`) |
| 3 | `testSettingsPagesHaveNoClippedTextAtTheDefaultSize` | 1132 | accessibility audit (`sweepSettingsForClippedText`) |
| 4 | `testOverlaysInThemesOverTheirWorstScenes` | 1086 | accessibility audit (`testOverlaysInThemesOverTheirWorstScenes`) |
| 5 | `testHelpAtTheLargestTextSize` | 1015 | accessibility audit (`testHelpAtTheLargestTextSize`) |
| 6 | `testLockScreenCopyNoticeForEachCause` | 937 | accessibility audit (`testLockScreenCopyNoticeForEachCause`) |
| 7 | `testNightBarsInSettings` | 897 | pixels, contrast or a screenshot (`nightBarFindings`) |
| 8 | `testSettingsPagesHaveNoClippedTextSidewaysAtTheLargestSize` | 847 | accessibility audit (`sweepSettingsForClippedText`) |
| 9 | `testSettingsAtTheLargestTextSize` | 807 | accessibility audit (`testSettingsAtTheLargestTextSize`) |
| 10 | `testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode` | 807 | accessibility audit (`testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode`) |
| 11 | `testNoticesAndTrademarksOpenScrollAndPassTheAudit` | 753 | accessibility audit (`testNoticesAndTrademarksOpenScrollAndPassTheAudit`) |
| 12 | `testNightModeSettingsScreensAtTheLargestTextSize` | 742 | accessibility audit (`testNightModeSettingsScreensAtTheLargestTextSize`) |
| 13 | `testSettingsRowsAlignTheirMarksWithTheTitlesFirstLine` | 739 | pixels, contrast or a screenshot (`assertAppearance`) |
| 14 | `testSettingsRootRowsDoNotChange` | 728 | see "The eight without an audit or pixel check" |
| 15 | `testSettingsSwitchesAlignAtTheLargestStandardTextSize` | 672 | pixels, contrast or a screenshot (`assertAppearance`) |
| 16 | `testLockScreenCopyNoticeAtTheLargestTextSize` | 623 | accessibility audit (`testLockScreenCopyNoticeAtTheLargestTextSize`) |
| 17 | `testMatrixPortrait` | 616 | pixels, contrast or a screenshot (`assertNoOverlaps`) |
| 18 | `testAccessibilityFeedbackMentionsTheLevel` | 601 | accessibility audit (`testAccessibilityFeedbackMentionsTheLevel`) |
| 19 | `testMatrixLandscapeLeft` | 555 | pixels, contrast or a screenshot (`assertNoOverlaps`) |
| 20 | `testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy` | 553 | accessibility audit (`testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy`) |
| 21 | `testLiveActivityLayoutsPassAccessibilityAudits` | 514 | accessibility audit (`testLiveActivityLayoutsPassAccessibilityAudits`) |
| 22 | `testFeedbackAtTheLargestTextSize` | 512 | accessibility audit (`testFeedbackAtTheLargestTextSize`) |
| 23 | `testFilesRowsStayDrawnWhileTheirMenusAreOpen` | 501 | pixels, contrast or a screenshot (`assertMenuRowStaysDrawnWhileOpen`) |
| 24 | `testFastShutterNoteLargestTextAndRightToLeft` | 501 | accessibility audit (`testFastShutterNoteLargestTextAndRightToLeft`) |
| 25 | `testSettingsRowsAlignRightToLeft` | 500 | pixels, contrast or a screenshot (`measureSwitchRow`) |
| 26 | `testMeterScaleIsNotMirroredAndNightMode` | 496 | accessibility audit (`testMeterScaleIsNotMirroredAndNightMode`) |
| 27 | `testShowSteadyHintSwitch` | 474 | accessibility audit (`testShowSteadyHintSwitch`) |
| 28 | `testDimAfterRow` | 468 | accessibility audit (`testDimAfterRow`) |
| 29 | `testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize` | 459 | accessibility audit (`testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize`) |
| 30 | `testCompareBarButtonsAreReadable` | 454 | pixels, contrast or a screenshot (`measureCompareBars`) |
| 31 | `testSettingsAtTheLargestTextSizeInTheLightSetting` | 451 | accessibility audit (`testSettingsAtTheLargestTextSizeInTheLightSetting`) |
| 32 | `testNightModeSettingsScreensPassAccessibilityAudits` | 444 | accessibility audit (`testNightModeSettingsScreensPassAccessibilityAudits`) |
| 33 | `testFastShutterPageWithManualControlsOn` | 432 | accessibility audit (`testFastShutterPageWithManualControlsOn`) |
| 34 | `testCopiesRowsAlignTheirMarks` | 419 | pixels, contrast or a screenshot (`assertNoLineIndented`) |
| 35 | `testNoticeFormsOnTheCameraPassAudits` | 413 | accessibility audit (`checkCameraPage`) |
| 36 | `testRateOrReviewAtTheLargestTextSize` | 412 | accessibility audit (`testRateOrReviewAtTheLargestTextSize`) |
| 37 | `testNightBarsInCameraSheets` | 412 | pixels, contrast or a screenshot (`nightBarFindings`) |
| 38 | `testNoticeFailureMarkAndBannerOutlineAreMeasured` | 409 | pixels, contrast or a screenshot (`measureNoticeBanner`) |
| 39 | `testSettingsScreensPassAccessibilityAudits` | 400 | accessibility audit (`testSettingsScreensPassAccessibilityAudits`) |
| 40 | `testSettingsInRightToLeftLayout` | 398 | accessibility audit (`testSettingsInRightToLeftLayout`) |
| 41 | `testSettingsScreensPassAccessibilityAuditsInTheLightSetting` | 397 | accessibility audit (`testSettingsScreensPassAccessibilityAuditsInTheLightSetting`) |
| 42 | `testLevelExplanationSaysItTaps` | 385 | accessibility audit (`testLevelExplanationSaysItTaps`) |
| 43 | `testSettingsPagesHaveNoClippedTextSidewaysAtTheDefaultSize` | 377 | accessibility audit (`sweepSettingsForClippedText`) |
| 44 | `testSettingsRowsAlignAtTheLargestTextSize` | 376 | accessibility audit (`testSettingsRowsAlignAtTheLargestTextSize`) |
| 45 | `testFastShutterRowSaysWhereItIsUsed` | 374 | accessibility audit (`testFastShutterRowSaysWhereItIsUsed`) |
| 46 | `testNightModeSettingsScreensRightToLeft` | 368 | accessibility audit (`testNightModeSettingsScreensRightToLeft`) |
| 47 | `testManualControlsNightMode` | 368 | accessibility audit (`testManualControlsNightMode`) |
| 48 | `testBarButtonsThemesAndNightMode` | 366 | pixels, contrast or a screenshot (`barMark`) |
| 49 | `testWarningsAndStopAreFilledMarksOutsideStandard` | 361 | pixels, contrast or a screenshot (`testWarningsAndStopAreFilledMarksOutsideStandard`) |
| 50 | `testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` | 358 | accessibility audit (`checkMissedAndStoppedSeriesLines`) |
| 51 | `testKeepNightModeAfterAstroSetting` | 352 | accessibility audit (`testKeepNightModeAfterAstroSetting`) |
| 52 | `testHelpControlsPassAudits` | 348 | accessibility audit (`testHelpControlsPassAudits`) |
| 53 | `testLockScreenCopyCardScrollsWithTheList` | 347 | accessibility audit (`testLockScreenCopyCardScrollsWithTheList`) |
| 54 | `testProcessedMarkerOnALensWithoutRAW` | 341 | accessibility audit (`testProcessedMarkerOnALensWithoutRAW`) |
| 55 | `testShootingModesHidesAModeFromTheRow` | 333 | accessibility audit (`testShootingModesHidesAModeFromTheRow`) |
| 56 | `testThemesAreMeasuredOnEveryScreenFirstFour` | 327 | pixels, contrast or a screenshot (`measureThemes`) |
| 57 | `testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft` | 327 | accessibility audit (`testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft`) |
| 58 | `testBuiltFromCommitAtTheLargestTextSize` | 317 | accessibility audit (`testBuiltFromCommitAtTheLargestTextSize`) |
| 59 | `testAssistantAccessTitleGrowsAtEveryTextSize` | 306 | see "The eight without an audit or pixel check" |
| 60 | `testGuidePageNumberGrowsAtEveryTextSize` | 300 | see "The eight without an audit or pixel check" |
| 61 | `testThemesAreMeasuredOnEveryScreenLastFour` | 297 | pixels, contrast or a screenshot (`measureThemes`) |
| 62 | `testShutterSoundRowIsOnByDefaultAndExplainsEachState` | 293 | accessibility audit (`testShutterSoundRowIsOnByDefaultAndExplainsEachState`) |
| 63 | `testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` | 293 | accessibility audit (`testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft`) |
| 64 | `testHelpHomeShowsSearchTheGroupsAndTheAToZ` | 289 | accessibility audit (`testHelpHomeShowsSearchTheGroupsAndTheAToZ`) |
| 65 | `testLockScreenCopyNoticeInNightModeAndRightToLeft` | 284 | accessibility audit (`testLockScreenCopyNoticeInNightModeAndRightToLeft`) |
| 66 | `testViewerColumnLayout` | 281 | accessibility audit (`viewerColumnLayout`) |
| 67 | `testHelpTopicOpenedAsFromAHelpButton` | 277 | accessibility audit (`testHelpTopicOpenedAsFromAHelpButton`) |
| 68 | `testKeepScreenOnRow` | 271 | accessibility audit (`testKeepScreenOnRow`) |
| 69 | `testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` | 268 | accessibility audit (`testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft`) |
| 70 | `testDimAfterRowAtTheLargestTextSizeAndRightToLeft` | 263 | accessibility audit (`testDimAfterRowAtTheLargestTextSizeAndRightToLeft`) |
| 71 | `testButtonTypesPassAccessibilityAudits` | 262 | accessibility audit (`testButtonTypesPassAccessibilityAudits`) |
| 72 | `testIntervalOptionsRowsAndEstimate` | 259 | accessibility audit (`testIntervalOptionsRowsAndEstimate`) |
| 73 | `testSettingsSwitchesAlignInNightMode` | 258 | pixels, contrast or a screenshot (`measureSwitchRow`) |
| 74 | `testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch` | 253 | accessibility audit (`testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch`) |
| 75 | `testCameraRowsKeepTheirGapsAndInsets` | 251 | accessibility audit (`testCameraRowsKeepTheirGapsAndInsets`) |
| 76 | `testSettingsListLearnMoreAtMostThreeInEachGroupAndBackKeepsTheScroll` | 247 | see "The eight without an audit or pixel check" |
| 77 | `testAppearanceColorRowsFollowAThemeChosenInTheSheet` | 247 | accessibility audit (`testAppearanceColorRowsFollowAThemeChosenInTheSheet`) |
| 78 | `testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft` | 244 | accessibility audit (`testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft`) |
| 79 | `testDetailsSwitchTextsGrowAtEveryTextSize` | 243 | see "The eight without an audit or pixel check" |
| 80 | `testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` | 243 | accessibility audit (`testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand`) |
| 81 | `testDisabledButtonTypesMeetTheFloor` | 242 | pixels, contrast or a screenshot (`assertDisabledMeetsTheFloor`) |
| 82 | `testFlashLeavesInBurst` | 241 | accessibility audit (`testFlashLeavesInBurst`) |
| 83 | `testEverySettingsPageHelpOpensItsTopic` | 240 | see "The eight without an audit or pixel check" |
| 84 | `testSettingsRowsAndManualTools` | 240 | accessibility audit (`testSettingsRowsAndManualTools`) |
| 85 | `testKeepReadoutTextGrowsAtEveryTextSize` | 236 | pixels, contrast or a screenshot (`testKeepReadoutTextGrowsAtEveryTextSize`) |
| 86 | `testLastPhotoOpensRowChangesTheTapAtOnce` | 228 | accessibility audit (`testLastPhotoOpensRowChangesTheTapAtOnce`) |
| 87 | `testDetailsSignatureStates` | 228 | accessibility audit (`testDetailsSignatureStates`) |
| 88 | `testChooseDetailsTextGrowsAtEveryTextSize` | 224 | see "The eight without an audit or pixel check" |
| 89 | `testPresetsAndAppearanceTilesAddNoHeight` | 222 | accessibility audit (`testPresetsAndAppearanceTilesAddNoHeight`) |
| 90 | `testDetailsLargestText` | 222 | accessibility audit (`testDetailsLargestText`) |
| 91 | `testLockScreenCopyCardLeavesThePresetNamePages` | 220 | see "The eight without an audit or pixel check" |
| 92 | `testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore` | 220 | accessibility audit (`testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore`) |
| 93 | `testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft` | 219 | accessibility audit (`testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft`) |
| 94 | `testLeavingAstroTurnsNightModeBackOff` | 217 | accessibility audit (`testLeavingAstroTurnsNightModeBackOff`) |
| 95 | `testNightSearchKeptWhenNightModeChanges` | 215 | pixels, contrast or a screenshot (`testNightSearchKeptWhenNightModeChanges`) |
| 96 | `testOverlaySettingsAtTheLargestTextSize` | 214 | accessibility audit (`testOverlaySettingsAtTheLargestTextSize`) |
| 97 | `testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode` | 211 | accessibility audit (`testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode`) |
| 98 | `testComparisonShotShowsBothPicturesAndTheirDetails` | 209 | accessibility audit (`testComparisonShotShowsBothPicturesAndTheirDetails`) |
| 99 | `testGridStyleTextGrowsAtEveryTextSize` | 206 | pixels, contrast or a screenshot (`testGridStyleTextGrowsAtEveryTextSize`) |
| 100 | `testWhenMailDoesNotOpenTheAddressShowsUntilALaterTapOpensIt` | 206 | accessibility audit (`testWhenMailDoesNotOpenTheAddressShowsUntilALaterTapOpensIt`) |
