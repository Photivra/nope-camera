import NopeCore
import Testing

@testable import NopeCapture

/// Builds a camera description with plausible iPhone values.
func camera(
    _ id: String, _ type: CameraDeviceDescription.DeviceType, _ position: CameraDeviceDescription.Position = .back,
    fieldOfView: Double = 70, virtual: Bool = false,
    raw: [CameraDeviceDescription.RAWPixelFormat] = [.init(code: 0x6267_6734, isBayer: true)], hevc: Bool = true,
    distortionSwitch: Bool = false
) -> CameraDeviceDescription {
    CameraDeviceDescription(
        uniqueID: id, deviceType: type, position: position, isVirtual: virtual, rawPixelFormats: raw,
        supportsHEVC: hevc, isoRange: 50...12800, exposureDurationRange: 0.000014...1, aperture: .fixed(1.78),
        maxBracketedPhotoCount: 8,
        photoDimensions: [PhotoDimensions(width: 8064, height: 6048), PhotoDimensions(width: 4032, height: 3024)],
        fieldOfViewDegrees: fieldOfView, canTurnOffDistortionCorrection: distortionSwitch)
}

struct LensCatalogTests {
    @Test func keepsPhysicalCamerasInDisplayOrder() {
        let lenses = LensCatalog.lenses(from: [
            camera("front", .wideAngle, .front, fieldOfView: 80),
            camera("tele", .telephoto, fieldOfView: 15.6),
            camera("triple", .other),
            camera("virtual-wide", .wideAngle, virtual: true),
            camera("wide", .wideAngle, fieldOfView: 70.3),
            camera("ultra", .ultraWide, fieldOfView: 106.2),
        ], options: TestConfiguration.capture)
        #expect(lenses.map(\.id) == ["ultra", "wide", "tele", "front"])
        #expect(lenses.map(\.kind) == [.ultraWide, .wide, .telephoto, .front])
        #expect(lenses.map(\.magnification) == [0.5, 1, 5, nil])
    }

    /// A dual rear camera with no telephoto, like the iPhone Duo's two 48 MP cameras: the lens
    /// row lists only what discovery finds, so no telephoto lens appears.
    @Test func dualRearCameraHasNoTelephoto() {
        let lenses = LensCatalog.lenses(from: [
            camera("dual-wide", .other),
            camera("wide", .wideAngle, fieldOfView: 70.3),
            camera("ultra", .ultraWide, fieldOfView: 106.2),
            camera("front", .wideAngle, .front, fieldOfView: 80),
        ], options: TestConfiguration.capture)
        #expect(lenses.map(\.kind) == [.ultraWide, .wide, .front])
        #expect(!lenses.contains { $0.kind == .telephoto })
        #expect(lenses.map(\.magnification) == [0.5, 1, nil])
        #expect(lenses.allSatisfy { $0.supportsBayerRAW })
    }

    @Test func copiesCapabilities() throws {
        let lens = try #require(LensCatalog.lenses(from: [camera("wide", .wideAngle)], options: TestConfiguration.capture).first)
        #expect(lens.bayerRAWFormat == "bgg4")
        #expect(lens.processedFallback == .heif)
        #expect(lens.isoRange == 50...12800)
        #expect(lens.exposureDurationRange == 0.000014...1)
        #expect(lens.aperture == .fixed(1.78))
        #expect(lens.maxBracketedPhotoCount == 8)
        #expect(lens.photoDimensions.first == PhotoDimensions(width: 4032, height: 3024))
    }

    @Test func distortionCorrectionIsWhatTheCameraReports() throws {
        // Issue #80: a camera that offers the switch has it turned off; one that doesn't may
        // correct its processed photos.
        let lenses = LensCatalog.lenses(from: [
            camera("ultra", .ultraWide, fieldOfView: 106, distortionSwitch: true), camera("wide", .wideAngle),
        ], options: TestConfiguration.capture)
        #expect(lenses.first { $0.id == "ultra" }?.distortionCorrection == .turnedOff)
        #expect(lenses.first { $0.id == "wide" }?.distortionCorrection == .notSwitchable)
    }

