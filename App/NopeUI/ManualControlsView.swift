import NopeCore
import SwiftUI

/// The manual controls' row on the picture's lower edge, shown only while manual controls are on
/// (issue #442; docs/design/manual-controls-1.3.md): one line of at most six controls in a fixed order
/// (``ManualControlRow/order``), those the person chose to see (issue #441), each showing the value in use, then the Manual Tools button
/// (``ManualToolsButton``).
///
/// Each control is as wide as its widest value (``SlotValue/widestText(for:in:)``), so the row holds
/// still while values change, when a control moves between Auto and by hand, and when the lens changes.
/// Where all of them fit they share the width; otherwise the row slides sideways, and Manual Tools
/// stays in place.
///
/// Pressing a control opens its dial (``ControlDial``) above the row and draws a ring around it;
/// pressing it again closes the dial. The camera hides the row while a series runs, and at
/// accessibility text sizes ``ManualControlsList`` replaces it. Every value and rule comes from
/// `ManualControlsModel`.
///
/// VoiceOver reads the row as the container "Manual Controls"; each control is adjustable
/// (docs/design/ACCESSIBILITY.md, row 8).
struct ManualReadoutRow: View {
    /// The camera model.
    let model: CameraModel

    /// The control whose dial is open, or `nil`.
    @Binding var openControl: ManualControl?

    /// Whether Manual Tools is shown; the camera screen presents it.
    @Binding var showsManualTools: Bool

    /// Creates the row.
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

    /// The row. With the shutter or ISO set by hand, the meter scale (``MeterScale``) shows over it, so
    /// the controls keep their places when it appears.
    var body: some View {
        VStack(spacing: NopeSpace.xs) {
            if model.manual.showsMeterScale, let reading = model.manual.reading {
                MeterScale(offset: reading.exposureOffset)
                    .frame(maxWidth: ManualControlRow.maxWidth)
            }
            HStack(spacing: NopeSpace.xs) {
                SlidingControls(
                    model: model,
                    controls: ManualControlRow.shown(openControl: openControl, isShown: model.manual.isShown),
                    openControl: $openControl)
                ManualToolsButton(openControl: $openControl, showsManualTools: $showsManualTools)
                    .frame(width: NopeSize.minTarget)
            }
        }
        .modifier(ManualControlsWidth())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Manual Controls", bundle: .module, comment: "Switch that shows manual exposure controls on the camera screen."))
    }
}

/// Limits a view to the widest the manual controls get at the text size
/// (``ManualControlRow/maxWidth(scaled:)``).
struct ManualControlsWidth: ViewModifier {
    /// The limit at the default text size, scaled as the controls' values are.
    @ScaledMetric(relativeTo: .body) private var scaled: CGFloat = ManualControlRow.maxWidth

    /// Creates the modifier.
    init() {}

    /// The view, no wider than the controls may be.
    func body(content: Content) -> some View {
        content.frame(maxWidth: ManualControlRow.maxWidth(scaled: scaled))
    }
}

/// The controls themselves: side by side where they fit, otherwise a row that slides, with a fade at
/// the end where more follow. Opening a control that is out of sight, or under the fade, slides the
/// row to it.
struct SlidingControls: View {
    /// The camera model.
    let model: CameraModel

    /// The controls shown, in order.
    let controls: [ManualControl]

    /// The control whose dial is open, or `nil`.
    @Binding var openControl: ManualControl?

    /// The width the controls have, in points; 0 before it is measured.
    @State private var available: CGFloat = 0

    /// Where the controls are now.
    @State private var places = ControlPlaces()

    /// Whether the controls are wider than the row, so that it slides.
    @State private var slides = true

    /// Whether Reduce Motion is on.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the controls.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - controls: The controls shown, in order.
    ///   - openControl: The control whose dial is open.
    init(model: CameraModel, controls: [ManualControl], openControl: Binding<ManualControl?>) {
        self.model = model
        self.controls = controls
        _openControl = openControl
    }

    /// The controls' places in the visible part of the row, kept by reference, because they change with
    /// every point the row slides and nothing is drawn from them.
    final class ControlPlaces {
        /// Each control's extent along the row, in points from the visible part's start.
        var extents: [ManualControl: ClosedRange<CGFloat>] = [:]

        /// Creates an empty record.
        init() {}
    }

