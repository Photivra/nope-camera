import Foundation
import Testing

@testable import NopeCore

/// Distortion Correction (decision 211, item A7, as decided by the maintainer on 2026-12-19): the
/// person's setting, its first value from the app's factory settings, and how the camera applies
/// it. It reconfigures the camera only where it changes a photo (a processed photo on a lens with
/// the switch), waits while a photo or a series is taken, as a photo size does, and never changes
/// a Bayer RAW request.
@MainActor
struct DistortionCorrectionSettingTests {
    typealias Busy = LensWhileBusyTests.Busy

    /// A lens without Bayer RAW whose camera lets apps turn the correction off; the camera's
    /// first lens.
    nonisolated static let switchable = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: nil, isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        aperture: .fixed(1.8), maxBracketedPhotoCount: 5, manualControls: ManualFixtures.full,
        distortionCorrection: .turnedOff)
    /// A lens without Bayer RAW and without the switch.
    nonisolated static let fixed = Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, distortionCorrection: .notSwitchable)
    /// A lens with Bayer RAW and the switch.
    nonisolated static let raw = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", distortionCorrection: .turnedOff)

    /// A started camera on `first`, with the other lenses to switch to. The camera starts on its
    /// default lens, the wide one, and then switches to `first` if it is another.
    func makeCamera(first: Lens) async -> LensWhileBusyTests.Camera {
        let camera = await LensWhileBusyTests().makeCamera(GatedLensBackend(lenses: [Self.switchable, Self.fixed, Self.raw]))
        if camera.model.selectedLens?.id != first.id { await camera.model.send(.selectLens(first.id)) }
        return camera
    }

    // MARK: - The value

    @Test func aLensReportsTheCorrectionItsPhotoGets() {
        #expect(DistortionCorrection.turnedOff.isSwitchable)
        #expect(DistortionCorrection.leftOn.isSwitchable)
        #expect(!DistortionCorrection.notSwitchable.isSwitchable)
        for correction in [DistortionCorrection.turnedOff, .leftOn] {
            #expect(correction.applying(correctsDistortion: true) == .leftOn)
            #expect(correction.applying(correctsDistortion: false) == .turnedOff)
        }
        #expect(DistortionCorrection.notSwitchable.applying(correctsDistortion: true) == .notSwitchable)
        #expect(DistortionCorrection.notSwitchable.applying(correctsDistortion: false) == .notSwitchable)
    }

    // MARK: - The setting

    @Test func theSettingIsOffWithoutAFactoryValueAndIsSaved() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(!settings.correctsDistortion)
        settings.setCorrectsDistortion(true)
        #expect(settings.correctsDistortion)
        #expect(store.bool(forKey: NopeSettings.Key.correctsDistortion))
        #expect(NopeSettings(store: store, configuration: .test).correctsDistortion)
        settings.setCorrectsDistortion(false)
        #expect(!NopeSettings(store: store, configuration: .test).correctsDistortion)
    }

    @Test(arguments: [false, true])
    func theFirstValueIsTheApps(isOn: Bool) {
        var values = TestConfiguration.values110
        values.correctsDistortion = isOn
        let settings = NopeSettings(
            store: InMemorySettingsStore(), configuration: FactorySettingsValuesTests.configuration(values))
        #expect(settings.correctsDistortion == isOn)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        store.set(true, forKey: NopeSettings.Key.correctsDistortion)
        #expect(settings.reload())
        #expect(settings.correctsDistortion)
    }

    @Test func itIsAnActionOfTheAppNotOfThePerson() {
        #expect(!CameraIntent.setDistortionCorrection(true).isActivity)
    }

    // MARK: - The camera

    /// On a lens whose processed photo it changes, the camera restarts with the new value, and
    /// the next photo asks for it and is described with it.
    @Test func aChangeRestartsTheCameraWhereItChangesThePhoto() async throws {
        let camera = await makeCamera(first: Self.switchable)
        let model = camera.model
        #expect(!model.correctsDistortion)
        #expect(model.selectedLensDistortionCorrection == .turnedOff)
        await model.send(.setDistortionCorrection(true))
        #expect(model.correctsDistortion)
        #expect(model.selectedLensDistortionCorrection == .leftOn)
        #expect(await camera.backend.startCorrections == [false, true])
        #expect(model.captureRequest(for: Self.switchable).correctsDistortion)
        await model.send(.capture)
        if case .failed(let error) = model.captureStatus { Issue.record("the photo failed: \(error)") }
        #expect(await camera.backend.shots.count == 1)
        let photo = ScriptedManualBackend.photo(
            for: model.captureRequest(for: Self.switchable), exposureDuration: 0.01, iso: 100)
        #expect(model.distortionCorrection(of: photo) == .leftOn)

        // The same value again restarts nothing; off restarts once more.
        await model.send(.setDistortionCorrection(true))
        await model.send(.setDistortionCorrection(false))
        #expect(await camera.backend.startCorrections == [false, true, false])
        #expect(model.distortionCorrection(of: photo) == .turnedOff)
    }

    /// A lens without the switch, and a lens with Bayer RAW, keep the value without restarting:
    /// the camera would be configured the same, so a DNG never changes with the setting.
    @Test(arguments: [fixed, raw])
    func aLensItDoesntChangeKeepsTheValueWithoutARestart(lens: Lens) async {
        let camera = await makeCamera(first: lens)
        let model = camera.model
        #expect(model.selectedLens == lens)
        let before = await camera.backend.startCorrections
        await model.send(.setDistortionCorrection(true))
        #expect(model.correctsDistortion)
        #expect(await camera.backend.startCorrections == before)
        #expect(model.selectedLensDistortionCorrection == lens.distortionCorrection)
        await model.send(.capture)
        if case .failed(let error) = model.captureStatus { Issue.record("the photo failed: \(error)") }
        // Switching to the lens it changes starts that camera with the value.
        await model.send(.selectLens(Self.switchable.id))
        #expect(await camera.backend.startCorrections == before + [true])
    }

    /// Before the camera starts, or while it is stopped, the value is only kept.
    @Test func aStoppedCameraOnlyKeepsTheValue() async {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: GatedLensBackend(lenses: [Self.switchable]), saver: CameraModelTests.saver(), sleep: { _ in },
            deviceStatusReader: FakeStatusReader(bytes: nil))
        await model.send(.setDistortionCorrection(true))
        #expect(model.correctsDistortion)
        #expect(model.selectedLensDistortionCorrection == nil)
        #expect(!model.distortionCorrectionChangeRestartsCamera)
    }

    // MARK: - The DNG

    /// The maintainer's rule of 2026-12-19: a DNG keeps its lens correction instructions (DNG
    /// OpcodeList1 to 3) whatever Distortion Correction is; they follow only the Lens Correction
    /// Instructions detail (`MetadataItem.lensCorrections`). A Bayer RAW photo is asked for, and
    /// its metadata written, the same with the setting on and off.
    @Test(arguments: [false, true])
    func aDNGsLensCorrectionInstructionsDontFollowTheSetting(keepsInstructions: Bool) async throws {
        let opcodes: [String: Any] = [
            "{DNG}": ["OpcodeList1": Data([1]), "DNGOpcodeList2": Data([2]), "DNGOpcodeList3": Data([3])] as [String: Any]
        ]
        var requests: [CaptureRequest] = []
        for isOn in [false, true] {
            let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: [Self.raw]))
            let model = await CameraModelTests.runningModel(backend)
            model.saveSettings.metadata.set(.lensCorrections, isOn: keepsInstructions)
            await model.send(.setDistortionCorrection(isOn))
            await model.send(.capture)
            requests.append(try #require(await backend.captureRequests.first))
            #expect(await backend.startRequests.count == 1)
        }
        let off = requests[0]
        let on = requests[1]
        #expect(off.format.isBayerRAW && on.format.isBayerRAW)
        #expect(on.metadata == off.metadata)
        let written = on.metadata.properties(for: .raw, from: opcodes)
        let keys = MetadataPropertiesTests.keys(written)
        #expect(keys == MetadataPropertiesTests.keys(off.metadata.properties(for: .raw, from: opcodes)))
        let instructions: Set<String> = ["{DNG}.OpcodeList1", "{DNG}.DNGOpcodeList2", "{DNG}.DNGOpcodeList3"]
        #expect(keys.isSuperset(of: instructions) == keepsInstructions)
        #expect(keys.isDisjoint(with: instructions) == !keepsInstructions)
    }

    /// The maintainer's rule of 2026-12-19 that a file's data follows the app's privacy rules:
    /// the setting adds no metadata. A processed HEIF or JPEG is asked for with the same plan,
    /// and written with the same tags, with the setting on and off, with every optional detail
    /// removed and with every one kept; only the camera's pixels may differ.
    @Test(arguments: [ProcessedFallback.heif, .jpeg], [false, true])
    func aProcessedFilesTagsDontFollowTheSetting(fallback: ProcessedFallback, keepsDetails: Bool) async throws {
        let lens = Lens(
            id: "tele", kind: .telephoto, bayerRAWFormat: nil, processedFallback: fallback, distortionCorrection: .turnedOff)
        let format: PhotoFormat = fallback == .heif ? .heif : .jpeg
        var requests: [CaptureRequest] = []
        for isOn in [false, true] {
            let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: [lens]))
            let model = await CameraModelTests.runningModel(backend)
            for item in MetadataItem.allCases where item.isOfferedInSettings {
                model.saveSettings.metadata.set(item, isOn: keepsDetails)
            }
            await model.send(.setDistortionCorrection(isOn))
            #expect(model.selectedLensDistortionCorrection == (isOn ? .leftOn : .turnedOff))
            await model.send(.capture)
            requests.append(try #require(await backend.captureRequests.first))
        }
        #expect(requests[1].correctsDistortion && !requests[0].correctsDistortion)
        #expect(requests[1].metadata == requests[0].metadata)
        let off = MetadataPropertiesTests.keys(requests[0].metadata.properties(for: format, from: MetadataPropertiesTests.systemMetadata))
        let on = MetadataPropertiesTests.keys(requests[1].metadata.properties(for: format, from: MetadataPropertiesTests.systemMetadata))
        #expect(on == off)
        // Exactly the tags the app's plan writes for these switches, with nothing added.
        var settings = MetadataSettings()
        for item in MetadataItem.allCases where item.isOfferedInSettings { settings.set(item, isOn: keepsDetails) }
        let expected = MetadataPlan(
            settings: settings, appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        #expect(on == MetadataPropertiesTests.keys(expected.properties(for: format, from: MetadataPropertiesTests.systemMetadata)))
    }

    // MARK: - While busy

    /// A change while a photo or a series is taken waits, every photo is taken with the value it
    /// was asked with, and the camera restarts once it is free.
    @Test(arguments: Busy.allCases.filter { $0 != .astroRun && $0 != .compareView })
    func aChangeWhileBusyWaitsAndEveryPhotoIsTaken(_ state: Busy) async {
        let seen = Seen()
        let camera = await LensWhileBusyTests().whileBusy(state, lenses: [Self.switchable, Self.fixed]) { model in
            await model.send(.setDistortionCorrection(true))
            seen.value = model.correctsDistortion
            seen.pending = model.pendingDistortionCorrection
            seen.wait = model.pendingDistortionCorrectionWait
            // A second change while waiting keeps the one wait.
            await model.send(.setDistortionCorrection(true))
            seen.sameWait = model.pendingDistortionCorrectionWait == seen.wait
        }
        #expect(seen.value == false)
        #expect(seen.pending == true)
        #expect(seen.sameWait)
        #expect(await camera.backend.shots.count == LensWhileBusyTests().photos(in: state))
        if case .failed(let error) = camera.model.captureStatus { Issue.record("a photo failed: \(error)") }
        await seen.wait?.value
        #expect(camera.model.correctsDistortion)
        #expect(camera.model.pendingDistortionCorrection == nil)
        #expect(camera.model.pendingDistortionCorrectionWait == nil)
        #expect(await camera.backend.startCorrections.last == true)
    }

    /// A change back to the running value while one waits clears the waiting one.
    @Test func aChangeBackWhileBusyClearsTheWaitingValue() async {
        let seen = Seen()
        let camera = await LensWhileBusyTests().whileBusy(.capturing, lenses: [Self.switchable]) { model in
            await model.send(.setDistortionCorrection(true))
            seen.wait = model.pendingDistortionCorrectionWait
            await model.send(.setDistortionCorrection(false))
            seen.pending = model.pendingDistortionCorrection
        }
        #expect(seen.pending == nil)
        await seen.wait?.value
        #expect(!camera.model.correctsDistortion)
        #expect(await camera.backend.startCorrections == [false])
    }

    /// What a test keeps from inside a busy state.
    @MainActor final class Seen {
        var value: Bool?
        var pending: Bool?
        var wait: Task<Void, Never>?
        var sameWait = false
    }
}
