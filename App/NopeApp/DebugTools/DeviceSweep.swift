#if DEBUG
// Debug-only: the entry sweep of docs/TESTING.md ("Entry sweep", step 3). It takes one photo or a
// short video in every format the device offers, through the app's own camera and save pipeline,
// checks each file as the app does, and keeps none of them. Release builds contain none of this.

import Foundation
@_spi(NopeInternals) import NopeCore
import NopeUI
import SwiftUI
import UIKit
import os

/// The sweep's launch arguments.
enum DeviceSweepLaunch {
    /// Starts the sweep: `-NopeDeviceSweep`.
    static let argument = "-NopeDeviceSweep"

    /// Runs one frame rate for each format only: `-NopeDeviceSweepShort`.
    static let shortArgument = "-NopeDeviceSweepShort"

    /// Turns Location on in the runs with every detail: `-NopeDeviceSweepLocation`. iOS then asks
    /// for the location once.
    static let locationArgument = "-NopeDeviceSweepLocation"

    /// Records real videos in 4K with a LUT and Also Save Unmodified instead, and counts the lost frames:
    /// `-NopeRecordingTest`. Its report is `Documents/RecordingTest/report.json`.
    static let recordingArgument = "-NopeRecordingTest"

    /// Draws the flat camera screen, as a person who updates has it: `-NopeDeviceSweepFlat`. Without it a
    /// sweep or recording test runs with Camera Body Look on. The settings are put back at the end.
    static let flatArgument = "-NopeDeviceSweepFlat"

    /// Whether this run draws the flat camera screen.
    static let isFlat = ProcessInfo.processInfo.arguments.contains(flatArgument)

    /// Whether this launch is a sweep or the recording test. Neither puts anything in Photos.
    static let isRequested = ProcessInfo.processInfo.arguments.contains(argument) || isRecordingTest

    /// Whether this launch is the recording test.
    static let isRecordingTest = ProcessInfo.processInfo.arguments.contains(recordingArgument)

    /// Whether this sweep is the short one.
    static let isShort = ProcessInfo.processInfo.arguments.contains(shortArgument)

    /// Whether the location is part of this sweep.
    static let includesLocation = ProcessInfo.processInfo.arguments.contains(locationArgument)
}

/// Stands in for Photos during a sweep: it keeps nothing, so the sweep leaves no photo on the device
/// and never asks for access to Photos.
struct DiscardingPhotoLibrary: PhotoLibrary {
    /// Drops the photos, which exist only in memory.
    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {}
}

/// Stands in for Photos during a sweep's recordings: it deletes each file it is given.
struct DiscardingMovieLibrary: MovieLibrary {
    /// Deletes the recording's file.
    func add(_ url: URL, named fileName: String) async throws(RecordingError) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            throw .saveFailed
        }
    }
}

/// One file or recording of the sweep, as its report says it: names of entries, never a value.
struct DeviceSweepRow: Codable {
    /// What was asked for, such as "wide · proRes422 · 30 fps".
    let run: String

    /// Whether every detail was on.
    let hasEveryDetail: Bool

    /// "saved", or why it wasn't.
    var result: String

    /// The names of the entries no list of the app has.
    var notRecognized: [String] = []

    /// The entries the app leaves out and couldn't remove.
    var couldNotBeRemoved: [String] = []

    /// Every entry of the file, once each.
    var entries: [String] = []

    /// The frames missing from a video, where the app could tell.
    var droppedFrames: Int?

    /// Which of two files the count is of, when they differ, and how long the recording ran, in seconds.
    var droppedFramesFile: String?
    var seconds: Double?

    /// How long the save took after the stop, in seconds, and the heat before and after: 0 nominal, 1 fair,
    /// 2 serious, 3 critical.
    var savingSeconds: Double?
    var heatBefore: Int?
    var heatAfter: Int?

