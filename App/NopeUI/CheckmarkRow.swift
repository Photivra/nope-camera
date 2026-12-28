import SwiftUI

/// The content of a row that can be chosen: what it says, then a checkmark while it is chosen.
///
/// The checkmark takes its room whether it shows or not, so the texts wrap the same way in both
/// states: choosing a row never changes its height or moves its lines. Used by the video's Format,
/// Photo Format and Viewfinder Look.
struct CheckmarkRow<Content: View>: View {
    /// Whether the row is chosen.
    let isSelected: Bool

    /// What the row says.
    let content: Content

    /// Creates the content.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the row is chosen.
    ///   - content: What the row says.
    init(isSelected: Bool, @ViewBuilder content: () -> Content) {
        self.isSelected = isSelected
        self.content = content()
    }

    /// The texts, and the checkmark at the trailing edge.
    var body: some View {
        HStack {
            content
            Spacer()
            Image(systemName: "checkmark")
                .nopeRowLabel(enabledStyle: AnyShapeStyle(.tint))
                .checkmark(isShown: isSelected)
        }
        .contentShape(.rect)
    }
}

extension View {
    /// Shows a row's checkmark, or leaves its room empty, so that the row's text never wraps
    /// differently when the row is chosen. VoiceOver never reads the mark: the row's selected trait
    /// says it.
    ///
    /// - Parameter isShown: Whether the mark shows.
    /// - Returns: The view.
    func checkmark(isShown: Bool) -> some View {
        opacity(isShown ? 1 : 0)
            .accessibilityHidden(true)
    }
}
