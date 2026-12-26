import NopeCore
import SwiftUI

/// The live waveform (issue #417; docs/design/waveform.md): the levels found in each part of the
/// picture from left to right, as a brightness graph or as three graphs for red, green and blue,
/// on a dark backing with a scale, what it measures and, in the Brightness style, the
/// histogram's clipping warnings.
///
/// VoiceOver reads it as one element whose value gives the lowest and highest level of each
/// third of the picture, or of each color, on request; changes aren't announced. It is on
/// screen only: nothing it shows is written to a photo or a video, stored or logged.
struct WaveformView: View {
    /// What the waveform shows.
    enum Content: Equatable {
        /// One graph of brightness.
        case brightness(Waveform)
        /// Three graphs: red, green and blue.
        case rgb(RGBParade)

        /// What the waveform shows for what is measured now: the three color graphs while they
        /// are needed, the brightness graph while it is.
        ///
        /// - Parameters:
        ///   - needs: What the live aids measure now.
        ///   - analysis: The newest measurements, or `nil`.
        /// - Returns: `nil` while the waveform is off or what it needs isn't measured, as for
        ///   the color graphs on frames whose color can't be read.
        init?(needs: LiveAnalysisNeeds, analysis: FrameAnalysis?) {
            if needs.contains(.rgbParade), let parade = analysis?.rgbParade {
                self = .rgb(parade)
            } else if needs.contains(.waveform), let waveform = analysis?.waveform {
                self = .brightness(waveform)
            } else {
                return nil
            }
        }
    }

    /// What is shown.
    let content: Content

    /// What it measures.
    let signal: HistogramSignal

    /// The width of the graph, in points; it grows with the text size. With the height, one
    /// point for each of the waveform's levels (docs/design/waveform.md, section 4).
    @ScaledMetric(relativeTo: .caption2) private var graphWidth: CGFloat = 160

    /// The graph's height, in points.
    @ScaledMetric(relativeTo: .caption2) private var graphHeight: CGFloat = 64

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - content: What is shown.
    ///   - signal: What it measures (`CameraModel.histogramSignal`).
    init(content: Content, signal: HistogramSignal) {
        self.content = content
        self.signal = signal
    }

    /// The graphs side by side, in the order shown.
    private var waveforms: [Waveform] {
        switch content {
        case .brightness(let waveform): [waveform]
        case .rgb(let parade): parade.channels
        }
    }

