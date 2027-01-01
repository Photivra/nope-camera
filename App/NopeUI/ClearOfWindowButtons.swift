import SwiftUI

extension View {
    /// Keeps a line of the camera's status beside iPadOS's window buttons where they would cover it, and
    /// changes nothing anywhere else.
    ///
    /// - Parameters:
    ///   - buttons: The corners the buttons take.
    ///   - cameraWidth: The width of the camera's space, in points.
    ///   - isPill: Whether the line is drawn as a pill, lower than its target's upper edge.
    func clearOfWindowButtons(_ buttons: WindowButtons, cameraWidth: CGFloat, isPill: Bool = true) -> some View {
        modifier(ClearOfWindowButtons(buttons: buttons, cameraWidth: cameraWidth, isPill: isPill))
    }
}

/// Measures a line's own place outside the space it leaves, so the space never changes what it is worked
/// out from.
private struct ClearOfWindowButtons: ViewModifier {
    let buttons: WindowButtons
    let cameraWidth: CGFloat
    let isPill: Bool
    @State private var insets = EdgeInsets()
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.keptBarInsets) private var barInsets

    func body(content: Content) -> some View {
        content
            .padding(insets)
            .onGeometryChange(for: EdgeInsets.self) { [buttons, cameraWidth, isPill, barInsets, layoutDirection] proxy in
                let line = proxy.frame(in: NamedCoordinateSpace.camera)
                let left = line.minX
                let right = cameraWidth - line.maxX
                let isRightToLeft = layoutDirection == .rightToLeft
                return buttons.insets(
                    start: barInsets.leading + (isRightToLeft ? right : left),
                    end: barInsets.trailing + (isRightToLeft ? left : right),
                    // A pill is drawn 28 points tall in its target of 44.
                    top: barInsets.top + line.minY + (isPill ? (NopeSize.minTarget - Self.pillHeight) / 2 : 0))
            } action: {
                // The line's place depends on the space it leaves, so a last-digit difference must not count
                // (MeasuredLength.swift): it would measure, leave space and measure again without end.
                if $0.leading.isRealChange(from: insets.leading) || $0.trailing.isRealChange(from: insets.trailing) { insets = $0 }
            }
    }

    /// The height a status pill is drawn at in its target, in points, at the default text size.
    private nonisolated static let pillHeight: CGFloat = 28
}
