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
    /// fit; where the title is wider than the sheet, it is the first row of the page's ``NopeForm`` or
    /// ``NopeList`` instead, in the same place and on as many lines as it needs. Use it on the root
    /// of a sheet that has "?" and Done, in place of `navigationTitle(_:)` and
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
///
/// A large title that doesn't fit on the system's one line (``SheetTitleFit``) is drawn by the page's
/// ``NopeForm`` or ``NopeList`` as its first row (``SheetTitleRowSection``), where it wraps. The
/// navigation title stays set, and the bar shows it, small, once that row is scrolled away. The bar's
/// own large title area (`ToolbarItemPlacement.largeTitle`) isn't used: it draws a title on two
/// lines, but leaves it out of the accessibility tree, so VoiceOver never read it (measured with a
/// throwaway app on the iOS 27.2 Simulator).
struct SheetTitle: ViewModifier {
    /// The title.
    let title: Text

    /// Whether the page is pushed inside a stack, set by the page that pushes it.
    @Environment(\.isPushedPage) private var isPushedPage

    /// The title's width on one line, in points; 0 until it is measured.
    @State private var titleWidth: CGFloat = 0

    /// The sheet's width, in points; 0 until it is measured.
    @State private var sheetWidth: CGFloat = 0

    /// Whether the title is the page's first row. Once it is, it stays the row until the sheet
    /// closes: when the text gets smaller, a title moved back to the bar would be the bar's small
    /// one until the page is scrolled, and the rows would jump.
    @State private var isRow = false

    /// Whether the row with the title is on screen; the bar then shows no title of its own.
    @State private var isRowVisible = true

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
            .environment(\.sheetTitleRow, isRow ? SheetTitleRow(title: title, isVisible: $isRowVisible) : nil)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(isPushedPage || isRow ? .inline : .large)
            // While the row shows the title, the bar doesn't, so it isn't shown and read twice.
            .toolbar(removing: isRow && isRowVisible ? .title : nil)
            .background { measuredTitle }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { sheetWidth = $0 }
            .onChange(of: !isPushedPage && SheetTitleFit.needsMoreLines(titleWidth: titleWidth, sheetWidth: sheetWidth)) {
                if $1 { isRow = true }
            }
    }

    /// The title on one line, never seen or read, only measured.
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

/// A sheet's title for the page's ``NopeForm`` or ``NopeList`` to draw as its first row.
struct SheetTitleRow {
    /// The title.
    let title: Text

    /// Whether the row is on screen, set by the row.
    let isVisible: Binding<Bool>
}

/// The first section of ``NopeForm`` and ``NopeList``: a sheet's title that is too long for one line
/// (``SheetTitle``), looking like the system's large title; nothing on every other page.
struct SheetTitleRowSection: View {
    /// The title to draw, or `nil` when the navigation bar shows it.
    @Environment(\.sheetTitleRow) private var row

    /// Creates the section.
    init() {}

    /// The title, on as many lines as it needs, straight on the page's background.
    var body: some View {
        if let row {
            Section {
                row.title
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .onScrollVisibilityChange(threshold: 0.05) { row.isVisible.wrappedValue = $0 }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
            }
            .listSectionMargins(.vertical, 0)
        }
    }
}

extension EnvironmentValues {
    /// The sheet title the page draws as its first row (``SheetTitleRowSection``); `nil` when the
    /// navigation bar shows the title, and on every page without `sheetTitle(_:)`.
    @Entry var sheetTitleRow: SheetTitleRow?

    /// Whether a page is pushed inside a navigation stack rather than being a sheet's root, so
    /// `sheetTitle(_:)` keeps it inline. Set by the page that pushes it; `false` elsewhere.
    @Entry var isPushedPage = false
}
