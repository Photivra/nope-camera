import SwiftUI

/// How a manual readout fits its value into its tile (docs/design/release-1.1.md, section 25.2):
/// the text keeps ``preferredInset`` (8 points) from each side of the tile and never less than
/// ``minimumInset`` (4 points), and a value that does not fit is handled in this order:
///
/// 1. ``Form/full``: the mode letter over the whole value, such as "ISO 800";
/// 2. ``Form/scaled``: the same, scaled down to ``minimumScale`` (85%) at most (chosen only where
///    it fits at ``scaledWidthFactor``, so it is never cut);
/// 3. ``Form/unitBesideMode``: the unit word moves up beside the mode letter ("M ISO" over
///    "12,096"), so the number is whole. Focus, whose word is too long for that line, shows its number
///    alone ("M" over "82"); its dial and VoiceOver keep the word. Only ISO and focus have this form.
///
/// A value is never cut or rounded, and a number is never abbreviated. The layout measures the forms it is given and
/// draws only the one it picks; the readout's VoiceOver label and value are the same in every
/// form, because the readout is one accessibility element (`ControlReadout`).
///
/// **Measured with the widest value** (docs/design/release-1.1-final.md, section 2A). Beside the
/// value in use, a readout gives the layout the forms of its control's widest value
/// (``SlotValue/widestText(for:in:)``), marked ``ReadoutFormRole/widestFull`` and
/// ``ReadoutFormRole/widestUnitBesideMode``, which are measured and never drawn. The layout's
/// sizes and the form it picks come from the wider of the two, so they don't change while the
/// value changes, and a compact form, once reached, is kept for every value (decision 111): in
/// the scaled form every value is drawn at the widest value's scale.
///
/// **The mode line keeps its width.** The badge around "M" doesn't shrink with the text, so the
/// scaled form is never narrower than the mode letter with what stands beside it (the shutter's
/// angle in Video), marked ``ReadoutFormRole/modeLine``, as far as the tile has room.
///
/// The value in use is the subview marked ``ReadoutFormRole/full`` (the default), whose value
/// text scales down when offered less than its width (`minimumScaleFactor(minimumScale)`), and
/// optionally ``ReadoutFormRole/unitBesideMode``. Offered no width (0), the layout answers its
/// narrowest form with the smallest inset, which the readout measures and reports to the row
/// (``ReportsNarrowestWidth``) so that the row knows how far a readout can shrink
/// (`ReadoutRowLayout`).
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

        /// The unit word beside the mode letter, or no word for focus, over the number.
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

    /// The forms' ideal sizes, each the wider of the value in use and the widest value: the full
    /// form, then the unit-beside-mode form if there is one. These choose the size and the form.
    ///
    /// - Parameter subviews: The forms.
    private func ideals(_ subviews: Subviews) -> (full: CGSize, unitBesideMode: CGSize?) {
        let current = currentIdeals(subviews)
        let widestFull = ideal(of: .widestFull, in: subviews)
        let widestUnit = ideal(of: .widestUnitBesideMode, in: subviews)
        return Self.measures(current: current, widestFull: widestFull, widestUnitBesideMode: widestUnit)
    }

    /// The ideal sizes of the value in use: its full form, then its unit-beside-mode form.
    ///
    /// - Parameter subviews: The forms.
    private func currentIdeals(_ subviews: Subviews) -> (full: CGSize, unitBesideMode: CGSize?) {
        (ideal(of: .full, in: subviews) ?? .zero, ideal(of: .unitBesideMode, in: subviews))
    }

    /// The ideal size of the form with a role, or `nil` when there is none.
    ///
    /// - Parameters:
    ///   - role: The form's role.
    ///   - subviews: The forms.
    private func ideal(of role: ReadoutFormRole, in subviews: Subviews) -> CGSize? {
        subviews.first { $0[ReadoutFormRole.self] == role }?.sizeThatFits(.unspecified)
    }

    /// The sizes that measure a readout: for each form, the wider of the value in use and the
    /// widest value, so that a value that is wider than the widest text by mistake is still drawn
    /// whole. A value without a unit form keeps none, whatever the widest value has.
    ///
    /// - Parameters:
    ///   - current: The ideal sizes of the value in use.
    ///   - widestFull: The widest value's full form, or `nil` when no widest value is given.
    ///   - widestUnitBesideMode: The widest value's unit-beside-mode form, or `nil`.
    /// - Returns: The full form's size, and the unit-beside-mode form's, or `nil`.
    static func measures(
        current: (full: CGSize, unitBesideMode: CGSize?), widestFull: CGSize?, widestUnitBesideMode: CGSize?
    ) -> (full: CGSize, unitBesideMode: CGSize?) {
        func wider(_ first: CGSize, _ second: CGSize?) -> CGSize {
            CGSize(width: max(first.width, second?.width ?? 0), height: max(first.height, second?.height ?? 0))
        }
        let full = wider(current.full, widestFull)
        let unit = current.unitBesideMode.map { wider($0, widestUnitBesideMode) }
        return (full, unit)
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
        let current = currentIdeals(subviews)
        let form = Self.form(fullWidth: full.width, unitBesideModeWidth: unit?.width, tileWidth: bounds.width)
        let room = bounds.width - 2 * Self.minimumInset
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let scaled = CGSize(
            width: Self.scaledWidth(
                currentWidth: current.full.width, measuredWidth: full.width, room: room,
                modeLineWidth: ideal(of: .modeLine, in: subviews)?.width ?? 0),
            height: current.full.height)
        for subview in subviews {
            let size: CGSize? =
                switch (form, subview[ReadoutFormRole.self]) {
                case (.full, .full): current.full
                case (.scaled, .full): scaled
                // A value in use without a unit form, beside a widest value with one: scaled.
                case (.unitBesideMode, .full) where current.unitBesideMode == nil: scaled
                case (.unitBesideMode, .unitBesideMode): current.unitBesideMode
                default: nil
                }
            subview.place(at: center, anchor: .center, proposal: ProposedViewSize(size ?? .zero))
        }
    }
}