    /// What a video was recorded in: its format, size and frame rate, and what became of the LUT and
    /// the signature.
    var recorded: String?

    /// Whether the save left no picture for Last Photo.
    var hasNoPicture = false

    /// How the screen kept up while it recorded, in the recording test.
    var screen: ScreenSpeed?
}

/// The sweep's report, `Documents/DeviceSweep/report.json`, written again after every row, so a run
/// that is cut short keeps what it found.
struct DeviceSweepReport: Codable {
    /// The device's model identifier, such as `iPhone17,2`.
    let model: String

    /// The iOS version and build.
    let system: String

    /// The word this launch gave the run (`-NopeDeviceSweepRun <word>`), so that a report from before isn't
    /// taken for this run's.
    var run = UserDefaults.standard.string(forKey: "NopeDeviceSweepRun") ?? ""

    /// Whether Camera Body Look was on.
    var hasCameraBodyLook: Bool?

    /// Whether the sweep ended by itself: after every run, or because the camera didn't start.
    var isFinished = false

    /// The runs, in order.
    var rows: [DeviceSweepRow] = []

    /// The report's file. Removing the app removes it.
    static let file = URL.documentsDirectory.appending(path: DeviceSweepLaunch.isRecordingTest ? "RecordingTest" : "DeviceSweep", directoryHint: .isDirectory)
        .appending(path: DeviceSweepLaunch.isFlat ? "report-flat.json" : "report.json")

    /// Writes the report.
    func write() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(
            at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? encoder.encode(self).write(to: Self.file, options: [.atomic, .completeFileProtection])
    }
}

/// Runs the sweep on the camera screen: it changes the settings and presses the shutter, as a person
/// would, and puts the settings back at the end.
@MainActor
@Observable
final class DeviceSweep {
    /// The run in progress, for the screen, or `nil` before the start.
    private(set) var status: String?

    /// How long a recording lasts.
    private static let recordingLength = Duration.seconds(2)

    /// How long the sweep waits for the camera or a save before it goes on.
    private static let longestWait = Duration.seconds(40)

    /// How often it looks whether what it waits for has happened.
    private static let interval = Duration.milliseconds(100)

    /// How long a change of the settings has to reach the camera.
    private static let settling = Duration.milliseconds(700)

    /// The camera model.
    private let model: CameraModel

    /// The person's settings.
    private let settings: NopeSettings

    /// The LUTs, for the runs with one.
    private let pictureStyles: PictureStyles

    /// What was found so far.
    private var report: DeviceSweepReport

    /// The sweep's log. Every value is private.
    private let logger = Logger(subsystem: "com.photivra.nope", category: "DeviceSweep")

    /// Creates the sweep.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The settings the camera follows.
    ///   - pictureStyles: The LUTs.
    init(model: CameraModel, settings: NopeSettings, pictureStyles: PictureStyles) {
        self.model = model
        self.settings = settings
        self.pictureStyles = pictureStyles
        let device = TagCheckReport.deviceInfo()
        report = DeviceSweepReport(
            model: device["deviceModelIdentifier"] as? String ?? "", system: device["osVersion"] as? String ?? "")
    }

