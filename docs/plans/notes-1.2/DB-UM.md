# Developer base: group UM, the interface moves into the app (decision 209) — stopped at the first check

Design: [DB-209-design.md](DB-209-design.md), sections 1.4, 6.2 and 6.3. Branch `db-UM`, from `50ed7d53` (`int-1.2.0` with BR, XS and XD merged and integrated).

**State.** The design's first step, the one-copy check (section 1.4, section 6.3 item 1), failed: with the chosen target shape, an embedded framework `NopeUI` that links the package product `NopeCore`, NopeCore's code is in the app's process twice, in the Lock Screen camera's process twice and in the watch app's process twice. As the design says, UM stopped there. Nothing was renamed, no wiring was written, and no file of the app or the package changed. This note is the only change on the branch. The target shape needs the maintainer's call (section 4).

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
- The 13 NopeCore test cases that read the committed manual were not moved (section 1.3 of the design); that is a separate step.

**Release build.** `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Release -destination 'generic/platform=iOS' -derivedDataPath <dd> CODE_SIGNING_ALLOWED=NO`: succeeded. The baseline is the same command at `50ed7d53`, rebuilt for this comparison.

**The interface's resources, byte for byte.** In both the app and the Lock Screen camera, each of these 17 files was compared with `cmp` against the baseline's `NopeKit_NopeUI.bundle`: `en.lproj/Localizable.strings`, `Localizable.stringsdict`, `Honesty.strings`, `Honesty.stringsdict`, `manual.json`, the 8 manual images and the 4 notice files. **All 34 are identical.**

- The bundle's name and path change: `nope.app/NopeKit_NopeUI.bundle` → `nope.app/NopeUIResources.bundle`, and `nope.app/Extensions/NopeCaptureExtension.appex/NopeKit_NopeUI.bundle` → `…/NopeUIResources.bundle`. The file list inside is the same (18 files with `Info.plist`). The bundle's `Info.plist` differs: identifier `com.photivra.nope.dev.ui.resources` (was SwiftPM's `<package>.NopeUI.resources`), name `NopeUIResources`, and it now carries the app's version and build (1.1.0, 9).
- No `NopeUI.framework` is in the product; `Frameworks/` holds only `C2PAC.framework`, as before.
- Every other file of the app with the same path: identical, except the four binaries, `Assets.car` and the watch app's `Assets.car` (the only difference `assetutil --info` shows is the app icon's rendition name, which carries a build-time identifier, and its digest), `Metadata.appintents/root.ssu.yaml` (the same lines in another order, checked by sorting both) and `en.lproj/nlu.appintents` (a generated hash). The app's own strings, `InfoPlist.strings` (the Home Screen name and the permission texts), `Info.plist` and the privacy manifest are identical.

**Binary sizes (bytes), before → after.** `nope` 53,354,288 → 53,304,544; `NopeCaptureExtension` 47,992,184 → 47,963,360; `NopeControls` 5,343,096 → 5,343,096; `NopeWatch` 11,159,548 → 11,159,548. The whole `nope.app`: 122,496 KB → 122,420 KB (`du -sk`).

**One copy of NopeCore.** `nm --defined-only` count of `$s8NopeCore0A8SettingsCMn`: `nope` 1, `NopeCaptureExtension` 1, `NopeControls` 1, `NopeWatch` 1, `C2PAC` 0. `otool -L`: no binary links a NopeCore or NopeUI framework; only `C2PAC.framework` and the system's libraries. So each process holds NopeCore once, as before the change, and the watch app is unchanged.

**The unhosted unit tests.** `xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeUI -destination 'generic/platform=iOS Simulator' -derivedDataPath <dd> CODE_SIGNING_ALLOWED=NO`: `TEST BUILD SUCCEEDED`, no error. The 63 `@testable import NopeUI` and 13 `@testable import NopeCore` lines compile: the static framework and the package are built with `-enable-testing` in Debug. `NopeAppUnitTests.xctest` holds the test binary, `Info.plist` and its own copy of `NopeUIResources.bundle`; it links only XCTest and Swift Testing, and defines NopeCore's symbol once. The compiler prints 5 warnings, in `DesignTokensTests.swift` and `NoticeTests.swift` (a call to a main actor-isolated method of a view from a test function that isn't on the main actor). They are not new: the package's `build-for-testing` of the same tests at `50ed7d53` prints the same 5, word for word, and passes too.

**Not checked:** whether the tests pass (they need a Simulator), the Debug build of the app, the watch build, `-showBuildSettings` differences, and the checks and scripts of section 6.2.

