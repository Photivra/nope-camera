// swift-tools-version: 6.2
// StorePage: compares and publishes the App Store page text and screenshots from store/ with the
// App Store Connect API (issue #161; Tools/StorePage/README.md). A maintainer's command-line
// tool, run by .github/workflows/store-page.yml. It is its own package: it is not part of
// NopeKit and is never linked into the app. Foundation and CryptoKit only; no dependencies.

import PackageDescription

let package = Package(
    name: "StorePage",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "store-page", targets: ["store-page"]),
    ],
    targets: [
        .target(name: "StorePageKit", swiftSettings: [.treatAllWarnings(as: .error)]),
        .executableTarget(
            name: "store-page", dependencies: ["StorePageKit"],
            swiftSettings: [.treatAllWarnings(as: .error)]),
        .testTarget(
            name: "StorePageKitTests", dependencies: ["StorePageKit"],
            resources: [.copy("Fixtures")],
            swiftSettings: [.treatAllWarnings(as: .error)]),
    ],
    swiftLanguageModes: [.v6]
)
