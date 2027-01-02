import Foundation

/// Reads a picture out of a recording. `NopeCapture` implements it with AVFoundation
/// (`SystemMovieFrameReader`).
///
/// Stability: stable since 1.3.
public protocol MovieFrameReading: Sendable {
    /// The first frame of a movie, as a player shows it: upright, in the sRGB color space.
    ///
    /// - Parameters:
    ///   - url: The movie's file. It is only read.
    ///   - maximumPixelSize: The longest side of the picture, in pixels.
    /// - Returns: The frame, or `nil` when it can't be read. A missing frame never fails a save.
    func firstFrame(of url: URL, maximumPixelSize: Int) async -> PhotoThumbnail?
}

/// Makes the two pictures Last Photo shows for a recording: a screen-size preview and a small
/// thumbnail, both of the first frame.
///
/// Stability: stable since 1.3.
///
/// Privacy: both are pixels in memory only, like a photo's (AGENTS.md, "Photos never linger"); the
/// app never plays the recording and keeps no copy of it.
public struct MoviePictures: Sendable {
    /// Reads the frame.
    private let reader: any MovieFrameReading
    /// Compresses and scales it.
    private let previewer: any PhotoPreviewing
    /// The app's sizes.
    private let limits: ViewerLimits

    /// Creates a maker of pictures.
    ///
    /// - Parameters:
    ///   - reader: Reads the first frame.
    ///   - previewer: Compresses it, and scales it for the thumbnail.
    ///   - limits: The app's sizes: ``ViewerLimits/previewMaximumPixelSize`` and
    ///     ``ViewerLimits/thumbnailPixelSize``.
    public init(reader: any MovieFrameReading, previewer: any PhotoPreviewing, limits: ViewerLimits) {
        self.reader = reader
        self.previewer = previewer
        self.limits = limits
    }

    /// Makes a recording's pictures.
    ///
    /// - Parameter url: The recording's file.
    /// - Returns: The preview and the thumbnail, each `nil` when it couldn't be made.
    func pictures(of url: URL) async -> (preview: PhotoPreview?, thumbnail: PhotoThumbnail?) {
        guard let frame = await reader.firstFrame(of: url, maximumPixelSize: limits.previewMaximumPixelSize),
            let preview = previewer.preview(of: frame)
        else { return (nil, nil) }
        return (preview, previewer.decode(preview, maximumPixelSize: limits.thumbnailPixelSize))
    }
}

/// What an interface can show of a recording that was just saved: its first frame, and what the file
/// holds.
///
/// Stability: stable since 1.3.
///
/// The camera model moves it from the save's result into ``CameraModel/sessionPhotos``, whose rules
/// release it.
public struct RecordingContents: Equatable, Sendable {
    /// The first frame at screen size, compressed, or `nil`.
    public let preview: PhotoPreview?
    /// The first frame as a thumbnail, or `nil`.
    public let thumbnail: PhotoThumbnail?
    /// What's in the file.
    public let details: VideoDetails

    /// Describes a recording's contents.
    ///
    /// - Parameters:
    ///   - preview: See ``preview``.
    ///   - thumbnail: See ``thumbnail``.
    ///   - details: See ``details``.
    public init(preview: PhotoPreview?, thumbnail: PhotoThumbnail?, details: VideoDetails) {
        self.preview = preview
        self.thumbnail = thumbnail
        self.details = details
    }
}
