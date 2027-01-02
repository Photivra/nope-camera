import Foundation
import Testing

@testable import NopeCore

/// The capture button's pickers (the Camera Control; new in 1.3): the person's choice of items is
/// stored and reaches the camera as an intent, the pickers follow the rules of the interface's
/// own controls, only what changed is sent to the backend, and a pick becomes the intent it
/// stands for. The button itself is checked on a device (docs/TESTING.md, "Camera Control on a
/// device"); how AVFoundation is asked is in NopeCapture's `CaptureControlsBackendTests`.
// A time limit, so a wait that never ends fails the test instead of hanging the run.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CaptureControlsTests {
    /// A wide lens with every manual control and a fixed aperture.
    nonisolated static let wide = AutoFixtures.handheld

    /// An ultra wide with every manual control.
    nonisolated static let ultraWide = AutoFixtures.ultraWide

    /// A wide lens whose aperture can change.
    nonisolated static let variable = Lens(
        id: "variable", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        aperture: ApertureRange(minimumFNumber: 1.8, maximumFNumber: 4, recommendedStops: [1.8, 2.8, 4]),
        manualControls: AutoFixtures.aids, equivalentFocalLength: 24)

    /// A wide lens with no manual control at all, not even exposure compensation.
    nonisolated static let plain = Lens(id: "plain", kind: .wide, bayerRAWFormat: "bgg4")

    /// The only front camera of a device.
    nonisolated static let front = Lens(id: "front", kind: .front, bayerRAWFormat: nil)

    /// Labels a test can read back: the item's name, "sym." and the name, the control and its
    /// value, and the lens's identifier.
    static let labels = CaptureControlLabels(
        title: { $0.rawValue }, symbolName: { "sym.\($0.rawValue)" }, value: { "\($0.rawValue) \($1)" }, lens: { $0.id })

    /// A started camera with labels, on a backend with a capture button.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses.
    ///   - items: The items the person chose.
    ///   - manual: Whether manual controls are on.
    ///   - backend: The backend, or `nil` for one that takes every picker.
    /// - Returns: The model and its backend.
    static func camera(
        lenses: [Lens] = [wide, ultraWide], items: [CaptureControlItem] = CaptureControlItem.allCases, manual: Bool = false,
        backend: ButtonBackend? = nil
    ) async -> (CameraModel, ButtonBackend) {
        let backend = backend ?? ButtonBackend(lenses: lenses)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil)
        model.captureControls.labels = labels
        await model.send(.start)
        await model.send(.setCaptureControlItems(items))
        if manual { await model.send(.manual(.setEnabled(true))) }
        return (model, backend)
    }

    /// The steps of a control on a lens.
    static func steps(_ control: ManualControl, on lens: Lens = wide) -> [Double] {
        ControlScale.scale(for: control, on: lens)?.values ?? []
    }

    /// The step of a control nearest to a value, on the wide lens.
    static func step(_ control: ManualControl, nearest value: Double) -> Int {
        ControlScale.scale(for: control, on: wide)?.nearestIndex(to: value) ?? -1
    }

    // MARK: - The items

    @Test func eachItemButTheLensSetsAManualControl() {
        #expect(CaptureControlItem.exposureCompensation.manualControl == .exposureCompensation)
        #expect(CaptureControlItem.iso.manualControl == .iso)
        #expect(CaptureControlItem.shutter.manualControl == .shutter)
        #expect(CaptureControlItem.aperture.manualControl == .aperture)
        #expect(CaptureControlItem.lens.manualControl == nil)
    }

    @Test func itemsAreKeptOnceEachInTheOrderOfTheCases() {
        #expect(CaptureControlItem.ordered([.lens, .iso, .lens, .exposureCompensation]) == [.exposureCompensation, .iso, .lens])
        #expect(CaptureControlItem.ordered([]).isEmpty)
    }

    // MARK: - The setting

    @Test func nothingIsChosenWithoutAFactoryValueAndTheChoiceIsSaved() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(settings.captureControlItems.isEmpty)
        settings.setCaptureControl(.lens, isOn: true)
        settings.setCaptureControl(.iso, isOn: true)
        settings.setCaptureControl(.iso, isOn: true)
        #expect(settings.captureControlItems == [.iso, .lens])
        #expect(store.stringArray(forKey: NopeSettings.Key.captureControlItems) == ["iso", "lens"])
        #expect(NopeSettings(store: store, configuration: .test).captureControlItems == [.iso, .lens])
        settings.setCaptureControl(.iso, isOn: false)
        settings.setCaptureControl(.shutter, isOn: false)
        #expect(NopeSettings(store: store, configuration: .test).captureControlItems == [.lens])
    }

    @Test func aStoredNameThisVersionDoesNotKnowIsLeftOut() {
        let store = InMemorySettingsStore()
        store.set(["lens", "zoom", "iso", "lens"], forKey: NopeSettings.Key.captureControlItems)
        #expect(NopeSettings(store: store, configuration: .test).captureControlItems == [.iso, .lens])
    }

    @Test func theFirstValueIsTheApps() {
        var values = TestConfiguration.values110
        values.captureControlItems = [.lens, .shutter]
        let settings = NopeSettings(
            store: InMemorySettingsStore(), configuration: FactorySettingsValuesTests.configuration(values))
        #expect(settings.captureControlItems == [.shutter, .lens])
        #expect(FactorySettings(settings).captureControlItems == [.shutter, .lens])
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        store.set(["aperture"], forKey: NopeSettings.Key.captureControlItems)
        #expect(settings.reload())
        #expect(settings.captureControlItems == [.aperture])
    }

    // MARK: - The intent

    @Test func theChoiceIsAnActionOfTheAppAndIsKeptInOrder() async {
        #expect(!CameraIntent.setCaptureControlItems([.iso]).isActivity)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ButtonBackend(lenses: [Self.wide]), saver: nil)
        #expect(model.captureControls.items.isEmpty)
        await model.send(.setCaptureControlItems([.lens, .iso, .lens]))
        #expect(model.captureControls.items == [.iso, .lens])
    }

    // MARK: - The pickers

    @Test func noPickerWithoutLabelsOrBeforeTheCameraIsReady() async {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ButtonBackend(lenses: [Self.wide]), saver: nil)
        await model.send(.setCaptureControlItems(CaptureControlItem.allCases))
        model.captureControls.labels = Self.labels
        #expect(model.captureControlPickers().isEmpty, "the camera hasn't started")
        await model.send(.start)
        #expect(!model.captureControlPickers().isEmpty)
        model.captureControls.labels = nil
        #expect(model.captureControlPickers().isEmpty)
    }

    @Test func nothingChosenShowsNothing() async {
        let (model, _) = await Self.camera(items: [])
        #expect(model.captureControlPickers().isEmpty)
    }

    /// Full auto offers what its screen offers: exposure compensation and the lens.
    @Test func fullAutoOffersExposureCompensationAndTheLens() async {
        let (model, _) = await Self.camera()
        let pickers = model.captureControlPickers()
        #expect(pickers.map(\.item) == [.exposureCompensation, .lens])
        let steps = Self.steps(.exposureCompensation)
        #expect(
            pickers[0]
                == CaptureControlPicker(
                    item: .exposureCompensation, title: "exposureCompensation", symbolName: "sym.exposureCompensation",
                    optionTitles: steps.map { "exposureCompensation \($0)" }, selectedIndex: Self.step(.exposureCompensation, nearest: 0),
                    isEnabled: true))
        #expect(
            pickers[1]
                == CaptureControlPicker(
                    item: .lens, title: "lens", symbolName: "sym.lens", optionTitles: [Self.wide.id, Self.ultraWide.id],
                    selectedIndex: 0, isEnabled: true))
    }

    /// With manual controls on, ISO and shutter join; a fixed aperture has no picker. Before the
    /// first reading an automatic ISO has no value, and the picker starts at its first step.
    @Test func manualControlsAddISOAndShutter() async {
        let (model, _) = await Self.camera(manual: true)
        let pickers = model.captureControlPickers()
        #expect(pickers.map(\.item) == [.exposureCompensation, .iso, .shutter, .lens])
        #expect(pickers[1].optionTitles == Self.steps(.iso).map { "iso \($0)" })
        #expect(pickers[1].selectedIndex == 0)
        #expect(pickers[1].isEnabled)
        await model.send(.manual(.setValue(.iso, 400)))
        #expect(model.captureControlPickers()[1].selectedIndex == Self.step(.iso, nearest: 400))
    }

    @Test func anApertureThatCanChangeHasAPicker() async {
        let (model, _) = await Self.camera(lenses: [Self.variable], items: [.aperture], manual: true)
        let pickers = model.captureControlPickers()
        #expect(pickers.map(\.item) == [.aperture])
        #expect(pickers[0].optionTitles == Self.steps(.aperture, on: Self.variable).map { "aperture \($0)" })
    }

    /// One rear lens leaves nothing to choose, and a lens without exposure compensation has no
    /// picker for it.
    @Test func aLensWithNothingToChooseHasNoPicker() async {
        let (model, _) = await Self.camera(lenses: [Self.plain], manual: true)
        #expect(model.captureControlPickers().isEmpty)
    }

    /// While the only front camera is in use the lens buttons show the rear lenses, none of
    /// them in use: no lens picker.
    @Test func noLensPickerWhileTheLensInUseIsNotAmongTheLensButtons() async {
        let (model, _) = await Self.camera(lenses: [Self.wide, Self.ultraWide, Self.front], items: [.lens])
        #expect(model.captureControlPickers().map(\.item) == [.lens])
        await model.send(.selectLens(Self.front.id))
        #expect(model.selectedLensID == Self.front.id)
        #expect(model.captureControlPickers().isEmpty)
    }

    @Test func everyPickerIsDisabledWhileTheCameraIsNotRunning() async {
        let (model, _) = await Self.camera(manual: true)
        model.sessionStatus = .pausedWhileIdle
        let pickers = model.captureControlPickers()
        #expect(pickers.count == 4)
        #expect(pickers.allSatisfy { !$0.isEnabled })
    }

    /// With ISO and shutter both set, exposure compensation changes nothing: its picker stays,
    /// disabled, as the screen's control does.
    @Test func exposureCompensationIsDisabledWhileItChangesNothing() async {
        let (model, _) = await Self.camera(items: [.exposureCompensation, .iso], manual: true)
        await model.send(.manual(.setValue(.iso, 400)))
        await model.send(.manual(.setValue(.shutter, 0.01)))
        let pickers = model.captureControlPickers()
        #expect(pickers.map(\.item) == [.exposureCompensation, .iso])
        #expect(!pickers[0].isEnabled)
        #expect(pickers[1].isEnabled)
    }

    /// Locked controls keep the pickers and their values, disabled, and unlocking enables them again.
    @Test func everyPickerIsDisabledWhileTheControlsAreLocked() async {
        let (model, _) = await Self.camera(manual: true)
        let unlocked = model.captureControlPickers()
        await model.send(.setControlsLocked(true))
        let locked = model.captureControlPickers()
        #expect(locked.map(\.item) == [.exposureCompensation, .iso, .shutter, .lens])
        #expect(locked.allSatisfy { !$0.isEnabled })
        // Updated, not replaced: replacing them would reconfigure the session during a recording.
        #expect(CaptureControlsModel.change(from: unlocked, to: locked) == .update(locked))
        await model.send(.setControlsLocked(false))
        #expect(model.captureControlPickers() == unlocked)
    }

    @Test func theLensPickerIsDisabledWhileTheLensCannotBeChanged() async {
        let (model, _) = await Self.camera(items: [.lens])
        model.captureStatus = .capturing
        #expect(model.captureControlPickers() == [
            CaptureControlPicker(
                item: .lens, title: "lens", symbolName: "sym.lens", optionTitles: [Self.wide.id, Self.ultraWide.id],
                selectedIndex: 0, isEnabled: false)
        ])
    }

    // MARK: - What a pick means

    @Test func aPickBecomesTheIntentItStandsFor() async {
        let (model, _) = await Self.camera(manual: true)
        #expect(model.captureControlIntent(for: CaptureControlPick(item: .lens, index: 1)) == .selectLens(Self.ultraWide.id))
        #expect(model.captureControlIntent(for: CaptureControlPick(item: .lens, index: 2)) == nil)
        let compensation = Self.steps(.exposureCompensation)
        #expect(
            model.captureControlIntent(for: CaptureControlPick(item: .exposureCompensation, index: 0))
                == .auto(.setExposureCompensation(compensation[0])))
        let isos = Self.steps(.iso)
        #expect(
            model.captureControlIntent(for: CaptureControlPick(item: .iso, index: 3)) == .manual(.setValue(.iso, isos[3])))
        #expect(model.captureControlIntent(for: CaptureControlPick(item: .iso, index: isos.count)) == nil)
        #expect(model.captureControlIntent(for: CaptureControlPick(item: .iso, index: -1)) == nil)
    }

    @Test func aPickBeforeTheCameraIsReadyMeansNothing() {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: ButtonBackend(lenses: [Self.wide]), saver: nil)
        #expect(model.captureControlIntent(for: CaptureControlPick(item: .lens, index: 0)) == nil)
        #expect(model.captureControlIntent(for: CaptureControlPick(item: .iso, index: 0)) == nil)
    }

    // MARK: - What is sent to the backend

    @Test func onlyWhatDiffersIsSent() {
        let lens = CaptureControlPicker(
            item: .lens, title: "Lens", symbolName: "camera", optionTitles: ["1", "2"], selectedIndex: 0, isEnabled: true)
        var moved = lens
        moved.selectedIndex = 1
        var disabled = lens
        disabled.isEnabled = false
        let iso = CaptureControlPicker(
            item: .iso, title: "ISO", symbolName: "camera", optionTitles: ["50"], selectedIndex: 0, isEnabled: true)
        #expect(CaptureControlsModel.change(from: [], to: []) == .none)
        #expect(CaptureControlsModel.change(from: [lens, iso], to: [lens, iso]) == .none)
        #expect(CaptureControlsModel.change(from: [lens, iso], to: [moved, iso]) == .update([moved]))
        #expect(CaptureControlsModel.change(from: [lens], to: [disabled]) == .update([disabled]))
        #expect(CaptureControlsModel.change(from: [], to: [lens]) == .replace)
        #expect(CaptureControlsModel.change(from: [lens, iso], to: [lens]) == .replace)
        #expect(CaptureControlsModel.change(from: [lens], to: [iso]) == .replace)
    }

    @Test func aPickerIsTheSameControlWhateverItsSelection() {
        let lens = CaptureControlPicker(
            item: .lens, title: "Lens", symbolName: "camera", optionTitles: ["1", "2"], selectedIndex: 0, isEnabled: true)
        let other = CaptureControlPicker(
            item: .lens, title: "Lens", symbolName: "camera", optionTitles: ["1", "2"], selectedIndex: 1, isEnabled: false)
        #expect(lens.hasSameOptions(as: other))
        for changed in [
            CaptureControlPicker(item: .iso, title: "Lens", symbolName: "camera", optionTitles: ["1", "2"], selectedIndex: 0, isEnabled: true),
            CaptureControlPicker(item: .lens, title: "Objectif", symbolName: "camera", optionTitles: ["1", "2"], selectedIndex: 0, isEnabled: true),
            CaptureControlPicker(item: .lens, title: "Lens", symbolName: "circle", optionTitles: ["1", "2"], selectedIndex: 0, isEnabled: true),
            CaptureControlPicker(item: .lens, title: "Lens", symbolName: "camera", optionTitles: ["1"], selectedIndex: 0, isEnabled: true),
        ] {
            #expect(!lens.hasSameOptions(as: changed))
        }
    }

    /// The first pickers replace the button's; a changed value only moves a selection; pickers
    /// the system didn't take are not listed as shown.
    @Test func thePickersAreReplacedOnceAndThenOnlyUpdated() async {
        let backend = ButtonBackend(lenses: [Self.wide, Self.ultraWide], limit: 1)
        let (model, _) = await Self.camera(backend: backend)
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        #expect(await backend.sets.map { $0.map(\.item) } == [[.exposureCompensation, .lens]])
        #expect(model.captureControls.shown.map(\.item) == [.exposureCompensation], "the system took one")
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        #expect(await backend.sets.count == 1, "nothing changed")
        #expect(await backend.updates.isEmpty)
        await model.send(.auto(.setExposureCompensation(1)))
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        #expect(await backend.sets.count == 1)
        let index = Self.step(.exposureCompensation, nearest: 1)
        #expect(await backend.updates == [ButtonBackend.Update(item: .exposureCompensation, selectedIndex: index, isEnabled: true)])
        #expect(model.captureControls.shown.map(\.selectedIndex) == [index])
        await model.send(.setCaptureControlItems([]))
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        #expect(await backend.sets.last == [])
        #expect(model.captureControls.shown.isEmpty)
    }

    // MARK: - Picks

    @Test func aPickChangesTheCameraAndThePickerFollows() async {
        let (model, backend) = await Self.camera(items: [.lens])
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        await model.performCaptureControlPick(CaptureControlPick(item: .lens, index: 1), on: backend)
        #expect(model.selectedLensID == Self.ultraWide.id)
        #expect(model.captureControls.requested.map(\.selectedIndex) == [1])
        #expect(await backend.updates.isEmpty, "the picker already shows the lens the person picked")
    }

    /// A pick of the option the picker shows, of a picker that isn't shown or of an option it
    /// doesn't have changes nothing.
    @Test func aPickThatChangesNothingIsIgnored() async {
        let (model, backend) = await Self.camera(items: [.lens])
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        await model.performCaptureControlPick(CaptureControlPick(item: .lens, index: 0), on: backend)
        await model.performCaptureControlPick(CaptureControlPick(item: .iso, index: 3), on: backend)
        await model.performCaptureControlPick(CaptureControlPick(item: .lens, index: 9), on: backend)
        #expect(model.selectedLensID == Self.wide.id)
        #expect(model.captureControls.requested.map(\.selectedIndex) == [0])
        #expect(await backend.starts == 1)
    }

    /// A pick the camera refuses goes back to the value in use.
    @Test func aRefusedPickGoesBackToTheValueInUse() async {
        let (model, backend) = await Self.camera(items: [.iso], manual: true)
        await model.send(.manual(.setValue(.iso, 400)))
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        let inUse = Self.step(.iso, nearest: 400)
        await backend.refuseControls()
        await model.performCaptureControlPick(CaptureControlPick(item: .iso, index: inUse + 3), on: backend)
        #expect(model.manual.value(of: .iso) == 400)
        #expect(await backend.updates == [ButtonBackend.Update(item: .iso, selectedIndex: inUse, isEnabled: true)])
    }

    /// A pick that still arrives while the controls are locked changes nothing, and its picker goes
    /// back to the value in use; once unlocked, the same pick works.
    @Test func aPickWhileTheControlsAreLockedChangesNothing() async {
        let (model, backend) = await Self.camera(items: [.exposureCompensation, .lens])
        await model.send(.setControlsLocked(true))
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        await model.performCaptureControlPick(CaptureControlPick(item: .lens, index: 1), on: backend)
        await model.performCaptureControlPick(CaptureControlPick(item: .exposureCompensation, index: 0), on: backend)
        #expect(model.selectedLensID == Self.wide.id)
        let zero = Self.step(.exposureCompensation, nearest: 0)
        #expect(model.captureControlPickers().map(\.selectedIndex) == [zero, 0])
        #expect(
            await backend.updates == [
                ButtonBackend.Update(item: .lens, selectedIndex: 0, isEnabled: false),
                ButtonBackend.Update(item: .exposureCompensation, selectedIndex: zero, isEnabled: false),
            ])
        await model.send(.setControlsLocked(false))
        await model.performCaptureControlPick(CaptureControlPick(item: .lens, index: 1), on: backend)
        #expect(model.selectedLensID == Self.ultraWide.id)
    }

    // MARK: - The two loops

    /// The loop shows the pickers, follows the camera's state and the person's choice, and ends
    /// with its task.
    @Test func thePickersFollowTheCamera() async {
        let (model, backend) = await Self.camera(items: [.exposureCompensation, .lens])
        #expect(!model.captureControls.isSupported, "not asked yet")
        let loop = Task { await model.observeCaptureControls() }
        await waitOrFail("the pickers are shown") { model.captureControls.shown.count == 2 }
        #expect(model.captureControls.isSupported)
        await model.send(.auto(.setExposureCompensation(1)))
        #expect(await waitUntilAsync { await !backend.updates.isEmpty })
        await model.send(.setControlsLocked(true))
        await waitOrFail("locking disables them") { model.captureControls.shown.allSatisfy { !$0.isEnabled } }
        await model.send(.setControlsLocked(false))
        await waitOrFail("unlocking enables them") { model.captureControls.shown.allSatisfy(\.isEnabled) }
        #expect(await backend.sets.count == 1, "the session wasn't reconfigured")
        await model.send(.setCaptureControlItems([]))
        await waitOrFail("the pickers are removed") { model.captureControls.shown.isEmpty }
        #expect(await backend.sets.last == [])
        loop.cancel()
        await loop.value
    }

    @Test func picksArePerformedUntilTheStreamEnds() async {
        let (model, backend) = await Self.camera(items: [.lens])
        await model.showCaptureControls(model.captureControlPickers(), on: backend)
        let loop = Task { await model.serveCaptureControlPicks() }
        backend.pick(CaptureControlPick(item: .lens, index: 1))
        await waitOrFail("the lens changes") { model.selectedLensID == Self.ultraWide.id }
        backend.finishPicks()
        await loop.value
    }

    @Test func aDeviceWithoutTheButtonShowsNothing() async {
        let backend = ButtonBackend(lenses: [Self.wide, Self.ultraWide], isSupported: false)
        let (model, _) = await Self.camera(backend: backend)
        await model.observeCaptureControls()
        #expect(!model.captureControls.isSupported)
        #expect(await backend.sets.isEmpty)
    }

    /// A backend that isn't a ``CaptureControlsBackend`` has no button: both loops return at once.
    @Test func aBackendWithoutTheButtonShowsNothing() async {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [Self.wide]), saver: nil)
        model.captureControls.labels = Self.labels
        await model.send(.start)
        await model.send(.setCaptureControlItems([.lens]))
        await model.observeCaptureControls()
        await model.serveCaptureControlPicks()
        #expect(!model.captureControls.isSupported)
        #expect(model.captureControls.shown.isEmpty)
    }

    /// The simulated camera's button takes every picker and never reports a pick.
    @Test func theSimulatedButtonTakesEveryPicker() async {
        let backend = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        #expect(await backend.supportsCaptureControls())
        let picker = CaptureControlPicker(
            item: .lens, title: "Lens", symbolName: "camera", optionTitles: ["1", "2"], selectedIndex: 0, isEnabled: true)
        #expect(await backend.setCaptureControls([picker]) == [.lens])
        await backend.updateCaptureControl(.lens, selectedIndex: 1, isEnabled: false)
        var picks = 0
        for await _ in backend.captureControlPicks { picks += 1 }
        #expect(picks == 0)
    }
}

