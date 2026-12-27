import Foundation
import Testing

@testable import NopeCore

/// Measuring the white balance from a neutral surface (issue #418): the value, the states of a
/// measurement, and when one is refused.
@MainActor
struct WhiteBalanceMeasurementTests {
    typealias Fixtures = ManualFixtures

    /// Candlelight: below the dial's lowest temperature, with a tint beyond the dial's.
    static let candle = MeasuredWhiteBalance(temperature: 1900, tint: 160)

    /// A started camera with manual controls on, whose backend reports a measurement.
    func makeModel(
        lenses: [Lens] = [Fixtures.wide], measurement: Result<MeasuredWhiteBalance, CaptureError> = .success(candle),
        applyErrors: [CaptureError?] = [], enabled: Bool = true
    ) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: lenses, applyErrors: applyErrors, measurement: measurement)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        if enabled { await model.send(.manual(.setEnabled(true))) }
        return (model, backend)
    }

    func send(_ model: CameraModel, _ intents: ManualControlIntent...) async {
        for intent in intents { await model.send(.manual(intent)) }
    }

    // MARK: - The value

    @Test func aMeasuredValueIsUsedAsMeasuredAndADialedOneInsideTheDial() {
        let dialed = WhiteBalance(temperature: 1900, tint: 160)
        #expect(!dialed.isMeasured)
        #expect(dialed.forCamera == WhiteBalance(temperature: 2500, tint: 150))
        let measured = Self.candle.whiteBalance
        #expect(measured.isMeasured && measured.temperature == 1900 && measured.tint == 160)
        #expect(measured.forCamera == measured)
        #expect(measured.limited == WhiteBalance(temperature: 2500, tint: 150), "limited, it is a dialed one")
        #expect(measured != dialed)
        #expect(!Self.candle.isAtCameraLimit)
        #expect(MeasuredWhiteBalance(temperature: 5000, tint: 0, isAtCameraLimit: true).isAtCameraLimit)
    }

    @Test func theCameraIsAskedForTheMeasuredValue() {
        var settings = ManualSettings(whiteBalance: Self.candle.whiteBalance)
        #expect(DeviceControls(settings: settings, lens: Fixtures.wide).whiteBalance == .fixed(Self.candle.whiteBalance))
        settings.whiteBalance = WhiteBalance(temperature: 1900, tint: 160)
        #expect(
            DeviceControls(settings: settings, lens: Fixtures.wide).whiteBalance
                == .fixed(WhiteBalance(temperature: 2500, tint: 150)))
        #expect(DeviceControls(settings: settings, lens: Fixtures.bare).whiteBalance == .automatic)
    }

    @Test(arguments: [
        (5000.0, 0.0, true), (Double.nan, 0.0, false), (Double.infinity, 0.0, false), (5000.0, Double.nan, false),
        (5000.0, -Double.infinity, false), (0.0, 0.0, false), (-1.0, 0.0, false),
    ])
    func onlyFiniteValuesAboveZeroAreUsable(temperature: Double, tint: Double, isUsable: Bool) {
        #expect(MeasuredWhiteBalance(temperature: temperature, tint: tint).isUsable == isUsable)
    }

    @Test func onlyBeginAndTakeMeasure() {
        #expect(ManualControlIntent.beginWhiteBalanceMeasurement.measuresWhiteBalance)
        #expect(ManualControlIntent.takeWhiteBalanceMeasurement.measuresWhiteBalance)
        #expect(!ManualControlIntent.cancelWhiteBalanceMeasurement.measuresWhiteBalance)
        #expect(!ManualControlIntent.setAuto(.whiteBalance).measuresWhiteBalance)
    }

    // MARK: - When it is offered

    @Test func itIsOfferedOnlyWithManualControlsOnALensThatHoldsAWhiteBalance() async {
        let (model, _) = await makeModel()
        #expect(model.manual.canMeasureWhiteBalance && model.canMeasureWhiteBalance)
        #expect(model.manual.whiteBalanceMeasurement == .none)

        let (auto, autoBackend) = await makeModel(enabled: false)
        #expect(!auto.manual.canMeasureWhiteBalance && !auto.canMeasureWhiteBalance)
        await send(auto, .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(auto.manual.whiteBalanceMeasurement == .none && auto.manual.settings == .automatic)
        #expect(await autoBackend.measurementCount == 0)

        let (bare, bareBackend) = await makeModel(lenses: [Fixtures.bare])
        #expect(!bare.manual.canMeasureWhiteBalance)
        await send(bare, .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(bare.manual.whiteBalanceMeasurement == .none)
        #expect(await bareBackend.measurementCount == 0)
    }

    @Test func aCameraWithoutManualControlsMeasuresNothing() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: [Fixtures.wide]))
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend)
        await model.send(.start)
        await send(model, .setEnabled(true), .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(!model.manual.canMeasureWhiteBalance)
        #expect(model.manual.whiteBalanceMeasurement == .none)
    }

    @Test func nothingIsMeasuredWhileAFocusBracketHoldsTheControls() async {
        let (model, backend) = await makeModel()
        model.manual.holdsControls = true
        #expect(!model.manual.canMeasureWhiteBalance)
        await send(model, .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .none && model.manual.settings.whiteBalance == nil)
        #expect(await backend.measurementCount == 0)
    }

    @Test func aBackendThatCannotMeasureFails() async throws {
        let backend = NoFocusBackend()
        await #expect(throws: CaptureError.configurationFailed) { try await backend.measureWhiteBalance() }
    }

    // MARK: - Measure, Set and Cancel

    @Test func beginShowsTheBoxAndChangesNothingOnTheCamera() async {
        let (model, backend) = await makeModel()
        await send(model, .beginWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .aiming)
        #expect(model.manual.settings == .automatic)
        #expect(await backend.applied.isEmpty)
        #expect(await backend.measurementCount == 0)
        await send(model, .cancelWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .none)
        #expect(model.manual.settings == .automatic)
        #expect(await backend.applied.isEmpty)
    }

    @Test func setHoldsTheMeasuredValue() async {
        let (model, backend) = await makeModel()
        await send(model, .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .held)
        #expect(model.manual.settings.whiteBalance == Self.candle.whiteBalance)
        #expect(model.manual.settings.isManual(.whiteBalance))
        #expect(model.manual.value(of: .whiteBalance) == 1900 && model.manual.tint == 160)
        #expect(await backend.measurementCount == 1)
        #expect(await backend.applied.map(\.whiteBalance) == [.fixed(Self.candle.whiteBalance)])
        // The same value measured again is held again.
        await send(model, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .held)
        #expect(await backend.measurementCount == 2)
        await send(model, .cancelWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .none, "the result line is dismissed")
        #expect(model.manual.settings.whiteBalance == Self.candle.whiteBalance, "and the value stays")
    }

    @Test func aShortcutMeasuresWithoutTheBox() async {
        let limited = MeasuredWhiteBalance(temperature: 12_000, tint: -3, isAtCameraLimit: true)
        let (model, _) = await makeModel(measurement: .success(limited))
        await send(model, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .heldAtCameraLimit)
        #expect(model.manual.settings.whiteBalance == limited.whiteBalance)
    }

    @Test(arguments: [
        Result<MeasuredWhiteBalance, CaptureError>.failure(.configurationFailed), .failure(.notRunning),
        .success(MeasuredWhiteBalance(temperature: .nan, tint: 0)),
    ])
    func aMeasurementWithoutAUsableValueChangesNothing(measurement: Result<MeasuredWhiteBalance, CaptureError>) async {
        let (model, backend) = await makeModel(measurement: measurement)
        await send(model, .setValue(.whiteBalance, 4000), .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .failed)
        #expect(model.manual.settings.whiteBalance == WhiteBalance(temperature: 4000))
        #expect(await backend.applied.count == 1, "only the dialed value was sent")
    }

    @Test func aValueTheCameraRefusesIsNotKept() async {
        let (model, _) = await makeModel(applyErrors: [.configurationFailed])
        await send(model, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .failed)
        #expect(model.manual.settings.whiteBalance == nil)
    }

    // MARK: - What ends it

    @Test(arguments: [
        ManualControlIntent.setValue(.whiteBalance, 4000), .setTint(10), .setWhiteBalancePreset(.shade),
        .step(.whiteBalance, by: 1), .allAuto, .setEnabled(false),
    ])
    func anotherWhiteBalanceEndsAiming(intent: ManualControlIntent) async {
        let (model, _) = await makeModel()
        await send(model, .beginWhiteBalanceMeasurement, intent)
        #expect(model.manual.whiteBalanceMeasurement == .none)
    }

    @Test(arguments: [
        ManualControlIntent.setValue(.whiteBalance, 4000), .setTint(10), .setWhiteBalancePreset(.shade),
        .step(.whiteBalance, by: 1), .setAuto(.whiteBalance), .allAuto, .setEnabled(false),
    ])
    func anotherWhiteBalanceEndsTheResultAndTheMark(intent: ManualControlIntent) async {
        let (model, _) = await makeModel()
        await send(model, .takeWhiteBalanceMeasurement, intent)
        #expect(model.manual.whiteBalanceMeasurement == .none)
        #expect(model.manual.settings.whiteBalance?.isMeasured != true)
        if let balance = model.manual.settings.whiteBalance {
            #expect(balance == balance.limited, "a dialed value is inside the dial's ranges")
        }
    }

    @Test func otherControlsLeaveTheMeasurementAlone() async {
        let (model, _) = await makeModel()
        await send(model, .beginWhiteBalanceMeasurement, .setValue(.iso, 100), .setAuto(.whiteBalance))
        #expect(model.manual.whiteBalanceMeasurement == .aiming, "the white balance was already automatic")
        await send(model, .takeWhiteBalanceMeasurement, .setValue(.focus, 0.3), .setMetering(.spot))
        #expect(model.manual.whiteBalanceMeasurement == .held)
        #expect(model.manual.settings.whiteBalance == Self.candle.whiteBalance)
    }

    @Test func anotherLensEndsTheMeasurementAndKeepsTheValue() async {
        let (model, _) = await makeModel(lenses: [Fixtures.wide, Fixtures.basicLens])
        await send(model, .takeWhiteBalanceMeasurement, .beginWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .aiming)
        await model.send(.selectLens(Fixtures.basicLens.id))
        #expect(model.manual.whiteBalanceMeasurement == .none)
        #expect(model.manual.settings.whiteBalance == Self.candle.whiteBalance)
    }

    @Test func stoppingToAimLeavesAResult() async {
        let (model, _) = await makeModel()
        await send(model, .takeWhiteBalanceMeasurement)
        model.manual.stopAimingWhiteBalance()
        #expect(model.manual.whiteBalanceMeasurement == .held)
        await send(model, .beginWhiteBalanceMeasurement)
        model.manual.stopAimingWhiteBalance()
        #expect(model.manual.whiteBalanceMeasurement == .none)
    }

    // MARK: - Recordings

    /// A camera in Video with manual controls on, whose one lens records one format.
    func makeVideoModel(_ format: VideoFormat) async -> CameraModel {
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [Fixtures.wide]),
            recordable: VideoCapabilities(options: [Fixtures.wide.id: [VideoFixture.option(format)]]),
            capturePreference: .bayerRAWWhereAvailable)
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.send(.manual(.setEnabled(true)))
        return model
    }

    @Test func aRecordingThatHoldsItsWhiteBalanceTakesNoMeasurement() async {
        let model = await makeVideoModel(.proResRAW)
        #expect(model.canMeasureWhiteBalance, "before the recording")
        await send(model, .beginWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .aiming)
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive)
        #expect(model.manual.whiteBalanceMeasurement == .none, "the box closes")
        #expect(!model.canMeasureWhiteBalance && model.manual.canMeasureWhiteBalance)
        await send(model, .beginWhiteBalanceMeasurement, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .none)
        #expect(model.manual.settings.whiteBalance == nil)
        await send(model, .cancelWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .none)
    }

    @Test func anyOtherRecordingTakesOne() async {
        let model = await makeVideoModel(.standard)
        await send(model, .beginWhiteBalanceMeasurement)
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive)
        #expect(model.manual.whiteBalanceMeasurement == .aiming)
        #expect(model.canMeasureWhiteBalance)
        await send(model, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .held)
        #expect(model.manual.settings.whiteBalance == SimulatedCaptureBackend.placeholderMeasuredWhiteBalance.whiteBalance)
    }

    @Test func aMeasuredValueReplacesTheHeldAutomaticOne() async {
        let model = await makeVideoModel(.proResRAW)
        #expect(model.holdsAutomaticWhiteBalance)
        await send(model, .takeWhiteBalanceMeasurement)
        #expect(model.manual.whiteBalanceMeasurement == .held)
        #expect(!model.holdsAutomaticWhiteBalance)
    }

    // MARK: - From Shortcuts

    /// Performs one request on a camera screen and returns how it ended.
    func run(_ request: ShortcutRequest, on model: CameraModel) async -> ShortcutOutcome {
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox, settings: nil) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        return await inbox.submit(request)
    }

    @Test func theRequestNeedsTheCameraAndIsAGatedChange() {
        #expect(ShortcutRequest.measureWhiteBalance.outcomeWithoutCameraScreen == nil)
        #expect(!ShortcutRequest.measureWhiteBalance.isInstant)
        #expect(AssistantAction.measureWhiteBalance.kind == .changes)
        #expect(AssistantAction.measureWhiteBalance.isGated)
    }

    @Test func aShortcutMeasuresAndSetsTheWhiteBalance() async {
        let (model, backend) = await makeModel(measurement: .success(MeasuredWhiteBalance(temperature: 5300, tint: 10)))
        #expect(await run(.measureWhiteBalance, on: model) == .whiteBalanceMeasured(isAtCameraLimit: false))
        #expect(model.manual.settings.whiteBalance == WhiteBalance(temperature: 5300, tint: 10, isMeasured: true))
        #expect(await backend.measurementCount == 1)
    }

    @Test func aShortcutSaysWhenTheCameraIsAtItsLimit() async {
        let limited = MeasuredWhiteBalance(temperature: 1900, tint: 160, isAtCameraLimit: true)
        let (model, _) = await makeModel(measurement: .success(limited))
        #expect(await run(.measureWhiteBalance, on: model) == .whiteBalanceMeasured(isAtCameraLimit: true))
    }

    @Test func aShortcutSaysWhenNothingWasMeasured() async {
        let (model, _) = await makeModel(measurement: .failure(.captureFailed))
        #expect(await run(.measureWhiteBalance, on: model) == .whiteBalanceNotMeasured)
        #expect(model.manual.settings.whiteBalance == nil)
    }

    @Test func aShortcutSaysWhenNoMeasurementIsOffered() async {
        let (model, backend) = await makeModel(enabled: false)
        #expect(await run(.measureWhiteBalance, on: model) == .whiteBalanceMeasurementUnavailable)
        #expect(await backend.measurementCount == 0)
        let denied = CameraModel(
            driveOptions: .test, timingOptions: .test,
            backend: ScriptedBackend(permission: .denied, capabilities: CameraModelTests.oneLens), saver: CameraModelTests.saver())
        await denied.send(.start)
        #expect(await run(.measureWhiteBalance, on: denied) == .cameraUnavailable(.permissionDenied))
    }

    // MARK: - The simulated camera

    @Test func theSimulatedCameraReportsItsMeasurement() async throws {
        func backend(_ measured: MeasuredWhiteBalance?, error: CaptureError? = nil) -> SimulatedCaptureBackend {
            SimulatedCaptureBackend(
                permission: .authorized, captureError: error, measuredWhiteBalance: measured,
                capturePreference: .bayerRAWWhereAvailable)
        }
        let standard = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        #expect(try await standard.measureWhiteBalance() == SimulatedCaptureBackend.placeholderMeasuredWhiteBalance)
        #expect(try await backend(Self.candle).measureWhiteBalance() == Self.candle)
        await #expect(throws: CaptureError.configurationFailed) { try await backend(nil).measureWhiteBalance() }
        await #expect(throws: CaptureError.captureFailed) {
            try await backend(Self.candle, error: .captureFailed).measureWhiteBalance()
        }
    }
}
