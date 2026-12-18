# Developer base, wave 0: measurements and spikes S1, S2, S4 (#202, #206)

Plan: [1.2.0-developer-base.md](../1.2.0-developer-base.md), sections 1.1 to 1.4, 4, 5.1, 5.5, 5.7, decisions 175 to 197.

Measured on `int-1.2.0` at `d0917de3`, on a throwaway branch in a separate worktree; no app code changed on any shared branch, and no simulator was used. `d0917de3` was cut from `v1.1.0` (`7c277095`); their `Sources/` differ only in three lines of `manual.json`. The earlier measurements of section 1 were made at `ecf2de31`. Where a number below is compared with `ecf2de31`, both commits were measured again with the same script, so the comparison is like for like even where a rule differs from the one behind the plan's table.

Tools: Xcode 27.3 (27C47), Swift 6.4.4. Every build ran with `nice -n 15`, for a generic iOS device, with `CODE_SIGNING_ALLOWED=NO`. Nothing was signed, installed or run. Anything not measured is labelled **Assumption**.

## Results in short

| Spike | Result |
| --- | --- |
| 1.1 to 1.4 again | Unchanged in substance. The package still resolves, downloads `C2PAC` and builds for an outside project, from a local path and from tag `v1.1.0`. The 20 probe items give the same compiler answers. Every brand value of 1.4 is still there; three more interface strings name the app. |
| S1 | **Passes, with a condition.** `swift package diagnose-api-breaking-changes` makes a baseline for all five modules and fails on a removed public function, **when given the iOS triple and SDK**. Without them it builds for macOS and fails. It also reports changes to `@_spi` declarations, so the check must filter out the not-promised tier itself. |
| S2 | **The draft stable list is not small once it compiles.** Its own signatures pull in 188 more top-level NopeCore declarations (227 in all, of 318). NopeUI uses **54 more top-level declarations and 49 more `CameraModel` members** beyond that. The app targets add 25 types and 13 `CameraModel` members (17 types of them used by the app alone). Together: 300 of 318 top-level declarations, 2,348 of 2,489 public declaration lines. `@_spi(NopeInternals)` works across the package's modules, the app and an outside package, with no build setting. |
| S4 | **Builds; the brand check fails, as expected before groups BR and BS.** An Xcode app target with its own bundle identifier and App Group, embedding the package from a local path and from tag `v1.1.0`, builds in both cases. `strings` and a byte search find Photivra values in the executable (198 strings), in `NopeKit_NopeUI.bundle` (7 files) and in `C2PAC.framework/Info.plist` (its bundle identifier, which 1.4 did not list). |

## 1. Measurements 1.1 to 1.4, repeated

### 1.1 What an outside project can do

The consumer: a package outside the repository with one executable target that imports all five products and builds the same pipeline as 1.1 (`AVFoundationCaptureBackend`, `PhotoSaver` with `RAWDeveloper`, `ContentCredentialsSigner`, `ImageIOReadBack`, `PhotoKitLibrary`, `ImageIOThumbnailer`, `ImageIOPreviewer`, `ShareStaging`) under `CameraScreen`; 27 lines of Swift. The local-path build used a copy of the package made with `git archive`, so the worktree got no `.swiftpm` folder.

| What | From a local path at `d0917de3` | From GitHub, `exact: "1.1.0"` |
| --- | --- | --- |
| Resolution | Resolved; the three Apple packages at their exact pins | Resolved to tag `v1.1.0` at `7c277095` |
| Binary target `C2PAC` | Downloaded from `c2pa-lib-v0.92.0-3` (it was `-2` at `ecf2de31`), checksum accepted | The same |
| Resources | `NopeKit_NopeUI.bundle` with the catalogs, the manual and its pictures, `GPL-3.0.txt`, `NOTICE.txt`, and since `ecf2de31` also `THIRD-PARTY-NOTICES.txt` and `C2PA-LIBRARY-LICENSES.txt` | The same |
| Build | **Succeeded**, 26 s wall time; an arm64 Mach-O executable | **Succeeded**, 27 s. The 1.0.0 failure of 1.1 is gone because the consumer's 1.1 API (`ShareStaging`) is in 1.1.0 |
| What a consumer downloads | — | A 111 MB bare clone and a 78 MB checkout (69 MB and 56 MB for 1.0.0) |

### 1.2 The public surface

