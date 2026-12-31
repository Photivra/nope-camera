import NopeCore
import SwiftUI

/// The manual controls at accessibility text sizes: one row per control the readout row
/// would show, in its order, with an Auto/Manual switch and a stepper, so nothing is clipped (AGENTS.md, "Larger
/// Text"; docs/design/BUILD-SPEC.md, 3.12).
///
/// It shows the same values as the readout row and sends the same intents, and the meter scale
/// as its last row (``MeterRow``).
struct ManualControlsList: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the list.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// One row per control.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.m) {
            ForEach(ManualControlRow.shown(isShown: model.manual.isShown), id: \.self) { control in
                ControlRow(model: model, control: control)
            }
            if model.manual.showsMeterScale, let reading = model.manual.reading {
                MeterRow(offset: reading.exposureOffset)
            }
        }
        .padding(NopeSpace.s)
        .nopeBackground(.solid, in: RoundedRectangle(cornerRadius: NopeRadius.small))
    }
}

/// One control in the list: its name, the Auto/Manual switch and a stepper with the value.
struct ControlRow: View {
    /// The camera model.
    let model: CameraModel

    /// The control.
    let control: ManualControl

    /// Creates a row.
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

    /// The row.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            Text(verbatim: ControlText.name(control))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if manual.availability(of: control).isAdjustable {
                Toggle(
                    isOn: Binding(
                        get: { manual.settings.isManual(control) },
                        set: { isManual in
                            Task { await model.send(.manual(isManual ? .step(control, by: 0) : .setAuto(control))) }
                        })
                ) {
                    Text(verbatim: ControlText.mode(isManual: true))
                }
                Stepper {
                    Text(verbatim: SlotValue.withAngle(SlotValue.text(for: control, in: manual), angle: SlotValue.angle(for: control, in: model)))
                        .monospacedDigit()
                } onIncrement: {
                    Task { await model.send(.manual(.step(control, by: 1))) }
                } onDecrement: {
                    Task { await model.send(.manual(.step(control, by: -1))) }
                }
                .nopeStepperColors()
                .accessibilityLabel(Text(verbatim: ControlText.name(control)))
                .accessibilityValue(Text(verbatim: SlotValue.spoken(for: control, in: manual, angle: SlotValue.spokenAngle(for: control, in: model), isHeld: SlotValue.isHeld(control, in: model))))
                if MatchingShutterButton.isOffered(for: control, in: manual) {
                    MatchingShutterButton(model: model)
                }
            } else {
                Text(verbatim: SlotValue.spoken(for: control, in: manual))
                    .foregroundStyle(CameraStyle.secondaryText)
            }
        }
    }
}

/// The meter scale as a row of the list (issue #184; release-1.1.md, 36.5): "Meter" with the
/// offset as its value and the scale's VoiceOver words, shown with the shutter or ISO set by hand.
struct MeterRow: View {
    /// The camera's offset from its meter, in EV.
    let offset: Double

    /// Creates the row.
    ///
    /// - Parameter offset: The camera's offset from its meter, in EV.
    init(offset: Double) {
        self.offset = offset
    }

    /// The row.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xs) {
            Text("Meter", bundle: .module, comment: "VoiceOver name of the exposure meter: how the exposure compares with the camera's reading.")
                .font(.headline)
            MeterNumber(offset: offset)
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: MeterText.spoken(offset)))
        .accessibilityIdentifier("meterRow")
    }
}
