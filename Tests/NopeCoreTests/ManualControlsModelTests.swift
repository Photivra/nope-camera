import Foundation
import Testing

@testable import NopeCore

/// Manual controls through `CameraModel`, against a scripted backend: every mode, rule and limit.
@MainActor
struct ManualControlsModelTests {
    typealias Fixtures = ManualFixtures

    /// A started camera on the first lens, with manual controls on unless `enabled` is false.
    func makeModel(
        lenses: [Lens] = [Fixtures.wide], enabled: Bool = true, applyErrors: [CaptureError?] = [],
        bracketError: CaptureError? = nil, sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }
    ) async -> (CameraModel, ScriptedManualBackend) {
        let backend = ScriptedManualBackend(lenses: lenses, applyErrors: applyErrors, bracketError: bracketError)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: sleep)
        await model.send(.start)
        if enabled { await model.send(.manual(.setEnabled(true))) }
        return (model, backend)
    }

    /// Delivers readings to the model and ends the stream.
    func deliver(_ readings: ExposureReading..., to model: CameraModel, from backend: ScriptedManualBackend) async {
        for reading in readings { backend.emit(reading) }
        backend.finishReadings()
        await model.manual.observeReadings()
    }

    /// An attached camera that couldn't start reports ISO 0, f/0 and a time that isn't a number: seen in
    /// ProRes RAW on an iPhone 18 Pro (2026-12-29), where the controls read "1/NaN".
    @Test(arguments: [(0.0, Double.nan), (100, .nan), (0, 0.01), (100, 0), (.infinity, 0.01), (100, .infinity), (-1, 0.01)])
    func valuesOfACameraWithoutAPictureAreNoReading(iso: Double, duration: Double) async {
        func reading(_ iso: Double, _ duration: Double) -> ExposureReading {
            ExposureReading(
                iso: iso, exposureDuration: duration, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8, whiteBalance: nil)
        }
        let (model, backend) = await makeModel()
        await deliver(reading(100, 0.01), reading(iso, duration), to: model, from: backend)
        #expect(model.manual.reading == nil)
        #expect(model.manual.value(of: .shutter) == nil)
        #expect(model.manual.lastReading == reading(100, 0.01))
    }

    func send(_ model: CameraModel, _ intents: ManualControlIntent...) async {
        for intent in intents { await model.send(.manual(intent)) }
    }

    // MARK: - Defaults and the option

    @Test func defaultsAreFullAutoAndHidden() {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [Fixtures.wide]))
        let manual = model.manual
        #expect(manual.isSupported)
        #expect(!manual.isEnabled)
        #expect(manual.settings == .automatic)
        #expect(manual.reading == nil)
        #expect(manual.bracket == nil)
        #expect(manual.interval == .standard)
        #expect(manual.intervalProgress == nil)
        #expect(manual.lens == nil)
        #expect(manual.capabilities == .none)
        #expect(manual.bracketFrameCounts.isEmpty)
        #expect(manual.tint == 0)
        #expect(ManualControl.allCases.allSatisfy { manual.availability(of: $0) == .unavailable })
        #expect(ManualControl.allCases.allSatisfy { manual.scale(for: $0) == nil })
        #expect(manual.value(of: .exposureCompensation) == 0)
        for control in [ManualControl.iso, .shutter, .aperture, .focus, .whiteBalance] {
            #expect(manual.value(of: control) == nil)
        }
        #expect(!model.isCleanView)
    }

    @Test func aBackendWithoutManualControlsIsNotSupported() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: DeviceCapabilities(lenses: [Fixtures.wide])))
        #expect(!model.manual.isSupported)
        await model.manual.observeReadings()
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setValue(.iso, 400)))
        #expect(model.manual.settings.iso == 400)
    }

    @Test func intentsAreIgnoredWhileOff() async {
        let (model, backend) = await makeModel(enabled: false)
        await send(model, .setValue(.iso, 400), .setBracket(BracketSettings(frameCount: 3, step: 1)))
        #expect(model.manual.settings == .automatic)
        // A bracket works in full auto (docs/design/BRACKETING.md, decision 2).
        #expect(model.manual.bracket == BracketSettings(frameCount: 3, step: 1))
        await send(model, .setInterval(IntervalSettings(interval: 5, count: 3)))
        #expect(model.manual.interval == IntervalSettings(interval: 5, count: 3))
        #expect(await backend.applied.isEmpty)
    }

    @Test func intervalShootingRunsInFullAuto() async {
        let (model, backend) = await makeModel(enabled: false)
        await send(model, .setInterval(IntervalSettings(interval: 5, count: 2)), .startInterval)
        await waitForSeries(model)
        // Each photo is a full-auto photo: no manual control was applied.
        #expect(await backend.captureCount == 2)
        #expect(await backend.applied.isEmpty)
        #expect(!model.manual.isEnabled)
    }

    @Test func turningOnStartsReadingsAndOffReturnsToFullAuto() async {
        let (model, backend) = await makeModel()
        await send(model, .setEnabled(true))
        // Readings start with the camera, for full auto's aids, and stay on.
        #expect(await backend.readingSwitches == [true])
        await send(model, .setValue(.iso, 400), .setBracket(BracketSettings(frameCount: 3, step: 1)))
        await send(model, .setEnabled(false))
        #expect(!model.manual.isEnabled)
        #expect(model.manual.settings == .automatic)
        // The bracket stays on, planned around the camera's reading from now on.
        #expect(model.manual.bracket == BracketSettings(frameCount: 3, step: 1))
        #expect(await backend.readingSwitches == [true])
        #expect(await backend.applied.last == .automatic)
        let count = await backend.applied.count
        await send(model, .setEnabled(true), .setEnabled(false))
        #expect(await backend.applied.count == count)
    }

    // MARK: - Manual Controls start on Auto (issue #247)

    @Test func turningOnFromFullAutoStartsWithEveryControlOnAuto() async {
        let (model, backend) = await makeModel(enabled: false)
        // Exposure set in full auto, with Q's Exposure tile.
        await model.send(.auto(.setExposureCompensation(1)))
        #expect(model.manual.settings.exposureCompensation == 1)
        #expect(await backend.applied.last?.exposure == .automatic(compensation: 1))
        await send(model, .setEnabled(true))
        #expect(model.manual.settings == .automatic)
        #expect(model.manual.settings.exposureMode == .program)
        #expect(model.manual.value(of: .exposureCompensation) == 0)
        // The camera is asked for a compensation of 0.
        #expect(await backend.applied.last?.exposure == .automatic(compensation: 0))
    }

    @Test func turningOnAgainAfterSettingValuesStartsOnAuto() async {
        let (model, _) = await makeModel()
        await send(
            model, .setValue(.iso, 400), .setValue(.shutter, 1.0 / 250), .setValue(.focus, 0.3),
            .setWhiteBalancePreset(.cloudy), .setMetering(.spot), .setFocusLock(true))
        #expect(model.manual.settings != .automatic)
        await send(model, .setEnabled(false), .setEnabled(true))
        #expect(model.manual.settings == .automatic)
        #expect(model.manual.settings.exposureMode == .program)
        // Exposure set in full auto in between goes back to 0 too, every time.
        await send(model, .setEnabled(false))
        await model.send(.auto(.setExposureCompensation(-0.7)))
        await send(model, .setEnabled(true))
        #expect(model.manual.settings == .automatic)
    }

    @Test func turningOffThenOnAgainStartsOnAuto() async {
        // Turning Manual Controls off (as Factory Defaults does) and an Exposure value set in full
        // auto meanwhile leave nothing behind: the next turn on starts on Auto. A preset holds no
        // manual value, so applying one sends no manual intent.
        let (model, backend) = await makeModel()
        await send(model, .setValue(.exposureCompensation, 2), .setValue(.iso, 800))
        await send(model, .setEnabled(false))
        #expect(model.manual.settings == .automatic)
        await model.send(.auto(.setExposureCompensation(1)))
        await send(model, .setEnabled(true))
        #expect(model.manual.settings == .automatic)
        #expect(await backend.applied.last?.exposure == .automatic(compensation: 0))
    }

    @Test func turningOnWithNothingCarriedInSendsNothingNew() async {
        let (model, backend) = await makeModel(enabled: false)
        let count = await backend.applied.count
        await send(model, .setEnabled(true))
        #expect(await backend.applied.count == count)
    }

    @Test func readingsShowInAutoSlotsAndAreIgnoredWhileOff() async {
        let (model, backend) = await makeModel(enabled: false)
        await deliver(Fixtures.reading, to: model, from: backend)
        #expect(model.manual.reading == nil)

        let (onModel, onBackend) = await makeModel()
        await deliver(Fixtures.reading, to: onModel, from: onBackend)
        let manual = onModel.manual
        #expect(manual.reading == Fixtures.reading)
        #expect(manual.value(of: .iso) == 200)
        #expect(manual.value(of: .shutter) == 0.01)
        #expect(manual.value(of: .aperture) == 1.5)
        #expect(manual.value(of: .focus) == 0.8)
        #expect(manual.value(of: .whiteBalance) == 4000)
        #expect(manual.tint == 10)
    }

    /// Q's Light Meter tile opens the page in full auto (issue #245; design 22, decision 133):
    /// the reading is kept while the page is open, and cleared when it closes, so nothing else
    /// starts reading it.
    @Test func fullAutoKeepsTheReadingOnlyWhileTheLightMeterIsOpen() async {
        let (model, backend) = await makeModel(enabled: false)
        await model.send(.setLightMeterOpen(true))
        #expect(model.manual.reading == nil, "no reading yet to start from")
        await deliver(Fixtures.reading, to: model, from: backend)
        #expect(model.manual.reading == Fixtures.reading)
        #expect(model.manual.meterReading != nil)
        await model.send(.setLightMeterOpen(false))
        #expect(model.manual.reading == nil)
        #expect(model.manual.meterReading == nil)
        #expect(!model.manual.isEnabled)
    }

    /// The hardware sends a reading only when a value changes, so the page opened in full auto
    /// starts from the camera's last reading; a new lens drops it.
    @Test func openingTheLightMeterInFullAutoStartsFromTheLastReading() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.wide, Fixtures.basicLens], enabled: false)
        await deliver(Fixtures.reading, to: model, from: backend)
        #expect(model.manual.reading == nil)
        await model.send(.setLightMeterOpen(true))
        #expect(model.manual.reading == Fixtures.reading)
        // Opening it again changes nothing.
        await model.send(.setLightMeterOpen(true))
        #expect(model.manual.reading == Fixtures.reading)
        await model.send(.setLightMeterOpen(false))
        #expect(model.manual.reading == nil)
        await model.send(.selectLens("basic"))
        await model.send(.setLightMeterOpen(true))
        #expect(model.manual.reading == nil, "the last reading belonged to the other lens")
    }

    /// With Manual Controls on, opening and closing the page leaves the reading as it was.
    @Test func withManualControlsTheLightMeterLeavesTheReading() async {
        let (model, backend) = await makeModel()
        await deliver(Fixtures.reading, to: model, from: backend)
        await model.send(.setLightMeterOpen(true))
        #expect(model.manual.reading == Fixtures.reading)
        await model.send(.setLightMeterOpen(false))
        #expect(model.manual.reading == Fixtures.reading)
    }

    // MARK: - Availability

    @Test func availabilityFollowsTheLens() async {
        let (wide, _) = await makeModel()
        #expect(ManualControl.allCases.allSatisfy { wide.manual.availability(of: $0) == .adjustable })
        #expect(wide.manual.exposureModes == [.program, .aperturePriority, .shutterPriority, .isoPriority, .manual])
        #expect(wide.manual.bracketFrameCounts == [3, 5])

        let (basic, _) = await makeModel(lenses: [Fixtures.basicLens])
        #expect(basic.manual.availability(of: .aperture) == .fixed(2.2))
        #expect(basic.manual.value(of: .aperture) == 2.2)
        #expect(basic.manual.exposureModes == [.program, .manual])

        let (bare, _) = await makeModel(lenses: [Fixtures.bare])
        #expect(ManualControl.allCases.allSatisfy { bare.manual.availability(of: $0) == .unavailable })

        let variableWithoutPriority = Lens(
            id: "v", kind: .wide, bayerRAWFormat: nil, isoRange: 50...800,
            aperture: ApertureRange(minimumFNumber: 1.5, maximumFNumber: 4, recommendedStops: [1.5, 4]),
            manualControls: Fixtures.full.withoutAperturePriority)
        let (variable, _) = await makeModel(lenses: [variableWithoutPriority])
        #expect(variable.manual.availability(of: .aperture) == .unavailable)
        // ISO priority alone is enough for ISO; no shutter range means no shutter.
        #expect(variable.manual.availability(of: .iso) == .adjustable)
        #expect(variable.manual.availability(of: .shutter) == .unavailable)
    }

    /// The aperture is held only while ISO and the shutter are both set and it is on Auto itself, on a
    /// lens that can change it.
    @Test func anAutomaticApertureIsHeldInManualExposure() async {
        let (model, backend) = await makeModel()
        #expect(!model.manual.holdsAutomaticAperture)
        await send(model, .setValue(.iso, 200))
        #expect(!model.manual.holdsAutomaticAperture, "the camera still sets it")
        await send(model, .setValue(.shutter, 0.01))
        #expect(model.manual.holdsAutomaticAperture)
        let exposure = await backend.applied.last?.exposure
        #expect(exposure == .custom(iso: .value(200), duration: .value(0.01), aperture: .current, compensation: 0))
        await send(model, .setValue(.aperture, 2))
        #expect(!model.manual.holdsAutomaticAperture, "the person set it")
        await send(model, .setAuto(.aperture), .setAuto(.iso))
        #expect(!model.manual.holdsAutomaticAperture)

        let (fixed, _) = await makeModel(lenses: [Fixtures.basicLens])
        await send(fixed, .setExposureMode(.manual))
        #expect(!fixed.manual.holdsAutomaticAperture, "a fixed aperture isn't held")
    }

    @Test func compensationIsBlockedInManualExposure() async {
        let (model, _) = await makeModel()
        await send(model, .setExposureMode(.manual))
        #expect(model.manual.availability(of: .exposureCompensation) == .blockedByManualExposure)
        await send(model, .setValue(.exposureCompensation, 1))
        #expect(model.manual.settings.exposureCompensation == 0)
    }

    // MARK: - Setting values

    @Test func valuesAreLimitedToTheLens() async {
        let (model, backend) = await makeModel()
        await send(
            model, .setValue(.exposureCompensation, 9), .setValue(.iso, 1), .setValue(.shutter, 30),
            .setValue(.aperture, 1), .setValue(.focus, -1), .setValue(.whiteBalance, 50_000))
        let settings = model.manual.settings
        #expect(settings.exposureCompensation == 3)
        #expect(settings.iso == 50)
        #expect(settings.shutter == 1)
        #expect(settings.aperture == 1.5)
        #expect(settings.focus == 0)
        #expect(settings.whiteBalance == WhiteBalance(temperature: 10_000))
        #expect(await backend.applied.count == 6)
    }

    @Test func priorityModesKeepTheOtherOnAuto() async {
        let (model, _) = await makeModel()
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings.exposureMode == .isoPriority)
        await send(model, .setAuto(.iso), .setValue(.shutter, 0.01))
        #expect(model.manual.settings.exposureMode == .shutterPriority)
        await send(model, .setAuto(.shutter))
        #expect(model.manual.settings.exposureMode == .program)
    }

    @Test func withoutPriorityModesTheOtherIsFixedToo() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.basicLens])
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings.iso == 400)
        #expect(model.manual.settings.shutter == 0.01)
        await send(model, .setAuto(.shutter))
        #expect(model.manual.settings.exposureMode == .program)
        await send(model, .setValue(.shutter, 0.5))
        #expect(model.manual.settings.iso == 200)
        await send(model, .setAuto(.iso))
        #expect(model.manual.settings.exposureMode == .program)
    }

    @Test func fixingTheOtherWithoutAReadingUsesCommonStartingValues() async {
        let (model, _) = await makeModel(lenses: [Fixtures.basicLens])
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings.shutter == 1.0 / 60)
        await send(model, .allAuto, .setValue(.shutter, 0.5))
        #expect(model.manual.settings.iso == 100)
    }

    @Test func fixingTheOtherWithoutARangeLeavesItAuto() async {
        let noShutterRange = Lens(
            id: "n", kind: .wide, bayerRAWFormat: nil, isoRange: 50...800, manualControls: Fixtures.basic)
        let (model, _) = await makeModel(lenses: [noShutterRange])
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings.iso == 400)
        #expect(model.manual.settings.shutter == nil)
    }

    @Test func stepsMoveAlongTheScale() async {
        let (model, backend) = await makeModel()
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(
            model, .step(.exposureCompensation, by: -2), .step(.iso, by: 1), .step(.shutter, by: -1),
            .step(.aperture, by: 1), .step(.focus, by: 1), .step(.whiteBalance, by: 1))
        let settings = model.manual.settings
        #expect(settings.iso == 250)
        #expect(settings.shutter == 1.0 / 125)
        #expect(abs(settings.exposureCompensation + 2.0 / 3) < 0.000_1)
        #expect(settings.aperture == 2)
        #expect(abs((settings.focus ?? 0) - 0.81) < 0.000_1)
        #expect(settings.whiteBalance == WhiteBalance(temperature: 4100, tint: 10))
    }

    /// Values the camera set between two marks of every scale.
    static let betweenMarks = ExposureReading(
        iso: 417, exposureDuration: 1.0 / 171, exposureOffset: 0, lensPosition: 0.8237, aperture: 1.6,
        whiteBalance: WhiteBalance(temperature: 5237, tint: 7))

    /// Switching a control to Manual keeps the camera's own value, so a recording doesn't jump; the
    /// aperture goes to a recommended f-number, the only ones its picker shows.
    @Test func holdingAControlKeepsTheCamerasOwnValue() async {
        let (model, backend) = await makeModel()
        await deliver(Self.betweenMarks, to: model, from: backend)
        await send(
            model, .step(.iso, by: 0), .step(.shutter, by: 0), .step(.focus, by: 0), .step(.whiteBalance, by: 0),
            .step(.aperture, by: 0))
        let settings = model.manual.settings
        #expect(settings.iso == 417)
        #expect(settings.shutter == 1.0 / 171)
        #expect(settings.focus == 0.8237)
        #expect(settings.whiteBalance == WhiteBalance(temperature: 5237, tint: 7))
        #expect(settings.aperture == 1.5)
    }

    /// Holding a control that is already set by hand changes nothing, whatever the camera reports.
    @Test func holdingAHeldControlChangesNothing() async {
        let (model, backend) = await makeModel()
        await send(model, .setValue(.iso, 320))
        await deliver(Self.betweenMarks, to: model, from: backend)
        let before = model.manual.settings
        await send(model, .step(.iso, by: 0))
        #expect(model.manual.settings == before)
    }

    /// The first step from a held value goes to the next marked one, and focus moves by a hundredth
    /// from the number shown.
    @Test func theFirstStepFromAHeldValueGoesToTheNextMark() async {
        let (model, backend) = await makeModel()
        await deliver(Self.betweenMarks, to: model, from: backend)
        await send(model, .step(.iso, by: 0), .step(.iso, by: 1), .step(.focus, by: 0), .step(.focus, by: 1))
        #expect(model.manual.settings.iso == 500)
        #expect(abs((model.manual.settings.focus ?? 0) - 0.83) < 0.000_1)
    }

    /// The fixture reading with another ISO.
    static func reading(iso: Double) -> ExposureReading {
        ExposureReading(
            iso: iso, exposureDuration: 0.01, exposureOffset: 0, lensPosition: 0.5, aperture: 1.5,
            whiteBalance: WhiteBalance(temperature: 5000))
    }

    /// A reading outside the lens's range is held at the range's end.
    @Test func aHeldValueStaysInTheLensRange() async throws {
        let (model, backend) = await makeModel()
        let highest = try #require(ControlScale.scale(for: .iso, on: Fixtures.wide)).range.upperBound
        await deliver(Self.reading(iso: highest * 4), to: model, from: backend)
        await send(model, .step(.iso, by: 0))
        #expect(model.manual.settings.iso == highest)
    }

    /// Without priority modes the partner is held where it is too.
    @Test func theOtherFixedValueIsTheCamerasOwnToo() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.basicLens])
        await deliver(Self.betweenMarks, to: model, from: backend)
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings.shutter == 1.0 / 171)
    }

    @Test func stepsWithoutAReadingStartFromCommonValues() async {
        let (model, _) = await makeModel()
        await send(
            model, .step(.iso, by: 0), .step(.shutter, by: 0), .step(.focus, by: 0), .step(.whiteBalance, by: 0),
            .step(.aperture, by: 0))
        let settings = model.manual.settings
        #expect(settings.iso == 100)
        #expect(settings.shutter == 1.0 / 60)
        #expect(settings.focus == 0.5)
        #expect(settings.whiteBalance == WhiteBalance(temperature: 5500))
        #expect(settings.aperture == 1.5)
    }

    @Test func unavailableControlsDoNothing() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.bare])
        await send(
            model, .setValue(.iso, 100), .step(.focus, by: 1), .setTint(10), .setWhiteBalancePreset(.shade),
            .setExposureMode(.manual), .setMetering(.spot), .setExposureLock(true), .setFocusLock(true))
        #expect(model.manual.settings == .automatic)
        #expect(await backend.applied.isEmpty)
        let (basic, _) = await makeModel(lenses: [Fixtures.basicLens])
        await send(basic, .step(.aperture, by: 1), .setExposureMode(.shutterPriority))
        #expect(basic.manual.settings == .automatic)
    }

    /// Before the camera runs there is no lens, so a control has no scale to step along.
    @Test func aStepWithoutALensDoesNothing() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: []))
        await model.manual.handle(.step(.iso, by: 1), capture: { .taken(startedAt: .now) })
        #expect(model.manual.settings == .automatic)
    }

    @Test func whiteBalanceTintAndPresets() async {
        let (model, backend) = await makeModel()
        await send(model, .setTint(-20))
        #expect(model.manual.settings.whiteBalance == WhiteBalance(temperature: 5500, tint: -20))
        await send(model, .setWhiteBalancePreset(.tungsten))
        #expect(model.manual.settings.whiteBalance == WhiteBalance(temperature: 3200))
        await send(model, .setAuto(.whiteBalance))
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setTint(400))
        #expect(model.manual.settings.whiteBalance == WhiteBalance(temperature: 4000, tint: 150))
    }

    @Test func resetEachControl() async {
        let (model, _) = await makeModel()
        await send(
            model, .setValue(.exposureCompensation, 1), .setValue(.aperture, 2), .setValue(.focus, 0.2),
            .setValue(.whiteBalance, 3000))
        await send(model, .setAuto(.exposureCompensation), .setAuto(.aperture), .setAuto(.focus), .setAuto(.whiteBalance))
        #expect(model.manual.settings == .automatic)
    }

    // MARK: - Modes, metering and locks

    @Test func exposureModes() async {
        let (model, backend) = await makeModel()
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setExposureLock(true), .setExposureMode(.shutterPriority))
        #expect(model.manual.settings.shutter == 0.01)
        #expect(model.manual.settings.iso == nil)
        #expect(!model.manual.settings.exposureLocked)
        await send(model, .setExposureMode(.isoPriority))
        #expect(model.manual.settings.iso == 200)
        #expect(model.manual.settings.shutter == nil)
        await send(model, .setExposureMode(.manual))
        #expect(model.manual.settings.iso == 200)
        #expect(model.manual.settings.shutter == 0.01)
        await send(model, .setExposureMode(.program))
        #expect(model.manual.settings.exposureMode == .program)
        await send(model, .setValue(.shutter, 0.5), .setExposureMode(.shutterPriority))
        #expect(model.manual.settings.shutter == 0.5)
    }

    /// Aperture Priority fixes the aperture in use and leaves ISO and the shutter to the camera; the
    /// other modes put the aperture back on Auto, but Manual keeps it.
    @Test func aperturePriority() async {
        let (model, backend) = await makeModel()
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setExposureMode(.manual), .setExposureMode(.aperturePriority))
        #expect(model.manual.settings.aperture == 1.5)
        #expect(model.manual.settings.iso == nil && model.manual.settings.shutter == nil)
        #expect(model.manual.exposureMode == .aperturePriority)
        #expect(
            await backend.applied.last?.exposure
                == .custom(iso: .auto, duration: .auto, aperture: .value(1.5), compensation: 0))
        await send(model, .setValue(.aperture, 2.8), .setExposureMode(.aperturePriority))
        #expect(model.manual.settings.aperture == 2.8)
        await send(model, .setExposureMode(.manual))
        #expect(model.manual.settings.aperture == 2.8 && model.manual.exposureMode == .manual)
        for mode in [ExposureMode.shutterPriority, .isoPriority, .program] {
            await send(model, .setValue(.aperture, 2.8), .setExposureMode(mode))
            #expect(model.manual.settings.aperture == nil && model.manual.exposureMode == mode)
        }
    }

    @Test func aFixedApertureHasNoAperturePriority() async {
        let (model, _) = await makeModel(lenses: [Fixtures.wide, Fixtures.basicLens])
        await send(model, .setExposureMode(.aperturePriority))
        #expect(model.manual.exposureMode == .aperturePriority)
        await model.send(.selectLens(Fixtures.basicLens.id))
        #expect(!model.manual.exposureModes.contains(.aperturePriority))
        #expect(model.manual.exposureMode == .program, "the aperture set for the other lens isn't used")
        await send(model, .setExposureMode(.aperturePriority))
        #expect(model.manual.exposureMode == .program)
    }

    /// An aperture set on a lens that can change it stays in the settings on a lens with a fixed
    /// one, where nothing uses it: the exposure can still be locked there.
    @Test func anApertureSetOnAnotherLensDoesNotKeepTheExposureFromBeingLocked() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.wide, Fixtures.basicLens])
        await send(model, .setValue(.aperture, 2.8))
        #expect(!model.manual.canLockExposure, "the aperture is set on this lens")
        await model.send(.selectLens(Fixtures.basicLens.id))
        #expect(model.manual.settings.aperture == 2.8)
        #expect(model.manual.canLockExposure)
        await send(model, .setExposureLock(true))
        #expect(model.manual.settings.exposureLocked)
        #expect(await backend.applied.last?.exposure == .locked)
        // The lock puts the unused aperture back on Auto, so it stays a lock on the first lens too.
        #expect(model.manual.settings.aperture == nil)
        await model.send(.selectLens(Fixtures.wide.id))
        #expect(model.manual.settings.exposureLocked && model.manual.exposureMode == .program)
    }

    @Test func meteringAndLocks() async {
        let (model, backend) = await makeModel()
        await send(model, .setMetering(.wholeFrame), .setExposureLock(true), .setFocusLock(true))
        #expect(model.manual.settings.metering == .wholeFrame)
        #expect(model.manual.settings.exposureLocked)
        #expect(model.manual.settings.focusLocked)
        #expect(await backend.applied.last?.exposure == .locked)
        #expect(await backend.applied.last?.focus == .locked)
        await send(model, .setExposureLock(false), .setFocusLock(false), .setValue(.iso, 100), .setValue(.focus, 0.5))
        #expect(!model.manual.canLockExposure)
        #expect(!model.manual.canLockFocus)
        await send(model, .setExposureLock(true), .setFocusLock(true))
        #expect(!model.manual.settings.exposureLocked)
        #expect(!model.manual.settings.focusLocked)
    }

    @Test func settingAValueClearsItsLock() async {
        let (model, _) = await makeModel()
        await send(model, .setExposureLock(true), .setFocusLock(true), .setValue(.aperture, 2), .setValue(.focus, 0.3))
        #expect(!model.manual.settings.exposureLocked)
        #expect(!model.manual.settings.focusLocked)
        await send(model, .allAuto, .setExposureLock(true), .setValue(.shutter, 0.1))
        #expect(!model.manual.settings.exposureLocked)
    }

    @Test func allAutoReturnsEverything() async {
        let (model, backend) = await makeModel()
        await send(model, .setValue(.iso, 100), .setMetering(.spot), .setValue(.focus, 0.5))
        await send(model, .allAuto)
        #expect(model.manual.settings.isAutomatic)
        #expect(await backend.applied.last == .automatic)
        let count = await backend.applied.count
        await send(model, .allAuto)
        #expect(await backend.applied.count == count)
    }

    // MARK: - Applying

    @Test func refusedSettingsAreRestoredAndPausedOnesKept() async {
        let (model, _) = await makeModel(applyErrors: [.configurationFailed, .notRunning])
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings == .automatic)
        await send(model, .setValue(.iso, 400))
        #expect(model.manual.settings.iso == 400)
    }

    @Test func settingsAreAppliedAgainAfterEachStart() async {
        let (model, backend) = await makeModel(lenses: [Fixtures.wide, Fixtures.basicLens])
        #expect(await backend.applied.isEmpty)
        await send(model, .setValue(.focus, 0.5))
        await model.send(.selectLens("basic"))
        let applied = await backend.applied
        #expect(applied.count == 2)
        #expect(applied.last?.focus == .lensPosition(0.5))
        #expect(model.manual.lens == Fixtures.basicLens)
    }

    @Test func aNewLensDropsTheReadingAndABracketItCantTake() async {
        let five = BracketSettings(frameCount: 5, step: 1)
        let (model, backend) = await makeModel(lenses: [Fixtures.wide, Fixtures.basicLens])
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setBracket(five))
        #expect(model.manual.bracket == five)
        await model.send(.selectLens("basic"))
        #expect(model.manual.reading == nil)
        #expect(model.manual.bracket == nil)

        let three = BracketSettings(frameCount: 3, step: 1)
        await send(model, .setBracket(three))
        await model.send(.selectLens("wide"))
        #expect(model.manual.bracket == three)
    }

    @Test func restartingTheSameLensKeepsTheReading() async {
        let (model, backend) = await makeModel()
        await deliver(Fixtures.reading, to: model, from: backend)
        await model.send(.start)
        #expect(model.manual.reading == Fixtures.reading)
    }

    // MARK: - Bracketing

    @Test func bracketSettingsMustFitTheLens() async {
        let (model, _) = await makeModel()
        await send(model, .setBracket(BracketSettings(frameCount: 7, step: 1)))
        #expect(model.manual.bracket == nil)
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 0.5)))
        #expect(model.manual.bracket == nil)
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 2)), .setBracket(nil))
        #expect(model.manual.bracket == nil)
    }

    @Test func bracketTakesSeparatePhotos() async throws {
        let (model, backend) = await makeModel()
        await model.send(.capture)
        #expect(await backend.captureCount == 1)
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 1)))
        // No reading yet, and none arrives while the shutter waits: nothing is taken, and the
        // bracket never becomes a single photo (owner decision, second review of 1.0.0).
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.bracketNotReady))
        #expect(await backend.captureCount == 1)
        #expect(await backend.brackets.isEmpty)
        await deliver(Fixtures.reading, to: model, from: backend)
        await model.send(.capture)
        let frames = try #require(await backend.brackets.first)
        #expect(frames.map(\.exposureDuration) == [0.005, 0.01, 0.02])
        #expect(frames.map(\.iso) == [200, 200, 200])
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved bracket")
            return
        }
        #expect(photos.count == 3)
        // Signing is off by default (issue #80).
        #expect(photos.allSatisfy { $0.signature == .unsigned(.turnedOff) })
    }

    @Test func bracketInShutterPriorityChangesISO() async throws {
        let (model, backend) = await makeModel()
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setValue(.shutter, 0.01), .setBracket(BracketSettings(frameCount: 3, step: 1)))
        await model.send(.capture)
        let frames = try #require(await backend.brackets.first)
        #expect(frames.map(\.iso) == [100, 200, 400])
    }

    @Test func bracketNeedsRanges() async {
        let noRanges = Lens(id: "n", kind: .wide, bayerRAWFormat: nil, maxBracketedPhotoCount: 3)
        let (model, backend) = await makeModel(lenses: [noRanges])
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 1)))
        await deliver(Fixtures.reading, to: model, from: backend)
        await model.send(.capture)
        #expect(await backend.brackets.isEmpty)
        #expect(await backend.captureCount == 0, "a bracket never becomes a single photo")
        #expect(model.captureStatus == .failed(.bracketNotReady))
    }

    @Test func aFailedBracketIsReported() async {
        let (model, backend) = await makeModel(bracketError: .blankPicture)
        await deliver(Fixtures.reading, to: model, from: backend)
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 1)))
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.blankPicture))
        #expect(model.sessionStatus == .running)
    }

    @Test func aBracketWithoutASaverIsNotSaved() async {
        let backend = ScriptedManualBackend(lenses: [Fixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend)
        await model.send(.start)
        await send(model, .setEnabled(true), .setValue(.iso, 100), .setValue(.shutter, 0.01))
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 1)))
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.savingUnavailable))
    }

    @Test func aBracketStopsAtTheFirstFrameThatIsNotSaved() async {
        let backend = ScriptedManualBackend(lenses: [Fixtures.wide])
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(library: FakeLibrary(error: .saveFailed)))
        await model.send(.start)
        await send(model, .setEnabled(true), .setValue(.iso, 100), .setValue(.shutter, 0.01))
        await send(model, .setBracket(BracketSettings(frameCount: 3, step: 1)))
        await model.send(.capture)
        #expect(model.captureStatus == .failed(.saveFailed))
    }

    @Test func aBackendWithoutBracketsTakesNothing() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: [Fixtures.wide]))
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setValue(.iso, 100)))
        await model.send(.manual(.setValue(.shutter, 0.01)))
        await model.send(.manual(.setBracket(BracketSettings(frameCount: 3, step: 1))))
        await model.send(.capture)
        #expect(await backend.captureRequests.isEmpty, "a bracket never becomes a single photo")
        #expect(model.captureStatus == .failed(.bracketNotReady))
    }

    // MARK: - Interval shooting

    /// Waits until the running series has ended.
    func waitForSeries(_ model: CameraModel) async {
        await waitOrFail("the series ends") { model.manual.intervalProgress == nil }
    }

    @Test func intervalTakesEveryPhoto() async {
        let (model, backend) = await makeModel()
        await send(model, .setInterval(IntervalSettings(interval: 5, count: 3)), .startInterval)
        #expect(model.manual.intervalProgress != nil)
        await send(model, .startInterval)
        await waitForSeries(model)
        #expect(await backend.captureCount == 3)
    }

    @Test func stoppingDuringASleepEndsTheSeries() async {
        let gate = AsyncStream<Void>.makeStream()
        let (model, backend) = await makeModel(sleep: { _ in
            gate.continuation.yield()
            try await Task.sleep(for: .seconds(60))
        })
        await send(model, .setInterval(IntervalSettings(interval: 60, count: 5)), .startInterval)
        var iterator = gate.stream.makeAsyncIterator()
        await iterator.next()
        #expect(model.manual.intervalProgress?.taken == 1)
        #expect(model.manual.intervalProgress?.total == 5)
        await send(model, .stopInterval)
        #expect(model.manual.intervalProgress == nil)
        for _ in 0..<20 { await Task.yield() }
        #expect(await backend.captureCount == 1)
    }

    @Test func stoppingDuringACaptureEndsTheSeries() async {
        let (model, backend) = await makeModel()
        await send(model, .setInterval(IntervalSettings(interval: 1, count: 4)))
        await model.manual.handle(.startInterval) { [model] in
            await model.send(.manual(.stopInterval))
            return .taken(startedAt: model.clock.now())
        }
        for _ in 0..<20 { await Task.yield() }
        #expect(model.manual.intervalProgress == nil)
        #expect(await backend.captureCount == 0)
    }

    @Test func turningOffKeepsASeriesRunningInFullAuto() async {
        let (model, _) = await makeModel(sleep: { _ in try await Task.sleep(for: .seconds(60)) })
        await send(model, .setInterval(IntervalSettings(interval: 60, count: 3)), .startInterval)
        await send(model, .setEnabled(false))
        #expect(model.manual.intervalProgress != nil)
        await send(model, .stopInterval)
        #expect(model.manual.intervalProgress == nil)
    }

    @Test func theDefaultSleepWaitsBetweenPhotos() async {
        let backend = ScriptedManualBackend(lenses: [Fixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        await model.send(.start)
        await send(model, .setEnabled(true), .setInterval(IntervalSettings(interval: 1, count: 2)), .startInterval)
        let start = ContinuousClock.now
        await waitForSeries(model)
        #expect(ContinuousClock.now - start >= .seconds(0.9))
        #expect(await backend.captureCount == 2)
    }

    // MARK: - Clean view

    @Test func cleanViewChangesNoSetting() async {
        let (model, backend) = await makeModel()
        await model.send(.setCleanView(true))
        #expect(model.isCleanView)
        await model.send(.setCleanView(false))
        #expect(!model.isCleanView)
        #expect(await backend.applied.isEmpty)
    }
}

extension ManualCapabilities {
    /// The same capabilities without aperture priority.
    var withoutAperturePriority: ManualCapabilities {
        ManualCapabilities(
            supportsManualExposure: supportsManualExposure, supportsShutterPriority: supportsShutterPriority,
            supportsISOPriority: supportsISOPriority, supportsAperturePriority: false,
            exposureCompensationRange: exposureCompensationRange, supportsExposureLock: supportsExposureLock,
            supportsAutoFocus: supportsAutoFocus, supportsFocusLock: supportsFocusLock,
            supportsManualFocus: supportsManualFocus, supportsManualWhiteBalance: supportsManualWhiteBalance,
            meteringModes: meteringModes)
    }
}
