# Group UL of release 1.2.0: lists, timings and the viewfinder's look

Group UL of the developer base (#206) covers decision 211, items A17, A18 and A19, with this
app's values in `App/NopeUI/Configs/` (decision 212). It was built on branch `db-UL`, from the
tip of group LT. Its rule is that Photivra Nope Camera behaves exactly as 1.1.0 did: every value
moved is 1.1.0's, and `AppConfigurationTests` pins each one. This note is removed before the
release pull request.

## Commits

- **fde02f07.** A18 and A19: `TimingOptions`, and the viewfinder's arguments.
- **4d28a8db.** A17: `DriveOptions`. The viewfinder's gray level also moved here.
- **fbd65233.** `docs/api/` regenerated.

## What was built

### A18: timings and warning thresholds (`TimingOptions`)

- `Sources/NopeCore/TimingOptions.swift` is new. Every field is required and is kept within set
  bounds (`TimingOptions.idlePauseRange` and the others; a value outside is moved to the nearest
  bound, a NaN to the lower one).
- `NopeConfiguration.timing` carries it. `CameraModel(driveOptions:timingOptions:…)`,
  `DeviceStatus(reader:timing:)` and `SeriesScreenKeeper(screen:dimmedBrightness:…)` require
  it; `LiveActivityCoordinator` reads `model.timingOptions`.
- `App/NopeUI/Configs/TimingConfig.swift` holds this app's values. The interface reads them
  from the model (`CameraIdlePause.pauseAfter(_:)`,
  `IntervalOptionsText.stopOnLowBatteryExplanation(level:)`), because NopeUI can't see the
  Configs folder.
- The session still stops in the background, on interruptions and after the idle pause; only
  the period is the app's.

### A19: the viewfinder's look

- `Viewfinder(source:background:)` and `ViewfinderPlaceholder(background:)` take the color shown
  while there is no picture. `MotionGravitySource(updateInterval:)` and
  `SystemDeviceMotion(updateInterval:)` take the level's reading interval.
- These are arguments, not `NopeConfiguration` fields, so NopeCore names no view type.
- `App/NopeUI/Configs/ViewfinderConfig.swift` holds the values. The color is stored as a gray
  level (`backgroundWhite`), and the app makes the `Color` at its call sites. This is because
  `scripts/check-architecture.sh` lets no file under `App/NopeUI` but the design tokens write a
  color. The design tokens can't be used either: they are internal to NopeUI, and the Configs
  files are compiled into the app targets.

### A17: lists and limits (`DriveOptions`)

- `Sources/NopeCore/DriveOptions.swift` is new. Its init fails when a list is empty, doesn't rise
  strictly, or has an entry outside its bounds:
  - an exposure bracket's frames: at least 2;
  - a step: above 0 and finite;
  - a focus bracket's frames: 2 up to the most frames of a burst;
  - an astro count: at least 1;
  - the listed intervals and photo counts: within `IntervalSettings`' ranges;
  - a torch level: within `LightModel.torchLevelRange`;
  - the most frames of a burst: at least 2;
  - the longest preset name: at least 1.
- What the lens reports still limits what is offered at run time:
  `DriveOptions.exposureBracketFrameCounts(for:)` keeps the counts up to the lens's
  `maxBracketedPhotoCount`, and each frame's ISO and shutter stay within the lens's ranges.
- `NopeConfiguration.drive` carries the options. `CameraModel` and `ManualControlsModel` require
  `driveOptions:`. `SettingsPresets.maximumNameLength` is now an instance property, read from
  the settings' configuration.
- The model applies the lists wherever a value reaches it:
  - the exposure bracket (`bracketFrameCounts`, `canBracket`, `setBracket`, the lens check);
  - `deviceOffersBracket`;
  - the astro run's count;
  - a focus bracket's count, moved to the nearest offered (`FocusBracketSettings.offered(by:)`);
  - a burst's limit;
  - Siri and Shortcuts requests (`PhotoShortcut.limited(by:)`, `BracketShortcut.offered(by:)`,
    applied in `CameraModel.perform`).
- `FocusBracketSettings` and the two shortcut requests no longer move values to 1.1.0's lists
  when they are made. They keep what was asked for (a focus count of at least 2; a photo count
  of at least 1), and the app's lists are applied where the model takes them.
- Take Photo and Take Bracket apply the app's lists before they ask their question, so the
  question names what is taken. This is the same behavior as 1.1.0.
- `IntervalSettings.intervalChoices(_:)` and `countChoices(_:)` take the options.
- `App/NopeUI/Configs/DriveConfig.swift` holds this app's values. The NopeUI pickers, the Light
  pill and the preset name warning read `model.driveOptions` or `presets.maximumNameLength`.
- `PresetText.problem(_:maximumNameLength:)` takes the length. Its string key is unchanged.

Each new Configs file is listed in NopeUI's exception set (`E10000000000000000000E02`), and the
Configs README has a row for each.

## Values moved

| Old location | Config field | Value |
|---|---|---|
| `IdlePause.period` | `TimingConfig.options.idlePause` | 180 s |
| `PreviewRate.idleDelay` | `previewIdleDelay` | 10 s |
| `PreviewRate.constrainedIdleDelay` | `constrainedPreviewIdleDelay` | 3 s |
| `DeviceStatus.lowStoragePhotoCount` | `lowStoragePhotoCount` | 25 |
| `DeviceStatus.lowBatteryLevel` | `lowBatteryLevel` | 0.03 |
| `AstroModel.stopBatteryLevel` | `seriesStopBatteryLevel` | 0.1 |
| `SeriesScreenKeeper.dimmedBrightness` (static) | `dimmedBrightness` | 0.1 |
| `LiveActivityContent.staleMarginSeconds` | `liveActivityStaleMarginSeconds` | 30 |
| `LiveActivityContent.savingStaleSeconds` | `liveActivitySavingStaleSeconds` | 60 |
| `LiveActivityContent.unattendedStaleSeconds` | `liveActivityUnattendedStaleSeconds` | 600 |
| `LiveActivityCoordinator.minimumUpdateInterval` | `liveActivityMinimumUpdateInterval` | 30 s |
| `LiveActivityCoordinator.endedActivityDuration` | `liveActivityEndedDuration` | 120 s |
| `ViewfinderPlaceholder.gray` | `ViewfinderConfig.backgroundWhite` | 0.12 |
| `MotionGravitySource.updateInterval` (static) | `ViewfinderConfig.levelUpdateInterval` | 1/20 s |
| `BracketSettings.frameCounts` | `DriveConfig.options.exposureBracketFrameCounts` | 3, 5, 7 |
| `BracketSettings.steps` | `exposureBracketSteps` | 1/3, 2/3, 1, 2 EV |
| `FocusBracketSettings.frameCounts` | `focusBracketFrameCounts` | 3, 5, 7, 10, 12, 15, 20, 30, 40, 50 |
| `AstroModel.frameCounts` | `astroFrameCounts` | 5, 10, 20, 30, 50, 100, 200, 300 |
| `IntervalSettings.listedIntervals` | `listedIntervals` | 1 s to 3600 s (15 values) |
| `IntervalSettings.listedCounts` | `listedPhotoCounts` | 2 to 999 (11 values) |
| `DriveModel.maximumBurstFrames` | `maximumBurstFrames` | 50 |
| `LightModel.torchLevels` | `torchLevels` | 0.1, 0.25, 0.5, 0.75, 1 |
| `SettingsPresets.maximumNameLength` (static) | `maximumPresetNameLength` | 40 |

## What stayed fixed, and why

Each of these was kept fixed, per B11. Where it is unclear whether a value is a safety limit or a
product choice, it is marked unclear for the maintainer.

- **The viewfinder's gravity (aspect fit).** Unclear. Red Viewfinder's color table mode draws
  its frames by aspect fit only (`ColorTableMode`). The camera screen's layout relies on the
  whole 4:3 frame being shown (`CameraLayout.photoAspectRatio`). Making it a value would need
  the table mode to follow it, which is a feature, not a move.
- **Interval Shooting's ranges.** Unclear. These are `IntervalSettings.intervalRange` (1 s to
  1 h), `countRange` (2 to 999), `durationRange`, `standardDuration`, `listedHours` and
  `listedMinutes`. They keep every stored series valid, and the App Intents repeat them as
  compile-time ranges. The listed values became configuration; the ranges bound them.
