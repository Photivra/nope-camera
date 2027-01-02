import Foundation

/// Writes a copy of a saved file that holds only the details of a metadata plan: the copy
/// without optional details of When Sharing (issue #132; docs/design/release-1.1.md, 7.4).
///
/// Stability: stable since 1.2.
///
/// `NopeDevelop`'s `RAWDeveloper` writes one (`DetailFreeCopyWriter`): HEIF and JPEG through
/// ImageIO's lossless metadata copy (`CGImageDestinationCopyImageSource`), DNG by rewriting the
/// file's directories around its unchanged image data. ``PhotoSaver`` asks its developer for one
/// when the developer conforms; without one, no copy can be made and the share step says so.
///
/// Privacy rule (AGENTS.md, "Fail closed"): what the writer returns is never trusted. The copy
/// is read back with the project's own reader and shared only if it passes the plan's allowlist,
/// its image data equals the saved file's byte for byte, and every byte is accounted for
/// (``CopyImageData``).
public protocol DetailFreeCopying: Sendable {
    /// A copy of a saved file with only the plan's details.
    ///
    /// - Parameters:
    ///   - file: The saved file, as it was added to Photos.
    ///   - plan: The plan of the copy: every optional detail removed, with the person's Color
    ///     Space Tags choice (``ShareWithoutDetails/settings(from:)``).
    /// - Returns: The copy, unsigned, or `nil` when it can't be made for this file.
    func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile?
}

/// The copy without optional details: what it holds, and its summary
/// (docs/design/release-1.1.md, 7.4 and 7.7).
///
/// Stability: stable since 1.2.
public enum ShareWithoutDetails {
    /// The metadata choices of a copy without optional details: exactly those of "Remove All
    /// Optional Details", with the person's Color Space Tags choice, and no
    /// signature (a signature doesn't survive a change to the file; string 32).
    ///
    /// A copy of a DNG keeps the preview the saved file has, whatever
    /// ``MetadataSettings/writesRAWPreview`` says now: it is part of the image data the copy must
    /// match, and holds no details of its own.
    ///
    /// - Parameter current: The person's metadata choices now.
    /// - Returns: The copy's choices.
    public static func settings(from current: MetadataSettings) -> MetadataSettings {
        var settings = MetadataSettings()
        settings.writesColorSpaceTags = current.writesColorSpaceTags
        return settings
    }
}

extension ShareWithoutDetails {
    /// One copy without optional details that passed every check, with the saved file it was
    /// made from.
    public struct Copy: Equatable, Sendable {
        /// The saved file, as it was added to Photos.
        public let saved: PhotoFile
        /// The saved file's read-back.
        public let savedInventory: MetadataInventory
        /// The copy, unsigned.
        public let copy: PhotoFile
        /// The copy's read-back, which passed the plan's allowlist.
        public let copyInventory: MetadataInventory
        /// The app's ``NopeBrand/softwareName``, which tells the app's part of the saved file's
        /// `Software` from the system's in the summary.
        public let appName: String
        /// The generic camera model the saved file was written with
        /// (``MetadataTextOptions/genericCameraModel``), which tells a hidden camera model from
        /// the exact one in the summary.
        public let genericCameraModel: String
        /// The names of the entries in the copy that no list names, once each, in file order:
        /// what a policy with ``UnrecognizedEntries/kept`` let pass. Empty under a policy that
        /// refuses such entries, and until ``PhotoSaver`` sets it.
        ///
        /// Privacy rule (AGENTS.md, "An entry the policy doesn't name"): the app says that such an
        /// entry is in the file, so the summary of a copy says so too.
        public var unrecognizedEntryNames: [String] = []

        /// Creates a record.
        ///
        /// - Parameters:
        ///   - saved: The saved file.
        ///   - savedInventory: The saved file's read-back.
        ///   - copy: The copy.
        ///   - copyInventory: The copy's read-back.
        ///   - appName: The app's ``NopeBrand/softwareName``.
        ///   - genericCameraModel: The plan's ``MetadataTextOptions/genericCameraModel``.
        public init(
            saved: PhotoFile, savedInventory: MetadataInventory, copy: PhotoFile, copyInventory: MetadataInventory,
            appName: String, genericCameraModel: String
        ) {
            self.saved = saved
            self.savedInventory = savedInventory
            self.copy = copy
            self.copyInventory = copyInventory
            self.appName = appName
            self.genericCameraModel = genericCameraModel
        }
    }

    /// Why no copy is shared (docs/design/release-1.1.md, 7.7).
    public enum Failure: Equatable, Sendable {
        /// The copy couldn't be made or written: no copier, a file the copier refuses, no free
        /// space or a write error (string 239).
        case couldNotMake
        /// The copy was made, but its read-back found something outside the plan, its image data
        /// isn't the saved file's, or a byte of it isn't accounted for (string 34).
        case readBackFailed
    }

    /// The outcome of making the copies of one photo's files.
    public enum Outcome: Equatable, Sendable {
        /// Every file's copy passed, in the order of the saved files.
        case copies([Copy])
        /// No copy is shared, and why.
        case failed(Failure)
    }

    /// Whether a copy's image data is the saved file's, byte for byte, and every byte of the
    /// copy is accounted for (``CopyImageData``; review finding F6).
    ///
    /// - Parameters:
    ///   - saved: The saved file.
    ///   - copy: The copy.
    /// - Returns: `true` only when both files can be walked, the copy has no unaccounted byte,
    ///   and the image data is equal.
    public static func imageDataMatches(saved: PhotoFile, copy: PhotoFile) -> Bool {
        guard saved.format == copy.format,
            let savedAccount = CopyImageData.account(saved.data, format: saved.format),
            let copyAccount = CopyImageData.account(copy.data, format: copy.format)
        else { return false }
        return copyAccount.unaccountedByteCount == 0 && copyAccount.imageData == savedAccount.imageData
    }

