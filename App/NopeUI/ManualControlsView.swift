import NopeCore
import SwiftUI

/// The manual controls' readout row on the picture's lower edge, shown only while manual
/// controls are on (docs/design/BUILD-SPEC.md, 3.4): six readouts in a fixed order
/// (`ManualControl`), each with A or M over the value in use, then the Manual Tools button
/// (``ManualToolsButton``; docs/design/release-1.1-final.md, sections 2B and 16).
///
/// Each readout is as wide as its control's widest value (``SlotValue/widestText(for:in:)``;
/// design 2A), so the row holds still while values change: in changing light with every control
/// on A, when a control moves between A and manual, and when the lens changes.
///
/// Pressing a readout opens its dial (``ControlDial``) above the row and fills the readout white;
/// pressing it again closes the dial. A control the lens can't set stays in its place. The camera
/// hides the row while a series runs, and at accessibility text sizes ``ManualControlsList``
/// replaces it. Every value and rule comes from `ManualControlsModel`.
///
/// VoiceOver reads the row as the container "Manual Controls"; each readout is adjustable
/// (docs/design/ACCESSIBILITY.md, row 8).
struct ManualReadoutRow: View {
    /// The camera model.
    let model: CameraModel

    /// The control whose dial is open, or `nil`.
    @Binding var openControl: ManualControl?

    /// Whether Manual Tools is shown; the camera screen presents it.
    @Binding var showsManualTools: Bool

    /// Creates the readout row.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - openControl: The control whose dial is open.
    ///   - showsManualTools: Whether Manual Tools is shown.
    init(model: CameraModel, openControl: Binding<ManualControl?>, showsManualTools: Binding<Bool>) {
        self.model = model
        _openControl = openControl
        _showsManualTools = showsManualTools
    }

