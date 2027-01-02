import NopeCore
import SwiftUI

/// The dial of one control, directly above the row of controls (docs/design/manual-controls-1.3.md;
/// issue #442): one line with Auto, −, a native slider over the lens's real steps with the lens's
/// range in small type at its ends, and +. Nothing needs a gesture: every step has a button.
///
/// The value is on the control itself, which has a ring while its dial is open. While the slider is
/// held the value also shows large over the knob, because the finger is on the dial then.
///
/// In Auto the value is the camera's; a step or the slider switches the control to Manual, and
/// Auto hands it back. The aperture uses a segmented picker of the recommended stops while they
/// are few. White balance adds a second line with the tint slider, Measure and the presets, and in
/// Video the shutter one with 180° (``MatchingShutterButton``). A control the lens can't change says so
/// in words instead of showing a slider.
struct ControlDial: View {
    /// The camera model.
    let model: CameraModel

    /// The control.
    let control: ManualControl

    /// Creates a dial.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - control: The control.
    init(model: CameraModel, control: ManualControl) {
        self.model = model
        self.control = control
    }

    /// The manual controls model.
    private var manual: ManualControlsModel { model.manual }

    /// Whether the control is set manually.
    private var isManual: Bool { manual.settings.isManual(control) }

    /// Whether the lens lets the control be set.
    private var isAdjustable: Bool {
        if case .adjustable = manual.availability(of: control) { return true }
        return false
    }

    /// The dial. Its small text (the range and notes) is in the text color too, which keeps 7:1 over
    /// the live picture in every provided theme (docs/design/tokens.md, "Materials").
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            content
            if isAdjustable, MatchingShutterButton.isOffered(for: control, in: manual) {
                MatchingShutterButton(model: model)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .foregroundStyle(NopeColor.label)
        .padding(NopeSpace.xs)
        .frame(maxWidth: ManualControlRow.maxWidth, minHeight: NopeSize.minTarget + 2 * NopeSpace.xs)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.large))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: ControlText.name(control)))
        .accessibilityIdentifier("controlDial")
    }

    /// Whether exposure compensation can't be set because a recording holds the ISO or the shutter,
    /// which is otherwise on Auto.
    ///
    /// - Parameter manual: The manual controls.
    static func isLockedByRecording(_ manual: ManualControlsModel) -> Bool {
        manual.holdsAutomatic(.iso) || manual.holdsAutomatic(.shutter)
    }

    /// Auto, the steppers and the slider, or why the control can't be set.
    @ViewBuilder private var content: some View {
        switch manual.availability(of: control) {
        case .adjustable:
            HStack(spacing: NopeSpace.xs) {
                autoButton
                stepButton(by: -1)
                if control == .aperture, let scale = manual.scale(for: control), AperturePicker.fits(scale.values.count) {
                    AperturePicker(model: model, stops: scale.values)
                } else {
                    ScaleSlider(model: model, control: control)
                }
                stepButton(by: 1)
            }
            if control == .whiteBalance {
                TintAndPresets(model: model)
                WhiteBalanceMeasureRow(model: model)
            }
        case .fixed:
            note(Text("This lens has a fixed aperture.", bundle: .module, comment: "Explains why the aperture can't be changed on this lens."))
        case .blockedByManualExposure:
            if Self.isLockedByRecording(manual) {
                note(Text("The exposure is locked until the recording stops.", bundle: .module, comment: "Explains why exposure compensation is disabled while a video is recorded with Lock Exposure and White Balance on, in an exposure mode where ISO or the shutter is set by hand (issue #22)."))
            } else {
                note(Text("Exposure compensation works only while ISO or the shutter is on Auto.", bundle: .module, comment: "Explains why exposure compensation is disabled when ISO and shutter are both set manually."))
            }
        case .unavailable:
            note(Text("Not available on this lens.", bundle: .module, comment: "Explains that the selected lens can't set this control."))
        }
    }

    /// − or +: one step down or up, which sets the control manually.
    ///
    /// - Parameter steps: −1 or 1.
    private func stepButton(by steps: Int) -> some View {
        Button {
            Task { await model.send(.manual(.step(control, by: steps))) }
        } label: {
            Label {
                steps < 0
                    ? Text("Decrease", bundle: .module, comment: "Button on a manual control's dial: one step lower.")
                    : Text("Increase", bundle: .module, comment: "Button on a manual control's dial: one step higher.")
            } icon: {
                Image(systemName: steps < 0 ? "minus" : "plus")
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(NopeIconButtonStyle())
    }

    /// Auto: filled white while the camera sets the control. Pressing it in Auto fixes the value
    /// in use; pressing it in Manual hands the control back to the camera.
    private var autoButton: some View {
        Button {
            Task { await model.send(.manual(isManual ? .setAuto(control) : .step(control, by: 0))) }
        } label: {
            Text(verbatim: ControlText.mode(isManual: false))
        }
        .buttonStyle(NopeCapsuleStyle(isSelected: !isManual, size: NopeSize.capsuleLarge, isCompact: true, idleFill: .tile, labelPadding: NopeSpace.xs))
        .fixedSize()
        .accessibilityAddTraits(isManual ? [] : .isSelected)
        .accessibilityHint(Text(verbatim: isManual ? switchToAuto : switchToManual))
    }

    /// "Switch to Auto".
    private var switchToAuto: String {
        String(localized: "Switch to Auto", bundle: .module, comment: "VoiceOver action that hands a control back to the camera.")
    }

    /// "Switch to Manual".
    private var switchToManual: String {
        String(localized: "Switch to Manual", bundle: .module, comment: "VoiceOver action that fixes a control at its current value.")
    }

    /// A short explanation.
    ///
    /// - Parameter text: The explanation.
    private func note(_ text: Text) -> some View {
        text
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget, alignment: .leading)
            .padding(.horizontal, NopeSpace.xxs)
    }
}

