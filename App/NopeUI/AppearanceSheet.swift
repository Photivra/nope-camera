import NopeCore
import SwiftUI

/// The Appearance sheet (issue #138; docs/design/release-1.1.md, 13.5 and 13.10; figure
/// `release-1.1/appearance-sheet.svg`; the layout in rows is 1.2.0's): one row for each color
/// with a swatch for the theme and one for its dark version (``ThemeRow``; issue #257), then
/// Custom with its two color rows and the footer, opened from the Appearance tile, the last tile of Q (``QuickControls/appearance(_:)``).
///
/// A tap on a theme applies and stores it at once; the sheet stays open, keeps its scrolling and
/// VoiceOver's focus, and the camera behind it is drawn again in the new colors without being
/// rebuilt (`NopeThemeState`). There is no Cancel: Done, a swipe down and Escape only close.
/// Choosing a custom color selects Custom and applies it while the picker is open. While night
/// mode is on the color rows are unavailable, because a color can't be judged in red light and
/// the system's picker isn't red (decision 70); a theme can still be chosen and shows when night
/// mode goes off. The screen renders `NopeSettings` and changes it only through its methods.
struct AppearanceSheet: View {
    /// The person's settings.
    let settings: NopeSettings

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Creates the sheet.
    ///
    /// - Parameter settings: The person's settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The sheet's content in a navigation stack, with Done.
    var body: some View {
        NavigationStack {
            AppearanceScreen(settings: settings)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        // Escape closes the sheet too; Done only closes, a choice is already stored.
                        DoneButton { dismiss() }
                            .keyboardShortcut(.cancelAction)
                            .accessibilityIdentifier("appearance.done")
                    }
                }
                .sheetHelpButton("sheet.appearance")
        }
    }
}

/// The Appearance sheet's list: Camera Body Look with Show Logo (issue #449), Themes, then Custom and
/// its two colors with the footer.
struct AppearanceScreen: View {
    /// The person's settings.
    let settings: NopeSettings

    /// Whether night mode is on, so the color rows are unavailable.
    @Environment(\.isNightMode) private var isNightMode

    /// The text size: at the accessibility sizes each theme has its own row.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The environment, to read a picked color in sRGB.
    @Environment(\.self) private var environment

    /// Opens the system's color picker from a whole color row (9.2), or `nil` for SwiftUI's
    /// `ColorPicker`, which opens only from its color well.
    @Environment(\.colorPickerPresenter) private var colorPickerPresenter

    /// Creates the list.
    ///
    /// - Parameter settings: The person's settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The list.
    var body: some View {
        NopeList {
            Section {
                ExplainedToggle(
                    isOn: Binding(get: { settings.usesCameraBodyLook }, set: { settings.setUsesCameraBodyLook($0) }),
                    title: Text(AppearanceText.bodyLook), explanation: AppearanceText.bodyLookExplanation)
                    .accessibilityIdentifier("appearance.bodyLook")
                if settings.usesCameraBodyLook {
                    ExplainedToggle(
                        isOn: Binding(
                            get: { settings.value(of: .showsSkinMark) }, set: { settings.setValue($0, of: .showsSkinMark) }),
                        title: Text(AppearanceText.showLogo), explanation: AppearanceText.showLogoExplanation)
                        .accessibilityIdentifier("appearance.showLogo")
                }
            }
            Section {
                ForEach(ThemeRow.rows(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize), id: \.self) { row in
                    ThemeRowView(row: row, settings: settings)
                        .appearanceRow()
                }
            } header: {
                themesHeader
            }
            Section {
                ThemeRowView(row: ThemeRow(name: .custom, color: nil, dark: .custom), settings: settings)
                    .appearanceRow()
                ForEach(ThemeColorRole.allCases, id: \.self) { role in
                    colorRow(role)
                        .appearanceRow()
                }
                #if DEBUG
                if let pick = SimulatedColorPick.requested {
                    // UI tests only: XCTest can't drive the system's color picker, so this row
                    // stores a color through the same path as the picker (`pick(_:for:)`).
                    Button {
                        self.pick(NopeColor.swatch(pick.color), for: pick.role)
                    } label: {
                        Text(verbatim: pick.color.description)
                    }
                    .accessibilityIdentifier("appearance.simulatedPick")
                    .disabled(isNightMode)
                }
                #endif
            } footer: {
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    if isNightMode {
                        AppearanceText.nightModeColors
                        AppearanceText.nightModeFooter
                    }
                    AppearanceText.footer
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("appearance.footer")
            }
        }
        .environment(\.defaultMinListRowHeight, ThemeSwatchMetrics.rowHeight)
        .sheetTitle(AppearanceText.titleString)
    }