    /// The row, or two rows when even the readouts' compact forms don't fit side by side (narrow
    /// screens, larger text). Values never break inside a number.
    ///
    /// With the shutter or ISO set by hand, the meter scale shows under the readouts
    /// (``MeterScale``; release-1.1.md, 36.2).
    var body: some View {
        VStack(spacing: NopeSpace.xxs) {
            ReadoutRowLayout(spacing: NopeSpace.xxs) {
                readouts(ManualControl.allCases)
                ManualToolsButton(openControl: $openControl, showsManualTools: $showsManualTools)
            }
            if model.manual.showsMeterScale, let reading = model.manual.reading {
                MeterScale(offset: reading.exposureOffset)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Manual Controls", bundle: .module, comment: "Switch that shows manual exposure controls on the camera screen."))
    }

    /// The readouts of some controls.
    ///
    /// - Parameter controls: The controls, in order.
    private func readouts(_ controls: [ManualControl]) -> some View {
        ForEach(controls, id: \.self) { control in
            ControlReadout(model: model, control: control, isOpen: openControl == control) {
                openControl = openControl == control ? nil : control
            }
        }
    }
}

/// The readout row's arrangement: the readouts side by side, then the Manual Tools button at
/// ``NopeSize/minTarget``, filling the width offered.
///
/// Every size it reads is a readout's size with its control's widest value
/// (``SlotValue/widestText(for:in:)``), not with the value in use: ``ReadoutValueLayout`` answers
/// the widest value's ideal and narrowest widths, and ``ReportsNarrowestWidth`` reports the
/// widest value's narrowest form. So the arrangement is chosen once for the row's width and text
/// size and is kept for every value (docs/design/release-1.1-final.md, section 2A; decision 111),
/// and the widths are worked out again only when the width, the text size or the device's lenses
/// change.
///
/// The readouts share the width equally; a readout whose widest value needs more than its share
/// (its ideal width plus ``NopeSpace/xxs``) gets what it needs and the others share the rest
/// equally, as the design's flexible row does (docs/design/screens/drive-astro). A readout's
/// ideal width keeps its widest value 8 points from the tile's sides; where the row has less
/// room, the readouts give up first that inset, gradually and together at equal widths (down to
/// 4 points), then take their compact forms, the value scaled to 85% or its unit moved up, and last
/// focus shows its number without its word (``ReadoutValueLayout``; docs/design/release-1.1.md, 25.2). Only when even the narrowest forms
/// don't fit together do the readouts take two rows of four equal cells: the first four
/// readouts, then the rest and the Manual Tools button.
///
/// It is a layout rather than `ViewThatFits` over an `HStack` and a `Grid`, so the readouts get
/// exactly equal widths whenever they fit, the button keeps its own width, and one row is chosen
/// whenever the values fit (docs/design/screens/camera-manual, a 402-point iPhone).
struct ReadoutRowLayout: Layout {
    /// The space between views, in points.
    let spacing: CGFloat

    /// How many cells each of the two rows has.
    static let cellsPerRow = 4

    /// Creates the layout.
    ///
    /// - Parameter spacing: The space between views, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// How the views are arranged at one width.
    struct Arrangement: Equatable {
        /// Whether everything is in one row.
        let isOneRow: Bool
        /// The width of a readout, in points: the equal share of the readouts that need no more
        /// than it, or the width of every cell in two rows.
        let cellWidth: CGFloat
        /// Each readout's width in one row, in points, in order; empty in two rows.
        let cellWidths: [CGFloat]
        /// The height of a row, in points.
        let rowHeight: CGFloat
        /// The whole size.
        let size: CGSize

        /// Creates an arrangement.
        ///
        /// - Parameters:
        ///   - isOneRow: Whether everything is in one row.
        ///   - cellWidth: The width of a readout, in points.
        ///   - cellWidths: Each readout's width in one row, in points; empty in two rows.
        ///   - rowHeight: The height of a row, in points.
        ///   - size: The whole size, in points.
        init(isOneRow: Bool, cellWidth: CGFloat, cellWidths: [CGFloat] = [], rowHeight: CGFloat, size: CGSize) {
            self.isOneRow = isOneRow
            self.cellWidth = cellWidth
            self.cellWidths = cellWidths
            self.rowHeight = rowHeight
            self.size = size
        }
    }

    /// The arrangement for some ideal sizes in a width.
    ///
    /// One row is tried with each readout's ideal width first (its value with 8 points on each
    /// side, docs/design/release-1.1.md, 25.2); then, if `minimums` are given, with every value
    /// whole at the largest common inset from 8 down to 4 points that equal shares hold (or at 4,
    /// the longest value growing past its share); then with each readout's narrowest form that keeps its
    /// word, if `withWords` are given; then with each readout's narrowest form (the value scaled to
    /// 85%, its unit moved up, or focus's number alone, at 4 points: ``ReadoutValueLayout``). Only when
    /// none of these fit do the readouts take two rows.
    ///
    /// - Parameters:
    ///   - ideals: The views' ideal sizes; the last is the Manual Tools button.
    ///   - minimums: The readouts' narrowest sizes, in the same order (the button's is not used), or
    ///     `nil` to try the ideal widths only.
    ///   - withWords: The readouts' narrowest sizes with their words (``ReadoutWidthWithWord``), in the
    ///     same order, or `nil` where no form leaves a word out.
    ///   - width: The width offered, or `nil` for the ideal width.
    ///   - spacing: The space between views, in points.
    static func arrangement(ideals: [CGSize], minimums: [CGSize]? = nil, withWords: [CGSize]? = nil, width: CGFloat?, spacing: CGFloat) -> Arrangement {
        let readoutCount = max(ideals.count - 1, 0)
        let needs = ideals.dropLast().map { $0.width + NopeSpace.xxs }
        let widest = needs.max() ?? NopeSpace.xxs
        let rowHeight = ideals.map(\.height).max() ?? 0
        let fixedWidth = NopeSize.minTarget + spacing * CGFloat(readoutCount)
        let oneRowWidth = widest * CGFloat(readoutCount) + fixedWidth
        let available = width.flatMap { $0.isFinite ? $0 : nil } ?? oneRowWidth
        let total = available - fixedWidth
        for tier in tiers(needs: needs, ideals: ideals, minimums: minimums, withWords: withWords, total: total) where tier.reduce(0, +) <= total {
            let (share, widths) = sharedWidths(needs: tier, total: total)
            return Arrangement(
                isOneRow: true, cellWidth: share, cellWidths: widths, rowHeight: rowHeight,
                size: CGSize(width: available, height: rowHeight))
        }
        let narrowest = minimums.map { Array($0.prefix(readoutCount)).map(\.width).max() ?? 0 } ?? widest
        let columns = CGFloat(cellsPerRow)
        let cell = max((available - spacing * (columns - 1)) / columns, narrowest)
        let totalWidth = cell * columns + spacing * (columns - 1)
        return Arrangement(
            isOneRow: false, cellWidth: cell, rowHeight: rowHeight,
            size: CGSize(width: totalWidth, height: rowHeight * 2 + spacing))
    }

    /// The readouts' needs to try for one row, roomiest first: the ideal widths with a margin;
    /// then, with `minimums`, every value whole in equal shares at the largest common inset from 8
    /// down to 4 points that an equal share holds (the insets give way gradually and the widths
    /// stay equal: design 25.2, BUILD-SPEC.md 3.4), or, where no equal share holds a value at 4
    /// points, every value whole at 4 points, the longest growing past the share as the flexible
    /// row allows; then, with `withWords`, each readout's narrowest form that keeps its word; then each
    /// readout's narrowest form.
    ///
    /// - Parameters:
    ///   - needs: The ideal widths with their margin, in points.
    ///   - ideals: The views' ideal sizes, with ``ReadoutValueLayout/preferredInset`` on each side;
    ///     the last is the Manual Tools button.
    ///   - minimums: The readouts' narrowest sizes, or `nil`.
    ///   - withWords: The readouts' narrowest sizes with their words, or `nil`.
    ///   - total: The width the readouts share, in points.
    /// - Returns: The needs of each try.
    static func tiers(
        needs: [CGFloat], ideals: [CGSize], minimums: [CGSize]?, withWords: [CGSize]? = nil, total: CGFloat
    ) -> [[CGFloat]] {
        guard let minimums, minimums.count >= needs.count else { return [needs] }
        let narrowest = needs.indices.map { minimums[$0].width }
        let whole = { (inset: CGFloat) in wholeValues(ideals: ideals, narrowest: narrowest, inset: inset) }
        let share = total / CGFloat(max(needs.count, 1))
        let words = withWords.map { sizes in [zip(sizes, narrowest).map { max($0.width, $1) }] } ?? []
        return [needs, whole(largestInset(share: share, needs: whole))] + words + [narrowest]
    }

    /// Each readout's width with its value whole and `inset` points on each side, and at least its
    /// narrowest width.
    ///
    /// - Parameters:
    ///   - ideals: The views' ideal sizes, with ``ReadoutValueLayout/preferredInset`` on each side.
    ///   - narrowest: The readouts' narrowest widths, in points.
    ///   - inset: The inset, in points, from 4 to 8.
    static func wholeValues(ideals: [CGSize], narrowest: [CGFloat], inset: CGFloat) -> [CGFloat] {
        let given = 2 * (ReadoutValueLayout.preferredInset - inset)
        return narrowest.indices.map { max(ideals[$0].width - given, narrowest[$0]) }
    }

    /// The largest inset from ``ReadoutValueLayout/preferredInset`` down to
    /// ``ReadoutValueLayout/minimumInset`` at which every need fits `share`, to a hundredth of a
    /// point; the smallest inset when none does.
    ///
    /// - Parameters:
    ///   - share: An equal share of the row, in points.
    ///   - needs: The readouts' needs at an inset.
    static func largestInset(share: CGFloat, needs: (CGFloat) -> [CGFloat]) -> CGFloat {
        func fits(_ inset: CGFloat) -> Bool { (needs(inset).max() ?? 0) <= share }
        var low = ReadoutValueLayout.minimumInset, high = ReadoutValueLayout.preferredInset
        if fits(high) { return high }
        guard fits(low) else { return low }
        // The needs grow with the inset, so the largest that fits is found by halving.
        while high - low > 0.01 {
            let middle = (low + high) / 2
            if fits(middle) { low = middle } else { high = middle }
        }
        return low
    }

    /// The readouts' widths in one row: an equal share of the total, except that a readout that
    /// needs more than the share gets what it needs and the others share the rest, repeated
    /// until every readout has at least what it needs.
    ///
    /// - Parameters:
    ///   - needs: Each readout's ideal width plus ``NopeSpace/xxs``, in points; their sum is at
    ///     most `total`.
    ///   - total: The width the readouts share, in points.
    /// - Returns: The share of the readouts that need no more than it, and every readout's width.
    static func sharedWidths(needs: [CGFloat], total: CGFloat) -> (share: CGFloat, widths: [CGFloat]) {
        var fixed = Set<Int>()
        var share = total / CGFloat(max(needs.count, 1))
        while true {
            let grown = needs.indices.filter { !fixed.contains($0) && needs[$0] > share }
            guard !grown.isEmpty else { break }
            fixed.formUnion(grown)
            let left = needs.count - fixed.count
            guard left > 0 else { break }
            share = (total - fixed.map { needs[$0] }.reduce(0, +)) / CGFloat(left)
        }
        let widths = needs.indices.map { fixed.contains($0) ? needs[$0] : share }
        return (share, widths)
    }

    /// The row's size for the width offered.
    ///
    /// - Parameters:
    ///   - proposal: The offered size.
    ///   - subviews: The readouts, then the Manual Tools button.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let ideals = subviews.map { $0.sizeThatFits(.unspecified) }
        return Self.arrangement(
            ideals: ideals, minimums: Self.minimums(subviews), withWords: Self.minimumsWithWords(subviews), width: proposal.width, spacing: spacing).size
    }

    /// The views' narrowest sizes: the narrowest width a readout reports
    /// (``ReadoutNarrowestWidth``, its narrowest form, ``ReadoutValueLayout``) and at least what it
    /// answers when offered no width (``NopeSize/minTarget``).
    ///
    /// - Parameter subviews: The readouts, then the Manual Tools button.
    static func minimums(_ subviews: Subviews) -> [CGSize] {
        subviews.map { subview in
            let offeredNone = subview.sizeThatFits(ProposedViewSize(width: 0, height: nil))
            return CGSize(width: max(subview[ReadoutNarrowestWidth.self], offeredNone.width), height: offeredNone.height)
        }
    }

    /// The views' narrowest sizes with their words (``ReadoutWidthWithWord``), 0 wide for a readout
    /// whose narrowest form keeps it all: ``tiers(needs:ideals:minimums:withWords:total:)`` takes its
    /// narrowest width then.
    ///
    /// - Parameter subviews: The readouts, then the Manual Tools button.
    static func minimumsWithWords(_ subviews: Subviews) -> [CGSize] {
        subviews.map { CGSize(width: $0[ReadoutWidthWithWord.self], height: 0) }
    }

    /// Places the readouts and the Manual Tools button.
    ///
    /// - Parameters:
    ///   - bounds: The row's rectangle.
    ///   - proposal: The offered size.
    ///   - subviews: The readouts, then the Manual Tools button.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let ideals = subviews.map { $0.sizeThatFits(.unspecified) }
        let arrangement = Self.arrangement(
            ideals: ideals, minimums: Self.minimums(subviews), withWords: Self.minimumsWithWords(subviews), width: bounds.width, spacing: spacing)
        var oneRowX = bounds.minX
        for (index, subview) in subviews.enumerated() {
            let isButton = index == subviews.count - 1
            let column = arrangement.isOneRow ? index : index % Self.cellsPerRow
            let row = arrangement.isOneRow ? 0 : index / Self.cellsPerRow
            let width: CGFloat
            let x: CGFloat
            if arrangement.isOneRow {
                width = isButton ? NopeSize.minTarget : arrangement.cellWidths[index]
                x = oneRowX
                oneRowX += width + spacing
            } else {
                width = arrangement.cellWidth
                x = bounds.minX + CGFloat(column) * (arrangement.cellWidth + spacing)
            }
            let origin = CGPoint(x: x, y: bounds.minY + CGFloat(row) * (arrangement.rowHeight + spacing))
            subview.place(
                at: origin, anchor: .topLeading,
                proposal: ProposedViewSize(width: width, height: arrangement.rowHeight))
        }
    }
}