    /// The row. It is laid out a little larger than it takes up, so that the ring around an open control
    /// isn't cut at its edges.
    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                ManualControlRowLayout(spacing: NopeSpace.xs, available: available) {
                    ForEach(controls, id: \.self) { control in
                        ControlReadout(
                            model: model, control: control, isOpen: openControl == control,
                            isDimmed: openControl != nil && openControl != control, rowSlides: slides
                        ) {
                            openControl = openControl == control ? nil : control
                        }
                        .id(control)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .scrollView(axis: .horizontal)) } action: { frame in
                            let start = frame.minX - ManualControlRow.ringRoom
                            places.extents[control] = start...(start + frame.width)
                        }
                    }
                }
                .padding(ManualControlRow.ringRoom)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onScrollGeometryChange(for: Bool.self) { $0.contentSize.width > $0.containerSize.width } action: { _, isWider in
                slides = isWider
            }
            .fixedSize(horizontal: false, vertical: true)
            .edgeFade(axis: .horizontal, length: ManualControlRow.fade)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
                available = max($0 - 2 * ManualControlRow.ringRoom, 0)
            }
            .padding(-ManualControlRow.ringRoom)
            .onChange(of: openControl) { _, opened in
                guard let opened, let extent = places.extents[opened] else { return }
                let shown = controls.compactMap { places.extents[$0] }
                guard !ManualControlRow.isInSight(extent, among: shown, visible: available) else { return }
                withAnimation(NopeMotion.select(reduceMotion: reduceMotion)) {
                    reader.scrollTo(opened, anchor: .center)
                }
            }
        }
    }
}

/// The controls side by side at the widths ``ManualControlRow/widths(needs:available:spacing:)`` gives.
///
/// A control's need is its ideal width, which it measures with its widest value
/// (``ManualControlValue``), not with the value in use, so no value moves the row.
struct ManualControlRowLayout: Layout {
    /// The space between two controls, in points.
    let spacing: CGFloat

    /// The width the controls have, in points; 0 before it is measured.
    let available: CGFloat

    /// Creates the layout.
    ///
    /// - Parameters:
    ///   - spacing: The space between two controls, in points.
    ///   - available: The width the controls have, in points.
    init(spacing: CGFloat, available: CGFloat) {
        self.spacing = spacing
        self.available = available
    }

    /// The controls' widths.
    ///
    /// - Parameter subviews: The controls.
    private func widths(_ subviews: Subviews) -> [CGFloat] {
        ManualControlRow.widths(
            needs: subviews.map { $0.sizeThatFits(.unspecified).width }, available: available, spacing: spacing)
    }

