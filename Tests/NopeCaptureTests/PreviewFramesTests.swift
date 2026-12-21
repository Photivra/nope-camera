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
    @Test func aFrameKeepsWhatItWasMadeWith() throws {
        let buffer = try #require(testPixelBuffer())
        let frame = PreviewFrame(pixelBuffer: buffer, rotationAngle: 90, isMirrored: true)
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
        await feed.setHandler { _ in received.withLock { $0 += 1 } }
        #expect(feed.wantsFrames)
        #expect(feed.deliver(frame))
        #expect(received.withLock { $0 } == 1)

        await feed.setHandler(nil)
        #expect(!feed.wantsFrames)
        #expect(!feed.deliver(frame))
        #expect(received.withLock { $0 } == 1)
    }

    @Test func theListenerFollowsEachChange() async {
        let feed = PreviewFrameFeed()
        let calls = OSAllocatedUnfairLock(initialState: [Bool]())
        feed.listen { wanted in calls.withLock { $0.append(wanted) } }
        await feed.setHandler { _ in }
        await feed.setHandler(nil)
        #expect(calls.withLock { $0 } == [true, false])
    }

    @Test func thePreviewHandleSetsItsFeedsHandler() async throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let calls = OSAllocatedUnfairLock(initialState: [Bool]())
        source.frameFeed.listen { wanted in calls.withLock { $0.append(wanted) } }
        await source.setPreviewFrameHandler { _ in }
        #expect(source.frameFeed.wantsFrames)
        await source.setPreviewFrameHandler(nil)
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
}
