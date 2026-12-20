# Developer base: group UM, the interface moves into the app (decision 209)

Design: [DB-209-design.md](DB-209-design.md), sections 1.4, 6.2 and 6.3. Branch `db-UM`, from `50ed7d53` (`int-1.2.0` with BR, XS and XD merged and integrated).

**State.** Built on `db-UM`, compile-only: no Simulator was booted and no test was run. The design's first step, the one-copy check, failed with the design's shape, an embedded dynamic framework (sections 1 and 2). **The maintainer chose shape (a) on 2026-12-19:** `NopeUI` is a static framework with a resource bundle, `NopeUIResources.bundle`, and `NopeAppUnitTests` has no host app (section 3). Sections 1 to 2a are the record that led to that choice, from a scratch copy; sections 4 to 10 are what was built and checked on this branch.

## 1. The one-copy check

**How.** In a scratch worktree at `50ed7d53` (deleted afterwards), a framework target `NopeUIProbe` was added to `App/NopeCamera.xcodeproj` exactly as section 1.4 describes the `NopeUI` target: a synchronized folder with two small Swift files that use NopeCore's types (`NopeSettings`, `InMemorySettingsStore`, `NopeConfiguration`, `CameraSetup`); it links the package product `NopeCore`; the app links and embeds it; the Lock Screen camera links it and finds it through `@executable_path/../../Frameworks`; build settings from `Config/Base.xcconfig` with `APPLICATION_EXTENSION_API_ONLY = YES`. The package's `NopeUI` product stayed linked by the app and the extension, because the app's code imports it. The watch app and the controls were not touched.

Build, with Xcode 27.3 (27C47), boots no Simulator:

```sh
xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath <dd> CODE_SIGNING_ALLOWED=NO
```

Then, in the built `nope.app`, `otool -L` of each binary and, for each Mach-O file, the count of definitions of NopeCore's symbol `$s8NopeCore0A8SettingsCMn` (the type descriptor of `NopeSettings`) with `nm --defined-only`.

**Result.** Xcode turned `NopeCore` into a dynamic framework of its own, `Frameworks/NopeCore_-3D72CA33D55C00DD_PackageProduct.framework`, because two linked targets use it. That part is what the design assumed. But the app, the extension and the watch app also link the package's other products statically (`NopeCapture`, `NopeDevelop`, `NopeSigning`, `NopeViewfinder`, `NopeWatchLink`), and each of those brings the `NopeCore` target's object file with it. So each of those binaries holds its own static copy of NopeCore and also loads the dynamic one.

