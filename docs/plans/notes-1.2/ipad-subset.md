# iPad UI test subset (issue #332)

Status: **option A approved by the maintainer on 2026-12-17 and built.** The 97 tests marked "A"
below have `-` for their iPad shard in `scripts/ui-test-shards.txt` (docs/TESTING.md, "Tests on
iPhone only"). The times below are the estimates of the day; `testShutterSoundAccessibilityRowGrowsAtEveryTextSize`
has since been replaced (issue #331, S3).

## Today

All 825 UI tests in `scripts/ui-test-shards.txt` run on the iPad Simulator too: 54232 s listed there
(estimates; issue #335 replaces them with measured times).

## How the tests were sorted

Each test was read with its helpers, the way `scripts/check-audit-coverage.sh` finds audit helpers
(comments and strings left out, a helper counts when it calls one that counts). A test stays on
iPad when it, or a helper it calls:

- **audit**: runs an accessibility audit (`performAccessibilityAudit` or
  `performCompleteAccessibilityAudit`), because every screen and state is audited on iPad
  (AGENTS.md, "Accessibility");
- **idiom**: checks the device idiom or size class (`isPad`, `userInterfaceIdiom`, `sizeClass`),
  the safeguard in #332;
- **rotate**: turns the device to landscape;
- **smoke**: is in `scripts/ui-smoke-tests.txt`;
- **layout** (option A only): measures the screen without checking the idiom: overlaps
  (`assertNoOverlaps`, `OverlapCheck`), measured contrast, pixels or screenshots, or frames in the
  test's own body.

This is a static reading of the code, so it is an approximation: a helper reached only through a
closure or a variable is missed, which keeps a test on iPhone only. Each test that leaves iPad is
listed below so it can be checked by name.

| Option | Tests that leave iPad | iPad time removed | iPad time left |
|---|---|---|---|
| A: audit, idiom, rotate, smoke and layout stay | 97 | 4082 s (7.5%) | 50150 s |
| B: audit, idiom, rotate and smoke stay | 197 | 11962 s (22.1%) | 42270 s |

Most of the iPad time is in tests that audit (549 of 825 tests audit, and 628 stay even in
option B), so neither option comes near half. The larger cut is in the audit sweeps themselves
(issue #331).


## Tests that leave iPad

"A" marks the tests that leave in both options; the others leave in option B only, and their
reason to stay in option A is "layout".


### AboutBuildUITests.swift

- `NopeAppUITests/testAnUpperCaseCommitIsNotRecorded` (A, B; 61 s on iPad)
- `NopeAppUITests/testTheFullCommitCanBeSelected` (B; 78 s on iPad)

### AppearanceMeasuredUITests.swift

- `NopeAppUITests/testNightModeOverAThemeEqualsNightModeOverStandard` (B; 65 s on iPad)
- `NopeAppUITests/testNoticeFailureMarkAndBannerOutlineAreMeasured` (B; 132 s on iPad)
- `NopeAppUITests/testQuickTilesStayFixedWhenHeldDraggedOrSwiped` (B; 59 s on iPad)
- `NopeAppUITests/testTheFilledStopIsMeasuredInNightMode` (B; 60 s on iPad)
- `NopeAppUITests/testThemesAreMeasuredOnEveryScreenFirstFour` (B; 145 s on iPad)
- `NopeAppUITests/testThemesAreMeasuredOnEveryScreenLastFour` (B; 47 s on iPad)
- `NopeAppUITests/testWarningsAndStopAreFilledMarksOutsideStandard` (B; 227 s on iPad)

### AppearanceSheetUITests.swift

- `NopeAppUITests/testPresetsSaveAndApplyTheLook` (B; 71 s on iPad)

### AppearanceThemeUITests.swift

- `NopeAppUITests/testCustomThemeWithEqualColorsKeepsTheThemeTilesReadable` (B; 21 s on iPad)

### AppearanceUITests.swift

- `NopeAppUITests/testCameraSheetsStayDarkInTheLightSetting` (B; 27 s on iPad)
- `NopeAppUITests/testSettingsFollowTheDarkSetting` (B; 17 s on iPad)
- `NopeAppUITests/testSettingsOpenInTheSettingChangedUnderTheCamera` (B; 26 s on iPad)

### AssistantAccessUITests.swift

- `NopeAppUITests/testACancelledQuestionChangesNothing` (A, B; 33 s on iPad)
- `NopeAppUITests/testAssistantAccessChoicesStayEnabledWhileOff` (A, B; 34 s on iPad)
- `NopeAppUITests/testAssistantAccessTitleGrowsAtEveryTextSize` (B; 117 s on iPad)
- `NopeAppUITests/testSettingsSearchFindsAssistantAccessByKeyword` (A, B; 35 s on iPad)
- `NopeAppUITests/testTheHintStaysUntilCloseOrTheNextAction` (A, B; 57 s on iPad)
- `NopeAppUITests/testTheRefusalCardClosesUntilTheNextRefusal` (A, B; 14 s on iPad)
- `NopeAppUITests/testWithNeverAnActionRunsWithoutAsking` (A, B; 32 s on iPad)

### BarButtonUITests.swift

- `NopeAppUITests/testBarButtonsLightAndDark` (B; 120 s on iPad)
- `NopeAppUITests/testBarButtonsThemesAndNightMode` (B; 180 s on iPad)
- `NopeAppUITests/testHelpMarksAreNightRedInNightMode` (B; 20 s on iPad)

### BurstUITests.swift

- `NopeAppUITests/testABurstHeldPastItsLimitSavesFiftyAndTheLiftTakesNone` (A, B; 80 s on iPad)
- `NopeAppUITests/testABurstThatFailsUnderTheFingerTakesNoPhotoOnTheLift` (A, B; 34 s on iPad)
- `NopeAppUITests/testBurstSlideOffStops` (A, B; 41 s on iPad)
- `NopeAppUITests/testBurstSummaryStaysUntilNextAction` (A, B; 32 s on iPad)
- `NopeAppUITests/testBurstVoiceOverValueHintAndAction` (A, B; 20 s on iPad)

### CameraPausedUITests.swift

- `NopeAppUITests/testASiriRequestResumesThePausedCameraAndTakesThePhoto` (A, B; 44 s on iPad)
- `NopeAppUITests/testNoPauseDuringABurstOrItsSaves` (A, B; 100 s on iPad)
- `NopeAppUITests/testNoPauseWhileAnAssistiveTechnologyRuns` (A, B; 39 s on iPad)
- `NopeAppUITests/testNoPauseWhileCompareIsOpen` (A, B; 91 s on iPad)
- `NopeAppUITests/testNoPauseWhileTheLightMeterIsOpen` (A, B; 93 s on iPad)

### CameraShellUITests.swift

- `NopeAppUITests/testIntervalWordOpensSettings` (A, B; 15 s on iPad)
- `NopeAppUITests/testManualControlsButtonInAuto` (A, B; 20 s on iPad)

### CaptureSettingsUITests.swift

- `NopeAppUITests/testNoPhotoSizeRowWhenEveryLensHasRAW` (A, B; 14 s on iPad)

### CaptureStatusUITests.swift

- `NopeAppUITests/testTheNotSavedMarkOnTheNeutralTileKeepsItsContrastInEachTheme` (B; 44 s on iPad)

### CleanViewContrastUITests.swift

- `NopeAppUITests/testShowControlsIsReadableInEveryTheme` (B; 110 s on iPad)
- `NopeAppUITests/testShowControlsMirrorsRightToLeft` (B; 24 s on iPad)
- `NopeAppUITests/testShowControlsWithIncreaseContrastIsWhite` (B; 24 s on iPad)

### CleanViewSwipeUITests.swift

- `NopeAppUITests/testScrollingLayoutStillScrolls` (B; 22 s on iPad)
- `NopeAppUITests/testSwipeStartingOnAControlDoesntToggle` (B; 36 s on iPad)
- `NopeAppUITests/testSwipeStartingOnAnUnavailableLensDoesntToggle` (B; 21 s on iPad)

### ComparisonUITests.swift

- `NopeAppUITests/testCompareBarButtonsAreReadable` (B; 268 s on iPad)
- `NopeAppUITests/testCompareDividerTrackFollowsTheAppearance` (B; 99 s on iPad)
- `NopeAppUITests/testHonestyScreenSaysTheComparisonPhotoIsNeverSaved` (A, B; 41 s on iPad)
- `NopeAppUITests/testNightBarsInCompare` (B; 120 s on iPad)

### DNGPreviewUITests.swift

- `NopeAppUITests/testARealisticSimulatedRAWSize` (B; 30 s on iPad)

### DeviceFeedbackUITests.swift

- `NopeAppUITests/testACloseUpSweepBringsTheHint` (A, B; 20 s on iPad)
- `NopeAppUITests/testOpenPhotosIsNotOfferedWhereItCantBeUsed` (A, B; 56 s on iPad)
- `NopeAppUITests/testVoiceOverReadsTakePhotoBeforeThePhotosButton` (A, B; 43 s on iPad)

### DisabledContrastUITests.swift

- `NopeAppUITests/testDisabledButtonTypesMeetTheFloor` (B; 160 s on iPad)
- `NopeAppUITests/testDisabledContinueMeetsTheFloorBeforeAChoice` (B; 45 s on iPad)
- `NopeAppUITests/testDisabledPhotoFormatRowsMeetTheFloor` (B; 56 s on iPad)

### DriveCardsUITests.swift

- `NopeAppUITests/testBurstCardShowsCountAndStops` (A, B; 71 s on iPad)

### DuoFrontCameraUITests.swift

- `NopeAppUITests/testOnTheDuoSimulatorTheClosedHingeTakesTheOuterFrontCamera` (A, B; 1 s on iPad)
- `NopeAppUITests/testSwitchCameraTakesTheFrontCameraBesideTheDisplay` (A, B; 44 s on iPad)

### FeedbackUITests.swift

- `NopeAppUITests/testSettingsSearchFindsTheFeedbackRows` (B; 71 s on iPad)
- `NopeAppUITests/testTheAddressGoesWhenAboutIsClosed` (A, B; 88 s on iPad)
- `NopeAppUITests/testTheAddressStaysAfterAPageOpenedFromAbout` (A, B; 157 s on iPad)

### FirstTapUITests.swift

- `NopeAppUITests/testTheFirstTapAfterALaunchAndAfterTheBackgroundTakesOnePhoto` (A, B; 60 s on iPad)
- `NopeAppUITests/testTheFirstTapAfterTheFirstRunScreenTakesOnePhoto` (A, B; 40 s on iPad)

### FocusBracketUITests.swift

- `NopeAppUITests/testFocusBracketPausesAndContinues` (A, B; 118 s on iPad)

### FrontLensUITests.swift

- `NopeAppUITests/testShortcutsSwitchBetweenTheFrontLenses` (A, B; 27 s on iPad)

### GuideUITests.swift

- `NopeAppUITests/testGuideCardDismissIsFinal` (A, B; 23 s on iPad)
- `NopeAppUITests/testGuideCardGivesWayToADriveCard` (A, B; 14 s on iPad)
- `NopeAppUITests/testGuideCardIsHiddenInCleanView` (A, B; 15 s on iPad)
- `NopeAppUITests/testGuideLinksOpenSettingsAtTheirPages` (A, B; 74 s on iPad)
- `NopeAppUITests/testGuideSwipesBetweenPagesAndCloses` (A, B; 19 s on iPad)
- `NopeAppUITests/testHideTheControlsPageAtTheLargestTextSize` (B; 22 s on iPad)
- `NopeAppUITests/testHideTheControlsPageReadsInOrderAndOpensStartInCleanView` (B; 27 s on iPad)

### HelpLinksUITests.swift

- `NopeAppUITests/testEverySettingsPageHelpOpensItsTopic` (A, B; 228 s on iPad)
- `NopeAppUITests/testGuideOpenHelpOpensHelpAfterTheGuideCloses` (A, B; 54 s on iPad)
- `NopeAppUITests/testHelpRowsSearchAndTheGuideOpenHelp` (B; 74 s on iPad)
- `NopeAppUITests/testSettingsListHelpOpensHelpAndAllHelpTopicsReachesIt` (B; 34 s on iPad)
- `NopeAppUITests/testSettingsListLearnMoreAtMostThreeInEachGroupAndBackKeepsTheScroll` (B; 74 s on iPad)
- `NopeAppUITests/testSettingsPagesLearnMoreOpenTheirTopics` (A, B; 52 s on iPad)
- `NopeAppUITests/testTheLockScreenCameraSettingsHaveNoHelp` (A, B; 70 s on iPad)

### KeepScreenOnUITests.swift

- `NopeAppUITests/testDimAfterNeverDoesNotDim` (A, B; 33 s on iPad)
- `NopeAppUITests/testKeepScreenOffDoesNotDim` (A, B; 29 s on iPad)
- `NopeAppUITests/testKeepScreenOnNotUsedUnderASheet` (A, B; 87 s on iPad)
- `NopeAppUITests/testSeriesDoesNotDimAScreenAlreadyDark` (A, B; 42 s on iPad)
- `NopeAppUITests/testSettingsSearchFindsKeepScreenOn` (B; 39 s on iPad)
- `NopeAppUITests/testTheClippedTextExceptionMatchesOnlyTheRowsTexts` (A, B; 1 s on iPad)

### LastPhotoOpensUITests.swift

- `NopeAppUITests/testLastPhotoKeepsTheViewerAfterAnUpdate` (B; 25 s on iPad)
- `NopeAppUITests/testLastPhotoTapBringsPhotosToTheFront` (B; 30 s on iPad)
- `NopeAppUITests/testLockScreenLastPhotoOpensTheViewer` (B; 30 s on iPad)

### LaunchHandOffUITests.swift

- `NopeAppUITests/testFirstRunEndsTheFirstStart` (A, B; 14 s on iPad)
- `NopeAppUITests/testFirstStartIndicatorEndsAndStaysGone` (B; 47 s on iPad)
- `NopeAppUITests/testFirstStartKeepsTheControlsWhole` (B; 48 s on iPad)

### LearnMoreUITests.swift

- `NopeAppUITests/testLearnMoreAtTheLargestTextSizeAndRightToLeft` (B; 30 s on iPad)
- `NopeAppUITests/testTheLockScreenCameraHasNoLearnMore` (A, B; 18 s on iPad)

### LeftoversUITests.swift

- `NopeAppUITests/testNothingIsLeftAfterACanceledShare` (B; 38 s on iPad)
- `NopeAppUITests/testNothingIsLeftAfterAFailedSave` (A, B; 26 s on iPad)
- `NopeAppUITests/testNothingIsLeftAfterAShare` (B; 34 s on iPad)
- `NopeAppUITests/testNothingIsLeftAfterSavesInEachFormat` (A, B; 29 s on iPad)
- `NopeAppUITests/testTheScanFindsALeftoverAndTheNextLaunchSweepsIt` (A, B; 22 s on iPad)

### LensPinchUITests.swift

- `NopeAppUITests/testOneLongPinchCrossesThreeLenses` (A, B; 27 s on iPad)
- `NopeAppUITests/testPinchAtTheLargestTextSizeChangesNothing` (A, B; 30 s on iPad)
- `NopeAppUITests/testPinchDoesNothingDuringACountdownBurstOrIntervalSeries` (A, B; 72 s on iPad)
- `NopeAppUITests/testPinchDoesNothingOnTheFrontCameraOrWithOneRearLens` (A, B; 53 s on iPad)
- `NopeAppUITests/testPinchSetToOffChangesNothing` (A, B; 25 s on iPad)
- `NopeAppUITests/testPinchSettingIsAbsentWithOneRearLens` (A, B; 32 s on iPad)

### LensWhileBusyUITests.swift

- `NopeAppUITests/testPressingADisabledLensDuringTheCountdownChangesNothing` (A, B; 51 s on iPad)

### LevelHapticUITests.swift

- `NopeAppUITests/testLevelBecomesLevelUnderASheetAndDuringABurst` (A, B; 121 s on iPad)
- `NopeAppUITests/testSettingsSearchFindsLevelByTap` (A, B; 27 s on iPad)

### LightAndNightModeUITests.swift

- `NopeAppUITests/testChooseDetailsTextGrowsAtEveryTextSize` (B; 126 s on iPad)
- `NopeAppUITests/testViewfinderFillsThePictureRightToLeft` (B; 14 s on iPad)
- `NopeAppUITests/testViewfinderFollowsThePictureInTheScrollingLayout` (B; 21 s on iPad)
- `NopeAppUITests/testViewfinderStaysInsideTheScrollingLayout` (B; 22 s on iPad)

### LightMeterUITests.swift

- `NopeAppUITests/testPrivacyCoverOverTheLightMeterPage` (B; 24 s on iPad)

### LockScreenCopyUITests.swift

- `NopeAppUITests/testLockScreenCopyCardLeavesThePresetNamePages` (B; 140 s on iPad)
- `NopeAppUITests/testLockScreenCopyNoNoticeAfterAConfirmedChange` (B; 72 s on iPad)
- `NopeAppUITests/testLockScreenCopyNoticeGoesAfterTryAgainConfirms` (B; 61 s on iPad)
- `NopeAppUITests/testLockScreenCopyRetriesOnReturnToTheForeground` (B; 19 s on iPad)

### ManualControlsUITests.swift

- `NopeAppUITests/testManualReadoutsHideWhileASeriesRuns` (B; 16 s on iPad)

### ManualUITests.swift

- `NopeAppUITests/testHelpLinkInTheTextOpensItsTopic` (A, B; 16 s on iPad)
- `NopeAppUITests/testHelpSearchIsGoneWhenItsPageLeaves` (A, B; 79 s on iPad)
- `NopeAppUITests/testHelpSearchIsGoneWhenNightModeChanges` (A, B; 38 s on iPad)

### NightBarUITests.swift

- `NopeAppUITests/testNightBackCommandBracket` (A, B; 22 s on iPad)
- `NopeAppUITests/testNightBarsInCameraSheets` (B; 235 s on iPad)
- `NopeAppUITests/testNightBarsInSettings` (B; 572 s on iPad)
- `NopeAppUITests/testNightBarsInTheViewerAndShare` (B; 22 s on iPad)
- `NopeAppUITests/testNightBarsRightToLeftAndLargestText` (B; 85 s on iPad)
- `NopeAppUITests/testNightModeSwitchedOnAPushedPageKeepsItsState` (B; 160 s on iPad)

### NightSearchUITests.swift

- `NopeAppUITests/testNightSearchCancelAndClear` (B; 21 s on iPad)

### NopeAppUITests.swift

- `NopeAppUITests/testDeniedAndNoCameraStates` (A, B; 21 s on iPad)
- `NopeAppUITests/testDeniedOffersOpenSettings` (A, B; 12 s on iPad)
- `NopeAppUITests/testFailureBannerOffersOneActionAndCanBeDismissed` (A, B; 29 s on iPad)
- `NopeAppUITests/testFormatsAndPrivacySwitchesFollowTheRules` (A, B; 25 s on iPad)
- `NopeAppUITests/testManualToolsGrowsWithTheLargestTextSize` (A, B; 43 s on iPad)
- `NopeAppUITests/testPrivacyPolicyIsAnHTTPSLink` (A, B; 65 s on iPad)
- `NopeAppUITests/testSourceCodeIsAnHTTPSLink` (A, B; 61 s on iPad)
- `NopeAppUITests/testStartInCleanViewSetting` (A, B; 39 s on iPad)
- `NopeAppUITests/testTappingTheLastPhotoOpensTheViewer` (A, B; 24 s on iPad)
- `NopeAppUITests/testTooCloseSuggestionCanBeDismissed` (A, B; 21 s on iPad)

### OverlapUITests.swift

- `OverlapUITests/testTheFormatStatusNeverLiesOnTheLegend` (B; 102 s on iPad)
- `OverlapUITests/testThePictureBesideTheBottomStackKeepsItsTaps` (B; 20 s on iPad)

### OverlayContrastUITests.swift

- `NopeAppUITests/testOverlaysAreSolidWithReduceTransparency` (B; 26 s on iPad)

### OverlayUITests.swift

- `OverlayUITests/testFlatLevelSaysItPointsDown` (A, B; 8 s on iPad)
- `OverlayUITests/testGridStyleTextGrowsAtEveryTextSize` (B; 126 s on iPad)
- `OverlayUITests/testKeepReadoutTextGrowsAtEveryTextSize` (B; 168 s on iPad)

### PhotoDetailsUITests.swift

- `NopeAppUITests/testDetailsHiddenInAppSwitcher` (B; 58 s on iPad)

### PhotoSizeWhileBusyUITests.swift

- `NopeAppUITests/testTheSizePageClosesWhenASeriesStartsAndReturnsAfterIt` (A, B; 65 s on iPad)

### PhotoViewerUITests.swift

- `NopeAppUITests/testViewerCanceledSwipeReturnsTheViewerAndItsDimming` (B; 33 s on iPad)
- `NopeAppUITests/testViewerSidewaysDragStaysInPlace` (B; 27 s on iPad)
- `NopeAppUITests/testViewerSwipeInterruptedByAPinchStaysInPlace` (B; 28 s on iPad)

### RateOrReviewUITests.swift

- `NopeAppUITests/testRateOrReviewIsHiddenWithoutAnAppStoreID` (B; 87 s on iPad)
- `NopeAppUITests/testSettingsSearchFindsRateOrReview` (A, B; 23 s on iPad)

### RowSlideUITests.swift

- `NopeAppUITests/testASlideAlongTheLensRowSelectsTheLensOnLift` (B; 27 s on iPad)
- `NopeAppUITests/testASlideAlongTheModeRowSelectsTheModeOnLift` (B; 30 s on iPad)

### SettingsMenuOpenUITests.swift

- `NopeAppUITests/testDimAfterRowStaysDrawnWhileItsMenuIsOpen` (B; 64 s on iPad)
- `NopeAppUITests/testFilesMenusKeepTheirDefaultsAndChooseByName` (B; 60 s on iPad)
- `NopeAppUITests/testFilesRowsStayDrawnWhileTheirMenusAreOpen` (B; 360 s on iPad)
- `NopeAppUITests/testPinchRowStaysDrawnWhileItsMenuIsOpen` (B; 72 s on iPad)

### SettingsRowAlignmentUITests.swift

- `NopeAppUITests/testCopiesRowsAlignRightToLeft` (B; 32 s on iPad)
- `NopeAppUITests/testCopiesRowsAlignTheirMarks` (B; 228 s on iPad)
- `NopeAppUITests/testPhotoSizeRowsAlignAndListTheLargestFirst` (B; 42 s on iPad)
- `NopeAppUITests/testPinchRowAlignsWithTheChevrons` (B; 53 s on iPad)
- `NopeAppUITests/testSettingsRowsAlignRightToLeft` (B; 65 s on iPad)
- `NopeAppUITests/testSettingsSwitchesAlignInNightMode` (B; 60 s on iPad)

### SettingsUITests.swift

- `NopeAppUITests/testSpanishDeviceLanguageFallsBackToEnglish` (A, B; 26 s on iPad)

### ShareCopyUITests.swift

- `NopeAppUITests/testABriefInactiveSceneDoesNotEndTheShare` (B; 35 s on iPad)
- `NopeAppUITests/testAShareAtTheChoiceEndsWhenTheAppGoesToTheBackground` (B; 60 s on iPad)
- `NopeAppUITests/testAsSavedConfirmsAFileThatHoldsItsLocation` (B; 59 s on iPad)
- `NopeAppUITests/testAsSavedConfirmsAPairThatHoldsItsLocation` (B; 29 s on iPad)
- `NopeAppUITests/testCancelOnTheSummarySharesNothing` (B; 31 s on iPad)
- `NopeAppUITests/testNeutralFileNamesGivesTheSavedFilesARandomName` (B; 27 s on iPad)
- `NopeAppUITests/testPrivacyCoverHidesTheShareStep` (B; 32 s on iPad)
- `NopeAppUITests/testShareFileNameIsNotHyphenatedAtTheLargestTextSize` (B; 82 s on iPad)
- `NopeAppUITests/testShareIsAvailableOnTheNewestBracketFrame` (B; 20 s on iPad)
- `NopeAppUITests/testTheLockScreenCameraHasNoShare` (B; 21 s on iPad)
- `NopeAppUITests/testTheShareSheetClosesWhenTheAppGoesToTheBackground` (B; 25 s on iPad)

### ShootingModesUITests.swift

- `NopeAppUITests/testSettingsSearchFindsShootingModes` (A, B; 25 s on iPad)

### ShortcutUITests.swift

- `ShortcutUITests/testABracketIsTakenInTheOrderAsked` (A, B; 14 s on iPad)
- `ShortcutUITests/testABracketIsTakenOnceInFullAuto` (A, B; 11 s on iPad)
- `ShortcutUITests/testACancelledCountdownSaysNoPhotoWasTaken` (A, B; 11 s on iPad)
- `ShortcutUITests/testAFocusBracketIsTakenOnce` (A, B; 12 s on iPad)
- `ShortcutUITests/testAPhotoNotConfirmedInTimeClaimsNothing` (A, B; 40 s on iPad)
- `ShortcutUITests/testAPhotoNotConfirmedInTimeSaysSoAndFreesTheNextRequest` (A, B; 62 s on iPad)
- `ShortcutUITests/testARequestWithADelayCountsDownThenSaysThePhotoWasSaved` (A, B; 29 s on iPad)
- `ShortcutUITests/testARequestWithoutCameraAccessSaysWhy` (A, B; 12 s on iPad)
- `ShortcutUITests/testApplyPresetSaysWhatChangedAndCanBeUndone` (A, B; 13 s on iPad)
- `ShortcutUITests/testSwitchingLensesDuringASeriesSaysTheLensDidNotChange` (A, B; 14 s on iPad)
- `ShortcutUITests/testSwitchingLensesSaysWhichCamera` (A, B; 12 s on iPad)

### ShutterSoundUITests.swift

- `NopeAppUITests/testShutterSoundAccessibilityRowGrowsAtEveryTextSize` (B; 890 s on iPad; since
  replaced by `testShutterSoundAccessibilityRowAtTheLargestTextSizeOnIPad`, one launch, which
  stays on iPad: issue #331, S3)
- `NopeAppUITests/testShutterSoundIsOnOverAStoreWrittenBy100` (A, B; 21 s on iPad)
- `NopeAppUITests/testTheShutterSoundSwitchChangesTheCapture` (A, B; 80 s on iPad)

### SystemBarsUITests.swift

- `NopeAppUITests/testNightStatusLabelForms` (A, B; 44 s on iPad)
- `NopeAppUITests/testSettingsOverCleanViewKeepsTheStatusBarHidden` (A, B; 32 s on iPad)
- `NopeAppUITests/testStartInCleanViewOpensWithoutTheStatusBar` (B; 18 s on iPad)
- `NopeAppUITests/testWarningStaysWhenTheStatusBarHides` (B; 19 s on iPad)

### SystemSurfacesUITests.swift

- `NopeAppUITests/testTheLargestLiveActivityRowIsNoTallerThanBefore` (A, B; 18 s on iPad)

### TargetSizeUITests.swift

- `NopeAppUITests/testManualToolsPickerRowsAtTheLargestStandardTextSize` (A, B; 72 s on iPad)
- `NopeAppUITests/testTargetsOfManualToolsAndTheLightMeter` (B; 34 s on iPad)

### ViewfinderStillUITests.swift

- `NopeAppUITests/testViewfinderStillReplacesTheSimulatedPicture` (B; 26 s on iPad)
