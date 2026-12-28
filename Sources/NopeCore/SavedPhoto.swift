import Foundation

/// Whether a saved photo is signed, and if not, why.
///
/// Stability: stable since 1.2.
///
/// An unsigned photo is never presented as signed: the interface shows the reason (issue #1,
/// "never hidden: not signed").
public enum SignatureStatus: Equatable, Sendable {
    /// Why a photo isn't signed. It is also sent to the Apple Watch app (``PhoneUpdate``), so
    /// its raw values are part of the watch message format.
    public enum UnsignedReason: String, Equatable, Codable, Sendable, CaseIterable {
        /// The person turned signing off (``MetadataSettings/signsPhotos``).
        case turnedOff
        /// This build has no signer (no ``PhotoSigning`` was supplied).
        case unavailable
        /// The signer failed for at least one file.
        case failed
        /// A signed file failed the read-back, for example because the system can't open it,
        /// so its unsigned file, which passed, was saved instead (issue #66).
        case signedFileFailedCheck
    }

    /// Every file carries a Content Credentials manifest.
    case signed
    /// At least one file has no manifest, for this reason.
    case unsigned(UnsignedReason)
}

/// A photo that passed the read-back and was saved to Photos or an external drive (``place``).
///
/// Stability: stable since 1.2.
public struct SavedPhoto: Equatable, Sendable {
    /// The formats saved, in the order they were built.
    public let formats: [PhotoFormat]
    /// Whether the photo is the processed fallback of a lens without Bayer RAW, or the processed
    /// photo an app chose. `false` for a photo in a format the app added (``addedFormat``).
    public let isProcessedFallback: Bool
    /// Whether the photo is signed.
    public let signature: SignatureStatus
    /// Every tag, block and property of each saved file, for the "What's in your last photo"
    /// screen (issue #1). Kept in memory only, because add-only access can't read Photos.
    public let metadata: [PhotoFormat: MetadataInventory]
    /// A small picture of the photo for the last-photo thumbnail (issue #36), or `nil` when
    /// there is no thumbnailer or the file couldn't be read. In memory only.
    public let thumbnail: PhotoThumbnail?
    /// "What's in this photo": the facts read back from the saved files (issue #53), or `nil`
    /// for a record made outside ``PhotoSaver``. In memory only.
    public let details: PhotoDetails?
    /// The photo's place in an exposure bracket, or `nil` for a photo taken on its own. In
    /// memory only: the session's values, never written to the files
    /// (docs/design/BRACKETING.md, section 4, "The result").
    public let bracket: BracketPlace?
    /// The recording, when this is a video and not a photo, or `nil`. A video has no
    /// ``formats``, ``metadata`` or ``details``; its own are ``videoDetails``.
    public internal(set) var video: SavedRecording?
    /// What's in the video, or `nil` for a photo and a video whose file wasn't read back.
    public let videoDetails: VideoDetails?
    /// Where the photo or video was saved. Photos unless ``PhotoSaver`` or the recording says
    /// otherwise.
    public var place = PhotoPlace.photos
    /// The format the app added that the photo was taken in (``AddedPhotoFormat``), or `nil` for
    /// a photo in one of the package's own formats and for a video. An interface names such a
    /// photo by the format's own label, never as single-frame RAW. New in 1.3.
    public var addedFormat: AddedPhotoFormat?

    /// Creates a saved-photo record.
    ///
    /// - Parameters:
    ///   - formats: The formats saved.
    ///   - isProcessedFallback: Whether it is the processed fallback.
    ///   - signature: The signature status.
    ///   - metadata: Each file's read-back inventory.
    ///   - thumbnail: The photo's thumbnail, or `nil`.
    ///   - details: The photo's details, or `nil`.
    ///   - bracket: The photo's place in a bracket, or `nil`.
    public init(
        formats: [PhotoFormat], isProcessedFallback: Bool, signature: SignatureStatus,
        metadata: [PhotoFormat: MetadataInventory], thumbnail: PhotoThumbnail? = nil, details: PhotoDetails? = nil,
        bracket: BracketPlace? = nil
    ) {
        self.formats = formats
        self.isProcessedFallback = isProcessedFallback
        self.signature = signature
        self.metadata = metadata
        self.thumbnail = thumbnail
        self.details = details
        self.bracket = bracket
        video = nil
        videoDetails = nil
    }

    /// Creates the record of a saved video, for Last Photo (issue #22).
    ///
    /// - Parameter video: The recording. Its preview isn't kept here: ``SessionPhoto/preview`` holds it.
    public init(video: SavedRecording) {
        formats = []
        isProcessedFallback = false
        signature =
            switch video.signature {
            case .off: .unsigned(.turnedOff)
            case .signed: .signed
            case .failed, .noRoom: .unsigned(.failed)
            }
        metadata = [:]
        thumbnail = video.contents?.thumbnail
        details = nil
        bracket = nil
        self.video = video.withoutContents
        videoDetails = video.contents?.details
        place = video.place.drive.map(PhotoPlace.drive) ?? .photos
    }

    /// The same record with its place in a bracket.
    ///
    /// - Parameter place: The photo's place in its bracket.
    /// - Returns: The record with ``bracket`` set.
    func placed(in place: BracketPlace) -> SavedPhoto {
        var placed = SavedPhoto(
            formats: formats, isProcessedFallback: isProcessedFallback, signature: signature, metadata: metadata,
            thumbnail: thumbnail, details: details, bracket: place)
        placed.place = self.place
        placed.addedFormat = addedFormat
        return placed
    }
}
