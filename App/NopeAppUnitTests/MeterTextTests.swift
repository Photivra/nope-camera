import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Light Meter's texts and the scale's geometry (issue #184; docs/design/release-1.1.md, 36.2,
/// 36.3 and 36.5), in the English the tests run in.
@MainActor
struct MeterTextTests {
    /// The design's reading: ISO 400 at 1/250 s, 1.3 stops over.
    static let reading = MeterReading(iso: 400, shutter: 1.0 / 250, aperture: 1.5, offset: 1.3, bias: 0, range: .within)

    /// The Metering row's value names the mode in use (issue #306), so the UI tests and
    /// VoiceOver can tell that a choice took.
    @Test func theMeteringRowsValueIsTheModesName() {
        #expect(LightMeterText.meteringValue(.center) == "Center")
        #expect(LightMeterText.meteringValue(.spot) == "Spot")
        #expect(LightMeterText.meteringValue(.wholeFrame) == "Whole Frame")
        for mode in MeteringMode.allCases {
            #expect(LightMeterText.meteringValue(mode) == ControlText.name(mode))
        }
    }

    @Test func theScaleNumberHasOneDecimalAndItsSignAndIsZeroWhenItMatches() {
        #expect(MeterText.number(1.3) == "+1.3")
        #expect(MeterText.number(-2) == "-2.0")
        #expect(MeterText.number(4.7) == "+4.7")
        #expect(MeterText.number(0.1) == "0")
        #expect(MeterText.number(-0.16) == "0")
        #expect(MeterText.number(0.2) == "+0.2")
    }

    @Test func theScalesEndsHaveTheirSigns() {
        #expect(MeterText.stop(-3) == "-3")
        #expect(MeterText.stop(0) == "0")
        #expect(MeterText.stop(3) == "+3")
    }

    @Test func voiceOverSaysOverUnderOrMatches() {
        #expect(MeterText.spoken(1.3) == "Meter, 1.3 stops over")
        #expect(MeterText.spoken(-2) == "Meter, 2.0 stops under")
        #expect(MeterText.spoken(0.05) == "Matches the meter")
    }

    @Test func theLineIsLaidOutFromTheLeft() {
        #expect(MeterLine.x(of: -3, width: 300) == 0)
        #expect(MeterLine.x(of: 0, width: 300) == 150)
        #expect(MeterLine.x(of: 3, width: 300) == 300)
        #expect(MeterLine.x(of: 1, width: 300) == 200)
    }

    @Test func exposureValuesAndShutterTimes() {
        #expect(MeterText.exposureValue(8.94) == "EV 8.9")
        #expect(ControlText.shutter(1.0 / 640) == "1/640 s")
        #expect(ControlText.shutter(2) == "2 s")
        #expect(ControlText.shutter(1.0 / 8000) == "1/8000 s", "no separator, as on cameras")
        #expect(MeterText.exactShutter(1 / 29.857) == "1/29.9 s")
        #expect(MeterText.exactShutter(2.4) == "2.4 s")
        // The exact value keeps the digits that tell it from the nearest third (0.8 s).
        #expect(MeterText.exactShutter(0.7579) == "0.76 s")
        #expect(MeterText.exactShutter(12.66) == "12.7 s")
        #expect(MeterText.spokenShutter(1.0 / 640) == "1/640 second")
        #expect(MeterText.spokenShutter(2) == "2 seconds")
        #expect(MeterText.exactAperture(5.531) == "f/5.53")
        #expect(ControlText.value(1.0 / 30, of: .shutter) == "1/30 s")
        #expect(ControlText.shutter(29.5) == "29.5 s")
        #expect(MeterText.spokenValue(160, of: .iso) == "ISO 160")
        #expect(MeterText.spokenValue(2.8, of: .aperture) == "f/2.8")
    }

    /// The ISO worked out for another camera (issue #256; `docs/plans/1.2.0-developer-base.md`,
    /// 5.9, and the maintainer's choice of 2026-12-22): "400" under the "ISO" label, over "Exact: ISO 387", the exact value alone outside 25 to 6400, three
    /// significant figures, and one decimal place below ISO 1.
    @Test func isoResults() {
        #expect(MeterText.iso("400") == "ISO 400")
        #expect(MeterText.exactISONumber(387.4) == "387")
        #expect(MeterText.exactISONumber(12.34) == "12.3")
        #expect(MeterText.exactISONumber(12) == "12")
        #expect(MeterText.exactISONumber(1) == "1")
        #expect(MeterText.exactISONumber(25_637) == "25,600")
        #expect(MeterText.exactISONumber(0.43) == "0.4")
        #expect(MeterText.exactISONumber(0.96) == "1.0")

        let calculator = LightMeterCalculator()
        calculator.choices.calculates = .iso
        calculator.choices.aperture = 8
        calculator.choices.shutter = 1.0 / 125
        func exposureValue(for iso: Double) -> Double {
            LightMeter.exposureValue(iso: iso, shutter: 1.0 / 125, aperture: 8, offset: 0)
        }
        let rounded = LightMeterText.result(calculator.result(for: exposureValue(for: 387)), of: .iso)
        #expect(rounded == LightMeterText.Result(value: "400", exact: "ISO 387", number: "400"))
        #expect(LightMeterText.spokenISOResult(rounded) == "ISO, 400. Nearest third of a stop. Exact: ISO 387.")
        let top = LightMeterText.result(calculator.result(for: exposureValue(for: 6400)), of: .iso)
        #expect(top.value == "6,400")
        let low = LightMeterText.result(calculator.result(for: exposureValue(for: 12)), of: .iso)
        #expect(low == LightMeterText.Result(value: "12", exact: nil, number: "12"))
        #expect(LightMeterText.spokenISOResult(low) == "ISO, 12.")
        let high = LightMeterText.result(calculator.result(for: exposureValue(for: 25_600)), of: .iso)
        #expect(high.value == "25,600")
        #expect(high.exact == nil)
        let belowOne = LightMeterText.result(calculator.result(for: exposureValue(for: 0.4)), of: .iso)
        #expect(belowOne.value == "0.4")
    }

    /// The shutter and aperture results keep 1.1.0's texts.
    @Test func shutterAndApertureResults() {
        let calculator = LightMeterCalculator()
        calculator.choices.iso = 400
        // EV 8.9 at ISO 400 and f/8: 1/29.9 s, nearest third 1/30 s (the design's figure).
        let shutter = LightMeterText.result(calculator.result(for: 8.9), of: .shutter)
        #expect(shutter.value == "1/30 s")
        #expect(shutter.exact == "1/29.9 s")
        // EV 15 at ISO 100 and 1/125 s: f/16.19, nearest third f/16.
        calculator.choices.iso = 100
        calculator.choices.calculates = .aperture
        calculator.choices.shutter = 1.0 / 125
        let aperture = LightMeterText.result(calculator.result(for: 15), of: .aperture)
        #expect(aperture.value == "f/16")
        #expect(aperture.exact == "f/16.19")
        // EV −4 at ISO 100 and f/8: 1024 s, outside the series, so the exact value alone.
        calculator.choices.calculates = .shutter
        let outside = LightMeterText.result(calculator.result(for: -4), of: .shutter)
        #expect(outside.exact == nil)
        #expect(outside.value == MeterText.exactShutter(1024))
        #expect(outside.number == outside.value)
        // EV 20 at ISO 100 and 30 s: f/5,600, outside f/1 to f/32.
        calculator.choices.calculates = .aperture
        calculator.choices.shutter = 30
        let outsideAperture = LightMeterText.result(calculator.result(for: 20), of: .aperture)
        #expect(outsideAperture.exact == nil)
        #expect(outsideAperture.value.hasPrefix("f/"))
    }

    @Test func thisPhotosLines() {
        #expect(LightMeterText.now(Self.reading) == "1/250 s · ISO 400 · +1.3")
        let shutter = MeterSuggestion(control: .shutter, value: 1.0 / 640, isReachable: true)
        let iso = MeterSuggestion(control: .iso, value: 160, isReachable: true)
        let aperture = MeterSuggestion(control: .aperture, value: 2.8, isReachable: true)
        #expect(LightMeterText.suggestion(shutter, reading: Self.reading) == "1/640 s at ISO 400")
        #expect(LightMeterText.suggestion(iso, reading: Self.reading) == "ISO 160 at 1/250 s")
        #expect(LightMeterText.suggestion(aperture, reading: Self.reading) == "f/2.8 at 1/250 s · ISO 400")
        #expect(LightMeterText.use(shutter) == "Use 1/640 second")
        #expect(LightMeterText.use(iso) == "Use ISO 160")
    }

    @Test func theViewsDraw() {
        for offset in [-4.7, -1, 0, 1.3, 4.7] {
            #expect(ImageRenderer(content: MeterScale(offset: offset).frame(width: 360)).uiImage != nil)
            let scale = MeterScale(offset: offset).frame(width: 360).fixedSize(horizontal: false, vertical: true)
            #expect(ImageRenderer(content: scale).uiImage?.size.height == MeterScale.height)
            #expect(ImageRenderer(content: MeterRow(offset: offset).frame(width: 360)).uiImage != nil)
        }
        #expect(
            ImageRenderer(content: MeterScale(offset: 0).environment(\.isNightMode, true).frame(width: 360)).uiImage != nil)
    }
}
