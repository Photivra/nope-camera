import Foundation
import Observation

/// The Light Meter's arithmetic (issue #184; `docs/design/release-1.1.md`, section 36): the
/// scene's exposure value from the camera's own exposure reading, the suggestions that bring the
/// meter to 0, and the settings for another camera.
///
/// Stability: stable since 1.2.
///
/// It adds no measurement of its own. The camera already reports the exposure it uses and how far
/// that is from its meter (``ExposureReading/exposureOffset``, `AVCaptureDevice.exposureTargetOffset`);
/// the rest is the exposure equation photographers use for exposure values. No calibration
/// constant is applied and no standard's accuracy is claimed:
///
/// EV at ISO 100 = log2(N² / t) − log2(ISO / 100) + offset + bias
///
/// where N is the f-number, t the exposure time in seconds and bias the exposure compensation the
/// camera applies. The bias is added because the camera measures the offset from its target, and
/// the target includes the bias (`AVCaptureDevice.exposureTargetBias`: "the bias to be applied to
/// the target exposure value"); without it, compensation would move the scene's reading.
///
/// Honesty: the reading is only as good as the camera's meter. It assumes an average scene, is not
/// an incident meter, and is not calibrated against a reference by Apple or by the project; the
/// interface says so (``ManualControlsModel/meterReading``). Nothing is written to a photo.
public enum LightMeter {
    /// The ISO the exposure value is given at: 100, as light meters state EV.
    public static let referenceISO = 100.0

    /// How close to 0 the offset is when the exposure matches the meter, in EV: a sixth of a
    /// stop, half of the third-stop step the controls use, so a value that rounds to 0 matches.
    public static let matchTolerance = 1.0 / 6.0

    /// How far the meter scale reaches either way, in EV: −3 to +3 (section 36.2).
    public static let scaleLimit = 3.0

    /// How close to an end of the lens's range ISO or the shutter is when it counts as at that
    /// end, in EV: a sixth of a stop.
    static let rangeEndTolerance = 1.0 / 6.0

    /// The film or sensor ISO values For Another Camera offers: 25 to 6400 in thirds of a stop.
    public static let otherCameraISOValues: [Double] = ControlScale.nominalISOValues.filter { (25...6400).contains($0) }

    /// The one-third-stop f-numbers marked on lenses, f/1 to f/32, as For Another Camera offers
    /// them. The marked numbers are rounded values of √2 raised to thirds of a stop.
    public static let otherCameraApertureValues: [Double] = [
        1, 1.1, 1.2, 1.4, 1.6, 1.8, 2, 2.2, 2.5, 2.8, 3.2, 3.5, 4, 4.5, 5, 5.6, 6.3, 7.1, 8, 9, 10, 11, 13, 14, 16, 18,
        20, 22, 25, 29, 32,
    ]

    /// The shutter times For Another Camera offers, in seconds: 1/8000 s to 30 s in thirds.
    public static let otherCameraShutterValues: [Double] =
        ControlScale.nominalShutterValues.filter { $0 >= 1.0 / 8000 - 1e-9 && $0 <= 30 }.sorted()

    // MARK: - The equation

    /// The scene's exposure value at ISO 100.
    ///
    /// - Parameters:
    ///   - iso: The ISO in use.
    ///   - shutter: The exposure time in use, in seconds.
    ///   - aperture: The f-number in use.
    ///   - offset: How far the exposure is from the meter, in EV (negative: darker).
    ///   - bias: The exposure compensation the camera applies, in EV. Defaults to 0.
    /// - Returns: The exposure value, in EV at ISO 100.
    public static func exposureValue(iso: Double, shutter: Double, aperture: Double, offset: Double, bias: Double = 0)
        -> Double
    {
        log2(aperture * aperture / shutter) - log2(iso / referenceISO) + offset + bias
    }

