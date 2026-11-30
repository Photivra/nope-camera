import SwiftUI

/// How a manual readout fits its value into its tile (docs/design/release-1.1.md, section 25.2):
/// the text keeps ``preferredInset`` (8 points) from each side of the tile and never less than
/// ``minimumInset`` (4 points), and a value that does not fit is handled in this order:
///
/// 1. ``Form/full``: the mode letter over the whole value, such as "ISO 800";
/// 2. ``Form/scaled``: the same, scaled down to ``minimumScale`` (85%) at most (chosen only where
///    it fits at ``scaledWidthFactor``, so it is never cut);
/// 3. ``Form/unitBesideMode``: the unit word moves up beside the mode letter ("M ISO" over
///    "12,096"), so the number is whole. Only a value with a unit word (ISO) has this form.
///
/// A value is never cut, rounded or abbreviated. The layout measures the forms it is given and
/// draws only the one it picks; the readout's VoiceOver label and value are the same in every
/// form, because the readout is one accessibility element (`ControlReadout`).
///
/// Its first subview is the full form, whose value text scales down when offered less than its
/// width (`minimumScaleFactor(minimumScale)`); the optional second is the unit-beside-mode form.
/// Offered no width (0), it answers its narrowest form with the smallest inset, which the readout
/// measures and reports to the row (``ReportsNarrowestWidth``) so that the row knows how far a
/// readout can shrink (`ReadoutRowLayout`).
struct ReadoutValueLayout: Layout {
    /// 8 points: the inset the design gives the text from each side of its tile
    /// (`NopeSpace.xs`).
    static let preferredInset = NopeSpace.xs

    /// 4 points: the smallest inset of the text from a side of its tile (`NopeSpace.xxs`).
    static let minimumInset = NopeSpace.xxs

    /// 85%: the most a value is scaled down before its unit moves up (design, 25.2). The value's
    /// text gets it as its `minimumScaleFactor`.
    static let minimumScale: CGFloat = 0.85

    /// 88%: how narrow the scaled value is taken to be when choosing a form. Text scaled to 85% is
    /// not 85% as wide: the system font's tracking grows as its size shrinks, so it measured
    /// about 86.5% to 87% wide in review (the design review of group S, 2026-11-30). A form is
    /// chosen only where the text fits at 88%, so the text never has to go below 85% and is
    /// never cut with "…"; `EdgeFadeTests` draws it at every width to check.
    static let scaledWidthFactor: CGFloat = 0.88

    /// How a value is drawn in its tile.
    enum Form: Equatable, Sendable {
        /// The mode letter over the whole value.
        case full

        /// The mode letter over the whole value, scaled down to 85% at most.
        case scaled

        /// The unit word beside the mode letter, over the number.
        case unitBesideMode
    }

    /// The form for a tile's width: the first of the design's order that fits with at least
    /// ``minimumInset`` on each side.
    ///
    /// - Parameters:
    ///   - fullWidth: The width of the full form at its size, in points.
    ///   - unitBesideModeWidth: The width of the unit-beside-mode form, in points, or `nil` for
    ///     a value without a unit word.
    ///   - tileWidth: The tile's width, in points.
    /// - Returns: The form to draw. A value without a unit word that is too wide even scaled is
    ///   still scaled: the readout row never offers a tile narrower than ``minimumWidth(fullWidth:unitBesideModeWidth:)``.
    static func form(fullWidth: CGFloat, unitBesideModeWidth: CGFloat?, tileWidth: CGFloat) -> Form {
        let room = tileWidth - 2 * minimumInset
        if fullWidth <= room { return .full }
        if fullWidth * scaledWidthFactor <= room { return .scaled }
        guard let unitBesideModeWidth, unitBesideModeWidth <= room else { return .scaled }
        return .unitBesideMode
    }

    /// The tile width the design asks for: the full form with ``preferredInset`` on each side.
    ///
    /// - Parameter fullWidth: The width of the full form, in points.
    /// - Returns: The width, in points.
    static func idealWidth(fullWidth: CGFloat) -> CGFloat {
        fullWidth + 2 * preferredInset
    }

