import Foundation
import Testing

@testable import NopeCore

/// The Light Meter's arithmetic (issue #184; `docs/design/release-1.1.md`, section 36) against a
/// table of known exposures, its out-of-range rule, its suggestions and For Another Camera.
@MainActor
struct LightMeterTests {
    typealias Fixtures = ManualFixtures

    /// A reading on the fixtures' wide lens.
    static func reading(iso: Double = 400, shutter: Double = 1.0 / 250, offset: Double = 0, aperture: Double = 1.5)
        -> ExposureReading
    {
        ExposureReading(
            iso: iso, exposureDuration: shutter, exposureOffset: offset, lensPosition: 0.5, aperture: aperture,
            whiteBalance: nil)
    }

    // MARK: - The equation

    /// Known exposures: (ISO, f-number, seconds, EV at ISO 100). The sunny 16 rule gives EV 15 at
    /// ISO 100, f/16 and 1/125 s; the marked values are rounded, so EV is within
    /// ``markedRounding`` of the nominal number.
    static let knownExposures: [(iso: Double, aperture: Double, shutter: Double, exposureValue: Double)] = [
        (100, 16, 1.0 / 125, 15),
        (100, 1, 1, 0),
        (100, 1.4, 1, 1),
        (100, 2, 1, 2),
        (400, 8, 1.0 / 125, 11),
        (3200, 2, 1.0 / 30, 2),
        (25, 5.6, 1.0 / 60, 13),
        (100, 2.8, 2, 2),
    ]

    /// How far the marked values' rounding moves an exposure value, in EV: at most an eighth of
    /// a stop for these values (f/5.6 is 2^2.5 = 5.66; 1/30 s stands for 1/32 s).
    static let markedRounding = 0.13

    @Test("ISO 100, f/16, 1/125 s is EV 15, and the other known exposures")
    func knownExposureValues() {
        for exposure in Self.knownExposures {
            let value = LightMeter.exposureValue(
                iso: exposure.iso, shutter: exposure.shutter, aperture: exposure.aperture, offset: 0)
            #expect(abs(value - exposure.exposureValue) < Self.markedRounding, "\(exposure)")
        }
    }