- **`Countdown.longestSeconds` (86,400).** Kept fixed: it keeps the deadline's arithmetic from
  overflowing (`SelfTimer.swift`).
- **`LightModel.torchLevelRange` (0 to 1).** Kept fixed: it is AVFoundation's range.
- **The starting values.** These are `BracketSettings.standard`, `FocusBracketSettings.standard`
  and `defaultFrameCount` (10), `AstroModel.defaultFrameCount` (20), `LightModel.defaultTorchLevel`
  (0.25) and `IntervalSettings.standard`. They are what the factory settings and the factory
  camera already set; A17 names lists and ranges, not starting values. Unclear whether the
  maintainer wants them moved too.
- **`KeepScreenOnRule.standard`.** This holds the dim delays, the 30 s Low Power Mode delay and
  the 30-minute limit. It isn't in the design's A18 list, so it was left as it is. Unclear: a
  candidate for `TimingOptions`.
- **The Live Activity ended-duration upper bound (4 hours).** This is the package's own bound;
  no Apple document was found that states the system's limit.

## Siri and Shortcuts constants

The App Intents' parameters are compile-time constants, and they repeat `DriveConfig`'s values:

- Take Photo's count, 1 to 50;
- Take Bracket's frames (`BracketFrameChoice`: 3, 5, 7) and steps (`BracketStepChoice`);
- Take Bracket's focus frames, 3 to 50.

