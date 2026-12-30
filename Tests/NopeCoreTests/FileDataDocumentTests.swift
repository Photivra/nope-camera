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
        return [
            "format": 1,
            "photos": [
                "allowed": photoFields,
                "leftOut": [
                    "tags": photoTags,
                    "directories": ["gps"],
                    "blocks": MetadataVerifier.blockedBlocks.sorted(),
                    "imageIODictionaries": MetadataVerifier.blockedImageIODictionaries.sorted(),
                ],
            ],
            "videos": ["allowed": videoFields, "leftOut": ["keys": videos.blockedKeys.sorted()]],
        ]
    }

    @Test func everyLeftOutTagHasItsName() {
        #expect(Set(MetadataField.knownIdentifierNames.keys) == MetadataField.knownIdentifiers)
        #expect(MetadataField.knownIdentifierNames.values.allSatisfy { !$0.isEmpty })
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
