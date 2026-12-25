import NopeCore
import SwiftUI

/// Chooses the formats each photo is saved in: a native checkmark list.
///
/// At least one format stays selected: `NopeSettings/canTurnOff(_:deviceSupportsBayerRAW:)`
/// disables the last one. On a device without Bayer RAW the RAW row stays visible, unavailable,
/// and says why. The camera's format status shows the same list between an explanation of the
/// next photo and its links (``FormatDetailsSheet``) for a lens with RAW; for a lens without RAW
/// that sheet shows its one processed file instead, read-only.
struct FormatsSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Whether any camera on the device gives Bayer RAW.
    let deviceSupportsBayerRAW: Bool

    /// Sections shown above the formats, or `nil`.
    let explanation: AnyView?

    /// Sections shown below the formats, or `nil`.
    let footer: AnyView?

    /// Whether the Paired with RAW page is shown.
    @State private var showsPairing = false

    /// Creates the formats list.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    ///   - explanation: Sections shown above the formats, or `nil`.
    ///   - footer: Sections shown below the formats, or `nil`.
    init(
        settings: NopeSettings, deviceSupportsBayerRAW: Bool,
        explanation: AnyView? = nil, footer: AnyView? = nil
    ) {
        self.settings = settings
        self.deviceSupportsBayerRAW = deviceSupportsBayerRAW
        self.explanation = explanation
        self.footer = footer
    }

    /// The list of formats.
    var body: some View {
        NopeForm {
            if let explanation {
                explanation
            }
            Section {
                ForEach(PhotoFormat.allCases, id: \.self) { format in
                    row(for: format)
                }
            } header: {
                Text("Save Each Photo As", bundle: .module, comment: "Section header above the list of file formats.")
            } footer: {
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    Text("At least one format is required.", bundle: .module, comment: "Explains why the last selected format can't be turned off.")
                    let notes = Self.rawNotes(deviceSupportsBayerRAW: deviceSupportsBayerRAW)
                    ForEach(notes.indices, id: \.self) { notes[$0] }
                }
            }
            if settings.offersRAWPairingChoice(deviceSupportsBayerRAW: deviceSupportsBayerRAW) {
                Section {
                    pairingPicker
                } footer: {
                    // Under the row, as the row is a link of its own (`docs/design/manual-1.1.md`,
                    // 20.4).
                    LearnMoreLink(screen: SettingsID.pairedWithRAW.rawValue)
                }
            }
            if let footer {
                footer
            }
        }
        .sheetTitle(Text("Formats", bundle: .module, comment: "Settings row and screen title: the file formats each photo is saved in."))
        .settingsChoicePage(
            isPresented: $showsPairing, title: Self.pairingTitle, selection: pairing, choices: [settings.rawPairingChoices],
            name: Self.name(of:), notes: [Self.pairingExplanation])
    }

    /// What to know about the RAW, under the list: why it can look brighter than the copies of the
    /// same shot and what the app leaves alone, or that the device has none. The copies have no tone
    /// curve and no lens correction (`DevelopmentConfig.options`) and are saved at maximum quality
    /// (`FilesConfig.copyQuality`); an app that shows a RAW adds its own.
    ///
    /// - Parameter deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    /// - Returns: The notes, one paragraph each.
    static func rawNotes(deviceSupportsBayerRAW: Bool) -> [Text] {
        guard deviceSupportsBayerRAW else {
            return [
                Text(
                    "This device's cameras don't provide unprocessed RAW.", tableName: "Honesty", bundle: .module,
                    comment: "Explains why the RAW format can't be chosen on this device. RAW is a file format name. Honesty wording: a fluent speaker must review every translation before release.")
            ]
        }
        return [
            Text(
                "A RAW can look brighter than its HEIF and JPEG copies, though the exposure is the same. Photos and other apps add contrast to a RAW, and can correct its darker corners, when they show it.",
                tableName: "Honesty", bundle: .module,
                comment: "Explains, under the file formats, why the RAW and the copies of one shot can differ in brightness. RAW, HEIF and JPEG are file format names; Photos is the system photo library app. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release."),
            Text(
                "For a clean start to your edit, the app leaves the RAW data unmodified and saves the copies at maximum quality. It adds no contrast, noise reduction or sharpening to them, unless you choose a picture style.",
                tableName: "Honesty", bundle: .module,
                comment: "Under the file formats, after the note on why a RAW can look brighter than its copies: what the app does not add to the files. The copies are the HEIF and JPEG developed from the RAW. RAW, HEIF and JPEG are file format names. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release."),
        ]
    }

    /// Which copy, if any, is saved as one photo with the RAW (issues #50 and #362): a choice row
    /// that pushes its page (issue #220). A page, not a menu: an open menu is drawn by the system
    /// outside the app's views, where Night Mode's red filter can't reach it, and the menu picker
    /// failed the Night Mode color tests.
    private var pairingPicker: some View {
        SettingsChoiceRow(
            title: Self.pairingTitle, selection: pairing, choices: [settings.rawPairingChoices], details: [Self.pairingExplanation],
            page: .pushedByForm(isPresented: $showsPairing), name: Self.name(of:)
        )
        .settingsRow(.pairedWithRAW)
    }

    /// The pairing in use.
    private var pairing: Binding<RAWPairing> {
        Binding(get: { settings.rawPairing }, set: { settings.setRAWPairing($0) })
    }

    /// "Paired with RAW".
    static let pairingTitle = LocalizedStringResource(
        "Paired with RAW", bundle: SettingsText.bundle,
        comment: "Picker: which processed copy (HEIF or JPEG), if any, is saved together with the RAW as one photo. RAW is a file format name.")

    /// What each choice puts in Photos.
    static var pairingExplanation: Text {
        Text(
            "None: each file is a separate photo. HEIF or JPEG: that copy and the RAW are one photo, and Photos shows the copy.",
            bundle: .module,
            comment: "Explains the choices of Paired with RAW: None, HEIF or JPEG. A copy is the HEIF or JPEG developed from the RAW. Photos is the system photo library app. RAW is a file format name.")
    }

    /// A pairing's name: "None", or the paired copy's format, the same in every language.
    ///
    /// - Parameter pairing: The pairing.
    /// - Returns: The name.
    static func name(of pairing: RAWPairing) -> Text {
        guard let format = pairing.format else {
            return Text(
                LocalizedStringResource(
                    "Paired with RAW: none", defaultValue: "None", bundle: SettingsText.bundle,
                    comment: "A choice of Paired with RAW: no copy is saved together with the RAW, so each file is a separate photo."))
        }
        return Text(verbatim: name(of: format))
    }

    /// One format's row: its name, a checkmark when selected, and why it's unavailable.
    ///
    /// - Parameter format: The format.
    private func row(for format: PhotoFormat) -> some View {
        let isAvailable = NopeSettings.isAvailable(format, deviceSupportsBayerRAW: deviceSupportsBayerRAW)
        let isSelected = settings.selectedFormats(deviceSupportsBayerRAW: deviceSupportsBayerRAW).contains(format)
        return Button {
            settings.setFormat(format, isSelected: !isSelected)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                    // Disabled (not on this device, or the last format, which can't be turned
                    // off), the name takes the disabled color; the caption is the reason and
                    // keeps the secondary color (issue #142).
                    Text(verbatim: Self.name(of: format))
                        .nopeRowLabel()
                    if let caption = caption(for: format, isAvailable: isAvailable) {
                        caption
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .nopeRowLabel(enabledStyle: AnyShapeStyle(.tint))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        // Not `.plain`, which fades a disabled row: the disabled color replaces that.
        .buttonStyle(NopeRowButtonStyle())
        .disabled(!isAvailable || (isSelected && !settings.canTurnOff(format, deviceSupportsBayerRAW: deviceSupportsBayerRAW)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Why a format's row is unavailable, or `nil`.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - isAvailable: Whether the device can save the format.
    /// - Returns: "Not available on this device", or `nil`.
    private func caption(for format: PhotoFormat, isAvailable: Bool) -> Text? {
        guard format == .raw, !isAvailable else { return nil }
        return Text("Not available on this device", bundle: .module, comment: "Shown under the RAW format on a device without RAW.")
    }

    /// The format's name. Format names are the same in every language, so they aren't
    /// translated.
    ///
    /// - Parameter format: A format.
    /// - Returns: "RAW (DNG)", "HEIF" or "JPEG".
    static func name(of format: PhotoFormat) -> String {
        switch format {
        case .raw: "RAW (DNG)"
        case .heif: "HEIF"
        case .jpeg: "JPEG"
        }
    }

    /// The selected formats as a short list for the settings row, such as "RAW (DNG) and HEIF",
    /// using the system list format for the current language.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - deviceSupportsBayerRAW: Whether RAW can be chosen on this device.
    /// - Returns: The available selected formats, in display order.
    static func summary(of settings: NopeSettings, deviceSupportsBayerRAW: Bool) -> String {
        settings.selectedFormats(deviceSupportsBayerRAW: deviceSupportsBayerRAW)
            .map(name(of:))
            .formatted(.list(type: .and))
    }
}