    /// The exposure time that gives an exposure value at an ISO and f-number.
    ///
    /// - Parameters:
    ///   - exposureValue: The scene's exposure value, in EV at ISO 100.
    ///   - iso: The ISO.
    ///   - aperture: The f-number.
    /// - Returns: The exposure time, in seconds.
    public static func shutter(forExposureValue exposureValue: Double, iso: Double, aperture: Double) -> Double {
        aperture * aperture / pow(2, exposureValue + log2(iso / referenceISO))
    }

    /// The f-number that gives an exposure value at an ISO and exposure time.
    ///
    /// - Parameters:
    ///   - exposureValue: The scene's exposure value, in EV at ISO 100.
    ///   - iso: The ISO.
    ///   - shutter: The exposure time, in seconds.
    /// - Returns: The f-number.
    public static func aperture(forExposureValue exposureValue: Double, iso: Double, shutter: Double) -> Double {
        sqrt(shutter * pow(2, exposureValue + log2(iso / referenceISO)))
    }

    /// The ISO that gives an exposure value at an f-number and exposure time (issue #256): the
    /// exposure equation solved for ISO, ISO = 100 × N² ÷ (t × 2^EV).
    ///
    /// - Parameters:
    ///   - exposureValue: The scene's exposure value, in EV at ISO 100.
    ///   - aperture: The f-number.
    ///   - shutter: The exposure time, in seconds.
    /// - Returns: The ISO.
    public static func iso(forExposureValue exposureValue: Double, aperture: Double, shutter: Double) -> Double {
        referenceISO * aperture * aperture / (shutter * pow(2, exposureValue))
    }

    /// The marked value nearest to a value, in stops: the nearest third of a stop when the values
    /// are a third-stop series.
    ///
    /// - Parameters:
    ///   - value: Any positive value.
    ///   - series: Marked values, all positive; not empty.
    /// - Returns: The nearest marked value.
    public static func nearest(to value: Double, in series: [Double]) -> Double {
        var nearest = series[0]
        for marked in series where abs(log2(marked / value)) < abs(log2(nearest / value)) {
            nearest = marked
        }
        return nearest
    }

    /// Whether an offset counts as matching the meter (``matchTolerance``).
    ///
    /// - Parameter offset: The offset, in EV.
    public static func matches(_ offset: Double) -> Bool {
        abs(offset) < matchTolerance
    }

    /// Where the meter scale's marker stands: the offset held within ±``scaleLimit``.
    ///
    /// - Parameter offset: The offset, in EV.
    /// - Returns: The marker's position, in EV, from −3 to +3.
    public static func scalePosition(of offset: Double) -> Double {
        min(max(offset, -scaleLimit), scaleLimit)
    }

    /// Whether an offset is beyond the scale's ends, so the marker stops at the end and the number
    /// keeps counting.
    ///
    /// - Parameter offset: The offset, in EV.
    public static func isBeyondScale(_ offset: Double) -> Bool {
        abs(offset) > scaleLimit
    }

    // MARK: - A reading

    /// The Light Meter's reading from one of the camera's exposure readings on a lens.
    ///
    /// - Parameters:
    ///   - reading: The camera's reading.
    ///   - lens: The lens it was taken through, for the ends of its ISO and shutter ranges.
    ///   - bias: The exposure compensation the camera applies, in EV.
    ///   - autoExposes: Whether the camera's auto exposure sets the exposure, so its longest
    ///     shutter (``ExposureReading/longestAutoShutter``) is the dark end. Defaults to `false`.
    /// - Returns: The reading, or `nil` when a value of the camera's reading isn't positive.
    public static func reading(
        from reading: ExposureReading, lens: Lens, bias: Double, autoExposes: Bool = false
    ) -> MeterReading? {
        guard reading.iso > 0, reading.exposureDuration > 0, reading.aperture > 0 else { return nil }
        return MeterReading(
            iso: reading.iso, shutter: reading.exposureDuration, aperture: reading.aperture,
            offset: reading.exposureOffset, bias: bias, range: range(of: reading, lens: lens, autoExposes: autoExposes))
    }