    /// "Themes", with the names of the two swatch columns over them. VoiceOver doesn't read the
    /// columns' names, as each swatch has its theme's full name; at the accessibility text sizes
    /// there are no columns.
    private var themesHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            AppearanceText.themes
                .appearanceName()
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !dynamicTypeSize.isAccessibilitySize {
                Group {
                    AppearanceText.colorColumn
                    AppearanceText.darkColumn
                }
                .font(.footnote.weight(.semibold))
                .appearanceName()
                .frame(width: ThemeSwatchMetrics.column)
                .accessibilityHidden(true)
            }
        }
        .listRowInsets(.trailing, NopeSpace.xs)
    }

    /// A custom color's well, centered under the swatches.
    ///
    /// - Parameters:
    ///   - color: The stored color.
    ///   - outline: The well's outline.
    private func well(_ color: NopeRGB, outline: Color) -> some View {
        Circle()
            .fill(NopeColor.swatch(color))
            .overlay(Circle().strokeBorder(outline))
            .frame(width: ThemeSwatchMetrics.well, height: ThemeSwatchMetrics.well)
            .frame(width: ThemeSwatchMetrics.column)
            .accessibilityHidden(true)
    }

    /// A custom color row: the system's color picker with no opacity; in night mode an
    /// unavailable row that never opens the picker.
    ///
    /// - Parameter role: Which color.
    @ViewBuilder private func colorRow(_ role: ThemeColorRole) -> some View {
        if isNightMode {
            // Not the system's picker with `disabled`: its label would be faded below the floor
            // of disabled text (release-1.1.md, 18.1). The row is a button that can't be used,
            // with the disabled color and the not-enabled trait, and the stored color's well.
            Button {} label: {
                HStack(spacing: 0) {
                    AppearanceText.name(of: role)
                        .appearanceName()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    well(
                        settings.customColors.color(for: role),
                        outline: NopeColor.disabledLabel(isNightMode: true, increaseContrast: false))
                }
                .frame(minHeight: ThemeSwatchMetrics.rowHeight)
                .contentShape(.rect)
            }
            .buttonStyle(NopeRowButtonStyle())
            .disabled(true)
            .accessibilityIdentifier("appearance.\(role.identifier)")
        } else if let colorPickerPresenter {
            // The whole row opens the picker (release-1.2.md, 9.2): the name leading, the color's
            // well trailing, one VoiceOver element whose value is the color.
            let color = settings.customColors.color(for: role)
            Button {
                colorPickerPresenter(title: String(localized: AppearanceText.nameResource(of: role)), current: color) {
                    settings.setCustomColor($0, for: role)
                }
            } label: {
                HStack(spacing: 0) {
                    AppearanceText.name(of: role)
                        .appearanceName()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    well(color, outline: NopeColor.labelSecondary)
                }
                .frame(minHeight: ThemeSwatchMetrics.rowHeight)
                .contentShape(.rect)
            }
            .buttonStyle(NopeRowButtonStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AppearanceText.name(of: role))
            .accessibilityValue(AppearanceText.value(of: color))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("appearance.\(role.identifier)")
        } else {
            ColorPicker(
                selection: Binding(
                    get: { NopeColor.swatch(settings.customColors.color(for: role)) },
                    set: { pick($0, for: role) }),
                supportsOpacity: false
            ) {
                AppearanceText.name(of: role)
            }
            .accessibilityIdentifier("appearance.\(role.identifier)")
        }
    }

    /// Stores a picked color, clamped to 8-bit sRGB, and selects Custom.
    ///
    /// - Parameters:
    ///   - color: The color the picker gives.
    ///   - role: Which of the two colors.
    private func pick(_ color: Color, for role: ThemeColorRole) {
        let resolved = color.resolve(in: environment)
        settings.setCustomColor(
            NopeRGB(clampingRed: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue)),
            for: role)
    }
}