/// The last button of the readout row: opens Manual Tools in one tap (exposure mode, metering,
/// the Light Meter, the locks and the live aids; docs/design/release-1.1-final.md, sections 2B
/// and 16). It shows the sliders symbol, because it opens one thing and a menu's ellipsis would
/// promise more (decision 115). In the row it is a 44-point tile with the symbol only; in the
/// list of the largest text sizes (``CameraLayout/scrolling``) it is a full-width row with its
/// name.
///
/// Tests find it by its identifier, `manualRowManualTools`.
struct ManualToolsButton: View {
    /// The control whose dial is open, or `nil`; opening Manual Tools closes the dial.
    @Binding var openControl: ManualControl?

    /// Whether Manual Tools is shown.
    @Binding var showsManualTools: Bool

    /// Whether the button shows its name beside the symbol: the full-width row of the largest
    /// text sizes.
    let showsName: Bool

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - openControl: The control whose dial is open.
    ///   - showsManualTools: Whether Manual Tools is shown.
    ///   - showsName: Whether the name shows beside the symbol; `false` in the readout row.
    init(openControl: Binding<ManualControl?>, showsManualTools: Binding<Bool>, showsName: Bool = false) {
        _openControl = openControl
        _showsManualTools = showsManualTools
        self.showsName = showsName
    }

