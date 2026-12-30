#if DEBUG
// Debug-only: the sweep that lists every entry the camera and the app write into files (issue #22).
// Compiled only in the Debug configuration; Release builds contain none of this code.
//
// Privacy: nothing is added to Photos. Each file is read and then deleted, or never leaves memory.
// The results hold names, paths and lengths (`FileEntryList`).

import AVFoundation
@testable @_spi(NopeInternals) import NopeCapture
@testable @_spi(NopeInternals) import NopeCore
@testable import NopeDevelop
import NopeSigning
import NopeUI
import SwiftUI

/// Records a short video in each format the device offers and takes a photo in each, one choice
/// changed at a time, and lists what the files hold before and after the app's own rewrite.
///
/// Started by the launch argument ``argument`` over the camera screen, with the app's own camera
/// model. The results are in the app's temporary folder, `entry-sweep.txt` (every entry),
/// `entry-sweep-unlisted.txt` (those that aren't on the app's lists, with their bytes) and
/// `entry-sweep-log.txt`. A second launch with ``resumeArgument`` leaves out what was done. In the
/// Simulator, which has no camera, the app's own writers are given drawn pictures and sound instead.
@MainActor
enum FileEntrySweep {
    /// The launch argument that starts the sweep: `-NopeEntrySweep`.
    static let argument = "-NopeEntrySweep"
    /// With ``argument``, goes on after a launch that ended early: `-NopeEntrySweepResume`.
    static let resumeArgument = "-NopeEntrySweepResume"
    /// The length of each recording, in seconds.
    private static let seconds = 2.0

