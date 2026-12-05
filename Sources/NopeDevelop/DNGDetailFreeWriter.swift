import Foundation
import NopeCore

/// Writes a DNG copy that holds only the tags of a metadata plan (issue #132). Placeholder until
/// the writer lands.
enum DNGDetailFreeWriter {
    /// The copy, or `nil` when it can't be made safely.
    ///
    /// - Parameters:
    ///   - dng: The saved DNG.
    ///   - plan: The plan of the copy.
    /// - Returns: The copy's bytes, or `nil`.
    static func copy(of dng: Data, plan: MetadataPlan) -> Data? {
        nil
    }
}