    /// The button.
    var body: some View {
        Button {
            openControl = nil
            showsManualTools = true
        } label: {
            if showsName {
                Label {
                    ManualToolsText.title
                } icon: {
                    symbol
                }
            } else {
                Label {
                    ManualToolsText.title
                } icon: {
                    symbol
                }
                .labelStyle(.iconOnly)
            }
        }
        .buttonStyle(NopeTileStyle(isOn: false, minHeight: NopeSize.readout, alignment: .center))
        .accessibilityHint(ManualToolsText.buttonHint)
        .accessibilityInputLabels(ManualToolsText.inputLabels)
        .accessibilityIdentifier("manualRowManualTools")
        .accessibilityShowsLargeContentViewer()
    }

    /// The sliders symbol, which the menu's item had in 1.0.
    private var symbol: some View {
        Image(systemName: "slider.horizontal.3")
            .font(NopeFont.tileValue)
    }
}

/// One readout of the manual controls row: A or M over the value in use, in a tile
/// (``NopeTileStyle``) that is filled white while its dial is open.
///
/// For VoiceOver it is one adjustable element: swipe up or down steps the value without opening
/// the dial, double-tap opens its dial, and actions switch it between Auto and Manual or set
/// every control to Auto, as Manual Tools' first button does (AGENTS.md, "Manual controls are
/// adjustable elements"; docs/design/release-1.1-final.md, section 2B).
///
/// The tile is measured with its control's widest value (``SlotValue/widestText(for:in:)``), so
/// its width doesn't follow the value in use (design 2A).
struct ControlReadout: View {
    /// The camera model.
    let model: CameraModel

    /// The control.
    let control: ManualControl

    /// Whether the control's dial is open.
    let isOpen: Bool

    /// Opens or closes the dial.
    let toggle: () -> Void