    /// Whether this launch runs the sweep.
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains(argument) }

    /// Runs the sweep.
    ///
    /// Side effects: records, takes photos, and changes the model's settings for this launch only.
    ///
    /// - Parameters:
    ///   - model: The app's camera model.
    ///   - backend: The app's camera.
    ///   - signer: The app's signer.
    static func run(_ model: CameraModel, backend: any CaptureBackend, signer: ContentCredentialsSigner) async {
        let results = SweepResults(resumes: ProcessInfo.processInfo.arguments.contains(resumeArgument))
        UIApplication.shared.isIdleTimerDisabled = true
        await results.log("sweep begins, iOS \(UIDevice.current.systemVersion)")
        #if targetEnvironment(simulator)
        await DrawnSweep.run(results)
        #else
        guard await wait(60, until: { model.sessionStatus == .running }) else {
            await results.log("SWEEP END no camera")
            return
        }
        await videos(model, results, signer: signer)
        await photos(model, backend, results, signer: signer)
        #endif
        await results.log("SWEEP END")
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: - Videos

    /// One recording: its name and what differs from the starting settings.
    private struct Take {
        let name: String
        var lens: Lens.ID?
        var video: VideoSettings
        var save: SaveSettings
        /// Whether the size is what the take is for: the app records the largest size a rate has, so it
        /// is left out where that is another one.
        var isForItsSize = false
    }

    /// Records every take.
    private static func videos(_ model: CameraModel, _ results: SweepResults, signer: ContentCredentialsSigner) async {
        await model.send(.video(.setMode(.video)))
        _ = await wait(15) { model.video.isOn && model.sessionStatus == .running && model.video.plan != nil }
        let saver = model.video.saver, kept = (video: model.video.settings, save: model.saveSettings, styles: model.pictureStyles)
        model.video.saver = SweepRecordingSaver(
            inner: RecordingSaver(library: SweepMovieLibrary(results: results), rewriter: SystemMovieRewriter(brand: .app), signer: signer),
            results: results)
        model.pictureStyles = Self.styles()
        for take in await takes(model, results) where await results.begins(take.name) {
            await record(take, model, results)
        }
        model.video.saver = saver
        model.pictureStyles = kept.styles
        model.saveSettings = kept.save
        await model.send(.video(.setSettings(kept.video)))
    }

    /// The recordings: every format, size, rate and lens, then each choice, from HEVC and from ProRes.
    private static func takes(_ model: CameraModel, _ results: SweepResults) async -> [Take] {
        guard let main = model.selectedLens else { return [] }
        var video = VideoSettings()
        (video.format, video.resolution, video.frameRate) = (.standard, .uhd4K, 30)
        video.photoWhileRecording = .off
        var save = SaveSettings()
        for item in MetadataItem.allCases { save.metadata.set(item, isOn: false) }
        var takes: [Take] = []
        func add(_ name: String, lens: Lens.ID? = nil, isForItsSize: Bool = false, _ change: (inout VideoSettings, inout SaveSettings) -> Void = { _, _ in }) {
            var take = Take(name: name, lens: lens ?? main.id, video: video, save: save)
            change(&take.video, &take.save)
            take.isForItsSize = isForItsSize
            if !takes.contains(where: { $0.name == name }) { takes.append(take) }
        }
        func options(_ lens: Lens.ID) -> [VideoFormatOption] {
            model.video.capabilities.options(for: lens).filter { $0.storageNeed == .any }
        }
        let offered = options(main.id)
        for option in model.video.capabilities.options(for: main.id) where option.storageNeed != .any {
            await results.log("left out, it needs a drive: \(option.format) \(option.resolution)")
        }
        // The codecs and sizes at the first rate that is at least 30, then the rates.
        for option in offered {
            guard let rate = option.frameRates.first(where: { $0.framesPerSecond >= 29.5 }) ?? option.frameRates.last else { continue }
            add("\(option.format) \(option.resolution) \(rate.framesPerSecond)", isForItsSize: true) {
                ($0.format, $0.resolution, $0.frameRate) = (option.format, option.resolution, rate)
                _ = $1
            }
        }
        for option in offered where option.format == .standard || (option.format == .standardProRes && option.resolution == .uhd4K) {
            for rate in option.frameRates {
                add("\(option.format) \(option.resolution) \(rate.framesPerSecond)", isForItsSize: true) {
                    ($0.format, $0.resolution, $0.frameRate) = (option.format, option.resolution, rate)
                    _ = $1
                }
            }
        }
        let codecs = [VideoFormat.standard, .standardProRes].filter { format in offered.contains { $0.format == format } }
        for format in codecs {
            for lens in model.capabilities?.lenses ?? [] where lens.id != main.id {
                guard let option = options(lens.id).first(where: { $0.format == format && $0.resolution == .uhd4K })
                    ?? options(lens.id).first(where: { $0.format == format }), let rate = option.frameRates.first(where: { $0.framesPerSecond >= 29.5 })
                else { continue }
                let name = AVCaptureDevice(uniqueID: lens.id).map { "\($0.position == .front ? "front" : "back") \($0.deviceType.rawValue)" } ?? "\(lens.kind)"
                add("\(format) lens \(name)", lens: lens.id) {
                    ($0.format, $0.resolution, $0.frameRate) = (format, option.resolution, rate)
                    _ = $1
                }
            }
            func vary(_ name: String, _ change: @escaping (inout VideoSettings, inout SaveSettings) -> Void) {
                add("\(format) \(name)") {
                    $0.format = format
                    change(&$0, &$1)
                }
            }
            vary("sound off") { video, _ in video.recordsSound = false }
            vary("sound mono") { video, _ in video.soundChannels = .mono }
            vary("sound uncompressed") { video, _ in video.recordsUncompressedSound = true }
            vary("sound processing on") { video, _ in video.usesSystemSoundProcessing = true }
            vary("sound processing on, uncompressed") { video, _ in
                (video.usesSystemSoundProcessing, video.recordsUncompressedSound) = (true, true)
            }
            vary("timecode from zero") { video, _ in video.timecode = .fromZero }
            vary("timecode record run") { video, _ in video.timecode = .recordRun }
            vary("time-lapse") { video, _ in (video.isTimeLapse, video.timeLapseInterval) = (true, 0.5) }
            vary("time-lapse of key frames") { video, _ in (video.isTimeLapse, video.timeLapseInterval) = (true, nil) }
            vary("stabilized") { video, _ in video.stabilization = .standard }
            vary("smooth focus") { video, _ in video.smoothsFocus = true }
            vary("shutter angle kept") { video, _ in video.keepsShutterAngle = true }
            vary("photo while recording offered") { video, _ in video.photoWhileRecording = .leastProcessed }
            vary("every detail on") { _, save in for item in MetadataItem.allCases where item != .location { save.metadata.set(item, isOn: true) } }
            vary("signed") { _, save in save.metadata.signsPhotos = true }
            let style = model.pictureStyles.styles.first?.id
            vary("LUT") { _, save in save.chosenPictureStyle = style }
            vary("LUT, sound uncompressed") { video, save in (video.recordsUncompressedSound, save.chosenPictureStyle) = (true, style) }
            vary("LUT and unmodified") { video, save in (video.alsoSavesUnmodified, save.chosenPictureStyle) = (true, style) }
            vary("LUT, time-lapse") { video, save in
                (video.isTimeLapse, video.timeLapseInterval, save.chosenPictureStyle) = (true, 0.5, style)
            }
        }
        for rate in [100, 120, 240] as [VideoFrameRate] {
            guard let option = offered.first(where: { $0.format == .standard && $0.resolution == .uhd4K && $0.frameRates.contains(rate) })
                ?? offered.first(where: { $0.format == .standard && $0.frameRates.contains(rate) })
            else { continue }
            add("standard slow motion \(rate.framesPerSecond)") {
                ($0.resolution, $0.frameRate, $0.slowMotionPlayback) = (option.resolution, rate, .markedAsSlowMotion)
                _ = $1
            }
        }
        return takes
    }

    /// Records one take.
    private static func record(_ take: Take, _ model: CameraModel, _ results: SweepResults) async {
        if let lens = take.lens, model.selectedLens?.id != lens {
            await model.send(.selectLens(lens))
            _ = await wait(8) { model.selectedLens?.id == lens && model.sessionStatus == .running }
        }
        model.saveSettings = take.save
        await model.send(.video(.setSettings(take.video)))
        let isReady = await wait(8) {
            model.sessionStatus == .running && model.canStartRecording && model.video.plan?.format == take.video.format
                && (model.video.plan?.timeLapse != nil) == take.video.isTimeLapse
                && (take.video.isTimeLapse || model.video.plan?.fileFrameRate.framesPerSecond == take.video.frameRate.framesPerSecond)
        }
        guard isReady else {
            await results.log("\(take.name): not offered or not ready, status \(model.sessionStatus), plan \(model.video.plan.map { "\($0.format) \($0.option.resolution) \($0.fileFrameRate.framesPerSecond)" } ?? "none")")
            return
        }
        if let resolution = model.video.plan?.option.resolution, resolution != take.video.resolution {
            await results.log("\(take.name): the app records \(resolution) here\(take.isForItsSize ? ", left out" : "")")
            if take.isForItsSize { return }
        }
        // The first frames and the exposure settle; a tool setting.
        try? await Task.sleep(for: .milliseconds(700))
        await results.names(take.name)
        await model.send(.video(.startRecording))
        _ = await wait(8) { if case .recording = model.video.state { true } else { !model.video.state.isActive } }
        if case .recording = model.video.state {
            try? await Task.sleep(for: .seconds(seconds))
            await model.send(.video(.stopRecording))
        }
        let isOver = await wait(60) { if case .saved = model.video.state { true } else if case .failed = model.video.state { true } else { false } }
        if case .saved(let saved) = model.video.state {
            await results.log("\(take.name): saved, \(saved.byteCount) bytes, missed frames \(saved.droppedFrames.map(String.init) ?? "not known")")
        } else {
            await results.log("\(take.name): \(isOver ? "FAILED \(model.video.state)" : "still not over after a minute")")
        }
        await model.send(.video(.dismissResult))
    }

    // MARK: - Photos

    /// Takes a photo with each lens and format, and with each choice.
    private static func photos(
        _ model: CameraModel, _ backend: any CaptureBackend, _ results: SweepResults, signer: ContentCredentialsSigner
    ) async {
        await model.send(.video(.setMode(.photo)))
        _ = await wait(15) { !model.video.isOn && model.sessionStatus == .running }
        let version = "1"
        let saver = PhotoSaver(
            developer: RAWDeveloper(options: NopeConfiguration.app.development), signer: signer, reader: ImageIOReadBack(),
            library: SweepPhotoLibrary(results: results), appVersion: version, softwareName: NopeBrand.app.softwareName,
            makesPreviews: false, metadataPolicy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText,
            dngPreview: NopeConfiguration.app.dngPreview, viewer: NopeConfiguration.app.viewer,
            pictureStyleOptions: PictureStylesConfig.rendering, dngLook: PictureStylesConfig.dngLook)
        var none = SaveSettings()
        for item in MetadataItem.allCases { none.metadata.set(item, isOn: false) }
        for format in [PhotoFormat.raw, .heif, .jpeg] { none.setFormat(format, isSelected: true) }
        var all = none
        for item in MetadataItem.allCases { all.metadata.set(item, isOn: true) }
        var every = saver.plan(for: all.metadata)
        every.location = PhotoLocation(latitude: 1, longitude: 1)
        await results.lists(photos: every)
        var signed = none, noise = none
        signed.metadata.signsPhotos = true
        noise.metadata.set(.noiseData, isOn: true)
        for lens in model.capabilities?.lenses ?? [] {
            let device = AVCaptureDevice(uniqueID: lens.id).map { "\($0.position == .front ? "front" : "back") \($0.deviceType.rawValue)" } ?? "\(lens.kind)"
            var formats: [(String, CaptureFormat)] = [("\(lens.processedFallback)", .processedFallback(lens.processedFallback))]
            if let pixels = lens.bayerRAWFormat { formats.append(("RAW", .bayerRAW(pixelFormat: pixels))) }
            for (kind, format) in formats {
                let choices =
                    lens.id == model.selectedLens?.id
                    ? [("details off", none), ("details on", all), ("Noise Data on", noise), ("signed", signed)] : [("details on", all)]
                for (choice, settings) in choices {
                    let name = "photo \(kind) \(device), \(choice)"
                    guard await results.begins(name) else { continue }
                    await results.names(name)
                    var plan = saver.plan(for: settings.metadata)
                    if settings.metadata.isOn(.location) { plan.location = PhotoLocation(latitude: 1, longitude: 1) }
                    do throws(CaptureError) {
                        let request = CaptureRequest(lens: lens, format: format, metadata: plan)
                        try await backend.startSession(request)
                        try? await Task.sleep(for: .seconds(1))
                        let photo = try await backend.capturePhoto(request)
                        let file: PhotoFormat = format.isBayerRAW ? .raw : lens.processedFallback == .heif ? .heif : .jpeg
                        await results.add(photo.data, file, "before")
                        if file == .raw { await results.logRefusal(photo, plan) }
                        _ = try await saver.save(photo, settings: settings)
                        await results.log("\(name): saved")
                    } catch {
                        await results.log("\(name): FAILED \(error)")
                    }
                }
            }
        }
    }

    /// A LUT made here, a little warmer than the picture.
    private static func styles() -> PictureStyleLibrary {
        var lines = ["TITLE \"Test\"", "LUT_3D_SIZE 17"]
        for blue in 0..<17 {
            for green in 0..<17 {
                for red in 0..<17 { lines.append("\(Double(red) / 16) \(Double(green) / 16) \(Double(blue) / 16 * 0.8)") }
            }
        }
        var library = PictureStyleLibrary(capacity: 1)
        _ = library.importFiles([PictureStyleFile(fileName: "Test.cube", data: Data(lines.joined(separator: "\n").utf8))])
        return library
    }

    /// Waits for something, at most this many seconds.
    private static func wait(_ seconds: Double, until isDone: () -> Bool) async -> Bool {
        let end = ContinuousClock.now + .seconds(seconds)
        while !isDone() {
            guard ContinuousClock.now < end else { return false }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return true
    }
}

/// The sweep's results, written after every file so that a launch that ends early loses nothing.
actor SweepResults {
    /// What was found.
    private var list = FileEntryList()
    /// The recording or photo under way.
    private var name = ""
    /// Everything a photo may hold, or `nil` before the photos.
    private var everyDetail: MetadataPlan?
    /// The takes of an earlier launch.
    private var done: Set<String> = []

    /// Creates the results.
    ///
    /// - Parameter resumes: Whether to go on after an earlier launch, whose list is kept beside the new one.
    init(resumes: Bool) {
        let log = Self.url("entry-sweep-log.txt")
        if resumes, let text = try? String(contentsOf: log, encoding: .utf8) {
            done = Set(text.split(separator: "\n").compactMap { $0.split(separator: "\t").dropFirst().first?.split(separator: "BEGINS ").first.map(String.init) })
            let part = UUID().uuidString.prefix(4)
            for file in ["entry-sweep", "entry-sweep-unlisted"] {
                try? FileManager.default.moveItem(at: Self.url("\(file).txt"), to: Self.url("\(file)-\(part).txt"))
            }
        } else {
            try? Data().write(to: log)
        }
    }

    /// A file in the app's temporary folder.
    private static func url(_ name: String) -> URL { FileManager.default.temporaryDirectory.appending(path: name) }

    /// Notes a take before it runs.
    ///
    /// - Returns: `false` when an earlier launch began it.
    func begins(_ name: String) -> Bool {
        guard !done.contains(name) else { return false }
        log("BEGINS \(name)")
        return true
    }

    /// Names the files that follow.
    func names(_ name: String) { self.name = name }

    /// The plan with every detail, whose lists the photos are compared with.
    func lists(photos plan: MetadataPlan) { everyDetail = plan }

    /// Lists a movie.
    func add(_ url: URL, _ stage: String) {
        let problems = list.addMovie(url, "\(name), \(stage)")
        if !problems.isEmpty { log("\(name), \(stage): PROBLEMS \(problems)") }
        write()
    }

    /// Lists a photo.
    func add(_ data: Data, _ kind: PhotoFormat, _ stage: String) {
        guard let everyDetail else { return }
        let allowlist = everyDetail.allowlist(for: kind, signed: true)
        let problems = list.addPhoto(data, kind, "\(name), \(kind) \(stage)", allowlist: allowlist)
        if !problems.isEmpty { log("\(name), \(stage): PROBLEMS \(problems)") }
        write()
    }

    /// Logs why the app's own check would refuse a RAW photo, with the fields it names.
    func logRefusal(_ photo: CapturedPhoto, _ plan: MetadataPlan) {
        guard let readBack = try? ImageIOReadBack().readBack(PhotoFile(format: .raw, data: photo.data)) else {
            return log("\(name): Apple's reader doesn't open the file")
        }
        let violations = MetadataVerifier.violations(
            in: readBack, allowlist: plan.allowlist(for: .raw, signed: false), expectedRawImageData: photo.rawImageData)
        for violation in violations { log("\(name): CHECK \(violation)") }
        for field in TIFFFields.fields(in: [UInt8](photo.data), isTIFF: true) where [0xC6F7, 0xC761].contains(field.tag) {
            log("\(name): \(field.name) \(field.summary)")
        }
    }

    /// Adds a line to the log.
    func log(_ text: String) {
        let url = Self.url("entry-sweep-log.txt"), line = "\(Date().formatted(.iso8601.time(includingFractionalSeconds: true)))\t\(text)\n"
        guard let file = try? FileHandle(forWritingTo: url) else { return }
        defer { try? file.close() }
        _ = try? file.seekToEnd()
        try? file.write(contentsOf: Data(line.utf8))
    }

    /// Writes both lists.
    private func write() {
        try? Data(list.lines.utf8).write(to: Self.url("entry-sweep.txt"), options: .atomic)
        try? Data(list.unlistedLines.utf8).write(to: Self.url("entry-sweep-unlisted.txt"), options: .atomic)
    }
}

/// Lists a recording as the camera wrote it, then lets the app's own saver prepare it.
private struct SweepRecordingSaver: RecordingSaving {
    let inner: RecordingSaver
    let results: SweepResults

    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        await results.add(movie.url, "before")
        if case .recorded(let url, _) = movie.unmodified { await results.add(url, "unmodified, before") }
        return try await inner.save(
            movie, plan: plan, end: end, settings: settings, details: details, to: destination, progress: progress)
    }
}

/// Lists a finished movie and deletes it, where the app adds it to Photos.
private struct SweepMovieLibrary: MovieLibrary {
    let results: SweepResults

    func add(_ url: URL, named fileName: String) async throws(RecordingError) {
        await results.add(url, "after")
        try? FileManager.default.removeItem(at: url)
    }
}

/// Lists finished photos, where the app adds them to Photos.
private struct SweepPhotoLibrary: PhotoLibrary {
    let results: SweepResults

    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
        for file in assets.flatMap({ [$0.primary] + ($0.alternate.map { [$0] } ?? []) }) {
            await results.add(file.data, file.format, "after")
        }
    }
}
#endif
