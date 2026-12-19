# Developer base, wave 2: group XS

Notes of group XS of release 1.2.0 (issue #206, part 4): the settings store, the app's
configuration and the metadata policy. The design is `DB-wave2-design.md`, sections 0, 2, 3, 6
and 8. These notes are removed before the release pull request.

## XS

### What was built

- **Settings store** (`Sources/NopeCore/SettingsStore.swift`).
  - `SettingsStoring`: `object`, `set`, `removeValue`, `keys(withPrefix:)`, `observeChanges(_:)`, and typed reads. The default typed reads convert as `UserDefaults` documents, including the strings that launch arguments give.
  - `SettingsStoreObservation` ends its observation when it is released.
  - `UserDefaultsSettingsStore` forwards every call to the `UserDefaults` method the settings used in 1.1.0, so every key, stored type and conversion is unchanged, and an update from 1.1.0 keeps every setting. It is `@unchecked Sendable`, citing Apple's statement that `UserDefaults` is thread-safe.
  - `InMemorySettingsStore` is the second implementation, for tests and for building a factory snapshot. Its observers are called synchronously, as `UserDefaults.didChangeNotification` is.
- **`NopeSettings` over the store.**
  - `init(store:configuration:)` is the designated initializer. `init(defaults:)` remains as a convenience: `UserDefaultsSettingsStore` with `.standard`.
  - Every read and write goes through the store. `SharedSettingsSync` observes the store instead of `NotificationCenter`.
  - `AssistantSession` and `GuideInvitation` gain `init(store:)`, and keep `init(defaults:)` and `init(settings:)`. `SettingsPresets`, `OverlayOptions`, the snapshot code and the lock-screen copy use the store.
- **`NopeConfiguration`** (`Sources/NopeCore/NopeConfiguration.swift`). It holds:
  - `metadataPolicy`;
  - `factorySettings`, a `NopeSettingsSnapshot` (decision 202);
  - `factoryCamera`;
  - `itemsOnWhenCustomizing`, the privacy-switch defaults when "Remove all optional details" is turned off.

  `.standard` is the 1.1.0 behavior: `.standard` policy, the empty `SettingsPreset.factorySettings`, `CameraSetup.factory` and `MetadataItem.standardItemsOnWhenCustomizing`.
- **Factory layer** (`SettingsReader` in `NopeSettings.swift`). A setting is read from the store, then from the factory snapshot, then from the package default.
  - A key the store holds always comes from the store, so unreadable stored save settings still fall back to `SaveSettings()`, the most private choice.
  - Only settings keys are taken from the snapshot. The factory values are never written, and a snapshot or preset holds stored values only.
  - Factory Defaults removes the stored values, so every setting returns to its factory value. The camera goes to `configuration.factoryCamera`. The reset rules are unchanged: presets kept, Assistant Access off, the tip counter removed.
- **`MetadataPolicy`** (`Sources/NopeCore/MetadataPolicy.swift`). `.standard` is `MetadataField.catalog`.
  - `MetadataPlan` carries it (`policy`, `.standard` by default). The allowlist, the written properties and the read-back all follow it.
  - `Artist`, `Copyright` and `Software` are written only when the policy holds them. A DNG keeps its four required TIFF fields whatever the policy holds.
  - `PhotoDetails` names tags and items from the plan's policy.
  - `MetadataField.init` is public, so an app can add a field.
  - `PhotoSaver` takes `metadataPolicy` (see "Hand-over to SG").
- **Answers to the design's section 7.**
  - (1a) The factory camera applies on Factory Defaults only. Starting the camera does not apply it, which `FactorySettingsTests.factoryDefaultsSetsTheFactoryCamera` checks.
  - (2a) The policy covers fields and switch defaults only. The method stays fixed: built from the allowlist, read back, fail closed.
- **App.**
  - `App/Brand/Configuration.swift` declares `NopeConfiguration.app`, equal to `.standard`.
  - `App/Brand/Brand.xcconfig` sets `NOPE_DISPLAY_NAME = nope.` and `NOPE_CONTROL_KIND_PREFIX = com.photivra.nope.controls`.
  - `NopeControlKindPrefix` is added to `App/NopeApp-Info.plist` and `App/NopeControls/Info.plist`. `NopeControlKind` in `App/Shared/SharedSettings.swift` reads it through `SharedSettingsStore.controlKindPrefix(infoDictionary:)`.
  - `NightModeControl.swift` (:51, :79) and `SimulatedCameraLaunch.swift` (:259 to :265) use `init(store:configuration:)`. The controls target does not compile `App/Brand`, so `NightModeControl.swift` passes `.standard`, which equals `.app` (see "Hand-over to XD").
  - The built Info.plists of the app and the controls extension hold `NopeControlKindPrefix = com.photivra.nope.controls` and `CFBundleDisplayName = nope.`, as before.
- **Comments.** `SharedSettings.swift` :28, `AssistantAccess.swift` :76 and `MetadataSettings.swift` :41 in NopeCore no longer name the app.
- **Docs.** `docs/PRIVACY.md`, "Metadata plan": the documented allowlist is `MetadataPolicy.standard`, and another app's policy is that app's statement.
- **Tests** (`Tests/NopeCoreTests/`).
  - `SettingsStoreTests`: both stores with the same assertions for every method, every typed read, and observation ending on release.
  - `SettingsStoreSecondImplementationTests`:
    - a round trip, presets, snapshots and the sync through `InMemorySettingsStore`;
    - the pre-`NopeSettings` "Manual controls" key;
    - the guide and the assistant session.
  - `FactorySettingsTests`, which also holds the design's `NopeConfigurationTests`:
    - `.standard` written out as 1.1.0, including the customizing items;
    - a second configuration through first launch, a stored value winning, unreadable stored save settings, an unreadable and an empty factory snapshot, the reader's typed reads, Factory Defaults with Undo, a preset on top, the factory camera, the customizing items and reload.
  - `MetadataPolicyTests`:
    - `.standard` equals the catalog and builds the 1.1.0 allowlists;
    - an extra field follows its switch;
    - a field in the policy but not in the file passes;
    - a policy without a field rejects a file that carries it;
    - a policy without `UniqueCameraModel` fails every DNG;
    - a policy without `Software`, `Artist` and `Copyright` writes none of them;
    - the details follow the policy;
    - the saver writes and checks with its policy. This is the saver case the design placed in `NopeCaptureTests`; `PhotoSaver` is in NopeCore.
  - `SharedSettingsTests`: the control-kind prefix cases (valid, missing, wrong type, empty, unfilled `$(`).

### Files added to XS's list

- `Sources/NopeCore/LockScreenCopyStatus.swift`: it removed stored settings through `UserDefaults`, so it now uses the store. No other group owns it.
- Existing tests that used `NopeSettings.defaults` or `OverlayOptions(defaults:)`, or that list the settings' stored properties:
  - `Tests/NopeCoreTests/ViewfinderOverlayTests.swift`, `ExposureBandsTests.swift` and `ShutterSoundTests.swift`: call sites only.
  - `SettingsPresetsTests.swift` and `SharedSettingsTests.swift`: the "not a setting" property lists name `store` and `configuration` instead of `defaults`.
- The design lists `PhotoSaver.swift` under NopeCapture; it is `Sources/NopeCore/PhotoSaver.swift`.

### Hand-over to XD (exact lines)

`App/NopeCamera.xcodeproj/project.pbxproj`. Each of the eight lines :700, :724, :787, :807, :828, :846, :863 and :886, now `INFOPLIST_KEY_CFBundleDisplayName = nope.;`, becomes:

```
				INFOPLIST_KEY_CFBundleDisplayName = "$(NOPE_DISPLAY_NAME)";
```

`App/NopeApp/NopeApp.swift`:

- :35 becomes
  ```swift
  private static let sharedSettings = NopeSettings(
      store: UserDefaultsSettingsStore(makeSettingsStore()), configuration: .app)
  ```
- The saver at :561 to :568 ends with
  ```swift
  previewer: previewer, makesPreviews: makesPreviews, shareStaging: ShareStaging(),
  metadataPolicy: NopeConfiguration.app.metadataPolicy)
  ```

`App/NopeCaptureExtension/NopeCaptureExtension.swift`:

- :51 becomes
  ```swift
  @State private var settings = NopeSettings(store: UserDefaultsSettingsStore(.standard), configuration: .app)
  ```
- The saver at :164 to :170 ends with
  ```swift
  appVersion: version, softwareName: NopeBrand.app.softwareName, thumbnailer: ImageIOThumbnailer(),
  metadataPolicy: NopeConfiguration.app.metadataPolicy)
  ```

Optional, in the project file: add `App/Brand/Configuration.swift` to the NopeControls target. Make `App/Brand` a synchronized group of NopeControls, with membership exceptions for `Brand.swift`, `Brand.xcconfig` and `README.md`. The two lines in `App/NopeControls/NightModeControl.swift` (:51, :79) can then pass `.app` instead of `.standard`. Until then they pass `.standard`, which equals `.app`.

`App/NopeApp/DebugTools/SimulatedSaving.swift:301` builds a `MetadataPlan` with the default policy. That equals `.app`'s today. If `.app` ever gets another policy, pass it there too.

`docs/ARCHITECTURE.md`, a paragraph for the section on `NopeCore`'s settings:

> **Settings store and configuration.** `NopeSettings` reads and writes through `SettingsStoring`. `UserDefaultsSettingsStore` wraps a `UserDefaults` (the App Group's suite in the app and its extensions) and keeps every key and stored type of 1.1.0. `InMemorySettingsStore` holds values in memory, for tests and for building a factory snapshot. The app passes its `NopeConfiguration` (`App/Brand/Configuration.swift`, `.app`) to `NopeSettings(store:configuration:)`, and its `metadataPolicy` to `PhotoSaver`. The configuration holds the metadata policy (the fields a file may carry and their switches; `.standard` is the allowlist in `docs/PRIVACY.md`), the factory settings snapshot that a setting is read from when the store holds no value, the camera that Factory Defaults returns to, and the items that come on when "Remove all optional details" is turned off. `.standard` is this package's behavior, and Photivra Nope Camera's `.app` equals it.

`scripts/affected-tests-rules.txt`: no new lines are needed.
- `SettingsStore.swift` matches `full Sources/NopeCore/*Settings*`.
- `NopeConfiguration.swift`, `MetadataPolicy.swift` and `App/Brand/Configuration.swift` fall to the last rule, `full *`.

### Hand-over to SG (`Sources/NopeCore/PhotoSaver.swift`)

The task brief names SG as this file's owner; the design (6.4) lists it under XS. XS changed only these lines, in commit 8f1e6aa3:

- A new stored property, after `softwareName`:
  ```swift
  public let metadataPolicy: MetadataPolicy
  ```
  It comes with its DocC comment.
- In the initializer:
  - the last parameter, after `copyImageDataCheck`: `metadataPolicy: MetadataPolicy = .standard`;
  - its DocC line;
  - the assignment `self.metadataPolicy = metadataPolicy`.
- `plan(for:)` becomes `MetadataPlan(settings: settings, appVersion: appVersion, softwareName: softwareName, policy: metadataPolicy)`. Its DocC summary now mentions the policy.

### Hand-over to the group that owns `CameraModel`: factory camera values at first launch

The maintainer answered the design's question 1 on 2026-12-19 with (b): an app's own factory camera values (`NopeConfiguration.factoryCamera`) apply at first launch too, not only on Factory Defaults. XS built the Factory Defaults part. The first launch is in `CameraModel`, outside wave 2, so a later group builds it:

- On a fresh install (no stored camera state), `CameraModel` starts from `configuration.factoryCamera`, the same values Factory Defaults applies.
- Tests: a second factory camera setup is what a fresh install opens with; with `NopeConfiguration.standard` (Photivra Nope Camera's `.app`), a fresh install still opens in full auto on the default lens, as in 1.1.0; an update from 1.1.0 with stored camera state keeps that state.

### Left for group PR (the promise check)

The privacy promises (docs/PRIVACY.md, the Honesty screen, the store text) describe `MetadataPolicy.standard` and the 1.1.0 defaults. They hold for Photivra Nope Camera only while `NopeConfiguration.app` keeps all of these:

- `metadataPolicy == .standard`;
- a factory snapshot that keeps the private defaults: "Remove all optional details" on, Location off, Sign Each Photo off, Assistant Access off;
- `itemsOnWhenCustomizing` with Location off.

`.app` equals `.standard` today, but no test checks it: `App/Brand/Configuration.swift` is compiled only into the app targets, which have no unit tests. Group PR adds that check, for example a repository check or an app-target test that `NopeConfiguration.app == .standard`, or one that checks each item above. PR also decides whether a changed `.app` must change the Honesty wording.

Known limit: `MetadataComparison`, `ShareWithoutDetails` and `PhotoDetailsValues.value(of:in:appName:)` still name tags from `MetadataField.catalog`. With `.standard` this is the same list. With another policy, a field outside the catalog shows by tag number in those places.

### Checks run

There was no Simulator run and no `xcodebuild test`, because a full Simulator run was in progress on the Mac. Unit tests and coverage (`scripts/check-coverage.sh`) are for the coordinator to run.

- `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS' -derivedDataPath <scratch>/dd-xs CODE_SIGNING_ALLOWED=NO`: exit 65.
  - Every module and test target of XS's change compiled.
  - The failures are 12 errors in `Tests/NopeSigningTests`: `SimulatorSoftwareKeyProvider` and `SimulatorSoftwareSigningKey` are compiled only for `targetEnvironment(simulator)`, so a device build of those tests fails. XS did not change those files, and the errors are the same without XS's change.
- `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch>/dd-xs/sim CODE_SIGNING_ALLOWED=NO`: **TEST BUILD SUCCEEDED**.
  - Every test target compiled, including the four new test files.
  - This boots no Simulator.
  - Its only warnings are in `Tests/NopeUITests`, files XS did not change.
- `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath <scratch>/dd-xs/app CODE_SIGNING_ALLOWED=NO`: **BUILD SUCCEEDED**.
- `scripts/check-repo.sh`: "repository checks passed", exit 0, both before and after this note was added. `llms.txt` does not list this note; integration adds it.
