import SwiftUI

extension NopeSize {
    /// 10 points: how far a finger must move along the lens row or the mode row before a slide
    /// starts and the outline appears (docs/design/release-1.1-final.md, section 17; issue #239).
    /// A shorter movement stays a tap. Not in tokens.md yet.
    static let slideStart: CGFloat = 10

    /// 44 points: how far a slide may go away from the lens row or the mode row, across its
    /// direction, before it is cancelled; and how near an end of the scrolling mode row the
    /// finger must be for the row to move under it (docs/design/release-1.1-final.md, section 17,
    /// decisions 125 and 126). Not in tokens.md yet.
    static let slideCancel: CGFloat = 44
}

/// Slide to select on the lens row and the mode row (issue #239; docs/design/release-1.1-final.md,
/// section 17; decisions 125 and 126): the rules, as plain functions of points and frames, so they
/// are tested without a screen.
///
/// A slide starts on an item, after the finger has moved ``NopeSize/slideStart`` along the row. An
/// outline then follows the finger to the item under it, and on lift that item is selected, once.
/// More than ``NopeSize/slideCancel`` away from the row, across its direction, the slide is
/// cancelled until the finger comes back. Beyond the row's first or last item, such as over
/// Switch Camera at the lens row's end, no item is under the finger. The functions take frames
/// in any one coordinate space, so they hold for a vertical row and for right-to-left, where the
/// items' order is mirrored and the slide follows the finger.
enum SelectionSlide {
    /// One item of a row and its frame (its hit target).
    struct Item<ID: Hashable>: Equatable {
        /// The item's identifier.
        let id: ID

        /// The item's frame, in the row's coordinate space.
        let frame: CGRect

        /// Creates an item.
        ///
        /// - Parameters:
        ///   - id: The item's identifier.
        ///   - frame: The item's frame, in the row's coordinate space.
        init(id: ID, frame: CGRect) {
            self.id = id
            self.frame = frame
        }
    }

    /// What is under the finger during a slide.
    enum Target<ID: Hashable>: Equatable {
        /// An item: the outline is on it, and lifting selects it.
        case item(ID)

        /// Beyond the row's first or last item, along the row: nothing is outlined, and lifting
        /// selects nothing.
        case outside

        /// More than the cancel distance away from the row, across it: nothing is outlined, and
        /// lifting selects nothing.
        case cancelled

        /// The item under the finger, or `nil`.
        var id: ID? {
            if case .item(let id) = self { id } else { nil }
        }
    }

    /// The end of a row the finger is near, in coordinate terms: toward the smaller coordinate
    /// (the left, or the top) or the larger one.
    enum Edge: Equatable {
        /// The end at the smaller coordinate: the left of a horizontal row, the top of a vertical
        /// one.
        case minimum

        /// The end at the larger coordinate: the right of a horizontal row, the bottom of a
        /// vertical one.
        case maximum
    }

    /// 2 points: the width of the outline that follows the finger (docs/design/release-1.1-final.md,
    /// section 17: "the selected shape, 2 points, label color, no fill").
    static let outlineWidth: CGFloat = 2

    /// 120: points a second the scrolling mode row moves under a finger held near one of its ends
    /// (decision 126: "at a steady rate"; docs/design/tokens.md). Constant: no ramp and no easing,
    /// whatever the depth of the finger in the zone, the same toward both ends, in right-to-left
    /// and with Reduce Motion. The design lead's reason (design 17), an estimate, not measured on
    /// iOS: the mode words are estimated at about 55 to 84 points wide from the Mac system font at
    /// 15 and 19 points of text, and from that estimate each stays outlined under a still finger
    /// for about half a second, long enough to read it and lift on it (decision 125: nothing runs
    /// past under the finger). How it feels is a device check.
    static let edgeScrollRate: CGFloat = 120

    /// The half point by which an item may pass an edge and still count as in view, for the
    /// rounding of frames.
    static let rounding: CGFloat = 0.5