    @Test func closestFocusAndStabilizationAreWhatTheCameraReports() throws {
        // docs/design/device-feedback-1.0.md, sections 3 and 4: −1 is unknown.
        let wide = CameraDeviceDescription(
            uniqueID: "wide", deviceType: .wideAngle, position: .back, isVirtual: false, rawPixelFormats: [],
            supportsHEVC: true, isoRange: 50...12800, exposureDurationRange: 0.000014...1, aperture: .fixed(1.78),
            maxBracketedPhotoCount: 8, photoDimensions: [], fieldOfViewDegrees: 70, minimumFocusDistance: 200,
            reportsStabilization: true, reportsFlicker: true)
        let lenses = LensCatalog.lenses(from: [wide, camera("ultra", .ultraWide, fieldOfView: 106)], options: TestConfiguration.capture)
        let reported = try #require(lenses.first { $0.id == "wide" })
        #expect(reported.minimumFocusDistance == 200)
        #expect(reported.reportsStabilization)
        #expect(reported.reportsFlicker)
        let unknown = try #require(lenses.first { $0.id == "ultra" })
        #expect(unknown.minimumFocusDistance == nil)
        #expect(!unknown.reportsStabilization)
        #expect(!unknown.reportsFlicker)
    }

    @Test func proRAWIsNotBayerRAW() throws {
        let proRAW = CameraDeviceDescription.RAWPixelFormat(code: 0x6C36_3472, isBayer: false)
        let lens = try #require(
            LensCatalog.lenses(from: [camera("tele", .telephoto, raw: [proRAW], hevc: false)], options: TestConfiguration.capture).first)
        #expect(!lens.supportsBayerRAW)
        #expect(lens.processedFallback == .jpeg)
    }

    @Test func firstBayerFormatWins() throws {
        let formats: [CameraDeviceDescription.RAWPixelFormat] = [
            .init(code: 0x6C36_3472, isBayer: false), .init(code: 0x7267_6734, isBayer: true),
        ]
        let lens = try #require(LensCatalog.lenses(from: [camera("ultra", .ultraWide, raw: formats)], options: TestConfiguration.capture).first)
        #expect(lens.bayerRAWFormat == "rgg4")
    }

    @Test func withoutARearWideCameraMagnificationIsUnknown() {
        let lenses = LensCatalog.lenses(from: [
            camera("front", .wideAngle, .front), camera("ultra", .ultraWide), camera("tele", .telephoto),
        ], options: TestConfiguration.capture)
        #expect(lenses.map(\.id) == ["ultra", "tele", "front"])
        #expect(lenses.allSatisfy { $0.magnification == nil })
    }

    @Test func unspecifiedPositionCountsAsRear() {
        let lenses = LensCatalog.lenses(from: [camera("wide", .wideAngle, .unspecified)], options: TestConfiguration.capture)
        #expect(lenses.first?.kind == .wide)
        #expect(lenses.first?.magnification == 1)
    }

    @Test(arguments: [
        (106.2, 70.3, 0.5), (70.3, 70.3, 1.0), (31.0, 70.3, 2.5), (26.4, 70.3, 3.0), (15.6, 70.3, 5.0),
    ])
    func magnificationIsRoundedForLabels(fieldOfView: Double, reference: Double, expected: Double) {
        #expect(LensCatalog.magnification(fieldOfView: fieldOfView, reference: reference) == expected)
    }

    @Test(arguments: [(0.0, 70.0), (70.0, 0.0), (180.0, 70.0), (70.0, -1.0)])
    func invalidAnglesGiveNoMagnification(fieldOfView: Double, reference: Double) {
        #expect(LensCatalog.magnification(fieldOfView: fieldOfView, reference: reference) == nil)
    }

    @Test func equivalentFocalLengthComesFromTheAngleAndShape() throws {
        // An iPhone wide camera reports about 69.4 degrees across a 4:3 frame: about 25 mm
        // (Apple lists it as 24 mm).
        let lens = try #require(LensCatalog.lenses(from: [camera("wide", .wideAngle, fieldOfView: 69.4)], options: TestConfiguration.capture).first)
        let focalLength = try #require(lens.equivalentFocalLength)
        #expect(abs(focalLength - 24.96) < 0.05)
        let fourByThree = try #require(LensCatalog.equivalentFocalLength(fieldOfView: 69.4, photoSize: nil))
        #expect(abs(fourByThree - focalLength) < 1e-9)
        // A 3:2 frame has a shorter diagonal for the same width.
        let threeByTwo = try #require(
            LensCatalog.equivalentFocalLength(fieldOfView: 69.4, photoSize: PhotoDimensions(width: 3, height: 2)))
        #expect(threeByTwo > focalLength)
        // A size without area falls back to 4:3.
        let empty = try #require(
            LensCatalog.equivalentFocalLength(fieldOfView: 69.4, photoSize: PhotoDimensions(width: 0, height: 0)))
        #expect(abs(empty - focalLength) < 1e-9)
    }

    @Test(arguments: [0.0, 180.0, -5.0])
    func invalidAnglesGiveNoFocalLength(fieldOfView: Double) {
        #expect(LensCatalog.equivalentFocalLength(fieldOfView: fieldOfView, photoSize: nil) == nil)
    }
}

