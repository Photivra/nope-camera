import AVFoundation
import NopeCore
import os

/// One live video frame for a viewfinder that draws the picture itself, such as the viewfinder's
/// color table mode (issue #350, decision 203).
///
/// Stability: stable since 1.2.
///
/// The frame is in the sensor's orientation and not mirrored: the viewfinder turns it clockwise
/// by ``rotationAngle`` and then mirrors it left to right when ``isMirrored`` is `true`, as the
/// live frame analysis does with its sampled grid (`LumaFrame.oriented(quarterTurns:mirrored:)`).
///
/// Privacy rule: a frame is for drawing on the screen only. It is never stored, copied whole,
/// logged or saved; the video output's buffer goes back to the system when the receiver returns.
///
/// `@unchecked Sendable`: the pixel buffer is only read, on the video queue that delivered it.
public struct PreviewFrame: @unchecked Sendable {
    /// The frame's pixels, in the video output's format (bi-planar 4:2:0, full range where the
    /// device offers it).
    @_spi(NopeInternals) public let pixelBuffer: CVPixelBuffer

    /// The clockwise angle, in degrees, to turn the frame by to show it upright: the
    /// viewfinder's rotation, 0 before one is known.
    @_spi(NopeInternals) public let rotationAngle: Double

    /// Whether to mirror the turned frame left to right, as the viewfinder does for the front
    /// camera.
    @_spi(NopeInternals) public let isMirrored: Bool

    /// The camera's time of the frame, in seconds, or `nil` when it isn't known. Unlike the moment the
    /// frame arrives, it doesn't depend on how busy the video queue is.
    @_spi(NopeInternals) public let time: Double?

    /// The clockwise angle, in degrees, that turns the frame the way a recording started now would
    /// lie (`AVCaptureDevice.RotationCoordinator.videoRotationAngleForHorizonLevelCapture`), for a
    /// picture shown away from the device, such as a connected monitor's
    /// (``turnedAsRecorded()``). The viewfinder's own angle before one is known.
    @_spi(NopeInternals) public let captureAngle: Double

    /// Creates a frame whose time isn't known.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The frame's pixels.
    ///   - rotationAngle: The clockwise angle to turn it by, in degrees.
    ///   - isMirrored: Whether to mirror it after turning.
    public init(pixelBuffer: CVPixelBuffer, rotationAngle: Double, isMirrored: Bool) {
        self.pixelBuffer = pixelBuffer
        self.rotationAngle = rotationAngle
        self.isMirrored = isMirrored
        captureAngle = rotationAngle
        time = nil
    }

    /// Creates a frame of the camera's.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The frame's pixels.
    ///   - rotationAngle: The clockwise angle to turn it by, in degrees.
    ///   - isMirrored: Whether to mirror it after turning.
    ///   - captureAngle: The clockwise angle that turns it the way a recording lies, in degrees, or
    ///     `nil` before one is known.
    ///   - time: The frame's presentation time.
    init(pixelBuffer: CVPixelBuffer, rotationAngle: Double, isMirrored: Bool, captureAngle: Double? = nil, time: CMTime) {
        self.pixelBuffer = pixelBuffer
        self.rotationAngle = rotationAngle
        self.isMirrored = isMirrored
        self.captureAngle = captureAngle ?? rotationAngle
        self.time = time.isNumeric ? time.seconds : nil
    }

    /// Creates a frame from another's pixels and time.
    ///
    /// - Parameters:
    ///   - frame: The frame.
    ///   - rotationAngle: The clockwise angle to turn it by, in degrees.
    ///   - isMirrored: Whether to mirror it after turning.
    private init(_ frame: PreviewFrame, rotationAngle: Double, isMirrored: Bool) {
        pixelBuffer = frame.pixelBuffer
        self.rotationAngle = rotationAngle
        self.isMirrored = isMirrored
        captureAngle = frame.captureAngle
        time = frame.time
    }

