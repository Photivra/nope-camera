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

    /// Which page of the live aids is shown.
    @State private var liveAidPages = LiveAidPages()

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
                LiveAidToggles(settings: settings, pages: $liveAidPages)
            } header: {
                Text("Live Aids", bundle: .module, comment: "Settings section header above focus peaking, the histogram, the live camera readout, zebras and false color.")
            }
            // A row rather than a section footer: footers under switches were reported by the
            // accessibility audit as not following Dynamic Type (see CopiesSettingsView).
            Section {
                Text("Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.", tableName: "Honesty", bundle: .module, comment: "Note under the focus peaking, histogram, live readout, zebras and false color switches. Must not claim more than the English.")
                    .font(.footnote)
                // Zebras and false color (issue #207; design 12.4, string 471).
                Text("Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo or video. While Apple Log is the video format, the histogram shows the Log signal.", tableName: "Honesty", bundle: .module, comment: "Note under the live aids switches (focus peaking, histogram, readout, zebras, false color): they measure the on-screen preview, not the RAW file, and change nothing in a saved photo or video. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-23. The last sentence stays only if a check on a device confirms it (docs/TESTING.md, Live aids in Video on a device, 3).")
                    .font(.footnote)
            }
        }
        .navigationTitle(Self.rowTitle)
        .liveAidPages($liveAidPages, settings: settings)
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
    /// Level"); a count from three ("3 On").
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
            return Text("\(names.count) On", bundle: .module, comment: "Value of the Viewfinder Overlays row in Settings when three or more overlays are on: how many. The number is at least 3.")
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
            (options.showsWaveform, ScopeText.waveform),
            (options.showsVectorscope, ScopeText.vectorscope),
            (options.showsLiveReadout, SettingsText.liveReadout),
            (options.showsZebras, FalseColorText.zebrasTitle),
            (options.showsFalseColor, FalseColorText.falseColorTitle),
        ].filter(\.0).map(\.1)
    }
}

/// Which page of ``LiveAidToggles``' choices is shown. The form that holds the switches keeps it and
/// pushes the page (``SwiftUICore/View/liveAidPages(_:settings:)``), as ``SettingsChoiceRow`` advises:
/// a navigation destination on a row of a lazy form may be dropped when the row scrolls away.
struct LiveAidPages {
    /// Whether the Peaking Color page is shown.
    var peakingColor = false

    /// Whether the Peaking Strength page is shown.
    var peakingStrength = false

    /// Whether the Zebra Level page is shown.
    var zebraLevel = false

    /// Creates the pages, none of them shown.
    init() {}
}

