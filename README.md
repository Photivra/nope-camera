# Photivra Nope Camera

A free, open-source camera app for iPhone and iPad, and the Swift package it is built on.

- **As little processing as the camera allows.** Each RAW is a single Bayer frame (DNG), never several merged, and HEIF and JPEG copies are developed from that same frame. On a lens that can't save RAW, the app says so.
- **Video, labeled for what it is.** Each format says what the camera still does to it.
- **No network, no tracking.** No analytics, ads or accounts. Every saved file is read back, and the details you turned off are left out.
- **Signed, if you choose.** Content Credentials (C2PA) are off by default.

[App Store](https://apps.apple.com/us/app/id6838151647) · [Website](https://nope.photivra.com/) · [Help](https://nope.photivra.com/help/) · [Privacy](docs/PRIVACY.md) · [Changelog](CHANGELOG.md)

## Requirements

Photivra Nope Camera supports the two latest versions of each operating system: iOS and iPadOS 26 and 27, and watchOS 26 and 27 for the Apple Watch app.

- **iPhone:** iPhone 11 and later and iPhone SE (2nd generation) and later, including iPhone Duo.
- **iPad:** iPad Pro 12.9-inch (3rd generation) and later, iPad Pro 11-inch (1st generation) and later, iPad Air (3rd generation) and later, iPad (8th generation) and later, and iPad mini (5th generation) and later.
- **Apple Watch:** Apple Watch Series 6 and later, Apple Watch SE (2nd generation) and later, and Apple Watch Ultra and later, paired with an iPhone running the app. The watch app is a remote shutter; it takes no photos itself. From 1.3.0 it also starts and stops a video on the iPhone.

The app shows only the camera features the device supports.

**What was tested.** The real hardware for 1.0.0 is an iPhone 16 Pro Max (iOS 27.2.1), an iPad Air (5th generation) and an Apple Watch Series 10 (watchOS 27.2.1) paired with that iPhone. Other models, and iOS, iPadOS and watchOS 26, were tested only in Apple's Simulator, which has no real camera ([details and known limits](docs/TESTING.md#what-was-tested-on-real-hardware)).

## Languages

Version 1.3.0 is in English only.

## Build your own camera app

The app's code is a Swift package, NopeKit, that any camera app can be built on. It has six products: `NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning`, `NopeViewfinder` and `NopeWatchLink`. Your app passes its own name and configuration, and brings its own interface.

```swift
.package(url: "https://github.com/Photivra/nope-camera.git", from: "1.3.0"),
```

- [Quick start](docs/BUILDING-YOUR-OWN-CAMERA.md#quick-start): a viewfinder and a shutter button in one file, and the full guide.
- [Building an interface](docs/BUILDING-AN-INTERFACE.md) on `NopeCore`.
- [What is stable](docs/PACKAGE.md), and [upgrading](docs/UPGRADING.md) between versions.
- [Example app](Examples/ExampleCamera/), and this app's own [interface](App/NopeUI/) and [configuration](App/NopeUI/Configs/) as a reference.

License and permissions for apps built on the package: to be written; awaiting legal review (decision 186).

## Working on this repository

- [Architecture](docs/ARCHITECTURE.md): the modules and how a photo gets from the camera to Photos.
- [Testing](docs/TESTING.md): how to run the tests. All logic code has [100% unit test coverage](docs/TESTING.md#unit-tests-and-coverage); hardware code and screens are tested separately.
- [Website](docs/design/nope-site.md): built from `site/`; `scripts/preview-site.sh` shows it on your computer.
- [Contributing](CONTRIBUTING.md): bug reports and ideas are welcome; code from outside contributors is not merged.
- [Security](SECURITY.md): report a vulnerability privately, not in a public issue.
- Coding agents start with [`AGENTS.md`](AGENTS.md); language models can use [`llms.txt`](llms.txt).

## License

© 2026–2027 Shackelford Creative, LLC

The source code is licensed under the GNU General Public License, version 3 only (GPL-3.0-only); see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE). Third-party material is listed in [`THIRD_PARTY.md`](THIRD_PARTY.md).

The Photivra and Nope Camera names, the app icon, the logo and the wordmark are not covered by the license; see [`TRADEMARKS.md`](TRADEMARKS.md).

This product includes DNG technology under license by Adobe.
