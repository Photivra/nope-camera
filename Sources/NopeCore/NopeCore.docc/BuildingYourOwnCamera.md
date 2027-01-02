# Building your own camera

Build a camera app of your own on the package: pass your names and configuration, wire the
camera, and add your interface.

## Overview

The package gives an app the camera and its rules: one checked single-frame Bayer RAW per photo,
metadata built from the allowlist and read back before a file is saved, offline signing with a new
key for every file, and no network calls. It has no interface, no default name and no default
configuration: your app passes all three. The full guide, in the order a developer needs it, is
`docs/BUILDING-YOUR-OWN-CAMERA.md` in the repository; this article is its short form.

The code below is copied from the example app, `Examples/ExampleCamera/`, which is built in CI
with plain imports only, so it compiles. When this article and the example disagree, the example
is right.

License and permissions: to be written; awaiting legal review (decision 186).

### Pass your names

A ``NopeBrand`` holds the names the package writes into files and logs: the app's full name, the
signer's name in each Content Credentials claim, the certificate's name, the software tag and the
log subsystem. From `ExampleConfiguration.swift`:

```swift
static let brand = NopeBrand(
    fullName: "Example Camera", signerName: "Example Camera",
    certificateName: "Example Camera signer", softwareName: "Example Camera",
    logSubsystem: "org.example.camera")
```

### Pass your configuration

A ``NopeConfiguration`` holds every other choice, and each of its arguments is required: the
``MetadataPolicy`` (the package names one, ``MetadataPolicy/documented``), the factory settings as
a ``NopeSettingsSnapshot``, the factory camera as a ``CameraSetup``, the details that come on when
the person turns off Remove All Optional Details, the ``DevelopmentOptions`` of the copies, the
``MetadataTextOptions``, the ``DNGPreviewOptions``, the ``ViewerLimits``, the ``CaptureOptions``,
the ``TimingOptions`` and the ``DriveOptions``. A setting the factory snapshot leaves out has the
package's built-in value, listed in `docs/PACKAGE.md`.

Photivra Nope Camera writes each of its values in a file of its own in `App/NopeUI/Configs/`, and
the guide walks through that folder file by file.

### Wire the camera

Make one ``CameraModel`` on a ``CaptureBackend`` (`AVFoundationCaptureBackend` from `NopeCapture`
on a device, ``SimulatedCaptureBackend`` in the Simulator), with a ``PhotoSaver`` built from the
package's adapters. From `ExampleCameraApp.swift`:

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

The example saves into a folder of its own, a ``PhotoLibrary`` it writes; `PhotoKitLibrary` from
`NopeCapture` saves to Photos with add-only access. The person's settings are a ``NopeSettings``
on a ``SettingsStoring`` store and your configuration.

### Turn video on

Video is off until your app gives ``CameraModel/video`` its ``VideoOptions``, its
``MovieMetadataOptions`` and a saver, a ``RecordingSaver``. The app also needs
`NSMicrophoneUsageDescription`. The full guide's "Add video" has the code, and the values a person
can change are ``VideoSettings``.

### Keep and update your own data

An app's own settings are ``AppSetting`` values, read and changed through the same ``NopeSettings``.
Their ``AppSettingScope`` says whether presets, Factory Defaults and the Lock Screen camera's copy
include them. When a new version stores something in another way, a ``StoredDataUpdate`` changes it
once on each device. `docs/STORED-DATA.md` says how to manage everything the package stores, and lists
every stored value.

### Add your interface

Your interface reads the model's state and sends it intents, as <doc:BuildingAnInterface>
describes. Show the live picture with `Viewfinder` from `NopeViewfinder`, optionally through a
``ColorLookupTable``.

### Make your statements, and check them

The package keeps no list of promises. Each statement your app shows about privacy or processing
is your app's own, and is true only for the configuration your app passes: a statement about
metadata holds for the policy you pass, and ``MetadataPolicy/documented`` is the one that
`docs/PRIVACY.md` documents. Pin your values with unit tests, as Photivra Nope Camera's
`AppConfigurationTests` does.

### Read a full app

Photivra Nope Camera is built on the package's stable tier with plain imports, and its set-up is
in the repository to read: its interface in `App/NopeUI/` with its resources in
`App/NopeUIResources/`, its configuration in `App/NopeUI/Configs/`, its unit tests with no host
app in `App/NopeAppUnitTests/`, and the wiring in `App/NopeApp/NopeApp.swift` and
`App/NopeCaptureExtension/NopeCaptureExtension.swift`. None of it is part of the package's stable
tier. The guide also lists the parts only an app can have (Siri and Shortcuts, the Live Activity,
the Lock Screen camera, the controls and the watch app) and where Photivra Nope Camera has each.

### Rely on the stable tier

Declarations whose documentation says "Stability: stable since" and a version, such as 1.2, change only in a major
version, after a deprecation. Those marked `@_spi(NopeInternals)` are not promised and may change
in any release. `docs/PACKAGE.md` lists both and the version rules.