    /// The scale, the graph, the colors' letters, the caption and the clipping warnings.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HStack(alignment: .top, spacing: NopeSpace.xxs) {
                scaleNumbers
                    .frame(height: graphHeight)
                VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                    graph
                        // At most the width it is offered, as the histogram.
                        .frame(idealWidth: graphWidth, maxWidth: graphWidth)
                        .frame(height: graphHeight)
                    if case .rgb = content {
                        channelLetters
                            .frame(idealWidth: graphWidth, maxWidth: graphWidth)
                    }
                }
            }
            HistogramText.caption(of: signal)
                .font(.caption2)
                .foregroundStyle(NopeColor.label)
            if case .brightness(let waveform) = content {
                let clipping = waveform.clipping
                if clipping.highlights {
                    ScopeWarning(text: Text(ScopeText.highlightsClipped), systemImage: "sun.max.trianglebadge.exclamationmark")
                }
                if clipping.shadows {
                    ScopeWarning(text: Text(ScopeText.shadowsClipped), systemImage: "moon.circle")
                }
            }
        }
        .padding(NopeSpace.xs)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ScopeText.waveform))
        .accessibilityValue(ScopeText.value(of: content))
        .accessibilityIdentifier("waveform")
    }

    /// The scale's numbers, 100 at the top and 0 at the bottom.
    private var scaleNumbers: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(ScopeMarks.scaleNumbers, id: \.self) { percent in
                Text(percent.formatted())
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(NopeColor.label)
                if percent != ScopeMarks.scaleNumbers.last {
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// The letters R, G and B under the three graphs: the graphs are told apart by letter, not
    /// by color.
    private var channelLetters: some View {
        HStack(spacing: ScopeMarks.partGap) {
            ForEach(ScopeText.channelLetters, id: \.self) { letter in
                Text(verbatim: letter)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(NopeColor.label)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    /// The scale's lines and the trace of each graph.
    private var graph: some View {
        Canvas { context, size in
            let guide = NopeColor.pictureGuide
            let frames = ScopeMarks.parts(waveforms.count, in: size)
            for (waveform, frame) in zip(waveforms, frames) {
                var lines = Path()
                for percent in ScopeMarks.scaleLines {
                    let y = min(ScopeMarks.y(ofPercent: percent, height: size.height), size.height - 1)
                    lines.addRect(CGRect(x: frame.minX, y: y, width: frame.width, height: 1))
                }
                context.fill(lines, with: .color(guide.opacity(ScopeMarks.scaleOpacity)))
                let trace = ScopeMarks.trace(of: waveform, in: frame)
                for (rects, opacity) in zip(trace.byStrength, ScopeMarks.strengthOpacities) where !rects.isEmpty {
                    var path = Path()
                    path.addRects(rects)
                    context.fill(path, with: .color(guide.opacity(opacity)))
                }
                if !trace.clipped.isEmpty {
                    var path = Path()
                    path.addRects(trace.clipped)
                    // The warning color, night red in Night Mode; thicker too, so not color alone.
                    context.fill(path, with: .style(CameraStyle.warningWords))
                }
            }
        }
    }
}

/// The live vectorscope (issue #417; docs/design/waveform.md, section 2): which colors the
/// picture holds and how strong they are. The middle is no color; six lettered boxes mark red,
/// magenta, blue, cyan, green and yellow at `Vectorscope.targetStrength`.
///
/// VoiceOver reads it as one element whose value names the most common color and the strongest
/// one found; changes aren't announced. On screen only, as the waveform.
struct VectorscopeView: View {
    /// The vectorscope.
    let scope: Vectorscope

    /// What it measures.
    let signal: HistogramSignal

    /// The side of the round graph, in points; it grows with the text size.
    @ScaledMetric(relativeTo: .caption2) private var side: CGFloat = 96

    /// The side of a marked color's box, in points.
    @ScaledMetric(relativeTo: .caption2) private var boxSide: CGFloat = 8

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - scope: The vectorscope.
    ///   - signal: What it measures (`CameraModel.histogramSignal`).
    init(scope: Vectorscope, signal: HistogramSignal) {
        self.scope = scope
        self.signal = signal
    }

    /// The graph and its caption.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            graph
                .frame(width: side, height: side)
            HistogramText.caption(of: signal)
                .font(.caption2)
                .foregroundStyle(NopeColor.label)
        }
        .padding(NopeSpace.xs)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ScopeText.vectorscope))
        .accessibilityValue(ScopeText.value(of: scope.summary))
        .accessibilityIdentifier("vectorscope")
    }

    /// The circle, the cross, the marked colors' boxes with their letters, and the trace.
    private var graph: some View {
        Canvas { context, size in
            let guide = NopeColor.pictureGuide
            let marks = guide.opacity(ScopeMarks.scaleOpacity)
            context.stroke(Path(ellipseIn: CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)), with: .color(marks), lineWidth: 1)
            var cross = Path()
            cross.addRect(CGRect(x: 0, y: size.height / 2 - 0.5, width: size.width, height: 1))
            cross.addRect(CGRect(x: size.width / 2 - 0.5, y: 0, width: 1, height: size.height))
            context.fill(cross, with: .color(marks))
            for hue in ScopeHue.allCases {
                let box = ScopeMarks.target(for: hue, matrix: scope.matrix, in: size, side: boxSide)
                context.stroke(Path(box), with: .color(guide.opacity(ScopeMarks.strengthOpacities[1])), lineWidth: 1)
                let letter = context.resolve(
                    Text(verbatim: ScopeText.letter(of: hue)).font(.caption2).foregroundStyle(NopeColor.label))
                // Toward the middle, so the letter stays inside the graph.
                let inward = CGPoint(
                    x: box.midX + (size.width / 2 - box.midX) * 0.28, y: box.midY + (size.height / 2 - box.midY) * 0.28)
                context.draw(letter, at: inward)
            }
            for (rects, opacity) in zip(ScopeMarks.trace(of: scope, in: size), ScopeMarks.strengthOpacities) where !rects.isEmpty {
                var path = Path()
                path.addRects(rects)
                context.fill(path, with: .color(guide.opacity(opacity)))
            }
        }
    }
}

