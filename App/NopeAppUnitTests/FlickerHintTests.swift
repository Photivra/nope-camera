import NopeCore
import Testing
import UIKit

@testable import NopeUI

/// The hint that lights may flicker in the video (docs/design/release-1.3-additions.md, section 8):
/// its words and its place among the hints. When the camera wants it is in `LightFlickerTests`.
@MainActor
struct FlickerHintTests {
    @Test func itNamesTheSpeedsThatFit() {
        #expect(
            FlickerHint.text(naming: [1.0 / 50, 1.0 / 60])
                == "Lights may flicker in the video. Try a shutter of 1/50 s or 1/60 s.")
        #expect(FlickerHint.text(naming: [1.0 / 120]) == "Lights may flicker in the video. Try a shutter of 1/120 s.")
        #expect(FlickerHint.text(naming: []) == "Lights may flicker in the video at this shutter speed.")
    }

    @Test func itIsAnnouncedAtLowPriority() {
        let announcement = FlickerHint.announcement(naming: [])
        #expect(String(announcement.characters) == FlickerHint.text(naming: []))
        #expect(announcement.accessibilitySpeechAnnouncementPriority == .low)
    }

    /// An assistant's notice and the close-up suggestion go first, and clean view has none.
    @Test func oneHintAtATime() {
        func hasPlace(_ isWanted: Bool, notice: Bool = false, closeUp: Bool = false, clean: Bool = false) -> Bool {
            FlickerHint.hasPlace(isWanted: isWanted, hasAssistantNotice: notice, suggestsCloseUp: closeUp, isCleanView: clean)
        }
        #expect(hasPlace(true))
        #expect(!hasPlace(false))
        #expect(!hasPlace(true, notice: true))
        #expect(!hasPlace(true, closeUp: true))
        #expect(!hasPlace(true, clean: true))
    }

    @Test func theSymbolExists() {
        #expect(UIImage(systemName: FlickerHint.systemImage) != nil)
    }
}