    /// Whether a movement has gone far enough along the row for the slide to start.
    ///
    /// - Parameters:
    ///   - translation: The finger's movement since it touched, in points.
    ///   - axis: The row's direction.
    ///   - startDistance: The distance along the row that starts a slide;
    ///     ``NopeSize/slideStart`` by default.
    /// - Returns: `true` once the movement along the row is at least `startDistance`, whichever
    ///   way; movement across the row doesn't count.
    static func hasStarted(translation: CGSize, axis: Axis, startDistance: CGFloat = NopeSize.slideStart) -> Bool {
        abs(along(translation, axis)) >= startDistance
    }

    /// The item whose frame holds a point: where a slide may start. A point in a gap between
    /// items, or off every item, starts no slide.
    ///
    /// - Parameters:
    ///   - point: The point, in the items' coordinate space.
    ///   - items: The row's items.
    /// - Returns: The item's identifier, or `nil`.
    static func item<ID>(containing point: CGPoint, in items: [Item<ID>]) -> ID? {
        items.first { !$0.frame.isEmpty && $0.frame.contains(point) }?.id
    }

    /// What is under the finger: the item whose span along the row holds it; in a gap between two
    /// items, the nearer one, split at the middle of the gap, so the outline never leaves the row
    /// mid-slide; nothing beyond the first or last item; and cancelled when the finger is more than
    /// `cancelDistance` away from the row across it.
    ///
    /// - Parameters:
    ///   - point: The finger, in the items' coordinate space.
    ///   - items: The row's items, in any order.
    ///   - axis: The row's direction.
    ///   - cancelDistance: How far across the row the finger may go; ``NopeSize/slideCancel`` by
    ///     default.
    /// - Returns: The target.
    static func target<ID>(
        at point: CGPoint, items: [Item<ID>], axis: Axis, cancelDistance: CGFloat = NopeSize.slideCancel
    ) -> Target<ID> {
        let shown = items.filter { !$0.frame.isEmpty }
        guard !shown.isEmpty else { return .outside }
        let row = shown.dropFirst().reduce(shown[0].frame) { $0.union($1.frame) }
        let across = acrossValue(point, axis)
        let distanceAway = max(0, acrossMin(row, axis) - across, across - acrossMax(row, axis))
        if distanceAway > cancelDistance { return .cancelled }
        let position = alongValue(point, axis)
        let ordered = shown.sorted { alongMin($0.frame, axis) < alongMin($1.frame, axis) }
        guard let first = ordered.first, let last = ordered.last,
            position >= alongMin(first.frame, axis), position <= alongMax(last.frame, axis)
        else { return .outside }
        if let holding = ordered.first(where: { position >= alongMin($0.frame, axis) && position <= alongMax($0.frame, axis) }) {
            return .item(holding.id)
        }
        // In a gap: the item before it and the item after it, split at the gap's middle.
        for (before, after) in zip(ordered, ordered.dropFirst())
        where position > alongMax(before.frame, axis) && position < alongMin(after.frame, axis) {
            let middle = (alongMax(before.frame, axis) + alongMin(after.frame, axis)) / 2
            return .item(position < middle ? before.id : after.id)
        }
        return .outside
    }

    /// The items as far as they are in view: each frame cut to the visible part of the row, and
    /// an item wholly out of view left out, so a hidden item is never under the finger.
    ///
    /// - Parameters:
    ///   - items: The row's items.
    ///   - viewport: The visible part of the row, in the items' coordinate space.
    /// - Returns: The visible items.
    static func visible<ID>(_ items: [Item<ID>], in viewport: CGRect) -> [Item<ID>] {
        items.compactMap { item in
            let shown = item.frame.intersection(viewport)
            return shown.isNull || shown.isEmpty ? nil : Item(id: item.id, frame: shown)
        }
    }

    /// The end of a scrolling row toward which the row should move under the finger: the finger
    /// is within `zone` of that end of the visible row and an item lies beyond it, at least in
    /// part. `nil` while the finger is elsewhere, or nothing lies beyond the end it is near.
    ///
    /// - Parameters:
    ///   - point: The finger, in the items' coordinate space.
    ///   - viewport: The visible part of the row, in the same space.
    ///   - items: Every item of the row, in view or not.
    ///   - axis: The row's direction.
    ///   - zone: How near an end the finger must be; ``NopeSize/slideCancel`` by default.
    /// - Returns: The end, or `nil`.
    static func edge<ID>(
        at point: CGPoint, viewport: CGRect, items: [Item<ID>], axis: Axis, zone: CGFloat = NopeSize.slideCancel
    ) -> Edge? {
        let position = alongValue(point, axis)
        let start = alongMin(viewport, axis), end = alongMax(viewport, axis)
        let shown = items.filter { !$0.frame.isEmpty }
        if position <= start + zone, shown.contains(where: { alongMin($0.frame, axis) < start - rounding }) {
            return .minimum
        }
        if position >= end - zone, shown.contains(where: { alongMax($0.frame, axis) > end + rounding }) {
            return .maximum
        }
        return nil
    }

