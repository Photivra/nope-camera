import NopeCore
import SwiftUI

/// The name of ``PictureOverlay``'s rows' own upright space, in which the middle row is
/// measured.
private let pictureRowsSpace = "PictureOverlay.rows"

/// The name of the space of ``PictureOverlay``'s status and notices, in which the notices' lower
/// edge is measured.
private let pictureTopRowsSpace = "PictureOverlay.topRows"

/// How far down the lowest warning or banner reaches in the status and notices, in points; zero
/// while there is none.
enum PictureNoticesReach: PreferenceKey {
    /// No warning and no banner.
    static let defaultValue: CGFloat = 0

    /// The lowest of them.
    ///
    /// - Parameters:
    ///   - value: The lowest so far.
    ///   - nextValue: The next one's lower edge.
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// The one owner of the picture's space (docs/design/BUILD-SPEC.md, 3.1, "One owner of the
/// picture's space"): everything the camera draws over the picture, laid out as a flow of rows,
/// so no part lies on another.
///
/// From the top, in the person's upright space:
/// 1. Status: the format status leading; the pills (and, sideways, the drive mode) trailing.
/// 2. Notices, full width: warning chips, the failure banner, the Photos banner.
/// 3. Aids: the false-color legend leading; the histogram, readout and zebra line trailing,
///    top aligned (design 12.3: the legend sits opposite the histogram).
/// 4. The middle, the free space: the countdown, the session's message and the pinch label
///    center in it, and the Lock button is kept inside it.
/// 5. The bottom stack: hints, the open dial, the mode card, the guide card, the readouts and,
///    in the column layout, the mode strip.
///
/// Rows 1 and 2 are measured first and never removed; then the bottom stack, which scrolls
/// when it is taller than the space left; then the aids, which lose parts when they don't fit:
/// first the readout, then the histogram, the vectorscope, the waveform, the zebra line, then the legend. A removed aid
/// leaves the accessibility tree, its switch keeps its value, and it returns when there is room.
/// The guides (grid, level, zebra stripes, the false color map, peaking, the focus square) lie
/// under everything, as they are drawn on the picture itself.
///
/// While the iPhone is on its side the whole flow is laid out in the visible picture's turned
/// size and turned once, so every part reads upright together.
struct PictureOverlay<Status: View, Notices: View, Middle: View, Bottom: View>: View {
    /// The camera model, for the aids.
    let model: CameraModel

    /// The person's settings, for the aids and the places of the overlays a person moved.
    let settings: NopeSettings

    /// Whether this is the column layout, whose moved overlays keep places of their own
    /// (`OverlayLayout`).
    let isColumn: Bool

    /// What covers the picture's edges, in points, in the layout's direction: the lens row and
    /// drive strip where they overlay the picture, and Q's panel while it is open. The flow keeps
    /// clear of it.
    let insets: EdgeInsets

    /// Called with the middle row's frame in the camera's space
    /// (``SwiftUICore/NamedCoordinateSpace/camera``) when it changes, so the Lock button can be
    /// kept inside it.
    let middleFrameChanged: (CGRect) -> Void

    /// Called with how far under the rows' top the lowest warning or banner reaches, in points,
    /// when it changes; zero while there is none. Q's panel starts under it where it has no room
    /// beside the panel (``QuickPanelMetrics/columnTopInset(statusHeight:areaHeight:panelHeight:holdsNotices:)``).
    let noticesReachChanged: (CGFloat) -> Void

    /// Row 1, the status.
    let status: Status

    /// Row 2, the notices.
    let notices: Notices

    /// Row 4's content, centered in the free space.
    let middle: Middle

    /// Row 5, the bottom stack.
    let bottom: Bottom

    /// Which way up the person holds the iPhone.
    @Environment(\.cameraUprightRotation) private var rotation

    /// The natural size of each arrangement of the aids, measured.
    @State private var aidsSizes: [AidsArrangement: CGSize] = [:]