/// Builds a virtual camera description: its constituents' identifiers and its switch-over zoom
/// factors.
func virtualCamera(_ ids: [String], _ factors: [Double]) -> VirtualCameraDescription {
    VirtualCameraDescription(constituentIDs: ids, switchOverZoomFactors: factors)
}

/// Lens labels from the system's virtual cameras: the zoom factor the system assigns a lens,
/// divided by the rear wide camera's (docs/design/pinch-lens.md).
struct LensCatalogSystemNameTests {
    /// The iPhone 16 Pro Max's cameras, as the device check on iOS 27.2.1 reported them.
    static let proMax = [
        camera("front", .wideAngle, .front, fieldOfView: 73.7),
        camera("tele", .telephoto, fieldOfView: 17.2),
        camera("wide", .wideAngle, fieldOfView: 74.6),
        camera("ultra", .ultraWide, fieldOfView: 106.2),
    ]

    /// The iPhone 16 Pro Max's virtual cameras: triple, dual wide and dual.
    static let proMaxVirtual = [
        virtualCamera(["ultra", "wide", "tele"], [2, 10]),
        virtualCamera(["ultra", "wide"], [2]),
        virtualCamera(["wide", "tele"], [5]),
    ]

    @Test func iPhone16ProMaxUsesTheSystemNames() {
        let lenses = LensCatalog.lenses(from: Self.proMax, virtualCameras: Self.proMaxVirtual, options: TestConfiguration.capture)
        #expect(lenses.map(\.id) == ["ultra", "wide", "tele", "front"])
        #expect(lenses.map(\.magnification) == [0.5, 1, 5, nil])
    }

    @Test func withoutVirtualCamerasTheFieldOfViewIsUsed() {
        let lenses = LensCatalog.lenses(from: Self.proMax, virtualCameras: [], options: TestConfiguration.capture)
        #expect(lenses.map(\.id) == ["ultra", "wide", "tele", "front"])
        #expect(lenses.map(\.magnification) == [0.6, 1, 5, nil])
        #expect(LensCatalog.lenses(from: Self.proMax, options: TestConfiguration.capture).map(\.magnification) == [0.6, 1, 5, nil])
    }

