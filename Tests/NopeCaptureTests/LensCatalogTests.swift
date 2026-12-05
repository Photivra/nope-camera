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
        ])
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
        ])
        #expect(lenses.map(\.kind) == [.ultraWide, .wide, .front])
        #expect(!lenses.contains { $0.kind == .telephoto })
        #expect(lenses.map(\.magnification) == [0.5, 1, nil])
        #expect(lenses.allSatisfy { $0.supportsBayerRAW })
    }

    @Test func copiesCapabilities() throws {
        let lens = try #require(LensCatalog.lenses(from: [camera("wide", .wideAngle)]).first)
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
        ])
        #expect(lenses.first { $0.id == "ultra" }?.distortionCorrection == .turnedOff)
        #expect(lenses.first { $0.id == "wide" }?.distortionCorrection == .notSwitchable)
    }

    @Test func closestFocusAndStabilizationAreWhatTheCameraReports() throws {
        // docs/design/device-feedback-1.0.md, sections 3 and 4: −1 is unknown.
        let wide = CameraDeviceDescription(
            uniqueID: "wide", deviceType: .wideAngle, position: .back, isVirtual: false, rawPixelFormats: [],
            supportsHEVC: true, isoRange: 50...12800, exposureDurationRange: 0.000014...1, aperture: .fixed(1.78),
            maxBracketedPhotoCount: 8, photoDimensions: [], fieldOfViewDegrees: 70, minimumFocusDistance: 200,
            reportsStabilization: true)
        let lenses = LensCatalog.lenses(from: [wide, camera("ultra", .ultraWide, fieldOfView: 106)])
        let reported = try #require(lenses.first { $0.id == "wide" })
        #expect(reported.minimumFocusDistance == 200)
        #expect(reported.reportsStabilization)
        let unknown = try #require(lenses.first { $0.id == "ultra" })
        #expect(unknown.minimumFocusDistance == nil)
        #expect(!unknown.reportsStabilization)
    }

    @Test func proRAWIsNotBayerRAW() throws {
        let proRAW = CameraDeviceDescription.RAWPixelFormat(code: 0x6C36_3472, isBayer: false)
        let lens = try #require(
            LensCatalog.lenses(from: [camera("tele", .telephoto, raw: [proRAW], hevc: false)]).first)
        #expect(!lens.supportsBayerRAW)
        #expect(lens.processedFallback == .jpeg)
    }

    /// A camera without HEVC falls back to JPEG, checked several times: the tests that make
    /// lenses run in parallel, and the fallback's JPEG arm is counted by subtraction, so one
    /// call alone could show as never run in the coverage gate (docs/TESTING.md, "atomic").
    @Test func aCameraWithoutHEVCFallsBackToJPEG() {
        for index in 0..<10 {
            let lens = LensCatalog.lenses(from: [camera("wide-\(index)", .wideAngle, hevc: false)]).first
            #expect(lens?.processedFallback == .jpeg)
        }
    }

    @Test func firstBayerFormatWins() throws {
        let formats: [CameraDeviceDescription.RAWPixelFormat] = [
            .init(code: 0x6C36_3472, isBayer: false), .init(code: 0x7267_6734, isBayer: true),
        ]
        let lens = try #require(LensCatalog.lenses(from: [camera("ultra", .ultraWide, raw: formats)]).first)
        #expect(lens.bayerRAWFormat == "rgg4")
    }

    @Test func withoutARearWideCameraMagnificationIsUnknown() {
        let lenses = LensCatalog.lenses(from: [
            camera("front", .wideAngle, .front), camera("ultra", .ultraWide), camera("tele", .telephoto),
        ])
        #expect(lenses.map(\.id) == ["ultra", "tele", "front"])
        #expect(lenses.allSatisfy { $0.magnification == nil })
    }

    @Test func unspecifiedPositionCountsAsRear() {
        let lenses = LensCatalog.lenses(from: [camera("wide", .wideAngle, .unspecified)])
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
        let lens = try #require(LensCatalog.lenses(from: [camera("wide", .wideAngle, fieldOfView: 69.4)]).first)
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
