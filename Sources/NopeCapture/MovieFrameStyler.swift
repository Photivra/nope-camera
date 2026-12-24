import AVFoundation
import NopeCore

/// Makes a movie's frames again through a look: each decoded frame is drawn into a new buffer, which
/// the movie writer encodes (group VP of docs/plans/1.3.0.md).
///
/// Not `Sendable`: one copy uses it, from one queue at a time, and reads ``error`` afterwards.
final class MovieFrameStyler {
    /// Draws a frame through the look.
    private let render: MovieFrameRenderer
    /// How long the recording is, in seconds.
    private let duration: Double
    /// Called with the part done, at most once per percent.
    private let progress: @Sendable (Double) -> Void
    /// Gives the next decoded sample, or `nil` after the last.
    private let source: () -> CMSampleBuffer?
    /// Called once when a frame can't be made, so the other tracks' copies end too.
    private let didFail: () -> Void
    /// The buffers frames are drawn into, made with the first frame's size.
    private var pool: CVPixelBufferPool?
    /// The last percent reported.
    private var percent = 0

    /// Why a frame couldn't be made, or `nil`.
    private(set) var error: (any Error)?

    /// Creates a styler.
    ///
    /// - Parameters:
    ///   - render: Draws a frame through the look.
    ///   - duration: How long the recording is, in seconds; the progress is counted against it.
    ///   - progress: Called with the part done, from 0 to 1.
    ///   - next: Gives the next decoded sample, or `nil` after the last.
    ///   - didFail: Called once when a frame can't be made.
    init(
        render: @escaping MovieFrameRenderer, duration: Double, progress: @escaping @Sendable (Double) -> Void,
        next: @escaping () -> CMSampleBuffer?, didFail: @escaping () -> Void
    ) {
        self.render = render
        self.duration = duration
        self.progress = progress
        source = next
        self.didFail = didFail
    }

    /// The next frame, drawn, at its own time.
    ///
    /// - Returns: `nil` after the last frame, or when one couldn't be made: ``error`` then says why.
    func next() -> CMSampleBuffer? {
        // One pool per frame: a decoded 4K frame is about 25 MB.
        autoreleasepool {
            while error == nil, let sample = source() {
                // A buffer without a picture only marks a place in the movie.
                guard let frame = sample.imageBuffer else { continue }
                do {
                    let drawn = try drawn(frame, timing: sample.sampleTimingInfo(at: 0))
                    report(sample.presentationTimeStamp.seconds)
                    return drawn
                } catch {
                    self.error = error
                    didFail()
                }
            }
            return nil
        }
    }

    /// Draws a frame into a new buffer.
    ///
    /// - Parameters:
    ///   - frame: The decoded frame.
    ///   - timing: Its time and length.
    /// - Returns: The drawn frame.
    /// - Throws: Core Video's or Core Media's error, or the renderer's.
    private func drawn(_ frame: CVPixelBuffer, timing: CMSampleTimingInfo) throws -> CMSampleBuffer {
        let pool = try pool ?? Self.makePool(for: frame)
        self.pool = pool
        var target: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
        let drawing = try Self.required(target, status)
        // The color the frame is in: the drawing, the encoder and every player read it from here.
        CVBufferPropagateAttachments(frame, drawing)
        try render(frame, drawing)
        return try CMSampleBuffer(
            imageBuffer: drawing, formatDescription: CMVideoFormatDescription(imageBuffer: drawing), sampleTiming: timing)
    }

    /// Reports the part done, when it reached another percent.
    ///
    /// - Parameter seconds: The time of the frame just drawn.
    private func report(_ seconds: Double) {
        let part = seconds / duration
        guard part.isFinite else { return }
        let reached = Int(min(max(part, 0), 1) * 100)
        guard reached > percent else { return }
        percent = reached
        progress(Double(reached) / 100)
    }

    /// Makes the pool of buffers like a frame.
    ///
    /// - Parameter frame: The first frame.
    /// - Returns: The pool.
    /// - Throws: Core Video's error.
    private static func makePool(for frame: CVPixelBuffer) throws -> CVPixelBufferPool {
        let attributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: CVPixelBufferGetPixelFormatType(frame),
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

    /// How frames are decoded: 10 bits a channel, so an 8-bit recording loses nothing and a 10-bit
    /// one keeps its bits.
    static let decodedSettings: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
    ]

    /// How drawn frames are encoded: HEVC with 10 bits, at the recording's size, color and data rate.
    ///
    /// The camera chose the data rate for this picture, so the copy gets no less.
    ///
    /// - Parameters:
    ///   - format: The recording's picture format.
    ///   - bitRate: Its data rate, in bits per second; 0 when unknown, which leaves it to the encoder.
    /// - Returns: The writer's settings.
    static func encodedSettings(_ format: CMFormatDescription, bitRate: Float) -> [String: Any] {
        let size = CMVideoFormatDescriptionGetDimensions(format)
        var compression: [String: Any] = [
            AVVideoProfileLevelKey: hevcMain10
        ]
        if bitRate.isFinite, bitRate >= 1 { compression[AVVideoAverageBitRateKey] = Int(bitRate) }
        var settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: compression,
        ]
        if let color = color(of: format) { settings[AVVideoColorPropertiesKey] = color }
        return settings
    }

    /// The color a picture format names.
    ///
    /// - Parameter format: The format.
    /// - Returns: The primaries, transfer function and matrix, or `nil` unless it names all three, as
    ///   the writer needs them.
    static func color(of format: CMFormatDescription) -> [String: String]? {
        let names = [
            (AVVideoColorPrimariesKey, kCMFormatDescriptionExtension_ColorPrimaries),
            (AVVideoTransferFunctionKey, kCMFormatDescriptionExtension_TransferFunction),
            (AVVideoYCbCrMatrixKey, kCMFormatDescriptionExtension_YCbCrMatrix),
        ]
        var color: [String: String] = [:]
        for (key, name) in names {
            color[key] = CMFormatDescriptionGetExtension(format, extensionKey: name) as? String
        }
        return color.count == names.count ? color : nil
    }
}