    @Test(arguments: [
        ([virtualCamera(["ultra", "wide", "tele"], [2, 6])], [0.5, 1, 3]),
        ([virtualCamera(["ultra", "wide", "tele"], [2, 4])], [0.5, 1, 2]),
        ([virtualCamera(["ultra", "wide", "tele"], [2, 5])], [0.5, 1, 2.5]),
        ([virtualCamera(["ultra", "wide", "tele"], [2, 8])], [0.5, 1, 4]),
        // Dual alone: the ultra wide falls back to its field of view.
        ([virtualCamera(["wide", "tele"], [5])], [0.6, 1, 5]),
        // Dual wide alone: the telephoto falls back to its field of view.
        ([virtualCamera(["ultra", "wide"], [2])], [0.5, 1, 5]),
    ])
    func switchOverFactorsNameTheLenses(virtual: [VirtualCameraDescription], expected: [Double]) {
        let lenses = LensCatalog.lenses(from: Self.proMax, virtualCameras: virtual, options: TestConfiguration.capture)
        #expect(lenses.filter { $0.kind != .front }.map(\.magnification) == expected)
    }

    @Test(arguments: [
        // One factor fewer than needed.
        [virtualCamera(["ultra", "wide", "tele"], [2])],
        // Too many factors.
        [virtualCamera(["ultra", "wide"], [2, 10])],
        // Factors that aren't finite and above 0.
        [virtualCamera(["ultra", "wide", "tele"], [0, 10])],
        [virtualCamera(["ultra", "wide", "tele"], [-2, 10])],
        [virtualCamera(["ultra", "wide", "tele"], [.nan, 10])],
        [virtualCamera(["ultra", "wide", "tele"], [2, .infinity])],
        // No rear wide camera among the constituents.
        [virtualCamera(["ultra", "tele"], [10])],
        // Unknown constituents name no lens.
        [virtualCamera(["mystery", "other"], [2])],
    ])
    func malformedVirtualCamerasFallBackToTheFieldOfView(virtual: [VirtualCameraDescription]) {
        let lenses = LensCatalog.lenses(from: Self.proMax, virtualCameras: virtual, options: TestConfiguration.capture)
        #expect(lenses.map(\.magnification) == [0.6, 1, 5, nil])
    }

    @Test func anUnknownConstituentLeavesTheOthersNamed() {
        let lenses = LensCatalog.lenses(
            from: Self.proMax, virtualCameras: [virtualCamera(["mystery", "wide", "tele"], [2, 12])], options: TestConfiguration.capture)
        #expect(lenses.map(\.magnification) == [0.6, 1, 6, nil])
    }

    @Test func aNameThatContradictsTheKindIsRejected() {
        // An ultra wide named 2x and a telephoto named 0.5x keep their field-of-view names.
        let ultraAtTwo = LensCatalog.lenses(
            from: Self.proMax, virtualCameras: [virtualCamera(["wide", "ultra"], [2])], options: TestConfiguration.capture)
        #expect(ultraAtTwo.map(\.magnification) == [0.6, 1, 5, nil])
        let teleAtHalf = LensCatalog.lenses(
            from: Self.proMax, virtualCameras: [virtualCamera(["tele", "wide"], [2])], options: TestConfiguration.capture)
        #expect(teleAtHalf.map(\.magnification) == [0.6, 1, 5, nil])
        // An ultra wide whose name rounds to 0 keeps its field-of-view name too.
        let ultraAtZero = LensCatalog.lenses(
            from: Self.proMax, virtualCameras: [virtualCamera(["ultra", "wide"], [40])], options: TestConfiguration.capture)
        #expect(ultraAtZero.map(\.magnification) == [0.6, 1, 5, nil])
    }

    @Test func theVirtualCameraWithMoreConstituentsWins() {
        let triple = virtualCamera(["ultra", "wide", "tele"], [2, 10])
        let dual = virtualCamera(["wide", "tele"], [3])
        for order in [[triple, dual], [dual, triple]] {
            let lenses = LensCatalog.lenses(from: Self.proMax, virtualCameras: order, options: TestConfiguration.capture)
            #expect(lenses.map(\.magnification) == [0.5, 1, 5, nil])
        }
    }

    @Test func theFrontCameraNeverGetsAName() {
        let lenses = LensCatalog.lenses(
            from: Self.proMax, virtualCameras: [virtualCamera(["front", "wide"], [2])], options: TestConfiguration.capture)
        #expect(lenses.first { $0.id == "front" }?.magnification == nil)
    }

