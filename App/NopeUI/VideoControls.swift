import NopeCore
import SwiftUI

/// The Photo and Video button (decision V27; docs/design/release-1.3.md, section 1): round, in
/// Switch Camera's size and style, after it in the lens row. Its symbol and name say what a tap
/// does. Shown only while `VideoModel.offersModeButton` is `true`.
///
/// Dimmed while a recording, a series or a photo is under way
/// (`CameraModel.cameraModeChangeBlocker`), with the reason as its VoiceOver hint.
struct CameraModeButton: View {
    /// How the button is drawn for its place on the camera.
    enum Presentation: Equatable {
        /// The symbol in a 44-point circle: the lens row and the column.
        case icon

        /// A full-width row with its name: the scrolling layout at accessibility text sizes.
        case row
    }

    /// The camera.
    let model: CameraModel

    /// How the button is drawn.
    let presentation: Presentation

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - presentation: How it is drawn for its place.
    init(model: CameraModel, presentation: Presentation = .icon) {
        self.model = model
        self.presentation = presentation
    }

    /// The button's accessibility identifier.
    static let identifier = "cameraModeButton"

    /// The symbol: the mode a tap changes to.
    ///
    /// - Parameter mode: The mode the camera is in.
    /// - Returns: An SF Symbol's name.
    static func systemImage(in mode: CameraMode) -> String {
        switch mode {
        case .photo: "video"
        case .video: "camera"
        }
    }

    /// The button.
    var body: some View {
        let blocker = model.cameraModeChangeBlocker
        styled
            .disabled(blocker != nil)
            .accessibilityHint(VideoText.hint(for: blocker) ?? Text(verbatim: ""))
            .accessibilityIdentifier(Self.identifier)
            .sensoryFeedback(NopeHaptic.cameraModeChanged, trigger: model.video.mode)
            .onChange(of: model.video.mode) { _, mode in
                AccessibilityNotification.Announcement(VideoText.name(of: mode)).post()
            }
    }

    /// The button in the style of its presentation.
    @ViewBuilder private var styled: some View {
        let name = Text(verbatim: VideoText.switchName(in: model.video.mode))
        let image = Self.systemImage(in: model.video.mode)
        switch presentation {
        case .icon:
            Button(action: change) {
                Label { name } icon: { Image(systemName: image) }
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .iconButtonSymbolSize()
            }
            .buttonStyle(NopeIconButtonStyle())
            .accessibilityShowsLargeContentViewer {
                Label { name } icon: { Image(systemName: image) }
            }
        case .row:
            Button(action: change) {
                CameraRowLabel(name: name, value: nil, systemImage: image)
            }
            .buttonStyle(NopeTileStyle(isOn: false, minHeight: NopeSize.scrollingRowButton))
        }
    }

    /// Changes to the other mode.
    private func change() {
        let model = model
        let mode: CameraMode = model.video.isOn ? .photo : .video
        Task { await model.send(.video(.setMode(mode))) }
    }
}

/// The button that takes a photo during a recording, in Last Photo's place (decision V18;
/// docs/design/release-1.3-ux.md, F7). Shown only while something records and the camera gives a photo
/// beside it (``isShown(state:photoFormat:)``). VoiceOver reads the photo's format as its value.
struct PhotoWhileRecordingButton: View {
    /// The camera.
    let model: CameraModel

    /// The button's accessibility identifier.
    static let identifier = "photoWhileRecording"

    /// Creates the button.
    ///
    /// - Parameter model: The camera.
    init(model: CameraModel) {
        self.model = model
    }

    /// Whether the button is on the camera.
    ///
    /// - Parameters:
    ///   - state: The recording.
    ///   - photoFormat: The format of a photo beside it, or `nil` when the camera takes none.
    /// - Returns: `true` while it records, also while the recording is paused.
    static func isShown(state: RecordingState, photoFormat: CaptureFormat?) -> Bool {
        RecordingPhase(state) != .none && photoFormat != nil
    }

    /// The button. It dims while the camera takes a photo and while too many wait to be saved.
    var body: some View {
        let name = Text("Take Photo", bundle: .module, comment: "VoiceOver and Voice Control name of the shutter button.")
        let model = model
        Button {
            Task { await model.send(.video(.takePhoto)) }
        } label: {
            Label { name } icon: { Image(systemName: "camera.shutter.button") }
                .labelStyle(.iconOnly)
                .font(.title3)
                .iconButtonSymbolSize()
        }
        .buttonStyle(NopeIconButtonStyle(size: NopeSize.photoWhileRecording))
        .disabled(!model.canTakePhotoWhileRecording)
        .accessibilityShowsLargeContentViewer {
            Label { name } icon: { Image(systemName: "camera.shutter.button") }
        }
        .accessibilityValue(Text(verbatim: model.video.photoFormat.map(VideoText.photoFormatName) ?? ""))
        .accessibilityIdentifier(Self.identifier)
    }
}

/// How far a recording is, as the camera screen shows and announces it.
enum RecordingPhase: Equatable {
    /// Nothing is recorded: before a recording, while it starts, and once it is being finished.
    case none
    /// The camera records.
    case recording
    /// The recording is paused.
    case paused

    /// Creates the phase of a recording.
    ///
    /// - Parameter state: The recording.
    init(_ state: RecordingState) {
        switch state {
        case .recording: self = .recording
        case .paused: self = .paused
        case .idle, .starting, .stopping, .saving, .saved, .failed: self = .none
        }
    }
}

/// The round button beside the record button that pauses a recording and lets it go on in the same
/// file. It keeps its place wherever Video has a pause (`CameraModel.hasRecordingPause`), dimmed
/// until a recording can be paused (`CameraModel.offersRecordingPause`), so it doesn't come and go
/// with each recording (the maintainer's decision of 2026-12-30). Not for a time-lapse.
struct RecordingPauseButton: View {
    /// The camera.
    let model: CameraModel