Same script for both commits. "Public declaration lines" are lines that begin a `public` or `open` declaration. "Public types" counts `struct`, `class`, `enum`, `actor` and `protocol`. The last column uses this script's rule for top-level types without `public`, which gives 493 for NopeUI at `ecf2de31` where the plan's table has 475; compare the two columns with each other, not with the plan.

| Module | Swift files | Lines | Public declaration lines | Public types (protocols) | Internal top-level types |
| --- | --- | --- | --- | --- | --- |
| NopeCore | 144 → 147 | 33,862 → 34,771 | 2,445 → 2,489 | 415 (26) → 422 (26) | 31 → 31 |
| NopeCapture | 30 → 31 | 5,398 → 5,726 | 54 → 54 | 8 (1) → 8 (1) | 34 → 36 |
| NopeDevelop | 12 → 12 | 2,368 → 2,368 | 37 → 37 | 7 → 7 | 9 → 9 |
| NopeSigning | 13 → 13 | 1,190 → 1,190 | 20 → 20 | 7 (2) → 7 (2) | 8 → 8 |
| NopeUI | 98 → 105 | 44,728 → 48,607 | 70 → 78 | 17 → 19 | 493 → 533 |

- NopeUI's two new public types are `CameraDisplay` and `CameraDisplayFollower`; its public environment values went from 25 to 26.
- Still no `package` access and no `@_spi` in `Sources/`. `@testable import` is used 214 times (114 for NopeCore), up from 198 (109).

### 1.3 The 20-item compile probe

The probe was written again from the table of 1.3 (the original file was not kept) and compiled against the package at `d0917de3`. Every item gives the same answer as at `ecf2de31`:

| # | Wanted | Compiler's answer |
| --- | --- | --- |
| 1 | `ClaimGenerator(name:version:)` | Extra argument `name` |
| 2 | Assign `ClaimGenerator.appName` | A `let` constant |
| 3 | `SelfIssuedCertificate.commonName` | Not in scope (internal) |
| 4 | Assign `MetadataPlan.appName` | A `let` constant |
| 5 | Assign `FeedbackMessage.address` | A `let` constant |
| 6 | Assign `BuildInfo.repositoryAddress` | A `let` constant |
| 7 to 9 | `QuickControls`, `StatePills`, `CameraWarnings` builders | Not in scope (internal) |
| 10, 11 | `NopeColor`, `NopeFont` | Not in scope |
| 12 | `ManualReader(bundle:)` | No such argument |
| 13 to 17 | `HonestyScreen`, `AboutScreen`, `FirstRunView`, `PhotoViewerScreen`, `LightMeterSheet` | Not in scope |
| 18 | `NopeSettings(store:)` | Wrong label; only `defaults: UserDefaults` |
| 19 | NopeUI's string tables (`SettingsText.bundle`) | Not in scope |
| 20 | `TIFFReader` | Not in scope |
| — | A `PhotoLibrary` of one's own; `NopeTheme.custom`; `MetadataAllowlist`, `MetadataPlan`, `DNGPreviewWriter`, `SimulatedCaptureBackend`, `SharedSettingsStore` | **Compile** |

A fact the earlier table did not mention: `ManualReader.init` also takes `file: Data? = nil`, "the bytes of a manual's file to read in place of the bundled one (Debug fixtures)". It is public, so an outside app can pass its own `manual.json` bytes today; the manual's pictures still come from NopeUI's bundle. It was there at `ecf2de31` too.

### 1.4 This app's name and addresses in the libraries

Every value in the table of 1.4 is still in the libraries. Lines that moved:

- `AboutScreen.swift`: the source address 99 → 101, privacy 105 → 107, issues 111 and 118 → 113 and 120, the name and sentences 165, 193, 212, 241, 369, 371, 403 → 167, 195, 214, 243, 373, 375, 407; the feedback sentence 301 → 305.
- `SystemCaptureHardware.swift`: 92, 112, 119 → 97, 121, 128.
- `ComparisonScreen.swift`: the wordmark 689 → 888.
- Unchanged: `ClaimGenerator.swift:10`, `SelfIssuedCertificate.swift:22`, `ContentCredentialsManifest.swift:161, 164, 166`, `MetadataPlan.swift:19`, `BuildInfo.swift:31`, `FeedbackMessage.swift:27`, `ManualText.swift:170`, `FirstRunView.swift:32`, `CameraCommands.swift:64`, `PhotoKitLibrary.swift:28`, `SystemLiveView.swift:78`, `SimulatedCaptureBackend.swift:25`.

