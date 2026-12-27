# Developer base, wave 1: measurements repeated on int-1.2.0, and group BR (#202, #206)

Plan: [1.2.0-developer-base.md](../1.2.0-developer-base.md), sections 1.1 to 1.4 and 4 (S2, S4), decisions 175 to 208. Earlier run: [DB-wave0.md](DB-wave0.md).

Measured on `int-1.2.0` at `d85dc05a` ("1.2.0 testing fixes", #330), in a detached worktree; no shared branch was changed and nothing was pushed. Wave 0 measured `d0917de3`. Between the two commits `Sources/` differs in 14 files: one new NopeCapture file (`OlderSystemFallbacks.swift`), `SystemCaptureHardware.swift`, `NopeCore/LocationTagging.swift` (internal code only), nine NopeUI files, the two catalogs (three translator comments) and `manual.json`. **No public or `package` line of NopeCore changed**: the same 318 top-level public declarations by name and the same 2,489 public declaration lines.

Tools: Xcode 27.3 (27C47), Swift 6.4.4 (swiftlang-6.4.4.3.6). Every build ran with `nice -n 15`, for a generic iOS device (or `--triple arm64-apple-ios26.0` with the iOS SDK for `swift build`), with `CODE_SIGNING_ALLOWED=NO`. Nothing was signed, installed or run; no simulator, no device. Consumer packages, the probe and the example Xcode project were in a scratch folder outside the repository, and local-path builds used a `git archive` copy of `d85dc05a`, so the worktree got no `.swiftpm` folder. Anything not measured is labelled **Assumption**. Every number is given as wave 0 → wave 1.

## Results in short

| Spike | Result |
| --- | --- |
| 1.1 | **Unchanged.** Resolves, downloads `C2PAC` from `c2pa-lib-v0.92.0-3` and builds, from a local path (26 s → 26 s) and from tag `v1.1.0` (27 s → 27 s). Same resources in `NopeKit_NopeUI.bundle`. The tag's bare clone grew 111 MB → 113 MB; the checkout is 78 MB → 78 MB. |
| 1.2 | **Unchanged for NopeCore, NopeDevelop, NopeSigning; small growth elsewhere.** NopeCapture 31 → 32 files, 5,726 → 5,775 lines, internal top-level types 36 → 37. NopeUI 48,607 → 48,665 lines. Public declaration lines and public types the same in every module. Still no `package` and no `@_spi`; `@testable import` 214 → 217. |
| 1.3 | **Unchanged.** All 20 items give the same compiler answers; the seven "compiles" items still compile. |
| 1.4 | **Unchanged in substance.** Every brand value is still there; one line moved (`HonestyScreen.swift:91` → `:103`). Catalogs 432 / 88 and 922 / 9 unchanged; `manual.json` still 31 lines. |
| S2 | **Same end result:** 300 of 318 top-level declarations stay public, and the same 18 are left as `package`. All 54 + 49 items of NopeUI's list and all of the app targets' types are found again. This run's per-step numbers differ (step 1: 188 → 163; NopeUI's list: 54 + 49 → 76 + 67) because of the script, not the code (section 2): its rule also demotes `CameraModel`'s properties with a restricted setter, and its step 1 closure is 25 declarations smaller, which move to the later steps. |
| S4 | **Unchanged.** The example app builds from a local path (56 s → 70 s) and from tag 1.1.0 (63 s → 59 s), 50 MB each. The brand check finds the same values: 198 → 198 executable strings, the same 7 files in `NopeKit_NopeUI.bundle`, and `com.photivra.nope.C2PAC` in `C2PAC.framework/Info.plist`. |

No number moved enough to change a decision (section 4).

## 1. Measurements 1.1 to 1.4, repeated

### 1.1 What an outside project can do

The consumer: a package outside the repository with one executable target that imports all five products and builds the same pipeline as wave 0 (`AVFoundationCaptureBackend`, `PhotoSaver` with `RAWDeveloper`, `ContentCredentialsSigner` with `SecureEnclaveKeyProvider`, `ImageIOReadBack`, `PhotoKitLibrary`, `ImageIOThumbnailer`, `ImageIOPreviewer`, `ShareStaging`) under `CameraScreen`; 27 → 25 lines of Swift (written again; the wave 0 file was not kept). Built with `xcodebuild -scheme Consumer`, each with its own empty derived data and package folders, so the times include resolution and downloads.