    /// Takes every photo and video of the sweep, once with the details off and once with all of them on.
    ///
    /// Side effects: runs the camera and the microphone, which iOS asks about once; writes the
    /// report. It adds nothing to Photos (``DiscardingPhotoLibrary``, ``DiscardingMovieLibrary``).
    func run() async {
        guard status == nil else { return }
        status = "Starting"
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        let before = try? settings.makeSnapshot()
        let mode = settings.cameraMode
        let styleBefore = settings.save.chosenPictureStyle
        let lookBefore = settings.usesCameraBodyLook
        settings.setUsesCameraBodyLook(!DeviceSweepLaunch.isFlat)
        report.hasCameraBodyLook = settings.usesCameraBodyLook
        defer { settings.setUsesCameraBodyLook(lookBefore) }
        if model.state == .needsPermission { await model.send(.requestPermission) }
        guard await waits(until: { self.model.capabilities != nil }), let lenses = model.capabilities?.lenses else {
            add(DeviceSweepRow(run: "camera", hasEveryDetail: false, result: "the camera didn't start"))
            report.isFinished = true
            return finish()
        }
        let lensBefore = model.selectedLensID
        let style = importedStyle()
        if DeviceSweepLaunch.isRecordingTest {
            await recordForFrames(lenses, style: style)
        } else {
            await sweep(lenses, style: style)
        }
        if let before { settings.apply(before) }
        settings.setChosenPictureStyle(styleBefore)
        settings.setCameraMode(mode)
        if let lensBefore {
            _ = await waits(until: { self.model.video.isOn == (mode == .video) })
            await model.send(.selectLens(lensBefore))
        }
        if let style { pictureStyles.delete(style) }
        report.isFinished = true
        finish()
    }

    /// The recording test: 4K at 30 fps on the main lens, first with the LUT alone, then with the unmodified
    /// video too, three times for 20 seconds and once for a minute.
    private func recordForFrames(_ lenses: [Lens], style: PictureStyleID?) async {
        guard let lens = lenses.first(where: { $0.kind == .wide }) ?? lenses.first, let style else {
            return add(DeviceSweepRow(run: "recording test", hasEveryDetail: false, result: "no lens or no LUT"))
        }
        settings.setCameraMode(.video)
        guard await waits(until: { self.model.video.isOn }) else {
            return add(DeviceSweepRow(run: "recording test", hasEveryDetail: false, result: "Video didn't start"))
        }
        await model.send(.selectLens(lens.id))
        settings.setChosenPictureStyle(style)
        var video = Self.plainVideo(settings.video, hasEveryDetail: false)
        video.format = .standard
        video.resolution = .uhd4K
        // With the look off only the two short cases, to compare them with the look on.
        let cases = [(false, 20), (true, 20), (true, 20), (true, 20), (true, 60)]
        for (savesBoth, seconds) in DeviceSweepLaunch.isFlat ? Array(cases.prefix(2)) : cases {
            video.alsoSavesUnmodified = savesBoth
            await record(
                video, on: lens, run: "4K, LUT\(savesBoth ? " and unmodified" : " only"), \(seconds) s", hasEveryDetail: false,
                length: .seconds(seconds))
        }
    }

    /// The entry sweep's photos and videos.
    private func sweep(_ lenses: [Lens], style: PictureStyleID?) async {
        for hasEveryDetail in [false, true] {
            setDetails(hasEveryDetail)
            settings.setChosenPictureStyle(nil)
            settings.setCameraMode(.photo)
            for lens in lenses { await takePhotos(on: lens, hasEveryDetail: hasEveryDetail) }
            settings.setCameraMode(.video)
            guard await waits(until: { self.model.video.isOn }) else { continue }
            for lens in lenses {
                await recordVideos(on: lens, isMain: lens.kind == .wide, style: style, hasEveryDetail: hasEveryDetail)
            }
        }
    }

    // MARK: - Photos