They can't be read from the configuration. A change to `DriveConfig` needs them changed too, and
the Configs README says so. The model still applies the app's lists to every request, so a
value outside the lists is never taken.

## Wording

- No user-facing string changed.
- `HonestyScreen.swift`'s translator comment still names `IdlePause.period`. It was left, so that
  the String Catalog doesn't change.
- Some translator comments in `AssistantQuestions.swift` state 1.1.0's counts ("3, 5 or 7",
  "from 3 to 50"). They are still true for this app's values.

## Checks run

- `scripts/check-repo.sh`, `check-architecture.sh`, `check-security.sh`, `check-no-ai.sh` and
  `check-manual.sh` passed.
- The package's unit tests passed (2,117 tests in 174 suites, plus the other test bundles), as
  did NopeUI's (691 tests in 90 suites). Both ran on the Simulator with coverage.
- `scripts/check-coverage.sh` passed at 100% of lines and regions: NopeCore, NopeCapture,
  NopeDevelop, NopeSigning, NopeWatchLink, `App/NopeUI/Logic` and `App/NopeUI/Configs`.
- `scripts/check-docs.sh --write` regenerated `docs/api/`, and `check-docs.sh` passed.
- `NopeApp` built for testing.
- UI tests were not run.

## What's left

- The maintainer decides on the unclear items above: gravity, Interval Shooting's ranges, the
  starting values and `KeepScreenOnRule.standard`.
- UI tests that exercise the changed call sites run with the release's full suite.

## The Mac's UI test runs, 2026-12-20

- **The affected UI tests:** 162 tests of the files that use the moved values (idle pause, Interval Shooting, Astro, brackets, burst, presets, light, level, Live Activity, screen dimming, status line, viewfinder placeholder, Siri and Shortcuts), on the iOS 27.3 Simulators "iPhone 18 Pro" and "b9 iPhone 18 Pro". 158 passed, 3 were skipped by their own conditions and 1 failed: `testUpLevelIsRedInNightMode`.
- **The failure came from group LT, not UL.** The same test failed on group LT's build alone. Red Viewfinder had moved from the red multiply to the table, and the Debug placeholder's plain gray, shown without a launch argument, wasn't drawn through the table. Fixed in `SimulatedViewfinderPlaceholder.swift`; Release builds never show that placeholder in the camera screen.
- **After the fix:** the fixed test and the 32 other UI tests that use Night Mode or Red Viewfinder (`LevelUpUITests`, `LightAndNightModeUITests`, `AstroNightModeUITests`, and the Night Mode tests of `AstroUITests`, `KeepScreenOnUITests` and `SettingsUITests`) passed, with 1 skipped by its own condition. The six `NopeAppIntentsUITests`, with the Simulator's signing, passed.
- The whole UI suite runs once, on the release's final commit.
