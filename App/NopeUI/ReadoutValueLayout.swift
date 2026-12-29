import SwiftUI

/// How a manual readout fits its value into its tile (docs/design/release-1.1.md, section 25.2):
/// the text keeps ``preferredInset`` (8 points) from each side of the tile and never less than
/// ``minimumInset`` (4 points), and a value that does not fit is handled in this order:
///
/// 1. ``Form/full``: the mode letter over the whole value, such as "12,800";
/// 2. ``Form/scaled``: the same, scaled down to ``minimumScale`` (85%) at most (chosen only where
///    it fits at ``scaledWidthFactor``, so it is never cut).
///
/// No readout names its control or adds a word: each is the mode letter over the value, ISO and
/// focus ("82") as the others, because the maintainer decided on 2026-12-29 that they all match. VoiceOver and Voice Control
/// keep every control's name, and VoiceOver and the dial keep focus's word ("Far 82").
///
/// A value is never cut or rounded, and a number is never abbreviated. The layout measures the forms it is given and
/// draws only the one it picks; the readout's VoiceOver label and value are the same in every
/// form, because the readout is one accessibility element (`ControlReadout`).
///
/// **Measured with the widest value** (docs/design/release-1.1-final.md, section 2A). Beside the
/// value in use, a readout gives the layout its control's widest value
/// (``SlotValue/widestText(for:in:)``), marked ``ReadoutFormRole/widestFull``, which is measured and
/// never drawn. The layout's
/// sizes and the form it picks come from the wider of the two, so they don't change while the
/// value changes, and a compact form, once reached, is kept for every value (decision 111): in
/// the scaled form every value is drawn at the widest value's scale.
///
/// **The mode line keeps its width.** The badge around "M" doesn't shrink with the text, so the
/// scaled form is never narrower than the mode letter with what stands beside it (the shutter's
/// angle in Video), marked ``ReadoutFormRole/modeLine``, as far as the tile has room.
///
/// The value in use is the subview marked ``ReadoutFormRole/full`` (the default), whose value
/// text scales down when offered less than its width (`minimumScaleFactor(minimumScale)`). Offered
/// no width (0), the layout answers its
/// narrowest form with the smallest inset, which the readout measures and reports to the row
/// (``ReportsNarrowestWidth``) so that the row knows how far a readout can shrink
/// (`ReadoutRowLayout`).
struct ReadoutValueLayout: Layout {
    /// 8 points: the inset the design gives the text from each side of its tile
    /// (`NopeSpace.xs`).
    static let preferredInset = NopeSpace.xs

    /// 4 points: the smallest inset of the text from a side of its tile (`NopeSpace.xxs`).
    static let minimumInset = NopeSpace.xxs