    /// The narrowest tile that still draws a form whole: the narrower of the scaled and the
    /// unit-beside-mode form, with ``minimumInset`` on each side.
    ///
    /// - Parameters:
    ///   - fullWidth: The width of the full form, in points.
    ///   - unitBesideModeWidth: The width of the unit-beside-mode form, in points, or `nil`.
    /// - Returns: The width, in points.
    static func minimumWidth(fullWidth: CGFloat, unitBesideModeWidth: CGFloat?) -> CGFloat {
        let scaled = fullWidth * scaledWidthFactor
        return min(scaled, unitBesideModeWidth ?? scaled) + 2 * minimumInset
    }

    /// Creates the layout. It holds no state.
    init() {}

    /// The forms' ideal sizes: the full form, then the unit-beside-mode form if there is one.
    ///
    /// - Parameter subviews: The forms.
    private func ideals(_ subviews: Subviews) -> (full: CGSize, unitBesideMode: CGSize?) {
        let full = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        let unit = subviews.count > 1 ? subviews[1].sizeThatFits(.unspecified) : nil
        return (full, unit)
    }

    /// The size for the width offered: the ideal width when none is offered, the narrowest
    /// width when 0 is offered, and otherwise the width offered, down to the narrowest.
    ///
    /// - Parameters:
    ///   - proposal: The offered size.
    ///   - subviews: The forms.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (full, unit) = ideals(subviews)
        let height = max(full.height, unit?.height ?? 0)
        guard let width = proposal.width, width.isFinite else {
            return CGSize(width: Self.idealWidth(fullWidth: full.width), height: height)
        }
        return CGSize(width: max(width, Self.minimumWidth(fullWidth: full.width, unitBesideModeWidth: unit?.width)), height: height)
    }

    /// Draws the picked form centered, and gives the others no room (each form clips itself, so
    /// it draws nothing at no size).
    ///
    /// - Parameters:
    ///   - bounds: The tile's content rectangle.
    ///   - proposal: The offered size.
    ///   - subviews: The forms.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let (full, unit) = ideals(subviews)
        let form = Self.form(fullWidth: full.width, unitBesideModeWidth: unit?.width, tileWidth: bounds.width)
        let room = bounds.width - 2 * Self.minimumInset
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        for (index, subview) in subviews.enumerated() {
            let size: CGSize? =
                switch (form, index) {
                case (.full, 0): full
                case (.scaled, 0): CGSize(width: max(room, 0), height: full.height)
                case (.unitBesideMode, 1): unit
                default: nil
                }
            subview.place(at: center, anchor: .center, proposal: ProposedViewSize(size ?? .zero))
        }
    }
}

/// A readout's value in its tile: the mode letter over the value, in the form
/// ``ReadoutValueLayout`` picks for the tile's width.
struct ReadoutValue: View {
    /// Whether the control is set manually.
    let isManual: Bool

    /// The whole value, such as "ISO 400" or "1/60".
    let value: String

    /// The unit word and the number, for a value whose unit can move up beside the mode letter
    /// ("ISO" and "12,096"), or `nil`.
    let unitAndNumber: (unit: String, number: String)?

    /// Creates the value.
    ///
    /// - Parameters:
    ///   - isManual: Whether the control is set manually.
    ///   - value: The whole value.
    ///   - unitAndNumber: The unit word and the number, or `nil` for a value without a unit word.
    init(isManual: Bool, value: String, unitAndNumber: (unit: String, number: String)? = nil) {
        self.isManual = isManual
        self.value = value
        self.unitAndNumber = unitAndNumber
    }

