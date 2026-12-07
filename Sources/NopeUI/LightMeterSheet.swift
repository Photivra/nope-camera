import NopeCore
import SwiftUI

/// The Light Meter page (issue #184; `docs/design/release-1.1.md`, 36.3 and 36.5; figure
/// `release-1.1/light-meter.html`), pushed inside Pro Tools from its Light Meter row. Q has no
/// tile for it (plan, decision 59).
///
/// It shows the live picture with the metered area outlined (the camera screen's own
/// viewfinder, ``LivePicture``), and the scene's exposure value from the camera's own exposure
/// reading (`ManualControlsModel.meterReading`), with Hold; the Metering setting itself; For
/// This Photo, the manual values that would bring the meter to 0, each with Use; For Another
/// Camera, a shutter or an aperture worked out for an ISO; and What This Measures, its limits in
/// plain words. It reads the model's reading and makes no hardware call of its own; it adds no
/// processing, saves nothing and writes nothing to a photo.
///
/// | State | What it shows |
/// | --- | --- |
/// | Full auto (no manual shutter or ISO) | The reading, Metering, For Another Camera, What This Measures |
/// | A manual shutter or ISO | The same, with For This Photo above For Another Camera |
/// | Held | The reading and every value from it stay; "Held" beside it; the button reads Resume; the picture keeps running |
/// | Out of range | "Too dark to meter" or "Too bright to meter" with the warning symbol, and no number; neither section |
/// | The camera is not running | The camera's own message (``SessionStatusView``), no reading, neither section |
///
/// Accuracy: the page states no accuracy beyond "Readings are approximate." (string 293) until
/// device check 33 gives a measured number (plan, 4.5 and decision 81).
///
/// The privacy cover is drawn over it while the scene is not active (`PrivacyCoverRule`,
/// `lightMeter`).
struct LightMeterSheet: View {
    /// The camera model.
    let model: CameraModel

    /// The choices of For Another Camera, kept for the session.
    @Bindable var calculator: LightMeterCalculator

    /// The reading kept by Hold, or `nil` while the page follows the camera.
    @State private var held: MeterReading?

    /// Whether night mode is on, for the privacy cover's mark.
    @Environment(\.isNightMode) private var isNightMode

    /// Makes the live picture from the camera's preview source, or `nil` outside the camera
    /// screen (previews and tests).
    @Environment(\.livePicture) private var livePicture

    /// The page's size, for the picture's shape and height.
    @State private var pageSize = CGSize.zero

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - calculator: The choices of For Another Camera. Defaults to the session's.
    init(model: CameraModel, calculator: LightMeterCalculator = .session) {
        self.model = model
        self.calculator = calculator
    }

    /// The manual controls model.
    private var manual: ManualControlsModel { model.manual }

    /// Whether the camera is running, so it has a reading to show.
    private var isRunning: Bool { model.sessionStatus == .running }

    /// The reading shown: the held one, or the camera's latest.
    private var shown: MeterReading? { held ?? manual.meterReading }

    /// Whether the shutter or ISO is set by hand, so For This Photo is shown.
    private var hasManualExposure: Bool { manual.settings.shutter != nil || manual.settings.iso != nil }