    /// The row's size: all the controls with the gaps between them.
    ///
    /// - Parameters:
    ///   - proposal: Unused; the width comes from ``available``.
    ///   - subviews: The controls.
    ///   - cache: Unused.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = widths(subviews)
        return CGSize(
            width: widths.reduce(0, +) + spacing * CGFloat(max(widths.count - 1, 0)),
            height: subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0)
    }

    /// Places the controls from the leading end.
    ///
    /// - Parameters:
    ///   - bounds: The row's rectangle.
    ///   - proposal: Unused.
    ///   - subviews: The controls.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(subviews)) {
            subview.place(
                at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

/// The last button of the readout row: opens Manual Tools in one tap (exposure mode, metering,
/// the Light Meter, the locks and the live aids; docs/design/release-1.1-final.md, sections 2B
/// and 16). It shows the sliders symbol, because it opens one thing and a menu's ellipsis would
/// promise more (decision 115). In the row, at whose end it stays while the controls slide, it is a 44-point tile with the symbol only; in the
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

/// One control of the row: its value in a tile that shows who sets it (``ManualControlLook``).
///
/// For VoiceOver it is one adjustable element: swipe up or down steps the value without opening
/// the dial, double-tap opens its dial, and actions switch it between Auto and Manual or set
/// every control to Auto, as Manual Tools' first button does (AGENTS.md, "Manual controls are
/// adjustable elements"). Touching and holding a control set by hand puts it back on Auto; Auto on the
/// dial and the VoiceOver action do the same, so nothing needs the hold.
///
/// A fixed aperture is shown in its place but isn't a button: there is nothing to set.
struct ControlReadout: View {
    /// The camera model.
    let model: CameraModel

    /// The control.
    let control: ManualControl

    /// Whether the control's dial is open.
    let isOpen: Bool

    /// Whether another control's dial is open.
    let isDimmed: Bool

    /// Whether the row slides under a swipe, which ends a press by itself.
    let rowSlides: Bool

    /// Opens or closes the dial.
    let toggle: () -> Void

    /// Counts the holds that put the control back on Auto, for the haptic.
    @State private var holds = 0

    /// Whether the control is pressed.
    @State private var isPressed = false

    /// What the press under way has done: once it has put the control back on Auto, lifting the finger
    /// doesn't open the dial as well.
    @State private var hold = ManualControlHold()

    /// Creates a control.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - control: The control.
    ///   - isOpen: Whether its dial is open.
    ///   - isDimmed: Whether another control's dial is open. Defaults to `false`.
    ///   - rowSlides: Whether the row slides under a swipe. Defaults to `true`.
    ///   - toggle: Opens or closes the dial.
    init(
        model: CameraModel, control: ManualControl, isOpen: Bool, isDimmed: Bool = false, rowSlides: Bool = true,
        toggle: @escaping () -> Void
    ) {
        self.rowSlides = rowSlides
        self.model = model
        self.control = control
        self.isOpen = isOpen
        self.isDimmed = isDimmed
        self.toggle = toggle
    }

    /// The manual controls model.
    private var manual: ManualControlsModel { model.manual }

    /// Whether the control is set manually.
    private var isManual: Bool { manual.settings.isManual(control) }

    /// Whether the camera holds a value left on automatic.
    private var isHeld: Bool { SlotValue.isHeld(control, in: model) }

    /// How the control looks.
    private var look: ManualControlLook {
        ManualControlLook(availability: manual.availability(of: control), isManual: isManual, isHeld: isHeld)
    }

    /// The control: a button, or the fixed value.
    var body: some View {
        if look.opensDial {
            button
        } else {
            value
                .modifier(ManualControlTile(look: look, isOpen: false, isDimmed: isDimmed))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: ControlText.name(control)))
                .accessibilityValue(Text(verbatim: spokenValue))
                .accessibilityAddTraits(.isStaticText)
        }
    }

    /// The value, in the control's look.
    private var value: some View {
        ManualControlValue(
            look: look, label: SlotValue.label(for: control, look: look),
            text: ReadoutText(value: SlotValue.visible(for: control, in: manual), angle: shortAngle), widest: widest,
            nameWhenUnavailable: SlotValue.nameWhenUnavailable(control), inset: SlotValue.inset(for: control),
            lockInset: SlotValue.lockInset(for: control))
    }

    /// What VoiceOver says as the control's value.
    private var spokenValue: String {
        SlotValue.spoken(for: control, in: manual, angle: SlotValue.spokenAngle(for: control, in: model), isHeld: isHeld)
    }

    /// The button.
    private var button: some View {
        Button {
            if hold.opensDial() { toggle() }
        } label: {
            value
        }
        .buttonStyle(ManualControlStyle(look: look, isOpen: isOpen, isDimmed: isDimmed, isPressed: $isPressed))
        // Only where nothing slides: beside a sliding row's own drag it could keep the row from sliding.
        .simultaneousGesture(
            DragGesture(minimumDistance: ManualControlHold.moveDistance).onChanged { _ in hold.move() }, isEnabled: !rowSlides)
        .task(id: isPressed) { await waitForHold() }
        .sensoryFeedback(NopeHaptic.controlToAuto, trigger: holds)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ControlText.name(control)))
        .accessibilityValue(Text(verbatim: spokenValue))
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
        // The row stops growing before the accessibility text sizes; the viewer shows a value large.
        .accessibilityShowsLargeContentViewer {
            Text(verbatim: SlotValue.withAngle(SlotValue.text(for: control, in: manual), angle: SlotValue.angle(for: control, in: model)))
        }
    }

    /// Touch and hold: a control set by hand goes back to Auto, with a haptic. Nothing on any other.
    /// It times the button's own press: a long press gesture of its own kept a swipe from sliding the
    /// row (measured in the Simulator, iOS 27.2). The row ends the press when it starts to slide, which
    /// ends the wait.
    private func waitForHold() async {
        guard isPressed else { return }
        hold.begin()
        guard await ManualControlHold.lasts(ManualControlRow.holdSeconds), hold.completes(isManual: isManual) else { return }
        holds += 1
        // Its own task, so that lifting the finger doesn't stop it.
        Task { await model.send(.manual(.setAuto(control))) }
    }

    /// The shutter's angle after its value in Video, such as "180°", or `nil`.
    private var shortAngle: String? {
        SlotValue.angle(for: control, in: model).map(ControlText.shortAngle)
    }

    /// The widest text this control can show on this device, which sets its width.
    private var widest: ReadoutText {
        let lenses = SlotValue.measuredLenses(selected: manual.lens, all: model.capabilities?.lenses ?? [])
        return ReadoutText(
            value: SlotValue.widestText(for: control, in: lenses),
            angle: shortAngle.map { _ in ControlText.shortAngle(SlotValue.widestAngle) })
    }

    /// "Switch to Auto" or "Switch to Manual".
    private var switchActionName: String {
        isManual
            ? String(localized: "Switch to Auto", bundle: .module, comment: "VoiceOver action that hands a control back to the camera.")
            : String(localized: "Switch to Manual", bundle: .module, comment: "VoiceOver action that fixes a control at its current value.")
    }
}