New since `ecf2de31`:

- Three more interface strings with the full name: the Last Photo Opens footer (`CaptureFeedback.swift`), and two Last Photo viewer sentences that replace one (`PhotoViewer.swift`).
- Catalogs, counted with one rule at both commits: `Honesty.xcstrings` 423 → 432 keys, 87 → 88 with the full name; `Localizable.xcstrings` 890 → 922 keys, 8 → 9. `manual.json`: 31 lines name the app or its site, unchanged.
- Not in the table of 1.4, found by S4: `C2PAC.framework`'s `CFBundleIdentifier` is `com.photivra.nope.C2PAC`, set when the binary is built; and the translator comments, many of which say "Keep "Photivra Nope Camera" unchanged", are compiled into the executable (77 of its 198 matching strings).

## 2. S1: the API check's tool

**Verdict: passes on the Mac, with the iOS triple.**

- `swift package diagnose-api-breaking-changes <treeish>` with no other options builds for the host, macOS, and stops: `C2PAC.xcframework` has no macOS library.
- With the iOS triple and SDK it works:

  ```
  swift package --triple arm64-apple-ios26.0 --sdk "$(xcrun --sdk iphoneos --show-sdk-path)" \
    diagnose-api-breaking-changes <treeish> --baseline-dir <dir>
  ```

  Against itself it reports "No breaking changes detected" for each of NopeCapture, NopeCore, NopeDevelop, NopeSigning and NopeUI, in 30 s of wall time. The baseline is one `arm64-ios.json` per module, 7.6 MB in all (NopeCore 7.1 MB, NopeUI 320 KB, the other three 224 KB together).
- **A removed public function fails the check.** After removing `SimulatedCaptureBackend.finishEvents()` in a commit, the command exits 1 with "API breakage: func SimulatedCaptureBackend.finishEvents() has been removed" for NopeCore and "No breaking changes" for the other four. The second run reused the stored baseline and built only the current tree (27 s).
- **It also reports the `@_spi` tier.** With `FeedbackMessage` marked `@_spi(NopeInternals) public`, removing one of its members was reported as a breaking change in the same way. So `scripts/check-package-api.sh` (5.5) must remove the not-promised tier from the result itself: for example with `--breakage-allowlist-path` written from the not-promised list, or by keeping only the lines that name a stable declaration. `swift-api-digester -help` lists `-ignore-spi-group-new-api`, which is about missing `@available` on new API, not about breakage; no option to ignore an SPI group's breakage was found.
- **Not measured:** watchOS. The package also declares watchOS 26; the check above covers the iOS build only. **Assumption:** the stable tier is the same source on both, so one platform is enough.

**What the GitHub macOS runner would need** (not run there): an Xcode with the iOS SDK (the one the app's CI already selects); the baseline treeish present in the checkout (`fetch-depth: 0`, or fetching the previous release's tag); network access for SwiftPM to fetch the three Apple packages and the `C2PAC` release asset for both trees, or a cache of them; about a minute of build. Whether a committed `--baseline-dir` lets the command skip building the baseline tree on the runner was not tested: on the Mac the stored baseline was reused when its directory was named by the commit, and the command still needed the treeish.

## 3. S2: what the app really uses

### Method

A script changed `public` to `package` on every top-level NopeCore declaration that is not in the draft stable list, and on the public members of extensions of such declarations. Two types stayed public with only some members public: `CameraModel` and `PhotoSaver`. Members of a demoted type keep their `public` keyword, which makes them `package` in effect. Then: build, read the errors, make each declaration named in an error public again, and build again, until it builds. The count is by top-level declaration (a type with all its members), except for `CameraModel`, which is counted by member.

The draft stable list of 5.1, as the seed:

