import NopeCore
import SwiftUI

/// The compare view's Details page, pushed from Details in the Compare bar: the metadata of both
/// files (``ComparisonDetailsList``) with back, the "?" of Compare's Help topic and Done in its
/// bar, as every page pushed inside a sheet (docs/design/release-1.1-final.md, 19; decision 128).
/// Done closes the whole comparison, as on the pictures.
///
/// In Night Mode the back button is the app's own, without the system's glass, as the "?"
/// (``HelpToolbarItem``) is: the system draws its glass gray, outside the views Night Mode's red
/// reaches; measured by `testCompareBarButtonsAreReadable`. Without the system's back button
/// the page goes back with a swipe from the leading edge of its own.
struct ComparisonDetailsPage: View {
    /// Both photos and their metadata.
    let result: PhotoComparison

    /// Closes the compare view, discarding the comparison.
    let close: () -> Void

    /// Whether Night Mode is on, for the back button and the "?".
    @Environment(\.isNightMode) private var isNightMode

    /// Goes back to the pictures.
    @Environment(\.dismiss) private var dismiss

    /// The writing direction, for which edge a swipe back starts from.
    @Environment(\.layoutDirection) private var layoutDirection

    /// The page's width, in points, for a swipe from the trailing side of the screen in
    /// right-to-left.
    @State private var width: CGFloat = 0

    /// How close to the leading edge a swipe back starts, in points. The width of the system's
    /// edge swipe area is not documented; 24 points is a choice, not a measurement of the
    /// system's (`testCompareBarButtonsAreReadable` swipes from 2 points in).
    private static let swipeBackEdge: CGFloat = 24

    /// How far a swipe back travels toward the trailing side before it goes back, in points.
    private static let swipeBackDistance: CGFloat = 80

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - result: Both photos and their metadata.
    ///   - close: Closes the compare view.
    init(result: PhotoComparison, close: @escaping () -> Void) {
        self.result = result
        self.close = close
    }

    /// The list, with its bar.
    var body: some View {
        ComparisonDetailsList(result: result)
            .navigationTitle(ComparisonText.details)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(isNightMode)
            .toolbar {
                if isNightMode {
                    ToolbarItem(placement: .topBarLeading) {
                        ComparisonNightBackButton(action: { dismiss() })
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
                HelpToolbarItem(screen: HelpScreen.comparison.rawValue, isNightMode: isNightMode)
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton(action: close)
                }
            }
            // VoiceOver's two-finger scrub goes back, as it does with the system's back button.
            .accessibilityAction(.escape) { dismiss() }
            // Hiding the system's back button also turns off its swipe from the edge (measured
            // on the iPhone 18 Pro Simulator, iOS 27.2), so in Night Mode a swipe from the
            // leading edge goes back here (`testCompareBarButtonsAreReadable`).
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .simultaneousGesture(
                DragGesture(minimumDistance: 20).onEnded(swipeEnded),
                including: isNightMode ? .all : .subviews)
    }

    /// Goes back when a drag started at the leading edge and moved mostly toward the trailing
    /// side, far enough.
    ///
    /// - Parameter value: The finished drag, in the page's coordinates.
    private func swipeEnded(_ value: DragGesture.Value) {
        let isRightToLeft = layoutDirection == .rightToLeft
        let fromLeading = isRightToLeft ? width - value.startLocation.x : value.startLocation.x
        let towardTrailing = isRightToLeft ? -value.translation.width : value.translation.width
        guard fromLeading <= Self.swipeBackEdge, towardTrailing >= Self.swipeBackDistance,
            abs(value.translation.height) < towardTrailing
        else { return }
        dismiss()
    }
}

/// The back button of the Details page in Night Mode: the system's back chevron in the night
/// ink, which Night Mode's filter turns red, with no glass behind it and a target of at least 44
/// by 44 points. It is named as the system's back button is, by the page it returns to:
/// "Compare", with the same identifier.
struct ComparisonNightBackButton: View {
    /// Goes back.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameter action: Goes back.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Label {
                ComparisonText.title
            } icon: {
                Image(systemName: "chevron.backward")
                    .fontWeight(.semibold)
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(NopeColor.nightInk)
            .nopeHitTarget()
        }
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("BackButton")
    }
}
