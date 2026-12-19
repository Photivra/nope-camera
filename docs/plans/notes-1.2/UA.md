# UA: the ten UI tests that become unit tests (issue #273)

Status: **approved by the maintainer on 2026-12-16 and moved the same day**, one commit per test
(see "Moves" below). The spot checks ran on the Mac on 2026-12-17 (see "Spot checks").

## Method

- Every UI test in `scripts/ui-test-shards.txt` (842 lines on `int-1.2.0`, d0917de3) ranked by
  its listed iPhone plus iPad seconds. Every listed time is a CI estimate (twice a local time),
  not a measurement.
- Read from the top down. A test is one of the ten only when every check in it can run without
  the app: a value, string, order, format or state of `NopeCore` or a `NopeUI` model. A test with
  any check that needs the running app stays whole: an accessibility audit, pixels or contrast on
  screen, frames and layout, gestures, sheets and system menus, the system's own views, launch,
  background and App Intent paths, or the view tree itself (which controls are drawn, whether an
  element is a link).
- Helpers were followed: a test that calls an audit or a pixel measurement through a helper (for
  example `auditSettingsScreens`, `sweepSettingsForClippedText`) counts as calling it. The tests
  that call neither were each read by hand.
- Navigation that only reaches a screen (opening Settings, typing a search) is the way to the
  check, not a check. A check that the opened page is scrolled so a row is hittable is a check.

## The ten

Listed seconds are iPhone / iPad CI estimates.

| Rank | Test | Seconds | Its checks | Where the unit test goes |
|---|---|---|---|---|
| 120 | `testKeepScreenOnPresetRoundTrip` (`KeepScreenOnUITests.swift`) | 100 / 111 | Keep Screen On saved in a preset; Factory Defaults turns it off; applying the preset turns it on | `SettingsPresetsTests` (NopeCore): save with it on, Factory Defaults, apply |
| 174 | `testHonestyEntriesInBothForms` (`DeviceFeedbackUITests.swift`) | 89 / 82 | The close-up entry's sentence without and with a close-up ultra wide lens; "macro" finds Honesty | **Needs a small app change:** the sentence is built as a `Text` inside `HonestyScreen`. Moving it to a `String` function the view uses lets `DeviceFeedbackTests` check both forms; "macro" goes to `SettingsSearchTests` |
| 176 | `testPresetsDontChangeShutterSoundAndFactoryDefaultsTurnsItOn` (`ShutterSoundUITests.swift`) | 80 / 91 | A preset saved with the sound on doesn't turn it on; Factory Defaults does; the On explanation | `SettingsPresetsTests` (already has `factoryDefaultsTurnShutterSoundOnAndUndoPutsItBack`; adds the preset case) and `ShutterSoundTests` (the explanation per state) |
| 226 | `testSettingsSearchFindsEveryRootRowByName` (`SettingsUITests.swift`) | 67 / 75 | Search finds seven root rows by their names | `SettingsSearchTests` (already has `everyRowIsFoundByItsOwnTitle`; adds the seven names as typed, prefix match) |
| 293 | `testFactoryDefaultsSetsWhenSharingToAsSavedAndKeepsNeutralFileNames` (`WhenSharingUITests.swift`) | 57 / 62 | Factory Defaults sets When Sharing to As Saved and leaves Neutral File Names (decision 40) | `SettingsPresetsTests` |
| 383 | `testHidingTheModeInUseSwitchesToSingle` (`ShootingModesUITests.swift`) | 55 / 37 | Hiding the selected mode selects Single; the hidden mode leaves the strip | `ShootingModesSettingsTests` / the drive mode model |
| 396 | `testSettingsSearchFindsShowSteadyHint` (`SteadyHintUITests.swift`) | 45 / 45 | "tripod", "steady", "shake", "blur", "hint" find Show Steady Hint | `SettingsSearchTests` |
| 411 | `testFormatNamesTheSavedFileWithRAWOff` (`StatusLineUITests.swift`) | 39 / 48 | The format status value and the viewfinder's spoken format for RAW + HEIF, HEIF, HEIF + JPEG and JPEG with RAW off | `StatusLineTests` / `FormatChip`'s text functions |
| 456 | `testSettingsSearchFindsHowToUse` (`GuideUITests.swift`) | 39 / 40 | "how to use" and "tutorial" find Quick Start, titled Quick Start, and open its row | `SettingsSearchTests` (has `howToUseFindsQuickStart`; adds "tutorial" and the destination) |
| 461 | `testShootingModesStoredChoiceAppliesAtLaunch` (`ShootingModesUITests.swift`) | 49 / 29 | A stored hidden-modes list: Single always shown, Timer and Astro hidden, "4 of 5", each switch's value | `ShootingModesSettingsTests` and `NopeSettingsTests` (decode of the stored list) |

Total listed time of the ten: 570 s on iPhone and 597 s on iPad, about 1% of the suite's listed
60,887 s and 54,736 s. As the plan said, the ten come from far down the list, so the saving is
small.

**Next in line,** if the maintainer rejects one: rank 499, `testSettingsSearchFindsAssistantAccessByKeyword`
(36 / 35 s: "siri" and "shortcuts" find Assistant Access and open its page; `SettingsSearchTests`).

### Each move (issue #273, step 3)

- The unit test covers every check above, in the same commit that removes the UI test and its
  line in `scripts/ui-test-shards.txt`. Coverage stays at 100%.
