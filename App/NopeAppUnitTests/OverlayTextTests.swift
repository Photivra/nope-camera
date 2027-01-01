import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

@MainActor
struct LiveReadoutTextTests {
    static let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1)

    @Test func readoutListsTheHardwaresValues() {
        let rows = LiveReadoutText.rows(
            for: SimulatedCaptureBackend.placeholderStats, lens: Self.lens, format: CaptureFormat(for: Self.lens, preference: .bayerRAWWhereAvailable),
            savedFormats: [.raw])
        let values = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.value) })
        #expect(rows.map(\.id) == ["exposure", "bias", "focus", "whiteBalance", "gains", "lens", "processingOff", "status"])
        #expect(values["exposure"] == "1/120 s · ISO 100 · f/1.8 · Auto")
        #expect(values["bias"] == "0.0 EV / 0.0 EV")
        #expect(values["focus"] == "0.50 · Continuous")
        #expect(values["whiteBalance"] == "5,200 K / 0 · Auto")
        #expect(values["gains"] == "R 1.90 G 1.00 B 1.70")
        #expect(values["lens"] == "Wide · 1.0× · single-frame RAW")
        #expect(values["processingOff"] == "All")
        #expect(values["status"] == "Ready · Nominal")
        let heifOnly = LiveReadoutText.rows(
            for: SimulatedCaptureBackend.placeholderStats, lens: Self.lens, format: CaptureFormat(for: Self.lens, preference: .bayerRAWWhereAvailable),
            savedFormats: [.heif])
        #expect(heifOnly.first { $0.id == "lens" }?.value == "Wide · 1.0× · HEIF from one RAW frame")
    }

    /// The readout's natural size, as the picture measures it, in a room.
    ///
    /// - Parameters:
    ///   - rows: The lines.
    ///   - room: The width the picture leaves, in points.
    ///   - size: The text size.
    private static func naturalSize(_ rows: [LiveReadoutText.Row], room: CGFloat, at size: DynamicTypeSize = .large) -> CGSize {
        let view = LiveReadoutView(rows: rows).environment(\.liveReadoutRoom, room).dynamicTypeSize(size).fixedSize()
        return UIHostingController(rootView: view)
            .sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
    }

    /// The lines on a camera with the switches of the app's Bayer RAW session on
    /// (`RAWSessionOptions`): six names after Processing Off. The Simulator's placeholder has
    /// every feature off, which reads "All", so no UI test showed the wide line.
    private static func rowsOnARealCamera() -> [LiveReadoutText.Row] {
        var stats = SimulatedCaptureBackend.placeholderStats
        stats.processingOn = [.zeroShutterLag, .responsiveCapture]
        return LiveReadoutText.rows(
            for: stats, lens: lens, format: CaptureFormat(for: lens, preference: .bayerRAWWhereAvailable),
            savedFormats: [.raw, .heif, .jpeg])
    }

    /// The readout fits across the picture on 402 and 375-point iPhones, up to the largest text
    /// size at which it is over the picture, so ``AidsArrangement`` keeps it.
    @Test(arguments: [402, 375] as [CGFloat], [DynamicTypeSize.large, .xxxLarge])
    func aRealCamerasReadoutFitsThePicture(width: CGFloat, size: DynamicTypeSize) {
        let room = PictureOverlay<EmptyView, EmptyView, EmptyView, EmptyView>.readoutRoom(inWidth: width)
        let rows = Self.rowsOnARealCamera()
        let unlimited = LiveReadoutText.rows(
            for: SimulatedCaptureBackend.placeholderStats, lens: Self.lens, format: nil, savedFormats: [.raw])
        let measured = Self.naturalSize(rows, room: room, at: size)
        #expect(measured.width > 0)
        // The long values wrapped rather than being cut.
        #expect(measured.height > Self.naturalSize(unlimited, room: room, at: size).height)
        let readout = AidsArrangement(parts: [.readout], showsLegend: false)
        let order = AidsArrangement.removalOrder(shown: [.readout], showsLegend: false)
        let row = CGSize(width: measured.width + NopeSpace.xs, height: measured.height)
        // The height of the rows: the whole 4:3 picture's, or, at the default text size, the
        // 248 points or so that Q's open panel leaves. At XXXL the readout steps aside for Q.
        let height = size == .large ? 248 : width * 4 / 3 - 2 * NopeSpace.xs
        let shown = AidsArrangement.firstFitting(
            order, sizes: [readout: row], room: CGSize(width: width - 2 * NopeSpace.xs, height: height))
        #expect(shown == readout, "\(measured) in \(room)")
        #expect(ImageRenderer(content: LiveReadoutView(rows: rows).environment(\.liveReadoutRoom, room)).uiImage != nil)
    }

    @Test func theLongestExposureStaysOnOneLine() {
        let short = LiveReadoutText.Row(id: "exposure", name: "White Balance / Tint", value: "1/120 s")
        let long = LiveReadoutText.Row(id: "exposure", name: "White Balance / Tint", value: "1/71,429 s · ISO 12,096 · f/1.48 · Custom")
        #expect(Self.naturalSize([long], room: 378).height == Self.naturalSize([short], room: 378).height)
    }

    @Test func aWidthLimitOffersTheSmallerWidth() {
        #expect(WidthLimitLayout.offered(nil, limit: 340) == 340)
        #expect(WidthLimitLayout.offered(200, limit: 340) == 200)
        #expect(WidthLimitLayout.offered(500, limit: 340) == 340)
    }

    @Test func optionalLinesAndOtherStates() {
        var stats = SimulatedCaptureBackend.placeholderStats
        stats.exposureMode = .custom
        stats.focusMode = .locked
        stats.focusRange = .near
        stats.whiteBalance = nil
        stats.whiteBalanceMode = .locked
        stats.processingOn = Set(ProcessingFeature.allCases).subtracting([.zeroShutterLag, .constantColor])
        stats.isReadyToCapture = false
        stats.systemPressure = .serious
        stats.isLowPowerMode = true
        stats.torchLevel = 0.5
        let rows = LiveReadoutText.rows(for: stats, lens: nil, format: nil, savedFormats: [.raw])
        let values = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.value) })
        #expect(values["exposure"]?.hasSuffix("Custom") == true)
        #expect(values["focus"] == "0.50 · Locked · Near Limit")
        #expect(values["whiteBalance"] == "n/a · Locked")
        #expect(values["processingOff"] == "Zero shutter lag, Constant color")
        #expect(values["lens"] == "1.0×")
        #expect(values["status"] == "Not Ready · Serious")
        #expect(values["lowPower"] == "On")
        #expect(values["torch"] == "50%")
        stats.torchLevel = 0
        stats.processingOn = Set(ProcessingFeature.allCases)
        stats.isAdjustingFocus = true
        let more = Dictionary(uniqueKeysWithValues: LiveReadoutText.rows(for: stats, lens: nil, format: nil, savedFormats: [.raw]).map { ($0.id, $0.value) })
        #expect(more["torch"] == "Off")
        #expect(more["processingOff"] == "None")
        #expect(more["focus"]?.contains("Moving") == true)
        stats.isAdjustingFocus = false
        stats.focusMode = .auto
        #expect(LiveReadoutText.focusModeName(stats) == "Single")
    }

    @Test func everyNameIsWords() {
        for feature in ProcessingFeature.allCases {
            #expect(!LiveReadoutText.name(of: feature).isEmpty)
        }
        let pressures: [SystemPressureReading] = [.nominal, .fair, .serious, .critical, .shutdown]
        #expect(Set(pressures.map(LiveReadoutText.name(of:))).count == 5)
        #expect(LiveReadoutText.name(of: ExposureModeReading.locked) == "Locked")
    }

    /// The readout is one VoiceOver item (owner's decision of 2026-12-21): its value speaks
    /// every line, name then value, in the order the lines are drawn.
    @Test func spokenValueReadsEveryLineInOrder() throws {
        let rows = LiveReadoutText.rows(
            for: SimulatedCaptureBackend.placeholderStats, lens: Self.lens, format: CaptureFormat(for: Self.lens, preference: .bayerRAWWhereAvailable),
            savedFormats: [.raw])
        let spoken = LiveReadoutText.spokenValue(of: rows)
        var searchStart = spoken.startIndex
        for row in rows {
            let name = try #require(spoken.range(of: row.name, range: searchStart..<spoken.endIndex))
            let value = try #require(spoken.range(of: row.value, range: name.upperBound..<spoken.endIndex))
            searchStart = value.upperBound
        }
        #expect(spoken.contains("1/120 s · ISO 100 · f/1.8 · Auto"))
        #expect(LiveReadoutText.spokenValue(of: []).isEmpty)
    }
}

