#if DEBUG
// Debug-only: texts that are whole and texts that are broken on purpose, so a UI test can prove that
// the measured rule for text findings tells them apart (docs/TESTING.md, "Trial: text findings
// settled by measurement"; MeasuredTextRuleUITests).

import SwiftUI

/// Shows one text per kind the rule has to judge, each under its identifier.
///
/// Launch with `-NopeTextRuleGallery`. The texts named "whole…" are drawn in the system's text
/// styles with all the room they need; each named "broken…" loses a part of itself, or doesn't
/// follow the text size, at the largest text size. The identifiers are repeated in
/// `MeasuredTextRuleUITests`.
struct TextRuleGallery: View {
    /// The launch argument.
    static let argument = "-NopeTextRuleGallery"

    /// Whether this launch shows the gallery instead of the camera.
    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// The most room the texts have, in points: what a 402-point iPhone leaves them. On an iPad's
    /// whole width the texts meant to be cut or shrunk fit, and nothing is wrong with them.
    private static let width: CGFloat = 362

    /// A text of one line at the default text size.
    private let short = "Photo saved"
    /// A text of several lines at the largest text size.
    private let long = "Signing is off in Settings"

    /// The texts, one under the other.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                whole
                cut
                notGrowing
                hidden
            }
            .frame(maxWidth: Self.width, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemBackground))
    }

    /// Texts with nothing wrong.
    @ViewBuilder private var whole: some View {
        Text(verbatim: short).font(.body).accessibilityIdentifier("whole.body")
        Text(verbatim: long).font(.footnote).accessibilityIdentifier("whole.footnote")
        Text(verbatim: short).font(.headline).accessibilityIdentifier("whole.headline")
        Text(verbatim: long).font(.callout).multilineTextAlignment(.center).accessibilityIdentifier("whole.centered")
        Text(verbatim: "EV 8.4").font(.largeTitle).accessibilityIdentifier("whole.largeTitle")
    }

    /// Texts that end before their last word.
    @ViewBuilder private var cut: some View {
        Text(verbatim: long).font(.body).lineLimit(1).accessibilityIdentifier("broken.oneLine")
        Text(verbatim: long + ". " + long).font(.body).lineLimit(2).accessibilityIdentifier("broken.twoLines")
        Text(verbatim: long).font(.body).frame(height: 70, alignment: .top).accessibilityIdentifier("broken.lowRoom")
    }

    /// Texts that don't follow the text size.
    @ViewBuilder private var notGrowing: some View {
        // As large as body at the default text size.
        Text(verbatim: short).font(.system(size: 17)).accessibilityIdentifier("broken.fixedSmall")
        // As large as footnote at the largest text size.
        Text(verbatim: short).font(.system(size: 44)).accessibilityIdentifier("broken.fixedLarge")
        Text(verbatim: short).font(.body).dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityIdentifier("broken.capped")
        Text(verbatim: long).font(.body).lineLimit(1).minimumScaleFactor(0.3).accessibilityIdentifier("broken.shrunk")
    }

    /// Texts laid out whole, of which a part isn't seen.
    @ViewBuilder private var hidden: some View {
        Text(verbatim: short).font(.body).accessibilityIdentifier("broken.croppedBelow")
            .fixedSize().frame(height: 40, alignment: .top).clipped()
        Text(verbatim: short).font(.body).accessibilityIdentifier("broken.croppedAtTheSide")
            .fixedSize().frame(width: 150, alignment: .leading).clipped()
        Text(verbatim: short).font(.body).accessibilityIdentifier("broken.covered")
            .overlay(alignment: .trailing) { Color(.systemBackground).frame(width: 60) }
    }
}
#endif
