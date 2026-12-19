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

    @Test func theScaleLabelsRunFromMinusThreeToPlusThree() {
        #expect(MeterLine.labeledStops == [-3, -2, -1, 0, 1, 2, 3])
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
        #expect(MeterText.shutter(1.0 / 640) == "1/640 s")
        #expect(MeterText.shutter(2) == "2 sec")
        #expect(MeterText.exactShutter(1 / 29.857) == "1/29.9 s")
        #expect(MeterText.exactShutter(2.4) == "2.4 sec")
        // The exact value keeps the digits that tell it from the nearest third (0.8 s).
        #expect(MeterText.exactShutter(0.7579) == "0.76 sec")
        #expect(MeterText.exactShutter(12.66) == "12.7 sec")
        #expect(MeterText.spokenShutter(1.0 / 640) == "1/640 second")
        #expect(MeterText.spokenShutter(2) == "2 seconds")
        #expect(MeterText.exactAperture(5.531) == "f/5.53")
        #expect(MeterText.value(1.0 / 30, of: .shutter) == "1/30 s")
        #expect(MeterText.value(160, of: .iso) == "160")
        #expect(MeterText.spokenValue(160, of: .iso) == "ISO 160")
        #expect(MeterText.spokenValue(2.8, of: .aperture) == "f/2.8")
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
            #expect(ImageRenderer(content: MeterRow(offset: offset).frame(width: 360)).uiImage != nil)
        }
        #expect(
            ImageRenderer(content: MeterScale(offset: 0).environment(\.isNightMode, true).frame(width: 360)).uiImage != nil)
    }
}
