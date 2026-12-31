import SwiftUI

/// The rule of the edge fade (docs/design/release-1.1.md, section 25.2): a row that scrolls is
/// clipped at its container's edge, and at an edge with content beyond it the content fades out
/// over `NopeSize.edgeFade` points. At an edge with nothing beyond it there is no fade, and a row whose
/// content fits, or exactly fills its container, has none at all.
///
/// It is a pure function of the scroll position, so it is tested without a screen
/// (`EdgeFadeTests`); `View.edgeFade(axis:length:)` draws it.
enum EdgeFadeRule {
    /// Half a point: content that reaches less than this beyond an edge counts as none, so the
    /// rounding of a row that exactly fills its container draws no fade.
    static let tolerance: CGFloat = 0.5

    /// How strongly each end of a row fades, from 0 (no fade) to 1 (the full fade): the content
    /// beyond that end, in points, over `NopeSize.edgeFade`. The fade grows over the first
    /// 16 points of scrolling, so it follows the scroll instead of switching on.
    struct Edges: Equatable, Sendable {
        /// The fade at the leading end (the top, for a vertical row).
        let leading: CGFloat

        /// The fade at the trailing end (the bottom, for a vertical row).
        let trailing: CGFloat

        /// No fade at either end.
        static let none = Edges(leading: 0, trailing: 0)

        /// Creates the fades of the two ends.
        ///
        /// - Parameters:
        ///   - leading: The fade at the leading end, 0 to 1.
        ///   - trailing: The fade at the trailing end, 0 to 1.
        init(leading: CGFloat, trailing: CGFloat) {
            self.leading = leading
            self.trailing = trailing
        }

        /// The fades by screen side for a horizontal row: right to left, the leading end is on
        /// the right, so the fade is mirrored (design, 25.2).
        ///
        /// - Parameter layoutDirection: The row's layout direction.
        /// - Returns: The fade on the left side and on the right side, 0 to 1.
        func sides(in layoutDirection: LayoutDirection) -> (left: CGFloat, right: CGFloat) {
            layoutDirection == .rightToLeft ? (trailing, leading) : (leading, trailing)
        }
    }

    /// The fades for a scroll position.
    ///
    /// - Parameters:
    ///   - offset: How far the row is scrolled from its leading end (its top, for a vertical
    ///     row), in points.
    ///   - contentLength: The length of the row's content along the scroll axis, in points.
    ///   - containerLength: The length of the visible container along the scroll axis, in
    ///     points.
    /// - Returns: The fade at each end: none where nothing is beyond that end.
    static func edges(offset: CGFloat, contentLength: CGFloat, containerLength: CGFloat) -> Edges {
        let hidden = contentLength - containerLength
        guard hidden > tolerance else { return .none }
        let beforeStart = min(max(offset, 0), hidden)
        let afterEnd = hidden - beforeStart
        return Edges(leading: strength(beyond: beforeStart), trailing: strength(beyond: afterEnd))
    }

    /// The fades to draw: none with Reduce Transparency, which makes the edge a plain clip
    /// (design, 25.2); otherwise ``edges(offset:contentLength:containerLength:)``.
    ///
    /// - Parameters:
    ///   - offset: How far the row is scrolled from its leading end, in points.
    ///   - contentLength: The length of the row's content along the scroll axis, in points.
    ///   - containerLength: The length of the visible container along the scroll axis, in
    ///     points.
    ///   - reduceTransparency: Whether Reduce Transparency is on.
    /// - Returns: The fade at each end.
    static func edges(offset: CGFloat, contentLength: CGFloat, containerLength: CGFloat, reduceTransparency: Bool) -> Edges {
        guard !reduceTransparency else { return .none }
        return edges(offset: offset, contentLength: contentLength, containerLength: containerLength)
    }

    /// The fade for some content beyond an edge: none within ``tolerance``, then growing to the
    /// full fade at `NopeSize.edgeFade`.
    ///
    /// - Parameter beyond: The content beyond the edge, in points.
    private static func strength(beyond: CGFloat) -> CGFloat {
        guard beyond > tolerance else { return 0 }
        return min(beyond / NopeSize.edgeFade, 1)
    }

    /// Whether `-NopeSimulatedReduceTransparency YES` asks for Reduce Transparency (Debug builds
    /// only; ``NopeMaterial/simulatesReduceTransparency``): every edge fade is then drawn as with
    /// the setting, for the UI tests, which can't turn the system setting on.
    static var simulatesReduceTransparency: Bool { NopeMaterial.simulatesReduceTransparency }
}

extension View {
    /// Fades a scrolling row toward the edges that hide content (docs/design/release-1.1.md,
    /// section 25.2). Apply it to the `ScrollView`: it reads the scroll position with
    /// `onScrollGeometryChange` and masks the scroll view's clipped content.
    ///
    /// The mask is an alpha mask with no color of its own, so it is the same in Night Mode and
    /// every theme, and right to left it is mirrored. With Reduce Transparency the edge is a
    /// plain clip. The fade is decoration: it takes no touches and is hidden from assistive
    /// technologies, so a word under it keeps its target and VoiceOver reads it.
    ///
    /// - Parameters:
    ///   - axis: The scroll axis: the leading and trailing edges for `.horizontal`, the
    ///     top and bottom for `.vertical`.
    ///   - length: How far the fade reaches in from the edge, in points: ``NopeSize/edgeFade`` unless
    ///     a row's design gives another, as the manual controls' does (``ManualControlRow/fade``).
    /// - Returns: The scroll view with the fade.
    func edgeFade(axis: Axis, length: CGFloat = NopeSize.edgeFade) -> some View {
        modifier(EdgeFade(axis: axis, length: length))
    }
}