    // MARK: Coordinates along and across a row

    private static func along(_ size: CGSize, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? size.width : size.height
    }

    private static func alongValue(_ point: CGPoint, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? point.x : point.y
    }

    private static func acrossValue(_ point: CGPoint, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? point.y : point.x
    }

    private static func alongMin(_ rect: CGRect, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? rect.minX : rect.minY
    }

    private static func alongMax(_ rect: CGRect, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? rect.maxX : rect.maxY
    }

    private static func acrossMin(_ rect: CGRect, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? rect.minY : rect.minX
    }

    private static func acrossMax(_ rect: CGRect, _ axis: Axis) -> CGFloat {
        axis == .horizontal ? rect.maxY : rect.maxX
    }
}

extension SelectionSlide.Item: Sendable where ID: Sendable {}

extension SelectionSlide.Target: Sendable where ID: Sendable {}

// MARK: - The gesture

/// The frames of a row's items, written by each item as it is laid out and read by the slide.
/// A reference, so a frame that changes, as when the mode row scrolls, doesn't redraw the row.
@MainActor
final class SelectionSlideFrames {
    /// Each item's frame, in the row's coordinate space, by its identifier.
    var frames: [AnyHashable: CGRect] = [:]

    /// Creates an empty set of frames.
    init() {}
}

/// What a row tells its items while a slide may run: where to report their frames, and which
/// item the outline is on.
struct SelectionSlideContext {
    /// The name of the row's coordinate space.
    let space: String

    /// Where the items report their frames.
    let frames: SelectionSlideFrames

    /// The item the outline is on, or `nil`.
    let outlined: AnyHashable?

    /// The namespace in which the outline moves from item to item.
    let namespace: Namespace.ID

    /// Creates the context.
    ///
    /// - Parameters:
    ///   - space: The name of the row's coordinate space.
    ///   - frames: Where the items report their frames.
    ///   - outlined: The item the outline is on, or `nil`.
    ///   - namespace: The namespace in which the outline moves from item to item.
    init(space: String, frames: SelectionSlideFrames, outlined: AnyHashable?, namespace: Namespace.ID) {
        self.space = space
        self.frames = frames
        self.outlined = outlined
        self.namespace = namespace
    }
}

extension EnvironmentValues {
    /// The slide of the row around this view, or `nil` outside a row that slides.
    @Entry var selectionSlideContext: SelectionSlideContext? = nil

    /// The namespace of the slide's outline while it is on this item, or `nil` while it isn't
    /// (``SelectionSlideOutline``).
    @Entry var selectionSlideOutline: Namespace.ID? = nil
}

/// Moves a scrolling row by a distance toward one of its ends, so the items beyond it come in.
typealias SelectionSlideScroll = @MainActor (SelectionSlide.Edge, CGFloat) -> Void

/// Adds slide to select to a row of items (``SelectionSlide``): the gesture, the outline's place,
/// the selection tick and, for a row that scrolls, the row's movement near its ends.
///
/// The gesture is a high-priority drag that starts only after ``NopeSize/slideStart``, so a tap
/// still reaches the item's button, and a slide that starts on an item belongs to the row and not
/// to the gestures of the picture or a scroll view around it. It is not offered while
/// `isEnabled` is `false` (the row is busy), and a slide under way when the row becomes busy is
/// dropped. VoiceOver, Switch Control, Full Keyboard Access and Voice Control keep the items'
/// own elements and actions: nothing is added for them.
struct SelectionSlideRow<ID: Hashable>: ViewModifier {
    /// The row's direction.
    let axis: Axis

    /// Whether a slide may run: `false` while the row is busy or has one item.
    let isEnabled: Bool

    /// The item in use: lifting on it changes nothing.
    let selectedID: ID?