/// A native slider over a control's steps, with the lens's range in small type at its ends; moving it
/// sets the control manually. While it is held, the value shows large over the knob (``DialBubble``).
struct ScaleSlider: View {
    /// The camera model.
    let model: CameraModel

    /// The control.
    let control: ManualControl

    /// Whether the slider is held.
    @State private var isHeld = false

    /// The height of the range's small type, which grows with the text size.
    @ScaledMetric(relativeTo: .caption2) private var rangeHeight: CGFloat = 13

    /// 3 points: from the slider's middle to its range, so that the type clears the track.
    private static let trackClearance: CGFloat = 3

    /// Creates the slider.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - control: The control.
    init(model: CameraModel, control: ManualControl) {
        self.model = model
        self.control = control
    }

    /// The slider, or nothing when the lens has no scale, or only one value, for the control.
    var body: some View {
        if let scale = model.manual.scale(for: control), scale.values.count > 1 {
            let last = Double(scale.values.count - 1)
            let index = Binding<Double>(
                get: { Double(scale.nearestIndex(to: model.manual.value(of: control) ?? scale.values[0])) },
                set: { position in
                    let value = scale.values[Int(position.rounded())]
                    Task { await model.send(.manual(.setValue(control, value))) }
                })
            Slider(value: index, in: 0...last, step: 1) {
                Text(verbatim: ControlText.name(control))
            } onEditingChanged: { isEditing in
                isHeld = isEditing
            }
            .accessibilityValue(
                Text(verbatim: SlotValue.withAngle(SlotValue.spokenText(for: control, in: model.manual), angle: SlotValue.spokenAngle(for: control, in: model))))
            .dialSliderTint()
            // The slider stays in the line's middle, level with − and +, and the range has room under it
            // at every text size.
            .frame(minHeight: max(NopeSize.minTarget, 2 * (rangeHeight + Self.trackClearance)))
            // The range reaches into the dial's lower padding, so that the knob at an end of the slider
            // doesn't touch it. The dial is no taller for it.
            .overlay(alignment: .bottom) { range(of: scale).offset(y: NopeSpace.xxs) }
            .overlay {
                if isHeld {
                    DialBubble(
                        text: SlotValue.visible(for: control, in: model.manual),
                        angle: SlotValue.angle(for: control, in: model).map(ControlText.shortAngle),
                        fraction: index.wrappedValue / last)
                }
            }
        }
    }

