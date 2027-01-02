# Building your own camera app

This guide is for a developer who wants to build a camera app of their own on the Swift package in
this repository, NopeKit. It goes in the order you need: what you get, a quick start, adding
the package, giving your app its own names and configuration, wiring the camera, adding video, writing the
interface, the extension points, your app's own statements and how to check them, the parts that
only an app can have, the tests, and what "stable" means for the package's versions.

Every code sample on this page is copied from the files of the example app,
[`Examples/ExampleCamera/`](../Examples/ExampleCamera/), or of the outside-consumer project,
[`Tools/PackageConsumer/`](../Tools/PackageConsumer/). Both are built in CI with plain imports
only, so the samples compile. Each sample names the file it comes from; when a sample and its
file disagree, the file is right.

The DocC article "Building your own camera" in `NopeCore`
([`Sources/NopeCore/NopeCore.docc/BuildingYourOwnCamera.md`](../Sources/NopeCore/NopeCore.docc/BuildingYourOwnCamera.md))
is the same guide in short, with links into the API. How to write the interface itself, state by
state, is in [BUILDING-AN-INTERFACE.md](BUILDING-AN-INTERFACE.md).

## What you get

The package has six library products, one per module (the details are in
[ARCHITECTURE.md](ARCHITECTURE.md)):

| Product | What it gives your app |
| --- | --- |
| `NopeCore` | The camera model and its state machine, the settings, the metadata allowlist and the project's own tag reader, the save pipeline (`PhotoSaver`), and the protocol for every capability. Foundation only |
| `NopeCapture` | The AVFoundation camera backend, add-only saving to Photos, and the location and motion adapters |
| `NopeDevelop` | RAW development to HEIF and JPEG with the system encoders, and the read-back of each file |
| `NopeSigning` | C2PA Content Credentials, signed offline with a new key for every file |
| `NopeViewfinder` | The live viewfinder view, with an optional color table |
| `NopeWatchLink` | Both ends of an Apple Watch link over WatchConnectivity |

What the package does not have: an interface. It has no screens, strings, Honesty text, themes or
manual. Photivra Nope Camera's interface is app code in this repository (`App/NopeUI/`), built on
the package like any other app (see "Photivra Nope Camera's interface as a reference" below).

What the package does the same way for every app, whatever configuration it passes, is listed in
[AGENTS.md](../AGENTS.md), "The package's guarantees": one checked single-frame Bayer RAW per
photo, metadata built from the allowlist and read back before a file is saved, offline signing,
no network calls and no AI frameworks in the package's modules.

The package supports iOS and iPadOS 26 and later, and watchOS 26 and later.

License and permissions: to be written; awaiting legal review (decision 186).

## Quick start

The shortest app: a live viewfinder and a button that takes a photo and saves it to Photos. Add the
package ("Add the package", below) with the products `NopeCore`, `NopeCapture`, `NopeDevelop` and
`NopeViewfinder`. The package has no default name or configuration, so most of the lines are the
values your app chooses.

```swift
import NopeCapture
import NopeCore
import NopeDevelop
import NopeViewfinder
import SwiftUI

/// The camera on the device's cameras, saving to Photos. Every value is the app's own: the
/// package has no default name or configuration.
@MainActor func makeCamera() -> CameraModel {
    let brand = NopeBrand(
        fullName: "My Camera", signerName: "My Camera", certificateName: "My Camera signer",
        softwareName: "My Camera", logSubsystem: "com.example.mycamera")
    let saver = PhotoSaver(
        developer: RAWDeveloper(options: .neutral), signer: nil, reader: ImageIOReadBack(),
        library: PhotoKitLibrary(brand: brand), appVersion: "1.0", softwareName: brand.softwareName,
        metadataPolicy: .documented, metadataText: MetadataTextOptions(genericCameraModel: "Camera")!,
        dngPreview: .none,
        viewer: ViewerLimits(
            maximumRecords: 20, maximumPreviews: 5, previewMaximumPixelSize: 2048,
            maximumHeldFileBytes: 67_108_864, thumbnailPixelSize: 128, previewQuality: 0.8))
    return CameraModel(
        driveOptions: DriveOptions(
            exposureBracketFrameCounts: [3], exposureBracketSteps: [1], focusBracketFrameCounts: [3],
            astroFrameCounts: [5], listedIntervals: [5], listedPhotoCounts: [10], maximumBurstFrames: 10,
            torchLevels: [1], maximumPresetNameLength: 30)!,
        timingOptions: TimingOptions(
            idlePause: .seconds(120), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
            lowStoragePhotoCount: 10, lowBatteryLevel: 0.05, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.2,
            liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
            liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
            liveActivityEndedDuration: 120),
        backend: AVFoundationCaptureBackend(brand: brand, capture: .leastProcessing), saver: saver)
}

/// A camera screen: the live viewfinder and a button that takes a photo.
struct QuickStartCamera: View {
    @State private var model = makeCamera()

    var body: some View {
        VStack {
            if let source = model.previewSource { Viewfinder(source: source, background: .black) }
            if model.state == .needsPermission {
                Button("Allow Camera Access") { Task { await model.send(.requestPermission) } }
            } else {
                Button("Take Photo") { Task { await model.send(.capture) } }.disabled(!model.canPressShutter)
            }
        }
        .task { await model.send(.start) }
        .task { await model.observeEvents() }
    }
}
```

Show `QuickStartCamera()` in your app's window. Your app's `Info.plist` needs
`NSCameraUsageDescription` and `NSPhotoLibraryAddUsageDescription`. Run it on an iPhone or iPad
with iOS or iPadOS 26 or later; the Simulator has no camera (the example app uses
`SimulatedCaptureBackend` there). With these values the camera is in full auto on the default
lens, saves single-frame Bayer RAW where the lens has it, with only the details the package's
documented policy allows, and doesn't sign. This code is compiled in CI as
[`QuickStart.swift`](../Tools/PackageConsumer/Sources/PackageConsumer/QuickStart.swift); the rest
of this guide adds settings, signing and the other screens.

