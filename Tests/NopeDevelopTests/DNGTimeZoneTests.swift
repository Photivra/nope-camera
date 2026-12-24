import Foundation
import ImageIO
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeDevelop

/// The time zone of a developed copy (issue #58): ImageIO doesn't report it from a DNG, so it is
/// read with the project's tag reader.
struct DNGTimeZoneTests {
    /// A plan with only these items on.
    static func plan(_ items: [MetadataItem]) -> MetadataPlan {
        var settings = MetadataSettings()
        for item in items { settings.set(item, isOn: true) }
        return MetadataPlan(
            settings: settings, policy: .documented, metadataText: TestConfiguration.metadataText,
            dngPreview: TestConfiguration.dngPreview)
    }

    /// A DNG whose EXIF directory has these entries.
    static func dng(_ exif: [(UInt16, CopyTestTIFF.Value)]) -> Data {
        CopyTestTIFF.build(CopyTestTIFF.Directory([(0x8769, .directories([CopyTestTIFF.Directory(exif)], type: 4))]))
    }

    /// A DNG with all three time zone tags.
    static let zoned = dng([(0x9010, .ascii("+01:00")), (0x9011, .ascii("-05:00")), (0x9012, .ascii("+09:30"))])

    /// The EXIF texts of a result.
    static func exif(_ properties: [String: Any]) -> [String: String] {
        properties["{Exif}"] as? [String: String] ?? [:]
    }

    @Test func theFieldsAreTheSwitchsThreeTags() {
        #expect(DNGTimeZone.fields.map(\.tag).sorted() == [0x9010, 0x9011, 0x9012])
        #expect(DNGTimeZone.fields.allSatisfy { $0.directory == .exif && $0.imageIOKeys.count == 1 })
    }

    @Test func addsWhatImageIOLeftOut() {
        let result = DNGTimeZone.adding(
            to: ["Orientation": 6, "{Exif}": ["DateTimeOriginal": "2026:11:12 00:11:51"]], from: Self.zoned,
            metadata: Self.plan([.timeZone]))
        #expect(
            Self.exif(result) == [
                "DateTimeOriginal": "2026:11:12 00:11:51", "OffsetTime": "+01:00", "OffsetTimeOriginal": "-05:00",
                "OffsetTimeDigitized": "+09:30",
            ])
        #expect(result["Orientation"] as? Int == 6)
    }

    @Test func addsTheDirectoryWhenImageIOReportedNone() {
        let result = DNGTimeZone.adding(to: [:], from: Self.zoned, metadata: Self.plan([.timeZone]))
        #expect(Self.exif(result).count == 3)
    }

    @Test func keepsAValueImageIOReports() {
        let result = DNGTimeZone.adding(
            to: ["{Exif}": ["OffsetTime": "+02:00"]], from: Self.zoned, metadata: Self.plan([.timeZone]))
        #expect(Self.exif(result)["OffsetTime"] == "+02:00")
        #expect(Self.exif(result)["OffsetTimeOriginal"] == "-05:00")
    }

    @Test func addsNothingWithTheSwitchOff() {
        let others = MetadataItem.allCases.filter { $0 != .timeZone }
        #expect(DNGTimeZone.adding(to: [:], from: Self.zoned, metadata: Self.plan(others)).isEmpty)
    }

    @Test func addsNothingFromADNGWithoutOne() {
        let blank = Self.dng([(0x9010, .ascii("")), (0x9011, .short([1]))])
        for data in [blank, Self.dng([]), Data([0x49, 0x49])] {
            #expect(DNGTimeZone.adding(to: [:], from: data, metadata: Self.plan([.timeZone])).isEmpty)
        }
    }
}

extension ImageIOTests {
    /// The files `RAWDeveloper` writes from a DNG with a time zone.
    struct DevelopedTimeZoneTests {
        @Test(arguments: [PhotoFormat.heif, .jpeg], [true, false])
        func aCopyHasTheTimeZoneOnlyWithItsSwitchOn(format: PhotoFormat, isOn: Bool) async throws {
            let plan = DNGTimeZoneTests.plan(isOn ? [.dateAndTime, .timeZone] : [.dateAndTime])
            let date = "2026:11:12 00:11:51"
            let renderer = FakeRenderer(
                image: try testImage(),
                properties: ["{Exif}": ["DateTimeOriginal": date, "DateTimeDigitized": date], "{TIFF}": ["DateTime": date]])
            let raw = PhotoFile(format: .raw, data: DNGTimeZoneTests.zoned)
            let file = try await RAWDeveloper(renderer: renderer).develop(raw, to: format, metadata: plan)
            let readBack = try ImageIOReadBack().readBack(file)
            let texts = [0x9010, 0x9011, 0x9012].map { tag in
                readBack.file.inventory.tags.first { $0.directory == .exif && $0.tag == tag }?.text
            }
            #expect(texts == (isOn ? ["+01:00", "-05:00", "+09:30"] : [nil, nil, nil]))
            #expect(
                MetadataVerifier.violations(
                    in: readBack, allowlist: plan.allowlist(for: format, signed: false), expectedRawImageData: nil
                ).isEmpty)
        }
    }
}
