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

    /// The same for a message that is often not there, set inside it on what it shows. Set from outside, the
    /// empty message took a place in the stack, and the spacing around it.
    func messageClearOfWindowButtons() -> some View {
        modifier(MessageClearOfWindowButtons())
    }
}

/// The corners iPadOS's window buttons take and the camera's width, for the messages in the camera's status.
struct WindowButtonsPlace: Equatable {
    /// The corners the buttons take.
    let buttons: WindowButtons
    /// The width of the camera's space, in points.
    let cameraWidth: CGFloat

    /// Creates the place; empty by default, which moves nothing.
    ///
    /// - Parameters:
    ///   - buttons: The corners the buttons take.
    ///   - cameraWidth: The width of the camera's space, in points.
    init(buttons: WindowButtons = WindowButtons(), cameraWidth: CGFloat = 0) {
        self.buttons = buttons
        self.cameraWidth = cameraWidth
    }
}

extension EnvironmentValues {
    /// Where a message keeps clear of iPadOS's window buttons; empty where none can be under them.
    @Entry var windowButtonsPlace = WindowButtonsPlace()
}

private struct MessageClearOfWindowButtons: ViewModifier {
    @Environment(\.windowButtonsPlace) private var place

    func body(content: Content) -> some View {
        content.clearOfWindowButtons(place.buttons, cameraWidth: place.cameraWidth, isPill: false)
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
    @Environment(\.cameraListOrigin) private var listOrigin

    func body(content: Content) -> some View {
        content
            .padding(insets)
            .onGeometryChange(for: EdgeInsets.self) { [buttons, cameraWidth, isPill, barInsets, listOrigin, layoutDirection] proxy in
                // In the camera's list the place at rest counts, not the one it has scrolled to.
                let line = listOrigin.map { proxy.frame(in: NamedCoordinateSpace.cameraList).offsetBy(dx: $0.x, dy: $0.y) }
                    ?? proxy.frame(in: NamedCoordinateSpace.camera)
                let left = line.minX
                let right = cameraWidth - line.maxX
                let isRightToLeft = layoutDirection == .rightToLeft
                return buttons.insets(
                    start: barInsets.leading + (isRightToLeft ? right : left),
                    end: barInsets.trailing + (isRightToLeft ? left : right),
                    // A pill is drawn 28 points tall in its target of 44; in the list it is as tall as its text.
                    top: barInsets.top + line.minY + (isPill && listOrigin == nil ? (NopeSize.minTarget - Self.pillHeight) / 2 : 0))
            } action: {
                // The line's place depends on the space it leaves, so a last-digit difference must not count
                // (MeasuredLength.swift): it would measure, leave space and measure again without end.
                if $0.leading.isRealChange(from: insets.leading) || $0.trailing.isRealChange(from: insets.trailing) { insets = $0 }
            }
    }

    /// The height a status pill is drawn at in its target, in points, at the default text size.
    private nonisolated static let pillHeight: CGFloat = 28
}
