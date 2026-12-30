import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// `NoiseReductionApplied` with Noise Data off: iOS writes the tag into every DNG as one RATIONAL
/// of 0/0, which the DNG specification defines as "unknown" (DNG 1.7). The read-back lets exactly
/// that through and nothing else, and the details don't count it as noise data.
struct UnknownNoiseReductionTests {
    /// The tag.
    private static let id = MetadataPlan.noiseReductionAppliedTag

    /// A plan with Noise Data on or off.
    private static func plan(noiseData: Bool) -> MetadataPlan {
        var settings = MetadataSettings()
        settings.set(.noiseData, isOn: noiseData)
        return MetadataPlan(
            settings: settings, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
    }

    /// The tag as the reader records it from a one-directory file.
    private static func tag(type: UInt16, count: UInt32, bytes: [UInt8], bigEndian: Bool = false) -> MetadataInventory.Tag? {
        let root = TIFFBuilder.Directory([(id.tag, .raw(type: type, count: count, bytes: bytes))])
        return TIFFReader.read(TIFFBuilder.build(root, bigEndian: bigEndian)).inventory.tags.first { $0.tag == id.tag }
    }

    @Test(arguments: [false, true])
    func oneRationalOfZeroOverZeroIsUnknownInEitherByteOrder(bigEndian: Bool) {
        let unknown = Self.tag(type: 5, count: 1, bytes: [UInt8](repeating: 0, count: 8), bigEndian: bigEndian)
        #expect(unknown?.isUnknownRational == true && unknown?.values == [])
    }

    @Test func anythingElseIsNotUnknown() {
        let one: [UInt8] = [1, 0, 0, 0]
        let zero: [UInt8] = [0, 0, 0, 0]
        // 0/1 is a claim: no noise reduction was applied.
        #expect(Self.tag(type: 5, count: 1, bytes: zero + one)?.isUnknownRational == false)
        #expect(Self.tag(type: 5, count: 1, bytes: one + zero)?.isUnknownRational == false)
        // 0/1 in a big-endian file.
        #expect(Self.tag(type: 5, count: 1, bytes: zero + [0, 0, 0, 1], bigEndian: true)?.isUnknownRational == false)
        // A signed rational, two values, a short and a type the reader doesn't know.
        #expect(Self.tag(type: 10, count: 1, bytes: zero + zero)?.isUnknownRational == false)
        #expect(Self.tag(type: 5, count: 2, bytes: [UInt8](repeating: 0, count: 16))?.isUnknownRational == false)
        #expect(Self.tag(type: 3, count: 1, bytes: [0, 0])?.isUnknownRational == false)
        #expect(Self.tag(type: 99, count: 1, bytes: zero + zero)?.isUnknownRational == false)
        #expect(MetadataInventory.Tag(directory: .primary, tag: Self.id.tag).isUnknownRational == false)
    }

    /// The violations of a clean DNG for the plan whose NoiseReductionApplied is replaced.
    private static func violations(noiseData: Bool, value: TIFFBuilder.Value?, extra: [(UInt16, TIFFBuilder.Value)] = []) -> [MetadataViolation] {
        let allowlist = plan(noiseData: noiseData).allowlist(for: .raw, signed: false)
        let root = CleanFiles.tiff(for: allowlist)
        root.entries.removeAll { $0.0 == id.tag }
        if let value { root.entries.append((id.tag, value)) }
        root.entries += extra
        return NopeCoreTests.violations(Data(TIFFBuilder.build(root)), .raw, allowlist)
    }

    @Test func withTheSwitchOffOnlyUnknownPasses() {
        let unknown = TIFFBuilder.Value.raw(type: 5, count: 1, bytes: [UInt8](repeating: 0, count: 8))
        #expect(Self.violations(noiseData: false, value: unknown).isEmpty)
        // iOS may stop writing the tag: a file without it passes too.
        #expect(Self.violations(noiseData: false, value: nil).isEmpty)
        let none = TIFFBuilder.Value.raw(type: 5, count: 1, bytes: [0, 0, 0, 0, 1, 0, 0, 0])
        #expect(Self.violations(noiseData: false, value: none) == [MetadataViolation.unexpectedValue(Self.id)])
        #expect(Self.violations(noiseData: false, value: .short([0])) == [MetadataViolation.unexpectedValue(Self.id)])
        let two = TIFFBuilder.Value.raw(type: 5, count: 2, bytes: [UInt8](repeating: 0, count: 16))
        #expect(Self.violations(noiseData: false, value: two) == [MetadataViolation.unexpectedValue(Self.id)])
        // The figures themselves stay out.
        let profile = MetadataAllowlist.TagID(.primary, 0xC761)
        let figures: [(UInt16, TIFFBuilder.Value)] = [(0xC761, .short([1]))]
        #expect(Self.violations(noiseData: false, value: unknown, extra: figures) == [MetadataViolation.unexpectedTag(profile)])
    }

    @Test func withTheSwitchOnAnyValuePasses() {
        let unknown = TIFFBuilder.Value.raw(type: 5, count: 1, bytes: [UInt8](repeating: 0, count: 8))
        #expect(Self.violations(noiseData: true, value: unknown).isEmpty)
        let none = TIFFBuilder.Value.raw(type: 5, count: 1, bytes: [0, 0, 0, 0, 1, 0, 0, 0])
        #expect(Self.violations(noiseData: true, value: none).isEmpty)
    }

    @Test func anUnknownTagIsNotNoiseData() {
        let unknown = MetadataInventory.Tag(directory: .primary, tag: Self.id.tag, isUnknownRational: true)
        let figure = MetadataInventory.Tag(directory: .primary, tag: Self.id.tag, values: [0])
        #expect(!PhotoDetails.holds(.noiseData, unknown, appName: "App", genericCameraModel: "Generic"))
        #expect(PhotoDetails.holds(.noiseData, figure, appName: "App", genericCameraModel: "Generic"))
        // Every Tag shows it as a tag every file holds, not as noise data kept against the switch.
        for (tag, control) in [(unknown, PhotoDetails.TagEntry.Control.alwaysSaved), (figure, .setting(.noiseData))] {
            let entries = PhotoDetails.entries(of: MetadataInventory(tags: [tag]), appName: "App", genericCameraModel: "Generic")
            #expect(entries.map(\.control) == [control])
        }
    }
}
