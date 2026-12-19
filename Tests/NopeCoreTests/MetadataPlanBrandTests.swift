import Foundation
import Testing

@testable import NopeCore

/// The app's name in each photo's `Software` comes from the brand (issue #206, part 2): another
/// app's name is written and read back in its place, no Photivra text reaches its files, and a
/// plan that names no app writes no app name.
struct MetadataPlanBrandTests {
    /// Another app's `Software` name.
    static let example = "Example Camera"

    /// Metadata settings with the app name switch and the system version switch as given.
    static func settings(app: Bool, system: Bool) -> MetadataSettings {
        var settings = MetadataSettings()
        settings.set(.appNameAndVersion, isOn: app)
        settings.set(.systemVersion, isOn: system)
        return settings
    }

    /// The `Software` value written to each format.
    static func software(_ plan: MetadataPlan) -> [String?] {
        func value(_ properties: [String: Any]) -> String? {
            (properties["{TIFF}"] as? [String: Any])?["Software"] as? String
        }
        let dng = plan.properties(for: .raw, from: MetadataPropertiesTests.systemMetadata)
        return [value(dng)] + [PhotoFormat.heif, .jpeg].map { value(plan.properties(for: $0, from: dng, orientation: 1)) }
    }

    @Test(arguments: [
        (true, false, "Example Camera 2.0.0"),
        (true, true, "Example Camera 2.0.0 (27.2.1)"),
        (false, true, "27.2.1"),
    ])
    func anotherAppsNameIsWritten(app: Bool, system: Bool, expected: String) {
        let plan = MetadataPlan(
            settings: Self.settings(app: app, system: system), appVersion: "2.0.0", softwareName: Self.example, policy: .documented)
        #expect(Self.software(plan) == [expected, expected, expected])
        #expect(!Self.software(plan).contains { $0?.contains("Photivra") == true })
    }

    @Test func anotherAppsNameIsTheAllowlistsRule() {
        let tag = MetadataAllowlist.TagID(.primary, 0x0131)
        let exactly = MetadataPlan(settings: Self.settings(app: true, system: false), appVersion: "2.0.0", softwareName: Self.example, policy: .documented)
        #expect(exactly.allowlist(for: .raw, signed: false).textRules[tag] == .exactly("Example Camera 2.0.0"))
        let prefix = MetadataPlan(settings: Self.settings(app: true, system: true), appVersion: "2.0.0", softwareName: Self.example, policy: .documented)
        #expect(prefix.allowlist(for: .raw, signed: false).textRules[tag] == .prefix("Example Camera 2.0.0"))
        let noVersion = MetadataPlan(settings: Self.settings(app: true, system: false), softwareName: Self.example, policy: .documented)
        #expect(noVersion.appSoftwareName == "Example Camera")
    }

    /// A plan that names no app (the default) has no name to write: the switch writes nothing,
    /// and the system's version is written on its own.
    @Test func aPlanWithNoNameWritesNoAppName() {
        let appOnly = MetadataPlan(settings: Self.settings(app: true, system: false), appVersion: "2.0.0", policy: .documented)
        #expect(appOnly.softwareName.isEmpty)
        #expect(appOnly.appSoftwareName == nil)
        #expect(appOnly.softwareRule == .any)
        #expect(appOnly.softwareValue(systemSoftware: "27.2.1") == nil)
        #expect(Self.software(appOnly) == ["", nil, nil])
        let both = MetadataPlan(settings: Self.settings(app: true, system: true), appVersion: "2.0.0", policy: .documented)
        #expect(both.softwareValue(systemSoftware: "27.2.1") == "27.2.1")
    }

    @Test(arguments: [
        ("Example Camera 2.0.0 (27.2.1)" as String?, "Example Camera", "27.2.1" as String?),
        ("Example Camera 2.0.0", "Example Camera", nil),
        // Another app's name is the system's value to this app.
        ("Photivra Nope Camera 1.1.0", "Example Camera", "Photivra Nope Camera 1.1.0"),
        // With no name, the whole value is the system's.
        ("Example Camera 2.0.0 (27.2.1)", "", "Example Camera 2.0.0 (27.2.1)"),
        ("27.2.1", "", "27.2.1"),
        (nil, "", nil),
    ])
    func theSystemVersionIsReadWithTheAppsName(source: String?, appName: String, expected: String?) {
        #expect(MetadataPlan.systemVersion(fromSoftware: source, appName: appName) == expected)
    }