    /// Whether the camera is at an end of its range with the meter beyond it (section 36.3, "Out
    /// of range"): ISO and the shutter both at the lens's highest (or lowest) values and the
    /// offset still more than ``matchTolerance`` darker (or brighter). Then the camera can't
    /// reach the meter, and its offset is no reading of the scene.
    ///
    /// While auto exposure sets the exposure, its longest shutter is the dark end when the camera
    /// reports one shorter than the lens's: auto exposure raises ISO rather than go past it
    /// (`AVCaptureDevice.activeMaxExposureDuration`).
    ///
    /// - Parameters:
    ///   - reading: The camera's reading.
    ///   - lens: The lens.
    ///   - autoExposes: Whether the camera's auto exposure sets the exposure.
    /// - Returns: The range.
    static func range(of reading: ExposureReading, lens: Lens, autoExposes: Bool = false) -> MeterReading.Range {
        guard let isoRange = lens.isoRange, let shutterRange = lens.exposureDurationRange else { return .within }
        let margin = pow(2, rangeEndTolerance)
        let autoLongest = autoExposes ? reading.longestAutoShutter : nil
        let longest = min(shutterRange.upperBound, autoLongest ?? shutterRange.upperBound)
        let atTop = reading.iso * margin >= isoRange.upperBound && reading.exposureDuration * margin >= longest
        let atBottom =
            reading.iso <= isoRange.lowerBound * margin && reading.exposureDuration <= shutterRange.lowerBound * margin
        if atTop, reading.exposureOffset <= -matchTolerance { return .tooDark }
        if atBottom, reading.exposureOffset >= matchTolerance { return .tooBright }
        return .within
    }

    /// The exposure compensation the camera applies with some settings on a lens: what the
    /// settings send (``DeviceControls``), which drops it when ISO and the shutter are both set.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - lens: The lens.
    /// - Returns: The bias, in EV.
    static func appliedBias(_ settings: ManualSettings, lens: Lens) -> Double {
        switch DeviceControls(settings: settings, lens: lens).exposure {
        case .automatic(let compensation), .custom(_, _, _, let compensation):
            compensation
        case .locked:
            // A lock keeps the bias set before it, which is the person's compensation.
            lens.manualControls.exposureCompensationRange.map { settings.exposureCompensation.limited(to: $0) } ?? 0
        }
    }

    // MARK: - For This Photo

    /// The suggestions for this photo (section 36.3): for each value the person set by hand
    /// (shutter, ISO, then aperture), the value that brings the meter to 0 when only it changes.
    ///
    /// Each is the control's nearest step on the lens when the lens can reach it (within
    /// ``rangeEndTolerance`` of its range); otherwise the nearest marked third of a stop, which
    /// the interface shows without Use. None when the reading is out of range.
    ///
    /// - Parameters:
    ///   - reading: The Light Meter's reading.
    ///   - settings: The person's settings.
    ///   - lens: The lens.
    /// - Returns: The suggestions, in the order shutter, ISO, aperture.
    public static func suggestions(for reading: MeterReading, settings: ManualSettings, lens: Lens) -> [MeterSuggestion] {
        guard reading.range == .within else { return [] }
        var suggestions: [MeterSuggestion] = []
        // The offset is measured against the biased target, so the change that brings the meter
        // to 0 is the offset alone.
        let factor = pow(2, -reading.offset)
        if settings.shutter != nil {
            suggestions.append(
                suggestion(.shutter, needed: reading.shutter * factor, lens: lens, series: ControlScale.nominalShutterValues))
        }
        if settings.iso != nil {
            suggestions.append(
                suggestion(.iso, needed: reading.iso * factor, lens: lens, series: ControlScale.nominalISOValues))
        }
        if settings.aperture != nil, lens.aperture?.isVariable == true {
            // An f-number changes by √2 per stop.
            suggestions.append(
                suggestion(.aperture, needed: reading.aperture / sqrt(factor), lens: lens, series: otherCameraApertureValues))
        }
        return suggestions
    }