    /// Takes the lens's photos: RAW with its copies, and each file alone.
    private func takePhotos(on lens: Lens, hasEveryDetail: Bool) async {
        await model.send(.selectLens(lens.id))
        for formats in [Set(PhotoFormat.allCases), [.raw], [.heif], [.jpeg]] {
            setFormats(formats)
            let names = PhotoFormat.allCases.filter(formats.contains).map { "\($0)" }.joined(separator: " + ")
            let run = "\(lens.kind) · photo · \(names)"
            await prepare(run)
            guard await waits(until: { self.model.canCapture }) else {
                add(DeviceSweepRow(run: run, hasEveryDetail: hasEveryDetail, result: "the camera wasn't ready"))
                continue
            }
            let last = model.sessionPhotos.photos.last?.id
            await model.send(.capture)
            let ended = await waits(until: {
                if case .failed = self.model.captureStatus { return true }
                return self.model.sessionPhotos.photos.last?.id != last && self.model.canCapture
            })
            var row = DeviceSweepRow(run: run, hasEveryDetail: hasEveryDetail, result: "no result")
            if case .failed(let error) = model.captureStatus {
                row.result = "not saved: \(error)"
            } else if ended, let photo = model.sessionPhotos.photos.last {
                row.result = "saved"
                row.recorded = "\(photo.photo.formats), signature \(photo.photo.signature)"
                row.notRecognized = photo.photo.details?.unrecognizedEntryNames ?? []
                row.entries = Self.once(photo.photo.details?.files.flatMap(\.entries).map(\.name) ?? [])
                row.hasNoPicture = photo.preview == nil && !photo.previewWasReleased
            }
            add(row)
            await model.send(.dismissFailure)
        }
    }

    // MARK: - Videos

    /// Records in every format the lens has. The main lens takes each at every frame rate, and then the
    /// choices that change a file; the others take each format once.
    private func recordVideos(on lens: Lens, isMain: Bool, style: PictureStyleID?, hasEveryDetail: Bool) async {
        await model.send(.selectLens(lens.id))
        let plain = Self.plainVideo(settings.video, hasEveryDetail: hasEveryDetail)
        for choice in model.video.choices(for: lens, settings: plain)?.formats ?? [] {
            var video = plain
            video.format = choice.format
            let format = "\(lens.kind) · video · \(choice.format)"
            guard !choice.needsDrive, !choice.needsReservedStorage else {
                add(DeviceSweepRow(
                    run: format, hasEveryDetail: hasEveryDetail,
                    result: choice.needsReservedStorage ? "needs Pro Video Storage or a drive" : "needs a drive"))
                continue
            }
            let rates = model.video.choices(for: lens, settings: video)?.frameRates ?? []
            let usual = rates.contains(30) ? 30 : rates.first
            for rate in isMain && !DeviceSweepLaunch.isShort ? rates : [usual].compactMap(\.self) {
                video.frameRate = rate
                await record(video, on: lens, run: "\(format) · \(rate.description) fps", hasEveryDetail: hasEveryDetail)
            }
        }
        guard isMain else { return }
        let levels = model.video.choices(for: lens, settings: plain)?.stabilizationLevels ?? []
        for (name, video) in Self.variations(of: plain, levels: levels) {
            await record(video, on: lens, run: "\(lens.kind) · \(name)", hasEveryDetail: hasEveryDetail)
        }
        guard let style else { return }
        settings.setChosenPictureStyle(style)
        for (format, rate) in [(VideoFormat.standard, 30), (.standard, 60), (.standardProRes, 30)] as [(VideoFormat, VideoFrameRate)] {
            var video = plain
            video.format = format
            video.frameRate = rate
            video.alsoSavesUnmodified = true
            await record(
                video, on: lens, run: "\(lens.kind) · video · \(format) · \(rate.description) fps · LUT and unmodified",
                hasEveryDetail: hasEveryDetail)
        }
        settings.setChosenPictureStyle(nil)
    }

