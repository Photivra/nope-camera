import NopeCore
import Testing

@testable import NopeUI

/// What Settings > LUTs says about video: that standard video gets the LUT, and where Log
/// video's preview is (issue #362).
struct PictureStyleVideoNoteTests {
    @Test func aDeviceThatCantRecordHasNoNote() {
        #expect(PictureStyleVideoNote(capabilities: .none) == nil)
    }

    @Test func aDeviceWhoseVideoNeverGetsALUTHasNoNote() {
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.appleLogHEVC, .proResRAW])) == nil)
    }

    @Test func logVideoIsNamedOnlyWhereTheDeviceRecordsLog() {
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.standard])) == .processedVideo)
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.proResRAW, .standard])) == .processedVideo)
        for format in [VideoFormat.appleLogProRes, .appleLogHEVC, .appleLog2ProRes, .appleLog2HEVC] {
            #expect(
                PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.standard, format])) == .processedAndLogVideo,
                "\(format)")
        }
    }

    @Test func logVideoHasARowOnlyWhereTheDeviceRecordsIt() {
        #expect(PictureStyleVideoNote.processedVideo.uses == [.copies, .rawPhotos, .processedVideo])
        #expect(PictureStyleVideoNote.processedAndLogVideo.uses == [.copies, .rawPhotos, .processedVideo, .logAndRAWVideo])
    }
}