/// One clipping warning under the waveform: the histogram's, with a symbol and words.
struct ScopeWarning: View {
    /// The words.
    let text: Text

    /// The SF Symbol.
    let systemImage: String

    /// Creates the warning.
    ///
    /// - Parameters:
    ///   - text: The words.
    ///   - systemImage: The SF Symbol.
    init(text: Text, systemImage: String) {
        self.text = text
        self.systemImage = systemImage
    }

    /// The symbol and the words.
    var body: some View {
        Label {
            text
        } icon: {
            Image(systemName: systemImage)
                .warningMark()
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(CameraStyle.warningWords)
    }
}

/// The waveform's and the vectorscope's names and their words for VoiceOver.
enum ScopeText {
    /// The catalog's bundle.
    private static let bundle = LocalizedStringResource.BundleDescription.atURL(Bundle.module.bundleURL)

    /// "Waveform".
    static let waveform = LocalizedStringResource("Waveform", bundle: bundle, comment: "Name of the live waveform over the picture, a graph of the brightness levels in each part of the picture from left to right, and of its switch (issue #417). Waveform is the usual term in film making.")

    /// "Waveform Style".
    static let waveformStyle = LocalizedStringResource("Waveform Style", bundle: bundle, comment: "Name of the choice under the Waveform switch: one brightness graph, or three graphs for red, green and blue (issue #417).")

    /// "Vectorscope".
    static let vectorscope = LocalizedStringResource("Vectorscope", bundle: bundle, comment: "Name of the live vectorscope over the picture, a round graph of the picture's colors and how strong they are, and of its switch (issue #417). Vectorscope is the usual term in film making.")

    /// "Highlights clipped", the histogram's warning.
    static let highlightsClipped = LocalizedStringResource("Highlights clipped", bundle: bundle, comment: "Warning under the live histogram: part of the preview is pure white.")

    /// "Shadows clipped", the histogram's warning.
    static let shadowsClipped = LocalizedStringResource("Shadows clipped", bundle: bundle, comment: "Warning under the live histogram: part of the preview is pure black.")

    /// The letters under the RGB waveform's graphs. R, G and B are the same in every launch
    /// language, as in the live readout's Gains line.
    static let channelLetters = ["R", "G", "B"]

    /// A waveform style's name.
    ///
    /// - Parameter style: The style.
    /// - Returns: "Brightness" or "RGB".
    static func name(of style: WaveformStyle) -> Text {
        switch style {
        case .brightness:
            Text("Brightness", bundle: .module, comment: "Waveform Style choice: one graph of the picture's brightness (issue #417).")
        case .rgb:
            Text("RGB", bundle: .module, comment: "Waveform Style choice: three graphs, one each for red, green and blue (issue #417). RGB is the usual abbreviation.")
        }
    }

    /// The letters of a marked color in the vectorscope, as scopes abbreviate them. Not
    /// translated: R, Mg, B, Cy, G and Yl are the marks' usual letters.
    ///
    /// - Parameter hue: The color.
    /// - Returns: The letters.
    static func letter(of hue: ScopeHue) -> String {
        switch hue {
        case .red: "R"
        case .yellow: "Yl"
        case .green: "G"
        case .cyan: "Cy"
        case .blue: "B"
        case .magenta: "Mg"
        }
    }

    /// What VoiceOver reads as the waveform's value.
    ///
    /// - Parameter content: What the waveform shows.
    /// - Returns: The levels in words, then what is clipped in the Brightness style.
    static func value(of content: WaveformView.Content) -> String {
        switch content {
        case .brightness(let waveform):
            [levels(ofThirds: waveform.thirds), clipping(waveform.clipping)].compactMap { $0 }.joined(separator: " ")
        case .rgb(let parade):
            levels(ofChannels: parade.channels.map { ScopeMarks.span(of: $0) }) ?? ""
        }
    }

