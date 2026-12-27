import Foundation
import ImageIO
import NopeCore

/// Reads a DNG's time zone for the copies developed from it.
///
/// ImageIO doesn't report the EXIF `OffsetTime`, `OffsetTimeOriginal` and `OffsetTimeDigitized`
/// tags (Exif 3.0, 4.6.5) of a DNG that has them, though it writes them to a HEIF or JPEG and
/// reads `DateTimeOriginal` from the same directory (measured on macOS 27 with DNGs from an
/// iPhone, 2026-12-24). A copy built from ImageIO's properties alone had no time zone with the
/// Time Zone switch on, so the values come from the project's own tag reader.
enum DNGTimeZone {
    /// The fields the Time Zone switch controls, from the catalog.
    static let fields = MetadataField.catalog.filter { $0.group == .optional([.timeZone]) }

    /// Adds the DNG's time zone to the properties ImageIO reported for it.
    ///
    /// Privacy rule: the result is only a source, from which `MetadataPlan` copies what the
    /// switches allow. The time zone isn't even read when its switch is off.
    ///
    /// - Parameters:
    ///   - properties: The DNG's ImageIO properties.
    ///   - dng: The DNG's bytes.
    ///   - metadata: The plan of the copy.
    /// - Returns: The properties, with each time zone tag the DNG holds and ImageIO left out. A
    ///   value ImageIO reports is kept.
    static func adding(to properties: [String: Any], from dng: Data, metadata: MetadataPlan) -> [String: Any] {
        guard metadata.settings.isOn(.timeZone) else { return properties }
        let tags = MetadataFileReader.read(dng, format: .raw).inventory.tags
        let exifKey = kCGImagePropertyExifDictionary as String
        var exif = properties[exifKey] as? [String: Any] ?? [:]
        for field in fields {
            let text = tags.first { $0.directory == field.directory && $0.tag == field.tag }?.text ?? ""
            for key in field.imageIOKeys where !text.isEmpty && exif[key.key] == nil { exif[key.key] = text }
        }
        guard !exif.isEmpty else { return properties }
        return properties.merging([exifKey: exif]) { $1 }
    }
}