    /// One suggestion.
    ///
    /// - Parameters:
    ///   - control: The control it changes.
    ///   - needed: The exact value that brings the meter to 0.
    ///   - lens: The lens.
    ///   - series: The marked values to show when the lens can't reach it.
    /// - Returns: The suggestion.
    private static func suggestion(_ control: ManualControl, needed: Double, lens: Lens, series: [Double])
        -> MeterSuggestion
    {
        guard let scale = ControlScale.scale(for: control, on: lens) else {
            return MeterSuggestion(control: control, value: nearest(to: needed, in: series), isReachable: false)
        }
        // An f-number covers half as many stops as its ratio.
        let stops = control == .aperture ? 2.0 : 1.0
        let margin = pow(2, rangeEndTolerance / stops)
        let reachable = needed * margin >= scale.range.lowerBound && needed <= scale.range.upperBound * margin
        guard reachable else {
            return MeterSuggestion(control: control, value: nearest(to: needed, in: series), isReachable: false)
        }
        return MeterSuggestion(control: control, value: scale.values[scale.nearestIndex(to: needed)], isReachable: true)
    }

    // MARK: - For Another Camera

    /// The value For Another Camera works out from the reading and the person's other two values:
    /// the shutter from the ISO and the aperture, the aperture from the ISO and the shutter, or
    /// the ISO from the aperture and the shutter (issue #256).
    ///
    /// - Parameters:
    ///   - exposureValue: The scene's exposure value, in EV at ISO 100.
    ///   - calculator: The values given, and which value is worked out.
    /// - Returns: The worked-out value.
    public static func otherCamera(exposureValue: Double, calculator: LightMeterCalculator.Choices) -> OtherCameraResult {
        switch calculator.calculates {
        case .shutter:
            let exact = shutter(forExposureValue: exposureValue, iso: calculator.iso, aperture: calculator.aperture)
            return OtherCameraResult(exact: exact, series: otherCameraShutterValues, stopsPerRatio: 1)
        case .aperture:
            let exact = aperture(forExposureValue: exposureValue, iso: calculator.iso, shutter: calculator.shutter)
            return OtherCameraResult(exact: exact, series: otherCameraApertureValues, stopsPerRatio: 2)
        case .iso:
            let exact = iso(forExposureValue: exposureValue, aperture: calculator.aperture, shutter: calculator.shutter)
            return OtherCameraResult(exact: exact, series: otherCameraISOValues, stopsPerRatio: 1)
        }
    }
}

/// Where the camera meters, for the outline over the Light Meter page's live picture (issue
/// #184; `docs/design/release-1.1.md`, 36.3).
///
/// Stability: stable since 1.2.
///
/// It says where, not how large: iOS does not report the size of its default metering region,
/// and the spot is the smallest region the lens allows, not a one-degree spot (36.1).
public enum MeteredArea: Equatable, Sendable {
    /// The whole frame (Metering: Whole Frame).
    case wholeFrame
    /// A region at a point of the picture, 0 to 1 across and down as drawn: the center for
    /// Center, the tapped point while auto exposure follows a tap, and for Spot the tapped point
    /// or the center (issue #243). `isSmallest` is `true` for Spot.
    case region(at: FramePoint, isSmallest: Bool)
}

/// The Light Meter's reading (issue #184): the exposure the camera used, its offset from the
/// meter, and the scene's exposure value worked out from them (``LightMeter``).
///
/// Stability: stable since 1.2.
public struct MeterReading: Equatable, Sendable {
    /// Whether the reading is within the camera's range.
    public enum Range: Equatable, Sendable {
        /// Within the range: the exposure value is known.
        case within
        /// The camera is at its brightest exposure and the scene is darker still: "Too dark to
        /// meter".
        case tooDark
        /// The camera is at its darkest exposure and the scene is brighter still: "Too bright to
        /// meter".
        case tooBright
    }