    /// The room the aids have: the width, and the height the top rows and the bottom stack
    /// leave (``PictureRowsLayout``), or `nil` before it is measured.
    @State private var aidsRoom: CGSize?

    /// The height of the rows, the room the top rows have, or `nil` before it is measured.
    @State private var rowsHeight: CGFloat?

    /// The height the top rows leave for the bottom stack, or `nil` before it is measured.
    @State private var bottomRoom: CGFloat?

    /// The middle row's frame in the rows' own upright space, or `nil` before it is measured.
    @State private var middleInRows: CGRect?

    /// The uncovered region's frame in the camera's space, before the rows are turned, or `nil`
    /// before it is measured.
    @State private var regionFrame: CGRect?

    /// Creates the overlay.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - isColumn: Whether this is the column layout.
    ///   - insets: What covers the picture's edges, in points.
    ///   - middleFrameChanged: Called with the middle row's frame in the camera's space.
    ///   - noticesReachChanged: Called with how far down the lowest warning or banner reaches.
    ///   - status: Row 1.
    ///   - notices: Row 2.
    ///   - middle: Row 4's content.
    ///   - bottom: Row 5.
    init(
        model: CameraModel, settings: NopeSettings, isColumn: Bool = false, insets: EdgeInsets,
        middleFrameChanged: @escaping (CGRect) -> Void, noticesReachChanged: @escaping (CGFloat) -> Void = { _ in },
        @ViewBuilder status: () -> Status, @ViewBuilder notices: () -> Notices, @ViewBuilder middle: () -> Middle,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.model = model
        self.settings = settings
        self.isColumn = isColumn
        self.insets = insets
        self.middleFrameChanged = middleFrameChanged
        self.noticesReachChanged = noticesReachChanged
        self.status = status()
        self.notices = notices()
        self.middle = middle()
        self.bottom = bottom()
    }

