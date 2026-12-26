import Foundation

/// What every byte of a file is: image data, metadata the project's own reader reads, or
/// structure the format requires (issue #132; review finding F6 of docs/plans/1.1.0.md, 3.9).
///
/// Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): a copy without optional
/// details is shared only when its read-back passes the plan's allowlist, its image data equals
/// the saved file's byte for byte, and no byte of it is left over. A byte the reader doesn't read
/// could hold anything, so a file with one is never shared (fail closed).
@_spi(NopeInternals) public struct CopyImageAccount: Equatable, Sendable {
    /// The file's image data, in file order:
    /// - DNG: the RAW image data of IFD0 (its strips or tiles, joined), then the JPEG picture of
    ///   the preview for file browsers when there is one (issue #131);
    /// - HEIF: the data of every coded image item (each `hvc1` tile and the `grid` descriptor),
    ///   in item order, then each item property box (`hvcC`, `ispe`, `colr` and the others in
    ///   `ipco`), byte for byte;
    /// - JPEG: every segment from the first one that isn't application data or a comment (the
    ///   quantization and Huffman tables, the frame header, each scan with its entropy-coded data)
    ///   to the end of the image.
    public let imageData: [Data]

    /// How many bytes are neither image data, nor metadata the reader reads, nor structure the
    /// format requires (a header, a directory's entry table, a box header, word-alignment
    /// padding). Zero for a file every byte of which is accounted for.
    public let unaccountedByteCount: Int

    /// Creates an account.
    ///
    /// - Parameters:
    ///   - imageData: The image data, in file order.
    ///   - unaccountedByteCount: The bytes left over.
    public init(imageData: [Data], unaccountedByteCount: Int) {
        self.imageData = imageData
        self.unaccountedByteCount = unaccountedByteCount
    }
}

/// Splits a saved file or a copy into its image data and everything else
/// (``CopyImageAccount``).
///
/// The parsers only read: they never change a byte. Each refuses a file it can't walk completely
/// (a length past the end, a loop, an unknown structure in a place that must be known), and
/// a refusal fails the copy closed. They are fuzzed in the unit tests, as AGENTS.md asks of all
/// byte-level code.
@_spi(NopeInternals) public enum CopyImageData {
    /// The account of a file.
    ///
    /// - Parameters:
    ///   - data: The file's bytes.
    ///   - format: The file's format.
    /// - Returns: The account, or `nil` when the file can't be walked to its end.
    public static func account(_ data: Data, format: PhotoFormat) -> CopyImageAccount? {
        let bytes = [UInt8](data)
        switch format {
        case .raw: return TIFFCopyAccount.account(bytes)
        case .heif: return HEIFCopyAccount.account(bytes)
        case .jpeg: return JPEGCopyAccount.account(bytes)
        }
    }
}
