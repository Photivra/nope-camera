import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The size of a wide video's picture on an iPhone, and what lies on its end (issue #439).
struct VideoPictureFrameTests {
    private let wide = PhotoDimensions(width: 3840, height: 2160)
    /// An exact 4:3 size, as a photo's.
    private let openGate = PhotoDimensions(width: 4032, height: 3024)
    /// An iPhone's open gate, 1.397:1 (`VideoResolution`, 4224 × 3024).
    private let iPhoneOpenGate = PhotoDimensions(width: 4224, height: 3024)

    @Test func onlyAShapeWiderThanAPhotoTakesTheWidth() {
        #expect(VideoPictureFrame.fillsWidth(wide))
        #expect(VideoPictureFrame.fillsWidth(PhotoDimensions(width: 2160, height: 3840)), "standing or lying")
        #expect(VideoPictureFrame.fillsWidth(iPhoneOpenGate), "1.397:1 is wider than a photo")
        #expect(!VideoPictureFrame.fillsWidth(openGate))
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 4032, height: 3022)), "4:3 but for its rounding")
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 1080, height: 1080)))
        #expect(!VideoPictureFrame.fillsWidth(nil), "Photo")
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 0, height: 2160)))
        #expect(!VideoPictureFrame.fillsWidth(PhotoDimensions(width: 3840, height: 0)))
    }

    /// The spaces inside the safe area of docs/design/finish-1.0.md, 1.3, each with the inset below
    /// it, and the picture of a 16:9 video there.
    @Test(arguments: [
        // 440 × 956: the screen's whole width.
        (CGSize(width: 440, height: 860), 34.0, CGSize(width: 440, height: 782.22)),
        // 402 × 874, 393 × 852, 375 × 812: a little narrower, so the shutter row stays under it.
        (CGSize(width: 402, height: 778), 34.0, CGSize(width: 397.69, height: 707)),
        (CGSize(width: 393, height: 759), 34.0, CGSize(width: 387, height: 688)),
        (CGSize(width: 390, height: 763), 34.0, CGSize(width: 389.25, height: 692)),
        (CGSize(width: 375, height: 728), 34.0, CGSize(width: 369.56, height: 657)),
        // 375 × 667, with a Home button: no inset to reach into.
        (CGSize(width: 375, height: 647), 0.0, CGSize(width: 314.44, height: 559)),
    ])
    func thePictureIsAsWideAsTheShutterRowAllows(space: CGSize, bottomInset: Double, expected: CGSize) {
        let size = VideoPictureFrame.size(of: wide, in: space, shutterRowHeight: 88, bottomInset: bottomInset)
        #expect(abs(size.width - expected.width) < 0.01)
        #expect(abs(size.height - expected.height) < 0.01)
        // The shutter row, moved down, starts at or under the picture's end.
        let drop = VideoPictureFrame.shutterRowDrop(
            pictureHeight: size.height, spaceHeight: space.height, shutterRowHeight: 88, bottomInset: bottomInset)
        #expect(space.height + drop - 88 >= size.height - 0.01)
    }

    @Test func aSizeOrASpaceWithoutAnAreaGivesNoPicture() {
        let space = CGSize(width: 440, height: 860)
        #expect(VideoPictureFrame.size(of: PhotoDimensions(width: 0, height: 0), in: space, shutterRowHeight: 88, bottomInset: 34) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 0, height: 860), shutterRowHeight: 88, bottomInset: 34) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 440, height: 0), shutterRowHeight: 88, bottomInset: 34) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 440, height: 88), shutterRowHeight: 88, bottomInset: 0) == .zero)
    }

    @Test func theShutterRowReachesIntoHalfOfTheInsetBelow() {
        #expect(VideoPictureFrame.shutterRowReach(bottomInset: 34) == 17)
        #expect(VideoPictureFrame.shutterRowReach(bottomInset: 0) == 0)
        #expect(VideoPictureFrame.shutterRowReach(bottomInset: -4) == 0)
    }

    @Test func theShutterRowGoesDownOnlyWhereThePictureNeedsIt() {
        // 440 × 956: the picture leaves 77.78 points; 10.22 are missing, and half of the other 6.78 is added.
        let drop = VideoPictureFrame.shutterRowDrop(pictureHeight: 782.22, spaceHeight: 860, shutterRowHeight: 88, bottomInset: 34)
        #expect(abs(drop - 13.61) < 0.01)
        // A picture that takes all the room: the row is at its lowest.
        #expect(VideoPictureFrame.shutterRowDrop(pictureHeight: 707, spaceHeight: 778, shutterRowHeight: 88, bottomInset: 34) == 17)
        // Open gate ends far above the row, which keeps its place.
        #expect(VideoPictureFrame.shutterRowDrop(pictureHeight: 614.6, spaceHeight: 860, shutterRowHeight: 88, bottomInset: 34) == 0)
        // No inset: nowhere to go.
        #expect(VideoPictureFrame.shutterRowDrop(pictureHeight: 559, spaceHeight: 647, shutterRowHeight: 88, bottomInset: 0) == 0)
    }

    @Test func theLensRowReachesUpOverThePicturesEnd() {
        // 440 × 956: the shutter row starts 13.61 points lower, at 785.61, under a 56-point lens row.
        let covered = VideoPictureFrame.rowsOverPicture(pictureHeight: 782.22, spaceHeight: 873.61, rowsHeight: 56, shutterRowHeight: 88)
        #expect(abs(covered - 52.61) < 0.01)
        // Clean view: no lens row, and the shutter row is under the picture.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: 782.22, spaceHeight: 873.61, rowsHeight: 0, shutterRowHeight: 88) == 0)
        // A 4:3 height ends above the rows.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: 586.67, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88) == 0)
    }

    @Test("The layout takes the recorded size, or in Video the size the lens is about to record")
    func layoutDimensions() {
        #expect(VideoPictureFrame.dimensions(recorded: wide, isVideoOn: true, planned: openGate) == wide)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: true, planned: wide) == wide)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: true, planned: nil) == nil)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: false, planned: wide) == nil)
    }

    @Test func anIPhonesOpenGateIsAsWideAsTheScreenToo() {
        let size = VideoPictureFrame.size(of: iPhoneOpenGate, in: CGSize(width: 440, height: 860), shutterRowHeight: 88, bottomInset: 34)
        #expect(size.width == 440)
        #expect(abs(size.height - 614.6) < 0.1)
        // It ends above the lens row and the shutter row.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: size.height, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88) == 0)
    }
}