    @Test func detailsTellTheAppsNameFromTheSystemsWithTheBrand() {
        let app = MetadataInventory.Tag(directory: .primary, tag: 0x0131, text: "Example Camera 2.0.0")
        #expect(PhotoDetails.holds(.appNameAndVersion, app, appName: Self.example))
        #expect(!PhotoDetails.holds(.systemVersion, app, appName: Self.example))
        // With no name, a Software value is the system's.
        #expect(!PhotoDetails.holds(.appNameAndVersion, app, appName: ""))
        #expect(PhotoDetails.holds(.systemVersion, app, appName: ""))
        let inventory = MetadataInventory(tags: [
            .init(directory: .primary, tag: 0x0131, text: "Example Camera 2.0.0 (27.2.1)")
        ])
        #expect(PhotoDetails.value(of: .systemVersion, in: [inventory], appName: Self.example) == .text("27.2.1"))
        #expect(PhotoDetails.value(of: .appNameAndVersion, in: [inventory], appName: Self.example) == .text("Example Camera 2.0.0"))
        #expect(
            PhotoDetails.state(
                of: .appNameAndVersion, settings: Self.settings(app: true, system: false), inventories: [inventory],
                appName: Self.example) == .written)
        // Whatever the name, a Software value is an optional detail, so a copy that holds one is
        // never shared.
        for name in [Self.example, "", TestBrand.softwareName] {
            #expect(ShareWithoutDetails.holdsAnOptionalDetail(inventory, appName: name))
        }
    }

    @Test func detailsKeepTheNameTheirFilesWereWrittenWith() {
        let details = PhotoDetails(
            files: [], exposure: nil, items: [], lockedItems: [], signature: .signed, timings: SaveTimings())
        #expect(details.appName.isEmpty)
        let named = PhotoDetails(
            files: [], exposure: nil, items: [], lockedItems: [], signature: .signed, timings: SaveTimings(),
            appName: Self.example)
        #expect(named.appName == Self.example)
    }

    @Test func theCompareViewTellsTheAppsNameWithTheBrand() {
        let software = MetadataInventory(tags: [.init(directory: .primary, tag: 0x0131, text: "Example Camera 2.0.0")])
        let named = MetadataComparison(phone: MetadataInventory(), nope: software, appName: Self.example)
        #expect(named.entries.map(\.item) == [.appNameAndVersion])
        let unnamed = MetadataComparison(phone: MetadataInventory(), nope: software, appName: "")
        #expect(unnamed.entries.map(\.item) == [.systemVersion])
    }

    @Test func theShareSummaryTellsTheAppsNameFromTheCopies() {
        let file = PhotoFile(format: .heif, data: Data([1]))
        let saved = MetadataInventory(tags: [.init(directory: .primary, tag: 0x0131, text: "Example Camera 2.0.0")])
        let copy = ShareWithoutDetails.Copy(
            saved: file, savedInventory: saved, copy: file, copyInventory: MetadataInventory(), appName: Self.example)
        #expect(copy.appName == Self.example)
        let summary = ShareWithoutDetails.summary(
            of: [copy], savedSignature: .signed, name: ExportFileName(base: "IMG", isDated: false))
        let held = summary.rows.filter(\.wasInSavedFile).map(\.item)
        #expect(held == [.appNameAndVersion])
        let none = ShareWithoutDetails.summary(
            of: [], savedSignature: .signed, name: ExportFileName(base: "IMG", isDated: false))
        #expect(none.rows.allSatisfy { !$0.wasInSavedFile })
    }

    @Test func theComparisonTakesTheNameFromTheSavedPhotosDetails() {
        let bare = SavedPhoto(formats: [], isProcessedFallback: false, signature: .signed, metadata: [:])
        #expect(ComparisonModel.appName(of: bare).isEmpty)
        let details = PhotoDetails(
            files: [], exposure: nil, items: [], lockedItems: [], signature: .signed, timings: SaveTimings(),
            appName: Self.example)
        let named = SavedPhoto(
            formats: [], isProcessedFallback: false, signature: .signed, metadata: [:], details: details)
        #expect(ComparisonModel.appName(of: named) == Self.example)
    }
}
