import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Holds `docs/file-data.json`, the published list of what a file may hold and what is left out,
/// to the code: the documented policies of photos and videos. The site's page and its `llms.txt`
/// are built from that file, so a list that differs from the code fails here.
///
/// To write the file again after a change, run this suite with `NOPE_WRITE_FILE_DATA=1`.
struct FileDataDocumentTests {
    /// The published file.
    static let document = StoredKeysDocumentTests.root.appending(path: "docs/file-data.json")

    /// What controls an entry: `always`, or the switches of Details in Each File, any of which
    /// turns it on.
    static func when(_ items: Set<MetadataItem>) -> [String] {
        MetadataItem.allCases.filter(items.contains).map(\.rawValue)
    }

    /// A tag number as the list writes it, such as `0x829A`.
    static func hex(_ tag: UInt16) -> String {
        "0x" + String(tag, radix: 16, uppercase: true).leftPadded(to: 4)
    }

    /// The list as the code has it.
    static func listInTheCode() -> [String: Any] {
        let photos = MetadataPolicy.documented
        let videos = MovieMetadataPolicy.documented
        let photoFields: [[String: Any]] = photos.fields.map { field in
            var entry: [String: Any] = [
                "name": field.name, "directory": field.directory.rawValue, "tag": hex(field.tag),
                "formats": PhotoFormat.allCases.filter(field.formats.contains).map(\.rawValue),
            ]
            switch field.group {
            case .locked: entry["kept"] = "always"
            case .optional(let items): entry["switches"] = when(items)
            }
            return entry
        }
        let photoTags: [[String: Any]] = photos.blockedTags
            .sorted { ($0.directory.rawValue, $0.tag) < ($1.directory.rawValue, $1.tag) }
            .map { ["name": MetadataField.knownIdentifierNames[$0] ?? "", "directory": $0.directory.rawValue, "tag": hex($0.tag)] }
        let videoFields: [[String: Any]] = videos.fields.map { field in
            var entry: [String: Any] = ["key": field.key]
            switch field.group {
            case .optional(let items): entry["switches"] = when(items)
            case .needed(let codecs): entry["kept"] = "in " + codecs.map { "\($0)" }.sorted().joined(separator: ", ")
            case .highFrameRate: entry["kept"] = "at a high frame rate"
            }
            return entry
        }
        // What holds a file together, and what a signature, a LUT, Log, a timecode or a detail adds.
        let playable = MovieAllowlist.playable(.hevc)
        var withDetails = playable, withLog = playable, withTimecode = playable
        withDetails.allowMetadata([])
        withLog.allowLogCurve(.appleLog)
        withTimecode.allowTimecode(MovieTimecode(frameNumber: 0, frameRate: 30))
        let sampleEntries = Dictionary(
            uniqueKeysWithValues: VideoFormat.Codec.allCases.map { ("\($0)", MovieAllowlist.codecs(of: $0).sorted()) })
        let photoStructure: [String: Any] = [
            "jpeg": MetadataPlan.jpegBlocks.sorted(),
            "heif": MetadataPlan.heifBlocks.sorted(),
            "heifWithADetailWrittenAsXMP": [MetadataPlan.heifXMPBlock],
            "whenSigned": [
                "raw": ["primary " + hex(MetadataPlan.contentCredentialsTag.tag)],
                "jpeg": [MetadataPlan.contentCredentialsJPEGBlock], "heif": [MetadataPlan.contentCredentialsHEIFBlock],
            ],
            "rawWithALUT": ["primary " + hex(MetadataPlan.developSettingsTag.tag)],
        ]
        let videoStructure: [String: Any] = [
            "boxes": playable.boxes.sorted(),
            "tracks": playable.handlers.sorted(),
            "pictureSampleEntries": sampleEntries,
            "soundSampleEntries": playable.codecs.subtracting(MovieAllowlist.codecs(of: .hevc)).sorted(),
            "sampleEntryBoxes": playable.entryExtensions.sorted(),
            "sampleEntryBoxesInProRes": MovieAllowlist.playable(.proRes422HQ).entryExtensions.subtracting(playable.entryExtensions)
                .sorted(),
            "handlerNames": playable.handlerNames.sorted(),
            "compressorNames": playable.compressorNames.sorted(),
            "withADetail": withDetails.boxes.subtracting(playable.boxes).sorted(),
            "inLog": withLog.entryExtensions.subtracting(playable.entryExtensions).sorted(),
            "withATimecode": (withTimecode.boxes.subtracting(playable.boxes).sorted()
                + withTimecode.handlers.subtracting(playable.handlers).map { "track \($0)" }),
            "brands": "shown, compared with no list",
        ]
        return [
            "format": 2,
            "photos": [
                "allowed": photoFields,
                "structure": photoStructure,
                "leftOut": [
                    "tags": photoTags,
                    "directories": ["gps"],
                    "blocks": MetadataVerifier.blockedBlocks.sorted(),
                    "imageIODictionaries": MetadataVerifier.blockedImageIODictionaries.sorted(),
                    "xmpNamespaces": MetadataVerifier.blockedXMPNamespaces.values.sorted(),
                    "xmpTagNamespaces": MetadataVerifier.exifXMPNamespaces.values.sorted(),
                    "xmpTagNames": ["GPS*"] + MetadataVerifier.blockedXMPNames.sorted(),
                ],
            ],
            "videos": [
                "allowed": videoFields,
                "structure": videoStructure,
                "leftOut": ["keys": videos.blockedKeys.sorted(), "sampleEntryBoxes": MovieAllowlist.blockedEntryExtensions.sorted()],
            ],
        ]
    }