    /// The page.
    var body: some View {
        NopeForm {
            readingSection
            if manual.capabilities.meteringModes.count > 1 {
                Section {
                    meteringPicker
                }
            }
            if isRunning, let shown, let exposureValue = shown.exposureValue {
                if hasManualExposure {
                    thisPhotoSection(shown)
                }
                anotherCameraSection(exposureValue)
            }
            Section {
                LightMeterText.whatThisMeasures
                    .accessibilityIdentifier("lightMeterLimits")
                LightMeterText.accuracy
                    .accessibilityIdentifier("lightMeterAccuracy")
            } header: {
                Text("What This Measures", bundle: .module, comment: "Light Meter page: heading over what the meter measures and its limits.")
                    .accessibilityIdentifier("lightMeterWhatThisMeasures")
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { pageSize = $0 }
        .navigationTitle(LightMeterText.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheetHelpButton("sheet.lightMeter")
        .privacyCover(.lightMeter, isNightMode: isNightMode)
        // The camera doesn't pause for being idle while the page is open (issue #179).
        .onAppear { Task { await model.send(.setLightMeterOpen(true)) } }
        .onDisappear { Task { await model.send(.setLightMeterOpen(false)) } }
    }

    // MARK: - The reading

    /// The reading with Hold, the out-of-range message, or the camera's own message when it isn't
    /// running.
    @ViewBuilder private var readingSection: some View {
        if !isRunning {
            Section {
                SessionStatusView(status: model.sessionStatus)
                    .frame(maxWidth: .infinity)
            }
        } else if let shown {
            Section {
                picture
                switch shown.range {
                case .within:
                    exposureValueRow(shown)
                case .tooDark, .tooBright:
                    outOfRange(shown.range == .tooDark)
                }
                holdButton
            }
        }
    }

    /// The live picture with the metered area outlined (36.3). It keeps running while the
    /// reading is held. The whole frame is shown, upright, in the camera screen's shape, at most
    /// a third of the page high; night mode's red reaches it with the rest of the page. Hidden
    /// from assistive technologies, as the camera's viewfinder is.
    @ViewBuilder private var picture: some View {
        if let livePicture, let source = model.previewSource {
            livePicture.make(source)
                .overlay { MeteredAreaOutline(area: manual.meteredArea) }
                .aspectRatio(CameraLayout.pictureAspectRatio(in: pageSize), contentMode: .fit)
                .clipped()
                .frame(maxWidth: .infinity, maxHeight: max(pageSize.height / 3, 1))
                .listRowInsets(EdgeInsets())
                .listRowBackground(NopeColor.viewfinderPlaceholder)
                // The picture is laid out left to right in every language, as on the camera.
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityIgnoresInvertColors()
                .accessibilityHidden(true)
        }
    }

    /// "EV 8.9", "at ISO 100 · reflected light", and "Held" while held.
    ///
    /// - Parameter reading: The reading shown.
    private func exposureValueRow(_ reading: MeterReading) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
                Text(verbatim: reading.exposureValue.map(MeterText.exposureValue) ?? "")
                    .font(.largeTitle.weight(.semibold).monospacedDigit())
                if held != nil {
                    heldLabel
                }
            }
            Text("at ISO 100 · reflected light", bundle: .module, comment: "Light Meter page, under the exposure value: the value is given for ISO 100 and measures the light reflected from the scene.")
                .font(.subheadline)
                .foregroundStyle(SecondaryText())
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lightMeterReading")
    }

    /// "Held", beside a held reading.
    private var heldLabel: some View {
        Text("Held", bundle: .module, comment: "Light Meter page: beside the exposure value while Hold keeps it.")
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("lightMeterHeld")
    }

    /// "Too dark to meter" or "Too bright to meter" with the warning symbol, and why there is no
    /// number (string 182).
    ///
    /// - Parameter isDark: Whether the scene is too dark, rather than too bright.
    private func outOfRange(_ isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .warningMark()
                    .accessibilityHidden(true)
                (isDark ? LightMeterText.tooDark : LightMeterText.tooBright)
                    .font(.title3.weight(.semibold))
                if held != nil {
                    heldLabel
                }
            }
            LightMeterText.endOfRange
                .font(.subheadline)
                .foregroundStyle(SecondaryText())
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lightMeterReading")
    }

    /// Hold, or Resume while held. The live reading keeps arriving; only what the page shows is
    /// kept.
    private var holdButton: some View {
        Button {
            held = held == nil ? manual.meterReading : nil
        } label: {
            if held == nil {
                Text("Hold", bundle: .module, comment: "Light Meter page: button that keeps the current reading on the page.")
            } else {
                Text("Resume", bundle: .module, comment: "Light Meter page: button that returns from a held reading to the live one.")
            }
        }
        .accessibilityIdentifier("lightMeterHold")
    }

    /// The Metering setting itself, the menu Pro Tools has: changing it here changes it there.
    private var meteringPicker: some View {
        Picker(
            selection: Binding(
                get: { manual.settings.metering },
                set: { mode in Task { await model.send(.manual(.setMetering(mode))) } })
        ) {
            ForEach(manual.capabilities.meteringModes, id: \.self) { mode in
                Text(verbatim: ControlText.name(mode)).tag(mode)
            }
        } label: {
            Text("Metering", bundle: .module, comment: "Picker for how auto exposure measures the scene.")
        }
    }

    // MARK: - For This Photo

