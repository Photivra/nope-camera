import NopeCore
import SwiftUI

/// The histogram (issue #47), the live camera readout (issue #52) and the zebra line (issue
/// #207), each on a dark backing, stacked. The camera shows it over the picture's top trailing
/// corner, and below the picture at accessibility text sizes, where it also holds the
/// false-color legend as a full-width block (docs/design/release-1.1-final.md, 12.3). It shows
/// nothing while none is on.
struct LiveAidsPanel: View {
    /// The camera model.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// The parts this panel shows when they are on: all of them by default. Over the picture
    /// the camera leaves out the ones that don't fit (``PictureOverlay``).
    let parts: Parts

    /// Whether the histogram and the readout are only slots that keep their room, drawn by
    /// ``MovableOverlaysLayer`` so they can be moved: over the picture. The zebra line is drawn
    /// here, and moved overlays keep clear of it.
    let holdsSlots: Bool

    /// The panel's parts that can be left out one by one.
    struct Parts: OptionSet, Hashable {
        /// The raw bits.
        let rawValue: Int

        /// Creates a set of parts from its bits.
        ///
        /// - Parameter rawValue: The bits.
        init(rawValue: Int) {
            self.rawValue = rawValue
        }

        /// The histogram.
        static let histogram = Parts(rawValue: 1 << 0)
        /// The live camera readout.
        static let readout = Parts(rawValue: 1 << 1)
        /// The zebra line.
        static let zebraLine = Parts(rawValue: 1 << 2)
        /// The waveform (issue #417).
        static let waveform = Parts(rawValue: 1 << 3)
        /// The vectorscope (issue #417).
        static let vectorscope = Parts(rawValue: 1 << 4)
        /// Every part.
        static let all: Parts = [.histogram, .waveform, .vectorscope, .readout, .zebraLine]
    }

    /// The current text size: at accessibility sizes the panel is under the picture and holds
    /// the legend, which is over the picture otherwise.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the panel.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - parts: The parts to show when they are on; all of them by default.
    ///   - holdsSlots: Whether the histogram and the readout are slots for
    ///     ``MovableOverlaysLayer``: over the picture.
    init(model: CameraModel, settings: NopeSettings, parts: Parts = .all, holdsSlots: Bool = false) {
        self.model = model
        self.settings = settings
        self.parts = parts
        self.holdsSlots = holdsSlots
    }

    /// The parts that are on and have something to show now.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    static func shownParts(_ model: CameraModel, _ settings: NopeSettings) -> Parts {
        var parts: Parts = []
        if model.live.needs.contains(.histogram), model.live.analysis?.histogram != nil { parts.insert(.histogram) }
        if waveformContent(model) != nil { parts.insert(.waveform) }
        if model.live.needs.contains(.vectorscope), model.live.analysis?.vectorscope != nil { parts.insert(.vectorscope) }
        if model.live.showsStats, model.live.stats != nil { parts.insert(.readout) }
        if showsZebraLine(model, settings) { parts.insert(.zebraLine) }
        return parts
    }

    /// What the waveform shows now: the brightness graph or the three color graphs, by the style
    /// that is measured, or `nil` while the waveform is off or has nothing to show. The color
    /// graphs have nothing to show for frames whose color can't be read.
    ///
    /// - Parameter model: The camera model.
    static func waveformContent(_ model: CameraModel) -> WaveformView.Content? {
        WaveformView.Content(needs: model.live.needs, analysis: model.live.analysis)
    }

    /// Whether the panel has anything to show, so a layout can leave it out (and its spacing)
    /// otherwise.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    static func isShown(_ model: CameraModel, _ settings: NopeSettings) -> Bool {
        model.live.needs.contains(.histogram) || !model.live.needs.isDisjoint(with: [.waveform, .rgbParade, .vectorscope])
            || model.live.showsStats || showsZebraLine(model, settings) || showsLegend(model, settings)
    }

    /// Whether the zebra line is shown: while zebras are measured, and the scopes show. Clean view
    /// hides it with the other panels (design 12.5) unless the person keeps the scopes there (issue #447).
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    static func showsZebraLine(_ model: CameraModel, _ settings: NopeSettings) -> Bool {
        model.live.needs.contains(.zebras) && model.shownTools(keeping: settings.cleanViewTools).contains(.scopes)
    }

    /// Whether the false-color legend is shown: while false color is measured, and the scopes show, as
    /// for the zebra line.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    static func showsLegend(_ model: CameraModel, _ settings: NopeSettings) -> Bool {
        model.live.needs.contains(.falseColor) && model.shownTools(keeping: settings.cleanViewTools).contains(.scopes)
    }

    /// The histogram, the readout, the zebra line and, at accessibility sizes, the legend.
    var body: some View {
        VStack(alignment: .trailing, spacing: NopeSpace.xs) {
            if parts.contains(.histogram) {
                movable(.histogram)
            }
            if parts.contains(.waveform) {
                movable(.waveform)
            }
            if parts.contains(.vectorscope) {
                movable(.vectorscope)
            }
            if parts.contains(.readout) {
                movable(.liveReadout)
            }
            if parts.contains(.zebraLine), Self.showsZebraLine(model, settings) {
                if holdsSlots {
                    ZebraLine(level: model.live.zebraLevel, map: model.live.analysis?.zebras)
                        .blocksMovedOverlays()
                } else {
                    ZebraLine(level: model.live.zebraLevel, map: model.live.analysis?.zebras)
                }
            }
            if dynamicTypeSize.isAccessibilitySize, Self.showsLegend(model, settings) {
                FalseColorLegend(map: model.live.analysis?.falseColor, isApproximate: model.falseColorIsApproximate, isFullWidth: true)
            }
        }
    }
}

