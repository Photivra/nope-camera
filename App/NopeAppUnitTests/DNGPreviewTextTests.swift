import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The words of the preview's row in What's in This Photo (issue #131; design, section 19):
/// "JPEG, 1024 px" on screen, the number without grouping, and "pixels" in full for VoiceOver.
@MainActor
struct DNGPreviewTextTests {
    @Test func theRowReadsAsTheDesignWritesIt() {
        let preview = PhotoDetails.Preview(longestSide: 1024, byteCount: 245_000)
        #expect(FilesSection.valueString(of: preview) == "JPEG, 1024 px")
        #expect(FilesSection.spokenRowString(of: preview) == "Preview for file browsers, JPEG, 1024 pixels")
        #expect(FilesSection.valueString(of: PhotoDetails.Preview(longestSide: 768, byteCount: 1)) == "JPEG, 768 px")
    }
}