    /// The frame as a recording holds it: turned by ``captureAngle`` and not mirrored, for a picture
    /// shown away from the device, such as a connected monitor's. A video is never mirrored, also
    /// from the front camera, and it lies the way the device is held, whichever way the app's own
    /// interface is turned.
    ///
    /// - Returns: The same pixels and time, with the recording's turn.
    @_spi(NopeInternals) public func turnedAsRecorded() -> PreviewFrame {
        PreviewFrame(self, rotationAngle: captureAngle, isMirrored: false)
    }
}

/// Receives the live video frames for a viewfinder, called on the video queue for every frame
/// the camera delivers while it is set. It must return quickly: a frame that arrives while it
/// is still busy is dropped (`AVCaptureVideoDataOutput.alwaysDiscardsLateVideoFrames`), and the
/// live analysis waits for it.
///
/// Stability: stable since 1.2.
public typealias PreviewFrameHandler = @Sendable (PreviewFrame) -> Void

/// Passes live video frames from the capture session to a viewfinder's handler, and tells the
/// session when frames are wanted.
///
/// Several viewfinders of one session can want frames at once: the camera screen's stays on screen
/// under the Light Meter page's. Each has a handler of its own; the newest gets the frames, and
/// when it leaves, the one before gets them again, as the shared preview layer goes back to it.
///
/// A picture shown beside the viewfinder, such as a connected monitor's, has a handler of another
/// kind (``setMonitorHandler(_:for:)``): each of those gets every frame, whichever viewfinder is the
/// newest, and the viewfinder's frames go on as before.
///
/// Each ``CaptureSessionPreviewSource`` has one. The session's live view
/// (``SystemCaptureHardware``) listens to it: while a handler is set, its one video data output
/// stays in the session, also when no analysis is on, so the histogram and a table mode share it
/// (plan 1.2.0, 5.11).
///
/// `@unchecked Sendable`: its state is behind a lock.
final class PreviewFrameFeed: @unchecked Sendable {
    /// Called when frames become wanted or no longer wanted.
    typealias Listener = @Sendable (Bool) async -> Void

    /// The handlers, and the listener of the session's live view.
    private struct State {
        /// Each viewfinder's handler, oldest first; the last one gets the frames.
        var handlers: [(viewer: ObjectIdentifier, handler: PreviewFrameHandler)] = []
        /// Each monitor picture's handler; every one gets the frames.
        var monitors: [(viewer: ObjectIdentifier, handler: PreviewFrameHandler)] = []
        /// Whether any handler is set.
        var isWanted: Bool { !handlers.isEmpty || !monitors.isEmpty }
        /// The live view's listener, or `nil` before one is attached.
        var listener: Listener?
    }

    /// The state.
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Creates a feed with no handlers and no listener.
    init() {}

    /// Whether a handler is set. Safe to read from any thread.
    var wantsFrames: Bool {
        state.withLock { $0.isWanted }
    }

    /// Sets or removes one viewfinder's handler, and waits until the listener has followed. The
    /// handlers of other viewfinders stay. The listener is called only when frames become wanted
    /// or no longer wanted, so the session isn't reconfigured when one viewfinder takes over from
    /// another.
    ///
    /// - Parameters:
    ///   - handler: The handler, which becomes the newest, or `nil` to stop this viewfinder's frames.
    ///   - viewer: The viewfinder the handler belongs to.
    func setHandler(_ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier) async {
        let change = state.withLock { state -> (listener: Listener?, isWanted: Bool)? in
            let wasWanted = state.isWanted
            state.handlers.removeAll { $0.viewer == viewer }
            if let handler { state.handlers.append((viewer, handler)) }
            return state.isWanted == wasWanted ? nil : (state.listener, state.isWanted)
        }
        guard let change else { return }
        await change.listener?(change.isWanted)
    }