/// The focus peaking switch with its color and strength, the histogram and live camera readout
/// switches, and the zebras, their level and false color (issue #207; design 12.4), in Settings and in
/// Manual Tools.
///
/// The rows with a choice push a page rather than opening a menu: Manual Tools is over the camera,
/// where an open system menu would be drawn bright in Night Mode (``SettingsChoiceRow``).
struct LiveAidToggles: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Which page of choices is shown; the form pushes it.
    let pages: Binding<LiveAidPages>

    /// Whether Night Mode is on, for the note under Peaking Color.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the switches.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - pages: Which page of choices is shown; the form pushes it.
    init(settings: NopeSettings, pages: Binding<LiveAidPages>) {
        self.settings = settings
        self.pages = pages
    }

    /// The switches.
    var body: some View {
        let options = settings.overlays
        Toggle(isOn: Binding(get: { options.showsFocusPeaking }, set: { settings.setShowsFocusPeaking($0) })) {
            SettingLabel(
                title: OverlaySettingsView.focusPeakingTitle,
                explanation: Text("Highlights the sharpest edges.", bundle: .module, comment: "Explains the Focus Peaking switch."))
        }
        .settingsRow(.overlaysFocusPeaking)
        if options.showsFocusPeaking {
            peakingRows(options)
        }
        Toggle(isOn: Binding(get: { options.showsHistogram }, set: { settings.setShowsHistogram($0) })) {
            SettingLabel(
                title: Text("Histogram", bundle: .module, comment: "Name of the live brightness histogram over the picture, and of its switch."),
                explanation: Text("Shows the brightness of the processed live preview, not of the RAW. For Apple Log video, it shows the Log signal as recorded.", tableName: "Honesty", bundle: .module, comment: "Explains the Histogram switch. RAW is a file format name; Apple Log is Apple's name, and Log is the usual term in film making: keep them. Must not claim more than the English. Approved by the maintainer, 2026-12-23. The second sentence stays only if a check on a device confirms it (docs/TESTING.md, Live aids in Video on a device, 3)."))
        }
        .settingsRow(.overlaysHistogram)
        scopeRows(options)
        Toggle(isOn: Binding(get: { options.showsLiveReadout }, set: { settings.setShowsLiveReadout($0) })) {
            SettingLabel(
                title: LiveReadoutText.title,
                explanation: Text("The camera's live values, such as shutter, ISO, focus and white balance.", bundle: .module, comment: "Explains the Live Camera Readout switch. ISO is the usual camera abbreviation."))
        }
        .settingsRow(.overlaysLiveReadout)
        exposureAidRows(options)
    }

    /// Peaking Color and Peaking Strength, shown while focus peaking is on, each with its Settings
    /// search entry.
    ///
    /// - Parameter options: The overlay options.
    @ViewBuilder
    private func peakingRows(_ options: OverlayOptions) -> some View {
        SettingsChoiceRow(
            title: FocusPeakingText.colorTitle,
            selection: Binding(get: { options.focusPeakingColor }, set: { settings.setFocusPeakingColor($0) }),
            choices: [FocusPeakingColor.allCases],
            details: FocusPeakingText.colorNote(isNightMode: isNightMode).map { [Text(verbatim: $0)] } ?? [],
            page: .pushedByForm(isPresented: pages.peakingColor),
            name: { Text(verbatim: FocusPeakingText.name(of: $0)) })
        .settingsRow(.overlaysPeakingColor)
        SettingsChoiceRow(
            title: FocusPeakingText.strengthTitle,
            selection: Binding(get: { options.focusPeakingStrength }, set: { settings.setFocusPeakingStrength($0) }),
            choices: [FocusPeakingStrength.allCases], details: [Text(verbatim: FocusPeakingText.strengthNote)],
            page: .pushedByForm(isPresented: pages.peakingStrength),
            name: { Text(verbatim: FocusPeakingText.name(of: $0)) })
        .settingsRow(.overlaysPeakingStrength)
    }

    /// Waveform, Waveform Style while the waveform is on, and Vectorscope (issue #417;
    /// docs/design/waveform.md, section 5), each with its Settings search entry.
    ///
    /// The style is a segmented control in the row, not a menu: Manual Tools is over the camera,
    /// where an open system menu would be drawn bright in Night Mode (``SettingsChoiceRow``).
    ///
    /// - Parameter options: The overlay options.
    @ViewBuilder
    private func scopeRows(_ options: OverlayOptions) -> some View {
        Toggle(isOn: Binding(get: { options.showsWaveform }, set: { settings.setShowsWaveform($0) })) {
            SettingLabel(
                title: Text(ScopeText.waveform),
                explanation: Text("Shows the brightness of the processed live preview across the picture, from left to right, not of the RAW. For Apple Log video, it shows the Log signal as recorded.", tableName: "Honesty", bundle: .module, comment: "Explains the Waveform switch (issue #417). RAW is a file format name; Apple Log is Apple's name, and Log is the usual term in film making: keep them. Must not claim more than the English. The second sentence stays only if a check on a device confirms it (docs/TESTING.md, Live aids in Video on a device, 3). Approved by the maintainer, 2026-12-26."))
        }
        .settingsRow(.overlaysWaveform)
        if options.showsWaveform {
            Picker(selection: Binding(get: { options.waveformStyle }, set: { settings.setWaveformStyle($0) })) {
                ForEach(WaveformStyle.allCases, id: \.self) { style in
                    ScopeText.name(of: style).tag(style)
                }
            } label: {
                Text(ScopeText.waveformStyle)
            }
            .pickerStyle(.segmented)
            .settingsRow(.overlaysWaveformStyle)
        }
        Toggle(isOn: Binding(get: { options.showsVectorscope }, set: { settings.setShowsVectorscope($0) })) {
            SettingLabel(
                title: Text(ScopeText.vectorscope),
                explanation: Text("Shows which colors the processed live preview holds and how strong they are, not those of the RAW. For Apple Log video, it shows the Log signal's colors, which are weak by design.", tableName: "Honesty", bundle: .module, comment: "Explains the Vectorscope switch (issue #417). RAW is a file format name; Apple Log is Apple's name, and Log is the usual term in film making: keep them. Must not claim more than the English. The second sentence stays only if a check on a device confirms it (docs/TESTING.md, Live aids in Video on a device, 3). Approved by the maintainer, 2026-12-26."))
        }
        .settingsRow(.overlaysVectorscope)
    }

    /// Zebras, Zebra Level while zebras are on, and False Color, each with its Settings search
    /// entry (``SettingsID``).
    ///
    /// - Parameter options: The overlay options.
    @ViewBuilder
    private func exposureAidRows(_ options: OverlayOptions) -> some View {
        Toggle(isOn: Binding(get: { options.showsZebras }, set: { settings.setShowsZebras($0) })) {
            SettingLabel(
                title: Text(FalseColorText.zebrasTitle),
                explanation: Text("Stripes over the parts of the preview at or above the Zebra Level.", bundle: .module, comment: "Explains the Zebras switch. Zebra Level is the name of the row under it."))
        }
        .settingsRow(.overlaysZebras)
        if options.showsZebras {
            SettingsChoiceRow(
                title: FalseColorText.zebraLevelTitle,
                selection: Binding(get: { options.zebraLevel }, set: { settings.setZebraLevel($0) }),
                choices: [ZebraLevel.allCases], page: .pushedByForm(isPresented: pages.zebraLevel),
                name: Self.name(of:))
            .settingsRow(.overlaysZebraLevel)
        }
        Toggle(isOn: Binding(get: { options.showsFalseColor }, set: { settings.setShowsFalseColor($0) })) {
            SettingLabel(
                title: Text(FalseColorText.falseColorTitle),
                explanation: Text("Shows the preview's brightness as colors, with a legend.", bundle: .module, comment: "Explains the False Color switch. While it is on, zebras are not drawn."))
        }
        .settingsRow(.overlaysFalseColor)
    }

    /// A zebra level's name, as the row's value and its page show it.
    ///
    /// - Parameter level: The level.
    static func name(of level: ZebraLevel) -> Text {
        Text(verbatim: FalseColorText.name(of: level))
    }
}

