import Foundation
import Testing

@testable import NopeUI

/// Where Video's size, frame rate and time left go on an iPhone held sideways: a column beside the
/// picture, between the lens buttons and the record button (issue #425).
struct SidewaysVideoColumnTests {
    @Test func onlyAnIPhoneInVideoHeldSidewaysHasTheColumn() {
        #expect(SidewaysVideoColumn.isShown(isVideoOn: true, isSideways: true, isStacked: true))
        #expect(!SidewaysVideoColumn.isShown(isVideoOn: false, isSideways: true, isStacked: true))
        #expect(!SidewaysVideoColumn.isShown(isVideoOn: true, isSideways: false, isStacked: true))
        // A window with the control column turns as a whole.
        #expect(!SidewaysVideoColumn.isShown(isVideoOn: true, isSideways: true, isStacked: false))
    }

    @Test func aValuesWordsMayWrapInTheColumn() {
        #expect(
            SidewaysVideoColumn.values(["Open\u{A0}Gate", "30\u{A0}fps", "6\u{A0}hr, 20\u{A0}min\u{A0}left"])
                == ["Open Gate", "30 fps", "6 hr, 20 min left"])
        #expect(SidewaysVideoColumn.values(["4K"]) == ["4K"])
        #expect(SidewaysVideoColumn.values([]).isEmpty)
    }

    /// The column is the format line's row, the gap above it, and 4 points past each: 52 points on an
    /// iPhone without spare height, 54 with the 2-point gap of a 393 × 852 point iPhone, 67 with the
    /// 15-point gap of a 440 × 956 point one (`CameraLayout.rowGap(spareHeight:)`).
    @Test func theColumnIsAsWideAsItsRowAndTheGapAboveIt() {
        #expect(SidewaysVideoColumn.width(rowGap: 0) == 52)
        #expect(SidewaysVideoColumn.width(rowGap: 2) == 54)
        #expect(SidewaysVideoColumn.width(rowGap: 15) == 67)
        #expect(SidewaysVideoColumn.width(rowGap: -3) == 52)
        // It never reaches the lens buttons or the shutter, which keep 8 points from the row.
        #expect(SidewaysVideoColumn.reach < NopeSize.targetGap)
    }

    /// The gap is all on the lens row's side, so the column's middle is half of it nearer that row.
    @Test func theColumnIsCenteredInTheRoomItHas() {
        #expect(SidewaysVideoColumn.lift(rowGap: 0) == 0)
        #expect(SidewaysVideoColumn.lift(rowGap: 15) == 7.5)
        #expect(SidewaysVideoColumn.lift(rowGap: -3) == 0)
    }
}