    /// The button's accessibility identifier.
    static let identifier = "pauseRecording"

    /// Creates the button.
    ///
    /// - Parameter model: The camera.
    init(model: CameraModel) {
        self.model = model
    }

    /// What a press does.
    ///
    /// - Parameter isPaused: Whether the recording is paused.
    /// - Returns: Resume while it is paused, otherwise Pause.
    static func intent(isPaused: Bool) -> VideoIntent {
        isPaused ? .resumeRecording : .pauseRecording
    }

    /// The button's symbol.
    ///
    /// - Parameter isPaused: Whether the recording is paused.
    /// - Returns: The SF Symbol's name. Resume has the record button's round shape rather than a
    ///   triangle, which would look as if it plays the video.
    static func symbol(isPaused: Bool) -> String {
        isPaused ? "record.circle" : "pause.fill"
    }

    /// The button.
    var body: some View {
        let isPaused = RecordingPhase(model.video.state) == .paused
        let name = VideoText.pauseButtonName(isPaused: isPaused)
        let symbol = Self.symbol(isPaused: isPaused)
        let model = model
        Button {
            Task { await model.send(.video(Self.intent(isPaused: isPaused))) }
        } label: {
            Label { Text(verbatim: name) } icon: { Image(systemName: symbol) }
                .labelStyle(.iconOnly)
                .font(.title3)
                .iconButtonSymbolSize()
        }
        .buttonStyle(NopeIconButtonStyle())
        .disabled(!model.offersRecordingPause)
        .accessibilityShowsLargeContentViewer {
            Label { Text(verbatim: name) } icon: { Image(systemName: symbol) }
        }
        .accessibilityIdentifier(Self.identifier)
    }
}

/// The lens row while the camera offers Photo and Video: Manual Controls, the lens buttons, Switch
/// Camera and the Photo and Video button, placed by ``VideoLensRow``.
///
/// With a fifth view, the row is the one in which Manual Controls shows its word: the view is
/// ``ManualControlsButton/wordRoom``, hidden, which only gives the wider word's width. The row then
/// asks for the width that keeps it uncrowded
/// (``VideoLensRow/widthForWord(manual:lenses:flip:mode:)``), so `ViewThatFits` takes it only where
/// there is room.
struct VideoLensRowLayout: Layout {
    /// Creates the layout. It holds no state.
    init() {}

    /// The row's size: the proposed width, or when none is proposed the controls' own with the
    /// smallest gaps, or the width the word needs; the tallest control's height.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The four controls, and the room for the word if it is shown.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let natural =
            sizes.count == 5
            ? VideoLensRow.widthForWord(
                manual: max(sizes[0].width, sizes[4].width), lenses: sizes[1].width, flip: sizes[2].width, mode: sizes[3].width)
            : sizes.map(\.width).reduce(0, +) + VideoLensRow.smallestGap * CGFloat(max(sizes.count - 1, 0))
        return CGSize(width: proposal.width ?? natural, height: sizes.map(\.height).max() ?? 0)
    }

    /// Places the controls.
    ///
    /// - Parameters:
    ///   - bounds: The row's frame.
    ///   - proposal: The proposed size.
    ///   - subviews: The four controls, and the room for the word if it is shown.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        guard widths.count >= 4 else { return }
        // The hidden room for the word lies under Manual Controls.
        for room in subviews.dropFirst(4) {
            room.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        }
        let origins = VideoLensRow.origins(
            manual: widths[0], lenses: widths[1], flip: widths[2], mode: widths[3], width: bounds.width)
        for (subview, origin) in zip(subviews, origins) {
            subview.place(at: CGPoint(x: bounds.minX + origin, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        }
    }
}

/// The status line in Video: the recording's clock and the format at the leading edge, the state pills at
/// the trailing one. The clock and the format are never cut: the pills fold into "+n" in the room the
/// two leave, and a LUT's name takes what is left then.
struct VideoStatusRowLayout: Layout {
    /// The space between the two parts, in points.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter spacing: The space between the two parts, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// The widths offered to the status and taken by the pills.
    ///
    /// - Parameters:
    ///   - width: The line's width.
    ///   - subviews: The status and the pills.
    /// - Returns: The two proposals.
    private func proposals(width: CGFloat, subviews: Subviews) -> [ProposedViewSize] {
        let least = subviews[0].sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        let room = ProposedViewSize(width: max(width - least - spacing, 0), height: nil)
        let pills = subviews[1].sizeThatFits(room).width
        return [ProposedViewSize(width: max(width - pills - (pills > 0 ? spacing : 0), 0), height: nil), room]
    }

    /// The width offered, and the height of the taller part. With no width offered it is the least one
    /// that holds the clock, the format and "+n", so `ViewThatFits` can tell whether they fit
    /// (``VideoStatusRow``).
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.reduce(spacing) { $0 + $1.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width }
        let sizes = zip(subviews, proposals(width: width, subviews: subviews)).map { $0.sizeThatFits($1) }
        return CGSize(width: width, height: sizes.map(\.height).max() ?? 0)
    }

    /// Places the status at the leading edge and the pills at the trailing one, each centered.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered = proposals(width: bounds.width, subviews: subviews)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: offered[0])
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: offered[1])
    }
}

/// A part of the status line in Video.
enum VideoStatusRowPart: CaseIterable {
    /// The clock, or what a save is doing.
    case clock
    /// The format's words, without the LUT's name.
    case format
    /// The state pills.
    case pills
}

/// Where the parts of ``VideoStatusRow`` are, so a test can check that none covers another.
struct VideoStatusRowParts: PreferenceKey {
    /// No part.
    static let defaultValue: [VideoStatusRowPart: Anchor<CGRect>] = [:]

    /// Creates the key; SwiftUI reads it by type.
    init() {}