    /// Whether a read-back holds an optional detail (a ``MetadataItem``): a tag with a value that
    /// carries it (``held(_:in:appName:genericCameraModel:)``). A copy that holds one is never
    /// shared, whatever the allowlist says.
    ///
    /// - Parameters:
    ///   - inventory: A read-back.
    ///   - appName: The app's ``NopeBrand/softwareName``.
    ///   - genericCameraModel: The plan's ``MetadataTextOptions/genericCameraModel``: a
    ///     `UniqueCameraModel` with any other value holds the exact camera model.
    /// - Returns: `true` when any optional detail is in it.
    public static func holdsAnOptionalDetail(
        _ inventory: MetadataInventory, appName: String, genericCameraModel: String
    ) -> Bool {
        MetadataItem.allCases.contains {
            held($0, in: [inventory], appName: appName, genericCameraModel: genericCameraModel)
        }
    }

    /// Whether any of some read-backs holds an optional detail.
    ///
    /// A text tag that is empty, or holds a blank date (only blanks and colons: the Exif
    /// standard's form for "unknown", ``MetadataPlan/unknownDateTime``, which a DNG carries in
    /// `DateTime` with Date and Time off, however the system pads or trims it), holds nothing.
    /// It is the same test the allowlist's blank date rule makes, without its length limit.
    ///
    /// - Parameters:
    ///   - item: The detail.
    ///   - inventories: The read-backs.
    ///   - appName: The app's ``NopeBrand/softwareName``, which tells the app's part of
    ///     `Software` from the system's. Whatever it is, a `Software` value is held by one of the
    ///     two items, so whether a read-back holds any detail doesn't depend on it.
    ///   - genericCameraModel: The plan's ``MetadataTextOptions/genericCameraModel``, which tells a
    ///     hidden camera model from the exact one.
    /// - Returns: `true` when a tag with a value carries it.
    static func held(
        _ item: MetadataItem, in inventories: [MetadataInventory], appName: String, genericCameraModel: String
    ) -> Bool {
        inventories.flatMap(\.tags).contains { tag in
            tag.text.map { !$0.allSatisfy { $0 == " " || $0 == ":" } } != false
                && PhotoDetails.holds(item, tag, appName: appName, genericCameraModel: genericCameraModel)
        }
    }

    /// The summary of a copy (docs/design/release-1.1.md, 7.4 and 7.7; figure
    /// `release-1.1/share-copy.svg`, panel C).
    public struct Summary: Equatable, Sendable {
        /// One optional detail and whether the saved file held it.
        public struct Row: Equatable, Sendable {
            /// The detail.
            public let item: MetadataItem
            /// Whether the saved file held it: the row reads "Removed" when it did and "Not in
            /// the file" when it didn't. A detail is never in the copy.
            public let wasInSavedFile: Bool

            /// Creates a row.
            ///
            /// - Parameters:
            ///   - item: The detail.
            ///   - wasInSavedFile: Whether the saved file held it.
            public init(item: MetadataItem, wasInSavedFile: Bool) {
                self.item = item
                self.wasInSavedFile = wasInSavedFile
            }
        }

        /// One row for every optional detail, in ``MetadataItem`` order; an interface puts them
        /// in the order of the Details in Each File page.
        public let rows: [Row]
        /// Whether the saved file was signed, so the summary says the copy is not (string 32).
        public let savedWasSigned: Bool
        /// The name the copy has.
        public let name: ExportFileName
        /// The formats of the copies, in the order of the saved files.
        public let formats: [PhotoFormat]
        /// The names of the entries that stay in the copies although no list names them, once
        /// each (``Copy/unrecognizedEntryNames``). An interface lists them as not recognized.
        public var unrecognizedEntryNames: [String] = []

        /// Creates a summary.
        ///
        /// - Parameters:
        ///   - rows: The rows.
        ///   - savedWasSigned: Whether the saved file was signed.
        ///   - name: The copy's name.
        ///   - formats: The copies' formats.
        public init(rows: [Row], savedWasSigned: Bool, name: ExportFileName, formats: [PhotoFormat]) {
            self.rows = rows
            self.savedWasSigned = savedWasSigned
            self.name = name
            self.formats = formats
        }
    }

    /// The summary of one photo's copies.
    ///
    /// - Parameters:
    ///   - copies: The copies that passed.
    ///   - savedSignature: The saved photo's signature status.
    ///   - name: The copies' name.
    /// - Returns: The summary.
    public static func summary(
        of copies: [Copy], savedSignature: SignatureStatus, name: ExportFileName
    ) -> Summary {
        let saved = copies.map(\.savedInventory)
        let appName = copies.first?.appName ?? ""
        let genericCameraModel = copies.first?.genericCameraModel ?? ""
        var seen: Set<String> = []
        var summary = Summary(
            rows: MetadataItem.allCases.map {
                Summary.Row(
                    item: $0, wasInSavedFile: held($0, in: saved, appName: appName, genericCameraModel: genericCameraModel))
            },
            savedWasSigned: savedSignature == .signed, name: name, formats: copies.map(\.copy.format))
        summary.unrecognizedEntryNames = copies.flatMap(\.unrecognizedEntryNames).filter { seen.insert($0).inserted }
        return summary
    }
}