    /// The rows in the part of the picture nothing covers, turned upright as one unit while the
    /// iPhone is on its side.
    var body: some View {
        GeometryReader { proxy in
            let region = Self.uncoveredSize(of: proxy.size, insets: insets)
            let upright = Self.uprightSize(of: region, rotation: rotation)
            rows(in: upright)
                .padding(NopeSpace.xs)
                .frame(width: upright.width, height: upright.height)
                .coordinateSpace(.named(pictureRowsSpace))
                // The system opens menus and popovers in the window's portrait.
                .hostsTurnedPopups(rotation.isSideways)
                // Turned once here, so its parts don't turn again.
                .environment(\.cameraUprightRotation, .portrait)
                .environment(\.liveReadoutRoom, Self.readoutRoom(inWidth: upright.width))
                .rotationEffect(rotation.angle)
                .frame(width: region.width, height: region.height)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: NamedCoordinateSpace.camera) } action: {
                    regionFrame = $0
                    reportMiddleFrame(middle: middleInRows, region: $0, rotation: rotation)
                }
                .padding(insets)
        }
        .onChange(of: rotation) { _, new in
            reportMiddleFrame(middle: middleInRows, region: regionFrame, rotation: new)
        }
    }

    /// Passes the middle row's frame in the camera's space to ``middleFrameChanged``, from the
    /// measurement that just changed. Reported straight from each measurement rather than
    /// through `onChange(of:)` of their combination: when the legend and the other rows settle,
    /// several measurements change in one frame, SwiftUI then runs such an action once and
    /// drops the rest ("onChange(of: MiddleInputs) action tried to update multiple times per
    /// frame"), and Lock was kept inside a middle row measured before the legend showed, on the
    /// legend (`OverlapUITests.testMatrixPortrait`, iPhone SE (3rd generation) Simulator, iOS
    /// 27.2).
    ///
    /// - Parameters:
    ///   - middle: The middle row's frame in the rows' upright space, or `nil` before it is
    ///     measured.
    ///   - region: The uncovered region's frame in the camera's space, or `nil` before it is
    ///     measured.
    ///   - rotation: Which way up the person holds the iPhone.
    private func reportMiddleFrame(middle: CGRect?, region: CGRect?, rotation: UprightRotation) {
        guard let middle, let region else { return }
        middleFrameChanged(Self.cameraFrame(ofUpright: middle, in: region, rotation: rotation))
    }

    /// A frame in the rows' upright space, in the camera's space: turned with the rows about the
    /// region's center. A frame read in the camera's space inside the turned rows is the unturned
    /// one, as `rotationEffect` doesn't change layout; with the iPhone on its side that put Lock
    /// on the false-color legend (`OverlapUITests.testMatrixLandscapeLeft`, iPhone 18 Pro
    /// Simulator, iOS 27.2).
    ///
    /// - Parameters:
    ///   - rect: The frame in the rows' upright space, whose size is the region's, turned.
    ///   - region: The uncovered region's frame in the camera's space.
    ///   - rotation: Which way up the person holds the iPhone.
    /// - Returns: The frame in the camera's space.
    static func cameraFrame(ofUpright rect: CGRect, in region: CGRect, rotation: UprightRotation) -> CGRect {
        let upright = uprightSize(of: region.size, rotation: rotation)
        let turn = CGAffineTransform(translationX: -upright.width / 2, y: -upright.height / 2)
            .concatenating(CGAffineTransform(rotationAngle: rotation.angle.radians))
            .concatenating(CGAffineTransform(translationX: region.midX, y: region.midY))
        return rect.applying(turn)
    }

    /// The size of the picture less what covers its edges, never negative.
    ///
    /// - Parameters:
    ///   - size: The picture's size, in points.
    ///   - insets: What covers its edges, in points.
    /// - Returns: The size left.
    static func uncoveredSize(of size: CGSize, insets: EdgeInsets) -> CGSize {
        CGSize(
            width: max(size.width - insets.leading - insets.trailing, 0),
            height: max(size.height - insets.top - insets.bottom, 0))
    }

    /// The widest the live readout may be, so that alone it always fits across the picture: where
    /// the app puts it, the aids row keeps `NopeSpace.xs` before it inside the rows' padding; where
    /// a person moved it, it keeps ``MovableOverlayFrames/edgeMargin`` from both edges. One point
    /// less than that: offered 378 points, the readout's grid measured 378.33 at the XXXL text size
    /// (iPhone 18 Pro Simulator), and an aid wider than its room is left out.
    ///
    /// - Parameter width: The rows' upright width with their padding, in points.
    /// - Returns: The width, never negative.
    static func readoutRoom(inWidth width: CGFloat) -> CGFloat {
        max(width - max(3 * NopeSpace.xs, 2 * MovableOverlayFrames.edgeMargin) - 1, 0)
    }

    /// The size the rows are laid out in: the region's own, or its width and height swapped
    /// while the iPhone is on its side.
    ///
    /// - Parameters:
    ///   - region: The uncovered part of the picture, in points.
    ///   - rotation: Which way up the person holds the iPhone.
    /// - Returns: The upright size.
    static func uprightSize(of region: CGSize, rotation: UprightRotation) -> CGSize {
        rotation.isSideways ? CGSize(width: region.height, height: region.width) : region
    }

    /// The measured room of the aids, no larger than the space the rows have now. While Q is open
    /// and the iPhone is turned, Q's inset goes away for about 30 milliseconds and comes back; the
    /// room was measured in that moment (520 points wide) and not again after it, so the aids kept
    /// a live readout that didn't fit the 192 points left, squeezed and past the picture's edge
    /// (`OverlapUITests.testMatrixPortrait`, iPhone 18 Pro Simulator, iOS 27.2).
    ///
    /// - Parameters:
    ///   - measured: The room measured last, in points, or `nil` before it is measured.
    ///   - upright: The rows' upright size with their padding, in points.
    /// - Returns: The room, or `nil` before it is measured.
    static func currentRoom(measured: CGSize?, in upright: CGSize) -> CGSize? {
        measured.map {
            CGSize(
                width: min($0.width, max(upright.width - 2 * NopeSpace.xs, 0)),
                height: min($0.height, max(upright.height - 2 * NopeSpace.xs, 0)))
        }
    }

    /// The five rows, and a clear probe of the room the aids have.
    ///
    /// - Parameter upright: The rows' upright size with their padding, in points.
    private func rows(in upright: CGSize) -> some View {
        PictureRowsLayout(gap: NopeSpace.xs) {
            ScrollingWhenTaller(room: rowsHeight) {
                statusAndNotices
                    .blocksMovedOverlays()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            aids(in: upright)
            // As tall as its content when asked for its natural size, so the layout keeps room
            // for the countdown, a message or Lock; otherwise as tall as it is offered.
            ZStack { middle }
                .blocksMovedOverlays()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(pictureRowsSpace)) } action: {
                    middleInRows = $0
                    reportMiddleFrame(middle: $0, region: regionFrame, rotation: rotation)
                }
            ScrollingWhenTaller(room: bottomRoom) {
                bottom
                    .blocksMovedOverlays()
                    .frame(maxWidth: .infinity)
            }
            Color.clear
                .onGeometryChange(for: CGSize.self) { $0.size } action: { aidsRoom = $0 }
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomRoom = $0 }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
        .background { aidsMeasurements }
        // The overlays a person can move, over the rows, in their upright space (issue #259).
        .overlayPreferenceValue(PictureOverlayAnchors.self) { anchors in
            MovableOverlaysLayer(
                model: model, settings: settings, anchors: anchors,
                layout: OverlayLayout.current(isColumn: isColumn, isSideways: rotation.isSideways), padding: NopeSpace.xs)
        }
    }

    /// The overlays the person moved in the current layout: they leave the aids row and are
    /// drawn at their places (``MovableOverlaysLayer``).
    private var movedOverlays: Set<MovableOverlay> {
        let layout = OverlayLayout.current(isColumn: isColumn, isSideways: rotation.isSideways)
        return Set(MovableOverlay.allCases.filter { settings.overlays.places[$0, layout] != nil })
    }

    /// The status, then the notices.
    private var statusAndNotices: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            status
            // On each notice, so that no notice at all adds no row and no gap.
            Group { notices }
                .background {
                    GeometryReader {
                        Color.clear.preference(key: PictureNoticesReach.self, value: $0.frame(in: .named(pictureTopRowsSpace)).maxY)
                    }
                }
        }
        .coordinateSpace(.named(pictureTopRowsSpace))
        .onPreferenceChange(PictureNoticesReach.self) { [noticesReachChanged] in noticesReachChanged($0) }
        // The status is on the picture here, so it gets the dark backing.
        .environment(\.isStatusOnPicture, true)
    }

    /// The arrangements of the aids to try, most first.
    private var aidsOrder: [AidsArrangement] {
        AidsArrangement.removalOrder(
            shown: LiveAidsPanel.shownParts(model, settings), showsLegend: LiveAidsPanel.showsLegend(model, settings), moved: movedOverlays)
    }

    /// Row 3: the first arrangement of the aids whose measured size fits the room
    /// (``AidsArrangement/firstFitting(_:sizes:room:)``). Only that arrangement is in the view,
    /// so a removed aid is gone from the accessibility tree too. (`ViewThatFits` left the
    /// children it didn't show in the tree that XCTest reads: iPhone SE (3rd generation)
    /// Simulator, iOS 27.2, `OverlapUITests`.)
    ///
    /// - Parameter upright: The rows' upright size with their padding, in points.
    private func aids(in upright: CGSize) -> some View {
        aidsRow(AidsArrangement.firstFitting(aidsOrder, sizes: aidsSizes, room: Self.currentRoom(measured: aidsRoom, in: upright)))
            .allowsHitTesting(false)
    }

    /// Every arrangement at its natural size, hidden from sight and from assistive
    /// technologies, measured for ``aids(in:)``.
    private var aidsMeasurements: some View {
        ZStack {
            ForEach(aidsOrder, id: \.self) { arrangement in
                aidsRow(arrangement)
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { aidsSizes[arrangement] = $0 }
            }
        }
        .hidden()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        // Copies to measure: the moving overlays' layer reads only the row that is shown.
        .reportsNoOverlayAnchors()
    }

    /// One arrangement of the aids: the legend leading, the panel trailing.
    ///
    /// - Parameter arrangement: What it shows.
    @ViewBuilder private func aidsRow(_ arrangement: AidsArrangement) -> some View {
        if arrangement.isEmpty {
            Color.clear.frame(width: 0, height: 0)
        } else {
            HStack(alignment: .top, spacing: 0) {
                // Slots: ``MovableOverlaysLayer`` draws the legend, the histogram and the readout on
                // them, so a drag can move each one (issue #259).
                if arrangement.showsLegend {
                    FalseColorLegend(map: model.live.analysis?.falseColor, isApproximate: model.falseColorIsApproximate)
                        .movableOverlaySlot(.falseColorLegend)
                }
                Spacer(minLength: NopeSpace.xs)
                if !arrangement.parts.isEmpty {
                    LiveAidsPanel(model: model, settings: settings, parts: arrangement.parts, holdsSlots: true)
                }
            }
        }
    }
}

