import SwiftUI

/// A system `Form` whose rows and page keep their night mode contrast and follow the theme: in
/// night mode the rows are ``NopeColor/nightRowUnderMultiply`` (shown as `#1C0000`) on a black
/// page (``NightModeRows``); outside it, the system's rows and page with Standard, and the
/// theme's row color on its background with another theme (``NopeColor/row``,
/// ``NopeColor/page``).
///
/// Use it in place of `Form` for every settings page and sheet, so all of them look the same in
/// night mode.
struct NopeForm<Content: View>: View {
    /// The form's sections and rows.
    private let content: Content

    /// Creates the form.
    ///
    /// - Parameter content: The form's sections and rows.
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// The system form, with the night mode rows.
    var body: some View {
        Form {
            Group { content }
                .modifier(NightModeRowBackground())
        }
        .modifier(NightModeRows())
    }
}

/// A system `List` whose rows and page keep their night mode contrast and follow the theme, as
/// ``NopeForm`` does.
struct NopeList<Content: View>: View {
    /// The list's sections and rows.
    private let content: Content

    /// Creates the list.
    ///
    /// - Parameter content: The list's sections and rows.
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// The system list, with the night mode rows.
    var body: some View {
        List {
            Group { content }
                .modifier(NightModeRowBackground())
        }
        .modifier(NightModeRows())
    }
}

/// Puts ``NopeColor/nightRowUnderMultiply`` behind each row in night mode; outside it, the
/// theme's row color (``NopeColor/row``) and separator (``NopeColor/separator``), which with
/// Standard are `nil` and leave the system's row background and separator. Applied to the sections and rows of ``NopeForm`` and ``NopeList``.
///
/// In a sheet the system draws grouped rows in its elevated dark gray, `#2C2C2E`, which night
/// mode's multiply by red (``NightModeStyle``) turns into `#2C0000`. The night red is only
/// 4.74:1 on that, close to WCAG 2.2's 4.5:1 for text (1.4.3), and the iOS 26.5 accessibility
/// audit reported it as "Contrast nearly passed". On `#1C0000` the night red is 5.0:1.
///
/// With Standard in the dark appearance, where ``SwiftUICore/EnvironmentValues/drawsOpaqueSystemRows``
/// is on (Settings over the camera, a popover on iPad), the rows are the system's own grouped
/// row color drawn opaque (``NopeColor/systemGroupedRow``), as in the iPhone's sheet: the iPad popover
/// otherwise draws its rows as a lighter translucent gray, on which a disabled row's name falls
/// under 3:1 (issue #142).
///
/// When only the drawn theme changes while the rows are on screen, such as a theme chosen in the
/// open Appearance sheet, the rows are drawn for one update with the system's colors, then with
/// the new theme's. Measured on the iOS 27.2 Simulator without that pass: a change of the drawn
/// theme alone left the rows and separator in the previous theme's colors (White chosen over
/// Green: Green's olive rows under White's dark gray names, about 1.3:1), although this
/// modifier's body ran again with the new colors; a change that came with Night Mode turned on or
/// off was applied (the rows went from Green's `#313C1F` to `#1C0000` and back). Also tried and
/// measured: passing the theme's row colors to the rows through the environment, set on the form
/// or list from the drawn theme; the body ran with White's `#E6E6E6`, but the rows stayed Green.
/// The pass is not run with a change of Night Mode, the appearance or the opaque rows, which the
/// list already applies. The rows aren't rebuilt, so a sheet keeps its scrolling and VoiceOver's
/// focus.
struct NightModeRowBackground: ViewModifier {
    /// A row's background and separator colors; `nil` leaves the system's.
    struct RowColors: Equatable {
        /// The color behind the row.
        var background: Color?

        /// The separator's tint.
        var separator: Color?
    }

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether the system's rows are drawn opaque in the dark appearance.
    @Environment(\.drawsOpaqueSystemRows) private var drawsOpaqueSystemRows

    /// The light or dark appearance.
    @Environment(\.colorScheme) private var colorScheme

    /// Whether the rows are drawn for one update with the system's colors, after a change of the
    /// drawn theme alone, so the list takes the new ones.
    @State private var redrawing = false

    /// Creates the modifier.
    init() {}

    /// The color behind a row, or `nil` for the system's own row background.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - themeRow: The theme's row color, `nil` with Standard (``NopeColor/row``).
    ///   - drawsOpaqueSystemRows: Whether the system's rows are drawn opaque in the dark appearance.
    ///   - isDark: Whether the dark appearance is drawn.
    /// - Returns: The night row in night mode; otherwise the theme's row; otherwise
    ///   ``NopeColor/systemGroupedRow`` where asked for in the dark appearance; otherwise `nil`.
    static func rowBackground(isNightMode: Bool, themeRow: Color?, drawsOpaqueSystemRows: Bool, isDark: Bool) -> Color? {
        if isNightMode { return NopeColor.nightRowUnderMultiply }
        if let themeRow { return themeRow }
        return drawsOpaqueSystemRows && isDark ? NopeColor.systemGroupedRow : nil
    }