extension LiveAidsPanel {
    /// The histogram, the waveform, the vectorscope or the readout, or its slot for
    /// ``MovableOverlaysLayer``.
    ///
    /// - Parameter overlay: The overlay.
    @ViewBuilder private func movable(_ overlay: MovableOverlay) -> some View {
        if holdsSlots {
            MovableOverlayContent(overlay, model: model, settings: settings)
                .movableOverlaySlot(overlay)
        } else {
            MovableOverlayContent(overlay, model: model, settings: settings)
        }
    }
}

/// The live histogram with its clipping indicators: white bars on a dark backing, what it measures
/// under it ("Preview", because it isn't the RAW, or "Log signal" while the camera records Log;
/// decision V19), and a warning with a symbol
/// and words for clipped highlights or shadows (issue #47).
///
/// VoiceOver reads it as one element whose value says what is clipped, on request; changes
/// aren't announced.
struct HistogramView: View {
    /// The histogram.
    let histogram: Histogram

    /// What it measures.
    let signal: HistogramSignal

    /// The size of the graph, in points; it grows with the text size.
    @ScaledMetric(relativeTo: .caption2) private var graphWidth: CGFloat = 128

    /// The graph's height, in points.
    @ScaledMetric(relativeTo: .caption2) private var graphHeight: CGFloat = 48

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - histogram: The histogram.
    ///   - signal: What it measures (`CameraModel.histogramSignal`).
    init(histogram: Histogram, signal: HistogramSignal) {
        self.histogram = histogram
        self.signal = signal
    }