    @Test func withoutARearWideCameraNoLensIsNamed() {
        let lenses = LensCatalog.lenses(
            from: Self.proMax.filter { $0.uniqueID != "wide" }, virtualCameras: Self.proMaxVirtual, options: TestConfiguration.capture)
        // Without names the rear lenses keep the reported order, as today.
        #expect(lenses.map(\.id) == ["tele", "ultra", "front"])
        #expect(lenses.allSatisfy { $0.magnification == nil })
    }

    @Test func namesAreRoundedToOneDecimal() {
        let close = LensCatalog.lenses(from: Self.proMax, virtualCameras: [virtualCamera(["ultra", "wide"], [2.04])], options: TestConfiguration.capture)
        #expect(close.first?.magnification == 0.5)
        let thirds = LensCatalog.systemMagnifications(
            wideID: "wide", virtualCameras: [virtualCamera(["ultra", "wide", "tele"], [3, 7])])
        #expect(thirds == ["ultra": 0.3, "wide": 1, "tele": 2.3])
        for value in thirds.values {
            #expect(((value * 10).rounded() / 10) == value)
        }
    }

    @Test func factorsAreAbsoluteNotCumulative() {
        // Triple [2, 10]: the telephoto is at 10 on the ultra wide's scale, not 2 × 10.
        #expect(
            LensCatalog.systemMagnifications(wideID: "wide", virtualCameras: [Self.proMaxVirtual[0]])
                == ["ultra": 0.5, "wide": 1, "tele": 5])
        #expect(LensCatalog.systemMagnifications(wideID: nil, virtualCameras: Self.proMaxVirtual).isEmpty)
    }

    @Test func singleRearCameraStaysOneTimes() {
        let lenses = LensCatalog.lenses(
            from: [camera("wide", .wideAngle, fieldOfView: 74.6), camera("front", .wideAngle, .front)],
            virtualCameras: [], options: TestConfiguration.capture)
        #expect(lenses.map(\.magnification) == [1, nil])
    }
}

/// Two front cameras, as the iPad Air (5th generation) reports them (front lens probe,
/// 2026-12-09; docs/plans/notes-1.1/FL.md): 'Front Camera', a wide angle device with
/// `displayVideoZoomFactorMultiplier` 1.0, then 'Front Ultra Wide Camera', an ultra wide device
/// with 0.5, both without RAW.
struct FrontLensCatalogTests {
    /// A front camera without RAW, with a display zoom multiplier.
    static func front(
        _ id: String, _ type: CameraDeviceDescription.DeviceType = .wideAngle, multiplier: Double?,
        position: CameraDeviceDescription.Position = .front, virtual: Bool = false
    ) -> CameraDeviceDescription {
        CameraDeviceDescription(
            uniqueID: id, deviceType: type, position: position, isVirtual: virtual, rawPixelFormats: [],
            supportsHEVC: true, isoRange: 20...1920, exposureDurationRange: 0.000014...1, aperture: .fixed(2.4),
            maxBracketedPhotoCount: 8, photoDimensions: [PhotoDimensions(width: 4032, height: 3024)],
            fieldOfViewDegrees: 62.8, displayVideoZoomFactorMultiplier: multiplier)
    }

    /// The iPad Air (5th generation)'s cameras, in the order discovery reports them.
    static let iPadAir: [CameraDeviceDescription] = [
        camera("back", .wideAngle, fieldOfView: 62.3),
        front("front", .wideAngle, multiplier: 1.0),
        front("front-ultra", .ultraWide, multiplier: 0.5),
    ]

    @Test func twoFrontCamerasAreNamedByTheirMultipliers() {
        let lenses = LensCatalog.lenses(from: Self.iPadAir, options: TestConfiguration.capture)
        // Rear lenses first; front lenses after them, by magnification.
        #expect(lenses.map(\.id) == ["back", "front-ultra", "front"])
        #expect(lenses.map(\.kind) == [.wide, .front, .front])
        #expect(lenses.map(\.magnification) == [1, 0.5, 1])
        #expect(lenses.filter { $0.kind == .front }.allSatisfy { $0.flashModes.isEmpty && !$0.supportsBayerRAW })
    }