    /// Sets or removes the handler of one picture shown beside the viewfinder, and waits until the
    /// listener has followed. Every such handler gets every frame, and the viewfinders' handlers
    /// stay as they are. The listener is called only when frames become wanted or no longer wanted.
    ///
    /// - Parameters:
    ///   - handler: The handler, or `nil` to stop this picture's frames.
    ///   - viewer: The picture the handler belongs to.
    func setMonitorHandler(_ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier) async {
        let change = state.withLock { state -> (listener: Listener?, isWanted: Bool)? in
            let wasWanted = state.isWanted
            state.monitors.removeAll { $0.viewer == viewer }
            if let handler { state.monitors.append((viewer, handler)) }
            return state.isWanted == wasWanted ? nil : (state.listener, state.isWanted)
        }
        guard let change else { return }
        await change.listener?(change.isWanted)
    }

    /// Attaches the session's live view, which adds or removes its video output as frames are
    /// wanted.
    ///
    /// - Parameter listener: Called with `true` when the first handler is set and `false` when
    ///   the last is removed.
    func listen(_ listener: @escaping Listener) {
        state.withLock { $0.listener = listener }
    }

    /// Gives a frame to the newest viewfinder's handler, if one is set, and to every monitor
    /// picture's. Called on the video queue.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: Whether a handler took it.
    @discardableResult
    func deliver(_ frame: PreviewFrame) -> Bool {
        let (newest, monitors) = state.withLock { ($0.handlers.last?.handler, $0.monitors.map(\.handler)) }
        newest?(frame)
        for monitor in monitors { monitor(frame) }
        return newest != nil || !monitors.isEmpty
    }
}

/// When the live view's one video data output belongs in the session.
enum LiveVideoOutputRule {
    /// Whether the video output is needed: a camera is attached, and an analysis or a
    /// viewfinder's frame handler wants frames.
    ///
    /// - Parameters:
    ///   - needs: What the live analysis measures.
    ///   - wantsFrames: Whether a viewfinder's frame handler is set.
    ///   - hasCamera: Whether a camera is attached.
    /// - Returns: Whether the output belongs in the session.
    static func isNeeded(needs: LiveAnalysisNeeds, wantsFrames: Bool, hasCamera: Bool) -> Bool {
        hasCamera && (!needs.isEmpty || wantsFrames)
    }

    /// Whether the output belongs in the session, whether or not its frames are needed now.
    ///
    /// Adding or removing an output while the movie output records ends the recording
    /// (`AVError.Code.sessionConfigurationChanged`: "Recording stopped because the configuration of
    /// media sources and destinations changed"). So in Video the output stays in the session, and
    /// its connection is turned on and off instead (`AVCaptureConnection.isEnabled`, "to stop the
    /// flow of data to a given output during capture", AVCaptureSession.h): turning the histogram
    /// on or hiding the controls never ends a recording.
    ///
    /// - Parameters:
    ///   - isNeeded: Whether its frames are needed (``isNeeded(needs:wantsFrames:hasCamera:)``).
    ///   - hasCamera: Whether a camera is attached.
    ///   - delivery: How the frames are asked for in Video, or `nil` in Photo.
    /// - Returns: Whether the output belongs in the session.
    static func belongsInSession(isNeeded: Bool, hasCamera: Bool, delivery: LiveVideoDelivery?) -> Bool {
        switch delivery {
        case nil: isNeeded
        case .leftOut: false
        case .sized, .previewSized: isNeeded || hasCamera
        }
    }
}

/// How the live frames are asked for in Video.
enum LiveVideoDelivery: Equatable {
    /// At a whole division of the recording's size.
    case sized(PhotoDimensions)
    /// At iOS's own preview size (`AVCaptureVideoDataOutput.deliversPreviewSizedOutputBuffers`).
    case previewSized
    /// Not at all: the camera doesn't run beside them.
    case leftOut

