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
    /// iPhone and grows with Dynamic Type, wrapping rather than being cut. Use it on the root of a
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

/// A sheet's title: the large title on the sheet's root, the inline title on a pushed page
/// (issue #285).
struct SheetTitle: ViewModifier {
    /// The title.
    let title: Text

    /// Whether the page is pushed inside a stack, set by the page that pushes it.
    @Environment(\.isPushedPage) private var isPushedPage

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
            .navigationBarTitleDisplayMode(isPushedPage ? .inline : .large)
    }
}

extension EnvironmentValues {
    /// Whether a page is pushed inside a navigation stack rather than being a sheet's root, so
    /// `sheetTitle(_:)` keeps it inline. Set by the page that pushes it; `false` elsewhere.
    @Entry var isPushedPage = false
}