/// A control's text: its value and the shutter's angle.
struct ReadoutText: Equatable {
    /// The whole value, such as "12,800" or "1/16000 s".
    let value: String

    /// The shutter's angle in Video ("360°"), or `nil`.
    let angle: String?

    /// Creates the text.
    ///
    /// - Parameters:
    ///   - value: The whole value.
    ///   - angle: The shutter's angle, or `nil`.
    init(value: String, angle: String? = nil) {
        self.value = value
        self.angle = angle
    }
}

/// What a control shows on its one line: a lock where the person can't change the value, a small name
/// where the number could be mistaken for another, the value, and the shutter's angle in small type.
///
/// It is as wide as the control's widest value in bold, with ``inset`` on each side, and never
/// follows the value in use. The value is never cut, rounded or scaled down.
struct ManualControlValue: View {
    /// How the control looks.
    let look: ManualControlLook

    /// The small name before the value, or `nil`.
    let label: String?

    /// The text shown.
    let text: ReadoutText

    /// The widest text the control can show, which sets its width.
    let widest: ReadoutText

    /// The small name the control has only while the lens can't set it, or `nil` where it always has its
    /// name.
    let nameWhenUnavailable: String?

    /// The least space between the widest value and the tile's sides, in points.
    let inset: CGFloat

    /// The least space between the widest value with a lock and the tile's sides, in points.
    let lockInset: CGFloat

    /// Creates the content.
    ///
    /// - Parameters:
    ///   - look: How the control looks.
    ///   - label: The small name before the value, or `nil`.
    ///   - text: The text shown.
    ///   - widest: The widest text the control can show.
    ///   - nameWhenUnavailable: The small name it has only while the lens can't set it. Defaults to none.
    ///   - inset: The least space between the widest value and the tile's sides, in points. Defaults to
    ///     ``NopeSpace/xs``.
    ///   - lockInset: The same for that value with a lock. Defaults to 0.
    init(
        look: ManualControlLook, label: String?, text: ReadoutText, widest: ReadoutText, nameWhenUnavailable: String? = nil,
        inset: CGFloat = NopeSpace.xs, lockInset: CGFloat = 0
    ) {
        self.look = look
        self.label = label
        self.text = text
        self.widest = widest
        self.nameWhenUnavailable = nameWhenUnavailable
        self.inset = inset
        self.lockInset = lockInset
    }

