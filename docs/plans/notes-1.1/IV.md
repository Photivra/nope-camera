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

## Review (2026-12-06)

Merged `int-1.1.0` at `800b64a2`. Conflicts: the shard list (both sides kept, no re-sort), the two
catalogs (merged in Xcode's format, no clashing keys), the manual's built file (rebuilt with
`scripts/build-manual.py`) and `docs/api/` (exported again with `scripts/check-docs.sh --write`,
which passes now).

Fixed:

- **Siri and Shortcuts reset the series options.** `IntervalShortcut.settings(over:)` built new
  settings from the four values of the request, so a series started from "Start Interval Shooting"
  ran without the person's start delay, checks, retake and estimate choices. It now changes only
  the values the request names. Test: `intervalValuesKeepTheSeriesOptions`.
- **The Live Activity of a finished series counted missed photos as taken.** A counted series
  that ended with missed photos showed its full count. It now shows the photos taken
  (`lastIntervalResult.taken`). Test: `theLiveActivityOfAFinishedSeriesCountsOnlyThePhotosTaken`.
- **Turning Astro off with Interval hidden.** The switch selected Interval in the camera's row
  even when the person had hidden Interval in Shooting Modes (decision 87). It is now a tested
  intent in `NopeCore`, `turnOffAstroInIntervalShooting(hidden:settings:)`: Interval is selected
  unless it is hidden, and then the row stays on Single.
- **Astro frames ran far ahead of their saves (from the merge).** The save buffer of #179 also
  applied to an astro series. Where frames return faster than they save (the simulated camera; on a
  device, short exposures), frames queued up to the buffer's depth, and Stop, a pause and the
  return from the background then waited for every queued save while the card still showed the
  run. `testAstroCardsCoverage`, `testAstroFramesShowProgressAndStop` and
  `testAstroFramesPauseWhenLeavingAndContinueOnReturn` failed on the merged tree for that reason.
  An astro series now keeps one frame waiting, as in 1.0.0 (`CameraModel.takeFrames`,
  `SaveBufferPolicy`'s comment). Test: `anAstroRunKeepsOneFrameWaitingToBeSaved`. Bursts are unchanged.
- **`llms.txt`** lists this file.

The idle pause (#104) and a series: `CameraModel.idlePauseBlockers` holds `.countdown` during the
start delay and `.series` while a series or Astro's frames run or are paused, so the pause can't
fire. `IntervalOptionsTests` now asserts both.

UI tests:

- **`testKeepNightModeAfterAstroSetting` after `testIntervalTimeCardRunsAndStops`.** Nothing of the
  series is left behind: the app keeps no state between the two launches, and the second test fails
  the same way after any earlier test that ran an accessibility audit, with no series at all (a
  plain launch and one audit are enough). After an earlier audit in the same run, the test's own
  audit leaves the Settings list scrolled elsewhere: on iPhone the row's switch is out of view
  under the search field and the tap changes nothing; on iPad the row is no longer in the list's
  loaded rows. The test tapped the switch without bringing the row back. It now scrolls to the row
  again after its audit (`settingsElement`). The pair passes in that order on iPhone and iPad; the
  shard list is unchanged.
- **The two "Text clipped" exemptions.** The measurements that replaced the audit's findings were
  lower bounds on a height (60, 90 and 20 points), which a clipped text can also meet. They now
  lay out each text in the element's width with the system's font for its style and size
  (`assertHoldsItsWholeText`) and require the element to be at least that high and inside the
  window. The "In This Sheet" exemption applies at the default size only.

Checked without change: the start delay, the guards and the retake under pause, resume and the
background; presets saved by 1.0.0 (the options read their defaults; a stored hidden "astro" mode
is dropped; a preset with Astro on shows Interval selected); the wording for Siri, Shortcuts and
VoiceOver; Show Estimate (it shows only what `IntervalEstimate` computes, with "about").

Tests on the merged tree, iOS 27.2: 2,455 unit tests pass and the coverage gate is at 100% of
lines and regions. Of the 85 UI tests of the interval, Astro, preset, Shortcuts, watch-command,
drive and idle-pause areas, 83 pass on iPhone and 80 on iPad; the rest are skipped as made for the
other device.

Left for other groups:

- The Live Activity and the watch show the count without "missed", and have no words for the new
  end reasons (`LiveActivity.swift`, the widget and the watch app are not this group's files).
- The manual's `astro` and `interval` topics still say to tap Astro in the row.
- With Reduce Motion the rows are replaced with `.easeInOut`, as built. Whether that reads as the
  design's crossfade (section 45) wasn't checked on a device.
- The watch app's own UI tests (`NopeWatchUITests`) weren't run here.

Questions (texts the design doesn't draft; each is kept as built until answered):

1. "Astro can be turned on when the series ends." (the switch is off and disabled while a series
   runs)
2. "Astro can be turned off when the frames end." (the switch is on and disabled while frames run)
3. "%lld photos taken, %lld missed · %@ left" (a timed series with missed photos)
4. "Paused: %lld photos taken, %lld missed · %@ left" (the same, paused)
5. Turning Astro off in the sheet selects Interval in the camera's row, or leaves Single when
   Interval is hidden.

### After the owner's answers

The five questions are answered: all kept as built.

Merged `int-1.1.0` at `88d01e36` (group FU1). Conflicts in `DriveControls.swift` and
`DriveCardsTests.swift`: `ModeCardState.resolve` and `current` take both `isCountdownToBurst`
(FU1) and `endedInterval` (this group); `isRunning` lists both `.burstCountdown` and
`.intervalCountdown`; both groups' tests are kept. A doc link in `PhotoDetailsSheet.swift` that
made `scripts/check-docs.sh` fail on the merged tree is now plain code text.

The astro save-buffer change now reads exactly as group AF's (`CameraModel+Drive.swift`,
`SaveQueue.swift`, and the test `anAstroRunKeepsOneFrameWaitingToBeSaved`, which replaces this
review's own), so the two branches merge without a conflict there.