    /// The lens's lowest and highest value under the slider's ends. VoiceOver reads them as one:
    /// "This lens: 54 – 12,096".
    ///
    /// - Parameter scale: The lens's scale for the control.
    private func range(of scale: ControlScale) -> some View {
        HStack(spacing: NopeSpace.xs) {
            Text(verbatim: ControlText.value(scale.range.lowerBound, of: control))
            Spacer(minLength: 0)
            Text(verbatim: ControlText.value(scale.range.upperBound, of: control))
        }
        .font(.caption2.monospacedDigit())
        .lineLimit(1)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                "This lens: \(ControlText.range(scale, of: control))", bundle: .module,
                comment: "The range of a control on the selected lens, for example This lens: 54 – 12,096."))
        .accessibilityAddTraits(.isStaticText)
    }
}

/// The value over the knob of a held slider, large and on a backing of its own, above the dial.
/// VoiceOver doesn't read it: the slider says the value.
struct DialBubble: View {
    /// The value.
    let text: String

    /// The shutter's angle in Video, or `nil`.
    let angle: String?

    /// Where the knob is on the slider, from 0 to 1.
    let fraction: Double

    /// The bubble's width, in points.
    @State private var width: CGFloat = 0

    /// 60 points: how far the value may reach past the slider on each side, over − and + and the gaps
    /// beside them.
    private static let overhang: CGFloat = 60

    /// Creates the value.
    ///
    /// - Parameters:
    ///   - text: The value.
    ///   - angle: The shutter's angle, or `nil`.
    ///   - fraction: Where the knob is on the slider, from 0 to 1.
    init(text: String, angle: String?, fraction: Double) {
        self.text = text
        self.angle = angle
        self.fraction = fraction
    }

    /// The value over the knob, its lower edge above the dial's upper one. It is placed with leading
    /// padding, which follows the layout direction as the slider does.
    var body: some View {
        GeometryReader { proxy in
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
                Text(verbatim: text)
                    .font(NopeFont.dialBubble)
                if let angle {
                    Text(verbatim: angle)
                        .font(.footnote.monospacedDigit())
                }
            }
            .foregroundStyle(NopeColor.label)
            .padding(.horizontal, NopeSpace.s)
            .padding(.vertical, NopeSpace.xxs)
            .fixedSize()
            .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .alignmentGuide(.top) { $0.height }
            .padding(
                .leading,
                ManualControlRow.bubbleCenter(
                    fraction: fraction, slider: proxy.size.width, bubble: width, overhang: Self.overhang) - width / 2)
            .frame(width: proxy.size.width, height: 0, alignment: .topLeading)
            .offset(y: -2 * NopeSpace.xs)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 180° in the Shutter control in Video: sets the shutter to half of each frame's time, such as 1/48 s
/// at 24 frames a second (`ManualControlIntent.matchShutterToFrameRate`). It is filled white while the
/// shutter set by hand is that speed. Pressing it again changes nothing; Auto hands the shutter back.
struct MatchingShutterButton: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the button.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// Whether a control shows the button: the shutter, while the camera has a 180° speed
    /// (`ManualControlsModel.matchingShutter`), so not in Photo or a time-lapse.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - manual: The manual controls.
    static func isOffered(for control: ManualControl, in manual: ManualControlsModel) -> Bool {
        control == .shutter && manual.matchingShutter != nil
    }

    /// The button.
    var body: some View {
        let isMatched = model.manual.isShutterMatched
        Button {
            Task { await model.send(.manual(.matchShutterToFrameRate)) }
        } label: {
            Text(verbatim: ControlText.angle(ShutterAngle.halfTurn))
        }
        .buttonStyle(NopeCapsuleStyle(isSelected: isMatched, isCompact: true, idleFill: .tile))
        .fixedSize()
        .accessibilityLabel(Text("180° Shutter", bundle: .module, comment: "VoiceOver and Voice Control name of the 180° button in the Shutter control in Video (issue #22). It sets the shutter speed to half of each frame's time, such as 1/48 at 24 fps. The button itself shows 180°. Shutter angle is the film camera term."))
        .accessibilityInputLabels([
            Text(verbatim: ControlText.angle(ShutterAngle.halfTurn)),
            Text("180° Shutter", bundle: .module, comment: "VoiceOver and Voice Control name of the 180° button in the Shutter control in Video (issue #22). It sets the shutter speed to half of each frame's time, such as 1/48 at 24 fps. The button itself shows 180°. Shutter angle is the film camera term."),
        ])
        .accessibilityHint(Text("Sets the shutter to half of each frame's time.", bundle: .module, comment: "VoiceOver hint of the 180° button in the Shutter control in Video (issue #22), such as 1/48 at 24 fps."))
        .accessibilityAddTraits(isMatched ? .isSelected : [])
        .accessibilityIdentifier("matchingShutter")
    }
}

/// The aperture's recommended stops as a segmented picker, for a lens with few of them
/// (``fits(_:)``); a lens with more gets the slider the other dials have.
struct AperturePicker: View {
    /// The most stops the picker shows. Five is a choice, not a measurement: segmented controls are
    /// meant for a few choices, and no layout with more was tried. How many stops an iPhone
    /// recommends is unknown until the device check (docs/TESTING.md, "Aperture in photos and video
    /// on a device", 1), which also looks at the dial with that number.
    static let mostStops = 5

