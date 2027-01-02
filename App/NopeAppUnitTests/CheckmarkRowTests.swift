import SwiftUI
import Testing

@testable import NopeUI

/// A chosen row is as tall as one that isn't: its checkmark's room is always kept, so the text
/// never wraps differently when a row is chosen.
@MainActor
struct CheckmarkRowTests {
    /// The row's drawing at a width.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the row is chosen.
    ///   - width: The row's width, in points.
    ///   - size: The text size.
    /// - Returns: The drawing.
    private func drawing(isSelected: Bool, width: CGFloat, size: DynamicTypeSize) throws -> UIImage {
        let row = CheckmarkRow(isSelected: isSelected) {
            VStack(alignment: .leading) {
                Text(verbatim: "HEVC · Processed")
                Text(VideoSettingsText.explanation(of: .standard)).font(.footnote)
            }
        }
        return try #require(ImageRenderer(content: row.frame(width: width).dynamicTypeSize(size)).uiImage)
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func choosingARowKeepsItsHeight(size: DynamicTypeSize) throws {
        // Every width a phone or a sheet gives a row, so one where the text just fits is among them.
        for width in stride(from: CGFloat(240), through: 480, by: 4) {
            let chosen = try drawing(isSelected: true, width: width, size: size)
            let other = try drawing(isSelected: false, width: width, size: size)
            #expect(chosen.size == other.size, "\(width) points")
        }
    }

    @Test func theCheckmarkShowsOnlyOnAChosenRow() throws {
        let chosen = try drawing(isSelected: true, width: 360, size: .large)
        let other = try drawing(isSelected: false, width: 360, size: .large)
        #expect(try DrawnPixels(of: chosen.cgImage) != DrawnPixels(of: other.cgImage))
    }
}