/// Which aids one arrangement of the aids row shows.
struct AidsArrangement: Hashable {
    /// The panel's parts.
    let parts: LiveAidsPanel.Parts

    /// Whether the legend shows.
    let showsLegend: Bool

    /// Whether it shows nothing.
    var isEmpty: Bool { parts.isEmpty && !showsLegend }

    /// Creates an arrangement.
    ///
    /// - Parameters:
    ///   - parts: The panel's parts.
    ///   - showsLegend: Whether the legend shows.
    init(parts: LiveAidsPanel.Parts, showsLegend: Bool) {
        self.parts = parts
        self.showsLegend = showsLegend
    }

    /// The arrangements to try, most first: all; no readout; no histogram; no vectorscope; no
    /// waveform; no zebra line; no legend (docs/design/BUILD-SPEC.md, 3.1; docs/design/waveform.md,
    /// section 6). Arrangements that repeat the one before are
    /// left out, and the last always shows nothing, so one always fits. An overlay the person
    /// moved is never in the row (issue #259).
    ///
    /// - Parameters:
    ///   - shown: The panel's parts that are on and have something to show.
    ///   - showsLegend: Whether the legend is on.
    ///   - moved: The overlays the person moved in the current layout.
    /// - Returns: The arrangements, in the order to try them.
    static func removalOrder(shown: LiveAidsPanel.Parts, showsLegend: Bool, moved: Set<MovableOverlay> = [])
        -> [AidsArrangement]
    {
        var parts = shown
        if moved.contains(.histogram) { parts.remove(.histogram) }
        if moved.contains(.waveform) { parts.remove(.waveform) }
        if moved.contains(.vectorscope) { parts.remove(.vectorscope) }
        if moved.contains(.liveReadout) { parts.remove(.readout) }
        let showsLegend = showsLegend && !moved.contains(.falseColorLegend)
        var order = [AidsArrangement(parts: parts, showsLegend: showsLegend)]
        for removed in [LiveAidsPanel.Parts.readout, .histogram, .vectorscope, .waveform, .zebraLine] {
            parts.remove(removed)
            order.append(AidsArrangement(parts: parts, showsLegend: showsLegend))
        }
        order.append(AidsArrangement(parts: [], showsLegend: false))
        var unique: [AidsArrangement] = []
        for arrangement in order where unique.last != arrangement {
            unique.append(arrangement)
        }
        return unique
    }

