import Foundation
import Testing

@testable import NopeCore

/// Records the RAW each development starts from, and develops as ``FakeDeveloper`` does.
actor DevelopmentRecorder {
    private(set) var inputs: [(raw: Data, format: PhotoFormat)] = []

    func record(_ raw: Data, _ format: PhotoFormat) {
        inputs.append((raw, format))
    }
}

/// A developer that records what it was asked to develop from.
struct RecordingDeveloper: PhotoDeveloping {
    let recorder = DevelopmentRecorder()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, look: DevelopedLook, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        await recorder.record(raw.data, format)
        return try await FakeDeveloper().develop(raw, to: format, look: look, metadata: metadata)
    }
}

/// A manual backend that records each photo it returns.
actor RecordingManualBackend: ManualCaptureBackend {
    /// The app's capture preference: RAW where the lens has it, as 1.1.0 captures.
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable

    nonisolated let inner: ScriptedManualBackend
    nonisolated var events: AsyncStream<CaptureEvent> { inner.events }
    nonisolated var exposureReadings: AsyncStream<ExposureReading> { inner.exposureReadings }
    nonisolated var previewSource: (any CameraPreviewSource)? { nil }
    private(set) var photos: [CapturedPhoto] = []

    init(_ inner: ScriptedManualBackend) {
        self.inner = inner
    }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { await inner.deviceCapabilities() }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { try await inner.startSession(request) }
    func stopSession() async {}
    func applyControls(_ controls: DeviceControls) async throws(CaptureError) { try await inner.applyControls(controls) }
    func setExposureReadingsEnabled(_ enabled: Bool) async { await inner.setExposureReadingsEnabled(enabled) }

    func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError) -> [CapturedPhoto] {
        try await inner.captureBracket(request, frames: frames)
    }

    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        let photo = try await inner.capturePhoto(request)
        photos.append(photo)
        return photo
    }
}

/// The proof of two sentences (docs/plans/1.1.0.md, 3.74 and 3.64):
///
/// - "the app develops each copy from the same single frame, with no frames merged" (string 329,
///   and the Honesty entry No AI Image Processing, string 328): one capture request for each
///   photo, and every HEIF or JPEG copy is developed from that request's RAW data, for RAW with a
///   copy and for a copy only;
/// - "saves each one as its own photo, in the formats you chose" (Astro, string 255): each Astro
///   frame is saved in exactly the chosen formats.
@MainActor
struct CopyDevelopmentTests {
    nonisolated static let formatChoices: [Set<PhotoFormat>] = [[.raw], [.raw, .heif], [.raw, .jpeg], [.heif], [.jpeg], [.raw, .heif, .jpeg]]

    func makeModel(formats: Set<PhotoFormat>) async -> (CameraModel, RecordingManualBackend, DevelopmentRecorder, FakeLibrary) {
        let backend = RecordingManualBackend(ScriptedManualBackend(lenses: [ManualFixtures.wide]))
        let developer = RecordingDeveloper()
        let library = FakeLibrary()
        let saver = PhotoSaver(developer: developer, signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: saver, sleep: { _ in }, deviceStatusReader: FakeStatusReader(bytes: nil))
        await model.send(.start)
        for format in PhotoFormat.allCases {
            model.saveSettings.setFormat(format, isSelected: true)
        }
        for format in PhotoFormat.allCases where !formats.contains(format) {
            model.saveSettings.setFormat(format, isSelected: false)
        }
        #expect(model.saveSettings.formats == formats)
        return (model, backend, developer.recorder, library)
    }

    /// The formats of one saved asset, RAW first.
    func formats(of asset: PhotoLibraryAsset) -> Set<PhotoFormat> {
        Set([asset.primary.format] + (asset.alternate.map { [$0.format] } ?? []))
    }

    func waitForSaves(_ library: FakeLibrary, count: Int) async {
        for _ in 0..<500 where await library.added.count < count {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test(arguments: formatChoices)
    func eachCopyIsDevelopedFromTheOneFrameCaptured(formats: Set<PhotoFormat>) async {
        let (model, backend, recorder, library) = await makeModel(formats: formats)
        await model.send(.capture)
        await waitForSaves(library, count: 1)
        let photos = await backend.photos
        #expect(photos.count == 1, "one capture request for the photo, never a second frame")
        let inputs = await recorder.inputs
        let copies = formats.subtracting([.raw])
        #expect(Set(inputs.map(\.format)) == copies)
        #expect(inputs.count == copies.count, "each copy developed once")
        #expect(inputs.allSatisfy { $0.raw == photos.first?.data }, "every copy starts from the captured frame's RAW data")
        let added = await library.added
        #expect(added.count == 1)
        #expect(added.first.map { $0.map(formats(of:)).reduce(into: Set<PhotoFormat>()) { $0.formUnion($1) } } == formats)
    }

    @Test(arguments: formatChoices)
    func eachAstroFrameIsSavedInExactlyTheChosenFormats(formats: Set<PhotoFormat>) async {
        let (model, backend, recorder, library) = await makeModel(formats: formats)
        await model.send(.astro(.setOn(true)))
        await model.send(.astro(.setFrameCount(5)))
        await model.send(.capture)
        for _ in 0..<500 where model.astro.lastRun == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        await waitForSaves(library, count: 5)
        #expect(model.astro.lastRun == BurstResult(end: .limitReached, saved: 5))
        let photos = await backend.photos
        #expect(photos.count == 5, "one capture request for each frame")
        let added = await library.added
        #expect(added.count == 5, "each frame is its own photo")
        for assets in added {
            #expect(assets.map(formats(of:)).reduce(into: Set<PhotoFormat>()) { $0.formUnion($1) } == formats)
        }
        let inputs = await recorder.inputs
        let copies = formats.subtracting([.raw])
        #expect(inputs.count == copies.count * 5)
        let frames = Set(photos.map(\.data))
        #expect(inputs.allSatisfy { frames.contains($0.raw) }, "each copy starts from one captured frame")
    }
}
