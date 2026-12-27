import NopeCore
import SwiftUI

/// HEIF and JPEG Copies: how the copies are developed from the RAW and their file options, on one
/// page (`docs/design/BUILD-SPEC.md`, 3.10; it replaces the Look and File Options pages).
///
/// Sections, in order: a line saying no copy is saved, while none is; Development, a sentence
/// saying the copies have no tone curve (issue #353: the Look setting, Standard or Flat, is
/// removed, decision 206; the curve is the app's `DevelopmentConfig`, 0), with the Lens Correction
/// switch under it (off by default, the maintainer's decision of 2026-12-27;
/// ``CopiesLensCorrection``); Files
/// (Color Space and Copy Size, each a ``SettingsChoiceRow`` menu with its explanation, its choices
/// widest or largest first: ``colorSpaceChoices`` and ``sizeChoices``; issue #241); Restore
/// Defaults, while a file option shown here is changed
/// (``CopiesRestore``), with the footer that the RAW is never changed. There is no compression
/// choice: the copies are always saved at maximum quality (the maintainer's decision of
/// 2026-12-19; the app's `FilesConfig.copyQuality`). There is no bit depth choice either: a HEIF
/// copy is always 10-bit (the maintainer's decision of 2026-12-22; `FilesConfig.heifBitDepth`).
/// Every control stays enabled with RAW only, so the copies can be set up before one is turned on
/// in Formats. The Settings row is always shown. The rules and values are in `NopeSettings` and
/// `DevelopedFileOptions`; this view only shows them.
struct CopiesSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Where Settings is, to scroll to a row search opened, or `nil`.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// Creates the page.
    ///
    /// - Parameter settings: The settings to show and change.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The form.
    var body: some View {
        NopeForm {
            if !settings.savesDevelopedFormat {
                Section {
                    // A plain text row, as the notes on the other pages: with the info symbol
                    // of the drawing (a Label), the audit reported the sentence as clipped,
                    // though it showed in full.
                    Text(
                        "No HEIF or JPEG copy is saved now. Turn one on in Formats.", bundle: .module,
                        comment: "First row of the HEIF and JPEG Copies page while only RAW is saved. Formats is the name of the Settings page where the formats are chosen; use its translation. HEIF, JPEG and RAW are file format names.")
                        .accessibilityIdentifier("settings.copies.notSaved")
                }
            }
            developmentSection
            filesSection
            restoreSection
        }
        .navigationTitle(Text(SettingsText.copies))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .copies))
    }

    /// What the development does, in one sentence: there is no choice to make.
    private var developmentSection: some View {
        Section {
            Self.developmentText
                .accessibilityIdentifier(SettingsID.copiesDevelopment.rawValue)
            // Honesty: lens correction is processing, so it is the person's choice, off until
            // they turn it on, and the row says so. Only the copies get it; the RAW is unchanged.
            ExplainedToggle(
                isOn: Binding(
                    get: { CopiesLensCorrection.isOn(in: settings.fileOptions) },
                    set: { isOn in settings.setFileOptions(CopiesLensCorrection.setting(isOn, in: settings.fileOptions)) }),
                title: Text(SettingsText.copiesLensCorrection),
                explanation: Self.lensCorrectionText)
            // With Learn More under it: the switch has a Help topic of its own.
            .settingsRow(.copiesLensCorrection, learnMore: SettingsID.copiesLensCorrection.rawValue)
        } header: {
            Text(SettingsText.development)
        } footer: {
            // Under the sentence, a row of its own (`docs/design/manual-1.1.md`, 20.4).
            LearnMoreLink(screen: SettingsID.copiesDevelopment.rawValue)
        }
        // The scroll identity only: an identifier on the section would replace the link's own.
        .id(SettingsID.copiesDevelopment)
    }

    /// The Development sentence, from `Honesty.xcstrings`: it rests on the app's tone curve amount,
    /// 0 (`DevelopmentConfig.options.toneCurveAmount`, pinned by `AppConfigurationTests`).
    static let developmentText = Text(
        "Copies have no tone curve: closest to the sensor, so they look flat and low in contrast. Edit them to taste.",
        tableName: "Honesty", bundle: .module,
        comment: "The one row under Development on the HEIF and JPEG Copies page: the app develops the HEIF and JPEG copies from the RAW with no tone curve (issue #353). Must not claim more than the English. Approved by the maintainer, 2026-12-21.")

    /// What the Lens Correction switch does, from `Honesty.xcstrings`. It says only what the app
    /// does (it asks the developer to use the camera's data), not how much a copy changes, which
    /// depends on the camera and is not measured.
    static let lensCorrectionText = Text(
        "Develops the copies with the camera's lens correction data, where the camera gives any. This is processing. Off, the copies are developed without it.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Lens Correction switch on the HEIF and JPEG Copies page: when on, the app develops the HEIF and JPEG copies with the lens correction data the camera supplies with the RAW, on cameras that supply it. Must not claim more than the English: it must not say what is corrected or how much. Approved by the maintainer, 2026-12-27.")

    /// The two file options.
    private var filesSection: some View {
        Section {
            SettingsChoiceRow(
                title: SettingsText.colorSpace,
                selection: Binding(
                    get: { settings.fileOptions.colorSpace },
                    set: { space in update { $0.colorSpace = space } }),
                choices: Self.colorSpaceChoices,
                details: [
                    LocalizedStringResource(
                        "Display P3 keeps the camera's colors. sRGB suits sites and screens that show only sRGB; colors outside it are clipped.",
                        bundle: SettingsText.bundle, comment: "Explains the color space picker. Display P3 and sRGB are color space names; keep them unchanged.")
                ],
                menuName: Self.name(of:)
            )
            .settingsContainerRow(.colorSpace)
            SettingsChoiceRow(
                title: SettingsText.copySize,
                selection: Binding(
                    get: { settings.fileOptions.size },
                    set: { size in update { $0.size = size } }),
                choices: Self.sizeChoices,
                details: [
                    LocalizedStringResource(
                        "Smaller copies are quicker to share and take less space. The RAW keeps every pixel.", bundle: SettingsText.bundle,
                        comment: "Explains the copy size picker. RAW is a file format name.")
                ],
                menuName: Self.string(of:)
            )
            .settingsContainerRow(.copySize)
        } header: {
            Text("Files", bundle: .module, comment: "Section header on the HEIF and JPEG Copies page, above the color space and size of the copies.")
        }
    }

    /// Restore Defaults, while a file option is changed, and the footer.
    private var restoreSection: some View {
        Section {
            if CopiesRestore.isOffered(for: settings.fileOptions) {
                Button {
                    settings.setFileOptions(DevelopedFileOptions())
                } label: {
                    Text(SettingsText.restoreDefaults)
                }
                // Primary text: the tinted text of a form button failed the contrast audit on
                // the dark grouped background.
                .foregroundStyle(.primary)
                .settingsRow(.copiesRestoreDefaults)
            }
            // A row rather than a section footer: the accessibility audit reported footers as
            // not following Dynamic Type.
            Text(
                "This changes only the HEIF and JPEG copies. The RAW is never changed.", tableName: "Honesty", bundle: .module,
                comment: "Footer of the HEIF and JPEG Copies page. RAW, HEIF and JPEG are file format names. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
        }
    }

    /// Changes the file options.
    ///
    /// - Parameter change: The change to make.
    private func update(_ change: (inout DevelopedFileOptions) -> Void) {
        var options = settings.fileOptions
        change(&options)
        settings.setFileOptions(options)
    }

    /// The color spaces in the order the menu shows them: Display P3, then sRGB, unchanged
    /// (issue #241's inventory: a choice of kind, already widest first).
    static let colorSpaceChoices: [[OutputColorSpace]] = [[.displayP3, .sRGB]]

    /// The copy sizes in the order the menu shows them: Full, Half, then Quarter Size, unchanged
    /// (issue #241's inventory: already largest first).
    static let sizeChoices: [[OutputSize]] = [[.full, .half, .quarter]]

    /// The Settings row: nothing while a copy is saved (there is no look to name since issue
    /// #353), "Not Saved" otherwise.
    ///
    /// - Parameter settings: The settings.
    /// - Returns: The value text, or `nil`.
    static func summary(of settings: NopeSettings) -> Text? {
        guard !settings.savesDevelopedFormat else { return nil }
        return Text("Not Saved", bundle: .module, comment: "Value of the HEIF and JPEG Copies row in Settings: only RAW is saved, so no copy is made.")
    }

    /// A size's name.
    ///
    /// - Parameter size: The size.
    /// - Returns: Its localized name.
    static func title(of size: OutputSize) -> Text {
        Text(verbatim: string(of: size))
    }

    /// A size's name as plain text, as the system menu takes it.
    ///
    /// - Parameter size: The size.
    /// - Returns: Its localized name.
    static func string(of size: OutputSize) -> String {
        switch size {
        case .full: String(localized: "Full Size", bundle: .module, comment: "Copy size choice: the same width and height as the RAW.")
        case .half: String(localized: "Half Size", bundle: .module, comment: "Copy size choice: half the width and height of the RAW (a quarter of the pixels).")
        case .quarter: String(localized: "Quarter Size", bundle: .module, comment: "Copy size choice: a quarter of the width and height of the RAW.")
        }
    }

    /// A color space's name. Color space names are the same in every language, so they aren't
    /// translated.
    ///
    /// - Parameter space: The color space.
    /// - Returns: "Display P3" or "sRGB".
    static func name(of space: OutputColorSpace) -> String {
        switch space {
        case .displayP3: "Display P3"
        case .sRGB: "sRGB"
        }
    }
}
