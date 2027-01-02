import Foundation
import Testing

@testable import NopeCore

/// The fixed, non-identifying tags the Exif standard asks for: which are always written, and which
/// the Color Space Tags choice decides, on by default and outside the master switch.
/// A time limit, so a hang fails with the test's name instead of stalling the run (issue #199).
@Suite(.timeLimit(.minutes(1)))
struct StandardFileTagsTests {
    static func settings(standardTags: Bool, _ items: [MetadataItem] = []) -> MetadataSettings {
        var settings = MetadataSettings()
        for item in items { settings.set(item, isOn: true) }
        settings.writesColorSpaceTags = standardTags
        return settings
    }

    static func exif(_ properties: [String: Any]) -> [String: Any] {
        properties["{Exif}"] as? [String: Any] ?? [:]
    }

    @Test func onByDefaultOutsideTheMasterSwitchAndStoredOnlyWhenOff() throws {
        var settings = MetadataSettings()
        #expect(settings.writesColorSpaceTags)
        settings.setRemovesAllOptionalDetails(false)
        settings.setRemovesAllOptionalDetails(true)
        #expect(settings.writesColorSpaceTags)
        settings.writesColorSpaceTags = false
        settings.setRemovesAllOptionalDetails(true)
        #expect(!settings.writesColorSpaceTags)
        let decoded = try JSONDecoder().decode(MetadataSettings.self, from: JSONEncoder().encode(settings))
        #expect(!decoded.writesColorSpaceTags)
        settings.writesColorSpaceTags = true
        #expect(settings == MetadataSettings())
        let old = #"{"removesAllOptionalDetails":true,"enabledItems":[],"signsPhotos":true,"ownerName":"","copyrightNotice":""}"#
        #expect(try JSONDecoder().decode(MetadataSettings.self, from: Data(old.utf8)).writesColorSpaceTags)
    }

    @Test(arguments: [PhotoFormat.heif, .jpeg])
    func developedCopiesGetTheFixedExifValuesOnlyWhenOn(format: PhotoFormat) {
        let on = MetadataPlan(settings: Self.settings(standardTags: true), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: format, from: [:], orientation: 1)
        #expect(Self.exif(on)["ExifVersion"] as? [Int] == [2, 3, 2])
        #expect(Self.exif(on)["ComponentsConfiguration"] as? [Int] == [1, 2, 3, 0])
        #expect(Self.exif(on)["FlashPixVersion"] as? [Int] == [1, 0])
        #expect(Self.exif(on)["ColorSpace"] as? Int == 0xFFFF)
        #expect(on["{GPS}"] == nil)
        let off = MetadataPlan(settings: Self.settings(standardTags: false), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: format, from: [:], orientation: 1)
        #expect(Set(Self.exif(off).keys) == ["ExifVersion", "FlashPixVersion"])
        // A value the source already has is kept.
        let source: [String: Any] = ["{Exif}": ["ColorSpace": 1, "ComponentsConfiguration": [4, 5, 6, 0]]]
        let kept = MetadataPlan(settings: Self.settings(standardTags: true), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: format, from: source)
        #expect(Self.exif(kept)["ColorSpace"] as? Int == 1)
        #expect(Self.exif(kept)["ComponentsConfiguration"] as? [Int] == [4, 5, 6, 0])
    }