@MainActor
struct OverlayDrawingTests {
    @Test func gridPathsCoverEveryStyle() {
        let size = CGSize(width: 300, height: 400)
        for style in GridStyle.allCases {
            let path = GridOverlay.path(style: style, in: size)
            #expect(!path.isEmpty, "\(style)")
            #expect(path.boundingRect.width <= 300.5 && path.boundingRect.height <= 400.5)
        }
        #expect(GridOverlay.path(style: .square, in: .zero).isEmpty)
    }

    @Test func levelAndHistogramDescriptions() {
        #expect(LevelText.degreesText(3.4) == "3°")
        _ = LevelText.description(of: nil)
        _ = LevelText.description(of: .horizon(rotationDegrees: 3, tiltDegrees: 3, isLevel: false))
        _ = LevelText.description(of: .horizon(rotationDegrees: -3, tiltDegrees: -3, isLevel: false))
        _ = LevelText.description(of: .horizon(rotationDegrees: 0, tiltDegrees: 0, isLevel: true))
        _ = LevelText.description(of: .flat(pitchDegrees: 0, rollDegrees: 0, isLevel: true))
        _ = LevelText.description(of: .flat(pitchDegrees: 5, rollDegrees: 0, isLevel: false))
        _ = LevelText.description(of: .pointingUp(pitchDegrees: 0, rollDegrees: 0, isLevel: true))
        _ = LevelText.description(of: .pointingUp(pitchDegrees: 5, rollDegrees: 0, isLevel: false))
        for highlights in [false, true] {
            for shadows in [false, true] {
                _ = HistogramText.description(of: ClippingState(highlights: highlights, shadows: shadows))
            }
        }
    }

    /// The words said as each level becomes level (issue #152): the same as its value, at low
    /// priority. A UI test can't hear an announcement, so the words are checked here.
    @Test func levelAnnouncementsMatchTheirValues() {
        let cases: [(LevelState, String)] = [
            (.horizon(rotationDegrees: 0, tiltDegrees: 0, isLevel: true), "Level"),
            (.flat(pitchDegrees: 0, rollDegrees: 0, isLevel: true), "Pointing straight down, level"),
            (.pointingUp(pitchDegrees: 0, rollDegrees: 0, isLevel: true), "Pointing straight up, level"),
        ]
        for (state, words) in cases {
            let announcement = LevelText.announcement(for: state)
            #expect(String(announcement.characters) == words)
            #expect(announcement.accessibilitySpeechAnnouncementPriority == .low)
        }
        LevelText.announceReached(.pointingUp(pitchDegrees: 0, rollDegrees: 0, isLevel: true))
    }
}