    /// The graph, its caption and the clipping warnings.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            graph
                // At most the width it is offered: at the largest text sizes the scaled width
                // was wider than a 375-point screen and pushed the scrolling layout off it.
                .frame(idealWidth: graphWidth, maxWidth: graphWidth)
                .frame(height: graphHeight)
            HistogramText.caption(of: signal)
                .font(.caption2)
                .foregroundStyle(NopeColor.label)
            let clipping = histogram.clipping
            if clipping.highlights {
                warning(Text("Highlights clipped", bundle: .module, comment: "Warning under the live histogram: part of the preview is pure white."), systemImage: "sun.max.trianglebadge.exclamationmark")
            }
            if clipping.shadows {
                warning(Text("Shadows clipped", bundle: .module, comment: "Warning under the live histogram: part of the preview is pure black."), systemImage: "moon.circle")
            }
        }
        .padding(NopeSpace.xs)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Histogram", bundle: .module, comment: "Name of the live brightness histogram over the picture, and of its switch."))
        .accessibilityValue(HistogramText.description(of: histogram.clipping))
        .accessibilityIdentifier("histogram")
    }

    /// The bars, each bin's height relative to the tallest.
    private var graph: some View {
        Canvas { context, size in
            let bins = histogram.bins
            let tallest = bins.max() ?? 0
            guard tallest > 0 else { return }
            let width = size.width / CGFloat(bins.count)
            var path = Path()
            for (index, share) in bins.enumerated() {
                let height = size.height * CGFloat(share / tallest)
                path.addRect(CGRect(x: CGFloat(index) * width, y: size.height - height, width: width, height: height))
            }
            context.fill(path, with: .color(NopeColor.pictureGuide.opacity(0.85)))
        }
        .overlay(alignment: .bottom) { Rectangle().fill(NopeColor.pictureGuide.opacity(0.5)).frame(height: 1) }
    }

    /// One clipping warning: amber, with a symbol and words.
    ///
    /// - Parameters:
    ///   - text: The words.
    ///   - systemImage: The SF Symbol.
    private func warning(_ text: Text, systemImage: String) -> some View {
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

/// The histogram's caption, and its words for VoiceOver.
enum HistogramText {
    /// What the histogram measures (string VT61).
    ///
    /// - Parameter signal: The signal.
    static func caption(of signal: HistogramSignal) -> Text {
        switch signal {
        case .preview:
            Text("Preview", bundle: .module, comment: "Caption under the live histogram: it measures the live preview, not the RAW file.")
        case .log:
            Text("Log signal", tableName: "Honesty", bundle: .module, comment: "Caption under the live histogram while the camera records Apple Log video: it measures the Log picture as it is recorded, not the look the viewfinder shows (issue #22, string VT61). Log is the usual term in film making; keep it. Approved by the maintainer, 2026-12-23.")
        }
    }

    /// What is clipped, such as "Highlights clipped", or "No clipping".
    ///
    /// - Parameter clipping: The clipping.
    static func description(of clipping: ClippingState) -> Text {
        switch (clipping.highlights, clipping.shadows) {
        case (true, true):
            Text("Highlights and shadows clipped", bundle: .module, comment: "VoiceOver value of the live histogram: parts of the preview are pure white and parts pure black.")
        case (true, false):
            Text("Highlights clipped", bundle: .module, comment: "Warning under the live histogram: part of the preview is pure white.")
        case (false, true):
            Text("Shadows clipped", bundle: .module, comment: "Warning under the live histogram: part of the preview is pure black.")
        case (false, false):
            Text("No clipping", bundle: .module, comment: "VoiceOver value of the live histogram when no part of the preview is pure white or pure black.")
        }
    }
}

/// The live camera readout ("stats for nerds", issue #52): one name and value per line, in small
/// type with tabular digits, on a dark backing.
///
/// VoiceOver reads it as one element, as the histogram and the legend: its name, then every line,
/// name then value (``LiveReadoutText/spokenValue(of:)``); changes aren't announced. That element
/// carries the Move actions (``MovableOverlaysLayer``), so it is one touch target the size of the
/// readout; with the actions on each line, each small line counted as a control too small to
/// touch (owner's decision of 2026-12-21, issue #259). 1.1.0 read it line by line.
struct LiveReadoutView: View {
    /// The lines.
    let rows: [LiveReadoutText.Row]

    /// The space between lines, in points: one point, so the lines read as one dense block of
    /// small type, as a camera's readout does.
    static let lineSpacing: CGFloat = 1

    /// The widest the readout gets, in points at the default text size; longer values wrap. It
    /// holds the longest exposure line ("1/71,429 s · ISO 12,096 · f/1.48 · Custom") on one line, so
    /// the readout doesn't change its height as the exposure changes.
    static let widest: CGFloat = 340

    /// ``widest``, growing with the text size.
    @ScaledMetric(relativeTo: .caption2) private var scaledWidest: CGFloat = Self.widest

    /// The width the picture leaves the readout, in points.
    @Environment(\.liveReadoutRoom) private var room

    /// Creates the readout.
    ///
    /// - Parameter rows: The lines.
    init(rows: [LiveReadoutText.Row]) {
        self.rows = rows
    }

    /// The lines.
    var body: some View {
        // Without a limit the longest value set the readout's width: a camera with zero shutter lag
        // and responsive capture on lists six names after Processing Off, wider than any iPhone,
        // so the readout never fitted and never showed (``PictureOverlay``).
        WidthLimitLayout(limit: min(scaledWidest, room)) {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: NopeSpace.xs, verticalSpacing: Self.lineSpacing) {
                ForEach(rows) { row in
                    GridRow {
                        Text(row.name)
                            .foregroundStyle(NopeColor.label.opacity(0.85))
                        Text(row.value)
                            .foregroundStyle(NopeColor.label)
                            .monospacedDigit()
                    }
                }
            }
            .font(.caption2)
            .padding(NopeSpace.xs)
            .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LiveReadoutText.title)
        .accessibilityValue(LiveReadoutText.spokenValue(of: rows))
        .accessibilityIdentifier("liveReadout")
        // The readout's Move actions, on the one element (``MovableOverlaysLayer``).
        .movableOverlayActionsFromEnvironment()
    }
}

