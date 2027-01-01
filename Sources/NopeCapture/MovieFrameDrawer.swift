import AVFoundation
import NopeCore

/// Applies a look to one frame: reads the first buffer and fills the second, of the same size.
///
/// Stability: stable since 1.3.
///
/// `NopeDevelop`'s `MovieLookRenderer` makes one; this module draws nothing itself.
public typealias MovieFrameRenderer = @Sendable (_ frame: CVPixelBuffer, _ target: CVPixelBuffer) throws -> Void

/// Draws the camera's frames through a look while they are recorded: each into a new buffer, which
/// the movie writer encodes (group VP of docs/plans/1.3.0.md).
///
/// The new buffer has 10 bits a channel, so an 8-bit frame loses nothing in the drawing and a 10-bit
/// one keeps its bits. The camera's own buffer is free again as soon as it is drawn: the camera has
/// only a few, and leaves frames out when they are all in use.
///
/// Not `Sendable`: one recording uses it, from one queue.
final class MovieFrameDrawer {
    /// Draws a frame through the look.
    private let render: MovieFrameRenderer
    /// The buffers frames are drawn into, made with the first frame's size.
    private var pool: CVPixelBufferPool?
    /// Copies each frame before it is drawn, or `nil` to draw from the camera's own buffer.
    private var copier: CameraFrameCopier?

    /// Creates a drawer.
    ///
    /// - Parameters:
    ///   - render: Draws a frame through the look.
    ///   - copiesFrames: Whether each frame is copied first and drawn from the copy
    ///     (``VideoSessionConfiguration/copiesFramesToDraw``). Defaults to `false`.
    init(render: @escaping MovieFrameRenderer, copiesFrames: Bool = false) {
        self.render = render
        copier = copiesFrames ? CameraFrameCopier() : nil
    }

    /// Draws a frame into a new buffer.
    ///
    /// - Parameter sample: The camera's frame.
    /// - Returns: The drawn frame, at the same time.
    /// - Throws: Core Video's or Core Media's error, or the renderer's: there is no frame then.
    func drawn(_ sample: CMSampleBuffer) throws -> CMSampleBuffer {
        let given = try Self.required(sample.imageBuffer, kCMSampleBufferError_RequiredParameterMissing)
        let frame = try copier?.copy(given) ?? given
        let pool = try pool ?? Self.makePool(for: frame, format: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange)
        self.pool = pool
        var target: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
        let drawing = try Self.required(target, status)
        // The color the frame is in: the drawing, the encoder and every player read it from here.
        CVBufferPropagateAttachments(frame, drawing)
        try render(frame, drawing)
        return try CMSampleBuffer(
            imageBuffer: drawing, formatDescription: CMVideoFormatDescription(imageBuffer: drawing),
            sampleTiming: sample.sampleTimingInfo(at: 0))
    }

    /// Makes the pool of buffers of a frame's size.
    ///
    /// - Parameters:
    ///   - frame: The first frame.
    ///   - format: The buffers' pixel format.
    /// - Returns: The pool.
    /// - Throws: Core Video's error.
    static func makePool(for frame: CVPixelBuffer, format: OSType) throws -> CVPixelBufferPool {
        let attributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: format,
            kCVPixelBufferWidthKey: CVPixelBufferGetWidth(frame), kCVPixelBufferHeightKey: CVPixelBufferGetHeight(frame),
            // Shared with the GPU and the encoder without a copy.
            kCVPixelBufferIOSurfacePropertiesKey: [:] as [CFString: Any],
        ]
        var pool: CVPixelBufferPool?
        let status = CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
        return try required(pool, status)
    }

    /// What a system call made.
    ///
    /// - Parameters:
    ///   - made: What it made, or `nil` when it failed.
    ///   - status: The call's result.
    /// - Returns: What it made.
    /// - Throws: The result as an error, when nothing was made.
    static func required<Made>(_ made: Made?, _ status: OSStatus) throws -> Made {
        guard let made else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        return made
    }

    // MARK: - Settings

    /// The profile of 10-bit HEVC: the value of Video Toolbox's
    /// `kVTProfileLevel_HEVC_Main10_AutoLevel`, written out because this module doesn't link Video
    /// Toolbox (scripts/check-architecture.sh). A test compares the two.
    /// <https://developer.apple.com/documentation/videotoolbox/kvtprofilelevel_hevc_main10_autolevel>
    static let hevcMain10 = "HEVC_Main10_AutoLevel"

    /// The settings of drawn frames' encoder: those of the camera's own frames, and in HEVC with 10
    /// bits and the data rate asked for. A ProRes codec has one profile and its own data rate, so the
    /// system's settings are used as they are.
    ///
    /// - Parameters:
    ///   - recommended: The settings for the camera's own frames in the codec.
    ///   - codec: The codec.
    ///   - bitsPerSecond: The data rate to ask for, or `nil` to leave it to the system.
    /// - Returns: The writer's settings.
    static func videoSettings(_ recommended: [String: Any], codec: VideoFormat.Codec, bitsPerSecond: Int?) -> [String: Any] {
        guard codec == .hevc else { return recommended }
        var settings = recommended
        var compression = settings[AVVideoCompressionPropertiesKey] as? [String: Any] ?? [:]
        compression.merge(VideoEncoding.compression(bitsPerSecond: bitsPerSecond, system: recommended) ?? [:]) { $1 }
        compression[AVVideoProfileLevelKey] = hevcMain10
        settings[AVVideoCompressionPropertiesKey] = compression
        return settings
    }
}
