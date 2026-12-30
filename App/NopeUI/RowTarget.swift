import SwiftUI

/// A list row whose button is a target of at least 44 points, without making the row taller.
///
/// A button with a style of its own takes taps on its label only, not on the whole row as the form's
/// own style does, so a row of one line had a target about 20 points high. The label takes
/// ``SwiftUICore/View/rowTargetLabel(_:)`` with the binding this view hands out:
///
/// ```swift
/// RowTarget { height in
///     Button(action: choose) {
///         Text(name).rowTargetLabel(height)
///     }
///     .buttonStyle(NopeRowButtonStyle())
/// }
/// ```
struct RowTarget<Row: View>: View {
    /// The height of the label as drawn, in points: 44 until it is measured, so the first layout
    /// reaches into nothing.
    @State private var contentHeight: CGFloat = NopeSize.minTarget

    /// The row, from the binding that its label reports its height to.
    let row: (Binding<CGFloat>) -> Row

    /// Creates the row.
    ///
    /// - Parameter row: The row's button, from the binding that its label reports its height to.
    init(@ViewBuilder row: @escaping (Binding<CGFloat>) -> Row) {
        self.row = row
    }

    /// The button, whose target reaches into the row's padding (``RowTargetReach``).
    var body: some View {
        row($contentHeight)
            .padding(.vertical, -RowTargetReach.reach(contentHeight: contentHeight))
    }
}

extension View {
    /// Makes a button's label a target as wide as the row and at least 44 points high, inside a
    /// ``RowTarget``.
    ///
    /// - Parameter height: Where the label's height as drawn is kept, in points.
    /// - Returns: The label.
    func rowTargetLabel(_ height: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self, of: \.size.height) { height.wrappedValue = $0 }
            .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget, alignment: .leading)
            .contentShape(.rect)
    }
}
