# Architecture

Photivra Nope Camera is split into a replaceable interface and interface-free logic. The rules are
in [`AGENTS.md`](../AGENTS.md), "Architecture: interface separate from logic"; this page describes
how the code follows them. Status: in development. The camera captures, each photo's metadata is
built from the allowlist and checked by reading the file back, and clean photos are saved to Photos,
signed with Content Credentials when signing is on.

## Repository layout

| Path | What it is |
|---|---|
| `Package.swift` | The `NopeKit` Swift package: the logic modules, `NopeViewfinder` and `NopeWatchLink`, and their tests; the interface is not part of it (decision 209) |
| `Sources/<Module>/` | One folder per module, each with a DocC catalog (`<Module>.docc`) |
| `Tests/<Module>Tests/` | Swift Testing unit tests for each module |
| `App/NopeCamera.xcodeproj` | The app project: the `NopeApp` target and the `NopeAppUITests` UI tests, the `NopeUI` framework with its resource bundle and its unit tests, the extensions, and the `NopeWatch` app with its `NopeWatchUITests` (embedded in the iPhone app) |
| `App/NopeUI/` | The app's interface, the `NopeUI` framework target (a static framework linked into the app and the Lock Screen camera), with its DocC catalog; the shared scheme `NopeUI` builds it and runs its unit tests |
| `App/NopeUI/Configs/` | Every value Photivra Nope Camera passes to the package, one Swift file per configuration, with a `README.md` (decision 212; "The app's configuration" below). Compiled by the app, the Lock Screen camera, the controls and the unit tests, not by the `NopeUI` framework |
| `App/NopeUIResources/` | The interface's resources, built as `NopeUIResources.bundle` and copied into the app, the Lock Screen camera and the unit tests: `Localizable.xcstrings`, `Honesty.xcstrings`, the built manual (`Manual/`) and the bundled notice files. `Bundle.module` in `NopeUI` names this bundle (`App/NopeUI/ModuleBundle.swift`) |
| `App/NopeAppUnitTests/` | Swift Testing unit tests of `NopeUI`, run without a host app |
| `App/NopeApp/` | App sources, `InfoPlist.xcstrings` and `PrivacyInfo.xcprivacy`; `Intents/` holds the Siri and Shortcuts App Intents and `AppShortcuts.xcstrings` |
| `App/NopeCaptureExtension/` | The Lock Screen camera (LockedCameraCapture capture extension), with its own privacy manifest |
| `App/NopeControls/` | The "Open nope." and Night Mode controls and the Live Activity's layouts (WidgetKit extension), with its own privacy manifest; its entitlements are `App/NopeControls.entitlements` |
| `App/NopeWatch/` | The Apple Watch app (issue #63): a remote shutter and delay for the iPhone app over WatchConnectivity, with its own `Localizable.xcstrings` and privacy manifest; `App/NopeWatchUITests/` holds its UI tests |
| `App/Shared/` | Code and strings in the app and both extensions: `OpenCameraIntent`, `SharedSettings` (the App Group store and change signal), `Localizable.xcstrings` and `Honesty.xcstrings`; the Live Activity's attributes, Stop intent and views (`SeriesActivity.swift`, app and `NopeControls` only) |
| `Config/Base.xcconfig` | Shared build settings; includes the untracked `Config/Local.xcconfig` |
| `Config/BuildPaths.xcconfig` | Release archives only, passed with `-xcconfig`: maps the build machine's paths out of every target's binary, the SwiftPM packages' included (issue #311) |
| `Examples/ExampleCamera/` | The example app, Example Camera: a small app with its own brand and three screens, built on the package's stable tier with plain imports only; the code samples of [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md) come from it |
| `Tools/PackageConsumer/` | An outside project that depends on the package by its path and imports the six products plainly; it fails to build when the stable tier loses something it uses ([PACKAGE.md](PACKAGE.md)) |
| `docs/api/` | The API exported as Markdown from the DocC comments (generated) |

## Modules

| Module | Holds | May import |
|---|---|---|
| `NopeCore` | `CameraModel` (the state machine), `CameraState`, `SessionStatus`, `CaptureStatus`, `CameraIntent`, `DeviceCapabilities`, `Lens`, `CaptureFormat` (RAW or the labeled fallback), `CapturedPhoto`, `CaptureEvent`, the `CaptureBackend` and `CameraPreviewSource` protocols, `SimulatedCaptureBackend`; the settings (`SaveSettings`, `MetadataSettings`); the metadata allowlist (`MetadataPlan`, `MetadataField`, `MetadataAllowlist`), the project's own tag reader (`MetadataFileReader`: TIFF/DNG, JPEG, HEIF, XMP) and `MetadataVerifier`; the save pipeline `PhotoSaver` and its protocols (`PhotoDeveloping`, `PhotoSigning`, `MetadataReading`, `PhotoLibrary`), and the manual controls: `ManualControlsModel`, `ManualControlIntent`, `ManualCapabilities`, `ControlScale`, `ManualSettings`, `DeviceControls` and the `ManualCaptureBackend` protocol, the full-auto aids (`AutoControlIntent`, `FastShutter`, `FocusTarget`, `FramePoint`, `AssistSettings`, and the internal `AutoShutter` and `CloseUpDetector` rules), and the settings model `NopeSettings` (which stores `SaveSettings`) with `LockedMetadataItem`; the drive modes (`DriveModel`, `DriveMode`, `DriveIntent`, the self-timer `Countdown`, bursts), the astro helper (`AstroModel`, `AstroIntent`, `AstroExposure`, `AstroEstimate`), the Siri and Shortcuts requests (`ShortcutInbox`, `ShortcutRequest`, `PhotoShortcut`, `BracketShortcut`, `IntervalShortcut`, `ShortcutOutcome`, `CameraUnavailability`), the Apple Watch messages and both ends of their protocol (`WatchCommand`, `PhoneUpdate`, `WatchStatus`, `WatchResult`, `WatchMessageCoding`, `WatchCommandServer` with the `WatchLink` protocol, `WatchRemote` with the `PhoneLink` protocol), the storage and battery warnings (`DeviceStatus`, `DeviceStatusReading`, `PhotoSizeEstimate`, `SeriesGuard`) and `SeriesScreenKeeper` with the `ScreenControlling` protocol, and the Live Activity (`LiveActivityCoordinator`, `LiveActivityContent`, the `LiveActivityPresenting` and `BackgroundTimeRequesting` protocols) | Foundation |
| `NopeCapture` | AVFoundation and PhotoKit adapters: `AVFoundationCaptureBackend` (writes each file with allowlisted metadata), `PhotoKitLibrary` (add-only saving) and the camera permission adapter; the location and motion adapters: `CoreLocationProvider` (implements `LocationProviding`) and `MotionGravitySource` (implements `GravitySource`) | `NopeCore`, AVFoundation, Photos, CoreLocation, CoreMotion |
| `NopeDevelop` | RAW development and encoding: `RAWDeveloper` (Core Image, system encoders, `EncodingSettings`) and `ImageIOReadBack` | `NopeCore`, Core Image, ImageIO |
| `NopeSigning` | C2PA signing. Now: `ContentCredentialsSigner` (implements `PhotoSigning`), a new Secure Enclave key and self-issued certificate for every file, fully offline | `NopeCore`, CryptoKit, Security, C2PA, X509 and SwiftASN1 (swift-certificates, for the certificate) |
| `NopeViewfinder` | The live viewfinder (decision 183): `Viewfinder`, which shows a `CaptureSessionPreviewSource`'s preview layer or a placeholder (`ViewfinderPlaceholder`), and `CameraPreviewView`, the shared preview layer alone. With `viewfinderColorTable(_:)` set, it draws the live frames through a `ColorLookupTable` with Core Image instead (issue #350). With `cleanMonitorPicture(_:)` set, a connected monitor shows the live frames alone (iOS 27) | `NopeCore`, `NopeCapture`, SwiftUI, UIKit, AVFoundation, Core Image, Metal |
| `NopeWatchLink` | Both ends of the Apple Watch link over WatchConnectivity (decision 199): `PhoneWatchSession` (implements `WatchLink`), `WatchSessionLink` (implements `PhoneLink`), the `WatchConnectivitySession` protocol and `SystemWatchSession` | `NopeCore`, WatchConnectivity |
| `NopeUI` (the app's framework target in `App/NopeUI/`, not part of the package) | SwiftUI views. Now: `CameraScreen` (the 1.0.0 layout of issue #74, direction B: format status and state pills, warning chips, viewfinder, lens row with the Manual Controls button, drive strip and mode cards, manual readouts and dial, shutter row with Q (the quick menu), camera flip, last-photo slot, failure banner, first-run screen) and `SettingsScreen` (search, Presets, Photos, Privacy, Camera, Screen, More: Accessibility, Honesty, About and licenses) | `NopeCore`, SwiftUI |
| App (`NopeApp`) | Wires `AVFoundationCaptureBackend` and a `PhotoSaver` (`RAWDeveloper`, `ImageIOReadBack`, `PhotoKitLibrary`, `ContentCredentialsSigner`) into `NopeCore`, supplies the viewfinder (`NopeViewfinder`, with its Debug UI-test pictures) and the hardware shutter, hosts `NopeUI`, holds the App Intents, and activates the Apple Watch link (`PhoneWatchSession` from `NopeWatchLink`) | Everything |
| Watch app (`NopeWatch`) | The Apple Watch remote shutter: hosts `WatchRemote` from `NopeCore` with the `WatchSessionLink` of `NopeWatchLink` and its own SwiftUI screen; it takes no photos. It can't link `NopeCapture`: watchOS has no PhotoKit | `NopeCore`, `NopeWatchLink`, SwiftUI |
| Extensions (`NopeCaptureExtension`, `NopeControls`) | The Lock Screen camera, wired like the app; the "Open nope." and Night Mode controls and the Live Activity's layouts | Everything; `NopeControls` uses only `NopeCore` (`NopeSettings`, and `LiveActivityContent` for the Live Activity), ActivityKit, AppIntents, WidgetKit and SwiftUI |

`scripts/check-architecture.sh` enforces the import column on every pull request.

## The app's configuration (decisions 209, 211 and 212)

The package has no defaults of its own. An app passes every choice through one value,
`NopeConfiguration`:

- the metadata policy and the details that come on when Remove All Optional Details is turned
  off;
- the factory settings (a `NopeSettingsSnapshot`, which `FactorySettings` writes out) and the
  factory camera, applied at first launch by `CameraModel.restoreCamera(from:)`;
- the copies' development (`DevelopmentOptions`), with the app's own look for them (`CopyLook`: a
  `ToneCurve` and a `ColorLookupTable`, applied after the decoder's processing, decision 208);
  a developer that renders each copy its own way (`PerCopyPhotoDeveloping`, which `RAWDeveloper`
  is) takes a `CopyRendering` per copy instead: the decoder's tone curve amount and the look;
- the generic camera model's text (`MetadataTextOptions`);
- the DNG preview (`DNGPreviewOptions`: its size, byte budget and JPEG qualities);
- the viewer's limits (`ViewerLimits`);
- the capture options (`CaptureOptions`);
- the timings and warning thresholds (`TimingOptions`: the idle pause, the viewfinder's idle
  delays, the storage and battery warnings, the level a series stops at, the dimmed screen and
  the Live Activity's times);
- the lists and limits the controls offer (`DriveOptions`: the brackets', the astro run's and
  Interval Shooting's choices, the most frames of a burst, the torch's levels and the longest
  preset name; the lens's own limits still apply at run time).

The same values go to the adapters that need them: `RAWDeveloper(options:)`, `PhotoSaver`,
`AVFoundationCaptureBackend`, `SystemCaptureHardware(brand:capture:)`,
`CameraModel(driveOptions:timingOptions:…)` and `SeriesScreenKeeper(screen:dimmedBrightness:)`. The viewfinder's
placeholder color and the level's reading interval are arguments of `Viewfinder(source:background:)`
and `MotionGravitySource(updateInterval:)` rather than fields, so `NopeCore` names no view property. What stays the same for
every app (the read-back, one checked Bayer frame per RAW, the signed claim's sentences) is in
AGENTS.md, "The package's guarantees".

Photivra Nope Camera sets every value in one folder, `App/NopeUI/Configs/`, one Swift file per
configuration, and `AppConfigurationTests` pins each one. Three values there aren't passed to the
package as configuration: the copies' compression (`FilesConfig.copyQuality`), their size
(`FilesConfig.copySize`) and the HEIF's bit depth (`FilesConfig.heifBitDepth`) replace the person's `DevelopedFileOptions` values in the save
settings the app hands to `CameraModel`
(`FilesConfig.withCopyQuality(_:)`), so the package keeps these choices for other apps. A developer building another app on the
package can use that folder and its `README.md` as a guide: copy the files, change the values,
and build `NopeConfiguration` the same way as `NopeConfiguration+App.swift`.
[BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md) walks through the folder file by file,
and the example app writes the same values out in one file
(`Examples/ExampleCamera/ExampleCamera/ExampleConfiguration.swift`).

## Data flow

```
 NopeUI (or any interface)
   │  reads CameraModel.state         ▲
   │  sends CameraIntent              │ state changes (Observation)
   ▼                                  │
 NopeCore: CameraModel ───────────────┘
   │  asks for facts through CaptureBackend
   ▼
 NopeCapture (AVFoundation)  or  SimulatedCaptureBackend (tests, development builds)
```

1. The interface appears, sends `CameraIntent.start`, and runs `CameraModel.observeEvents()`.
2. `CameraModel` asks its `CaptureBackend` for the current permission. Not determined leads to
   `CameraState.needsPermission`; denied or restricted leads to `.permissionDenied`.
3. When access is allowed, the model asks for `DeviceCapabilities`. No lenses leads to
   `.unavailable`; otherwise `.ready(capabilities)`, with the rear wide lens selected.
4. The model chooses the `CaptureFormat` for the lens (Bayer RAW, or the processed fallback when
   the lens has none) and asks the backend to start with a `CaptureRequest`. `sessionStatus`
   goes from `.starting` to `.running`. `isFirstStart` is `true` from the model's creation until
   the first start ends: the first time `state` becomes `.needsPermission`, `.permissionDenied`
   or `.unavailable`, or `sessionStatus` becomes anything other than `.stopped` or `.starting`.
   It never becomes `true` again (see "Launch screen" below).
5. `.selectLens` reconfigures the backend for another lens, only while `canChangeLens` is true
   (below). `.capture` builds a `MetadataPlan`
   from `saveSettings` and asks the backend for one photo, whose file is written with that
   plan's metadata. `PhotoSaver` then develops, reads back, signs (when a signer exists), reads
   back again, checks and saves it (below). The result is `captureStatus = .saved(photo)` or
   `.failed(error)`.
6. Backend events (`CaptureEvent`) update `sessionStatus`: interruptions (calls, other apps,
   multitasking), critical heat (the model stops the camera and restarts it when the device
   cools), and runtime errors (the model restarts the camera, at most three times without a steady
   run in between; then the status is `.failed`, and the interface offers to try again).
7. The interface renders the new state. It holds no rules of its own.

### One clock (issue #107)

`CameraModel` takes one `NopeClock` (`CameraModel(driveOptions:timingOptions:backend:saver:clock:)`, `.system` by default)
and passes it to `ManualControlsModel`, `DriveModel` and its `Countdown`; the app's
`LiveActivityCoordinator` uses the same source. The clock has two readings and one wait:

- `date()`, the wall clock, only for dates people see or that go into files: a photo's date, an
  end time shown on the camera, and the dates a Live Activity needs. `clock.date(of:)` turns a
  moment of the monotonic clock into the date it is shown as, worked out when it is needed.
- `now()`, `ContinuousClock`, for everything that measures elapsed time: deadlines, waits and
  durations. A change of the device's time doesn't move it, and it keeps counting while the
  device sleeps.
- `sleep(_:)`, a wait until a moment of `now()`.

Tests replace this one value with a clock they move by hand (`FakeClock` in the unit tests).
`scripts/check-architecture.sh` fails on `Date()`, `Date.now` or `Date.init` anywhere in
`NopeCore` outside `NopeClock.swift`. Tests written before the clock existed pass a sleep of a
number of seconds instead; `NopeClock.stepped(by:now:)` turns it into a clock whose own time
moves by each completed wait, so their deadlines are reached in step with their sleeps.

### The lens while the camera is busy (issue #96)

Changing the lens restarts the camera, so it is refused while a photo or a series depends on the
running session. `CameraModel.lensChangeBlocker` says why (`LensChangeBlocker`):
`.takingPhoto` while a photo or bracket is taken or saved, `.runningSeries` during a countdown,
burst, interval series (its waits included) or astro run, and `.comparing` while the compare view
is open; a series wins over its own photos. `canChangeLens` is true when there is no blocker, and
it is the one rule for every way of changing the lens: `.selectLens` does nothing while it is
false, `isBusyForPresets` is its negation (a preset may switch the lens), Siri's Switch Lens
answers `ShortcutOutcome.lensBusy` ("Photivra Nope Camera is busy. The lens didn't change."), and Take Photo or
Take Bracket with a lens answers `.busy` before switching. `NopeUI` disables every lens control
but the lens in use (`LensBusy.swift`; docs/design/lens-while-busy.md): at once, and without
changing their look (issue #303), so only the shutter shows that a photo or series is in progress.

The photo size follows the same rule (`CameraModel+PhotoSize.swift`; docs/design/lens-while-busy.md,
section 9), because a new size restarts the camera too. `photoSizeChangeBlocker`
(`PhotoSizeChangeBlocker`) is `.runningSeries` during a series (a focus bracket included) and
`.takingPhoto` while a photo is taken or saved. `.setPhotoSizes` never restarts the camera then:
the newest size waits and is applied once the camera is free and the app is in the foreground.
Siri's Set Photo Size answers `.busy`, and Settings › Photo Size dims its sizes with the reason
during a series.

The capture backend checks too: each `PhotoSettingsPlan` names the camera it was made for
(`deviceID`), and `SystemCaptureHardware` starts a capture only while that camera is attached
(`CapturePolicy.camera(_:matches:)`), failing with `.notRunning` otherwise. The backend is an
actor, and a session reconfiguration could otherwise run while a photo waits for the output.

### Pinch to switch lenses (issue #95)

A pinch on the viewfinder chooses between the rear cameras, in the lens row's order; it never
scales or crops the picture (the app has no digital zoom). `NopeCore` holds the rules:
`LensPinch` is the step logic (a first step at scale 1.25 spreading or 0.80 pinching, a further
factor of 1.35 for each further lens, a 10% return margin, no wrap, never the front camera;
starting values for tuning on devices), `CameraModel.pinchSwitchesLenses(setting:)` says whether
a pinch is used now (the Pinch setting, `canChangeLens`, Astro off, the camera running or
restarting for a lens change, a rear lens and two or more of them), and `LensPinchSwitcher`
sends the settled target through `.selectLens`, one switch at a time, only the latest target
and only when it isn't the lens in use. The setting is `NopeSettings.pinch` (`PinchAction`,
Switch Lenses by default), in presets and Factory Defaults through its `NopeSettings.` key.
`NopeUI` adds the gesture beside tap, hold and swipe (`ViewfinderTouches`), masked out while a
pinch can't switch lenses, the dial, Q or a sheet is open, or the lens can't be changed
(`\.lensBusy`), and off in the scrolling layout; `ViewfinderPinch` follows the fingers, sends a
target after 0.25 s without change or when the fingers lift, and keeps the lens label
(`LensPinchLabel`) for 0.8 s; the lens row shows the target while the label does.

### Two front cameras (docs/plans/notes-1.1/FL.md)

`LensCatalog` names front lenses only on a device with two or more front cameras whose
`displayVideoZoomFactorMultiplier` values differ (0.5 and 1 on the iPad Air (5th generation)),
and sorts them after the rear lenses; with one front camera, or a missing or equal multiplier, a
front lens has no name, as before. The iPhone Duo's outer and inner ultra wide cameras (iOS 27.1)
are discovered as front lenses, each marked with the display it sits beside (`Lens.display`).
`NopeCore` holds the rules: `Lens.frontChoices(in:)` (the front lenses offered as a choice),
`Lens.defaultFront(in:display:)` (the front lens beside the display the camera is shown on,
otherwise the 1× front lens), `Lens.frontUltraWide(in:)`,
`CameraSwitch.target(lenses:selected:lastRearID:lastFrontID:display:)` (Switch Camera returns to
the front lens and the rear lens last used; on a foldable iPhone, to the front camera beside the
display), `CameraSwitch.lensFollowing(display:lenses:selected:)` (the front camera follows a
change of display) and `CameraSwitch.lensGroup(lenses:selected:)` (the lens buttons show the
front lenses while one is in use). The interface says which display it is on with
`CameraIntent.setDisplay(_:)`; `NopeUI`'s `CameraDisplay` reads it from the hinge
(docs/plans/notes-1.1/FL.md). Siri and Shortcuts name lenses with `ShortcutLens`, where `.front`
is the default front lens and `.frontUltraWide` the wider one. Pinch stays rear-only.

### The AVFoundation backend

```
 AVFoundationCaptureBackend (actor, tested with fakes)
   ├─ LensCatalog: physical cameras only, first Bayer RAW format, labels, order
   ├─ CapturePolicy: ProcessingSwitches (.speed, no ProRAW, no deferred delivery, constant
   │                 color or distortion correction, zoom 1.0; zero shutter lag only for a
   │                 Bayer RAW session, with each photo checked to be one unprocessed frame)
   │                 and photo plans
   └─ CaptureHardware protocol
        └─ SystemCaptureHardware (AVCaptureSession on a serial queue; device-only, excluded
           from the coverage gate): applies the plan, prepares the output, waits for
           captureReadiness, captures, and reports interruptions and thermal state and
           whether the photo output can take a photo silently (shutterSoundSuppressionSupported)
```

The app's capture options (`CaptureOptions`, set in `App/NopeUI/Configs/CaptureConfig.swift` and
passed as `NopeConfiguration.capture`) reach the backend through
`AVFoundationCaptureBackend(hardware:authorization:capture:)`: `LensCatalog` takes the preferred
Bayer format and the processed container from them, `CapturePolicy` turns them into the processed
path's and the RAW session's `ProcessingSwitches` (a Bayer RAW photo stays at `.speed` with every
switch off whatever they say), and `PhotoSettingsFactory` applies those switches, with the
processed photo's `AVVideoQualityKey` (`ProcessedCaptureOptions.compressionQuality`) in its
format dictionary. The capture
preference reaches `CameraModel` as the backend's `capturePreference`, which chooses each lens's
`CaptureFormat`; a processed photo from a lens with Bayer RAW is marked `isProcessedByChoice`, and
its Content Credentials claim says so in its own sentence.

### Manual controls

Manual controls are off by default. The "Manual controls" option is
`NopeSettings.showsManualControls`; the camera's Manual Controls button turns it on and off with
`CameraModel.setManualControls(_:settings:)`, which stores the option and sends
`.manual(.setEnabled(_:))` at once (Settings no longer has a switch for it, issue #77). "Start in clean view" (`NopeSettings.startsInCleanView`) sends `.setCleanView(_:)`
when the camera opens and when the option changes.

```
 NopeUI ── .manual(ManualControlIntent) ──▶ CameraModel.manual (ManualControlsModel)
                                              │ rules: availability, scales, P/S/I/M,
                                              │ locks, bracket plan, interval timer
                                              ▼
                                   DeviceControls(settings:lens:)  (checked against the lens)
                                              │
 ManualCaptureBackend.applyControls ◀─────────┘      exposureReadings ──▶ ManualControlsModel.reading
   └─ SystemCaptureHardware: lockForConfiguration, setExposureModeCustom (iOS 27 priority
      constants where the format supports them), setFocusModeLocked(lensPosition:),
      setWhiteBalanceModeLocked(with:), exposureRectOfInterest (iOS 26), each value limited
      again to the active format
```

- **Capabilities are data.** `SystemCaptureHardware` copies each camera's answers
  (`isExposureModeSupported`, `supportsExposureModeCustom(lensAperture:duration:iso:)`,
  `isLockingFocusWithCustomLensPositionSupported`, `isLockingWhiteBalanceWithCustomDeviceGainsSupported`,
  `isExposureRectOfInterestSupported`, the bias range) into `ManualControlSupport`, which
  `LensCatalog` turns into `Lens.manualControls`. The interface shows only what the lens offers.
- **Starting the camera resets its controls** to continuous auto, so `CameraModel` asks
  `ManualControlsModel` to apply its settings again after every start and lens switch.
- **Readings** (exposure offset, ISO, shutter, focus position, aperture, white balance, whether
  autofocus is searching) come from key-value observation of the camera, at most four a second,
  while the camera runs: full auto's fast shutter rule and the close-up hint read them too. They
  are shown only while manual controls are on. No video data output is added for them; the meter
  is the camera's own exposure offset. The live camera readout is built from the same
  observations (below, "Viewfinder overlays").

### Full-auto aids (issues #35, #41, #51, #56)

```
 NopeUI ── .auto(AutoControlIntent) ──▶ CameraModel ── viewfinder point ──▶ CameraPreviewSource
                                            │            .devicePoint(forViewfinderPoint:)
                                            ▼            (captureDevicePointConverted)
                                  ManualControlsModel: focusTarget, nearFocusLimit,
                                  fastShutter, AutoShutter limit, hints
                                            ▼
                          DeviceControls(settings:lens:assist:)  (aids only where still automatic)
                                            ▼
 SystemCaptureHardware: focus/exposurePointOfInterest, .autoFocus/.autoExpose for a lock,
 isSubjectAreaChangeMonitoringEnabled, autoFocusRangeRestriction, activeMaxExposureDuration
```

- **Tap to focus** aims autofocus and auto exposure at the tapped point and follows it until
  `AVCaptureDevice.subjectAreaDidChangeNotification` (`CaptureEvent.subjectAreaChanged`), then
  returns to continuous auto at the center. A lock adjusts once and then locks (`.autoFocus` and
  `.autoExpose`), and stays until it is unlocked, another point is tapped, the lens changes or
  All Auto. With manual controls on, the point aims only what is still automatic.
  Only while Metering is Center does auto exposure meter at the point
  (`DeviceControls.exposurePoint`): setting one returns the region of Spot or Whole Frame to its
  default size (issue #307).
- **Fast shutter (full auto in Photo only)** sets `activeMaxExposureDuration` so the camera's own auto
  exposure raises ISO instead of slowing the shutter: no slower than the `FastShutter` choice or
  1/(2 × the 35 mm-equivalent focal length, computed from the field of view). When even the
  handheld limit can't expose the scene at the lens's highest ISO (`ISO × time × 2^(−offset)`
  from the readings), the limit is lifted and the screen says "Hold it steady or use a tripod."
  With manual controls on nothing is limited; the hint shows when the shutter is slower than the
  handheld rule. In Video neither applies: `activeMaxExposureDuration` goes back to the device's
  default, so auto exposure chooses the shutter for the frame rate (the maintainer's decision of
  2026-12-28).
- **Close-Up** sets `autoFocusRangeRestriction = .near`; **Far Focus** (manual controls on, issue
  #57) sets `.far`, and the two replace each other. **Focus on Faces** (Settings, off by default, issue
  #80) leaves face-driven autofocus and auto exposure to the system, or turns both off
  (`DeviceControls.followsFaces`). **Smooth autofocus** (`DeviceControls.smoothsFocus`) moves the lens
  more slowly while focus is automatic, where the lens can; Photo and Video each have their own
  choice, and `CameraModel` applies the one of the mode it is in. A change of Video's waits for the
  end of a recording. The **photo size** of a lens without Bayer RAW
  (`CameraIntent.setPhotoSizes`, `Lens.photoSizeChoices`) is configured when the session starts;
  a new size while a photo or series is taken waits until the camera is free (`CameraModel.photoSizeChangeBlocker`).
- The **close-up hint** suggests the ultra
  wide lens when the lens stays at its nearest position while autofocus searches; the app never
  switches lenses itself. The **magnifier** scales the preview view only.
- **Focus peaking** is part of the live frame analysis (below, "Viewfinder overlays").
- **Focus bracketing** (issue #90) is a series of single photos, not a system bracket: for each
  frame `CameraModel+FocusBracket.swift` locks focus at the planned lens position with
  `ManualCaptureBackend.setFocus(lensPosition:)` (AVFoundation: `setFocusModeLocked(lensPosition:
  completionHandler:)`, returning the `lensPosition` read after the handler), waits
  `CameraModel.focusSettleSeconds`, takes one photo with `capturePhoto` and saves it through the
  same pipeline as any photo. Exposure and white balance are held at the first frame's values
  (`ManualControlsModel.holdsControls` keeps the model's own controls from reaching the camera
  meanwhile) and restored at the end. `BracketModel` (`CameraModel.bracketing`) holds the type,
  the focus settings and the progress; the run pauses and stops by the astro run's rules.
- **Bracketing** uses `AVCapturePhotoBracketSettings` with
  `AVCaptureManualExposureBracketedStillImageSettings`; each frame is a separate single-frame
  photo, and each is saved through the same pipeline as a single photo
  (`CaptureStatus.savedBracket`). Bayer RAW rules still apply: `.speed`, zoom 1.0, no
  multi-frame processing. A bracket is the drive strip's Bracket word: `ManualControlsModel.bracket`
  (frames, step and `BracketOrder`) with the drive mode Single, or the self-timer for its start
  delay (`CameraModel.bracketStartDelay`); there is no bracket drive mode. It works in full auto,
  planned around the camera's last reading, and with manual controls on, around the values set by
  hand (`ManualControlsModel.bracketPlan`, one `BracketFramePlan` per frame, which marks a frame
  beyond the lens's ranges). The frames are requested in the bracket's order, and the system
  takes them in the order of the array. Choosing Burst or Interval turns the bracket off, and an
  interval series never takes one (`CameraModel+Bracket.swift`). While it is taken and saved,
  `CameraModel.bracketProgress` says how far it is; a frame that can't be saved stops the saving,
  and `failedBracket` says how many were saved. Each saved frame carries a `BracketPlace`
  (`SavedPhoto.bracket`), in memory only, for the viewer's chip and the Bracket group of What's in
  This Photo; it is in no file.
- **Interval shooting** calls the same capture path as the shutter; it works in full auto (each
  photo a full-auto photo) and with manual controls on (each photo with the manual settings), and
  turning manual controls off doesn't stop a series. It starts from the Interval drive mode's
  shutter (`DriveMode.interval`), Start in the Interval sheet (`IntervalSection` in
  `NopeUI`), or Siri; the shutter stops a running series in any mode. Its
  timer exists only while a series runs, and the camera screen stops it when it disappears.
  `ManualControlsModel` holds the series and counts only photos taken and saved;
  `CameraModel.takeIntervalPhoto()` takes each one. While the app is out of the foreground or the
  camera is paused (`seriesShouldPause`, the same rule as an astro run) the photo waits and the
  series is marked paused (`IntervalProgress.isPaused`); it also waits while another photo is
  being taken or saved. A photo cut short by a pause is taken again, also when its error arrives
  before the pause (`failureWasAPause()` waits `CameraModel.pauseAfterErrorSeconds` for it), or,
  with `IntervalSettings.retakesInterruptedPhotos` off, counted as missed
  (`IntervalProgress.missed`) and keeps its place in the schedule; any
  other failure ends the series, as stopped, also when it fails at or after a timed series' end
  (issue #105). A series doesn't start while Astro is on or the self-timer or a burst runs
  (`CameraModel.intervalBlocker`).
- **Options** (issue #213, `IntervalSettings`, stored in presets): a start delay
  (`startDelay`) counts down with the self-timer's `Countdown` before the first photo and again
  after a pause, and a timed series' time starts at the first photo, after it
  (`ManualControlsModel.beginIntervalTime()`); leaving the app during it pauses the series, and
  Stop cancels it. Before each photo `SeriesGuard` tests the battery (`stopsOnLowBattery`, at
  the app's `TimingOptions.seriesStopBatteryLevel` and not charging) and the storage (`checksStorage`, the upper
  `PhotoSizeEstimate`), and ends the series as `IntervalEnd.batteryLow` or `.storageFull`; an
  unknown status (the Lock Screen camera) never stops it. `IntervalEstimate`
  (`CameraModel.intervalEstimate`) gives the sheet's bounds: the least time, the most photos and
  storage, and the photos that fit now. `ManualControlsModel.lastIntervalResult` holds how the
  last series ended, with its photos taken and missed; the Live Activity carries both
  (`LiveActivityContent.missed` and `stopReason`).
- **Start to start** (issue #123, owner decision): each photo starts one interval after the last
  one really started (`takeIntervalPhoto()` returns the moment, after any wait for the camera),
  measured on the monotonic clock; the series waits on `CameraModel.clock` until then. A photo
  that takes longer than the interval makes the next start as soon as it is saved, and
  `IntervalProgress.isBehindSchedule` is set until a photo fits its interval again; no photo is
  taken twice to catch up. A series paused past a start takes that photo when it resumes, and the
  schedule continues from it. `IntervalProgress.nextPhotoStart` is the next start, which the card
  counts "Next photo in" down to; behind schedule it says "Each photo takes longer than the
  interval" instead. Interval Shooting says how photos are spaced ("Takes 10 photos, starting one
  every 10 seconds."), or, when a shutter set by hand is longer than the interval
  (`ManualControlsModel.isShutterLongerThanInterval`), that photos follow one another.
- **Stop After** (`IntervalSettings.stopAfter`): a series stops after a number of photos (the
  default) or after a time, 1 minute to 24 hours (`.time`, `IntervalSettings.duration`). A timed
  series fixes its end when it starts, as a moment of the monotonic clock
  (`IntervalProgress.deadline`, from `CameraModel.clock`, issue #106). The time keeps running
  while the series is paused and while the device sleeps, so "1 hour from 8:41 PM" ends at
  9:41 PM however long the app was away, and a change of the device's time doesn't make it end
  early or late. The end is shown as a date only when it is shown: `IntervalProgress.endDate(clock:)`
  and `timeSpan(date:now:)` (for the Live Activity) count it from now's date and the time left.
  It takes another photo while the next start is before the end; when the end passes while the
  series waits for the camera, a wait on the clock until the end wakes it (only while it waits)
  and the series ends without another photo. `ManualControlsModel.lastIntervalEnd` says whether the last series
  finished (its count or its time) or was stopped early; a stop, a failed or unsaved photo and a
  camera that stops end a timed series as they end a counted one. The interval must be shorter
  than the time (`IntervalBlocker.intervalNotShorterThanTime`); the sheet then disables Start, the
  card says why, and the Interval shutter is disabled. `IntervalSettings.maximumPhotoCount` is the
  most a timed series can take (one at the start and one at each start before the end); it takes
  that many while each photo fits its interval, and a photo that takes longer delays the ones
  after it, so the sheet says "At most".
- While a series runs in the
  foreground, `SeriesScreenKeeper` turns the idle timer off and dims the screen; it puts both
  back when the series ends or stops, the camera screen goes away, or the app goes to the
  background (issue #48). The app supplies the UIKit screen (`SystemScreen`). A screen already
  at 10% or darker isn't dimmed and gets no Brighten Screen cover (issue #99).
- Keep Screen On (`NopeSettings.keepsScreenOn`, issue #97) is the keeper's second reason. The
  rule is the pure `KeepScreenOnRule`: given `KeepScreenOnConditions` (the switch, the app
  active, the camera screen in front, the camera running, Battery Low, Low Power Mode), the
  last activity and the time now, it answers whether to keep the screen awake, whether to dim,
  and when that next changes. The keeper applies the answer, schedules one wake-up for the next
  change (its clock can be replaced in tests), and a running series wins. Activity reaches it
  from `CameraModel.activityCount` (the person's intents, `CameraIntent.isActivity`, and each
  saved photo), and from the app: touches on the window and VoiceOver focus changes
  (`ReportsScreenActivity`). The Lock Screen camera has no keeper, so it neither uses the
  setting nor shows its row.

### Drive modes: single, self-timer, burst

`CameraIntent.capture` is what every shutter sends that reports no phases (an on-screen tap
outside burst mode, assistive activation, the Space bar); `CameraModel` applies `drive.mode`.
Single takes one photo; a timer mode starts `drive.countdown` (`Countdown`, 3 or 10 seconds),
which takes one photo at zero; burst takes one photo (a burst of one). While a countdown or burst
runs, the same intent stops it (`canPressShutter`). `.drive(.startTimer(seconds:))` starts a
countdown of any length, for Siri and Shortcuts (issue #62). A countdown counts to a fixed
deadline on `CameraModel.clock` (`Countdown.deadline`, issue #122): it shows the whole seconds left,
rounded up, waits until the next whole second before the deadline, and fires when it is reached,
so a late wake skips a number rather than making the photo late.

Shutters that report how they move send `ShutterPhase` values through one synchronous entry,
`CameraModel.shutter(_:from:press:)` (issue #100): the app passes the hardware buttons' capture
event phases from `ShutterSource.hardware`, and the interface the on-screen shutter's touch from
`ShutterSource.onScreen`, in burst mode only (docs/design/BURST.md). Both are called straight
from the event, with no task in between, so they are handled in the order they happened; the
hold changes at once and the work (a photo or a burst) starts in a task. Each press is numbered
by its source and its release repeats the number, so a late press or release is dropped and a
release that arrives before its press makes the press a tap (`ShutterHolds`). Each source has
its own hold: a second button's press and release doesn't end a burst the first one holds.
`.drive(.hardwareButton(_:))` and `.drive(.shutter(_:))` take the same path and wait for its
work. In burst mode a press requests the first photo at once and starts a burst with
`BurstStart.held`; once no shutter is down (coming up, sliding off or a cancelled touch) it
ends after the photo being taken, so a tap gives one photo. Outside burst mode a hardware button takes a photo on release,
as the system Camera app does. `.drive(.startBurst)` starts a burst that needs no holding
(`BurstStart.started`), for Start Burst, the VoiceOver action and Voice Control; the shutter,
`.drive(.stopBurst)` or a hardware release ends it. Assistive activation (`.capture`) takes one
photo. Siri and Shortcuts keep their own count (`BurstStart.counted`). 1.0.0's setting for a
fixed count per press is removed (issue #180): `NopeSettings` deletes its stored key at launch
(`NopeSettings.Key.retiredKeys`), and a snapshot or a 1.0.0 preset that holds it applies without
it.

Shooting Modes (issue #172) chooses which modes the drive strip shows
(`NopeSettings.hiddenDriveModes`, `ShootingMode`). `DriveModeVisibility` holds the rules: Single
and the mode in use are always shown, and the order never changes. A hidden mode leaves the
strip only; Siri, Shortcuts, the watch and presets reach it as before, and no preset stores the
choice. Hiding the mode in use from Settings sends `CameraModel.leaveHiddenShootingMode(hidden:settings:)`,
which moves the camera to Single unless photos are being taken.

A burst is single frames through `capturePhoto`, each saved through the same `PhotoSaver` as any
photo (allowlist, read-back, a signature per file); nothing is merged. Each frame is saved while
the next one is taken, so at most two frames are in memory (no deeper saving buffer: BURST.md,
decision 4, waits for a device measurement). The speed is `drive.burstSpeed`
(`.drive(.setBurstSpeed(_:))`, Fast until the stored speed is restored): Fast requests each frame as
soon as the camera is ready; Slow waits until at least `BurstSpeed.minimumFrameInterval` (0.5 s)
after the previous frame's start, with the drive's injected sleep, and checks again whether to
stop after the wait. A Siri or Shortcuts count (`BurstStart.counted`) always runs at Fast.
`CameraModel.burstSpeeds` leaves Slow out on a lens where a Fast burst in this session measured
under `DriveModel.slowBurstMinimumFastRate` (3 a second), and `CameraModel.burstSpeed` is the
speed a burst on the selected lens uses.

The self-timer's delay is `drive.timerDelay` (`.drive(.setTimerDelay(_:))`; a Timer mode chosen
outside a bracket gives its delay too). The delay, the burst speed and whether Timer is the chosen
mode (`CameraModel.rememberedDrive`) are remembered across launches and saved in presets (issue
#265): the app stores each change with `NopeSettings.storeRememberedDrive(_:changedFrom:)`, and at
launch, as the Lock Screen camera does from its settings copy, sends
`CameraModel.restoreDrive(from:)`, which reopens Timer (from Single, unless Timer is hidden) but
never Burst, Bracket or Interval; before it, the app forgets a Timer hidden since
(`NopeSettings.forgetTimerStartIfHidden()`). A new install and an update from 1.0.0 store nothing and start at
3 seconds, Fast and Single. `SettingsPresets` applies a preset's delay and speed after its camera
setup; a preset from before 1.1.0 holds no delay, and its Timer mode gives it.

`drive.burstProgress` carries the count, who began the burst, the rate measured over the last
`DriveModel.rateWindow` photos from the third on (`rate`), and `isSaving` once the last photo is
taken and only saving is left; `canPressShutter` is false then, so no new burst starts while the
last one saves. The burst stops when asked, at the app's `DriveOptions.maximumBurstFrames`, when the next
frame wouldn't fit in storage, when the camera stops, or at the first frame that can't be taken
or saved; frames already taken are still saved. It ends as `CaptureStatus.savedBurst` (or
`.failed`) and `drive.lastBurst` (`BurstResult`: the end, the photos taken and saved, the time
from the first photo to the last and the whole burst's rate; `hasSummary` for a burst of two or
more that the person ended).

### Astro helper (issue #60)

`CameraModel.astro` (`AstroModel`) receives `CameraIntent.astro(AstroIntent)`. It never stacks
or processes anything: it sets up the camera and takes a run of single Bayer RAW frames with the
burst's loop (`takeFrames(limit:tracker:stopsOnLowBattery:)`, the same save pipeline per frame).
Turning it on (only on a lens where `AstroModel.startingExposure(for:)` has values: Bayer RAW,
manual exposure with shutter and ISO ranges, manual focus) turns manual controls on if needed,
sets focus to lens position 1, the longest shutter and the highest ISO the lens reports, turns
the light off, returns the drive mode to single and turns bracketing off; after that the manual
controls are the person's. While it is on, the shutter starts `drive.countdown` with
`astro.startDelay` and then `astro.frameCount` frames; the same shutter (or `.astro(.stop)`)
stops them. When the app leaves the foreground (`CameraIntent.setInForeground(false)`, sent by
the camera screen on each scene phase change) or the camera pauses (an interruption, heat, a
restart), the run pauses instead of stopping (`AstroModel.isPaused`, issue #64): the frames taken
are saved, a frame cut short is taken again (also when its error arrives before the pause, see
`CameraModel.pauseAfterErrorSeconds`), and `pauseAstroRun()` waits on Observation, without
polling, until the app is in the foreground and the camera runs; then `Countdown.run(seconds:)`
counts the start delay down again so the phone is still, and the loop checks storage and battery
before the next frame. Leaving during the start delay starts the run paused. A run stops before a
frame that wouldn't fit in storage, at or below the app's `TimingOptions.seriesStopBatteryLevel` unplugged
(`BurstEnd.batteryLow`), when the camera stops for good, or at a failed frame in the foreground. `CameraModel.astroEstimate` gives the total exposure time and an upper estimate of
the storage. Turning it off turns manual controls off again only if it turned them on. The torch
can't be turned on while it is on, and a lens it can't use turns it off. It is offered only
where `DeviceStatus.canRead` (`CameraModel.canUseAstro`): the Lock Screen capture extension has
no storage and battery reader, so it has no Astro. `NopeUI` turns it on and off with
`CameraModel.setAstro(_:settings:)`, which turns night mode on with it and returns night mode to
what it was before when Astro ends, as for manual controls: night mode that was off goes off again
however Astro ends in a running session (another drive mode, a lens without Astro, manual controls
off, a preset); after the app is quit or closed by the system during Astro, the next launch keeps
night mode as it was, so it opens red in the dark, and clears the record
(`CameraModel.forgetNightModeFromAstroAtLaunch(settings:)`, when the camera screen appears; owner
decision, 2026-11-18); night mode that was on before, or that the person changed while Astro was on (Settings,
Q, the Control Center and Lock Screen control, Siri and Shortcuts, all through
`NopeSettings.setNightMode(_:)`), stays as it is; and Keep Night Mode After Astro
(`NopeSettings.keepsNightModeAfterAstro`, off by default) keeps it on. Which night mode Astro
turned on is recorded in the shared store (`NopeSettings.isNightModeFromAstro`, under a key outside
the settings prefix, so presets and the Lock Screen snapshot never carry it), so a change from
another process clears it; applying a preset or snapshot clears it. The helper
alone (`CameraIntent.astro`, as a preset turns it on) never changes night mode. `NopeUI` shows it as the Astro switch at the head of Interval
Shooting (issue #214), which replaces the interval rows with Astro's settings (`AstroSections`)
while it is on, with its mode card, and the drive strip shows Interval selected
(`DriveModeVisibility.current()`); Astro is not a shooting mode of its own. It keeps the screen awake and dimmed while frames run
(`SeriesScreenKeeper`).

### Storage and battery

`CameraModel.deviceStatus` (`DeviceStatus`) reads the free storage and the battery through
`DeviceStatusReading`, implemented in the app with `volumeAvailableCapacityForImportantUsageKey`,
`UIDevice` battery monitoring and `ProcessInfo.isLowPowerModeEnabled`
(`SystemDeviceStatusReader`). Nothing polls: the model reads it when the camera starts, before
each photo, after each save and before each burst frame, and the app reads it again on the
system's battery and power state notifications. `CameraModel.storageWarning` compares the free
space with `PhotoSizeEstimate` for the selected lens and formats; `DeviceStatus.batteryWarning`
applies at 20% unplugged. `NopeUI` shows them as `CameraWarnings` chips and announces them.

### Flash and light (issue #38)

`CameraModel.light` (`LightModel`) holds the flash mode and the torch, and receives
`CameraIntent.light(LightIntent)`. The flash is per photo: the model puts
`LightModel.flashModeForCapture` into `CaptureRequest.flashMode` (off when the lens has no flash
or the torch is on), and `AVFoundationCaptureBackend` applies it to that photo's settings only
(`CapturePolicy.photoSettings(_:flashMode:)`), so the session's configuration and prepared
settings never depend on it. Brackets never use it (`AVCapturePhotoBracketSettings` doesn't
support it), and neither do bursts and astro frames. `CameraModel.shutterUsesFlash` says whether
the shutter's photos can fire it, and `CameraModel.flashModeForShutter` is the mode they use, so
an interface shows the flash only where it fires (issue #92). The torch goes through `LightCaptureBackend.setTorch(level:)`, which
`SystemCaptureHardware` implements with `setTorchModeOn(level:)`; it turns the torch off before
a camera leaves the session and reports `CaptureEvent.torchUnavailable` when `isTorchAvailable`
turns false. The model turns it off on interruptions, heat pauses and lenses without a torch,
re-applies it after a restart of a lens with one, and `CameraScreen` turns it off when the scene
goes to the background. `Lens.flashModes` (from `supportedFlashModes` with the camera attached;
none for the front camera) and `Lens.hasTorch` are capabilities as data. The remembered flash
mode and brightness are `NopeSettings.flashMode` and `torchLevel`, passed in by the app target.

### Night mode (issue #61)

`NopeSettings.isNightModeOn` (and `setNightMode(_:)`, the person's choice), `tintsViewfinderInNightMode`
and `keepsNightModeAfterAstro` (see "Astro helper" for how Astro turns night mode on and off). `NopeUI` applies `NightModeStyle` at the root of the camera screen
and of each sheet: every text style is drawn white, then everything is multiplied by pure red,
so white becomes red (5.25:1 on black), grays darker reds and black stays black; `CameraColor`
turns teal and amber white first, so they don't vanish. To keep the viewfinder in natural
colors, the ready camera leaves its frame clear and reports it (`ViewfinderFrame`), and
`CameraScreen` draws the viewfinder there, behind the red interface, in every mode; Red
Viewfinder multiplies only that view by red. The viewfinder is never moved or rebuilt when night
mode or Red Viewfinder changes: on a device a new viewfinder is a new
`AVCaptureVideoPreviewLayer`, which attaches to the running capture session on the main thread,
and switching night mode froze the camera in 0.2.0 (`NightModeViewfinderTests`). The focus
magnifier is the same `focusMagnified(_:)` modifier on both: on the picture and focus peaking in
the ready camera, and on the viewfinder in `CameraScreen`, so all three stay aligned. System menus, alerts, the
keyboard and the status bar are drawn by the system in the dark appearance night mode asks for.

### Siri, Shortcuts, Control Center and the Lock Screen (issues #42, #62)

**Assistant Access (issue #82).** Every gated intent's `perform()` calls one helper in the app
target, `AssistantGate.answer`, which runs `AssistantSession.perform(_:access:confirm:run:)` in
`NopeCore`: it reads `AssistantAccess` (from `NopeSettings.assistantAccess`, `assistantAsk` and
whether the device is locked), refuses, asks with the system's `requestConfirmation`, or goes on;
records the request in memory; reads the check again after a confirmation; opens the app with
`continueInForeground` if the action needs the camera; then runs the code described below. The
gated intents run in the background first (`supportedModes`) and require an unlocked device
(`authenticationPolicy`). `PresetQuery` lists saved presets only while access is on
(`AssistantAccess.offeredPresets(_:)`), and the shortcut path applies a preset with
`keepsPrivacySettings: true`. Open the Camera, Open Assistant Access, the Control Center controls,
the Live Activity's Stop button and the Apple Watch app are not gated. The camera shows the
session's hint, refusal card and tip (`AssistantHints`), and Settings › Privacy › Assistant Access
(`AssistantAccessSettingsView`) the This Session list; `\.assistantSession` is `nil` in the Lock
Screen camera, where the row is read only.

The App Intents hold no rules (AGENTS.md, "Siri and Shortcuts"). `TakePhotoIntent` (a delay of
none, 3 or 10 seconds or a custom number up to 60, and an optional lens) opens the app, turns its
parameters into a `PhotoShortcut` and calls `ShortcutInbox.submit(_:)`, which waits for the
outcome. The camera screen runs `CameraModel.serveShortcuts(from:settings:presets:)` while it is shown: the model
waits for the camera to start (at most `ShortcutInbox.startTimeoutSeconds`, following its
observable state, without polling), switches the lens if asked, then takes one photo at once or
starts the self-timer with `.drive(.startTimer(seconds:))`, and reports a `ShortcutOutcome`:
saved and signed or not, or why not. Siri says it (`ShortcutDialog`); nothing about the photo's
content or metadata leaves the model. `SetNightModeIntent` calls `NopeSettings.setNightMode(_:)`
without opening the app. The app registers its `ShortcutInbox` and `NopeSettings` with
`AppDependencyManager`, and `NopeShortcuts` lists the Siri phrases.

The camera screen performs requests one at a time, each in its own child task: a request that
arrives while another runs (for example during a Siri self-timer) waits for it, and if it has
waited `ShortcutInbox.startTimeoutSeconds` it ends with `ShortcutOutcome.busyWithEarlierRequest`
("Photivra Nope Camera is still doing an earlier request. Nothing changed.") rather than claiming the camera
isn't running. Turning the light off and stopping a series (`ShortcutRequest.isInstant`) never
wait: the inbox hands them over at once, alongside the request in progress. Only one camera
screen serves the inbox; a cancelled server ends only its own wait, never the one that replaced
it.

Take Photo also has a count (1 to 50): more than one takes a burst of exactly that many frames
with the burst's own loop (`takeBurst(frames:)`, the same `takeFrames` loop as the shutter's
burst and astro runs), ending with `BurstEnd.countReached`. The other requests follow the same
path: `SwitchLensIntent` (`.selectLens(_:)`, refused with `.lensBusy` while `canChangeLens` is
false), `SetLightIntent` with On or Off (and, out of the Shortcuts app's list since 1.2 but kept
for shortcuts made with them, `TurnOnLightIntent` and `TurnOffLightIntent`)
(`.setLight(isOn:)`, Q's `LightIntent.setTorch(_:)`), and `IntervalShootingIntent`
with Start or Stop (and, kept the same way, `StartIntervalIntent` and `StopIntervalIntent`; issue
#390) (`.startInterval(_:)` with an optional interval, count and duration in
minutes; a duration makes the series stop after that time, `IntervalShortcut`; and
`.stopInterval`, the `ManualControlIntent` values the Interval drive mode sends; Manual Tools, called Pro Tools
in 1.0.0, no longer starts a series).
`TakeBracketIntent` is a separate action from Take Photo, because a bracket and a burst are
different captures with different limits: it asks for 3, 5 or 7 frames, a step of 1/3, 2/3,
1 or 2 stops and an order (Darkest First by default; `BracketShortcut` moves any value to the
nearest of the app's `DriveOptions.exposureBracketFrameCounts` and `DriveOptions.exposureBracketSteps`, `BracketShortcut.offered(by:)`), checks the lens with
`ManualControlsModel.canBracket(_:)` (the same limits as the drive strip's bracket), waits up to two seconds for the camera's first exposure
reading, and takes it once with `capture(onceBracket:)` through the same bracket path
(`ManualControlsModel.bracketFrames(once:)`, planned around the last reading in full auto or the
manual ISO and shutter where set). The person's bracket setting and manual controls don't
change.

Settings actions (Shortcuts only, no Siri phrases): `SetFocusRangeIntent` (No Limit, Close-Up or
Far Focus in one action, because the camera has one autofocus range restriction, so the two
limits exclude each other), `SetPhotoSizeIntent` (Standard or Largest for a lens, or the lens
in use) and `ApplyPresetIntent` (see "Settings presets") open the app and go through the inbox: `.setFocusRange(_:)` sends Q's
`AutoControlIntent` values on a lens that supports them, and `.setPhotoSize(_:)` stores the
choice with `NopeSettings.setPhotoSize(_:for:)`, which the model can do because the app passes
its settings to `serveShortcuts(from:settings:presets:)`; the app then applies the new size as it does
from Settings. `SetFastShutterIntent` and `SetFaceDetectionIntent` change only stored settings
(`NopeSettings.setFastShutter(_:)`, `setFollowsFaces(_:)`), as `SetNightModeIntent` does, so they
run without opening the app. None of them changes a manual value. App Shortcuts allows ten per
app, all used by capture and eyes-free actions (photo, bracket, open, lens, light, interval and
night mode), Help, the Light Meter and Start Recording (in Quick Start's place since 1.3.0, issue #22), so
these settings, which are set rather than used while shooting, are Shortcuts actions that a person can still run by voice through a shortcut they name. Requests that need the
camera open the app, because the camera, the light and a series run only in the foreground
(AGENTS.md, "Battery"). Turning the light off and stopping a series don't open the app: without
a camera screen serving the inbox (`ShortcutInbox.isServed`) nothing is running, so they end at
once with `ShortcutRequest.outcomeWithoutCameraScreen`. A series started by Siri is the same as
the Interval drive mode's: full auto, or the manual settings while manual controls are on; it
never turns them on. A request never starts while a photo, countdown, burst, series or astro run is
in progress (`ShortcutOutcome.busy`).

Opening a screen: `OpenHelpIntent`, `OpenQuickStartIntent` and `OpenLightMeterIntent` ask the camera
screen through `ScreenRequest` and aren't gated. The Light Meter's request (issue #390) waits until
the ready camera takes it, so it also works when it starts the app. The camera first closes what is
open over it (Settings, Q, a sheet, Compare or the Last Photo viewer) and brightens a dimmed screen;
a countdown, series or burst goes on, as when Q's tile opens the page. A camera without exposure
readings stays as it is, as Q has no tile there. The `LightMeterControl` in Control Center, on the
Lock Screen and on the Action button runs `OpenLightMeterControlIntent`, an `OpenIntent` compiled into the
app and the control extension (`App/Shared`), as Apple requires for a control that opens the app; it
runs in the app and makes the same request through `LightMeterControlActions`. On a locked device it
asks to unlock (`authenticationPolicy`): the Lock Screen camera can't be opened at the meter, for the
reason below.

The "Open nope. in Video" control (`VideoControl`, issue #22) is built the same way:
`OpenVideoControlIntent` makes the request `ScreenRequest.wantsVideo`, which the ready camera takes
(`FollowsVideoRequest`). It changes the camera to Video and never starts a recording, so a press in a
pocket records nothing; with the camera set to Photo Only an alert says where to change that.

Siri on a locked device: the app's intents can't take a photo without unlocking. A request that
opens the app needs the device unlocked (iOS asks first), and the camera only runs in the
foreground. The Lock Screen capture extension can't serve requests either: Apple documents that
the system launches it only from a control in Control Center, on the Lock Screen or on the
Action button ("Creating a camera experience for the Lock Screen", LockedCameraCapture), that it
can't read or write the App Group container, and that its container is erased when it is
suspended, so no request can reach it from the app's process. `CameraCaptureIntent` passes only
an `appContext` the app or extension wrote earlier, not a per-launch request. The "Open the
camera in nope." phrase runs `OpenCameraIntent`, the `CameraCaptureIntent` the control runs;
whether Siri opens the capture extension from it on a locked device isn't documented, so it is
a device check (docs/TESTING.md).

`OpenCameraIntent` is a `CameraCaptureIntent`, compiled into the app, the capture extension and
the control extension (`App/Shared`), as Apple requires. The `NopeControls` extension offers it
as the "Open nope." control for Control Center, the Lock Screen and the Action button. On a
locked device the system opens `NopeCaptureExtension`, which runs the same `CameraModel` and
`PhotoSaver` as the app (RAW, the allowlist and read-back, a signature per photo, add-only
saving). It sees only its own container (not the App Group's), so it starts from the copy of the
person's settings in `OpenCameraIntent`'s app context (see "Shared settings" below), and offers no
button that opens another app; it has no location reader and no storage and battery warnings
(their system reader uses API that extensions can't use). It links `NopeViewfinder` for the
viewfinder, with the standard placeholder (the app's Debug UI-test pictures stay in the app), and
reads the level's motion from `MotionGravitySource` in `NopeCapture`.

### Live Activity (issue #64)

iOS shows an app's Live Activity only while the app isn't on screen, and the camera stops when the
app leaves the foreground, so the activity shows status, not shooting: a paused interval series
or astro run (no photos are taken or counted while it is paused; it continues when the app is
opened again; Stop ends it), frames still being saved
after a burst, a cancelled self-timer, and how each run ended, with whether the saved photos are
signed. It is off by default (`NopeSettings.showsLiveActivity`).

`LiveActivityCoordinator` (`NopeCore`) holds the rules. `CameraModel.liveActivityContent(...)`
turns the model's state into a `LiveActivityContent` (kind, phase, counts, countdown end, signing,
night mode, and for an interval series that stops after a time its start and end, `seriesTime`,
which the system counts down and fills the progress bar by, without updates) and `liveActivityOutcome(after:)` into the final content. The coordinator follows the
model with Observation (`observe(_:)`, no polling) and calls a `LiveActivityPresenting`, which the
app implements with ActivityKit (`SystemLiveActivities`): an activity can only be started in the
foreground, so it starts when the run starts while the app is active (`isActive`, scene phase
`active`); the content counts an inactive app (Control Center or a system alert over it) as in the
foreground (`isInForeground`, any phase but `background`), since the camera keeps taking photos
then; while the app is in the foreground a change of the
counts alone is sent at most every 30 seconds, measured on the monotonic clock (issue #125), and
phase changes and the content at the moment the app leaves are sent at once; countdowns and a
timed series' time are drawn by the system from their dates, so when the system says the device's
clock changed (`NSSystemClockDidChange`) the coordinator sends content with dates again at once
(`clockChanged(_:)`), worked out from the monotonic clock. Updates
are local only: no push type, no push token, no network. The coordinator also asks iOS for time to
finish saving (`BackgroundTimeRequesting`, `UIApplication.beginBackgroundTask`) while photos are
still being taken or saved out of the foreground. When the app leaves the foreground the camera
screen cancels a running self-timer, since the camera can't take its photo then. Each start and
update carries a stale date (`LiveActivityContent.staleDate(sentAt:nextChange:leftScreenAt:)`,
issue #150): 30 seconds after the next expected update or change while a run is going, 30
seconds after the end of a countdown or of a paused series that stops after a time, 60 seconds
after each update while saving, and 10 minutes after the app left the screen while otherwise
paused; an ended activity has none. After it, the activity
shows a warning triangle with "May be out of date", the last count it knew and no Stop button.

The activity's layouts (Lock Screen and Dynamic Island) are in the `NopeControls` widget
extension, the app's one WidgetKit extension: a Live Activity is drawn by a widget extension, and
the control and the activity fit one `WidgetBundle`, so no second extension, privacy manifest or
binary is needed. `NopeControls` links `NopeCore` for `LiveActivityContent`, which is the
activity's content state, and the views (`App/Shared/SeriesActivity.swift`) are compiled into the
app too, for a Debug gallery that the UI tests audit (`-NopeLiveActivityGallery`). The Stop button
runs `StopSeriesIntent`, a `LiveActivityIntent`, which the system runs in the app's process; it
calls `LiveActivityCoordinator.stopSeries(_:)`.

### Shared settings: App Group, controls and the Lock Screen camera (issue #42)

The person's settings live in one place that every target of the app can read: the
`UserDefaults` of the App Group `$(NOPE_APP_GROUP_IDENTIFIER)` (`group.$(NOPE_BUNDLE_IDENTIFIER)`,
`Config/Base.xcconfig`). The app (`App/NopeApp.entitlements`) and `NopeControls`
(`App/NopeControls.entitlements`) request it; each reads the name from its Info.plist key
`NopeAppGroupIdentifier` (`App/NopeApp-Info.plist`, `App/NopeControls/Info.plist`).

```
 app: NopeSettings ──┐                               ┌── NopeControls: NightModeControl
                     ├──▶ App Group UserDefaults ◀───┤     (value provider, SetNightModeControlIntent)
 SharedSettingsSync ─┘                               │
        ▲ │ Darwin notification "<group>.settings-changed" (posted by the writer, heard by all)
        │ ▼
 app ── makeSnapshot() ──▶ OpenCameraIntent.updateAppContext ──▶ NopeCaptureExtension: apply(_:)
```

- **`NopeCore` API** (`SharedSettings.swift`, `NopeSettingsSnapshot.swift`):
  `SharedSettingsStore` (`groupIdentifier(infoDictionary:)`, `defaults(groupIdentifier:)`,
  `migrate(from:domainName:to:)`, `changeSignalName(groupIdentifier:)`, `isSettingsKey(_:)`);
  `SettingsChangeSignaling` and `DarwinSettingsChangeSignal`; `SharedSettingsSync`;
  `NopeSettings.reload()`, `makeSnapshot()` and `apply(_:)`; `NopeSettingsSnapshot`; the Lock
  Screen camera's copy (`LockScreenCopyStatus.swift`, issue #134): `LockScreenCopyHandOff`,
  `LockScreenCopyOutcome`, `LockScreenCopyStatus`, `LockScreenSettingsCopy` and
  `NopeSettings.applyLockScreenCopy(_:)`. The app-side glue for every target is
  `App/Shared/SharedSettings.swift` (`SharedSettings.store()`, `appStore()`, `changeSignal`,
  `publishToLockScreenCamera(_:)`, `SystemLockScreenCopyHandOff`) and `NopeControlKind`.
- **Moving old settings.** The app's first launch with the App Group copies every
  `NopeSettings.` key from its standard `UserDefaults` once (`migrate`), keeping any value a
  control already wrote. Extensions never migrate: their own stores are empty.
- **Changes between processes, without polling.** `SharedSettingsSync` posts the Darwin
  notification whenever this process writes the store (`UserDefaults.didChangeNotification`, which
  is posted only for this process's writes, before the setter returns), and calls
  `NopeSettings.reload()` when it hears one, assigning only the values that changed. The app also
  reloads when it returns to the foreground, for a notification sent while it was suspended. After
  a change the app refreshes the Night Mode control (`ControlCenter.reloadControls(ofKind:)`) and
  hands the settings to the Lock Screen camera.
- **The Night Mode control** (`NightModeControl`, a `ControlWidgetToggle`) reads
  `NopeSettings.isNightModeOn` from the App Group in its value provider and sets it with
  `SetNightModeControlIntent` (a `SetValueIntent`, hidden from Shortcuts), which then posts the
  signal and updates the Lock Screen camera's copy.
- **The Lock Screen camera can't open the App Group** (Apple: a capture extension "can't read from
  or write to the App Group's shared container"). The app hands it a copy of the settings through
  `OpenCameraIntent.updateAppContext(_:)` at launch and after every change, and again when the app
  returns to the foreground (`LockScreenCopyStatus`, issue #134). After a hand-off that wasn't received it
  tries again by itself after each wait in `TimingConfig.lockScreenCopyRetryDelays` (5 s, 20 s, 60 s,
  120 s), then stops: iOS can refuse a hand-off for a while and accept the same one later. The copy is a `NopeSettingsSnapshot` (every
  `NopeSettings.` key, and of the video settings those this camera uses that differ from the factory
  settings; `makeLockScreenSnapshot()`; its keys have `.` in place of `NopeSettings.`) in a `LockScreenSettingsCopy`: its values compressed with zlib, with their
  length and a checksum, so a damaged copy is refused; a test keeps the longest copy at most
  3,584 of the 4,096 bytes Apple allows for `appContext`, and a copy over Apple's limit is never
  sent. Up to 1.2 the test allowed 2,048, but it left out moved overlays and counted the interval
  settings too short; with both at their longest, the copy is 2,352 to 2,421 bytes (median 2,385,
  625 readings, four lenses with photo sizes), and 3,039 to 3,091 with 1.3.0's settings
  (eight launches), so the 3,072 the test allowed for a while was too little. Every hand-off is
  read back and compared (`LockScreenCopyOutcome`), one at a time, the newest deciding. When the
  read-back shows the change didn't arrive, Settings shows a notice with Try Again
  (`LockScreenCopyNotice`); a hand-off that can't be read back shows nothing. The extension shows
  black until it has applied its copy (`NopeSettings.applyLockScreenCopy(_:)`), so it never
  starts in the wrong mode; with no copy, or one that can't be read, it uses the first-launch
  settings (every optional detail removed, signing off), and no older value stays. Its own
  changes last until it closes.
- **Other targets.** A widget extension joins the same App Group (an entitlement and the
  Info.plist key) and uses `SharedSettings.store()` and `changeSignal`. The Live Activity needs no
  settings of its own: night mode travels in its content state. The Apple Watch app reads no
  settings: it can't share an App Group with the iPhone (each device has its own containers), and
  it exchanges only commands, the camera's status and results with the iPhone over
  WatchConnectivity ("Apple Watch remote shutter"
  below).

- **Settings of an app built on the package.** `AppSetting` declares one, and `NopeSettings` reads,
  changes and resets it (`value(of:)`, `setValue(_:of:)`, `resetValue(of:)`). With the scope
  `.withSettings` its key is under `NopeSettings.app.`, so presets, Factory Defaults and the Lock
  Screen camera's copy hold it like any setting; with `.onItsOwn` it is under `NopeApp.` and nothing
  else holds it. `StoredDataUpdate` changes an app's stored data once per device when a new version
  needs it. Photivra Nope Camera uses neither. [STORED-DATA.md](STORED-DATA.md) is the guide, and lists
  every stored key.

### Settings presets (issue #72)

A preset is a named snapshot of every setting, applied all at once when the person chooses it.
Nothing applies a preset on its own: the app never changes the person's settings by itself.

- **What a preset holds** (`SettingsPreset`): a `NopeSettingsSnapshot` of every stored
  `NopeSettings` key (formats, file options, pairing, privacy, signing, location, mirroring,
  overlays, flash, night mode and anything added later) and a `CameraSetup` with the camera's own
  state, which the app doesn't remember between launches: the lens, the manual exposure values,
  Close-Up, the drive mode, the bracket, the interval series (with Stop After and its time; an
  older preset reads as a number of photos) and the astro helper. Left out on
  purpose, because they belong to one moment: the torch being on (the light always starts off),
  a tapped focus point and the locks, the magnifier, clean view while open, and the comparison
  shot.
- **Every setting is covered by construction.** The settings part copies every key with the
  `NopeSettings.` prefix, so a setting added later is in every preset saved after it exists. Tests
  fail when a `NopeSettings` property, a `CameraSetup` value or a `ManualSettings` value isn't
  saved and restored (or, for the locks, listed as left out).
- **Versioned, forward-compatible encoding.** Each preset records `SettingsPreset.encodingVersion`;
  only its identifier, name and settings are required, and every camera value is optional when
  read. A setting missing from an older preset gets its default when the preset is applied
  (`NopeSettings.apply(_:)` removes keys the snapshot doesn't have); a choice a later version adds
  is read as the default. One damaged preset is skipped without hiding the others.
- **Applying** (`SettingsPresets.apply(_:camera:location:keepsPrivacySettings:)`): the snapshot replaces the
  settings, then `CameraModel.applyCameraSetup(_:manualControlsOn:)` sets the camera through the
  same intents as the interface, so every lens rule still applies. Factory Defaults is an empty
  snapshot and `CameraSetup.factory`; saved presets are kept. Location is never turned on by the
  snapshot: it is turned off and then on again through `LocationTagging.turnOn(in:)`, which asks
  for access and leaves it off with `PresetNotice.locationNotAllowed` if access isn't allowed.
  Other notices: no matching lens, values moved into the lens's range, camera not on yet, camera
  busy (a countdown, burst, series or astro run; nothing changes), unreadable preset. The last
  apply can be undone (`undo(camera:location:)`), which is why applying needs no confirmation.
- **Storage.** The list is JSON under `NopePresets.saved` in the same store as the settings (the
  App Group's `UserDefaults`). The key doesn't have the `NopeSettings.` prefix, so presets aren't
  part of a settings snapshot or the Lock Screen camera's copy, which doesn't offer presets.
  Applying writes the settings store, so `SharedSettingsSync` posts the change signal and the app
  hands the new settings to the Lock Screen camera as after any other change.
- **Interface.** `PresetsScreen` (a native `List`) opens from the first row of Settings and from
  the Presets tile in Q (`PresetsSheet`, a sheet so night mode stays red): Factory Defaults and
  the saved presets, each applied with one tap; the result, its notices and Undo; Save Current
  Settings (`PresetNameScreen`); and for each saved preset a More menu with Rename (the Rename
  Preset page) and Delete, which asks first; the same two are swipe and VoiceOver actions.
- **Shortcuts.** `ApplyPresetIntent` (a Shortcuts action with no Siri phrase; every App Shortcut
  slot is used) picks a `PresetEntity` (Factory Defaults, then the saved presets, from
  `PresetQuery` over the app's `SettingsPresets`, registered with `AppDependencyManager`). It
  opens the app and sends `ShortcutRequest.applyPreset(_:)` through the inbox; the model waits for
  the camera, then calls the same `SettingsPresets.apply(_:camera:location:keepsPrivacySettings:)` (a camera that
  can't start leaves the camera values unchanged, `PresetNotice.cameraNotReady`). The outcome,
  `ShortcutOutcome.presetApplied(_:)`, `.busy` or `.presetUnavailable`, becomes one spoken
  sentence: which preset, whether everything applied as saved, and that Presets can undo it,
  because the apply leaves the same Undo in the Presets list. A preset never turns the light on.

### Apple Watch remote shutter (issue #63)

The watch app takes no photos and runs no timer. `WatchRemote` (in `NopeCore`, built for
watchOS too) sends `WatchCommand` values (status, take a photo after none, 3 or 10 seconds,
cancel the timer) and shows the `PhoneUpdate` the phone sends back: the camera's `WatchStatus`
(ready, counting down, busy, or why it isn't available) and, when a photo ends, its
`WatchResult` (saved and signed or not, or why not). `WatchMessageCoding` encodes both as JSON
with a protocol version; a message of another version is answered with "not understood"
instead of guessed at. Only commands and short status cross the link, never image data or
metadata, so the watch shows no preview.

On the iPhone, `PhoneWatchSession` (in `NopeWatchLink`) is the WatchConnectivity adapter: it only
carries bytes (`WCSession.sendMessageData`, through `SystemWatchSession`). While the camera screen is shown it runs a
`WatchCommandServer`, which answers each command. A photo goes through the same
`ShortcutInbox` as a Siri request, so the camera screen takes it with its own intents and a delay
runs the camera's self-timer (`.drive(.startTimer(seconds:))`). A photo is asked for only while
`CameraModel.watchStatus` is `ready`; otherwise the watch hears why at once and nothing is taken
later. The server follows `watchStatus` with Observation and sends each change while the watch
app is reachable; a result the watch missed comes with its next reply. While no camera screen is
shown (the app in the background, or launched in the background by a watch message), the reply
says the camera isn't running.

In Video (issue #22) the same link carries two more commands, start and stop recording, and status
values for ready, starting, recording and saving. The phone sends when the recording started, as time
already elapsed, and the watch counts on from there, so no message is sent each second. A recording's
`WatchResult` holds its length and how it was signed. The person's Watch Haptics travel with the
events they belong to, and the watch plays the system pattern; Try on Apple Watch sends one pattern
(`WatchHapticTrial`), and only while the watch app is reachable.

On the watch, `WatchSessionLink` (in `NopeWatchLink`) is the WatchConnectivity adapter, and `RemoteShutterView` the
only screen: the status and result lines (symbol and words; teal for a verified fact, amber for a
warning), the shutter or Cancel Timer, and the delay as a pushed list. Haptics confirm the
shutter, each countdown second and the result; VoiceOver announces the countdown and the
result. The watch app has no entitlements; WatchConnectivity needs none. It needs none of the person's settings, so
it has no App Group and is sent no `NopeSettingsSnapshot`.

Both links talk to the system through the `WatchConnectivitySession` protocol; `SystemWatchSession`
is `WCSession.default`, and the tests join the two links over a fake session pair. An app built on
the package adds its own typed messages beside the package's (decision 200): each link has
`appMessages` (`WatchAppMessages` in `NopeCore`), where the app registers a handler per
`WatchAppChannel` and sends requests. An app's message is the package's envelope with one more
key, `{"version":2,"channel":"<identifier>","body":…}`; every message that arrives goes to
`appMessages` first, which answers those with a `channel` key and leaves every other message to
the package's handler, so the package's messages keep their bytes. A channel without a handler
at the receiving end is refused (`WatchMessageError.unknownChannel`), never guessed. This app
registers no channel.

### The viewfinder

`NopeUI` may import only `NopeCore`, Foundation and SwiftUI, and `NopeCapture` may not import UIKit, so the
preview crosses the layers as an opaque `CameraPreviewSource`. The AVFoundation backend's source
is a `CaptureSessionPreviewSource`; `NopeViewfinder`'s `Viewfinder` view turns it into an
`AVCaptureVideoPreviewLayer`, and the app passes it to `CameraScreen(model:settings:viewfinder:)`.
Any other source gets a placeholder: the standard dark gray, or in the app's Debug builds the
UI tests' simulated pictures (`App/NopeApp/DebugTools/SimulatedViewfinderPlaceholder.swift`). The app also
attaches `onCameraCaptureEvent` (AVKit), so the volume buttons and the Camera Control are the
shutter (enabled only while `CameraModel.handlesHardwareButtons`, so the buttons keep their
system behavior otherwise), and `CameraCommands`, so a hardware keyboard's Space bar is. From iOS
26, Apple delivers AirPods (H2 chip) stem clicks to the same handler as primary capture events,
with a system tone, so they reach the same path with no app code (WWDC25 session 253); this is
checked on a device with AirPods Pro 3 only (issue #81, `docs/TESTING.md`).

`CaptureSessionPreviewSource.connect(_:)` attaches the session to the app's preview layer and
keeps the preview and photos upright with `AVCaptureDevice.RotationCoordinator`
(`PreviewRotation`): the preview angle follows the interface, and the capture angle, applied to
the photo output's connection before each photo, follows gravity. The photo output records the
angle as the Exif orientation and doesn't rotate pixels (`AVCaptureSession.h`,
`videoRotationAngle`), so it becomes the Orientation tag, a locked metadata item.

### Viewfinder overlays

Guides and live aids drawn over the picture (issues #40, #47, #51, #52 and #207), each off by default
and each its own switch in `NopeSettings.overlays` (`OverlayOptions`; Settings, "Viewfinder
Overlays"; Grid, Level, Focus Peaking and the readout are also tiles in Q, and the live aids in
Manual Tools).
Nothing they show is written to a photo, stored or logged. Only the histogram, the false-color
legend and the readout take a touch, to be moved (below); every other touch reaches the picture.

- **Grid** (`GridStyle`): rule of thirds, 4 × 4 or a centered square (the golden ratio and
  golden spiral grids were removed in 1.0.0, issue #76). The lines come from `GridGeometry` in
  unit coordinates; `NopeUI` draws them as thin white lines on a dark outline.
- **Level** (`LevelModel`, `LevelTracker`): a horizon bar, a top-down level when the device
  points straight down, or an up level when it points straight up (issue #152), from gravity readings of a `GravitySource`. The app target supplies Core
  Motion device motion (`MotionGravitySource` in `NopeCapture`, no permission needed) through
  `EnvironmentValues.cameraGravitySource`; updates run only while the level is shown. A tap
  (`NopeHaptic.levelReached`, `.alignment`) and a low-priority VoiceOver announcement ("Level")
  mark the moment it becomes level; VoiceOver also reads the tilt as the level's value. When
  they play is decided in `NopeCore` by `LevelTapRule` (once per entry, at least one second
  apart, none for the first reading) and `CameraModel.holdsBackLevelTap` (no tap while a photo
  is taken, during a burst, countdown, interval series or Astro, or with the camera not
  running); `LevelOverlay` adds a sheet over the camera and an inactive app, and only plays it
  (`docs/design/level-haptic.md`).
- **Live analysis** (`LiveViewModel`, `CameraModel.live`, `LiveViewBackend`): focus peaking,
  the histogram with clipping indicators, zebras and false color. `SystemLiveView` adds an `AVCaptureVideoDataOutput`
  only while one of them is shown (`LiveAnalysisNeeds`; in clean view only the
  groups the person keeps there, `CleanViewTools`); Video keeps the output attached (see "Video", "Live aids"). It delivers preview-sized frames with the
  `.photo` preset; at most four a second (two in Low Power Mode or at serious heat, none at
  critical heat, `LiveUpdateRate`) are sampled to about 160 × 120 cells (`LumaSampler`), turned to
  the viewfinder's orientation and analyzed (`Histogram`, `FocusPeakingMap`). The photo output
  and its settings are untouched. Peaking is drawn on the picture itself, so the focus magnifier
  enlarges it with the preview; the grid and level stay on the whole frame. The overlays report
  when they appear and disappear (`LiveViewModel.interfaceDidAppear()`/`interfaceDidDisappear()`);
  the analysis and readout stop only when no copy of them is left, because a layout change can
  replace the overlays with a new copy that has already asked for the same aids.
  `FocusPeakingMap` holds the marked cells of every `FocusPeakingStrength`: a strength is the weakest
  edge ever marked (80, 40 or 20 of 255) and the share of the picture that may be marked (5, 10 or
  20%), chosen on fixed pictures (`FocusPeakingStrengthTests`). So the marks follow a new strength or
  color at once (`LiveViewModel.setFocusPeaking(color:strength:)`, called by `ViewfinderOverlays`).
  The package names the colors (`FocusPeakingColor`); the interface decides how they look
  (`NopeColor.peaking(_:)`) and draws them in magenta in Night Mode, whose red multiply would leave
  green and blue almost black (`FocusPeakingText.drawn(_:isNightMode:)`).
- **Zebras and false color** (issue #207; `docs/design/release-1.1-final.md`, section 12): two
  more needs of the same analysis, `LiveAnalysisNeeds.zebras` and `.falseColor`, measured from
  the same sampled grid at the same rate, so they add no frames and no second output. Like focus
  peaking they are measured whenever their switch is on (`OverlayOptions.showsZebras`,
  `zebraLevel`, `showsFalseColor`), also in full auto, and in clean view while the guides are kept; with both on, only false
  color is measured and drawn. `ExposureBands.swift` holds the one rule: each cell is classified
  by comparing its own brightness with fixed bounds (`ExposureBand.band(forLuma:)`,
  `ZebraLevel.includes(_:)`), never through a table indexed by brightness, and the Clipping zebra
  level and the two clipped bands use the histogram's own thresholds, so all three agree cell for
  cell (`ExposureBandsTests`). `ZebraMap` keeps the cells' brightness, so the stripes follow a
  new Zebra Level at once (`LiveViewModel.zebraLevel`, set by `ViewfinderOverlays`);
  `FalseColorMap` holds each cell's band and the share of each band, which the legend reads to
  VoiceOver. In `NopeUI`, `ExposureAidsLayer` draws them on the picture under focus peaking (inside
  `FocusPeakingLayer`, so the magnifier enlarges them too): zebras as still diagonal stripes in the
  cells at or above the level, false color as a 160 × 120 image (gray by brightness outside the
  bands) scaled with smoothing; in Night Mode and with Differentiate Without Color each band also
  gets a pattern (`ExposurePattern`). The legend (`FalseColorLegend`) is on the picture's edge
  opposite the histogram, or under the picture at accessibility sizes (`LiveAidsPanel`); the
  panel's zebra line (`ZebraLine`) says the level. Nothing about either aid reaches a capture
  request, metadata or a file; their measured cost is in `docs/POWER.md`.
- **Live camera readout** ("stats for nerds"): the values AVFoundation reports
  (`CameraStatsReading`), built from the camera readings' own key-value observations (at most
  four a second) while the readout is shown; no second set of observations and no video. Hidden
  in clean view unless the scopes are kept there (`CameraModel.shownTools(keeping:)`, issue #447).
- **Waveform and vectorscope** (issue #417; `docs/design/waveform.md`): `Waveform` counts the
  same cells into 64 levels for each column of the grid; `LiveAnalysisNeeds.waveform` asks for it.
  With the RGB style (`OverlayOptions.waveformStyle`) or the vectorscope on, and only then
  (`LiveAnalysisNeeds.needsColor`), `LumaSampler` also reads each cell's two color values from the
  frame's color plane and the frame's color standard (`ChromaSamples`, `YCbCrMatrix`); `RGBParade`
  and `Vectorscope` are made from them. A frame with no color plane or no named standard gives
  neither: the standard is never guessed. `WaveformView` and `VectorscopeView` draw them
  (`ScopeMarks` works out the marks) in the aids column, and both can be moved. Reading the color
  plane is not compiled or tried on a device yet.
- **Moving the histogram, legend and readout** (issue #259; `docs/design/release-1.2.md`,
  section 13, decision 171 (b)): each can be dragged, or moved with the
  Move actions, and stays where it is dropped. Where it may stay is decided in `NopeCore` by
  `OverlayPlacement` (inside the picture, a margin from its edges, off every control and other
  overlay; the nearest free place when dropped on one; steps of a tenth of the picture), with no
  sizes of its own, so any interface can use it. The app's `MovableOverlayFrames` lets an overlay
  still in its own row make way for a moved one, where there is room. The places are `OverlayOptions.places`
  (`OverlayPlaces`): each overlay's center as fractions of the picture from its leading and top
  edges, per `OverlayLayout` (stacked upright, stacked sideways, column), stored under one key
  and so in presets and the Lock Screen camera's snapshot. A preset saved before 1.2.0 holds no
  places and leaves them as they are; Factory Defaults clears them. In `NopeUI`,
  `PictureOverlay`'s aids row keeps a slot for each overlay left where the app puts it, and
  `MovableOverlaysLayer` draws all three over the rows, on their slots or at their places
  (`MovableOverlayFrames`, in `App/NopeUI/Logic/`).

```
 NopeUI ViewfinderOverlays ── setNeeds / setShowsStats ──▶ CameraModel.live (LiveViewModel)
                                                             │
 LiveViewBackend.setFrameAnalysis / setStatsReadingsEnabled ◀┘   frameAnalyses, statsReadings ──▶ analysis, stats
   └─ SystemLiveView: video data output (only while needed) ─▶ LumaSampler ─▶ FrameAnalysis
                      camera readings' observations (while shown) ─▶ CameraStatsReading
```

### Camera layout

The camera screen follows the 1.0.0 design, direction B ([`design/BUILD-SPEC.md`](design/BUILD-SPEC.md),
3.1, 3.11 and 3.12; issue #74), which replaced the 0.3.0 layout of issue #68. `CameraLayout`
chooses the arrangement from the space and the text size:

- **iPhone (stacked):** a status line (the format status leading, the state pills trailing; no
  Settings button), the whole 4:3 picture with the manual readouts and the selected drive mode's
  card on its lower edge, the lens row (the Manual Controls button, the lenses, Switch Camera),
  the drive strip (Single, Timer, Burst, Interval and, where offered, Astro), and the shutter row
  (last photo, shutter, Q). Q opens the quick menu (`QuickPanel`, or `QuickMenuList` at
  accessibility sizes), whose foot holds Hide Controls and Settings. When the bands don't fit below the picture, as
  on a 4.7-inch iPhone, they overlay its bottom on a dark backing. The app target keeps the
  iPhone interface in portrait (`AppDelegate`, `application(_:supportedInterfaceOrientationsFor:)`)
  and tells `NopeUI` which way up the phone is (`EnvironmentValues.cameraUprightRotation`, from
  `UIDevice.orientation`); icons and text blocks turn upright as units (`UprightUnit`), and the
  format status, pills and warnings move to the picture's upper edge. While Settings or another sheet is
  open, the app lets the interface rotate (`EnvironmentValues.cameraPresentsSheet`). It turns the
  window only once the sheet has finished opening or closing, because iOS takes back a turn made
  during that, and it opens the sheet the way the camera's controls are turned, which also holds with
  the iPhone lying flat. The camera isn't drawn while its window lies on its side
  (`EnvironmentValues.hidesCameraInSidewaysWindow`).
- **iPad, or any window wider than tall (column):** the interface rotates; the picture sits
  beside a trailing column (Settings, the lenses and Manual Controls at the top, Q above the
  shutter and the last photo below it) with the shutter centered, the drive strip on the
  picture's lower edge, and Settings and the format details open as popovers. The column's halves above and below the shutter share its height, and the upper one
  scrolls if its buttons don't fit, so nothing passes under the shutter in a short window. In a
  reduced window the camera shows the multitasking pause.
- **Accessibility text sizes (scrolling), in every window:** the iPhone bands in a scroll view
  with a shorter picture (landscape in a wide window) and the enlarged manual controls list. The
  column isn't used at these sizes: it has no room for that list, and offered only the Manual
  Tools button. `CameraScreen` draws the viewfinder outside the scroll view, so the scroll view
  reports its frame with the picture's (`ViewfinderAnchors.clip`) and the viewfinder is masked
  to it (`ViewfinderAnchors.visibleFrame(of:in:)`): it never runs into the pinned shutter row or
  past the top when the picture scrolls.
- **Foldable iPhone (iPhone Duo):** the rule reads the window's size classes, not the device
  model. The outer display (466 × 678 points, compact width and regular height, with the status
  bar in a trailing strip) is an iPhone window: stacked, kept in portrait, with upright icons;
  its bands overlay the picture's bottom, as on a 4.7-inch iPhone. The unfolded inner display
  (951 × 669 points held like a book, 669 × 951 turned) is regular in both size classes, and the
  system rotates it with the device whatever the app asks, so it is treated like an iPad window:
  the column beside the 4:3 picture (scrolling at accessibility sizes),
  and nothing turns as an upright unit (`CameraLayout.isRegularSize(horizontal:vertical:)`,
  `UprightRotation.inWindow(isRegularSize:)`, applied by `CameraScreen`). The app delegate allows
  every orientation for such a window, never forces it back to portrait when a sheet closes, and
  asks UIKit again when the size classes change (`FollowsWindowSizeClasses`), so a phone folded
  while on its side returns the outer display to portrait. Folding or unfolding changes only the
  layout: the dial, Q, sheets and runs (self-timer, interval, astro) are state in the
  model or in `CameraReadyView` and carry over.
  Settings and the format details stay sheets on the unfolded display: their popovers are offered
  on iPad only (`offersPopovers`, which the app sets from the kind of device).

Three registries let later features add to the camera without touching the layout:
`QuickControls.builders` (Q's tiles: buttons, switches or native menus), `StatePills.builders`
(pills for settings not at their defaults, at most three then "+n") and
`CameraWarnings.builders` (persistent amber chips, such as "Not Signed"). Feedback has three
tiers: a good save is quiet (the last-photo slot with a teal seal, a light haptic and a
low-priority VoiceOver announcement); anything that changes what the photo is stays as an amber
chip; a failed capture or save is a banner that stays until dismissed or the next good save,
takes VoiceOver focus and offers one action (Try Again or Open Settings, through
`EnvironmentValues.openAppSettings`).

### From capture to Photos

```
 CameraModel.capture ── MetadataPlan(saveSettings.metadata) ──► CaptureRequest
   │
   ▼
 AVFoundationCaptureBackend / SystemCaptureHardware
   │  AVCapturePhoto.fileDataRepresentation(with: MetadataCustomizer)
   │    replacementMetadata(for:) = MetadataPlan.properties(for:from:)   (built from the allowlist)
   │  RAW only: the system's own DNG is flattened once to copy its RAW image data (reference)
   ▼
 SaveQueue (NopeCore, single photos; issue #129): saved one at a time, in capture order, and
   │  each result reported in that order
   ▼
 PhotoSaver (NopeCore)
   1. files: the DNG, plus HEIF/JPEG from RAWDeveloper (NopeDevelop), as SaveSettings.formats
      say; a lens without RAW gives its processed fallback file; then, with Lens Correction
      Instructions on, the camera's own `OpcodeList3` in the DNG (DNGLensCorrectionWriting:
      RAWDeveloper, NopeDevelop; docs/PRIVACY.md); then, with a picture style in
      use, the style's develop settings in the DNG (DNGLookWriting: RAWDeveloper, NopeDevelop;
      issue #362); then the DNG's preview
      (DNGPreviewing: DNGPreviewWriter, NopeDevelop; issue #131), made from its own RAW data and
      added in a SubIFDs directory, checked by the read-back below; a DNG whose preview fails it
      is checked and saved as the camera wrote it
   2. read-back of every file: ImageIOReadBack = MetadataFileReader (every tag, block and XMP
      property) + ImageIO's keys; MetadataVerifier against MetadataPlan.allowlist(for:signed:developSettings:);
      for the DNG, its RAW image data must equal the reference. Any violation: nothing is saved
   3. PhotoSigning (ContentCredentialsSigner, NopeSigning) when signing is on; each signed file
      is read back the same way, and one that fails is replaced by its unsigned file, with
      "not signed" and the reason in the status
   4. PhotoKitLibrary (NopeCapture): add-only access, one PHAssetCreationRequest per asset;
      every file is its own asset, unless a copy is paired with the RAW (SaveSettings.rawPairing):
      then the pair's HEIF (or JPEG) is `.photo` (from memory), which Photos shows, and its DNG
      `.alternatePhoto` (from a file, moved into Photos: PhotoKit rejects an alternate added from
      memory with error 3300)
   5. in memory, for the interface: SavedPhoto.thumbnail (PhotoThumbnailing: ImageIOThumbnailer,
      NopeDevelop) and SavedPhoto.details (PhotoDetails, built from each file's read-back, the
      plan, the signer's ContentCredentialsSummary and SaveTimings)
```

**Last photo and its details (issues #36, #53).** The read-back already holds every tag; the
TIFF reader also records each numeric tag's values (`MetadataInventory.Tag.values`, at most 16,
never for offset tags), and `ImageIOReadBack` reports ImageIO's pixel size and bit depth
(`ImageProperties`). `PhotoDetails` turns these into plain facts; it estimates nothing, so a
value the file doesn't hold is left out. `PhotoSaver` and `CameraModel` time each step with an
injected monotonic clock (`ContinuousClock`), so tests use a scripted one. The camera screen
shows the thumbnail in the last-photo slot: a tap opens the Photos app (through
`EnvironmentValues.openPhotosApp`) or the Last Photo viewer, as `NopeSettings.lastPhotoOpens`
chooses (issue #263). With Viewer, its accessibility actions offer Open in Photos and Photo
Details; with Photos, touch and hold and the action Open Viewer open the viewer.

**Last video and its details (issue #22).** `RecordingSaver` reads a video's first frame through
`MoviePictures` (a `MovieFrameReading`, which `SystemMovieFrameReader` implements, and the photo
previewer) after the read-back and before signing, builds `VideoDetails` from the same read-back,
and returns both as `SavedRecording.contents`. `CameraModel` keeps the video as a `SavedPhoto` with
`video` and `videoDetails` in `sessionPhotos`, among the photos; `VideoModel.state` holds no
picture. `VideoFacts` (`App/NopeUI/Logic/`) works out the rows that `VideoDetailsSheet` and the
viewer show.

**Last Photo viewer (docs/design/BUILD-SPEC.md, 3.14).** `PhotoViewer.swift` presents
`PhotoViewerScreen` in a full-screen cover while `CameraModel.isViewerOpen` is true: the
thumbnail sends `CameraIntent.setViewerOpen(true)`, and closing sends `false`. The model closes
it too, on a hardware shutter press (which then takes no photo) and in the background. The
screen pages through `CameraModel.sessionPhotos`, oldest first, opening on the newest, and
decodes previews with `SessionPhotos.picture(of:maximumPixelSize:)` only for the page shown and
its neighbors. Its rules that draw nothing (the caption, the VoiceOver value, New Photo, the zoom
limit and arithmetic, the fallback's size) are in `PhotoViewerFacts` and `PhotoViewerZoom`, with
unit tests. Photo Details opens the existing `PhotoDetailsSheet` for the photo shown.

What's in This Photo (`docs/design/BUILD-SPEC.md`, 3.15) needs no new reading: `PhotoDetails`
also names the EXIF codes it shows (`ExposureModeValue`, `ExposureProgramValue`,
`MeteringValue`, `RAWCompression`, with the number kept for a code it doesn't name), the lens and
camera names (`LensAndCamera`), a DNG's structure (`RAWStructure`), each written item's value
(`ItemReceipt.value`: text, a `Date`, or a `PhotoLocation`), every entry of each file grouped by
where it lives (`File.entries`, `TagEntry`, built as `MetadataComparison` builds its items),
the developed copies' color space and quality, how Photos pairs a RAW and a copy
(`PhotosPairing`), whether the Color Space Tags were written, and what the camera reported
(`CaptureReport`: shutter, ISO and lens, shown only where the files don't hold them).
`NopeUI` decodes nothing; it formats these values and hides identifying ones until asked.

**RAW clipping (issue #53).** The saved DNG's RAW data is lossless-JPEG compressed, and the app
has no decoder for it (and adds none: byte-level parsing would need fuzzing). Instead the capture
adapter counts the photo's own uncompressed Bayer buffer (`AVCapturePhoto.pixelBuffer`) at
capture time: `RAWClippingMeter` (NopeCapture) reads every 16-bit sample of the active area once
into a histogram per position of the 2 × 2 color filter pattern, takes the size, active area, bit
depth and black and white levels from the read-back of the camera's own DNG of the same photo,
and gives `RAWClippingResult` (NopeCore): per-color counts of photosites within 0.5% of the white
level or above, and within 0.5% of the black level or below. It reads the four 14-bit Bayer
formats and 16-bit versatile Bayer (with its pattern attachment); it accepts the buffer's values
as they are, or shifted up by the difference in bit depth when every value's low bits are zero,
and otherwise reports why it didn't measure (`RAWClippingFailure`). The result travels with
`CapturedPhoto.rawClipping` into `PhotoDetails.rawClipping`; only the counts are kept.

**Why the DNG's metadata is written by AVFoundation.** ImageIO can't write DNG: on macOS 27 and
the iOS 27 Simulator, `CGImageDestinationCopyTypeIdentifiers()` doesn't list
`com.adobe.raw-image`, and `CGImageDestinationCreateWithData` returns `nil` for it (asserted by
`ImageIOReadBackTests.imageIOCantWriteDNG`; to be confirmed on a device), so `CGImageDestinationCopyImageSource`
(which `CGImageDestination.h` describes as a lossless copy that "will not modify" the image data)
isn't available for DNG. AVFoundation's own path is documented for this:
`AVCapturePhotoFileDataRepresentationCustomizer.replacementMetadata(for:)` in
`AVCapturePhotoOutput.h` returns "a dictionary of keys and values from
<ImageIO/CGImageProperties.h> … To replace metadata, pass a replacement dictionary." AVFoundation
then flattens the in-memory photo itself, so the app never re-encodes or touches the sensor data,
and never edits file bytes (AGENTS.md, "remove metadata through system APIs"). The read-back
proves the result: every tag of the saved DNG must be on the allowlist, and its RAW image data
(IFD0's tiles or strips) must equal the data of the system's own DNG. Whether AVFoundation adds
anything beyond the replacement dictionary is a device check (docs/TESTING.md).

**HEIF and JPEG** developed from the RAW are written with `CGImageDestinationAddImage` from a
rendered image that carries no metadata, with only the allowlisted property dictionary, and no
embedded thumbnail. ImageIO adds a few things that describe the image (resolution, color space,
for HEIF a mirrored XMP packet for dates, name and copyright, and for JPEG an empty IPTC record);
each is on the allowlist only where it holds nothing beyond what the switches allow
(docs/PRIVACY.md).

Photos go from memory to Photos (`addResource(with:data:options:)`) and never linger on disk.
There are two exceptions (`PhotoKitMapping.Resource.addsFromFile`): a JPEG, which Photos rewrites
when it comes from memory (docs/TESTING.md, "JPEGs are added from a file"), and the alternate
of a RAW pair, which PhotoKit accepts only from a file. `ResourceStaging` writes each under a random name in
the temporary directory, Photos moves it into the library (`shouldMoveFile`), and anything left
is deleted as soon as the change ends (docs/TESTING.md, "RAW pairs not saved (PhotoKit error
3300)"). The file is protected until the first unlock after the device starts
(`completeFileProtectionUntilFirstUserAuthentication`, `ResourceStaging.protection`): Apple's
complete protection makes a file unwritable and unreadable while the device is locked, which
would split every pair the Lock Screen camera takes, or that finishes saving after the screen
locks, into two photos, and keep a JPEG from being saved. If a JPEG can't be staged, nothing is
saved and the app says so.

### Video (issue #22)

`CameraModel.video` (`VideoModel`) holds the mode, the settings, the plan and the recording's
state; an interface sends `CameraIntent.video` and reads them. `VideoPlan` works out one recording
from the person's settings, the lens and the storage; the camera is configured with it, the format
line shows it, and the file is made with it.

```
 CameraModel ── VideoRequest(lens, plan) ──► VideoCaptureBackend
   │                                          AVFoundationCaptureBackend / SystemVideo
   │                                          (AVCaptureMovieFileOutput, a temporary folder or a drive)
   ▼
 recordingFinished(RecordedMovie) ──► RecordingSaver (NopeCore)
   1. MovieReader reads every box of the file; MovieAllowlist, from the recording's
      MovieMetadataPlan, says what may be there
   2. anything else, or a timecode to add: MovieRewriting (SystemMovieRewriter) copies the same
      samples into a new file, which is read back in the same way
      with a LUT in use, an HEVC recording is copied through it first (below)
   3. RecordingSigning (ContentCredentialsSigner) when signing is on: a signed copy of the
      checked file is written beside it and read back; the file that isn't used is deleted
   4. MovieLibrary (PhotoKitMovieLibrary) moves the file into Photos, add-only, named by ClipName;
      on an external drive the file stays there and gets its name
   5. any other failure: nothing is saved, the files are deleted and the reason is shown
```

`MovieMetadataPlan` is made when a recording starts, from the person's details
(`MetadataSettings`) and the app's `MovieMetadataOptions` (`VideoConfig.metadata(appVersion:)`):
the texts the app writes, the keys of iOS's own items it keeps, and the first frame's
`MovieTimecode`, which the camera screen counts on from with Show Timecode. A recording that needs
only its timecode is saved without it when the copy can't be made (`SavedRecording.isMissingTimecode`).

**Frame rates and drop-frame timecode.** A rate is a `VideoFrameRate`: a whole number, or 23.98, 29.97
or 59.94 kept as the exact fractions 24000/1001, 30000/1001 and 60000/1001, so no duration worked out
from one drifts. `VideoCatalog` offers each where the camera's format has it, `CMTime(frameAt:)` sets the
camera's frame duration, and `ShutterAngle` and Keep Shutter Angle use the exact rate. A time-lapse plays at
24, 25 or 30. In settings and presets a whole rate is stored as the number it always was and the others by
name (`"29.97"`), so stored settings need no update step.

`MovieTimecode` counts 24 frames a second at 23.98 and leaves out no number, so its count falls 3.6 s an
hour behind the clock; Time of Day is right at the start of each recording. At 29.97 and 59.94 it is
drop-frame timecode (SMPTE ST 12-1): the first 2 or 4 numbers of every minute but each tenth are left out,
which keeps Time of Day with the clock. No frame is dropped. It is shown with a semicolon before the frames
(`01:30:15;07`), the timecode track has the drop-frame flag (Apple's Technical Note TN2310), and the
read-back refuses a file whose flag differs.

**Record Run.** `RecordRun` is where the last saved recording ended, as a `MovieTimecode`.
`VideoModel.recordRun` gives a recording its first timecode, and moves on by the frames in the file (its
length times `VideoPlan.fileFrameRate`) once the recording has been saved; one that wasn't saved, or that
started before a reset, doesn't move it. At another frame rate the next recording starts at the next whole
second with no number used. `NopeSettings.recordRun` keeps it on the device, under a key outside the
settings' prefix, so presets, Factory Defaults and the Lock Screen camera's copy hold the choice but not the
count: the Lock Screen camera starts at zero each time it opens, and the app never sees its count.
`FollowsVideoSettings` passes it both ways. While Date and Time Taken is off,
`MovieMetadataOptions.keepsRecordRunWithoutDate` says whether it goes on; in Photivra Nope Camera it
does.

**Dropped frames.** iOS's movie file output reports no dropped frames, so `RecordingSaver` reads the frame
times of the checked file (`MovieReader.frameTimes(in:)`) and `MovieFrameTimes` counts a gap of one and a
half frames or more at the camera's fixed rate. A time-lapse's file has no gaps, so its
`TimeLapseSchedule` counts the slots without a frame (`RecordedMovie.missedFrames`).
`SavedRecording.droppedFrames` is the count, `nil` when the app couldn't tell, and of two files the higher
one (`droppedFramesFile`). An interface shows it above 0 only, and never says that nothing is missing.
Nothing is written into the file. The method isn't checked on a device yet (docs/TESTING.md, "Dropped
frames on a device").

**Pause and resume.** `VideoIntent.pauseRecording` and `resumeRecording` leave one file without a gap.
`RecordingState.paused(elapsed:)` holds the time recorded so far, and `recording(since:)` after a pause
starts earlier by it, so every clock and timecode counts recorded time only. iOS's movie file output pauses
by itself (`pauseRecording()`, `resumeRecording()`); the app's own writer (`LookMovieWriter`) leaves out the
frames and sound of the pause and moves the later ones earlier. `RecordedMovie.pauses` says where the
pauses are, and `MovieFrameTimes` doesn't count the largest gap within half a second of each as dropped
frames, so a frame lost exactly there goes unsaid. `VideoModel` itself counts the time paused, for every kind of
file, and the saved recording's plan carries it (`VideoPlan.timePaused`) to What's in This Video and to the
signed claim, which say that it isn't one unbroken take. `CameraModel.offersRecordingPause` says when an interface
shows the button: never for a time-lapse, nor while `TimingOptions.recordingPauseLimit` is zero. A recording
paused for that long ends with `RecordingEnd.pausedTooLong` and is saved. The Apple Watch gets
`WatchRecording.isPaused`. Not checked on a device yet (docs/TESTING.md, "Pause and resume on a device").

**Slow motion and time-lapse.** Slow motion is only a frame rate: `VideoCatalog` offers 100, 120 and
240 fps where the camera has them, and the file holds every frame at the rate recorded (decision V16).
Some apps slow such files down on their own, so one above `VideoPlan.fastestUsualFrameRate` says how it is
meant to be played (Slow Motion Playback, `VideoSettings.slowMotionPlayback`), in the metadata item Apple
documents for it (`AVMetadataKey.quickTimeMetadataKeyFullFrameRatePlaybackIntent`).

**ProRes RAW.** The format needs one white balance for the whole recording (`VideoPlan.holdsWhiteBalance`).
`WhiteBalanceHold` decides when: on automatic the camera follows the light for a second after Video opens,
the lens changes or Auto is chosen, and then keeps what it measured; `SystemCaptureHardware` also holds it
when a recording starts sooner. `CameraModel.holdsAutomaticWhiteBalance` lets the interface say so.

**Locked exposure and white balance.** With `VideoSettings.locksExposureAndWhiteBalance` on,
`CameraModel.startRecording()` first asks `ManualControlsModel` to hold what the camera sets by itself. It
waits until the camera has finished adjusting, for `TimingOptions.recordingLockSettleTime` at most
(`ManualCaptureBackend.waitUntilSteady(atMost:)`), then applies the same settings again with
`DeviceControls.holdsExposure` and `holdsWhiteBalance`. Full auto becomes the locked exposure mode, where
Apple documents that the bias still changes the exposure; in a priority mode the camera's own parameters
are kept at their current values. A value the person set, AE-L and a lock at a point are never held, and
focus isn't touched. `SystemCaptureHardware` changes nothing else when only the hold differs
(`DeviceControls.differsOnlyInHold(from:)`), so a point isn't focused again. When the recording ends or
fails, the controls return to automatic before the save. A camera that refuses the hold records without
it, and nothing then says "Held" (`ManualControlsModel.holdsAutomatic(_:)`).

**White balance from a gray card** (issue #418). `ManualCaptureBackend.measureWhiteBalance()` reads the
camera's own gray card value once (`AVCaptureDevice.grayWorldDeviceWhiteBalanceGains`, which assumes a
neutral subject in the middle of the picture), limits it to the gains the camera accepts and returns it as
a temperature and tint (`MeasuredWhiteBalance`); the app analyzes no image. `ManualControlsModel` holds
where a measurement stands (`whiteBalanceMeasurement`: the box is shown, held, held at the camera's limit,
or failed) and takes three intents: `.beginWhiteBalanceMeasurement` shows the box and changes nothing,
`.takeWhiteBalanceMeasurement` measures and sets, `.cancelWhiteBalanceMeasurement` closes the box. The
result is an ordinary manual white balance marked `WhiteBalance.isMeasured`, which is sent to the camera
unrounded and outside the dial's range (`WhiteBalance.forCamera`); changing the temperature or the tint
makes it a dialed value again. It reaches `WhiteBalanceHold` as a fixed value, so a ProRes RAW recording
keeps it; while such a recording runs no measurement is taken (`CameraModel.canMeasureWhiteBalance`). A
preset stores the temperature and the tint only, so a measured value loaded from a preset is a dialed one,
limited to the dial's range. The box's size is the app's (`ViewfinderConfig.whiteBalanceBoxSide`).
`MeasureWhiteBalanceIntent` (Shortcuts only, no Siri phrase) sends `ShortcutRequest.measureWhiteBalance`,
which measures and sets in one step.

**Pro Video Storage.** On an iPhone that has it, iOS keeps space free for recording at a high data rate, as
the person set it up in iOS Settings (`AVProVideoStorage`, iOS 27). `ReservedVideoStorage` is a reading of
it, and `isUsed(for:)` the one rule for when a ProRes recording to the device is written there: iOS isn't
busy with it and at least 10 GB is left. Where `isRequired`, ProRes is recorded to the device only there
(`ReservedStorageRequirement`: by the hardware model, from the iPhone 18 Pro on, because iOS has no value for it).
The model list is a guess for every model that wasn't tried, so iOS's own answer corrects it: `SystemVideo`
starts a recording through `NopeCatchException` (the target `NopeExceptionCatcher`, Objective-C, because
Swift can't catch the exception iOS raises), and a ProRes recording to the device that iOS refuses fails
its start instead of ending the app, with `RecordingError.formatRefused`, and the camera says that the recording didn't start in this format.
An iPhone then counts as needing the space for the rest of the run: the camera model reads the space
again and goes on in a format the device records. An iPad keeps the chosen format (the maintainer's
decision of 2026-12-29): nothing shows that the space is what it is missing, so the person chooses. Whether the
movie output can be used again after such an exception is an assumption until the device check.
A reading also says what iOS is doing with the space (`activities`, from `AVProVideoStorage.busyReasons`),
which Settings shows in place of the size, and `VideoModel.reservedStorageWasNotFilled` says that the last
fill left it short (`isShort`), by the app's own rule or by iOS. A ProRes video with a LUT, which the app
writes itself, goes there too (`AVAssetWriter.usesProVideoStorage`, set in `SystemFrameRecorder.videoWriter`);
a writer iOS refuses with it is taken without it, an assumption until the device check. The storage's row is
on the Format page as well while a format is dimmed for want of it (`VideoSettingsRows.formatPageRows`).
Without it `VideoPlan` chooses a format the device records, and `VideoChoices` says what is missing
(`needsReservedStorage`). `SystemVideo` asks it as a recording starts, and
`CameraModel.recordingSecondsLeft(at:)` for the time left. After a recording's save has ended the camera
model asks iOS to fill the space again, unless that would leave under 5 GB free for photos. Drives, HEVC and
time-lapses never use it. `VideoIntent.openReservedStorageSettings` opens its page in iOS Settings.

**A photo while recording** (decision V18). `VideoRequest.photos` asks for it; `SystemCaptureHardware`
keeps its photo output beside the movie output when the camera can carry both (`hardwareCost`), and
`VideoCaptureBackend.videoPhotoFormat()` says what a photo will be: Bayer RAW where the format offers it,
otherwise HEIF, never ProRAW. `CameraIntent.video(.takePhoto)` takes one and sends it through the same
`PhotoSaver` as any photo. Nothing is done to the camera for it, so a blank photo is reported, not taken
again. Apple Log 2 and Video Only have none, and neither does an app that passes
`VideoOptions(offersPhotoWhileRecording: false)`, as Photivra Nope Camera does for now (the maintainer's
decision of 2026-12-31; issue #448).

**Every ProRes codec the device has** (the maintainer's decisions of 2026-12-28). `VideoFormat` is one
list: ProRes RAW HQ and ProRes RAW; Apple Log 2, Apple Log and standard video, each in ProRes 422 HQ, 422,
422 LT and 422 Proxy; and standard video in HEVC, which every lens that records has. `VideoFormat.picture`
and `VideoFormat.codec` say what a format is made of. Which of them an app offers is its own choice
(`VideoOptions.offeredFormats`): Photivra Nope Camera leaves out ProRes 422 Proxy, which keeps the least
(the maintainer's decision of 2026-12-29), and records a stored choice of it in ProRes 422 LT. Apple Log is recorded in ProRes only: on an iPhone
18 Pro the movie output refused it in HEVC every time (2026-12-28). ProRes 4444 and 4444 XQ are left out,
because they need a 4:4:4 source or more than 10 bits a channel and no capture format has either (Apple,
TN3104).

Which ProRes codecs a camera writes can't be read ahead: the movie output lists them only once the camera
runs in a format for them (TN3104, "Configuring the output"). So `VideoCatalog` offers all four ProRes 422
codecs where a lens has a 10-bit 4:2:2 format, and both ProRes RAW codecs where it has the RAW one. When
the camera is configured, `SystemVideo` keeps the formats whose codec the output doesn't list, of those
recorded from the pixels the camera then runs in (`VideoCatalog.unwrittenFormats`): in the 4:2:0 format HEVC
is recorded from, the output lists no ProRes, though the same camera writes it from 4:2:2. HEVC in turn is
never recorded from a 4:2:2 format, where the output lists only ProRes (iPhone 16 Pro Max, iOS 27.3.1,
2026-12-29). `videoCapabilities()` leaves them out from then on, and `CameraModel`
reads the capabilities again after every start in Video. A format the camera refuses is replaced by the
nearest one (`VideoFormat.substitutes`: the same picture in another codec first) and the camera is started
again, each format once. A 128 GB iPhone and a 256 GB iPad record ProRes inside in 1080p up to 30 frames a second only
(TN3104; Apple's iPad Pro technical specifications), which `VideoCatalog` reads from `VideoHardware.deviceStorageBytes()`. Before the person
chooses a format, an app that always records the largest size (`VideoOptions.recordsLargestSize`) starts
in the first of its preferred formats that gives up neither the frame rate nor the size another format has
(`VideoPlan.formatsOfTheLargestSize`; the maintainer's decision of 2026-12-28): Photivra Nope Camera
starts such a device in HEVC in 4K, not in ProRes 422 HQ in 1080p. Open gate counts as 4K there, so a lens
with open gate only in HEVC still starts in ProRes in 4K (the maintainer's decision of 2026-12-29). A chosen format is kept. Not yet checked on a
device: which codecs each iPhone lists, and that the start with the next format works
(docs/TESTING.md, "Every ProRes codec on a device").

**Which way a video lies.** The bottom of a video is the bottom of the device as it is held when the
recording starts, and no pixel is turned or cropped for it. The movie output gets the rotation
coordinator's capture angle on its connection, which it writes as the track's matrix. A video the app
writes itself (a time-lapse, one with a LUT) gets the angle as its writer input's
transform, less the angle its frames' connection already applied (`FrameTurn`). The file keeps that
orientation when the device is turned during the recording (`RecordedOrientation`). Not yet checked on a
device (docs/TESTING.md, "Which way a video lies on a device").

A time-lapse (`VideoPlan.timeLapse`, decision V17) replaces the movie output, which writes every
frame, with a video data output (`SystemFrameRecorder`). The camera runs at its rate nearest the playback
rate, `TimeLapseSchedule` says which frames are due, and `TimeLapseWriter` gives each to an
`AVAssetWriter` as the camera made it, with its new time. `VideoPlan.fileFrameRate` is the rate the
file plays at, which the format line and the timecode use.

With the Automatic interval the schedule starts at two frames a second and doubles the spacing each
time it has 1,200 evenly spaced frames. The extra frames taken earlier are left out at the end:
`RecordedMovie.selection` names the frames to keep, and `SystemMovieRewriter` leaves the others out
of its copy without decoding any (`FrameSelector`), which is why each HEVC frame of such a recording is
encoded on its own. When the copy can't be made, every frame is saved and the camera says so
(`SavedRecording.isUnevenlySpaced`). A time-lapse counts as a series for the screen, which stays on
and dims (`CameraModel.keepsScreenForSeries`).

**A LUT in a recording.** HEVC recordings take the LUT in use (decision V10,
`VideoFormat.takesPictureStyles`); Log and RAW video never do. The viewfinder shows it
(`CameraModel.appliedPictureStyle`), and a recording keeps the one it started with. The picture is
recorded through it: a video data output (`SystemFrameRecorder`) hands each of the camera's frames to
`LookMovieWriter`, `MovieFrameDrawer` has it drawn by `MovieLookRenderer` (`NopeDevelop`, the filters
photos' copies go through) into a 10-bit buffer, and an `AVAssetWriter` encodes that in 10-bit HEVC at the
plan's data rate, once. The microphone's sound comes from the level meter's output
(`SystemSound.forward`) and is stored as "Sound", below, says. The app hands the renderer
to `AVFoundationCaptureBackend`, because `NopeCapture` doesn't import Core Image.

A frame that comes while the encoder or the GPU is busy is left out. After a second without a frame that
could be drawn (a second's worth of frames, or the second frame in a row when the GPU takes that long to
give up on them), or when the storage is nearly full, the recording ends and what there is is saved. How
many frames a second an iPhone draws, and how warm it gets, is not measured yet (VS8 of
docs/plans/1.3.0.md).

Each recording has its own `MovieLookRenderer`, so a failure never reaches the next one. Within a
recording, a frame that couldn't be drawn has the renderer's Core Image context replaced, and with it the
Metal command queue, at most once a second (`Renewable`): Metal can refuse everything a queue is given
after an error. `TableFrameRenderer`, which draws the viewfinder and a connected monitor through a LUT,
does the same with its queue. On an iPad with an A13 chip, in a debug-only speed test without this
recovery, the same renderer and a new one both drew again after such an error.

What made the GPU give up there was a 4K or 4032 × 3024 frame that the unmodified file's encoder had been
given just before the drawing. In a recording with Also Save Unmodified the movie output and the drawing
get the same camera frames and nothing orders them, and Apple says that the camera's buffers may share
memory (`captureOutput(_:didOutput:from:)`). So in more pixels than 1080p each frame is copied first and
drawn from the copy (`VideoSessionConfiguration.copiesFramesToDraw`, `CameraFrameCopier`). Whether the
movie output really reads the same memory, whether the copy avoids the error, and what it costs is not
checked on a device yet.

With Settings › Video › Also Save Unmodified (`VideoSettings.alsoSavesUnmodified`) the movie output
records the unmodified video at the same time. `LookRecording` joins the two: the recording has started
when both files have, and when one ends the other is stopped. `RecordedMovie.hasLook` and `unmodified`
say what came of it. The file with the LUT is saved first. If it can't be made or saved, the unmodified
one is saved in its place (`RecordingStyle.failed`); `SavedRecording.unmodified` says what became of
the second file. Both are checked and copied at the same time (`MoviePreparer.attempt`) when the
device has room for two copies and `RecordingFiles.reservedBytes` beside them; on a drive, or with less room,
one after the other. Signing, a question to the person and adding to Photos keep their order either way. The encoder doesn't keep up with two 4K files above 30 fps (about 86 frames a second on
an iPhone 16 Pro Max, where two at 60 need 120), so `VideoPlan` records them at up to
`VideoPlan.fastestRateOfTwoFiles`, and `VideoChoices.frameRatesTooFastForTwoFiles` are dimmed. Open gate has
almost half again as many pixels and lost 8 to 11% of its frames at 30 fps there, so two open gate files
record at up to `VideoPlan.fastestRateOfTwoOpenGateFiles` (25 fps, where three takes of 30 seconds lost
none) and faster rates in 4K (`VideoPlan.sizesOfTwoFiles(_:at:)`). How slower
devices keep up is not measured. A time-lapse with a LUT has each due frame drawn before `TimeLapseWriter` writes it.

Which outputs the session needs depends on the files, so `VideoRequest.lookUse` is part of what the
camera runs, and choosing a first LUT, or none, restarts it in Video; going from one LUT to another
doesn't.

**Signing a recording.** A signed copy is written, not the checked file changed, so a signature that
fails leaves that file as it was; it is then saved unsigned, and the camera says why
(`RecordingSignature`). The copy may differ from it by the Content Credentials box and
nothing else (`RecordingSaver.isSignedCopy(_:of:)`). It needs as much room again, which the time
left already counts (`RecordingTimeLeft`). `VideoModel.saveStep` says whether the recording is being
saved or signed, and how much of the signing is done.

The app passes `VideoConfig.options`, the metadata options and the saver in `NopeApp.makeModel()`, and
`FollowsVideoSettings` sends the person's settings to the camera.

**The Lock Screen camera** (decision V8) passes the same, without drives, LUTs or the person's tables,
and sets `VideoModel.runsOverLockScreen`: it never asks for the microphone, and a recording's temporary
file can be read while the device is locked. Apple tells a capture extension nothing before it is
dismissed, and its scene always counts as in the background, so `ExpiringActivityTime` holds time from
the start of each recording to the end of its save. The recording itself ends when the system interrupts
the session. The "Open nope. in Video" control still asks to unlock: the system starts the extension for
any `CameraCaptureIntent` and doesn't say which control was pressed.

Siri and Shortcuts (`App/NopeApp/Intents/VideoIntents.swift`) send `ShortcutRequest`s for Start
Recording, Stop Recording and Set Camera Mode through the inbox photos use; Start Recording doesn't
leave Photo by itself. Set Sound and Set Video Option change stored settings. All go through Assistant
Access.

**The data rate.** `VideoOptions.hevcDataRate` says how much data HEVC may use; the app passes `.high`,
and `VideoEncoding` asks the encoder for that rate unless iOS's own is higher.

Settings › Video (`VideoSettingsView`) draws the groups and rows of `VideoSettingsRows`
(`App/NopeUI/Logic/`), whose comment says how to add a row. What each row offers comes from
`VideoModel.choices(for:settings:)`, worked out with the plan, so the page, search and the format
line agree. The time left on the format line is `CameraModel.recordingSecondsLeft(at:)`: an estimate
from the free space and `VideoPlan.estimatedBytesPerSecond`: Apple's published rate for ProRes, the
upper end of what Apple says for ProRes RAW, and the rate the encoder is asked for in HEVC. It says
nothing where that rate is left to iOS, and counts both files of Also Save Unmodified.

**External drives (issue #251).** `VideoModel.storage` is the app's `ExternalStorage`
(`SystemExternalStorage` in `NopeCapture`; none in the Lock Screen camera). `VideoModel.drives` holds
the access and the connected drives, and `VideoModel.place` says where recordings go: the device, a
drive, or a chosen drive that is missing. With a missing drive a recording goes to the device and to
Photos, as a photo does, until the drive is connected again (the maintainer's decision of 2026-12-29);
a format that needs a drive is never written to the device, so the plan goes to another format
meanwhile. `CameraModel.observeDrives()`,
which the interface runs beside `observeEvents()`, follows drives as they come and go; a recording
whose drive is gone stops.

- **The file.** `ExternalStorage.newFile(on:)` gives the place of each new file, which iOS chooses, and
  starts the app's access to it. The camera writes there, and `RecordingSaver` makes its copies there
  too (`RecordingFiles`). Every file ends with `finish(_:named:)`, `discard(_:)` or, on a drive that is
  gone, `leave(_:)`, each of which ends the access.
- **The result.** A `RecordingDestination.drive` skips Photos. `SavedRecording.place` says which drive
  and which name the file has; `FollowsVideoSettings` raises the take when it is the clip's name.
- **The name.** The app's `ClipNamePattern` (`VideoOptions.clipNames`) makes it from the person's camera,
  reel, scene and take. `VideoModel.goodTake` says whether the newest recording can be marked as a good
  take; `VideoIntent.markGoodTake` then adds the pattern's suffix to its files' names with
  `ExternalStorage.append(_:toNamesOf:on:)`, all or none. The storage remembers the newest finished
  files for that, until the app is closed.
- **Access** is asked for only by `VideoIntent.findDrives`, which the Save To and Save To pages
  send.
- **Photos** go to a drive when `SaveSettings.photoDriveID` names one and the pipeline has drives
  (`PhotoSaver.savingToDrives(of:)`; the Lock Screen camera's has none). `PhotoDriveWriter` writes the
  finished files of one photo together, all or none, under one name. What the drive can't take goes to
  Photos: `SavedPhoto.place` says where a photo is, `CameraModel.photoDriveProblem` why photos go to
  Photos instead, and `CameraModel.storageWarningDrive` whether the storage warning is about the drive.

**Sound.** `VideoModel.sound` (`SoundModel`) holds the level meter, the microphones and the
headphones. A `VideoCaptureBackend` that also conforms to `SoundCaptureBackend` feeds it through
`CameraModel.observeSound()`, which the interface runs beside `observeEvents()`.

- **Levels.** `SystemSound` adds an audio data output beside the movie output, only while a
  microphone is in the session. `SoundPeaks` reads every sample, `SoundAccumulator` sends the
  loudest since the last update ten times a second (five in Low Power Mode or when the device is
  hot), and `SoundMeter` holds the peak for two seconds and the clip mark until the recording ends
  or the person clears it. The movie is written by the movie output from the same microphone and
  never passes through this code.
- **The microphone.** The app configures its audio session itself
  (`automaticallyConfiguresApplicationAudioSession` is off), so the chosen microphone holds.
  Automatic leaves the choice to iOS. A Bluetooth microphone is used only when it is chosen
  (`SoundSessionRules.options`), and the app never changes the microphone during a recording.
- **The direction.** The built-in input's data sources give the directions to choose from
  (`SoundStatus.directions`), and the chosen one is set as its preferred data source
  (`SoundSessionRules`). Where that source has no stereo polar pattern, one channel is asked for.
- **How it is stored.** iOS lists the keys a movie output takes, not the sound formats, and only for a
  session that is set up. So `SystemVideo.prepareSound` asks for the microphone's samples unchanged each
  time Video opens in a format, and reads back what the output will write; for a movie the app writes
  itself the writer is asked (`AVAssetWriter.canApply`). The answer goes to
  `SoundModel.formatsWithoutUncompressedSound`, and Settings hides Uncompressed Sound with those formats.
  Where iOS refuses, or `VideoSettings.recordsUncompressedSound` is off, the best compressed sound is
  asked for: Apple Lossless, then AAC at the highest bit rate of the device's encoder
  (`AVAudioConverter.applicableEncodeBitRates`), then iOS's own choice. `SoundEncoding` holds the
  settings to try, in order, and `VideoDetails.Sound.codec` says what the saved file holds.
- **Gain and headphones** change while the camera runs, also during a recording, without starting it
  again (`SoundControls`). Monitoring plays a copy through an audio engine, only to headphones; sound
  that would be late is left out (`SoundMonitorQueue`).

**Live aids.** The histogram, zebras, peaking and readout work in Video as in Photo.

- **The output stays attached.** Changing a session's outputs ends a movie recording
  (`AVError.Code.sessionConfigurationChanged`). In Video, `SystemLiveView` therefore keeps its data
  output in the session (`LiveVideoOutputRule.belongsInSession`) and turns its connection on and
  off, so an aid can be switched while recording. Its frames are the camera's size divided by a
  whole number (`LiveVideoFrameSize`), not iOS's preview size, which makes focus and exposure change
  faster (AVCaptureVideoDataOutput.h, `deliversPreviewSizedOutputBuffers`).
- **What the histogram measures.** `CameraModel.histogramSignal` is `.log` while the plan's format
  has a log curve and `.preview` otherwise, and the caption says which (decision V19).
  `LumaSampler` reads 8-bit and 10-bit frames (`LumaFormat`).
- **On the video's picture.** The picture area has a photo's 4:3 shape, and a 16:9 video fills only
  part of it (decision V30). `FrameGuideGeometry.picture` says which part; `VideoPictureArea` keeps
  the grid, zebras, false color, focus peaking and the frame guide on it.
- **Frame guides.** `FrameGuideGeometry.guide` works out the rectangle and `FrameGuideLayer` draws it.
  A guide lies as the file does: `RecordedOrientation` follows the way the device is held until a
  recording starts, and then keeps it. The safe area (`VideoSettings.showsSafeArea`) is a box in the
  middle of the guide, or of the picture without one (`FrameGuideGeometry.safeArea`), drawn by the same
  layer as lines alone. The app sets its size, 90%, in `ViewfinderConfig.safeAreaShare`.
- **False color in Log.** The frames hold the Log signal (`VideoFormat.liveSignal`), so
  `ExposureBand.lumaRange(in: .log)` has the preview's bands moved through the sRGB curve and
  `AppleLogCurve` to where the same light is. Each cell is still compared with the bounds, with no
  table. The legend says "Approximate" while `CameraModel.falseColorIsApproximate`.
- **Readout and status line.** The readout adds the format, the timecode and the shutter angle
  (`ShutterAngle`), which Manual Controls show beside the shutter's value (`CameraModel.shutterAngle`).
  The app shows the angle only while the person's Show Shutter Angle is on
  (`VideoSettings.showsShutterAngle`, off in the app's factory settings; `SlotValue.angle` and
  `LiveReadoutText.Recording.showsShutterAngle`); the model works it out either way.
  While `VideoSettings.keepsShutterAngle` is on, `CameraModel.startSession()` changes a shutter speed
  set by hand with the frame rate (`ManualControlsModel.keepShutterAngle(from:to:)`), for whichever
  reason the rate changes: the setting, the format or the lens. A time-lapse's rate doesn't count.
  `ManualControlsModel.matchingShutter` is the 180° speed at the camera's rate, set at each start. It is a
  step of the shutter's `scale(for:)`, in place of a marked speed within 1% of it, and
  `ManualControlIntent.matchShutterToFrameRate` sets it (`MatchingShutterButton` in the app). VoiceOver
  says the angle at that speed while Show Shutter Angle is off too (`SlotValue.spokenAngle`).
  An app chooses whether the person picks the size (`VideoOptions.recordsLargestSize`): Photivra
  Nope Camera passes `true`, so `VideoPlan` takes the frame rate first, from every rate the format
  has in any size, and then the largest size that has the rate and the stabilization asked for
  (`VideoPlan.largest(of:at:stabilized:)`); `VideoChoices.resolution(at:)` says which size a rate has.
  Photo and Video each keep their own ISO, shutter speed and aperture
  (`VideoOptions.keepsExposurePerMode`): `ManualControlsModel` holds the values of the mode in use in
  `settings` and swaps them with the other mode's when the mode changes. A frame rate changed while in
  Photo still counts for Video's waiting shutter.
  `CameraModel.showsTooBrightHint` (`TooBrightRule`) says when only an ND filter or a faster shutter helps.
  The status line starts with the short format name, and `VideoPill`
  (`App/NopeUI/Logic/`), whose comment says how to add one, lists the settings that aren't at their
  defaults. The pills a recording fixes are dimmed while it runs.

### Picture styles (issue #362)

The interface, Help and the site call them LUTs since 1.3.0. The code, the stored settings and the
stable package interface keep the name picture styles.

The person's `.cube` styles (plan `docs/plans/1.2.0-picture-styles.md`) are package logic in
`NopeCore`; `NopeUI` only shows them and sends intents.

- **Reading.** `ColorLookupTable` reads a file's data (never a path) with its strict `.cube`
  grammar and size caps (issue #357); a 1D table is converted to 3D. `PictureStyleName` cleans a
  name. `PictureStyleLibrary` holds up to the app's capacity (25 in
  `App/NopeUI/Configs/PictureStylesConfig.swift`) and their order and switches;
  `PictureStyleStore` keeps them in the app's container, re-serialised, and reads them back
  through the same checks. `PictureStyles` is the observable the interface and the App Intents
  share; `PictureStyleBackup` makes and restores the ZIP backup.
- **Saving.** `SaveSettings.pictureStyle` names the style in use. `PhotoSaver` develops a styled
  copy with a `CopyRendering` built from the style, Tone Curve with LUTs and the app's
  `PictureStyleRenderingOptions`; the RAW data is unchanged, and Also Save Unmodified adds the plain
  copy as a separate photo. The styled file carries `AppliedPictureStyle`, which the signer turns
  into a `c2pa.color_adjustments` action (docs/PRIVACY.md, "Picture styles"); its
  `hasToneCurve` lets the photo's details say when the copy got the tone curve.
- **In the RAW file.** An app that passes `DNGLookOptions` to `PhotoSaver` (Photivra Nope Camera
  does, `PictureStylesConfig.dngLook`) can also write the style into the DNG as develop settings
  (`PhotoSaver.canStoreStyleInRAW`), and does so while `SaveSettings.storesPictureStyleInRAW`
  (LUT in RAW Files, off by default) is on.
  `DNGLookSettings` (`NopeCore`) makes the XMP packet; `DNGLookWriting`, which `RAWDeveloper`
  implements with `DNGLookLayout` (`NopeDevelop`), places it in IFD0 as tag 700 and leaves the RAW
  image data as it was. `MetadataPlan.allowlist(for:signed:developSettings:)` permits the tag with
  exactly those bytes. After that check `PhotoSaver` marks the DNG for the signer
  (`PhotoFile.storesPictureStyle`), with the style's name when LUT Name is on
  (`PhotoFile.storedPictureStyleName`), and its claim says so. When the file with the settings
  can't be made, checked or signed, the DNG is saved without them and the photo is saved.
  `CameraModel.savesStyleInRAW` tells the interface that both hold, so a style also applies with RAW
  as the only format; otherwise styles apply to copies only (docs/PRIVACY.md, "Picture styles"; docs/research/dng-look-settings.md).
- **Color space.** The table is applied in the space the app passes (`ColorTableSpace`). The
  developer converts the copy's pixels into it before the lookup and back after it
  (`CIColorCubeWithColorSpace`), so a color the space can't hold is clipped. Photivra Nope Camera
  passes sRGB, the space most `.cube` files are made for (decision PS25): with a Display P3 copy,
  colors outside sRGB are clipped in the styled copy only. The RAW and an unmodified copy keep
  every color.
- **Viewfinder.** `ViewfinderTableChoice` gives the viewfinder the style's table, unless the red
  viewfinder's table is on, which wins. The Lock Screen camera applies no style.

### Viewfinder tables for Log video (issue #393)

A table to preview Log video through is not a picture style (plan 1.3.0, decision V33): it changes
the viewfinder only and is never recorded. The package lets an app offer tables the person imports.
Photivra Nope Camera has only its own, Normal Contrast (the maintainer's decision of 2026-12-28).

- **Reading.** `ShapedCubeFile` reads Resolve's `.cube` files: a 1D "shaper" table before a 3D
  table in one file, and input ranges other than 0 to 1. It shares `CubeReader` with `CubeFile`,
  which still refuses those files, so none can become a picture style. The layout is the one
  Blackmagic Design's product manager for DaVinci Resolve described on 2015-09-30
  (<https://forum.blackmagicdesign.com/viewtopic.php?p=232952>); it isn't in the Cube LUT
  Specification.
- **One table.** `viewfinderTable()` folds a file into one 65-step table over 0 to 1, so the
  viewfinder draws it as it draws any table. Measured on 2026-12-23 against the exact two-step
  lookup, for six files (a LogC to video table, and five others generated or taken from a test
  set), with 20,000 random colors each and values clipped to 0 to 1: the mean error is under 0.6
  steps of 10-bit video, on the gray axis at most 4 steps, for 99 colors in 100 at most 14 steps,
  and at worst 163 steps (16%), in saturated colors where a table clips. The two-step lookup
  itself was compared with colour-science 0.4.7 on the same files: within 0.00001 for tables with
  a shaper. The frame rate on a device is not measured yet.
- **Keeping.** `ViewfinderTables` keeps the list through the picture styles' importer and store,
  in a folder and with an identifier type of its own.
- **Choosing.** `VideoSettings.viewfinderLook` and `viewfinderTable` hold the choice;
  `ViewfinderTables.preview(for:recording:)` gives a table only while the camera records Log.
  In Photivra Nope Camera, the Normal Contrast LUT switch, on the Video page and in Manual Tools,
  sets it (`VideoSettings.showsNormalContrast`).
- **Normal Contrast.** The app's own table: `NormalContrastConfig` names
  two bundled tables, one for each log curve, from luts-from-aces 1.0.0
  (<https://github.com/Photivra/luts-from-aces>): the ACES 2.0 view "SDR 100 nits (Rec.709)" for an
  sRGB screen, 65 points along each axis. `scripts/build_log_preview_tables.py` checks the release's
  files and packs the same values into `.previewtable` files (0.9 and 0.8 MB, where the `.cube` files
  have 7.4 MB each), which `PreviewTableFile` reads and `security/allowed-preview-tables.txt` pins.
  `LogPreview` says whether the camera shows it.
- **Drawing.** The app gives the table to the viewfinder with `viewfinderColorTable(_:input:)`: the
  frame's values reach the table with no color conversion. The output of a table a person imports is read as
  Rec. 709 (`.recordedSignal`), and that of Normal Contrast as sRGB (`.recordedSignalToSRGB`), so no
  second curve is applied to it. Red Viewfinder's table wins, as over a style.
- **A connected monitor.** With `cleanMonitorPicture(_:)` set on the viewfinder, a monitor connected
  by cable or AirPlay shows the camera's picture alone (`MonitorPicture`, iOS 27). The viewfinder
  registers a scene for the display (`UISceneAccessory.externalNonInteractive`, UIKit, "Presenting
  content on a connected display"); while it asks for no picture the registration is off and the
  system mirrors the device. The picture is drawn from the live video frames, not shown in a second
  preview layer: the frames reach it beside the viewfinder (`PreviewFrameFeed.setMonitorHandler`),
  turned by the capture angle and never mirrored (`PreviewFrame.turnedAsRecorded()`), one at a time
  on a queue of its own (`MonitorFrameRelay`), at most 1920 pixels along the longer side
  (`MonitorPictureSize`). In Video the video data output is in the session all the time
  (`LiveVideoOutputRule`), so a monitor that comes or goes changes no session configuration and
  can't end a recording. The app decides what is shown in `CleanMonitorRule` (`App/NopeUI/Logic/`):
  only in Video with the person's Clean Picture on Monitor on
  (`VideoSettings.showsCleanMonitorPicture`), as recorded, through a LUT that is recorded, or
  through Normal Contrast LUT while that is on; never Red Viewfinder's table or a live aid. The
  display's frame rate and color are left to the system (`AVCaptureExternalDisplayConfigurator` is
  not used yet). Not checked with a monitor: docs/TESTING.md, "A clean picture on a monitor".
- **How exact it is.** The lookup is tetrahedral (`TetrahedralTableKernel`), because `CIColorCube`
  interpolates trilinearly (measured on 2026-12-25 in the iOS 27.2 Simulator). The kernel is part
  of the app's code as text; Core Image compiles it in the background when a table is set, and
  `CIColorCube` draws until it is ready. While Log is recorded the live frames are asked for in 10 bits
  (`LiveFrameFormat`). Worked out on 2026-12-24 with OpenColorIO 2.6.0 against the exact ACES
  view, for 100,000 random colors over 12 stops, as the mean error in steps of 10-bit video (four are
  one step of an 8-bit screen):

  | | Apple Log | Apple Log 2 |
  |---|---|---|
  | 8-bit frames, trilinear lookup | 3.1 | 3.9 |
  | 8-bit frames, tetrahedral lookup | 3.0 | 3.7 |
  | 10-bit frames, tetrahedral lookup (used) | 1.0 | 1.3 |

  Grays are then within 1 step. The largest errors, up to 60 steps, are in saturated colors. These are
  calculations, not measurements of the screen, and leave out the frames' reduced color resolution.
- **Not known yet.** That live frames hold the Log signal while the camera records Log, that a device
  offers 10-bit live frames beside a recording, and the frame rate with all this, wait for an iPhone. A
  `.cube` file doesn't say which signal it was made for, so the app can't tell a table for another
  camera's Log.

### Signing

`NopeCore` defines the signing hook, `PhotoSigning.sign(_:)`, which takes and returns a
`PhotoFile` (its format, bytes, and whether the phone's camera processed it). `PhotoSaver` builds
each file's metadata and reads the file back, then, when `MetadataSettings.signsPhotos` is on,
calls the signer, then reads the signed file back against `MetadataPlan.allowlist(for:signed:developSettings:)`,
which permits the Content Credentials item of a signed file and nothing else, then saves it. If
signing fails, or the signed file fails the read-back, the unsigned file is saved and the status
says so. `NopeSigning` implements the hook:

```
 ContentCredentialsSigner (PhotoSigning)
   ├─ SigningKeyProvider: SecureEnclaveKeyProvider on a device (excluded from the coverage gate),
   │                      SimulatorSoftwareKeyProvider in the Simulator only
   ├─ SelfIssuedCertificate (swift-certificates): anonymous, non-CA, C2PA EKU, fixed validity
   ├─ ContentCredentialsManifest: one c2pa.created action, the app as claim generator
   ├─ OfflineC2PAContext: every fetch off, no network host
   ├─ DNGManifestSlot: a DNG's tag 52545 inserted into IFD0 in place, so iOS still opens it
   │                   as a DNG; signed with the library's data-hash workflow (issue #66)
   ├─ InMemoryFile and InMemoryStream: the C2PA library reads and writes memory, never a file
   └─ MovieManifestSlot and DiskFile, for a recording, which doesn't fit in memory: the copy is
                       written with an empty box after `ftyp`, the library hashes it and signs, and
                       the box is filled in place (issue #22)
```

For a recording the library is only given the finished copy to hash, and never writes a file. Its own
writer (`Builder.sign`, c2pa-rs 0.92.9) first copies the whole movie to a temporary file of its own,
which would be outside the app's protected folder and take the space of a third copy.
`MovieManifestSlot` moves the media offsets (`stco` and `co64`) by the length of the box and refuses
a movie it can't move them in: one in fragments, or a 32-bit offset that would no longer fit.

The C2PA library is c2pa-rs built from source with every network feature off, with its Swift
wrapper without its networking code, as one Swift package:
[c2pa-swift-offline](https://github.com/Shackelford-Creative/c2pa-swift-offline) (issue #401). Details and the exact contents are in [`PRIVACY.md`](PRIVACY.md),
"Content Credentials".

### Comparison shot (issue #55)

`CameraModel.comparison` (`ComparisonModel`) holds whether Compare is on (off at launch, not
remembered) and the compare view's content (`ComparisonModel.State`); its intents arrive as
`CameraIntent.comparison(ComparisonIntent)`. It is offered only with a
`ComparisonCaptureBackend` and a renderer for the pictures (`ComparisonModel.isAvailable`); the
Lock Screen capture extension sets no renderer, so it isn't offered on a locked device.

```
 shutter ──▶ CameraModel.capture()
               ├─ backend.capturePhoto(request)            the app's photo, exactly as without Compare
               ├─ ComparisonCaptureBackend.captureComparison(request)
               │     └─ second photo, .quality, system metadata kept   (PhoneProcessedPhoto)
               ├─ PhotoSaver.saveReturningFiles(photo)     only the app's files go to Photos
               └─ ComparisonModel.present(...)             pictures (renderer) + MetadataComparison
 Done ──▶ .comparison(.close)                              everything above is dropped
```

- **Only single and self-timer photos** are comparison shots (`CameraModel.comparisonAppliesToNextPhoto`):
  never a burst, a bracket or an interval series.
- **The app's photo is unchanged.** The session keeps its switches (`ProcessingSwitches.bayerRAWSession(_:)` or `.processed(_:)`); for the
  second photo only, `SystemCaptureHardware` raises the photo output's
  `maxPhotoQualityPrioritization` to `.quality` (a `.quality` photo needs it), then sets it back
  to `.speed` and prepares the session's RAW settings again before returning
  (`ComparisonHardware`, `CapturePolicy.comparisonPlan(for:)`, `ProcessingSwitches.phoneProcessing`).
- **The phone's version can't be saved.** It is a `PhoneProcessedPhoto`, not a `CapturedPhoto`,
  so it can't be handed to `PhotoSaver`; the unit tests assert that only the app's files reach the
  library. If the app's photo fails to save, the phone's version is dropped; if the second photo
  fails, the app's photo is still saved and the view says there is nothing to compare.
- **Pictures** are decoded off the main actor by `ComparisonModel.renderer` (the app passes
  `ImageIOThumbnailer` at 4032 pixels): the app's saved HEIF or JPEG, or the DNG when only RAW
  was saved, and the phone's file. **Metadata** (`MetadataComparison`) pairs the read-back of
  the app's shown file with the phone's file read by `MetadataFileReader`, grouped as only in the
  phone's version, different, only in the app's file and the same, each item linked to its privacy
  switch and marked when its value identifies the device or the photo.
- While the compare view is open, `canCapture` and `handlesHardwareButtons` are false. `NopeUI`
  shows it as a full-screen cover (`ComparisonScreen`): the pictures with a divider (a slider,
  VoiceOver adjustable action, nope. Only / Split / Phone Only buttons, pinch and zoom buttons),
  and a pushed Details list. It hides its contents while the scene isn't active, so the app
  switcher's snapshot doesn't show them. The Compare tile is in Q, with a
  pill and the hint "Hold the camera steady or use a tripod. Two photos are taken, a moment apart."

## Settings

`NopeSettings` (in `NopeCore`, main actor, Observation) holds the person's choices:
`SaveSettings` (the formats, at least one, RAW only as the package's built-in value, issue #80, and
RAW and HEIF in Photivra Nope Camera's factory settings from 1.2; `MetadataSettings`, with the
master switch "Remove all optional details", on by default, one switch per optional item, as in
[`PRIVACY.md`](PRIVACY.md), "Metadata plan", and signing, off by default; the HEIF and JPEG
copies have no look to choose since issue #353), manual
controls (off), clean view (off) and the "Processed" marker of a lens without Bayer RAW (on,
`showsProcessedMarker`). Values the person stored are read back as stored, so a change of
default applies only to a fresh install and Factory Defaults. Interfaces change it only through its methods, which hold the rules (the
last format can't be turned off; turning on one item turns the master switch off). Each change
is written at once to the app's own `UserDefaults` on the device: never iCloud, never the
network. The app target creates one `NopeSettings` and passes it to `CameraScreen`, which opens
`SettingsScreen` (a sheet on iPhone, a popover on iPad) from Q's Settings on the stacked camera,
from the Settings button in the column and on the screens before the camera is ready, and at a
page or row through `openSettingsAt` (`SettingsID`, `SettingsNavigation`). Settings is a short
grouped list with a search field (`SettingsSearch.swift`): Presets (see "Settings presets"),
Photos (Format with the RAW pairing, HEIF and JPEG Copies with the look and the file options,
Photo Size, Mirror Front Camera), Privacy (Details in Each File, with the master switch, and
Sign Each File), Camera (Fast Shutter, Focus on Faces, and Pinch with two or more rear lenses), Screen (Start in Clean View, Viewfinder
Overlays, Show Processed Marker, Night Mode, Keep Night Mode After Astro where the device offers
Astro, Red Viewfinder, Live Activity) and More
(Accessibility, Honesty, About). Manual controls are turned on and off on the camera, with the
Manual Controls button; explanations are under each row and on the detail screens.

The app passes `NopeSettings.save` to `CameraModel.saveSettings` whenever it changes, so the
next photo uses it. For each capture, `CameraModel` adds two per-photo values to the metadata
plan: `MetadataPlan.mirrorsHorizontally` (a front camera photo with mirroring on) and
`MetadataPlan.location` (from `CameraModel.location`, a `LocationTagging`, while the Location
switch is on). `LocationTagging` holds the location rules (ask when the switch is turned on;
updates only while the camera runs) behind the `LocationProviding` protocol; `NopeCapture`
implements it with Core Location (`CoreLocationProvider`), and the app starts or stops it from
`.task(id:)` as the switch and the session change. Copyright Line shows a text
field under its switch while it is on (`CopyrightLineField`); `CopyrightLine` cleans what is typed.

The Honesty screen and About are static: every Honesty statement comes from
[`research/privacy-claims.md`](research/privacy-claims.md), and About shows bundled copies of
`LICENSE` and `NOTICE` (a unit test keeps them identical) with the source address as a link.
Tapping it hands the `https` address to the system browser; the app makes no network request,
registers no URL scheme. The only system setting it opens is the app's own page in the Settings
app, when the person presses Open Settings after declining camera or photo library access.

## The simulated backend

Tests and previews use `SimulatedCaptureBackend`. Debug builds launched with
`-NopeSimulatedCamera <scenario>` use it too, so the UI tests can reach every state on the
Simulator (docs/TESTING.md). Release builds always use `AVFoundationCaptureBackend`.

## Appearance

Every screen is dark, whatever the device's light or dark setting (the maintainer's decision of
2026-12-29): a camera is used in every light, a dark frame doesn't change how a scene looks, and no
screen opened from the camera glares after it. Before 1.3.0, Settings and its pages, Presets,
first run and the camera access screens followed the setting. A theme with dark text on a light
background (White, for example) is light on every screen. Night mode is red on black everywhere:
`NightModeStyle` on the dark appearance. Settings pages and sheets use `NopeForm` and `NopeList`,
the system's `Form` and `List` with night mode rows: `#1C0000` rows on a black page, where the
night red is 5.0:1 (docs/design/tokens.md, "Night mode rows").

`ScreenAppearance.colorScheme(isNightMode:theme:)` holds the rule. `CameraScreen` asks for the
scheme through `EnvironmentValues.windowAppearance`, and the app target sets it
(`SetsWindowAppearance` in `App/NopeApp/Camera/WindowAppearance.swift`, also in the Lock Screen
camera): the window's `overrideUserInterfaceStyle`, which covers what the window presents, and the
window scene's `traitOverrides`, so sheets sit in a scene of the same appearance: with a light scene
the accessibility audit measured the camera sheets' navigation titles (What's in This Photo, Astro
Settings) as low contrast. The bridge applies the style on the next turn of the main actor, never
while SwiftUI updates its views (which SwiftUI warned about as "Modifying state during view
update"). Settings, Presets, Appearance and Help also ask their sheet or popover for the scheme
(`screenAppearance(isNightMode:)`).

Without the app's action (tests, previews) `CameraScreen` falls back to
`preferredColorScheme(_:)`. The status bar, system menus and alerts over the app follow the window.
What iOS draws outside it, such as the permission prompts, follows the device.

`ScreenAppearanceTests` checks the rule, and `AppearanceUITests` samples the screen in the device's
light setting: first run, the camera and its sheets, Settings, Presets, Camera Access Is Off and
Help (docs/TESTING.md).

### Launch screen

The design is `docs/design/LAUNCH-SCREEN.md` (option B, accepted 2026-11-18). The app's
Info.plist (`App/NopeApp-Info.plist`) has a `UILaunchScreen` dictionary with `UIColorName`
`LaunchBackground`, a black color set with no appearance variant, and `UIImageName`
`LaunchMark`, the icon's frame, "n" and period without its ground (`LaunchMark.svg`, a copy of
`docs/design/launch-mark.svg`), drawn at 96 × 96 points with `UIImageRespectsSafeAreaInsets` off,
in `App/NopeApp/Assets.xcassets`. The generated empty dictionary
(`INFOPLIST_KEY_UILaunchScreen_Generation`) is off, and `UIStatusBarStyleLightContent` keeps the
status bar's content white on the black in the light appearance.

The app's first frames match it. `CameraScreen`'s background is `NopeColor.launchBackground`
(black) in every camera state with Standard, so it doesn't depend on
the window's dark style, which the app applies a turn of the main actor later. Before the
camera state is known (`.starting`) it draws only that background: no spinner and no Settings
button. While `CameraModel.isFirstStart` is `true` it shows `StartIndicator` over the whole
screen: `StartMark`, the same three shapes in the icon's colors with Standard and in the theme's
text color in another theme (white in night mode, so night mode's multiply makes it red), with its center at the window's center, and, once the
camera is ready and starting, "Starting the camera…" under it on a black plate; the session's
spinner (`SessionStatusView`) isn't drawn meanwhile. Nothing is drawn under the plate: in the
scrolling layout (accessibility text sizes) `CameraReadyView` lays out everything that scrolls
but doesn't draw it, and hides it from touches and VoiceOver, until the first start ends, while
the pinned row (Last Photo, shutter, Q) is drawn from the start; the pinned row reports its top
edge (`PinnedRowTop`), and where the plate would come within `NopeSpace.s` of it the indicator
leaves out the words and the plate and shows the mark alone (docs/design/LAUNCH-SCREEN.md, 13).
The indicator fades (`NopeMotion.fade`)
when the first start ends; later starts use the spinner, on the camera screen only once a start has
lasted one second (`SlowStart`, `App/NopeUI/Logic/`), so that a restart for a LUT, a lens, a photo size or
a camera mode shows no message. The Lock Screen camera has no launch
screen of its own: it draws black until its settings arrive, then the same `CameraScreen`, so it
shows the indicator for its first start too. `scripts/check-launch-screen.sh` checks the color
set, the image and, given a built app, its Info.plist; `LaunchHandOffUITests` checks the first
frames with the `slowStart` scenario (docs/TESTING.md, "Launch screen").

## Signing and secrets

Development builds use automatic signing with the bundle identifier `com.photivra.nope.dev`; the
App Store build uses `com.photivra.nope`, set in `Config/Local.xcconfig` for that build only
(`docs/RELEASING.md`, "The app build"). The
development team is read from `Config/Local.xcconfig`, which git ignores; copy
`Config/Local.xcconfig.example` to create it. No team ID, certificate or profile is committed.
CI builds for the Simulator with `CODE_SIGNING_ALLOWED=NO`.
