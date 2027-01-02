import NopeCore
import SwiftUI

/// The frames ``PictureOverlay``'s rows report for the overlays a person can move (issue #259):
/// the slot of each overlay left in the aids row, and the rows and controls a moved overlay may
/// not cover. Anchors, so the layer that draws the overlays reads them in its own space.
struct PictureOverlayAnchors: PreferenceKey {
    /// The slots in the aids row, by overlay.
    var slots: [MovableOverlay: Anchor<CGRect>] = [:]

    /// The rows and controls a moved overlay keeps clear of.
    var blocks: [Anchor<CGRect>] = []

    /// Creates a set of frames.
    ///
    /// - Parameters:
    ///   - slots: The slots in the aids row, by overlay.
    ///   - blocks: The rows and controls a moved overlay keeps clear of.
    init(slots: [MovableOverlay: Anchor<CGRect>] = [:], blocks: [Anchor<CGRect>] = []) {
        self.slots = slots
        self.blocks = blocks
    }

    /// None.
    static let defaultValue = PictureOverlayAnchors()

    /// Gathers every row's frames.
    ///
    /// - Parameters:
    ///   - value: The frames so far.
    ///   - nextValue: The next row's frames.
    static func reduce(value: inout PictureOverlayAnchors, nextValue: () -> PictureOverlayAnchors) {
        let next = nextValue()
        value.slots.merge(next.slots) { _, new in new }
        value.blocks += next.blocks
    }
}

extension View {
    /// Marks a view as the place in the aids row of an overlay left where the app puts it: it
    /// keeps its room in the row, unseen and out of the accessibility tree, and
    /// ``MovableOverlaysLayer`` draws the overlay itself on it.
    ///
    /// - Parameter overlay: The overlay.
    /// - Returns: The slot.
    func movableOverlaySlot(_ overlay: MovableOverlay) -> some View {
        hidden()
            .accessibilityHidden(true)
            .anchorPreference(key: PictureOverlayAnchors.self, value: .bounds) {
                PictureOverlayAnchors(slots: [overlay: $0])
            }
    }

    /// Marks a row or control over the picture that a moved overlay may not cover.
    ///
    /// - Returns: The view, reporting its frame.
    func blocksMovedOverlays() -> some View {
        anchorPreference(key: PictureOverlayAnchors.self, value: .bounds) { PictureOverlayAnchors(blocks: [$0]) }
    }

    /// Keeps a view's frames out of ``PictureOverlayAnchors``: for copies laid out only to be
    /// measured.
    ///
    /// - Returns: The view, reporting no frames.
    func reportsNoOverlayAnchors() -> some View {
        transformPreference(PictureOverlayAnchors.self) { $0 = PictureOverlayAnchors() }
    }
}

/// One overlay a person can move, drawn as the aids panel draws it: the histogram, the live
/// camera readout or the false-color legend.
struct MovableOverlayContent: View {
    /// The overlay.
    let overlay: MovableOverlay

    /// The camera model.
    let model: CameraModel

    /// The person's settings, for the readout's formats.
    let settings: NopeSettings

