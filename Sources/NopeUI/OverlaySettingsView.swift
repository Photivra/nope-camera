import NopeCore
import SwiftUI

/// The viewfinder overlays: grid and its style, level, focus peaking, histogram, live camera
/// readout, zebras and their level, and false color, each its own switch, all off by default
/// (issues #40, #47, #51, #52 and #207). Settings
/// links to it from its Screen section, with a value that names what is on. Grid, Level, Focus
/// Peaking and the readout are also Q tiles; each changes the same value.
///
/// The screen renders `NopeSettings` and changes it only through its methods.
struct OverlaySettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Creates the screen.
    ///
    /// - Parameter settings: The settings to show and change.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The options.
    private var options: OverlayOptions { settings.overlays }

    /// Whether the Zebra Level page is shown.
    @State private var showsZebraLevel = false

    /// Where Settings is, to scroll to a row search opened, or `nil`.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// The form.
    var body: some View {
        NopeForm {
            Section {
                Toggle(isOn: Binding(get: { options.showsGrid }, set: { settings.setShowsGrid($0) })) {
                    SettingLabel(
                        title: Self.gridTitle,
                        explanation: Text("Guide lines over the viewfinder. They aren't saved in the photo.", bundle: .module, comment: "Explains the Grid switch."))
                }
                .settingsRow(.overlaysGrid)
                Toggle(isOn: Binding(get: { options.showsLevel }, set: { settings.setShowsLevel($0) })) {
                    SettingLabel(
                        title: Self.levelTitle,
                        explanation: Text("A horizon bar, or a two-axis level when you point straight down or straight up. On iPhone, you feel a tap when it's level. Uses the motion sensors only while it shows.", bundle: .module, comment: "Explains the Level switch."))
                }
                .settingsRow(.overlaysLevel)
            } header: {
                Text("Guides", bundle: .module, comment: "Settings section header above the grid and level switches.")
            }
            if options.showsGrid {
                gridStyleSection
            }
            Section {
                LiveAidToggles(settings: settings, showsZebraLevel: $showsZebraLevel)
            } header: {
                Text("Live Aids", bundle: .module, comment: "Settings section header above focus peaking, the histogram and the live camera readout.")
            }
            // A row rather than a section footer: footers under switches were reported by the
            // accessibility audit as not following Dynamic Type (see CopiesSettingsView).
            Section {
                Text("Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.", tableName: "Honesty", bundle: .module, comment: "Note under the focus peaking, histogram and live readout switches. Must not claim more than the English.")
                    .font(.footnote)
                // Zebras and false color (issue #207; design 12.4, string 471).
                Text("Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo.", tableName: "Honesty", bundle: .module, comment: "Note under the live aids switches (focus peaking, histogram, readout, zebras, false color): they measure the on-screen preview, not the RAW file, and change nothing in a saved photo. RAW is a file format name. Must not claim more than the English.")
                    .font(.footnote)
            }
        }
        .navigationTitle(Self.rowTitle)
        .zebraLevelPage(isPresented: $showsZebraLevel, settings: settings)
        .modifier(SettingsScrollTarget(navigation: navigation, page: .overlays))
    }

    /// The grid style, as an inline list that grows with the text size.
    private var gridStyleSection: some View {
        Section {
            // Only the choices, under the section's heading (issue #220, finding 3.1).
            SettingsChoiceGroup(
                title: Self.gridStyleTitle,
                selection: Binding(get: { options.gridStyle }, set: { settings.setGridStyle($0) }),
                choices: GridStyle.allCases
            ) { style in
                Self.name(of: style)
            }
        } header: {
            Self.gridStyleTitle
        }
        .settingsRow(.overlaysGridStyle)
    }

    /// "Grid Style": the choices' heading, and their name for VoiceOver.
    private static var gridStyleTitle: Text {
        Text("Grid Style", bundle: .module, comment: "Picker for which guide lines the grid draws.")
    }

    /// The row and screen title, "Viewfinder Overlays".
    static var rowTitle: Text {
        Text("Viewfinder Overlays", bundle: .module, comment: "Settings row and screen title: the grid, level, focus peaking, histogram and live readout drawn over the viewfinder.")
    }

    /// "Grid".
    static var gridTitle: Text {
        Text(SettingsText.grid)
    }

    /// "Level".
    static var levelTitle: Text {
        Text(SettingsText.level)
    }

    /// "Focus Peaking".
    static var focusPeakingTitle: Text {
        Text(SettingsText.focusPeaking)
    }

    /// The name of a grid style.
    ///
    /// - Parameter style: The style.
    static func name(of style: GridStyle) -> Text {
        switch style {
        case .thirds: Text("Thirds", bundle: .module, comment: "Grid style: two lines each way, at thirds (rule of thirds).")
        case .fourByFour: Text("4 × 4", bundle: .module, comment: "Grid style: three lines each way, dividing the picture into 4 by 4.")
        case .square: Text("Square", bundle: .module, comment: "Grid style: a centered square frame, for photos cropped square later.")
        }
    }

    /// The Settings row's value: "Off"; the names when one or two overlays are on ("Grid,
    /// Level"); a count from three ("3 On"). Keep Readout in Clean View is part of the readout,
    /// not an overlay of its own.
    ///
    /// - Parameter options: The overlay options.
    /// - Returns: The value text.
    static func summary(of options: OverlayOptions) -> Text {
        let names = onNames(of: options).map { String(localized: $0) }
        switch names.count {
        case 0:
            return Text("Off", bundle: .module, comment: "Live readout value: a feature is off.")
        case 1:
            return Text(verbatim: names[0])
        case 2:
            return Text("\(names[0]), \(names[1])", bundle: .module, comment: "Value of the Viewfinder Overlays row in Settings: the names of the two overlays that are on, such as Grid, Level.")
        default:
            return Text("\(names.count) On", bundle: .module, comment: "Value of the Viewfinder Overlays row in Settings: how many overlays are on, three or more.")
        }
    }

    /// The names of the overlays that are on, in the order of the page.
    ///
    /// - Parameter options: The overlay options.
    /// - Returns: The names.
    static func onNames(of options: OverlayOptions) -> [LocalizedStringResource] {
        [
            (options.showsGrid, SettingsText.grid),
            (options.showsLevel, SettingsText.level),
            (options.showsFocusPeaking, SettingsText.focusPeaking),
            (options.showsHistogram, SettingsText.histogram),
            (options.showsLiveReadout, SettingsText.liveReadout),
            (options.showsZebras, FalseColorText.zebrasTitle),
            (options.showsFalseColor, FalseColorText.falseColorTitle),
        ].filter(\.0).map(\.1)
    }
}