    /// Creates a readout.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - control: The control.
    ///   - isOpen: Whether its dial is open.
    ///   - toggle: Opens or closes the dial.
    init(model: CameraModel, control: ManualControl, isOpen: Bool, toggle: @escaping () -> Void) {
        self.model = model
        self.control = control
        self.isOpen = isOpen
        self.toggle = toggle
    }

    /// The manual controls model.
    private var manual: ManualControlsModel { model.manual }

    /// Whether the control is set manually.
    private var isManual: Bool { manual.settings.isManual(control) }

    /// Whether the camera holds a value left on automatic.
    private var isHeld: Bool { SlotValue.isHeld(control, in: model) }

    /// The button.
    var body: some View {
        Button(action: toggle) {
            ReadoutLabel(
                isManual: isManual, isHeld: isHeld, value: visibleValue, unitAndNumber: unitAndNumber, widest: widest,
                besideMode: shortAngle)
        }
        .buttonStyle(NopeTileStyle(isOn: isOpen, minHeight: NopeSize.readout, alignment: .center))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ControlText.name(control)))
        .accessibilityValue(Text(verbatim: SlotValue.spoken(for: control, in: manual, angle: SlotValue.spokenAngle(for: control, in: model), isHeld: isHeld)))
        .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAdjustableAction { direction in
            let steps = direction == .increment ? 1 : -1
            Task { await model.send(.manual(.step(control, by: steps))) }
        }
        .accessibilityAction(named: Text(verbatim: switchActionName)) {
            Task { await model.send(.manual(isManual ? .setAuto(control) : .step(control, by: 0))) }
        }
        .accessibilityActions {
            if !manual.settings.isAutomatic {
                Button {
                    Task { await model.send(.manual(.allAuto)) }
                } label: {
                    ManualToolsText.setAllAuto
                }
            }
        }
        .accessibilityInputLabels([Text(verbatim: ControlText.shortName(control)), Text(verbatim: ControlText.name(control))])
        // The readouts keep their size so six fit across the picture; the viewer shows them large.
        .accessibilityShowsLargeContentViewer {
            Text(verbatim: SlotValue.withAngle(visibleValue, angle: SlotValue.angle(for: control, in: model)))
        }
        // The row reads how narrow the tile can be with its widest value whole (ReadoutRowLayout).
        .modifier(
            ReportsNarrowestWidth(
                value: ReadoutValue(
                    isManual: isManual, isHeld: isHeld, value: visibleValue, unitAndNumber: unitAndNumber, widest: widest,
                    besideMode: shortAngle)))
    }

    /// The shutter's angle beside the mode letter in Video, such as "180°", or `nil`.
    private var shortAngle: String? {
        SlotValue.angle(for: control, in: model).map(ControlText.shortAngle)
    }

    /// The widest text this tile can show on this device, which sets its width (design 2A), with
    /// its unit and number for ISO and focus.
    private var widest: ReadoutText {
        let lenses = SlotValue.measuredLenses(selected: manual.lens, all: model.capabilities?.lenses ?? [])
        let text = SlotValue.widestText(for: control, in: lenses)
        return ReadoutText(
            value: text, unitAndNumber: SlotValue.widestUnitAndNumber(for: control, in: lenses),
            besideMode: shortAngle.map { _ in ControlText.shortAngle(SlotValue.widestAngle) })
    }

    /// The readout's text: the value, with "ISO" before an ISO value, which is a bare number.
    private var visibleValue: String {
        SlotValue.visible(SlotValue.text(for: control, in: manual), of: control)
    }

    /// The word and the number of ISO, so the word can move up beside the mode letter in a narrow tile,
    /// and the number of focus, which can stand alone there; `nil` for the other controls.
    private var unitAndNumber: (unit: String?, number: String)? {
        SlotValue.unitAndNumber(for: control, in: manual)
    }

    /// "Switch to Auto" or "Switch to Manual".
    private var switchActionName: String {
        isManual
            ? String(localized: "Switch to Auto", bundle: .module, comment: "VoiceOver action that hands a control back to the camera.")
            : String(localized: "Switch to Manual", bundle: .module, comment: "VoiceOver action that fixes a control at its current value.")
    }
}

/// A readout's content: the mode letter over the value. "M" is drawn in a filled badge and "A"
/// plain, so the mode never depends on color alone; the letters are the same in every language,
/// as on a camera's readout.
struct ReadoutLabel: View {
    /// Whether the control is set manually.
    let isManual: Bool

    /// Whether the camera holds a value left on automatic.
    let isHeld: Bool

    /// The value, such as "ISO 400" or "1/60".
    let value: String

    /// The word and the number of an ISO value ("ISO" and "12,096"), whose word can move up beside the
    /// mode letter, or the number of a focus position ("82"), which can stand alone, or `nil`.
    let unitAndNumber: (unit: String?, number: String)?

    /// The widest text the tile can show, which sets its width and form, or `nil` to measure the
    /// value itself.
    let widest: ReadoutText?