    /// Creates the content.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    init(_ overlay: MovableOverlay, model: CameraModel, settings: NopeSettings) {
        self.overlay = overlay
        self.model = model
        self.settings = settings
    }

    /// The overlays that are on and have something to show now.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    /// - Returns: The overlays.
    static func shown(_ model: CameraModel, _ settings: NopeSettings) -> Set<MovableOverlay> {
        var shown: Set<MovableOverlay> = []
        let parts = LiveAidsPanel.shownParts(model, settings)
        if parts.contains(.histogram) { shown.insert(.histogram) }
        if parts.contains(.waveform) { shown.insert(.waveform) }
        if parts.contains(.vectorscope) { shown.insert(.vectorscope) }
        if parts.contains(.readout) { shown.insert(.liveReadout) }
        if LiveAidsPanel.showsLegend(model, settings) { shown.insert(.falseColorLegend) }
        return shown
    }

    /// The overlay, or nothing while it has nothing to show.
    var body: some View {
        switch overlay {
        case .histogram:
            if model.live.needs.contains(.histogram), let histogram = model.live.analysis?.histogram {
                HistogramView(histogram: histogram, signal: model.histogramSignal)
            }
        case .waveform:
            if let content = LiveAidsPanel.waveformContent(model) {
                WaveformView(content: content, signal: model.histogramSignal)
            }
        case .vectorscope:
            if model.live.needs.contains(.vectorscope), let scope = model.live.analysis?.vectorscope {
                VectorscopeView(scope: scope, signal: model.histogramSignal)
            }
        case .liveReadout:
            if model.live.showsStats, let stats = model.live.stats {
                if model.video.isOn, let plan = model.video.plan {
                    videoReadout(stats, plan: plan)
                } else {
                    LiveReadoutView(rows: LiveReadoutText.rows(
                        for: stats, lens: model.selectedLens, format: model.captureFormat,
                        savedFormats: settings.selectedFormats(deviceSupportsBayerRAW: model.captureFormat?.isBayerRAW ?? false)))
                }
            }
        case .falseColorLegend:
            FalseColorLegend(map: model.live.analysis?.falseColor, isApproximate: model.falseColorIsApproximate)
        }
    }

    /// The timecode while the recording is paused, when it stands still, or `nil` at any other time and
    /// with Show Timecode off.
    private var heldTimecode: MovieTimecode? {
        guard case .paused(let elapsed) = model.video.state, model.video.settings.showsTimecode else { return nil }
        return model.video.details?.timecode?.advanced(by: elapsed)
    }

    /// The readout in Video. Its timecode counts on by itself, only while the camera records with
    /// Show Timecode on; the other values change as the camera reports them.
    ///
    /// - Parameters:
    ///   - stats: The hardware's values.
    ///   - plan: What the camera is configured to record.
    @ViewBuilder private func videoReadout(_ stats: CameraStatsReading, plan: VideoPlan) -> some View {
        let video = model.video
        let isRecording = video.state.isActive
        let holdsExposure = model.manual.holdsAutomatic(.iso) || model.manual.holdsAutomatic(.shutter)
        if case .recording(let start) = video.state, video.settings.showsTimecode, let first = video.details?.timecode {
            TimelineView(.periodic(from: .now, by: LiveReadoutText.timecodeInterval)) { _ in
                LiveReadoutView(rows: LiveReadoutText.rows(
                    for: stats, lens: model.selectedLens,
                    recording: .init(
                        plan: plan, isRecording: true, canStart: false, timecode: first.advanced(by: start.duration(to: .now)),
                        holdsExposure: holdsExposure, holdsWhiteBalance: model.holdsAutomaticWhiteBalance,
                        showsShutterAngle: video.settings.showsShutterAngle)))
            }
        } else {
            LiveReadoutView(rows: LiveReadoutText.rows(
                for: stats, lens: model.selectedLens,
                recording: .init(
                    plan: plan, isRecording: isRecording, canStart: model.canStartRecording, timecode: heldTimecode,
                    holdsExposure: holdsExposure, holdsWhiteBalance: model.holdsAutomaticWhiteBalance,
                    showsShutterAngle: video.settings.showsShutterAngle)))
        }
    }
}

extension EnvironmentValues {
    /// The Move actions of the overlay a view is part of, for views that are lists of elements
    /// (the readout's lines), which put them on each element: VoiceOver reaches no action on a
    /// container (``MovableOverlaysLayer``). Empty outside a movable overlay.
    @Entry var movableOverlayActions: [MovableOverlayAction] = []
}

/// One of the Move actions of a movable overlay, for VoiceOver, Voice Control and Switch Control.
struct MovableOverlayAction: Identifiable {
    /// The action's name, such as "Move Up".
    let name: Text

    /// What it does.
    let perform: @MainActor () -> Void

    /// A stable identity: the name's key.
    let id: String

    /// Creates an action.
    ///
    /// - Parameters:
    ///   - name: The action's name, such as "Move Up".
    ///   - perform: What it does.
    ///   - id: A stable identity: the name's key.
    init(name: Text, perform: @escaping @MainActor () -> Void, id: String) {
        self.name = name
        self.perform = perform
        self.id = id
    }
}

extension View {
    /// Adds the Move actions in the environment (``EnvironmentValues/movableOverlayActions``) to
    /// this element.
    ///
    /// - Returns: The view with the actions.
    func movableOverlayActionsFromEnvironment() -> some View {
        modifier(MovableOverlayActionsFromEnvironment())
    }
}

