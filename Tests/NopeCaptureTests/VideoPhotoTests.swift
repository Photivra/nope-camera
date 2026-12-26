import Foundation
import NopeCore
import Testing

@testable import NopeCapture

/// Photos taken while the camera records (issue #22, decision V18): which one is asked for, and that
/// only a camera ready for it takes it.
struct VideoPhotoTests {
    /// The code of a Bayer RAW format, and of Apple ProRAW's.
    static let bayer = FourCharacterCode.code("bgg4") ?? 0, proRAW = FourCharacterCode.code("l64r") ?? 0

    static let withRAW = VideoPhotoOffer(rawPixelFormats: [proRAW, bayer], bayerPixelFormats: [bayer], hasHEIF: true)
    static let withoutRAW = VideoPhotoOffer(rawPixelFormats: [proRAW], bayerPixelFormats: [], hasHEIF: true)

    static let rawLens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")

    /// The format asked for, or `nil` for no photo.
    static func format(
        _ offer: VideoPhotoOffer, _ wanted: VideoSettings.PhotoWhileRecording, lens: Lens = rawLens
    ) -> CaptureFormat? {
        CapturePolicy.videoPhoto(offer, wanted: wanted, lens: lens, options: TestConfiguration.capture)
            .map(CapturePolicy.captureFormat(of:))
    }

    @Test func theLeastProcessedPhotoIsBayerRAWWhereTheCameraGivesIt() {
        #expect(Self.format(Self.withRAW, .leastProcessed) == .bayerRAW(pixelFormat: "bgg4"), "never Apple ProRAW")
        #expect(Self.format(Self.withoutRAW, .leastProcessed) == .processedFallback(.heif))
        let processedLens = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil)
        #expect(Self.format(Self.withRAW, .leastProcessed, lens: processedLens) == .processedFallback(.heif))
    }

    @Test func heifAndOffAreAsChosen() {
        #expect(Self.format(Self.withRAW, .heif) == .processedFallback(.heif))
        #expect(Self.format(Self.withRAW, .off) == nil)
        #expect(
            Self.format(VideoPhotoOffer(rawPixelFormats: [], bayerPixelFormats: [], hasHEIF: false), .leastProcessed) == nil)
    }

    /// Nothing is buffered beside the recording, and the photo is of this camera.
    @Test func thePlanHasTheSwitchesOfItsFormat() throws {
        let options = TestConfiguration.capture
        let raw = try #require(CapturePolicy.videoPhoto(Self.withRAW, wanted: .leastProcessed, lens: Self.rawLens, options: options))
        #expect(raw.switches == .bayerRAWPhoto(options) && raw.deviceID == "wide" && raw.processedFormat == nil)
        let heif = try #require(CapturePolicy.videoPhoto(Self.withRAW, wanted: .heif, lens: Self.rawLens, options: options))
        #expect(heif.switches == .processed(options) && heif.rawPixelFormat == nil)
    }

    /// A plan without a named processed format is HEIF, as the photo settings make it.
    @Test func aPlansFormatIsNamed() {
        let plan = PhotoSettingsPlan(rawPixelFormat: nil, processedFormat: nil, switches: .processed(TestConfiguration.capture))
        #expect(CapturePolicy.captureFormat(of: plan) == .processedFallback(.heif))
    }

    /// A backend running in Video, and its lens.
    private static func running(
        _ hardware: FakeVideoHardware, photos: VideoSettings.PhotoWhileRecording = .leastProcessed
    ) async throws -> (AVFoundationCaptureBackend, Lens) {
        let backend = VideoBackendTests.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        try await backend.startVideoSession(
            VideoRequest(
                lens: lens, plan: try videoPlan([videoFormat()]), correctsDistortion: false, keepsLensCorrectionData: false,
                microphoneID: nil, photos: photos))
        return (backend, lens)
    }

    @Test func thePhotoIsTakenInTheFormatReported() async throws {
        let hardware = FakeVideoHardware(photoOffer: Self.withoutRAW)
        let (backend, lens) = try await Self.running(hardware)
        #expect(await hardware.configurations.last?.photos == .leastProcessed)
        #expect(await hardware.photoSwitches == .processed(TestConfiguration.capture))
        let format = try #require(await backend.videoPhotoFormat())
        let photo = try await backend.captureVideoPhoto(CaptureRequest(lens: lens, format: format))
        #expect(photo.format == .processedFallback(.heif) && photo.lensID == "wide")
        #expect(await hardware.photoPlans.count == 1)
        await #expect(throws: CaptureError.notRunning, "another format than the camera is ready for") {
            try await backend.captureVideoPhoto(CaptureRequest(lens: lens, format: .bayerRAW(pixelFormat: "bgg4")))
        }
        await #expect(throws: CaptureError.notRunning, "another lens") {
            try await backend.captureVideoPhoto(CaptureRequest(lens: Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil), format: format))
        }
        await backend.stopSession()
        #expect(await backend.videoPhotoFormat() == nil)
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureVideoPhoto(CaptureRequest(lens: lens, format: format))
        }
    }

    /// A camera that can't run the photo output beside the recording still records.
    @Test func withoutAPhotoOutputThereIsNoPhoto() async throws {
        let (backend, lens) = try await Self.running(FakeVideoHardware())
        #expect(await backend.videoPhotoFormat() == nil)
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureVideoPhoto(CaptureRequest(lens: lens, format: .processedFallback(.heif)))
        }
        #expect(await backend.isVideoSession)
    }
}