#if DEBUG
/// UI tests only: `-NopeSimulatedColorPick <role>:<#RRGGBB>` (role `background` or `foreground`)
/// adds a row to the Appearance sheet that stores that color as the picker would.
enum SimulatedColorPick {
    /// The requested pick, or `nil`.
    static var requested: (role: ThemeColorRole, color: NopeRGB)? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-NopeSimulatedColorPick"), index + 1 < arguments.count else {
            return nil
        }
        let parts = arguments[index + 1].split(separator: ":")
        guard parts.count == 2, let role = ThemeColorRole.allCases.first(where: { $0.identifier == parts[0] }),
            parts[1].count == 7, let value = UInt32(parts[1].dropFirst(), radix: 16)
        else { return nil }
        return (role, NopeRGB(hex: value))  // not-a-color
    }
}
#endif

extension EnvironmentValues {
    /// Opens the system's color picker from a whole Custom Colors row (release-1.2.md, 9.2).
    /// `nil` by default: the rows are SwiftUI's `ColorPicker`, which opens only from its well. The
    /// app target sets it with UIKit's `UIColorPickerViewController`; the Lock Screen camera has
    /// no Appearance sheet and leaves it unset.
    @Entry public var colorPickerPresenter: ColorPickerPresenter?
}

extension ThemeColorRole {
    /// The row's identifier for the UI tests: `background` or `foreground`.
    var identifier: String {
        switch self {
        case .background: "background"
        case .foreground: "foreground"
        }
    }
}

/// The Appearance tile's and sheet's words (strings 122 to 129 and 210 of
/// docs/design/release-1.1.md).
enum AppearanceText {
    /// The catalog's bundle.
    static let bundle = SettingsText.bundle

    /// "Appearance": the tile in Q and the sheet's title (string 122).
    static var title: Text {
        Text(titleString)
    }

    /// "Appearance", as a resource.
    static let titleString = LocalizedStringResource(
        "Appearance", bundle: bundle,
        comment: "Name of the last tile of the Quick Menu, and title of the sheet it opens, where the app's colors (a theme) are chosen. Also its Voice Control name.")

    /// "Opens Appearance.", the tile's VoiceOver hint (string 129).
    static var hint: Text {
        Text(
            LocalizedStringResource(
                "Opens Appearance.", bundle: bundle,
                comment: "VoiceOver hint of the Appearance tile in the Quick Menu. Appearance is the tile's and the sheet's name."))
    }

    /// "Camera Body Look", the sheet's first switch (issue #449).
    static let bodyLook = LocalizedStringResource(
        "Camera Body Look", bundle: bundle,
        comment: "Switch at the top of the Appearance sheet and its Voice Control name: the camera screen looks like a camera's body, with brushed metal and a texture. Approved by the maintainer, 2027-01-01.")

    /// What Camera Body Look does.
    static var bodyLookExplanation: Text {
        Text(
            LocalizedStringResource(
                "Brushed metal, a textured body and buttons set into it, in your theme's colors. It changes only how the camera screen looks.", bundle: bundle,
                comment: "Explains the Camera Body Look switch in the Appearance sheet. The theme is the color theme chosen below it. Approved by the maintainer, 2027-01-01."))
    }