/// The focus peaking, histogram and live camera readout switches, and the zebras, their level
/// and false color (issue #207; design 12.4), in Settings and in Manual Tools.
///
/// The Zebra Level row pushes a page rather than opening a menu: Manual Tools is over the camera,
/// where an open system menu would be drawn bright in Night Mode (``SettingsChoiceRow``).
struct LiveAidToggles: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Whether the Zebra Level page is shown. The form that holds the switches pushes it
    /// (``SwiftUICore/View/zebraLevelPage(isPresented:settings:)``), as ``SettingsChoiceRow``
    /// advises: a navigation destination on a row of a lazy form may be dropped when the row
    /// scrolls away.
    let showsZebraLevel: Binding<Bool>

    /// Creates the switches.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - showsZebraLevel: Whether the Zebra Level page is shown; the form pushes it.
    init(settings: NopeSettings, showsZebraLevel: Binding<Bool>) {
        self.settings = settings
        self.showsZebraLevel = showsZebraLevel
    }

    /// The switches.
    var body: some View {
        let options = settings.overlays
        Toggle(isOn: Binding(get: { options.showsFocusPeaking }, set: { settings.setShowsFocusPeaking($0) })) {
            SettingLabel(
                title: OverlaySettingsView.focusPeakingTitle,
                explanation: Text("Highlights the sharpest edges in magenta.", bundle: .module, comment: "Explains the Focus Peaking switch."))
        }
        .settingsRow(.overlaysFocusPeaking)
        Toggle(isOn: Binding(get: { options.showsHistogram }, set: { settings.setShowsHistogram($0) })) {
            SettingLabel(
                title: Text("Histogram", bundle: .module, comment: "Name of the live brightness histogram shown with the manual controls, and of its switch."),
                explanation: Text("Shown with the manual controls. It measures the processed live preview, not the RAW.", tableName: "Honesty", bundle: .module, comment: "Explains the Histogram switch. RAW is a file format name. Must not claim more than the English."))
        }
        .settingsRow(.overlaysHistogram)
        Toggle(isOn: Binding(get: { options.showsLiveReadout }, set: { settings.setShowsLiveReadout($0) })) {
            SettingLabel(
                title: LiveReadoutText.title,
                explanation: Text("The camera's live values, such as shutter, ISO, focus and white balance.", bundle: .module, comment: "Explains the Live Camera Readout switch. ISO is the usual camera abbreviation."))
        }
        .settingsRow(.overlaysLiveReadout)
        if options.showsLiveReadout {
            Toggle(isOn: Binding(get: { options.pinsLiveReadout }, set: { settings.setPinsLiveReadout($0) })) {
                SettingLabel(
                    title: LiveReadoutText.pinTitle,
                    explanation: Text("Keeps the readout on screen when the other controls are hidden.", bundle: .module, comment: "Explains the Keep Readout in Clean View switch. Clean view hides every control but the shutter."))
            }
            .settingsRow(.overlaysKeepReadout)
        }
        exposureAidRows(options)
    }

    /// Zebras, Zebra Level while zebras are on, and False Color. Their search entries and Help
    /// links come with their manual topic, after the device check (plan 1.1.0-final, 3.10).
    ///
    /// - Parameter options: The overlay options.
    @ViewBuilder
    private func exposureAidRows(_ options: OverlayOptions) -> some View {
        Toggle(isOn: Binding(get: { options.showsZebras }, set: { settings.setShowsZebras($0) })) {
            SettingLabel(
                title: Text(FalseColorText.zebrasTitle),
                explanation: Text("Stripes over the parts of the preview at or above the Zebra Level.", bundle: .module, comment: "Explains the Zebras switch. Zebra Level is the name of the row under it."))
        }
        .accessibilityIdentifier("settings.overlays.zebras")
        if options.showsZebras {
            SettingsChoiceRow(
                title: FalseColorText.zebraLevelTitle,
                selection: Binding(get: { options.zebraLevel }, set: { settings.setZebraLevel($0) }),
                choices: [ZebraLevel.allCases], page: .pushedByForm(isPresented: showsZebraLevel),
                name: Self.name(of:))
            .accessibilityIdentifier("settings.overlays.zebraLevel")
        }
        Toggle(isOn: Binding(get: { options.showsFalseColor }, set: { settings.setShowsFalseColor($0) })) {
            SettingLabel(
                title: Text(FalseColorText.falseColorTitle),
                explanation: Text("Shows the preview's brightness as colors, with a legend.", bundle: .module, comment: "Explains the False Color switch. While it is on, zebras are not drawn."))
        }
        .accessibilityIdentifier("settings.overlays.falseColor")
    }

    /// A zebra level's name, as the row's value and its page show it.
    ///
    /// - Parameter level: The level.
    static func name(of level: ZebraLevel) -> Text {
        Text(verbatim: FalseColorText.name(of: level))
    }
}