    @Test func everyLeftOutTagHasItsName() {
        #expect(Set(MetadataField.knownIdentifierNames.keys) == MetadataField.knownIdentifiers)
        #expect(MetadataField.knownIdentifierNames.values.allSatisfy { !$0.isEmpty })
    }

    /// An entry on both lists would publish a list that contradicts itself: an allowed entry is
    /// never refused, so its place on the left-out list would say nothing (`HostComputer` was on
    /// both until 1.3.0's list was read through).
    @Test func noEntryIsBothAllowedAndLeftOut() {
        let photos = MetadataPolicy.documented
        let videos = MovieMetadataPolicy.documented
        #expect(photos.blockedTags.isDisjoint(with: photos.fields.map { MetadataAllowlist.TagID($0.directory, $0.tag) }))
        #expect(MetadataVerifier.blockedBlocks.isDisjoint(with: MetadataPlan.jpegBlocks.union(MetadataPlan.heifBlocks)))
        #expect(videos.blockedKeys.isDisjoint(with: videos.fields.map(\.key)))
        #expect(videos.blockedKeys.isDisjoint(with: videos.fields.map(\.inventoryKey)))
        let playable = VideoFormat.Codec.allCases.map(MovieAllowlist.playable)
        #expect(playable.allSatisfy { $0.entryExtensions.isDisjoint(with: MovieAllowlist.blockedEntryExtensions) })
    }

    @Test func aTagNumberIsWrittenWithFourDigits() {
        #expect(Self.hex(0x000B) == "0x000B" && Self.hex(0xC6F7) == "0xC6F7")
    }

    @Test func thePublishedListIsTheCodes() throws {
        let code = Self.listInTheCode() as NSDictionary
        if ProcessInfo.processInfo.environment["NOPE_WRITE_FILE_DATA"] == "1" {
            try JSONSerialization.data(withJSONObject: code, options: [.prettyPrinted, .sortedKeys]).write(to: Self.document)
        }
        let published = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.document)) as? NSDictionary
        #expect(published == code, "run this suite with NOPE_WRITE_FILE_DATA=1 and commit docs/file-data.json")
    }
}

extension String {
    /// The string with zeros in front, up to a length.
    fileprivate func leftPadded(to length: Int) -> String {
        String(repeating: "0", count: max(0, length - count)) + self
    }
}