- Spot check per test: break the value the UI test caught (for example remove `keepScreenOn` from
  the preset's keys, or a search keyword) and show the new unit test fails. Each spot check is
  recorded in the commit message and added to this file.
- None of the ten audits a screen, so no row of `scripts/audit-coverage-baseline.txt` moves.
- What the unit tests can't see: that the drawn switch or row shows the model's value. The other
  UI tests that open these pages (audits, alignment, Night Mode) keep the pages wired.

## Moves

Each move removed the UI test and its line in `scripts/ui-test-shards.txt` in the same commit.
"Existing" means a unit test already made every check, so the move adds none. Spot checks are
listed in each commit and run on the Mac with the full suite; results are recorded here then.

| UI test | Unit tests | App change | Spot check |
|---|---|---|---|
| `testHonestyEntriesInBothForms` | `DeviceFeedbackTests.theCloseUpStatementNamesTheUltraWideLensOnlyWhereItCanFocus`, `.theHonestyResultOpensTheHonestyPage`; existing `searchFindsHonestyForACloseUpWord` | `HonestyScreen.closeUpFocusSentence(closeUpLensLabel:)` | swap its two branches |
| `testKeepScreenOnPresetRoundTrip` | `KeepScreenOnTests.keepScreenOnIsInPresetsAndFactoryDefaultsTurnsItOff` | none | drop `keepsScreenOn` from the preset snapshot |
| `testPresetsDontChangeShutterSoundAndFactoryDefaultsTurnsItOn` | `ShutterSoundTests.theExplanationFollowsTheSwitch`; existing `SettingsPresetsTests.factoryDefaultsTurnShutterSoundOnAndUndoPutsItBack` | `ShutterSoundText.explanation(isOn:)` | return the Off explanation for both states |
| `testSettingsSearchFindsEveryRootRowByName` | `SettingsSearchTests.aRootRowIsFoundByItsName` (7 cases) | none | drop a row from `SettingsSearch.searchable` |
| `testSettingsSearchFindsShowSteadyHint` | existing `ShootingModesSettingsTests.searchFindsTheSwitch` (the same five words) | none | remove "tripod" from the keywords |
| `testShootingModesStoredChoiceAppliesAtLaunch` | `ShootingModesSettingsTests.aStoredChoiceAppliesAtLaunch` | none | make `storable` keep Single |
| `testHidingTheModeInUseSwitchesToSingle` | existing `ShootingModesTests.hidingTheDriveModeInUseSwitchesToSingle`, `.singleIsAlwaysShownAndTheOrderNeverChanges` | none | make `leaveHiddenShootingMode` keep the mode |
| `testFactoryDefaultsSetsWhenSharingToAsSavedAndKeepsNeutralFileNames` | existing `ShareSettingsTests.factoryDefaultsSetsAsSavedAndLeavesNeutralFileNames` | none | make Factory Defaults reset Neutral File Names |
| `testFormatNamesTheSavedFileWithRAWOff` | `StatusLineTests.theViewfinderSaysTheLensAndTheFormat`; existing `theFormatNameNamesTheSavedFiles` | `CameraReadyView.viewfinderSentence(lensName:formatName:)` | swap its placeholders |
| `testSettingsSearchFindsHowToUse` | `SettingsSearchTests.tutorialFindsQuickStartAndTheResultShowsItsRow`; existing `howToUseFindsQuickStart` | none | remove "tutorial" from the keywords |

## Spot checks

Run on 2026-12-17 on the Mac (Xcode 27.3, iPhone 18 Pro Simulator, iOS 27.2), on
`claude/project-thread-trgztg` at 861daa8c. Each value was broken in the working tree only, the
unit test suite named was run with `xcodebuild test -scheme NopeKit-Package -only-testing:<suite>`,
and the change was put back. Every break made the move's unit test fail; none passed.

| UI test moved | Break | Suite run | Failed |
|---|---|---|---|
| `testHonestyEntriesInBothForms` | `closeUpFocusSentence` takes the branch without the lens | `DeviceFeedbackTests` | `theCloseUpStatementNamesTheUltraWideLensOnlyWhereItCanFocus` |
| `testKeepScreenOnPresetRoundTrip` | applying a preset leaves `keepsScreenOn` out | `KeepScreenOnTests` | `keepScreenOnIsInPresetsAndFactoryDefaultsTurnsItOff`, `theSettingIsOffByDefaultAndStored` |
| `testPresetsDontChangeShutterSoundAndFactoryDefaultsTurnsItOn` | `explanation(isOn:)` returns the Off explanation for both states | `ShutterSoundTests` (NopeUI) | `theExplanationFollowsTheSwitch` |
| `testSettingsSearchFindsEveryRootRowByName` | Formats left out of `SettingsSearch.searchable` | `SettingsSearchTests` | `aRootRowIsFoundByItsName` ("Formats"), `fileFormatAbbreviationsFindTheirSettings` |
| `testSettingsSearchFindsShowSteadyHint` | "tripod" removed from the keywords (code and catalog) | `ShootingModesSettingsTests` | `searchFindsTheSwitch` ("tripod") |
| `testShootingModesStoredChoiceAppliesAtLaunch` | `storable` keeps Single | `ShootingModesSettingsTests` | `aStoredChoiceAppliesAtLaunch` |
| `testHidingTheModeInUseSwitchesToSingle` | `switchesToSingle` always false | `ShootingModesTests` | `hidingTheDriveModeInUseSwitchesToSingle` (3 cases) and three more |
| `testFactoryDefaultsSetsWhenSharingToAsSavedAndKeepsNeutralFileNames` | Factory Defaults keeps When Sharing | `ShareSettingsTests` | `factoryDefaultsSetsAsSavedAndLeavesNeutralFileNames`, `undoingFactoryDefaultsBringsWhenSharingBack` |
| (same) | Factory Defaults turns Neutral File Names off | `ShareSettingsTests` | `factoryDefaultsSetsAsSavedAndLeavesNeutralFileNames` (line 189) |
| `testFormatNamesTheSavedFileWithRAWOff` | `viewfinderSentence` swaps its placeholders | `StatusLineTests` | `theViewfinderSaysTheLensAndTheFormat` (4 cases) |
| `testSettingsSearchFindsHowToUse` | "tutorial" removed from the keywords (code and catalog) | `SettingsSearchTests` | `tutorialFindsQuickStartAndTheResultShowsItsRow` |

## Tests read and passed over

Every UI test ranked above the tenth, with the check that keeps it a UI test.

| Rank | Test | Seconds (both) | Kept because |
|---|---|---|---|
| 1 | `testSettingsPagesHaveNoClippedTextAtTheLargestSize` | 2910 | accessibility audit (through `sweepSettingsForClippedText`) |
| 2 | `testShutterSoundAccessibilityRowGrowsAtEveryTextSize` | 2340 | measures each text's frame at nine text sizes (Dynamic Type on screen) |
| 3 | `testSettingsPagesHaveNoClippedTextAtTheDefaultSize` | 1600 | accessibility audit (through `sweepSettingsForClippedText`) |
| 4 | `testSettingsAtTheLargestTextSizeInTheLightSetting` | 1261 | accessibility audit |
| 5 | `testSettingsAtTheLargestTextSize` | 1234 | accessibility audit (through `auditSettingsScreens`) |
| 6 | `testNoticesAndTrademarksOpenScrollAndPassTheAudit` | 1196 | accessibility audit |
| 7 | `testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` | 1143 | accessibility audit (through `checkOutOfDateLayouts`) |
| 8 | `testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode` | 1011 | accessibility audit |
| 9 | `testNightBarsInSettings` | 964 | measures drawn pixels |
| 10 | `testNightModeSettingsScreensAtTheLargestTextSize` | 939 | accessibility audit (through `auditSettingsScreens`) |
| 11 | `testSettingsPagesHaveNoClippedTextSidewaysAtTheLargestSize` | 934 | accessibility audit (through `sweepSettingsForClippedText`) |
| 12 | `testMatrixLandscapeLeft` | 884 | measures drawn pixels (through `runMatrix`) |
| 13 | `testMatrixPortrait` | 816 | measures drawn pixels (through `runMatrix`) |
| 14 | `testFeedbackAtTheLargestTextSize` | 725 | accessibility audit |
| 15 | `testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize` | 698 | accessibility audit |
| 16 | `testFilesRowsStayDrawnWhileTheirMenusAreOpen` | 698 | checks the row stays drawn while the system menu is open over it |
| 17 | `testAccessibilityFeedbackMentionsTheLevel` | 652 | accessibility audit |
| 18 | `testRateOrReviewAtTheLargestTextSize` | 651 | accessibility audit |
| 19 | `testManualControlsNightMode` | 627 | accessibility audit |
| 20 | `testSettingsRootRowsDoNotChange` | 600 | row order is read from the drawn list (frames); the rows are written in the view body, not a model list; on iPad Night Mode moves Settings from the popover to a sheet |
| 21 | `testNightModeSettingsScreensPassAccessibilityAudits` | 533 | accessibility audit (through `auditSettingsScreens`) |
| 22 | `testBuiltFromCommitAtTheLargestTextSize` | 531 | accessibility audit |
| 23 | `testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` | 517 | accessibility audit (through `checkMissedAndStoppedSeriesLines`) |
| 24 | `testShowSteadyHintSwitch` | 506 | accessibility audit |
| 25 | `testCompareBarButtonsAreReadable` | 500 | measures drawn pixels (through `measureCompareBars`) |
| 26 | `testLiveActivityLayoutsPassAccessibilityAudits` | 496 | accessibility audit (through `auditLiveActivityGallery`) |
| 27 | `testSettingsInRightToLeftLayout` | 495 | accessibility audit (through `auditSettingsScreens`) |
| 28 | `testPinchSettingPassesAccessibilityAudits` | 493 | accessibility audit |
| 29 | `testNightBarsInCameraSheets` | 481 | measures drawn pixels |
| 30 | `testSettingsScreensPassAccessibilityAuditsInTheLightSetting` | 475 | accessibility audit (through `auditSettingsScreens`) |
| 31 | `testSettingsScreensPassAccessibilityAudits` | 474 | accessibility audit (through `auditSettingsScreens`) |
| 32 | `testMeterScaleIsNotMirroredAndNightMode` | 464 | accessibility audit |
| 33 | `testSettingsPagesHaveNoClippedTextSidewaysAtTheDefaultSize` | 460 | accessibility audit (through `sweepSettingsForClippedText`) |
| 34 | `testEverySettingsPageHelpOpensItsTopic` | 456 | opens each page and its Help topic through navigation pushes and bar buttons |
| 35 | `testCopiesRowsAlignTheirMarks` | 456 | measures the marks' trailing edges (frames) |
| 36 | `testNightModeSettingsScreensRightToLeft` | 455 | accessibility audit (through `auditSettingsScreens`) |
| 37 | `testWarningsAndStopAreFilledMarksOutsideStandard` | 449 | measures drawn pixels (through `assertThemeContrast`) |
| 38 | `testDimAfterRow` | 438 | accessibility audit |
| 39 | `testProcessedMarkerOnALensWithoutRAW` | 436 | accessibility audit |
| 40 | `testLockScreenCopyCardScrollsWithTheList` | 432 | accessibility audit |
| 41 | `testSettingsRowsAlignAtTheLargestTextSize` | 415 | accessibility audit |
| 42 | `testLockScreenCopyNoticeAtTheLargestTextSize` | 413 | accessibility audit |
| 43 | `testNightSearchKeptWhenNightModeChanges` | 403 | measures drawn pixels |
| 44 | `testFastShutterPageWithManualControlsOn` | 396 | accessibility audit |
| 45 | `testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft` | 395 | accessibility audit |
| 46 | `testHelpHomeShowsSearchTheGroupsAndTheAToZ` | 384 | accessibility audit (through `auditHelp`) |
| 47 | `testLevelExplanationSaysItTaps` | 374 | accessibility audit |
| 48 | `testStopIsTheSameAndStopsEveryMode` | 360 | accessibility audit |
| 49 | `testBarButtonsThemesAndNightMode` | 360 | measures drawn pixels (through `measureBars`) |
| 50 | `testSettingsSearchFindsHonestyByItsNewWords` | 359 | accessibility audit |
| 51 | `testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode` | 355 | accessibility audit |
| 52 | `testHelpAtTheLargestTextSize` | 352 | accessibility audit |
| 53 | `testHelpTopicOpenedAsFromAHelpButton` | 349 | accessibility audit (through `auditHelp`) |
| 54 | `testDisabledButtonTypesMeetTheFloor` | 334 | measures drawn pixels |
| 55 | `testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` | 328 | accessibility audit |
| 56 | `testNightModeSwitchedOnAPushedPageKeepsItsState` | 320 | measures drawn pixels |
| 57 | `testViewerColumnLayout` | 310 | accessibility audit (through `viewerColumnLayout`) |
| 58 | `testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` | 310 | accessibility audit |
| 59 | `testCameraRowsKeepTheirGapsAndInsets` | 303 | accessibility audit |
| 60 | `testProcessedMarkerAndNoteAtTheLargestTextSize` | 300 | accessibility audit |
| 61 | `testViewerScrollingLayoutAtTheLargestTextSize` | 300 | accessibility audit |
| 62 | `testRunningCardAtTheLargestTextSize` | 300 | accessibility audit (through `auditScrollingScreen`) |
| 63 | `testModeOptionsAtTheLargestTextSize` | 300 | accessibility audit |
| 64 | `testLiveActivitySwitchAtTheLargestTextSize` | 300 | accessibility audit |
| 65 | `testButtonTypesPassAccessibilityAudits` | 296 | accessibility audit (through `auditButtonGallery`) |
| 66 | `testHelpControlsPassAudits` | 296 | accessibility audit |
| 67 | `testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` | 296 | accessibility audit |
| 68 | `testFastShutterRowSaysWhereItIsUsed` | 293 | accessibility audit |
| 69 | `testOverlaySettingsAtTheLargestTextSize` | 292 | accessibility audit |
| 70 | `testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy` | 290 | accessibility audit |
| 71 | `testSettingsRowsAlignTheirMarksWithTheTitlesFirstLine` | 289 | measures drawn pixels (through `inLightAndDark`) |
| 72 | `testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch` | 286 | accessibility audit |
| 73 | `testLockScreenCopyNoticeForEachCause` | 283 | accessibility audit |
| 74 | `testDetailsLargestText` | 281 | accessibility audit |
| 75 | `testSettingsSwitchesAlignAtTheLargestStandardTextSize` | 280 | measures drawn pixels (through `inLightAndDark`) |
| 76 | `testKeepReadoutTextGrowsAtEveryTextSize` | 280 | measures the text's frame at each text size |
| 77 | `testKeepNightModeAfterAstroSetting` | 278 | accessibility audit |
| 78 | `testShootingModesHidesAModeFromTheRow` | 274 | accessibility audit |
| 79 | `testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft` | 273 | accessibility audit |
| 80 | `testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` | 267 | accessibility audit |
| 81 | `testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore` | 265 | accessibility audit |
| 82 | `testNoticeFailureMarkAndBannerOutlineAreMeasured` | 264 | measures drawn pixels |
| 83 | `testFlashLeavesInBurst` | 264 | accessibility audit |
| 84 | `testLevelBecomesLevelUnderASheetAndDuringABurst` | 263 | needs the level sensor path under a sheet and a running burst |
| 85 | `testTheAddressStaysAfterAPageOpenedFromAbout` | 263 | navigation from About to a pushed page and back, with the mail address shown |
| 86 | `testLockScreenCopyCardLeavesThePresetNamePages` | 260 | pushes and pops the preset name pages under the Lock Screen copy card |
| 87 | `testWhenSharingInNightModeAtTheLargestTextSizeAndRightToLeft` | 259 | accessibility audit |
| 88 | `testLeavingAstroTurnsNightModeBackOff` | 257 | accessibility audit |
| 89 | `testWhenMailDoesNotOpenTheAddressShowsUntilALaterTapOpensIt` | 256 | accessibility audit |
| 90 | `testDetailsSignatureStates` | 256 | accessibility audit |
| 91 | `testKeepScreenOnRow` | 255 | accessibility audit |
| 92 | `testDetailsInEachPhotoAtTheLargestTextSize` | 254 | accessibility audit |
| 93 | `testComparisonShotShowsBothPicturesAndTheirDetails` | 250 | accessibility audit |
| 94 | `testPhotosCouldNotBeOpenedInsidePhotoDetails` | 250 | accessibility audit |
| 95 | `testOverlaysInThemesOverTheirWorstScenes` | 249 | accessibility audit |
| 96 | `testFocusBracketPausesAndContinues` | 246 | a running focus bracket capture, paused by the system |
| 97 | `testAssistantAccessPageAtTheLargestTextSize` | 244 | accessibility audit |
| 98 | `testPhotoSizeIsDimmedWithItsReasonDuringACountdown` | 242 | accessibility audit |
| 99 | `testDimAfterRowAtTheLargestTextSizeAndRightToLeft` | 241 | accessibility audit |
| 100 | `testTimerAndBurstAreRememberedAfterARelaunch` | 240 | accessibility audit |
| 101 | `testNightBarsInCompare` | 240 | measures drawn pixels |
| 102 | `testBarButtonsLightAndDark` | 240 | measures drawn pixels (through `measureBars`) |
| 103 | `testRateOrReviewInNightModeIsAllRed` | 236 | accessibility audit |
| 104 | `testNoticeFormsOnTheCameraPassAudits` | 236 | accessibility audit (through `checkCameraPage`) |
| 105 | `testLensControlsAreDisabledDuringAnIntervalSeries` | 234 | accessibility audit |
| 106 | `testChooseDetailsTextGrowsAtEveryTextSize` | 231 | measures text frames at each text size |
| 107 | `testHelpAToZListsEveryEntryWithItsPlace` | 231 | accessibility audit |
| 108 | `testGridStyleTextGrowsAtEveryTextSize` | 230 | measures text frames at each text size |
| 109 | `testAstroAtTheLargestTextSizeAndRightToLeft` | 229 | accessibility audit |
| 110 | `testAssistantAccessTitleGrowsAtEveryTextSize` | 225 | measures the title's frame at each text size |
| 111 | `testAppearanceColorRowsFollowAThemeChosenInTheSheet` | 223 | accessibility audit |
| 112 | `testShootingModesAtTheLargestTextSizeAndRightToLeft` | 220 | accessibility audit |
| 113 | `testRateOrReviewRightToLeft` | 218 | accessibility audit |
| 114 | `testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft` | 218 | accessibility audit |
| 115 | `testShutterSoundRowIsOnByDefaultAndExplainsEachState` | 216 | accessibility audit |
| 116 | `testSettingsRedesignAtTheLargestTextSize` | 216 | accessibility audit |
| 117 | `testLightMeterAtTheLargestTextSize` | 215 | accessibility audit |
| 118 | `testShowControlsIsReadableInEveryTheme` | 214 | measures drawn pixels |
| 119 | `testFeedbackInNightModeIsAllRed` | 213 | accessibility audit |
| 121 | `testSettingsRowsAtTheLargestTextSize` | 210 | accessibility audit |
| 122 | `testTheFormatStatusNeverLiesOnTheLegend` | 210 | measures overlap of the status and the legend (frames) |
| 123 | `testTargetsOfAppearanceAPresetAndTheComparison` | 210 | measures touch target sizes (frames) |
| 124 | `testShutterSoundRowAtTheLargestTextSizeAndRightToLeft` | 208 | accessibility audit |
| 125 | `testRateOrReviewIsALinkLastOnAbout` | 208 | accessibility audit |
| 126 | `testProcessedMarkerAndNoteInTheDarkSettingAndNightMode` | 208 | accessibility audit |
| 127 | `testPresetsSaveApplyUndoRenameAndDelete` | 207 | accessibility audit |
| 128 | `testTheAccessibilityPageExplainsTheFade` | 203 | accessibility audit |
| 129 | `testFastShutterSettingPassesAudits` | 203 | accessibility audit |
| 130 | `testLeavingAstroAtTheLargestTextSizeAndRightToLeft` | 201 | accessibility audit |
| 131 | `testShutterSoundHonestyEntryIsLastInWhatIOSMayStillDo` | 201 | accessibility audit |
| 132 | `testPhotosCouldNotBeOpenedInsidePhotoDetailsAtTheLargestTextSizeRightToLeft` | 200 | accessibility audit |
| 133 | `testPhotosCouldNotBeOpenedInsidePhotoDetailsInAThemeIsAFilledMark` | 200 | accessibility audit |
| 134 | `testManualToolsLargestTextSizeAndNightMode` | 200 | accessibility audit (through `auditManualToolsWithItsDisabledRow`) |
| 135 | `testNoPauseDuringABurstOrItsSaves` | 199 | idle pause timing during a capture and its saves |
| 136 | `testShareFileNameIsNotHyphenatedAtTheLargestTextSize` | 196 | text layout at the largest size (line breaks) |
| 137 | `testViewerFailureWhileOpen` | 195 | accessibility audit |
| 138 | `testGuideOpensFromSettingsAndNotFromAbout` | 193 | accessibility audit |
| 139 | `testPinchSettingRowMenuAndSearch` | 192 | accessibility audit |
| 140 | `testFeedbackRightToLeft` | 192 | accessibility audit |
| 141 | `testCompareDividerTrackFollowsTheAppearance` | 190 | measures drawn pixels (through `commonColor`) |
| 142 | `testDetailsDisclosureRows` | 189 | accessibility audit |
| 143 | `testDetailsGroupsInOrder` | 188 | accessibility audit |
| 144 | `testFullAutoMeteringAtTheLargestTextSizeNightModeAndRightToLeft` | 188 | accessibility audit |
| 145 | `testHelpTaskTopicHasStepsRelatedAndOpenInSettings` | 187 | accessibility audit (through `auditHelp`) |
| 146 | `testSpotInNightModeAndAtTheLargestTextSize` | 186 | accessibility audit |
| 147 | `testGuideHasNinePagesAndOpenAnswersTheCard` | 186 | accessibility audit |
| 148 | `testIntervalStopAfterTimeSettings` | 186 | accessibility audit |
| 149 | `testNoPauseWhileTheLightMeterIsOpen` | 185 | idle pause timing with a sheet open |
| 150 | `testRateOrReviewIsHiddenWithoutAnAppStoreID` | 184 | measures drawn pixels |
| 151 | `testAstroFramesPauseWhenLeavingAndContinueOnReturn` | 184 | accessibility audit |
| 152 | `testFileOptionsChangeAndRestore` | 184 | accessibility audit |
| 153 | `testNoPauseWhileCompareIsOpen` | 182 | idle pause timing with Compare open |
| 154 | `testIntervalSettingsSayEachPhotoStartsOneIntervalAfterTheLast` | 181 | accessibility audit |
| 155 | `testViewerReleasedPreviewLayout` | 180 | accessibility audit |
| 156 | `testSelfTimerDelaysAreChosenThroughTheCard` | 180 | accessibility audit |
| 157 | `testRunningCardSideways` | 180 | accessibility audit |
| 158 | `testQuickStartLastPageInNightModeRightToLeft` | 180 | accessibility audit |
| 159 | `testPhotosAccessDeniedAtTheLargestTextSize` | 180 | accessibility audit (through `auditScrollingScreen`) |
| 160 | `testBurstSpeedsAreChosenThroughTheCard` | 180 | accessibility audit |
| 161 | `testHelpSearchFindsTopicsAndSettings` | 180 | accessibility audit (through `auditHelp`) |
| 162 | `testPhotosCouldNotBeOpenedInsidePhotoDetailsInNightModeIsRed` | 179 | accessibility audit |
| 163 | `testShowProcessedMarkerSwitch` | 179 | accessibility audit |
| 164 | `testThreePillsAndMore` | 179 | accessibility audit |
| 165 | `testNightBarsRightToLeftAndLargestText` | 178 | measures drawn pixels |
| 166 | `testThemesAreMeasuredOnEveryScreenFirstFour` | 178 | measures drawn pixels (through `measureThemes`) |
| 167 | `testAstroHelperIsRedOnBlackAndSetsUpTheFrames` | 177 | accessibility audit |
| 168 | `testKeepScreenOnDimsAndBrightens` | 177 | accessibility audit |
| 169 | `testIntervalOptionsRowsAndEstimate` | 177 | accessibility audit |
| 170 | `testPinchDoesNothingWithAstroQOrADialOpen` | 176 | pinch gesture |
| 171 | `testViewerCloseIsWhereLastPhotoWas` | 175 | accessibility audit |
| 172 | `testLockScreenCopyNoticeInNightModeAndRightToLeft` | 174 | accessibility audit |
| 173 | `testKeepScreenOnNotUsedUnderASheet` | 173 | idle and Keep Screen On with a sheet open |
| 175 | `testTheAddressGoesWhenAboutIsClosed` | 171 | navigation: closing About clears the address |
| 177 | `testBurstStartButtonRunsAndStops` | 169 | a burst capture runs and stops |
| 178 | `testSheetHelpOpensASheetAndDoneReturnsToTheSheet` | 168 | accessibility audit (through `openSheetHelp`) |
| 179 | `testSettingsRowsAndManualTools` | 168 | accessibility audit |
| 180 | `testDetailsRightToLeft` | 166 | accessibility audit |
| 181 | `testShootingModesRowWithOneAndThreeModes` | 165 | accessibility audit |
| 182 | `testAstroCardsCoverage` | 164 | accessibility audit |
| 183 | `testUseTheWholeRangePassesTheAuditInEveryForm` | 163 | accessibility audit |
| 184 | `testHelpReferenceAndProblemTopics` | 162 | accessibility audit (through `auditHelp`) |
| 185 | `testATapInSpotMovesTheSpotAndTheReading` | 161 | accessibility audit (through `pageAudit`) |
| 186 | `testGuideAtTheLargestTextSize` | 161 | accessibility audit |
| 187 | `testAskEachTimeOffersBothWithNeitherChosen` | 161 | accessibility audit |
| 188 | `testBuiltFromCommitLinksTheCommit` | 159 | accessibility audit |
| 189 | `testABurstHeldPastItsLimitSavesFiftyAndTheLiftTakesNone` | 159 | touch held past the burst limit |
| 190 | `testBuiltFromCommitRightToLeft` | 159 | accessibility audit |
| 191 | `testLightMeterTileOpensTheLightMeter` | 158 | accessibility audit |
| 192 | `testCloseUpLeavesWhileFocusIsSetByHandAtTheLargestTextSize` | 156 | accessibility audit |
| 193 | `testEveryTagHelpOpensItsTopic` | 156 | accessibility audit (through `openHelpTopic`) |
| 194 | `testPillsStayClearOfTheReadoutAndOfQ` | 154 | measures overlap (frames) |
| 195 | `testBurstNightModeIsAllRed` | 152 | accessibility audit |
| 196 | `testTheShutterSoundSwitchChangesTheCapture` | 152 | a capture with the system shutter sound setting |
| 197 | `testCompareSavedStatusShowsUnderTheControls` | 151 | layout under the controls (frames) |
| 198 | `testOverlaySettingsAndManualTools` | 151 | accessibility audit |
| 199 | `testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` | 151 | accessibility audit |
| 200 | `testMatrixLandscapeRight` | 150 | measures drawn pixels (through `runMatrix`) |
| 201 | `testHelpSearchIsGoneWhenItsPageLeaves` | 150 | navigation: Help search leaves with its page |
| 202 | `testBurstRunsUntilStoppedAndSavesEachFrame` | 149 | accessibility audit |
| 203 | `testSettingsListLearnMoreAtMostThreeInEachGroupAndBackKeepsTheScroll` | 148 | measures drawn pixels |
| 204 | `testHelpRowsSearchAndTheGuideOpenHelp` | 148 | navigation between Settings, Help and the Guide |
| 205 | `testTheFullCommitCanBeSelected` | 148 | system text selection |
| 206 | `testTheSizePageClosesWhenASeriesStartsAndReturnsAfterIt` | 147 | navigation: a page closes when a series starts |
| 207 | `testPresetsAndAppearanceTilesAddNoHeight` | 147 | accessibility audit |
| 208 | `testDeniedAndUnavailableScreens` | 146 | accessibility audit |
| 209 | `testPinchLabelPassesAccessibilityAudits` | 146 | accessibility audit |
| 210 | `testMatrixPurpleAndYellowTheme` | 146 | measures drawn pixels (through `runMatrix`) |
| 211 | `testEveryTagNightSearchField` | 145 | accessibility audit |
| 212 | `testBuiltFromCommitInNightModeIsAllRed` | 145 | accessibility audit |
| 213 | `testWhenSharingRowAndPageOfferThreeChoices` | 145 | accessibility audit |
| 214 | `testSettingsSearchFindsWhenSharingAndNeutralFileNames` | 145 | accessibility audit |
| 215 | `testViewerStatusForProcessedAndUnsigned` | 145 | accessibility audit |
| 216 | `testTheCameraPausedMessageAtTheLargestTextSizeInNightModeAndRightToLeft` | 145 | accessibility audit |
| 217 | `testNeutralFileNamesIsOffAndStaysWithRemoveAllOptionalDetails` | 144 | accessibility audit |
| 218 | `testHonestyLimitsEntriesAreThereInOrder` | 144 | accessibility audit |
| 219 | `testPinchRowStaysDrawnWhileItsMenuIsOpen` | 144 | row drawn while its system menu is open |
| 220 | `testPinchDoesNothingDuringACountdownBurstOrIntervalSeries` | 144 | pinch gesture |
| 221 | `testPhotosCouldNotBeOpenedInTheViewerAndOnTheCamera` | 144 | accessibility audit |
| 222 | `testManualToolsPickerRowsAtTheLargestStandardTextSize` | 144 | row layout at a text size (frames) |
| 223 | `testAppearanceTileOpensTheSheetAndEveryThemeCanBeChosen` | 143 | accessibility audit |
| 224 | `testPresetsSaveAndApplyTheLook` | 142 | measures drawn pixels (through `assertSettingsRow`) |
| 225 | `testGuideLinksOpenSettingsAtTheirPages` | 142 | navigation from the Guide into Settings pages |
| 227 | `testWarningChips` | 142 | accessibility audit |
| 228 | `testCompareViewAtTheLargestTextSizeAndRightToLeft` | 141 | accessibility audit |
| 229 | `testTheLockScreenCameraSettingsHaveNoHelp` | 140 | checks that no Help control is drawn on any page of the Lock Screen camera (view tree), with the Guide's page control |
| 230 | `testLastPhotoOpensRowChangesTheTapAtOnce` | 140 | accessibility audit |
| 231 | `testSettingsSearchFindsTheFeedbackRows` | 140 | after the search, checks the opened About page is scrolled so the row is hittable |
| 232 | `testBurstCardShowsCountAndStops` | 140 | a burst capture and its card |
| 233 | `testMatrixExtraLargeText` | 140 | measures drawn pixels (through `runMatrix`) |
| 234 | `testTheCopyrightLineEndsTheFirstSection` | 139 | accessibility audit |
| 235 | `testBuiltFromCommitNotRecorded` | 139 | accessibility audit |
| 236 | `testBurstRightToLeft` | 139 | accessibility audit |
| 237 | `testLockScreenCopyNoNoticeAfterAConfirmedChange` | 139 | the Lock Screen copy hand-off at launch and on a change |
| 238 | `testBuiltFromCommitWithUncommittedChanges` | 137 | accessibility audit |
| 239 | `testNightSearchCancelAndClear` | 136 | measures drawn pixels |
| 240 | `testPrivacyPolicyIsAnHTTPSLink` | 136 | checks the element is a link (SwiftUI `Link`), which only the drawn view shows |
| 241 | `testMatrixLargestText` | 136 | measures drawn pixels (through `runMatrix`) |
| 242 | `testFocusBracketAtTheLargestTextSize` | 135 | accessibility audit |
| 243 | `testMatrixNightMode` | 134 | measures drawn pixels (through `runMatrix`) |
| 244 | `testUpLevelBecomesLevel` | 134 | accessibility audit |
| 245 | `testSpotInFullAutoFromQuickMenu` | 134 | accessibility audit (through `pageAudit`) |
| 246 | `testDetailsEveryTagPage` | 133 | accessibility audit |
| 247 | `testShowControlsFitsAtEveryTextSize` | 133 | accessibility audit |
| 248 | `testShareStepAndSummaryLearnMore` | 132 | accessibility audit (through `openHelpTopic`) |
| 249 | `testSettingsSearchFindsShutterSoundAndItsHonestyEntry` | 132 | accessibility audit |
| 250 | `testMatrixRightToLeft` | 132 | measures drawn pixels (through `runMatrix`) |
| 251 | `testCopiesPageAtTheLargestTextSize` | 131 | accessibility audit |
| 252 | `testMatrixWhiteTheme` | 130 | measures drawn pixels (through `runMatrix`) |
| 253 | `testOnlyTheAppForgetsThatAstroTurnedNightModeOn` | 129 | accessibility audit |
| 254 | `testPreviewRowAtTheLargestTextSize` | 128 | accessibility audit |
| 255 | `testManualDialForEachControl` | 128 | accessibility audit |
| 256 | `testIntervalStartDelayCountsDownBeforeTheFirstPhoto` | 128 | accessibility audit |
| 257 | `testLevelBecomesLevel` | 127 | accessibility audit |
| 258 | `testFlatLevelBecomesLevel` | 127 | accessibility audit |
| 259 | `testAstroFramesShowProgressAndStop` | 126 | accessibility audit |
| 260 | `testViewerFallbackWhenPreviewReleased` | 126 | accessibility audit |
| 261 | `testNightModeOverAThemeEqualsNightModeOverStandard` | 126 | measures drawn pixels (through `screenBelowTheStatusBar`) |
| 262 | `testLockScreenNoticeLearnMore` | 125 | accessibility audit (through `auditHelpTopic`) |
| 263 | `testAnUpperCaseCommitIsNotRecorded` | 125 | checks the commit row is not a link and which rows are drawn |
| 264 | `testAPhotoNotConfirmedInTimeSaysSoAndFreesTheNextRequest` | 125 | an App Intent request through the running app, with a timeout |
| 265 | `testAppearanceColorRowsFollowWhiteAfterStandardInASheetOpenedUnderGreen` | 125 | accessibility audit |
| 266 | `testAnActionThatRanIsShownOnTheCameraAndListed` | 124 | accessibility audit |
| 267 | `testDetailsHiddenInAppSwitcher` | 124 | measures drawn pixels (through `scrollDetails`) |
| 268 | `testSourceCodeIsAnHTTPSLink` | 124 | checks the element is a link (SwiftUI `Link`), which only the drawn view shows |
| 269 | `testFirstStartAtTheLargestTextSizeAndRightToLeft` | 124 | accessibility audit |
| 270 | `testPinchRowAlignsWithTheChevrons` | 123 | measures alignment (frames) |
| 271 | `testSettingsRowsAlignRightToLeft` | 123 | measures alignment right to left (frames) |
| 272 | `testWhiteThemePassesTheAudits` | 122 | accessibility audit (through `auditThemedScreens`) |
| 273 | `testStorageAndBatteryWarnings` | 122 | accessibility audit |
| 274 | `testAsSavedConfirmsAFileThatHoldsItsLocation` | 121 | the system share confirmation dialog |
| 275 | `testTheFilledStopIsMeasuredInNightMode` | 120 | measures drawn pixels (through `assertThemeContrast`) |
| 276 | `testSettingsSwitchesAlignInNightMode` | 120 | measures switch alignment in Night Mode (frames) |
| 277 | `testSetAllControlsToAuto` | 120 | accessibility audit (through `auditManualToolsWithItsDisabledRow`) |
| 278 | `testReadoutWidthsHoldWhenAControlMovesAndTheLensChanges` | 120 | accessibility audit |
| 279 | `testReadoutWidthsHoldSidewaysOrInLandscape` | 120 | accessibility audit |
| 280 | `testReadoutWidthsHoldInNightMode` | 120 | accessibility audit |
| 281 | `testReadoutWidthsHoldInChangingLight` | 120 | accessibility audit |
| 282 | `testReadoutListAtTheLargestTextSizeInChangingLight` | 120 | accessibility audit (through `auditScrollingScreen`) |
| 283 | `testQuickStartOpenHelpFromTheCameraOpensHelpsHome` | 120 | accessibility audit |
| 284 | `testProcessedMarkerSwitchHidesOnlyTheMarker` | 120 | accessibility audit |
| 285 | `testOptionsSheetsCloseWhenTheModeChangesElsewhere` | 120 | accessibility audit |
| 286 | `testModeCardSharesTheSwitchsEdges` | 120 | accessibility audit |
| 287 | `testLastPhotoOpensAtTheLargestTextSize` | 120 | accessibility audit |
| 288 | `testFormatSheetOpensSettings` | 120 | accessibility audit |
| 289 | `testFilesMenusKeepTheirDefaultsAndChooseByName` | 120 | checks the row has one button, the menu's (accessibility tree); also changes with #291 |
| 290 | `testAShareAtTheChoiceEndsWhenTheAppGoesToTheBackground` | 120 | a share ended by the app going to the background |
| 291 | `testAppearanceColorRowsFollowACustomColorPickedInTheSheet` | 120 | accessibility audit |
| 292 | `testShutterSoundHasNoRowWhereTheSystemRequiresIt` | 120 | accessibility audit |
| 294 | `testProcessedMarkerAndNote` | 119 | accessibility audit |
| 295 | `testEachZebraLevel` | 118 | accessibility audit |
| 296 | `testHotPinkThemePassesTheAudits` | 117 | accessibility audit (through `auditThemedScreens`) |
| 297 | `testSettingsSearchFieldScrollsAwaySidewaysAtTheLargestSize` | 116 | layout sideways at the largest size |
| 298 | `testPrivacyCoverHidesTheComparison` | 116 | the privacy cover drawn when the app leaves the foreground |
| 299 | `testNoticeFormsInSettingsPassAudits` | 116 | accessibility audit (through `checkSettingsPage`) |
| 300 | `testQuickTilesStayFixedWhenHeldDraggedOrSwiped` | 116 | held, dragged and swiped gestures on Q |
| 301 | `testCameraColumnGivesTheShutterRoom` | 116 | accessibility audit (through `checkColumnShutterRoom`) |
| 302 | `testASlideToTheEndOfTheModeRowBringsInAndSelectsTheLastMode` | 115 | slide gesture on the mode row |
| 303 | `testDisabledPhotoFormatRowsMeetTheFloor` | 114 | measures drawn pixels |
| 304 | `testSeveralPhotosNotSavedAreReportedOnce` | 114 | accessibility audit |
| 305 | `testUseTheWholeRangeIsSelectedNotDimmed` | 114 | accessibility audit |
| 306 | `testTheHintStaysUntilCloseOrTheNextAction` | 113 | a Siri request's hint, kept past a timer |
| 307 | `testSignEachPhotoExplanationSaysCryptographic` | 113 | accessibility audit |
| 308 | `testDisabledLensesMeetTheFloorDuringACountdown` | 112 | measures drawn pixels |
| 309 | `testTheAstroCardSaysWhenTheFramesFinished` | 112 | accessibility audit |
| 310 | `testStartDelayRowMeetsTheDisabledFloorWhileASeriesRuns` | 112 | measures drawn pixels |
| 311 | `testTheNextPhotoIsTakenWhileTheLastSaves` | 112 | accessibility audit |
| 312 | `testPrivacyCoverHidesPhotoDetails` | 112 | the privacy cover drawn when the app leaves the foreground |
| 313 | `testSelfTimerAtTheLargestTextSizeAndRightToLeft` | 111 | accessibility audit |
| 314 | `testNightSearchFieldIsRed` | 111 | accessibility audit |
| 315 | `testOpenPhotosIsNotOfferedWhereItCantBeUsed` | 111 | the Lock Screen camera launch and a countdown capture |
| 316 | `testCopySizeInFileOptions` | 111 | accessibility audit |
| 317 | `testHelpPicturesShowOpenAndFallBackToTheirText` | 111 | accessibility audit (through `auditHelp`) |
| 318 | `testACopyThatCantBeMadeOrCheckedSharesNothing` | 109 | accessibility audit |
| 319 | `testPinchDoesNothingOnTheFrontCameraOrWithOneRearLens` | 108 | pinch gesture |
| 320 | `testPhotoSheetsHelp` | 108 | accessibility audit (through `openSheetHelp`) |
| 321 | `testGuideOpenHelpOpensHelpAfterTheGuideCloses` | 108 | sheet sequence: the Guide closes, then Help opens |
| 322 | `testFastShutterNoteLargestTextAndRightToLeft` | 108 | accessibility audit |
| 323 | `testPrivacyCoverHidesTheViewer` | 108 | the privacy cover drawn when the app leaves the foreground |
| 324 | `testSteadyHintGivesWayToAstroAndDoesNotLinger` | 107 | accessibility audit |
| 325 | `testKeepScreenOnNotUsedWhileBatteryLowShows` | 107 | accessibility audit |
| 326 | `testHelpRightToLeft` | 107 | accessibility audit (through `auditHelp`) |
| 327 | `testFirstStartIndicatorEndsAndStaysGone` | 106 | measures drawn pixels |
| 328 | `testCameraAccessScreensLearnMore` | 106 | accessibility audit (through `openHelpTopic`) |
| 329 | `testAHeldReadingTakesNoTaps` | 106 | accessibility audit (through `pageAudit`) |
| 330 | `testViewerZoomShowsPreviewHint` | 106 | accessibility audit |
| 331 | `testTheCountedSpotAtTheLargestTextSize` | 106 | accessibility audit (through `auditScrollingScreen`) |
| 332 | `testAThemeChosenInNightModeShowsWhenNightModeGoesOff` | 106 | measures drawn pixels |
| 333 | `testDimAfterRowStaysDrawnWhileItsMenuIsOpen` | 106 | row drawn while its system menu is open |
| 334 | `testTheSpotSaysSavedOnlyAfterTheSave` | 105 | accessibility audit |
| 335 | `testTimerDelayMenu` | 105 | accessibility audit |
| 336 | `testOpenPhotosAtTheLargestTextSizeRightToLeftAndInNightMode` | 105 | accessibility audit |
| 337 | `testDeletePresetAsksFirst` | 105 | accessibility audit |
| 338 | `testViewerOnIPad` | 105 | accessibility audit |
| 339 | `testTheAstroCardSaysWhyTheFramesStopped` | 104 | accessibility audit |
| 340 | `testPinnedReadoutStaysInCleanView` | 104 | accessibility audit |
| 341 | `testSettingsPagesLearnMoreOpenTheirTopics` | 104 | navigation pushes to Help topics |
| 342 | `testEveryManualControlIsSettableInLandscapeAtTheLargestTextSize` | 104 | landscape layout at the largest size |
| 343 | `testFocusBracketViewerAndDetails` | 103 | accessibility audit |
| 344 | `testProcessedMarkerAndNoteRightToLeft` | 103 | accessibility audit |
| 345 | `testViewerPagesThroughSessionPhotos` | 102 | accessibility audit |
| 346 | `testFarFocusNeedsManualControlsAndShowsAPill` | 102 | accessibility audit |
| 347 | `testSettingsRedesignInNightMode` | 101 | accessibility audit |
| 348 | `testBurstLargestText` | 101 | accessibility audit (through `auditScrollingScreen`) |
| 349 | `testWithoutOptionalDetailsShowsTheSummaryAndSharesTheCopy` | 101 | accessibility audit |
| 350 | `testPressingADisabledLensDuringTheCountdownChangesNothing` | 101 | a press during a countdown capture |
| 351 | `testTheCountedSpotInNightModeIsAllRed` | 101 | accessibility audit |
| 352 | `testSettingsSearchFindsDimAfter` | 101 | accessibility audit |
| 353 | `testFocusNotOfferedWithoutManualFocus` | 101 | accessibility audit |
| 354 | `testViewerRowLayoutOnIPhone` | 100 | accessibility audit |
| 355 | `testOneFrontCameraShowsTheRearLensButtons` | 100 | accessibility audit |
| 356 | `testQuickMenuLargestText` | 100 | accessibility audit |
| 357 | `testTheCountedSpotRightToLeft` | 100 | accessibility audit |
| 358 | `testTheSavingSpotInNightModeIsAllRed` | 100 | accessibility audit |
| 359 | `testCopiesPageWithRAWOnly` | 100 | accessibility audit |
| 360 | `testDetailsEveryTagShowsHiddenValues` | 99 | accessibility audit |
| 361 | `testFocusBracketNightMode` | 99 | accessibility audit |
| 362 | `testHelpInTheDarkAppearance` | 99 | accessibility audit (through `auditHelp`) |
| 363 | `testLocationStatesAtTheLargestTextSize` | 98 | accessibility audit |
| 364 | `testMakingTheCopyShowsProgressWithContinueUnavailable` | 98 | accessibility audit |
| 365 | `testTheAstroSwitchIsDisabledWhileTheFramesRun` | 98 | accessibility audit |
| 366 | `testLandscapeKeepsTheLayoutAndTurnsTheIcons` | 98 | accessibility audit |
| 367 | `testFocusBracketRunsAndStops` | 98 | accessibility audit |
| 368 | `testTheSavingSpotRightToLeft` | 97 | accessibility audit |
| 369 | `testASinglePhotoWithoutAPreviewShowsTheNeutralTile` | 96 | accessibility audit |
| 370 | `testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus` | 96 | accessibility audit |
| 371 | `testLiveActivitySwitchIsOffByDefaultAndTurnsOn` | 96 | accessibility audit |
| 372 | `testAppearanceCustomColorsAndClosing` | 96 | accessibility audit |
| 373 | `testLockScreenCopyNoticeGoesAfterTryAgainConfirms` | 96 | the Lock Screen copy hand-off with Try Again |
| 374 | `testCameraRowsShareTheSpareHeight` | 95 | accessibility audit |
| 375 | `testPresetsAtTheLargestTextSize` | 95 | accessibility audit |
| 376 | `testViewerNewPhotoWhileOpen` | 95 | accessibility audit |
| 377 | `testIntervalShootingFromTheDriveMenuInFullAuto` | 95 | accessibility audit |
| 378 | `testTheSavingSpotAtTheLargestTextSize` | 95 | accessibility audit (through `auditScrollingScreen`) |
| 379 | `testLockScreenCopyNoticeStaysWhenSettingsIsOpenedAgainAndAboveSearch` | 95 | accessibility audit |
| 380 | `testShutterSoundRowInNightMode` | 95 | accessibility audit |
| 381 | `testSelfTimerCountsDownAndCanBeCancelled` | 94 | accessibility audit |
| 382 | `testMagnifierEnlargesTheNaturalAndTheRedNightViewfinder` | 93 | accessibility audit |
| 384 | `testGridAndLevelFromTheQuickControls` | 92 | accessibility audit |
| 385 | `testTwoFrontLensesShowOnlyOnTheFrontCamera` | 92 | accessibility audit |
| 386 | `testViewerNightModeIsAllRed` | 92 | accessibility audit |
| 387 | `testQuickMenuListFootIsAGroupOfItsOwn` | 91 | accessibility audit |
| 388 | `testPresetNoticesAreNoteLines` | 91 | accessibility audit |
| 389 | `testFocusBracketRightToLeft` | 91 | accessibility audit |
| 390 | `testDetailsNightModeIsAllRed` | 91 | accessibility audit |
| 391 | `testFastShutterNoteNightModeIsAllRed` | 91 | accessibility audit |
| 392 | `testDetailsLocationHiddenUntilShown` | 90 | accessibility audit |
| 393 | `testTheAstroSwitchReplacesTheIntervalRows` | 90 | accessibility audit |
| 394 | `testNightStatusLabelForms` | 90 | also checks the system status bar is hidden |
| 395 | `testTimerCardCountsDown` | 90 | accessibility audit |
| 397 | `testExposureModesAndFixedAperture` | 90 | accessibility audit |
| 398 | `testQuickMenuLongLanguage` | 90 | accessibility audit |
| 399 | `testLensRowsAreDisabledDuringAnIntervalSeriesAtTheLargestTextSize` | 89 | accessibility audit (through `auditScrollingScreen`) |
| 400 | `testSettingsAndPresetsFollowTheLightSetting` | 89 | measures drawn pixels (through `assertAppearance`) |
| 401 | `testASiriRequestResumesThePausedCameraAndTakesThePhoto` | 89 | a Siri request through the running app |
| 402 | `testLightStaysOnWhileTakingPhotosAndTurnsOffFromItsPill` | 89 | accessibility audit |
| 403 | `testFastShutterLeavesCameraWithManualControlsOn` | 89 | accessibility audit |
| 404 | `testAppearanceInNightMode` | 89 | accessibility audit |
| 405 | `testSwitchCameraTakesTheFrontCameraBesideTheDisplay` | 88 | the iPhone Duo display launch path |
| 406 | `testDisabledContinueMeetsTheFloorBeforeAChoice` | 88 | measures drawn pixels |
| 407 | `testNightModeCameraWithPhotoWarningAndLight` | 88 | accessibility audit |
| 408 | `testWarningExplanationLearnMore` | 88 | accessibility audit (through `openHelpTopic`) |
| 409 | `testTheNotSavedMarkOnTheNeutralTileKeepsItsContrastInEachTheme` | 87 | measures drawn pixels |
| 410 | `testLastPhotoDetailsListWhatWasSaved` | 87 | accessibility audit |
| 412 | `testAppearanceAtTheLargestTextSize` | 86 | accessibility audit |
| 413 | `testLegendOppositeTheHistogramRightToLeft` | 86 | accessibility audit |
| 414 | `testFocusBracketEndCards` | 86 | accessibility audit |
| 415 | `testAssistantAccessPageInNightModeIsAllRed` | 85 | accessibility audit |
| 416 | `testControlGridPanelAndAllAuto` | 85 | accessibility audit |
| 417 | `testIntervalSheetAtTheLargestTextSizeAndRightToLeft` | 85 | accessibility audit |
| 418 | `testVoiceOverReadsTakePhotoBeforeThePhotosButton` | 85 | VoiceOver reading order of drawn elements (frames) |
| 419 | `testOverlaysOverAWhiteScene` | 85 | accessibility audit |
| 420 | `testManualToolsGrowsWithTheLargestTextSize` | 85 | measures growth with the text size (frames) |
| 421 | `testHardwareShutterClosesPhotoDetailsAndTheViewer` | 85 | accessibility audit |
| 422 | `testControlsOverWhiteAndYellowFrames` | 85 | accessibility audit |
| 423 | `testAnAidThatDoesNotFitIsRemovedAndComesBack` | 84 | layout: an aid that does not fit is removed (frames) |
| 424 | `testLiveAidsAtTheLargestTextSizeAndRightToLeft` | 84 | accessibility audit |
| 425 | `testAstroFromStrip` | 84 | accessibility audit |
| 426 | `testSeriesDoesNotDimAScreenAlreadyDark` | 84 | screen brightness during a series |
| 427 | `testPhotoSizeRowsAlignAndListTheLargestFirst` | 84 | measures alignment (frames) |
| 428 | `testWithNeverAnActionRunsWithoutAsking` | 83 | an App Intent request through the running app |
| 429 | `testTheLiveActivityStopButtonIsACapsuleTarget` | 83 | accessibility audit |
| 430 | `testACancelledQuestionChangesNothing` | 82 | a system alert |
| 431 | `testStartInCleanViewSetting` | 82 | the launch path (a stored setting at launch) and a drag in the iPad popover |
| 432 | `testFlashLeavesInBurstAtTheLargestTextSize` | 82 | accessibility audit |
| 433 | `testLightMeterFromQuickMenuInFullAuto` | 82 | accessibility audit (through `pageAudit`) |
| 434 | `testBracketFromStripInFullAuto` | 82 | accessibility audit |
| 435 | `testHelpInNightModeIsAllRed` | 82 | accessibility audit (through `auditHelp`) |
| 436 | `testHelpAToZAndTopicInNightMode` | 82 | accessibility audit (through `auditHelp`) |
| 437 | `testBurstSpeedSheetFromTheSelectedWord` | 82 | accessibility audit |
| 438 | `testQuickMenuTiles` | 82 | accessibility audit |
| 439 | `testNotSignedOnlyWhenSigningFailed` | 81 | accessibility audit |
| 440 | `testCalculateAndAResultOutsideTheRange` | 81 | accessibility audit (through `pageAudit`) |
| 441 | `testHonestyScreenSaysTheComparisonPhotoIsNeverSaved` | 81 | the statement is static text in the Honesty view, not model data; a unit test could only repeat the catalog |
| 442 | `testHoldKeepsTheReading` | 81 | accessibility audit (through `pageAudit`) |
| 443 | `testFirstStartKeepsTheControlsWhole` | 81 | measures drawn pixels (through `assertFirstStartKeepsTheControlsWhole`) |
| 444 | `testShootingModesInNightModeIsAllRed` | 80 | accessibility audit |
| 445 | `testBracketTypeFocus` | 80 | accessibility audit |
| 446 | `testAPhotoNotConfirmedInTimeClaimsNothing` | 80 | an App Intent request through the running app, with a timeout |
| 447 | `testTheFrontCameraFollowsTheDisplay` | 80 | accessibility audit |
| 448 | `testPreviewRowForARAWPairBelongsToTheRAW` | 80 | accessibility audit |
| 449 | `testLastPhotoOpensPhotosOnANewInstall` | 80 | accessibility audit |
| 450 | `testFlashMenuPillAndLensesWithoutALight` | 80 | accessibility audit |
| 451 | `testBracketSavedCardAndViewerChip` | 80 | accessibility audit |
| 452 | `testLightMeterPageFollowsTheReading` | 80 | accessibility audit (through `pageAudit`) |
| 453 | `testShowControlsSitsUnderTheShutterOnIPad` | 80 | measures the button's position on iPad (frames) |
| 454 | `testLocationAsksThenShowsAPersistentWarning` | 79 | accessibility audit |
| 455 | `testComparisonOfARAWOnlyPhotoPassesTheAudit` | 79 | accessibility audit |
| 457 | `testQuickMenuFootIsSixteenPointsUnderTheTiles` | 79 | measures a 16-point gap (frames) |
| 458 | `testBurstHoldTakesPhotosUntilRelease` | 79 | accessibility audit |
| 459 | `testThemesAreMeasuredOnEveryScreenLastFour` | 79 | measures drawn pixels (through `measureThemes`) |
| 460 | `testSteadyHintOffNeverShowsTheHint` | 79 | accessibility audit |