    /// The parts of both.
    static func reduce(value: inout [VideoStatusRowPart: Anchor<CGRect>], nextValue: () -> [VideoStatusRowPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Says where a part of the status line in Video is (``VideoStatusRowParts``).
    ///
    /// - Parameter part: The part this view is.
    fileprivate func statusRowPart(_ part: VideoStatusRowPart) -> some View {
        anchorPreference(key: VideoStatusRowParts.self, value: .bounds) { [part: $0] }
    }
}

/// The whole status line in Video: the clock or the save's progress, the format with the LUT's name, and
/// the state pills. The clock and the format are never cut or covered. What gives way, in order: the
/// LUT's name is cut and the pills fold into "+n"; the format takes two lines, without the LUT's name,
/// which VoiceOver still hears; the two lines take the system font's condensed width, and up to the
/// default text size, where the line keeps the height of a control, also a slightly smaller size; the
/// format goes under the clock, on one line and then on two.
struct VideoStatusRow<Clock: View>: View {
    /// The recording's clock, or what a save is doing.
    let clock: Clock

    /// The format, or `nil` in clean view.
    let format: VideoFormat?

    /// The name of the LUT the video gets, or `nil` to show none.
    let styleName: String?

    /// Whether a recording is under way.
    let isRecording: Bool

    /// The state pills.
    let pills: [StatePill]

    /// The text size: at accessibility sizes the format is always under the clock.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - format: The format, or `nil` in clean view.
    ///   - styleName: The name of the LUT the video gets, or `nil` to show none.
    ///   - isRecording: Whether a recording is under way.
    ///   - pills: The state pills.
    ///   - clock: The recording's clock, or what a save is doing.
    init(format: VideoFormat?, styleName: String?, isRecording: Bool, pills: [StatePill], @ViewBuilder clock: () -> Clock) {
        self.format = format
        self.styleName = styleName
        self.isRecording = isRecording
        self.pills = pills
        self.clock = clock()
    }

    /// The first form that fits.
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            underEachOther()
        } else {
            ViewThatFits(in: .horizontal) {
                VideoStatusRowLayout(spacing: NopeSpace.xs) {
                    HStack(spacing: NopeSpace.xs) {
                        clock.fixedSize().statusRowPart(.clock)
                        status()
                    }
                    // In a stack of its own, so the layout always has the two parts, empty or not.
                    HStack(spacing: 0) { StatePillRow(pills: pills).statusRowPart(.pills) }
                }
                besideEachOther(.twoLines)
                ForEach(condensedScales, id: \.self) { besideEachOther(.condensed(scale: $0)) }
                // In the layout that asks how narrow its parts can be: a long LUT name is cut here, and
                // doesn't make the format take two lines.
                VideoStatusRowLayout(spacing: NopeSpace.xs) {
                    VStack(alignment: .leading, spacing: NopeSpace.xs) {
                        clock.fixedSize().statusRowPart(.clock)
                        status()
                    }
                    HStack(spacing: 0) { StatePillRow(pills: pills, isFolded: true).statusRowPart(.pills) }
                }
                underEachOther(.twoLines)
            }
            // A row of its own for each text size: a change of the size then swaps the whole line at once.
            // Without this the accessibility audit, which changes the size, found cut text in the form
            // that no longer fits (closed iPhone Duo, 6 of 6 audits; with it 0 of 6).
            .id(dynamicTypeSize)
        }
    }

    /// The sizes the condensed name is tried in, the largest first. Larger text isn't made smaller: the
    /// format goes under the clock instead.
    private var condensedScales: [CGFloat] {
        dynamicTypeSize <= .large ? VideoFormatStatus.condensedScales : [1]
    }

    /// The format after the clock, on two lines, before "+n".
    ///
    /// - Parameter form: How the format's name is set.
    private func besideEachOther(_ form: VideoFormatStatus.Form) -> some View {
        HStack(spacing: NopeSpace.xs) {
            clock.fixedSize().statusRowPart(.clock)
            status(form)
            Spacer(minLength: 0)
            StatePillRow(pills: pills, isFolded: true).statusRowPart(.pills)
        }
    }

    /// The format under the clock, beside "+n".
    ///
    /// - Parameter form: How the format's name is set. Defaults to one line.
    private func underEachOther(_ form: VideoFormatStatus.Form = .oneLine) -> some View {
        HStack(spacing: NopeSpace.xs) {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                clock.statusRowPart(.clock)
                status(form)
            }
            Spacer(minLength: 0)
            StatePillRow(pills: pills, isFolded: true).statusRowPart(.pills)
        }
    }

    /// The format, or nothing in clean view.
    ///
    /// - Parameter form: How its name is set. Defaults to one line.
    @ViewBuilder private func status(_ form: VideoFormatStatus.Form = .oneLine) -> some View {
        if let format {
            VideoFormatStatus(format: format, styleName: styleName, isRecording: isRecording, form: form)
        }
    }
}

/// The status line in Video on an iPhone held sideways, in the bar above the picture: the clock or the
/// save's progress, the format line and the state pills. The pills that don't fit beside the format line's
/// least width fold into "+n"; where even that is too wide, as with large text on a small iPhone, the format
/// line goes under the clock. No part covers another or leaves the line.
struct SidewaysVideoStatusRow<Clock: View, Line: View>: View {
    /// The recording's clock, or what a save is doing.
    let clock: Clock

    /// The format line, or nothing in clean view.
    let line: Line

    /// Whether there is a format line.
    let showsLine: Bool

    /// The state pills.
    let pills: [StatePill]

    /// The least width of the format line at the default text size, in points: the widest line of a format's
    /// name on two lines ("ProRes 422 Proxy ·", about 136 points, which another app on the package may show), and the backing's sides.
    static var defaultLeastLineWidth: CGFloat { 160 }