extension View {
    /// Pushes the Zebra Level page of ``LiveAidToggles`` while `isPresented` is `true`. Put it on
    /// the form that holds the switches.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the page is shown; the row sets it.
    ///   - settings: The settings to show and change.
    func zebraLevelPage(isPresented: Binding<Bool>, settings: NopeSettings) -> some View {
        settingsChoicePage(
            isPresented: isPresented, title: FalseColorText.zebraLevelTitle,
            selection: Binding(get: { settings.overlays.zebraLevel }, set: { settings.setZebraLevel($0) }),
            choices: [ZebraLevel.allCases], name: LiveAidToggles.name(of:))
    }
}

extension QuickControls {
    /// Grid: a menu of Off and each grid style.
    ///
    /// - Parameter context: The model and settings.
    static func grid(_ context: CameraControlContext) -> QuickControlItem? {
        let settings = context.settings
        let options = settings.overlays
        let off = QuickControlItem.Option(
            id: "off", title: Text("Off", bundle: .module, comment: "Live readout value: a feature is off."),
            isSelected: !options.showsGrid
        ) {
            settings.setShowsGrid(false)
        }
        let styles = GridStyle.allCases.map { style in
            QuickControlItem.Option(
                id: style.rawValue, title: OverlaySettingsView.name(of: style),
                isSelected: options.showsGrid && options.gridStyle == style
            ) {
                settings.setGridStyle(style)
                settings.setShowsGrid(true)
            }
        }
        return QuickControlItem(
            id: "grid", title: OverlaySettingsView.gridTitle, systemImage: "grid", kind: .menu([off] + styles))
    }