    /// Whether a lens's stops are shown as the picker's segments. With more than ``mostStops`` the
    /// segments would cut their f-numbers short, so the dial then uses `ScaleSlider`, which takes any
    /// number of steps.
    ///
    /// - Parameter stopCount: How many stops the lens recommends.
    /// - Returns: `true` up to ``mostStops``.
    static func fits(_ stopCount: Int) -> Bool {
        stopCount <= mostStops
    }

    /// The camera model.
    let model: CameraModel

    /// The f-numbers, widest first.
    let stops: [Double]

    /// Creates the picker.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - stops: The f-numbers, widest first.
    init(model: CameraModel, stops: [Double]) {
        self.model = model
        self.stops = stops
    }

    /// The picker.
    var body: some View {
        Picker(
            selection: Binding(
                get: { model.manual.value(of: .aperture) ?? stops[0] },
                set: { value in Task { await model.send(.manual(.setValue(.aperture, value))) } })
        ) {
            ForEach(stops, id: \.self) { stop in
                Text(verbatim: ControlText.value(stop, of: .aperture)).tag(stop)
            }
        } label: {
            Text(verbatim: ControlText.name(.aperture))
        }
        .pickerStyle(.segmented)
    }
}

/// The white balance tint slider and the presets menu, in one row under the dial's slider.
struct TintAndPresets: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the tint slider and presets.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The tint slider and the presets.
    var body: some View {
        let scale = ControlScale.tint
        let index = Binding<Double>(
            get: { Double(scale.nearestIndex(to: model.manual.tint)) },
            set: { position in
                Task { await model.send(.manual(.setTint(scale.values[Int(position.rounded())]))) }
            })
        HStack(spacing: NopeSpace.xs) {
            Text("Tint", bundle: .module, comment: "Label of the white balance tint slider (green to magenta).")
                .font(.footnote)
            Slider(value: index, in: 0...Double(scale.values.count - 1), step: 1) {
                Text("Tint", bundle: .module, comment: "Label of the white balance tint slider (green to magenta).")
            }
            .accessibilityValue(Text(verbatim: model.manual.tint.formatted(.number.precision(.fractionLength(0)))))
            .dialSliderTint()
            if model.canMeasureWhiteBalance {
                Button {
                    Task { await model.send(.manual(.beginWhiteBalanceMeasurement)) }
                } label: {
                    Text("Measure", bundle: .module, comment: "Button in the White Balance dial, between the tint slider and Presets (issue #418). It shows a box on the camera's picture to fill with a gray card; the white balance changes only when the person then taps Set. Keep it short.")
                }
                .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .tile))
                .fixedSize()
                .accessibilityLabel(Text("Measure White Balance", bundle: .module, comment: "VoiceOver and Voice Control name of the Measure button in the White Balance dial (issue #418). Also the name of the Shortcuts action that measures the white balance."))
                .accessibilityInputLabels([
                    Text("Measure", bundle: .module, comment: "Button in the White Balance dial, between the tint slider and Presets (issue #418). It shows a box on the camera's picture to fill with a gray card; the white balance changes only when the person then taps Set. Keep it short."),
                    Text("Measure White Balance", bundle: .module, comment: "VoiceOver and Voice Control name of the Measure button in the White Balance dial (issue #418). Also the name of the Shortcuts action that measures the white balance."),
                ])
                .accessibilityHint(Text("Shows a box to fill with a gray card.", bundle: .module, comment: "VoiceOver hint of the Measure button in the White Balance dial (issue #418)."))
                .accessibilityIdentifier("whiteBalanceMeasure")
            }
            UprightMenu {
                ForEach(WhiteBalancePreset.allCases, id: \.self) { preset in
                    Button(ControlText.name(preset)) {
                        Task { await model.send(.manual(.setWhiteBalancePreset(preset))) }
                    }
                }
            } label: {
                Text("Presets", bundle: .module, comment: "Menu of white balance presets such as Daylight and Tungsten.")
            }
            .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .tile))
            .fixedSize()
        }
    }
}