extension EnvironmentValues {
    /// The width the live readout may take where it is drawn, in points: over the picture,
    /// ``PictureOverlay`` sets what the picture leaves it. Without a limit elsewhere.
    @Entry var liveReadoutRoom: CGFloat = .infinity
}

/// One view at its own width up to a limit; past the limit it is offered the limit, so its text
/// wraps, also where the view is asked for its natural size (`fixedSize()`).
struct WidthLimitLayout: Layout {
    /// The widest the view gets, in points.
    let limit: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter limit: The widest the view gets, in points.
    init(limit: CGFloat) {
        self.limit = limit
    }

    /// The width to offer the view.
    ///
    /// - Parameters:
    ///   - proposed: The width offered to the layout, or `nil` for the natural width.
    ///   - limit: The limit, in points.
    /// - Returns: The smaller of the two.
    static func offered(_ proposed: CGFloat?, limit: CGFloat) -> CGFloat {
        min(proposed ?? .infinity, limit)
    }

    /// The view's size in the width offered.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = ProposedViewSize(width: Self.offered(proposal.width, limit: limit), height: proposal.height)
        return subviews.reduce(CGSize.zero) { _, view in view.sizeThatFits(offer) }
    }

    /// Places the view in the whole of the space.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.forEach { $0.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
    }
}

/// The live readout's lines: names and values in words, from what the hardware reports.
@MainActor
enum LiveReadoutText {
    /// What VoiceOver reads as the readout's value: every line, name then value, in order, as a
    /// list in the person's language, such as "Exposure, 1/120 s · ISO 100, Focus, 0.50".
    ///
    /// - Parameter rows: The lines.
    /// - Returns: The words.
    static func spokenValue(of rows: [Row]) -> String {
        rows.map { [$0.name, $0.value].formatted(.list(type: .and, width: .narrow)) }
            .formatted(.list(type: .and, width: .narrow))
    }

    /// One line of the readout.
    struct Row: Identifiable, Equatable {
        /// A stable identifier, such as "iso".
        let id: String
        /// The value's name.
        let name: String
        /// The value.
        let value: String

        /// Creates a line.
        ///
        /// - Parameters:
        ///   - id: A stable identifier.
        ///   - name: The value's name.
        ///   - value: The value.
        init(id: String, name: String, value: String) {
            self.id = id
            self.name = name
            self.value = value
        }
    }

    /// The readout's name, "Live Camera Readout".
    static var title: Text {
        Text("Live Camera Readout", bundle: .module, comment: "Name of the optional overlay that lists the camera's live technical values (shutter, ISO, focus, white balance, and so on), and of its switch.")
    }

    /// The readout's short name in the quick-controls tray, "Readout".
    static var shortTitle: Text {
        Text("Readout", bundle: .module, comment: "Name of the live camera readout in the quick-controls tray, where space is short; the full name is Live Camera Readout.")
    }