    /// The colors of a row.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - themeRow: The theme's row color, `nil` with Standard (``NopeColor/row``).
    ///   - themeSeparator: The theme's separator, `nil` with Standard (``NopeColor/separator``).
    ///   - drawsOpaqueSystemRows: Whether the system's rows are drawn opaque in the dark appearance.
    ///   - isDark: Whether the dark appearance is drawn.
    /// - Returns: The background of ``rowBackground(isNightMode:themeRow:drawsOpaqueSystemRows:isDark:)``
    ///   and the theme's separator outside night mode.
    static func rowColors(
        isNightMode: Bool, themeRow: Color?, themeSeparator: Color?, drawsOpaqueSystemRows: Bool, isDark: Bool
    ) -> RowColors {
        RowColors(
            background: rowBackground(
                isNightMode: isNightMode, themeRow: themeRow, drawsOpaqueSystemRows: drawsOpaqueSystemRows, isDark: isDark),
            separator: isNightMode ? nil : themeSeparator)
    }

    /// What a row is drawn from: its colors and the settings, other than the theme, they follow.
    struct RowDrawing: Equatable {
        /// The row's colors.
        var colors: RowColors

        /// Whether night mode is on.
        var isNightMode: Bool

        /// Whether the system's rows are drawn opaque in the dark appearance.
        var drawsOpaqueSystemRows: Bool

        /// The light or dark appearance.
        var colorScheme: ColorScheme
    }

    /// Whether the rows are drawn for one update with the system's colors: when their colors
    /// changed with nothing else, that is a change of the drawn theme alone, which the list
    /// doesn't apply by itself.
    ///
    /// - Parameters:
    ///   - old: What the rows were drawn from.
    ///   - new: What they are drawn from now.
    /// - Returns: `true` when only the colors changed.
    static func needsRedraw(from old: RowDrawing, to new: RowDrawing) -> Bool {
        old.colors != new.colors && old.isNightMode == new.isNightMode
            && old.drawsOpaqueSystemRows == new.drawsOpaqueSystemRows && old.colorScheme == new.colorScheme
    }

    /// The rows, with the night row background in night mode and the theme's otherwise.
    ///
    /// - Parameter content: The sections and rows.
    func body(content: Content) -> some View {
        let colors = Self.rowColors(
            isNightMode: isNightMode, themeRow: NopeColor.row, themeSeparator: NopeColor.separator,
            drawsOpaqueSystemRows: drawsOpaqueSystemRows, isDark: colorScheme == .dark)
        let shown = redrawing ? RowColors() : colors
        let drawing = RowDrawing(
            colors: colors, isNightMode: isNightMode, drawsOpaqueSystemRows: drawsOpaqueSystemRows, colorScheme: colorScheme)
        content
            .listRowBackground(shown.background)
            .listRowSeparatorTint(shown.separator)
            .onChange(of: drawing) { old, new in
                guard Self.needsRedraw(from: old, to: new) else { return }
                // One update with the system's colors, then the new ones on the next turn of
                // the main actor, in a separate update the list applies.
                redrawing = true
                Task { @MainActor in redrawing = false }
            }
    }
}

extension EnvironmentValues {
    /// Whether ``NopeForm`` and ``NopeList`` draw the system's rows opaque in the dark appearance
    /// with Standard (``NightModeRowBackground``). `false` by default; Settings over the camera
    /// turns it on, so its iPad popover has the rows of the iPhone's sheet (issue #142).
    @Entry var drawsOpaqueSystemRows = false
}

/// In night mode, draws a form's or list's page in black (``NopeColor/nightBackground``) behind
/// its rows, as the dark appearance outside a sheet does (`#000000` page, `#1C1C1E` rows), so the
/// darker rows of ``NightModeRowBackground`` still stand apart from the page. Outside night mode
/// the page is the theme's (``NopeColor/page``): with Standard the system's page, unchanged.
struct NightModeRows: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the modifier. It holds no state.
    init() {}

    /// The form or list, on a black page in night mode and on the theme's page otherwise.
    ///
    /// - Parameter content: The form or list.
    func body(content: Content) -> some View {
        let page = isNightMode ? NopeColor.nightBackground : NopeColor.page
        content
            .scrollContentBackground(page == nil ? .automatic : .hidden)
            .background(page ?? Color.clear)
    }
}
