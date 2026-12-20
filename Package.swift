// swift-tools-version: 6.2
// NopeKit: the modules behind Photivra Nope Camera, and behind any app built on them: logic
// (NopeCore, NopeCapture, NopeDevelop, NopeSigning), the live viewfinder (NopeViewfinder) and the
// Apple Watch link (NopeWatchLink). The app's interface, strings and manual are not part of the
// package: they are the app's own, in App/NopeUI and App/NopeUIResources (decision 209). See
// AGENTS.md, "Architecture: interface separate from logic", and docs/ARCHITECTURE.md. Import
// boundaries are checked by scripts/check-architecture.sh.

import PackageDescription

/// Settings shared by every target: Swift 6 language mode (strict concurrency) and no warnings.
let strictSettings: [SwiftSetting] = [
    .treatAllWarnings(as: .error),
]

/// The network-free C2PA library (`C2PAC`), built from c2pa-rs source by
/// `scripts/build-c2pa-lib.sh` with every network feature off, and published as a release asset
/// of this repository (`c2pa-lib/README.md`). Pinned by its SwiftPM checksum.
///
/// Set `NOPE_C2PA_LIB_FROM_SOURCE=1` to use a local build in `build/c2pa-lib/` instead, for example
/// to test a change to `c2pa-lib/` before it is published.
let c2paLibrary: Target =
    Context.environment["NOPE_C2PA_LIB_FROM_SOURCE"] == "1"
    ? .binaryTarget(name: "C2PAC", path: "build/c2pa-lib/C2PAC.xcframework")
    : .binaryTarget(
        name: "C2PAC",
        url: "https://github.com/Photivra/nope-camera/releases/download/c2pa-lib-v0.92.0-3/C2PAC.xcframework.zip",
        checksum: "f983c6edc5078ed31c6014b383510015415e8f94b3dab6ecf0cd20c32d94fb6d")

let package = Package(
    name: "NopeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .watchOS(.v26)],
    products: [
        .library(name: "NopeCore", targets: ["NopeCore"]),
        .library(name: "NopeCapture", targets: ["NopeCapture"]),
        .library(name: "NopeDevelop", targets: ["NopeDevelop"]),
        .library(name: "NopeSigning", targets: ["NopeSigning"]),
        .library(name: "NopeViewfinder", targets: ["NopeViewfinder"]),
        .library(name: "NopeWatchLink", targets: ["NopeWatchLink"]),
    ],
    dependencies: [
        // The C2PA library's Swift wrapper is vendored in Vendor/c2pa-swift (without its
        // networking code) and its C library is c2paLibrary above. These are the wrapper's own
        // dependencies, from Apple, pinned exactly (security/allowed-dependencies.txt).
        // NopeSigning also uses swift-certificates and swift-asn1 to build each photo's certificate.
        .package(url: "https://github.com/apple/swift-certificates.git", exact: "1.21.1"),
        .package(url: "https://github.com/apple/swift-asn1.git", exact: "1.7.4"),
        .package(url: "https://github.com/apple/swift-crypto.git", exact: "4.5.2"),
    ],
    targets: [
        c2paLibrary,
        // c2pa-swift v0.1.0, vendored and trimmed (Vendor/c2pa-swift/README.md). Third-party code
        // keeps its own Swift 5 language mode and isn't held to the warnings-as-errors setting.
        .target(
            name: "C2PA",
            dependencies: [
                "C2PAC",
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
                .product(name: "Crypto", package: "swift-crypto"),
            ],
            path: "Vendor/c2pa-swift/Sources/C2PA",
            swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "NopeCore", swiftSettings: strictSettings),
        // Links NopeSigning into an iOS executable for scripts/check-no-networking.sh only; never
        // shipped (Tools/NopeSigningLinkCheck/main.swift).
        .executableTarget(
            name: "NopeSigningLinkCheck", dependencies: ["NopeSigning", "NopeCore"],
            path: "Tools/NopeSigningLinkCheck", swiftSettings: strictSettings),
        .target(name: "NopeCapture", dependencies: ["NopeCore"], swiftSettings: strictSettings),
        .target(name: "NopeDevelop", dependencies: ["NopeCore"], swiftSettings: strictSettings),
        .target(
            name: "NopeSigning", dependencies: [
                "NopeCore", "C2PA",
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
            ],
            swiftSettings: strictSettings),
        // The live viewfinder (decision 183): the one module that imports SwiftUI, UIKit and
        // AVFoundation together.
        .target(name: "NopeViewfinder", dependencies: ["NopeCore", "NopeCapture"], swiftSettings: strictSettings),
        // Both ends of the Apple Watch link (decision 199). Its own module, because the watch app
        // can't link NopeCapture: watchOS has no PhotoKit.
        .target(name: "NopeWatchLink", dependencies: ["NopeCore"], swiftSettings: strictSettings),
        .testTarget(name: "NopeCoreTests", dependencies: ["NopeCore"], swiftSettings: strictSettings),
        .testTarget(
            name: "NopeCaptureTests", dependencies: ["NopeCapture", "NopeCore"], swiftSettings: strictSettings),
        .testTarget(
            name: "NopeDevelopTests", dependencies: ["NopeDevelop", "NopeCore"], swiftSettings: strictSettings),
        .testTarget(
            name: "NopeSigningTests",
            dependencies: [
                "NopeSigning", "NopeCore", "NopeDevelop", "C2PA",
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
            ],
            swiftSettings: strictSettings),
        // The contrast measurement the UI tests' accessibility audits use, unit-tested without
        // the app (issue #336); App/NopeCamera.xcodeproj builds its MeasuredContrast.swift into
        // the UI test target too.
        .testTarget(name: "ContrastMeasurementTests", swiftSettings: strictSettings),
        .testTarget(
            name: "NopeViewfinderTests", dependencies: ["NopeViewfinder", "NopeCapture", "NopeCore"],
            swiftSettings: strictSettings),
        .testTarget(
            name: "NopeWatchLinkTests", dependencies: ["NopeWatchLink", "NopeCore"], swiftSettings: strictSettings),
    ],
    swiftLanguageModes: [.v6]
)