- **39 top-level declarations:** `CameraState`, `CameraIntent`, `DeviceCapabilities`, `NopeSettings`, `SettingsPresets`, `NopeTheme`, `SimulatedCaptureBackend`; the NopeCore types that `docs/BUILDING-AN-INTERFACE.md` names (`SessionPhoto`, `SavedPhoto`, `MetadataSettings`, `ManualControlsModel`, `LockedMetadataItem`, `ShortcutInbox`); and the 26 public protocols.
- **14 `CameraModel` members** that the guide names: `init`, `state`, `send`, `observeEvents`, `previewSource`, `manual`, `currentShootingMode`, `isBracketOn`, `isCleanView`, `sessionPhotos`, `setManualControls`, `rememberedDrive`, `restoreDrive`, `shutter`.
- **`PhotoSaver.init`.**
- `NopeBrand`, `AppPromise` and `SettingsStoring` do not exist yet and are not in the count.

Four builds, each repeated until it passed:

1. NopeCore alone (`swift build` for the iOS triple). The errors are public declarations whose signatures use a demoted type: the closure of the draft list. 46 rounds.
2. NopeCapture, NopeDevelop, NopeSigning and NopeUI in the package. They see `package` declarations, so the errors are only in their own public signatures. 9 rounds.
3. The app project, scheme `NopeApp`, Debug: the app, the watch app, the Lock Screen camera extension and the controls. 12 rounds.
4. NopeUI's sources copied into a package outside this one, so `package` declarations are not visible to them, against NopeCore demoted to the result of step 1. This is NopeUI's own list for decision 196. 27 rounds.

### Counts

| Step | Top-level declarations made public | Public declaration lines in them |
| --- | --- | --- |
| Draft stable list (seed) | 39, plus 14 `CameraModel` members and `PhotoSaver.init` | 313, plus 24 |
| Needed by the draft list's own signatures (step 1) | **188** | 1,388 |
| Needed by the public surface of the other four modules (step 2) | 12, all from NopeUI's public environment values and screens | 89 |
| Needed by the app targets (step 3) | 27 (25 by the app targets, 2 by NopeUI under `xcodebuild`, see the limits), plus 13 `CameraModel` members | 198, plus 15 |
| **Used by NopeUI beyond the draft list and its closure (step 4)** | **54, plus 49 `CameraModel` members** | 436, plus 58 |
| All of them | **300 of NopeCore's 318** top-level public declarations; 90 of `CameraModel`'s 118 public lines | **2,348 of 2,489** |

Left as `package` at the end: 18 top-level declarations (`BurstPreviewSize`, `CaptureDimming`, `CopyImageAccount`, `CopyImageData`, `HEIFLayout`, `HardwareButtonPhase`, `LevelTracker`, `LiveUpdateRate`, `MetadataVerifier`, `MetadataViolation`, `PhotoSizeEstimate`, `PreviewRateRule`, `RateLimiter`, `SaveBufferPolicy`, `SeriesGuard`, `SeriesStop`, `SimulatedPreviewSource`, `WatchRetrySchedule`), 20 `CameraModel` members and 7 of `PhotoSaver`'s 8 public lines.

What the closure says: `NopeSettings`, `CameraState`, `DeviceCapabilities` and the capability protocols use almost every value type in NopeCore in their signatures (shooting modes, drive, bracket, interval, focus, metering, white balance, metadata, presets, Assistant Access, Live Activity text, readings and maps). A stable tier that promises `NopeSettings`' properties and the protocols as they are promises those 188 declarations too. Making the tier smaller means changing those signatures, not only the list.

### The list for decision 196: what NopeUI uses beyond the draft stable list

**54 top-level declarations:** `AssistantGateOutcome`, `AssistantNotice`, `AssistantRequestRecord`, `AssistantRequestResult`, `AssistantSession`, `AstroEstimate`, `AstroExposure`, `AstroModel`, `BatteryWarning`, `BracketModel`, `BuildInfo`, `CameraSwitch`, `ComparisonModel`, `CopyrightNotice`, `DeviceStatus`, `FeedbackMessage`, `FocusAfterBracket`, `FocusBracketProgress`, `FocusBracketResult`, `FocusRangeEditing`, `GridGeometry`, `GuideCardContext`, `GuideInvitation`, `GuideLine`, `GuidePoint`, `HelpScreen`, `IdlePause`, `IntervalBlocker`, `IntervalEstimate`, `KeptTopInset`, `LensChangeBlocker`, `LensPinch`, `LensPinchSwitcher`, `LevelModel`, `LevelState`, `LevelTapRule`, `LightMeter`, `LightMeterCalculator`, `LightModel`, `LiveViewModel`, `ManualSearch`, `MeteringSpotPlace`, `NightStatus`, `NopeMarkColors`, `NopeThemeState`, `OtherCameraResult`, `PhotoComparison`, `PhotoSizeChangeBlocker`, `PhotosOpenStatus`, `PrivacyCoverRule`, `SceneActivitySource`, `ShareCopy`, `SystemBarsRule`, `WatchBurstGuard`.

