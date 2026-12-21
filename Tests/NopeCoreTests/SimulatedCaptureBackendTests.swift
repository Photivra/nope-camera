import Foundation
@_spi(NopeInternals) @testable import NopeCore
import Testing

struct SimulatedCaptureBackendTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")

    @Test func requestDefaultsToCurrentPermission() async {
        let backend = SimulatedCaptureBackend(permission: .denied, capturePreference: .bayerRAWWhereAvailable)
        #expect(backend.permissionAfterRequest == .denied)
        #expect(await backend.requestPermission() == .denied)
        #expect(await backend.currentPermission() == .denied)
        #expect(await backend.deviceCapabilities() == .none)
        #expect(backend.capabilities == .none)
        #expect(backend.permission == .denied)
        #expect(backend.startError == nil && backend.captureError == nil)
        #expect(backend.previewSource is SimulatedPreviewSource)
    }

    @Test func startEmitsScriptedEvents() async throws {
        let backend = SimulatedCaptureBackend(permission: .authorized, eventsAfterStart: [.heat(.fair)], capturePreference: .bayerRAWWhereAvailable)
        try await backend.startSession(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        backend.emit(.interruptionEnded)
        await backend.stopSession()
        backend.finishEvents()
        var received: [CaptureEvent] = []
        for await event in backend.events { received.append(event) }
        #expect(received == [.heat(.fair), .interruptionEnded])
        #expect(backend.eventsAfterStart == [.heat(.fair)])
    }

    @Test func startCanFail() async {
        let backend = SimulatedCaptureBackend(permission: .authorized, startError: .configurationFailed, capturePreference: .bayerRAWWhereAvailable)
        await #expect(throws: CaptureError.configurationFailed) {
            try await backend.startSession(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        }
    }

    @Test func captureReturnsAPlaceholder() async throws {
        let backend = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        let photo = try await backend.capturePhoto(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        #expect(photo.data == SimulatedCaptureBackend.placeholderPhotoData)
        #expect(photo.format == .bayerRAW(pixelFormat: "bgg4"))
        #expect(photo.lensID == "wide")
        #expect(photo.dimensions == SimulatedCaptureBackend.placeholderDimensions)
        #expect(photo.iso == 100)
        #expect(photo.rawImageData == SimulatedCaptureBackend.placeholderPhotoData)

        let small = PhotoDimensions(width: 4, height: 3)
        let big = PhotoDimensions(width: 8, height: 6)
        let lens = Lens(id: "t", kind: .telephoto, bayerRAWFormat: nil, photoDimensions: [small, big])
        #expect(try await backend.capturePhoto(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable)).dimensions == big)
        #expect(try await backend.capturePhoto(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable)).rawImageData == nil)
    }

    @Test func captureCanFail() async {
        let backend = SimulatedCaptureBackend(permission: .authorized, captureError: .captureFailed, capturePreference: .bayerRAWWhereAvailable)
        await #expect(throws: CaptureError.captureFailed) {
            try await backend.capturePhoto(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        }
    }

    /// The `burstFailsLater` scenario's camera: one request part-way fails, as a camera that fails
    /// in the middle of a burst (issue 29b of the 1.1 device findings); those before and after it
    /// succeed.
    @Test func oneCaptureCanFailPartWay() async throws {
        let backend = SimulatedCaptureBackend(permission: .authorized, failingCapture: 3, capturePreference: .bayerRAWWhereAvailable)
        #expect(backend.failingCapture == 3)
        _ = try await backend.capturePhoto(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        _ = try await backend.capturePhoto(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        await #expect(throws: CaptureError.captureFailed) {
            try await backend.capturePhoto(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        }
        _ = try await backend.capturePhoto(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable))
        #expect(backend.requestLog.silentRequests.count == 4)
    }

    @MainActor
    @Test func aScriptedReadingIsSentAsOftenAsAskedAndThePreviewKeepsPoints() async {
        let dim = ExposureReading(iso: 3200, exposureDuration: 0.05, exposureOffset: -1, lensPosition: 0, aperture: 1.8, whiteBalance: nil)
        let backend = SimulatedCaptureBackend(permission: .authorized, reading: dim, readingCount: 3, capturePreference: .bayerRAWWhereAvailable)
        await backend.setExposureReadingsEnabled(true)
        backend.finishEvents()
        var readings: [ExposureReading] = []
        for await reading in backend.exposureReadings { readings.append(reading) }
        #expect(readings == [dim, dim, dim])
        let point = FramePoint(x: 0.2, y: 0.9)
        #expect(SimulatedPreviewSource().devicePoint(forViewfinderPoint: point) == point)
    }

    @Test func aSequenceOfReadingsIsSentInOrderOneAfterAnother() async {
        let readings = [0.5, 0.2, 0].map {
            ExposureReading(
                iso: 100, exposureDuration: 0.01, exposureOffset: 0, lensPosition: $0, aperture: 1.8, whiteBalance: nil,
                isAdjustingFocus: $0 > 0)
        }
        let backend = SimulatedCaptureBackend(permission: .authorized, readingSequence: readings, readingInterval: 0.01, capturePreference: .bayerRAWWhereAvailable)
        let start = ContinuousClock.now
        await backend.setExposureReadingsEnabled(true)
        var received: [ExposureReading] = []
        for await reading in backend.exposureReadings {
            received.append(reading)
            if received.count == readings.count { break }
        }
        #expect(received == readings)
        // Spaced out, not sent at once.
        #expect(ContinuousClock.now - start >= .milliseconds(30))
        // Turning readings off sends nothing.
        await SimulatedCaptureBackend(permission: .authorized, readingSequence: readings, capturePreference: .bayerRAWWhereAvailable).setExposureReadingsEnabled(false)
    }

    /// The readings to send, worked out without sending them: the sequence when there is one,
    /// otherwise the reading repeated. A synchronous check, so the coverage of both arms doesn't
    /// rest on the timed test above alone.
    @Test func theReadingsToSendAreTheSequenceOrTheRepeatedReading() {
        let reading = ExposureReading(
            iso: 100, exposureDuration: 0.01, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8, whiteBalance: nil,
            isAdjustingFocus: false)
        let sequence = SimulatedCaptureBackend(permission: .authorized, readingSequence: [reading, reading], capturePreference: .bayerRAWWhereAvailable)
        #expect(sequence.readingsToSend == [reading, reading])
        let repeated = SimulatedCaptureBackend(permission: .authorized, reading: reading, readingCount: 3, capturePreference: .bayerRAWWhereAvailable)
        #expect(repeated.readingsToSend == [reading, reading, reading])
    }

    /// Spaced readings without a sequence: the reading, once, after the interval.
    @Test func aSpacedReadingWithoutASequenceArrives() async {
        let backend = SimulatedCaptureBackend(permission: .authorized, readingInterval: 0.01, capturePreference: .bayerRAWWhereAvailable)
        await backend.setExposureReadingsEnabled(true)
        var received = 0
        for await _ in backend.exposureReadings {
            received += 1
            break
        }
        #expect(received == 1)
    }

    @Test func manualControlsAreAcceptedAndBracketsReturnOnePhotoPerFrame() async throws {
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", photoDimensions: [PhotoDimensions(width: 8, height: 6)])
        let backend = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        try await backend.applyControls(.automatic)
        await backend.setExposureReadingsEnabled(false)
        await backend.setExposureReadingsEnabled(true)
        backend.finishEvents()
        var readings: [ExposureReading] = []
        for await reading in backend.exposureReadings { readings.append(reading) }
        #expect(readings == [SimulatedCaptureBackend.placeholderReading])

        let frames = [BracketFrame(iso: 100, exposureDuration: 0.01), BracketFrame(iso: 100, exposureDuration: 0.02)]
        let photos = try await backend.captureBracket(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable), frames: frames)
        #expect(photos.map(\.exposureDuration) == [0.01, 0.02])
        #expect(photos.allSatisfy { $0.dimensions == PhotoDimensions(width: 8, height: 6) })
        #expect(photos.allSatisfy { $0.rawImageData == SimulatedCaptureBackend.placeholderPhotoData })
        let heif = Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil)
        let processed = try await backend.captureBracket(CaptureRequest(lens: heif, preference: .bayerRAWWhereAvailable), frames: frames)
        #expect(processed.allSatisfy { $0.rawImageData == nil })
        let placeholder = try await backend.captureBracket(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable), frames: frames)
        #expect(placeholder.allSatisfy { $0.dimensions == SimulatedCaptureBackend.placeholderDimensions })

        let failing = SimulatedCaptureBackend(permission: .authorized, captureError: .captureFailed, capturePreference: .bayerRAWWhereAvailable)
        await #expect(throws: CaptureError.captureFailed) {
            try await failing.captureBracket(CaptureRequest(lens: Self.wide, preference: .bayerRAWWhereAvailable), frames: frames)
        }
    }
}