    /// The lowest and highest level of each third of the picture, in words.
    ///
    /// - Parameter thirds: The left, middle and right third's spans.
    /// - Returns: The sentence, or `nil` unless there are three.
    static func levels(ofThirds thirds: [WaveformSpan]) -> String? {
        guard thirds.count == Waveform.fewestColumnsForThirds else { return nil }
        return String(
            localized: "Left: \(thirds[0].lowest) to \(thirds[0].highest) percent. Middle: \(thirds[1].lowest) to \(thirds[1].highest) percent. Right: \(thirds[2].lowest) to \(thirds[2].highest) percent.",
            bundle: .module,
            comment: "VoiceOver value of the live waveform: the lowest and highest brightness level, in percent of the range from black to white, in the left, middle and right third of the picture. Left and Right are the picture's own sides in every language direction (issue #417).")
    }

    /// The lowest and highest level of each color over the whole picture, in words.
    ///
    /// - Parameter channels: The red, green and blue graph's spans.
    /// - Returns: The sentence, or `nil` unless all three have a span.
    static func levels(ofChannels channels: [WaveformSpan?]) -> String? {
        let spans = channels.compactMap { $0 }
        guard spans.count == channelLetters.count, channels.count == spans.count else { return nil }
        return String(
            localized: "Red: \(spans[0].lowest) to \(spans[0].highest) percent. Green: \(spans[1].lowest) to \(spans[1].highest) percent. Blue: \(spans[2].lowest) to \(spans[2].highest) percent.",
            bundle: .module,
            comment: "VoiceOver value of the live waveform in the RGB style: the lowest and highest level of red, green and blue, in percent of the range, over the whole picture (issue #417).")
    }

    /// What is clipped, in the histogram's words.
    ///
    /// - Parameter clipping: The clipping.
    /// - Returns: Such as "Highlights clipped".
    static func clipping(_ clipping: ClippingState) -> String {
        switch (clipping.highlights, clipping.shadows) {
        case (true, true):
            String(localized: "Highlights and shadows clipped", bundle: .module, comment: "VoiceOver value of the live histogram: parts of the preview are pure white and parts pure black.")
        case (true, false):
            String(localized: highlightsClipped)
        case (false, true):
            String(localized: shadowsClipped)
        case (false, false):
            String(localized: "No clipping", bundle: .module, comment: "VoiceOver value of the live histogram when no part of the preview is pure white or pure black.")
        }
    }

    /// What VoiceOver reads as the vectorscope's value.
    ///
    /// - Parameter summary: The vectorscope's summary.
    /// - Returns: The most common color, or that there is little color, then the strongest color.
    static func value(of summary: VectorscopeSummary) -> String {
        let strongest = String(
            localized: "Strongest color: \(summary.highestSaturation) percent.", bundle: .module,
            comment: "VoiceOver value of the live vectorscope, second sentence: how strong the strongest color in the picture is, in percent of the graph's edge (issue #417).")
        return [mostly(summary.strongestHue), strongest].joined(separator: " ")
    }

    /// The first sentence of the vectorscope's value.
    ///
    /// - Parameter hue: The color most of the colored part of the picture is nearest to, or `nil`.
    /// - Returns: Such as "Mostly red.", or "Little color."
    static func mostly(_ hue: ScopeHue?) -> String {
        switch hue {
        case .red?:
            String(localized: "Mostly red.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: most of the colored part of the picture is nearest to red (issue #417).")
        case .yellow?:
            String(localized: "Mostly yellow.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: most of the colored part of the picture is nearest to yellow (issue #417).")
        case .green?:
            String(localized: "Mostly green.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: most of the colored part of the picture is nearest to green (issue #417).")
        case .cyan?:
            String(localized: "Mostly cyan.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: most of the colored part of the picture is nearest to cyan (issue #417).")
        case .blue?:
            String(localized: "Mostly blue.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: most of the colored part of the picture is nearest to blue (issue #417).")
        case .magenta?:
            String(localized: "Mostly magenta.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: most of the colored part of the picture is nearest to magenta (issue #417).")
        case nil:
            String(localized: "Little color.", bundle: .module, comment: "VoiceOver value of the live vectorscope, first sentence: less than a twentieth of the picture has any color to speak of (issue #417).")
        }
    }
}