    /// The readout's lines for a reading: several values share a line, separated by " · ", so
    /// the readout stays small over the picture.
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - lens: The lens in use, or `nil`.
    ///   - format: The format of the next photo, or `nil`; its name says whether it is Bayer RAW.
    ///   - savedFormats: The selected formats, in display order; the name says which files the
    ///     photo is saved as (``FormatChip/spokenName(for:savedFormats:)``).
    static func rows(for reading: CameraStatsReading, lens: Lens?, format: CaptureFormat?, savedFormats: [PhotoFormat]) -> [Row] {
        let formatName = format.map { FormatChip.spokenName(for: $0, savedFormats: savedFormats) }
        return cameraRows(reading, frameRate: nil)
            + [lensRow(reading, lens: lens, formatName: formatName), processingRow(reading)]
            + systemRows(reading, readiness: readiness(reading.isReadyToCapture))
    }

    /// What the readout shows of a recording, in Video.
    struct Recording {
        /// What the camera is configured to record.
        let plan: VideoPlan

        /// Whether a recording is under way.
        let isRecording: Bool

        /// Whether a recording can start now (`CameraModel.canStartRecording`).
        let canStart: Bool

        /// The timecode now, while it is shown and the camera records, or `nil`.
        let timecode: MovieTimecode?

        /// Whether the recording holds the exposure the camera set (`ManualControlsModel.holdsAutomatic(_:)`
        /// for ISO or the shutter).
        let holdsExposure: Bool

        /// Whether the recording holds the white balance the camera set
        /// (`CameraModel.holdsAutomaticWhiteBalance`).
        let holdsWhiteBalance: Bool

        /// Whether the shutter's angle follows its speed (`VideoSettings.showsShutterAngle`).
        let showsShutterAngle: Bool

        /// Creates the values.
        ///
        /// - Parameters:
        ///   - plan: What the camera is configured to record.
        ///   - isRecording: Whether a recording is under way.
        ///   - canStart: Whether a recording can start now.
        ///   - timecode: The timecode now, or `nil`.
        ///   - holdsExposure: Whether the exposure is held. Defaults to `false`.
        ///   - holdsWhiteBalance: Whether the white balance is held. Defaults to `false`.
        ///   - showsShutterAngle: Whether the shutter's angle follows its speed. Defaults to `false`.
        init(
            plan: VideoPlan, isRecording: Bool, canStart: Bool, timecode: MovieTimecode?, holdsExposure: Bool = false,
            holdsWhiteBalance: Bool = false, showsShutterAngle: Bool = false
        ) {
            self.plan = plan
            self.isRecording = isRecording
            self.canStart = canStart
            self.timecode = timecode
            self.holdsExposure = holdsExposure
            self.holdsWhiteBalance = holdsWhiteBalance
            self.showsShutterAngle = showsShutterAngle
        }
    }

    /// The seconds between two readings of the timecode in the readout, which changes as often as
    /// its other values (AGENTS.md, "Battery"); the clock on the status line counts every frame.
    static let timecodeInterval: TimeInterval = 0.25

    /// The readout's lines in Video (docs/design/release-1.3.md, section 4b): the shutter has its
    /// angle too while the person asks for it, and the recording's format has a line of its own.
    ///
    /// Processing Off is left out: it lists the photo output's features, and there is no photo
    /// output in Video, so "All" would claim more than is true of a format the camera processes.
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - lens: The lens in use, or `nil`.
    ///   - recording: What is recorded.
    static func rows(for reading: CameraStatsReading, lens: Lens?, recording: Recording) -> [Row] {
        var rows: [Row] = []
        if let timecode = recording.timecode {
            rows.append(Row(id: "timecode", name: String(localized: VideoTimecodeText.timecode), value: timecode.text))
        }
        rows += cameraRows(
            reading, frameRate: recording.showsShutterAngle ? recording.plan.frameRate : nil, holdsExposure: recording.holdsExposure,
            holdsWhiteBalance: recording.holdsWhiteBalance || recording.plan.holdsWhiteBalance)
        rows.append(lensRow(reading, lens: lens, formatName: nil))
        rows.append(Row(
            id: "format", name: string("Format", "Live readout line in Video: what is recorded, such as Apple Log · ProRes 422 HQ · 4K · 30 fps (issue #22)."),
            value: FactLine.joined(VideoText.formatValues(recording.plan))))
        let recordingNow = String(localized: "Live readout: Recording", defaultValue: "Recording", bundle: .module, comment: "Live readout value: the camera is recording a video now (issue #22).")
        return rows + systemRows(reading, readiness: recording.isRecording ? recordingNow : readiness(recording.canStart))
    }