    /// The two version numbers have no switch, and a DNG gets no fixed EXIF tag (the maintainer's
    /// decision of 2026-12-28).
    @Test(arguments: [true, false])
    func onlyTheColorSpaceTagsAreAChoice(colorSpaceTags: Bool) {
        let plan = MetadataPlan(settings: Self.settings(standardTags: colorSpaceTags), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let expected = Set(["ExifVersion", "FlashPixVersion"] + (colorSpaceTags ? ["ColorSpace", "ComponentsConfiguration"] : []))
        for format in [PhotoFormat.heif, .jpeg] {
            #expect(Set(Self.exif(plan.properties(for: format, from: [:])).keys) == expected, "\(format)")
        }
        #expect(plan.properties(for: .raw, from: [:])["{Exif}"] == nil)
    }

    /// A person who turned off 1.2's Standard File Tags, which covered these two, keeps them off.
    @Test func anEarlierOffStaysOff() throws {
        let off = #"{"removesAllOptionalDetails":true,"enabledItems":[],"signsPhotos":false,"ownerName":"","copyrightNotice":"","storedWritesStandardFileTags":false}"#
        #expect(try !JSONDecoder().decode(MetadataSettings.self, from: Data(off.utf8)).writesColorSpaceTags)
    }

    /// The names of 1.2 still work, for an app built on it.
    @MainActor
    @Test func theNamesOf12StillWork() {
        let names: any StandardFileTagsNamesOf12 = NamesOf12()
        var settings = MetadataSettings()
        #expect(names.value(of: settings))
        names.set(false, in: &settings)
        #expect(!names.value(of: settings) && !settings.writesColorSpaceTags)
        let scratch = ScratchDefaults()
        let stored = NopeSettings(defaults: scratch.defaults)
        names.set(false, in: stored)
        #expect(!stored.metadata.writesColorSpaceTags)
        for isOn in [true, false] {
            let details = names.details(isOn)
            #expect(details.writesColorSpaceTags == isOn && names.value(of: details) == isOn)
        }
    }

    /// The version belongs to Location (the maintainer's decision of 2026-12-28): it is written
    /// with every location, whatever the standard file tags say, and never without one.
    @Test(arguments: PhotoFormat.allCases)
    func aLocationAlwaysGetsItsGPSVersion(format: PhotoFormat) {
        for standardTags in [true, false] {
            var plan = MetadataPlan(settings: Self.settings(standardTags: standardTags, [.location]), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            plan.location = PhotoLocation(latitude: 1, longitude: 2, altitude: nil)
            let gps = plan.properties(for: format, from: [:])["{GPS}"] as? [String: Any]
            #expect((gps?["GPSVersion"] as? [Int]) == [2, 3, 0, 0], "\(format) \(standardTags)")
            #expect(plan.allowlist(for: format, signed: false).allows(ImageIOKey("{GPS}", "GPSVersion")))
            plan.location = nil
            #expect(plan.properties(for: format, from: [:])["{GPS}"] == nil, "\(format) \(standardTags)")
        }
        let existing: [String: Any] = ["{GPS}": ["GPSVersion": [2, 2, 0, 0], "Latitude": 1.0]]
        let plan = MetadataPlan(settings: Self.settings(standardTags: true, [.location]), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        #expect((plan.properties(for: format, from: existing)["{GPS}"] as? [String: Any])?["GPSVersion"] as? [Int] == [2, 2, 0, 0])
    }

    /// The blank date belongs to Date and Time Taken (the maintainer's decision of 2026-12-28): a
    /// DNG has it whenever that switch is off, whatever the standard file tags say.
    @Test func aDNGWithoutTheDateAlwaysCarriesTheStandardUnknownDate() {
        let dateTime = MetadataAllowlist.TagID(.primary, 0x0132)
        for standardTags in [true, false] {
            let plan = MetadataPlan(settings: Self.settings(standardTags: standardTags), policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            let tiff = plan.properties(for: .raw, from: [:])["{TIFF}"] as? [String: Any]
            #expect(tiff?["DateTime"] as? String == MetadataPlan.unknownDateTime)
            // Issue #65: the four keys are always there.
            #expect(Set((tiff ?? [:]).keys).isSuperset(of: ["DateTime", "Make", "Model", "Software"]))
            #expect(plan.allowlist(for: .raw, signed: false).textRules[dateTime] == .blankDate)
        }
        // The unknown form has no digits: it says nothing about when the photo was taken.
        #expect(MetadataPlan.unknownDateTime.count == 19)
        #expect(MetadataPlan.unknownDateTime.allSatisfy { $0 == " " || $0 == ":" })
        // With the date on, the system's date is written either way.
        let withDate = Self.settings(standardTags: true, [.dateAndTime])
        let source: [String: Any] = ["{TIFF}": ["DateTime": "2026:11:16 10:00:00"]]
        let tiff = MetadataPlan(settings: withDate, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: .raw, from: source)["{TIFF}"] as? [String: Any]
        #expect(tiff?["DateTime"] as? String == "2026:11:16 10:00:00")
        // A DNG gets no HEIF or JPEG structure tags.
        #expect(Self.exif(MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: .raw, from: [:]))["ComponentsConfiguration"] == nil)
    }

    /// Preview in RAW Files is stored the same way: on by default, only the off value written, and
    /// outside the master switch.
    @MainActor
    @Test func theRAWPreviewSwitchIsStoredOnlyWhenOff() throws {
        var values = MetadataSettings()
        #expect(values.writesRAWPreview)
        values.writesRAWPreview = false
        values.setRemovesAllOptionalDetails(false)
        values.setRemovesAllOptionalDetails(true)
        #expect(!values.writesRAWPreview)
        #expect(try !JSONDecoder().decode(MetadataSettings.self, from: JSONEncoder().encode(values)).writesRAWPreview)
        values.writesRAWPreview = true
        #expect(values == MetadataSettings())
        let old = #"{"removesAllOptionalDetails":true,"enabledItems":[],"signsPhotos":true,"ownerName":"","copyrightNotice":""}"#
        #expect(try JSONDecoder().decode(MetadataSettings.self, from: Data(old.utf8)).writesRAWPreview)

        let scratch = ScratchDefaults()
        NopeSettings(defaults: scratch.defaults).setWritesRAWPreview(false)
        #expect(!NopeSettings(defaults: scratch.defaults).metadata.writesRAWPreview)
    }

    @MainActor
    @Test func theSettingIsStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.metadata.writesColorSpaceTags)
        settings.setWritesColorSpaceTags(false)
        #expect(!NopeSettings(defaults: scratch.defaults).metadata.writesColorSpaceTags)
        settings.setRemovesAllOptionalDetails(true)
        #expect(!NopeSettings(defaults: scratch.defaults).metadata.writesColorSpaceTags)
    }
}

/// The way the tests call the deprecated names of 1.2: through requirements that aren't
/// deprecated, so that the calls give no warning, which the package's build treats as an error.
private protocol StandardFileTagsNamesOf12 {
    func value(of settings: MetadataSettings) -> Bool
    func value(of details: PhotoDetails) -> Bool
    func set(_ isOn: Bool, in settings: inout MetadataSettings)
    @MainActor func set(_ isOn: Bool, in settings: NopeSettings)
    func details(_ isOn: Bool) -> PhotoDetails
}

private struct NamesOf12: StandardFileTagsNamesOf12 {
    @available(*, deprecated)
    func value(of settings: MetadataSettings) -> Bool { settings.writesStandardFileTags }

    @available(*, deprecated)
    func value(of details: PhotoDetails) -> Bool { details.writesStandardFileTags }

    @available(*, deprecated)
    func set(_ isOn: Bool, in settings: inout MetadataSettings) { settings.writesStandardFileTags = isOn }

    @available(*, deprecated)
    @MainActor func set(_ isOn: Bool, in settings: NopeSettings) { settings.setWritesStandardFileTags(isOn) }

    @available(*, deprecated)
    func details(_ isOn: Bool) -> PhotoDetails {
        PhotoDetails(
            files: [], exposure: nil, items: [], lockedItems: [], signature: .signed, timings: SaveTimings(),
            writesStandardFileTags: isOn, genericCameraModel: "Generic camera")
    }
}
