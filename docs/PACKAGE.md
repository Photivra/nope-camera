# The package: what is public and what is promised

The Swift package at the root of this repository, NopeKit, is what Photivra Nope Camera is built
on, and what any other camera app can be built on (issues #202 and #206). This page says which
parts of it are promised to stay the same, how versions and breaking changes work, how the promise
is checked, and the value each setting has when an app sets nothing.

The guide to building an app on the package is [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md),
and writing its interface is in [BUILDING-AN-INTERFACE.md](BUILDING-AN-INTERFACE.md).
What the package stores, and how an app manages it, is in [STORED-DATA.md](STORED-DATA.md).
The generated API reference is in [api/](api/), one file per module.

## Products and platforms

Six library products, one per module: `NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning`,
`NopeViewfinder` and `NopeWatchLink` ([ARCHITECTURE.md](ARCHITECTURE.md) says what each holds).
The package supports iOS and iPadOS 26 and later, and watchOS 26 and later, as `Package.swift`
says. Photivra Nope Camera's interface (`App/NopeUI/`) is not part of the package: it is app code,
built on the package like any other app (decision 209).

## Three tiers

Every declaration of the package is in one of three tiers (decisions 175 and 177):

1. **Stable.** Promised under the version rules below. Each stable top-level declaration's doc
   comment says "Stability: stable since 1.2.", and its public members are stable with it unless a
   member is marked as the next tier. The stable tier is listed below and recorded, member by
   member, in `scripts/package-api-baseline.txt`.
2. **Public, not promised.** Declarations that must be `public` because another module of the
   package uses them, but that no app needs. They are marked `@_spi(NopeInternals)`, so a project
   reaches them only by writing `@_spi(NopeInternals) import NopeCore`, which says in the code
   that the promise does not apply. They may change or go in any release; the release notes say
   so. In `docs/api/` their entries read "public (SPI, not promised)".
3. **Internal.** Not visible outside their module.

**What the stable tier holds.** What an app needs (decision 196, as changed by decision 209):
everything Photivra Nope Camera's own targets use (the app, the Lock Screen camera, the controls,
the watch app and the `NopeUI` framework), the declarations their signatures need, and what an app
passes in (the brand, the configuration, the options, the capability protocols, the color tables).
In NopeCapture, NopeDevelop, NopeSigning, NopeViewfinder and NopeWatchLink the stable tier is
narrower (the maintainer's decision of 2026-12-21): each public type, its initializers, its
conformances and the members they require, and the members Photivra Nope Camera, the example app
(`Examples/ExampleCamera/`) or `Tools/PackageConsumer/` call, or that a stable declaration's
default value needs. Their other public members are in the next tier.

Photivra Nope Camera uses only this tier: `scripts/check-architecture.sh` fails on `@_spi(` or
`@testable import` in any of its non-test targets. The exceptions are its test bundles and
`App/NopeApp/DebugTools/`, which is compiled only in Debug builds and drives the simulated backend.

### The stable tier, by top-level declaration

The member-level list, with each declaration and each type's conformances, is
`scripts/package-api-baseline.txt`.

- **NopeCore** (331): `ApertureRange`, `AppearanceIdentifier`, `AppSetting`, `AppSettingScope`, `AssistantAccess`, `AssistantAction`, `AssistantActionKind`, `AssistantAskLevel`, `AssistantDecision`, `AssistantGateOutcome`, `AssistantNotice`, `AssistantRequestRecord`, `AssistantRequestResult`, `AssistantSession`, `AssistSettings`, `AstroEstimate`, `AstroExposure`, `AstroIntent`, `AstroModel`, `AutoControlIntent`, `BackgroundTimeRequesting`, `BatteryReading`, `BatteryWarning`, `BracketFrame`, `BracketFramePlan`, `BracketIntent`, `BracketModel`, `BracketOrder`, `BracketPlace`, `BracketProgress`, `BracketSettings`, `BracketShortcut`, `BracketType`, `BuildInfo`, `BurstEnd`, `BurstProgress`, `BurstResult`, `BurstSpeed`, `BurstStart`, `CameraIntent`, `CameraModel`, `CameraPermission`, `CameraPreviewSource`, `CameraSetup`, `CameraState`, `CameraStatsReading`, `CameraSwitch`, `CameraUnavailability`, `CaptureBackend`, `CapturedPhoto`, `CaptureError`, `CaptureEvent`, `CaptureFormat`, `CaptureOptions`, `CapturePreference`, `CaptureQuality`, `CaptureRequest`, `CaptureStatus`, `CFAColor`, `ClippingState`, `ColorLookupTable`, `ColorLookupTableError`, `ComparisonCaptureBackend`, `ComparisonIntent`, `ComparisonModel`, `CompressionQuality`, `ContentCredentialsSummary`, `ControlAvailability`, `ControlScale`, `CopyLook`, `CopyRendering`, `CopyrightNotice`, `Countdown`, `CountdownEnd`, `CubeFile`, `DarwinSettingsChangeSignal`, `DetailFreeCopying`, `DevelopedFileOptions`, `DevelopmentOptions`, `DeviceCapabilities`, `DeviceControls`, `DeviceStatus`, `DeviceStatusReading`, `DimAfter`, `DistortionCorrection`, `DNGLookBaseCurve`, `DNGLookOptions`, `DNGLookSettings`, `DNGLookWriting`, `DNGPreviewing`, `DNGPreviewOptions`, `DriveIntent`, `DriveMode`, `DriveModel`, `DriveModeVisibility`, `DriveOptions`, `ExportFileName`, `ExposureBand`, `ExposureMode`, `ExposureModeReading`, `ExposureReading`, `FactorySettings`, `FalseColorMap`, `FastShutter`, `FeedbackMessage`, `FlashMode`, `FocusAfterBracket`, `FocusBracketOrder`, `FocusBracketProgress`, `FocusBracketRange`, `FocusBracketResult`, `FocusBracketSettings`, `FocusFramePlace`, `FocusModeReading`, `FocusPeakingMap`, `FocusRangeChoice`, `FocusRangeEditing`, `FocusRangeEnd`, `FocusRangeReading`, `FocusTarget`, `ForegroundMove`, `FrameAnalysis`, `FramePoint`, `GravitySource`, `GravityVector`, `GridGeometry`, `GridStyle`, `GuideCardContext`, `GuideInvitation`, `GuideLine`, `GuidePoint`, `HeatLevel`, `HEIFBitDepth`, `Histogram`, `IdlePause`, `ImageIOKey`, `ImageProperties`, `InMemorySettingsStore`, `InterruptionReason`, `IntervalBlocker`, `IntervalEnd`, `IntervalEstimate`, `IntervalProgress`, `IntervalResult`, `IntervalSettings`, `IntervalShortcut`, `KeepScreenOnConditions`, `KeepScreenOnDecision`, `KeepScreenOnRule`, `KeptTopInset`, `LastPhotoOpens`, `Lens`, `LensChangeBlocker`, `LensPinch`, `LensPinchSwitcher`, `LevelModel`, `LevelState`, `LevelTapRule`, `LightCaptureBackend`, `LightIntent`, `LightMeter`, `LightMeterCalculator`, `LightModel`, `LiveActivityContent`, `LiveActivityCoordinator`, `LiveActivityDismissal`, `LiveActivityPresenting`, `LiveActivitySigningLine`, `LiveActivityStaleCountLine`, `LiveActivityStatusLine`, `LiveAnalysisNeeds`, `LiveViewBackend`, `LiveViewModel`, `LocationAccess`, `LocationProviding`, `LocationTagging`, `LockedMetadata`, `LockedMetadataItem`, `LockScreenCopyHandOff`, `LockScreenCopyOutcome`, `LockScreenCopyStatus`, `LockScreenSettingsCopy`, `LookInputError`, `LumaFrame`, `Manual`, `ManualCapabilities`, `ManualCaptureBackend`, `ManualControl`, `ManualControlIntent`, `ManualControlsModel`, `ManualSearch`, `ManualSettings`, `ManualTopicID`, `MetadataAllowlist`, `MetadataComparison`, `MetadataField`, `MetadataFileReader`, `MetadataInventory`, `MetadataItem`, `MetadataPlan`, `MetadataPolicy`, `MetadataReadBack`, `MetadataReading`, `MetadataSettings`, `MetadataTextOptions`, `MeteredArea`, `MeteringMode`, `MeteringSpotPlace`, `MeterReading`, `MeterSuggestion`, `NeutralFileName`, `NightStatus`, `NopeBrand`, `NopeClock`, `NopeConfiguration`, `NopeRGB`, `NopeSettings`, `NopeSettingsSnapshot`, `OneDimensionalColorLookupTable`, `OtherCameraResult`, `OutputColorSpace`, `OutputSize`, `OverlayOptions`, `PendingPhoto`, `PerCopyPhotoDeveloping`, `PhoneLink`, `PhoneProcessedPhoto`, `PhoneUpdate`, `PhotoComparison`, `PhotoDetails`, `PhotoDeveloping`, `PhotoDimensions`, `PhotoFile`, `PhotoFormat`, `PhotoLibrary`, `PhotoLibraryAsset`, `PhotoLocation`, `PhotoPreview`, `PhotoPreviewing`, `PhotoSaver`, `PhotoShortcut`, `PhotoSigning`, `PhotoSizeChangeBlocker`, `PhotoSizeShortcut`, `PhotosOpenStatus`, `PhotoThumbnail`, `PhotoThumbnailing`, `PinchAction`, `PresetApplyResult`, `PresetChoice`, `PresetNameProblem`, `PresetNotice`, `PreviewRate`, `PreviewRateBackend`, `PrivacyCoverRule`, `ProcessedCaptureOptions`, `ProcessedContainerPreference`, `ProcessedFallback`, `ProcessingFeature`, `RAWClipping`, `RAWClippingFailure`, `RAWClippingResult`, `RAWPairing`, `RAWSessionOptions`, `RememberedDrive`, `SavedPhoto`, `SaveFailureCount`, `SaveQueue`, `SaveSettings`, `SaveTimings`, `SceneActivitySource`, `ScreenControlling`, `SelfTimerDelay`, `SeriesScreenKeeper`, `SessionPhoto`, `SessionPhotos`, `SessionStatus`, `SettingsChangeSignaling`, `SettingsPreset`, `SettingsPresets`, `SettingsStoreObservation`, `SettingsStoring`, `ShareCopy`, `SharedFileStaging`, `SharedSettingsStore`, `SharedSettingsSync`, `ShareWithoutDetails`, `ShootingMode`, `ShortcutInbox`, `ShortcutLens`, `ShortcutOutcome`, `ShortcutRequest`, `ShutterPhase`, `ShutterSoundState`, `ShutterSource`, `SignatureStatus`, `SimulatedCaptureBackend`, `SimulatedRequestLog`, `StorageWarning`, `StoredDataUpdate`, `SystemBarsRule`, `SystemPressureReading`, `ThemeColorRole`, `ThemeCustomColors`, `TIFFDirectory`, `TimingOptions`, `ToneCurve`, `TorchStatus`, `UserDefaultsSettingsStore`, `ViewerLimits`, `WatchAppChannel`, `WatchAppMessages`, `WatchBurstGuard`, `WatchBurstSummary`, `WatchCameraProblem`, `WatchCommand`, `WatchDelay`, `WatchLink`, `WatchMessageCoding`, `WatchMessageError`, `WatchRemote`, `WatchResult`, `WatchResultPresentation`, `WatchStatus`, `WhenSharing`, `WhiteBalance`, `WhiteBalanceGainsReading`, `WhiteBalanceModeReading`, `WhiteBalancePreset`, `ZebraLevel`, `ZebraMap`.
- **NopeCapture** (11): `AVFoundationCaptureBackend`, `CameraAuthorizing`, `CaptureSessionPreviewSource`, `CoreLocationProvider`, `MotionGravitySource`, `PhotoKitLibrary`, `PreviewFrame`, `PreviewFrameHandler`, `ShareStaging`, `SystemCameraAuthorization`, `TemporaryFiles`.
- **NopeDevelop** (7): `DetailFreeCopyWriter`, `DNGPreviewWriter`, `EncodingSettings`, `ImageIOPreviewer`, `ImageIOReadBack`, `ImageIOThumbnailer`, `RAWDeveloper`.
- **NopeSigning** (8): `ClaimGenerator`, `ContentCredentialsSigner`, `PerPhotoSigningKey`, `PhotoSigningError`, `platformKeyProvider()`, `SecureEnclaveKeyProvider`, `SigningKeyProvider`, `SimulatorSoftwareKeyProvider`.
- **NopeViewfinder** (3): `CameraPreviewView`, `Viewfinder`, `ViewfinderPlaceholder`.
- **NopeWatchLink** (5): `PhoneWatchSession`, `SystemWatchSession`, `WatchConnectivitySession`, `WatchSessionEvents`, `WatchSessionLink`.

### The not-promised tier

Measured on 2026-12-20, and for the five smaller modules on 2026-12-21: these are public only
for the package's own modules, its tests and the app's `DebugTools/`, and are
`@_spi(NopeInternals)`.

- **NopeCore, top-level** (20): `BurstPreviewSize`, `CaptureDimming`, `CopyImageAccount`, `CopyImageData`, `DNGPreviewRules`, `HardwareButtonPhase`, `HEIFLayout`, `LevelTracker`, `LiveUpdateRate`, `MetadataVerifier`, `MetadataViolation`, `PhotoSizeEstimate`, `PreviewRateRule`, `RateLimiter`, `SaveBufferPolicy`, `SeriesGuard`, `SeriesStop`, `SimulatedPreviewSource`, `WatchCommandServer`, `WatchRetrySchedule`.
- **Members of NopeCore's stable types** (22): `CameraModel/applyCameraSetup(_:manualControlsOn:)`, `CameraModel/bracketDriveMode`, `CameraModel/bracketReadingWaitSeconds`, `CameraModel/bracketToTurnOn`, `CameraModel/cameraSetup`, `CameraModel/canChangeLens`, `CameraModel/canChangePhotoSize`, `CameraModel/canTakeNextPhoto`, `CameraModel/deviceOffersBracket`, `CameraModel/dropNotSavedPhoto()`, `CameraModel/focusSettleSeconds`, `CameraModel/isBusyForPresets`, `CameraModel/isFinishingPhotos`, `CameraModel/isOnTimer`, `CameraModel/liveActivityChangeSeconds`, `CameraModel/liveActivityContent(continuing:isInForeground:now:isCountdownToBurst:)`, `CameraModel/liveActivityNextChange(at:)`, `CameraModel/liveActivityOutcome(after:)`, `CameraModel/makesShareName`, `CameraModel/pauseAfterErrorSeconds`, `CameraModel/watchStatus`, `PhotoSaver/detailFreeCopies(of:metadata:)`.
- **NopeCapture, members of stable types** (14): `CaptureSessionPreviewSource/connect(_:)`, `CaptureSessionPreviewSource/session`, `CaptureSessionPreviewSource/setPreviewFrameHandler(_:for:)`, `MotionGravitySource/updateInterval`, `PreviewFrame/isMirrored`, `PreviewFrame/pixelBuffer`, `PreviewFrame/rotationAngle`, `TemporaryFiles/empty(_:)`, `TemporaryFiles/Folder/protection`, `TemporaryFiles/Folder/staging`, `TemporaryFiles/leftovers()`, `TemporaryFiles/release(_:)`, `TemporaryFiles/reserve(in:pathExtension:)`, `TemporaryFiles/root`.
- **NopeDevelop, members of stable types** (11): `EncodingSettings/bitsPerChannel`, `EncodingSettings/colorSpace`, `EncodingSettings/format`, `EncodingSettings/imageDestinationOptions()`, `EncodingSettings/lossyCompressionQuality`, `EncodingSettings/maximumJPEGQuality`, `EncodingSettings/size`, `EncodingSettings/typeIdentifier`, `ImageIOPreviewer/maximumPixelSize`, `ImageIOPreviewer/quality`, `ImageIOThumbnailer/maximumPixelSize`.
- **NopeSigning, members of stable types** (4): `ClaimGenerator/name`, `ClaimGenerator/version`, `PhotoSigningError/keyCreationFailed`, `PhotoSigningError/signingFailed`.

No top-level declaration of the five smaller modules is in this tier, and no member of
NopeViewfinder or NopeWatchLink. NopeViewfinder's members are its views' initializers, `body` and
`viewfinderColorTable(_:)`, which all three apps use. NopeWatchLink's are the members the app
calls (`activate()`, `burstGuard`, `serve(model:inbox:)`, `connect(to:)`), the members its
conformances require, and each end's `appMessages`, the way to `WatchAppMessages`, which plan 5.1
names.

## Versions and breaking changes

- **One version.** The package lives in this repository, and its version is Photivra Nope Camera's
  version: the semantic-version tag of each release, such as `v1.2.0` (decision 176). Swift Package
  Manager reads that tag as the package's version.
- **A breaking change to the stable tier** is made only in a major version. Removing or renaming
  a stable declaration, changing its declaration, dropping a conformance, removing a product or
  raising a minimum platform are breaking changes.
- **An addition** to the stable tier is made in a minor version.
- **Deprecation first.** A stable declaration is deprecated, with its replacement named in the
  `@available` attribute, for at least one minor release before a major version removes it
  (decision 184).
- **The not-promised tier** may change in any release.
- **Each release's notes have a "For developers" part** in `CHANGELOG.md` that lists what
  changed in the stable tier and in the not-promised tier.

## The checks

- **`scripts/check-package-api.sh`** compares the stable tier with
  `scripts/package-api-baseline.txt` and fails on any difference: a removed, changed or added
  stable declaration or conformance, a product or a platform. It reads `docs/api/`, which
  `scripts/check-docs.sh` generates from the code and checks against it, so it needs no build. An
  intended change records a new baseline with `scripts/check-package-api.sh --write` in the same
  pull request, with its line under "For developers" in `CHANGELOG.md`. Its cases are in
  `scripts/test-check-package-api.sh`. Both run in `repo-checks`.
- **`scripts/check-architecture.sh`** holds Photivra Nope Camera to the stable tier (above).
- **`Tools/PackageConsumer/`** is an outside project that depends on the package by its path and
  imports the six products with plain imports only. It wires the real pipeline with a brand and a
  configuration of its own, and fails to build when the stable tier loses something it uses:

  ```
  cd Tools/PackageConsumer
  xcodebuild build -scheme PackageConsumer -destination 'generic/platform=iOS' \
    -derivedDataPath <folder> CODE_SIGNING_ALLOWED=NO
  ```

## Each setting's built-in value

An app passes its whole configuration, `NopeConfiguration`, with no default (decision 209). Its
factory settings snapshot may leave settings out: `NopeSettingsSnapshot.empty` leaves out all of
them. A setting that neither the store nor the factory snapshot holds has the package's built-in
value, below, read in `NopeSettings.init(store:configuration:)`. Each is neutral: automatic where
the camera can decide, off where a feature adds something, and the most private choice where a
setting is about what a file holds. The same values apply to a setting added in a later release
that an app's snapshot doesn't hold yet. Stored save settings that can't be read fall back to the
most private save settings, `SaveSettings()`, whatever the factory snapshot holds.

| Setting | Built-in value |
| --- | --- |
| Formats saved (`formats`) | RAW only |
| Remove all optional details (`metadata.removesAllOptionalDetails`) | On: every optional detail removed |
| Optional details turned on (`metadata.enabledItems`) | None |
| Sign each photo (`signsPhotos`) | Off |
| Owner name and copyright notice | Empty |
| Standard file tags (`metadata.writesStandardFileTags`) | On |
| Preview in RAW files (`metadata.writesRAWPreview`) | On, where the app's `dngPreview` asks for one |
| RAW pairing in Photos (`save.rawPairing`) | `separate`: each file is its own photo |
| Mirror front camera photos (`save.mirrorsFrontCamera`) | Off |
| HEIF quality, JPEG quality | The system's default, maximum |
| HEIF bit depth, color space, copy size | 10 bits, Display P3, full size |
| Neutral file names (`neutralFileNames`) | Off |
| When sharing (`whenSharing`) | `.asSaved` |
| Photo sizes (`photoSizes`) | Each lens at its default size |
| Manual controls shown (`showsManualControls`) | Off |
| Start in clean view (`startsInCleanView`) | Off |
| Last photo opens (`lastPhotoOpens`) | `.photos` |
| Grid, level, focus peaking, histogram, live readout, zebras, false color (`overlays`) | All off; grid style thirds, zebra level clipping |
| Fast shutter (`fastShutter`) | `.handheld` |
| Flash (`flashMode`) | Off |
| Torch level (`torchLevel`) | 0.25 |
| Night mode (`isNightModeOn`), tint the viewfinder in night mode | Off, off |
| Keep night mode after Astro (`keepsNightModeAfterAstro`) | Off |
| Keep screen on (`keepsScreenOn`) | Off |
| Dim after (`dimAfter`) | Two minutes (`DimAfter.standard`) |
| Live Activity (`showsLiveActivity`) | Off |
| Follow faces (`followsFaces`) | Off |
| Pinch (`pinch`) | `.switchLenses` |
| Hidden shooting modes (`hiddenDriveModes`) | None |
| Self-timer delay, burst speed, start on timer | 3 seconds, `.fast`, off |
| Steady hint (`showsSteadyHint`) | On |
| Appearance (`appearance`) | None; the app decides what no identifier means |
| Custom colors (`customColors`) | Black background, white foreground (`ThemeCustomColors.standard`) |
| Shutter sound (`shutterSound`) | On |
| Processed marker (`showsProcessedMarker`) | On |
| "No RAW" on lens buttons (`showsNoRAWOnLensButtons`) | On |
| Assistant access (`assistantAccess`), ask level (`assistantAsk`) | Off, `.everyAction` |
| Distortion correction (`correctsDistortion`) | Off |
| Calibration (`meterMatch`) | `MeterMatch.off` |
| Video (`video`) | `VideoSettings.neutral`: the app's own first format, 30 frames per second, stereo sound, no stabilization |
| Photo or Video (`cameraMode`), modes offered (`cameraModeOffer`) | `.photo`, `.photoAndVideo` |

The factory camera (`NopeConfiguration.factoryCamera`) is also the app's: `CameraSetup.factory` is
full auto on the default lens, single shots.

## License

License and permissions: to be written; awaiting legal review (decision 186).