    /// The lines Photo and Video share: exposure, bias, focus, white balance and gains.
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - frameRate: The recording's frame rate while its angle is shown, or `nil`.
    ///   - holdsExposure: Whether the recording holds the exposure. Defaults to `false`.
    ///   - holdsWhiteBalance: Whether the recording holds the white balance. Defaults to `false`.
    private static func cameraRows(
        _ reading: CameraStatsReading, frameRate: VideoFrameRate?, holdsExposure: Bool = false, holdsWhiteBalance: Bool = false
    ) -> [Row] {
        [
            exposureRow(reading, frameRate: frameRate, isHeld: holdsExposure), biasRow(reading), focusRow(reading),
            whiteBalanceRow(reading, isHeld: holdsWhiteBalance), gainsRow(reading),
        ]
    }

    /// The lens, the zoom factor and, in Photo, the format.
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - lens: The lens in use, or `nil`.
    ///   - formatName: The format of the next photo, or `nil`.
    private static func lensRow(_ reading: CameraStatsReading, lens: Lens?, formatName: String?) -> Row {
        let values = [lens.map { LensName.string(for: $0) }, zoom(reading.zoomFactor), formatName]
        return Row(id: "lens", name: string("Lens", "Live readout line: the lens in use, the zoom factor and the format of the next photo."), value: joined(values.compactMap { $0 }))
    }

    /// "Ready" or "Not Ready".
    ///
    /// - Parameter isReady: Whether the camera can take a photo, or start recording, now.
    private static func readiness(_ isReady: Bool) -> String {
        isReady
            ? string("Ready", "Live readout value: the camera can take a photo now.")
            : string("Not Ready", "Live readout value: the camera can't take a photo yet.")
    }

    /// The status, then Low Power Mode and the torch where they apply.
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - readiness: Whether the camera is ready, in words.
    private static func systemRows(_ reading: CameraStatsReading, readiness: String) -> [Row] {
        var rows = [
            Row(
                id: "status", name: string("Status", "Live readout line: whether the camera can take a photo now, and the camera system's pressure level from heat or power."),
                value: joined([readiness, name(of: reading.systemPressure)]))
        ]
        if reading.isLowPowerMode {
            rows.append(Row(id: "lowPower", name: string("Low Power Mode", "Live readout line: the device's Low Power Mode, shown only while it is on. Use the system's name for Low Power Mode."), value: on))
        }
        if let torch = reading.torchLevel {
            rows.append(Row(
                id: "torch", name: string("Torch", "Live readout line: the torch (steady light) level, as a percentage, or Off."),
                value: torch > 0 ? torch.formatted(.percent.precision(.fractionLength(0))) : off))
        }
        return rows
    }

    /// Shutter, ISO, aperture and exposure mode, such as "1/120 · ISO 100 · f/1.8 · Auto"; in Video
    /// the shutter's angle follows its speed, as in "1/60 · 180° · ISO 100".
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - frameRate: The recording's frame rate while its angle is shown, or `nil`. Defaults to `nil`.
    ///   - isHeld: Whether the recording holds what the camera set. Defaults to `false`.
    static func exposureRow(_ reading: CameraStatsReading, frameRate: VideoFrameRate? = nil, isHeld: Bool = false) -> Row {
        let angle = frameRate.flatMap { ShutterAngle.degrees(exposureDuration: reading.exposureDuration, frameRate: $0) }
        // "ISO" is the same in every launch language.
        let values = [ControlText.shutter(reading.exposureDuration)] + (angle.map { [ControlText.angle($0)] } ?? []) + [
            "ISO " + ControlText.value(reading.iso, of: .iso),
            ControlText.value(reading.aperture, of: .aperture), isHeld ? ControlText.held : name(of: reading.exposureMode),
        ]
        return Row(id: "exposure", name: string("Exposure", "Live readout line: shutter, ISO, aperture and how exposure is controlled now (Auto, Locked, Held or Custom)."), value: joined(values))
    }