| What | From a local path at `d85dc05a` | From GitHub, `exact: "1.1.0"` |
| --- | --- | --- |
| Resolution | Resolved; the three Apple packages at their exact pins (swift-crypto 4.5.2, swift-asn1 1.7.4, swift-certificates 1.21.1) | Resolved to 1.1.0 at `7c277095`, the commit tag `v1.1.0` names |
| Binary target `C2PAC` | `c2pa-lib-v0.92.0-3` → `c2pa-lib-v0.92.0-3`, checksum accepted | The same |
| Resources | `NopeKit_NopeUI.bundle`: `en.lproj` (`Localizable` and `Honesty` `.strings` and `.stringsdict`, `manual.json`), the 9 manual pictures, `GPL-3.0.txt`, `NOTICE.txt`, `THIRD-PARTY-NOTICES.txt`, `C2PA-LIBRARY-LICENSES.txt`. Unchanged | The same |
| Build | **Succeeded**, 26 s → 26 s; an arm64 Mach-O executable | **Succeeded**, 27 s → 27 s |
| What a consumer downloads | — | Bare clone 111 MB → 113 MB (the repository's history grew); checkout 78 MB → 78 MB (the tag is the same) |

### 1.2 The public surface

The rules, the same as wave 0's, checked by measuring `d0917de3` again with the same script (it gives wave 0's numbers exactly):

- **Public declaration lines:** lines that begin, after indentation and any attributes such as `@Entry` or `@MainActor`, with `public` or `open` followed by a space (so `public(set)`-only lines are not counted).
- **Public types:** such lines that declare a `struct`, `class`, `enum`, `actor` or `protocol` (with `final`, `indirect` or `nonisolated` allowed in between); protocols in brackets.
- **Internal top-level types:** lines at column 0 that declare a `struct`, `class`, `enum`, `actor` or `protocol` without `public` (attributes, `final`, `private`, `fileprivate` and `internal` allowed).

| Module | Swift files | Lines | Public declaration lines | Public types (protocols) | Internal top-level types |
| --- | --- | --- | --- | --- | --- |
| NopeCore | 147 → 147 | 34,771 → 34,804 | 2,489 → 2,489 | 422 (26) → 422 (26) | 31 → 31 |
| NopeCapture | 31 → 32 | 5,726 → 5,775 | 54 → 54 | 8 (1) → 8 (1) | 36 → 37 |
| NopeDevelop | 12 → 12 | 2,368 → 2,368 | 37 → 37 | 7 → 7 | 9 → 9 |
| NopeSigning | 13 → 13 | 1,190 → 1,190 | 20 → 20 | 7 (2) → 7 (2) | 8 → 8 |
| NopeUI | 105 → 105 | 48,607 → 48,665 | 78 → 78 | 19 → 19 | 533 → 533 |

- NopeUI's public environment values: 26 → 26.
- `package` access in `Sources/`: 0 → 0. `@_spi`: 0 → 0. `@testable import` in `Tests/` and `App/`: 214 → 217 (NopeCore 114 → 115, NopeCapture 16 → 17, NopeUI 62 → 63, NopeDevelop 11, NopeSigning 11).
- NopeCapture's new internal type is in `OlderSystemFallbacks.swift`.

### 1.3 The 20-item compile probe

Written again from the table of wave 0 and compiled against the local copy of `d85dc05a` (one file per side: 20 lines that must fail, one file that must compile). Every answer is the same as at `d0917de3`:

| # | Wanted | Compiler's answer |
| --- | --- | --- |
| 1 | `ClaimGenerator(name:version:)` | Extra argument `name` |
| 2 | Assign `ClaimGenerator.appName` | A `let` constant |
| 3 | `SelfIssuedCertificate.commonName` | Not in scope (the type is internal) |
| 4 | Assign `MetadataPlan.appName` | A `let` constant |
| 5 | Assign `FeedbackMessage.address` | A `let` constant |
| 6 | Assign `BuildInfo.repositoryAddress` | A `let` constant |
| 7 to 9 | `QuickControls`, `StatePills`, `CameraWarnings` builders | Not in scope |
| 10, 11 | `NopeColor`, `NopeFont` | Not in scope |
| 12 | `ManualReader(bundle:)` | Extra argument `bundle` |
| 13 to 17 | `HonestyScreen`, `AboutScreen`, `FirstRunView`, `PhotoViewerScreen`, `LightMeterSheet` | Not in scope |
| 18 | `NopeSettings(store:)` | Wrong label: expected `defaults:` |
| 19 | NopeUI's string tables (`SettingsText.bundle`) | Not in scope |
| 20 | `TIFFReader` | Not in scope |
| — | A `PhotoLibrary` of one's own; `NopeTheme.custom(background:foreground:)`; `MetadataAllowlist`, `MetadataPlan(settings:appVersion:)`, `DNGPreviewWriter()`, `SimulatedCaptureBackend`, `SharedSettingsStore`; `ManualReader(…, file:)` | **Compile** |