    /// The line over the hidden ones that set its width, the same in every look: the widest value in bold,
    /// and, which may come closer to the tile's sides, the same value with a lock and the name with "n/a".
    var body: some View {
        ZStack {
            line(widest, label: labelWithValue, isBold: true, hasLock: false)
                .padding(.horizontal, inset)
                .hidden()
            line(widest, label: labelWithValue, isBold: false, hasLock: true)
                .padding(.horizontal, lockInset)
                .hidden()
            if let nameWhenUnavailable {
                line(ReadoutText(value: SlotValue.notAvailable), label: nameWhenUnavailable, isBold: false, hasLock: false)
                    .hidden()
            }
            line(text, label: label, isBold: look == .set, hasLock: look.hasLock)
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// The small name beside a value: none where the control has it only without one.
    private var labelWithValue: String? { nameWhenUnavailable == nil ? label : nil }

    /// One line of the content.
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - label: The small name before it, or `nil`.
    ///   - isBold: Whether the value is bold.
    ///   - hasLock: Whether a lock stands before it.
    private func line(_ text: ReadoutText, label: String?, isBold: Bool, hasLock: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
            if hasLock {
                Image(systemName: "lock.fill")
                    .font(NopeFont.readoutMode)
            }
            if let label {
                Text(verbatim: label)
                    .font(NopeFont.readoutMode)
            }
            Text(verbatim: text.value)
                .font(isBold ? NopeFont.readoutValueSet : NopeFont.readoutValue)
            if let angle = text.angle {
                Text(verbatim: angle)
                    .font(NopeFont.readoutMode.monospacedDigit())
            }
        }
    }
}

/// A manual control as a button (``ManualControlTile``).
struct ManualControlStyle: ButtonStyle {
    /// How the control looks.
    let look: ManualControlLook

    /// Whether its dial is open.
    let isOpen: Bool

    /// Whether another control's dial is open.
    let isDimmed: Bool

    /// Says whether the button is pressed.
    @Binding var isPressed: Bool

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - look: How the control looks.
    ///   - isOpen: Whether its dial is open.
    ///   - isDimmed: Whether another control's dial is open.
    ///   - isPressed: Says whether the button is pressed. Defaults to telling nobody.
    init(look: ManualControlLook, isOpen: Bool, isDimmed: Bool, isPressed: Binding<Bool> = .constant(false)) {
        self.look = look
        self.isOpen = isOpen
        self.isDimmed = isDimmed
        _isPressed = isPressed
    }

    /// The styled control.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(ManualControlTile(look: look, isOpen: isOpen, isDimmed: isDimmed))
            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: NopeRadius.small))
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
            .onChange(of: configuration.isPressed) { _, now in isPressed = now }
    }
}

/// A manual control's tile (docs/design/manual-controls-1.3.md, "States"): plain on Auto, the theme's
/// filled look for a value set by hand, and a ring around it while its dial is open. While another
/// control's dial is open it steps back: its text takes the secondary color, or its fill goes toward
/// the panel's color. It still works then, so it doesn't look disabled. In Night Mode nothing steps
/// back, because a darker red falls under 4.5:1; the ring tells which dial is open.
struct ManualControlTile: ViewModifier {
    /// How the control looks.
    let look: ManualControlLook

    /// Whether its dial is open.
    let isOpen: Bool

    /// Whether another control's dial is open.
    let isDimmed: Bool

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the tile.
    ///
    /// - Parameters:
    ///   - look: How the control looks.
    ///   - isOpen: Whether its dial is open.
    ///   - isDimmed: Whether another control's dial is open.
    init(look: ManualControlLook, isOpen: Bool, isDimmed: Bool) {
        self.look = look
        self.isOpen = isOpen
        self.isDimmed = isDimmed
    }

    /// The tile's fill, text color and outline.
    ///
    /// - Parameters:
    ///   - look: How the control looks.
    ///   - isDimmed: Whether another control's dial is open.
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    static func appearance(
        look: ManualControlLook, isDimmed: Bool, isNightMode: Bool, increaseContrast: Bool
    ) -> NopeControlAppearance {
        let base = NopeControlAppearance.resolve(
            isSelected: look == .set, idleFill: .tile, isNightMode: isNightMode, increaseContrast: increaseContrast)
        guard !isNightMode else { return base }
        if look.isSecondary(isDimmed: isDimmed) {
            return NopeControlAppearance(
                fill: base.fill, label: NopeColor.labelSecondary, secondaryLabel: NopeColor.labelSecondary, outline: base.outline)
        }
        guard look == .set, isDimmed else { return base }
        return NopeControlAppearance(
            fill: .color(NopeColor.selectedFill.mix(with: NopeColor.panel, by: ManualControlRow.dimmedFillShare, in: .device)),
            label: NopeColor.selectedLabel, secondaryLabel: NopeColor.selectedLabel, outline: base.outline)
    }

