# Developer base: design for decision 209, the interface moves into the app (#202, #206)

Plan: the 1.2.0 developer base plan, sections 3.x, 5.1 to 5.7, 6, 7 and 8, decisions 175 to 208.
Earlier notes: [DB-wave1.md](DB-wave1.md) section 6 (BR), [DB-wave2-design.md](DB-wave2-design.md) (its section 9 holds the first measurements), [DB-wave2-XS.md](DB-wave2-XS.md), DB-wave2-XD.md (on branch `db-XD`).

**Decision 209 (the maintainer, 2026-12-19).** NopeUI moves out of the package into the app. All of Photivra Nope Camera's content lives in the app: screens, strings and String Catalogs, the Honesty text, themes, the manual, its metadata choices and its factory defaults. The package keeps only logic (`NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning`), `NopeViewfinder` and `NopeWatchLink`, and an app passes its own defaults. Added the same day: NopeUI's tests are not part of the package either; they move into the app's own unit-test target, and the package's test command (decision 198) runs only the package modules' tests.

**How this note was made.** Read on branch `db-XS` (`5969c89d`: `int-1.2.0` with BR and XS) and on `db-BS` (`1a677ce7`: the same with XD merged; BS itself wrote no code). Nothing was built, run on a Simulator, changed, committed or pushed. `scripts/check-brand.sh` was run (it only reads). A number marked **measured** was counted on those trees with `find`, `grep` or `wc`. A statement about what Xcode, the linker or the system does that was not tried is marked **Assumption**, with the step that settles it.

## 0. In short

| | |
| --- | --- |
| What moves | `Sources/NopeUI/` (105 Swift files, 48,665 lines, its DocC catalog and 1.4 MB of resources) and `Tests/NopeUITests/` (68 files, 9,438 lines) move under `App/`. From NopeCore: the themes (`NopeTheme.swift` without `NopeRGB`, about 550 lines), `HelpScreen`, and this app's choice of details that come on when customizing. |
| Target shape | One embedded framework target, `NopeUI`, in the Xcode project, linked by the app and the Lock Screen camera. One unhosted unit-test target, `NopeAppUnitTests`. |
| `Package.swift` | Three entries go (product, target and test target `NopeUI`). After XD's merge the package has six products and no resource bundle. |
| The package's defaults | `NopeConfiguration` has no default and no `.standard`: an app passes all four values. The package keeps one named metadata policy that is nobody's brand, `MetadataPolicy.documented`, and its built-in "automatic, off, most private" value of each setting. |
| Groups | Two new groups, in this order after XS and XD are merged: **UM** (the move, mechanical, M) and **UD** (the package's defaults, the themes and the brand's leftovers, M). BS, XT and XH are retired. PR shrinks. EX grows by about a day. |
| Decisions changed | 180 (the Q menu half), 181, 182, 196, 201, 202 (their "default" wording), and section 5.1's stable tier. Wave 2 design questions 3 and 4 no longer need building. |
| Questions | Three, in section 7. |

## 1. What moves, and where

### 1.1 The files (measured)

| From | To | Count |
| --- | --- | --- |
| `Sources/NopeUI/*.swift` | `App/NopeUI/*.swift` | 105 files, 48,665 lines |
| `Sources/NopeUI/NopeUI.docc/` | `App/NopeUI/NopeUI.docc/` | 1 article |
| `Sources/NopeUI/Resources/Localizable.xcstrings`, `Honesty.xcstrings` | `App/NopeUI/Resources/` | 922 and 432 entries; no key, value or comment changes |
| `Sources/NopeUI/Resources/Manual/` (`en.lproj/manual.json`, 8 images) | `App/NopeUI/Resources/Manual/` | 384 KB |
| `Sources/NopeUI/Resources/GPL-3.0.txt`, `NOTICE.txt`, `THIRD-PARTY-NOTICES.txt`, `C2PA-LIBRARY-LICENSES.txt` | `App/NopeUI/Resources/` | 624 KB |
| `Tests/NopeUITests/*.swift` | `App/NopeAppUnitTests/*.swift` | 68 files, 9,438 lines |

- **The folder and the module keep the name `NopeUI`.** The 13 app files that `import NopeUI` (12 in `App/NopeApp`, 1 in `App/NopeCaptureExtension`, measured) and the 63 test files with `@testable import NopeUI` need no edit, and scripts, design notes and the manual's facts that name a NopeUI file change only the folder prefix.
- **Nothing is renamed inside the folder.** Every file keeps its name, so `git mv` is a pure rename and history follows each file (`git log --follow`).
- **The watch app and the controls extension are untouched:** they link only NopeCore (measured in `project.pbxproj`).

### 1.2 The licence and notice files

The four text files are this app's bundled copies: `NOTICE.txt` and `THIRD-PARTY-NOTICES.txt` begin with this app's name, and About shows them. They move with the interface.

The package's own licence and notices stay where they already are, at the repository's root, which every checkout of the package holds: `LICENSE`, `NOTICE`, `THIRD_PARTY.md`, `c2pa-lib/CRATES.md` and `Vendor/c2pa-swift/`'s licence files. The package ships no resource bundle after the move (measured: `NopeUI` is the only target with `resources:`).

An app built on the package must still ship the licence texts of what it links (the GPL, the DNG notice, the C2PA library's crates, Apple's Swift packages). It gets them from the same generator this app uses: `scripts/third_party_notices.py` gains an `--output <folder>` argument (its `RESOURCES` constant becomes `App/NopeUI/Resources`, the default). The guide (group DG) says so, and the example app (group EX) uses it. `scripts/check-brand.sh` keeps its allowance for these four file names in built products.

### 1.3 The manual

- **The built manual** (`manual.json` and its images) is the app's resource and moves (1.1).
- **The source stays in `manual/`** at the repository's root, with `manual/FORMAT.md`, `manual/facts.json` and `manual/released-ids.txt`. It is not inside the package's `Sources/`, no package target reads it, and it is also the source of the site's Help. Moving it would change the site's build and `pages.yml`'s path filters and take nothing out of the package.
- **The build scripts stay in `scripts/`** (`build-manual.py`, `manual_tool.py`, `check-manual.sh`, `site_manual.py`, `capture-manual-shots.sh`); their output and source paths change from `Sources/NopeUI/` to `App/NopeUI/`.
- **No placeholder for the app's name is added** (wave 2 design, 1.7): the manual is this app's and names it.
- **The manual's format stays in NopeCore:** `Manual.swift`, `ManualSearch.swift` and `ManualTopicID` (855 lines, measured) decode and search a help file and hold no topic. They are logic under the coverage gate, and moving them would add nothing to what an app can do. `HelpScreen`, in the same file as `ManualTopicID`, lists this app's screens that have a Help link (8 cases) and is read only by NopeUI (8 files, measured): it moves to `App/NopeUI/Logic/HelpScreen.swift` in group UD.
- `Tests/NopeCoreTests/ManualFixture.swift` reads the app's committed `manual.json`. Its small fixtures stay; `committedFile` and the tests of `ManualTests` and `ManualSearchTests` that read the committed file move to `App/NopeAppUnitTests/` (group UM), so no package test reads an app file.