## Add the package

The outside-consumer project depends on the package by its path, and on each product it uses
([`Tools/PackageConsumer/Package.swift`](../Tools/PackageConsumer/Package.swift)):

```swift
dependencies: [
    .package(name: "NopeKit", path: "../.."),
],
targets: [
    .target(
        name: "PackageConsumer",
        dependencies: [
            .product(name: "NopeCore", package: "NopeKit"),
            .product(name: "NopeCapture", package: "NopeKit"),
            .product(name: "NopeDevelop", package: "NopeKit"),
            .product(name: "NopeSigning", package: "NopeKit"),
            .product(name: "NopeViewfinder", package: "NopeKit"),
            .product(name: "NopeWatchLink", package: "NopeKit"),
        ],
```

A project outside this repository depends on it by its address instead:
`.package(url: "https://github.com/Photivra/nope-camera.git", from: "1.3.0")`. Swift Package
Manager then names the package after the address's last part, so each product is
`.product(name: "NopeCore", package: "nope-camera")`. That line resolves once version 1.3.0 is
tagged; until then, use the path form from a copy of the repository. In Xcode, the example app
adds the package by its local path (`../..`) under the project's package dependencies, and links
`NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning` and `NopeViewfinder`.

Import the products with a plain `import`. Declarations that are public but not promised are
marked `@_spi(NopeInternals)`; you can reach them only by writing
`@_spi(NopeInternals) import NopeCore`, which says in your code that the version rules don't apply
to them ([PACKAGE.md](PACKAGE.md), "Three tiers"). The example app and Photivra Nope Camera itself
use none of them.

