import Foundation
import Testing

@testable import NopeCore

/// Two front cameras, as on the iPad Air (5th generation) (docs/plans/notes-1.1/FL.md): the
/// choice of front lens, the default front lens, Switch Camera, the lens group, Siri and
/// Shortcuts, and presets.
@MainActor
struct FrontLensTests {
    /// The rear wide camera with Bayer RAW.
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1)
    /// A rear ultra wide camera with Bayer RAW.
    static let ultraWide = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5)
    /// 'Front Ultra Wide Camera': no RAW, named 0.5×.
    static let frontUltraWide = Lens(id: "front-ultra", kind: .front, bayerRAWFormat: nil, magnification: 0.5)
    /// 'Front Camera': no RAW, named 1×.
    static let front = Lens(id: "front", kind: .front, bayerRAWFormat: nil, magnification: 1)
    /// A device's only front camera: no name.
    static let onlyFront = Lens(id: "only-front", kind: .front, bayerRAWFormat: nil)

    /// The lenses of an iPad Air (5th generation), in display order.
    static let iPadAir = [wide, frontUltraWide, front]
    /// A device with two rear lenses and two front lenses.
    static let fourLenses = [ultraWide, wide, frontUltraWide, front]
    /// A device with one front camera.
    static let oneFront = [ultraWide, wide, onlyFront]

    // MARK: - The choice of front lens

    @Test func twoNamedFrontLensesAreAChoice() {
        #expect(Lens.frontChoices(in: Self.iPadAir).map(\.id) == ["front-ultra", "front"])
        #expect(Lens.frontChoices(in: Self.oneFront).isEmpty)
        // Two front lenses without names are no choice: the names wouldn't tell them apart.
        let unnamed = [Self.wide, Self.onlyFront, Lens(id: "other-front", kind: .front, bayerRAWFormat: nil)]
        #expect(Lens.frontChoices(in: unnamed).isEmpty)
        #expect(Lens.frontChoices(in: [Self.wide, Self.front, Self.onlyFront]).isEmpty)
    }

    @Test func theDefaultFrontLensIsOneTimes() {
        #expect(Lens.defaultFront(in: Self.iPadAir)?.id == "front")
        #expect(Lens.defaultFront(in: [Self.wide, Self.front, Self.frontUltraWide])?.id == "front")
        #expect(Lens.defaultFront(in: Self.oneFront)?.id == "only-front")
        #expect(Lens.defaultFront(in: [Self.wide]) == nil)
        // Without a 1× front lens, the first that isn't wider; failing that, the first.
        let twoAndHalf = Lens(id: "front-2", kind: .front, bayerRAWFormat: nil, magnification: 2)
        #expect(Lens.defaultFront(in: [Self.frontUltraWide, twoAndHalf])?.id == "front-2")
        #expect(Lens.defaultFront(in: [Self.frontUltraWide])?.id == "front-ultra")
    }

    @Test func theFrontUltraWideLensIsTheWidestFrontLens() {
        #expect(Lens.frontUltraWide(in: Self.iPadAir)?.id == "front-ultra")
        #expect(Lens.frontUltraWide(in: Self.oneFront) == nil)
        let wider = Lens(id: "front-wider", kind: .front, bayerRAWFormat: nil, magnification: 0.4)
        #expect(Lens.frontUltraWide(in: [Self.frontUltraWide, wider, Self.front])?.id == "front-wider")
        #expect(Lens.frontUltraWide(in: [wider, Self.frontUltraWide, Self.front])?.id == "front-wider")
        #expect(Self.frontUltraWide.isFrontUltraWide)
        #expect(!Self.front.isFrontUltraWide)
        #expect(!Self.onlyFront.isFrontUltraWide)
        #expect(!Self.ultraWide.isFrontUltraWide)
    }

    @Test func theCameraStartsOnARearLensOrTheDefaultFrontLens() {
        #expect(DeviceCapabilities(lenses: Self.iPadAir).defaultLens?.id == "wide")
        #expect(DeviceCapabilities(lenses: [Self.ultraWide, Self.front]).defaultLens?.id == "ultra")
        #expect(DeviceCapabilities(lenses: [Self.frontUltraWide, Self.front]).defaultLens?.id == "front")
        #expect(DeviceCapabilities(lenses: []).defaultLens == nil)
    }

    // MARK: - Switch Camera and the lens group

    @Test func switchCameraReturnsToTheLastFrontLens() {
        let lenses = Self.fourLenses
        // From a rear lens: the default front lens, then the front lens last used.
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.wide, lastRearID: nil, lastFrontID: nil) == "front")
        #expect(
            CameraSwitch.target(lenses: lenses, selected: Self.wide, lastRearID: "wide", lastFrontID: "front-ultra")
                == "front-ultra")
        // A remembered front lens that isn't a front lens of this device is ignored.
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.wide, lastRearID: nil, lastFrontID: "gone") == "front")
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.wide, lastRearID: nil, lastFrontID: "ultra") == "front")
        // From a front lens: the rear lens last used, else the wide camera, else the first rear lens.
        #expect(
            CameraSwitch.target(lenses: lenses, selected: Self.frontUltraWide, lastRearID: "ultra", lastFrontID: nil)
                == "ultra")
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.front, lastRearID: nil, lastFrontID: nil) == "wide")
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.front, lastRearID: "gone", lastFrontID: nil) == "wide")
        #expect(
            CameraSwitch.target(lenses: [Self.ultraWide, Self.front], selected: Self.front, lastRearID: nil, lastFrontID: nil)
                == "ultra")
        // Before the camera is ready, as from a rear lens.
        #expect(CameraSwitch.target(lenses: lenses, selected: nil, lastRearID: nil, lastFrontID: nil) == "front")
    }

    @Test func switchCameraNeedsAFrontAndARearCamera() {
        #expect(CameraSwitch.target(lenses: [Self.wide], selected: Self.wide, lastRearID: nil, lastFrontID: nil) == nil)
        #expect(
            CameraSwitch.target(
                lenses: [Self.frontUltraWide, Self.front], selected: Self.front, lastRearID: nil, lastFrontID: nil) == nil)
    }

    @Test func oneFrontCameraSwitchesAsBefore() {
        #expect(
            CameraSwitch.target(lenses: Self.oneFront, selected: Self.wide, lastRearID: nil, lastFrontID: nil)
                == "only-front")
        #expect(
            CameraSwitch.target(lenses: Self.oneFront, selected: Self.onlyFront, lastRearID: "ultra", lastFrontID: nil)
                == "ultra")
    }

    @Test func theLensGroupShowsTheFrontLensesWhileOneIsInUse() {
        let rear = CameraSwitch.lensGroup(lenses: Self.fourLenses, selected: Self.wide)
        #expect(rear.map(\.id) == ["ultra", "wide"])
        #expect(CameraSwitch.lensGroup(lenses: Self.fourLenses, selected: nil).map(\.id) == ["ultra", "wide"])
        #expect(CameraSwitch.lensGroup(lenses: Self.fourLenses, selected: Self.front).map(\.id) == ["front-ultra", "front"])
        #expect(
            CameraSwitch.lensGroup(lenses: Self.fourLenses, selected: Self.frontUltraWide).map(\.id)
                == ["front-ultra", "front"])
        // One front camera: the rear lenses stay, as before.
        #expect(CameraSwitch.lensGroup(lenses: Self.oneFront, selected: Self.onlyFront).map(\.id) == ["ultra", "wide"])
        // iPhone Duo: no choice between its two front cameras, so the rear lenses stay on either.
        #expect(CameraSwitch.lensGroup(lenses: Self.duo, selected: Self.innerFront).map(\.id) == ["wide"])
        #expect(CameraSwitch.lensGroup(lenses: Self.duo, selected: Self.outerFront).map(\.id) == ["wide"])
    }

    // MARK: - Siri and Shortcuts

    @Test func shortcutLensesFindTheirLens() {
        #expect(ShortcutLens.front.lens(in: Self.fourLenses)?.id == "front")
        #expect(ShortcutLens.frontUltraWide.lens(in: Self.fourLenses)?.id == "front-ultra")
        #expect(ShortcutLens.frontUltraWide.lens(in: Self.oneFront) == nil)
        #expect(ShortcutLens.front.lens(in: Self.oneFront)?.id == "only-front")
        #expect(ShortcutLens.ultraWide.lens(in: Self.fourLenses)?.id == "ultra")
        #expect(ShortcutLens.wide.lens(in: Self.fourLenses)?.id == "wide")
        #expect(ShortcutLens.telephoto.lens(in: Self.fourLenses) == nil)
        #expect(ShortcutLens.allCases.map(\.kind) == [.ultraWide, .wide, .telephoto, .front, .front])
    }

    /// A started model with the four lenses.
    private func makeModel(_ backend: ScriptedBackend) async -> CameraModel {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        await model.send(.start)
        return model
    }

    /// Submits a request and serves it.
    private func run(_ request: ShortcutRequest, on model: CameraModel) async -> ShortcutOutcome {
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        return await inbox.submit(request)
    }

    // MARK: - iPhone Duo: the front camera beside the display in use

    /// The iPhone Duo's outer front camera ('builtInOuterUltraWideCamera').
    static let outerFront = Lens(id: "outer", kind: .front, bayerRAWFormat: nil, display: .outer)
    /// The iPhone Duo's inner front camera ('builtInInnerUltraWideCamera').
    static let innerFront = Lens(id: "inner", kind: .front, bayerRAWFormat: nil, display: .inner)
    /// The lenses of a foldable iPhone, as the catalog lists them: a rear lens, then the outer
    /// and inner front cameras with the same multiplier, so no choice of front lens.
    static let duo = [wide, outerFront, innerFront]

    @Test func theDefaultFrontLensIsTheOneBesideTheDisplayInUse() {
        #expect(Lens.defaultFront(in: Self.duo, display: .outer)?.id == "outer")
        #expect(Lens.defaultFront(in: Self.duo, display: .inner)?.id == "inner")
        // An unknown display keeps the rule for one display: the first front lens.
        #expect(Lens.defaultFront(in: Self.duo, display: nil)?.id == "outer")
        // A device with one display has no front lens beside a display.
        #expect(Lens.frontBeside(.inner, in: Self.iPadAir) == nil)
        #expect(Lens.defaultFront(in: Self.iPadAir, display: .inner)?.id == "front")
        #expect(Lens.frontBeside(nil, in: Self.duo) == nil)
    }

    @Test func switchCameraTakesTheFrontCameraBesideTheDisplay() {
        // From the rear lens, the front camera beside the display, even when the other was last.
        #expect(CameraSwitch.target(lenses: Self.duo, selected: Self.wide, lastRearID: nil, lastFrontID: "outer", display: .inner) == "inner")
        #expect(CameraSwitch.target(lenses: Self.duo, selected: Self.wide, lastRearID: nil, lastFrontID: "inner", display: .outer) == "outer")
        // An unknown display: the last front lens, as on any device.
        #expect(CameraSwitch.target(lenses: Self.duo, selected: Self.wide, lastRearID: nil, lastFrontID: "inner", display: nil) == "inner")
        // From a front lens, back to the rear lens.
        #expect(CameraSwitch.target(lenses: Self.duo, selected: Self.innerFront, lastRearID: nil, lastFrontID: "inner", display: .inner) == "wide")
        // On a device with one display, the display changes nothing.
        #expect(CameraSwitch.target(lenses: Self.iPadAir, selected: Self.wide, lastRearID: nil, lastFrontID: nil, display: .outer) == "front")
    }

    @Test func theFrontLensFollowsTheDisplay() {
        // A front lens beside the other display gives way to the one beside this display.
        #expect(CameraSwitch.lensFollowing(display: .inner, lenses: Self.duo, selected: Self.outerFront) == "inner")
        #expect(CameraSwitch.lensFollowing(display: .outer, lenses: Self.duo, selected: Self.innerFront) == "outer")
        // Already beside it, a rear lens, no lens yet, an unknown display, or a front lens of a
        // device with one display: no change.
        #expect(CameraSwitch.lensFollowing(display: .inner, lenses: Self.duo, selected: Self.innerFront) == nil)
        #expect(CameraSwitch.lensFollowing(display: .inner, lenses: Self.duo, selected: Self.wide) == nil)
        #expect(CameraSwitch.lensFollowing(display: .inner, lenses: Self.duo, selected: nil) == nil)
        #expect(CameraSwitch.lensFollowing(display: nil, lenses: Self.duo, selected: Self.outerFront) == nil)
        #expect(CameraSwitch.lensFollowing(display: .inner, lenses: Self.iPadAir, selected: Self.front) == nil)
        // No front lens beside the new display: no change.
        #expect(CameraSwitch.lensFollowing(display: .inner, lenses: [Self.wide, Self.outerFront], selected: Self.outerFront) == nil)
    }

    @Test func theModelFollowsTheDisplayItIsTold() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: Self.duo))
        let model = await makeModel(backend)
        #expect(model.display == nil)
        // On a rear lens the display only is recorded.
        await model.send(.setDisplay(.outer))
        #expect(model.display == .outer)
        #expect(model.selectedLensID == "wide")
        await model.send(.selectLens("outer"))
        // Unfolded: the inner front camera.
        await model.send(.setDisplay(.inner))
        #expect(model.selectedLensID == "inner")
        #expect(await backend.startRequests.last?.lens.id == "inner")
        // Folded again: the outer one.
        await model.send(.setDisplay(.outer))
        #expect(model.selectedLensID == "outer")
        // Unknown: the lens stays.
        await model.send(.setDisplay(nil))
        #expect(model.selectedLensID == "outer")
        #expect(!CameraIntent.setDisplay(.inner).isActivity)
    }

    @Test func aDisplayToldBeforeTheCameraIsReadyIsKept() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: Self.duo))
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        // The hinge can report before the camera starts: nothing to follow yet, the display is kept.
        await model.send(.setDisplay(.inner))
        #expect(model.display == .inner)
        #expect(model.selectedLensID == nil)
        await model.send(.start)
        #expect(model.selectedLensID == "wide")
        let lenses = model.capabilities?.lenses ?? []
        #expect(CameraSwitch.target(lenses: lenses, selected: model.selectedLens, lastRearID: nil, lastFrontID: nil, display: model.display) == "inner")
        #expect(await run(.selectLens(.front), on: model) == .lensSelected(.front))
        #expect(model.selectedLensID == "inner")
    }

    @Test func siriFrontMeansTheFrontCameraBesideTheDisplay() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: Self.duo))
        let model = await makeModel(backend)
        await model.send(.setDisplay(.inner))
        #expect(await run(.selectLens(.front), on: model) == .lensSelected(.front))
        #expect(model.selectedLensID == "inner")
        #expect(ShortcutLens.front.lens(in: Self.duo, display: .outer)?.id == "outer")
        #expect(ShortcutLens.front.lens(in: Self.duo)?.id == "outer")
    }

    @Test func frontMeansTheDefaultFrontLensAndFrontUltraWideTheWiderOne() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: Self.fourLenses))
        let model = await makeModel(backend)
        #expect(await run(.selectLens(.front), on: model) == .lensSelected(.front))
        #expect(model.selectedLensID == "front")
        #expect(await run(.selectLens(.frontUltraWide), on: model) == .lensSelected(.frontUltraWide))
        #expect(model.selectedLensID == "front-ultra")
        // Asking for the lens in use keeps it, without restarting the camera.
        let starts = await backend.startRequests.count
        #expect(await run(.selectLens(.frontUltraWide), on: model) == .lensSelected(.frontUltraWide))
        #expect(await backend.startRequests.count == starts)
        // 'Front' from the front ultra wide lens switches to the 1× front lens.
        #expect(await run(.selectLens(.front), on: model) == .lensSelected(.front))
        #expect(model.selectedLensID == "front-ultra")
    }

    @Test func aPhotoWithTheFrontUltraWideLensUsesIt() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: Self.fourLenses))
        let model = await makeModel(backend)
        #expect(await run(.takePhoto(PhotoShortcut(lens: .frontUltraWide)), on: model) == .saved(isSigned: false))
        #expect(await backend.captureRequests.last?.lens.id == "front-ultra")
        #expect(await run(.takePhoto(PhotoShortcut(lens: .front)), on: model) == .saved(isSigned: false))
        #expect(await backend.captureRequests.last?.lens.id == "front")
    }

    @Test func aDeviceWithOneFrontCameraHasNoFrontUltraWide() async {
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: Self.oneFront))
        let model = await makeModel(backend)
        #expect(await run(.selectLens(.frontUltraWide), on: model) == .lensUnavailable)
        #expect(await run(.takePhoto(PhotoShortcut(lens: .frontUltraWide)), on: model) == .lensUnavailable)
        #expect(await backend.captureRequests.isEmpty)
        #expect(await run(.selectLens(.front), on: model) == .lensSelected(.front))
        #expect(model.selectedLensID == "only-front")
    }

    @Test func aPhotoSizeForTheFrontUltraWideLensIsItsOwn() async {
        let sizes = [PhotoDimensions(width: 2736, height: 2052), PhotoDimensions(width: 4032, height: 3024)]
        let frontUltraWide = Lens(
            id: "front-ultra", kind: .front, bayerRAWFormat: nil, magnification: 0.5, photoDimensions: sizes)
        let front = Lens(
            id: "front", kind: .front, bayerRAWFormat: nil, magnification: 1,
            photoDimensions: [PhotoDimensions(width: 2016, height: 1512), PhotoDimensions(width: 3088, height: 2316)])
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: [Self.wide, frontUltraWide, front]))
        let model = await makeModel(backend)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let inbox = ShortcutInbox(sleep: ShortcutTests.neverTimesOut)
        let server = Task { await model.serveShortcuts(from: inbox, settings: settings) }
        defer { server.cancel() }
        await waitUntil { inbox.isServed }
        let request = PhotoSizeShortcut(lens: .frontUltraWide, size: .largest)
        #expect(await inbox.submit(.setPhotoSize(request)) == .photoSizeSet)
        #expect(settings.photoSize(for: frontUltraWide) == PhotoDimensions(width: 4032, height: 3024))
        // The 1× front lens keeps its own default size.
        #expect(settings.photoSize(for: front) == PhotoDimensions(width: 2016, height: 1512))
        #expect(settings.photoSizes.count == 1)
    }

    // MARK: - Presets

    @Test func presetsFindTheirFrontLens() {
        let capabilities = DeviceCapabilities(lenses: Self.fourLenses)
        // The same lens by its identifier.
        #expect(CameraSetup.LensChoice(Self.frontUltraWide).match(in: capabilities)?.id == "front-ultra")
        // On another device (other identifiers), the front lens of the nearest magnification.
        var ultraChoice = CameraSetup.LensChoice(Self.frontUltraWide)
        ultraChoice.id = "elsewhere"
        #expect(ultraChoice.match(in: capabilities)?.id == "front-ultra")
        var oneChoice = CameraSetup.LensChoice(Self.front)
        oneChoice.id = "elsewhere"
        #expect(oneChoice.match(in: capabilities)?.id == "front")
        // A preset saved with a one-front-camera device's front lens (no magnification, read as
        // 1) lands on the 1× front lens.
        var older = CameraSetup.LensChoice(Self.onlyFront)
        older.id = "elsewhere"
        #expect(older.magnification == nil)
        #expect(older.match(in: capabilities)?.id == "front")
        // And a preset that stored 1.0 explicitly does too.
        older.magnification = 1.0
        #expect(older.match(in: capabilities)?.id == "front")
    }

    // MARK: - One front choice (issue #297)

    @Test func everyChoiceKeepsEveryLens() {
        for lenses in [Self.iPadAir, Self.fourLenses, Self.oneFront, Self.duo] {
            #expect(Lens.offered(lenses, front: .everyChoice) == lenses)
        }
    }

    @Test func uncroppedOnlyKeepsTheWidestFrontViewAndTheRearLenses() {
        #expect(Lens.offered(Self.iPadAir, front: .uncroppedOnly) == [Self.wide, Self.frontUltraWide])
        #expect(Lens.offered(Self.fourLenses, front: .uncroppedOnly).map(\.id) == ["ultra", "wide", "front-ultra"])
        // The widest is kept whatever the order.
        #expect(Lens.offered([Self.wide, Self.front, Self.frontUltraWide], front: .uncroppedOnly).map(\.id) == ["wide", "front-ultra"])
    }

    @Test func uncroppedOnlyChangesNothingWithoutAChoiceOfFrontViews() {
        // One front camera, no front camera, or front lenses without names (no choice).
        #expect(Lens.offered(Self.oneFront, front: .uncroppedOnly) == Self.oneFront)
        #expect(Lens.offered([Self.ultraWide, Self.wide], front: .uncroppedOnly).map(\.id) == ["ultra", "wide"])
        let unnamed = [Self.wide, Self.onlyFront, Lens(id: "other-front", kind: .front, bayerRAWFormat: nil)]
        #expect(Lens.offered(unnamed, front: .uncroppedOnly) == unnamed)
        // iPhone Duo: a front camera beside each display is a separate camera; both stay.
        #expect(Lens.offered(Self.duo, front: .uncroppedOnly) == Self.duo)
        let named = [
            Self.wide, Lens(id: "outer", kind: .front, bayerRAWFormat: nil, magnification: 0.5, display: .outer),
            Lens(id: "inner", kind: .front, bayerRAWFormat: nil, magnification: 1, display: .inner),
        ]
        #expect(Lens.offered(named, front: .uncroppedOnly) == named)
    }

    @Test func withOneFrontChoiceTheRearButtonsStayAndSwitchCameraGoesToTheKeptView() {
        let lenses = Lens.offered(Self.fourLenses, front: .uncroppedOnly)
        let kept = Self.frontUltraWide
        #expect(Lens.frontChoices(in: lenses).isEmpty)
        #expect(Lens.defaultFront(in: lenses) == kept)
        // The front lens in use: the rear lens buttons, none of them the lens in use.
        #expect(CameraSwitch.lensGroup(lenses: lenses, selected: kept).map(\.id) == ["ultra", "wide"])
        #expect(CameraSwitch.lensGroup(lenses: lenses, selected: Self.wide).map(\.id) == ["ultra", "wide"])
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.wide, lastRearID: nil, lastFrontID: nil) == "front-ultra")
        // A front view used before, now not offered: Switch Camera takes the kept one.
        #expect(CameraSwitch.target(lenses: lenses, selected: Self.wide, lastRearID: nil, lastFrontID: "front") == "front-ultra")
        #expect(CameraSwitch.target(lenses: lenses, selected: kept, lastRearID: "ultra", lastFrontID: nil) == "ultra")
        // A preset saved on either view lands on the kept one.
        let capabilities = DeviceCapabilities(lenses: lenses)
        #expect(CameraSetup.LensChoice(Self.front).match(in: capabilities)?.id == "front-ultra")
        #expect(CameraSetup.LensChoice(Self.frontUltraWide).match(in: capabilities)?.id == "front-ultra")
    }

    @Test func siriAndShortcutsReachTheKeptFrontViewByEitherName() async {
        let lenses = Lens.offered(Self.fourLenses, front: .uncroppedOnly)
        #expect(ShortcutLens.frontUltraWide.lens(in: lenses)?.id == "front-ultra")
        #expect(ShortcutLens.front.lens(in: lenses)?.id == "front-ultra")
        let backend = ScriptedBackend(capabilities: DeviceCapabilities(lenses: lenses))
        let model = await makeModel(backend)
        #expect(await run(.selectLens(.front), on: model) == .lensSelected(.front))
        #expect(model.selectedLensID == "front-ultra")
        #expect(await run(.selectLens(.wide), on: model) == .lensSelected(.wide))
        #expect(await run(.selectLens(.frontUltraWide), on: model) == .lensSelected(.frontUltraWide))
        #expect(model.selectedLensID == "front-ultra")
    }
}
