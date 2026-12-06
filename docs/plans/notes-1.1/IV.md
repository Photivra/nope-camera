# Group IV notes: interval options, and Astro inside Interval Shooting (#213, #214)

Branch `n110-IV`, from `int-1.1.0` (7344d51c). Plan sections 3.70, 3.71, 5 (IV's rows) and 6
(#213, #214); design `docs/design/release-1.1.md`, sections 44, 45 and 49 (strings 307 to 326),
on `plan-1.1.0`. The hand-offs to IV in `SE.md` and `CV.md` are done here.

## What is built

### #213, interval options

- **`IntervalSettings`** gains `startDelay` (Off, 3 or 10 seconds), `stopsOnLowBattery` (off),
  `checksStorage` (on), `retakesInterruptedPhotos` (on, the 1.0.0 behavior) and `showsEstimate`
  (on). The other `with(...)` changes keep them. `CameraSetup` stores the five; a 1.0.0 preset
  reads the defaults, and a start delay this version doesn't know reads as Off.
- **Start delay:** the self-timer's `Countdown` runs before the first photo and again when a
  paused series continues (`CameraModel.takeIntervalPhoto()`). Leaving the app during it pauses
  the series; Stop cancels it. A timed series' time starts at the first photo, after the delay
  (`ManualControlsModel.beginIntervalTime()`); the time running out during a later count
  finishes the series. The card shows "Photo in 3s" and Stop (`ModeCardState.intervalCountdown`);
  the Live Activity shows `phase: .countingDown` meanwhile.
- **`SeriesGuard`** (new): one battery and storage test before a photo of a series. The interval
  series uses it with its options; it ends as `IntervalEnd.batteryLow` or `.storageFull`. An
  unknown status (the Lock Screen camera) never stops a series.
- **Retake off:** a photo cut short by a pause is counted as missed
  (`IntervalProgress.missed`, `IntervalPhotoOutcome.missed`) and keeps its place; the series'
  count includes missed photos.
- **`IntervalEstimate`** (new) and `CameraModel.intervalEstimate`: the least time or the most
  photos, the most storage, the photos that fit now; `nil` where the status can't be read.
- **`ManualControlsModel.lastIntervalResult`** (`IntervalResult`: end, taken, missed);
  `lastIntervalEnd` reads from it.
- **Sheet:** Start Delay picker (307, 309), the estimate line above Start (317, 318), During the
  Series (308; the battery and storage rows only where `deviceStatus.canRead`; 310 to 315) and In
  This Sheet (316). Rows are disabled while a series runs.
- **Card:** the missed count (319, and a timed variant in its pattern), the end messages (320,
  321) until the next action, also announced.

### #214, Astro inside Interval Shooting

- `DriveWord.astro` and `ShootingMode.astro` removed; Interval is selected while Astro is on, and
  the mode pill says Astro with `moon.stars`. A stored "astro" in hidden modes is ignored.
- `IntervalSheet`: the Astro switch section first where `deviceOffersAstro` (322, 323; disabled
  with a reason while a series or a run goes, or on a lens that can't use it); on, `AstroSections`
  (the former `AstroSheet`'s content) replaces the interval rows, with string 324 where Start was.
  Reduce Motion: a crossfade. The title stays "Interval Shooting".
- The Astro card's Astro Settings button opens the same sheet. `CameraReadyView` no longer has
  the Astro sheet's state, presentation or `presentsOwnSheet` entry.
- Shooting Modes: Interval's description is string 326 where the device offers Astro.
- Siri's "Astro is on" answer is string 325.

### Outside the plan's file list, needed by the change

- `Sources/NopeCore/DriveModeVisibility.swift`, `Sources/NopeUI/SettingsScreen.swift`,
  `ShootingModesSettingsView.swift`: the SE hand-off.
- `manual/en-US/astro.md`: `screens: sheet.astro` removed (the sheet no longer exists; the check
  fails on it), and `manual.json` rebuilt.
- `Tests/NopeUITests/ManualCoverageTests.swift`: `drive.astro` no longer exists.
- UI tests that tapped the Astro word: `CameraSpacingUITests`, `LensPinchUITests`,
  `StatusLineUITests`, `SteadyHintUITests`, and the shared `turnOnAstro(_:)` in
  `NopeAppUITests.swift`.

## Hand-offs

- **CP** (`CameraModel+Drive.swift`, `CameraModel+FocusBracket.swift`): use `SeriesGuard` so the
  rule is written once. In `stopReason(_:bytesPerPhoto:stopsOnLowBattery:)`, after the stop and
  `canCapture` checks: `return SeriesGuard.stop(deviceStatus, bytesPerPhoto: bytesPerPhoto,
  checksBattery: stopsOnLowBattery)?.burstEnd`. In `focusBracketStopReason(bytesPerPhoto:)`, the
  same with `checksBattery: true`. Behavior is unchanged.
- **Live Activity and the watch** (`LiveActivity.swift`, its widget, the watch's last result): the
  missed count and the two new ends can be shown from `lastIntervalResult`; today they read as
  stopped.
- **MW** (manual): the `interval` topic (the start delay, the options, the estimate, the Astro
  switch) and the `astro` topic's steps ("tap Astro in the row" is now the switch in Interval
  Shooting); `astro.md` has no `screens:` now.
- **ML** (help map): the sheet's "?" opens `interval`, and `astro` while the switch is on.
- **K:** string 255 in `AstroSections` (`AstroText.honesty`); Settings search keywords for the
  new rows.
- **Release notes:** Check Storage Before Each Photo is new behavior, on by default: a series now
  stops before a photo that might not fit, where 1.0.0 failed the save.
- **docs/api:** regenerated on this branch after merging 69544d54; regenerate again after merging.
- **O** (`Sources/NopeUI/CaptureFeedback.swift:349`): since 69544d54, DocC warns that
  `PhotosOpenStatus` doesn't exist at `/NopeUI/PhotosNotOpenedMessage`, and
  `scripts/check-docs.sh` fails on the warning. docs/api here was exported by hand with
  `scripts/docs_tool.py`.

## UI test changes

- `testIntervalStartIsDisabledWhileAstroIsOn` is replaced by
  `testTheAstroSwitchReplacesTheIntervalRows` and `testTheAstroSwitchIsDisabledWhileTheFramesRun`;
  new: the three tests in `IntervalOptionsUITests.swift`. The shard list is updated.
- `testDriveStripFadesTowardHiddenWords`: with the Astro word gone, the strip fits the iPhone
  without scrolling; the test then checks that every word fits and returns.
- `testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft`: at the largest size the audit
  reports the Astro switch's name and explanation, the sheet's first row, as clipped while the
  recordings show them whole; those findings are skipped (`audit(_:measuredTexts:)`) and the two
  texts measured. The same on iPhone for the "In This Sheet" header at the default size, in
  both tests of the options: a screenshot at the audit shows it whole above Show Estimate.
- `testKeepNightModeAfterAstroSetting` fails when it runs right after
  `testIntervalTimeCardRunsAndStops` (the switch doesn't flip; on iPad the row isn't found), and
  passes alone or after another test. The same pair fails on int-1.1.0 at 69544d54, so it is
  not from this branch. Both are in iPhone shard 5 and iPad shard 1, so CI can meet it there.

## Choices to confirm

- Turning Astro off in the sheet selects Interval in the camera's row (the person is in Interval
  Shooting); without it the row would show Single, which Astro selected.
- The disabled switch's reasons, in the "can start when" pattern: "Astro can be turned on when the
  series ends.", "Astro can be turned off when the frames end.", "Astro isn't available on this
  lens." They are not among the drafted strings.
- A timed series with missed photos: "12 photos taken, 1 missed · 1 hr, 12 min left", in string
  319's pattern.
