import NopeCore
import Testing
import UIKit

@testable import NopeUI

/// The hint that the video is too bright for the shutter: its words and its place among the hints.
/// When the camera wants it is in `TooBrightTests`.
@MainActor
struct TooBrightHintTests {
    @Test func itSaysWhatHelps() {
        #expect(TooBrightHint.text == "Too bright for this shutter. Use an ND filter or a faster shutter.")
    }

    @Test func itIsAnnouncedAtLowPriority() {
        let announcement = TooBrightHint.announcement
        #expect(String(announcement.characters) == TooBrightHint.text)
        #expect(announcement.accessibilitySpeechAnnouncementPriority == .low)
    }

    /// The flicker hint, an assistant's notice and the close-up suggestion go first, and clean view
    /// has none.
    @Test func oneHintAtATime() {
        func hasPlace(
            _ isWanted: Bool, flicker: Bool = false, notice: Bool = false, closeUp: Bool = false, clean: Bool = false
        ) -> Bool {
            TooBrightHint.hasPlace(
                isWanted: isWanted, showsFlickerHint: flicker, hasAssistantNotice: notice, suggestsCloseUp: closeUp,
                isCleanView: clean)
        }
        #expect(hasPlace(true))
        #expect(!hasPlace(false))
        #expect(!hasPlace(true, flicker: true))
        #expect(!hasPlace(true, notice: true))
        #expect(!hasPlace(true, closeUp: true))
        #expect(!hasPlace(true, clean: true))
    }

    @Test func theSymbolExists() {
        #expect(UIImage(systemName: TooBrightHint.systemImage) != nil)
    }
}