    /// Issue #297: with the uncropped front view only, the catalog keeps the 0.5× front camera,
    /// of which 1× is a crop, as the device's only front camera.
    @Test func theCatalogOffersOnlyTheUncroppedFrontViewWhenAsked() {
        var options = TestConfiguration.capture
        options.frontLenses = .uncroppedOnly
        let lenses = LensCatalog.lenses(from: Self.iPadAir, options: options)
        #expect(lenses.map(\.id) == ["back", "front-ultra"])
        #expect(lenses.last?.magnification == 0.5)
    }

    @Test func oneFrontCameraHasNoName() {
        let lenses = LensCatalog.lenses(from: [camera("back", .wideAngle), Self.front("front", multiplier: 1.0)], options: TestConfiguration.capture)
        #expect(lenses.map(\.magnification) == [1, nil])
        let ultraOnly = LensCatalog.lenses(from: [camera("back", .wideAngle), Self.front("ultra", .ultraWide, multiplier: 0.5)], options: TestConfiguration.capture)
        #expect(ultraOnly.last?.magnification == nil)
    }

    @Test func aVirtualFrontCameraIsDroppedAndDoesNotCount() {
        let lenses = LensCatalog.lenses(from: [
            camera("back", .wideAngle), Self.front("virtual-front", multiplier: 0.5, virtual: true),
            Self.front("front", multiplier: 1.0),
        ], options: TestConfiguration.capture)
        #expect(lenses.map(\.id) == ["back", "front"])
        #expect(lenses.last?.magnification == nil)
    }

    @Test(arguments: [
        (nil, 0.5), (1.0, nil), (1.0, 1.0), (1.0, 1.04), (Double.nan, 0.5), (Double.infinity, 0.5), (0, 0.5),
        (-1, 0.5),
    ] as [(Double?, Double?)])
    func aMissingOrEqualMultiplierGivesNoFrontChoice(first: Double?, second: Double?) {
        let lenses = LensCatalog.lenses(from: [
            camera("back", .wideAngle), Self.front("front", multiplier: first),
            Self.front("front-ultra", .ultraWide, multiplier: second),
        ], options: TestConfiguration.capture)
        #expect(lenses.filter { $0.kind == .front }.allSatisfy { $0.magnification == nil })
        // Without names the front lenses keep the reported order.
        #expect(lenses.map(\.id) == ["back", "front", "front-ultra"])
    }