**What this means for the layout (decision 212).**

- With shape (a), any Swift file under `App/NopeUI/` is compiled into the `NopeUI` module, and every other file outside `Resources/` would also be copied into `NopeUIResources.bundle` (a resource type such as a JSON or a property list), because the bundle target takes the whole folder. A `Configs/` folder holding only Swift files is therefore safe; a data file there should be a deliberate resource, or be listed as an exception of the bundle target.
- Values in `App/NopeUI/Configs/` would be in the `NopeUI` module, so the app and the Lock Screen camera read them only if they are `public`. The controls and the watch app don't link `NopeUI`: what they need (`NopeConfiguration.app` for `NightModeControl`, the brand) must reach them another way, for example a `Configs/` synchronized group of its own with an exception in the `NopeUI` target, as section 4 says.
- A cleaner split, not tried: the resources in a folder outside `App/NopeUI/` (for example `App/NopeUIResources/`) with its own synchronized group, so neither target needs an exception. That moves 1.4 MB of files a second time and changes the scripts' paths; it is a layout call.

## 3. For the maintainer

The design's fallback (section 1.4, right column: the interface's files join the app's and the extension's targets) was not built, as the task said. The calls that are open:

- **(a) A static `NopeUI` framework plus a resource bundle target** (2.3 above): keeps the module name `NopeUI`, the 13 imports, the 63 `@testable import NopeUI` lines, unhosted unit tests and the folder rule of `check-architecture.sh`; the installed app has two copies of the interface's code, as 1.1.0 has. Size of the App Store product: about as 1.1.0 (not measured beyond the probe).
- **(b) The design's fallback, membership in both targets:** compiled twice, unit tests hosted by the app, 13 imports go and 63 test imports change (section 1.4's table).
- **(c) Something else**, for example the app's package products in one dynamic umbrella product of the package (a package API change).

## 4. For group UD (decision 212, `App/NopeUI/Configs/`)

Decision 212 puts every configuration this app passes to the package in `App/NopeUI/Configs/`, in group UD. What UD needs from UM's shape:

- With (a), a static framework, or the design's dynamic framework, `App/NopeUI/` is its own module `NopeUI`. Values in `Configs/` that the app target or the Lock Screen camera reads (`NopeBrand.app`, `NopeConfiguration.app`, the factory settings, the processing switches, the red table) must then be `public` in that module, or `Configs/` must be a separate synchronized group shared by the app, the extension, the controls (`NightModeControl` needs `NopeConfiguration.app`) and the unit-test target, the way `App/Brand/` is today, with a membership exception so the `NopeUI` target doesn't compile it as well. The controls extension and the watch app don't link NopeUI, so the second form is the one that reaches them without linking the interface.
- With (b), the files are in the app's module already, and `Configs/` is part of the synchronized folder; the controls still need their own membership.
- Whatever the shape, UM should not add a resource rule or synchronized-folder exception that would sweep a future `Configs/` folder in as a resource. None was added: UM wrote no wiring.

## 5. Checks run

| Check | Command | Result |
| --- | --- | --- |
| Release build of the unchanged tree, for the later before/after comparison | `xcodebuild build … -scheme NopeApp -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO` at `50ed7d53` | Succeeded (67 s). `nope` 53,354,288 bytes, `NopeCaptureExtension` 47,992,184, `NopeControls` 5,343,096; `NopeKit_NopeUI.bundle` in the app and in the extension, each with `en.lproj/Localizable.strings`, `.stringsdict`, `Honesty.strings`, `.stringsdict`, `manual.json`, the eight manual images and the four notice files |
| The one-copy check | as section 1 | Failed: two copies in the app, the extension and the watch app |
| Variants | as section 2 | 1 and 2 fail to build; 3 builds with one copy |

Not run, because nothing was moved: the package and app compiles of the moved tree, `scripts/check-repo.sh`, the scripts' tests, `docs/api/` regeneration and the strings and manual comparison. No Simulator was booted. The scratch worktrees and derived data were deleted.

## 6. Still to do once the shape is chosen

Everything in section 6.2 of the design: the renames (commit 1), the wiring, `Package.swift`, the scripts and workflows, AGENTS.md, `docs/ARCHITECTURE.md`, `docs/TESTING.md`, `check-docs.sh` with `NopeViewfinder` and `NopeWatchLink` added and `docs/api/` regenerated, and the comparison of the built strings and manual against the Release build above (rebuild it from `50ed7d53` with the command in section 5).
