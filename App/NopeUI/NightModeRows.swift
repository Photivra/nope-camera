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
            SheetTitleRowSection()
            Group {
                LockScreenCopyNoticeSection()
                content
            }
            .modifier(NightModeRowBackground())
            // A page opened from a row has a title of its own.
            .environment(\.sheetTitleRow, nil)
        }
        .modifier(NightModeRows())
        .modifier(LockScreenCopyNoticeList())
        // Every switch on its title's first line (issue #261).
        .toggleStyle(NopeSwitchRowStyle())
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
            SheetTitleRowSection()
            Group {
                LockScreenCopyNoticeSection()
                content
            }
            .modifier(NightModeRowBackground())
            // A page opened from a row has a title of its own.
            .environment(\.sheetTitleRow, nil)
        }
        .modifier(NightModeRows())
        .modifier(LockScreenCopyNoticeList())
        // Every switch on its title's first line (issue #261).
        .toggleStyle(NopeSwitchRowStyle())
    }
}

/// Puts a color behind every row of ``NopeForm`` and ``NopeList``, always: in night mode
/// ``NopeColor/nightRowUnderMultiply``; outside it the theme's row color (``NopeColor/row``);
/// with Standard the system's own grouped row color, ``NopeColor/systemGroupedRow``. The
/// separators are the system's, which are translucent, so they follow the row and the light or
/// dark appearance by themselves.
///
/// The background is never `nil`. Measured with a throwaway app, one `List` in a sheet, on the
/// iOS 27.2 and iOS 26.5 Simulators: a row background present from the row's first appearance is
/// live and follows every change, but a row that had none (`nil`, the system's) and is then
/// given one keeps a frozen copy of it, and every later color is dropped until the background
/// goes back to `nil`. That was White chosen over Green in the Appearance sheet opened under
/// Standard: the rows stayed Green's `#313C1F` under White's dark gray names, about 1.3:1. A
/// list opened under Green took White, until it had passed through Standard once. The frozen
/// copy couldn't be revived by a background view reading the theme itself, a Combine object, a
/// `TimelineView`, view state, or a change of six other row settings. A separator tint
/// (`listRowSeparatorTint`) is only applied when the background goes between `nil` and present,
/// so none is set. Drawing a color for Standard too needs no timing and no state, and no row is
/// rebuilt, so a sheet keeps its scrolling, VoiceOver's focus and an open color picker, and a
/// custom color dragged in the picker is followed at every step with no flash.
///
/// In a sheet the system draws grouped rows in its elevated dark gray, `#2C2C2E`, which night
/// mode's multiply by red (``NightModeStyle``) turns into `#2C0000`. The night red is only
/// 4.74:1 on that, close to WCAG 2.2's 4.5:1 for text (1.4.3), and the iOS 26.5 accessibility
/// audit reported it as "Contrast nearly passed". On `#1C0000` the night red is 5.0:1.
///
/// With Standard the rows are opaque, also in an iPad popover, which otherwise draws its rows as
/// a lighter translucent gray, on which a disabled row's name falls under 3:1 (issue #142).
struct NightModeRowBackground: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the modifier.
    init() {}

    /// The color behind a row, never `nil` (see ``NightModeRowBackground``).
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - themeRow: The theme's row color, `nil` with Standard (``NopeColor/row``).
    /// - Returns: The night row in night mode; otherwise the theme's row; otherwise
    ///   ``NopeColor/systemGroupedRow``.
    static func rowBackground(isNightMode: Bool, themeRow: Color?) -> Color {
        if isNightMode { return NopeColor.nightRowUnderMultiply }
        return themeRow ?? NopeColor.systemGroupedRow
    }

    /// The rows, with their background always set.
    ///
    /// - Parameter content: The sections and rows.
    func body(content: Content) -> some View {
        content.listRowBackground(Self.rowBackground(isNightMode: isNightMode, themeRow: NopeColor.row))
    }
}

extension EnvironmentValues {
    /// Whether a screen asks for opaque system rows in the dark appearance with Standard. `false`
    /// by default; Settings over the camera turns it on (issue #142). ``NightModeRowBackground``
    /// now draws every row opaque, ``NopeColor/systemGroupedRow`` with Standard, so it no longer
    /// reads this; it stays as the mark of the screen that needs opaque rows.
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