    /// The first arrangement whose measured size fits the room, or the last (nothing) when none
    /// does or nothing is measured yet.
    ///
    /// - Parameters:
    ///   - order: The arrangements, in the order to try them.
    ///   - sizes: Each arrangement's natural size, in points, where measured.
    ///   - room: The room the aids have, in points, or `nil` before it is measured.
    /// - Returns: The arrangement to show.
    static func firstFitting(_ order: [AidsArrangement], sizes: [AidsArrangement: CGSize], room: CGSize?) -> AidsArrangement {
        let nothing = AidsArrangement(parts: [], showsLegend: false)
        guard let room else { return nothing }
        // Half a point for frames measured at fractional positions.
        let slack: CGFloat = 0.5
        return order.first { arrangement in
            guard let size = sizes[arrangement] else { return false }
            return size.width <= room.width + slack && size.height <= room.height + slack
        } ?? nothing
    }
}

/// Lays out the picture's rows (``PictureOverlay``): its six subviews are the top rows, the
/// aids, the middle, the bottom stack, and two clear probes that are given the room the aids
/// have and the room the bottom stack has. The top rows get their height first, then the bottom
/// stack from what is left, then the aids; the middle takes the rest. The gap goes only between
/// rows that have height, so an empty row adds none.
struct PictureRowsLayout: Layout {
    /// The gap between rows, in points.
    let gap: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter gap: The gap between rows, in points.
    init(gap: CGFloat) {
        self.gap = gap
    }

