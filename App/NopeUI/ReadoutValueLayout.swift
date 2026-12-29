import SwiftUI

/// How a manual readout fits its value into its tile (docs/design/release-1.1.md, section 25.2):
/// the text keeps ``preferredInset`` (8 points) from each side of the tile and never less than
/// ``minimumInset`` (4 points), and a value that does not fit is handled in this order:
///
/// 1. ``Form/full``: the mode letter over the whole value, such as "Far 82";
/// 2. ``Form/scaled``: the same, scaled down to ``minimumScale`` (85%) at most (chosen only where
///    it fits at ``scaledWidthFactor``, so it is never cut);
/// 3. ``Form/numberAlone``: focus leaves its word out and shows its number alone ("M" over "82"); its
///    dial and VoiceOver keep the word. Only focus has this form.
///
/// No readout names its control: each is the mode letter over the value, ISO as the others (the
/// maintainer's decision of 2026-12-29). VoiceOver and Voice Control keep every control's name.
///
/// A value is never cut or rounded, and a number is never abbreviated. The layout measures the forms it is given and
/// draws only the one it picks; the readout's VoiceOver label and value are the same in every
/// form, because the readout is one accessibility element (`ControlReadout`).
///
/// **Measured with the widest value** (docs/design/release-1.1-final.md, section 2A). Beside the
/// value in use, a readout gives the layout the forms of its control's widest value
/// (``SlotValue/widestText(for:in:)``), marked ``ReadoutFormRole/widestFull`` and
/// ``ReadoutFormRole/widestNumberAlone``, which are measured and never drawn. The layout's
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
/// optionally ``ReadoutFormRole/numberAlone``. Offered no width (0), the layout answers its
/// narrowest form with the smallest inset, which the readout measures and reports to the row
/// (``ReportsNarrowestWidth``) so that the row knows how far a readout can shrink
/// (`ReadoutRowLayout`).
struct ReadoutValueLayout: Layout {
    /// 8 points: the inset the design gives the text from each side of its tile
    /// (`NopeSpace.xs`).
    static let preferredInset = NopeSpace.xs

    /// 4 points: the smallest inset of the text from a side of its tile (`NopeSpace.xxs`).
    static let minimumInset = NopeSpace.xxs

    /// 85%: the most a value is scaled down before focus leaves its word out (design, 25.2). The value's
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