    /// Live camera readout: a menu of Off, On, and On that stays in clean view (issue #52), the
    /// same choices as the switches in Settings and Manual Tools.
    ///
    /// - Parameter context: The model and settings.
    static func liveReadout(_ context: CameraControlContext) -> QuickControlItem? {
        guard context.model.live.isSupported else { return nil }
        let settings = context.settings
        let options = settings.overlays
        let choices: [(id: String, title: Text, isOn: Bool, isPinned: Bool)] = [
            ("off", Text("Off", bundle: .module, comment: "Live readout value: a feature is off."), false, false),
            ("on", Text("On", bundle: .module, comment: "Live readout value: a feature is on."), true, false),
            ("pinned", LiveReadoutText.pinTitle, true, true),
        ]
        return QuickControlItem(
            id: "liveReadout", title: LiveReadoutText.shortTitle, systemImage: "list.bullet.rectangle",
            kind: .menu(
                choices.map { choice in
                    QuickControlItem.Option(
                        id: choice.id, title: choice.title,
                        isSelected: options.showsLiveReadout == choice.isOn && (!choice.isOn || options.pinsLiveReadout == choice.isPinned)
                    ) {
                        settings.setShowsLiveReadout(choice.isOn)
                        settings.setPinsLiveReadout(choice.isPinned)
                    }
                }))
    }

    /// Focus Peaking: a switch for the same value as Settings › Viewfinder Overlays and Manual Tools
    /// (`docs/design/BUILD-SPEC.md`, 3.6; decision 7.7), so it is two taps away in full auto
    /// too. Shown in full auto and with manual controls on, wherever the live aids can run.
    ///
    /// - Parameter context: The model and settings.
    static func focusPeaking(_ context: CameraControlContext) -> QuickControlItem? {
        guard context.model.live.isSupported else { return nil }
        let settings = context.settings
        return QuickControlItem(
            id: "focusPeaking", title: OverlaySettingsView.focusPeakingTitle, systemImage: "scope",
            kind: .toggle(isOn: settings.overlays.showsFocusPeaking) { settings.setShowsFocusPeaking($0) })
    }

    /// Level: a switch.
    ///
    /// - Parameter context: The model and settings.
    static func level(_ context: CameraControlContext) -> QuickControlItem? {
        let settings = context.settings
        return QuickControlItem(
            id: "level", title: OverlaySettingsView.levelTitle, systemImage: "level",
            kind: .toggle(isOn: settings.overlays.showsLevel) { settings.setShowsLevel($0) })
    }
}
