import NopeCore
import SwiftUI

/// A persistent warning about what the photo is, such as "Storage Low" (issue #68, "Feedback
/// tiers"): a status chip with the severity's mark and a few words that stays until the cause
/// goes away, even in clean view (issue #221, form 1, the status chip; release-1.1-final.md, 3.3).
/// Tapping it shows the explanation, with Learn More.
///
/// The no-RAW fallback is not in this list: the format status shows the "Processed" marker
/// (``FormatChip``).
struct CameraWarning: Identifiable {
    /// A stable identifier, such as "signing".
    let id: String

    /// The chip's words, such as "Not Signed".
    let title: String

    /// What it means, in one or two sentences. VoiceOver reads it as the chip's value.
    let explanation: String

    /// The severity: ``NoticeSeverity/warning`` for every chip today, each a condition that may
    /// matter for the coming photos (NOTICES.md, need A).
    let severity: NoticeSeverity

    /// Creates a warning.
    ///
    /// - Parameters:
    ///   - id: A stable identifier.
    ///   - title: The chip's words.
    ///   - explanation: What it means.
    ///   - severity: The severity. Defaults to a warning.
    init(id: String, title: String, explanation: String, severity: NoticeSeverity = .warning) {
        self.id = id
        self.title = title
        self.explanation = explanation
        self.severity = severity
    }
}

/// The registry of warning chips: each cause adds one function here that returns its warning,
/// or `nil` when it doesn't apply.
@MainActor
enum CameraWarnings {
    /// Every warning builder, in display order. Add a cause's builder here.
    static let builders: [@MainActor (CameraControlContext, SignatureStatus?) -> CameraWarning?] = [
        signing,
        photoDrive,
        storage,
        battery,
        lightUnavailable,
        location,
    ]