**One part comes as a binary.** The C2PA library, `C2PAC`, comes from
[c2pa-swift-offline](https://github.com/Shackelford-Creative/c2pa-swift-offline), a Swift package
that SwiftPM downloads as a release asset and checks against the checksum its own `Package.swift`
pins. Its `docs/BUILDING.md` shows how to build the same file yourself.

**Your app's privacy manifest names what the package reads.** The package's modules are linked into
your app, so your `PrivacyInfo.xcprivacy` declares the required-reason API categories they use:
`UserDefaults` for the settings (NopeCore), system boot time for timing frames and the
sound level (NopeCapture, NopeDevelop and NopeViewfinder: `ProcessInfo.systemUptime`), disk space for the room a recording needs (NopeCapture: `SystemFreeSpace`, a
time-lapse and a video with a LUT), and file timestamps for the C2PA library (NopeSigning). The
example app's manifest, `Examples/ExampleCamera/ExampleCamera/PrivacyInfo.xcprivacy`, declares
these four with the reasons Photivra Nope Camera uses; read Apple's list of reasons and choose the
ones that fit your app. An extension or a Watch app declares only what the modules it links use.

## Give your app its names and configuration

The package has no default name and no default configuration. Your app passes both, so forgetting
one is a compile error, not an app that writes someone else's name into its photos.

**The brand.** `NopeBrand` holds the names the package writes into files and logs: the app's full
name, the signer's name in each Content Credentials claim, the certificate's name, the software tag
written to each photo, and the log subsystem. From
[`ExampleConfiguration.swift`](../Examples/ExampleCamera/ExampleCamera/ExampleConfiguration.swift):

```swift
static let brand = NopeBrand(
    fullName: "Example Camera", signerName: "Example Camera",
    certificateName: "Example Camera signer", softwareName: "Example Camera",
    logSubsystem: "org.example.camera")
```

**The configuration.** `NopeConfiguration` holds every other choice: the metadata policy, the
factory settings and the factory camera, the details that come on when the person turns off
Remove All Optional Details, the details with a switch of their own outside it, how copies are
developed, the generic camera model's text, the DNG's preview, the Last Photo viewer's limits, the
capture options, the timings and warning thresholds, and the controls' lists and limits. Every argument is required. The example writes all of them out:

```swift
static func make(factorySettings: NopeSettingsSnapshot) -> NopeConfiguration {
    NopeConfiguration(
        metadataPolicy: .documented,
        factorySettings: factorySettings,
        factoryCamera: .factory,
        itemsOnWhenCustomizing: [.dateAndTime], itemsOutsideRemoveAll: [],
        development: DevelopmentOptions(
            luminanceNoiseReduction: 0, colorNoiseReduction: 0, sharpness: 0, lensCorrection: false,
            detail: 0, moireReduction: 0, localContrast: 0, localToneMapping: 0, toneCurveAmount: 0,
            look: .none),
        metadataText: MetadataTextOptions(genericCameraModel: "Camera")!,
        dngPreview: .none,
        viewer: ViewerLimits(
            maximumRecords: 10, maximumPreviews: 2, previewMaximumPixelSize: 1024,
            maximumHeldFileBytes: 33_554_432, thumbnailPixelSize: 128, previewQuality: 0.8),
        capture: CaptureOptions(
            raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
            processed: ProcessedCaptureOptions(
                qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
                fastCapturePrioritization: false, constantColor: false,
                contentAwareDistortionCorrection: false, compressionQuality: .maximum)!,
            stabilizesBrackets: false, preferredBayerFormats: [],
            processedContainer: .heifWhereAvailable, preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice),
        timing: timing,
        drive: drive)
}
```

The factory settings are a `NopeSettingsSnapshot`. A setting the snapshot leaves out has the
package's built-in value, listed in [PACKAGE.md](PACKAGE.md), "Each setting's built-in value". The
example starts from those values and changes one, the formats saved:

```swift
static var factorySettings: NopeSettingsSnapshot {
    let builtIn = NopeSettings(store: InMemorySettingsStore(), configuration: make(factorySettings: .empty))
    var values = FactorySettings(builtIn)
    _ = values.save.setFormat(.heif, isSelected: true)
    _ = values.save.setFormat(.raw, isSelected: false)
    return NopeSettingsSnapshot(factory: values)
}
```

`CameraModel` also takes the timings (`TimingOptions`) and the controls' lists and limits
(`DriveOptions`) directly; the example passes the same values it puts in the configuration.

### Customizing Photivra Nope Camera's configuration, file by file

A developer who starts from a copy of Photivra Nope Camera rather than from the example changes
one folder, [`App/NopeUI/Configs/`](../App/NopeUI/Configs/) (decision 212). Every value the app
passes to the package is there, one Swift file per configuration, and the app's wiring only reads
them. Each file's comments say what it controls and what another app may change. The folder's
[`README.md`](../App/NopeUI/Configs/README.md) lists the files with each value.

| File | What it sets | What to change for your app |
| --- | --- | --- |
| `BrandConfig.swift` | `NopeBrand.app`: the names written into files and signatures, and the log subsystem | Every name, the log subsystem included |
| `Brand.xcconfig` | What Xcode needs before any Swift runs: `NOPE_BUNDLE_IDENTIFIER`, `NOPE_APP_GROUP_IDENTIFIER` (named after the bundle identifier), `NOPE_DISPLAY_NAME` (the Home Screen name) and `NOPE_CONTROL_KIND_PREFIX`. `Config/Base.xcconfig` includes it by path; it is not compiled into a target | Each identifier and the Home Screen name. Keep the control kind prefix the same from one release to the next: a placed control stops working when its kind changes |
| `MetadataConfig.swift` | The metadata policy (`MetadataPolicy.documented`), the details that come on when the person turns off Remove All Optional Details (none), the details with a switch of their own outside it (Lens Correction Instructions and Noise Data), and the text written in place of a hidden camera model ("Generic camera") | Another policy (it is then your allowlist to document), any set of `MetadataItem`s for each list, any printable ASCII text that names no device |
| `FactorySettingsConfig.swift` | Every setting's first value, written out as `FactorySettings`, and the camera the app opens on (`CameraSetup.factory`) | Any value of each setting, and any `CameraSetup` |
| `CaptureConfig.swift` | The capture options: single-frame Bayer RAW on every lens that has it, a processed photo at `.speed` with every processing switch off on the others, HEIF where the lens offers HEVC, at maximum quality | Any of these values. With processing switches on, the processed photos are your app's own processing to describe |
| `DevelopmentConfig.swift` | How the HEIF and JPEG copies are developed: noise reduction, sharpening, lens correction, detail, moiré reduction, local contrast and local tone mapping all off, no global tone curve (`toneCurveAmount` 0), and no look (no tone curve or color table) | Any amount from 0 to 1, a tone curve amount up to 1 (the decoder's full curve), lens correction on, and a look of your own. To let the person choose lens correction for their copies, offer `DevelopedFileOptions.lensCorrection` in your settings, or set it in your factory settings: with it on, the copies are developed from a DNG that holds the camera's lens correction instructions |
| `FilesConfig.swift` | The DNG's preview for file browsers, the Last Photo viewer's limits, and the copies' compression, size and HEIF bit depth, which the app applies to the save settings it hands the camera (`FilesConfig.withCopyQuality(_:)`) | `.none` for no preview or another size within `DNGPreviewOptions`'s bounds, other limits within `ViewerLimits`'s, and any `CompressionQuality`, `OutputSize` and `HEIFBitDepth` or the person's own choice |
| `DriveConfig.swift` | The controls' lists and limits (`DriveOptions`): bracket sizes and steps, astro runs, Interval Shooting's lists, the most frames of a burst, the torch's levels, the longest preset name | Any lists. The Siri and Shortcuts actions in `App/NopeApp/Intents/` repeat some of these as constants, and the manual states several, so change those with them |
| `TimingConfig.swift` | The timings and warning thresholds (`TimingOptions`): the idle pause, the viewfinder's lower rate, the storage and battery warnings, the level a series stops at, the dimmed screen and the Live Activity's times | Any values. Several are stated to the person in the interface's text, so change that text with them |
| `VideoConfig.swift` | Video (`VideoOptions` and `VideoSettings`): the formats offered, the formats to start with, and every video setting's first value. An app that gives `CameraModel.video` no options has no Video | Any formats and any values |
| `ViewfinderConfig.swift` | The viewfinder's color while it has no picture, and how often the level reads motion. They are arguments of `Viewfinder`, `ViewfinderPlaceholder` and `MotionGravitySource`, not fields of `NopeConfiguration` | Any values |
| `NormalContrastConfig.swift` | The bundled tables, made from ACES 2.0, that show Log video with normal contrast on the viewfinder | A table of your own, or none |
| `RedViewfinderConfig.swift` | Red Viewfinder's color table for Night Mode, a `ColorLookupTable` built in code. Its brightness cap and shadow lift are placeholders until a device check sets them | A table of your own, or none |
| `PictureStylesConfig.swift` | The library's size, the color space a style is applied in, and how a style is written into the DNG as develop settings (`DNGLookOptions`: a base curve for this app's development, a group name and a generic name) | Any of these values. Pass no `DNGLookOptions` to `PhotoSaver` to write no style into a DNG; the base curve fits a development with no tone curve, so measure your own or pass `nil` |
| `NopeConfiguration+App.swift` | `NopeConfiguration.app`, put together from the files above | Nothing, unless you add or remove a file |

Three things to know when you change this folder:

1. **The tests pin every value.** `App/NopeAppUnitTests/AppConfigurationTests.swift` holds each
   value against one written out in the test, so a change fails a test until you change the test
   too. That is on purpose: Photivra Nope Camera's statements about privacy and processing rest on
   these values, and the failing test is the point at which those statements are reviewed. Keep
   the tests, with your values, for your app's statements.
2. **Which targets compile it.** The folder is a synchronized group of its own in
   `App/NopeCamera.xcodeproj`, compiled by the app, the Lock Screen camera, the controls and the
   unit tests, and left out of the `NopeUI` framework, which takes no configuration. A new Swift
   file here must also be unchecked from the `NopeUI` target's membership, or the framework
   compiles a second copy.
3. **What is not here.** The interface's strings, Honesty text and manual name Photivra Nope
   Camera and describe what it does; they are content in `App/NopeUIResources/` and `manual/`,
   not configuration. The app icon is in `App/NopeApp/AppIcon.icon` and
   `App/NopeWatch/AppIcon.icon`.

## Wire the camera

An app makes one `CameraModel` and one `PhotoSaver`, from the package's adapters and its own
configuration. The example's wiring is in
[`ExampleCameraApp.swift`](../Examples/ExampleCamera/ExampleCamera/ExampleCameraApp.swift). The
camera model uses the device's cameras, or the package's simulated backend in the Simulator, which
has no camera:

```swift
@MainActor
static func makeModel() -> CameraModel {
    let configuration = ExampleConfiguration.configuration
    #if targetEnvironment(simulator)
    let backend: any CaptureBackend = SimulatedCaptureBackend(
        permission: .authorized,
        capabilities: DeviceCapabilities(lenses: [
            Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1),
            Lens(id: "front", kind: .front, bayerRAWFormat: nil),
        ]),
        capturePreference: configuration.capture.preference)
    #else
    let backend: any CaptureBackend = AVFoundationCaptureBackend(
        brand: ExampleConfiguration.brand, capture: configuration.capture)
    #endif
    return CameraModel(
        driveOptions: ExampleConfiguration.drive, timingOptions: ExampleConfiguration.timing,
        backend: backend, saver: makeSaver())
}
```

The saver develops each RAW, signs each file when the person turns signing on, reads every file
back against the metadata policy, and hands only clean files to the save destination:

```swift
@MainActor
static func makeSaver() -> PhotoSaver {
    let brand = ExampleConfiguration.brand
    let configuration = ExampleConfiguration.configuration
    return PhotoSaver(
        developer: RAWDeveloper(options: configuration.development),
        signer: ContentCredentialsSigner(
            keyProvider: platformKeyProvider(),
            generator: ClaimGenerator(name: brand.signerName, version: ExampleConfiguration.version),
            certificateName: brand.certificateName),
        reader: ImageIOReadBack(), library: FolderLibrary.standard,
        appVersion: ExampleConfiguration.version, softwareName: brand.softwareName,
        metadataPolicy: configuration.metadataPolicy, metadataText: configuration.metadataText,
        dngPreview: configuration.dngPreview, viewer: configuration.viewer,
        pictureStyleOptions: ExampleConfiguration.lookRendering)
}
```

The example saves into a folder of its own (`FolderLibrary`, below). To save to Photos, pass
`PhotoKitLibrary(brand:)` from `NopeCapture`, as the outside-consumer project does
([`ConsumerCamera.swift`](../Tools/PackageConsumer/Sources/PackageConsumer/ConsumerCamera.swift)).
It asks for add-only access, so the app can't read the person's library.

The person's settings come from `NopeSettings`, on a settings store and the configuration. The app
hands the camera the save settings whenever they change, and runs location only while its switch
is on and the camera is running:

```swift
.onChange(of: settings.save, initial: true) { _, save in model.saveSettings = save }
// …
// Location runs only while its switch is on and the camera is running.
.task(id: [settings.metadata.isOn(.location), model.sessionStatus == .running]) {
    if model.location !== location { model.location = location }
    await location.update(
        isOn: settings.metadata.isOn(.location), cameraIsRunning: model.sessionStatus == .running)
}
```

## Add video

Video is off until your app turns it on: an app that gives `CameraModel.video` no options shows no
Video, records nothing and is never asked for the microphone. To turn it on, pass what the package
can't choose for you. The outside-consumer project does this in
[`ConsumerVideo.swift`](../Tools/PackageConsumer/Sources/PackageConsumer/ConsumerVideo.swift).

**The formats and the clip names.** `VideoOptions` names the formats your app offers, the ones it
starts with, in order, the HEVC data rate, and how a recording on a drive is named:

```swift
static let options = VideoOptions(
    offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.standard], hevcDataRate: .high,
    clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G"))
```

**What a video says about itself.** `MovieMetadataOptions` holds the policy every recording is
checked against, your app's name and version, and what the timecode does while the date is not kept:

```swift
static let metadata = MovieMetadataOptions(
    policy: .documented, softwareName: ConsumerConfiguration.brand.softwareName, appVersion: "1.0",
    timecodeWithoutDate: .fromZero)
```

**The camera backend.** A video recorded with a LUT needs a renderer, which your app passes because
`NopeCapture` doesn't depend on `NopeDevelop`:

```swift
static func makeBackend() -> AVFoundationCaptureBackend {
    AVFoundationCaptureBackend(
        brand: ConsumerConfiguration.brand, capture: ConsumerConfiguration.configuration.capture
    ) { look in
        let renderer = MovieLookRenderer(look: look)
        return { try renderer.render($0, into: $1) }
    }
}
```

**The saver of the recordings, and the drives.** The model takes them after it is made. Leave out
the storage, and `savingToDrives(of:)`, in an app that saves to Photos only:

```swift
let model = CameraModel(
    driveOptions: ConsumerConfiguration.drive, timingOptions: ConsumerConfiguration.timing,
    backend: makeBackend(), saver: ConsumerPipeline.makeSaver().savingToDrives(of: storage))
model.video.options = options
model.video.metadataOptions = metadata
model.video.pictureStyleOptions = PictureStyleRenderingOptions(tableSpace: .sRGB)
model.video.storage = storage
model.video.saver = RecordingSaver(
    library: PhotoKitMovieLibrary(brand: brand), rewriter: SystemMovieRewriter(brand: brand),
    signer: ContentCredentialsSigner(
        keyProvider: platformKeyProvider(), generator: ClaimGenerator(name: brand.signerName, version: "1.0"),
        certificateName: brand.certificateName),
    storage: storage,
    pictures: MoviePictures(
        reader: SystemMovieFrameReader(),
        previewer: ImageIOPreviewer(
            maximumPixelSize: configuration.viewer.previewMaximumPixelSize,
            quality: configuration.viewer.previewQuality),
        limits: configuration.viewer),
    freeBytes: SystemFreeSpace.bytes(at:))
```

`storage` is a `SystemExternalStorage(brand:)`. To keep videos in a place of your own, pass any
`MovieLibrary` in place of `PhotoKitMovieLibrary`.

**What else your app has:**

- `NSMicrophoneUsageDescription` in its `Info.plist`.
- The person's choices, `NopeSettings.video`, sent with `.video(.setSettings(_:))` when the camera
  appears and when they change. Your factory settings hold each one's first value
  (`FactorySettings.video`); `VideoSettings.neutral` is the package's.
- `CameraModel.observeSound()` and, with drives, `observeDrives()`, each in a task of the camera
  screen.
- An interface for it: [BUILDING-AN-INTERFACE.md](BUILDING-AN-INTERFACE.md), "Video".

**What the package fixes.** With a LUT and the unmodified file both recorded, two files at once, 4K
stops at 30 frames a second (`VideoPlan.fastestRateOfTwoFiles`) and open gate at 25
(`VideoPlan.fastestRateOfTwoOpenGateFiles`), because an iPhone 16 Pro Max lost frames in both files
at 60 and at 30. `VideoChoices.frameRatesTooFastForTwoFiles` lists the rates to dim.

## Write the interface

Your interface reads the model's state and sends it intents; it holds no rules of its own.
[BUILDING-AN-INTERFACE.md](BUILDING-AN-INTERFACE.md) says what to read and what to send for every
part of the camera, and the DocC article "Building an interface" walks through a minimal one.

The example's camera screen,
[`CameraView.swift`](../Examples/ExampleCamera/ExampleCamera/CameraView.swift), starts the camera
when it appears, keeps the model's events running while it is shown, and gives each state a
presentation:

```swift
var body: some View {
    content
        .task { await model.send(.start) }
        .task { await model.observeEvents() }
}
```

In the ready state it shows the viewfinder, a lens picker that is disabled while the lens can't be
changed, the format and the last result, and a shutter that is enabled only while it can be
pressed:

```swift
Picker("Lens", selection: Binding(
    get: { model.selectedLensID },
    set: { id in if let id { Task { await model.send(.selectLens(id)) } } }
)) {
    ForEach(lenses) { lens in Text(Self.name(of: lens.kind)).tag(Optional(lens.id)) }
}
.pickerStyle(.segmented)
.disabled(model.lensChangeBlocker != nil)
```

It says plainly when a lens saves the camera's processed photo instead of RAW, and says whether
each saved photo is signed:

```swift
static func text(for format: CaptureFormat) -> LocalizedStringResource {
    switch format {
    case .bayerRAW: "Format: RAW, one frame"
    case .processedFallback(.heif): "Format: HEIF, processed by the camera"
    case .processedFallback(.jpeg): "Format: JPEG, processed by the camera"
    // A format the app adds itself (`AddedPhotoFormat`): say what its own capture step does.
    case .added: "Format: added by the app"
    }
}
```

Settings go through `NopeSettings`' setters, which apply the rules and save the change
([`SettingsView.swift`](../Examples/ExampleCamera/ExampleCamera/SettingsView.swift)):

```swift
Toggle("Remove All Optional Details", isOn: Binding(
    get: { settings.metadata.removesAllOptionalDetails },
    set: { settings.setRemovesAllOptionalDetails($0) }))
```

Factory Defaults is a preset (`SettingsPresets`), which resets the settings and the camera
together:

```swift
Button("Reset", role: .destructive) {
    Task { await presets.apply(.factoryDefaults, camera: model, location: location) }
}
```

The example's three screens:

| Camera | Settings | About |
| --- | --- | --- |
| ![Example Camera's camera screen, with the viewfinder placeholder, the lens picker, the format line and the shutter](design/screens/example-camera.png) | ![Example Camera's settings: Remove All Optional Details, Location, Sign Each Photo and Reset to Factory Defaults](design/screens/example-settings.png) | ![Example Camera's About screen: its name and version, the license line and the notices](design/screens/example-about.png) |

## The extension points

Each point is a value or a protocol your app passes. The package has no default for any of them.

| Point | What you pass | In the example |
| --- | --- | --- |
| Settings store | Any `SettingsStoring`. The package has `UserDefaultsSettingsStore` and `InMemorySettingsStore` | `settingsStore(arguments:)` below |
| Settings of your own | An `AppSetting` for each, read and changed through `NopeSettings` ([STORED-DATA.md](STORED-DATA.md)) | Not used |
| Updates of your stored data | A list of `StoredDataUpdate`, run before `NopeSettings` is created ([STORED-DATA.md](STORED-DATA.md)) | Not used |
| Configuration | `NopeConfiguration`, every value required | `ExampleConfiguration.configuration` (above) |
| Metadata policy | A `MetadataPolicy`. The package names one, `MetadataPolicy.documented`, the allowlist that [PRIVACY.md](PRIVACY.md) documents | `.documented` |
| Factory settings | A `NopeSettingsSnapshot`; `NopeSettingsSnapshot.empty` leaves every setting at its built-in value | HEIF only (above) |
| Factory camera | A `CameraSetup`; `CameraSetup.factory` is full auto on the default lens | `.factory` |
| Details on when customizing | The set of `MetadataItem`s that come on when the person turns off Remove All Optional Details | `[.dateAndTime]` |
| The chosen appearance | `AppearanceIdentifier`, an open identifier the package stores and gives back; what it means is your app's | Not used |
| Save destination | Any `PhotoLibrary`. The package has `PhotoKitLibrary` | `FolderLibrary` below |
| Viewfinder and its color table | `Viewfinder(source:background:)` from `NopeViewfinder`, with `viewfinderColorTable(_:)` and a `ColorLookupTable` | `Warm.cube` below |
| The picture alone on a connected monitor | `cleanMonitorPicture(_:)` with a `MonitorPicture` on the viewfinder, from `NopeViewfinder` (iOS 27); `nil` leaves the system's mirroring | Not used |
| Location, motion, the Watch link | `CoreLocationProvider` and `MotionGravitySource` from `NopeCapture`; `PhoneWatchSession` and `WatchSessionLink` from `NopeWatchLink`, with `WatchAppMessages` for your own messages | Location (above) |
| LUTs your app comes with, and where LUTs are kept | `PictureStyle.builtIn(…)` styles passed to `PictureStyles(store:capacity:builtIn:)`; any `PictureStyleStoring`, with `PictureStyles.reload()` after something else wrote it ([STORED-DATA.md](STORED-DATA.md)) | Warm Look below |
| A photo format of your own | An `AddedPhotoCapturing` for the camera and an `AddedFileChecking` for the saver ("A photo format of your own" below) | Not used |
| Video | `VideoOptions`, `MovieMetadataOptions` and a `RecordingSaving` on `CameraModel.video` ("Add video" above) | Not used |
| Where videos go | Any `MovieLibrary`. The package has `PhotoKitMovieLibrary` | Not used |
| External drives | Any `ExternalStorage`, on `CameraModel.video.storage` and with `PhotoSaver.savingToDrives(of:)`. The package has `SystemExternalStorage` | Not used |
| Tables that preview Log video | `ViewfinderTables`, on any `PictureStyleStoring`, with `viewfinderColorTable(_:input:)` | Not used |
| Development, signing, reading back | Any `PhotoDeveloping`, `PhotoSigning` (or a `SigningKeyProvider` for the package's signer) and `MetadataReading` | The package's own |

**Settings store.** The example keeps the settings in memory for one launch when a launch argument
asks for it, and otherwise in the app's standard defaults (`ExampleConfiguration.swift`):

```swift
static func settingsStore(arguments: [String]) -> any SettingsStoring {
    arguments.contains(inMemorySettingsArgument) ? InMemorySettingsStore() : UserDefaultsSettingsStore(.standard)
}
```

How to read, change, extend, update and delete what is stored is in
[STORED-DATA.md](STORED-DATA.md), with a list of every stored value.

**Save destination.** [`FolderLibrary.swift`](../Examples/ExampleCamera/ExampleCamera/FolderLibrary.swift)
writes each file into a folder of the app's container, with complete file protection, instead of
Photos. The files it is given have already been read back against the metadata policy:

```swift
func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for asset in assets {
            for file in [asset.primary] + [asset.alternate].compactMap(\.self) {
                let url = folder.appending(path: "\(UUID().uuidString).\(Self.fileExtension(of: file.format))")
                try file.data.write(to: url, options: [.completeFileProtection, .withoutOverwriting])
            }
        }
    } catch {
        throw .saveFailed
    }
}
```

**Viewfinder color table.** The example reads a `.cube` file it bundles. The table changes only
what the screen shows, never a photo:

```swift
static let viewfinderTable: ColorLookupTable? = Bundle.main.url(forResource: "Warm", withExtension: "cube")
    .flatMap { try? Data(contentsOf: $0) }
    .flatMap { try? ColorLookupTable(cubeFile: $0) }
```

and sets it on the viewfinder (`CameraView.swift`):

```swift
Viewfinder(source: source, background: .black)
    .viewfinderColorTable(ExampleConfiguration.viewfinderTable)
    .accessibilityHidden(true)
```

**A LUT the app comes with.** The example makes one LUT from the same table
(`ExampleConfiguration.swift`), with a fixed identifier of its own:

```swift
static func builtInLooks(name: String) -> [PictureStyle] {
    [viewfinderTable.flatMap { PictureStyle.builtIn(named: name, id: warmLookID, table: $0) }].compactMap(\.self)
}
```

lists it, with no room for an imported one, and gives the camera the list (`ExampleCameraApp.swift`):

```swift
@State private var looks = PictureStyles(
    store: PictureStyleFileStore(folder: ExampleConfiguration.looksFolder), capacity: 0,
    builtIn: ExampleConfiguration.builtInLooks(name: String(localized: "Warm")))
// …
.onChange(of: looks.library, initial: true) { _, library in model.pictureStyles = library }
```

The saver is told how a LUT's table is read (`pictureStyleOptions:`), and the Warm Look switch in
Settings chooses the LUT by its identifier (`NopeSettings.setChosenPictureStyle(_:)`). The copy then
has the LUT's colors, and the switch says that this is processing. Photivra Nope Camera comes with
no LUT: the person imports their own.

Photivra Nope Camera builds its Red Viewfinder table in code instead
(`App/NopeUI/Configs/RedViewfinderConfig.swift`). Motion and the Watch link are not in the
example; Photivra Nope Camera wires them in `App/NopeApp/NopeApp.swift` (`MotionGravitySource`
for the level, `PhoneWatchSession` for the watch).

### A photo format of your own

The package captures one kind of RAW itself, single-frame Bayer RAW, and the camera's processed
HEIF or JPEG on a lens without it. An app that wants another photo format the device has adds it
with two pieces of its own code. The package holds no code for any such format, and what it says
about its own photos is never said of yours.

1. **The capture step,** an `AddedPhotoCapturing` (`NopeCapture`), passed to
   `AVFoundationCaptureBackend.init(brand:capture:addedFormats:makeRenderer:)`. It has four
   methods, each called on the capture session's queue:
   - `formats(of:camera:)` names the formats a camera offers, each an `AddedPhotoFormat`: an
     identifier of yours, the file's kind (`.raw` for a DNG, `.heif` or `.jpeg`), whether the
     device may merge frames for it, and its photo sizes. They appear as `Lens.addedFormats`.
   - `prepare(_:camera:for:size:)` sets the photo output up for the format, inside the session's
     configuration; return `false` and the session fails to start rather than take another format.
   - `photoSettings(for:size:output:)` returns the settings of one photo.
   - `file(of:in:metadata:)` returns the file of the photo the camera delivered.
2. **The file check,** an `AddedFileChecking`, passed with
   `PhotoSaver.checkingAddedFormats(with:)`. `prepared(_:plan:)` is handed the captured file and
   returns the file to save, with everything removed that your policy doesn't allow.
   `accepts(_:signed:plan:)` is then asked about each file as it was read back, before and after
   signing. The saver fails closed: without a checker, or when either method refuses, the photo is
   not saved.

The person, or your app, chooses the format with `CameraIntent.setAddedFormat(_:)` and an
`AddedFormatChoice` (the identifier and a photo size); `nil` returns to the package's formats.
`CameraModel.offeredAddedFormats` lists what the selected lens offers and `CameraModel.addedFormat`
is the one in use. The package doesn't store the choice: send it again after each launch.

What the package does with such a photo:

- A DNG is developed to the HEIF and JPEG copies the person selected, by the same `PhotoDeveloping`
  as any RAW, and each copy is checked against your metadata policy as every copy is. A HEIF or
  JPEG is saved as that one file.
- Nothing is written into the captured file: no preview, lens correction instructions or LUT.
- A signed file says "Captured by … in a format the app added, which the device's camera may have
  processed.", and a copy "Developed by … on the device from a photo in a format the app added, which
  the device's camera may have processed." Where `mayMergeFrames` is `true`, its source type is
  the one for a picture computed from several frames.
- `CaptureFormat.isBayerRAW` is `false`. Write your own name and statement for the format in your
  interface, and say only what your capture step does.
- An exposure bracket and the comparison shot are not taken in an added format, and
  `CameraModel.selectedLensDistortionCorrection` is `nil`.

Photivra Nope Camera adds no format. `Tools/PackageConsumer` holds a capture step and a checker
that compile against the stable tier.

An app that passes its own `PhotoDeveloping`, `SigningKeyProvider` or `PhotoLibrary` owns what that
code does: the package's guarantees bind its own implementations. What any adapter writes is still
read back against your metadata policy before it is saved.

## Your app's statements, and how to check them

The package keeps no list of promises (decision 209). Each statement your app shows about privacy
or processing is your app's own: you write it from what your app passes, and you check it.

- **A statement about metadata is true only for the policy your app passes.** `.documented` is the
  allowlist that [PRIVACY.md](PRIVACY.md) documents and the device tag check in
  [TESTING.md](TESTING.md) verifies. Another policy is yours to document and verify.
- **A statement about processing rests on your capture and development options.** With processing
  switches on, or with a look of your own, the copies and processed photos are your app's own
  processing to describe.
- **What holds whatever you pass:** metadata built from the allowlist and the fail-closed read-back
  against your policy, metadata removed through system APIs only, the package's fixed text rules,
  the most private save settings when stored ones can't be read, one checked single-frame Bayer
  RAW per photo, and no network calls in the package's modules.

Photivra Nope Camera's statements are on its Honesty screen and its first-run view, with their
wording in `App/NopeUIResources/Honesty.xcstrings`. They describe Photivra Nope Camera's values,
not the package's. If your app shows a statement like one of them, check it against your own
values first.

How this repository checks its apps, which you can follow for yours:

- **Pin your values with a test.** `AppConfigurationTests` (in `App/NopeAppUnitTests/`) holds every
  configuration value of Photivra Nope Camera against one written out in the test. The example's
  tests, `Examples/ExampleCamera/ExampleCameraTests/`, cover its two extension points.
- **The repository's checks.** `scripts/check-security.sh --scope app` (no networking, no
  analytics, no `print`, private logs) and `scripts/check-no-ai.sh --scope app` (no AI or
  machine-learning framework) read `App/` and `Examples/`. `scripts/check-architecture.sh` fails
  when an example reaches past the stable tier (`@_spi(` or `@testable import` of a package
  module). `scripts/check-brand.sh --products <built app>` fails when a built app holds a Photivra
  value. These scripts are written for this repository's folders; for a project of your own they
  are a model to copy and adapt, not a ready-made check.

## The parts only an app can have

These can't be in a package: each needs an app target, an extension or the app's entitlements. The
example has none of them. Photivra Nope Camera's are in this repository; each calls the package
like the interface does and holds no rules of its own.

| Part | Where Photivra Nope Camera has it | What it uses from the package |
| --- | --- | --- |
| Siri and Shortcuts actions | `App/NopeApp/Intents/`: one App Intent per action, `NopeShortcuts.swift` for the phrases, and the Assistant Access check | Each intent hands a `ShortcutRequest` to a `ShortcutInbox`; the camera screen runs `CameraModel.serveShortcuts(from:settings:presets:)` (`App/NopeApp/NopeApp.swift`). `AssistantAccess` decides whether an action may run |
| Live Activity | `App/NopeApp/LiveActivity/SystemLiveActivities.swift` (starts and updates it), `App/Shared/SeriesActivity.swift` (its attributes, Stop intent and views) and `App/NopeControls/SeriesLiveActivity.swift` (its layouts) | `LiveActivityCoordinator` and `LiveActivityContent`, with the app's own `LiveActivityPresenting` |
| Lock Screen camera | `App/NopeCaptureExtension/NopeCaptureExtension.swift` (LockedCameraCapture), opened by `App/Shared/OpenCameraIntent.swift` | The same model and save pipeline as the app; the person's settings arrive as a `LockScreenSettingsCopy` in the intent's app context, because a capture extension can't read the App Group |
| Control Center and Lock Screen controls | `App/NopeControls/` (WidgetKit) and `App/Shared/SharedSettings.swift` (the App Group store) | `SharedSettingsStore`, `DarwinSettingsChangeSignal` and `NopeSettings` |
| Apple Watch app | `App/NopeWatch/`, a remote shutter; the phone's end is in `App/NopeApp/NopeApp.swift` | `WatchRemote` (NopeCore) with `WatchSessionLink`, and `PhoneWatchSession` on the phone (NopeWatchLink) |

To copy one, read its files and the matching section of [ARCHITECTURE.md](ARCHITECTURE.md) ("Siri,
Shortcuts, Control Center and the Lock Screen", "Live Activity", "Shared settings", "Apple Watch
remote shutter"). Each needs its own target, entitlements and privacy manifest in your project.

## Photivra Nope Camera's interface as a reference

Photivra Nope Camera's interface is a full interface built on the package's stable tier, with
plain imports only. You can read how it is set up as a reference for your own app (decision 213):

- **[`App/NopeUI/`](../App/NopeUI/)**: the interface's code, the `NopeUI` target of
  `App/NopeCamera.xcodeproj`. It is a static framework, linked into the app and into the Lock
  Screen camera, so each process holds one copy of `NopeCore`. Its logic, the code with no view in
  it, is in `App/NopeUI/Logic/`, held to 100% coverage.
- **[`App/NopeUIResources/`](../App/NopeUIResources/)**: its resources, built as
  `NopeUIResources.bundle` and copied into the app, the Lock Screen camera and the unit tests: the
  String Catalogs (`Localizable.xcstrings`, `Honesty.xcstrings`), the built manual and the notice
  files. `App/NopeUI/ModuleBundle.swift` finds the bundle.
- **[`App/NopeUI/Configs/`](../App/NopeUI/Configs/)**: every value the app passes to the package
  (above).
- **[`App/NopeAppUnitTests/`](../App/NopeAppUnitTests/)**: the interface's unit tests, a test
  target with no host app. It links the `NopeUI` framework and `NopeCore` and doesn't start the app.
- **The entry files that wire the package**: [`App/NopeApp/NopeApp.swift`](../App/NopeApp/NopeApp.swift)
  (the app) and
  [`App/NopeCaptureExtension/NopeCaptureExtension.swift`](../App/NopeCaptureExtension/NopeCaptureExtension.swift)
  (the Lock Screen camera).

These folders are a reference to read. They are not part of the package or of its stable tier:
they change with Photivra Nope Camera, in any release, without the version rules below.

License and permissions: to be written; awaiting legal review (decision 186).

## Run the tests

The package's own tests are the test targets of its six modules. One command runs exactly these,
with no UI test, no app target and no repository tooling. If you build a different interface on
the package, this is the command you need. If you keep Photivra Nope Camera's interface, also run
its unit tests, from the app's project with the `NopeUI` scheme, then the coverage gate over both
([TESTING.md](TESTING.md), "Unit tests and coverage"):

```sh
xcodebuild test -scheme NopeKit-Package \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' \
  -derivedDataPath DerivedData -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
  'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all'
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' \
  -derivedDataPath DerivedData-app -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
  'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all'
scripts/check-coverage.sh DerivedData --app DerivedData-app
```

Keep the `OTHER_SWIFT_FLAGS` line. Swift Testing runs tests in parallel, and without it a coverage
count can be lost, so a region that ran can show as not covered; the flag makes every count exact
and changes only coverage builds ([TESTING.md](TESTING.md) explains it).

The example app builds for a device with no signing, and runs its two unit tests on a Simulator:

```sh
xcodebuild build -project Examples/ExampleCamera/ExampleCamera.xcodeproj -scheme ExampleCamera \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -derivedDataPath <folder>
xcodebuild test -project Examples/ExampleCamera/ExampleCamera.xcodeproj -scheme ExampleCamera \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' CODE_SIGNING_ALLOWED=NO
```

The outside-consumer project's build is in [PACKAGE.md](PACKAGE.md), "The checks".

## Versions, and what "stable" means

The package's version is Photivra Nope Camera's version: the semantic-version tag of each release,
such as `v1.2.0`. [PACKAGE.md](PACKAGE.md) has the full rules and the list. In short:

- **Stable** declarations say "Stability: stable since" and a version, such as 1.2, in their documentation and are listed
  in `scripts/package-api-baseline.txt`. A change that breaks one is made only in a major version,
  after at least one minor release in which it is deprecated with its replacement named.
- **Public, not promised** declarations are marked `@_spi(NopeInternals)`. They may change in any
  release.
- **Raising a minimum platform** is a breaking change.
- **A new case** of a stable enumeration is an addition: write `@unknown default` in a `switch` over
  one.
- [UPGRADING.md](UPGRADING.md) says what to change in your app for each version.
- Each release's notes in `CHANGELOG.md` have a "For developers" part that lists what changed.

`scripts/check-package-api.sh` fails when the stable tier changes without a new baseline, and the
outside-consumer project fails to build when the stable tier loses something it uses.

## Reference

- The package's tiers, version rules and built-in values: [PACKAGE.md](PACKAGE.md)
- Writing an interface: [BUILDING-AN-INTERFACE.md](BUILDING-AN-INTERFACE.md)
- Stored data, and settings of your own: [STORED-DATA.md](STORED-DATA.md)
- Modules and data flow: [ARCHITECTURE.md](ARCHITECTURE.md)
- Tests and checks: [TESTING.md](TESTING.md)
- The API, one file per module: [api/](api/)