    /// The exposure bias and the meter offset, such as "+0.3 EV / −0.7 EV".
    ///
    /// - Parameter reading: The hardware's values.
    static func biasRow(_ reading: CameraStatsReading) -> Row {
        Row(
            id: "bias", name: string("Bias / Offset", "Live readout line: the exposure compensation set, then how far the metered exposure is from the camera's target, both in EV."),
            value: ControlText.meter(reading.exposureBias) + " / " + ControlText.meter(reading.exposureOffset))
    }

    /// The relative focus position, the focus mode and the near focus limit when it is on.
    ///
    /// - Parameter reading: The hardware's values.
    static func focusRow(_ reading: CameraStatsReading) -> Row {
        var values = [reading.lensPosition.formatted(.number.precision(.fractionLength(2))), focusModeName(reading)]
        if reading.focusRange == .near {
            values.append(string("Near Limit", "Live readout value: autofocus is limited to near subjects."))
        }
        return Row(id: "focus", name: ControlText.name(.focus), value: joined(values))
    }

    /// The white balance temperature and tint and its mode, such as "5,200 K / +3 · Auto".
    ///
    /// - Parameters:
    ///   - reading: The hardware's values.
    ///   - isHeld: Whether a locked white balance is one the recording holds. Defaults to `false`.
    static func whiteBalanceRow(_ reading: CameraStatsReading, isHeld: Bool = false) -> Row {
        let temperatureAndTint = reading.whiteBalance.map {
            ControlText.value($0.temperature, of: .whiteBalance) + " / " + signed($0.tint, fractionLength: 0)
        } ?? notAvailable
        return Row(
            id: "whiteBalance", name: string("White Balance / Tint", "Live readout line: the white balance temperature in kelvin and the tint, then how white balance is controlled now (Auto, Locked or Held)."),
            value: joined([temperatureAndTint, reading.whiteBalanceMode == .auto ? auto : isHeld ? ControlText.held : locked]))
    }

    /// The white balance gains, such as "R 1.92 G 1.00 B 1.71".
    ///
    /// - Parameter reading: The hardware's values.
    static func gainsRow(_ reading: CameraStatsReading) -> Row {
        let gains = reading.gains
        // The channel letters R, G and B are the same in every launch language.
        return Row(
            id: "gains", name: string("Gains", "Live readout line: the white balance gains for the red, green and blue channels."),
            value: "R \(fixed(gains.red)) G \(fixed(gains.green)) B \(fixed(gains.blue))")
    }

    /// The processing features that are off: "All", or their names.
    ///
    /// - Parameter reading: The hardware's values.
    static func processingRow(_ reading: CameraStatsReading) -> Row {
        let off = reading.processingOff
        let value: String =
            if off.count == ProcessingFeature.allCases.count {
                string("All", "Live readout value: every listed processing feature is off.")
            } else if off.isEmpty {
                string("None", "Live readout value: no processing feature is off.")
            } else {
                off.map(name(of:)).formatted(.list(type: .and, width: .narrow))
            }
        return Row(id: "processingOff", name: string("Processing Off", "Live readout line: the camera processing features that are off, as the hardware reports them."), value: value)
    }

    /// A zoom factor, such as "1.0×".
    ///
    /// - Parameter factor: The zoom factor.
    static func zoom(_ factor: Double) -> String {
        // The × notation is the same in every launch language.
        fixed(factor, fractionLength: 1) + "×"
    }

    /// Values on one line, separated by " · ".
    ///
    /// - Parameter values: The values.
    static func joined(_ values: [String]) -> String {
        values.joined(separator: " · ")
    }