    /// The current values and the offset, then one line per manual value that brings the meter
    /// to 0, each with Use where the lens can reach it.
    ///
    /// - Parameter reading: The reading shown.
    private func thisPhotoSection(_ reading: MeterReading) -> some View {
        Section {
            LabeledContent {
                Text(verbatim: LightMeterText.now(reading))
                    .monospacedDigit()
            } label: {
                Text("Now", bundle: .module, comment: "Light Meter page, For This Photo: the row with the shutter, ISO and meter offset the camera uses now.")
            }
            ForEach(manual.meterSuggestions(for: reading)) { suggestion in
                suggestionRow(suggestion, reading: reading)
            }
        } header: {
            Text("For This Photo", bundle: .module, comment: "Light Meter page: heading over the values that would bring this photo's exposure to the meter.")
        } footer: {
            Text("Each line changes one manual value so the meter reads 0. A value this lens can't reach is shown without Use.", bundle: .module, comment: "Light Meter page: footer under the suggestions of For This Photo. Use is the button on each line.")
        }
    }

    /// One suggestion: the changed value with the others, and Use.
    ///
    /// - Parameters:
    ///   - suggestion: The suggestion.
    ///   - reading: The reading it comes from.
    private func suggestionRow(_ suggestion: MeterSuggestion, reading: MeterReading) -> some View {
        HStack {
            Text(verbatim: LightMeterText.suggestion(suggestion, reading: reading))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
            if suggestion.isReachable {
                Button {
                    Task { await model.send(.manual(.setValue(suggestion.control, suggestion.value))) }
                } label: {
                    Text("Use", bundle: .module, comment: "Light Meter page: button that sets the suggested manual value.")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(Text(verbatim: LightMeterText.use(suggestion)))
                // Voice Control also takes the visible word.
                .accessibilityInputLabels([
                    Text(verbatim: LightMeterText.use(suggestion)),
                    Text("Use", bundle: .module, comment: "Light Meter page: button that sets the suggested manual value."),
                ])
                .accessibilityIdentifier("lightMeterUse-\(suggestion.control.rawValue)")
            }
        }
    }

    // MARK: - For Another Camera

    /// Film or Sensor ISO, Calculate, the value given and the value worked out.
    ///
    /// - Parameter exposureValue: The scene's exposure value, in EV at ISO 100.
    private func anotherCameraSection(_ exposureValue: Double) -> some View {
        Section {
            Picker(selection: $calculator.choices.iso) {
                ForEach(LightMeter.otherCameraISOValues, id: \.self) { iso in
                    Text(verbatim: ControlText.value(iso, of: .iso)).tag(iso)
                }
            } label: {
                Text("Film or Sensor ISO", bundle: .module, comment: "Light Meter page, For Another Camera: picker for the ISO of the film or the other camera's sensor.")
            }
            .accessibilityIdentifier("lightMeterISO")
            Picker(selection: $calculator.choices.calculates) {
                Text(verbatim: ControlText.name(.shutter)).tag(LightMeterCalculator.Calculated.shutter)
                Text(verbatim: ControlText.name(.aperture)).tag(LightMeterCalculator.Calculated.aperture)
            } label: {
                Text("Calculate", bundle: .module, comment: "Light Meter page, For Another Camera: the choice of which value is worked out, Shutter or Aperture.")
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("lightMeterCalculate")
            switch calculator.choices.calculates {
            case .shutter:
                apertureMenu
                result(calculator.result(for: exposureValue), of: .shutter)
            case .aperture:
                shutterMenu
                result(calculator.result(for: exposureValue), of: .aperture)
            }
        } header: {
            Text("For Another Camera", bundle: .module, comment: "Light Meter page: heading over the settings worked out for another camera or a film camera from this reading.")
        }
    }

    /// The aperture given, when the shutter is worked out.
    private var apertureMenu: some View {
        Picker(selection: $calculator.choices.aperture) {
            ForEach(LightMeter.otherCameraApertureValues, id: \.self) { fNumber in
                Text(verbatim: ControlText.value(fNumber, of: .aperture)).tag(fNumber)
            }
        } label: {
            Text(verbatim: ControlText.name(.aperture))
        }
        .accessibilityIdentifier("lightMeterAperture")
    }

    /// The shutter given, when the aperture is worked out.
    private var shutterMenu: some View {
        Picker(selection: $calculator.choices.shutter) {
            ForEach(LightMeter.otherCameraShutterValues, id: \.self) { seconds in
                Text(verbatim: MeterText.shutter(seconds)).tag(seconds)
            }
        } label: {
            Text(verbatim: ControlText.name(.shutter))
        }
        .accessibilityIdentifier("lightMeterShutter")
    }

    /// The worked-out value in large type, with the exact value under the nearest third; outside
    /// the marked series, the exact value alone.
    ///
    /// - Parameters:
    ///   - result: The result.
    ///   - control: ``ManualControl/shutter`` or ``ManualControl/aperture``.
    private func result(_ result: OtherCameraResult, of control: ManualControl) -> some View {
        let exact = control == .shutter ? MeterText.exactShutter(result.exact) : MeterText.exactAperture(result.exact)
        return VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            Text(verbatim: ControlText.name(control))
                .font(.subheadline)
                .foregroundStyle(SecondaryText())
            Text(verbatim: result.nearestThird.map { MeterText.value($0, of: control) } ?? exact)
                .font(.title.weight(.semibold).monospacedDigit())
            if result.nearestThird != nil {
                Text("Nearest third of a stop. Exact: \(exact).", bundle: .module, comment: "Light Meter page, For Another Camera: under the worked-out value, which is rounded to the nearest third of a stop; then the exact value, such as 1/29.9 s or f/5.53.")
                    .font(.footnote)
                    .foregroundStyle(SecondaryText())
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lightMeterResult")
    }
}

/// The Light Meter page's sentences and the texts made from its values.
@MainActor
enum LightMeterText {
    /// "Light Meter": the Pro Tools row and the page's title.
    static var title: Text {
        Text("Light Meter", bundle: .module, comment: "Row in Pro Tools, and the title of the page it opens: a reflected-light meter that uses the camera's own exposure reading.")
    }

    /// What the meter measures and its limits (string 180). Honesty wording.
    static var whatThisMeasures: Text {
        Text("The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured.", tableName: "Honesty", bundle: .module, comment: "Light Meter page, What This Measures, and the Honesty screen's Light Meter entry. A reflected-light meter measures light coming from the subject; an incident meter measures light falling on it. Never claim more accuracy than this. Draft wording for the Honesty review (issue #184).")
    }

    /// The accuracy sentence (string 293) until device check 33 gives a measured number; then
    /// string 247 by the thresholds of the plan's 4.4.
    static var accuracy: Text {
        Text("Readings are approximate.", tableName: "Honesty", bundle: .module, comment: "Light Meter page and the Honesty screen's Light Meter entry: the accuracy sentence. No number until the readings are checked against a reference meter. Draft wording for the Honesty review (issue #184).")
    }

    /// "Too dark to meter" (string 182). Honesty wording.
    static var tooDark: Text {
        Text("Too dark to meter", tableName: "Honesty", bundle: .module, comment: "Light Meter page, in place of the exposure value: the camera is at its brightest exposure and the scene is darker still, so there is no reading. Draft wording for the Honesty review (issue #184).")
    }

    /// "Too bright to meter" (string 182). Honesty wording.
    static var tooBright: Text {
        Text("Too bright to meter", tableName: "Honesty", bundle: .module, comment: "Light Meter page, in place of the exposure value: the camera is at its darkest exposure and the scene is brighter still, so there is no reading. Draft wording for the Honesty review (issue #184).")
    }

    /// Why there is no number out of range (string 182). Honesty wording.
    static var endOfRange: Text {
        Text("The meter is at the end of its range, so no value is shown.", tableName: "Honesty", bundle: .module, comment: "Light Meter page, under Too dark to meter or Too bright to meter. Draft wording for the Honesty review (issue #184).")
    }

    /// The values the camera uses now: "1/250 s · ISO 400 · +1.3".
    ///
    /// - Parameter reading: The reading.
    static func now(_ reading: MeterReading) -> String {
        let shutter = MeterText.shutter(reading.shutter)
        let iso = ControlText.value(reading.iso, of: .iso)
        let offset = MeterText.number(reading.offset)
        return String(localized: "\(shutter) · ISO \(iso) · \(offset)", bundle: .module, comment: "Light Meter page, For This Photo, the Now row: the shutter time, the ISO and how far the exposure is from the meter in stops, such as 1/250 s · ISO 400 · +1.3.")
    }

    /// A suggestion's line: the changed value first, with the value kept, such as "1/640 s at
    /// ISO 400" or "ISO 160 at 1/250 s".
    ///
    /// - Parameters:
    ///   - suggestion: The suggestion.
    ///   - reading: The reading it comes from.
    static func suggestion(_ suggestion: MeterSuggestion, reading: MeterReading) -> String {
        let shutter = MeterText.shutter(reading.shutter)
        let iso = ControlText.value(reading.iso, of: .iso)
        switch suggestion.control {
        case .shutter:
            let value = MeterText.shutter(suggestion.value)
            return String(localized: "\(value) at ISO \(iso)", bundle: .module, comment: "Light Meter page, For This Photo: a suggested shutter time, with the ISO kept, such as 1/640 s at ISO 400.")
        case .iso:
            let value = ControlText.value(suggestion.value, of: .iso)
            return String(localized: "ISO \(value) at \(shutter)", bundle: .module, comment: "Light Meter page, For This Photo: a suggested ISO, with the shutter time kept, such as ISO 160 at 1/250 s.")
        default:
            let value = ControlText.value(suggestion.value, of: .aperture)
            return String(localized: "\(value) at \(shutter) · ISO \(iso)", bundle: .module, comment: "Light Meter page, For This Photo: a suggested aperture, with the shutter time and ISO kept, such as f/2.8 at 1/250 s · ISO 400.")
        }
    }

    /// Use's VoiceOver name, with the value spoken in full: "Use 1/640 second".
    ///
    /// - Parameter suggestion: The suggestion.
    static func use(_ suggestion: MeterSuggestion) -> String {
        let value = MeterText.spokenValue(suggestion.value, of: suggestion.control)
        return String(localized: "Use \(value)", bundle: .module, comment: "VoiceOver name of a Use button on the Light Meter page: sets the suggested value, spoken in full, such as Use 1/640 second or Use ISO 160.")
    }
}

/// Makes the live viewfinder from the camera's preview source, for the Light Meter page's
/// picture (issue #184). ``CameraScreen`` provides its own viewfinder here.
struct LivePicture {
    /// Makes the viewfinder.
    let make: (any CameraPreviewSource) -> AnyView

    /// Creates the viewfinder maker.
    ///
    /// - Parameter make: Makes the viewfinder.
    init(make: @escaping (any CameraPreviewSource) -> AnyView) {
        self.make = make
    }
}

extension EnvironmentValues {
    /// The camera screen's live viewfinder, for the Light Meter page; `nil` elsewhere.
    @Entry var livePicture: LivePicture?
}

/// The outline of the metered area over the Light Meter page's picture (`MeteredArea`): the
/// picture's edge for Whole Frame, or a square at the point the camera meters. The square shows
/// where, not how large: iOS does not report the size of its default region, and Spot, the
/// smallest region the lens allows, is drawn smaller than Center only to tell them apart.
struct MeteredAreaOutline: View {
    /// Where the camera meters, or `nil` before the lens is known.
    let area: MeteredArea?

    /// Creates the outline.
    ///
    /// - Parameter area: Where the camera meters, or `nil` before the lens is known.
    init(area: MeteredArea?) {
        self.area = area
    }

    /// The square's side as a share of the picture's shorter side.
    static func side(isSmallest: Bool) -> CGFloat { isSmallest ? 0.12 : 0.24 }

    /// The outline, white with a dark edge so it shows on any scene.
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            switch area {
            case .wholeFrame:
                Rectangle()
                    .strokeBorder(NopeColor.pictureGuide, lineWidth: NopeSize.quietOutline)
                    .padding(NopeSpace.xs)
            case .region(let point, let isSmallest):
                let side = min(size.width, size.height) * Self.side(isSmallest: isSmallest)
                Rectangle()
                    .stroke(NopeColor.pictureGuide, lineWidth: NopeSize.quietOutline)
                    .frame(width: side, height: side)
                    .position(x: point.x * size.width, y: point.y * size.height)
            case nil:
                EmptyView()
            }
        }
        .shadow(color: NopeColor.pictureGuideEdge.opacity(0.7), radius: 1)
        .allowsHitTesting(false)
    }
}