/// A camera with manual controls and a capture button, which remembers what it was asked to show.
actor ButtonBackend: ManualCaptureBackend, CaptureControlsBackend {
    /// One call of ``updateCaptureControl(_:selectedIndex:isEnabled:)``.
    struct Update: Equatable {
        /// The picker.
        let item: CaptureControlItem
        /// The option in use.
        let selectedIndex: Int
        /// Whether the picker was enabled.
        let isEnabled: Bool
    }

    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { $0.finish() }
    nonisolated let exposureReadings = AsyncStream<ExposureReading> { $0.finish() }
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    nonisolated let captureControlPicks: AsyncStream<CaptureControlPick>
    private nonisolated let pickContinuation: AsyncStream<CaptureControlPick>.Continuation

    /// The device's lenses.
    private let lenses: [Lens]
    /// Whether the device has the button.
    private let isSupported: Bool
    /// How many pickers the system takes.
    private let limit: Int
    /// Whether the next change of the controls fails.
    private var refusesControls = false

    /// The pickers of each ``setCaptureControls(_:)`` call, in order.
    private(set) var sets: [[CaptureControlPicker]] = []
    /// Each ``updateCaptureControl(_:selectedIndex:isEnabled:)`` call, in order.
    private(set) var updates: [Update] = []
    /// How many times the camera was started.
    private(set) var starts = 0

    init(lenses: [Lens], isSupported: Bool = true, limit: Int = .max) {
        self.lenses = lenses
        self.isSupported = isSupported
        self.limit = limit
        (captureControlPicks, pickContinuation) = AsyncStream.makeStream(of: CaptureControlPick.self)
    }

    /// Reports a pick, as the button does.
    nonisolated func pick(_ pick: CaptureControlPick) { pickContinuation.yield(pick) }

    /// Ends the stream of picks.
    nonisolated func finishPicks() { pickContinuation.finish() }

    /// Makes the next change of the controls fail.
    func refuseControls() { refusesControls = true }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { DeviceCapabilities(lenses: lenses) }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { starts += 1 }
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }

    func applyControls(_ controls: DeviceControls) async throws(CaptureError) {
        guard refusesControls else { return }
        refusesControls = false
        throw .configurationFailed
    }
    func setExposureReadingsEnabled(_ enabled: Bool) async {}
    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] { [] }

    func supportsCaptureControls() async -> Bool { isSupported }
    func setCaptureControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem] {
        sets.append(pickers)
        return pickers.prefix(limit).map(\.item)
    }
    func updateCaptureControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async {
        updates.append(Update(item: item, selectedIndex: selectedIndex, isEnabled: isEnabled))
    }
}