    /// The name of an exposure mode reading.
    ///
    /// - Parameter mode: The mode.
    static func name(of mode: ExposureModeReading) -> String {
        switch mode {
        case .auto: auto
        case .locked: locked
        case .custom: string("Custom", "Live readout value: exposure is set to a custom ISO and shutter (manual).")
        }
    }

    /// The focus mode, or "Moving" while the lens is moving.
    ///
    /// - Parameter reading: The hardware's values.
    static func focusModeName(_ reading: CameraStatsReading) -> String {
        if reading.isAdjustingFocus { return string("Moving", "Live readout value: the lens is moving to focus.") }
        switch reading.focusMode {
        case .continuousAuto: return string("Continuous", "Live readout value: continuous autofocus.")
        case .auto: return string("Single", "Live readout value: autofocus once, then hold.")
        case .locked: return locked
        }
    }

    /// The name of a pressure level.
    ///
    /// - Parameter pressure: The level.
    static func name(of pressure: SystemPressureReading) -> String {
        switch pressure {
        case .nominal: string("Nominal", "Live readout value: the camera system's pressure level is normal.")
        case .fair: string("Fair", "Live readout value: the camera system's pressure level is slightly raised.")
        case .serious: string("Serious", "Live readout value: the camera system's pressure level is high.")
        case .critical: string("Critical", "Live readout value: the camera system's pressure level is critical.")
        case .shutdown: string("Shutdown", "Live readout value: the camera system is stopping the camera because of pressure.")
        }
    }

    /// The short name of a processing feature.
    ///
    /// - Parameter feature: The feature.
    static func name(of feature: ProcessingFeature) -> String {
        switch feature {
        case .qualityPrioritization: string("Quality priority", "Live readout: the camera feature that favors quality over speed, which can merge several frames.")
        case .appleProRAW: string("Processed RAW", "Live readout: the camera's processed, demosaiced RAW format (not the single-frame Bayer RAW).")
        case .zeroShutterLag: string("Zero shutter lag", "Live readout: the camera feature that takes the photo from frames buffered before the press.")
        case .responsiveCapture: string("Responsive capture", "Live readout: the camera feature that overlaps captures for speed.")
        case .deferredDelivery: string("Deferred processing", "Live readout: the camera feature that finishes processing a photo later.")
        case .constantColor: string("Constant color", "Live readout: the camera feature that corrects colors under mixed light.")
        case .contentAwareDistortionCorrection: string("Content-aware distortion fix", "Live readout: the camera feature that corrects distortion based on what is in the picture.")
        case .geometricDistortionCorrection: string("Lens distortion fix", "Live readout: the camera feature that corrects the lens's geometric distortion.")
        }
    }

    /// A number with a fixed number of decimals, such as "1.92".
    ///
    /// - Parameters:
    ///   - value: The number.
    ///   - fractionLength: The decimals.
    static func fixed(_ value: Double, fractionLength: Int = 2) -> String {
        value.formatted(.number.precision(.fractionLength(fractionLength)))
    }

    /// A number with its sign, such as "+3".
    ///
    /// - Parameters:
    ///   - value: The number.
    ///   - fractionLength: The decimals.
    static func signed(_ value: Double, fractionLength: Int) -> String {
        value.formatted(.number.precision(.fractionLength(fractionLength)).sign(strategy: .always(includingZero: false)))
    }

    /// A localized string from this module's catalog.
    ///
    /// - Parameters:
    ///   - key: The English text, which is the key.
    ///   - comment: The translator comment.
    private static func string(_ key: String.LocalizationValue, _ comment: StaticString) -> String {
        String(localized: key, bundle: .module, comment: comment)
    }

    /// "Auto".
    private static var auto: String { String(localized: "Auto", bundle: .module, comment: "A control set automatically by the camera.") }
    /// "Locked".
    private static var locked: String { string("Locked", "Live readout value: the control is locked at its current value.") }
    /// "On".
    private static var on: String { string("On", "Live readout value: a feature is on.") }
    /// "Off".
    private static var off: String { string("Off", "Live readout value: a feature is off.") }
    /// "Not available".
    private static var notAvailable: String { String(localized: "n/a", bundle: .module, comment: "Short for not available: this lens can't set this control. Shown in a small grid slot.") }
}
