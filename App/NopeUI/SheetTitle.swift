import SwiftUI

extension View {
    /// Gives a sheet's page its title, as the system's large title under the top bar (issue #285;
    /// `docs/design/release-1.2.md`, section 6).
    ///
    /// An inline navigation title moves toward the leading edge when the trailing "?" and Done
    /// need its room, as What's in This Photo did on a 402-point-wide iPhone, so its place
    /// changed with the iPhone's width. A title centered in the bar as its principal item stays
    /// put but can't grow past the bar's text size, which the accessibility audit reports at the
    /// largest text sizes. The large title sits at the leading edge under "?" and Done on every
    /// iPhone and grows with Dynamic Type. The system keeps it on one line and cuts what doesn't
    /// fit, so a title wider than the sheet is the small inline one instead. Use it on the root of a
    /// sheet that has "?" and Done, in place of `navigationTitle(_:)` and
    /// `navigationBarTitleDisplayMode(.inline)`.
    ///
    /// A page that is pushed inside a stack rather than shown as a sheet's root (Formats and
    /// Presets in Settings, Light Meter in Manual Tools) keeps the inline title, as every pushed
    /// page does: its parent sets ``EnvironmentValues/isPushedPage``.
    ///
    /// - Parameter title: The title.
    func sheetTitle(_ title: Text) -> some View {
        modifier(SheetTitle(title: title))
    }

    /// Gives a sheet's page its large title under the top bar, from a string resource.
    ///
    /// - Parameter title: The title.
    func sheetTitle(_ title: LocalizedStringResource) -> some View {
        sheetTitle(Text(title))
    }
}

/// A sheet's title: the large title on the sheet's root, the inline title on a pushed page and
/// where the large title is wider than its line, which the system would cut (issue #285).
struct SheetTitle: ViewModifier {
    /// The title.
    let title: Text

    /// Whether the page is pushed inside a stack, set by the page that pushes it.
    @Environment(\.isPushedPage) private var isPushedPage

    /// The large title's width on one line, in points; 0 until it is measured.
    @State private var titleWidth: CGFloat = 0

    /// The sheet's width, in points; 0 until it is measured.
    @State private var sheetWidth: CGFloat = 0

    /// Whether the large title fits between the bar's margins: 16 points on iPhone and 20 on iPad,
    /// measured on the iOS 26.5 and 27.2 Simulators. The larger one is used, so a title that fits by
    /// this rule is never cut.
    private var fits: Bool { sheetWidth == 0 || titleWidth <= sheetWidth - 2 * 20 }

    /// Creates the modifier.
    ///
    /// - Parameter title: The title.
    init(title: Text) {
        self.title = title
    }

    /// The page, with its title.
    ///
    /// - Parameter content: The page.
    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(isPushedPage || !fits ? .inline : .large)
            .background { measuredTitle }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { sheetWidth = $0 }
    }

    /// The large title on one line, never seen or read, only measured.
    private var measuredTitle: some View {
        title
            .font(.largeTitle.bold())
            .lineLimit(1)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidth = $0 }
            .hidden()
            .accessibilityHidden(true)
    }
}

extension EnvironmentValues {
    /// Whether a page is pushed inside a navigation stack rather than being a sheet's root, so
    /// `sheetTitle(_:)` keeps it inline. Set by the page that pushes it; `false` elsewhere.
    @Entry var isPushedPage = false
}