/// What a form of a readout's value is, for ``ReadoutValueLayout``.
enum ReadoutFormRole: LayoutValueKey, Equatable {
    /// The value in use, the mode letter over the whole value.
    case full

    /// The value in use, its unit word beside the mode letter.
    case unitBesideMode

    /// The mode letter of the value in use with what stands beside it: measured, never drawn.
    case modeLine

    /// The widest value's full form: measured, never drawn.
    case widestFull

    /// The widest value's unit-beside-mode form: measured, never drawn.
    case widestUnitBesideMode

    /// A subview without a role is the full form of the value in use.
    static let defaultValue = ReadoutFormRole.full
}

/// A readout's text: the whole value and, for a value whose unit can move up beside the mode
/// letter or be left out, its unit and number.
struct ReadoutText {
    /// The whole value, such as "ISO 12,800" or "1/16000".
    let value: String

    /// The unit word and the number ("ISO" and "12,800"), without a word for one that the narrowest
    /// form leaves out (a focus position's "Far"), or `nil`.
    let unitAndNumber: (unit: String?, number: String)?

    /// What stands beside the mode letter, the shutter's angle in Video ("360°"), or `nil`.
    let besideMode: String?

    /// Creates the text.
    ///
    /// - Parameters:
    ///   - value: The whole value.
    ///   - unitAndNumber: The unit word and the number, or `nil` for a value without a unit word.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    init(value: String, unitAndNumber: (unit: String?, number: String)? = nil, besideMode: String? = nil) {
        self.value = value
        self.unitAndNumber = unitAndNumber
        self.besideMode = besideMode
    }
}

/// A readout's value in its tile: the mode letter over the value, in the form
/// ``ReadoutValueLayout`` picks for the tile's width. Digits are monospaced, so values with as
/// many digits are as wide ("1/111" and "1/888"; design 2A).
struct ReadoutValue: View {
    /// Whether the control is set manually.
    let isManual: Bool

    /// The whole value, such as "ISO 400" or "1/60".
    let value: String

