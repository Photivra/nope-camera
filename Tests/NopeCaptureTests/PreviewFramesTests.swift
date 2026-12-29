import AVFoundation
import NopeCore
import Testing
import os

@_spi(NopeInternals) @testable import NopeCapture

/// Makes a small pixel buffer for a frame.
func testPixelBuffer(width: Int = 4, height: Int = 2) -> CVPixelBuffer? {
    var buffer: CVPixelBuffer?
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
    return buffer
}

/// The frames for a viewfinder that draws the picture itself (issue #350): the feed between the
/// preview handle and the session's live view, and when the one video output is needed.
struct PreviewFramesTests {
    /// Stands for a viewfinder in the feed.
    private final class Viewer {}

    /// The viewfinder of the tests that need only one.
    private let viewer = Viewer()

    @Test func aFrameKeepsWhatItWasMadeWith() throws {
        let buffer = try #require(testPixelBuffer())
        let frame = PreviewFrame(pixelBuffer: buffer, rotationAngle: 90, isMirrored: true)
        #expect(frame.time == nil)
        let timed = PreviewFrame(
            pixelBuffer: buffer, rotationAngle: 90, isMirrored: true, time: CMTime(value: 5, timescale: 2))
        #expect(timed.time == 2.5)
        #expect(timed.pixelBuffer === buffer && timed.rotationAngle == 90 && timed.isMirrored)
        #expect(PreviewFrame(pixelBuffer: buffer, rotationAngle: 0, isMirrored: false, time: .invalid).time == nil)
        #expect(frame.pixelBuffer === buffer)
        #expect(frame.rotationAngle == 90)
        #expect(frame.isMirrored)
    }

    @Test func theFeedPassesFramesOnlyWhileAHandlerIsSet() async throws {
        let feed = PreviewFrameFeed()
        let frame = PreviewFrame(pixelBuffer: try #require(testPixelBuffer()), rotationAngle: 0, isMirrored: false)
        #expect(!feed.wantsFrames)
        #expect(!feed.deliver(frame))

        let received = OSAllocatedUnfairLock(initialState: 0)
        // No listener yet: setting a handler still works.
        await feed.setHandler({ _ in received.withLock { $0 += 1 } }, for: ObjectIdentifier(viewer))
        #expect(feed.wantsFrames)
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == 1)

        await feed.setHandler(nil, for: ObjectIdentifier(viewer))
        #expect(!feed.wantsFrames)
        #expect(!feed.deliver(frame))
        #expect(received.withLock { $0 } == 1)
    }

