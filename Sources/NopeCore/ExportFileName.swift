import Foundation

/// The name the app gives a file it hands on: a shared file or copy (issue #132), and each photo
/// saved to Photos (`PHAssetResourceCreationOptions.originalFilename`; docs/plans/1.1.0.md, 3.10
/// and 4.5, row R7).
///
/// Stability: stable since 1.2.
///
/// The rule (docs/design/release-1.1.md, section 8): a name carries the date and time only when
/// the Date and Time detail is in the file, and Neutral File Names is off. Otherwise the name is
/// random (``NeutralFileName``) and new every time. The two files of a RAW pair share one base
/// name with their own extensions.
///
/// Privacy rule: the name is decided from the files as written, their read-back
/// (``MetadataInventory``), never from the settings at the time, so a settings change while a
/// photo waits to be saved can't give an undated file a dated name, and a copy without optional
/// details never has one.
public struct ExportFileName: Equatable, Sendable {
    /// The name without an extension: `2026-11-22 14.03.07` or `8F3K2QXD`.
    public let base: String

    /// Whether the name holds the files' date and time, so an interface can say which kind it is
    /// (string 242: "File name, with the date and time" or "File name, random").
    public let isDated: Bool

    /// Creates a name.
    ///
    /// - Parameters:
    ///   - base: The name without an extension.
    ///   - isDated: Whether it holds the files' date and time.
    public init(base: String, isDated: Bool) {
        self.base = base
        self.isDated = isDated
    }

    /// The name of one file: the base and the format's extension, such as `8F3K2QXD.heic`.
    ///
    /// - Parameter format: The file's format.
    /// - Returns: The file name.
    public func fileName(for format: PhotoFormat) -> String {
        base + "." + Self.pathExtension(for: format)
    }

    /// The file name extension of a format: `dng`, `heic` or `jpg`, the extensions the system
    /// gives these types (`UTType.preferredFilenameExtension` of `com.adobe.raw-image`,
    /// `public.heic` and `public.jpeg`).
    ///
    /// - Parameter format: The format.
    /// - Returns: The extension.
    public static func pathExtension(for format: PhotoFormat) -> String {
        switch format {
        case .raw: "dng"
        case .heif: "heic"
        case .jpeg: "jpg"
        }
    }

    /// The name for one photo's files.
    ///
    /// - Parameters:
    ///   - inventories: The read-back of each file that gets the name: one, or the two of a RAW
    ///     pair.
    ///   - neutral: Whether Neutral File Names is on (``NopeSettings/neutralFileNames``).
    ///   - random: Makes a random name; ``NeutralFileName/make()`` unless a test gives another.
    /// - Returns: The dated name when every file holds the same date and time and `neutral` is
    ///   off; otherwise a new random name.
    public static func name(
        for inventories: [MetadataInventory], neutral: Bool, random: () -> String = NeutralFileName.make
    ) -> ExportFileName {
        if !neutral, let dated = datedBase(of: inventories) {
            return ExportFileName(base: dated, isDated: true)
        }
        return ExportFileName(base: random(), isDated: false)
    }

    /// The files' date and time as a name, `YYYY-MM-DD HH.MM.SS`, to the second, with no fraction
    /// and no time zone (decision 41), or `nil` when any file holds no date and time, or the
    /// files hold different ones.
    ///
    /// The date is the file's `DateTimeOriginal`, or its `DateTime` without one, as "YYYY:MM:DD
    /// HH:MM:SS" (EXIF 3.0, 4.6.5). A blank date, the Exif standard's form for "unknown" that a
    /// DNG carries with its date switch off (``MetadataPlan/unknownDateTime``), or an empty one
    /// holds no date.
    ///
    /// - Parameter inventories: The files' read-backs.
    /// - Returns: The name, or `nil`.
    static func datedBase(of inventories: [MetadataInventory]) -> String? {
        let dates = inventories.map(date(in:))
        guard let first = dates.first, let date = first, dates.allSatisfy({ $0 == date }) else { return nil }
        return date
    }

    /// One file's date and time as a name, or `nil` when it holds none.
    ///
    /// - Parameter inventory: The file's read-back.
    /// - Returns: `YYYY-MM-DD HH.MM.SS`, or `nil`.
    static func date(in inventory: MetadataInventory) -> String? {
        let written = text(of: dateTimeOriginal, in: inventory) ?? text(of: dateTime, in: inventory)
        guard let written else { return nil }
        let parts = written.split(whereSeparator: { $0 == ":" || $0 == " " }).map(String.init)
        let widths = [4, 2, 2, 2, 2, 2]
        guard parts.count == widths.count,
            zip(parts, widths).allSatisfy({ part, width in part.count == width && part.allSatisfy(\.isASCIIDigit) })
        else { return nil }
        return "\(parts[0])-\(parts[1])-\(parts[2]) \(parts[3]).\(parts[4]).\(parts[5])"
    }

    /// `DateTimeOriginal` in the Exif directory (EXIF 3.0, tag `0x9003`).
    static let dateTimeOriginal = MetadataAllowlist.TagID(.exif, 0x9003)

    /// `DateTime` in the primary directory (TIFF 6.0, tag `0x0132`).
    static let dateTime = MetadataAllowlist.TagID(.primary, 0x0132)

    /// The text of a tag that holds the Date and Time detail, or `nil` when the file has no such
    /// tag with text.
    ///
    /// - Parameters:
    ///   - id: The tag.
    ///   - inventory: The file's read-back.
    /// - Returns: The text.
    private static func text(of id: MetadataAllowlist.TagID, in inventory: MetadataInventory) -> String? {
        inventory.tags.first { $0.directory == id.directory && $0.tag == id.tag && $0.text?.isEmpty == false }?.text
    }
}

extension Character {
    /// Whether the character is one of the ASCII digits 0 to 9.
    fileprivate var isASCIIDigit: Bool {
        isASCII && isNumber
    }
}