    @Test("The offset and the bias add to the exposure value")
    func offsetAndBias() {
        let base = LightMeter.exposureValue(iso: 100, shutter: 1.0 / 125, aperture: 16, offset: 0)
        #expect(abs(LightMeter.exposureValue(iso: 100, shutter: 1.0 / 125, aperture: 16, offset: 1) - (base + 1)) < 1e-9)
        #expect(abs(LightMeter.exposureValue(iso: 100, shutter: 1.0 / 125, aperture: 16, offset: -0.7) - (base - 0.7)) < 1e-9)
        #expect(
            abs(LightMeter.exposureValue(iso: 100, shutter: 1.0 / 125, aperture: 16, offset: -1, bias: 1) - base) < 1e-9)
    }

    @Test("A third-stop series of exposures gives values a third of a stop apart")
    func thirdStopSeries() {
        let values = [100.0, 125, 160, 200, 250, 320, 400].map {
            LightMeter.exposureValue(iso: $0, shutter: 1.0 / 125, aperture: 8, offset: 0)
        }
        for (first, second) in zip(values, values.dropFirst()) {
            #expect(abs(first - second - 1.0 / 3) < 0.04)
        }
    }

    @Test("The shutter and the aperture worked out give back the exposure value")
    func inverseEquations() {
        for exposure in Self.knownExposures {
            let shutter = LightMeter.shutter(
                forExposureValue: exposure.exposureValue, iso: exposure.iso, aperture: exposure.aperture)
            let aperture = LightMeter.aperture(
                forExposureValue: exposure.exposureValue, iso: exposure.iso, shutter: exposure.shutter)
            #expect(abs(log2(shutter / exposure.shutter)) < Self.markedRounding, "\(exposure)")
            #expect(abs(2 * log2(aperture / exposure.aperture)) < Self.markedRounding, "\(exposure)")
        }
    }

    @Test("The ISO worked out gives back the exposure value, and the sunny 16 rule gives ISO 100")
    func isoEquation() {
        // EV 15, f/16, 1/125 s: 100 × 256 ÷ (0.008 × 32,768) = 97.7, ISO 100 within the rounding
        // of the marked 1/125 s, which stands for 1/128 s.
        let sunny = LightMeter.iso(forExposureValue: 15, aperture: 16, shutter: 1.0 / 125)
        #expect(abs(sunny - 97.65625) < 1e-9)
        #expect(LightMeter.nearest(to: sunny, in: LightMeter.otherCameraISOValues) == 100)
        for exposure in Self.knownExposures {
            let iso = LightMeter.iso(
                forExposureValue: exposure.exposureValue, aperture: exposure.aperture, shutter: exposure.shutter)
            #expect(abs(log2(iso / exposure.iso)) < Self.markedRounding, "\(exposure)")
            // The round trip: the ISO worked out, with the same aperture and shutter, is the
            // scene's exposure value exactly.
            let back = LightMeter.exposureValue(iso: iso, shutter: exposure.shutter, aperture: exposure.aperture, offset: 0)
            #expect(abs(back - exposure.exposureValue) < 1e-9, "\(exposure)")
            // And the two existing rearrangements give back the given aperture and shutter at it.
            let shutter = LightMeter.shutter(forExposureValue: exposure.exposureValue, iso: iso, aperture: exposure.aperture)
            let aperture = LightMeter.aperture(forExposureValue: exposure.exposureValue, iso: iso, shutter: exposure.shutter)
            #expect(abs(shutter / exposure.shutter - 1) < 1e-9, "\(exposure)")
            #expect(abs(aperture / exposure.aperture - 1) < 1e-9, "\(exposure)")
        }
    }

    @Test("Rounding to the nearest third of a stop")
    func nearestThird() {
        #expect(LightMeter.nearest(to: 1 / 29.9, in: LightMeter.otherCameraShutterValues) == 1.0 / 30)
        #expect(LightMeter.nearest(to: 1 / 615.6, in: LightMeter.otherCameraShutterValues) == 1.0 / 640)
        // Halfway in stops between 1/30 and 1/40 is 1/34.6: 1/35 is nearer 1/40.
        #expect(LightMeter.nearest(to: 1.0 / 35, in: LightMeter.otherCameraShutterValues) == 1.0 / 40)
        #expect(LightMeter.nearest(to: 1.0 / 34, in: LightMeter.otherCameraShutterValues) == 1.0 / 30)
        #expect(LightMeter.nearest(to: 162, in: LightMeter.otherCameraISOValues) == 160)
        #expect(LightMeter.nearest(to: 5.53, in: LightMeter.otherCameraApertureValues) == 5.6)
        #expect(LightMeter.nearest(to: 100, in: LightMeter.otherCameraApertureValues) == 32)
    }

    @Test("For Another Camera offers ISO 25 to 6400, f/1 to f/32 and 1/8000 s to 30 s in thirds")
    func otherCameraSeries() {
        #expect(LightMeter.otherCameraISOValues.first == 25)
        #expect(LightMeter.otherCameraISOValues.last == 6400)
        #expect(LightMeter.otherCameraISOValues.count == 25)
        #expect(LightMeter.otherCameraApertureValues.first == 1)
        #expect(LightMeter.otherCameraApertureValues.last == 32)
        #expect(LightMeter.otherCameraApertureValues.count == 31)
        #expect(LightMeter.otherCameraShutterValues.first == 1.0 / 8000)
        #expect(LightMeter.otherCameraShutterValues.last == 30)
        // Every step is a third of a stop, within the rounding of the marked values.
        for series in [LightMeter.otherCameraISOValues, LightMeter.otherCameraShutterValues] {
            for (first, second) in zip(series, series.dropFirst()) {
                #expect(abs(log2(second / first) - 1.0 / 3) < 0.13, "\(first) to \(second)")
            }
        }
        for (first, second) in zip(LightMeter.otherCameraApertureValues, LightMeter.otherCameraApertureValues.dropFirst()) {
            // The marked f-numbers are rounded harder: f/11 to f/13 is 0.48 of a stop.
            #expect(abs(2 * log2(second / first) - 1.0 / 3) < 0.16, "f/\(first) to f/\(second)")
        }
    }

    @Test("Matching is within a sixth of a stop; the scale stops at 3 stops")
    func matchAndScale() {
        #expect(LightMeter.matches(0))
        #expect(LightMeter.matches(0.16))
        #expect(LightMeter.matches(-0.16))
        #expect(!LightMeter.matches(1.0 / 6))
        #expect(!LightMeter.matches(-0.2))
        #expect(LightMeter.scalePosition(of: 1.3) == 1.3)
        #expect(LightMeter.scalePosition(of: 4.7) == 3)
        #expect(LightMeter.scalePosition(of: -5) == -3)
        #expect(!LightMeter.isBeyondScale(3))
        #expect(LightMeter.isBeyondScale(3.1))
        #expect(LightMeter.isBeyondScale(-4.7))
    }

    // MARK: - A reading

    @Test("A reading within range has the scene's exposure value")
    func readingWithinRange() throws {
        let reading = try #require(
            LightMeter.reading(from: Self.reading(iso: 100, shutter: 1.0 / 125, offset: 0, aperture: 16), lens: Fixtures.wide, bias: 0))
        #expect(reading.range == .within)
        let exposureValue = try #require(reading.exposureValue)
        #expect(abs(exposureValue - 15) < 0.05)
        #expect(reading.iso == 100)
        #expect(reading.shutter == 1.0 / 125)
        #expect(reading.aperture == 16)
        #expect(reading.offset == 0)
        #expect(reading.bias == 0)
    }

    @Test("A reading without a positive ISO, shutter or aperture gives none")
    func readingWithoutValues() {
        #expect(LightMeter.reading(from: Self.reading(iso: 0), lens: Fixtures.wide, bias: 0) == nil)
        #expect(LightMeter.reading(from: Self.reading(shutter: 0), lens: Fixtures.wide, bias: 0) == nil)
        #expect(LightMeter.reading(from: Self.reading(aperture: 0), lens: Fixtures.wide, bias: 0) == nil)
    }

    @Test("Too dark at the top of the lens's ranges, too bright at the bottom, and no number")
    func outOfRange() throws {
        // The wide lens: ISO 50 to 6400, 1/10,000 s to 1 s.
        let dark = try #require(
            LightMeter.reading(from: Self.reading(iso: 6400, shutter: 1, offset: -2), lens: Fixtures.wide, bias: 0))
        #expect(dark.range == .tooDark)
        #expect(dark.exposureValue == nil)
        // Within a sixth of a stop of the ends counts as at them.
        let nearlyDark = try #require(
            LightMeter.reading(from: Self.reading(iso: 6000, shutter: 0.95, offset: -0.5), lens: Fixtures.wide, bias: 0))
        #expect(nearlyDark.range == .tooDark)
        let bright = try #require(
            LightMeter.reading(from: Self.reading(iso: 50, shutter: 0.0001, offset: 3), lens: Fixtures.wide, bias: 0))
        #expect(bright.range == .tooBright)
        #expect(bright.exposureValue == nil)
    }

    @Test("In auto, the dark end is auto exposure's longest shutter when it is shorter than the lens's")
    func darkEndInAuto() async throws {
        // The wide lens goes to 1 s; auto exposure stops at 1/4 s.
        let atAutoLimit = ExposureReading(
            iso: 6400, exposureDuration: 0.25, exposureOffset: -2, lensPosition: 0.5, aperture: 1.5, whiteBalance: nil,
            longestAutoShutter: 0.25)
        let auto = try #require(LightMeter.reading(from: atAutoLimit, lens: Fixtures.wide, bias: 0, autoExposes: true))
        #expect(auto.range == .tooDark)
        // Not while the person sets the exposure: a longer shutter can still reach the meter.
        let manual = try #require(LightMeter.reading(from: atAutoLimit, lens: Fixtures.wide, bias: 0))
        #expect(manual.range == .within)
        // A limit longer than the lens's, or none, leaves the lens's end.
        for longest in [2.0, nil] {
            let reading = ExposureReading(
                iso: 6400, exposureDuration: 0.25, exposureOffset: -2, lensPosition: 0.5, aperture: 1.5, whiteBalance: nil,
                longestAutoShutter: longest)
            let meter = try #require(LightMeter.reading(from: reading, lens: Fixtures.wide, bias: 0, autoExposes: true))
            #expect(meter.range == .within, "\(String(describing: longest))")
        }
        // Through the model: full auto uses the limit; a manual shutter doesn't.
        let backend = ScriptedManualBackend(lenses: [Fixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        backend.emit(atAutoLimit)
        backend.finishReadings()
        await model.manual.observeReadings()
        #expect(model.manual.meterReading?.range == .tooDark)
        // The exposure lock and ISO priority keep the lens's end.
        await model.send(.manual(.setExposureLock(true)))
        #expect(model.manual.settings.exposureLocked)
        #expect(model.manual.meterReading?.range == .within)
        await model.send(.manual(.setExposureLock(false)))
        #expect(model.manual.meterReading?.range == .tooDark)
        await model.send(.manual(.setValue(.iso, 6400)))
        #expect(model.manual.settings.iso == 6400)
        #expect(model.manual.meterReading?.range == .within)
        await model.send(.manual(.setAuto(.iso)))
        await model.send(.manual(.setValue(.shutter, 0.25)))
        #expect(model.manual.meterReading?.range == .within)

        // AE/AF lock at a point holds the exposure too, on a lens that meters a point; a tap
        // that doesn't lock leaves auto exposure running.
        let aidsBackend = ScriptedManualBackend(lenses: [AutoFixtures.wide])
        let aids = CameraModel(driveOptions: .test, timingOptions: .test, backend: aidsBackend, saver: CameraModelTests.saver())
        await aids.send(.start)
        await aids.send(.manual(.setEnabled(true)))
        aidsBackend.emit(atAutoLimit)
        aidsBackend.finishReadings()
        await aids.manual.observeReadings()
        #expect(aids.manual.meterReading?.range == .tooDark)
        await aids.send(.auto(.focusAndExpose(at: .center)))
        #expect(aids.manual.meterReading?.range == .tooDark)
        await aids.send(.auto(.lockFocusAndExposure(at: nil)))
        #expect(aids.manual.focusTarget?.isLocked == true)
        #expect(aids.manual.meterReading?.range == .within)
        await aids.send(.auto(.unlockFocusAndExposure))
        #expect(aids.manual.meterReading?.range == .tooDark)
    }

    @Test("At an end with the meter reached, or short of the ends, the reading is within range")
    func notOutOfRange() throws {
        let cases = [
            Self.reading(iso: 6400, shutter: 1, offset: 0),  // at the top, matching
            Self.reading(iso: 6400, shutter: 1, offset: 1),  // at the top, brighter
            Self.reading(iso: 6400, shutter: 1.0 / 30, offset: -2),  // ISO at the top only
            Self.reading(iso: 400, shutter: 1, offset: -2),  // shutter at the top only
            Self.reading(iso: 50, shutter: 0.0001, offset: -1),  // at the bottom, darker
            Self.reading(iso: 50, shutter: 0.01, offset: 2),  // ISO at the bottom only
            Self.reading(iso: 400, shutter: 0.0001, offset: 2),  // shutter at the bottom only
        ]
        for reading in cases {
            let meter = try #require(LightMeter.reading(from: reading, lens: Fixtures.wide, bias: 0))
            #expect(meter.range == .within, "\(reading)")
        }
        // A lens without ISO and shutter ranges has no ends.
        let bare = try #require(LightMeter.reading(from: Self.reading(offset: -8), lens: Fixtures.bare, bias: 0))
        #expect(bare.range == .within)
    }

    @Test("The bias is the compensation the settings apply")
    func appliedBias() {
        var settings = ManualSettings.automatic
        settings.exposureCompensation = 1
        #expect(LightMeter.appliedBias(settings, lens: Fixtures.wide) == 1)
        // Shutter priority keeps the compensation.
        settings.shutter = 1.0 / 60
        #expect(LightMeter.appliedBias(settings, lens: Fixtures.wide) == 1)
        // ISO and shutter both set: the camera has nothing to adjust and drops it.
        settings.iso = 200
        #expect(LightMeter.appliedBias(settings, lens: Fixtures.wide) == 0)
        // A lock keeps the compensation set before it, within the lens's range.
        var locked = ManualSettings.automatic
        locked.exposureLocked = true
        locked.exposureCompensation = 12
        #expect(LightMeter.appliedBias(locked, lens: Fixtures.wide) == 8)
        let noCompensation = Lens(
            id: "locks", kind: .wide, bayerRAWFormat: "bgg4",
            manualControls: ManualCapabilities(
                supportsManualExposure: false, supportsShutterPriority: false, supportsISOPriority: false,
                supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: true,
                supportsAutoFocus: true, supportsFocusLock: false, supportsManualFocus: false,
                supportsManualWhiteBalance: false, meteringModes: [.center]))
        #expect(LightMeter.appliedBias(locked, lens: noCompensation) == 0)
    }

    // MARK: - For This Photo

    @Test("One suggestion per manual value, each bringing the offset to 0")
    func suggestionsReturnTheOffsetToZero() throws {
        var settings = ManualSettings.automatic
        settings.shutter = 1.0 / 250
        settings.iso = 400
        let meter = try #require(
            LightMeter.reading(from: Self.reading(iso: 400, shutter: 1.0 / 250, offset: 1.3), lens: Fixtures.wide, bias: 0))
        let suggestions = LightMeter.suggestions(for: meter, settings: settings, lens: Fixtures.wide)
        #expect(suggestions.map(\.control) == [.shutter, .iso])
        #expect(suggestions.allSatisfy { $0.isReachable })
        #expect(suggestions.map(\.id) == [.shutter, .iso])
        // As in the design's figure: 1/640 s at ISO 400, and ISO 160 at 1/250 s.
        #expect(suggestions[0].value == 1.0 / 640)
        #expect(suggestions[1].value == 160)
        let exposureValue = try #require(meter.exposureValue)
        let afterShutter = LightMeter.exposureValue(iso: 400, shutter: suggestions[0].value, aperture: 1.5, offset: 0)
        let afterISO = LightMeter.exposureValue(iso: suggestions[1].value, shutter: 1.0 / 250, aperture: 1.5, offset: 0)
        // Each leaves the meter within a sixth of a stop of 0, the step's rounding.
        #expect(abs(afterShutter - exposureValue) <= LightMeter.matchTolerance)
        #expect(abs(afterISO - exposureValue) <= LightMeter.matchTolerance)
    }

    @Test("A manual aperture on a variable lens gets a suggestion; a fixed one doesn't")
    func apertureSuggestion() throws {
        var settings = ManualSettings.automatic
        settings.aperture = 2
        let meter = try #require(
            LightMeter.reading(from: Self.reading(offset: 1, aperture: 2), lens: Fixtures.wide, bias: 0))
        let suggestions = LightMeter.suggestions(for: meter, settings: settings, lens: Fixtures.wide)
        #expect(suggestions.map(\.control) == [.aperture])
        // One stop brighter: f/2 × √2 = f/2.8, a recommended stop.
        #expect(suggestions[0].value == 2.8)
        #expect(suggestions[0].isReachable)
        #expect(LightMeter.suggestions(for: meter, settings: settings, lens: Fixtures.basicLens).isEmpty)
    }

    @Test("A value the lens can't reach is the nearest marked third, without Use")
    func unreachableSuggestions() throws {
        var settings = ManualSettings.automatic
        settings.shutter = 1.0 / 2000
        settings.iso = 6400
        // Five stops under: the shutter would be 1/62 s (reachable) and ISO 204,800 (not).
        let meter = try #require(
            LightMeter.reading(from: Self.reading(iso: 6400, shutter: 1.0 / 2000, offset: -5), lens: Fixtures.wide, bias: 0))
        let suggestions = LightMeter.suggestions(for: meter, settings: settings, lens: Fixtures.wide)
        #expect(suggestions[0] == MeterSuggestion(control: .shutter, value: 1.0 / 60, isReachable: true))
        #expect(suggestions[1] == MeterSuggestion(control: .iso, value: 25_600, isReachable: false))
        // Brighter than the lens's fastest shutter.
        var fast = ManualSettings.automatic
        fast.shutter = 1.0 / 2000
        let bright = try #require(
            LightMeter.reading(from: Self.reading(iso: 400, shutter: 1.0 / 2000, offset: 4), lens: Fixtures.wide, bias: 0))
        #expect(
            LightMeter.suggestions(for: bright, settings: fast, lens: Fixtures.wide)
                == [MeterSuggestion(control: .shutter, value: 1.0 / 16_000, isReachable: false)])
        // Within a sixth of a stop of an end is reachable, at the end.
        var slow = ManualSettings.automatic
        slow.shutter = 0.5
        let nearEnd = try #require(
            LightMeter.reading(from: Self.reading(iso: 400, shutter: 0.5, offset: -1.1), lens: Fixtures.wide, bias: 0))
        #expect(
            LightMeter.suggestions(for: nearEnd, settings: slow, lens: Fixtures.wide)
                == [MeterSuggestion(control: .shutter, value: 1, isReachable: true)])
    }

    @Test("A lens without a range for a manual value can't reach it")
    func suggestionWithoutRange() throws {
        var settings = ManualSettings.automatic
        settings.iso = 400
        let meter = try #require(LightMeter.reading(from: Self.reading(offset: 1), lens: Fixtures.bare, bias: 0))
        #expect(
            LightMeter.suggestions(for: meter, settings: settings, lens: Fixtures.bare)
                == [MeterSuggestion(control: .iso, value: 200, isReachable: false)])
    }

    @Test("Out of range there are no suggestions")
    func noSuggestionsOutOfRange() throws {
        var settings = ManualSettings.automatic
        settings.iso = 6400
        settings.shutter = 1
        let dark = try #require(
            LightMeter.reading(from: Self.reading(iso: 6400, shutter: 1, offset: -3), lens: Fixtures.wide, bias: 0))
        #expect(LightMeter.suggestions(for: dark, settings: settings, lens: Fixtures.wide).isEmpty)
    }

    // MARK: - For Another Camera

    @Test("The session starts at ISO 100, f/8 and Shutter worked out")
    func calculatorStart() {
        let calculator = LightMeterCalculator()
        #expect(calculator.choices == .start)
        #expect(calculator.choices.iso == 100)
        #expect(calculator.choices.aperture == 8)
        #expect(calculator.choices.calculates == .shutter)
        #expect(LightMeterCalculator.session.choices.calculates == .shutter)
        #expect(LightMeterCalculator.Calculated.allCases == [.shutter, .aperture, .iso])
    }

    @Test("Shutter worked out: the nearest third and the exact value")
    func calculateShutter() throws {
        let calculator = LightMeterCalculator()
        calculator.choices.iso = 400
        // EV 8.9 at ISO 100, ISO 400, f/8: 1/29.9 s, nearest third 1/30 s (the design's figure).
        let result = calculator.result(for: 8.9)
        #expect(abs(1 / result.exact - 29.9) < 0.1)
        #expect(result.nearestThird == 1.0 / 30)
    }

    @Test("Aperture worked out: the nearest third and the exact value")
    func calculateAperture() throws {
        let calculator = LightMeterCalculator()
        calculator.choices.calculates = .aperture
        calculator.choices.shutter = 1.0 / 125
        let result = calculator.result(for: 15)
        #expect(abs(result.exact - 16) < 0.3)
        #expect(result.nearestThird == 16)
    }

    @Test("ISO worked out: the nearest third and the exact value, from the aperture and the shutter")
    func calculateISO() {
        let calculator = LightMeterCalculator()
        calculator.choices.calculates = .iso
        calculator.choices.aperture = 16
        calculator.choices.shutter = 1.0 / 125
        // The given ISO plays no part.
        calculator.choices.iso = 6400
        let sunny = calculator.result(for: 15)
        #expect(abs(sunny.exact - 97.65625) < 1e-9)
        #expect(sunny.nearestThird == 100)
        // EV 11.37 at f/8 and 1/125 s: ISO 387, nearest third ISO 400 (the design's figure).
        calculator.choices.aperture = 8
        let exposureValue = log2(100 * 64 / (1.0 / 125 * 387))
        let result = calculator.result(for: exposureValue)
        #expect(abs(result.exact - 387) < 1e-9)
        #expect(result.nearestThird == 400)
    }

    @Test("The ISO's nearest third at each end of 25 to 6400, and the exact value alone outside it")
    func isoResultsAtTheEnds() {
        let calculator = LightMeterCalculator()
        calculator.choices.calculates = .iso
        calculator.choices.aperture = 8
        calculator.choices.shutter = 1.0 / 125
        /// The exposure value at which the ISO worked out is `iso`.
        func exposureValue(for iso: Double) -> Double {
            LightMeter.exposureValue(iso: iso, shutter: 1.0 / 125, aperture: 8, offset: 0)
        }
        // At the ends, and within a sixth of a stop beyond them, the end is the nearest third.
        #expect(calculator.result(for: exposureValue(for: 25)).nearestThird == 25)
        #expect(calculator.result(for: exposureValue(for: 6400)).nearestThird == 6400)
        #expect(calculator.result(for: exposureValue(for: 25 / pow(2, 0.16))).nearestThird == 25)
        #expect(calculator.result(for: exposureValue(for: 6400 * pow(2, 0.16))).nearestThird == 6400)
        // The first third inside each end.
        #expect(calculator.result(for: exposureValue(for: 31)).nearestThird == 32)
        #expect(calculator.result(for: exposureValue(for: 5000)).nearestThird == 5000)
        // More than a sixth of a stop beyond an end: the exact value alone (decision 191 (a)).
        let low = calculator.result(for: exposureValue(for: 12))
        #expect(abs(low.exact - 12) < 1e-9)
        #expect(low.nearestThird == nil)
        #expect(calculator.result(for: exposureValue(for: 25 / pow(2, 0.18))).nearestThird == nil)
        let high = calculator.result(for: exposureValue(for: 25_600))
        #expect(abs(high.exact - 25_600) < 1e-6)
        #expect(high.nearestThird == nil)
        #expect(calculator.result(for: exposureValue(for: 6400 * pow(2, 0.18))).nearestThird == nil)
        let belowOne = calculator.result(for: exposureValue(for: 0.4))
        #expect(abs(belowOne.exact - 0.4) < 1e-9)
        #expect(belowOne.nearestThird == nil)
    }

    @Test("A result outside 30 s to 1/8000 s or f/1 to f/32 has no nearest third")
    func resultsOutsideTheSeries() {
        let calculator = LightMeterCalculator()
        // EV −4 at ISO 100 and f/8: 1024 s.
        #expect(calculator.result(for: -4).nearestThird == nil)
        // EV 20 at ISO 100 and f/1: 1/1,048,576 s.
        calculator.choices.aperture = 1
        #expect(calculator.result(for: 20).nearestThird == nil)
        calculator.choices.calculates = .aperture
        calculator.choices.shutter = 30
        // EV 20 at 30 s: f/5,600.
        #expect(calculator.result(for: 20).nearestThird == nil)
        // EV −10 at 1/8000 s: f/0.001.
        calculator.choices.shutter = 1.0 / 8000
        #expect(calculator.result(for: -10).nearestThird == nil)
        // Within a sixth of a stop of an end rounds to the end.
        calculator.choices.calculates = .shutter
        calculator.choices.aperture = 1
        let nearFastest = LightMeter.exposureValue(iso: 100, shutter: 1.0 / 8500, aperture: 1, offset: 0)
        #expect(calculator.result(for: nearFastest).nearestThird == 1.0 / 8000)
    }

    // MARK: - Through the model

    @Test("The model's reading, scale and suggestions follow the camera and the settings")
    func throughTheModel() async throws {
        let backend = ScriptedManualBackend(lenses: [Fixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        // Before the lens is known.
        let early = MeterReading(iso: 100, shutter: 0.01, aperture: 2, offset: 1, bias: 0, range: .within)
        #expect(model.manual.meterSuggestions(for: early).isEmpty)
        #expect(model.manual.meterReading == nil)
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        #expect(model.manual.meterReading == nil)
        #expect(!model.manual.showsMeterScale)
        backend.emit(Self.reading(iso: 400, shutter: 1.0 / 250, offset: 1.3))
        backend.finishReadings()
        await model.manual.observeReadings()
        let meter = try #require(model.manual.meterReading)
        #expect(meter.range == .within)
        #expect(meter.offset == 1.3)
        // Full auto: the camera already exposes to the meter, so no scale and no suggestion.
        #expect(!model.manual.showsMeterScale)
        #expect(model.manual.meterSuggestions(for: meter).isEmpty)
        await model.send(.manual(.setValue(.shutter, 1.0 / 250)))
        #expect(model.manual.showsMeterScale)
        #expect(model.manual.meterSuggestions(for: meter).map(\.control) == [.shutter])
        // Compensation the camera applies is in the bias.
        await model.send(.manual(.setAuto(.shutter)))
        await model.send(.manual(.setValue(.exposureCompensation, 1)))
        let biased = try #require(model.manual.meterReading)
        #expect(biased.bias == 1)
        await model.send(.manual(.setValue(.iso, 400)))
        #expect(model.manual.showsMeterScale)
    }

    // MARK: - The metered area

    @Test("The metered area follows the Metering setting, and in Center a tapped point while auto exposure follows it")
    func meteredArea() async throws {
        let backend = ScriptedManualBackend(lenses: [AutoFixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        #expect(model.manual.meteredArea == nil)
        await model.send(.start)
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: false))
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setMetering(.spot)))
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: true))
        await model.send(.manual(.setMetering(.wholeFrame)))
        #expect(model.manual.meteredArea == .wholeFrame)
        // A tap in Whole Frame moves focus only (issue #307).
        let point = FramePoint(x: 0.3, y: 0.6)
        await model.send(.auto(.focusAndExpose(at: point)))
        #expect(model.manual.meteredArea == .wholeFrame)
        // In Center the tapped point replaces the region while auto exposure follows it.
        await model.send(.manual(.setMetering(.center)))
        #expect(model.manual.meteredArea == .region(at: point, isSmallest: false))
        // With a manual shutter and ISO the tap only focuses; the camera meters the region.
        await model.send(.manual(.setValue(.shutter, 1.0 / 250)))
        await model.send(.manual(.setValue(.iso, 400)))
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: false))
    }

    @Test("In full auto, Whole Frame on the Light Meter page holds after an earlier tap or lock on the camera's picture (issue #307)")
    func wholeFrameHoldsAfterATap() async throws {
        for locks in [false, true] {
            let backend = ScriptedManualBackend(lenses: [AutoFixtures.wide])
            let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
            await model.send(.start)
            let point = FramePoint(x: 0.3, y: 0.6)
            await model.send(.auto(locks ? .lockFocusAndExposure(at: point) : .focusAndExpose(at: point)))
            #expect(await backend.applied.last?.exposurePoint == point)
            await model.send(.setLightMeterOpen(true))
            #expect(model.manual.meteredArea == .region(at: point, isSmallest: false))
            await model.send(.manual(.setMetering(.wholeFrame)))
            let applied = try #require(await backend.applied.last)
            #expect(applied.metering == .wholeFrame)
            #expect(applied.exposurePoint == nil, "setting a point would return the region to its default size")
            // The tapped point still aims focus, and a lock still holds the exposure.
            #expect(applied.pointOfInterest?.focuses == true && applied.pointOfInterest?.exposes == true)
            #expect(applied.pointOfInterest?.locks == locks)
            #expect(model.manual.meteredArea == .wholeFrame)
            // Closing the page returns to Center and to the tapped point.
            await model.send(.setLightMeterOpen(false))
            #expect(await backend.applied.last?.exposurePoint == point)
        }
    }

    @Test("Only Center sets the tapped point for auto exposure")
    func exposurePointByMetering() {
        let point = FramePoint(x: 0.2, y: 0.8)
        for mode in [MeteringMode.center, .spot, .wholeFrame] {
            for exposes in [false, true] {
                let controls = DeviceControls(
                    exposure: .automatic(compensation: 0), focus: .automatic, whiteBalance: .automatic, metering: mode,
                    pointOfInterest: DeviceControls.PointOfInterest(point: point, focuses: true, exposes: exposes, locks: false))
                #expect(controls.exposurePoint == (mode == .center && exposes ? point : nil))
            }
        }
        #expect(DeviceControls.automatic.exposurePoint == nil)
    }

    // MARK: - The spot (issue #243)

    /// A started camera on the aids' wide lens with manual controls on and Metering at Spot, and
    /// the Light Meter open unless `open` is false.
    func spotModel(
        lenses: [Lens] = [AutoFixtures.wide, AutoFixtures.ultraWide], open: Bool = true,
        previewSource: (any CameraPreviewSource)? = nil
    ) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: lenses, previewSource: previewSource)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setMetering(.spot)))
        if open { await model.send(.setLightMeterOpen(true)) }
        return (model, backend)
    }

    @Test("A region's center is limited so the region stays in the frame, at the middle, each edge and each corner")
    func regionsStayInTheFrame() {
        let middle = FramePoint(x: 0.4, y: 0.6)
        #expect(middle.limited(toFitWidth: 0.2, height: 0.1) == middle)
        // Each edge.
        #expect(FramePoint(x: 0, y: 0.5).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.1, y: 0.5))
        #expect(FramePoint(x: 1, y: 0.5).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.9, y: 0.5))
        #expect(FramePoint(x: 0.5, y: 0).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.5, y: 0.05))
        #expect(FramePoint(x: 0.5, y: 1).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.5, y: 0.95))
        // Each corner.
        #expect(FramePoint(x: 0, y: 0).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.1, y: 0.05))
        #expect(FramePoint(x: 1, y: 0).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.9, y: 0.05))
        #expect(FramePoint(x: 0, y: 1).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.1, y: 0.95))
        #expect(FramePoint(x: 1, y: 1).limited(toFitWidth: 0.2, height: 0.1) == FramePoint(x: 0.9, y: 0.95))
        // A region that fills a side, or more, or has no size.
        #expect(FramePoint(x: 0.2, y: 0.9).limited(toFitWidth: 1, height: 3) == .center)
        #expect(FramePoint(x: 0.2, y: 0.9).limited(toFitWidth: 0, height: -1) == FramePoint(x: 0.2, y: 0.9))
    }

    @Test("The nine places are the middles of the thirds, in reading order")
    func ninePlaces() {
        #expect(MeteringSpotPlace.allCases.count == 9)
        #expect(MeteringSpotPlace.topLeft.point == FramePoint(x: 1.0 / 6, y: 1.0 / 6))
        #expect(MeteringSpotPlace.top.point == FramePoint(x: 0.5, y: 1.0 / 6))
        #expect(MeteringSpotPlace.topRight.point == FramePoint(x: 5.0 / 6, y: 1.0 / 6))
        #expect(MeteringSpotPlace.left.point == FramePoint(x: 1.0 / 6, y: 0.5))
        #expect(MeteringSpotPlace.center.point == .center)
        #expect(MeteringSpotPlace.right.point == FramePoint(x: 5.0 / 6, y: 0.5))
        #expect(MeteringSpotPlace.bottomLeft.point == FramePoint(x: 1.0 / 6, y: 5.0 / 6))
        #expect(MeteringSpotPlace.bottom.point == FramePoint(x: 0.5, y: 5.0 / 6))
        #expect(MeteringSpotPlace.bottomRight.point == FramePoint(x: 5.0 / 6, y: 5.0 / 6))
        // Each place's point is nearest to itself.
        for place in MeteringSpotPlace.allCases {
            #expect(MeteringSpotPlace.nearest(to: place.point) == place)
        }
    }

    @Test("A point is spoken as the place of the third it falls in, edges and lines included")
    func nearestPlace() {
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 0, y: 0)) == .topLeft)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 1, y: 1)) == .bottomRight)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 1, y: 0)) == .topRight)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 0, y: 1)) == .bottomLeft)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 0.3, y: 0.5)) == .left)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 0.7, y: 0.5)) == .right)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 0.5, y: 0.2)) == .top)
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 0.5, y: 0.8)) == .bottom)
        // On the line between two thirds, the later one.
        #expect(MeteringSpotPlace.nearest(to: FramePoint(x: 2.0 / 3, y: 0.5)) == .right)
    }

    @Test("Increment and decrement move through the places in reading order and stop at the ends")
    func steppingThePlaces() {
        #expect(MeteringSpotPlace.center.stepped(by: 1) == .right)
        #expect(MeteringSpotPlace.center.stepped(by: -1) == .left)
        #expect(MeteringSpotPlace.topRight.stepped(by: 1) == .left)
        #expect(MeteringSpotPlace.left.stepped(by: -1) == .topRight)
        #expect(MeteringSpotPlace.bottomRight.stepped(by: 1) == .bottomRight)
        #expect(MeteringSpotPlace.topLeft.stepped(by: -1) == .topLeft)
        #expect(MeteringSpotPlace.topLeft.stepped(by: 20) == .bottomRight)
    }

    @Test("In Spot the spot is metered at the tapped point; in Center and Whole Frame it isn't")
    func spotControls() {
        let lens = AutoFixtures.wide
        let point = FramePoint(x: 0.2, y: 0.8)
        let tapped = AssistSettings(focusTarget: FocusTarget(viewfinderPoint: point, devicePoint: point, isLocked: false))
        var spot = ManualSettings.automatic
        spot.metering = .spot
        #expect(DeviceControls(settings: spot, lens: lens, assist: tapped).meteringSpot == point)
        #expect(DeviceControls(settings: spot, lens: lens).meteringSpot == nil)
        #expect(DeviceControls(settings: .automatic, lens: lens, assist: tapped).meteringSpot == nil)
        var whole = ManualSettings.automatic
        whole.metering = .wholeFrame
        #expect(DeviceControls(settings: whole, lens: lens, assist: tapped).meteringSpot == nil)
        // A custom exposure still meters at the spot: the camera reads its offset there.
        var manual = spot
        manual.iso = 400
        manual.shutter = 1.0 / 250
        let custom = DeviceControls(settings: manual, lens: lens, assist: tapped)
        #expect(custom.meteringSpot == point)
        #expect(custom.pointOfInterest?.exposes == false)
        // Kept while exposure is locked, so the square stays where the locked reading was taken.
        var locked = spot
        locked.exposureLocked = true
        #expect(DeviceControls(settings: locked, lens: lens, assist: tapped).meteringSpot == point)
        // A lens without an exposure point has no spot to move.
        let pointless = Lens(
            id: "pointless", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...6400, exposureDurationRange: 0.0001...1,
            manualControls: ManualCapabilities(
                supportsManualExposure: true, supportsShutterPriority: true, supportsISOPriority: true,
                supportsAperturePriority: false, exposureCompensationRange: -8...8, supportsExposureLock: true,
                supportsAutoFocus: true, supportsFocusLock: true, supportsManualFocus: true, supportsManualWhiteBalance: true,
                meteringModes: [.center, .spot, .wholeFrame], supportsFocusPoint: true))
        #expect(DeviceControls(settings: spot, lens: pointless, assist: tapped).meteringSpot == nil)
        // A spot placed on the Light Meter doesn't aim autofocus.
        let meterOnly = AssistSettings(
            focusTarget: FocusTarget(viewfinderPoint: point, devicePoint: point, isLocked: false, movesFocus: false))
        let fromMeter = DeviceControls(settings: spot, lens: lens, assist: meterOnly)
        #expect(fromMeter.pointOfInterest == DeviceControls.PointOfInterest(point: point, focuses: false, exposes: true, locks: false))
        #expect(fromMeter.meteringSpot == point)
        // Built from parts, the spot counts only in Spot.
        let parts = DeviceControls(
            exposure: .automatic(compensation: 0), focus: .automatic, whiteBalance: .automatic, metering: .center,
            meteringSpot: point)
        #expect(parts.meteringSpot == nil)
        let spotParts = DeviceControls(
            exposure: .automatic(compensation: 0), focus: .automatic, whiteBalance: .automatic, metering: .spot,
            meteringSpot: point)
        #expect(spotParts.meteringSpot == point)
    }

    @Test("A tap on the Light Meter in Spot moves the spot, exposure only, and the drawn square follows")
    func aTapMovesTheSpot() async throws {
        let preview = FixedPreviewSource(result: FramePoint(x: 0.7, y: 0.1))
        let (model, backend) = await spotModel(previewSource: preview)
        #expect(model.manual.canMoveMeteringSpot)
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: true))
        #expect(model.manual.meteringSpotPoint == nil)
        let point = FramePoint(x: 0.1, y: 0.9)
        await model.send(.auto(.moveMeteringSpot(to: point)))
        let target = try #require(model.manual.focusTarget)
        #expect(target.viewfinderPoint == point)
        #expect(target.devicePoint == FramePoint(x: 0.7, y: 0.1))
        #expect(!target.movesFocus)
        #expect(!target.isLocked)
        let applied = try #require(await backend.applied.last)
        #expect(applied.meteringSpot == FramePoint(x: 0.7, y: 0.1))
        #expect(applied.pointOfInterest?.focuses == false)
        #expect(applied.pointOfInterest?.exposes == true)
        #expect(model.manual.meteredArea == .region(at: point, isSmallest: true))
        #expect(model.manual.meteringSpotPoint == point)
        // Before a viewfinder is shown there is no point to convert: nothing moves.
        preview.result = nil
        await model.send(.auto(.moveMeteringSpot(to: .center)))
        #expect(model.manual.focusTarget?.viewfinderPoint == point)
    }

    @Test("Without a preview source the point is used as it is")
    func aTapWithoutAPreview() async {
        let (model, backend) = await spotModel()
        let point = FramePoint(x: 0.25, y: 0.25)
        await model.send(.auto(.moveMeteringSpot(to: point)))
        #expect(await backend.applied.last?.meteringSpot == point)
    }

    @Test("The spot doesn't move outside Spot, while exposure is locked, after manual controls turn off, or without a point")
    func whenTheSpotCantMove() async {
        let point = FramePoint(x: 0.1, y: 0.1)
        // Center and Whole Frame.
        for mode in [MeteringMode.center, .wholeFrame] {
            let (model, _) = await spotModel()
            await model.send(.manual(.setMetering(mode)))
            #expect(!model.manual.canMoveMeteringSpot)
            await model.send(.auto(.moveMeteringSpot(to: point)))
            #expect(model.manual.focusTarget == nil)
        }
        // AE-L.
        let (locked, _) = await spotModel()
        await locked.send(.manual(.setExposureLock(true)))
        #expect(!locked.manual.canMoveMeteringSpot)
        await locked.send(.auto(.moveMeteringSpot(to: point)))
        #expect(locked.manual.focusTarget == nil)
        // AE/AF lock at a point: the reading is the locked one.
        let (pointLocked, _) = await spotModel()
        await pointLocked.send(.auto(.lockFocusAndExposure(at: .center)))
        #expect(!pointLocked.manual.canMoveMeteringSpot)
        await pointLocked.send(.auto(.moveMeteringSpot(to: point)))
        #expect(pointLocked.manual.focusTarget?.viewfinderPoint == .center)
        // Manual controls turned off: Metering is Center again (full auto: see
        // `whenTheSpotCantMoveInFullAuto`).
        let (off, _) = await spotModel()
        await off.send(.manual(.setEnabled(false)))
        #expect(!off.manual.canMoveMeteringSpot)
        // A lens without Spot, and one with Spot but no exposure point.
        let (fixed, _) = await spotModel(lenses: [AutoFixtures.fixedFocus])
        #expect(!fixed.manual.canMoveMeteringSpot)
        let (basic, _) = await spotModel(lenses: [ManualFixtures.wide])
        #expect(!basic.manual.canMoveMeteringSpot)
        #expect(basic.manual.meteringSpotPoint == nil)
        // Before the lens is known.
        let early = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [AutoFixtures.wide]), saver: CameraModelTests.saver())
        #expect(early.manual.meteringSpotPoint == nil)
        #expect(!early.manual.canMoveMeteringSpot)
    }

    @Test("While the Light Meter is open a change of scene keeps the spot; closing it returns the spot to the middle")
    func theSpotStaysWhileTheLightMeterIsOpen() async {
        let (model, backend) = await spotModel()
        let point = FramePoint(x: 0.8, y: 0.2)
        await model.send(.auto(.moveMeteringSpot(to: point)))
        await model.manual.subjectAreaDidChange()
        #expect(model.manual.focusTarget?.viewfinderPoint == point)
        let count = await backend.applied.count
        await model.send(.setLightMeterOpen(false))
        #expect(!model.isLightMeterOpen)
        #expect(model.manual.focusTarget == nil)
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: true))
        #expect(await backend.applied.count == count + 1)
        #expect(await backend.applied.last?.meteringSpot == nil)
        // Closed with no spot placed: nothing to send.
        await model.send(.setLightMeterOpen(true))
        await model.send(.setLightMeterOpen(false))
        #expect(await backend.applied.count == count + 1)
    }

    @Test("A point tapped on the camera stays when the Light Meter closes, and follows the scene again")
    func aCameraTapIsLeftAlone() async {
        let (model, _) = await spotModel(open: false)
        let point = FramePoint(x: 0.3, y: 0.3)
        await model.send(.auto(.focusAndExpose(at: point)))
        // In Spot, the camera's tap is the spot too, with focus.
        #expect(model.manual.meteredArea == .region(at: point, isSmallest: true))
        await model.send(.setLightMeterOpen(true))
        await model.manual.subjectAreaDidChange()
        #expect(model.manual.focusTarget?.viewfinderPoint == point)
        await model.send(.setLightMeterOpen(false))
        #expect(model.manual.focusTarget?.viewfinderPoint == point)
        #expect(!model.manual.dropMeteringSpot())
        await model.manual.subjectAreaDidChange()
        #expect(model.manual.focusTarget == nil)
    }

    @Test("Changing Metering, changing the lens, All Auto and turning manual controls off return the spot to the middle")
    func resetRules() async {
        let point = FramePoint(x: 0.9, y: 0.9)
        let (metering, _) = await spotModel()
        await metering.send(.auto(.moveMeteringSpot(to: point)))
        await metering.send(.manual(.setMetering(.center)))
        #expect(metering.manual.focusTarget == nil)
        #expect(metering.manual.meteredArea == .region(at: .center, isSmallest: false))
        // Setting the same Metering again changes nothing.
        let (same, _) = await spotModel()
        await same.send(.auto(.moveMeteringSpot(to: point)))
        await same.send(.manual(.setMetering(.spot)))
        #expect(same.manual.focusTarget?.viewfinderPoint == point)
        // Another setting keeps it.
        await same.send(.manual(.setValue(.iso, 400)))
        #expect(same.manual.focusTarget?.viewfinderPoint == point)
        let (lens, _) = await spotModel()
        await lens.send(.auto(.moveMeteringSpot(to: point)))
        await lens.send(.selectLens(AutoFixtures.ultraWide.id))
        #expect(lens.manual.focusTarget == nil)
        let (allAuto, _) = await spotModel()
        await allAuto.send(.auto(.moveMeteringSpot(to: point)))
        await allAuto.send(.manual(.allAuto))
        #expect(allAuto.manual.focusTarget == nil)
        let (off, backend) = await spotModel()
        await off.send(.auto(.moveMeteringSpot(to: point)))
        await off.send(.manual(.setEnabled(false)))
        #expect(off.manual.focusTarget == nil)
        #expect(await backend.applied.last?.pointOfInterest == nil)
    }

    @Test("In Center a tapped point still replaces the region at its default size")
    func centerIsAsBefore() async {
        let (model, backend) = await spotModel(open: false)
        await model.send(.manual(.setMetering(.center)))
        let point = FramePoint(x: 0.3, y: 0.6)
        await model.send(.auto(.focusAndExpose(at: point)))
        #expect(model.manual.meteredArea == .region(at: point, isSmallest: false))
        let applied = await backend.applied.last
        #expect(applied?.meteringSpot == nil)
        #expect(applied?.pointOfInterest == DeviceControls.PointOfInterest(point: point, focuses: true, exposes: true, locks: false))
    }
}