    /// The unit word and the number, for a value whose unit can move up beside the mode letter
    /// ("ISO" and "12,096"), or that the narrowest form shows alone (no unit and "82"), or `nil`.
    let unitAndNumber: (unit: String?, number: String)?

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
    ///   - unitAndNumber: The unit word and the number, or `nil` for a value without a unit word.
    ///   - widest: The widest text the readout can show, or `nil`.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    init(
        isManual: Bool, isHeld: Bool = false, value: String, unitAndNumber: (unit: String?, number: String)? = nil,
        widest: ReadoutText? = nil, besideMode: String? = nil
    ) {
        self.isManual = isManual
        self.isHeld = isHeld
        self.value = value
        self.unitAndNumber = unitAndNumber
        self.widest = widest
        self.besideMode = besideMode
    }

    /// The same value without the form that leaves its word out, to measure how narrow the tile can be
    /// with the word (``ReadoutWidthWithWord``); `nil` for a value whose every form shows it all.
    var keepingWord: ReadoutValue? {
        guard let unitAndNumber, unitAndNumber.unit == nil else { return nil }
        return ReadoutValue(
            isManual: isManual, isHeld: isHeld, value: value,
            widest: widest.map { ReadoutText(value: $0.value, besideMode: $0.besideMode) }, besideMode: besideMode)
    }

    /// The forms, of which the layout draws one.
    var body: some View {
        ReadoutValueLayout {
            fullForm(value, besideMode: besideMode, isManual: isManual, isHeld: isHeld)
            if let unitAndNumber {
                unitForm(unitAndNumber, isManual: isManual, isHeld: isHeld)
                    .layoutValue(key: ReadoutFormRole.self, value: .unitBesideMode)
            }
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
                if let widestUnit = widest.unitAndNumber {
                    unitForm(widestUnit, isManual: true)
                        .layoutValue(key: ReadoutFormRole.self, value: .widestUnitBesideMode)
                        .accessibilityHidden(true)
                }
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

    /// The unit-beside-mode form of a value: the letter and the unit word, if it has one, over the
    /// number.
    ///
    /// - Parameters:
    ///   - unitAndNumber: The unit word and the number.
    ///   - isManual: Whether the letter is "M".
    ///   - isHeld: Whether the letter is "H". Defaults to `false`.
    private func unitForm(
        _ unitAndNumber: (unit: String?, number: String), isManual: Bool, isHeld: Bool = false
    ) -> some View {
        form {
            HStack(spacing: NopeSpace.xxs) {
                ReadoutModeLetter(isManual: isManual, isHeld: isHeld)
                if let unit = unitAndNumber.unit {
                    Text(verbatim: unit)
                        .font(NopeFont.readoutMode)
                }
            }
            Text(verbatim: unitAndNumber.number)
                .font(NopeFont.readoutValue)
                .lineLimit(1)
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

/// The narrowest width a readout's tile can take with its word, for a value whose narrowest form
/// leaves the word out (``ReadoutValue/keepingWord``). The row tries it before
/// ``ReadoutNarrowestWidth``, so the word goes only where the row is too narrow for it.
enum ReadoutWidthWithWord: LayoutValueKey {
    /// No such width: the readout's every form shows its whole value.
    static let defaultValue: CGFloat = 0
}

/// Measures a readout's value at its narrowest, in hidden copies behind the readout, and sets
/// ``ReadoutNarrowestWidth`` and ``ReadoutWidthWithWord`` on the readout.
struct ReportsNarrowestWidth: ViewModifier {
    /// The readout's value, as the readout draws it.
    let value: ReadoutValue

    /// The narrowest width measured, in points; 0 before the first measurement.
    @State private var narrowest: CGFloat = 0

    /// The narrowest width measured with the word, in points; 0 without such a form.
    @State private var withWord: CGFloat = 0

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
            .background {
                if let keepingWord = value.keepingWord {
                    NarrowestWidthProbe { keepingWord }
                        .hidden()
                        .accessibilityHidden(true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { withWord = $0 }
                }
            }
            .layoutValue(key: ReadoutNarrowestWidth.self, value: narrowest)
            .layoutValue(key: ReadoutWidthWithWord.self, value: withWord)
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