    /// The content in its tile.
    ///
    /// - Parameter content: The control's value.
    func body(content: Content) -> some View {
        let appearance = Self.appearance(
            look: look, isDimmed: isDimmed, isNightMode: isNightMode, increaseContrast: contrast == .increased)
        let shape = RoundedRectangle(cornerRadius: NopeRadius.small)
        content
            .foregroundStyle(appearance.label)
            .frame(minWidth: NopeSize.minTarget, maxWidth: .infinity, minHeight: NopeSize.readout)
            .modifier(NopeControlBackground(appearance: appearance, shape: shape))
            .nopeHitTarget()
            .overlay {
                if isOpen {
                    // The gap has the panel's color, so the ring shows on a white control over a white
                    // scene as well.
                    shape.inset(by: -ManualControlRow.ringGap)
                        .strokeBorder(NopeColor.panel, lineWidth: ManualControlRow.ringGap)
                    shape.inset(by: -ManualControlRow.ringGap - ManualControlRow.ringWidth)
                        .strokeBorder(NopeColor.label, lineWidth: ManualControlRow.ringWidth)
                }
            }
    }
}

/// The text a readout shows for a control, from the model.
@MainActor
enum SlotValue {
    /// The value's text, as the dials and VoiceOver give it: the value in use, "Fixed" values, or "n/a".
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls model.
    static func text(for control: ManualControl, in manual: ManualControlsModel) -> String {
        switch manual.availability(of: control) {
        case .unavailable:
            return notAvailable
        case .fixed(let value):
            return ControlText.value(value, of: control)
        case .adjustable, .blockedByManualExposure:
            return manual.value(of: control).map { ControlText.value($0, of: control) } ?? "–"
        }
    }

