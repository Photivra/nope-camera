#if DEBUG
// Debug-only: the notice forms in the app's own window, so the UI tests can audit and measure them
// (issue #221; docs/design/release-1.1-final.md, 3.5 and 3.6; NoticeGalleryUITests). The forms are
// the views NopeUI draws (`NopeNoticeGallery`); this file reads the launch arguments.

import NopeCore
import NopeUI
import SwiftUI

/// Shows the notice gallery in place of the camera.
///
/// Launch with `-NopeNoticeGallery`, and optionally:
///
/// - `-NopeNoticeGallery.page settings`: the Settings page (the card and note lines) in place of
///   the camera page;
/// - `-NopeNoticeGallery.night YES`: night mode;
/// - `-NopeNoticeGallery.theme <identifier>`: a provided theme, such as `hotPink`;
/// - `-NopeNoticeGallery.scheme light` or `dark`: the light or dark appearance of the Settings
///   page with Standard (the camera page is always dark, as the camera is).
struct NoticeGallery: View {
    /// The launch argument.
    static let argument = "-NopeNoticeGallery"

    /// Whether this launch shows the gallery instead of the camera.
    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// The page asked for: the camera page unless `-NopeNoticeGallery.page settings`.
    private let page = NopeNoticeGallery.Page(
        rawValue: UserDefaults.standard.string(forKey: "NopeNoticeGallery.page") ?? "") ?? .camera

    /// Whether the gallery is in night mode.
    private let isNightMode = UserDefaults.standard.bool(forKey: "NopeNoticeGallery.night")

    /// The theme asked for, Standard by default. Named through the `NopeUI` module: the app
    /// compiles its own copy of the themes for its tokens (`App/NopeUI/Logic/NopeTheme.swift`),
    /// and the gallery's forms are NopeUI's views, which draw with NopeUI's theme state.
    private let theme = UserDefaults.standard.string(forKey: "NopeNoticeGallery.theme")
        .flatMap(NopeUI.NopeTheme.Identifier.init(rawValue:))
        .flatMap(NopeUI.NopeTheme.provided) ?? NopeUI.NopeTheme.standard

    /// The appearance asked for, or `nil` for the system's.
    private let scheme: ColorScheme? = switch UserDefaults.standard.string(forKey: "NopeNoticeGallery.scheme") {
    case "light": .light
    case "dark": .dark
    default: nil
    }

    /// The gallery, with the theme drawn before its first frame.
    var body: some View {
        NopeNoticeGallery(page: page, isNightMode: isNightMode)
            .preferredColorScheme(scheme)
            .onAppear { NopeUI.NopeThemeState.draw(theme, isNightMode: isNightMode) }
    }
}
#endif