    /// 85%: the most a value is scaled down (design, 25.2). The value's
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
    }

    /// The form for a tile's width: whole where it fits with at least ``minimumInset`` on each side,
    /// and otherwise scaled.
    ///
    /// - Parameters:
    ///   - fullWidth: The width of the full form at its size, in points.
    ///   - tileWidth: The tile's width, in points.
    /// - Returns: The form to draw. A value too wide even scaled is still scaled: the readout row never
    ///   offers a tile narrower than ``minimumWidth(fullWidth:)``.
    static func form(fullWidth: CGFloat, tileWidth: CGFloat) -> Form {
        fullWidth <= tileWidth - 2 * minimumInset ? .full : .scaled
    }

    /// The tile width the design asks for: the full form with ``preferredInset`` on each side.
    ///
    /// - Parameter fullWidth: The width of the full form, in points.
    /// - Returns: The width, in points.
    static func idealWidth(fullWidth: CGFloat) -> CGFloat {
        fullWidth + 2 * preferredInset
    }

    /// The narrowest tile that still draws the value whole: the scaled form with ``minimumInset`` on
    /// each side.
    ///
    /// - Parameter fullWidth: The width of the full form, in points.
    /// - Returns: The width, in points.
    static func minimumWidth(fullWidth: CGFloat) -> CGFloat {
        fullWidth * scaledWidthFactor + 2 * minimumInset
    }

    /// Creates the layout. It holds no state.
    init() {}

    /// The size that measures a readout, which chooses its size and form: the wider of the value in
    /// use and the widest value.
    ///
    /// - Parameter subviews: The forms.
    private func measuredSize(_ subviews: Subviews) -> CGSize {
        Self.measure(current: ideal(of: .full, in: subviews) ?? .zero, widest: ideal(of: .widestFull, in: subviews))
    }

    /// The ideal size of the form with a role, or `nil` when there is none.
    ///
    /// - Parameters:
    ///   - role: The form's role.
    ///   - subviews: The forms.
    private func ideal(of role: ReadoutFormRole, in subviews: Subviews) -> CGSize? {
        subviews.first { $0[ReadoutFormRole.self] == role }?.sizeThatFits(.unspecified)
    }

    /// The wider of the value in use and the widest value, so that a value that is wider than the
    /// widest text by mistake is still drawn whole.
    ///
    /// - Parameters:
    ///   - current: The ideal size of the value in use.
    ///   - widest: The widest value's, or `nil` when no widest value is given.
    /// - Returns: The size.
    static func measure(current: CGSize, widest: CGSize?) -> CGSize {
        CGSize(width: max(current.width, widest?.width ?? 0), height: max(current.height, widest?.height ?? 0))
    }

    /// The width to offer the value in use in the scaled form: its own width at the scale the
    /// widest value needs to fit the room, so every value is drawn at one scale (decision 111).
    ///
    /// - Parameters:
    ///   - currentWidth: The value in use's full width, in points.
    ///   - measuredWidth: The full width that chose the form (the widest value's), in points.
    ///   - room: The tile's width less ``minimumInset`` on each side, in points.
    ///   - modeLineWidth: The width of the mode letter with what stands beside it, in points: the
    ///     value is offered at least this, because the badge doesn't scale. Defaults to 0.
    /// - Returns: The width to offer, in points; never more than `room`.
    static func scaledWidth(currentWidth: CGFloat, measuredWidth: CGFloat, room: CGFloat, modeLineWidth: CGFloat = 0) -> CGFloat {
        guard measuredWidth > 0 else { return max(room, 0) }
        return max(min(max(currentWidth * room / measuredWidth, modeLineWidth), room), 0)
    }

    /// The size for the width offered: the ideal width when none is offered, the narrowest
    /// width when 0 is offered, and otherwise the width offered, down to the narrowest.
    ///
    /// - Parameters:
    ///   - proposal: The offered size.
    ///   - subviews: The forms.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let full = measuredSize(subviews)
        guard let width = proposal.width, width.isFinite else {
            return CGSize(width: Self.idealWidth(fullWidth: full.width), height: full.height)
        }
        return CGSize(width: max(width, Self.minimumWidth(fullWidth: full.width)), height: full.height)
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
        let full = measuredSize(subviews)
        let current = ideal(of: .full, in: subviews) ?? .zero
        let form = Self.form(fullWidth: full.width, tileWidth: bounds.width)
        let room = bounds.width - 2 * Self.minimumInset
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let scaled = CGSize(
            width: Self.scaledWidth(
                currentWidth: current.width, measuredWidth: full.width, room: room,
                modeLineWidth: ideal(of: .modeLine, in: subviews)?.width ?? 0),
            height: current.height)
        for subview in subviews {
            let isDrawn = subview[ReadoutFormRole.self] == .full
            let size: CGSize = !isDrawn ? .zero : form == .full ? current : scaled
            subview.place(at: center, anchor: .center, proposal: ProposedViewSize(size))
        }
    }
}

/// What a form of a readout's value is, for ``ReadoutValueLayout``.
enum ReadoutFormRole: LayoutValueKey, Equatable {
    /// The value in use, the mode letter over the whole value.
    case full

    /// The mode letter of the value in use with what stands beside it: measured, never drawn.
    case modeLine

    /// The widest value's full form: measured, never drawn.
    case widestFull

    /// A subview without a role is the full form of the value in use.
    static let defaultValue = ReadoutFormRole.full
}

/// A readout's text: its value and what stands beside the mode letter.
struct ReadoutText {
    /// The whole value, such as "12,800" or "1/16000".
    let value: String

    /// What stands beside the mode letter, the shutter's angle in Video ("360°"), or `nil`.
    let besideMode: String?

    /// Creates the text.
    ///
    /// - Parameters:
    ///   - value: The whole value.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    init(value: String, besideMode: String? = nil) {
        self.value = value
        self.besideMode = besideMode
    }
}

/// A readout's value in its tile: the mode letter over the value, in the form
/// ``ReadoutValueLayout`` picks for the tile's width. Digits are monospaced, so values with as
/// many digits are as wide ("1/111" and "1/888"; design 2A).
struct ReadoutValue: View {
    /// Whether the control is set manually.
    let isManual: Bool

    /// The whole value, such as "400" or "1/60".
    let value: String