### 1.4 The target shape: one embedded framework

**Chosen: a framework target `NopeUI` in `App/NopeCamera.xcodeproj`**, with `App/NopeUI/` as its synchronized folder. The app and the Lock Screen camera link it; the app embeds it once (`NopeApp.app/Frameworks/NopeUI.framework`); the extension finds it through the run path `@executable_path/../../Frameworks`. It links the package product `NopeCore` only.

Reasons, against membership of the 105 files in both targets:

| | Framework | Membership in both targets |
| --- | --- | --- |
| Compiled | Once | Twice (48,665 lines in each of two targets) |
| Code in the installed app | One copy | Two copies, as today: the package product is linked statically into the app and into the extension |
| Resources (1.4 MB before compiling) | One copy, in the framework | One copy in each bundle, or a lookup from the extension into the app's bundle |
| `bundle: .module` (1,191 uses, measured) | One new file, `App/NopeUI/ModuleBundle.swift`, gives `Bundle.module` as the framework's bundle; no call site changes | Each use must become the main bundle, and the extension's main bundle is the extension |
| Module name | `NopeUI` stays; `public` and `internal` keep their meaning, so the interface still can't reach the app's wiring | The views join the modules `NopeApp` and `NopeCaptureExtension`; 13 imports go and 63 test imports change |
| Unit tests | Link the framework; no host app | Need the app as host, which starts the app, its camera wiring and its launch arguments for every unit-test run |
| Architecture check | "Files under `App/NopeUI/` import only NopeCore, Foundation and SwiftUI" stays checkable by folder | The same by folder, but nothing in the build keeps app code and views apart |

- **App Store size. Assumption:** not larger than 1.1.0. The interface's code and resources are in the product once instead of twice. Group UM measures it as its first step (section 6.3) and reports the Release product's size before and after.
- **The extension's memory. Assumption:** not higher in a way that matters. The Lock Screen camera shows `CameraScreen`, which reaches most of the interface either way; a framework's code pages are read from the file as they are used. This is not measured here. It is checked on the maintainer's phone (a new device check, section 6.5) by comparing the extension's memory in Instruments with 1.1.0's.
- **One copy of NopeCore in each process. Assumption:** when a package product is linked by an app and by a framework the app embeds, Xcode builds that product as a framework of its own and embeds it, so the app, the extension and `NopeUI.framework` share one NopeCore. If they did not, the process would hold two copies of NopeCore's types and of `NopeSettings`' and the camera model's state. UM's first step settles it before anything else is done: build the app with the new target, list each binary's linked libraries (`otool -L`), and count the definitions of one NopeCore symbol across the app's binaries (`nm`); exactly one must hold it. If two do, UM stops and reports with those results. The interface's files then join both targets instead (the right column above), which the maintainer is told before it is built.
- **Build settings.** The target takes `Config/Base.xcconfig` like the others (Swift 6, complete concurrency checking, warnings as errors: measured, lines 36 to 39), the deployment target iOS 26.0, `SWIFT_EMIT_LOC_STRINGS = YES`, `APPLICATION_EXTENSION_API_ONLY = YES` (the extension links it), no Info.plist keys beyond the generated ones, bundle identifier `$(NOPE_BUNDLE_IDENTIFIER).ui`.

### 1.5 The app's unit tests

- **A new target, `NopeAppUnitTests`** (a unit-test bundle), with `App/NopeAppUnitTests/` as its synchronized folder. **Not hosted:** no test host and no bundle loader. It links `NopeUI.framework` and the package product `NopeCore`. The 68 files run today as an unhosted package test bundle on a Simulator, so the environment is the same.
- **It also compiles `App/Brand/Brand.swift` and `App/Brand/Configuration.swift`** (the `Brand` folder joins the target, with the same exceptions as in the app), so it can test `NopeBrand.app` and `NopeConfiguration.app` without starting the app. These are the tests that pin 1.1.0's values (section 2).
- **A new shared scheme, `NopeUI`**, builds the framework and tests `NopeAppUnitTests`. The `NopeApp` scheme keeps only the UI-test bundles, so a UI shard never runs unit tests.
- **`@testable import NopeCore`** is used by 13 of the moved test files (measured). **Assumption:** Xcode builds a local package's modules for testing in the Debug configuration, so this keeps compiling; UM's build settles it. After group PK marks the not-promised tier, these files may use `@_spi(NopeInternals) import NopeCore` instead; test bundles are outside the rule of section 4 (196).
- **The package's tests** are then four targets on `db-XS` and six after XD: `NopeCoreTests`, `NopeCaptureTests`, `NopeDevelopTests`, `NopeSigningTests`, `NopeViewfinderTests`, `NopeWatchLinkTests`. `xcodebuild test -scheme NopeKit-Package` runs exactly these, which is decision 198's command with no further change.

**How the two runs fit into `scripts/run-all-tests.sh` and CI.** One step, `unit-tests`, as today, with one more part:

| Part | Command | Derived data |
| --- | --- | --- |
| `unit-tests: NopeKit` (exists) | `xcodebuild test -scheme NopeKit-Package -destination <Simulator> -enableCodeCoverage YES` | `<out>/DerivedData` |
| `unit-tests: app` (new) | `xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -destination <Simulator> -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO` | `<out>/DerivedData-app` |
| `unit-tests: coverage gate` (changed) | `scripts/check-coverage.sh <out>/DerivedData --app <out>/DerivedData-app` | |

- `build.yml`'s `unit-tests-run` job gains the same step after "Build and test NopeKit" and passes both folders to the gate. No new job and no new required check name. Its timeout (30 minutes) is checked against the first run's time.
- `scripts/run-unit-tests-oldest-os.sh` (the iOS 26 run) runs the second scheme after the first, with the same Simulator.
- `scripts/ci-scope-rules.txt` needs no change: `App/*` already means a full run.
- `scripts/affected-tests-rules.txt`: the 24 lines that name `Sources/NopeUI/` or `Tests/NopeUITests/` (measured, of 253) take the new prefixes; the rule for `Tests/*` (`none`) gains a twin for `App/NopeAppUnitTests/*`.
- A test still runs once per tree: the 68 files leave the package scheme in the same change that adds them to the new one.

### 1.6 The coverage gate

**Measured:** NopeUI is outside the 100% gate today. `scripts/check-coverage.sh` gates `NopeCore NopeCapture NopeDevelop NopeSigning` (XD adds `NopeWatchLink`), and `scripts/coverage_gate.py` reads only files under `Sources/<module>/`. So moving the views needs no change to the gate.

What does need one: logic that leaves a gated module for the app must stay at 100% (AGENTS.md, "coverage may never drop"). In UD that is `NopeTheme.swift` and `HelpScreen`; later the red table of group LT, which the plan already places in "the app's unit test target" at 100%.