    /// The ISO the camera used.
    public let iso: Double

    /// The exposure time the camera used, in seconds.
    public let shutter: Double

    /// The f-number the camera used.
    public let aperture: Double

    /// How far that exposure is from the meter, in EV (negative: darker).
    public let offset: Double

    /// The exposure compensation the camera applied, in EV.
    public let bias: Double

    /// Whether the reading is within the camera's range.
    public let range: Range

    /// Creates a reading.
    ///
    /// - Parameters:
    ///   - iso: The ISO the camera used.
    ///   - shutter: The exposure time, in seconds.
    ///   - aperture: The f-number.
    ///   - offset: The offset from the meter, in EV.
    ///   - bias: The exposure compensation applied, in EV.
    ///   - range: Whether the reading is within the camera's range.
    public init(iso: Double, shutter: Double, aperture: Double, offset: Double, bias: Double, range: Range) {
        self.iso = iso
        self.shutter = shutter
        self.aperture = aperture
        self.offset = offset
        self.bias = bias
        self.range = range
    }

    /// The scene's exposure value at ISO 100, or `nil` when the reading is out of range.
    public var exposureValue: Double? {
        guard range == .within else { return nil }
        return LightMeter.exposureValue(iso: iso, shutter: shutter, aperture: aperture, offset: offset, bias: bias)
    }
}

/// A value that brings the meter to 0 when only it changes (section 36.3, For This Photo).
///
/// Stability: stable since 1.2.
public struct MeterSuggestion: Equatable, Sendable, Identifiable {
    /// The control it changes: ``ManualControl/shutter``, ``ManualControl/iso`` or
    /// ``ManualControl/aperture``.
    public let control: ManualControl

    /// The value, in the control's unit: the step Use sets, or, when the lens can't reach it, the
    /// nearest marked third of a stop.
    public let value: Double

    /// Whether the lens can set it, so the interface offers Use.
    public let isReachable: Bool

    /// Creates a suggestion.
    ///
    /// - Parameters:
    ///   - control: The control it changes.
    ///   - value: The value, in the control's unit.
    ///   - isReachable: Whether the lens can set it.
    public init(control: ManualControl, value: Double, isReachable: Bool) {
        self.control = control
        self.value = value
        self.isReachable = isReachable
    }

    /// The control: one suggestion per control.
    public var id: ManualControl { control }
}

/// The value For Another Camera works out (section 36.5).
///
/// Stability: stable since 1.2.
public struct OtherCameraResult: Equatable, Sendable {
    /// The exact value: seconds, an f-number or an ISO.
    public let exact: Double

    /// The nearest marked third of a stop, or `nil` when the exact value is outside the series
    /// (30 s to 1/8000 s, f/1 to f/32, or ISO 25 to 6400), where only the exact value is shown.
    public let nearestThird: Double?

    /// Works out the nearest third.
    ///
    /// - Parameters:
    ///   - exact: The exact value.
    ///   - series: The marked values, smallest first.
    ///   - stopsPerRatio: How many stops a doubling of the value is: 1 for time and ISO, 2 for an
    ///     f-number.
    init(exact: Double, series: [Double], stopsPerRatio: Double) {
        self.exact = exact
        let margin = pow(2, LightMeter.matchTolerance / stopsPerRatio)
        let first = series[0]
        let last = series[series.count - 1]
        nearestThird = exact * margin >= first && exact <= last * margin ? LightMeter.nearest(to: exact, in: series) : nil
    }
}

/// The choices of For Another Camera (section 36.5): the film or sensor ISO, the aperture and the
/// shutter, of which two are given, and which value is worked out (issue #256). Kept for the session only, as the design asks: never stored, so a
/// new launch starts again at ISO 100, f/8 and Shutter worked out.
///
/// Stability: stable since 1.2.
@MainActor
@Observable
public final class LightMeterCalculator {
    /// Which value For Another Camera works out.
    public enum Calculated: String, CaseIterable, Sendable {
        /// The shutter, from the ISO and the aperture.
        case shutter
        /// The aperture, from the ISO and the shutter.
        case aperture
        /// The ISO, from the aperture and the shutter (issue #256).
        case iso
    }

