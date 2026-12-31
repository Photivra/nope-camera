import NopeCore
import SwiftUI

/// Manual Tools: Set All Controls to Auto, the exposure mode, metering, the Light Meter, AE and AF
/// locks and the live aids, in a standard form, opened in one tap from the Manual Tools button at
/// the end of the manual readout row (``ManualToolsButton``; docs/design/BUILD-SPEC.md, 3.4;
/// docs/design/release-1.1-final.md, sections 2B and 16). It was called Pro Tools before 1.1.0;
/// Help keeps that name as a keyword.
///
/// Interval shooting and exposure bracketing are not here: the drive strip and its cards are
/// their one home, so no second control behaves differently (docs/design/SETTINGS-PLAN.md,
/// decision 8; docs/design/BRACKETING.md, decision 1). Each section
/// appears only when the selected lens supports it. Like the camera it covers, the sheet is dark
/// (``ScreenAppearance``), and it covers the whole window on
/// every device. Done is the check mark in the top bar, after the "?", as on every other sheet
/// (design 19, decision 128).
///
/// Its rows' accessibility identifiers start with `manualTools.`; Help's topics name them
/// (docs/TESTING.md, "The manual").
struct ManualToolsSheet: View {
    /// The camera model.
    let model: CameraModel

    /// The person's settings, for the live aid switches, or `nil` to leave them out.
    let settings: NopeSettings?

    /// Dismisses the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Opens Settings at a page, or `nil` where Settings can't be opened.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// Whether Settings opens at Manual Controls once the sheet has gone.
    @State private var opensControlsShown = false

    /// Counts presses of Set All Controls to Auto, to trigger the haptic.
    @State private var setAllAutoPresses = 0

    /// Which page of the live aids is shown.
    @State private var liveAidPages = LiveAidPages()

    /// Creates the sheet.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings, for the focus peaking, histogram and live readout
    ///     switches, or `nil` to leave them out.
    init(model: CameraModel, settings: NopeSettings? = nil) {
        self.model = model
        self.settings = settings
    }

    /// The manual controls model.
    private var manual: ManualControlsModel { model.manual }