    /// The value's text for VoiceOver: a shutter speed with its unit in full, "1/120 second", and
    /// otherwise ``text(for:in:)``.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls model.
    static func spokenText(for control: ManualControl, in manual: ManualControlsModel) -> String {
        guard control == .shutter, let value = manual.value(of: control) else { return text(for: control, in: manual) }
        return MeterText.spokenShutter(value)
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
    /// "1/50 s, 172.8°".
    ///
    /// - Parameters:
    ///   - value: The value's text.
    ///   - angle: The angle in degrees, or `nil` for the value alone.
    static func withAngle(_ value: String, angle: Double?) -> String {
        guard let angle else { return value }
        return [value, ControlText.angle(angle)].formatted(.list(type: .and, width: .narrow))
    }

    /// The VoiceOver value: "Manual, 200", "Auto, 1/500 second", "f/1.78, fixed on this lens" or "Not available"; in
    /// Video the shutter's angle follows, as in "Manual, 1/60 second, 180°". A white balance measured from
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
            return String(localized: "\(text), fixed on this lens", bundle: .module, comment: "Value of a control the lens can't change, such as a fixed aperture, for VoiceOver and in the list at the largest text sizes. The value is for example f/1.78.")
        case .adjustable, .blockedByManualExposure:
            let isMeasured = control == .whiteBalance && manual.settings.whiteBalance?.isMeasured == true
            let mode =
                if isHeld { ControlText.held } else if isMeasured { ControlText.measured } else {
                    ControlText.mode(isManual: manual.settings.isManual(control))
                }
            let text = withAngle(spokenText(for: control, in: manual), angle: angle)
            return String(
                localized: "Spoken control value", defaultValue: "\(mode), \(text)", bundle: .module,
                comment: "VoiceOver value of a manual control: Auto, Manual, Held or Measured, then the value, for example Manual, 200.")
        }
    }

    /// The small name drawn before a value that could be mistaken for another: "ISO" and "Focus" (issue
    /// #442). A sign, "1/", "f/" and "K" tell the others apart. A control the lens can't set shows its
    /// short name with "n/a", which reads the same on every control, except the aperture: "Aperture n/a"
    /// is wider than any f-number at every text size, and with that width the exposure triangle, which
    /// comes first, isn't whole on a 375-point iPhone. A lens that reports no aperture is rare, and
    /// VoiceOver names the control and says that it isn't available.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - look: How it looks.
    /// - Returns: The name, or `nil` for none.
    static func label(for control: ManualControl, look: ManualControlLook) -> String? {
        switch control {
        case .iso, .focus: ControlText.name(control)
        case .shutter, .exposureCompensation, .whiteBalance:
            look == .unavailable ? ControlText.shortName(control) : nil
        case .aperture: nil
        }
    }

    /// The small name a control has only while the lens can't set it.
    ///
    /// - Parameter control: The control.
    /// - Returns: The name, or `nil` for ISO and focus, which always have theirs, and for the aperture,
    ///   which has none.
    static func nameWhenUnavailable(_ control: ManualControl) -> String? {
        label(for: control, look: .automatic) == nil ? label(for: control, look: .unavailable) : nil
    }

    /// The least space between a control's widest value and its tile's sides, in points: 8, and 4 for
    /// the shutter, whose widest value ("1/71429 s") is the longest and rare. With 8 there the exposure
    /// triangle isn't whole on a 375-point iPhone.
    ///
    /// - Parameter control: The control.
    static func inset(for control: ManualControl) -> CGFloat {
        control == .shutter ? NopeSpace.xxs : NopeSpace.xs
    }

    /// The least space between a control's widest value with a lock and its tile's sides, in points: 3 for
    /// the aperture, which has the lock all the time on a lens with a fixed one: "f/1.48" ended 3.3 points
    /// from the side on screen and ends about 4 from it now. At 4 points here, the aperture would pass the
    /// fade on a 375-point iPhone. The others have it only while a recording or a series holds them, and the same space
    /// there would push the aperture under the fade on a 375-point iPhone.
    ///
    /// - Parameter control: The control.
    static func lockInset(for control: ManualControl) -> CGFloat {
        control == .aperture ? 3 : 0
    }

    /// What a control the lens can't set shows.
    static var notAvailable: String {
        String(localized: "n/a", bundle: .module, comment: "Short for not available: this lens can't set this control. Shown in a small grid slot.")
    }

    /// The text drawn on a control: ``text(for:in:)``, except that focus shows its number without its
    /// word ("82" for "Far 82"), after the small "Focus", and exposure compensation always has a sign.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls model.
    static func visible(for control: ManualControl, in manual: ManualControlsModel) -> String {
        guard manual.availability(of: control) != .unavailable, let value = manual.value(of: control) else {
            return text(for: control, in: manual)
        }
        return drawn(value, of: control)
    }

    /// A value as a control draws it: "50" for a focus of "Middle 50", "±0.0" for no exposure
    /// compensation, and otherwise as ``ControlText`` writes it.
    ///
    /// - Parameters:
    ///   - value: The value, in the control's unit.
    ///   - control: The control.
    static func drawn(_ value: Double, of control: ManualControl) -> String {
        switch control {
        case .focus: ControlText.focusNumber(value).formatted()
        case .exposureCompensation: ControlText.signedCompensation(value)
        case .iso, .shutter, .aperture, .whiteBalance: ControlText.value(value, of: control)
        }
    }

    // MARK: - The widest text (docs/design/release-1.1-final.md, section 2A)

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

    /// The widest text a readout can show on these lenses, as it is drawn: "12,800",
    /// "1/16000 s", "10,000 K", "−3.0", "±0.0", "f/1.78", "100", "n/a" or the dash.
    ///
    /// It is the widest of ``widthCandidates(for:in:)``, by ``estimatedWidth(_:)``. The readout
    /// row measures each tile with it rather than with the value in use, so no tile changes width
    /// when a value changes (design 2A).
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lenses: The lenses whose ranges count (``measuredLenses(selected:all:)``).
    static func widestText(for control: ManualControl, in lenses: [Lens]) -> String {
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
    /// shutter speed as a fraction ("1/16000 s"), the warmest white balance, the largest
    /// compensation. Two cases add a value that isn't an end: a long shutter speed in seconds with
    /// one decimal ("29.5 s" is wider than "30 s"), and every aperture stop. Focus shows
    /// a number whose widest is "100", and no compensation is "±0.0".
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - lenses: The lenses whose ranges count.
    /// - Returns: The candidates, never empty.
    static func widthCandidates(for control: ManualControl, in lenses: [Lens]) -> [String] {
        var candidates = [notAvailable, "–"]
        for lens in lenses {
            candidates += lensCandidates(for: control, on: lens).map { drawn($0, of: control) }
        }
        switch control {
        case .focus: candidates.append(drawn(1, of: .focus))
        case .exposureCompensation: candidates.append(drawn(0, of: .exposureCompensation))
        case .iso, .shutter, .aperture, .whiteBalance: break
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
