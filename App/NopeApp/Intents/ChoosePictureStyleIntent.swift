import AppIntents
import Foundation
import NopeCore

/// "Choose LUT" for Siri and the Shortcuts app (issue #362, plan 4.4): chooses one of
/// the person's enabled picture styles, or None, for the photos, as the picker in
/// Settings › LUTs and the swipe on the camera do.
///
/// It holds no rules (AGENTS.md, "Siri and Shortcuts"): it calls
/// ``NopeSettings/setChosenPictureStyle(_:)``, and the camera applies the style only while it is
/// enabled. It changes only the stored setting, so it runs without opening the app. No action
/// imports a file. It has no Siri phrase: every App Shortcut slot is used (`NopeShortcuts`).
struct ChoosePictureStyleIntent: AppIntent {
    /// The action's name in the Shortcuts app.
    static let title = LocalizedStringResource(
        "Choose LUT", comment: "The name of nope.'s action that chooses a LUT (a color look the person added) for the photos, in the Shortcuts app.")

    /// What the action does, in the Shortcuts app.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Chooses one of your LUTs for nope.'s photos, or none. Needs Assistant Access, in nope. › Settings › Privacy.",
            comment: "Describes nope.'s Choose LUT action in the Shortcuts app. The LUT is used for the HEIF and JPEG copies, and stored as settings in the RAW file. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera. Draft wording: the maintainer approved it with \"picture style\" in place of \"LUT\" on 2026-12-23."))

    /// The style; none chooses no style.
    @Parameter(
        title: LocalizedStringResource(
            "LUT", comment: "A setting of nope.'s Choose LUT action: which LUT to use. Empty means none."))
    var style: PictureStyleEntity?

    /// The person's settings, the same object the camera screen shows.
    @Dependency private var settings: NopeSettings

    /// The person's styles, the same object Settings shows.
    @Dependency private var styles: PictureStyles

    /// Every gated action needs an unlocked device (issue #82).
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    /// The Assistant Access check (issue #82).
    @Dependency private var gate: AssistantGate

    /// How the action reads in the Shortcuts editor.
    static var parameterSummary: some ParameterSummary {
        Summary("Use \(\.$style)")
    }

    /// Chooses the style and says the result.
    ///
    /// - Returns: The outcome, said by Siri or shown by Shortcuts.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Styles that couldn't be read when the app started, as while the device was locked,
        // are read now: the action runs on an unlocked device.
        styles.reloadIfNeeded()
        let chosen = style.map { PictureStyleID(rawValue: $0.id) }
        // The name shown is the entity's: the person's own text.
        let name = style.map { String(localized: $0.name) }
        let answer = try await gate.answer(
            .choosePictureStyle, question: AssistantQuestions.pictureStyle(named: name), intent: self, opensApp: false
        ) {
            if let chosen, styles.library.style(chosen)?.isEnabled != true {
                return AssistantAnswer(
                    LocalizedStringResource(
                        "That LUT was deleted or turned off.",
                        comment: "Siri's answer when the chosen LUT was deleted or turned off in nope.'s Settings."))
            }
            settings.setChosenPictureStyle(chosen)
            // With only the RAW saved, no style is used unless LUT in RAW Files is on; the
            // RAW file then holds the style as settings and Photos shows none: say which (issue #362).
            if chosen != nil, !settings.savesDevelopedFormat {
                guard settings.save.storesPictureStyleInRAW else {
                    return AssistantAnswer(
                        LocalizedStringResource(
                            "Only RAW is saved, so photos don't get the LUT. Add HEIF or JPEG in Formats, or turn on LUT in RAW Files.",
                            comment: "Siri's answer after nope. chose a LUT while only the RAW file is saved and LUT in RAW Files, a switch in Settings, is off: no saved file would have a LUT, so none is used. RAW, HEIF and JPEG are file format names; Formats is the name of the formats list in Settings. Must not claim more than the English. Draft wording for the Honesty review: LUT for picture style, and \"photos don't get the LUT\", because video can still get it, are new since the maintainer approved it."))
                }
                return AssistantAnswer(
                    LocalizedStringResource(
                        "Only RAW is saved. The LUT is stored in the RAW file for RAW editors that read Adobe settings. Photos shows the RAW without the LUT.",
                        comment: "Siri's answer after nope. chose a LUT while only the RAW file is saved: the LUT is written into the RAW file as settings that RAW editors which read Adobe settings apply; the Photos app shows the file without it. RAW is a file format name; Photos is the system photo library app; Adobe is a company name. Must not claim more than the English. Draft wording: the maintainer approved it with \"picture style\" in place of \"LUT\" on 2026-12-22."))
            }
            return AssistantAnswer(
                chosen == nil
                    ? LocalizedStringResource("No LUT is used now.", comment: "Siri's answer after nope. chose no LUT.")
                    : LocalizedStringResource("The LUT is set.", comment: "Siri's answer after nope. chose a LUT."))
        }
        return .result(dialog: IntentDialog(answer.sentence))
    }
}

/// A picture style as the Shortcuts app shows and picks it.
struct PictureStyleEntity: AppEntity {
    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource(
            "LUT", comment: "A setting of nope.'s Choose LUT action: which LUT to use. Empty means none."))

    /// Finds styles by identifier and lists them.
    static let defaultQuery = PictureStyleQuery()

    /// The style's identifier.
    let id: UUID

    /// The name the person gave.
    let name: LocalizedStringResource

    /// How the style is shown in Shortcuts.
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: name)
    }

    /// A style.
    ///
    /// - Parameter style: The style.
    init(_ style: PictureStyle) {
        id = style.id.rawValue
        // The person's own text: shown as typed, never looked up in a string catalog.
        var interpolation = String.LocalizationValue.StringInterpolation(literalCapacity: 0, interpolationCount: 1)
        interpolation.appendInterpolation(style.name)
        name = LocalizedStringResource(String.LocalizationValue(stringInterpolation: interpolation))
    }
}

/// The styles Shortcuts can pick: the enabled ones, in library order, only while Assistant
/// Access is on (``AssistantAccess/offeredPictureStyles(_:)``): a style's name is the person's
/// own text.
struct PictureStyleQuery: EntityQuery {
    /// The person's styles.
    @Dependency private var styles: PictureStyles

    /// The Assistant Access check.
    @Dependency private var gate: AssistantGate

    /// The styles with these identifiers that are still offered.
    ///
    /// - Parameter identifiers: Identifiers from ``PictureStyleEntity/id``.
    /// - Returns: The styles found.
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [PictureStyleEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    /// Every style offered, for the picker.
    ///
    /// - Returns: The enabled styles while Assistant Access is on.
    @MainActor
    func suggestedEntities() async throws -> [PictureStyleEntity] {
        all()
    }

    /// The styles assistants may see.
    @MainActor
    private func all() -> [PictureStyleEntity] {
        styles.reloadIfNeeded()
        return gate.access.offeredPictureStyles(styles.library).map(PictureStyleEntity.init)
    }
}