    /// Records one video, waits for its save, and reports it. A detail the app would ask about is
    /// answered with Delete Video, after its name is written down.
    private func record(
        _ video: VideoSettings, on lens: Lens, run: String, hasEveryDetail: Bool, length: Duration = recordingLength
    ) async {
        settings.setVideo(video)
        await prepare(run)
        var row = DeviceSweepRow(run: run, hasEveryDetail: hasEveryDetail, result: "no result")
        let isReady = await waits(until: {
            self.model.canStartRecording && self.model.selectedLensID == lens.id && self.model.video.settings == video
        })
        guard isReady else {
            row.result = "the camera wasn't ready: \(model.sessionStatus)"
            return add(row)
        }
        let last = model.sessionPhotos.photos.last?.id
        row.heatBefore = ProcessInfo.processInfo.thermalState.rawValue
        let clock = ContinuousClock()
        await model.send(.video(.startRecording))
        let started = clock.now
        let speed = DeviceSweepLaunch.isRecordingTest ? ScreenSpeedMeter() : nil
        try? await Task.sleep(for: video.isTimeLapse ? length * 3 : length)
        row.screen = speed?.end()
        await model.send(.video(.stopRecording))
        row.seconds = (clock.now - started) / .seconds(1)
        let stopped = clock.now
        _ = await waits(until: {
            if self.model.video.heldDetails != nil { return true }
            return self.hasRecordingEnded
        })
        if let held = model.video.heldDetails {
            row.couldNotBeRemoved = held.map { "\($0)" }
            await model.send(.video(.answerHeldRecording(keep: false)))
            _ = await waits(until: { self.hasRecordingEnded })
        }
        row.savingSeconds = (clock.now - stopped) / .seconds(1)
        row.heatAfter = ProcessInfo.processInfo.thermalState.rawValue
        switch model.video.state {
        case .saved(let recording):
            row.result = "saved"
            row.droppedFrames = recording.droppedFrames
            row.droppedFramesFile = recording.droppedFramesFile.map { "\($0)" }
            row.recorded =
                "\(recording.plan.format), \(recording.plan.option.dimensions.width) × \(recording.plan.option.dimensions.height), "
                + "\(recording.plan.frameRate.description) fps, LUT \(recording.style), unmodified \(recording.unmodified), "
                + "signature \(recording.signature)"
            if let saved = model.sessionPhotos.photos.last, saved.id != last {
                row.notRecognized = saved.photo.videoDetails?.unrecognizedEntryNames ?? []
                row.entries = Self.once(saved.photo.videoDetails?.entries.map(\.name) ?? [])
                row.hasNoPicture = saved.preview == nil && !saved.previewWasReleased
            }
        case .failed(let error, let end):
            row.result = "not saved: \(error)" + (end.map { ", ended by \($0)" } ?? "")
        default:
            row.result = "still \(model.video.state)"
        }
        add(row)
        await model.send(.video(.dismissResult))
    }

    /// Whether the recording was saved, wasn't, or never started.
    private var hasRecordingEnded: Bool {
        switch model.video.state {
        case .saved, .failed, .idle: true
        default: false
        }
    }

    /// The video settings of a plain recording: the app's own, without anything that adds to the file.
    private static func plainVideo(_ video: VideoSettings, hasEveryDetail: Bool) -> VideoSettings {
        var video = video
        video.driveID = nil
        video.frameRate = 30
        video.stabilization = .off
        video.isTimeLapse = false
        video.alsoSavesUnmodified = false
        video.recordsSound = true
        video.recordsUncompressedSound = true
        video.slowMotionPlayback = hasEveryDetail ? .markedAsSlowMotion : .atRateRecorded
        return video
    }

    /// The other choices that change a file: each stabilization level, the sound and a time-lapse.
    private static func variations(
        of plain: VideoSettings, levels: [VideoStabilization]
    ) -> [(name: String, video: VideoSettings)] {
        func changed(_ name: String, _ change: (inout VideoSettings) -> Void) -> (name: String, video: VideoSettings) {
            var video = plain
            change(&video)
            return (name, video)
        }
        return levels.filter { $0 != .off }.map { level in changed("stabilization \(level)") { $0.stabilization = level } } + [
            changed("no sound") { $0.recordsSound = false },
            changed("compressed sound") { $0.recordsUncompressedSound = false },
            changed("iOS Sound Processing") { $0.usesSystemSoundProcessing = true },
            changed("mono") { $0.soundChannels = .mono },
            changed("timecode from zero") { $0.timecode = .fromZero },
            changed("Record Run") { $0.timecode = .recordRun },
            changed("time-lapse") {
                $0.isTimeLapse = true
                $0.timeLapseInterval = 0.5
            },
        ]
    }

