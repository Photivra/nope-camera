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
        // The network-free C2PA library and its Swift wrapper (module C2PA): c2pa-rs built from
        // source with every network feature off, and c2pa-swift without its networking code
        // (https://github.com/Shackelford-Creative/c2pa-swift-offline, issue #401). The Apple packages
        // below are the wrapper's own dependencies, pinned exactly; NopeSigning also uses
        // swift-certificates and swift-asn1 to build each photo's certificate
        // (security/allowed-dependencies.txt).
        .package(url: "https://github.com/Shackelford-Creative/c2pa-swift-offline.git", exact: "1.0.1"),
        .package(url: "https://github.com/apple/swift-certificates.git", exact: "1.23.1"),
        .package(url: "https://github.com/apple/swift-asn1.git", exact: "1.7.4"),
        .package(url: "https://github.com/apple/swift-crypto.git", exact: "5.4.0"),
    ],
    targets: [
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
                "NopeCore", .product(name: "C2PA", package: "c2pa-swift-offline"),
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
                "NopeSigning", "NopeCore", "NopeDevelop", .product(name: "C2PA", package: "c2pa-swift-offline"),
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
            ],
            swiftSettings: strictSettings),
        // The contrast measurement the UI tests' accessibility audits use, unit-tested without
        // the app (issue #336); App/NopeCamera.xcodeproj builds its MeasuredContrast.swift into
        // the UI test target too.
        .testTarget(name: "ContrastMeasurementTests", swiftSettings: strictSettings),
        // The measurement of the rule on trial for the audits' text findings, built the same way
        // (docs/TESTING.md, "Trial: text findings settled by measurement").
        .testTarget(name: "TextMeasurementTests", swiftSettings: strictSettings),
        .testTarget(
            name: "NopeViewfinderTests", dependencies: ["NopeViewfinder", "NopeCapture", "NopeCore"],
            swiftSettings: strictSettings),
        .testTarget(
            name: "NopeWatchLinkTests", dependencies: ["NopeWatchLink", "NopeCore"], swiftSettings: strictSettings),
    ],
    swiftLanguageModes: [.v6]
)
