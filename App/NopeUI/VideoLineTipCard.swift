import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// The one-time tip about the video format line (issue #22), or `nil` where the camera shows
    /// none: the Lock Screen camera, previews and tests. The app sets it.
    @Entry public var videoLineTip: VideoLineTip?
}

/// The one-time tip about the line that says what a video is recorded in (issue #22;
/// docs/design/release-1.3-ux.md, section 11): a sentence and a round Close with an ✕, a 44-point
/// target.
///
/// It sits on the picture's lower edge with the other cards, with their backing
/// (``ModeCardBackground``), above the line it explains, so it covers no control. When it shows is
/// ``VideoLineTip``. VoiceOver reads it as one group, and it doesn't take focus when it appears.
struct VideoLineTipCard: View {
    /// Closes the tip for good.
    let close: () -> Void

    /// Creates the card.
    ///
    /// - Parameter close: Closes the tip for good.
    init(close: @escaping () -> Void) {
        self.close = close
    }

    /// The sentence (string VT84).
    ///
    /// Honesty: it says that the camera still processes video, and promises nothing.
    static let message = LocalizedStringResource(
        "The format at the top says what is recorded and how much the camera still processes. Tap it to change it. Log video looks flat until you edit it.", table: "Honesty",
        bundle: SettingsText.bundle,
        comment: "One-time tip on the camera, the first time it is in Video (issue #22, string VT84), on the picture's lower edge. The format at the top is the format's name at the start of the camera's status line, such as \"HEVC · Processed\". Must not claim more than the English. Approved by the maintainer, 2026-12-28.")

    /// The card.
    var body: some View {
        HStack(spacing: NopeSpace.s) {
            Text(Self.message)
                .font(NopeFont.status)
                .foregroundStyle(NopeColor.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: close) {
                Label {
                    Text(GuideText.close)
                } icon: {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                }
                .labelStyle(.iconOnly)
            }
            .buttonStyle(NopeIconButtonStyle(idleFill: .tile))
            .accessibilityIdentifier("videoLineTip.close")
            .accessibilityShowsLargeContentViewer {
                Label { Text(GuideText.close) } icon: { Image(systemName: "xmark") }
            }
        }
        .padding(.leading, NopeSpace.m)
        .padding(.trailing, NopeSpace.xs)
        .padding(.vertical, NopeSpace.xs)
        .frame(minHeight: NopeSize.capsule + 2 * NopeSpace.xs)
        .modifier(ModeCardBackground())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("VideoLineTip")
    }
}
