# Group FX1: code fixes from the pre-release review of 1.1.0

Branch `n110-FX1`, from `int-1.1.0` at `7053384a`. Code and tests only; the documentation, the
CHANGELOG, the version and the manual are group FX2's. The lines below are for FX2 to carry into
those files.

## What changed

1. Help topics opened from the camera's sheets ("?" and Learn More) are drawn with this device's
   capabilities: `CameraScreen` sets `\.manualAvailability` from
   `SettingsSearch.Availability.device(_:presets:offersLiveActivity:offersKeepScreenOn:offersAssistantAccessPage:)`,
   which `ManualReader` now uses too. Astro's topic no longer says "This iPhone doesn't have this
   feature." on a device that offers Astro. Test: `testPhotoSheetsHelp` asserts that
   `help.topic.lacksFeature` is absent on Astro's topic.
2. Eight strings that were in no catalog are in `Sources/NopeUI/Resources/Localizable.xcstrings`
   ("Built from Commit", "Not recorded", "%@ (build %@)", the Night Mode indicator's two battery
   labels) and `Honesty.xcstrings` (the uncommitted-changes value and the About commit footers),
   with the comments from the code.
3. `CapturePolicy.isSingleUnprocessedFrame` no longer reads the resolved sizes. A processed
   companion is always an `AVCapturePhoto` of its own, so `expectedPhotoCount == 1` refuses it;
   `isRAW` and `isBayerRAW` refuse a processed or ProRAW photo itself. `hasProcessedImage` and
   `CapturePolicy.hasProcessedImage(photoDimensions:rawPhotoDimensions:)` are removed. Test:
   `CaptureSpeedTests.aProcessedCompanionIsRefusedByTheCountAndProRAWByItsFormat`.
4. `WatchRemote`: an update with the camera unavailable and no result ends the wait, so the
   shutter is enabled again when the camera is ready. Test:
   `WatchTests.anUnavailableCameraWithoutAResultEndsTheWait`.
5. The not-saved mark on the neutral tile (no preview) takes the theme's warning look
   (`warningMark()`): black on the warning fill in themes other than Standard. Test:
   `testTheNotSavedMarkOnTheNeutralTileKeepsItsContrastInEachTheme` (Hot Pink, Orange, White).
6. Theme tiles: the selected outline is the night ink in Night Mode; the check mark's text size
   stops at xxxLarge. Test: `testAppearanceInNightMode` measures the outline red.
7. A link to a setting in a topic shown in a sheet of its own (where Settings can't be opened) is
   drawn as plain words, with no custom action (`ManualSentence.link(of:linksSettings:)`).
8. Settings search: About has keywords (version, build, commit, source code, open source,
   copyright, credits); Astro's place reads "On the camera, in Interval Shooting above the
   shutter" (`CameraPointer.Place.inIntervalShooting`).
9. Tests: the Help topic audit sets aside a contrast finding on a row cut by the list's edge,
   scrolls the row into view and audits again, failing a row set aside twice, on iPhone and iPad.
   Night Mode Help on iPad measures its red text from the screenshot (4.5:1). The Lock Screen
   notice's search-results audit and the Night Mode warning topic's audit (iPhone) now check
   contrast; the "Trying…" audit keeps contrast off, with the reason in a comment.
10. "a fluent human" is "a fluent speaker" in every catalog comment and its source.

Owner decisions of 2026-12-07:

- The system share sheet closes and the share ends when the scene stops being active, so the
  privacy cover shows in the app switcher. Test: `testTheShareSheetClosesWhenTheSceneIsNotActive`.
- The Apple Watch's photo request has no whole-wait ceiling (`PhotoShortcut.waitsForTheResult`);
  each wait keeps its own limit (exposure, 5 s save allowance per photo, 10 s margin). Siri and
  Shortcuts keep the 20-second ceiling. Test:
  `ShortcutLimitTests.theWatchWaitsPastTheWholeWaitCeilingAndSiriDoesNot`.
- 375-point iPhone: `testManualReadoutRow` follows `ReadoutRowLayout` (one row whenever the
  narrowest forms fit, the flexible row's wider cells allowed; two rows of equal cells
  otherwise); `testAstroCardsCoverage` holds a narrower iPhone to the covered height in points
  of the 402-point design screen. Not run on a 375-point Simulator: no slot device is that size.

Test helpers changed by the local runs:

- `auditHelpTopic` finds a cut row by its label and frame (labels such as a list's "•" repeat),
  re-audits after each scroll, and fails after six scrolls. In Night Mode on iPad
  (`openHelpTopic(inNightMode:)`, the Astro topic in `testPhotoSheetsHelp`) it leaves contrast
  out and measures the red title at 4.5:1 or more, as `testWarningTopicInNightModeIsAllRed` does.
- `auditSettingAside` reads each finding's element through `currentElement`, so a row laid out
  again during the audit no longer fails the test (`testHelpTaskTopicHasStepsRelatedAndOpenInSettings`,
  iPhone; docs/TESTING.md, "Findings on an element that is gone").
- `testHelpInNightModeIsAllRed` (iPad) measures the pictures file's topic row; that file has no
  Saving group.

## For FX2 (documentation)

- `docs/TESTING.md`, audit coverage table: `testLockScreenCopyNoticeStaysWhenSettingsIsOpenedAgainAndAboveSearch`
  now runs contrast; `testWarningTopicInNightModeIsAllRed` runs contrast on iPhone ("contrast
  (iPad)" in place of "contrast (test choice)"); the Help topic rows from `auditHelpTopic` (for
  example `testLockScreenNoticeLearnMore`, iPad) set aside a row cut by the sheet's edge only
  until it is scrolled into view and audited again; in Night Mode on iPad the Astro topic's
  title is measured (4.5:1) in place of the audit's contrast check.
- `docs/TESTING.md` or `docs/PRIVACY.md`, where the privacy cover is described: the share sheet
  closes when the scene is not active.
- Where the watch's wait is described (design notes, `docs/ARCHITECTURE.md` if it names the
  20-second ceiling): the watch is not capped by it.
- `docs/plans/notes-1.1/CAP.md` describes `hasProcessedImage`, now removed (item 3).
- CHANGELOG lines for items 1, 4 to 8 and the three owner decisions, if FX2 lists fixes.
- `AGENTS.md` still says "a fluent human" twice (Localization); the same rule applies.
