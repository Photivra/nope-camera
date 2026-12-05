import Foundation
import Testing

@testable import NopeCore

/// The names the app gives files (issue #133; docs/plans/1.1.0.md, 3.10; decision 41).
struct ExportFileNameTests {
    /// A read-back holding a date and time in `DateTimeOriginal`, `DateTime`, or neither.
    static func inventory(original: String? = nil, dateTime: String? = nil) -> MetadataInventory {
        var tags = [MetadataInventory.Tag(directory: .primary, tag: 0x010F, text: "Apple")]
        if let dateTime { tags.append(.init(directory: .primary, tag: 0x0132, text: dateTime)) }
        if let original { tags.append(.init(directory: .exif, tag: 0x9003, text: original)) }
        return MetadataInventory(tags: tags)
    }

    static let dated = inventory(original: "2026:11:22 14:03:07", dateTime: "2026:11:22 14:03:07")
    static let undated = inventory()

    // MARK: - The rule

    @Test(arguments: [false, true], [false, true])
    func theRuleForEachCombinationOfTheDateAndTheOption(holdsDate: Bool, neutral: Bool) {
        let name = ExportFileName.name(
            for: [holdsDate ? Self.dated : Self.undated], neutral: neutral, random: { "8F3K2QXD" })
        if holdsDate && !neutral {
            #expect(name == ExportFileName(base: "2026-11-22 14.03.07", isDated: true))
        } else {
            #expect(name == ExportFileName(base: "8F3K2QXD", isDated: false))
        }
    }

    @Test(arguments: PhotoFormat.allCases)
    func eachFormatGetsItsExtension(format: PhotoFormat) {
        let name = ExportFileName.name(for: [Self.dated], neutral: false)
        let expected = ["dng", "heic", "jpg"][PhotoFormat.allCases.firstIndex(of: format) ?? 0]
        #expect(name.fileName(for: format) == "2026-11-22 14.03.07." + expected)
        #expect(ExportFileName.pathExtension(for: format) == expected)
    }

    @Test func aPairSharesOneDatedName() {
        let name = ExportFileName.name(for: [Self.dated, Self.dated], neutral: false)
        #expect([name.fileName(for: .raw), name.fileName(for: .heif)] == ["2026-11-22 14.03.07.dng", "2026-11-22 14.03.07.heic"])
    }

    @Test func aPairWithOneUndatedFileGetsARandomName() {
        #expect(!ExportFileName.name(for: [Self.dated, Self.undated], neutral: false).isDated)
        #expect(!ExportFileName.name(for: [Self.undated, Self.dated], neutral: false).isDated)
    }

    @Test func filesWithDifferentDatesGetARandomName() {
        let other = Self.inventory(original: "2026:11:22 14:03:08")
        #expect(!ExportFileName.name(for: [Self.dated, other], neutral: false).isDated)
    }

    @Test func noFilesGetARandomName() {
        #expect(!ExportFileName.name(for: [], neutral: false).isDated)
    }

    @Test func dateTimeIsUsedWithoutDateTimeOriginal() {
        let name = ExportFileName.name(for: [Self.inventory(dateTime: "2025:01:02 03:04:05")], neutral: false)
        #expect(name.base == "2025-01-02 03.04.05")
    }

    @Test func dateTimeOriginalWinsOverDateTime() {
        let name = ExportFileName.name(
            for: [Self.inventory(original: "2025:01:02 03:04:05", dateTime: "2026:11:22 14:03:07")], neutral: false)
        #expect(name.base == "2025-01-02 03.04.05")
    }

    @Test(arguments: [
        MetadataPlan.unknownDateTime, "", "2026:11:22", "2026:11:22 14:03", "2026:11:22 14:03:07:01", "2026:1:22 14:03:07",
        "2026:11:22 14:03:0x", "２０２６:11:22 14:03:07", "2026-11-22T14:03:07",
    ])
    func aBlankOrMalformedDateIsNoDate(text: String) {
        #expect(ExportFileName.date(in: Self.inventory(original: text)) == nil)
        #expect(!ExportFileName.name(for: [Self.inventory(original: text)], neutral: false).isDated)
    }

    @Test func aDateInAnotherDirectoryIsNoDate() {
        let inventory = MetadataInventory(tags: [.init(directory: .gps, tag: 0x9003, text: "2026:11:22 14:03:07")])
        #expect(ExportFileName.date(in: inventory) == nil)
    }

    @Test func aRandomNameIsNewEveryTime() {
        let first = ExportFileName.name(for: [Self.undated], neutral: false)
        let second = ExportFileName.name(for: [Self.undated], neutral: false)
        #expect(first != second)
    }

    // MARK: - No date or time in an undated name

    @Test func noUndatedNameEncodesTheDateOfTheClock() {
        // Against a fixed clock: no name the app gives a file without a date holds any digit
        // run of today's date or time.
        let clock = Date(timeIntervalSince1970: 1_795_000_000)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: clock)
        let fragments = [
            String(parts.year ?? 0), String(format: "%02d%02d", parts.month ?? 0, parts.day ?? 0),
            String(format: "%02d%02d", parts.hour ?? 0, parts.minute ?? 0),
        ]
        for neutral in [false, true] {
            for _ in 0..<1_000 {
                let name = ExportFileName.name(for: [Self.undated], neutral: neutral)
                #expect(!name.isDated)
                for fragment in fragments { #expect(!name.base.contains(fragment)) }
            }
        }
        // A dated file under Neutral File Names gets no part of its own date either.
        let neutral = ExportFileName.name(for: [Self.dated], neutral: true)
        #expect(!neutral.base.contains("2026") && !neutral.base.contains("1403"))
    }

    // MARK: - The random name

    @Test func randomNamesFollowThePatternAndDoNotRepeatOver10000Draws() {
        var seen = Set<String>()
        let alphabet = Set("23456789ABCDEFGHJKMNPQRSTUVWXYZ")
        for _ in 0..<10_000 {
            let name = NeutralFileName.make()
            #expect(name.count == 8)
            #expect(name.allSatisfy(alphabet.contains))
            seen.insert(name)
        }
        #expect(seen.count == 10_000)
    }

    @Test func theAlphabetLeavesOutLookAlikes() {
        #expect(NeutralFileName.alphabet.count == 31)
        for confusable in "01ILO" { #expect(!NeutralFileName.alphabet.contains(confusable)) }
        #expect(NeutralFileName.length == 8)
    }

    @Test func theNameComesFromTheGeneratorItIsGiven() {
        var first = SeededGenerator(seed: 7)
        var second = SeededGenerator(seed: 7)
        #expect(NeutralFileName.make(using: &first) == NeutralFileName.make(using: &second))
    }
}
