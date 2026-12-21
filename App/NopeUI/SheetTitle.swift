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
    /// - Parameter title: The title.
    func sheetTitle(_ title: Text) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
    }

    /// Gives a sheet's page its large title under the top bar, from a string resource.
    ///
    /// - Parameter title: The title.
    func sheetTitle(_ title: LocalizedStringResource) -> some View {
        sheetTitle(Text(title))
    }
}