    // MARK: - Steps

    /// Turns every detail and the signature off or on. The location follows only when it was asked for.
    private func setDetails(_ isOn: Bool) {
        for item in MetadataItem.allCases where item != .location || DeviceSweepLaunch.includesLocation {
            settings.setMetadataItem(item, isIncluded: isOn)
        }
        settings.setWritesRAWPreview(isOn)
        settings.setWritesColorSpaceTags(isOn)
        settings.setSignsPhotos(isOn)
        if isOn, settings.metadata.copyrightNotice.isEmpty { settings.setCopyrightNotice("© Sweep") }
    }

    /// Chooses the photo formats. The wanted ones are turned on first: one format always stays on.
    private func setFormats(_ formats: Set<PhotoFormat>) {
        for format in formats { _ = settings.setFormat(format, isSelected: true) }
        for format in PhotoFormat.allCases where !formats.contains(format) {
            _ = settings.setFormat(format, isSelected: false)
        }
    }

    /// A LUT that changes no color, imported for the sweep, or `nil` when it couldn't be.
    private func importedStyle() -> PictureStyleID? {
        let known = Set(pictureStyles.library.styles.map(\.id))
        _ = pictureStyles.importFiles([
            PictureStyleFile(fileName: "Sweep.cube", data: Data(SimulatedPictureStyles.unchangedTable.utf8))
        ])
        return pictureStyles.library.styles.map(\.id).first { !known.contains($0) }
    }

    /// Shows the run and gives the settings time to reach the camera.
    private func prepare(_ run: String) async {
        status = "\(report.rows.count + 1): \(run)"
        try? await Task.sleep(for: Self.settling)
    }

    /// Waits until something has happened, at most ``longestWait``.
    ///
    /// - Parameter happened: Whether it has.
    /// - Returns: Whether it happened in time.
    private func waits(until happened: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + Self.longestWait
        while !happened() {
            guard ContinuousClock.now < deadline, !Task.isCancelled else { return false }
            try? await Task.sleep(for: Self.interval)
        }
        return true
    }

    /// Adds a row and writes the report.
    private func add(_ row: DeviceSweepRow) {
        report.rows.append(row)
        report.write()
        logger.info("\(row.run, privacy: .private): \(row.result, privacy: .private)")
    }

    /// Writes the report and says how it went.
    private func finish() {
        report.write()
        let saved = report.rows.filter { $0.result == "saved" }.count
        let names = Set(report.rows.flatMap(\.notRecognized)).count
        status = "Finished. \(saved) of \(report.rows.count) saved, \(names) entries not recognized."
    }

    /// The names, once each, in order.
    private static func once(_ names: [String]) -> [String] {
        var seen: Set<String> = []
        return names.filter { seen.insert($0).inserted }
    }
}

/// Runs the sweep over the camera screen and shows its progress, in a launch that asks for it.
struct RunsDeviceSweep: ViewModifier {
    /// The sweep, or `nil` in every other launch.
    @State private var sweep: DeviceSweep?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - pictureStyles: The LUTs.
    init(model: CameraModel, settings: NopeSettings, pictureStyles: PictureStyles) {
        _sweep = State(
            initialValue: DeviceSweepLaunch.isRequested
                ? DeviceSweep(model: model, settings: settings, pictureStyles: pictureStyles) : nil)
    }

    /// The camera screen with the run in progress on it. English only: a debug tool.
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .center) {
                if let status = sweep?.status {
                    Text(verbatim: status)
                        .padding()
                        .background(.black, in: .rect(cornerRadius: 12))
                        .foregroundStyle(.white)
                        .padding()
                        .allowsHitTesting(false)
                }
            }
            .task { await sweep?.run() }
    }
}
#endif