    /// The forms, of which the layout draws one.
    var body: some View {
        ReadoutValueLayout {
            form {
                ReadoutModeLetter(isManual: isManual)
                Text(verbatim: value)
                    .font(NopeFont.tileName)
                    .lineLimit(1)
                    .minimumScaleFactor(ReadoutValueLayout.minimumScale)
            }
            if let unitAndNumber {
                form {
                    HStack(spacing: NopeSpace.xxs) {
                        ReadoutModeLetter(isManual: isManual)
                        Text(verbatim: unitAndNumber.unit)
                            .font(NopeFont.readoutMode)
                    }
                    Text(verbatim: unitAndNumber.number)
                        .font(NopeFont.tileName)
                        .lineLimit(1)
                }
            }
        }
    }

    /// One form: its lines stacked and centered, taking exactly the size the layout gives it and
    /// clipped to it, so a form given no size draws nothing.
    ///
    /// - Parameter lines: The mode line and the value line.
    private func form(@ViewBuilder _ lines: () -> some View) -> some View {
        VStack(spacing: NopeSpace.xxs, content: lines)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .clipped()
    }
}

/// The mode letter of a readout: "M" in its filled badge, or "A" plain in the tile's secondary
/// label color, so the mode never depends on color alone.
struct ReadoutModeLetter: View {
    /// Whether the control is set manually.
    let isManual: Bool

    /// The color of the "A", set by the tile style for its state.
    @Environment(\.nopeSecondaryLabel) private var secondaryLabel

    /// Creates the letter.
    ///
    /// - Parameter isManual: Whether the control is set manually.
    init(isManual: Bool) {
        self.isManual = isManual
    }

    /// The letter.
    var body: some View {
        if isManual {
            ManualBadge()
        } else {
            Text(verbatim: "A")
                .font(NopeFont.readoutMode)
                .foregroundStyle(secondaryLabel)
        }
    }
}

/// The narrowest width a readout's tile can take with its value whole: its narrowest form with
/// ``ReadoutValueLayout/minimumInset`` on each side. A readout sets it
/// (``ReportsNarrowestWidth``) and ``ReadoutRowLayout`` reads it, because a tile offered less than
/// its content answers its 44-point minimum target, not its content's width (the hit target's
/// `frame(minWidth:)` takes the offered width, clamped to its minimum, whenever that is less than
/// its content), so the row can't learn the narrowest width by offering none.
struct ReadoutNarrowestWidth: LayoutValueKey {
    /// No width known yet: the row then offers the tile no width and uses its answer.
    static let defaultValue: CGFloat = 0
}

/// Measures a readout's value at its narrowest, in a hidden copy behind the readout, and sets
/// ``ReadoutNarrowestWidth`` on the readout.
struct ReportsNarrowestWidth: ViewModifier {
    /// The readout's value, as the readout draws it.
    let value: ReadoutValue

    /// The narrowest width measured, in points; 0 before the first measurement.
    @State private var narrowest: CGFloat = 0

    /// Creates the modifier.
    ///
    /// - Parameter value: The readout's value, as the readout draws it.
    init(value: ReadoutValue) {
        self.value = value
    }

    /// The readout, with its narrowest width.
    ///
    /// - Parameter content: The readout.
    func body(content: Content) -> some View {
        content
            .background {
                NarrowestWidthProbe { value }
                    .hidden()
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { narrowest = $0 }
            }
            .layoutValue(key: ReadoutNarrowestWidth.self, value: narrowest)
    }
}

/// Lays its one subview out at the width it answers when offered none: for a
/// ``ReadoutValueLayout``, its narrowest form.
struct NarrowestWidthProbe: Layout {
    /// Creates the probe. It holds no state.
    init() {}

    /// The subview's size when offered no width.
    ///
    /// - Parameters:
    ///   - proposal: The offered size; its width is ignored.
    ///   - subviews: The one subview.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: 0, height: proposal.height)) ?? .zero
    }

    /// Places the subview at that size.
    ///
    /// - Parameters:
    ///   - bounds: The probe's rectangle.
    ///   - proposal: The offered size.
    ///   - subviews: The one subview.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: 0, height: proposal.height))
    }
}
