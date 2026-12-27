import NopeCore
import SwiftUI

/// A centered message with a symbol, a title, an explanation and optional actions
/// (docs/design/BUILD-SPEC.md, 3.8, figures `camera-denied` and `camera-unavailable`).
///
/// Used for the permission and no-camera states. It is built from plain `Text`, `Image` and
/// `Button` views rather than `ContentUnavailableView`, because that view's symbol keeps a fixed
/// size and fails the accessibility audit's Dynamic Type check. At large text sizes the content
/// scrolls instead of being clipped (AGENTS.md, "Larger Text"). The actions are pinned below it,
/// full width, in the primary style (``NopePrimaryActionStyle``), so the one action is always in
/// reach.
///
/// It is the blocking state of the notices (issue #221, form 4; release-1.1-final.md, 3.3), with
/// its layout unchanged: here the one action is the screen's, so it stays the large prominent
/// button rather than the notices' compact one. A caller whose symbol is a severity mark passes
/// the shared one (``NoticeSeverity/systemImage``).
struct StatusMessageView<Actions: View>: View {
    /// The headline.
    let title: Text

    /// The SF Symbol shown above the title. It is decorative, so VoiceOver skips it.
    let systemImage: String

    /// The explanation below the title.
    let message: Text

    /// The screen whose Help topic a Learn More under the explanation opens, or `nil` for none
    /// (`docs/design/manual-1.1.md`, 20.4).
    let learnMore: HelpScreen?

    /// Buttons pinned below the message, if any.
    let actions: Actions

    /// Creates a message with actions.
    ///
    /// - Parameters:
    ///   - title: The headline.
    ///   - systemImage: The SF Symbol shown above the title.
    ///   - message: The explanation below the title.
    ///   - learnMore: The screen whose Help topic a Learn More under the explanation opens, or
    ///     `nil` for none.
    ///   - actions: Buttons pinned below the message, drawn in the primary style.
    init(
        title: Text, systemImage: String, message: Text, learnMore: HelpScreen? = nil, @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.learnMore = learnMore
        self.actions = actions()
    }

    /// The message, centered when it fits and scrolling when it doesn't, with the actions below.
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                stack.frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if Actions.self != EmptyView.self {
                    VStack(spacing: NopeSpace.xs) {
                        actions
                    }
                    .buttonStyle(NopePrimaryActionStyle())
                    .frame(maxWidth: NopeSize.pictureStackMaxWidth)
                    .padding(.horizontal, NopeSpace.l)
                    .padding(.vertical, NopeSpace.s)
                    .frame(maxWidth: .infinity)
                    .background(NopeColor.pageStyle)
                }
            }
        }
    }

    /// The symbol, title and explanation, stacked and centered.
    private var stack: some View {
        VStack(spacing: NopeSpace.m) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(CameraStyle.secondaryText)
                .accessibilityHidden(true)
            title
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                message
                    .font(.body)
                    .foregroundStyle(CameraStyle.secondaryText)
                if let learnMore {
                    LearnMoreLink(screen: learnMore)
                        .font(.body)
                }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: NopeSize.pictureStackMaxWidth)
        .padding(NopeSpace.l)
        .frame(maxWidth: .infinity)
    }
}

extension StatusMessageView where Actions == EmptyView {
    /// Creates a message with no actions.
    ///
    /// - Parameters:
    ///   - title: The headline.
    ///   - systemImage: The SF Symbol shown above the title.
    ///   - message: The explanation below the title.
    ///   - learnMore: The screen whose Help topic a Learn More under the explanation opens, or
    ///     `nil` for none.
    init(title: Text, systemImage: String, message: Text, learnMore: HelpScreen? = nil) {
        self.init(title: title, systemImage: systemImage, message: message, learnMore: learnMore) { EmptyView() }
    }
}

/// The one primary action of a screen before the camera is ready, such as Continue or Open
/// Settings (docs/design/tokens.md, "System"; BUILD-SPEC.md, 3.8): the system's
/// `.borderedProminent` button at the large size, full width, filled with the label color (white
/// on the dark appearance, black on the light one) with the background color for its words.
///
/// The system blue fill is not used: white words on it failed the accessibility audit's contrast
/// check in the dark appearance. Night mode's red multiply turns the white fill red and keeps the
/// black words.
struct NopePrimaryActionStyle: PrimitiveButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The button, in the system's prominent style.
    ///
    /// - Parameter configuration: The button's label, role and action.
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .foregroundStyle(NopeColor.primaryActionLabel)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(NopeColor.primaryActionFill)
    }
}