- **Rule:** app logic that is gated lives in `App/NopeUI/Logic/`. Every Swift file in that folder is held to 100% of lines and regions; the rest of `App/NopeUI/` is views, outside the gate as NopeUI is today.
- **`scripts/check-coverage.sh <package-derived-data> [--app <app-derived-data>]`.** The first part is unchanged. With `--app`, it finds `Coverage.profdata` and the binary `NopeUI.framework/NopeUI` under the second folder, runs `llvm-cov export -summary-only` on it, and gives the result to the gate with the root `App/NopeUI/Logic`.
- **`scripts/coverage_gate.py`** takes gated roots instead of module names: `Sources/NopeCore` and the others, and `App/NopeUI/Logic`. A root with no reported file fails, so a wrong path can't pass by reading nothing. `scripts/coverage-exclusions.txt` works as before.
- **`scripts/test-check-coverage.sh`** gains cases: an app file under `Logic/` below 100% fails; a view file outside it does not count; a missing `--app` folder fails when the folder `App/NopeUI/Logic` holds a Swift file.
- AGENTS.md's coverage rule gains one sentence: non-UI code in the app lives in `App/NopeUI/Logic/` and is gated like a logic module.

### 1.7 Themes and design tokens

- **`DesignTokens.swift` (1,304 lines)** is in NopeUI and moves with it. It stays internal to the app's interface. Nothing of it is in the package.
- **`NopeTheme.swift` (662 lines, NopeCore) splits** (group UD):

  | Stays in NopeCore | Moves to `App/NopeUI/Logic/NopeTheme.swift` |
  | --- | --- |
  | `NopeRGB` (an 8-bit sRGB color with relative luminance, contrast and mixing), in a new file `NopeRGB.swift`; `ThemeCustomColors` and `ThemeColorRole` (already in `NopeSettings.swift`) | `NopeTheme` with its `Identifier`, the provided themes and their order, `NopeThemePalette`, `NopeThemeState`, `NopeMarkColors` |

  `NopeRGB` is a plain value that the settings store for the person's two custom colors; it names no theme.
- **The chosen theme in `NopeSettings`.** Today `appearance` is `NopeTheme.Identifier`, a closed list of this app's themes. It becomes an open identifier, the way `ManualTopicID` is one:

  ```swift
  /// The identifier of the appearance the person chose. The package stores it and gives it back;
  /// what it means is the app's own. Photivra Nope Camera's are its themes' names.
  public struct AppearanceIdentifier: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral {
      public let rawValue: String
  }

  // NopeSettings
  /// The stored appearance, or `nil` when none is stored and the app's factory settings give none.
  public private(set) var appearance: AppearanceIdentifier?
  public func setAppearance(_ identifier: AppearanceIdentifier)
  ```

  - The stored value is the same string under the same key (`"standard"`, `"hotPink"`, …), so an update from 1.1.0, the Lock Screen camera's copy and every saved preset read as before.
  - `NopeSettings.theme` leaves NopeCore. The app adds it back in `App/NopeUI/Logic/NopeTheme.swift` as an extension with the same rule as today's lines 325 and 859 to 862: an identifier that is not one of the app's themes, or none, is Standard; Custom takes the two stored colors.
  - `ThemeCustomColors.standard` writes black and white as literals in place of `NopeTheme.standard.background` and `.foreground`: the same two values.
  - The reset rule that keeps the look (`SettingsPresets.swift`, `keepsLook`) reads only whether a snapshot holds the appearance key and does not change.