/// Puts the environment's Move actions on an element.
private struct MovableOverlayActionsFromEnvironment: ViewModifier {
    /// The actions.
    @Environment(\.movableOverlayActions) private var actions

    /// The element with the actions.
    func body(content: Content) -> some View {
        content.accessibilityActions {
            ForEach(actions) { action in
                Button(action: action.perform) { action.name }
            }
        }
    }
}

/// The overlays a person can move, drawn over the picture's rows in their upright space (issue
/// #259; docs/design/release-1.2.md, section 13). Each is on its slot in the aids row until it
/// is moved, then at its stored place.
///
/// Drag an overlay, with no hold first (the maintainer's decision of 2026-12-22), and it stays
/// where it is released.
/// It never leaves the picture while dragged; released over a control or another moved overlay,
/// it goes to the nearest free place, and an overlay still where the app puts it makes way. A tap on the overlay does nothing, a drag that starts on it
/// moves only it (no swipe of the picture), and every touch elsewhere reaches
/// the picture as before. It grows a little while dragged, except with Reduce Motion.
///
/// The Move actions (Move Up, Move Down, Move Leading, Move Trailing, and Move to Original Place
/// once it was moved) do the same without dragging, a tenth of the picture at a time, and
/// VoiceOver says where it ended, such as "Moved to top leading".
struct MovableOverlaysLayer: View {
    /// The camera model.
    let model: CameraModel

    /// The person's settings, which hold the places.
    let settings: NopeSettings

    /// The rows' frames, in the rows' space.
    let anchors: PictureOverlayAnchors

    /// The current layout.
    let layout: OverlayLayout

    /// The padding the rows have inside the picture's uncovered part, in points.
    let padding: CGFloat

    /// Each overlay's own size, measured.
    @State private var sizes: [MovableOverlay: CGSize] = [:]

    /// The overlay being dragged and how far, or `nil`.
    @GestureState private var drag: Drag?

    /// Whether Reduce Motion is on: the overlay doesn't grow while dragged.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The layout direction: places are measured from the leading edge.
    @Environment(\.layoutDirection) private var layoutDirection

    /// The name of the layer's own space, in which drags are measured.
    private static let space = "MovableOverlaysLayer"

    /// How much a dragged overlay grows.
    private static let liftScale: CGFloat = 1.05

    /// A drag under way.
    struct Drag: Equatable {
        /// The overlay.
        let overlay: MovableOverlay

        /// How far it has moved, in points.
        var translation: CGSize

        /// Creates a drag.
        ///
        /// - Parameters:
        ///   - overlay: The overlay.
        ///   - translation: How far it has moved, in points.
        init(overlay: MovableOverlay, translation: CGSize) {
            self.overlay = overlay
            self.translation = translation
        }
    }

    /// Creates the layer.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - anchors: The rows' frames.
    ///   - layout: The current layout.
    ///   - padding: The rows' padding, in points.
    init(model: CameraModel, settings: NopeSettings, anchors: PictureOverlayAnchors, layout: OverlayLayout, padding: CGFloat) {
        self.model = model
        self.settings = settings
        self.anchors = anchors
        self.layout = layout
        self.padding = padding
    }

