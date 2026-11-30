# Group C: Shutter Sound (#128)

Branch `n110-C`, from `int-1.1.0` at `8e40237` (T1 merged). Plan: [1.1.0.md](../1.1.0.md), 3.3, 4.5 (row R2), 5.3 (row C), 5.9, 5.10 and section 6 (#128); design: [release-1.1.md](../../design/release-1.1.md), sections 2, 6, 24, 35, 39.3 and 40, and `release-1.1/shutter-sound.svg`. Owner decisions 3 to 7 and 82: off by default for everyone, people who update from 1.0.0 included; Settings › Camera with a row on the Accessibility page; not in presets, and Factory Defaults turns it off; the system's sound for each photo of a burst; the Hearing rule reworded as approved. String 3b is used for "on"; string 3 is not in the build.

No flag, no hidden switch and no Q tile: Shutter Sound is a normal setting.

## What changed

### `NopeCore`

- `NopeSettings.shutterSound` (key `NopeSettings.shutterSound`), off when no value is stored: a fresh install, the settings of 1.0.0 (which never stored the key), and a Lock Screen camera with no snapshot. `setShutterSound(_:)`; `reload()` reads it.
- `NopeSettings.Key.presetExcludedKeys`: Assistant Access and Shutter Sound. `makePresetSnapshot()` leaves both out.
- `SettingsPresets`: applying a saved preset keeps Shutter Sound as it is (through an assistant too); Factory Defaults turns it off. Undo puts it back only after Factory Defaults, the one apply that changed it; after a saved preset, undo keeps it as it is now. `NopeSettings.restore(metadata:assistant:shutterSound:)` carries the kept value.
- The Lock Screen camera's snapshot (`makeSnapshot()`) copies every settings key, so it carries Shutter Sound with no change to `NopeSettingsSnapshot` beyond its documentation. `SharedSettings.swift` needed no change: the key has the shared prefix.
- `DeviceCapabilities.allowsSilentCapture` (default `true`), `DeviceCapabilities.shutterSound(isOn:)` and the new `ShutterSoundState` (`off`, `on`, `alwaysOn`, `asksForSilence`), so an interface shows the state without a rule of its own.
- `CaptureRequest.silent` (default `true`, the default setting): whether the photo asks for silence. Like the flash mode, it is per photo and never part of the session's configuration, so a change applies from the next photo.

### `NopeCapture`

- `PhotoSettingsPlan.silent` (default `true`) and `askingForSilence(_:)`; `forCamera(_:)` and `CapturePolicy.photoSettings(_:flashMode:)` keep it; `CapturePolicy.comparisonPlan(for:)` takes it from the request. `CapturePolicy.swift` and `ComparisonCapture.swift` are not in row C's list; no wave 1 group has them (CP has `CapturePolicy.swift` in wave 3). See "Owner or design decisions".
- `PhotoSettingsFactory.suppressesShutterSound(_:supported:)`: silence only when the plan asks for it and the photo output supports it. `makeSettings` and `makeBracketSettings` set `isShutterSoundSuppressionEnabled` from it; their new `shutterSoundSuppressionSupported` parameter defaults to `false`, which never suppresses. `AVCapturePhotoOutput.h` says setting it where `isShutterSoundSuppressionSupported` is `NO` throws `NSInvalidArgumentException` in `capturePhoto(with:delegate:)`, and that the output reports `NO` "in jurisdictions where shutter sound production cannot be disabled" (iOS 18 SDK and later; the app's minimum is 26).
- `SystemCaptureHardware`: the single photo, the bracket and the comparison photo pass `photoOutput.isShutterSoundSuppressionSupported`; preparing (`setPreparedPhotoSettingsArray`) takes no photo and asks for nothing. New `shutterSoundSuppressionSupported()` reads the output's answer on the session queue, for the backend's capabilities (hand-off D2). Coverage-excluded, as before; verified by device checks 1 and 2.

### `NopeUI`

- New `ShutterSoundSettingRow.swift`: `ShutterSoundText` (every string of the feature), `ShutterSoundSettingRow` (the `ExplainedToggle`, whose explanation is string 2 while off and 3b while on; where the system requires the sound, a `SettingsValueLabel` with the value Always On and string 5 or 232 under it, never a dimmed switch) and `ShutterSoundPointerRow` (the Accessibility page's row: speaker symbol, title, value, chevron, the button trait, the hint, Voice Control name "Shutter Sound"; it calls `SettingsNavigation.open(.shutterSound)`, which pops to the Settings list scrolled to the row, as a search result for a list row does).
- `SettingsScreen.swift`: the row in Camera after Pinch and before Burst Limit (design 2.2; Burst Limit is removed by #180, after which the order is the design's). Its state comes from `camera?.capabilities?.allowsSilentCapture`, `true` while unknown. The Accessibility page gets the settings and the capability.
- `SettingsSearch.swift`: `SettingsID.shutterSound`, `.accessibilityShutterSound` (not listed by search) and `.honestyShutterSound` (listed); titles, places, and keywords (the switch: sound, shutter, silent, quiet, mute, click, noise; the entry: sound, silent, shutter, mute, country, region). Offered everywhere, the Lock Screen camera included.
- `AccessibilitySettingsView.swift`: the row in Feedback, after the VoiceOver sentence.
- `HonestyScreen.swift`: the entry The Shutter Sound, last in What iOS May Still Do, after Keep Screen On, with its identifier for search.

### Documents

- `AGENTS.md`, "Hearing": the owner-approved sentence (decision 7), verbatim, in place of "The shutter sound follows the system." Nothing else in AGENTS.md changed.
- `docs/research/capture-and-file-settings.md`: the shutter sound row is "Offered (1.1.0)", with the API rule.
- `docs/design/BURST.md` (the research table, the per-photo cue, the start announcement, 4.3 and the device check list) and `docs/design/level-haptic.md` (section 4): the setting in place of "follows the system". The 1.0.0 decision table of BURST.md is left as recorded.

## Strings added (for the owner's Honesty review)

`Honesty.xcstrings` (each marked H in the design):

| # | Key (English) | Where |
| --- | --- | --- |
| 2 | Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required. | Under the switch while off |
| 3b | On: iOS plays its shutter sound for each photo. | Under the switch while on |
| 5, 232 | On this iPhone, iOS always plays the shutter sound. The app can't turn it off. (device variants: "On this iPad, …", "On this device, …") | Under Always On |
| 230 | The Shutter Sound | Honesty heading |
| 6 | The shutter sound belongs to iOS. Photivra Nope Camera asks for silence unless you turn on Shutter Sound, but in some countries and regions iOS always plays it. | Honesty statement |

`Localizable.xcstrings`:

| # | Key | English |
| --- | --- | --- |
| 1, 7 | Shutter Sound | (one key for the switch and the Accessibility row) |
| 4, 231 | Shutter Sound: Always On | Always On |
| 231 | Shutter Sound: Off | Off |
| 231 | Shutter Sound: On | On |
| 231 | Opens Shutter Sound in Settings. | (VoiceOver hint) |
| — | Search keywords: Shutter Sound | sound, shutter, silent, quiet, mute, click, noise |
| — | Search keywords: The Shutter Sound | sound, silent, shutter, mute, country, region |

Wording notes for the review:

- Strings 2 and 6 name the app by the rule of design section 24 ("Photivra Nope Camera" on first use); the design's section 6 tables still show "nope." there, and give the full-name form only for 5 and 232. Strings 2 and 6 as built are that rule applied, not text the design wrote out.
- String 2 says iOS plays the sound "where it is required" and string 6 "in some countries and regions": no place is named. What "off" sounds like is device check 1; if "off" still sounds somewhere, strings 2 and 6 are cut back to what was heard (plan, 4.5).

## Tests

New tests:

- `Tests/NopeCoreTests/ShutterSoundTests.swift` (21 tests with their arguments): off on a fresh install and with the settings of 1.0.0; storage, a launch argument string, a reload from another process; the key is shared and excluded from presets; the snapshot carries it both ways, a Lock Screen camera without a snapshot (or with an empty one) uses off, and a snapshot with every setting changed stays within the 4 KB `appContext`; a preset snapshot leaves it out; a saved preset never changes it (each combination, in the app and through an assistant), nor does a preset saved by 1.0.0 (a snapshot without the key) or a preset that holds the key; Factory Defaults turns it off (both ways); undo after Factory Defaults brings it back, undo after a saved preset keeps it; `restore` with and without a value; `allowsSilentCapture`'s default; the state for every combination of choice and capability; only Off asks for silence; the request's default and its `silent` following the state.
- `Tests/NopeCaptureTests/ShutterSoundTests.swift`: the decision for every combination of silence and support; single photos (RAW, HEIF, JPEG), every frame of a bracket and the comparison photo, for every combination; nothing suppressed without the output's answer; `silent` kept through `forCamera`, `askingForSilence` and the flash path, with nothing else changed; the session's configuration is the same either way.
- `Tests/NopeUITests/ShutterSoundTests.swift`: the row's identifier, group, place and order (after Pinch, before Burst Limit); search by its name and each keyword; the Honesty entry found by "sound" and "silent", on the Honesty page; the Accessibility row not listed and its navigation to the switch; offered in the Lock Screen camera; the values and the hint.
- `SettingsPresetsTests.notSettings` gains `shutterSound`, so the test that every setting is saved in a preset knows it is left out on purpose.
- `App/NopeAppUITests/ShutterSoundUITests.swift`, 8 UI tests: the row off by default with each explanation, in light and dark (string 3 is not shown), with audits; Night Mode (all red, audit); the largest text size and right to left (audits); search by sound, silent, mute and the name, both results, choosing each (the row scrolled into view; Honesty opened at the entry); the Honesty entry last in What iOS May Still Do, heading and statement; the Accessibility row's value Off and On, the switch never on that page, after the VoiceOver sentence, and choosing it shows Settings scrolled to the switch with the same value; the Accessibility row in Night Mode and at the largest text size; a saved preset keeps it and Factory Defaults turns it off. Added to `scripts/ui-test-shards.txt` at twice their local times, marked "e", in the shards with the least time (`scripts/ui-test-shards.sh check` passes).

Results (2026-11-29, iOS 27.2 Simulator, Xcode 27.2, on the app code of `039ae56`, with the UI test file as committed after it):

- `xcodebuild build-for-testing`, scheme `NopeApp`: passes on iPhone 18 Pro and on iPad Air 11-inch (M4) (the app, the Lock Screen camera extension, the widget extension, the watch app and both UI test bundles).
- Unit tests, scheme `NopeKit-Package`, on iPhone 18 Pro with coverage and the atomic counters (TESTING.md, "Unit tests and coverage"): 1,660 tests pass on the first run (261, 56, 35, 1,172 and 136). `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,073/9,073 lines and 4,820/4,820 regions; NopeCapture 957/957 and 435/435).
- `scripts/check-architecture.sh` (and its tests), `scripts/check-security.sh`, `scripts/check-manual.sh` and `scripts/check-localization.sh` pass. `scripts/check-repo.sh` fails only on `llms.txt` not listing the notes files (this one included).
- UI tests, once each with `scripts/run-ui-test-shard.sh --only` (retry and second run off): the 8 new tests and 18 tests of the screens this group changed (the Settings audits in dark and light, at the largest text size and right to left; the root rows; search by every row's name, the camera pointers, Night Mode search; the Burst Limit row, its sizes and search; the Pinch row's audits; the Honesty entries in both forms and at the largest size, right to left and in Night Mode; the Accessibility page's fade and level sentences; Settings in Night Mode).
  - iPhone 18 Pro: 25 passed, 1 failed: `testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize` counted 90 non-red pixels on the Accessibility page in Night Mode. The screen recording's last frame shows every row red; the pixels are the navigation bar's back button, which the system draws as glass (the reason `AssistantAccessUITests` leaves it out). The test now leaves out only the back button, as that test does.
  - iPad Air 11-inch (M4), after the fix: 26 of 26 passed.
  - Slot 1 (the original Simulators); other groups ran on slots 2 and 3 during the iPad run.
- Not run: the full shards, the watch tests, and the iOS 26.5 shard (final local run). Device checks 1 and 2 (plan, section 7) are not done: nothing here is measured on a device.

## Hand-offs

These lines are in other groups' files, so they are not on this branch. Until they land, every photo asks for silence where the system allows it (the default state), turning Shutter Sound on changes the row but not yet the capture, and the Always On row is shown only by a device whose output reports no support once D2 lands.

- **D, `Sources/NopeCore/CameraModel.swift`:**
  - D1. A property read when each capture is requested:
    ```swift
    /// Whether Shutter Sound is on (``NopeSettings/shutterSound``), read when each photo is
    /// requested, so a change applies from the next photo (issue #128).
    public var shutterSoundIsOn = false
    ```
    and in `capture(onceBracket:appliesBracketInApp:)`: `CaptureRequest(lens: lens, metadata: plan, flashMode: …, silent: !shutterSoundIsOn)`.
  - The same `silent: !shutterSoundIsOn` in `CameraModel+Drive.swift` (`takeFrames`, the burst, interval and Astro loop; P has the file in wave 1, E and F in wave 2) and in `CameraModel+FocusBracket.swift` (the focus bracket's request). Unit tests in `CameraModelTests`/`BurstTests`: the request's `silent` follows the property for a single photo, a burst frame, an exposure bracket, a focus bracket and the comparison photo.
- **D, `Sources/NopeCapture/AVFoundationCaptureBackend.swift`:**
  - D2. `capturePhoto`: `CapturePolicy.photoSettings(configuration.photoSettings, flashMode: request.flashMode).askingForSilence(request.silent)`; `captureBracket`: `configuration.photoSettings.askingForSilence(request.silent)`; `deviceCapabilities()`: `DeviceCapabilities(lenses: lenses, allowsSilentCapture: await hardware.shutterSoundSuppressionSupported())`, with `func shutterSoundSuppressionSupported() async -> Bool` added to the `CaptureHardware` protocol (`CaptureHardware.swift`) and to the test fakes (`AVFoundationCaptureBackendTests`, `ComparisonCaptureTests`). `SystemCaptureHardware` already has it. Backend tests: the plan's `silent` follows the request for a photo, a bracket and the comparison photo (the comparison path already does, through `comparisonPlan(for:)`).
- **D, `Sources/NopeCore/SimulatedCaptureBackend.swift`** (plan 5.3: "C's one recorded flag is added at integration"): record each request's `silent` (for example `public private(set) var silentRequests: [Bool]`) and expose it to the UI tests the way the backend's other recorded values are.
- **P, `App/NopeApp/DebugTools/SimulatedCameraLaunch.swift`** (5.9): a launch argument that simulates a device where the system requires the sound, `-NopeSimulatedShutterSoundRequired`, building the scenarios' capabilities with `DeviceCapabilities(lenses: lenses, allowsSilentCapture: false)`. It simulates hardware; it turns nothing on or off.
- **J, `App/NopeApp/NopeApp.swift` and `App/NopeCaptureExtension/NopeCaptureExtension.swift`:** beside the `settings.save` line in each, `.onChange(of: settings.shutterSound, initial: true) { _, isOn in model.shutterSoundIsOn = isOn }`. The extension's settings come from the snapshot, so the Lock Screen camera follows the app's choice, and with no snapshot uses off.
- **Integration, `App/NopeAppUITests/ShutterSoundUITests.swift`:** once P's argument exists, add the Always On test (design 2.2 and 2.4: the value, not a switch, with string 5, or 232 on iPad; the Accessibility row's value Always On):
  ```swift
  @MainActor
  func testShutterSoundIsAlwaysOnWhereTheSystemRequiresIt() throws {
      let app = launch("allow", extraArguments: ["-NopeSimulatedShutterSoundRequired"])
      continuePastFirstRun(app)
      openSettings(app)
      let row = settingsElement(app, "settings.shutterSound")
      XCTAssertTrue(self.row(row, shows: "Always On"), row.debugDescription)
      XCTAssertFalse(row.switches.firstMatch.exists, "a value, not a switch")
      let reason = isPad
          ? "On this iPad, iOS always plays the shutter sound. The app can't turn it off."
          : "On this iPhone, iOS always plays the shutter sound. The app can't turn it off."
      XCTAssertTrue(self.row(row, shows: reason), row.debugDescription)
      try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
      open(app, row: "Accessibility")
      let pointer = app.buttons["settings.accessibility.shutterSound"]
      XCTAssertTrue(pointer.waitForExistence(timeout: 5))
      XCTAssertTrue(pointer.label.contains("Always On"), pointer.label)
  }
  ```
  and a UI test, once D1 and the recorded flag exist, that a photo taken with the switch off records `silent` and one taken with it on does not.
- **Integration, `App/NopeAppUITests/SettingsUITests.swift`:** `settingsRootRows` gains `"settings.shutterSound"` after `"settings.focusOnFaces"` (the test passes without it; with it, the order is checked there too).
- **Integration, `CHANGELOG.md` and the release notes:** first lines, as decision 3 asks: "Shutter Sound is a new setting in Settings › Camera, and it is off for everyone, including people who update: Photivra Nope Camera now asks iOS to take each photo silently, and iOS still plays the sound where it is required. Turn Shutter Sound on to hear iOS's shutter sound for each photo."
- **Integration:** two more places that still say the shutter sound "follows the system" (the review's F2): `docs/TESTING.md`, the burst device check ("the shutter sound follows the system", near line 2083), and `docs/design/burst.html`, the table "What the iPhone can do", last row ("The sound follows the system and the region"). Neither file is row C's.
- **Integration:** design `release-1.1.md`, 2.2 table, row "Siri and Shortcuts" ("No action changes it in 1.1.0"): it should read "No action turns it on; Factory Defaults turns it off, also through Shortcuts." (owner, 2026-11-29; the build already behaves so).
- **Integration:** `docs/api/` for the new `NopeCore` symbols (`NopeSettings.shutterSound`, `setShutterSound(_:)`, `DeviceCapabilities.allowsSilentCapture`, `shutterSound(isOn:)`, `ShutterSoundState`, `CaptureRequest.silent`); `docs/ARCHITECTURE.md` if it lists `DeviceCapabilities`' values; `llms.txt` lists this file or the notes are removed; `docs/TESTING.md`, "On-device checks": device checks 1 and 2 recorded there with the group.
- **K (wave 4):** the Honesty entry is C's (design 12.1); K's sweep should keep strings 2 and 6 in step with what device check 1 records.
- **ML (wave 4):** the Learn More link on the Camera row goes to `shutter-sound` (manual design, 20.4: Camera keeps Focus on Faces, Half-Press and Shutter Sound).

## Help topics affected (for MW)

- `shutter-sound` (new, reference): the switch in Settings › Camera, off by default for everyone including people who update; "on" is iOS's sound for each photo (string 3b, nothing about the ringer or the volume); Always On where the system requires the sound, with its reason; every row of the design's 2.2 table (burst: the system's sound for each photo; bracket and focus bracket: every frame; interval and Astro: every photo; the watch, Siri and Shortcuts, headphones, volume buttons and Camera Control: the same setting; the Lock Screen camera: the same setting, off with no settings copy; Compare: the same; presets: not stored or changed; no action turns it on; Factory Defaults turns it off, also through Shortcuts). Quote the strings with `{ui:…}` tokens.
- `honesty-screen`: the new entry The Shutter Sound.
- `find-a-setting`: search finds it by sound and silent.
- `presets`: Shutter Sound is not in presets; Factory Defaults turns it off.
- `burst` and the drive mode topics, if they mention the shutter sound.
- The Accessibility topic that lists the Accessibility page (`voiceover` or `voice-switch-keyboard`), for the Shutter Sound row in Feedback.
- `lock-screen-settings`: the Lock Screen camera follows the setting from its settings copy.

## Owner decisions (2026-11-29, after the design lead's review: merge)

1. `CapturePolicy.swift` and `ComparisonCapture.swift` stay on this branch.
2. The wiring lines (D1, D2, J and P's launch argument) land by hand-off or at integration, as listed above.
3. Strings 2 and 6 use "Photivra Nope Camera", as built (the owner's rule of 2026-11-24: Settings and Honesty texts use the full name). String 5 on iPhone stays "The app can't turn it off."
4. Undo as built: it puts Shutter Sound back only after Factory Defaults.
5. The Honesty entry stays its own search result, as built.
6. Factory Defaults turns Shutter Sound off, through Shortcuts and Siri too; no action turns it on. The wording says so in `NopeSettings.shutterSound`'s documentation and in the `shutter-sound` topic list above; the design's 2.2 table is an integration item.
7. Kept as written above: the Always On UI test for integration, and device checks 1 and 2 (still to do on the phone).

## Review fixes (2026-11-29)

- F1: the wording of decision 6.
- F2: the two integration items above.
- F3: the Accessibility row's Night Mode check leaves out only the back button.
- F4: the position checks in the UI tests are unconditional: Focus on Faces and Burst Limit around the row; Keep Screen On and the heading What No App Can Remove around the Honesty entry; the VoiceOver sentence before the Accessibility row.
- F5: `aPresetSavedBy100KeepsIt` builds its preset from a snapshot without the key, as 1.0.0 saved them; `aPresetThatHoldsTheKeyStillDoesntChangeIt` covers a preset that holds it.
- F9: the Hearing rule in AGENTS.md is wrapped to the file's width; its text is unchanged.

Results after the fixes (2026-11-30, at `dd01f20`, Simulator slot 1, iOS 27.2):

- `build-for-testing` NopeApp: passes on iPhone 18 Pro and iPad Air 11-inch (M4).
- Unit tests with coverage and the atomic counters: 1,661 tests pass on the first run (261, 56, 35, 1,173 and 136); `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,073/9,073 lines and 4,820/4,820 regions; NopeCapture 957/957 and 435/435).
- `ShutterSoundUITests`, once on each device with `scripts/run-ui-test-shard.sh --only` (retry and second run off): 8 of 8 passed on iPhone 18 Pro, and 8 of 8 on iPad Air 11-inch (M4).