    /// The choices, as one value.
    public struct Choices: Equatable, Sendable {
        /// The film or sensor ISO given, used when the shutter or the aperture is worked out.
        public var iso: Double
        /// The f-number given, used when the shutter or the ISO is worked out.
        public var aperture: Double
        /// The exposure time given, in seconds, used when the aperture or the ISO is worked out.
        public var shutter: Double
        /// Which value is worked out.
        public var calculates: Calculated

        /// Creates the choices.
        ///
        /// - Parameters:
        ///   - iso: The film or sensor ISO.
        ///   - aperture: The f-number given.
        ///   - shutter: The exposure time given, in seconds.
        ///   - calculates: Which value is worked out.
        init(iso: Double, aperture: Double, shutter: Double, calculates: Calculated) {
            self.iso = iso
            self.aperture = aperture
            self.shutter = shutter
            self.calculates = calculates
        }

        /// The start of a session: ISO 100, f/8, 1/125 s and Shutter worked out.
        public static let start = Choices(iso: 100, aperture: 8, shutter: 1.0 / 125, calculates: .shutter)
    }

    /// The session's calculator, which the Light Meter page uses each time it opens.
    public static let session = LightMeterCalculator()

    /// The choices.
    public var choices = Choices.start

    /// Creates a calculator at ``Choices/start``.
    public init() {}

    /// The worked-out value for a reading.
    ///
    /// - Parameter exposureValue: The scene's exposure value, in EV at ISO 100.
    /// - Returns: The result.
    public func result(for exposureValue: Double) -> OtherCameraResult {
        LightMeter.otherCamera(exposureValue: exposureValue, calculator: choices)
    }
}

extension ManualControlsModel {
    /// The Light Meter's reading from the camera's latest reading (issue #184), or `nil` before
    /// the first reading, while manual controls are off, or before the lens is known.
    public var meterReading: MeterReading? {
        guard let reading, let lens else { return nil }
        // Continuous auto exposure only: a lock at a point (AE/AF lock) holds the exposure, as the
        // exposure lock does, so the lens's end stays the dark end.
        let controls = DeviceControls(settings: settings, lens: lens, assist: assist)
        let locksAtPoint = controls.pointOfInterest.map { $0.exposes && $0.locks } ?? false
        let autoExposes: Bool
        if case .automatic = controls.exposure {
            autoExposes = !locksAtPoint
        } else {
            autoExposes = false
        }
        return LightMeter.reading(
            from: reading, lens: lens, bias: LightMeter.appliedBias(settings, lens: lens), autoExposes: autoExposes)
    }

    /// Whether the meter scale shows under the readouts (section 36.2): manual controls are on,
    /// the shutter or ISO is set by hand, and the camera has reported a reading. In full auto the
    /// camera already exposes to the meter.
    public var showsMeterScale: Bool {
        isEnabled && (settings.iso != nil || settings.shutter != nil) && reading != nil
    }

    /// The suggestions for this photo from a reading (``LightMeter/suggestions(for:settings:lens:)``),
    /// or none before the lens is known.
    ///
    /// - Parameter reading: The reading, live or held.
    /// - Returns: The suggestions.
    public func meterSuggestions(for reading: MeterReading) -> [MeterSuggestion] {
        guard let lens else { return [] }
        return LightMeter.suggestions(for: reading, settings: settings, lens: lens)
    }

