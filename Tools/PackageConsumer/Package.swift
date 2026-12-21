// swift-tools-version: 6.2
// An outside project that builds on the package with plain imports only (issue #202;
// docs/PACKAGE.md, "The outside-consumer check"). It depends on the package by its path, as a
// project would by its URL, imports all six products without `@_spi` or `@testable`, and wires
// the real pipeline. CI builds it for a generic iOS device; it fails when the stable tier loses
// something it uses. It is never shipped or run.

import PackageDescription

let package = Package(
    name: "PackageConsumer",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "PackageConsumer", targets: ["PackageConsumer"]),
    ],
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
            swiftSettings: [.treatAllWarnings(as: .error)]),
    ]
)
