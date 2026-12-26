import Foundation
import Testing

@testable import NopeUI

/// Where the picture and the control column go in the column layout
/// (docs/design/BUILD-SPEC.md, 3.11).
struct CameraColumnFramesTests {
    /// The frames in a window with a 24-point status bar and a 20-point Home indicator inset.
    private func frames(window: CGSize, columnWidth: CGFloat = 104) -> CameraColumnFrames {
        CameraColumnFrames(
            space: CGSize(width: window.width, height: window.height - 44), bottomInset: 20, columnWidth: columnWidth,
            aspectRatio: window.width > window.height ? 4.0 / 3 : 3.0 / 4)
    }

    @Test(arguments: [
        CGSize(width: 1210, height: 834), CGSize(width: 1180, height: 820), CGSize(width: 1133, height: 744),
        CGSize(width: 1376, height: 1032), CGSize(width: 1024, height: 768),
    ])
    func aWideWindowsPictureTouchesTheLeadingAndLowerEdges(window: CGSize) {
        let frames = frames(window: window)
        #expect(frames.picture.minX == 0)
        // The space starts under the status bar, so the window's lower edge is 24 points less.
        #expect(abs(frames.picture.maxY - (window.height - 24)) < 0.001)
        #expect(frames.picture.minY >= -0.001)
        #expect(abs(frames.picture.width / frames.picture.height - 4.0 / 3) < 0.001)
        // The column has all the rest, at least what its controls need, inside the safe area.
        #expect(frames.column.minX == frames.picture.maxX)
        #expect(abs(frames.column.maxX - window.width) < 0.001)
        #expect(frames.column.width >= 104 - 0.001)
        #expect(frames.column.height == window.height - 44)
        #expect(frames.pictureSide == CGRect(x: 0, y: 0, width: frames.picture.width, height: window.height - 44))
    }

    @Test func anElevenInchPictureFillsTheHeightUnderTheStatusBar() {
        let frames = frames(window: CGSize(width: 1210, height: 834))
        #expect(abs(frames.picture.minY) < 0.001)
        #expect(abs(frames.picture.width - 1080) < 0.001)
        #expect(abs(frames.column.width - 130) < 0.001)
    }

    @Test func aTallWindowsPictureIsCenteredAboveTheHomeIndicator() {
        let frames = frames(window: CGSize(width: 834, height: 1210))
        #expect(frames.picture.minX == 0)
        #expect(frames.picture.width == 730)
        #expect(abs(frames.picture.midY - 1166.0 / 2) < 0.001)
        #expect(frames.column.width == 104)
    }

    @Test func aWiderColumnTakesItsWidthFromThePicture() {
        let frames = frames(window: CGSize(width: 1210, height: 834), columnWidth: 210)
        #expect(frames.picture.width == 1000)
        #expect(frames.column.width == 210)
    }

    @Test func aWindowNarrowerThanTheColumnHasNoPicture() {
        #expect(frames(window: CGSize(width: 90, height: 100)).picture.size == .zero)
    }

    @Test func whatIsOverThePictureKeepsClearOfTheHomeIndicator() {
        let below = CGRect(x: 0, y: 0, width: 1080, height: 810)
        #expect(CameraColumnFrames.reachBelow(picture: below, spaceHeight: 790) == 20)
        #expect(CameraColumnFrames.reachBelow(picture: below, spaceHeight: 810) == 0)
        #expect(CameraColumnFrames.reachBelow(picture: below, spaceHeight: 1166) == 0)
    }
}
