import NopeCore
import SwiftUI

/// The false-color legend (issue #207; docs/design/release-1.1-final.md, 12.3 and 12.6): the six
/// bands' swatches and names, brightest first, then "Preview · other areas in gray" or, for Log and
/// ProRes RAW video, "Approximate · other areas in gray", on a solid dark backing.
///
/// The camera shows it over the picture's edge opposite the histogram, and, at accessibility
/// text sizes, as a full-width block under the picture (``LiveAidsPanel``), so it is readable
/// at every size. Clean view hides it with the other panels unless the person keeps them (issue #447).
///
/// VoiceOver reads it as one element, "False color", whose value names each band present with
/// its share of the picture, counted from the same cells as the map. It is read on focus and
/// never announced on a timer. Color is never the only carrier: the order, the names, the
/// patterns (Night Mode and Differentiate Without Color) and the spoken shares say the same.
struct FalseColorLegend: View {
    /// The map, for the spoken shares, or `nil` before the first analysis.
    let map: FalseColorMap?

    /// Whether the bands are approximate for what the camera records
    /// (`CameraModel.falseColorIsApproximate`), which the last line then says.
    let isApproximate: Bool

    /// Whether the legend spans the width it is given (the scrolling layout's block).
    let isFullWidth: Bool

    /// Whether Night Mode is on: the swatches show their patterns and the last line says the
    /// areas outside the bands are plain.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Differentiate Without Color is on: the swatches show their patterns.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor

    /// The swatches' side, in points; it grows with the text size.
    @ScaledMetric(relativeTo: .caption2) private var swatchSide: CGFloat = 14

    /// Creates the legend.
    ///
    /// - Parameters:
    ///   - map: The map, or `nil` before the first analysis.
    ///   - isApproximate: Whether the bands are approximate for what the camera records.
    ///   - isFullWidth: Whether the legend spans the width it is given.
    init(map: FalseColorMap?, isApproximate: Bool, isFullWidth: Bool = false) {
        self.map = map
        self.isApproximate = isApproximate
        self.isFullWidth = isFullWidth
    }

    /// The swatches, the names and the last line.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            ForEach(ExposureBand.allCases, id: \.self) { band in
                HStack(spacing: NopeSpace.xs) {
                    swatch(band)
                    Text(FalseColorText.name(of: band))
                        .foregroundStyle(NopeColor.label)
                }
            }
            // Full strength: at 85% the night red measured "Contrast nearly passed" on black.
            Text(FalseColorText.lastLine(isApproximate: isApproximate, isNightMode: isNightMode))
                .foregroundStyle(NopeColor.label)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2)
        .padding(NopeSpace.xs)
        .frame(maxWidth: isFullWidth ? .infinity : nil, alignment: .leading)
        // The shared backing over the picture (issue #250). Any false-color map behind it lies
        // between the black and the white scene the backing is measured over
        // (`OverlayContrastUITests`), and in Night Mode the backing is solid black, which is
        // where the audit once measured the red text on the translucent backing as low contrast.
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(FalseColorText.title))
        .accessibilityValue(Text(verbatim: FalseColorText.spokenValue(of: map)))
        .accessibilityIdentifier("falseColorLegend")
    }

    /// A band's swatch: its color, with its pattern in Night Mode and with Differentiate Without
    /// Color, as drawn on the picture.
    ///
    /// - Parameter band: The band.
    private func swatch(_ band: ExposureBand) -> some View {
        let isPatterned = ExposurePattern.isShown(isNightMode: isNightMode, differentiatesWithoutColor: differentiatesWithoutColor)
        let shape = RoundedRectangle(cornerRadius: 2)
        return ZStack {
            shape.fill(isNightMode ? NopeColor.pictureGuideEdge : Self.color(of: band))
            if isPatterned, let pattern = ExposurePattern.pattern(for: band, isNightMode: isNightMode) {
                PatternShape(pattern: pattern)
                    .fill(isNightMode ? NopeColor.pictureGuide : NopeColor.pictureGuideEdge.opacity(FalseColorOverlay.patternOverColorOpacity))
                    .clipShape(shape)
            }
        }
        .overlay(shape.stroke(NopeColor.pictureGuide.opacity(0.5), lineWidth: 1))
        .frame(width: swatchSide, height: swatchSide)
    }

    /// A band's color token.
    ///
    /// - Parameter band: The band.
    nonisolated static func color(of band: ExposureBand) -> Color {
        switch band {
        case .highlightsClipped: NopeColor.bandHighlightsClipped
        case .nearClipping: NopeColor.bandNearClipping
        case .bright: NopeColor.bandBright
        case .middleGray: NopeColor.bandMiddleGray
        case .deepShadows: NopeColor.bandDeepShadows
        case .shadowsClipped: NopeColor.bandShadowsClipped
        }
    }
}

