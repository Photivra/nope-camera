import SwiftUI

extension View {
    /// Gives a sheet's page its title, centered in the top bar on every iPhone size (issue #285;
    /// `docs/design/release-1.2.md`, section 6).
    ///
    /// An inline navigation title moves toward the leading edge when the trailing "?" and Done
    /// need its room, as What's in This Photo did on a 402-point-wide iPhone. Here the title is the
    /// bar's principal item, which the bar keeps centered; the navigation title is still set, so
    /// VoiceOver, the back button of a page pushed from it and the bar's identifier keep it. When
    /// the title and the buttons don't fit on one line (the largest text sizes), the title wraps
    /// onto two lines, centered; it is never cut. Use it on the root of a sheet that has "?" and
    /// Done, in place of `navigationTitle(_:)` and `navigationBarTitleDisplayMode(.inline)`.
    ///
    /// - Parameter title: The title.
    func sheetTitle(_ title: Text) -> some View {
        modifier(SheetTitle(title: title))
    }

    /// Gives a sheet's page its title, centered in the top bar, from a string resource.
    ///
    /// - Parameter title: The title.
    func sheetTitle(_ title: LocalizedStringResource) -> some View {
        sheetTitle(Text(title))
    }
}

/// A sheet title centered in the top bar, as the bar's principal item (issue #285).
struct SheetTitle: ViewModifier {
    /// The most lines the title takes before the bar's height would cut it.
    static let lineLimit = 2

    /// The title.
    let title: Text

    /// Creates the modifier.
    ///
    /// - Parameter title: The title.
    init(title: Text) {
        self.title = title
    }

    /// Whether Night Mode is on, for the title's color.
    @Environment(\.isNightMode) private var isNightMode

    /// The page, with its title.
    ///
    /// - Parameter content: The sheet's page.
    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    title
                        .font(.headline)
                        // As the "?" (``HelpMark``): the screen's text color, and in Night Mode the
                        // night red itself, since the system may draw a bar item outside Night
                        // Mode's multiply.
                        .foregroundStyle(isNightMode ? AnyShapeStyle(NopeColor.night) : NopeColor.primaryStyle)
                        .multilineTextAlignment(.center)
                        .lineLimit(Self.lineLimit)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("sheetTitle")
                }
                .sharedBackgroundVisibility(.hidden)
            }
    }
}