    /// The heights of the top rows, the aids and the bottom stack in a given height, and the
    /// room the aids and the bottom stack have: the top rows first, then the middle's content
    /// (the countdown, a message, Lock's height while Lock shows) keeps its height, then the
    /// bottom stack in what is left, and the aids get the rest; each row has a gap after it only
    /// when it has height. The middle takes what remains. The middle is kept before the bottom
    /// stack so that a bottom stack that scrolls (``ScrollingWhenTaller``) doesn't leave the
    /// countdown or Lock no room and draw under it.
    ///
    /// - Parameters:
    ///   - height: The height to share, in points.
    ///   - gap: The gap between rows, in points.
    ///   - middle: The height the middle's content needs, in points; zero when it is empty.
    ///   - measure: Measures a row (0 the top rows, 1 the aids, 3 the bottom stack) in the
    ///     height offered, returning its height.
    /// - Returns: The heights of the top rows, the aids and the bottom stack, the aids' room,
    ///   and the bottom stack's room.
    static func heights(
        in height: CGFloat, gap: CGFloat, middle: CGFloat = 0, measure: (Int, CGFloat) -> CGFloat
    ) -> (top: CGFloat, aids: CGFloat, bottom: CGFloat, aidsRoom: CGFloat, bottomRoom: CGFloat) {
        let top = min(measure(0, height), height)
        let middleKeeps = middle > 0 ? middle + gap : 0
        let bottomRoom = max(height - top - (top > 0 ? gap : 0) - middleKeeps, 0)
        let bottom = min(measure(3, bottomRoom), bottomRoom)
        let aidsRoom = max(bottomRoom - bottom - (bottom > 0 ? gap : 0), 0)
        let aids = min(measure(1, aidsRoom), aidsRoom)
        return (top, aids, bottom, aidsRoom, bottomRoom)
    }

