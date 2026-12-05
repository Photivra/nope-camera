import Foundation

/// Writes a copy of a saved file that holds only the details of a metadata plan: the copy
/// without optional details of When Sharing (issue #132; docs/design/release-1.1.md, 7.4).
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
    ///   - plan: The plan of the copy: every optional detail removed, with the person's Standard
    ///     File Tags choice (``ShareWithoutDetails/settings(from:)``).
    /// - Returns: The copy, unsigned, or `nil` when it can't be made for this file.
    func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile?
}

/// The copy without optional details: what it holds, and its summary
/// (docs/design/release-1.1.md, 7.4 and 7.7).
public enum ShareWithoutDetails {
    /// The metadata choices of a copy without optional details: exactly those of "Remove All
    /// Optional Details", with the person's Standard File Tags choice, and no signature (a
    /// signature doesn't survive a change to the file; string 32).
    ///
    /// - Parameter current: The person's metadata choices now.
    /// - Returns: The copy's choices.
    public static func settings(from current: MetadataSettings) -> MetadataSettings {
        var settings = MetadataSettings()
        settings.writesStandardFileTags = current.writesStandardFileTags
        return settings
    }
}