    /// "Show Logo", under Camera Body Look while it is on.
    static let showLogo = LocalizedStringResource(
        "Show Logo", bundle: bundle,
        comment: "Switch in the Appearance sheet and its Voice Control name, shown only while Camera Body Look is on: the app's wordmark is etched into the metal. Approved by the maintainer, 2027-01-01.")

    /// What Show Logo does.
    static var showLogoExplanation: Text {
        Text(
            LocalizedStringResource(
                "The nope. mark etched into the metal, where there is room.", bundle: bundle,
                comment: "Explains the Show Logo switch in the Appearance sheet. nope. is the app's name: keep it unchanged, with its period. Approved by the maintainer, 2027-01-01."))
    }

    /// "Themes", the heading over the themes (string 125).
    static var themes: Text {
        Text(LocalizedStringResource("Themes", bundle: bundle, comment: "Heading in the Appearance sheet, above the rows of color themes to choose from."))
    }

    /// "Color", over the column of the themes' swatches.
    static var colorColumn: Text {
        Text(
            LocalizedStringResource(
                "Appearance: Color", defaultValue: "Color", bundle: bundle,
                comment: "Name of a column in the Appearance sheet: the swatches of the color themes, such as Pink. The column beside it, Dark, holds their very dark versions."))
    }

    /// "Dark", over the column of the dark themes' swatches.
    static var darkColumn: Text {
        Text(
            LocalizedStringResource(
                "Appearance: Dark", defaultValue: "Dark", bundle: bundle,
                comment: "Name of a column in the Appearance sheet: the swatches of the very dark version of each color theme, such as Dark Pink."))
    }

    /// A color row's name (string 126).
    ///
    /// - Parameter role: Which color.
    /// - Returns: "Background" or "Text and Buttons".
    static func name(of role: ThemeColorRole) -> Text {
        Text(nameResource(of: role))
    }

    /// A color row's name as a resource: also the system color picker's title.
    ///
    /// - Parameter role: Which color.
    /// - Returns: "Background" or "Text and Buttons".
    static func nameResource(of role: ThemeColorRole) -> LocalizedStringResource {
        switch role {
        case .background:
            LocalizedStringResource(
                "Appearance: Background", defaultValue: "Background", bundle: bundle,
                comment: "Row in the Appearance sheet that opens the system's color picker for the app's background color.")
        case .foreground:
            LocalizedStringResource(
                "Text and Buttons", bundle: bundle,
                comment: "Row in the Appearance sheet that opens the system's color picker for the color of the app's text and buttons.")
        }
    }

    /// A color row's VoiceOver value: the stored color's components, as the row shows the color
    /// only as a well.
    ///
    /// - Parameter color: The stored color.
    /// - Returns: For example "Red 32, green 64, blue 96".
    static func value(of color: NopeRGB) -> Text {
        Text(
            LocalizedStringResource(
                "Red \(Int(color.red)), green \(Int(color.green)), blue \(Int(color.blue))", bundle: bundle,
                comment: "VoiceOver value of a custom color row in the Appearance sheet: the color's red, green and blue components, each 0 to 255."))
    }