    /// The name of the row's coordinate space.
    let space: String

    /// Selects an item, once, on lift.
    let commit: (ID) -> Void

    /// Moves the row toward an end, for a row that scrolls; `nil` for one that fits.
    let scroll: SelectionSlideScroll?

    /// Where a touch is in the slide.
    private enum Phase: Equatable {
        /// No touch, or one that hasn't moved far enough to be a drag.
        case idle
        /// A touch that started on an item and hasn't moved far enough along the row.
        case pending
        /// A slide: the outline follows the finger.
        case sliding
        /// A touch that started off every item, or a slide dropped because the row became busy:
        /// nothing happens until the finger lifts.
        case ignored
    }

    @State private var frames = SelectionSlideFrames()
    @State private var phase = Phase.idle
    @State private var outlined: ID?
    @State private var lastOutlined: ID?
    @State private var ticks = 0
    @State private var location: CGPoint?
    @State private var size = CGSize.zero
    @State private var edge: SelectionSlide.Edge?
    @State private var edgeTask: Task<Void, Never>?
    @GestureState private var isTouching = false
    @Namespace private var outlineSpace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the slide for a row.
    ///
    /// - Parameters:
    ///   - axis: The row's direction.
    ///   - isEnabled: Whether a slide may run.
    ///   - selectedID: The item in use.
    ///   - space: The name of the row's coordinate space; unique on the screen.
    ///   - scroll: Moves the row toward an end, for a row that scrolls.
    ///   - commit: Selects an item on lift.
    init(
        axis: Axis, isEnabled: Bool, selectedID: ID?, space: String, scroll: SelectionSlideScroll? = nil,
        commit: @escaping (ID) -> Void
    ) {
        self.axis = axis
        self.isEnabled = isEnabled
        self.selectedID = selectedID
        self.space = space
        self.scroll = scroll
        self.commit = commit
    }

    /// The row with the slide.
    ///
    /// - Parameter content: The row.
    func body(content: Content) -> some View {
        content
            .environment(
                \.selectionSlideContext,
                SelectionSlideContext(space: space, frames: frames, outlined: outlinedKey, namespace: outlineSpace))
            .coordinateSpace(.named(space))
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .highPriorityGesture(drag, including: isEnabled ? .all : .subviews)
            // One tick each time the outline moves to another item (design 17).
            .sensoryFeedback(.selection, trigger: ticks)
            .onChange(of: isTouching) { _, touching in
                if !touching { reset() }
            }
            .onChange(of: isEnabled) { _, enabled in
                // A slide under way when the row becomes busy is dropped (design 17, "Busy").
                guard !enabled, phase != .idle else { return }
                phase = .ignored
                clearOutline()
            }
            .onDisappear { reset() }
            .task { await showSimulatedOutline() }
    }