### 1.4 This app's name and addresses in the libraries

Every value of the table of 1.4 is still in the libraries, at the same lines as in wave 0 except one:

- Moved: the "contains no networking code" Honesty sentence, `HonestyScreen.swift:91` → `:103` (the Lenses statement above it was rewritten for #273; its wording is unchanged).
- Unchanged: `ClaimGenerator.swift:10`, `SelfIssuedCertificate.swift:22`, `ContentCredentialsManifest.swift:161, 164, 166`, `MetadataPlan.swift:19`, `BuildInfo.swift:31`, `FeedbackMessage.swift:27` (the feedback email address), `AboutScreen.swift:101, 107, 113, 120` (source, privacy, issues twice), `:167, 195, 214, 243, 373, 375, 407` (the name and sentences), `:305` (the feedback sentence), `ManualText.swift:170`, `FirstRunView.swift:32` and `ComparisonScreen.swift:888` (the "nope." wordmark), `CameraCommands.swift:64`, `PhotoKitLibrary.swift:28`, `SystemCaptureHardware.swift:97, 121, 128`, `SystemLiveView.swift:78`, `SimulatedCaptureBackend.swift:25` ("nope. simulated photo").
- Lines in Swift sources that contain "Photivra" (code and comments): 210 → 210. Quoted strings that contain "Photivra": 212 → 212, the same set.
- Catalogs, same rule as wave 0 (a key counts when the key or any of its localizations contains the text): `Honesty.xcstrings` 432 → 432 keys, 88 → 88 with the full name; `Localizable.xcstrings` 922 → 922 keys, 9 → 9. Changed in them: three translator comments, none naming the app.
- `manual.json`: 88 → 89 lines; lines naming the app or its site 31 → 31.
- `C2PAC.framework`'s `CFBundleIdentifier`: `com.photivra.nope.C2PAC`, unchanged (same release asset).

## 2. S2: what the app really uses

### Method

As in wave 0, with the rebuild loop automated by a script (kept in the scratch folder only):

1. **Render.** From the pristine NopeCore sources, change `public` to `package` on every top-level declaration that is not in the draft stable list or already restored, and on the public members of every extension of such a declaration (`public extension` → `package extension`). `CameraModel` and `PhotoSaver` stay public; their public members not in the list or restored become `package`. Members of a demoted type keep `public`, which makes them `package` in effect. Then touch every NopeCore file, so each build reports fresh diagnostics.
2. **Build** (the step's command).
3. **Restore** what the errors name: (a) the declaration at the location of each error or note inside NopeCore (`type declared here` notes, in other files or printed inline in the same file); (b) a demoted top-level name quoted in an error or note (default-argument errors, `cannot find 'X' in scope`); (c) a note in NopeCore's generated interface (`NopeCore.BuildInfo:1:16: note: type declared here`), which is how errors in the other modules name a NopeCore type; (d) a `CameraModel` or `PhotoSaver` member at such a location. A top-level declaration is restored whole (with its extensions); `CameraModel` and `PhotoSaver` by member name.
4. Repeat until the build succeeds; stop if a failed build names nothing.

The seed, unchanged from wave 0: the 39 top-level declarations (`CameraState`, `CameraIntent`, `DeviceCapabilities`, `NopeSettings`, `SettingsPresets`, `NopeTheme`, `SimulatedCaptureBackend`, `SessionPhoto`, `SavedPhoto`, `MetadataSettings`, `ManualControlsModel`, `LockedMetadataItem`, `ShortcutInbox`, and the 26 public protocols), the 14 `CameraModel` members (`init`, `state`, `send`, `observeEvents`, `previewSource`, `manual`, `currentShootingMode`, `isBracketOn`, `isCleanView`, `sessionPhotos`, `setManualControls`, `rememberedDrive`, `restoreDrive`, `shutter`) and `PhotoSaver.init`.

The four steps, as in wave 0; rounds are builds, wave 0 → wave 1:

1. NopeCore alone, `swift build --target NopeCore` for the iOS triple. 46 → 36 rounds.
2. NopeCapture, NopeDevelop, NopeSigning and NopeUI in the package, `swift build --target` each. 9 → 16 rounds.
3. The app project, scheme `NopeApp`, Debug (the app, the watch app, the Lock Screen camera extension, the controls). 12 → 19 rounds.
4. NopeUI's sources in a package outside this one, against a NopeCore-only package demoted to the result of step 1, built with `xcodebuild`. 27 → 16 rounds.

Twice, as in wave 0, the compiler gave up with "unable to type-check this expression in reasonable time" and named nothing: `App/NopeApp/NopeApp.swift:431` (wave 0: `:436`) and `NopeUI/CameraReadyView.swift:1441` (wave 0: `:455`). The members they hid were found by reading those files and added by hand: `CameraModel.comparison`, `forgetNightModeFromAstroAtLaunch`, `location`, `screenPixelSize`, `serveShortcuts`, `isViewerOpen`, `sessionStatus` (the app), and `exposureDimmings` (NopeUI).

### Two differences of method, and what they do

The wave 0 script was not kept, so this one was written again from the method above. NopeCore's public declarations are identical at the two commits, so **every difference between the per-step numbers below comes from the scripts, not from the code**:

- **Members with a restricted setter.** `CameraModel` has 26 public properties declared `public private(set)` or `public internal(set)` (`captureStatus`, `pendingPhoto`, `sessionStatus`, `selectedLensID`, `display` and others). This run demotes them like any other member. Wave 0's lists name none of them, although NopeUI reads `captureStatus`, `pendingPhoto` and `selectedLensID` in 5 files. **Assumption:** wave 0's script did not match that form and left them public. A second step 1 run that leaves them public gives 168 in place of 163; the 5 more are `BracketProgress`, `CaptureStatus`, `PendingPhoto`, `SaveFailureCount`, `SessionStatus`.
- **Step 1's closure is 25 declarations smaller here** (163 against 188). The 25 all turn up in this run's later steps: 8 in step 2 (`BurstStart`, `BurstEnd`, `BurstResult`, `KeepScreenOnConditions`, `KeepScreenOnDecision`, `KeepScreenOnRule`, `LockScreenCopyStatus`, `SeriesScreenKeeper`, all from NopeUI's public environment values), 14 more in step 4 (the 5 above with `BurstProgress`, `Countdown`, `CountdownEnd`, `DriveModeVisibility`, `DriveModel`, `Manual`, `ManualTopicID`, `SaveQueue`, `StorageWarning`), and 3 in step 3 only (`LockScreenCopyOutcome`, `LockScreenSettingsCopy`, `SharedSettingsSync`). Why wave 0's script put the other 20 in step 1 is not known. **Assumption:** a public member left in an extension of a demoted type is a warning, and with warnings as errors it would have restored that type in step 1.

With these two differences the end result is the same: the union of all four steps is 300 of 318, and the 18 declarations left as `package` are exactly wave 0's 18.

### Counts

| Step | Top-level declarations made public | Public declaration lines in them |
| --- | --- | --- |
| Draft stable list (seed) | 39 → 39, plus 14 `CameraModel` members and `PhotoSaver.init` | 313 → 313, plus 24 → 15 (this run counts one line per member line) |
| Needed by the draft list's own signatures (step 1) | 188 → **163** | 1,388 → 1,167 |
| Needed by the public surface of the other four modules (step 2) | 12 → **20**, all from NopeUI's public environment values and screens | 89 → 161 |
| Needed by the app targets (step 3) | 27 → **32** (including `NopeThemeState` and `NopeMarkColors`, again reported only under `xcodebuild`), plus 13 → 16 `CameraModel` members | 198 → 198, plus 15 → 16 |
| **Used by NopeUI beyond the draft list and its closure (step 4)** | 54 → **76**, plus 49 → **67** `CameraModel` members | 436 → 645, plus 58 → 68 |
| All of them | **300 → 300 of 318** top-level public declarations; `CameraModel` 90 → 92 of its 118 public lines (90 of 116 member names) | **2,348 → 2,351 of 2,489** |

Left as `package` at the end, 18 → 18, the same names: `BurstPreviewSize`, `CaptureDimming`, `CopyImageAccount`, `CopyImageData`, `HEIFLayout`, `HardwareButtonPhase`, `LevelTracker`, `LiveUpdateRate`, `MetadataVerifier`, `MetadataViolation`, `PhotoSizeEstimate`, `PreviewRateRule`, `RateLimiter`, `SaveBufferPolicy`, `SeriesGuard`, `SeriesStop`, `SimulatedPreviewSource`, `WatchRetrySchedule`. Also left: 26 `CameraModel` members and 6 of `PhotoSaver`'s 7 public member lines.

### The list for decision 196: what NopeUI uses beyond the draft stable list

**All 54 top-level declarations and all 49 `CameraModel` members of wave 0's list are on this run's list.** Nothing on it comes from a code change. What this run adds:

- **22 top-level declarations**, the 22 of the 25 above that NopeUI needs: `BracketProgress`, `BurstEnd`, `BurstProgress`, `BurstResult`, `BurstStart`, `CaptureStatus`, `Countdown`, `CountdownEnd`, `DriveModeVisibility`, `DriveModel`, `KeepScreenOnConditions`, `KeepScreenOnDecision`, `KeepScreenOnRule`, `LockScreenCopyStatus`, `Manual`, `ManualTopicID`, `PendingPhoto`, `SaveFailureCount`, `SaveQueue`, `SeriesScreenKeeper`, `SessionStatus`, `StorageWarning`. In wave 0 these were already public after step 1, so they were counted in the 227, not in the 54.
- **18 `CameraModel` members**, all properties with a restricted setter: `actionCount`, `activityCount`, `bracketProgress`, `bracketStartDelay`, `captureStatus`, `clock`, `display`, `exposureDimmings`, `failedBracket`, `heatLevel`, `isFirstStart`, `isMagnifying`, `isViewerOpen`, `lastPressPhotos`, `pendingPhoto`, `saveFailures`, `selectedLensID`, `sessionStatus`.

What decision 196 (a) puts in the stable tier is the seed, step 1's closure and NopeUI's list together: 227 + 54 = 281 in wave 0, 39 + 163 + 76 = 278 here (the other 3 of the 25 are needed only by the app targets in this run). Of NopeUI's 76, 20 are already needed by its own public surface (step 2). By a name search, which may over-count common member names, 82 of NopeUI's 105 files use something on this run's list (wave 0: 67 with its shorter list).

### What the app targets use beyond that

Step 3 (Debug), wave 0's lists found again:

- **The watch app:** the same 11 types (`PhoneUpdate`, `WatchBurstSummary`, `WatchCameraProblem`, `WatchCommand`, `WatchDelay`, `WatchMessageCoding`, `WatchRemote`, `WatchResult`, `WatchResultPresentation`, `WatchMessageError`, `WatchStatus`).
- **The app:** the same types (`DNGPreviewRules`, `FeedbackMessage`, `ForegroundMove`, `LensPinchSwitcher`, `LiveActivityCoordinator`, `MeteringSpotPlace`, `WatchCommandServer`; `BatteryWarning`, `ComparisonModel`, `DeviceStatus`, `PhotoComparison` from signatures) and the same 8 `CameraModel` members (`comparison`, `deviceStatus`, `forgetNightModeFromAstroAtLaunch`, `location`, `makesShareName`, `screenPixelSize`, `selectedLens`, `serveShortcuts`), plus `captureStatus`, `isViewerOpen` and `sessionStatus` (restricted setters) with `CaptureStatus`, `SessionStatus` and `StorageWarning`. `LiveViewModel`, listed by wave 0 for the app, was restored in this run's step 4 and is on NopeUI's list in both runs.
- **Shared app code:** `DarwinSettingsChangeSignal`, `SharedSettingsStore`, and in this run `SharedSettingsSync`, `LockScreenCopyOutcome`, `LockScreenSettingsCopy`.
- **The Lock Screen camera extension:** the same 5 members (`handlesHardwareButtons`, `hardwareButtonsTurnedOff`, `keepsOneBurstFrameWaiting`, `saveSettings`, `shutterSoundIsOn`).

Used by the app targets and not by NopeUI: 17 → 20 types; the 3 more are `SharedSettingsSync`, `LockScreenCopyOutcome` and `LockScreenSettingsCopy`, from the step 1 difference above.

### Limits

- The same as wave 0: Debug configuration for the app targets; members counted only for `CameraModel` and `PhotoSaver` (whole types otherwise, so line counts are an upper bound); NopeCapture, NopeDevelop and NopeSigning see `package` declarations, so only their public signatures were checked; tests not built.
- `NopeThemeState` and `NopeMarkColors` were again reported only under `xcodebuild` (step 3), not by `swift build` (step 2). Not explained.
- **Not repeated:** the `@_spi(NopeInternals)` trial on `FeedbackMessage`. Nothing in the code it used changed. **Assumption:** it still works the same way.

## 3. S4: the example app as an Xcode project

Written again as in wave 0: one iOS app target in a hand-written Xcode project (object version 77, one synchronized source folder) outside the repository. Bundle identifier `org.example.camera`, display name "Example Camera", App Group `group.org.example.camera` in its entitlements and in the Info.plist key `NopeAppGroupIdentifier`, camera and photo-library usage texts of its own, no icon. One Swift file, 34 → 29 lines: the same pipeline under `CameraScreen`, with a black viewfinder. Release, generic iOS device, not signed (so the entitlements were not applied). Each build had its own empty derived data and package folders.

| Package from | Resolution | Build | App bundle |
| --- | --- | --- | --- |
| Local path (a copy of `d85dc05a`) | Resolved | **Succeeded**, 56 s → 70 s | 50 MB → 50 MB |
| `XCRemoteSwiftPackageReference`, exact version 1.1.0 | NopeKit at 1.1.0; the three Apple packages at their pins | **Succeeded**, 63 s → 59 s | 50 MB → 50 MB |

The times include resolution and a second build was running on the Mac at the same time, so they compare only roughly.

**The brand check** (`strings -a`, and a byte search in UTF-8, UTF-16LE and UTF-16BE for "photivra" over every file of the app bundle):

- **The executable:** 198 → 198 strings contain "photivra", in both bundles. Between the local copy and tag 1.1.0 they differ in one translator comment only. The distinct addresses and identifiers are the same as in wave 0: `https://github.com/Photivra/nope-camera`, `…/commit/`, `…/issues`, `github.com/Photivra/nope-camera/issues`, `https://nope.photivra.com/privacy/`, `nope.photivra.com/help`, the feedback email address (three strings), `com.photivra.nope`, `com.photivra.nope.capture`, `com.photivra.nope.live-analysis`. Wave 0 counted 77 of the 198 as translator comments; that rule was not kept, so the split is not repeated here.
- **`NopeKit_NopeUI.bundle`:** the same 7 files: `en.lproj/Localizable.strings`, `en.lproj/Honesty.strings`, `en.lproj/Honesty.stringsdict`, `en.lproj/manual.json`, `NOTICE.txt`, `THIRD-PARTY-NOTICES.txt`, `C2PA-LIBRARY-LICENSES.txt`.
- **`Frameworks/C2PAC.framework/Info.plist`:** `CFBundleIdentifier` = `com.photivra.nope.C2PAC`.
- **The app's own `Info.plist`:** only the example's values (`org.example.camera`).

## 4. Effect on decisions

Only decisions whose basis is a measured number are listed. None changes.

| Decision | Measured basis | Wave 0 → wave 1 | Effect |
| --- | --- | --- | --- |
| 175 (a), a listed stable tier | NopeCore's public declarations (2,445 in the plan) | 2,489 → 2,489 | None |
| 176 (a), one repository, one version | The package resolves and builds from a tag with no change | Still resolves and builds from `v1.1.0`, 27 s → 27 s | None |
| 177 (a), `@_spi(NopeInternals)` | S2's cost of the not-promised tier | 300 of 318 → 300 of 318 stay public; same 18 left; `@_spi` trial not repeated | None |
| 181 (a), NopeUI offered with a small stable tier | NopeUI's size and public surface | 48,607 → 48,665 lines; 19 → 19 public types | None |
| 182 (a), names as values, no override table | Call sites of `bundle: .module` (1,175 in the plan, by an earlier rule) | 1,133 → 1,133 by this note's rule (`bundle: .module` exactly), unchanged between the two commits | None |
| 183 (a), `NopeViewfinder` | The consumer and the example app could only show a black viewfinder | Still true | None |
| 185 (a), example app built with a brand check | S4 builds; the check finds the brand | Builds from path and tag; same findings | None |
| 196 (a), NopeUI uses only the stable tier | S2's list for NopeUI (54 + 49; about 281 of 318 in the tier) | All of wave 0's 54 + 49 found again; this run's split gives 76 + 67, and 278 in the tier; the extra items are the same declarations counted in another step, or restricted-setter properties wave 0's script did not demote | None. The tier's size under (a) is about the same; the 18 restricted-setter `CameraModel` properties NopeUI reads belong on the list the maintainer gets |

The other decisions (178 to 180, 184, 186 to 195, 197 to 208) do not rest on a number measured here; 192 and 195 rest on contrast ratios, which these measurements do not cover.

## 5. Run

- About 35 minutes from the worktree to the note. 87 builds for S2 (36 + 16 + 19 + 16), plus a second step 1 run of 36 builds to check the restricted-setter difference; 6 more builds were discarded while the script was being fixed (a stalled download, diagnostics it did not yet read, a wrong scheme name). Most S2 builds took 3 to 25 s, because each round rebuilt only NopeCore and what depends on it.
- Everything ran in a detached worktree and in scratch folders outside the repository; all were removed after the run except this note. No simulator, no device, no network beyond SwiftPM resolution and the `C2PAC` download.

## 6. Group BR: the brand in one place (#206, part 2)

Plan: [1.2.0-developer-base.md](../1.2.0-developer-base.md), sections 3.2, 5.2 and 6.3, decisions 178 and 179. Branch `db-BR`, from `int-1.2.0` at `d85dc05a`.

### What changed

- **`NopeBrand`** (`Sources/NopeCore/NopeBrand.swift`): the full and short names, the signer, certificate and software names, the addresses (source, issues, privacy policy, help site), the feedback address, the log subsystem and About's optional notices. There is no default value. The three names written into files default to forms of the full name (`<full name>`, `<full name> anonymous signer`), so a brand can be made from three values; `label(_:)` forms queue and log labels under the subsystem.
- **NopeSigning names no app.** `ClaimGenerator(name:version:)` replaces `ClaimGenerator(version:)` and its `appName`; `ContentCredentialsSigner(keyProvider:generator:certificateName:)`; `SelfIssuedCertificate.pem(for:commonName:)` replaces the fixed `commonName`; the three recorded sentences take the generator's name (`ContentCredentialsManifest.description(of:by:)`), with their wording unchanged in NopeSigning.
- **NopeCapture's subsystem lines** come from the brand: `AVFoundationCaptureBackend(brand:)`, `SystemCaptureHardware(brand:)` (its logger, its signposter, now an instance value passed to each capture's delegate, and the `<subsystem>.capture` queue), `SystemLiveView`'s `<subsystem>.live-analysis` queue, and `PhotoKitLibrary(brand:)`. Photivra's subsystem stays `com.photivra.nope` (decision 179), so the labels are what they were.
- **The `Software` tag's name** is `MetadataPlan.softwareName`, passed from `PhotoSaver(…, softwareName:)`. `MetadataPlan.appName` is gone. A plan that names no app (the default `MetadataPlan()`, used by capture requests before a saver gives its plan) writes no app name: the library has no name of its own to write. Reading the tag back takes the name too: `PhotoDetails` keeps the plan's name (`appName`), and `holds`, `state`, `value(of:in:)`, `entries(of:)`, `mirroredItem`, `MetadataPlan.systemVersion(fromSoftware:appName:)`, `MetadataComparison(phone:nope:appName:)`, `ShareWithoutDetails.held`, `holdsAnOptionalDetail` and `ShareWithoutDetails.Copy` carry it. Whatever the name, a non-blank `Software` value is held by one of the two items, so the fail-closed check of a shared copy (`holdsAnOptionalDetail`) gives the same answer as before.
- **`App/Brand/`**: `Brand.swift` (`NopeBrand.app`, Photivra Nope Camera's values), `Brand.xcconfig` (the bundle identifier and the App Group, moved from `Config/Base.xcconfig`, which includes it) and `README.md`. The folder is a synchronized folder of the app and the Lock Screen camera targets, with the `.xcconfig` and the README left out of both.
- **`scripts/check-brand.sh`** with `scripts/test-check-brand.sh`: the source mode fails on "Photivra", "Nope Camera" or the short name "nope." in `Sources/` (notice and licence files allowed, DocC catalogs skipped); `--products <dir>` fails on "photivra" or "nope camera" in UTF-8 or UTF-16 in built products. Not yet in `repo-checks`: `Sources/` still holds the name in NopeUI's strings, the manual and the files handed over below (443 lines today); it is wired in when BS is done, as section 7 plans.

### What did not change for Photivra Nope Camera

- **Build settings:** `xcodebuild -showBuildSettings -alltargets` for Debug and Release before and after the `.xcconfig` move: identical (the only difference was the order of two lines of package resolution output). No signing setting was touched.
- **Files and signatures, byte for byte:** `TestBrand` in each test target writes out the 1.1.0 values ("Photivra Nope Camera", "Photivra Nope Camera anonymous signer"), and every existing metadata, details, share and signing test runs through them unchanged. Among them: `ManifestTests.jsonIsExactlyTheManifest` compares the whole manifest JSON with the 1.1.0 text; `KeyAndManifestTests.descriptionsClaimNoMoreThanIsTrue` the three sentences; `ContentCredentialsSignerTests.manifestSaysOnlyWhatNopeDid` the generator name and the certificate's common name as the C2PA reader reports them; `MetadataPlanTests` the `Software` values and allowlist rules ("Photivra Nope Camera 0.2.0", "… (27.2.1)").
- **A second brand:** `ContentCredentialsSignerTests.anotherBrandSignsUnderItsOwnNames` signs every file kind as "Example Camera" and finds no "Photivra" or "Nope Camera" in the signed bytes; `MetadataPlanBrandTests` covers the second brand and the nameless plan through the plan, the allowlist, details, the compare view and the share summary.

### Files added to BR's list (plan 6.3)

Agreed during the build, because the brand has to be created and passed where these files create or read the values:

- `App/NopeCamera.xcodeproj/project.pbxproj` (the `App/Brand` folder in two targets).
- `App/NopeApp/NopeApp.swift`, `App/NopeCaptureExtension/NopeCaptureExtension.swift`, `App/NopeApp/DebugTools/SimulatedCameraLaunch.swift`, `App/NopeApp/DebugTools/SimulatedSaving.swift`.
- `Sources/NopeCore/PhotoDetails.swift`, `PhotoDetailsValues.swift`, `MetadataComparison.swift`, `Comparison.swift`, `ShareWithoutDetails.swift`, `ShareCopy.swift` (the software name, read back).
- `Sources/NopeCore/PhotoSaver.swift`: only the `softwareName` init parameter, its stored property, the call at `plan(for:)`, and the name passed to the share copy's check and record. **For SG:** that file's three signpost intervals are SG's; these lines are already in.
- `Tools/NopeSigningLinkCheck/main.swift` (the new signer initializer; it signs as "Link check").
- `docs/RELEASING.md`, the line on where the development bundle identifier is.
- `llms.txt`, one line listing this note, which `scripts/check-repo.sh` requires.
- The tests that build these values: `TestBrand.swift` in the five test targets, `MetadataPlanBrandTests.swift`, and the call sites in 37 existing test files.

`Sources/NopeCore/CameraModel.swift` and `CaptureRequest.swift` were not needed: the saver's plan carries the name, and the default plan names no app.

### Handed over

- **To BS:** `BuildInfo.repositoryAddress` and `FeedbackMessage.address` stay until About reads the brand's `addresses.source` and `feedbackAddress`; BS changes `AboutScreen.swift` and removes both. Also for BS: the comments that name the app in `TemporaryFiles.swift`, `MetadataSettings.swift`, `PhotoThumbnail.swift` and `SharedSettings.swift`, and `SimulatedCaptureBackend.swift`'s "nope. simulated photo".
- **To C2 (#315):** `C2PAC.framework`'s bundle identifier, `com.photivra.nope.C2PAC`, set by `scripts/build-c2pa-lib.sh`, changes with the C2PA library rebuild of 1.2.0.
- **Not moved into `App/Brand/` yet:** the Home Screen name (`INFOPLIST_KEY_CFBundleDisplayName`, eight lines of the Xcode project) and the controls' kind identifiers (`App/Shared/SharedSettings.swift`, XS's file in wave 2). The README says where they are.
- **For DG:** the DocC articles of NopeCore and NopeUI still describe Photivra Nope Camera; `check-brand.sh` skips `.docc` folders.

### Tests run

- While building: `xcodebuild test -scheme NopeKit-Package -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' -enableCodeCoverage YES` (all package tests), `scripts/check-coverage.sh`, `scripts/test-check-brand.sh`, and `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -destination 'generic/platform=iOS'` in Debug and Release.
- On the final commit of `db-BR`: `scripts/run-all-tests.sh --only unit-tests` passed (the coverage gate's tests, the tag dumper test, NopeKit: 1,967 + 622 + 222 + 74 + 61 tests, the coverage gate at 100% lines and branch arms for NopeCore 13,680 / 7,296, NopeCapture 1,293 / 607, NopeDevelop 1,091 / 664, NopeSigning 415 / 220, and the store page tool), and `scripts/check-repo.sh` passed. No UI test lane: BR changes no screen.