    /// Takes the whole space offered.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    /// Places the rows top to bottom, the bottom stack on the lower edge.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 6 else { return }
        let width = bounds.width
        let middleNeeds = subviews[2].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        let (top, aids, bottom, aidsRoom, bottomRoom) = Self.heights(in: bounds.height, gap: gap, middle: middleNeeds) {
            index, offered in
            subviews[index].sizeThatFits(ProposedViewSize(width: width, height: offered)).height
        }
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: top))
        subviews[5].place(
            at: CGPoint(x: bounds.minX, y: bounds.maxY - bottomRoom), proposal: ProposedViewSize(width: width, height: bottomRoom))
        let aidsY = bounds.minY + (top > 0 ? top + gap : 0)
        subviews[4].place(at: CGPoint(x: bounds.minX, y: aidsY), proposal: ProposedViewSize(width: width, height: aidsRoom))
        subviews[1].place(at: CGPoint(x: bounds.minX, y: aidsY), proposal: ProposedViewSize(width: width, height: aids))
        let bottomY = bounds.maxY - bottom
        subviews[3].place(at: CGPoint(x: bounds.minX, y: bottomY), proposal: ProposedViewSize(width: width, height: bottom))
        let middleTop = aids > 0 ? aidsY + aids + gap : aidsY
        let middleBottom = bottom > 0 ? bottomY - gap : bounds.maxY
        subviews[2].place(
            at: CGPoint(x: bounds.minX, y: middleTop),
            proposal: ProposedViewSize(width: width, height: max(middleBottom - middleTop, 0)))
    }
}

/// Content at its own height, or, when it is taller than its room, in a scroll view as tall as
/// the room: the picture's top rows and bottom stack (``PictureOverlay``), so neither runs past
/// the picture or pushes the controls around it. While the content fits there is no scroll
/// view, so the picture around the content keeps its touches: a scroll view kept for both cases
/// took the taps beside the content (issue #275; docs/TESTING.md, "The 375-point overlap checks").
///
/// The content is therefore rebuilt when it starts or stops scrolling, and loses the state its
/// views hold. What must last is kept above it, on the camera screen: ``SteadyHintPresence``,
/// ``EndedRunsPresence`` and ``NoticeArrivals``. Put new state of a card or a hint there too.
struct ScrollingWhenTaller<Content: View>: View {
    /// The room, in points, or `nil` before it is measured.
    let room: CGFloat?

    /// The content.
    let content: Content

    /// The content's measured height.
    @State private var contentHeight: CGFloat = 0

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - room: The room, in points, or `nil` before it is measured.
    ///   - content: The content.
    init(room: CGFloat?, @ViewBuilder content: () -> Content) {
        self.room = room
        self.content = content()
    }

    /// The content, or the content in a scroll view.
    var body: some View {
        if let room, Self.scrolls(contentHeight: contentHeight, room: room) {
            ScrollView { measured }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: room)
        } else {
            measured
        }
    }

    /// Whether content of a height scrolls in a room: when it is more than half a point taller.
    ///
    /// - Parameters:
    ///   - contentHeight: The content's height, in points.
    ///   - room: The room, in points.
    static func scrolls(contentHeight: CGFloat, room: CGFloat) -> Bool {
        contentHeight > room + 0.5
    }

    /// The content, measured.
    private var measured: some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
    }
}

/// Two parts on one line, the first at the leading edge and the second at the trailing edge, or
/// the second under the first, still at the trailing edge, when they don't fit side by side: the
/// format status and the pills on the picture (``PictureOverlay``, row 1).
struct LeadingTrailingRowLayout: Layout {
    /// The space between the two parts, in points, across and down.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter spacing: The space between the parts, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// The parts' natural sizes, and whether they share one line in a width.
    ///
    /// - Parameters:
    ///   - sizes: The natural sizes of the leading and trailing parts.
    ///   - width: The width, in points.
    ///   - spacing: The space between the parts, in points.
    /// - Returns: `true` when both fit on one line.
    static func fitsOnOneLine(_ sizes: [CGSize], width: CGFloat, spacing: CGFloat) -> Bool {
        let visible = sizes.filter { $0.width > 0 }
        let total = visible.reduce(0) { $0 + $1.width } + spacing * CGFloat(max(visible.count - 1, 0))
        return total <= width
    }

