import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// A line of facts as the app writes it, from one with ordinary spaces: the space before a dot, and
/// the one in a frame rate, don't break.
///
/// - Parameter text: The line with ordinary spaces.
/// - Returns: The line as the app writes it.
func factLine(_ text: String) -> String {
    text.replacing(" · ", with: "\u{00A0}· ").replacing(" fps", with: "\u{00A0}fps")
}

/// Facts separated by dots (`FactLine`).
@MainActor
struct FactLineTests {
    @Test func theDotStaysWithTheFactBeforeIt() {
        #expect(FactLine.joined(["1×", "2:41 PM"]) == "1×\u{00A0}· 2:41 PM")
        #expect(FactLine.joined(["4K"]) == "4K")
        #expect(FactLine.keepingDots("Apple Log · ProRes 422") == "Apple Log\u{00A0}· ProRes 422")
    }

    /// Wrapped at any width, no line of a format's text starts with the dot, and the frame rate
    /// stays whole.
    @Test(arguments: VideoControlsTests.offeredFormats)
    func noLineStartsWithADot(format: VideoFormat) throws {
        let line = VideoText.formatLine(try #require(VideoControlsTests.plan(format)))
        for text in [VideoText.name(of: format), line] {
            // From the width of the widest part that can't break: a narrower line would cut a word.
            let widest = text.components(separatedBy: " ").map { ($0 as NSString).size(withAttributes: [.font: Self.font]).width }.max() ?? 0
            for width in stride(from: widest.rounded(.up) + 1, through: 900, by: 10) {
                for part in Self.lines(text, width: width) {
                    #expect(!part.hasPrefix("·"), "\(width): \(part)")
                    #expect(!part.hasPrefix("fps"), "\(width): \(part)")
                }
            }
        }
    }

    /// The body font of the largest text size.
    static let font = UIFont.preferredFont(
        forTextStyle: .body, compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge))

    /// A text's lines at a width, in ``font``.
    static func lines(_ text: String, width: Double) -> [String] {
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: 10_000))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        var lines: [String] = []
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) { _, _, _, glyphs, _ in
            let range = manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            lines.append((text as NSString).substring(with: range))
        }
        return lines
    }
}