    @Test func frontMultipliersAreRoundedToOneDecimal() {
        #expect(
            LensCatalog.frontMagnifications([Self.front("a", multiplier: 0.52), Self.front("b", multiplier: 1.0)])
                == ["a": 0.5, "b": 1])
        #expect(LensCatalog.frontMagnifications([Self.front("a", multiplier: 0.5)]).isEmpty)
        #expect(LensCatalog.frontMagnifications([]).isEmpty)
    }

    @Test func theRearMagnificationsDoNotNameFrontLenses() {
        // A virtual camera that lists a front camera never names it; its own multiplier does.
        let lenses = LensCatalog.lenses(
            from: Self.iPadAir, virtualCameras: [VirtualCameraDescription(constituentIDs: ["front", "back"], switchOverZoomFactors: [2])], options: TestConfiguration.capture)
        #expect(lenses.map(\.magnification) == [1, 0.5, 1])
    }

    @Test func theDuoFrontCamerasAreFrontLenses() {
        // On iPhone Duo the physical front cameras are the outer and inner ultra wide types
        // (Apple, "Choosing a camera by the direction it faces"); whatever position they report,
        // they are front lenses.
        let lenses = LensCatalog.lenses(from: [
            camera("back", .wideAngle),
            Self.front("outer", .outerUltraWide, multiplier: 1.0, position: .front),
            Self.front("inner", .innerUltraWide, multiplier: 1.0, position: .unspecified),
        ], options: TestConfiguration.capture)
        #expect(lenses.map(\.kind) == [.wide, .front, .front])
        // The same multiplier: no choice of front lens; they keep the reported order.
        #expect(lenses.map(\.id) == ["back", "outer", "inner"])
        #expect(lenses.filter { $0.kind == .front }.allSatisfy { $0.magnification == nil })
        // Each is marked with the display it sits beside; no other camera is.
        #expect(lenses.map(\.display) == [nil, .outer, .inner])
        #expect(LensCatalog.display(of: Self.front("front", .wideAngle, multiplier: 1.0, position: .front)) == nil)
        #expect(LensCatalog.display(of: camera("ultra", .ultraWide)) == nil)
        #expect(LensCatalog.display(of: camera("tele", .telephoto)) == nil)
        #expect(LensCatalog.display(of: camera("other", .other)) == nil)
    }

    // MARK: - Decision 211, items A9 and A10

    /// Catalog options with the preferred Bayer formats and the processed container given.
    static func options(preferred: [String] = [], container: ProcessedContainerPreference = .heifWhereAvailable)
        -> CaptureOptions
    {
        CaptureOptions(
            raw: TestConfiguration.capture.raw, processed: TestConfiguration.capture.processed,
            stabilizesBrackets: false, preferredBayerFormats: preferred, processedContainer: container,
            preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice)
    }

    static let twoBayerFormats: [CameraDeviceDescription.RAWPixelFormat] = [
        .init(code: 0x6267_6734, isBayer: true), .init(code: 0x7267_6734, isBayer: false),
        .init(code: 0x6267_3134, isBayer: true),
    ]

    /// A9: the first listed format the camera offers wins; an unlisted or empty list keeps the
    /// camera's first Bayer format, as 1.1.0 does; a non-Bayer code is never chosen.
    @Test func thePreferredBayerFormatIsUsedWhereTheCameraListsIt() {
        let device = camera("wide", .wideAngle, raw: Self.twoBayerFormats)
        #expect(LensCatalog.bayerFormat(of: device, preferred: []) == "bgg4")
        #expect(LensCatalog.bayerFormat(of: device, preferred: ["bg14"]) == "bg14")
        #expect(LensCatalog.bayerFormat(of: device, preferred: ["zzzz", "bg14", "bgg4"]) == "bg14")
        #expect(LensCatalog.bayerFormat(of: device, preferred: ["zzzz"]) == "bgg4")
        #expect(LensCatalog.bayerFormat(of: device, preferred: ["rgg4"]) == "bgg4")
        #expect(LensCatalog.bayerFormat(of: camera("tele", .telephoto, raw: []), preferred: ["bgg4"]) == nil)
        let lenses = LensCatalog.lenses(from: [device], options: Self.options(preferred: ["bg14"]))
        #expect(lenses.first?.bayerRAWFormat == "bg14")
        let pinned = LensCatalog.lenses(from: [device], options: TestConfiguration.capture)
        #expect(pinned.first?.bayerRAWFormat == "bgg4")
    }

    /// A10: HEIF only where the camera offers HEVC and the app takes it; otherwise JPEG. 1.1.0's
    /// value gives HEIF wherever HEVC is offered.
    @Test(arguments: ProcessedContainerPreference.allCases, [false, true])
    func theProcessedContainerFollowsTheOptionAndTheCamera(container: ProcessedContainerPreference, hevc: Bool) {
        let device = camera("tele", .telephoto, raw: [], hevc: hevc)
        let expected: ProcessedFallback = container == .heifWhereAvailable && hevc ? .heif : .jpeg
        #expect(LensCatalog.processedFallback(of: device, container: container) == expected)
        let lenses = LensCatalog.lenses(from: [device], options: Self.options(container: container))
        #expect(lenses.first?.processedFallback == expected)
        let pinned = LensCatalog.lenses(from: [device], options: TestConfiguration.capture)
        #expect(pinned.first?.processedFallback == (hevc ? .heif : .jpeg))
    }
}
