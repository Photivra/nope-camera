import NopeCore
import Testing

@testable import NopeUI

/// What Settings > LUTs says about video: that no recording takes a LUT, and where Log video's
/// preview is (issue #362).
struct PictureStyleVideoNoteTests {
    @Test func aDeviceThatCantRecordHasNoNote() {
        #expect(PictureStyleVideoNote(capabilities: .none) == nil)
    }

    @Test func viewfinderLookIsNamedOnlyWhereTheDeviceRecordsLog() {
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.standard])) == .photosOnly)
        #expect(PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.proResRAW, .standard])) == .photosOnly)
        for format in [VideoFormat.appleLogProRes, .appleLogHEVC, .appleLog2ProRes, .appleLog2HEVC] {
            #expect(
                PictureStyleVideoNote(capabilities: HonestyVideoRowTests.capabilities([.standard, format])) == .viewfinderLook,
                "\(format)")
        }
    }
}