    /// The warnings that apply now, in display order.
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: The signature of the last photo saved this session, or `nil`.
    static func current(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> [CameraWarning] {
        builders.compactMap { $0(context, lastSignature) }
    }

    /// "Light Unavailable" while the system refuses the light the person turned on, or turned it
    /// off, for example because the device is too warm (issue #38).
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: Not used.
    static func lightUnavailable(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> CameraWarning? {
        guard context.model.light.torch == .unavailable else { return nil }
        return CameraWarning(
            id: "light",
            title: String(localized: "Light Unavailable", bundle: .module, comment: "Warning chip on the camera: the light (torch) the person turned on is off because the system didn't allow it."),
            explanation: String(
                localized: "The light is off: the system didn't allow it, for example because the device is too warm. Turn Light off and on again in Q to try again, or choose a lower brightness.",
                bundle: .module,
                comment: "Explains the Light Unavailable warning. Light is the name of a camera control; Q is the letter on the Quick Menu button beside the shutter: keep \"Q\" unchanged. Replaces the sentence that named Quick Controls."))
    }

    /// "Not Signed" after the last photo couldn't be signed while signing is on. A missing
    /// signature is always stated, never hidden (issue #1).
    ///
    /// Signing is off by default (issue #80), so signing that is off is not a warning: the
    /// message after each save says "Saved. Not signed: signing is off in Settings.", and the
    /// photo's details say it isn't signed.
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: The signature of the last photo saved this session, or `nil`.
    static func signing(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> CameraWarning? {
        guard context.settings.signsPhotos, case .unsigned(let reason) = lastSignature, reason != .turnedOff else {
            return nil
        }
        let explanation = CaptureMessages.message(for: .unsigned(reason))
        return CameraWarning(
            id: "signing",
            title: String(localized: "Not Signed", table: "Honesty", bundle: .module, comment: "Warning chip on the camera: photos are saved without a Content Credentials signature. Honesty wording: never imply photos are signed."),
            explanation: explanation)
    }
}

extension CameraWarnings {
    /// "Not recognized" after a file was saved that holds an entry the app doesn't recognize, the
    /// first time the entry's name is seen (the maintainer's decisions of 2026-12-30). It stays
    /// until the next save, so nothing disappears on a timer.
    ///
    /// - Parameter note: The note of the last save, or `nil`.
    /// - Returns: The chip, or `nil` without a note.
    static func unrecognizedEntries(note: String?) -> CameraWarning? {
        guard let note else { return nil }
        return CameraWarning(
            id: "unrecognized",
            title: String(localized: "Not recognized", table: "Honesty", bundle: .module, comment: "Every Tag page of What's in This Photo and What's in This Video: the app doesn't recognize this entry of the file; it was saved as iOS wrote it. Must not claim more than the English. Approved by the maintainer, 2026-12-30."),
            explanation: note, severity: .information)
    }

    /// "Location On" while the Location switch is on (issue #43), so a photo's location is
    /// never added without the person seeing it on the camera.
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: Unused.
    static func location(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> CameraWarning? {
        guard context.settings.metadata.isOn(.location) else { return nil }
        let explanation: String
        if context.model.location?.access.isAllowed == true {
            explanation = String(
                localized: "New photos and videos include where they were taken: latitude, longitude and altitude. You can turn Location off under Details in Each File in Settings.",
                table: "Honesty", bundle: .module,
                comment: "Explanation of the Location On chip on the camera: new photos include their location. Details in Each File is the name of the app's own settings page; use its translation. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-23.")
        } else {
            explanation = String(
                localized: "Location is on, but location access is off, so photos and videos are saved without a location.", table: "Honesty",
                bundle: .module,
                comment: "Explanation of the Location On chip when the person turned Location on but location access is off in the system settings. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
        }
        return CameraWarning(
            id: "location",
            title: String(localized: "Location On", table: "Honesty", bundle: .module, comment: "Warning chip on the camera: new photos include where they were taken."),
            explanation: explanation)
    }
}

/// A warning chip on the camera: the warning drawn as the status chip (``NoticeChip``), 28
/// points high in a 44-point target at the top of the picture, the severity's mark and the title
/// on the backing. Tapping it shows the explanation in a popover with Learn More (Help's topic
/// `warnings`); VoiceOver reads the severity's word and the title as its name and the explanation
/// as its value without opening it.
struct WarningChip: View {
    /// The warning.
    let warning: CameraWarning

    /// Creates the chip.
    ///
    /// - Parameter warning: The warning.
    init(warning: CameraWarning) {
        self.warning = warning
    }

    /// The chip.
    var body: some View {
        NoticeChip(
            severity: warning.severity, title: warning.title, sentence: warning.explanation,
            // Help's topic `warnings` (docs/design/manual-1.1.md, 20.4).
            learnMore: HelpScreen.warning.rawValue)
        .accessibilityIdentifier("warningChip.\(warning.id)")
    }
}

/// The look of the viewer's warning chip (the Last Photo viewer's "Photo Not Saved", which group
/// VW moves to a camera banner): the pill font in white on ``NopeMaterial/backing``, with an amber
/// outline (``NopeSize/warningOutline``), ``NopeSize/pill`` high in a 44-point target, and the
/// shared press effect. Night mode draws the outline and the triangle in its red. In a theme
/// other than Standard the chip is a filled warning mark: amber with black words and an outline
/// in the theme's text color (``WarningFilled``; docs/design/release-1.1.md, 13.11).
struct WarningChipStyle: ButtonStyle {
    /// Whether night mode is on, for the outline's red.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the style. It holds no state.
    init() {}

    /// The styled chip.
    ///
    /// - Parameter configuration: The label and press state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NopeFont.pill)
            .padding(.leading, NopeSpace.xs)
            .padding(.trailing, NopeSpace.s)
            .frame(minHeight: NopeSize.pill)
            .warningFilled(
                in: Capsule(),
                standard: NopeControlAppearance(
                    fill: .material(.backing), label: NopeColor.label, secondaryLabel: NopeColor.label,
                    outline: isNightMode ? NopeColor.nightInk : NopeColor.warning, outlineWidth: NopeSize.warningOutline))
            .nopeHitTarget()
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}
