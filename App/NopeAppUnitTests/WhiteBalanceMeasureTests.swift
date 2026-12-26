import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Measuring the white balance from a gray card: its words, its box and what VoiceOver says (issue
/// #418). When a measurement is offered and what it holds are the package's
/// (`WhiteBalanceMeasurementTests`).
@MainActor
struct WhiteBalanceMeasureTests {
    /// A camera with manual controls on, whose simulated measurement is 4,300 K with tint 12.
    func manualModel() async -> CameraModel {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [ReadoutWidthTests.wide]),
                capturePreference: .bayerRAWWhereAvailable))
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        return model
    }

    // MARK: - The box

    @Test func theBoxIsInTheMiddle() {
        let box = WhiteBalanceMeasureText.box(side: 0.5)
        #expect(box == GuideRectangle(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
    }

    @Test func aSideOutsideThePictureIsLimited() {
        #expect(WhiteBalanceMeasureText.box(side: 2) == .whole)
        #expect(WhiteBalanceMeasureText.box(side: -1) == GuideRectangle(x: 0.5, y: 0.5, width: 0, height: 0))
    }

    @Test func theAppsBoxCoversHalfOfThePicturesArea() {
        let box = WhiteBalanceMeasureText.box(side: ViewfinderConfig.whiteBalanceBoxSide)
        #expect(abs(box.width * box.height - 0.5) < 0.01)
        #expect(abs(box.x + box.width / 2 - 0.5) < 1e-9 && abs(box.y + box.height / 2 - 0.5) < 1e-9)
    }

    // MARK: - The line under the sliders

    /// The box's Set and Cancel are in the White Balance dial, so aiming ends when that dial closes
    /// or another opens; a result's line is left alone.
    @Test func aimingEndsWhenTheWhiteBalanceDialCloses() {
        #expect(WhiteBalanceMeasureText.endsAiming(.aiming, openControl: nil))
        #expect(WhiteBalanceMeasureText.endsAiming(.aiming, openControl: .iso))
        #expect(!WhiteBalanceMeasureText.endsAiming(.aiming, openControl: .whiteBalance))
        for measurement in [WhiteBalanceMeasurement.none, .held, .heldAtCameraLimit, .failed] {
            #expect(!WhiteBalanceMeasureText.endsAiming(measurement, openControl: nil))
        }
    }

    @Test func theLineSaysWhereTheMeasurementStands() {
        typealias Words = WhiteBalanceMeasureText
        #expect(Words.line(for: .none, isMeasured: false) == nil)
        #expect(Words.line(for: .none, isMeasured: true) == ControlText.measured)
        #expect(Words.line(for: .held, isMeasured: true) == ControlText.measured)
        #expect(Words.line(for: .held, isMeasured: false) == nil)
        for isMeasured in [false, true] {
            #expect(Words.line(for: .aiming, isMeasured: isMeasured) == Words.aiming)
            #expect(Words.line(for: .heldAtCameraLimit, isMeasured: isMeasured) == Words.atCameraLimit)
            #expect(Words.line(for: .failed, isMeasured: isMeasured) == Words.failed)
        }
    }

    @Test func noSentenceSaysTheSurfaceWasChecked() {
        // The camera gives no sign that the surface is neutral, so no text may claim a check.
        for words in [WhiteBalanceMeasureText.aiming, WhiteBalanceMeasureText.atCameraLimit, WhiteBalanceMeasureText.failed] {
            #expect(!words.isEmpty)
            #expect(!words.localizedCaseInsensitiveContains("checked"))
            #expect(!words.localizedCaseInsensitiveContains("accurate"))
        }
    }

    // MARK: - What VoiceOver says

    @Test func nothingIsSaidBeforeAMeasurementEnds() {
        let balance = WhiteBalance(temperature: 5300, tint: 10, isMeasured: true)
        #expect(WhiteBalanceMeasureText.announcement(for: .none, whiteBalance: balance) == nil)
        #expect(WhiteBalanceMeasureText.announcement(for: .aiming, whiteBalance: balance) == nil)
        #expect(WhiteBalanceMeasureText.announcement(for: .held, whiteBalance: nil) == nil)
        #expect(WhiteBalanceMeasureText.announcement(for: .heldAtCameraLimit, whiteBalance: nil) == nil)
    }

    @Test func aResultSaysTheTemperatureAndTheTint() throws {
        let balance = WhiteBalance(temperature: 5300.4, tint: 9.6, isMeasured: true)
        let said = try #require(WhiteBalanceMeasureText.announcement(for: .held, whiteBalance: balance))
        #expect(said.contains(ControlText.value(5300, of: .whiteBalance)))
        #expect(said.contains(10.formatted()))
        #expect(!said.contains(WhiteBalanceMeasureText.atCameraLimit))
    }

    @Test func aResultAtTheCamerasLimitSaysSoAfterTheValue() throws {
        let balance = WhiteBalance(temperature: 1900, tint: 0, isMeasured: true)
        let plain = try #require(WhiteBalanceMeasureText.announcement(for: .held, whiteBalance: balance))
        let said = try #require(WhiteBalanceMeasureText.announcement(for: .heldAtCameraLimit, whiteBalance: balance))
        #expect(said == plain + " " + WhiteBalanceMeasureText.atCameraLimit)
    }

    @Test func aFailureIsSaid() {
        #expect(WhiteBalanceMeasureText.announcement(for: .failed, whiteBalance: nil) == WhiteBalanceMeasureText.failed)
    }

    // MARK: - The dial

    @Test func aMeasuredValueIsSpokenAsMeasured() async {
        let model = await manualModel()
        await model.send(.manual(.setValue(.whiteBalance, 5000)))
        #expect(SlotValue.spoken(for: .whiteBalance, in: model.manual).contains(ControlText.mode(isManual: true)))
        await model.send(.manual(.takeWhiteBalanceMeasurement))
        #expect(model.manual.settings.whiteBalance?.isMeasured == true)
        let spoken = SlotValue.spoken(for: .whiteBalance, in: model.manual)
        #expect(spoken.contains(ControlText.measured))
        #expect(spoken.contains(ControlText.value(4300, of: .whiteBalance)))
        // The recording's held value comes first, and other controls never say it.
        #expect(SlotValue.spoken(for: .whiteBalance, in: model.manual, isHeld: true).contains(ControlText.held))
        #expect(!SlotValue.spoken(for: .iso, in: model.manual).contains(ControlText.measured))
    }

    @Test func theRowDrawsInEveryState() async {
        let model = await manualModel()
        await model.send(.manual(.beginWhiteBalanceMeasurement))
        #expect(model.manual.whiteBalanceMeasurement == .aiming)
        #expect(ImageRenderer(content: WhiteBalanceMeasureRow(model: model)).uiImage != nil)
        #expect(ImageRenderer(content: TintAndPresets(model: model)).uiImage != nil)
        await model.send(.manual(.takeWhiteBalanceMeasurement))
        #expect(model.manual.whiteBalanceMeasurement == .held)
        #expect(ImageRenderer(content: WhiteBalanceMeasureRow(model: model)).uiImage != nil)
    }
}
