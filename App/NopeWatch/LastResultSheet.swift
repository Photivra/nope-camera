import NopeCore
import SwiftUI

/// The Last Photo sheet (issue #171; docs/design/release-1.1.md, 26.2 and 26.7), opened from the
/// last result: the title ("Last Photo" or "Last Burst"), the time since the result, the result
/// in words with its symbol in its color, and the lines that explain it: a burst's summary, why
/// photos aren't signed as the phone reported it, and whether the lost link ended a burst.
///
/// It scrolls, with the Digital Crown as well as by touch, when its text is longer than the
/// screen. It closes with the system's close button, its swipe and VoiceOver's escape gesture. A
/// new result doesn't close it: the text is replaced, and the main screen announces the result.
struct LastResultSheet: View {
    /// The watch app's model.
    let remote: WatchRemote

    /// The sheet's content while there is a result; otherwise the sheet is empty and can be
    /// closed (the result was removed after 30 minutes while it was open).
    var body: some View {
        ScrollView {
            LastResultView(remote: remote) { result, presentation, age in
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        Text(verbatim: WatchText.sheetTitle(isBurst: presentation.burst != nil))
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("WatchSheetTitle")
                        Text(verbatim: WatchText.ago(age, isSpelledOut: true))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("WatchSheetAge")
                    }
                    let style = WatchText.style(of: presentation.mark)
                    Label {
                        Text(verbatim: WatchText.words(for: result))
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: style.symbol)
                    }
                    .font(.headline)
                    .foregroundStyle(StatusLineView.color(for: style.tone))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("WatchSheetResult")
                    ForEach(Array(presentation.lines.enumerated()), id: \.offset) { index, line in
                        Text(verbatim: WatchText.sheetLine(line))
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("WatchSheetLine\(index)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