    /// What stands beside the mode letter, the shutter's angle in Video ("180°"), or `nil`.
    let besideMode: String?

    /// Creates the content.
    ///
    /// - Parameters:
    ///   - isManual: Whether the control is set manually.
    ///   - isHeld: Whether the camera holds a value left on automatic. Defaults to `false`.
    ///   - value: The value.
    ///   - unitAndNumber: The unit word and the number, or `nil` for a value without a unit word.
    ///   - widest: The widest text the tile can show, or `nil`.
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

    /// The letter over the value, in the form that fits the tile (``ReadoutValueLayout``): the
    /// text keeps 8 points from the tile's sides where the row has room and never less than 4,
    /// and is scaled to 85% at most or has its unit moved up rather than being cut.
    var body: some View {
        ReadoutValue(
            isManual: isManual, isHeld: isHeld, value: value, unitAndNumber: unitAndNumber, widest: widest, besideMode: besideMode)
            // The tile style pads its content by 8 points on each side; the layout keeps the
            // text's own inset from the tile's sides (8, and never less than 4) instead, so the
            // style's padding is taken back here.
            .padding(.horizontal, -NopeSpace.xs)
    }
}

/// "M" in a badge of the label's color, with the letter cut out of it, so the tile's own fill
/// shows through: white on a dark tile, dark on the open (white) tile, and black on red in night
/// mode.
struct ManualBadge: View {
    /// Creates the badge. It holds no state.
    init() {}

    /// The badge.
    var body: some View {
        Text(verbatim: "M")
            .font(NopeFont.readoutMode)
            .padding(.horizontal, NopeSpace.xxs)
            .hidden()
            .background(Capsule().fill(.foreground))
            .overlay {
                Text(verbatim: "M")
                    .font(NopeFont.readoutMode)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
    }
}

/// The text a readout shows for a control, from the model.
@MainActor
enum SlotValue {
    /// The visible value: the value in use, "Fixed" values, or "n/a".
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls model.
    static func text(for control: ManualControl, in manual: ManualControlsModel) -> String {
        switch manual.availability(of: control) {
        case .unavailable:
            return String(localized: "n/a", bundle: .module, comment: "Short for not available: this lens can't set this control. Shown in a small grid slot.")
        case .fixed(let value):
            return ControlText.value(value, of: control)
        case .adjustable, .blockedByManualExposure:
            return manual.value(of: control).map { ControlText.value($0, of: control) } ?? "–"
        }
    }

    /// The angle that sets the shutter readout's width in Video: a full turn, the widest that fits
    /// in one frame.
    static let widestAngle = 360.0

    /// The shutter's angle to show with a control's value: only for the shutter, in Video
    /// (`CameraModel.shutterAngle`), and only while the person's Show Shutter Angle is on
    /// (`VideoSettings.showsShutterAngle`).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - model: The camera model.
    /// - Returns: The angle in degrees, or `nil` for none.
    static func angle(for control: ManualControl, in model: CameraModel) -> Double? {
        control == .shutter && model.video.settings.showsShutterAngle ? model.shutterAngle : nil
    }

    /// The shutter's angle for VoiceOver to say with a control's value: the one shown
    /// (``angle(for:in:)``), and with Show Shutter Angle off, still 180° while the shutter set by hand
    /// is the video's 180° speed, so that the step can be found without seeing the 180° button filled.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - model: The camera model.
    /// - Returns: The angle in degrees, or `nil` for none.
    static func spokenAngle(for control: ManualControl, in model: CameraModel) -> Double? {
        if let angle = angle(for: control, in: model) { return angle }
        return control == .shutter && model.manual.isShutterMatched ? model.shutterAngle : nil
    }

    /// Whether the camera holds a control the person left on automatic: the white balance of ProRes
    /// RAW, measured once (`CameraModel.holdsAutomaticWhiteBalance`), the aperture while ISO and the
    /// shutter are both set, and what a recording locks (`ManualControlsModel.holdsAutomatic(_:)`).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - model: The camera model.
    static func isHeld(_ control: ManualControl, in model: CameraModel) -> Bool {
        switch control {
        case .whiteBalance: model.holdsAutomaticWhiteBalance
        case .exposureCompensation, .iso, .shutter, .aperture, .focus: model.manual.holdsAutomatic(control)
        }
    }

    /// A value with the shutter's angle after it, as a list in the person's language, such as
    /// "1/50, 172.8°".
    ///
    /// - Parameters:
    ///   - value: The value's text.
    ///   - angle: The angle in degrees, or `nil` for the value alone.
    static func withAngle(_ value: String, angle: Double?) -> String {
        guard let angle else { return value }
        return [value, ControlText.angle(angle)].formatted(.list(type: .and, width: .narrow))
    }