    /// Debug builds only: puts the outline on one item at launch, as a slide would, for the UI
    /// tests' accessibility audits and contrast checks of the outline, which a test can't hold
    /// on screen while it audits (`-NopeSimulatedSlideOutline <space>:<index>`, the index along
    /// the row from its left or top, from 0). Release builds do nothing.
    private func showSimulatedOutline() async {
        #if DEBUG
        guard let value = UserDefaults.standard.string(forKey: "NopeSimulatedSlideOutline") else { return }
        let parts = value.split(separator: ":")
        guard parts.count == 2, parts[0] == space, let index = Int(parts[1]) else { return }
        // The items report their frames once laid out; wait for them, for at most two seconds.
        for _ in 0..<20 {
            let ordered = SelectionSlide.visible(items, in: viewport).sorted {
                axis == .horizontal ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY
            }
            if ordered.indices.contains(index) {
                outlined = ordered[index].id
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        #endif
    }

    /// The drag that runs the slide.
    private var drag: some Gesture {
        DragGesture(minimumDistance: NopeSize.slideStart, coordinateSpace: .named(space))
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in changed(value) }
            .onEnded { value in ended(value) }
    }

    /// The outlined item's identifier, as the items compare it.
    private var outlinedKey: AnyHashable? {
        guard let outlined else { return nil }
        return AnyHashable(outlined)
    }

    /// The row's items with their frames.
    private var items: [SelectionSlide.Item<ID>] {
        frames.frames.compactMap { key, frame in
            (key.base as? ID).map { SelectionSlide.Item(id: $0, frame: frame) }
        }
    }

    /// The visible part of the row, in its own coordinate space.
    private var viewport: CGRect {
        CGRect(origin: .zero, size: size)
    }

    /// Follows the finger.
    ///
    /// - Parameter value: The drag's state.
    private func changed(_ value: DragGesture.Value) {
        guard isEnabled else { return }
        if phase == .idle {
            phase = SelectionSlide.item(containing: value.startLocation, in: SelectionSlide.visible(items, in: viewport)) == nil
                ? .ignored : .pending
        }
        if phase == .pending, SelectionSlide.hasStarted(translation: value.translation, axis: axis) {
            phase = .sliding
        }
        guard phase == .sliding else { return }
        location = value.location
        follow(value.location)
    }

    /// Selects the item under the finger on lift, unless it is the item in use.
    ///
    /// - Parameter value: The drag's last state.
    private func ended(_ value: DragGesture.Value) {
        defer { reset() }
        guard isEnabled, phase == .sliding else { return }
        let target = SelectionSlide.target(at: value.location, items: SelectionSlide.visible(items, in: viewport), axis: axis)
        guard let id = target.id, id != selectedID else { return }
        commit(id)
    }

    /// Moves the outline to the item under a point, ticks when it reaches another item, and starts
    /// or stops the row's movement near an end.
    ///
    /// - Parameter point: The finger, in the row's coordinate space.
    private func follow(_ point: CGPoint) {
        let target = SelectionSlide.target(at: point, items: SelectionSlide.visible(items, in: viewport), axis: axis)
        let next = target.id
        if next != outlined {
            if let next {
                if let lastOutlined, lastOutlined != next { ticks += 1 }
                lastOutlined = next
            }
            withAnimation(NopeMotion.select(reduceMotion: reduceMotion)) { outlined = next }
        }
        let nextEdge = target == .cancelled || scroll == nil
            ? nil : SelectionSlide.edge(at: point, viewport: viewport, items: items, axis: axis)
        moveRow(toward: nextEdge)
    }

    /// Starts, keeps or stops the row's movement toward an end. The row moves at
    /// ``SelectionSlide/edgeScrollRate`` while the finger stays near the end and items lie beyond
    /// it; the outline is placed again after each step, because the items move under a finger that
    /// may not.
    ///
    /// - Parameter newEdge: The end to move toward, or `nil` to stop.
    private func moveRow(toward newEdge: SelectionSlide.Edge?) {
        guard newEdge != edge else { return }
        edge = newEdge
        edgeTask?.cancel()
        edgeTask = nil
        guard let newEdge, let scroll else { return }
        edgeTask = Task { @MainActor in
            let clock = ContinuousClock()
            var last = clock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled else { return }
                let now = clock.now
                let elapsed = last.duration(to: now)
                last = now
                let seconds = CGFloat(elapsed.components.seconds) + CGFloat(elapsed.components.attoseconds) / 1e18
                scroll(newEdge, SelectionSlide.edgeScrollRate * seconds)
                if let location { follow(location) }
            }
        }
    }

    /// Removes the outline without a tick.
    private func clearOutline() {
        withAnimation(NopeMotion.select(reduceMotion: reduceMotion)) { outlined = nil }
        moveRow(toward: nil)
    }

    /// Ends the slide: no outline, no movement, ready for the next touch.
    private func reset() {
        phase = .idle
        lastOutlined = nil
        location = nil
        clearOutline()
    }
}

/// Makes a view one item of the slide of the row around it: it reports its frame, and tells the
/// views inside it whether the outline is on it.
struct SelectionSlideItem: ViewModifier {
    /// The item's identifier.
    let id: AnyHashable

    @Environment(\.selectionSlideContext) private var context

    /// Creates the item.
    ///
    /// - Parameter id: The item's identifier, of the row's identifier type.
    init(id: AnyHashable) {
        self.id = id
    }

    /// The item.
    ///
    /// - Parameter content: The item's control.
    @ViewBuilder func body(content: Content) -> some View {
        if let context {
            let space = context.space
            content
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { frame in
                    context.frames.frames[id] = frame
                }
                .onDisappear { context.frames.frames[id] = nil }
                .environment(\.selectionSlideOutline, context.outlined == id ? context.namespace : nil)
        } else {
            content
        }
    }
}

