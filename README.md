# Photivra Nope Camera

A free, open-source camera app for iPhone and iPad, with Android planned. It captures a photo with as little processing as the device allows, can sign it with C2PA Content Credentials (off by default), and saves it to Photos. The app makes no network calls and has no analytics.

**Status:** 1.2.0, the third App Store release (in review before release). The camera captures single-frame Bayer RAW (DNG) and saves it to Photos with only the metadata you allow, checked by reading each file back, and signed with Content Credentials only when signing is on (off by default). You can also save HEIF or JPEG, or save them in place of the RAW: the app develops each copy from the same single frame, with no frames merged, and with noise reduction, sharpening, local tone mapping and the tone curve turned off. You can import your own LUTs (`.cube` files, named picture styles in 1.2.0) for the photo copies, with or without a standard tone curve, and for HEVC · Processed video; the app comes with none for photo or video files. The design is in issue #1; the code layout is in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and how to run the tests is in [`docs/TESTING.md`](docs/TESTING.md).

## Requirements

Photivra Nope Camera supports the two latest versions of each operating system: iOS and iPadOS 26 and 27, and watchOS 26 and 27 for the Apple Watch app.

- **iPhone:** iPhone 11 and later and iPhone SE (2nd generation) and later, including iPhone Duo.
- **iPad:** iPad Pro 12.9-inch (3rd generation) and later, iPad Pro 11-inch (1st generation) and later, iPad Air (3rd generation) and later, iPad (8th generation) and later, and iPad mini (5th generation) and later.
- **Apple Watch:** Apple Watch Series 6 and later, Apple Watch SE (2nd generation) and later, and Apple Watch Ultra and later, paired with an iPhone running the app. The watch app is a remote shutter; it takes no photos itself. From 1.3.0 it also starts and stops a video on the iPhone.

These are the devices that run iOS, iPadOS and watchOS 26, as Apple lists them. Devices that run only an earlier version, such as iPhone XS, XS Max and XR, aren't supported. The app detects each camera feature at run time and shows only what the device supports.

**What was tested.** The real hardware for 1.0.0 is an iPhone 16 Pro Max (iOS 27.2.1), an iPad Air (5th generation) and an Apple Watch Series 10 (watchOS 27.2.1) paired with that iPhone. Other models, and iOS, iPadOS and watchOS 26, were tested only in Apple's Simulator, which has no real camera. Details and the known limits are in [`docs/TESTING.md`](docs/TESTING.md), "What was tested on real hardware".

**Unit tests.** All logic code has 100% unit test coverage, checked on every change to the code. Hardware code and screens are tested separately. What that covers and leaves out is in [`docs/TESTING.md`](docs/TESTING.md#unit-tests-and-coverage), "Unit tests and coverage".

## Languages

Version 1.2.0 is in English only. Spanish is in the backlog (#87). The interface is built for translation (every string is in a String Catalog, and layouts are tested with long text and right to left), so other languages can be added in later releases.

## The package

The code behind the app is a Swift package, NopeKit, that any camera app can be built on. It has six library products: `NopeCore` (the camera model, settings, metadata allowlist and save pipeline), `NopeCapture` (the AVFoundation camera and add-only Photos), `NopeDevelop` (RAW development to HEIF and JPEG), `NopeSigning` (offline Content Credentials), `NopeViewfinder` (the live viewfinder) and `NopeWatchLink` (the Apple Watch link). It has no interface of its own, and no default name or configuration: an app passes its own. Photivra Nope Camera is built on it like any other app, and its interface (`App/NopeUI/`) and configuration (`App/NopeUI/Configs/`) are in this repository as a reference to read.

### Quick start

Add the package to your app, in `Package.swift` or in Xcode with **File › Add Package
Dependencies…** and the same address:

```swift
.package(url: "https://github.com/Photivra/nope-camera.git", from: "1.3.0"),
```

Then add the products `NopeCore`, `NopeCapture`, `NopeDevelop` and `NopeViewfinder` to your target;
in `Package.swift` each is `.product(name: "NopeCore", package: "nope-camera")`. The line above
resolves once version 1.3.0 is released. The releases before it, 1.0.0 and 1.1.0, don't have this
interface; until then, use a copy of this repository by its path, as
[`Tools/PackageConsumer/Package.swift`](Tools/PackageConsumer/Package.swift) does.

The shortest app: a live viewfinder and a button that takes a photo and saves it to Photos. The
package has no default name or configuration, so most of the lines are the values your app
chooses.

<!-- quick-start:begin -->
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
<!-- quick-start:end -->

Show `QuickStartCamera()` in your app's window. Your app's `Info.plist` needs
`NSCameraUsageDescription` and `NSPhotoLibraryAddUsageDescription`. Run it on an iPhone or iPad
with iOS or iPadOS 26 or later; the Simulator has no camera (the example app uses
`SimulatedCaptureBackend` there). With these values the camera is in full auto on the default
lens, saves single-frame Bayer RAW where the lens has it, with only the details the package's
documented policy allows, and doesn't sign. This code is compiled in CI as
[`QuickStart.swift`](Tools/PackageConsumer/Sources/PackageConsumer/QuickStart.swift); the guide
below adds settings, signing and the other screens.

### Guides

- [`docs/BUILDING-YOUR-OWN-CAMERA.md`](docs/BUILDING-YOUR-OWN-CAMERA.md): the guide to building your own camera app on the package.
- [`docs/BUILDING-AN-INTERFACE.md`](docs/BUILDING-AN-INTERFACE.md): writing an interface on `NopeCore`.
- [`docs/PACKAGE.md`](docs/PACKAGE.md): what is stable and what is not promised, the version rules, and each setting's built-in value.
- [`docs/UPGRADING.md`](docs/UPGRADING.md): what to change in your app when you move to a newer version.
- [`Examples/ExampleCamera/`](Examples/ExampleCamera/): a small example app with its own brand, built on the stable tier.

License and permissions: to be written; awaiting legal review (decision 186).

## Website

The public site, [nope.photivra.com](https://nope.photivra.com/), holds the privacy policy, support and accessibility pages for people who use the app. It is built from `site/` with no JavaScript, cookies or analytics, and its words come from the files in this repository: the policy from [`docs/store/privacy-policy-draft.md`](docs/store/privacy-policy-draft.md), the statements from the App Store description, and the device list from "Requirements" above. To change it, edit those files or `site/`, then run `scripts/check-site.sh --preview` (it needs `npm ci --ignore-scripts` in `site/` once). To look at it in a browser, run `scripts/preview-site.sh`, which builds the site and serves it on `127.0.0.1` only. The design is [`docs/design/nope-site.md`](docs/design/nope-site.md); publishing is the maintainer's and is described in [`docs/RELEASING.md`](docs/RELEASING.md).

## License

© 2026 Shackelford Creative, LLC

The source code is licensed under the GNU General Public License, version 3 only (GPL-3.0-only); see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE).

The Photivra and Nope Camera names, the app icon, the logo and the wordmark are not covered by the license; see [`TRADEMARKS.md`](TRADEMARKS.md).

Third-party material is listed in [`THIRD_PARTY.md`](THIRD_PARTY.md). Photivra Nope Camera does not merge code from outside contributors; bug reports, ideas and security reports are welcome as described in [`CONTRIBUTING.md`](CONTRIBUTING.md). Coding agents start with [`AGENTS.md`](AGENTS.md); language models can use [`llms.txt`](llms.txt).

This product includes DNG technology under license by Adobe.