    /// The VoiceOver value: "Manual, 200", "Auto, 1/500", "Fixed, f/1.78" or "Not available"; in
    /// Video the shutter's angle follows, as in "Manual, 1/60, 180°". A white balance measured from
    /// a gray card says so: "Measured, 5,300 K" (issue #418).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls model.
    ///   - angle: The shutter's angle (``angle(for:in:)``), or `nil`.
    ///   - isHeld: Whether the camera holds a value left on automatic: "Held, 5,200 K". Defaults to
    ///     `false`.
    static func spoken(
        for control: ManualControl, in manual: ManualControlsModel, angle: Double? = nil, isHeld: Bool = false
    ) -> String {
        switch manual.availability(of: control) {
        case .unavailable:
            return String(localized: "Not available", bundle: .module, comment: "VoiceOver value of a control this lens can't set.")
        case .fixed(let value):
            let text = ControlText.value(value, of: control)
            return String(localized: "Fixed, \(text)", bundle: .module, comment: "VoiceOver value of a control the lens can't change, such as a fixed aperture. The value is for example f/1.78.")
        case .adjustable, .blockedByManualExposure:
            let isMeasured = control == .whiteBalance && manual.settings.whiteBalance?.isMeasured == true
            let mode =
                if isHeld { ControlText.held } else if isMeasured { ControlText.measured } else {
                    ControlText.mode(isManual: manual.settings.isManual(control))
                }
            let text = withAngle(text(for: control, in: manual), angle: angle)
            return String(
                localized: "Spoken control value", defaultValue: "\(mode), \(text)", bundle: .module,
                comment: "VoiceOver value of a manual control: Auto, Manual, Held or Measured, then the value, for example Manual, 200.")
        }
    }

    /// The word and the number of a value whose word moves up beside the mode letter in a narrow tile,
    /// "ISO" and "400", or the number alone for a focus position, "82": "Middle" beside the letter is
    /// wider than the whole value scaled down.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls model.
    /// - Returns: The word and the number, or `nil` for the other controls. A focus without a position
    ///   has its text (the dash, or "n/a"), so that the row is the same with and without one.
    static func unitAndNumber(for control: ManualControl, in manual: ManualControlsModel) -> (unit: String?, number: String)? {
        switch control {
        case .iso:
            return (ControlText.name(.iso), text(for: control, in: manual))
        case .focus:
            guard manual.availability(of: .focus) != .unavailable, let position = manual.value(of: .focus) else {
                return (nil, text(for: control, in: manual))
            }
            return (nil, ControlText.focusNumber(position).formatted())
        case .shutter, .aperture, .exposureCompensation, .whiteBalance:
            return nil
        }
    }

    // MARK: - The widest text (docs/design/release-1.1-final.md, section 2A)

    /// The focus position with the widest text: "Middle 50".
    static let widestFocus = 0.5

    /// ``unitAndNumber(for:in:)`` of the widest value (``widestValue(for:in:)``): "ISO" and
    /// "12,096", or the focus number with the most digits, "100".
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lenses: The lenses whose ranges count.
    /// - Returns: The word and the number, or `nil` for the other controls.
    static func widestUnitAndNumber(for control: ManualControl, in lenses: [Lens]) -> (unit: String?, number: String)? {
        switch control {
        case .iso:
            (ControlText.name(.iso), widestValue(for: control, in: lenses))
        case .focus:
            (nil, ControlText.focusNumber(1).formatted())
        case .shutter, .aperture, .exposureCompensation, .whiteBalance:
            nil
        }
    }

    /// A readout's visible text for a value text: "ISO" and a space before an ISO value, which
    /// is a bare number, and the value itself for every other control.
    ///
    /// - Parameters:
    ///   - value: The value's text, such as "400".
    ///   - control: The control.
    static func visible(_ value: String, of control: ManualControl) -> String {
        control == .iso ? "ISO " + value : value
    }

    /// The lenses whose ranges set the readouts' widths: every rear lens of the device, so that
    /// changing lens doesn't move the row (decision 112), or, while a front camera is in use, the
    /// front lenses offered as a choice (`Lens.frontChoices(in:)`), so that changing between
    /// them doesn't move it either, and the front camera alone where there is no choice.
    ///
    /// - Parameters:
    ///   - selected: The lens in use, or `nil` before the camera is ready.
    ///   - all: The device's lenses.
    /// - Returns: The lenses to measure; the lens in use alone when the device lists no rear
    ///   lens, and none when there is no lens at all.
    static func measuredLenses(selected: Lens?, all: [Lens]) -> [Lens] {
        if let selected, selected.kind == .front {
            let fronts = Lens.frontChoices(in: all)
            return fronts.isEmpty ? [selected] : fronts
        }
        let rear = LensPinch.rearLenses(all)
        if !rear.isEmpty { return rear }
        return selected.map { [$0] } ?? []
    }