/// The gray card measurement under the White Balance dial's sliders (issue #418): what to do and
/// Set and Cancel while the box is on the picture, then "Measured" or why the value differs.
///
/// The picture changes only on Set. Nothing here is on a timer: the line stays until the white
/// balance changes (AGENTS.md, "Motion and timing"). The words are ``WhiteBalanceMeasureText``'s.
struct WhiteBalanceMeasureRow: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the row.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// Where the measurement stands.
    private var measurement: WhiteBalanceMeasurement { model.manual.whiteBalanceMeasurement }

    /// The line and, while the box is shown, Set and Cancel.
    var body: some View {
        let line = WhiteBalanceMeasureText.line(
            for: measurement, isMeasured: model.manual.settings.whiteBalance?.isMeasured == true)
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            if let line {
                Text(verbatim: line)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("whiteBalanceMeasureLine")
            }
            if measurement == .aiming {
                HStack(spacing: NopeSpace.xs) {
                    Button {
                        Task { await model.send(.manual(.cancelWhiteBalanceMeasurement)) }
                    } label: {
                        Text("Cancel", bundle: .module, comment: "Button in the White Balance dial while the gray card box is shown (issue #418): hides the box and leaves the white balance as it was.")
                    }
                    .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .tile))
                    .accessibilityIdentifier("whiteBalanceMeasureCancel")
                    Button {
                        Task { await model.send(.manual(.takeWhiteBalanceMeasurement)) }
                    } label: {
                        Text("Set", bundle: .module, comment: "Button in the White Balance dial while the gray card box is shown (issue #418): measures the white balance from the middle of the picture now and sets it.")
                    }
                    .buttonStyle(NopeCapsuleStyle(isSelected: true, isCompact: true, idleFill: .tile))
                    .accessibilityIdentifier("whiteBalanceMeasureSet")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        // The closures' types are written out: without them the compiler gives up on this expression.
        .sensoryFeedback(NopeHaptic.saved, trigger: measurement) { (_: WhiteBalanceMeasurement, new: WhiteBalanceMeasurement) -> Bool in
            new == .held || new == .heldAtCameraLimit
        }
        .sensoryFeedback(NopeHaptic.notSaved, trigger: measurement) { (_: WhiteBalanceMeasurement, new: WhiteBalanceMeasurement) -> Bool in
            new == .failed
        }
        .onChange(of: measurement) { _, new in
            // Said once, when the measurement ends; the line stays on screen (AGENTS.md, "VoiceOver").
            if let words = WhiteBalanceMeasureText.announcement(for: new, whiteBalance: model.manual.settings.whiteBalance) {
                AccessibilityNotification.Announcement(words).post()
            }
        }
    }
}

/// A dial slider's filled track: white, as the dials are drawn (docs/design/screens/manual-iso),
/// or night mode's dark red (``NightStyle/trackTint``), so the thumb stays visible on it.
struct DialSliderTint: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the modifier. It holds no state.
    init() {}

    /// The slider with its track tint.
    ///
    /// - Parameter content: The slider.
    func body(content: Content) -> some View {
        content.tint(isNightMode ? NightStyle.trackTint : NopeColor.label)
    }
}

extension View {
    /// Draws a dial slider's filled track white, or dark red in night mode (``DialSliderTint``).
    func dialSliderTint() -> some View {
        modifier(DialSliderTint())
    }
}
