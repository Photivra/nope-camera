#if DEBUG
// Debug-only: Video on the simulated camera, for the UI tests. Compiled only in the Debug
// configuration.

import Foundation
import NopeCore

/// Lets the simulated camera record (issue #22): launch with ``argument`` beside
/// `-NopeSimulatedCamera manual`. Without it a simulated camera has no Video, so the other UI tests
/// see the camera as it was.
enum SimulatedVideo {
    /// The launch argument: `-NopeSimulatedVideo`.
    static let argument = "-NopeSimulatedVideo"

    /// The launch argument that connects a drive (issue #251): `-NopeSimulatedDrive`. The person
    /// hasn't been asked for access yet; the simulated answer allows it.
    static let driveArgument = "-NopeSimulatedDrive"

    /// The launch argument that lets the rear lenses record Apple Log in ProRes 422 alone, whose name
    /// takes two lines at the largest text size (`testVideoDetailsAtTheLargestTextSize`):
    /// `-NopeSimulatedProRes422`.
    static let proRes422Argument = "-NopeSimulatedProRes422"

    /// The launch argument that makes each save sign for a few seconds, so that the camera can be looked at
    /// meanwhile: `-NopeSimulatedSlowSave`.
    static let slowSaveArgument = "-NopeSimulatedSlowSave"

    /// The launch argument that makes every recording hold a detail that couldn't be removed, so the camera
    /// asks "Keep This Video?" (`HeldRecordingAlert`): `-NopeSimulatedHeldVideo`.
    static let heldArgument = "-NopeSimulatedHeldVideo"

    /// What a simulated recording still holds: Location with ``heldArgument``, otherwise nothing.
    static let heldDetails: [HeldDetail] =
        ProcessInfo.processInfo.arguments.contains(heldArgument) ? [.setting(.location)] : []

    /// The launch argument that lets every lens record open gate, 4224 × 3024, in place of 4K, for the
    /// camera's layout around a picture only a little wider than a photo: `-NopeSimulatedOpenGate`.
    static let openGateArgument = "-NopeSimulatedOpenGate"

    /// The folder that stands for the simulated drives. A real drive is outside the app's container,
    /// so what is recorded here is not a file the app left on the device.
    static let driveFolder = FileManager.default.temporaryDirectory.appendingPathComponent("NopeSimulatedDrive")

    /// Empties the simulated drives, on every launch before the container scan: a finished recording
    /// stays on a drive, and would otherwise be listed as left behind by every later launch.
    static func eraseDrives() {
        try? FileManager.default.removeItem(at: driveFolder)
    }

    /// The simulated drives, or `nil` without ``driveArgument``.
    static let storage: SimulatedExternalStorage? =
        ProcessInfo.processInfo.arguments.contains(driveArgument)
        ? SimulatedExternalStorage(
            drives: [ExternalDrive(id: "simulated", name: "T7 Drive", freeBytes: 1_000_000_000_000)], access: .notDetermined,
            root: driveFolder)
        : nil

    /// The space kept free for ProRes, with the simulated drive: a device that records to one can have
    /// both. `nil` without ``driveArgument``.
    static let reservedStorage: ReservedVideoStorage? =
        ProcessInfo.processInfo.arguments.contains(driveArgument)
        ? ReservedVideoStorage(capacityBytes: 100_000_000_000, remainingBytes: 64_000_000_000) : nil

    /// What the lenses can record: Apple Log in ProRes 422 HQ and standard video at 4K on the rear lenses
    /// (with ``proRes422Argument`` Apple Log in ProRes 422 alone), standard video alone on a front one;
    /// with ``openGateArgument`` in open gate instead of 4K.
    ///
    /// - Parameter lenses: The scenario's lenses.
    /// - Returns: The options, or none without the launch argument.
    static func recordable(_ lenses: [Lens]) -> VideoCapabilities {
        guard ProcessInfo.processInfo.arguments.contains(argument) else { return .none }
        let isOpenGate = ProcessInfo.processInfo.arguments.contains(openGateArgument)
        let size = isOpenGate ? PhotoDimensions(width: 4224, height: 3024) : PhotoDimensions(width: 3840, height: 2160)
        let resolution: VideoResolution = isOpenGate ? .openGate : .uhd4K
        let standard = VideoFormatOption(
            format: .standard, resolution: resolution, dimensions: size, frameRates: [24, 30, 60],
            stabilization: [.standard: [24, 30, 60], .cinematic: [24, 30, 60], .cinematicExtended: [24, 30]])
        let isProRes422 = ProcessInfo.processInfo.arguments.contains(proRes422Argument)
        let log = VideoFormatOption(
            format: isProRes422 ? .appleLogProRes422 : .appleLogProRes, resolution: resolution, dimensions: size, frameRates: [24, 30])
        let options = lenses.map { ($0.id, $0.kind == .front ? [standard] : isProRes422 ? [log] : [log, standard]) }
        return VideoCapabilities(options: Dictionary(uniqueKeysWithValues: options))
    }
}

