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
        stats: CameraStatsReading = SimulatedCaptureBackend.placeholderStats, showsShutterAngle: Bool = true
    ) throws -> [LiveReadoutText.Row] {
        LiveReadoutText.rows(
            for: stats, lens: LiveReadoutTextTests.lens,
            recording: .init(
                plan: try #require(VideoControlsTests.plan(format)), isRecording: isRecording, canStart: canStart, timecode: timecode,
                showsShutterAngle: showsShutterAngle))
    }

    @Test func theReadoutNamesWhatIsRecorded() throws {
        let rows = try Self.rows()
        let values = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.value) })
        #expect(rows.map(\.id) == ["exposure", "bias", "focus", "whiteBalance", "gains", "lens", "format", "status"])
        // 1/120 s at 30 frames a second.
        #expect(values["exposure"] == "1/120 · 90° · ISO 100 · f/1.8 · Auto")
        // Without Show Shutter Angle, the speed alone, as in Photo.
        #expect(try Self.rows(showsShutterAngle: false).first?.value == "1/120 · ISO 100 · f/1.8 · Auto")
        let plan = try #require(VideoControlsTests.plan(.appleLogProRes))
        #expect(!LiveReadoutText.Recording(plan: plan, isRecording: false, canStart: true, timecode: nil).showsShutterAngle, "off unless asked for")
        #expect(values["lens"] == "Wide · 1.0×")
        #expect(values["format"] == factLine("Apple Log · ProRes 422 HQ · 4K · 30 fps"))
        #expect(values["status"] == "Ready · Nominal")
        #expect(try Self.rows(.standard).first { $0.id == "format" }?.value == factLine("HEVC · Processed · 4K · 30 fps"))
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
        #expect(ControlText.angle(179.99) == "180°")
        #expect(ControlText.angle(172.8) == "172.8°")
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
            format: .appleLogProRes422, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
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

    // MARK: - The shutter's angle in Manual Controls

    /// A simulated camera in Video at 30 frames a second, with Manual Controls on and the shutter at
    /// about 1/60 s.
    private func manualModel(showsShutterAngle: Bool = true) async -> CameraModel {
        let option = VideoFormatOption(
            format: .appleLogProRes422, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [ReadoutWidthTests.wide]),
                recordable: VideoCapabilities(options: [ReadoutWidthTests.wide.id: [option]]),
                capturePreference: .bayerRAWWhereAvailable))
        model.video.options = VideoConfig.options
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.video(.setMode(.video)))
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        // Show Shutter Angle is off until the person turns it on.
        var settings = model.video.settings
        settings.showsShutterAngle = showsShutterAngle
        await model.send(.video(.setSettings(settings)))
        return model
    }

    /// ProRes RAW's white balance was measured once: "Held", not "Auto" or "Locked".
    @Test func aHeldWhiteBalanceSaysSo() async {
        let model = await manualModel()
        #expect(!SlotValue.isHeld(.whiteBalance, in: model), "Apple Log follows the light")
        let spoken = SlotValue.spoken(for: .whiteBalance, in: model.manual, isHeld: true)
        #expect(spoken.contains(ControlText.held))
        #expect(!SlotValue.spoken(for: .whiteBalance, in: model.manual).contains(ControlText.held))
        for isHeld in [false, true] {
            #expect(ImageRenderer(content: ReadoutModeLetter(isManual: false, isHeld: isHeld)).uiImage != nil)
        }
    }

    /// A recording that locks exposure and white balance says "Held" on the readouts and in the live
    /// readout, and the compensation dial says why it can't be set once the shutter is the person's.
    @Test func aLockedRecordingSaysHeld() async throws {
        let model = await manualModel()
        await model.send(.manual(.setAuto(.shutter)))
        var settings = model.video.settings
        settings.locksExposureAndWhiteBalance = true
        await model.send(.video(.setSettings(settings)))
        #expect(ManualControl.allCases.allSatisfy { !SlotValue.isHeld($0, in: model) })
        #expect(!ControlDial.isLockedByRecording(model.manual))
        await model.send(.video(.startRecording))
        let held = ManualControl.allCases.filter { SlotValue.isHeld($0, in: model) }
        #expect(held.contains(.iso) && held.contains(.shutter) && held.contains(.whiteBalance))
        #expect(!held.contains(.focus) && !held.contains(.exposureCompensation))
        #expect(ControlDial.isLockedByRecording(model.manual))
        await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
        #expect(!SlotValue.isHeld(.shutter, in: model) && SlotValue.isHeld(.iso, in: model))
        #expect(model.manual.availability(of: .exposureCompensation) == .blockedByManualExposure)
        #expect(ImageRenderer(content: ControlDial(model: model, control: .exposureCompensation)).uiImage != nil)
        // With ISO set too, the note is the usual one: the person set both.
        await model.send(.manual(.setValue(.iso, 400)))
        #expect(!ControlDial.isLockedByRecording(model.manual))
        #expect(ImageRenderer(content: ControlDial(model: model, control: .exposureCompensation)).uiImage != nil)

        var stats = SimulatedCaptureBackend.placeholderStats
        stats.whiteBalanceMode = .locked
        let rows = LiveReadoutText.rows(
            for: stats, lens: LiveReadoutTextTests.lens,
            recording: .init(
                plan: try #require(VideoControlsTests.plan(.standard)), isRecording: true, canStart: false, timecode: nil,
                holdsExposure: true, holdsWhiteBalance: true))
        for id in ["exposure", "whiteBalance"] {
            #expect(rows.first { $0.id == id }?.value.hasSuffix(" · Held") == true, "\(id)")
        }
    }

    /// With ISO and the shutter both set, an aperture on automatic says "Held", in Video and in Photo;
    /// no other control does.
    @Test func aHeldApertureSaysSo() async {
        let model = await manualModel()
        #expect(!SlotValue.isHeld(.aperture, in: model), "ISO is on Auto")
        for mode in [CameraMode.video, .photo] {
            await model.send(.video(.setMode(mode)))
            // Photo and Video each keep their own.
            await model.send(.manual(.setValue(.iso, 400)))
            await model.send(.manual(.setValue(.shutter, 1.0 / 60)))
            #expect(ManualControl.allCases.filter { SlotValue.isHeld($0, in: model) } == [.aperture])
            #expect(SlotValue.spoken(for: .aperture, in: model.manual, isHeld: true).contains(ControlText.held))
        }
        await model.send(.manual(.setValue(.aperture, 2.8)))
        #expect(!SlotValue.isHeld(.aperture, in: model), "the person set it")
    }

    @Test func aReadoutsAngleHasAtMostThreeDigits() {
        #expect(ControlText.shortAngle(172.8) == "173°")
        #expect(ControlText.shortAngle(180) == "180°")
        #expect(ControlText.shortAngle(0.675) == "0.7°")
        #expect(ControlText.shortAngle(9) == "9°")
    }

    @Test func onlyTheShutterHasAnAngle() async throws {
        let model = await manualModel()
        let angle = try #require(SlotValue.angle(for: .shutter, in: model))
        #expect(abs(angle - 180) < 1)
        for control in ManualControl.allCases where control != .shutter {
            #expect(SlotValue.angle(for: control, in: model) == nil)
        }
        #expect(SlotValue.withAngle("1/60", angle: nil) == "1/60")
        #expect(SlotValue.withAngle("1/60", angle: 180) == "1/60, 180°")
        #expect(SlotValue.spoken(for: .shutter, in: model.manual, angle: angle).hasSuffix(ControlText.angle(angle)))
    }

    /// Show Shutter Angle is off in the app's factory settings: the shutter reads as a speed alone, on
    /// the readout, its dial and the list, and the model still knows the angle for Keep Shutter Angle.
    @Test func theAngleShowsOnlyWhileItsSwitchIsOn() async throws {
        #expect(!VideoConfig.settings.showsShutterAngle)
        let model = await manualModel(showsShutterAngle: false)
        #expect(model.shutterAngle != nil)
        #expect(SlotValue.angle(for: .shutter, in: model) == nil)
        #expect(SlotValue.spoken(for: .shutter, in: model.manual, angle: SlotValue.angle(for: .shutter, in: model)) == SlotValue.spoken(for: .shutter, in: model.manual))
        let readout = ControlReadout(model: model, control: .shutter, isOpen: true) {}
        #expect(ImageRenderer(content: readout).uiImage != nil)
        #expect(ImageRenderer(content: ControlDial(model: model, control: .shutter).frame(width: 360)).uiImage != nil)
        var settings = model.video.settings
        settings.showsShutterAngle = true
        await model.send(.video(.setSettings(settings)))
        #expect(SlotValue.angle(for: .shutter, in: model) != nil)
    }

    /// The 180° button is the shutter's, in Video only, and VoiceOver says the angle at that speed with
    /// Show Shutter Angle off too, but not at another speed.
    @Test func theMatchingShutterIsOfferedAndSpoken() async throws {
        let model = await manualModel(showsShutterAngle: false)
        #expect(ManualControl.allCases.filter { MatchingShutterButton.isOffered(for: $0, in: model.manual) } == [.shutter])
        await model.send(.manual(.matchShutterToFrameRate))
        #expect(model.manual.isShutterMatched)
        #expect(SlotValue.angle(for: .shutter, in: model) == nil)
        #expect(abs(try #require(SlotValue.spokenAngle(for: .shutter, in: model)) - 180) < 0.001)
        #expect(SlotValue.spokenAngle(for: .iso, in: model) == nil)
        #expect(ImageRenderer(content: MatchingShutterButton(model: model)).uiImage != nil)
        await model.send(.manual(.step(.shutter, by: 1)))
        #expect(SlotValue.spokenAngle(for: .shutter, in: model) == nil)
        #expect(ImageRenderer(content: MatchingShutterButton(model: model)).uiImage != nil)
        var settings = model.video.settings
        settings.showsShutterAngle = true
        await model.send(.video(.setSettings(settings)))
        #expect(SlotValue.spokenAngle(for: .shutter, in: model) == SlotValue.angle(for: .shutter, in: model))
        await model.send(.video(.setMode(.photo)))
        #expect(!MatchingShutterButton.isOffered(for: .shutter, in: model.manual))
    }

    /// The readout, its dial and the list at the largest text sizes draw with the angle and without.
    @Test func theManualControlsDrawWithTheAngle() async {
        let model = await manualModel()
        for mode in [CameraMode.video, .photo] {
            await model.send(.video(.setMode(mode)))
            for isOpen in [false, true] {
                let readout = ControlReadout(model: model, control: .shutter, isOpen: isOpen) {}
                #expect(ImageRenderer(content: readout).uiImage != nil)
            }
            #expect(ImageRenderer(content: ControlDial(model: model, control: .shutter).frame(width: 360)).uiImage != nil)
            #expect(ImageRenderer(content: ControlRow(model: model, control: .shutter).frame(width: 360)).uiImage != nil)
        }
    }

    /// The design's rule: the angle doesn't make the readout wider, so the row keeps its form.
    @Test func theAngleKeepsTheReadoutsWidth() throws {
        let value = SlotValue.widestText(for: .shutter, in: [ReadoutWidthTests.wide])
        let widestAngle = ControlText.shortAngle(SlotValue.widestAngle)
        func width(_ besideMode: String?, widest: String?) throws -> CGFloat {
            let readout = ReadoutValue(
                isManual: true, value: "1/60", widest: ReadoutText(value: value, besideMode: widest), besideMode: besideMode)
            return try #require(ImageRenderer(content: readout.fixedSize()).uiImage).size.width
        }
        let plain = try width(nil, widest: nil)
        for angle in [0.7, 90, 172.8, 360] {
            #expect(try width(ControlText.shortAngle(angle), widest: widestAngle) == plain)
        }
    }

    /// The angle beside the mode letter is whole at every width the row can give the tile, on Auto,
    /// held and by hand: a cut angle ("3…" or "34…") is the same drawing whatever its last digit
    /// or its sign is.
    @Test(arguments: [2, 3] as [CGFloat])
    func theAngleIsWholeAtEveryWidth(scale: CGFloat) throws {
        for lens in [ReadoutWidthTests.wide, ReadoutWidthTests.front] {
            let widest = ReadoutText(
                value: SlotValue.widestText(for: .shutter, in: [lens]), besideMode: ControlText.shortAngle(SlotValue.widestAngle))
            for (angle, others) in [("34°", ["35°", "34'"]), ("180°", ["188°", "180'"]), ("360°", ["366°", "360'"])] {
                for (isManual, isHeld) in [(true, false), (false, false), (false, true)] {
                    let value = { (angle: String) in
                        ReadoutValue(isManual: isManual, isHeld: isHeld, value: "1/320", widest: widest, besideMode: angle)
                    }
                    for width in ReadoutValueDrawingTests.sweep(value(angle), scale: scale) {
                        let drawn = try #require(ReadoutValueDrawingTests.draw(value(angle), width: width, scale: scale))
                        for other in others {
                            let changed = try #require(ReadoutValueDrawingTests.draw(value(other), width: width, scale: scale))
                            #expect(drawn != changed, "\(angle) is cut at \(width) points, manual \(isManual)")
                        }
                    }
                }
            }
        }
    }
}