        /// The mode letter over the number, without its word.
        case numberAlone
    }

    /// The form for a tile's width: the first of the design's order that fits with at least
    /// ``minimumInset`` on each side.
    ///
    /// - Parameters:
    ///   - fullWidth: The width of the full form at its size, in points.
    ///   - numberAloneWidth: The width of the number-alone form, in points, or `nil` for a value
    ///     without a word.
    ///   - tileWidth: The tile's width, in points.
    /// - Returns: The form to draw. A value without a word that is too wide even scaled is
    ///   still scaled: the readout row never offers a tile narrower than ``minimumWidth(fullWidth:numberAloneWidth:)``.
    static func form(fullWidth: CGFloat, numberAloneWidth: CGFloat?, tileWidth: CGFloat) -> Form {
        let room = tileWidth - 2 * minimumInset
        if fullWidth <= room { return .full }
        if fullWidth * scaledWidthFactor <= room { return .scaled }
        guard let numberAloneWidth, numberAloneWidth <= room else { return .scaled }
        return .numberAlone
    }

    /// The tile width the design asks for: the full form with ``preferredInset`` on each side.
    ///
    /// - Parameter fullWidth: The width of the full form, in points.
    /// - Returns: The width, in points.
    static func idealWidth(fullWidth: CGFloat) -> CGFloat {
        fullWidth + 2 * preferredInset
    }

    /// The narrowest tile that still draws a form whole: the narrower of the scaled and the
    /// number-alone form, with ``minimumInset`` on each side.
    ///
    /// - Parameters:
    ///   - fullWidth: The width of the full form, in points.
    ///   - numberAloneWidth: The width of the number-alone form, in points, or `nil`.
    /// - Returns: The width, in points.
    static func minimumWidth(fullWidth: CGFloat, numberAloneWidth: CGFloat?) -> CGFloat {
        let scaled = fullWidth * scaledWidthFactor
        return min(scaled, numberAloneWidth ?? scaled) + 2 * minimumInset
    }

    /// Creates the layout. It holds no state.
    init() {}

    /// The forms' ideal sizes, each the wider of the value in use and the widest value: the full
    /// form, then the number-alone form if there is one. These choose the size and the form.
    ///
    /// - Parameter subviews: The forms.
    private func ideals(_ subviews: Subviews) -> (full: CGSize, numberAlone: CGSize?) {
        let current = currentIdeals(subviews)
        let widestFull = ideal(of: .widestFull, in: subviews)
        let widestNumber = ideal(of: .widestNumberAlone, in: subviews)
        return Self.measures(current: current, widestFull: widestFull, widestNumberAlone: widestNumber)
    }

    /// The ideal sizes of the value in use: its full form, then its number-alone form.
    ///
    /// - Parameter subviews: The forms.
    private func currentIdeals(_ subviews: Subviews) -> (full: CGSize, numberAlone: CGSize?) {
        (ideal(of: .full, in: subviews) ?? .zero, ideal(of: .numberAlone, in: subviews))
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
    /// whole. A value without a number-alone form keeps none, whatever the widest value has.
    ///
    /// - Parameters:
    ///   - current: The ideal sizes of the value in use.
    ///   - widestFull: The widest value's full form, or `nil` when no widest value is given.
    ///   - widestNumberAlone: The widest value's number-alone form, or `nil`.
    /// - Returns: The full form's size, and the number-alone form's, or `nil`.
    static func measures(
        current: (full: CGSize, numberAlone: CGSize?), widestFull: CGSize?, widestNumberAlone: CGSize?
    ) -> (full: CGSize, numberAlone: CGSize?) {
        func wider(_ first: CGSize, _ second: CGSize?) -> CGSize {
            CGSize(width: max(first.width, second?.width ?? 0), height: max(first.height, second?.height ?? 0))
        }
        let full = wider(current.full, widestFull)
        let number = current.numberAlone.map { wider($0, widestNumberAlone) }
        return (full, number)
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
        let (full, number) = ideals(subviews)
        let height = max(full.height, number?.height ?? 0)
        guard let width = proposal.width, width.isFinite else {
            return CGSize(width: Self.idealWidth(fullWidth: full.width), height: height)
        }
        return CGSize(width: max(width, Self.minimumWidth(fullWidth: full.width, numberAloneWidth: number?.width)), height: height)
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
        let (full, number) = ideals(subviews)
        let current = currentIdeals(subviews)
        let form = Self.form(fullWidth: full.width, numberAloneWidth: number?.width, tileWidth: bounds.width)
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
                // A value in use without a number-alone form, beside a widest value with one: scaled.
                case (.numberAlone, .full) where current.numberAlone == nil: scaled
                case (.numberAlone, .numberAlone): current.numberAlone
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

    /// The value in use, its number without its word.
    case numberAlone

    /// The mode letter of the value in use with what stands beside it: measured, never drawn.
    case modeLine

    /// The widest value's full form: measured, never drawn.
    case widestFull

    /// The widest value's number-alone form: measured, never drawn.
    case widestNumberAlone

    /// A subview without a role is the full form of the value in use.
    static let defaultValue = ReadoutFormRole.full
}

/// A readout's text: the whole value and, for a value whose word can be left out, its number.
struct ReadoutText {
    /// The whole value, such as "12,800" or "Far 82".
    let value: String

    /// The number that the narrowest form shows alone ("82" of a focus position's "Far 82"), or `nil`.
    let number: String?

    /// What stands beside the mode letter, the shutter's angle in Video ("360°"), or `nil`.
    let besideMode: String?

    /// Creates the text.
    ///
    /// - Parameters:
    ///   - value: The whole value.
    ///   - number: The number that can stand alone, or `nil` for a value without a word.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    init(value: String, number: String? = nil, besideMode: String? = nil) {
        self.value = value
        self.number = number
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

    /// The number that the narrowest form shows alone ("82" of "Far 82"), or `nil`.
    let number: String?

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
    ///   - number: The number that can stand alone, or `nil` for a value without a word.
    ///   - widest: The widest text the readout can show, or `nil`.
    ///   - besideMode: What stands beside the mode letter, or `nil`.
    init(
        isManual: Bool, isHeld: Bool = false, value: String, number: String? = nil,
        widest: ReadoutText? = nil, besideMode: String? = nil
    ) {
        self.isManual = isManual
        self.isHeld = isHeld
        self.value = value
        self.number = number
        self.widest = widest
        self.besideMode = besideMode
    }

    /// The same value without the form that leaves its word out, to measure how narrow the tile can be
    /// with the word (``ReadoutWidthWithWord``); `nil` for a value whose every form shows it all.
    var keepingWord: ReadoutValue? {
        guard number != nil else { return nil }
        return ReadoutValue(
            isManual: isManual, isHeld: isHeld, value: value,
            widest: widest.map { ReadoutText(value: $0.value, besideMode: $0.besideMode) }, besideMode: besideMode)
    }

    /// The forms, of which the layout draws one.
    var body: some View {
        ReadoutValueLayout {
            fullForm(value, besideMode: besideMode, isManual: isManual, isHeld: isHeld)
            if let number {
                numberForm(number, isManual: isManual, isHeld: isHeld)
                    .layoutValue(key: ReadoutFormRole.self, value: .numberAlone)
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
                if let widestNumber = widest.number {
                    numberForm(widestNumber, isManual: true)
                        .layoutValue(key: ReadoutFormRole.self, value: .widestNumberAlone)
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

    /// The number-alone form of a value: the letter over the number.
    ///
    /// - Parameters:
    ///   - number: The number.
    ///   - isManual: Whether the letter is "M".
    ///   - isHeld: Whether the letter is "H". Defaults to `false`.
    private func numberForm(_ number: String, isManual: Bool, isHeld: Bool = false) -> some View {
        form {
            ReadoutModeLetter(isManual: isManual, isHeld: isHeld)
            Text(verbatim: number)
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