/// Saves a simulated recording: deletes its file and reports it saved. Nothing touches the
/// Simulator's photo library.
struct SimulatedRecordingSaver: RecordingSaving {
    /// The simulated drives, or `nil` without any.
    private let storage: SimulatedExternalStorage?

    /// Creates the saver.
    ///
    /// - Parameter storage: The simulated drives, or `nil`.
    init(storage: SimulatedExternalStorage?) {
        self.storage = storage
    }

    /// Deletes the file, or names it on a simulated drive, and reports the recording as saved,
    /// unsigned as signing was off.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: Its picture style, which is reported as applied.
    ///   - details: What the file may hold, for the simulated details.
    ///   - destination: Where it goes.
    ///   - progress: Told of a signature with ``SimulatedVideo/slowSaveArgument``, otherwise unused.
    /// - Returns: What was saved.
    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        if ProcessInfo.processInfo.arguments.contains(SimulatedVideo.slowSaveArgument) {
            progress(.signing(0.4))
            try? await Task.sleep(for: .seconds(12))
        }
        var place = SavedRecordingPlace.photos
        if case .drive(let drive, let clipName) = destination, let storage {
            let fileName = await storage.finish(movie.url, named: clipName ?? "Video")
            place = .drive(drive, fileName: fileName, clipName: clipName)
        } else {
            try? FileManager.default.removeItem(at: movie.url)
        }
        if case .recorded(let second, _) = movie.unmodified {
            if let storage { storage.discard(second) } else { try? FileManager.default.removeItem(at: second) }
        }
        return SavedRecording(
            duration: movie.duration, byteCount: movie.byteCount, plan: plan, end: end, signature: .off,
            style: settings.pictureStyle.map { .applied(name: $0.name) } ?? .off,
            unmodified: movie.unmodified == .none ? .off : .saved(.off), place: place,
            contents: contents(of: plan, details: details))
    }

    /// Asks first when the recording holds a detail (``SimulatedVideo/heldDetails``), as the package's saver
    /// does, then saves it or deletes its files.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: Its picture style, which is reported as applied.
    ///   - details: What the file may hold, for the simulated details.
    ///   - destination: Where it goes.
    ///   - keeps: Asks the person whether to keep the recording.
    ///   - progress: Unused.
    /// - Returns: What was saved.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when the person deletes it.
    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, keeps: (@Sendable ([HeldDetail]) async -> Bool)?,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        let held = SimulatedVideo.heldDetails
        if !held.isEmpty {
            let isKept = await keeps?(held) ?? false
            if !isKept {
                try? FileManager.default.removeItem(at: movie.url)
                if case .recorded(let second, _) = movie.unmodified { try? FileManager.default.removeItem(at: second) }
                throw .metadataNotAllowed
            }
        }
        return try await save(movie, plan: plan, end: end, settings: settings, details: details, to: destination, progress: progress)
    }

    /// A gray 16:9 frame, and details as a file with nothing optional has them. The simulated
    /// recording isn't a movie, so nothing can be read from it; `RecordingSaverTests` and
    /// `VideoDetailsTests` cover the read-back.
    ///
    /// - Parameters:
    ///   - plan: What was recorded.
    ///   - details: What the file may hold.
    /// - Returns: The contents.
    private func contents(of plan: VideoPlan, details: MovieMetadataPlan) -> RecordingContents {
        let width = 32, height = 18
        let pixels = Data(Array(repeating: [UInt8]([90, 90, 95, 255]), count: width * height).joined())
        let entries = ["ftyp", "moov", "mdat"].enumerated().map { index, name in
            VideoDetails.Entry(id: index, name: name, place: .fileStructure, value: nil, control: .alwaysSaved)
        }
        return RecordingContents(
            // SimulatedPreviewer's compressed bytes are the pixels themselves.
            preview: PhotoPreview(width: width, height: height, data: pixels),
            thumbnail: PhotoThumbnail(width: width, height: height, rgba: pixels),
            details: VideoDetails(
                startedAt: details.startedAt,
                sound: plan.recordsSound
                    ? VideoDetails.Sound(channelCount: 2, sampleRate: 48_000, codec: plan.recordsUncompressedSound ? "lpcm" : "mp4a") : nil,
                timecode: details.timecode, camera: nil, lensModel: nil,
                items: [MetadataItem.location, .dateAndTime].map { PhotoDetails.ItemReceipt(item: $0, state: .removed) },
                entries: entries, microphone: nil))
    }
}
#endif