    /// The least width of the format line at the text size in use, in points.
    @ScaledMetric(relativeTo: .subheadline) private var leastLineWidth: CGFloat = Self.defaultLeastLineWidth

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - showsLine: Whether there is a format line: `false` in clean view.
    ///   - pills: The state pills.
    ///   - clock: The recording's clock, or what a save is doing.
    ///   - line: The format line.
    init(showsLine: Bool, pills: [StatePill], @ViewBuilder clock: () -> Clock, @ViewBuilder line: () -> Line) {
        self.showsLine = showsLine
        self.pills = pills
        self.clock = clock()
        self.line = line()
    }

    /// The first form that fits.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            VideoStatusRowLayout(spacing: NopeSpace.xs) {
                HStack(spacing: NopeSpace.xs) {
                    clock.fixedSize().statusRowPart(.clock)
                    formatLine
                }
                // In a stack of its own, so the layout always has the two parts, empty or not.
                HStack(spacing: 0) { StatePillRow(pills: pills).statusRowPart(.pills) }
            }
            HStack(spacing: NopeSpace.xs) {
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    clock.statusRowPart(.clock)
                    formatLine
                }
                Spacer(minLength: 0)
                StatePillRow(pills: pills, isFolded: true).statusRowPart(.pills)
            }
        }
    }

    /// The format line, at least as wide as its least width.
    @ViewBuilder private var formatLine: some View {
        if showsLine {
            line
                .statusRowPart(.format)
                .frame(minWidth: leastLineWidth, maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A line of values that takes the longest form of its text that fits two lines of the width it gets, each
/// in the status font on the picture's backing. The last form is never cut: it wraps.
struct TwoLineStatusText: View {
    /// The forms, the longest first.
    let forms: [String]

    /// The symbol before the text, or `nil` for none. The text says the same, for VoiceOver too.
    let symbol: String?

    /// The height two lines fit and three don't, at the default text size, in points: a line of
    /// Subheadline is 18 to 20 points high. No more than a target's 44 points, because the text takes
    /// all of it.
    @ScaledMetric(relativeTo: .subheadline) private var twoLines: CGFloat = NopeSize.minTarget

    /// Creates the text.
    ///
    /// - Parameters:
    ///   - forms: The forms, the longest first.
    ///   - symbol: The symbol before the text, or `nil` for none.
    init(forms: [String], symbol: String? = nil) {
        self.forms = forms
        self.symbol = symbol
    }

    /// The longest form that fits.
    var body: some View {
        ViewThatFits(in: .vertical) {
            ForEach(forms, id: \.self) { form in
                HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                    if let symbol {
                        Image(systemName: symbol)
                            .accessibilityHidden(true)
                    }
                    Text(verbatim: form)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(NopeFont.status)
                .modifier(VideoFormatLineBacking(isShown: true))
            }
        }
        .frame(maxHeight: twoLines)
        // What is shown can be shorter; VoiceOver always reads everything.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: forms.first ?? ""))
    }
}

/// The format line, in the shooting modes' place in Video (docs/design/release-1.3.md, section 3):
/// what the camera is configured to record, from `VideoModel.plan`, so it always agrees with the
/// file, the frame guide on the picture, and about how much time the free space holds. It wraps rather than truncating.
/// The format itself is named once on the camera, by ``VideoFormatStatus`` (the maintainer's decision of
/// 2026-12-28); the line names it only where it is the status too (``isFormatStatus``), and then
/// nothing else.
///
/// On an iPhone held sideways the line is in a pill beside the sound meter, along the picture's lower
/// edge (``isBesideMeter``, ``SidewaysVideoBottomRow``; issue #425, the maintainer's decision of 2026-12-29).
///
/// A tap opens Settings at the Format page. While a recording is under way, when the format can't
/// change, it is only text, and so it is in clean view, where it shows only if the person keeps it
/// (issue #447) and no control does.
struct VideoFormatLine: View {
    /// The camera.
    let model: CameraModel

    /// Whether the line is the format status, so it names the format and the LUT and nothing else: in
    /// the bar above the picture of an iPhone held sideways, which has no ``VideoFormatStatus``.
    let isFormatStatus: Bool

    /// The LUT's name to show where the line is the format status, or `nil` for none.
    let styleName: String?

    /// Whether it lies on the picture, on a backing of its own.
    let isOnPicture: Bool

    /// Whether it lies beside the sound meter of an iPhone held sideways (``SidewaysVideoBottomRow``):
    /// in the pills' text size, on a backing of its own.
    let isBesideMeter: Bool

    /// Opens Settings, or `nil` where it can't be opened.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - isFormatStatus: Whether it names the format and the LUT too.
    ///   - styleName: The LUT's name to show where it is the format status, or `nil` for none.
    ///   - isOnPicture: Whether it lies on the picture.
    ///   - isBesideMeter: Whether it lies beside the sound meter of an iPhone held sideways.
    init(
        model: CameraModel, isFormatStatus: Bool = false, styleName: String? = nil, isOnPicture: Bool = false,
        isBesideMeter: Bool = false
    ) {
        self.model = model
        self.isFormatStatus = isFormatStatus
        self.styleName = styleName
        self.isOnPicture = isOnPicture
        self.isBesideMeter = isBesideMeter
    }

    /// The seconds between two readings of the time left while recording: it is shown in minutes.
    private static let refreshInterval: TimeInterval = 15

    /// The line, or nothing before the camera runs.
    var body: some View {
        if let plan = model.video.plan {
            if case .recording = model.video.state {
                // The tick runs only while recording (AGENTS.md, "Battery").
                TimelineView(.periodic(from: .now, by: Self.refreshInterval)) { _ in
                    line(plan)
                        // VoiceOver hears once that the room is running out, when the line first
                        // says so, also when a recording starts with under a minute left.
                        .onChange(of: VideoText.isLastMinute(model.recordingSecondsLeft(at: .now)), initial: true) { _, isLast in
                            guard isLast else { return }
                            var announcement = AttributedString(VideoText.lastMinuteAnnouncement)
                            announcement.accessibilitySpeechAnnouncementPriority = .low
                            AccessibilityNotification.Announcement(announcement).post()
                        }
                }
            } else if model.isCleanView {
                // A tap there focuses.
                line(plan)
                    .allowsHitTesting(false)
            } else if let openSettingsAt, !model.video.state.isActive {
                Button {
                    openSettingsAt(.videoFormat)
                } label: {
                    line(plan)
                }
                .buttonStyle(.plain)
                .accessibilityHint(VideoText.formatLineHint)
                .accessibilityIdentifier(shownIdentifier)
            } else {
                line(plan)
            }
        }
    }

    /// The line's accessibility identifier.
    static let identifier = "videoFormatLine"

    /// The identifier of what is shown: the format status's where the line is the status, so the
    /// line beside the sound meter is the only format line on the screen.
    private var shownIdentifier: String {
        isFormatStatus ? VideoFormatStatus.identifier : Self.identifier
    }

    /// The line's text after the drive's symbol, where the recording goes to a drive, on its
    /// backing where it lies on the picture, in a 44-point target.
    ///
    /// - Parameter plan: What the camera is configured to record.
    @ViewBuilder private func line(_ plan: VideoPlan) -> some View {
        if isFormatStatus {
            statusLine(plan)
        } else {
            valuesLine(plan)
        }
    }

    /// Whether a recording is under way, paused or not, rather than started or ended only.
    private var isRecording: Bool {
        RecordingPhase(model.video.state) != .none
    }

    /// The line where it is the format status too: the format and the LUT's name, on at most two lines,
    /// without the LUT's name where both don't fit (``VideoText/statusLines(_:style:)``). The other
    /// values are beside the sound meter (``SidewaysVideoBottomRow``; issue #425).
    ///
    /// - Parameter plan: What the camera is configured to record.
    private func statusLine(_ plan: VideoPlan) -> some View {
        TwoLineStatusText(forms: VideoText.statusLines(plan, style: styleName.map(StatusLUTName.shortened)))
            .foregroundStyle(NopeColor.label)
            .nopeHitTarget()
            .accessibilityIdentifier(VideoFormatStatus.identifier)
    }

    /// The line apart from the format status, which names the format: every other value, on as many
    /// lines as it needs. Its text grows with the text size wherever it lies.
    ///
    /// - Parameter plan: What the camera is configured to record.
    private func valuesLine(_ plan: VideoPlan) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
            if let symbol = ExternalDriveText.symbol(for: model.video.place, isRecording: isRecording) {
                // The text says the same, for VoiceOver too.
                Image(systemName: symbol)
                    .accessibilityHidden(true)
            }
            Text(
                verbatim: VideoText.formatLine(
                    plan, namesFormat: false, place: model.video.place, isRecording: isRecording,
                    keepsLensData: model.keepsLensCorrectionDataInVideo, photo: isRecording ? model.video.photoFormat : nil,
                    guide: model.video.settings.frameGuide, secondsLeft: model.recordingSecondsLeft(at: .now)))
                .multilineTextAlignment(isBesideMeter ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
        }
            .font(isBesideMeter ? NopeFont.pill : NopeFont.status)
            .foregroundStyle(NopeColor.label)
            .accessibilityElement(children: .combine)
            // One line of the pill's text is under 18 points high, so with 5 points above and below it still
            // fits the pill's 28 points; two lines had about 3 points left (measured in the Simulator at 402
            // points, issue #439).
            .modifier(VideoFormatLineBacking(isShown: isOnPicture || isBesideMeter, verticalMargin: isBesideMeter ? 5 : 0))
            // Room for the target above and below the pill, the same however many lines it has, so the
            // pill's lower edge stays level with the meter's.
            .padding(.vertical, isBesideMeter ? SidewaysVideoRow.targetReach : 0)
            .nopeHitTarget()
            .accessibilityIdentifier(Self.identifier)
    }
}

/// The format's name with its codec, first on the status line in Video, in the photo format's place
/// (docs/design/release-1.3.md, section 4b). A tap opens Settings at the Format page. While a
/// recording is under way, when the format can't change, it is only text.
///
/// The LUT in use is named after the format, as in Photo (``FormatChip``; the maintainer's decision
/// of 2026-12-28), and a long name is shown the same way (``StatusLineWithLUT``).
struct VideoFormatStatus: View {
    /// How the format's name is set, from the widest to the narrowest. The words are always whole.
    enum Form: Equatable {
        /// On one line, with the LUT's name.
        case oneLine
        /// On two lines, without the LUT's name.
        case twoLines
        /// On two lines in the system font's condensed width, at a part of the text's size, without the LUT's name.
        case condensed(scale: CGFloat)
    }

    /// The sizes the condensed name is tried in, as parts of the text's size, the largest first: 12 points
    /// at least at the default size (15 points, Subheadline).
    static let condensedScales: [CGFloat] = [1, 0.9, 0.8]

    /// The format.
    let format: VideoFormat

    /// The name of the LUT the video gets, or `nil` to show none.
    let styleName: String?

    /// Whether a recording is under way.
    let isRecording: Bool

    /// How the format's name is set.
    let form: Form

    /// Whether the status is drawn over the picture, where it gets a backing.
    @Environment(\.isStatusOnPicture) private var isOnPicture

    /// Opens Settings, or `nil` where it can't be opened.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// The text size: below the accessibility sizes the format keeps one line, and the LUT's name and
    /// the pills give way.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the status.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - styleName: The name of the LUT the video gets, or `nil` to show none.
    ///   - isRecording: Whether a recording is under way.
    ///   - form: How the format's name is set. Defaults to one line.
    init(format: VideoFormat, styleName: String? = nil, isRecording: Bool, form: Form = .oneLine) {
        self.form = form
        self.format = format
        self.styleName = styleName
        self.isRecording = isRecording
    }

    /// The status's accessibility identifier.
    static let identifier = "videoFormatStatus"

    /// The status's VoiceOver value: the format, then "LUT: Warm", as in Photo.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - styleName: The LUT's name, or `nil`.
    /// - Returns: The value.
    static func spokenValue(for format: VideoFormat, styleName: String?) -> String {
        ([VideoText.name(of: format)] + [styleName.map { PictureStyleText.announcement(name: $0) }].compactMap { $0 })
            .joined(separator: ", ")
    }

    /// The format's name on two lines: "Apple Log ·" and "ProRes 422 HQ". A name of one part and more than
    /// two words breaks where its longer line is shortest: "ProRes" and "RAW HQ". ProRes RAW keeps one line.
    ///
    /// - Parameter format: The format.
    /// - Returns: The name.
    static func twoLineName(of format: VideoFormat) -> String {
        let name = VideoText.name(of: format)
        guard !name.contains("· ") else { return name.replacing("· ", with: "·\n") }
        let words = name.split(separator: " ")
        guard words.count > 2 else { return name }
        let breaks = (1..<words.count).map { [words[..<$0], words[$0...]].map { $0.joined(separator: " ") } }
        let longerLine = { (lines: [String]) in lines.map(\.count).max() ?? 0 }
        return breaks.min { longerLine($0) < longerLine($1) }?.joined(separator: "\n") ?? name
    }

    /// The part of the text's size the name is set in.
    private var scale: CGFloat {
        if case .condensed(let scale) = form { scale } else { 1 }
    }

    /// Whether the name takes the system font's condensed width.
    private var isCondensed: Bool {
        if case .condensed = form { true } else { false }
    }

    /// The format's name and the LUT's.
    private var line: some View {
        StatusLineWithLUT(lutName: form == .oneLine ? styleName : nil) {
            Text(verbatim: form == .oneLine ? VideoText.name(of: format) : Self.twoLineName(of: format))
                .font(NopeFont.status.scaled(by: scale))
                .fontWidth(isCondensed ? .condensed : nil)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                // The words themselves: they can be wider than the room their button was given.
                .statusRowPart(.format)
        }
    }

    /// The names, as a button while the format can change.
    var body: some View {
        let name = Text(verbatim: VideoText.name(of: format))
        let value = Text(verbatim: Self.spokenValue(for: format, styleName: styleName))
        if let openSettingsAt, !isRecording {
            Button { openSettingsAt(.videoFormat) } label: { line }
                .buttonStyle(FormatStatusStyle(isOnPicture: isOnPicture))
                .accessibilityLabel(VideoText.formatStatusName)
                .accessibilityValue(value)
                .accessibilityHint(VideoText.formatLineHint)
                .accessibilityInputLabels([VideoText.formatStatusName, name])
                .accessibilityShowsLargeContentViewer { line }
                .accessibilityIdentifier(Self.identifier)
        } else {
            line
                .font(NopeFont.status)
                .foregroundStyle(NopeColor.label)
                // Two lines are 38 points high at the default text size, so with 3 points above and below they
                // fill the button's 44, and nothing under the status moves when a recording starts (measured in
                // the Simulator at 375 points, issue #439).
                .modifier(VideoFormatLineBacking(isShown: isOnPicture, verticalMargin: form == .oneLine ? 0 : 3))
                // As tall as the button it was, so the line keeps its height when a recording starts. No least
                // width: with one, the line is told that the format can be narrower than its words.
                .frame(minHeight: NopeSize.minTarget)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityLabel(VideoText.formatStatusName)
                .accessibilityValue(value)
                .accessibilityIdentifier(Self.identifier)
        }
    }
}

/// The row along the picture's lower edge on an iPhone held sideways in Video: the sound meter, or "No
/// sound", and beside it the format line's values (issue #425; the maintainer's decision of 2026-12-29).
///
/// The meter keeps its size and the line gets the rest of the row. Where its values don't fit on one
/// line, as with larger text or a long name, they wrap beside the meter and the row grows upwards; no
/// value is cut or left out. At the top of a video as wide as the screen (``isAtTop``; issue #439) the
/// row grows downwards instead, and the meter keeps its place.
struct SidewaysVideoBottomRow<Meter: View, Line: View>: View {
    /// The sound meter, or "No sound".
    let meter: Meter

    /// The format line.
    let line: Line

    /// Whether the row is at the picture's top, under the status, as with a video as wide as the
    /// screen (issue #439), and not along its lower edge.
    let isAtTop: Bool

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - isAtTop: Whether the row is at the picture's top. There the meter and the line's first
    ///     line are level at their upper edges and wrapped lines grow downwards, so the meter keeps
    ///     its place when the line gets longer, as it does when a recording starts.
    ///   - meter: The sound meter, or "No sound".
    ///   - line: The format line, whose target reaches ``SidewaysVideoRow/targetReach`` past its pill.
    init(isAtTop: Bool = false, @ViewBuilder meter: () -> Meter, @ViewBuilder line: () -> Line) {
        self.isAtTop = isAtTop
        self.meter = meter()
        self.line = line()
    }

    /// The two parts from the leading edge: level at their lower edges on the picture's lower edge,
    /// at their upper edges at its top.
    var body: some View {
        // No spacer: it would share the width with the line, which would then wrap before it has to.
        HStack(alignment: isAtTop ? .top : .bottom, spacing: NopeSpace.xs) {
            meter.fixedSize()
            line
                // The lower part of its target lies in the space the picture's rows keep from the edge.
                .padding(.bottom, -SidewaysVideoRow.targetReach)
                // Its target reaches as far above its pill: the pill's upper edge, not the target's,
                // is level with the meter's.
                .alignmentGuide(.top) { _ in SidewaysVideoRow.targetReach }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The solid backing of ``VideoFormatLine`` and ``VideoFormatStatus`` on the picture.
private struct VideoFormatLineBacking: ViewModifier {
    /// Whether the line has the backing.
    let isShown: Bool

    /// The margin kept above and below the text, in points, for a line that can wrap.
    var verticalMargin: CGFloat = 0

    /// The content, on its backing or as it is.
    ///
    /// - Parameter content: The line.
    func body(content: Content) -> some View {
        if isShown {
            content
                .padding(.horizontal, NopeSpace.s)
                .padding(.vertical, verticalMargin)
                .frame(minHeight: NopeSize.pill)
                .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        } else {
            content
        }
    }
}

/// Where a recording stands, in the format status's place in Video: a red dot, "REC" and the
/// elapsed time while recording, a pause symbol, "PAUSED" and the time standing still while it is
/// paused, then "Saving video…" and "Signing video…" with their progress,
/// otherwise nothing (docs/design/release-1.3.md, section 2; release-1.3-ux.md, section 7). With
/// Show Timecode on, the timecode takes the elapsed time's place.
struct RecordingStatusView: View {
    /// The recording.
    let state: RecordingState

    /// What a save is doing, shown while the recording is saved.
    let saveStep: RecordingSaveStep

    /// The first frame's timecode, to show in place of the elapsed time, or `nil`.
    let timecode: MovieTimecode?

    /// Whether the person chose the theme's color for recording.
    @Environment(\.choosesThemeColorForRecording) private var choosesThemeColor

    /// The text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The most times a second the shown timecode changes: frames beyond it can't be read anyway,
    /// and drawing them costs battery (AGENTS.md, "Battery").
    private static let timecodeUpdatesPerSecond = 30.0

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - state: The recording.
    ///   - saveStep: What a save is doing (`VideoModel.saveStep`).
    ///   - timecode: The first frame's timecode, to show in place of the elapsed time, or `nil`.
    init(state: RecordingState, saveStep: RecordingSaveStep = .saving, timecode: MovieTimecode? = nil) {
        self.state = state
        self.saveStep = saveStep
        self.timecode = timecode
    }

    /// The status, on its solid backing.
    var body: some View {
        switch state {
        case .recording(let start) where timecode != nil:
            if let timecode {
                let rate = min(timecode.frameRate.framesPerSecond, Self.timecodeUpdatesPerSecond)
                TimelineView(.animation(minimumInterval: 1 / rate)) { _ in
                    let current = timecode.advanced(by: start.duration(to: .now))
                    clock(shown: current.text, spoken: VideoTimecodeText.spoken(current), name: Text(VideoTimecodeText.timecode))
                }
            }
        case .recording(let start):
            // The one second tick runs only while recording (AGENTS.md, "Battery").
            TimelineView(.periodic(from: Self.firstTick(since: start), by: 1)) { _ in
                let elapsed = RecordingClockTime.elapsed(since: start, now: .now)
                clock(
                    shown: RecordingClockTime.shown(elapsed), spoken: RecordingClockTime.spoken(elapsed), name: VideoText.recording)
            }
        case .paused(let elapsed):
            if let timecode {
                let current = timecode.advanced(by: elapsed)
                clock(
                    shown: current.text, spoken: VideoTimecodeText.spoken(current), name: Text(verbatim: VideoText.recordingPaused),
                    isPaused: true)
            } else {
                clock(
                    shown: RecordingClockTime.shown(elapsed), spoken: RecordingClockTime.spoken(elapsed),
                    name: Text(verbatim: VideoText.recordingPaused), isPaused: true)
            }
        case .stopping:
            saving
        case .saving:
            switch saveStep {
            case .saving: saving
            case .signing(let done): progress(done, text: VideoText.signing, identifier: "signingVideo")
            }
        case .idle, .starting, .saved, .failed:
            EmptyView()
        }
    }

    /// "Saving video…", with the system's spinner, as how long it takes isn't known.
    private var saving: some View {
        HStack(spacing: NopeSpace.xs) {
            ProgressView()
                .controlSize(.mini)
                .accessibilityHidden(true)
            Text(verbatim: VideoText.saving)
        }
        .font(NopeFont.status)
        .modifier(RecordingStatusBacking())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: VideoText.saving))
        .accessibilityIdentifier("savingVideo")
    }

    /// "Signing video…" over a bar with the part done, one element for VoiceOver,
    /// which reads the percentage when asked.
    ///
    /// - Parameters:
    ///   - done: The part done, from 0 to 1.
    ///   - text: What is being done.
    ///   - identifier: The element's accessibility identifier.
    private func progress(_ done: Double, text: String, identifier: String) -> some View {
        ProgressView(value: done) {
            Text(verbatim: text)
                .font(NopeFont.status)
        }
        // The bar is as wide as the words. At accessibility sizes the words wrap instead: on one line they
        // ran past the edges of the screen.
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        .padding(.vertical, NopeSpace.xs)
        .modifier(RecordingStatusBacking())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityValue(Text(done, format: .percent.precision(.fractionLength(0))))
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier(identifier)
    }

    /// The date the recording started on the wall clock, so the ticks fall on its whole seconds.
    ///
    /// - Parameter start: When it started, on the monotonic clock.
    /// - Returns: The date.
    private static func firstTick(since start: ContinuousClock.Instant) -> Date {
        let elapsed = start.duration(to: .now).components
        return .now.addingTimeInterval(-(Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18))
    }

    /// The dot, "REC" and the time, one element for VoiceOver, which reads the time when asked and
    /// not every second. While paused a pause symbol and "PAUSED" take the dot's and "REC"'s place.
    ///
    /// - Parameters:
    ///   - shown: The time as shown.
    ///   - spoken: The time in words.
    ///   - name: The element's name.
    ///   - isPaused: Whether the recording is paused.
    private func clock(shown: String, spoken: String, name: Text, isPaused: Bool = false) -> some View {
        HStack(spacing: NopeSpace.xs) {
            if isPaused {
                Image(systemName: "pause.fill")
            } else {
                Circle()
                    .fill(NopeColor.recording(inThemeColor: NopeColor.recordsInThemeColor(choosesThemeColor)))
                    .frame(width: NopeSpace.s, height: NopeSpace.s)
            }
            Text(verbatim: isPaused ? VideoText.paused : VideoText.rec)
            Text(verbatim: shown)
                .monospacedDigit()
        }
        .font(NopeFont.status)
        .modifier(RecordingStatusBacking())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(Text(verbatim: spoken))
        .accessibilityAddTraits(isPaused ? [] : .updatesFrequently)
        .accessibilityIdentifier("recordingClock")
    }
}

/// The solid backing of ``RecordingStatusView``.
private struct RecordingStatusBacking: ViewModifier {
    /// The content on its backing.
    ///
    /// - Parameter content: The words.
    func body(content: Content) -> some View {
        content
            .foregroundStyle(NopeColor.label)
            .padding(.horizontal, NopeSpace.s)
            .frame(minHeight: NopeSize.pill)
            .nopeBackground(.backing, in: Capsule())
    }
}

/// The red frame around the picture while recording, seen from a distance (decision V25;
/// docs/design/release-1.3-ux.md, F6). Never part of the recording, and it doesn't blink.
struct RecordingFrame: View {
    /// Whether the window is a regular size, as on iPad.
    let isRegularSize: Bool

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the person chose the theme's color for recording.
    @Environment(\.choosesThemeColorForRecording) private var choosesThemeColor

    /// Creates the frame.
    ///
    /// - Parameter isRegularSize: Whether the window is a regular size.
    init(isRegularSize: Bool) {
        self.isRegularSize = isRegularSize
    }

    /// The frame's width: 4 points on iPhone, 6 on iPad, 2 more with Increase Contrast.
    ///
    /// - Parameters:
    ///   - isRegularSize: Whether the window is a regular size.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The width, in points.
    static func width(isRegularSize: Bool, increaseContrast: Bool) -> CGFloat {
        (isRegularSize ? 6 : 4) + (increaseContrast ? 2 : 0)
    }

    /// The frame, inside the picture's edge.
    var body: some View {
        Rectangle()
            .strokeBorder(
                NopeColor.recording(inThemeColor: NopeColor.recordsInThemeColor(choosesThemeColor)),
                lineWidth: Self.width(isRegularSize: isRegularSize, increaseContrast: contrast == .increased))
            .accessibilityIgnoresInvertColors()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

/// The banner for a recording: its result, where one is needed (``RecordingNotice``), which stays
/// until it is dismissed or the next recording starts, or the low battery while it records, which
/// stays until the recording stops or the device charges.
struct RecordingBanner: View {
    /// The camera.
    let model: CameraModel

    /// Creates the banner.
    ///
    /// - Parameter model: The camera.
    init(model: CameraModel) {
        self.model = model
    }

    /// Mark Good Take, which renames the newest video's file on the drive.
    ///
    /// - Parameter model: The camera.
    /// - Returns: The button, or `nil` where the video can't be marked or already is.
    static func markGoodTake(_ model: CameraModel) -> NoticeAction? {
        guard let mark = model.video.goodTake, mark.canMark || mark == .marking else { return nil }
        return NoticeAction(
            ExternalDriveText.markGoodTake, isRunning: mark == .marking, identifier: "recordingBanner.markGoodTake"
        ) {
            Task { await model.send(.video(.markGoodTake)) }
        }
    }

    /// The banner, or nothing.
    var body: some View {
        let suffix = model.video.options?.clipNames.goodTakeSuffix ?? ""
        if let notice = RecordingNotice(
            model.video.state, goodTake: model.video.goodTake, suffix: suffix, pauseLimit: model.timingOptions.recordingPauseLimit)
        {
            NoticeBanner(
                severity: notice.severity, title: notice.title, sentence: notice.sentence, primary: Self.markGoodTake(model),
                announces: notice.announces
            ) {
                let model = model
                Task { await model.send(.video(.dismissResult)) }
            }
            .accessibilityIdentifier("recordingBanner")
        } else if model.isBatteryLowWhileRecording {
            NoticeBanner(severity: .warning, title: VideoText.batteryLow, sentence: VideoText.batteryLowSentence)
                .accessibilityIdentifier("recordingBatteryBanner")
        }
    }
}

/// The haptics and announcements of a recording: its start, each pause, its stop and its save.
struct RecordingFeedback: ViewModifier {
    /// The recording.
    let state: RecordingState

    /// Where it is recorded to.
    let place: RecordingPlace

    /// Creates the feedback.
    ///
    /// - Parameters:
    ///   - state: The recording.
    ///   - place: Where it is recorded to.
    init(state: RecordingState, place: RecordingPlace) {
        self.state = state
        self.place = place
    }

    /// How far the recording is.
    private var phase: RecordingPhase { RecordingPhase(state) }

    /// The content with the feedback attached.
    ///
    /// - Parameter content: The camera.
    func body(content: Content) -> some View {
        content
            .sensoryFeedback(NopeHaptic.recordingChanged, trigger: phase)
            .onChange(of: phase) { old, new in
                AccessibilityNotification.Announcement(VideoText.announcement(from: old, to: new, place: place)).post()
            }
            .sensoryFeedback(trigger: state) { _, new in
                switch new {
                case .saved: NopeHaptic.saved
                case .failed: NopeHaptic.notSaved
                case .idle, .starting, .recording, .paused, .stopping, .saving: nil
                }
            }
            .onChange(of: state) { _, new in
                guard let words = VideoText.announcement(for: new) else { return }
                var announcement = AttributedString(words)
                announcement.accessibilitySpeechAnnouncementPriority = .low
                AccessibilityNotification.Announcement(announcement).post()
            }
    }
}
