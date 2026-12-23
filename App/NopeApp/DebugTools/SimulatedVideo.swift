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

    /// The simulated drives, or `nil` without ``driveArgument``.
    static let storage: SimulatedExternalStorage? =
        ProcessInfo.processInfo.arguments.contains(driveArgument)
        ? SimulatedExternalStorage(
            drives: [ExternalDrive(id: "simulated", name: "T7 Drive", freeBytes: 1_000_000_000_000)], access: .notDetermined)
        : nil

    /// What the lenses can record: Apple Log in HEVC and standard video at 4K on the rear lenses,
    /// standard video alone on a front one.
    ///
    /// - Parameter lenses: The scenario's lenses.
    /// - Returns: The options, or none without the launch argument.
    static func recordable(_ lenses: [Lens]) -> VideoCapabilities {
        guard ProcessInfo.processInfo.arguments.contains(argument) else { return .none }
        let size = PhotoDimensions(width: 3840, height: 2160)
        let standard = VideoFormatOption(
            format: .standard, resolution: .uhd4K, dimensions: size, frameRates: [24, 30, 60], supportsStabilization: true)
        let log = VideoFormatOption(format: .appleLogHEVC, resolution: .uhd4K, dimensions: size, frameRates: [24, 30])
        let options = lenses.map { ($0.id, $0.kind == .front ? [standard] : [log, standard]) }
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
    ///   - settings: Unused.
    ///   - details: Unused.
    ///   - destination: Where it goes.
    ///   - progress: Unused.
    /// - Returns: What was saved.
    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        var place = SavedRecordingPlace.photos
        if case .drive(let drive, let clipName) = destination, let storage {
            let fileName = await storage.finish(movie.url, named: clipName ?? "Video")
            place = .drive(drive, fileName: fileName, clipName: clipName)
        } else {
            try? FileManager.default.removeItem(at: movie.url)
        }
        return SavedRecording(
            duration: movie.duration, byteCount: movie.byteCount, plan: plan, end: end, signature: .off, place: place)
    }
}
#endif
