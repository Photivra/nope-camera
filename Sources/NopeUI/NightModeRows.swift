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
            Group {
                LockScreenCopyNoticeSection()
                content
            }
            .modifier(NightModeRowBackground())
        }
        .modifier(NightModeRows())
        .modifier(LockScreenCopyNoticeList())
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
            Group {
                LockScreenCopyNoticeSection()
                content
            }
            .modifier(NightModeRowBackground())
        }
        .modifier(NightModeRows())
        .modifier(LockScreenCopyNoticeList())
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
struct NightModeRowBackground: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether the system's rows are drawn opaque in the dark appearance.
    @Environment(\.drawsOpaqueSystemRows) private var drawsOpaqueSystemRows

    /// The light or dark appearance.
    @Environment(\.colorScheme) private var colorScheme

    /// Creates the modifier. It holds no state.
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

    /// The rows, with the night row background in night mode and the theme's otherwise.
    ///
    /// - Parameter content: The sections and rows.
    func body(content: Content) -> some View {
        content
            .listRowBackground(
                Self.rowBackground(
                    isNightMode: isNightMode, themeRow: NopeColor.row, drawsOpaqueSystemRows: drawsOpaqueSystemRows,
                    isDark: colorScheme == .dark)
            )
            .listRowSeparatorTint(isNightMode ? nil : NopeColor.separator)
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