    /// The overlays at their frames.
    var body: some View {
        GeometryReader { proxy in
            let inputs = readInputs(proxy)
            let frames = MovableOverlayFrames.frames(inputs)
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(MovableOverlayFrames.order, id: \.self) { overlay in
                    if inputs.shown.contains(overlay) {
                        overlayView(overlay, frame: frames[overlay], frames: frames, inputs: inputs)
                    }
                }
            }
            .coordinateSpace(.named(Self.space))
        }
    }

    /// What the layer knows now, read in its own space.
    ///
    /// - Parameter proxy: The layer's geometry.
    /// - Returns: The inputs.
    private func readInputs(_ proxy: GeometryProxy) -> MovableOverlayFrames.Inputs {
        // Anchors resolve from the left even right to left, and `position` places from the
        // leading edge, so the frames go to leading space here (MovableOverlayFrames).
        let isRightToLeft = layoutDirection == .rightToLeft
        let leading = { (rect: CGRect) in MovableOverlayFrames.leading(rect, width: proxy.size.width, isRightToLeft: isRightToLeft) }
        return MovableOverlayFrames.Inputs(
            bounds: CGRect(origin: .zero, size: proxy.size), padding: padding, shown: MovableOverlayContent.shown(model, settings),
            sizes: sizes, slots: anchors.slots.mapValues { leading(proxy[$0]) }, blocks: anchors.blocks.map { leading(proxy[$0]) },
            places: settings.overlays.places, layout: layout)
    }

    /// A drag's translation in leading space.
    ///
    /// - Parameter translation: The translation, measured from the left.
    /// - Returns: The translation in leading space.
    private func leading(_ translation: CGSize) -> CGSize {
        MovableOverlayFrames.leading(translation, isRightToLeft: layoutDirection == .rightToLeft)
    }

    /// One overlay at its frame, with its gesture and Move actions, and an unseen copy at its own
    /// size that measures it. Without a frame only the copy is laid out, out of the
    /// accessibility tree.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - frame: Where it is drawn, or `nil`.
    ///   - frames: Where every overlay is drawn.
    ///   - inputs: The inputs.
    @ViewBuilder
    private func overlayView(
        _ overlay: MovableOverlay, frame: CGRect?, frames: [MovableOverlay: CGRect], inputs: MovableOverlayFrames.Inputs
    ) -> some View {
        let isDragged = drag?.overlay == overlay
        let shown = frame.map { frame in
            isDragged ? MovableOverlayFrames.dragged(frame, by: leading(drag?.translation ?? .zero), inputs) : frame
        }
        // Laid out unseen at its own size, to be measured: a moved overlay is drawn at that size.
        // `hidden()`, not opacity with accessibilityHidden: the readout's lines stayed in the
        // accessibility tree that way, off the window.
        MovableOverlayContent(overlay, model: model, settings: settings)
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { sizes[overlay] = $0 }
            .hidden()
            .allowsHitTesting(false)
        if let shown {
            let actions = moveActions(overlay, frames: frames, inputs: inputs)
            MovableOverlayContent(overlay, model: model, settings: settings)
                // The frame's size: a moved overlay's own size, or the slot's, which the aids row
                // may have made narrower than the overlay's own size, as the panel drew it before.
                .frame(width: shown.width, height: shown.height)
                // The readout puts its actions on its own element (`LiveReadoutView`).
                .environment(\.movableOverlayActions, overlay == .liveReadout ? actions : [])
                .accessibilityActions {
                    if overlay != .liveReadout {
                        ForEach(actions) { action in
                            Button(action: action.perform) { action.name }
                        }
                    }
                }
                // On the overlay itself, before it is positioned, so only its own shape takes the
                // touch and the picture around it keeps its taps.
                .gesture(moveGesture(overlay, frame: frame, frames: frames, inputs: inputs))
                .scaleEffect(isDragged && !reduceMotion ? Self.liftScale : 1)
                .animation(reduceMotion ? nil : .default, value: isDragged)
                .position(x: shown.midX, y: shown.midY)
        }
    }

    /// A drag: the overlay follows and stays where it is released.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - frame: Where it is drawn now, or `nil`.
    ///   - frames: Where every overlay is drawn.
    ///   - inputs: The inputs.
    /// - Returns: The gesture.
    private func moveGesture(
        _ overlay: MovableOverlay, frame: CGRect?, frames: [MovableOverlay: CGRect], inputs: MovableOverlayFrames.Inputs
    ) -> some Gesture {
        DragGesture(minimumDistance: MovableOverlayFrames.dragStart, coordinateSpace: .named(Self.space))
            .updating($drag) { value, state, _ in
                state = Drag(overlay: overlay, translation: value.translation)
            }
            .onEnded { value in
                guard let frame else { return }
                let released = MovableOverlayFrames.dragged(frame, by: leading(value.translation), inputs)
                guard let place = MovableOverlayFrames.dropped(overlay, at: released, frames: frames, inputs) else { return }
                settings.setOverlayPlace(place, for: overlay, in: layout)
            }
    }

    /// The Move actions of an overlay: the four steps, and Move to Original Place once it was
    /// moved in this layout.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - frames: Where every overlay is drawn.
    ///   - inputs: The inputs.
    /// - Returns: The actions.
    private func moveActions(
        _ overlay: MovableOverlay, frames: [MovableOverlay: CGRect], inputs: MovableOverlayFrames.Inputs
    ) -> [MovableOverlayAction] {
        var actions = OverlayStep.allCases.map { step in
            MovableOverlayAction(name: MovableOverlayText.actionName(step), perform: {
                guard let place = MovableOverlayFrames.stepped(overlay, step, frames: frames, inputs) else { return }
                settings.setOverlayPlace(place, for: overlay, in: layout)
                AccessibilityNotification.Announcement(MovableOverlayText.moved(to: place.region)).post()
            }, id: "\(step)")
        }
        if MovableOverlayFrames.isMoved(overlay, inputs) {
            actions.append(
                MovableOverlayAction(name: MovableOverlayText.originalPlace, perform: {
                    settings.setOverlayPlace(nil, for: overlay, in: layout)
                }, id: "original"))
        }
        return actions
    }
}