    /// Where the camera meters now (``MeteredArea``), by the same rule the hardware follows
    /// (``DeviceControls/init(settings:lens:assist:)``): in Spot, the smallest region at the
    /// tapped point (``DeviceControls/meteringSpot``), or in the middle; in Whole Frame, the whole
    /// frame, also after a tap (issue #307); in Center, a tapped point that auto exposure follows
    /// (``DeviceControls/exposurePoint``), or the middle. `nil` before the lens is known.
    public var meteredArea: MeteredArea? {
        guard let lens else { return nil }
        let controls = DeviceControls(settings: settings, lens: lens, assist: assist)
        switch controls.metering {
        case .spot:
            return .region(at: meteringSpotPoint ?? .center, isSmallest: true)
        case .wholeFrame:
            return .wholeFrame
        case .center:
            let tapped = controls.exposurePoint == nil ? nil : focusTarget?.viewfinderPoint
            return .region(at: tapped ?? .center, isSmallest: false)
        }
    }

    /// Where Spot meters, as drawn in the picture: the tapped point while Metering is Spot on a
    /// lens with an exposure point (``DeviceControls/meteringSpot``), or `nil` for the middle
    /// and outside Spot (issue #243).
    public var meteringSpotPoint: FramePoint? {
        guard let lens, let focusTarget,
            DeviceControls(settings: settings, lens: lens, assist: assist).meteringSpot != nil
        else { return nil }
        return focusTarget.viewfinderPoint
    }

    /// Whether a tap on the Light Meter's picture moves the metering spot now (issue #243;
    /// design 20): Metering is Spot and the lens offers it with an exposure point, and exposure
    /// isn't locked, by AE-L or by AE/AF lock at a point. With manual controls on or off: in full
    /// auto Metering is Spot only while the Light Meter is open (``lightMeterMetering``; issue
    /// #245, owner decision of 2026-12-09). An interface takes taps on the picture, and offers
    /// the spot as an adjustable element, only while this is `true` and no reading is held.
    public var canMoveMeteringSpot: Bool {
        settings.metering == .spot && capabilities.meteringModes.contains(.spot)
            && capabilities.supportsExposurePoint && !settings.exposureLocked && focusTarget?.isLocked != true
    }
}

/// The nine places of the metering spot that VoiceOver, Voice Control's increment and decrement,
/// Switch Control and a keyboard move it through on the Light Meter's picture (issue #243;
/// design 20, "Accessibility"): the middles of the picture's thirds, in reading order. They are
/// positions in the picture, left to right in every language, not reading directions.
///
/// Stability: stable since 1.2.
public enum MeteringSpotPlace: Int, CaseIterable, Equatable, Sendable {
    /// The top-left third.
    case topLeft
    /// The top middle third.
    case top
    /// The top-right third.
    case topRight
    /// The left middle third.
    case left
    /// The middle.
    case center
    /// The right middle third.
    case right
    /// The bottom-left third.
    case bottomLeft
    /// The bottom middle third.
    case bottom
    /// The bottom-right third.
    case bottomRight

    /// The place's point: the middle of its third of the picture, 1/6, 1/2 or 5/6 across and
    /// down.
    public var point: FramePoint {
        FramePoint(x: Self.middles[rawValue % 3], y: Self.middles[rawValue / 3])
    }

    /// The middles of the three thirds along a side.
    private static let middles = [1.0 / 6, 0.5, 5.0 / 6]

    /// The place nearest to a point, by the third it falls in: a point placed by touch is spoken
    /// as this place. A point on the line between two thirds counts in the later one.
    ///
    /// - Parameter point: A point in the picture.
    /// - Returns: The place.
    public static func nearest(to point: FramePoint) -> MeteringSpotPlace {
        let column = min(Int(point.x * 3), 2)
        let row = min(Int(point.y * 3), 2)
        return allCases[row * 3 + column]
    }

    /// The place a number of steps on in reading order, stopping at the first and the last:
    /// increment is one step on, decrement one step back.
    ///
    /// - Parameter steps: How many places on, negative for back.
    /// - Returns: The place.
    public func stepped(by steps: Int) -> MeteringSpotPlace {
        let index = min(max(rawValue + steps, 0), Self.allCases.count - 1)
        return Self.allCases[index]
    }
}