    /// The form.
    var body: some View {
        NavigationStack {
            NopeForm {
                // First, in a group of its own, so it is two taps from the camera with no
                // scrolling at any text size (design 2B, decision 114).
                setAllAutoSection
                // One group, as drawn (docs/design/screens/manual-pro-tools), with the Light
                // Meter row after Metering (release-1.1.md, 36.5).
                Section {
                    if manual.shownExposureModes.count > 1 {
                        exposureModePicker
                    }
                    if manual.capabilities.meteringModes.count > 1 {
                        meteringPicker
                    }
                    lightMeterRow
                    if let settings, openSettingsAt != nil, !model.video.state.isActive {
                        controlsShownRow(settings)
                    }
                }
                if manual.capabilities.supportsExposureLock || manual.capabilities.supportsFocusLock {
                    locksSection
                }
                if let settings {
                    Section {
                        // Video's Frame Guides, with Safe Area, first (the maintainer's decision of 2026-12-28).
                        FrameGuidePicker(model: model, settings: settings)
                        LiveAidToggles(settings: settings, pages: $liveAidPages)
                        NormalContrastToggle(model: model, settings: settings)
                    } header: {
                        Text("Live Aids", bundle: .module, comment: "Settings section header above focus peaking, the histogram, the live camera readout, zebras and false color.")
                    }
                }
            }
            .sheetTitle(ManualToolsText.title)
            .modifier(LiveAidPagesModifier(pages: $liveAidPages, settings: settings))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton { dismiss() }
                }
            }
            .sheetHelpButton("sheet.manualTools")
        }
        .onDisappear {
            guard opensControlsShown else { return }
            opensControlsShown = false
            openSettingsAt?(.manualControls)
        }
    }

    /// Set All Controls to Auto and the footer that says everything it does. It is disabled, with
    /// the shorter footer, while every control is already automatic.
    ///
    /// A tap sets every manual control to Auto, turns both locks off and sets Metering back to
    /// its default (``ManualControlIntent/allAuto``; Manual Controls stay on), gives the
    /// ``NopeHaptic/allAuto`` haptic, announces "All controls on Auto" and closes the sheet, so
    /// the readouts showing A are in view (decision 116).
    private var setAllAutoSection: some View {
        let isAutomatic = manual.settings.isAutomatic
        return Section {
            // The form's own button in the tint while it can be used; while it can't, the name in
            // the disabled color and not faded by the form, which measured 1.92:1 on iPad
            // (NopeRowActionButton; issue #142).
            NopeRowActionButton(isEnabled: !isAutomatic) {
                setAllAutoPresses += 1
                Task {
                    await model.send(.manual(.allAuto))
                    AccessibilityNotification.Announcement(
                        // Manual Controls stay on, so not "full auto" (docs/design/SETTING-SCOPE.md, decision 4).
                        String(localized: "All controls on Auto", bundle: .module, comment: "VoiceOver announcement after Set All Controls to Auto returned every manual control to Auto. Manual Controls stay on, so don't say \"full auto\". \"Auto\" is the word on a manual readout; use its translation.")
                    ).post()
                    dismiss()
                }
            } label: {
                ManualToolsText.setAllAuto
            }
            .accessibilityIdentifier("manualTools.setAllAuto")
            .sensoryFeedback(NopeHaptic.allAuto, trigger: setAllAutoPresses)
        } footer: {
            isAutomatic ? ManualToolsText.everythingOnAuto : ManualToolsText.setAllAutoFooter
        }
    }

    /// Sends a manual intent.
    ///
    /// - Parameter intent: The intent.
    private func send(_ intent: ManualControlIntent) {
        Task { await model.send(.manual(intent)) }
    }

    /// The exposure mode picker: P, A, S, I or M, as the lens supports, less the modes that set a
    /// control the person hid (issue #441).
    private var exposureModePicker: some View {
        Picker(
            selection: Binding(get: { manual.exposureMode }, set: { send(.setExposureMode($0)) })
        ) {
            ForEach(manual.shownExposureModes, id: \.self) { mode in
                Text(verbatim: ControlText.name(mode)).tag(mode)
            }
        } label: {
            Text("Exposure Mode", bundle: .module, comment: "Name of the picker for the exposure mode: P, A, S, I or M.")
        }
        // No frame of its own: the whole row opens the menu, so the row, as tall as the form's
        // other rows, is the target. A 44-point frame inside the row made the row 22 points
        // taller than Light Meter's (issue #262; docs/design/release-1.1-final.md, 34).
        .accessibilityIdentifier("manualTools.exposureMode")
    }

    /// The metering mode picker.
    private var meteringPicker: some View {
        Picker(
            selection: Binding(get: { manual.settings.metering }, set: { send(.setMetering($0)) })
        ) {
            ForEach(manual.capabilities.meteringModes, id: \.self) { mode in
                Text(verbatim: ControlText.name(mode)).tag(mode)
            }
        } label: {
            Text("Metering", bundle: .module, comment: "Picker for how auto exposure measures the scene.")
        }
        .accessibilityIdentifier("manualTools.metering")
    }

    /// The row that closes the sheet and opens Settings at Manual Controls (issue #441), as the Photo
    /// Format sheet's rows do: the camera can't show both at once. Left out where Settings can't be
    /// opened and during a recording.
    ///
    /// - Parameter settings: The person's settings.
    private func controlsShownRow(_ settings: NopeSettings) -> some View {
        Button {
            opensControlsShown = true
            dismiss()
        } label: {
            HStack(spacing: NopeSpace.xs) {
                LabeledContent {
                    ManualControlsSettingsText.summary(hidden: settings.hiddenManualControls)
                } label: {
                    ManualControlsSettingsText.controlsShown
                }
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityIdentifier("manualTools.controlsShown")
    }

    /// The Light Meter row (issue #184): pushes the Light Meter page inside this sheet.
    private var lightMeterRow: some View {
        NavigationLink {
            // A destination doesn't inherit the sheet's Done from the root (decision 128).
            LightMeterSheet(model: model)
                .environment(\.closeSheet, dismiss)
                // A pushed page keeps the inline title (issue #285).
                .environment(\.isPushedPage, true)
        } label: {
            LightMeterText.title
        }
        .accessibilityIdentifier("manualTools.lightMeter")
    }

    /// The AE-L and AF-L switches. A switch the lens can't lock now is disabled, with its name in
    /// the disabled color (``SwiftUICore/View/nopeRowLabel(enabledStyle:)``; issue #142).
    private var locksSection: some View {
        Section {
            if manual.capabilities.supportsExposureLock {
                Toggle(isOn: Binding(get: { manual.settings.exposureLocked }, set: { send(.setExposureLock($0)) })) {
                    Text("Exposure Lock (AE-L)", bundle: .module, comment: "Switch that locks auto exposure. AE-L is the usual camera abbreviation.")
                        .nopeRowLabel()
                }
                .disabled(!manual.canLockExposure && !manual.settings.exposureLocked)
                .accessibilityIdentifier("manualTools.exposureLock")
            }
            if manual.capabilities.supportsFocusLock {
                Toggle(isOn: Binding(get: { manual.settings.focusLocked }, set: { send(.setFocusLock($0)) })) {
                    Text("Focus Lock (AF-L)", bundle: .module, comment: "Switch that locks autofocus. AF-L is the usual camera abbreviation.")
                        .nopeRowLabel()
                }
                .disabled(!manual.canLockFocus && !manual.settings.focusLocked)
                .accessibilityIdentifier("manualTools.focusLock")
            }
        }
    }
}

/// The words of Manual Tools and of the button that opens it (docs/design/release-1.1-final.md,
/// sections 2B and 16; strings 492, 493, 495, 506 and 507).
enum ManualToolsText {
    /// "Manual Tools": the sheet's title, and the name of the readout row's last button for
    /// VoiceOver, Voice Control and the Large Content Viewer.
    static var title: Text {
        Text("Manual Tools", bundle: .module, comment: "The sheet with the exposure mode, metering, the Light Meter, locks and live aids: its title, and the name of the last button of the manual controls row, which opens it. Replaces \"Pro Tools\". Not the same as \"Manual Controls\", the switch that shows the readouts.")
    }

    /// "Opens Manual Tools.": the VoiceOver hint of the readout row's last button.
    static var buttonHint: Text {
        Text("Opens Manual Tools.", bundle: .module, comment: "VoiceOver hint of the last button of the manual controls row. Manual Tools is the name of the sheet it opens.")
    }

    /// What Voice Control accepts for the readout row's last button: its name, and for this
    /// release its earlier names, "Pro Tools" and "More" (design 16). They are input labels
    /// only and never shown.
    static var inputLabels: [Text] {
        [
            title,
            // manual-check: former name. Heard by Voice Control only, never shown (design 16).
            Text(String(localized: "Manual Tools input label, former name", defaultValue: "Pro Tools", bundle: .module, comment: "Voice Control input label of the last button of the manual controls row: the sheet's name before 1.1.0. Never shown. Translate as the earlier name was translated.")),
            Text(String(localized: "Manual Tools input label, short name", defaultValue: "More", bundle: .module, comment: "Voice Control input label of the last button of the manual controls row: its short name before 1.1.0. Never shown.")),
        ]
    }

    /// "Set All Controls to Auto": Manual Tools' first button, and the VoiceOver action on each
    /// readout that does the same (decision 113).
    static var setAllAuto: Text {
        Text("Set All Controls to Auto", bundle: .module, comment: "Button in Manual Tools, and a VoiceOver action on each manual readout: returns every manual control to automatic in one tap. Replaces \"All Auto\". Auto is the app's word for a control the camera sets.")
    }

    /// The footer under Set All Controls to Auto: everything it does. It names every part of
    /// `ManualSettings.automatic` that the action sets; `ReadoutWidthTests` checks that.
    static var setAllAutoFooter: Text {
        Text(setAllAutoFooterText)
    }

    /// The footer under Set All Controls to Auto, as a string.
    static var setAllAutoFooterText: String {
        String(localized: "Every manual control goes back to Auto, both locks turn off and Metering goes back to its default. Manual Controls stay on.", bundle: .module, comment: "Footer under \"Set All Controls to Auto\" in Manual Tools: everything the button does. Manual Controls is the name of a setting; Metering and Auto are names on the screen.")
    }

    /// The footer while Set All Controls to Auto is disabled because there is nothing to set.
    static var everythingOnAuto: Text {
        Text("Every manual control is on Auto.", bundle: .module, comment: "Footer under \"Set All Controls to Auto\" in Manual Tools while it is disabled because every control is already automatic.")
    }
}

/// Pushes the pages of the live aids' choices, when Manual Tools has the settings that show them.
private struct LiveAidPagesModifier: ViewModifier {
    /// Which page is shown.
    let pages: Binding<LiveAidPages>

    /// The settings, or `nil` when the sheet shows no live aids.
    let settings: NopeSettings?

    /// The content, with the pages while there are settings.
    ///
    /// - Parameter content: The sheet's form.
    func body(content: Content) -> some View {
        if let settings {
            content.liveAidPages(pages, settings: settings)
        } else {
            content
        }
    }
}
