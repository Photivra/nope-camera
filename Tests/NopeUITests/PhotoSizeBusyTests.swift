import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// How Settings › Photo Size shows that a size can't be changed during a series (item 51 of the
/// 1.1.0 release bugs).
struct PhotoSizeBusyTests {
    @Test func onlyASeriesDisablesTheSizesWithTheReason() {
        let series = PhotoSizeBusyState(blocker: .runningSeries)
        #expect(series.isDisabled)
        #expect(series.reason != nil)
        // A single photo doesn't make the rows blink: a size chosen then waits for its save.
        let photo = PhotoSizeBusyState(blocker: .takingPhoto)
        #expect(!photo.isDisabled)
        #expect(photo.reason == nil)
        let free = PhotoSizeBusyState(blocker: nil)
        #expect(!free.isDisabled)
        #expect(free.reason == nil)
    }
}
