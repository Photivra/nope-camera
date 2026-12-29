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

    /// The spaces inside the safe area of docs/design/finish-1.0.md, 1.3.
    @Test(arguments: [
        (CGSize(width: 440, height: 860), CGSize(width: 440, height: 782.22)),
        (CGSize(width: 402, height: 778), CGSize(width: 402, height: 714.67)),
        (CGSize(width: 393, height: 759), CGSize(width: 393, height: 698.67)),
        (CGSize(width: 390, height: 763), CGSize(width: 390, height: 693.33)),
        (CGSize(width: 375, height: 728), CGSize(width: 375, height: 666.67)),
    ])
    func thePictureIsAsWideAsTheScreen(space: CGSize, expected: CGSize) {
        let size = VideoPictureFrame.size(of: wide, in: space)
        #expect(abs(size.width - expected.width) < 0.01)
        #expect(abs(size.height - expected.height) < 0.01)
    }

    @Test func aSpaceTooShortGivesThePictureItsHeight() {
        // A 4.7-inch iPhone: 375 × 647 points inside the safe area.
        let size = VideoPictureFrame.size(of: wide, in: CGSize(width: 375, height: 647))
        #expect(abs(size.height - 647) < 0.01)
        #expect(abs(size.width - 363.94) < 0.01)
    }

    @Test func aSizeOrASpaceWithoutAnAreaGivesNoPicture() {
        #expect(VideoPictureFrame.size(of: PhotoDimensions(width: 0, height: 0), in: CGSize(width: 440, height: 860)) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 0, height: 860)) == .zero)
        #expect(VideoPictureFrame.size(of: wide, in: CGSize(width: 440, height: 0)) == .zero)
    }

    @Test func theRowsReachUpOverThePicturesEnd() {
        // 440 × 956: the picture ends 10 points inside the shutter row, under a 56-point lens row.
        let covered = VideoPictureFrame.rowsOverPicture(pictureHeight: 782.22, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88)
        #expect(abs(covered - 66.22) < 0.01)
        // Clean view: the shutter row alone.
        #expect(abs(VideoPictureFrame.rowsOverPicture(pictureHeight: 782.22, spaceHeight: 860, rowsHeight: 0, shutterRowHeight: 88) - 10.22) < 0.01)
        // A 4:3 height ends above the rows.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: 586.67, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88) == 0)
    }

    @Test func theShutterRowLiesOnAPictureThatReachesIt() {
        #expect(VideoPictureFrame.shutterRowLiesOnPicture(pictureHeight: 782.22, spaceHeight: 860, shutterRowHeight: 88))
        #expect(!VideoPictureFrame.shutterRowLiesOnPicture(pictureHeight: 772, spaceHeight: 860, shutterRowHeight: 88))
    }

    @Test("The layout takes the recorded size, or in Video the size the lens is about to record")
    func layoutDimensions() {
        #expect(VideoPictureFrame.dimensions(recorded: wide, isVideoOn: true, planned: openGate) == wide)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: true, planned: wide) == wide)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: true, planned: nil) == nil)
        #expect(VideoPictureFrame.dimensions(recorded: nil, isVideoOn: false, planned: wide) == nil)
    }

    @Test func anIPhonesOpenGateIsAsWideAsTheScreenToo() {
        let size = VideoPictureFrame.size(of: iPhoneOpenGate, in: CGSize(width: 440, height: 860))
        #expect(size.width == 440)
        #expect(abs(size.height - 614.6) < 0.1)
        // It ends above the lens row and the shutter row.
        #expect(VideoPictureFrame.rowsOverPicture(pictureHeight: size.height, spaceHeight: 860, rowsHeight: 56, shutterRowHeight: 88) == 0)
        #expect(!VideoPictureFrame.shutterRowLiesOnPicture(pictureHeight: size.height, spaceHeight: 860, shutterRowHeight: 88))
    }
}
