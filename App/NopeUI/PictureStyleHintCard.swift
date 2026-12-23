import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Whether a sideways swipe with no picture style turned on shows the hint (plan decision
    /// PS19): the app's configuration. Off by default; Photivra Nope Camera sets it from
    /// `PictureStylesConfig.showsNoStyleHint`.
    @Entry public var showsNoPictureStyleHint = false
}

/// The hint a sideways swipe on the picture shows while no picture style is turned on (issue
/// #362, plan decision PS19): a sentence, a capsule Picture Styles that opens the page, and a
/// round Close with an ✕, both 44-point targets.
///
/// It sits on the picture's lower edge with the other cards and hints, with their backing
/// (``ModeCardBackground``), so it covers no control. It stays until it is closed or a button is
/// used: nothing on the camera disappears on a timer (AGENTS.md, "Motion and timing").
/// VoiceOver announces it when it appears. When the sentence and buttons don't fit on one line,
/// the buttons move under the sentence.
struct PictureStyleHintCard: View {
    /// What the card says.
    enum Kind: Equatable {
        /// No style is turned on; the button opens Picture Styles.
        case noStyle
        /// A style is chosen while only the RAW is saved; the button opens Formats.
        case rawOnly
    }

    /// What the card says.
    let kind: Kind

    /// Opens Settings at Picture Styles, or the Formats sheet.
    let open: () -> Void

    /// Closes the hint.
    let close: () -> Void

    /// Creates the card.
    ///
    /// - Parameters:
    ///   - kind: What the card says.
    ///   - open: Opens Settings at Picture Styles, or the Formats sheet.
    ///   - close: Closes the hint.
    init(kind: Kind = .noStyle, open: @escaping () -> Void, close: @escaping () -> Void) {
        self.kind = kind
        self.open = open
        self.close = close
    }

    /// The sentence, also announced when the hint appears.
    static var message: LocalizedStringResource {
        LocalizedStringResource(
            "No picture style is turned on. Add or turn on styles in Picture Styles.", bundle: SettingsText.bundle,
            comment: "Hint on the camera after a sideways swipe on the picture while no picture style is turned on. Picture Styles is the name of the Settings page.")
    }

    /// The note that a chosen style isn't used while only the RAW is saved, on the camera and on
    /// Picture Styles (the maintainer's decision of 2026-12-23).
    static var rawOnlyMessage: LocalizedStringResource {
        LocalizedStringResource(
            "Only RAW is saved, so the style isn't used. Add HEIF or JPEG in Formats.", table: "Honesty",
            bundle: SettingsText.bundle,
            comment: "Shown on the camera after a swipe chooses a picture style, and on the Picture Styles page, while only the RAW file is saved: a style changes only the HEIF and JPEG copies. RAW, HEIF and JPEG are file format names; Formats is the name of the formats list. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// The sentence for this card.
    private var message: LocalizedStringResource {
        kind == .rawOnly ? Self.rawOnlyMessage : Self.message
    }

    /// The card.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: NopeSpace.s) {
                sentence
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .leading)
                openButton
                closeButton
            }
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                sentence
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: NopeSpace.s) {
                    openButton
                    Spacer(minLength: 0)
                    closeButton
                }
            }
        }
        .padding(.leading, NopeSpace.m)
        .padding(.trailing, NopeSpace.xs)
        .padding(.vertical, NopeSpace.xs)
        .frame(minHeight: NopeSize.capsule + 2 * NopeSpace.xs)
        .modifier(ModeCardBackground())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("PictureStyleHint")
        .onAppear { AccessibilityNotification.Announcement(String(localized: message)).post() }
    }

    /// The sentence.
    private var sentence: some View {
        Text(message)
            .font(NopeFont.status)
            .foregroundStyle(NopeColor.label)
    }

    /// Picture Styles, or Formats, a capsule.
    private var openButton: some View {
        Button(action: open) {
            Text(kind == .rawOnly ? SettingsText.formats : SettingsText.pictureStyles)
                .lineLimit(1)
                .fixedSize()
        }
        .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .tile))
        .accessibilityIdentifier("pictureStyleHint.open")
    }

    /// Close, a round ✕.
    private var closeButton: some View {
        Button(action: close) {
            Label {
                Text("Close", bundle: .module, comment: "Closes the picture style hint on the camera.")
            } icon: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(NopeIconButtonStyle(idleFill: .tile))
        .accessibilityIdentifier("pictureStyleHint.close")
        .accessibilityShowsLargeContentViewer {
            Label { Text("Close", bundle: .module, comment: "Closes the picture style hint on the camera.") } icon: { Image(systemName: "xmark") }
        }
    }
}

/// The words of the picture style swipe on the viewfinder (issue #362, plan 4.4).
enum PictureStyleText {
    /// "Next Style", the viewfinder's VoiceOver action.
    static var nextStyle: Text {
        Text("Next Style", bundle: .module, comment: "VoiceOver action on the viewfinder: chooses the next picture style, as a swipe to the left does.")
    }

    /// "Previous Style", the viewfinder's VoiceOver action.
    static var previousStyle: Text {
        Text("Previous Style", bundle: .module, comment: "VoiceOver action on the viewfinder: chooses the previous picture style, as a swipe to the right does.")
    }

    /// What VoiceOver announces after the style changes: its name, or that none is used.
    ///
    /// - Parameter name: The style's name, or `nil` for None.
    /// - Returns: The announcement.
    static func announcement(name: String?) -> String {
        guard let name else {
            return String(localized: "No picture style", bundle: .module, comment: "VoiceOver announcement after a swipe chooses no picture style: the copies are saved without one.")
        }
        return String(localized: "Picture style: \(name)", bundle: .module, comment: "VoiceOver announcement after a swipe chooses a picture style. The placeholder is the style's name, which the person chose.")
    }
    /// The name the format status shows for a picture style.
    ///
    /// - Parameter status: What the status shows.
    /// - Returns: The style's name, or `nil` for none.
    static func statusName(_ status: PictureStyleStatus) -> String? {
        switch status {
        case .none: nil
        case .style(let name): name
        }
    }
}
