import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A photo taken while the camera records (issue #22, decision V18; docs/plans/1.3.0.md, group VQ).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct PhotoWhileRecordingTests {
    /// A processed photo.
    static let heif = CaptureFormat.processedFallback(.heif)

    /// A model recording a video, with what its photos are saved to.
    static func recording(
        _ backend: ScriptedVideoBackend, library: FakeLibrary = FakeLibrary()
    ) async -> (CameraModel, Task<Void, Never>) {
        let (model, events) = await VideoModelTests.recordingModel(backend, photoSaver: CameraModelTests.saver(library: library))
        await model.send(.video(.startRecording))
        return (model, events)
    }

    @Test func aPhotoIsSavedAndTheRecordingGoesOn() async throws {
        let backend = ScriptedVideoBackend(photoFormat: Self.heif), library = FakeLibrary()
        let (model, events) = await Self.recording(backend, library: library)
        defer { events.cancel() }
        #expect(model.video.photoFormat == Self.heif && model.canTakePhotoWhileRecording)
        #expect(!model.canCapture, "the shutter still stops the recording")
        await model.send(.video(.takePhoto))
        #expect(await backend.videoPhotos.map(\.format) == [Self.heif])
        #expect(await backend.videoPhotos.first?.flashMode == .off)
        guard case .saved(let photo) = model.captureStatus else {
            Issue.record("\(model.captureStatus)")
            return
        }
        #expect(photo.formats == [.heif])
        #expect(model.sessionPhotos.photos.count == 1)
        guard case .recording = model.video.state else {
            Issue.record("the recording ended")
            return
        }
        #expect(await backend.videoStarts.count == 1, "the camera isn't touched")
        #expect(await backend.recordingStops == 0)
        #expect(model.canTakePhotoWhileRecording)
    }

    /// Shutter Sound is for photos taken in Photo (the maintainer's decision of 2026-12-28): the
    /// click would be in the recording's sound.
    @Test(arguments: [false, true])
    func aPhotoTakenInVideoAsksForSilenceWhateverShutterSoundSays(isOn: Bool) async throws {
        let backend = ScriptedVideoBackend(photoFormat: Self.heif)
        let (model, events) = await Self.recording(backend)
        defer { events.cancel() }
        model.shutterSoundIsOn = isOn
        await model.send(.video(.takePhoto))
        #expect(await backend.videoPhotos.map(\.silent) == [true])
        // Back in Photo the setting decides again.
        await model.send(.video(.stopRecording))
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { !model.video.state.isActive }
        await model.send(.video(.setMode(.photo)))
        #expect(!model.video.isOn)
        let lens = try #require(model.selectedLens)
        #expect(model.captureRequest(for: lens).silent == !isOn)
    }

    @Test func thereIsAPhotoOnlyDuringARecording() async {
        let backend = ScriptedVideoBackend(photoFormat: Self.heif)
        let (model, events) = await VideoModelTests.recordingModel(backend)
        defer { events.cancel() }
        #expect(model.video.photoFormat == Self.heif && !model.canTakePhotoWhileRecording)
        await model.send(.video(.takePhoto))
        #expect(await backend.videoPhotos.isEmpty)
        await model.send(.video(.setMode(.photo)))
        #expect(model.video.photoFormat == nil)
    }

    /// Nothing restarts the camera during a recording, also after a blank photo.
    @Test(arguments: [CaptureError.blankPicture, .captureFailed])
    func aPhotoThatFailsIsReported(error: CaptureError) async {
        let backend = ScriptedVideoBackend(photoFormat: Self.heif, photoError: error)
        let (model, events) = await Self.recording(backend)
        defer { events.cancel() }
        await model.send(.video(.takePhoto))
        #expect(model.captureStatus == .failed(error))
        #expect(await backend.videoStarts.count == 1)
        #expect(model.video.state.isActive && model.canTakePhotoWhileRecording)
    }

    @Test func theSettingAndTheOfferDecide() async {
        let backend = ScriptedVideoBackend(photoFormat: Self.heif)
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(await backend.videoStarts.last?.photos == .leastProcessed)
        var settings = VideoSettings()
        settings.photoWhileRecording = .heif
        await model.send(.video(.setSettings(settings)))
        #expect(await backend.videoStarts.last?.photos == .heif, "the camera is made ready again")
        await model.send(.video(.setOffer(.videoOnly)))
        #expect(await backend.videoStarts.last?.photos == .off, "Video Only takes no photo")
        #expect(model.video.photoFormat == nil)
        await model.send(.video(.setOffer(.photoAndVideo)))
        settings.photoWhileRecording = .off
        await model.send(.video(.setSettings(settings)))
        #expect(await backend.videoStarts.last?.photos == .off && model.video.photoFormat == nil)
    }

    /// An app that offers no photo during a recording gets none, whatever setting is stored.
    @Test func anAppThatOffersNoneGetsNone() async {
        #expect(VideoFixture.app.offersPhotoWhileRecording, "offered unless the app says no")
        let backend = ScriptedVideoBackend(photoFormat: Self.heif)
        let model = VideoModelTests.model(backend)
        model.video.options = VideoOptions(
            offeredFormats: Set(VideoFormat.allCases), preferredFormats: [], hevcDataRate: .high, clipNames: VideoFixture.clipNames,
            offersPhotoWhileRecording: false)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        var settings = VideoSettings()
        settings.photoWhileRecording = .heif
        await model.send(.video(.setSettings(settings)))
        await model.send(.video(.startRecording))
        #expect(await backend.videoStarts.last?.photos == .off && !model.canTakePhotoWhileRecording)
        await model.send(.video(.takePhoto))
        #expect(model.captureStatus == .idle, "nothing takes one")
    }

    /// The photo output is inactive while a camera records Apple Log 2.
    @Test func appleLog2TakesNoPhoto() throws {
        for format in VideoFormat.allCases {
            let plan = try #require(
                VideoPlanTests.plan(
                    VideoPlanTests.settings { $0.format = format }, options: [VideoFixture.option(format)], hasDrive: true))
            let request = VideoRequest(
                lens: CameraModelTests.wideRAW, plan: plan, correctsDistortion: false, keepsLensCorrectionData: false,
                microphoneID: nil, photos: .leastProcessed)
            #expect(plan.allowsPhotos == (format.logCurve != .appleLog2))
            #expect(request.photos == (plan.allowsPhotos ? .leastProcessed : .off))
        }
    }

    /// A camera that says nothing about photos takes none, and keeps no space free for videos.
    @Test func aCameraWithoutItTakesNone() async {
        let backend = PlainVideoBackend()
        #expect(await backend.videoPhotoFormat() == nil)
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureVideoPhoto(CaptureRequest(lens: CameraModelTests.wideRAW, format: Self.heif))
        }
        await backend.fillReservedVideoStorage()
        await backend.openReservedVideoStorageSettings()
        #expect(await backend.reservedVideoStorage() == nil)
    }

    @Test func theSimulatedCameraTakesHEIF() async throws {
        let lens = CameraModelTests.wideRAW
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]), recordable: VideoFixture.capabilities,
            capturePreference: .bayerRAWWhereAvailable)
        let photo = CaptureRequest(lens: lens, format: Self.heif)
        await #expect(throws: CaptureError.notRunning) { try await backend.captureVideoPhoto(photo) }
        let plan = try #require(VideoPlanTests.plan())
        func start(_ photos: VideoSettings.PhotoWhileRecording) async throws {
            try await backend.startVideoSession(
                VideoRequest(
                    lens: lens, plan: plan, correctsDistortion: false, keepsLensCorrectionData: false, microphoneID: nil,
                    photos: photos))
        }
        try await start(.leastProcessed)
        #expect(await backend.videoPhotoFormat() == Self.heif)
        #expect(try await backend.captureVideoPhoto(photo).format == Self.heif)
        try await start(.off)
        #expect(await backend.videoPhotoFormat() == nil)
    }
}

/// A camera that records and says nothing about photos.
private struct PlainVideoBackend: VideoCaptureBackend {
    let capturePreference = CapturePreference.bayerRAWWhereAvailable
    let events = AsyncStream<CaptureEvent> { $0.finish() }
    let previewSource: (any CameraPreviewSource)? = nil

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { DeviceCapabilities(lenses: []) }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }
    func videoCapabilities() async -> VideoCapabilities { .none }
    func microphoneAccess() async -> MicrophoneAccess { .denied }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .denied }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) {}
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {}
    func stopRecording() async {}
}