/// The words of zebras and false color (issue #207; design section 14, strings 460 to 474).
enum FalseColorText {
    /// "False color": the legend's VoiceOver label (string 472).
    static var title: LocalizedStringResource {
        LocalizedStringResource("False color", bundle: .atURL(Bundle.module.bundleURL), comment: "VoiceOver label of the false-color legend over the viewfinder.")
    }

    /// "Preview · other areas in gray": the legend's last line (string 470, Honesty).
    static var caption: LocalizedStringResource {
        LocalizedStringResource("Preview · other areas in gray", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Last line of the false-color legend: the map measures the live preview, not the RAW, and brightness outside the six bands is shown in gray. Must not claim more than the English.")
    }

    /// "Preview · other areas plain": the legend's last line in Night Mode, where the gray shows
    /// as dark red (string 470, its Night Mode variant, Honesty).
    static var nightCaption: LocalizedStringResource {
        LocalizedStringResource("Preview · other areas plain", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Last line of the false-color legend in Night Mode: the map measures the live preview, and brightness outside the six bands is shown plain, without a pattern. Must not claim more than the English.")
    }

    /// "Approximate · other areas in gray": the legend's last line while the camera records Log or
    /// ProRes RAW, whose bands are worked out from a curve (string VT58, Honesty).
    static var approximateCaption: LocalizedStringResource {
        LocalizedStringResource("Approximate · other areas in gray", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Last line of the false-color legend while the camera records Apple Log or ProRes RAW video: the bands are not exact, and brightness outside the six bands is shown in gray (issue #22, string VT58). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// "Approximate · other areas plain": ``approximateCaption`` in Night Mode (string VT58, its
    /// Night Mode variant, Honesty).
    static var approximateNightCaption: LocalizedStringResource {
        LocalizedStringResource("Approximate · other areas plain", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Last line of the false-color legend in Night Mode while the camera records Apple Log or ProRes RAW video: the bands are not exact, and brightness outside the six bands is shown plain, without a pattern (issue #22, string VT58). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// The legend's last line.
    ///
    /// - Parameters:
    ///   - isApproximate: Whether the bands are approximate for what the camera records.
    ///   - isNightMode: Whether Night Mode is on.
    /// - Returns: The line.
    static func lastLine(isApproximate: Bool, isNightMode: Bool) -> LocalizedStringResource {
        switch (isApproximate, isNightMode) {
        case (false, false): caption
        case (false, true): nightCaption
        case (true, false): approximateCaption
        case (true, true): approximateNightCaption
        }
    }

    /// A band's name (string 468). "Highlights clipped" and "Shadows clipped" are the histogram's
    /// own strings.
    ///
    /// - Parameter band: The band.
    static func name(of band: ExposureBand) -> LocalizedStringResource {
        switch band {
        case .highlightsClipped:
            LocalizedStringResource("Highlights clipped", bundle: .atURL(Bundle.module.bundleURL), comment: "Warning under the live histogram: part of the preview is pure white.")
        case .nearClipping:
            LocalizedStringResource("Near clipping", bundle: .atURL(Bundle.module.bundleURL), comment: "False-color legend: the band of the preview from 95% of full brightness to just under clipped white.")
        case .bright:
            LocalizedStringResource("Bright", bundle: .atURL(Bundle.module.bundleURL), comment: "False-color legend: the band of bright parts of the preview, 78% to 95% of full brightness.")
        case .middleGray:
            LocalizedStringResource("Middle gray", bundle: .atURL(Bundle.module.bundleURL), comment: "False-color legend: the band around middle gray, 42% to 50% of full brightness, where a gray card falls when exposed as the camera meters.")
        case .deepShadows:
            LocalizedStringResource("Deep shadows", bundle: .atURL(Bundle.module.bundleURL), comment: "False-color legend: the band of very dark parts of the preview, just above pure black to 10% of full brightness.")
        case .shadowsClipped:
            LocalizedStringResource("Shadows clipped", bundle: .atURL(Bundle.module.bundleURL), comment: "Warning under the live histogram: part of the preview is pure black.")
        }
    }

    /// A share of the picture as a whole percentage, such as "4%", which VoiceOver reads as
    /// "4 percent".
    ///
    /// - Parameter share: The share, 0 to 1.
    static func percent(_ share: Double) -> String {
        share.formatted(.percent.precision(.fractionLength(0)))
    }

    /// The legend's spoken value: each band present with its share, brightest first, such as
    /// "Highlights clipped, 4%. Bright, 20%." (strings 473 and 474).
    ///
    /// - Parameter map: The map, or `nil` before the first analysis.
    /// - Returns: The value; "No band is present." when no cell is in a band.
    static func spokenValue(of map: FalseColorMap?) -> String {
        let present = map?.presentBands ?? []
        guard !present.isEmpty else {
            return String(localized: "No band is present.", bundle: .module, comment: "VoiceOver value of the false-color legend when no part of the preview is in any of its six brightness bands.")
        }
        return present.map { entry in
            let name = String(localized: name(of: entry.band))
            let share = percent(entry.share)
            return String(localized: "\(name), \(share).", bundle: .module, comment: "VoiceOver, false-color legend: one brightness band and its share of the picture, such as \"Bright, 20%.\" The legend's value lists each band present this way, brightest first.")
        }.joined(separator: " ")
    }

    /// "Zebras": the switch's name (string 460).
    static var zebrasTitle: LocalizedStringResource {
        LocalizedStringResource("Zebras", bundle: .atURL(Bundle.module.bundleURL), comment: "Settings switch and Viewfinder Overlays summary: a live aid that draws diagonal stripes over the bright parts of the preview.")
    }

    /// "Zebra Level": the level row's name (string 461).
    static var zebraLevelTitle: LocalizedStringResource {
        LocalizedStringResource("Zebra Level", bundle: .atURL(Bundle.module.bundleURL), comment: "Settings row: the brightness at or above which the zebra stripes are drawn. Choices: Clipping, and percentages.")
    }

    /// "False Color": the switch's name (string 466).
    static var falseColorTitle: LocalizedStringResource {
        LocalizedStringResource("False Color", bundle: .atURL(Bundle.module.bundleURL), comment: "Settings switch and Viewfinder Overlays summary: a live aid that shows the preview's brightness as colors, with a legend.")
    }

    /// "Clipping": the default zebra level's name.
    static var clipping: LocalizedStringResource {
        LocalizedStringResource("Clipping", bundle: .atURL(Bundle.module.bundleURL), comment: "Zebra Level choice: stripes over the parts of the preview the histogram counts as clipped (pure white).")
    }

    /// A zebra level's name: "Clipping", or its percentage, such as "90%".
    ///
    /// - Parameter level: The level.
    static func name(of level: ZebraLevel) -> String {
        guard let share = level.share else { return String(localized: clipping) }
        return percent(share)
    }

    /// The live aids panel's zebra line, "Zebras: Clipping" or "Zebras: 90%" (strings 462 and
    /// 463).
    ///
    /// - Parameter level: The level in use.
    static func line(for level: ZebraLevel) -> String {
        guard let share = level.share else {
            return String(localized: "Zebras: Clipping", bundle: .module, comment: "Live aids panel over the viewfinder: zebra stripes are on, at the Clipping level.")
        }
        let percentage = percent(share)
        return String(localized: "Zebras: \(percentage)", bundle: .module, comment: "Live aids panel over the viewfinder: zebra stripes are on, at this level, a percentage such as 90%.")
    }

    /// What VoiceOver reads for the zebra line: at Clipping the line itself, since the
    /// histogram's summary already says "Highlights clipped"; at another level the level and the
    /// share of the picture at or above it, such as "Zebras at 90%: 12% of the picture."
    /// (string 464).
    ///
    /// - Parameters:
    ///   - level: The level in use.
    ///   - map: The zebra cells, or `nil` before the first analysis.
    static func spokenLine(for level: ZebraLevel, map: ZebraMap?) -> String {
        guard let share = level.share, let map else { return line(for: level) }
        let percentage = percent(share)
        let striped = percent(map.share(at: level))
        return String(localized: "Zebras at \(percentage): \(striped) of the picture.", bundle: .module, comment: "VoiceOver value of the zebra line over the viewfinder: the zebra level, then the share of the picture at or above it, both percentages.")
    }
}

/// The live aids panel's zebra line, "Zebras: Clipping" or "Zebras: 90%", on a solid dark backing, so
/// the level in use is on screen (design 12.2). Hidden in clean view unless the person keeps the scopes there (issue #447).
struct ZebraLine: View {
    /// The level in use.
    let level: ZebraLevel

    /// The zebra cells, for the spoken share, or `nil` before the first analysis.
    let map: ZebraMap?

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - level: The level in use.
    ///   - map: The zebra cells, or `nil`.
    init(level: ZebraLevel, map: ZebraMap?) {
        self.level = level
        self.map = map
    }

    /// The line.
    var body: some View {
        Text(verbatim: FalseColorText.line(for: level))
            .font(.caption2)
            .foregroundStyle(NopeColor.label)
            .padding(NopeSpace.xs)
            // The shared backing, as the legend's: the stripes behind it lie between the
            // black and the white scene it is measured over, and in Night Mode the backing is solid black
            // (issue #250).
            .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: FalseColorText.spokenLine(for: level, map: map)))
            .accessibilityIdentifier("zebraLine")
    }
}