    /// The widest text a readout can show on these lenses, as it is drawn: "ISO 12,800",
    /// "1/16000", "10,000 K", "−3.0", "f/1.78", "Middle 50", "n/a" or the dash.
    ///
    /// It is the widest of ``widthCandidates(for:in:)``, by ``estimatedWidth(_:)``. The readout
    /// row measures each tile with it rather than with the value in use, so no tile changes width
    /// when a value changes (design 2A).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lenses: The lenses whose ranges count (``measuredLenses(selected:all:)``).
    static func widestText(for control: ManualControl, in lenses: [Lens]) -> String {
        visible(widestValue(for: control, in: lenses), of: control)
    }

    /// The widest value text of a control on these lenses, without the "ISO" that
    /// ``widestText(for:in:)`` puts before an ISO value.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lenses: The lenses whose ranges count.
    static func widestValue(for control: ManualControl, in lenses: [Lens]) -> String {
        let candidates = widthCandidates(for: control, in: lenses)
        // The first of the widest, so the result doesn't depend on the order of equal widths
        // beyond the candidates' own order.
        var widest = candidates[0]
        for candidate in candidates.dropFirst() where estimatedWidth(candidate) > estimatedWidth(widest) {
            widest = candidate
        }
        return widest
    }

    /// The value texts that can be the widest a control shows on these lenses: "n/a", the dash
    /// shown before the first reading, and for each lens the formatted ends of the control's
    /// range, or its fixed value.
    ///
    /// The ends are enough because the readouts draw digits at one width (monospaced digits), so
    /// within a range the value with the most digits is an end: the highest ISO, the shortest
    /// shutter speed as a fraction ("1/16000"), the warmest white balance, the largest
    /// compensation. Two cases add a value that isn't an end: a long shutter speed in seconds with
    /// one decimal ("29.5 s" is wider than "30 s"), and every aperture stop and a position of each
    /// focus word, which are few and drawn in proportional letters.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lenses: The lenses whose ranges count.
    /// - Returns: The candidates, never empty.
    static func widthCandidates(for control: ManualControl, in lenses: [Lens]) -> [String] {
        let notAvailable = String(localized: "n/a", bundle: .module, comment: "Short for not available: this lens can't set this control. Shown in a small grid slot.")
        var candidates = [notAvailable, "–"]
        for lens in lenses {
            candidates += lensCandidates(for: control, on: lens).map { ControlText.value($0, of: control) }
        }
        if control == .focus {
            candidates += [0, widestFocus, 1].map { ControlText.value($0, of: .focus) }
        }
        return candidates
    }

    /// The shortest exposure ``ControlText/shutter(_:)`` writes in seconds rather than as a
    /// fraction: 0.3 s.
    static let shortestWholeSeconds = 0.3

    /// The values of one lens that can be a control's widest, in the control's unit.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lens: The lens.
    static func lensCandidates(for control: ManualControl, on lens: Lens) -> [Double] {
        switch control {
        case .iso:
            return lens.isoRange.map { [$0.lowerBound, $0.upperBound] } ?? []
        case .shutter:
            guard let range = lens.exposureDurationRange else { return [] }
            var values = [range.lowerBound, range.upperBound]
            // The longest whole seconds with a half: "29.5 s" for a 30-second range.
            let half = range.upperBound.rounded(.down) - 0.5
            if half >= shortestWholeSeconds, range.contains(half) { values.append(half) }
            return values
        case .exposureCompensation, .whiteBalance:
            return ControlScale.scale(for: control, on: lens).map { [$0.range.lowerBound, $0.range.upperBound] } ?? []
        case .aperture:
            guard let aperture = lens.aperture else { return [] }
            let ends = [aperture.minimumFNumber, aperture.maximumFNumber] + aperture.recommendedStops
            guard aperture.isVariable else { return ends }
            // A variable aperture's reading can fall between stops with two decimals ("f/2.83"),
            // wider than any stop of one decimal.
            return ends + [aperture.maximumFNumber.rounded(.down) + 0.88]
        case .focus:
            return []
        }
    }

    /// A readout text's width in units of one digit, for choosing the widest text without
    /// drawing it: digits, "+", "−" and most letters count one; the narrow punctuation and
    /// spaces of the values ("/", ",", ".", " ", the hyphen-minus "-") and the narrow letters "f",
    /// "i", "l", "t" and "r" count a half; wide letters ("M", "W") count one and a half.
    ///
    /// It is an estimate for comparing the candidates of one control, which share their shape;
    /// `ReadoutWidthTests` draws every candidate of several devices and checks that the one it
    /// picks is drawn at least as wide as every real value.
    ///
    /// - Parameter text: A value text.
    static func estimatedWidth(_ text: String) -> Double {
        text.reduce(0) { width, character in
            switch character {
            case "/", ",", ".", " ", "\u{202F}", "\u{00A0}", ":", "-", "f", "i", "l", "t", "r", "I", "j", "'":
                width + 0.5
            case "M", "W", "m", "w":
                width + 1.5
            default:
                width + 1
            }
        }
    }
}