    /// The widest text the readout can show, measured to choose the size and the form, or `nil`
    /// to measure the value itself.
    let widest: ReadoutText?

    /// What stands beside the mode letter, the shutter's angle in Video ("180°"), or `nil`.
    let besideMode: String?

    /// Whether the camera holds a value left on automatic.
    let isHeld: Bool

    /// Creates the value.
    ///
    /// - Parameters:
    ///   - isManual: Whether the control is set manually.
    ///   - isHeld: Whether the camera holds a value left on automatic. Defaults to `false`.
    ///   - value: The whole value.
    ///   - widest: The widest text the readout can show, or `nil`.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    init(
        isManual: Bool, isHeld: Bool = false, value: String, widest: ReadoutText? = nil, besideMode: String? = nil
    ) {
        self.isManual = isManual
        self.isHeld = isHeld
        self.value = value
        self.widest = widest
        self.besideMode = besideMode
    }

    /// The forms, of which the layout draws one.
    var body: some View {
        ReadoutValueLayout {
            fullForm(value, besideMode: besideMode, isManual: isManual, isHeld: isHeld)
            if besideMode != nil {
                form { modeLine(besideMode, isManual: isManual, isHeld: isHeld) }
                    .layoutValue(key: ReadoutFormRole.self, value: .modeLine)
                    .accessibilityHidden(true)
            }
            if let widest {
                // Measured with "M" in its badge, the wider letter, so a tile is as wide on A
                // as on M.
                fullForm(widest.value, besideMode: widest.besideMode, isManual: true)
                    .layoutValue(key: ReadoutFormRole.self, value: .widestFull)
                    .accessibilityHidden(true)
            }
        }
    }

    /// The full form of a value: the mode letter over the whole value.
    ///
    /// - Parameters:
    ///   - text: The whole value.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    ///   - isManual: Whether the letter is "M".
    ///   - isHeld: Whether the letter is "H". Defaults to `false`.
    private func fullForm(_ text: String, besideMode: String?, isManual: Bool, isHeld: Bool = false) -> some View {
        form {
            modeLine(besideMode, isManual: isManual, isHeld: isHeld)
            Text(verbatim: text)
                .font(NopeFont.readoutValue)
                .lineLimit(1)
                .minimumScaleFactor(ReadoutValueLayout.minimumScale)
        }
    }

    /// The mode letter with what stands beside it.
    ///
    /// - Parameters:
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    ///   - isManual: Whether the letter is "M".
    ///   - isHeld: Whether the letter is "H".
    private func modeLine(_ besideMode: String?, isManual: Bool, isHeld: Bool) -> some View {
        HStack(spacing: NopeSpace.xxs) {
            ReadoutModeLetter(isManual: isManual, isHeld: isHeld)
            if let besideMode {
                Text(verbatim: besideMode)
                    .font(NopeFont.readoutMode.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(ReadoutValueLayout.minimumScale)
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

/// The mode letter of a readout: "M" in its filled badge, "A" plain, or "H" plain for a value
/// left on automatic that the camera holds (`SlotValue.isHeld(_:in:)`), all in the tile's label
/// color, which keeps 7:1 over the live picture and on an open readout in every provided theme
/// (docs/design/tokens.md, "Materials"). The badge tells the modes apart, never color alone.
struct ReadoutModeLetter: View {
    /// Whether the control is set manually.
    let isManual: Bool

    /// Whether the camera holds a value left on automatic.
    let isHeld: Bool

    /// Creates the letter.
    ///
    /// - Parameters:
    ///   - isManual: Whether the control is set manually.
    ///   - isHeld: Whether the camera holds a value left on automatic. Defaults to `false`.
    init(isManual: Bool, isHeld: Bool = false) {
        self.isManual = isManual
        self.isHeld = isHeld
    }

    /// The letter.
    var body: some View {
        if isManual {
            ManualBadge()
        } else {
            Text(verbatim: isHeld ? "H" : "A")
                .font(NopeFont.readoutMode)
        }
    }
}

/// The narrowest width a readout's tile can take with its value whole: its narrowest form with
/// ``ReadoutValueLayout/minimumInset`` on each side. A readout sets it
/// (``ReportsNarrowestWidth``) and ``ReadoutRowLayout`` reads it, because a tile offered less than
/// its content answers its 44-point minimum target, not its content's width (the hit target's
/// `frame(minWidth:)` takes the offered width, clamped to its minimum, whenever that is less than
/// its content), so the row can't learn the narrowest width by offering none.
enum ReadoutNarrowestWidth: LayoutValueKey {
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