/// The words of the Move actions and of the announcement after a move (strings 558 to 563 of
/// docs/design/release-1.2.md, section 15).
@MainActor
enum MovableOverlayText {
    /// The name of a step's action.
    ///
    /// - Parameter step: The step.
    /// - Returns: Such as "Move Up".
    static func actionName(_ step: OverlayStep) -> Text {
        switch step {
        case .up:
            Text("Move Up", bundle: .module, comment: "VoiceOver action that moves a viewfinder overlay (the histogram, the false-color legend, the readout) up by a tenth of the picture.")
        case .down:
            Text("Move Down", bundle: .module, comment: "VoiceOver action that moves a viewfinder overlay (the histogram, the false-color legend, the readout) down by a tenth of the picture.")
        case .leading:
            Text("Move Leading", bundle: .module, comment: "VoiceOver action that moves a viewfinder overlay (the histogram, the false-color legend, the readout) a tenth of the picture toward the leading edge (left in English).")
        case .trailing:
            Text("Move Trailing", bundle: .module, comment: "VoiceOver action that moves a viewfinder overlay (the histogram, the false-color legend, the readout) a tenth of the picture toward the trailing edge (right in English).")
        }
    }

    /// The name of the action that returns an overlay to where the app puts it.
    static var originalPlace: Text {
        Text("Move to Original Place", bundle: .module, comment: "VoiceOver action that returns a moved viewfinder overlay (the histogram, the false-color legend, the readout) to where the app puts it.")
    }

    /// What VoiceOver says after a move.
    ///
    /// - Parameter region: Where the overlay ended.
    /// - Returns: Such as "Moved to top leading".
    static func moved(to region: OverlayRegion) -> String {
        let place = regionName(region)
        return String(localized: "Moved to \(place)", bundle: .module, comment: "VoiceOver announcement after a viewfinder overlay moves; the value is a place in the picture such as \"top leading\" or \"center\".")
    }

    /// A ninth of the picture in words, for ``moved(to:)``.
    ///
    /// - Parameter region: The region.
    /// - Returns: Such as "top leading".
    static func regionName(_ region: OverlayRegion) -> String {
        switch region {
        case .topLeading:
            String(localized: "top leading", bundle: .module, comment: "A place in the picture, the top leading corner (top left in English), read in \"Moved to %@\".")
        case .top:
            String(localized: "top", bundle: .module, comment: "A place in the picture, the middle of the top edge, read in \"Moved to %@\".")
        case .topTrailing:
            String(localized: "top trailing", bundle: .module, comment: "A place in the picture, the top trailing corner (top right in English), read in \"Moved to %@\".")
        case .leading:
            String(localized: "leading", bundle: .module, comment: "A place in the picture, the middle of the leading edge (left in English), read in \"Moved to %@\".")
        case .center:
            String(localized: "center", bundle: .module, comment: "A place in the picture, its center, read in \"Moved to %@\".")
        case .trailing:
            String(localized: "trailing", bundle: .module, comment: "A place in the picture, the middle of the trailing edge (right in English), read in \"Moved to %@\".")
        case .bottomLeading:
            String(localized: "bottom leading", bundle: .module, comment: "A place in the picture, the bottom leading corner (bottom left in English), read in \"Moved to %@\".")
        case .bottom:
            String(localized: "bottom", bundle: .module, comment: "A place in the picture, the middle of the bottom edge, read in \"Moved to %@\".")
        case .bottomTrailing:
            String(localized: "bottom trailing", bundle: .module, comment: "A place in the picture, the bottom trailing corner (bottom right in English), read in \"Moved to %@\".")
        }
    }
}