/// The edge fade of `View.edgeFade(axis:length:)`.
struct EdgeFade: ViewModifier {
    /// The scroll axis.
    let axis: Axis

    /// How far the fade reaches in from the edge, in points.
    let length: CGFloat

    /// The scroll position, as the rule reads it.
    @State private var geometry = Geometry()

    /// Whether Reduce Transparency is on.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// The layout direction, which mirrors a horizontal fade.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Creates the fade.
    ///
    /// - Parameters:
    ///   - axis: The scroll axis.
    ///   - length: How far the fade reaches in from the edge, in points.
    init(axis: Axis, length: CGFloat) {
        self.axis = axis
        self.length = length
    }

    /// The scroll position along the axis, in points.
    struct Geometry: Equatable {
        /// How far the content is scrolled from its leading end (or top).
        var offset: CGFloat = 0

        /// The content's length.
        var contentLength: CGFloat = 0

        /// The container's length.
        var containerLength: CGFloat = 0

        /// Creates a scroll position; all zero when nothing is measured yet.
        ///
        /// - Parameters:
        ///   - offset: How far the content is scrolled from its leading end (or top).
        ///   - contentLength: The content's length.
        ///   - containerLength: The container's length.
        init(offset: CGFloat = 0, contentLength: CGFloat = 0, containerLength: CGFloat = 0) {
            self.offset = offset
            self.contentLength = contentLength
            self.containerLength = containerLength
        }
    }

    /// The fades to draw now.
    private var edges: EdgeFadeRule.Edges {
        EdgeFadeRule.edges(
            offset: geometry.offset, contentLength: geometry.contentLength, containerLength: geometry.containerLength,
            reduceTransparency: reduceTransparency || EdgeFadeRule.simulatesReduceTransparency)
    }

    /// The scroll view, masked.
    ///
    /// - Parameter content: The scroll view.
    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Geometry.self) { scroll in
                // SwiftUI reports the offset from the content's leading edge in both layout
                // directions (its coordinates are mirrored right to left), and the insets on
                // the leading side are part of the scrollable length.
                switch axis {
                case .horizontal:
                    Geometry(
                        offset: scroll.contentOffset.x + scroll.contentInsets.leading,
                        contentLength: scroll.contentSize.width + scroll.contentInsets.leading + scroll.contentInsets.trailing,
                        containerLength: scroll.containerSize.width)
                case .vertical:
                    Geometry(
                        offset: scroll.contentOffset.y + scroll.contentInsets.top,
                        contentLength: scroll.contentSize.height + scroll.contentInsets.top + scroll.contentInsets.bottom,
                        containerLength: scroll.containerSize.height)
                }
            } action: { _, new in
                geometry = new
            }
            .mask { EdgeFadeMask(axis: axis, edges: edges, layoutDirection: layoutDirection, length: length) }
    }
}

/// The alpha mask of the edge fade: opaque, with each fading end going toward transparent over
/// ``length`` points. Drawn by screen side, so right to left is mirrored by the rule
/// (``EdgeFadeRule/Edges/sides(in:)``), not by the drawing.
struct EdgeFadeMask: View {
    /// The scroll axis.
    let axis: Axis

    /// The fades to draw.
    let edges: EdgeFadeRule.Edges

    /// The row's layout direction.
    let layoutDirection: LayoutDirection

    /// How far the fade reaches in from the edge, in points.
    let length: CGFloat

    /// Creates the mask.
    ///
    /// - Parameters:
    ///   - axis: The scroll axis.
    ///   - edges: The fades to draw.
    ///   - layoutDirection: The row's layout direction.
    ///   - length: How far the fade reaches in from the edge, in points.
    init(axis: Axis, edges: EdgeFadeRule.Edges, layoutDirection: LayoutDirection, length: CGFloat = NopeSize.edgeFade) {
        self.axis = axis
        self.edges = edges
        self.layoutDirection = layoutDirection
        self.length = length
    }

    /// The mask.
    var body: some View {
        let (start, end) = axis == .horizontal ? edges.sides(in: layoutDirection) : (edges.leading, edges.trailing)
        let stack = axis == .horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        stack {
            ramp(fade: start, fromStart: true)
            Rectangle()
            ramp(fade: end, fromStart: false)
        }
        // Drawn by screen side: the rule has already mirrored the ends for right to left.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// One end: from `1 - fade` at the edge to opaque, ``length`` points in.
    ///
    /// - Parameters:
    ///   - fade: How strongly the end fades, 0 to 1.
    ///   - fromStart: Whether it is the left (or top) end.
    private func ramp(fade: CGFloat, fromStart: Bool) -> some View {
        // Only the mask's alpha is used; it draws no color (design, 25.2).
        let edge = Color.black.opacity(1 - fade)  // not-a-color
        let along: (UnitPoint, UnitPoint) =
            switch axis {
            case .horizontal: fromStart ? (.leading, .trailing) : (.trailing, .leading)
            case .vertical: fromStart ? (.top, .bottom) : (.bottom, .top)
            }
        return LinearGradient(colors: [edge, Color.black], startPoint: along.0, endPoint: along.1)  // not-a-color
            .frame(
                width: axis == .horizontal ? length : nil,
                height: axis == .vertical ? length : nil)
    }
}