    /// Chooses it.
    ///
    /// In ProRes RAW iOS scales no frame: asked for 2112 × 1512 of 4224 × 3024 pixels, the session
    /// doesn't start (measured on an iPhone 18 Pro, 2026-12-29: `AVError` -11800 under
    /// `scalingNeeded`). At full size the output offers only the packed Bayer data, which nothing here
    /// reads. So RAW asks for iOS's preview size. **Assumption** until a device check: that the camera
    /// runs with it. When it doesn't, the output is left out, with which it was measured to run. iOS's
    /// preview size also makes focus, exposure and white balance change faster
    /// (AVCaptureVideoDataOutput.h), so every other format keeps ``LiveVideoFrameSize``.
    ///
    /// - Parameters:
    ///   - isRAW: Whether the camera records ProRes RAW.
    ///   - size: The camera format's size.
    ///   - rawRunsWithFrames: `false` once the camera didn't run in RAW beside the frames.
    /// - Returns: How to ask.
    static func delivery(isRAW: Bool, size: PhotoDimensions, rawRunsWithFrames: Bool) -> LiveVideoDelivery {
        guard isRAW else { return .sized(LiveVideoFrameSize.size(for: size)) }
        return rawRunsWithFrames ? .previewSized : .leftOut
    }
}

/// The size of the live frames asked for in Video.
///
/// With the `.photo` preset iOS delivers frames of about the screen's size; with a video format it
/// delivers them at the recording's full size, which the viewfinder and the analysis don't need
/// (AGENTS.md, "Battery"). iOS's own preview size isn't used beside a recording, because it also
/// makes focus, exposure and white balance change faster (AVCaptureVideoDataOutput.h,
/// `deliversPreviewSizedOutputBuffers`), which would show in the video.
enum LiveVideoFrameSize {
    /// The fewest pixels along the long side: about an iPhone screen's height, so a viewfinder that
    /// draws the frames itself stays sharp.
    static let smallestLongSide = 1600

    /// The largest whole division of the camera's size that keeps ``smallestLongSide``, with even
    /// sides, as 4:2:0 frames need. A whole division keeps the aspect ratio exactly; another raises
    /// an exception (AVCaptureVideoDataOutput.h, `videoSettings`).
    ///
    /// - Parameter size: The camera format's size.
    /// - Returns: The frames' size: the camera's own when nothing smaller fits.
    static func size(for size: PhotoDimensions) -> PhotoDimensions {
        let longSide = max(size.width, size.height)
        let largest = max(longSide / smallestLongSide, 1)
        let divisor = (1...largest).last { divisor in
            size.width.isMultiple(of: 2 * divisor) && size.height.isMultiple(of: 2 * divisor)
        }
        guard let divisor else { return size }
        return PhotoDimensions(width: size.width / divisor, height: size.height / divisor)
    }
}

/// The pixel format of the live frames asked for.
enum LiveFrameFormat {
    /// Asks for 8-bit frames, enough for a picture, and while the frames hold the Log signal for
    /// 10-bit ones: a table that turns Log into ordinary video spreads its steps apart. Worked out for
    /// Apple Log through ACES 2.0's SDR view (2026-12-24, 100,000 random colors over 12 stops),
    /// rounding a frame to 8 bits moves a color by 2.9 steps of 10-bit video on average, and to 10
    /// bits by 0.7. Full range (0 to 255,
    /// or 0 to 1023) comes before video range, which ``LumaPlane`` converts.
    ///
    /// - Parameters:
    ///   - signal: What the frames hold.
    ///   - offered: The formats the video output offers.
    /// - Returns: The format, or `nil` to leave the device's own.
    static func wanted(for signal: HistogramSignal, offered: [OSType]) -> OSType? {
        let eightBit = [kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]
        let tenBit = [kCVPixelFormatType_420YpCbCr10BiPlanarFullRange, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange]
        return (signal == .log ? tenBit + eightBit : eightBit).first(where: offered.contains)
    }
}