// MARK: - Metering in full auto (issue #245; design 22, owner decision of 2026-12-09)

/// With Manual Controls off, the Light Meter's Metering is used only while the page is open: it
/// is remembered on the page until the app closes, and the camera meters at Center again when the
/// page closes (option (a) of the LM2 design).
extension LightMeterTests {
    /// A started camera in full auto on the aids' lenses, with the Light Meter open unless `open`
    /// is false.
    func fullAutoModel(
        lenses: [Lens] = [AutoFixtures.wide, AutoFixtures.ultraWide], open: Bool = true,
        applyErrors: [CaptureError?] = []
    ) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: lenses, applyErrors: applyErrors)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        if open { await model.send(.setLightMeterOpen(true)) }
        return (model, backend)
    }

    /// Whether controls leave exposure to the camera.
    func autoExposes(_ controls: DeviceControls?) -> Bool {
        guard let controls, case .automatic = controls.exposure else { return false }
        return true
    }

    @Test("In full auto, Spot chosen on the open Light Meter meters a spot the picture's taps move, with auto exposure")
    func fullAutoSpotWhileOpen() async throws {
        let (model, backend) = await fullAutoModel()
        #expect(model.manual.lightMeterMetering == .center)
        await model.send(.manual(.setMetering(.spot)))
        let applied = try #require(await backend.applied.last)
        #expect(applied.metering == .spot)
        #expect(autoExposes(applied))
        #expect(!model.manual.isEnabled)
        #expect(model.manual.settings.metering == .spot)
        #expect(model.manual.lightMeterMetering == .spot)
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: true))
        #expect(model.manual.canMoveMeteringSpot)
        let point = FramePoint(x: 0.2, y: 0.3)
        await model.send(.auto(.moveMeteringSpot(to: point)))
        #expect(await backend.applied.last?.meteringSpot == point)
        #expect(model.manual.meteredArea == .region(at: point, isSmallest: true))
    }

    @Test("Closing the Light Meter in full auto meters at Center again, once, and drops the spot")
    func fullAutoCloseReturnsToCenter() async throws {
        let (model, backend) = await fullAutoModel()
        await model.send(.manual(.setMetering(.spot)))
        await model.send(.auto(.moveMeteringSpot(to: FramePoint(x: 0.8, y: 0.8))))
        let count = await backend.applied.count
        await model.send(.setLightMeterOpen(false))
        #expect(await backend.applied.count == count + 1)
        let applied = try #require(await backend.applied.last)
        #expect(applied.metering == .center)
        #expect(applied.meteringSpot == nil)
        #expect(applied.pointOfInterest == nil)
        #expect(model.manual.focusTarget == nil)
        #expect(model.manual.settings.isAutomatic)
        #expect(model.manual.settings == .automatic)
        #expect(!model.manual.isEnabled)
        #expect(!model.manual.canMoveMeteringSpot)
        // The page keeps the choice for the session.
        #expect(model.manual.lightMeterMetering == .spot)
    }

    @Test("Reopening the Light Meter in full auto applies the remembered Spot again, at the middle")
    func fullAutoReopenAppliesTheChoice() async throws {
        let (model, backend) = await fullAutoModel()
        await model.send(.manual(.setMetering(.spot)))
        await model.send(.auto(.moveMeteringSpot(to: FramePoint(x: 0.1, y: 0.1))))
        await model.send(.setLightMeterOpen(false))
        let count = await backend.applied.count
        await model.send(.setLightMeterOpen(true))
        #expect(await backend.applied.count == count + 1)
        let applied = try #require(await backend.applied.last)
        #expect(applied.metering == .spot)
        #expect(applied.meteringSpot == nil)
        #expect(model.manual.settings.metering == .spot)
        #expect(model.manual.meteredArea == .region(at: .center, isSmallest: true))
        // Opening again while open changes nothing.
        await model.send(.setLightMeterOpen(true))
        #expect(await backend.applied.count == count + 1)
    }

    @Test("Opening and closing the Light Meter in full auto with Center sends nothing")
    func fullAutoCenterSendsNothing() async {
        let (model, backend) = await fullAutoModel(open: false)
        let count = await backend.applied.count
        await model.send(.setLightMeterOpen(true))
        await model.send(.setLightMeterOpen(false))
        #expect(await backend.applied.count == count)
        // Spot, then Center again on the page: the page remembers Center.
        await model.send(.setLightMeterOpen(true))
        await model.send(.manual(.setMetering(.spot)))
        await model.send(.manual(.setMetering(.center)))
        #expect(model.manual.lightMeterMetering == .center)
        let after = await backend.applied.count
        await model.send(.setLightMeterOpen(false))
        await model.send(.setLightMeterOpen(true))
        #expect(await backend.applied.count == after)
    }

    @Test("In full auto with the Light Meter closed, Metering is ignored")
    func fullAutoClosedIgnoresMetering() async {
        let (model, backend) = await fullAutoModel(open: false)
        let count = await backend.applied.count
        await model.send(.manual(.setMetering(.spot)))
        #expect(await backend.applied.count == count)
        #expect(model.manual.settings == .automatic)
        #expect(model.manual.lightMeterMetering == .center)
    }

    @Test("A lens without Spot meters at Center with a remembered Spot, and ignores Spot")
    func fullAutoLensWithoutSpot() async {
        let (model, backend) = await fullAutoModel(lenses: [AutoFixtures.wide, AutoFixtures.fixedFocus])
        await model.send(.manual(.setMetering(.spot)))
        await model.send(.setLightMeterOpen(false))
        await model.send(.selectLens(AutoFixtures.fixedFocus.id))
        await model.send(.setLightMeterOpen(true))
        #expect(model.manual.settings.metering == .center)
        #expect(await backend.applied.last?.metering != .spot)
        let count = await backend.applied.count
        await model.send(.manual(.setMetering(.spot)))
        #expect(await backend.applied.count == count)
        #expect(model.manual.settings.metering == .center)
        // The choice stays for a lens that offers it.
        #expect(model.manual.lightMeterMetering == .spot)
        #expect(!model.manual.canMoveMeteringSpot)
        // Center chosen on this lens is remembered, though the camera already meters there.
        await model.send(.manual(.setMetering(.center)))
        #expect(model.manual.lightMeterMetering == .center)
        #expect(await backend.applied.count == count)
    }

    @Test("Turning Manual Controls on while the Light Meter is open in Spot starts at Center and all Auto")
    func fullAutoSpotThenManualControlsOn() async {
        let (model, backend) = await fullAutoModel()
        await model.send(.manual(.setMetering(.spot)))
        await model.send(.manual(.setEnabled(true)))
        #expect(model.manual.isEnabled)
        #expect(model.manual.settings == .automatic)
        #expect(await backend.applied.last?.metering == .center)
    }

    @Test("The camera starting again while the Light Meter is open in full auto Spot applies Spot again")
    func fullAutoSessionStartReappliesSpot() async throws {
        let (model, backend) = await fullAutoModel()
        await model.send(.manual(.setMetering(.spot)))
        let count = await backend.applied.count
        await model.manual.sessionDidStart()
        #expect(await backend.applied.count == count + 1)
        #expect(try #require(await backend.applied.last).metering == .spot)
    }

    @Test("A camera that refuses Spot in full auto keeps the previous Metering")
    func fullAutoRefusedSpot() async {
        let (model, _) = await fullAutoModel(applyErrors: [.configurationFailed])
        await model.send(.manual(.setMetering(.spot)))
        #expect(model.manual.settings.metering == .center)
        #expect(model.manual.lightMeterMetering == .center)
    }

    @Test("A camera that refuses the return to Center on close still leaves Center in the settings")
    func fullAutoRefusedClose() async {
        let (model, backend) = await fullAutoModel(applyErrors: [nil, .configurationFailed])
        await model.send(.manual(.setMetering(.spot)))
        await model.send(.setLightMeterOpen(false))
        #expect(model.manual.settings == .automatic)
        // The next change sends Center.
        await model.send(.auto(.focusAndExpose(at: FramePoint(x: 0.4, y: 0.4))))
        #expect(await backend.applied.last?.metering == .center)
    }

    @Test("A point tapped on the camera in full auto stays when the Light Meter closes")
    func fullAutoCameraTapStays() async throws {
        let (model, backend) = await fullAutoModel(open: false)
        let point = FramePoint(x: 0.3, y: 0.7)
        await model.send(.auto(.focusAndExpose(at: point)))
        await model.send(.setLightMeterOpen(true))
        await model.send(.manual(.setMetering(.spot)))
        #expect(model.manual.focusTarget?.viewfinderPoint == point)
        await model.send(.setLightMeterOpen(false))
        #expect(model.manual.focusTarget?.viewfinderPoint == point)
        let applied = try #require(await backend.applied.last)
        #expect(applied.metering == .center)
        #expect(applied.pointOfInterest?.point == point)
    }

    @Test("In full auto the spot doesn't move in Center, with the page closed, under AE/AF lock, or without an exposure point")
    func whenTheSpotCantMoveInFullAuto() async {
        let point = FramePoint(x: 0.1, y: 0.1)
        // Center.
        let (center, _) = await fullAutoModel()
        #expect(!center.manual.canMoveMeteringSpot)
        await center.send(.auto(.moveMeteringSpot(to: point)))
        #expect(center.manual.focusTarget == nil)
        // The page closed after Spot.
        let (closed, _) = await fullAutoModel()
        await closed.send(.manual(.setMetering(.spot)))
        await closed.send(.setLightMeterOpen(false))
        #expect(!closed.manual.canMoveMeteringSpot)
        await closed.send(.auto(.moveMeteringSpot(to: point)))
        #expect(closed.manual.focusTarget == nil)
        // AE/AF lock at a point.
        let (locked, _) = await fullAutoModel()
        await locked.send(.manual(.setMetering(.spot)))
        await locked.send(.auto(.lockFocusAndExposure(at: .center)))
        #expect(!locked.manual.canMoveMeteringSpot)
        await locked.send(.auto(.moveMeteringSpot(to: point)))
        #expect(locked.manual.focusTarget?.viewfinderPoint == .center)
        // Spot without an exposure point.
        let (basic, _) = await fullAutoModel(lenses: [ManualFixtures.wide])
        await basic.send(.manual(.setMetering(.spot)))
        #expect(basic.manual.settings.metering == .spot)
        #expect(!basic.manual.canMoveMeteringSpot)
    }
}