extension View {
    /// Pushes the page of ``LiveAidToggles`` that `pages` says is shown: Peaking Color, Peaking
    /// Strength or Zebra Level. Put it on the form that holds the switches.
    ///
    /// - Parameters:
    ///   - pages: Which page is shown; the rows set it.
    ///   - settings: The settings to show and change.
    func liveAidPages(_ pages: Binding<LiveAidPages>, settings: NopeSettings) -> some View {
        settingsChoicePage(
            isPresented: pages.peakingColor, title: FocusPeakingText.colorTitle,
            selection: Binding(get: { settings.overlays.focusPeakingColor }, set: { settings.setFocusPeakingColor($0) }),
            choices: [FocusPeakingColor.allCases], name: { Text(verbatim: FocusPeakingText.name(of: $0)) })
        .settingsChoicePage(
            isPresented: pages.peakingStrength, title: FocusPeakingText.strengthTitle,
            selection: Binding(
                get: { settings.overlays.focusPeakingStrength }, set: { settings.setFocusPeakingStrength($0) }),
            choices: [FocusPeakingStrength.allCases], name: { Text(verbatim: FocusPeakingText.name(of: $0)) })
        .settingsChoicePage(
            isPresented: pages.zebraLevel, title: FalseColorText.zebraLevelTitle,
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

    /// Live camera readout: a switch for the same value as Settings › Viewfinder Overlays and
    /// Manual Tools (issue #52). Clean view hides the readout unless the person keeps it (issue #447).
    ///
    /// - Parameter context: The model and settings.
    static func liveReadout(_ context: CameraControlContext) -> QuickControlItem? {
        guard context.model.live.isSupported else { return nil }
        let settings = context.settings
        return QuickControlItem(
            id: "liveReadout", title: LiveReadoutText.shortTitle, systemImage: "list.bullet.rectangle",
            kind: .toggle(isOn: settings.overlays.showsLiveReadout) { settings.setShowsLiveReadout($0) })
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