**49 `CameraModel` members:** `astro`, `astroEstimate`, `beginShare`, `bracketing`, `burstSpeed`, `burstSpeeds`, `canCapture`, `canExposureBracket`, `canFocusBracket`, `canPressShutter`, `canShare`, `canUseAstro`, `cancelShutterHolds`, `capabilities`, `captureFormat`, `closeUpLens`, `comparison`, `comparisonAppliesToNextPhoto`, `deviceOffersAstro`, `deviceStatus`, `drive`, `flashModeForShutter`, `focusBracketStorageBytes`, `focusRangeValue`, `holdsBackLevelTap`, `intervalBlocker`, `intervalEstimate`, `isBurstShutter`, `isFocusBracketOn`, `keepsScreenForSeries`, `leaveHiddenShootingMode`, `lensChangeBlocker`, `light`, `live`, `location`, `offeredShootingModes`, `offersBracket`, `perform`, `photoSizeChangeBlocker`, `pinchSwitchesLenses`, `runIdleRules`, `saveQueue`, `sceneDidChange`, `selectedLens`, `setAstro`, `showsSteadyHint`, `shutterUsesFlash`, `storageWarning`, `turnOffAstroInIntervalShooting`.

Of the 54, 12 are already needed by NopeUI's own public surface (step 2: the Assistant Access types, `BuildInfo`, the guide invitation types, `PhotosOpenStatus`, `PrivacyCoverRule`, `SceneActivitySource`, `WatchBurstGuard`). By a name search, which may over-count common member names, 67 of NopeUI's 105 files use something on these lists. Under (a) of decision 196 each item is made stable or NopeUI is changed not to need it; under (b) those files would import NopeCore with `@_spi(NopeInternals)`.

### What the app targets use beyond that

Found in step 3 (Debug configuration):

- **The watch app (`NopeWatch`), 9:** `PhoneUpdate`, `WatchBurstSummary`, `WatchCameraProblem`, `WatchCommand`, `WatchDelay`, `WatchMessageCoding`, `WatchRemote`, `WatchResult`, `WatchResultPresentation`; with `WatchMessageError` and `WatchStatus` from their signatures.
- **The app (`NopeApp`), 8:** `DNGPreviewRules`, `FeedbackMessage`, `ForegroundMove`, `LensPinchSwitcher`, `LiveActivityCoordinator`, `MeteringSpotPlace`, `WatchCommandServer`; `CameraModel.comparison`, `deviceStatus`, `forgetNightModeFromAstroAtLaunch`, `location`, `makesShareName`, `screenPixelSize`, `selectedLens`, `serveShortcuts`; with `BatteryWarning`, `ComparisonModel`, `DeviceStatus`, `LiveViewModel` and `PhotoComparison` from their signatures.
- **Shared app code (`App/Shared`), 2:** `DarwinSettingsChangeSignal`, `SharedSettingsStore`.
- **The Lock Screen camera extension:** `CameraModel.handlesHardwareButtons`, `hardwareButtonsTurnedOff`, `keepsOneBurstFrameWaiting`, `saveSettings`, `shutterSoundIsOn`.

17 of these types are used by the app targets and not by NopeUI: the eleven watch types, `WatchCommandServer`, `LiveActivityCoordinator`, `DNGPreviewRules`, `ForegroundMove`, `DarwinSettingsChangeSignal`, `SharedSettingsStore`.

### `@_spi(NopeInternals)`

Tried on one declaration that NopeUI and the app both use: `FeedbackMessage`, marked `@_spi(NopeInternals) public`.

- The `NopeApp` scheme failed first in `NopeUI/AboutScreen.swift` ("cannot find type 'FeedbackMessage' in scope"), then, once that file imported `@_spi(NopeInternals) import NopeCore`, in the app's `DebugTools/SimulatedMailOpen.swift`. With the same import there, the scheme built in Debug and in Release. No build setting was needed.
- A package outside this one: `import NopeCore` → "cannot find 'FeedbackMessage' in scope"; `@_spi(NopeInternals) import NopeCore` → builds.
- So it works across the package's modules, the app and an outside project. The cost is one changed import line in each file that uses the not-promised tier. The assumption of 5.1 holds; the group does not need to stop.

