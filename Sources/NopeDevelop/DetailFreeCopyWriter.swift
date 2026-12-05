import Foundation
import NopeCore

/// Writes the copy without optional details of a saved file (issue #132). Placeholder until the
/// writer lands.
public struct DetailFreeCopyWriter: DetailFreeCopying {
    /// Creates a writer.
    public init() {}

    /// The copy, or `nil` when it can't be made.
    ///
    /// - Parameters:
    ///   - file: The saved file.
    ///   - plan: The plan of the copy.
    /// - Returns: The copy, or `nil`.
    public func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        nil
    }
}

extension RAWDeveloper: DetailFreeCopying {
    /// The copy without optional details, written by ``DetailFreeCopyWriter``.
    ///
    /// - Parameters:
    ///   - file: The saved file.
    ///   - plan: The plan of the copy.
    /// - Returns: The copy, or `nil`.
    public func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        DetailFreeCopyWriter().detailFreeCopy(of: file, plan: plan)
    }
}