    /// The Light Meter's picture over the camera's, with a picture style on: when the meter closed,
    /// it removed the one handler, and the camera's picture stood still.
    @Test func theViewfinderBeforeGetsTheFramesAgainWhenTheNewestLeaves() async throws {
        let feed = PreviewFrameFeed()
        let frame = PreviewFrame(pixelBuffer: try #require(testPixelBuffer()), rotationAngle: 0, isMirrored: false)
        let calls = OSAllocatedUnfairLock(initialState: [Bool]())
        feed.listen { wanted in calls.withLock { $0.append(wanted) } }
        let received = OSAllocatedUnfairLock(initialState: [String]())
        let camera = Viewer()
        let meter = Viewer()
        await feed.setHandler({ _ in received.withLock { $0.append("camera") } }, for: ObjectIdentifier(camera))
        await feed.setHandler({ _ in received.withLock { $0.append("meter") } }, for: ObjectIdentifier(meter))
        #expect(feed.deliver(frame))
        await feed.setHandler(nil, for: ObjectIdentifier(meter))
        #expect(feed.wantsFrames)
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == ["meter", "camera"])

        // One that leaves while a newer one draws takes nothing from it.
        await feed.setHandler({ _ in received.withLock { $0.append("meter") } }, for: ObjectIdentifier(meter))
        await feed.setHandler(nil, for: ObjectIdentifier(camera))
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == ["meter", "camera", "meter"])
        await feed.setHandler(nil, for: ObjectIdentifier(meter))
        #expect(!feed.wantsFrames)
        // The session followed only the first handler and the last one's removal.
        #expect(calls.withLock { $0 } == [true, false])
    }

    /// A connected monitor's picture is turned the way a recording lies and never mirrored, whichever
    /// way the viewfinder shows the frame.
    @Test func aFrameTurnsAsARecordingLies() throws {
        let buffer = try #require(testPixelBuffer())
        let time = CMTime(value: 5, timescale: 2)
        let frame = PreviewFrame(pixelBuffer: buffer, rotationAngle: 90, isMirrored: true, captureAngle: 180, time: time)
        #expect(frame.rotationAngle == 90 && frame.isMirrored && frame.captureAngle == 180)
        let recorded = frame.turnedAsRecorded()
        #expect(recorded.pixelBuffer === buffer)
        #expect(recorded.rotationAngle == 180 && recorded.captureAngle == 180)
        #expect(!recorded.isMirrored)
        #expect(recorded.time == 2.5)
        // Before the camera's capture angle is known, the viewfinder's own.
        let early = PreviewFrame(pixelBuffer: buffer, rotationAngle: 90, isMirrored: true, time: time)
        #expect(early.captureAngle == 90)
        #expect(early.turnedAsRecorded().rotationAngle == 90)
        #expect(PreviewFrame(pixelBuffer: buffer, rotationAngle: 270, isMirrored: false).captureAngle == 270)
    }

    /// A monitor's picture gets every frame beside the newest viewfinder, and keeps the video output
    /// in use by itself.
    @Test func aMonitorPictureGetsTheFramesBesideTheViewfinder() async throws {
        let feed = PreviewFrameFeed()
        let frame = PreviewFrame(pixelBuffer: try #require(testPixelBuffer()), rotationAngle: 0, isMirrored: false)
        let calls = OSAllocatedUnfairLock(initialState: [Bool]())
        feed.listen { wanted in calls.withLock { $0.append(wanted) } }
        let received = OSAllocatedUnfairLock(initialState: [String]())
        let camera = Viewer()
        let monitor = Viewer()
        let second = Viewer()

        // The monitor alone: the viewfinder shows its preview layer and takes no frames.
        await feed.setMonitorHandler({ _ in received.withLock { $0.append("monitor") } }, for: ObjectIdentifier(monitor))
        #expect(feed.wantsFrames)
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == ["monitor"])

        // With a viewfinder that draws its frames, both get each frame; a second monitor too.
        await feed.setHandler({ _ in received.withLock { $0.append("camera") } }, for: ObjectIdentifier(camera))
        await feed.setMonitorHandler({ _ in received.withLock { $0.append("second") } }, for: ObjectIdentifier(second))
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == ["monitor", "camera", "monitor", "second"])

        // A new handler for the same monitor replaces its earlier one.
        await feed.setMonitorHandler({ _ in received.withLock { $0.append("again") } }, for: ObjectIdentifier(monitor))
        await feed.setMonitorHandler(nil, for: ObjectIdentifier(second))
        received.withLock { $0 = [] }
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == ["camera", "again"])

        // The viewfinder leaves: the monitor still wants frames, and the session isn't told.
        await feed.setHandler(nil, for: ObjectIdentifier(camera))
        #expect(feed.wantsFrames)
        #expect(feed.deliver(frame))
        await feed.setMonitorHandler(nil, for: ObjectIdentifier(monitor))
        #expect(!feed.wantsFrames)
        #expect(!feed.deliver(frame))
        #expect(calls.withLock { $0 } == [true, false])

        // No listener: setting a monitor's handler still works.
        let quiet = PreviewFrameFeed()
        await quiet.setMonitorHandler({ _ in }, for: ObjectIdentifier(monitor))
        #expect(quiet.wantsFrames)
    }

    @Test func thePreviewHandleSetsItsFeedsMonitorHandler() async throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        await source.setMonitorFrameHandler({ _ in }, for: ObjectIdentifier(viewer))
        #expect(source.frameFeed.wantsFrames)
        await source.setMonitorFrameHandler(nil, for: ObjectIdentifier(viewer))
        #expect(!source.frameFeed.wantsFrames)
    }

    @Test func theListenerFollowsEachChange() async {
        let feed = PreviewFrameFeed()
        let calls = OSAllocatedUnfairLock(initialState: [Bool]())
        feed.listen { wanted in calls.withLock { $0.append(wanted) } }
        await feed.setHandler({ _ in }, for: ObjectIdentifier(viewer))
        await feed.setHandler(nil, for: ObjectIdentifier(viewer))
        #expect(calls.withLock { $0 } == [true, false])
    }

    @Test func thePreviewHandleSetsItsFeedsHandler() async throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let calls = OSAllocatedUnfairLock(initialState: [Bool]())
        source.frameFeed.listen { wanted in calls.withLock { $0.append(wanted) } }
        await source.setPreviewFrameHandler({ _ in }, for: ObjectIdentifier(viewer))
        #expect(source.frameFeed.wantsFrames)
        await source.setPreviewFrameHandler(nil, for: ObjectIdentifier(viewer))
        #expect(!source.frameFeed.wantsFrames)
        #expect(calls.withLock { $0 } == [true, false])
    }

    @Test func theVideoOutputIsNeededForAnAnalysisOrAViewfinderWithACamera() {
        #expect(!LiveVideoOutputRule.isNeeded(needs: [], wantsFrames: false, hasCamera: true))
        #expect(LiveVideoOutputRule.isNeeded(needs: .histogram, wantsFrames: false, hasCamera: true))
        #expect(LiveVideoOutputRule.isNeeded(needs: [], wantsFrames: true, hasCamera: true))
        #expect(LiveVideoOutputRule.isNeeded(needs: .histogram, wantsFrames: true, hasCamera: true))
        #expect(!LiveVideoOutputRule.isNeeded(needs: .histogram, wantsFrames: true, hasCamera: false))
        #expect(!LiveVideoOutputRule.isNeeded(needs: [], wantsFrames: true, hasCamera: false))
    }

    /// In Video the output stays, so that an aid turned on or off can't end a recording.
    @Test func inVideoTheOutputStaysWhileACameraIsAttached() {
        for delivery in [LiveVideoDelivery.sized(PhotoDimensions(width: 1920, height: 1080)), .previewSized] {
            #expect(LiveVideoOutputRule.belongsInSession(isNeeded: false, hasCamera: true, delivery: delivery))
            #expect(!LiveVideoOutputRule.belongsInSession(isNeeded: false, hasCamera: false, delivery: delivery))
        }
        #expect(LiveVideoOutputRule.belongsInSession(isNeeded: true, hasCamera: true, delivery: nil))
        #expect(!LiveVideoOutputRule.belongsInSession(isNeeded: false, hasCamera: true, delivery: nil))
        #expect(!LiveVideoOutputRule.belongsInSession(isNeeded: true, hasCamera: true, delivery: .leftOut))
    }

    /// ProRes RAW never asks for scaled frames, with which an iPhone 18 Pro's camera didn't start.
    @Test func proResRAWAsksForNoScaledFrames() {
        let size = PhotoDimensions(width: 4224, height: 3024)
        func delivery(isRAW: Bool, runs: Bool) -> LiveVideoDelivery {
            .delivery(isRAW: isRAW, size: size, rawRunsWithFrames: runs)
        }
        #expect(delivery(isRAW: true, runs: true) == .previewSized)
        #expect(delivery(isRAW: true, runs: false) == .leftOut)
        for runs in [true, false] {
            #expect(delivery(isRAW: false, runs: runs) == .sized(PhotoDimensions(width: 2112, height: 1512)))
        }
    }

    /// Every size is a whole division with even sides, so its aspect ratio is the camera's.
    @Test(arguments: [
        (3840, 2160, 1920, 1080), (4224, 3024, 2112, 1512), (1920, 1080, 1920, 1080), (1280, 720, 1280, 720),
        // 5760 / 3 = 1920 has the even sides 1920 and 1080.
        (5760, 3240, 1920, 1080),
        // Half of 3842 is odd.
        (3842, 2162, 3842, 2162),
        // Not even to begin with: left as the camera has it.
        (3841, 2161, 3841, 2161),
    ])
    func liveFramesInVideoAreAWholeDivision(width: Int, height: Int, frameWidth: Int, frameHeight: Int) {
        let size = LiveVideoFrameSize.size(for: PhotoDimensions(width: width, height: height))
        #expect(size == PhotoDimensions(width: frameWidth, height: frameHeight))
    }

    /// 10-bit frames are asked for only while they hold Log, and 8-bit ones wherever no 10-bit ones
    /// are offered.
    @Test func logIsReadFromTenBitFrames() {
        let full8 = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        let video8 = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        let full10 = kCVPixelFormatType_420YpCbCr10BiPlanarFullRange
        let video10 = kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
        let all = [video8, full8, video10, full10]
        #expect(LiveFrameFormat.wanted(for: .preview, offered: all) == full8)
        #expect(LiveFrameFormat.wanted(for: .log, offered: all) == full10)
        #expect(LiveFrameFormat.wanted(for: .log, offered: [video8, full8, video10]) == video10)
        #expect(LiveFrameFormat.wanted(for: .log, offered: [video8, full8]) == full8)
        #expect(LiveFrameFormat.wanted(for: .preview, offered: [video10, video8]) == video8)
        #expect(LiveFrameFormat.wanted(for: .preview, offered: [video10]) == nil)
    }
}