    /// The width offered, and the height of one line or two.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let natural = sizes.reduce(0) { $0 + $1.width } + spacing
        let width = proposal.width ?? natural
        if Self.fitsOnOneLine(sizes, width: width, spacing: spacing) { return CGSize(width: width, height: sizes.map(\.height).max() ?? 0) }
        let wrapped = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        let visible = wrapped.map(\.height).filter { $0 > 0 }
        return CGSize(width: width, height: visible.reduce(0, +) + spacing * CGFloat(max(visible.count - 1, 0)))
    }

    /// Places the first part at the leading edge and the others at the trailing edge, on the
    /// same line or below. On a line of its own a part is offered the whole width, so the pills
    /// fold into +n rather than run past the edge.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let natural = subviews.map { $0.sizeThatFits(.unspecified) }
        let oneLine = Self.fitsOnOneLine(natural, width: bounds.width, spacing: spacing)
        let sizes = oneLine ? natural : subviews.map { $0.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)) }
        var y = bounds.minY
        for (index, subview) in subviews.enumerated() {
            let size = sizes[index]
            let x = index == 0 ? bounds.minX : bounds.maxX - size.width
            // On one line the parts are level at their middles: a format status with a 44-point
            // target and a 28-point pill beside it were 8 points apart at their tops.
            let top = oneLine ? bounds.minY + (bounds.height - size.height) / 2 : y
            // On one line each part is offered no size, so it takes its natural one: offered its
            // measured width, the pills could round a fraction of a point short and fold a pill
            // into +n. On a line of its own a part is offered the whole width.
            subview.place(
                at: CGPoint(x: x, y: top), proposal: oneLine ? .unspecified : ProposedViewSize(width: bounds.width, height: nil))
            if !oneLine, size.height > 0 { y += size.height + spacing }
        }
    }
}

/// Parts in a row that wraps onto new lines at the leading edge when they don't fit: the
/// warning chips on the picture (``PictureOverlay``, row 2).
struct WrappingRowLayout: Layout {
    /// The space between parts, in points, across and down.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter spacing: The space between parts, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// Where each part goes in a width, from the top leading corner, and the size of the whole.
    ///
    /// - Parameters:
    ///   - sizes: The parts' natural sizes.
    ///   - width: The width, in points.
    ///   - spacing: The space between parts, in points.
    /// - Returns: Each part's origin, and the size of the whole.
    static func arrangement(_ sizes: [CGSize], width: CGFloat, spacing: CGFloat) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for size in sizes {
            if x > 0, x + size.width > width {
                y += lineHeight + spacing
                x = 0
                lineHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (origins, CGSize(width: widest, height: sizes.isEmpty ? 0 : y + lineHeight))
    }

    /// The size the wrapped parts take.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
        return Self.arrangement(sizes, width: proposal.width ?? .infinity, spacing: spacing).size
    }

    /// Places the parts line by line. A part wider than the whole width is offered that width,
    /// so its words wrap rather than run off the screen.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)) }
        let origins = Self.arrangement(sizes, width: bounds.width, spacing: spacing).origins
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: bounds.minX + origins[index].x, y: bounds.minY + origins[index].y), proposal: ProposedViewSize(sizes[index]))
        }
    }
}

extension NamedCoordinateSpace {
    /// The camera screen's own coordinate space, which ``CameraReadyView`` declares: frames
    /// measured in it don't change while a sheet over the camera moves the window's content, so
    /// measuring the picture, Q's panel and the picture's free middle never redraws the camera
    /// behind a sheet (``PictureOverlay``).
    static var camera: NamedCoordinateSpace { .named("NopeUI.camera") }

    /// The content of the camera's list at the accessibility text sizes: frames in it don't change while
    /// the list scrolls.
    static var cameraList: NamedCoordinateSpace { .named("NopeUI.cameraList") }
}
