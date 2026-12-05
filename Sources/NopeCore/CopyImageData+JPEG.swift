import Foundation

/// The JPEG part of CopyImageData. Placeholder until the parser lands.
enum JPEGCopyAccount {
    /// The account of a file, or `nil` when it can't be walked to its end.
    ///
    /// - Parameter bytes: The file's bytes.
    /// - Returns: The account, or `nil`.
    static func account(_ bytes: [UInt8]) -> CopyImageAccount? {
        nil
    }
}