### Limits

- Debug configuration for the app targets, so their lists include code used only by UI tests (`DebugTools`, the simulated launches). A Release build may need fewer; not measured.
- Twice the compiler gave up with "unable to type-check this expression in reasonable time" (`App/NopeApp/NopeApp.swift:436`, `NopeUI/CameraReadyView.swift:455`) and named nothing. The members it hid were found by reading those files: `CameraModel.comparison`, `forgetNightModeFromAstroAtLaunch`, `location`, `screenPixelSize`, `serveShortcuts`, `lensChangeBlocker`.
- `NopeThemeState` and `NopeMarkColors` are used in default arguments of internal NopeUI functions (`DesignTokens.swift:616`). `swift build` accepted them as `package`; under `xcodebuild` NopeUI reported "cannot find 'NopeThemeState' in scope". Not explained; they are counted under step 3 and are in NopeUI's list anyway.
- Members are counted only for `CameraModel` and `PhotoSaver`. For every other type the whole type was made public, so the line counts are an upper bound.
- NopeCapture, NopeDevelop and NopeSigning see `package` declarations, so what they use inside was not counted; only their public signatures were checked (none needed anything).
- The tests were not built. They use `@testable import`, which `package` and `@_spi` don't affect.

## 4. S4: the example app as an Xcode project

The project: one iOS app target in a hand-written Xcode project (object version 77, one synchronized source folder) outside the repository. Bundle identifier `org.example.camera`, display name "Example Camera", App Group `group.org.example.camera` in its entitlements and in the Info.plist key `NopeAppGroupIdentifier`, camera and photo-library usage texts of its own, no icon. One Swift file, 34 lines: the same pipeline as the consumer under `CameraScreen`, with a black viewfinder. Release configuration, generic iOS device, not signed (so the entitlements were not applied).

| Package from | Resolution | Build | App bundle |
| --- | --- | --- | --- |
| Local path (a copy of `d0917de3`) | Resolved | **Succeeded**, 56 s | 50 MB |
| `XCRemoteSwiftPackageReference`, exact version 1.1.0 | NopeKit at 1.1.0; the three Apple packages at their pins | **Succeeded**, 63 s | 50 MB |

This settles the assumption of 1.1: an Xcode app target that embeds the package builds, from a path and from a tag. The two bundles gave the same brand results (the sources differ only in `manual.json`).

**The brand check** (`strings -a`, and a byte search in UTF-8 and UTF-16 for "photivra", "nope camera", "com.photivra" and "hello@photivra"):

- **The executable:** 198 strings contain "photivra". 77 of them are translator comments. The distinct addresses and identifiers: `https://github.com/Photivra/nope-camera`, `…/commit/`, `…/issues`, `github.com/Photivra/nope-camera/issues`, `https://nope.photivra.com/privacy/`, `nope.photivra.com/help`, `hello@photivra.com` (three strings), `com.photivra.nope`, `com.photivra.nope.capture`, `com.photivra.nope.live-analysis`. The rest are interface sentences with the full name.
- **`NopeKit_NopeUI.bundle`:** `en.lproj/Localizable.strings`, `en.lproj/Honesty.strings`, `en.lproj/Honesty.stringsdict`, `en.lproj/manual.json`, `NOTICE.txt`, `THIRD-PARTY-NOTICES.txt`, `C2PA-LIBRARY-LICENSES.txt`.
- **`Frameworks/C2PAC.framework/Info.plist`:** `CFBundleIdentifier` = `com.photivra.nope.C2PAC`.
- **The app's own `Info.plist`:** only the example's values.

For the example app's check in CI (5.7, decision 185), two things follow. The check has to say which files may name the original, because the licence and notice files name the copyright holder and are expected to stay; that rule is a design item. `C2PAC`'s bundle identifier comes from `scripts/build-c2pa-lib.sh`, not from Swift, so it is one more item for group BR's list.

## 5. Run

- About 35 minutes from the first fetch to the note, most of it in the 94 S2 builds.
- Everything ran in a separate worktree on a throwaway branch and in scratch folders outside the repository; all were removed after the run. No simulator, no device.
