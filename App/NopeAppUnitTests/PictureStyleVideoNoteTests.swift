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
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.appleLogProRes422, .proResRAW, .proResRAWHQ])) == nil)
    }

    @Test func logVideoIsNamedOnlyWhereTheDeviceRecordsLog() {
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.standard])) == .processedVideo)
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.proResRAW, .standard])) == .processedVideo)
        // ProRes without Log gets the LUT as HEVC does (the maintainer's decision of 2026-12-28).
        for format in VideoFormat.formats(with: .standard) {
            #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([format])) == .processedVideo, "\(format)")
        }
        for format in VideoFormat.formats(with: .appleLog) + VideoFormat.formats(with: .appleLog2) {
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