- **Tests.** `Tests/NopeCoreTests/NopeThemeTests.swift` (505 lines) moves to `App/NopeAppUnitTests/`. `AppearanceTests.swift` (248 lines) splits: the storing and the custom colors stay; the cases that name a theme move. Four call sites in `SharedSettingsTests` and `AppearanceTests` take `AppearanceIdentifier`.
- **`scripts/check-architecture.sh`'s color rule** reads `App/NopeUI/` and allows a written color in `DesignTokens.swift` and in `Logic/NopeTheme.swift` (today the second is outside the rule because it is in NopeCore).
- **Group TH (#257)** then adds its seven themes in the app only (section 5).

## 2. The package's defaults after the move

The rule: **`NopeConfiguration` is a required input with no default.** `NopeConfiguration.standard` is removed, and the initializer's four arguments lose their default values. An app that forgets one gets a compile error, as with the brand. What the package may still hold is a value that is nobody's product choice: the allowlist it documents and verifies, and for each setting the value that needs no choice.

| Value | On `db-XS` | After UD | Where Photivra Nope Camera's value is |
| --- | --- | --- | --- |
| Metadata policy | `MetadataPolicy.standard`, the default of `NopeConfiguration`, `PhotoSaver` and `MetadataPlan` | **A named package policy, `MetadataPolicy.documented`, and no default anywhere.** It is the allowlist that `docs/PRIVACY.md` documents and the device tag check verifies: every field the package knows how to write and to read back, each behind its switch or lock. `PhotoSaver(…, metadataPolicy:)` and `MetadataPlan(…, policy:)` require the argument | `App/Brand/Configuration.swift`: `metadataPolicy: .documented`, written out |
| The field catalog | `MetadataField.catalog` | Stays. It is the package's knowledge of the tags (numbers, ImageIO keys, formats), built from the TIFF, EXIF and DNG tables, not a product choice. Its doc comment says "every field this package can write" in place of "the app" | — |
| A capture request before the saver's plan | `MetadataPlan()` with `.standard` (`CaptureRequest.swift:49`, `:73`, `CameraModel.swift:789`) | `MetadataPlan()` keeps a no-argument form whose policy is `.documented`. It names no app and is only the placeholder a request carries until the saver gives its own plan; the saver's plan is the one a file is written and checked with | — |
| Factory settings snapshot | `SettingsPreset.factorySettings`, the empty snapshot | **Required input.** The empty snapshot stays available as `NopeSettingsSnapshot.empty`; `SettingsPreset.factorySettings` remains what Factory Defaults applies | `Configuration.swift`: `factorySettings: .empty`, with the comment that every setting then has the package's built-in value |
| Each setting's built-in value (37 reads in `NopeSettings.init`) | In `NopeSettings` | **Stays, as the neutral default.** Neutral means: automatic where the camera can decide, off where a feature adds something, and the most private choice where a setting is about what a file holds. They can't go: a setting added in a later release needs a value for an app whose snapshot doesn't hold it. UD lists them in one table in the package's documentation | The app's test pins every one through `NopeConfiguration.app` (below) |
| Privacy switches when stored settings can't be read | `SaveSettings()`, the most private | **Stays fixed in the package.** It is the fail-closed rule, not a default an app can lower | — |
| Factory camera | `CameraSetup.factory`: default lens, full auto, single shots | **Required input.** `CameraSetup.factory` stays as a named value (full auto is the package's rule: AGENTS.md, "Every setting the device allows") | `Configuration.swift`: `factoryCamera: .factory` |
| Details on when customizing | `MetadataItem.isOnWhenCustomizing` and `standardItemsOnWhenCustomizing` in NopeCore | **Nope's values move to the app.** Both declarations are removed. `MetadataSettings.setRemovesAllOptionalDetails(_:customizing:)` requires the set. It is this app's "Default" column of `docs/PRIVACY.md` | `Configuration.swift`: the seven items written out (date and time, camera make and model, lens make and model, exact camera model, lens corrections, exposure settings, app name and version) |
| Built-in presets and their names | — | **Nothing to move (measured).** The only built-in preset is `PresetChoice.factoryDefaults`, and its name is a NopeUI string. `SettingsPreset.verbatimName` is the one `LocalizedStringResource` in NopeCore; it wraps the person's own preset name so that it is never used as a catalog key, and holds no text. The reset's rules stay in the package (decision 202) | — |

**`NopeSettings.init(defaults:)`** is removed with `.standard`. Its 327 uses in `Tests/NopeCoreTests` (measured) keep compiling through a test helper, `Tests/NopeCoreTests/TestConfiguration.swift`: `NopeConfiguration.test` (the documented policy, the empty snapshot, the factory camera, 1.1.0's seven items) and a convenience initializer `NopeSettings(defaults:)` declared in the test target. `App/NopeAppUnitTests/` gets the same helper for its 10 uses. `App/NopeControls/NightModeControl.swift` (:53, :82) passes `.app`; `App/Brand/Configuration.swift` joins the controls target (XS's optional hand-over becomes required).

**Byte for byte as 1.1.0.** Nothing above changes a value this app uses. What changes is where the proof is:

- **In the package (unchanged tests):** the exact tag set of every format for each switch combination, against `MetadataPolicy.documented`; `FactorySettingsTests`' built-in values.
- **In the app's unit-test target (new, `App/NopeAppUnitTests/AppConfigurationTests.swift`),** each against values written out in the test:
  - `NopeConfiguration.app.metadataPolicy` equals `.documented`, and its fields, listed as directory, tag number, name, group and formats, equal the 1.1.0 list;
  - the seven customizing items;
  - `factoryCamera` equals full auto on the default lens;
  - every setting of `NopeSettings(store: InMemorySettingsStore(), configuration: .app)` has its 1.1.0 first-launch value (moved from `FactorySettingsTests`' "`.standard` written out as 1.1.0");
  - `NopeBrand.app`'s names written into files (the signer, the certificate, the software tag).

  This closes the gap XS noted: until now no test compiled `App/Brand/Configuration.swift`.
- **On screen:** no string, key or layout changes; the existing UI tests' texts are the proof (section 6.4).

**The `metadataAllowlist` promise (decision 201).** Its rule becomes "only with the package's documented policy": `configuration.metadataPolicy == MetadataPolicy.documented`. It no longer says "the default", because there is none. Where the check runs depends on question 2 (section 7): with the recommended answer it is this app's own test above, and the guide tells another app's developer that a privacy statement about metadata is true only for the policy they pass; with the other answer it is `AppPromise`'s check in the package, with the same comparison. If the maintainer chooses to write the allowlist out in the app (question 1 (b)), the promise can't compare with a package value, and the rule becomes a property the package computes: no field outside `MetadataField.catalog`, and no optional field made locked.

**The Q menu (decision 180).** It was fixed "in the libraries" because NopeUI was one. It is now app code: `App/NopeUI/QuickControls.swift`. For Photivra Nope Camera nothing changes: the tiles stay fixed, and the rule that they don't change stays this app's rule. The package has no Q menu, no tile list and no builder to configure, so there is nothing for decision 180 to keep fixed there. An app built on the package draws its own controls from the camera's state and intents.

**Factory camera at first launch** (wave 2 design, question 1, answered (b)). The later group that XS handed this to is UD: on a fresh install `CameraModel` starts from `configuration.factoryCamera`. Tests as XS's note lists them; with `.app` a fresh install still opens in full auto.

## 3. What changes in what is already built

### 3.1 BR (merged into `db-XS`)

**Measured:** no library reads `NopeBrand.fullName` directly, `shortName`, `addresses`, `feedbackAddress` or `notices`. The package reads `signerName` and `certificateName` (through the app's wiring into NopeSigning), `softwareName` (the saver) and `logSubsystem` (NopeCapture, three places). The other fields existed for NopeUI.

| `NopeBrand` | After UD |
| --- | --- |
| `fullName` | Stays: the one required name, from which the three written names default |
| `signerName`, `certificateName`, `softwareName`, `logSubsystem`, `label(_:)` | Stay |
| `shortName` | Removed. The short name is in this app's strings and in `NOPE_DISPLAY_NAME` |
| `addresses` (`Addresses`: source, issues, privacy policy, help site) | Removed, with the type. About keeps its own addresses, as it has them today (`AboutScreen.swift`) |
| `feedbackAddress` | Removed |
| `notices` (`Notices`: licence summary, trademark, pronunciation) | Removed, with the type. The sentences stay in NopeUI's catalogs, unchanged |

Files: `Sources/NopeCore/NopeBrand.swift`, `Tests/NopeCoreTests/` (`NopeBrandTests`, `TestBrand.swift` in each test target), `App/Brand/Brand.swift` (the `addresses:` and `feedbackAddress:` arguments go), `App/Brand/README.md`.

Two NopeCore files still hold this app's addresses (measured with `check-brand.sh`) and are changed as the wave 2 design, 1.5, drew them:

- `Sources/NopeCore/BuildInfo.swift`: `repositoryAddress`, `commitAddress` and `commitURL` are removed; `commitURL(source: URL?) -> URL?` is added. `App/NopeUI/AboutScreen.swift` passes its own source address. `App/NopeApp/DebugTools/SimulatedBuildInfo.swift` follows.
- `Sources/NopeCore/FeedbackMessage.swift`: `static let address` is removed; the draft takes `address:` in its initializer. `AboutScreen` passes this app's address. The rule of `scripts/check-security.sh` (a mail link is built only in this file) is unchanged.

Unchanged from BR: NopeSigning's names by value, NopeCapture's subsystem, `MetadataPlan.softwareName`, `App/Brand/Brand.xcconfig`, `scripts/check-brand.sh`.

### 3.2 XS (`db-XS`, not merged)

| Built | After UD |
| --- | --- |
| `SettingsStoring`, `UserDefaultsSettingsStore`, `InMemorySettingsStore`, `NopeSettings.init(store:configuration:)`, the factory layer (`SettingsReader`), `SharedSettingsSync` over the store | Stay |
| `NopeConfiguration.standard` and the initializer's four default values | Removed (section 2) |
| `MetadataPolicy.standard` | Renamed `MetadataPolicy.documented`; the default arguments of `PhotoSaver` and `MetadataPlan.init(settings:…policy:)` are removed |
| `MetadataItem.isOnWhenCustomizing`, `standardItemsOnWhenCustomizing` | Removed; the values are in `App/Brand/Configuration.swift` |
| `NopeSettings.init(defaults:)` | Removed from NopeCore; a test helper keeps the tests' call sites |
| `SettingsPreset.factorySettings` | Stays; `NopeSettingsSnapshot.empty` is added as the same value by its plain name |
| `App/Brand/Configuration.swift`: `NopeConfiguration()` | The four values written out |
| `NOPE_DISPLAY_NAME`, `NOPE_CONTROL_KIND_PREFIX`, `SharedSettingsStore.controlKindPrefix` | Stay |
| `FactorySettingsTests`' "`.standard` written out as 1.1.0" | Splits: the built-in values stay in NopeCoreTests against `NopeConfiguration.test`; this app's values are pinned in `AppConfigurationTests` |
| Known limit: `MetadataComparison`, `ShareWithoutDetails` and `PhotoDetailsValues` name tags from `MetadataField.catalog` | Unchanged, and now correct by definition: the catalog is the package's vocabulary |

Files: `NopeConfiguration.swift`, `MetadataPolicy.swift`, `MetadataField.swift` (the example in the initializer's comment), `MetadataPlan.swift`, `MetadataSettings.swift`, `NopeSettings.swift`, `PhotoSaver.swift` (one default value; group SG owns the file and is told), `docs/PRIVACY.md` (the policy's name).

### 3.3 XD (`db-XD`, not merged)

| Built | After UD |
| --- | --- |
| `NopeViewfinder`, `NopeWatchLink`, location and motion in NopeCapture, `WatchAppMessages`, the three new `WatchMessageError` cases | Stay |
| `SaveDestinationName` (`Sources/NopeCore/PhotoFile.swift`), with `.photos`, and `Tests/NopeCoreTests/SaveDestinationNameTests.swift` | **Removed.** Measured: nothing reads it. It existed for 21 NopeUI strings; those strings are this app's and keep saying "Photos". An app that saves elsewhere already has `PhotoLibrary`, and words its own interface |
| The `@Entry saveDestinationName` line handed to BS | Not added |
| The lines XD left for integration from XS (`NopeApp.swift`, `NopeCaptureExtension.swift`, `project.pbxproj`) | Applied at XS's and XD's integration, as XD's note lists them |
| The lines XD left for integration from BS (`\.nopeBrand`, `CameraCommands(model:brand:)`) | Not applied: BS is retired |
| `scripts/check-docs.sh`: add the two modules | Done at integration, with `NopeUI` removed from the list in UM |

## 4. The plan's decisions this changes or retires

| Decision | Was | Becomes |
| --- | --- | --- |
| 180 | The Q menu stays fixed in the libraries | The Q menu is this app's code and stays fixed there by this app's own rule; the package has none (section 2) |
| 181 | NopeUI is offered as a product with a small stable tier | **Retired.** NopeUI is not a product. Photivra Nope Camera's interface is in the repository under the GPL as a complete example of an interface on the package |
| 182 | The app's name and the save destination's name as values in NopeUI's strings | **Retired.** The strings are this app's and name it. No string is re-keyed. `SaveDestinationName` is removed. Spike S3 (an override table) has no subject |
| 183 | A sixth product, `NopeViewfinder` | Unchanged. It is now the only module with a view |
| 184, 185, 187, 188 | | Unchanged |
| 189 | The guide says the Honesty and Help wording may be reused under the GPL | Unchanged in substance; the wording is in `App/NopeUI/Resources/`, and the guide points there |
| 196 | NopeUI uses only the stable tier | **"The app uses only the stable tier."** Every non-test target of `App/` (the app, the Lock Screen camera, the controls, the watch app and the `NopeUI` framework) imports the package's modules with a plain `import`. Enforced by group PK in `scripts/check-architecture.sh`: a line in `App/` with `@_spi(` or `@testable import` fails, except in the test bundles (`App/NopeAppUnitTests/`, `App/NopeAppUITests/`, `App/NopeAppIntentsUITests/`, `App/NopeWatchUITests/`) and in `App/NopeApp/DebugTools/`, which is compiled only in Debug builds and drives the simulated backend. `scripts/check-package-api.sh` holds the stable tier itself. Acceptance check 6 takes this wording |
| 198 | The package's test command also runs NopeUI's unit tests "for a developer who uses NopeUI" | The command runs the six package test targets only. This app's unit tests are a scheme of the app's project (1.5) |
| 201 | This app's allowlist and switch defaults are the default value | The package's documented allowlist is a named policy with no default; the switch defaults that are this app's choice are in the app (section 2). The fixed method and the fail-closed read-back are unchanged |
| 202 | With none given, this app's present factory settings are used | The app must give its factory settings; the empty snapshot is the neutral value it may pass. Nope passes it |
| 203, 204 | The red table is in the app (`App/NopeApp/`) | Unchanged in substance. Its file is `App/NopeUI/Logic/RedViewfinderTable.swift`, tested in `NopeAppUnitTests` under the gate of 1.6; the app target sets it on the viewfinder |
| 208 | A curve or table at save time; the promise check | Unchanged; the promise half follows question 2 |
| Wave 2 design, question 3 (the App Store ID into the brand) | Answered (a) | **No longer needed.** The cause was another app's About linking to this app's page; About is now this app's code. The ID stays in `App/NopeUI/AboutScreen.swift`, and `scripts/check-app-store-id.sh` and `scripts/build-site.py` read the new path |
| Wave 2 design, question 4 (the feedback paragraph as a brand notice) | Answered (a) | **No longer needed,** for the same reason. The paragraph stays in the Honesty catalog, word for word, under the Honesty review |
| Wave 2 design, question 5 (Report a Problem on GitHub) | Answered (a) | The wording stays. The guide needs no sentence about it: the row is not in the package |

**The stable tier (plan 5.1) after the move.**

- NopeUI's line is removed: no `CameraScreen`, `SettingsScreen`, `ManualReader`, `CameraCommands`, environment values, builder lists or tokens are promised.
- NopeCore's part is what the app uses, by decision 196 as reworded: the draft list (227 top-level declarations), what NopeUI uses beyond it (54, and 49 `CameraModel` members), and what the app targets use beyond that (25 types and 13 members): 300 of 318 top-level declarations in spike S2's count. PK repeats the count after UM and UD, because some of the 300 leave NopeCore (`NopeTheme`, `NopeThemePalette`, `NopeThemeState`, `NopeMarkColors`, `HelpScreen`, the removed brand fields) and a few arrive (`AppearanceIdentifier`, `NopeRGB` as its own file, `SettingsStoring`, `NopeConfiguration`, `MetadataPolicy`).
- Added by XD and unchanged: `NopeViewfinder`'s views, `NopeWatchLink`'s two ends and `WatchAppMessages`, `CoreLocationProvider`, `MotionGravitySource`.
- The measure of the tier is now twofold: the example app and Photivra Nope Camera itself both compile with plain imports.

## 5. Effect on the remaining groups

### 5.1 Retired

- **BS.** Stopped before any code and not merged. None of its string work is needed: no entry is re-keyed, no `\.nopeBrand`, no `BrandText` helpers, no manual placeholders, no brand notices. What it carried that is still needed goes to UD:
  - the 12 lines in `Sources/` outside NopeUI that name the app (measured with `check-brand.sh` on `db-XS`): comments in `Sources/NopeCapture/SystemCaptureHardware.swift` (:1265, :1560) and `TemporaryFiles.swift` (:19, :67, :156), `Sources/NopeCore/PhotoThumbnail.swift` (:61), `BuildInfo.swift` (:127) and `FeedbackMessage.swift` (:20, :21), reworded to "the app"; the two addresses (`BuildInfo.swift:31`, `FeedbackMessage.swift:27`, section 3.1); and `SimulatedCaptureBackend.swift:25`, which becomes `Data("simulated photo".utf8)`;
  - `scripts/check-brand.sh` and `scripts/test-check-brand.sh` join `.github/workflows/repo-checks.yml` and `scripts/run-all-tests.sh`'s repository checks. `Sources/` passes with no string re-keyed and no skipped folder;
  - `scripts/localization_check.py`: the name rule's folder becomes `App/NopeUI/Resources/` (in UM, a path).
- **XT** (themes catalog, public tokens, public builder lists, the brand argument of `CameraScreen`). All four are app code now. Nothing is left.
- **XH** (Help as data). The built manual moves in UM. `ManualSource` is not built.

### 5.2 Changed

- **PR.** `HonestyScreen.swift` and `FirstRunView.swift` are app code and state this app's own promises, so no statement needs a switch. What is left depends on question 2. With the recommended answer, PR builds no type; it keeps its guide page on the repository's checks (`check-security.sh`, `check-no-ai.sh`, `check-no-networking.sh`) as the way a developer proves their own statements, and the Honesty review covers no rewritten string. Size S.
- **LT.** The parser, the table mode and the save-time look are unchanged. The red table's file and tests are in `App/NopeUI/Logic/` and `App/NopeAppUnitTests/` (section 4). LT no longer waits for XT's change to `CameraScreen.swift`; it waits for UM (the file's new path) and XD.
- **PK.** The stable list of section 4; the app rule of decision 196 in `check-architecture.sh` with a passing and a failing case; `Tools/PackageConsumer` imports six products; `docs/PACKAGE.md` documents the package's built-in setting values (section 2). The `@_spi` marks reach `App/NopeUI/` only where a declaration turns out not to be needed.
- **EX** (plan 5.7). The example can't use `CameraScreen`, `SettingsScreen` or `ManualReader`. It gets its own small interface, plain SwiftUI on the stable tier:
  1. **Camera:** `Viewfinder(source:)`, a shutter button, a lens picker from the published lenses, one line that says the format (RAW, or the processed fallback) and one that says the last result ("Saved", or the error's text as the guide says to present it). One `.cube` table on the viewfinder (LT).
  2. **Settings:** a `Form` with Remove All Optional Details, Location, Sign Each Photo and Reset to Factory Defaults, on `NopeSettings` and `SettingsPresets`.
  3. **About:** the example's name and version, the licence, and the notices made by `third_party_notices.py --output`.

  No Honesty page, no Help, no themes: those are an app's own. Its `NopeConfiguration` is written out with a factory snapshot of its own (HEIF only), and it keeps the in-memory settings store behind a launch argument and the folder save destination. About 450 lines in six Swift files and one String Catalog (the plan had about 200 lines around NopeUI's screens). Size M, about four days in place of three. The guide's figures are these three screens.
- **DG.** `docs/BUILDING-YOUR-OWN-CAMERA.md` teaches building an interface, with the example app's sources as its samples and `App/NopeUI/` named as a full interface to read. `docs/BUILDING-AN-INTERFACE.md` drops "replace NopeUI in the package" and its sentence about the builder lists. `docs/ARCHITECTURE.md` and `README.md` follow. The DocC article of NopeCore that names this app is reworded; `App/NopeUI/NopeUI.docc` may name it.
- **MN.** The "For developers" lines of the release notes: the package has six modules and no interface; the app's interface is in the repository as an example.

### 5.3 The module table and the checks

AGENTS.md, "Architecture: interface separate from logic" (UM changes the table; XD's rows are already on its branch):

| Module | Holds | May import |
| --- | --- | --- |
| `NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning`, `NopeWatchLink`, `NopeViewfinder` | As today and as XD wrote them | As today |
| `NopeUI` (a framework target of the app's project, `App/NopeUI/`; not part of the package) | Photivra Nope Camera's SwiftUI views, strings, Honesty text, themes, tokens and manual | `NopeCore`, Foundation, SwiftUI |
| App targets | Wire the adapters into `NopeCore` and host `NopeUI` | Everything |

- The sentence "Modules (Swift packages under `Sources/`)" says that NopeUI is the app's. "Testability follows" says that `NopeUI` is tested by the app's unit tests and UI tests.
- `scripts/check-architecture.sh`: the module of a file is still its folder under `Sources/`; one more root, `App/NopeUI`, is checked with NopeUI's allowlist (`NopeCore Foundation SwiftUI`). The color rule's folder is `App/NopeUI` (1.7). `scripts/test-check-architecture.sh`'s 37 NopeUI lines take the new paths, with a failing case for `App/NopeUI` importing UIKit.
- `scripts/check-docs.sh`: `NopeUI` leaves the package's module list; `docs/api/NopeUI.md` (50,196 lines) and its line in `llms.txt` are removed. The doc-comment rule still applies to the interface: the script gains a second pass that builds the `NopeUI` scheme's documentation with the same warning filter and the same missing-comment check, and exports nothing. `docs/api/` is then the package's API only, which is what the site publishes (decision 197).

### 5.4 The wave 1 groups LI, TH, SH and SG

**Measured:** none has started. `git branch -r` lists `db-BR`, `db-BS`, `db-XD` and `db-XS` and no branch for LI, TH, SH or SG, and `int-1.2.0` (`d85dc05a`) holds no commit for #235, #254, #256 or #257. So only their file lists change (plan 6.3):

| Group | File | New path |
| --- | --- | --- |
| LI | `LightMeterSheet.swift` | `App/NopeUI/LightMeterSheet.swift` |
| LI | `LightMeter.swift`, `LightMeterTests.swift`, `LightMeterUITests.swift`, `manual/en-US/light-meter.md` | Unchanged |
| TH | `NopeTheme.swift` | `App/NopeUI/Logic/NopeTheme.swift` (after UD) |
| TH | `AppearanceSheet.swift`, `ThemeTile.swift` | `App/NopeUI/` |
| TH | `NopeThemeTests.swift` | `App/NopeAppUnitTests/NopeThemeTests.swift` |
| TH | `AppearanceTests.swift` | The theme cases in `App/NopeAppUnitTests/`; the storing cases stay in `Tests/NopeCoreTests/` |
| TH | The Appearance UI tests, `manual/en-US/appearance.md` | Unchanged |
| SH | All its files (NopeCore, its tests, `ShareCopyUITests.swift`, the manual topic) | Unchanged |
| SG | `PhotoSaver.swift`, the signpost protocol file, its test, `docs/TESTING.md` | Unchanged; UD hands SG one line (the `metadataPolicy` default removed) |

TH becomes app-only: seven themes are seven values in the app, with no change to the package and no effect on the stable tier. Its compatibility note (plan 5.10, an unknown stored identifier) is settled by 1.7: the package keeps any identifier, and the app reads an unknown one as Standard.

LI and TH start after UM is merged; TH after UD. SH and SG don't wait for either.

## 6. The new groups

### 6.1 Order

1. **Merge what is built:** BR (already inside `db-XS`), then XS, then XD into `int-1.2.0`, with the integration lines XD's note lists for XS. BS's lines are dropped.
2. **UM**, alone.
3. **UD**, alone.
4. Then, in parallel: LI, TH, SH, SG (wave 1), and LT and PR (what is left of wave 3). Then PK, EX, DG, MN as planned.

**Why UM comes after the XS and XD merges, not before.** XD changes `project.pbxproj`, the app's entry files, `Package.swift`, `scripts/check-architecture.sh`, `scripts/check-coverage.sh`, `scripts/affected-tests-rules.txt` and AGENTS.md's module table; UM changes every one of them again. On top of the merged tree UM is one clean change. Before the merges, both branches would conflict in all of them, and XD's project file edits would have to be redone by hand. In the other direction there is almost nothing to carry: BR and XS together changed three files of NopeUI's tests (13 lines) and none of its sources (measured: `git diff --stat` between `int-1.2.0` and `db-XS`), and XD none, so the rename is clean at that point.

**Why UD is a second group.** UM changes no behavior and can be reviewed as a rename plus wiring. UD changes the package's API. Keeping them apart keeps "nothing moved but the files" provable for UM.

### 6.2 UM: the move

**Size: M (about three days), plus one full run of the UI tests.**

Commit 1, renames only (`git mv`; the tree does not build at this commit, and the commit message says so):

- `Sources/NopeUI/` → `App/NopeUI/` (105 Swift files, `NopeUI.docc/`, `Resources/` with both catalogs, the four notice files and `Manual/`).
- `Tests/NopeUITests/` → `App/NopeAppUnitTests/` (68 files).

Commit 2 and later, the wiring. Files:

- **`Package.swift`:** remove `.library(name: "NopeUI", …)`, the `NopeUI` target and the `NopeUITests` test target. The header comment says what the package holds.
- **`App/NopeCamera.xcodeproj/project.pbxproj`:** the framework target `NopeUI` (synchronized folder `App/NopeUI`, with `NopeUI.docc` as documentation; package product `NopeCore`); the app links and embeds it; the Lock Screen camera links it and gets the run path; the package product `NopeUI` is removed from both targets; the unit-test target `NopeAppUnitTests` (synchronized folder `App/NopeAppUnitTests`, the `Brand` folder, the framework, `NopeCore`).
- **`App/NopeCamera.xcodeproj/xcshareddata/xcschemes/NopeUI.xcscheme`** (new).
- **`App/NopeUI/ModuleBundle.swift`** (new): `Bundle.module` for the framework.
- **Moved test files that read a path** (measured: 8): `NopeUITests.swift`, `ManualSettingsPlacesTests.swift`, `ManualFactsTests.swift`, `ManualCoverageTests.swift`, `DesignTokensTests.swift`, `FeedbackCatalogTests.swift`, `QuickPanelTests.swift`, `ManualViewsTests.swift` (`Sources/NopeUI` becomes `App/NopeUI`; the repository's root is still two folders above the test file). The two test files that read NopeUI's `Bundle.module` through `@testable import` keep working through `ModuleBundle.swift`.
- **`Tests/NopeCoreTests/ManualFixture.swift`, `ManualTests.swift`, `ManualSearchTests.swift`:** the cases that read the committed manual move to `App/NopeAppUnitTests/` (1.3).
- **Scripts** (the 24 that name NopeUI, measured): `affected-tests-rules.txt`, `build-manual.py`, `build-site.py`, `capture-manual-shots.sh`, `check-app-store-id.sh`, `check-architecture.sh`, `check-c2pa-lib-licenses.sh`, `check-docs.sh`, `check-repo.sh`, `check-security.sh`, `localization_check.py`, `manual_tool.py`, `set-copyright-year.sh`, `third_party_notices.py`, `test-affected-tests.sh`, `test-check-architecture.sh`, `test-check-brand.sh`, `test-check-coverage.sh`, `test-check-localization.sh`, `test-check-manual.sh`, `test-check-no-ai.sh`, `test-check-repo.sh`, `test-check-security.sh`, `test_check_site.py`. Also `check-coverage.sh` and `coverage_gate.py` (1.6), `run-all-tests.sh` and `run-unit-tests-oldest-os.sh` (1.5).
- **Workflows:** `build.yml` (the cache key's path, the new step and the gate's arguments in `unit-tests-run`), `pages.yml` (three path filters), `testflight.yml` and `codeql.yml` (the cache key's path).
- **Documents and data that name a path** (measured): AGENTS.md (5.3), `llms.txt`, `THIRD_PARTY.md`, `c2pa-lib/README.md`, `c2pa-lib/CRATES.md`, `docs/TESTING.md`, `docs/RELEASING.md`, `docs/ARCHITECTURE.md`, `docs/PRIVACY.md`, `docs/BUILDING-AN-INTERFACE.md`, `manual/FORMAT.md`, `manual/facts.json`, `site/content/accessibility.json`, `site/content/common.json`, and the design notes under `docs/design/` that give a source path (12 files).
- **`docs/api/NopeUI.md`:** removed.

Not in UM: any change to a Swift declaration of the package, any string, any catalog entry.

### 6.3 UM's checks

1. **First, before the renames, in a scratch copy:** add the framework target with two or three of NopeUI's files and build the app. Record `otool -L` for the app, the extension and the framework, and the count of one NopeCore symbol's definitions across them (1.4). Stop and report if NopeCore is in the process twice.
2. Both catalogs, `manual.json`, the eight images and the four notice files are byte-identical before and after (`git diff --stat -M` shows 100% renames).
3. `scripts/check-manual.sh` passes on the unchanged built file; the site build's output is unchanged.
4. The package builds and its tests pass with the coverage gate; the count of tests in the package scheme drops by exactly the count that appears in the `NopeUI` scheme.
5. The Release product: its size and each binary's size before and after, and the list of files in `NopeUI.framework` against the old `NopeKit_NopeUI.bundle` (the same seven kinds of resource: wave 1 note, section 1).
6. `xcodebuild -showBuildSettings` for the app, the extension, the controls and the watch app: no difference but the new framework's lines.

### 6.4 Simulator needs

- **UM: the whole UI suite once, iPhone and iPad, two lanes.** Every screen's code changed its module's place and its strings' bundle, so the affected-tests rules give a full run. The texts must be the same: no key, value or catalog changes, and each existing text assertion is the test. The pseudo-language and right-to-left runs are part of the suite and show that the catalogs are found in the framework's bundle. The watch UI tests are not needed: the watch app doesn't link NopeUI. **Assumption to check in that run:** the Lock Screen camera's tests find the strings and the manual from the extension, which now reads them from the app's embedded framework.
- **UD: the unit tests of both schemes, and a short lane:** the Appearance, Presets, About and Settings-at-launch UI test files, and the Lock Screen camera's.
- Per the release's rules, the full suite runs once more on the final commit; UM's run is its own proof while building.

### 6.5 UD: the package's defaults, the themes and the brand's leftovers

**Size: M (about four days).**

- **NopeCore:** `NopeConfiguration.swift`, `MetadataPolicy.swift`, `MetadataField.swift` (comments), `MetadataPlan.swift`, `MetadataSettings.swift`, `NopeSettings.swift` (`AppearanceIdentifier`, `init(defaults:)` removed, `ThemeCustomColors.standard`), `NopeSettingsSnapshot.swift` (`.empty`), `NopeRGB.swift` (new, from `NopeTheme.swift`), `NopeTheme.swift` (moved out), `ManualTopicID.swift` (`HelpScreen` moved out), `NopeBrand.swift`, `BuildInfo.swift`, `FeedbackMessage.swift`, `PhotoFile.swift` (`SaveDestinationName` removed), `PhotoSaver.swift` (one default value), `CameraModel.swift` (the factory camera at first launch), `SimulatedCaptureBackend.swift` (:25), `PhotoThumbnail.swift` (:61).
- **NopeCapture:** `SystemCaptureHardware.swift`, `TemporaryFiles.swift` (comments).
- **App:** `App/NopeUI/Logic/NopeTheme.swift`, `App/NopeUI/Logic/HelpScreen.swift`; `App/NopeUI/AboutScreen.swift` (passes its addresses to `BuildInfo` and `FeedbackMessage`); the NopeUI files that call `settings.appearance` or `setAppearance`; `App/Brand/Configuration.swift`, `Brand.swift`, `README.md`; `App/NopeControls/NightModeControl.swift`; `App/NopeApp/DebugTools/SimulatedBuildInfo.swift`, `NoticeGallery.swift`; `project.pbxproj` (`Configuration.swift` in the controls target).
- **Tests:** `Tests/NopeCoreTests/TestConfiguration.swift` (new), `NopeThemeTests.swift` (moved), `AppearanceTests.swift` (split), `FactorySettingsTests.swift`, `MetadataPolicyTests.swift`, `NopeBrandTests`, `BuildInfoTests.swift`, `FeedbackMessageTests.swift`, `SaveDestinationNameTests.swift` (removed), `TestBrand.swift` in each test target, the first-launch camera tests; `App/NopeAppUnitTests/AppConfigurationTests.swift` (new), `TestConfiguration.swift` (new), `FeedbackDraftTests.swift`.
- **Scripts:** `check-coverage.sh`, `coverage_gate.py`, `test-check-coverage.sh` (the `Logic/` root, if UM left it for the first gated file); `repo-checks.yml` and `run-all-tests.sh` (the brand check's two steps); `check-architecture.sh` (the color rule's second allowed file).
- **Docs:** `docs/PRIVACY.md` (the policy's name; the "Default" column is this app's), `docs/ARCHITECTURE.md` (the configuration has no default), AGENTS.md (the coverage sentence).
- **A new device check for the plan's section 9:** the Lock Screen camera's memory in Instruments against 1.1.0's, and device check 7 (an update from 1.1.0 keeps every setting, the chosen theme and every preset) now also covers the open appearance identifier.

### 6.6 Sizes

| | Plan | Now |
| --- | --- | --- |
| BS | 4 days | 0 (retired) |
| XT | 2 | 0 (retired) |
| XH | 3 | 0 (retired) |
| PR | 3 | about 1 (with question 2's recommended answer) |
| EX | 3 | about 4 |
| UM | — | about 3 |
| UD | — | about 4 |
| Sum | 15 | about 12 |

The Honesty review has no rewritten string to cover (the plan counted 87).

## 7. Questions for the maintainer

Each stands alone. The first option is the recommendation, and the design above assumes it.

**1. Where the list of allowed metadata fields is written.** After the move, the package can keep its documented allowlist as a named policy that an app must name, or the list itself can be written in the app.
- (a) The package keeps it as `MetadataPolicy.documented`, with no default; Photivra Nope Camera's configuration names it, and an app test pins the list. *Reason: it is the allowlist the package's read-back, tag check and privacy document are built on, and a second written copy in every app is a place for a privacy mistake.*
- (b) The list is written out in `App/Brand/`, and the package ships no policy; the package's own metadata tests then keep a copy as a test fixture.

**Answered by the maintainer on 2026-12-19: (a).** The package keeps the list as the named policy `MetadataPolicy.documented`, with no default; Photivra Nope Camera's configuration names it, and an app test pins it.

**2. Whether the package still carries a list of promises for apps to declare (`AppPromise`, plan 5.4).** Its purpose was to let NopeUI show a Honesty statement only when the app declared the promise behind it. The Honesty screen is now this app's code.
- (a) No: the package has no promise list. Each app's statements are its own; this app's tests pin its configuration, and the guide explains the repository's checks as the way to prove a statement. *Reason: nothing in the package would read the list, so it would be a promise mechanism with no effect.*
- (b) Yes: keep `AppPromise` as data in NopeCore with checks that fail when a declared promise contradicts the configuration (another metadata policy, a save-time look), for apps that want the package to check them.

**Answered by the maintainer on 2026-12-19: (a).** The package keeps no promise list. Each app owns its statements and their checks; this app's tests pin its configuration, and the guide explains the repository's checks. Group PR shrinks to about 1 day.

**3. Whether the package's test command should also be able to run this app's unit tests.** Decision 198 offered NopeUI's unit tests to "a developer who uses NopeUI".
- (a) No: the package's command runs the six package test targets; this app's unit tests run from the app's project and are described in `docs/TESTING.md` only. *Reason: it follows the maintainer's addition that NopeUI's tests are not part of the package, and keeps the guide about the package.*
- (b) The guide also documents the app scheme's command, for a developer who copies this app's interface.

**Answered by the maintainer on 2026-12-19: (b).** The guide documents both the package's test command and this app's unit-test command, for a developer who copies this app's interface (group DG).

## 8. Calls in this note that could go the other way

Made here so the build can start; each can be overruled without changing the rest.

| Call | Alternative |
| --- | --- |
| The module and folder keep the name `NopeUI` | A new name, such as `NopeInterface`: 76 import lines and every script path change twice |
| The manual's format and search stay in NopeCore (1.3) | They move to `App/NopeUI/Logic/` with their tests; the stable tier loses three types |
| `manual/` stays at the repository's root (1.3) | It moves under `App/`; the site's build and `pages.yml` follow |
| The built-in value of each setting stays in the package (section 2) | No alternative that works: a later release's new setting needs a value |
| `NopeBrand` loses the five fields nothing in the package reads (3.1) | They stay as a place for an app's own interface to keep its addresses |
| The App Store ID stays in `AboutScreen.swift` (section 4) | It moves to `App/Brand/Brand.swift` as first answered; nothing in the package is affected either way |
| Two groups, UM then UD | One group; the review of the rename then also carries API changes |
