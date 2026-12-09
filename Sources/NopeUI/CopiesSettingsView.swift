import NopeCore
import SwiftUI

/// HEIF and JPEG Copies: the look and the file options of the copies developed from the RAW, on
/// one page (`docs/design/BUILD-SPEC.md`, 3.10; it replaces the Look and File Options pages).
///
/// Sections, in order: a line saying no copy is saved, while none is; Look (Standard, Flat, each
/// with its sentence, a ``SettingsChoiceGroup``); Files (HEIF Compression, HEIF Bit Depth, JPEG
/// Compression, Color Space and Copy Size, each a ``SettingsChoiceRow`` menu with its explanation,
/// its choices highest quality first: ``compressionChoices``, ``bitDepthChoices``; issue #241); Restore Defaults, while a file
/// option is changed, with the footer that the RAW is never changed. Every control stays
/// enabled with RAW only, so the copies can be set up before one is turned on in Formats. The
/// Settings row is always shown. The rules and values are in `NopeSettings` and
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
                        comment: "First row of the HEIF and JPEG Copies page while only RAW is saved. Formats is the name of the Settings page where the formats are chosen. HEIF, JPEG and RAW are file format names.")
                        .accessibilityIdentifier("settings.copies.notSaved")
                }
            }
            lookSection
            filesSection
            restoreSection
        }
        .navigationTitle(Text(SettingsText.copies))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .copies))
    }

    /// Standard and Flat, each with its sentence.
    private var lookSection: some View {
        Section {
            SettingsChoiceGroup(
                title: Text("HEIF and JPEG Look", bundle: .module, comment: "Picker label: how the HEIF and JPEG copies are developed from the RAW. HEIF and JPEG are file format names."),
                selection: Binding(get: { settings.developedLook }, set: { settings.setDevelopedLook($0) }),
                choices: DevelopedLook.allCases
            ) { look in
                SettingLabel(title: Self.title(of: look), explanation: Self.explanation(of: look))
            }
            .accessibilityIdentifier(SettingsID.copiesLook.rawValue)
        } header: {
            Text(SettingsText.look)
        } footer: {
            // Under the choices, each a row of its own (`docs/design/manual-1.1.md`, 20.4).
            LearnMoreLink(screen: SettingsID.copiesLook.rawValue)
        }
        // The scroll identity only: an identifier on the section would replace the link's own.
        .id(SettingsID.copiesLook)
    }

    /// The five file options.
    private var filesSection: some View {
        Section {
            qualityRow(for: .heif)
                .settingsContainerRow(.heifCompression)
            SettingsChoiceRow(
                title: SettingsText.heifBitDepth,
                selection: Binding(
                    get: { settings.fileOptions.heifBitDepth },
                    set: { depth in update { $0.heifBitDepth = depth } }),
                choices: Self.bitDepthChoices,
                details: [
                    LocalizedStringResource(
                        "10-bit keeps smoother gradients. 8-bit files are smaller.", bundle: SettingsText.bundle,
                        comment: "Explains the HEIF bit depth picker.")
                ],
                menuName: Self.string(of:)
            )
            .settingsContainerRow(.heifBitDepth)
            qualityRow(for: .jpeg)
                .settingsContainerRow(.jpegCompression)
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
            Text("Files", bundle: .module, comment: "Section header on the HEIF and JPEG Copies page, above the compression, bit depth, color space and size of the copies.")
        }
    }

    /// Restore Defaults, while a file option is changed, and the footer.
    private var restoreSection: some View {
        Section {
            if !settings.fileOptions.isDefault {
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
                comment: "Footer under the look picker. RAW, HEIF and JPEG are file format names. Must not claim more than the English.")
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

    /// The compression menu for HEIF or JPEG.
    ///
    /// - Parameter format: ``PhotoFormat/heif`` or ``PhotoFormat/jpeg``.
    private func qualityRow(for format: PhotoFormat) -> some View {
        SettingsChoiceRow(
            title: format == .heif ? SettingsText.heifCompression : SettingsText.jpegCompression,
            selection: Binding(
                get: { settings.fileOptions.quality(for: format) },
                set: { quality in
                    update { options in
                        if format == .heif { options.heifQuality = quality } else { options.jpegQuality = quality }
                    }
                }),
            choices: Self.compressionChoices,
            details: [
                LocalizedStringResource(
                    "Lower quality makes smaller files, with visible compression in fine detail.", bundle: SettingsText.bundle,
                    comment: "Explains the compression pickers.")
            ],
            menuName: Self.string(of:))
    }

    /// The compression choices in the order the menus show them (issue #241; decision 127):
    /// Maximum, High and Medium Quality, highest first; then System Default, set apart by a
    /// divider. The app passes no quality for System Default and Apple does not publish the level
    /// the encoder then chooses, so it is not placed on the scale. Only the order shown changes:
    /// the cases of `CompressionQuality`, the stored values and the defaults (HEIF: System
    /// Default; JPEG: Maximum Quality) are as before.
    static let compressionChoices: [[CompressionQuality]] = [[.maximum, .high, .medium], [.systemDefault]]

    /// The HEIF bit depths in the order the menu shows them, highest first (issue #241): 10-bit,
    /// then 8-bit. The default stays 10-bit.
    static let bitDepthChoices: [[HEIFBitDepth]] = [[.ten, .eight]]

    /// The color spaces in the order the menu shows them: Display P3, then sRGB, unchanged
    /// (issue #241's inventory: a choice of kind, already widest first).
    static let colorSpaceChoices: [[OutputColorSpace]] = [[.displayP3, .sRGB]]

    /// The copy sizes in the order the menu shows them: Full, Half, then Quarter Size, unchanged
    /// (issue #241's inventory: already largest first).
    static let sizeChoices: [[OutputSize]] = [[.full, .half, .quarter]]

    /// The Settings row: the look while a copy is saved, "Not Saved" otherwise.
    ///
    /// - Parameter settings: The settings.
    /// - Returns: The value text.
    static func summary(of settings: NopeSettings) -> Text {
        if settings.savesDevelopedFormat {
            title(of: settings.developedLook)
        } else {
            Text("Not Saved", bundle: .module, comment: "Value of the HEIF and JPEG Copies row in Settings: only RAW is saved, so no copy is made.")
        }
    }

    /// A look's name.
    ///
    /// - Parameter look: The look.
    /// - Returns: "Standard" or "Flat".
    static func title(of look: DevelopedLook) -> Text {
        switch look {
        case .standard: Text("Standard", bundle: .module, comment: "Developed look: normal-looking HEIF and JPEG.")
        case .flat: Text("Flat", bundle: .module, comment: "Developed look: no contrast curve, closest to the sensor.")
        }
    }

    /// What a look does, in one line.
    ///
    /// - Parameter look: The look.
    /// - Returns: The explanation, from `Honesty.xcstrings`.
    static func explanation(of look: DevelopedLook) -> Text {
        switch look {
        case .standard:
            Text(
                "One overall tone curve, so the photo looks normal.", tableName: "Honesty", bundle: .module,
                comment: "Explains the Standard look: a single global tone curve, nothing local. Must not claim more than the English.")
        case .flat:
            Text(
                "No contrast curve: closest to the sensor, so it looks flat and low in contrast.", tableName: "Honesty", bundle: .module,
                comment: "Explains the Flat look. Must not claim more than the English.")
        }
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

    /// A compression's name.
    ///
    /// - Parameter quality: The compression.
    /// - Returns: Its localized name.
    static func title(of quality: CompressionQuality) -> Text {
        Text(verbatim: string(of: quality))
    }

    /// A compression's name as plain text, as the system menu takes it.
    ///
    /// - Parameter quality: The compression.
    /// - Returns: Its localized name.
    static func string(of quality: CompressionQuality) -> String {
        switch quality {
        case .systemDefault: String(localized: "System Default", bundle: .module, comment: "Compression choice: the system encoder's own quality.")
        case .maximum: String(localized: "Maximum Quality", bundle: .module, comment: "Compression choice: the highest quality and largest files.")
        case .high: String(localized: "High Quality", bundle: .module, comment: "Compression choice: high quality, smaller files than maximum.")
        case .medium: String(localized: "Medium Quality", bundle: .module, comment: "Compression choice: medium quality, smaller files.")
        }
    }

    /// A bit depth's name.
    ///
    /// - Parameter depth: The bit depth.
    /// - Returns: "10-bit" or "8-bit", localized.
    static func title(of depth: HEIFBitDepth) -> Text {
        Text(verbatim: string(of: depth))
    }

    /// A bit depth's name as plain text, as the system menu takes it.
    ///
    /// - Parameter depth: The bit depth.
    /// - Returns: "10-bit" or "8-bit", localized.
    static func string(of depth: HEIFBitDepth) -> String {
        switch depth {
        case .ten: String(localized: "10-bit", bundle: .module, comment: "HEIF bit depth choice: 10 bits per color channel.")
        case .eight: String(localized: "8-bit", bundle: .module, comment: "HEIF bit depth choice: 8 bits per color channel.")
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