| Binary | Before (`50ed7d53`) | With the framework target |
| --- | --- | --- |
| `nope` (the app) | defines it: 1 | defines it: 1, and links the NopeCore framework |
| `NopeCaptureExtension` | 1 | 1, and links the NopeCore framework |
| `NopeUIProbe.framework` | — | 0 (refers to the NopeCore framework's copy) |
| `NopeCore_…_PackageProduct.framework` (in `nope.app/Frameworks`) | — | 1 |
| `NopeWatch` | 1 | 1, and links its own copy of the NopeCore framework (`NopeWatch.app/Frameworks/`) |
| `NopeControls` | 1 | 0, links the NopeCore framework only |

`otool -L` with the framework target (system libraries left out):

```
nope:                    @rpath/NopeCore_-3D72CA33D55C00DD_PackageProduct.framework/…, @rpath/NopeUIProbe.framework/NopeUIProbe
NopeCaptureExtension:    @rpath/NopeCore_-3D72CA33D55C00DD_PackageProduct.framework/…, @rpath/NopeUIProbe.framework/NopeUIProbe
NopeUIProbe:             @rpath/NopeCore_-3D72CA33D55C00DD_PackageProduct.framework/…
NopeControls:            @rpath/NopeCore_-3D72CA33D55C00DD_PackageProduct.framework/…
NopeWatch:               @rpath/NopeCore_-3D72CA33D55C00DD_PackageProduct.framework/…
```

The app's link list (`nope.LinkFileList`) holds `NopeCore.o` beside `NopeCapture.o`, `NopeDevelop.o`, `NopeSigning.o`, `NopeViewfinder.o` and `NopeWatchLink.o`; the watch app's holds `NopeWatchLink.o NopeCore.o`. With two-level namespaces, the app's code binds to its own copy and the framework's code to the dynamic one: two `NopeSettings` types, two camera models' worth of state, and casts between them fail. This is what section 1.4 said would stop UM. The watch app is affected too, although it doesn't link NopeUI: Xcode makes the product dynamic for every target that links it.

The removal of the package's `NopeUI` product doesn't change this: the extension's and the watch app's link lists show `NopeCore.o` coming in with `NopeCapture`, `NopeDevelop`, `NopeSigning`, `NopeViewfinder` and `NopeWatchLink`, which stay.

## 2. Two other shapes tried, as evidence only

Neither was built further; each is a design call.

1. **The framework also links every package product the app uses** (`NopeCapture`, `NopeDevelop`, `NopeSigning`, `NopeViewfinder`, `NopeWatchLink`, and the package's `NopeUI` while it existed), so that Xcode makes all of them dynamic. **The build fails:** Xcode then also makes `swift-certificates`' and `swift-crypto`'s products dynamic, and the link of `X509` fails with `no such file or directory: …/PackageFrameworks/Crypto_17A3B1FFC41E47_PackageProduct.framework/…` (on a clean derived-data folder).
2. **The package declares its products `type: .dynamic`.** **The build fails,** and Xcode's own message states the duplication: `Swift package target 'NopeCore' is linked as a static library by 'NopeApp' and 6 other targets, but cannot be built dynamically because there is a package product with the same name.` (the same for `NopeCapture`, and for `NopeWatch`). It would also change what the package offers other apps.
3. **`NopeUI` as a static framework** (`MACH_O_TYPE = staticlib`, not embedded), the same probe otherwise. **Builds, and NopeCore is in each process once:** `nope`, `NopeCaptureExtension`, `NopeWatch` and `NopeControls` each define the symbol once and link no NopeCore framework, as before the change. The interface's code is then linked into the app and into the Lock Screen camera, as today (compiled once, linked twice). It needs a resource bundle for the catalogs, the manual and the notices, copied into the app and the extension, which is the layout of today's `NopeKit_NopeUI.bundle`; `ModuleBundle.swift` would then name that bundle, not the framework's. The unit-test target can still be unhosted (it links the static framework and NopeCore). Section 2a builds it in full.

## 2a. Shape (a) tried in full in a scratch copy

At the coordinator's request, shape (a) was built in a throwaway worktree from `c1695b75` (deleted afterwards; nothing of it is committed). No Simulator was booted and no test was run.

**What the scratch copy held.**

- `git mv Sources/NopeUI App/NopeUI` and `git mv Tests/NopeUITests App/NopeAppUnitTests`; `Package.swift` without NopeUI's product, target and test target.
- `App/NopeUI/ModuleBundle.swift` (new): `Bundle.module` finds `NopeUIResources.bundle` in `Bundle.main` (the app or the Lock Screen camera) or, failing that, in `Bundle(for:)` of a class of the module (the unhosted unit-test bundle, which links the static code). No `bundle: .module` call changed.
- Targets in `App/NopeCamera.xcodeproj`:
  - `NopeUI`: framework, `MACH_O_TYPE = staticlib`, not embedded; synchronized folder `App/NopeUI` with the exception `Resources`; links the package product `NopeCore`; linked by the app and the Lock Screen camera; the package product `NopeUI` removed from both.
  - `NopeUIResources`: a bundle target (`com.apple.product-type.bundle`, `WRAPPER_EXTENSION = bundle`, identifier `$(NOPE_BUNDLE_IDENTIFIER).ui.resources`) on the same synchronized folder, with no Sources build phase and the one exception `NopeUI.docc`. Without a Sources phase the Swift files are ignored (checked: the built bundle is identical with and without listing all 106 Swift files as exceptions). It is in the Resources phase of the app, the Lock Screen camera and `NopeAppUnitTests`, and each depends on it.
  - `NopeAppUnitTests`: unit-test bundle, no test host and no bundle loader; synchronized folders `App/NopeAppUnitTests` and `App/Brand` (exceptions `Brand.xcconfig`, `README.md`); links `NopeUI` and `NopeCore`.
  - A shared scheme `NopeUI` that builds the framework and tests `NopeAppUnitTests`.
  - The file reference of `DesignTokens.swift` that the app, the controls and the watch app compile takes the path `NopeUI/DesignTokens.swift`.
- The NopeCore test that reads the committed manual was not moved in the scratch copy; on the branch it was (section 7).

**Release build.** `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Release -destination 'generic/platform=iOS' -derivedDataPath <dd> CODE_SIGNING_ALLOWED=NO`: succeeded. The baseline is the same command at `50ed7d53`, rebuilt for this comparison.

**The interface's resources, byte for byte.** In both the app and the Lock Screen camera, each of these 17 files was compared with `cmp` against the baseline's `NopeKit_NopeUI.bundle`: `en.lproj/Localizable.strings`, `Localizable.stringsdict`, `Honesty.strings`, `Honesty.stringsdict`, `manual.json`, the 8 manual images and the 4 notice files. **All 34 are identical.**

- The bundle's name and path change: `nope.app/NopeKit_NopeUI.bundle` → `nope.app/NopeUIResources.bundle`, and `nope.app/Extensions/NopeCaptureExtension.appex/NopeKit_NopeUI.bundle` → `…/NopeUIResources.bundle`. The file list inside is the same (18 files with `Info.plist`). The bundle's `Info.plist` differs: identifier `com.photivra.nope.dev.ui.resources` (was SwiftPM's `<package>.NopeUI.resources`), name `NopeUIResources`, and it now carries the app's version and build (1.1.0, 9).
- No `NopeUI.framework` is in the product; `Frameworks/` holds only `C2PAC.framework`, as before.
- Every other file of the app with the same path: identical, except the four binaries, `Assets.car` and the watch app's `Assets.car` (the only difference `assetutil --info` shows is the app icon's rendition name, which carries a build-time identifier, and its digest), `Metadata.appintents/root.ssu.yaml` (the same lines in another order, checked by sorting both) and `en.lproj/nlu.appintents` (a generated hash). The app's own strings, `InfoPlist.strings` (the Home Screen name and the permission texts), `Info.plist` and the privacy manifest are identical.

**Binary sizes (bytes), before → after.** `nope` 53,354,288 → 53,304,544; `NopeCaptureExtension` 47,992,184 → 47,963,360; `NopeControls` 5,343,096 → 5,343,096; `NopeWatch` 11,159,548 → 11,159,548. The whole `nope.app`: 122,496 KB → 122,420 KB (`du -sk`).

**One copy of NopeCore.** `nm --defined-only` count of `$s8NopeCore0A8SettingsCMn`: `nope` 1, `NopeCaptureExtension` 1, `NopeControls` 1, `NopeWatch` 1, `C2PAC` 0. `otool -L`: no binary links a NopeCore or NopeUI framework; only `C2PAC.framework` and the system's libraries. So each process holds NopeCore once, as before the change, and the watch app is unchanged.

**The unhosted unit tests.** `xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeUI -destination 'generic/platform=iOS Simulator' -derivedDataPath <dd> CODE_SIGNING_ALLOWED=NO`: `TEST BUILD SUCCEEDED`, no error. The 63 `@testable import NopeUI` and 13 `@testable import NopeCore` lines compile: the static framework and the package are built with `-enable-testing` in Debug. `NopeAppUnitTests.xctest` holds the test binary, `Info.plist` and its own copy of `NopeUIResources.bundle`; it links only XCTest and Swift Testing, and defines NopeCore's symbol once. The compiler prints 5 warnings, in `DesignTokensTests.swift` and `NoticeTests.swift` (a call to a main actor-isolated method of a view from a test function that isn't on the main actor). They are not new: the package's `build-for-testing` of the same tests at `50ed7d53` prints the same 5, word for word, and passes too.

**Not checked in the scratch copy:** the Debug build of the app, the watch build, `-showBuildSettings` differences, and the checks and scripts of section 6.2 of the design. All were checked on the branch (section 9).

**What this means for the layout (decision 212).**

- With shape (a), any Swift file under `App/NopeUI/` is compiled into the `NopeUI` module, and every other file outside `Resources/` would also be copied into `NopeUIResources.bundle` (a resource type such as a JSON or a property list), because the bundle target takes the whole folder. A `Configs/` folder holding only Swift files is therefore safe; a data file there should be a deliberate resource, or be listed as an exception of the bundle target.
- Values in `App/NopeUI/Configs/` would be in the `NopeUI` module, so the app and the Lock Screen camera read them only if they are `public`. The controls and the watch app don't link `NopeUI`: what they need (`NopeConfiguration.app` for `NightModeControl`, the brand) must reach them another way, for example a `Configs/` synchronized group of its own with an exception in the `NopeUI` target, as section 4 says.
- A cleaner split, not tried: the resources in a folder outside `App/NopeUI/` (for example `App/NopeUIResources/`) with its own synchronized group, so neither target needs an exception. That moves 1.4 MB of files a second time and changes the scripts' paths; it is a layout call.

## 3. The maintainer's choice

Shape (a), chosen by the maintainer on 2026-12-19, from the three calls this note listed after section 2a: (a) a static `NopeUI` framework plus a resource bundle target; (b) the design's fallback, the interface's files compiled into the app and the extension; (c) something else, such as one dynamic umbrella product of the package. Everything below is (a).

## 4. What moved

Commit `f61ef30e`, renames only (`git mv`, 189 files, all at 100% similarity, no content change):

| From | To | Files |
| --- | --- | --- |
| `Sources/NopeUI/` (code) | `App/NopeUI/` | 105 Swift files and `NopeUI.docc/NopeUI.md` |
| `Sources/NopeUI/Resources/` | `App/NopeUIResources/` | 15: `Localizable.xcstrings`, `Honesty.xcstrings`, `Manual/en.lproj/manual.json`, the 8 images in `Manual/images/`, and the 4 notice files (`GPL-3.0.txt`, `NOTICE.txt`, `THIRD-PARTY-NOTICES.txt`, `C2PA-LIBRARY-LICENSES.txt`) |
| `Tests/NopeUITests/` | `App/NopeAppUnitTests/` | 68 |

**Where the resources went, and why.** In their own folder, `App/NopeUIResources/`, with their own synchronized group, not under `App/NopeUI/Resources`. It builds cleanly and the built files are byte-identical (section 6). Neither target needs a membership exception: `App/NopeUI` is the framework's folder with no exception, and the bundle target takes only `App/NopeUIResources`. So a future `App/NopeUI/Configs/` (decision 212) can't be swept into the bundle as a resource.

Two files moved out of the package's tests in a later commit (`0733e0b3`), so that no package test reads an app file (section 7).

## 5. The wiring

Commits `5e4c31f8` to `ee8088ce`, each pushed:

- **`App/NopeCamera.xcodeproj`:**
  - **Target `NopeUI`.** A framework with `MACH_O_TYPE = staticlib`, not embedded; `APPLICATION_EXTENSION_API_ONLY = YES`; `DEFINES_MODULE = YES`; identifier `$(NOPE_BUNDLE_IDENTIFIER).ui`. Synchronized folder `App/NopeUI`. Links the package product `NopeCore`.
  - **The app and the Lock Screen camera** link `NopeUI.framework` and depend on it, in place of the package product `NopeUI`.
  - **Target `NopeUIResources`.** A bundle (`com.apple.product-type.bundle`, `WRAPPER_EXTENSION = bundle`, identifier `$(NOPE_BUNDLE_IDENTIFIER).ui.resources`). Synchronized folder `App/NopeUIResources`. Frameworks and Resources phases only. It is copied into the Resources phase of the app, the Lock Screen camera and `NopeAppUnitTests`, and each of them depends on it.
  - **Target `NopeAppUnitTests`.** An unhosted unit-test bundle. Synchronized folders `App/NopeAppUnitTests` and `App/Brand` (exceptions `Brand.xcconfig`, `README.md`). Links `NopeUI.framework` and `NopeCore`.
  - **The file reference of `DesignTokens.swift`**, which the app, the controls and the watch app compile, now has the path `NopeUI/DesignTokens.swift`.
  - **New shared scheme `NopeUI`.** It builds the framework and tests `NopeAppUnitTests` in Debug.
- **`App/NopeUI/ModuleBundle.swift` (new).** `Bundle.module` is `NopeUIResources.bundle`, looked up in `Bundle.main` and then in `Bundle(for:)` of a class of the module (the unhosted test bundle). No `bundle: .module` call changed.
- **`Package.swift`.** NopeUI's product, target and test target are removed. The header says that the interface, strings and manual are the app's.
- **Coverage gate.**
  - `check-coverage.sh <package-dd> [--app <app-dd>]`.
  - When `App/NopeUI/Logic/` holds a Swift file, that folder is gated at 100% from `NopeAppUnitTests`' coverage, and `--app` is required. Today the folder doesn't exist, so the app part prints "nothing of the app is gated".
  - `coverage_gate.py` takes roots (a module name, or a path) and fails a root whose files the report doesn't hold.
  - `test-check-coverage.sh` covers each case.
- **CI and the local runner.**
  - `build.yml`'s `unit-tests-run` job and `run-all-tests.sh`'s `unit-tests` step run the `NopeUI` scheme's tests after the package's, on the same Simulator. They pass both derived-data folders to the gate. On failure, `build.yml` uploads both result bundles.
  - `run-unit-tests-oldest-os.sh` runs both on iOS 26. A part that passed is not run again after the Simulator is added again.
  - The c2pa-lib cache keys in `build.yml`, `codeql.yml` and `testflight.yml`, and the site's path filters in `pages.yml`, take the new paths.
  - `test-run-all-tests.sh` and `test-ui-test-shards.sh` cover the new runs.
- **The other scripts.**
  - `check-architecture.sh` holds `App/NopeUI` to NopeUI's allowlist (`NopeCore Foundation SwiftUI`) and keeps the color rule there. `test-check-architecture.sh` adds failing cases for `App/NopeUI` importing UIKit, also from a subfolder, and a passing case for an app target.
  - `check-repo.sh`'s `UserDefaults` rule also reads `App/NopeAppUnitTests` (its `MemoryDefaults.swift` is allowed). `test-check-repo.sh` covers both.
  - `affected-tests-rules.txt` runs no UI tests for `App/NopeAppUnitTests/*`, with a test of that.
  - `test-check-brand.sh`'s fixtures use `Sources/NopeCore`, because `check-brand.sh` reads `Sources/` only and `App/` is not read.
  - The manual, site, notices, localization, copyright-year, security, store-ID, c2pa-lib and screenshot scripts, and their tests, read the new paths.
- **`check-docs.sh` and `docs_tool.py`.**
  - NopeUI leaves the package's module list.
  - A second pass builds the `NopeUI` scheme's documentation into `<dd>-app`, with the same warning filter (`/App/NopeUI/`). It checks comments with `docs_tool.py --sources App/NopeUI … -`, which exports nothing.
  - `docs/api/NopeUI.md` and its `llms.txt` line are removed. `llms.txt` says the interface has no API file and where its sources are.
- **Documents.**
  - AGENTS.md's module table and "Testability follows" (design 5.3).
  - `docs/ARCHITECTURE.md`: the repository layout, with three new rows, and the module row.
  - `docs/TESTING.md`: the package's test command and the app's, as answer (b) of section 7 of the design says.
  - The paths in `THIRD_PARTY.md`, `c2pa-lib/`, `docs/RELEASING.md`, 12 design notes, `manual/FORMAT.md`, `manual/facts.json` and `site/content/`.
  - A comment in `Sources/NopeCore/NopeTheme.swift` and its line in `docs/api/NopeCore.md`.

## 6. Before and after: the built app

Release build of `NopeApp` for `generic/platform=iOS` at `50ed7d53` (before) and at `ee8088ce` (after). Each built file was compared with `cmp`:

- **The interface's resources: 34 of 34 identical.** In both the app and the Lock Screen camera, these 17 files are byte-identical with the old `NopeKit_NopeUI.bundle`'s:
  - `en.lproj/Localizable.strings` and `.stringsdict`;
  - `Honesty.strings` and `.stringsdict`;
  - `manual.json`;
  - the 8 manual images;
  - the 4 notice files.

  The bundle's file list is the same (same md5 of the lists). Only the bundle's name changes: `NopeKit_NopeUI.bundle` → `NopeUIResources.bundle`. Its `Info.plist` has identifier `com.photivra.nope.dev.ui.resources`, name `NopeUIResources`, and the app's version.
- **The app's own files: identical.**
  - `Info.plist`, which holds the Home Screen name `nope.`;
  - `en.lproj/InfoPlist.strings`, with the permission texts;
  - `Localizable.strings`, `Honesty.strings` and `AppShortcuts.strings` of `App/Shared` and the app;
  - `PrivacyInfo.xcprivacy`;
  - every other file with the same path, except the generated ones below.
- **Different bytes, all generated:**
  - the 4 binaries;
  - `Assets.car` and the watch app's `Assets.car`: the icon's rendition names carry a build identifier;
  - `Metadata.appintents/root.ssu.yaml`: the same lines in another order (identical when sorted);
  - `en.lproj/nlu.appintents/nlu.lzfse` and its `<hash>.version` file name.
- **Sizes (bytes):**

  | Binary or folder | Before | After |
  | --- | --- | --- |
  | `nope` | 53,354,288 | 53,309,488 |
  | `NopeCaptureExtension` | 47,992,184 | 47,963,360 |
  | `NopeControls` | 5,343,096 | 5,343,096 (unchanged) |
  | `NopeWatch` | 11,159,548 | 11,159,548 (unchanged) |
  | `nope.app` (`du -sk`) | 122,496 KB | 122,428 KB |

  `Frameworks/` holds only `C2PAC.framework`, as before. No `NopeUI.framework` is shipped, because it is static.
- **One NopeCore per process.** `nm --defined-only` count of `$s8NopeCore0A8SettingsCMn`: `nope` 1, `NopeCaptureExtension` 1, `NopeControls` 1, `NopeWatch` 1. `otool -L` lists no NopeCore or NopeUI framework in any binary.
- **Build settings.** `xcodebuild -showBuildSettings -target <T> -configuration Release` for `NopeApp`, `NopeCaptureExtension`, `NopeControls` and `NopeWatch`, before and after, with the checkout path normalized: **no difference**.
- **The built manual.** `scripts/build-manual.py` writes a file identical to the committed one, and `scripts/check-manual.sh` passes (82 topics).

## 7. Files beyond the design's list

- **`App/NopeUI/ModuleBundle.swift`** (new). `Bundle.module` for a static framework's resource bundle, which shape (a) needs.
- **`App/NopeUIResources/`** instead of `App/NopeUI/Resources` (section 4).
- **`App/NopeAppUnitTests/CommittedManualTests.swift`** (new), with `theCommittedFileDecodes` moved from `Tests/NopeCoreTests/ManualTests.swift`. `ManualFixture.committedFile` and its `repositoryRoot` are removed. The design's "13 NopeCore test cases that read the committed manual" (section 1.3) turned out to be this one test: it is the only package test that reads `manual.json`.
- **`App/NopeAppUnitTests/ExposureAidsTableTests.swift`** (new). `ExposureBandsTests.noTableIndexedByBrightnessIsBuiltOrUsed` read two app files, `ExposureAidsOverlay.swift` and `FalseColorLegend.swift`. The package's test keeps `ExposureBands.swift`, and the app's test checks the two app files with the same patterns.
- **The coverage gate's `--app` option.** Built in UM, not left for UD's first `Logic/` file, so that the CI wiring is done once.
- **`run-unit-tests-oldest-os.sh`, `test-ui-test-shards.sh`, `test-run-all-tests.sh`, `test-check-repo.sh`, `test-affected-tests.sh`** and the four workflows' cache keys and path filters.
- **`docs_tool.py`** (`--sources`, and `-` for no export).

## 8. For group UD (decisions 212 and 209)

- **Where `Configs/` goes.** `App/NopeUI/Configs/` would be inside the `NopeUI` framework's synchronized folder, so every Swift file there is compiled into the module `NopeUI`.
- **Visibility.** The app and the Lock Screen camera read those values only if they are `public`, or `package` if the build gives a package name, which it does not today.
- **The controls and the watch app.** They don't link `NopeUI`, and `NightModeControl` needs `NopeConfiguration.app`. So either:
  - make `Configs/` a synchronized group of its own, shared by the app, the extension, the controls, the watch app (if needed) and `NopeAppUnitTests`, the way `App/Brand/` is today, with a membership exception in the `NopeUI` target so that it isn't compiled twice; or
  - keep a separate copy for the controls.

  `App/NopeUI` has no exception today.
- **Data files.** The resource bundle takes only `App/NopeUIResources/`, so a data file in `Configs/` is not copied anywhere unless UD adds it.
- **No rule touches `Configs/`.** UM added no resource rule and no synchronized-folder exception that names it.
- **What UD still has to do** (design 6.5):
  - the `Logic/` folder: the coverage gate is ready (section 5);
  - the themes' and the brand's leftovers;
  - the color rule's second allowed file in `check-architecture.sh`;
  - the brand check's two steps;
  - `App/Brand/` → `App/NopeUI/Configs/` (decision 212).

## 9. Checks run on `db-UM`

Compile-only, with `-derivedDataPath <scratch> CODE_SIGNING_ALLOWED=NO`. No Simulator was booted and no test was run.

| Check | Command | Result |
| --- | --- | --- |
| Release app | `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Release -destination 'generic/platform=iOS'` | Succeeded, 0 warnings |
| Debug app | the same with `-configuration Debug` | Succeeded, 0 warnings |
| Watch app | `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeWatch -destination 'generic/platform=watchOS'` | Succeeded |
| Package tests compile | `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS Simulator'` | Succeeded, 0 warnings |
| App unit tests compile | `xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeUI -destination 'generic/platform=iOS Simulator'` | Succeeded. Its compiler warnings (main actor-isolated calls in `DesignTokensTests`, `NoticeTests` and `#expect` expansions) are, line for line, the ones the package's `build-for-testing` of the same tests printed at `50ed7d53`. None is new |
| Byte comparison, one copy, sizes, build settings | section 6 | As section 6 |
| Interface docs | `xcodebuild docbuild -project App/NopeCamera.xcodeproj -scheme NopeUI …` then `docs_tool.py --sources App/NopeUI … - NopeUI` | No warning in `App/NopeUI`. 4,157 documented symbols (the old `NopeUI.md` had 4,156; the one more is `Bundle.module`). 100% coverage |
| Scripts' own tests | every `scripts/test-*.sh`, and `scripts/test_check_site.py` (through `test-check-site.sh`) | All passed |
| Repository checks | `scripts/check-repo.sh`, `scripts/check-architecture.sh`, `scripts/check-manual.sh` | Passed |

**Not UM's, found on the way, for the integration of XS and XD:**

- `scripts/check-docs.sh` fails at the base `50ed7d53` already, in the package's pass:
  - DocC warnings `'NopeBrand' doesn't exist` in `Sources/NopeSigning/ClaimGenerator.swift`, `ContentCredentialsSigner.swift` and `SelfIssuedCertificate.swift`. The links need the module, ``NopeCore/NopeBrand/…``.
  - Three stale symbol links in NopeCore: `MetadataComparison.swift:246`, `PhotoDetailsValues.swift:424`, `ShareWithoutDetails.swift:113`.
  - Two missing comments: `LocationFix.init(latitude:…)` in `CoreLocationProvider.swift`, and `SystemDeviceMotion.init()`.
- `docs/api/` of the base is behind its code (regenerating changes `NopeCore.md`, `NopeCapture.md` and `NopeSigning.md` by about 2,400 lines).
- So UM changed only its own line in `docs/api/NopeCore.md` and removed `NopeUI.md`. The full regeneration belongs with the integration step that adds `NopeViewfinder` and `NopeWatchLink` (XD's note, 5.2).

## 10. The later runs (need a Simulator)

From the repository root, on a free Simulator (`<sim>`, for example `platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2`).

**Unit tests and coverage:**

```sh
xcodebuild test -scheme NopeKit-Package -destination '<sim>' \
  -derivedDataPath <out>/DerivedData -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
  'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all'
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -destination '<sim>' \
  -derivedDataPath <out>/DerivedData-app -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
  'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all'
scripts/check-coverage.sh <out>/DerivedData --app <out>/DerivedData-app
```

The same, with result bundles, is `scripts/run-all-tests.sh --only unit-tests`. Check: the package scheme's test count drops by exactly the count the `NopeUI` scheme runs (design 6.3 item 4), plus the 2 tests moved in `0733e0b3`.

**Documentation:** `scripts/check-docs.sh <out>/DerivedData-docs`. It fails until the integration fixes the package's warnings listed in section 9.

**UI tests:** the whole suite once, iPhone and iPad, as section 6.4 of the design says:

```sh
scripts/run-all-tests.sh --only ui-tests
scripts/run-all-tests.sh --only ui-tests-ipad
```

Or run `scripts/run-all-tests.sh` for everything. The watch UI tests are not needed, because the watch app doesn't link `NopeUI`. To check in that run: the Lock Screen camera's tests find the strings and the manual in its own copy of `NopeUIResources.bundle`.
