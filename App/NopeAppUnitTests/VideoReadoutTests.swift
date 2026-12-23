import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The live camera readout and the histogram in Video (issue #22; docs/design/release-1.3.md,
/// section 4b).
@MainActor
struct VideoReadoutTests {
    /// The readout's lines by identifier.
    static func rows(
        _ format: VideoFormat = .appleLogProRes, isRecording: Bool = false, canStart: Bool = true, timecode: MovieTimecode? = nil,
        stats: CameraStatsReading = SimulatedCaptureBackend.placeholderStats
    ) throws -> [LiveReadoutText.Row] {
        LiveReadoutText.rows(
            for: stats, lens: LiveReadoutTextTests.lens,
            recording: .init(
                plan: try #require(VideoControlsTests.plan(format)), isRecording: isRecording, canStart: canStart, timecode: timecode))
    }

    @Test func theReadoutNamesWhatIsRecorded() throws {
        let rows = try Self.rows()
        let values = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.value) })
        #expect(rows.map(\.id) == ["exposure", "bias", "focus", "whiteBalance", "gains", "lens", "format", "status"])
        // 1/120 s at 30 frames a second.
        #expect(values["exposure"] == "1/120 · 90° · ISO 100 · f/1.8 · Auto")
        #expect(values["lens"] == "Wide · 1.0×")
        #expect(values["format"] == "Apple Log · ProRes · 4K · 30 fps")
        #expect(values["status"] == "Ready · Nominal")
        #expect(try Self.rows(.standard).first { $0.id == "format" }?.value == "HEVC · Processed · 4K · 30 fps")
    }

    @Test func theStatusFollowsTheRecording() throws {
        #expect(try Self.rows(isRecording: true, canStart: false).last?.value == "Recording · Nominal")
        #expect(try Self.rows(canStart: false).last?.value == "Not Ready · Nominal")
    }

    @Test func theTimecodeComesFirst() throws {
        let timecode = MovieTimecode(frameNumber: 30 * 65 + 7, frameRate: 30)
        let first = try #require(try Self.rows(isRecording: true, timecode: timecode).first)
        #expect(first == LiveReadoutText.Row(id: "timecode", name: "Timecode", value: "00:01:05:07"))
    }

    @Test func anExposureNotReportedYetHasNoAngle() throws {
        var stats = SimulatedCaptureBackend.placeholderStats
        stats.exposureDuration = 0
        #expect(!(try Self.rows(stats: stats).first?.value.contains("°") ?? true))
    }

    @Test func anglesAreShownToATenth() {
        #expect(LiveReadoutText.degrees(179.99) == "180°")
        #expect(LiveReadoutText.degrees(172.8) == "172.8°")
    }

    @Test func theHistogramSaysWhatItMeasures() throws {
        #expect(HistogramText.caption(of: .preview) != HistogramText.caption(of: .log))
        let histogram = try #require(SimulatedCaptureBackend.placeholderAnalysis(for: .histogram).histogram)
        for signal in HistogramSignal.allCases {
            #expect(ImageRenderer(content: HistogramView(histogram: histogram, signal: signal)).uiImage != nil)
        }
    }

    /// The overlay draws in Photo, in Video, and while recording with the timecode counting on.
    @Test func theOverlayDrawsInEachState() async throws {
        let name = "VideoReadoutTests.overlay"
        let store = MemoryDefaults(name: name)
        store.removePersistentDomain(forName: name)
        let settings = NopeSettings(defaults: store)
        let option = VideoFormatOption(
            format: .appleLogHEVC, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", flashModes: [.off, .on])
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]),
                recordable: VideoCapabilities(options: [lens.id: [option]]), capturePreference: .bayerRAWWhereAvailable))
        model.video.options = VideoConfig.options
        model.video.metadataOptions = VideoConfig.metadata(appVersion: "1.3.0")
        settings.changeVideo { $0.showsTimecode = true }
        await model.send(.video(.setSettings(settings.video)))
        await model.send(.start)
        await model.live.setShowsStats(true)
        let observing = Task { await model.live.observeStats() }
        defer { observing.cancel() }
        while model.live.stats == nil { await Task.yield() }

        func draws() -> Bool {
            ImageRenderer(content: MovableOverlayContent(.liveReadout, model: model, settings: settings)).uiImage != nil
        }
        #expect(draws())
        await model.send(.video(.setMode(.video)))
        #expect(model.histogramSignal == .log)
        #expect(draws())
        await model.send(.video(.startRecording))
        #expect(model.video.details?.timecode != nil)
        #expect(draws())
    }
}