    /// The footer (string 127, in the Honesty table: it says photos are not changed).
    static var footer: Text {
        Text(
            LocalizedStringResource(
                "Themes change the app's colors only. Your photos and videos are not changed. Night Mode keeps its own colors. Presets save the theme.",
                table: "Honesty", bundle: bundle,
                comment: "Footer of the Appearance sheet. Night Mode is the switch that turns the screens red; Presets are the saved settings. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
    }

    /// The footer's first line while night mode is on (string 128).
    static var nightModeFooter: Text {
        Text(
            LocalizedStringResource(
                "Night Mode is on. The theme you choose shows when Night Mode is off.", bundle: bundle,
                comment: "First line of the Appearance sheet's footer while Night Mode (the red screens) is on: a theme can be chosen, and it shows once Night Mode is off."))
    }

    /// Why the color rows are unavailable in night mode (string 210).
    static var nightModeColors: Text {
        Text(
            LocalizedStringResource(
                "Turn off Night Mode to choose custom colors.", bundle: bundle,
                comment: "Shown under the two custom color rows of the Appearance sheet while Night Mode (the red screens) is on, when the rows can't be used."))
    }

    /// A theme's name: the sheet's rows and the tile's value in Q (string 124; 1.2.0 strings 544 to
    /// 552: one-word Pink and Purple, issue #298, and the seven dark themes, issue #257).
    ///
    /// - Parameter identifier: The theme.
    /// - Returns: The name.
    static func name(of identifier: NopeTheme.Identifier) -> LocalizedStringResource {
        switch identifier {
        case .standard:
            LocalizedStringResource("Theme: Standard", defaultValue: "Standard", bundle: bundle, comment: "Name of the default color theme in the Appearance sheet: black, white and aqua, the app's usual look.")
        case .hotPink:
            LocalizedStringResource("Theme: Pink", defaultValue: "Pink", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: a hot pink background with black text. One word.")
        case .darkHotPink:
            LocalizedStringResource("Theme: Dark Pink", defaultValue: "Dark Pink", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Pink, a near-black pink background with white text; a very dark version of the Pink theme.")
        case .green:
            LocalizedStringResource("Theme: Green", defaultValue: "Green", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: an earth-tone green background with white text.")
        case .darkGreen:
            LocalizedStringResource("Theme: Dark Green", defaultValue: "Dark Green", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Green, a near-black green background with white text; a very dark version of the Green theme.")
        case .red:
            LocalizedStringResource("Theme: Red", defaultValue: "Red", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: a deep red background with white text.")
        case .darkRed:
            LocalizedStringResource("Theme: Dark Red", defaultValue: "Dark Red", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Red, a near-black red background with white text; a very dark version of the Red theme.")
        case .blue:
            LocalizedStringResource("Theme: Blue", defaultValue: "Blue", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: a deep blue background with white text.")
        case .darkBlue:
            LocalizedStringResource("Theme: Dark Blue", defaultValue: "Dark Blue", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Blue, a near-black blue background with white text; a very dark version of the Blue theme.")
        case .orange:
            LocalizedStringResource("Theme: Orange", defaultValue: "Orange", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: an orange background with black text.")
        case .darkOrange:
            LocalizedStringResource("Theme: Dark Orange", defaultValue: "Dark Orange", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Orange, a near-black orange background with white text; a very dark version of the Orange theme.")
        case .purpleAndYellow:
            LocalizedStringResource("Theme: Purple", defaultValue: "Purple", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: a purple background with yellow text and buttons. One word.")
        case .darkPurpleAndYellow:
            LocalizedStringResource("Theme: Dark Purple", defaultValue: "Dark Purple", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Purple, a near-black violet background with yellow text and buttons; a very dark version of the Purple theme.")
        case .white:
            LocalizedStringResource("Theme: White", defaultValue: "White", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: a white background with dark gray text.")
        case .gray:
            LocalizedStringResource("Theme: Gray", defaultValue: "Gray", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: a dark gray background with white text.")
        case .darkGray:
            LocalizedStringResource("Theme: Dark Gray", defaultValue: "Dark Gray", bundle: bundle, comment: "Name of a color theme in the Appearance sheet: Dark Gray, a near-black neutral background with white text; a very dark version of the Gray theme.")
        case .custom:
            LocalizedStringResource("Theme: Custom", defaultValue: "Custom", bundle: bundle, comment: "Name of the theme in the Appearance sheet that uses the person's own two colors, chosen in the rows below it.")
        }
    }
}