/// Draws the slide's outline on an item's visible shape while the outline is on it: 2 points, in
/// the label color, no fill, drawn inward so nothing moves (design 17). It moves from item to item
/// with ``NopeMotion/select``, or without animation with Reduce Motion. The label color is white
/// with Standard, the theme's label color in a theme, and the night red in Night Mode (the night
/// multiply), so the outline is measured with the row's other marks (issue #250).
struct SelectionSlideOutline<S: InsettableShape>: ViewModifier {
    /// The item's visible shape.
    let shape: S

    @Environment(\.selectionSlideOutline) private var namespace

    /// Creates the outline.
    ///
    /// - Parameter shape: The item's visible shape.
    init(shape: S) {
        self.shape = shape
    }

    /// The item with the outline over it while the outline is on it.
    ///
    /// - Parameter content: The item's visible shape and label.
    func body(content: Content) -> some View {
        content.overlay {
            if let namespace {
                shape
                    .strokeBorder(NopeColor.label, lineWidth: SelectionSlide.outlineWidth)
                    .matchedGeometryEffect(id: "selectionSlideOutline", in: namespace)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Gives an item's label the label color while the outline is on it, as the design's figure draws
/// the outlined item (docs/design/release-1.1-final/row-drag.html: the outlined word in the label
/// color, the others in the strip's idle gray). The item in use keeps its look until the end
/// (design 17), so its label is left as it is.
struct SelectionSlideLabel: ViewModifier {
    /// Whether the item is the one in use.
    let isSelected: Bool

    @Environment(\.selectionSlideOutline) private var namespace

    /// Creates the label's style.
    ///
    /// - Parameter isSelected: Whether the item is the one in use.
    init(isSelected: Bool) {
        self.isSelected = isSelected
    }

    /// The label, in the label color while outlined.
    ///
    /// - Parameter content: The item's label.
    @ViewBuilder func body(content: Content) -> some View {
        if namespace != nil, !isSelected {
            content.foregroundStyle(NopeColor.label)
        } else {
            content
        }
    }
}

extension View {
    /// Gives this item's label the label color while the slide's outline is on it, unless it is
    /// the item in use (``SelectionSlideLabel``).
    ///
    /// - Parameter isSelected: Whether the item is the one in use.
    /// - Returns: The label.
    func selectionSlideLabel(isSelected: Bool) -> some View {
        modifier(SelectionSlideLabel(isSelected: isSelected))
    }

    /// Adds slide to select to this row (``SelectionSlideRow``).
    ///
    /// - Parameters:
    ///   - axis: The row's direction.
    ///   - isEnabled: Whether a slide may run: `false` while busy or with one item.
    ///   - selectedID: The item in use.
    ///   - space: A name for the row's coordinate space, unique on the screen.
    ///   - scroll: Moves the row toward an end, for a row that scrolls.
    ///   - commit: Selects an item on lift.
    /// - Returns: The row.
    func selectionSlideRow<ID: Hashable>(
        axis: Axis, isEnabled: Bool, selectedID: ID?, space: String, scroll: SelectionSlideScroll? = nil,
        commit: @escaping (ID) -> Void
    ) -> some View {
        modifier(SelectionSlideRow(axis: axis, isEnabled: isEnabled, selectedID: selectedID, space: space, scroll: scroll, commit: commit))
    }

    /// Makes this view one item of the slide of the row around it (``SelectionSlideItem``).
    ///
    /// - Parameter id: The item's identifier, of the row's identifier type.
    /// - Returns: The item.
    func selectionSlideItem<ID: Hashable>(_ id: ID) -> some View {
        modifier(SelectionSlideItem(id: AnyHashable(id)))
    }

    /// Draws the slide's outline on this item's visible shape while the outline is on it
    /// (``SelectionSlideOutline``).
    ///
    /// - Parameter shape: The item's visible shape.
    /// - Returns: The item.
    func selectionSlideOutline<S: InsettableShape>(in shape: S) -> some View {
        modifier(SelectionSlideOutline(shape: shape))
    }
}
