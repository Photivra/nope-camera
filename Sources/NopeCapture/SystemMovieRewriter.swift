import AVFoundation
import NopeCore
import os

/// Copies a recording into a new file with the system's movie writer: the same picture and sound
/// samples, never decoded or encoded again, with only the metadata its plan allows, and its
/// timecode.
///
/// Stability: stable since 1.3.
///
/// Privacy rules it serves (AGENTS.md): metadata is removed through system APIs, never by editing
/// bytes, and the new file is made from what is allowed. Whether it worked is not decided here: the
/// caller reads the copy back (``RecordingSaver``).
///
/// The copy is a new file in the app's recording folder, so while it is made the recording takes
/// twice its room.
///
/// **Assumption** (docs/plans/1.3.0.md, VS1 and VS10): that every format a camera records passes
/// through `AVAssetWriter` unchanged. Device checks confirm it for each format.
public struct SystemMovieRewriter: MovieRewriting {
    /// Why a copy couldn't be made.
    enum Failure: Error {
        /// AVFoundation refused a part of it without an error of its own.
        case refused
    }

    /// Logs why a copy failed, under the app's subsystem.
    private let logger: Logger

    /// Creates the rewriter.
    ///
    /// - Parameter brand: The app's brand; its `NopeBrand.logSubsystem` is the subsystem of the
    ///   failure log.
    public init(brand: NopeBrand) {
        logger = Logger(subsystem: brand.logSubsystem, category: "Movies")
    }

    /// Copies a recording into a new file in the app's recording folder.
    ///
    /// - Parameters:
    ///   - source: The recording, which is only read.
    ///   - rewrite: What the new file holds.
    /// - Returns: The new file.
    /// - Throws: `RecordingError.storageFull` when there is no room for the copy, or
    ///   `RecordingError.saveFailed`. No new file is left then.
    public func rewrite(_ source: URL, as rewrite: MovieRewrite) async throws(RecordingError) -> URL {
        guard let target = try? TemporaryFiles.app.reserve(in: .recording, pathExtension: "mov") else { throw .saveFailed }
        do {
            try await Self.copy(source, to: target, as: rewrite)
            return target
        } catch {
            let reason = PhotoKitMapping.logDescription(of: error)
            logger.error("Copying a video failed: \(reason, privacy: .private)")
            TemporaryFiles.app.release(target)
            throw Self.recordingError(for: error as NSError)
        }
    }

    /// What a copy's error means for the recording.
    ///
    /// - Parameter error: AVFoundation's error.
    /// - Returns: `storageFull` when the disk is full, otherwise `saveFailed`.
    static func recordingError(for error: NSError) -> RecordingError {
        error.domain == AVFoundationErrorDomain && error.code == AVError.Code.diskFull.rawValue ? .storageFull : .saveFailed
    }

    /// Stops the copy when AVFoundation refused a part of it.
    ///
    /// - Parameters:
    ///   - accepted: Whether it was accepted.
    ///   - error: AVFoundation's own error, when it has one.
    /// - Throws: The error, or ``Failure/refused``.
    static func require(_ accepted: Bool, else error: (any Error)? = nil) throws {
        if !accepted { throw error ?? Failure.refused }
    }

    /// Makes the copy.
    ///
    /// - Parameters:
    ///   - source: The recording.
    ///   - target: Where the copy is written.
    ///   - rewrite: What it holds.
    /// - Throws: AVFoundation's error, or ``Failure/refused``.
    private static func copy(_ source: URL, to target: URL, as rewrite: MovieRewrite) async throws {
        let asset = AVURLAsset(url: source, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let selection = rewrite.selection
        let duration =
            if let selection {
                CMTime(value: CMTimeValue(selection.frames.count), timescale: CMTimeScale(selection.playbackRate))
            } else {
                try await asset.load(.duration)
            }
        let reader = try AVAssetReader(asset: asset)
        let writer = try AVAssetWriter(outputURL: target, fileType: .mov)
        writer.metadata =
            MovieMetadataMapping.kept(try await asset.load(.metadata), for: rewrite) + MovieMetadataMapping.items(rewrite.items)
        var copies: [TrackCopy] = []
        var selectors: [FrameSelector] = []
        for track in try await asset.load(.tracks) where [.video, .audio].contains(track.mediaType) {
            // Without output settings the samples are handed on as they are.
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
            output.alwaysCopiesSampleData = false
            let (formats, transform, scale, metadata) = try await track.load(
                .formatDescriptions, .preferredTransform, .naturalTimeScale, .metadata)
            let input = AVAssetWriterInput(mediaType: track.mediaType, outputSettings: nil, sourceFormatHint: formats.first)
            input.transform = transform
            input.mediaTimeScale = scale
            input.metadata = MovieMetadataMapping.kept(metadata, for: rewrite)
            try require(reader.canAdd(output) && writer.canAdd(input))
            reader.add(output)
            writer.add(input)
            if let selection, track.mediaType == .video {
                input.mediaTimeScale = CMTimeScale(selection.playbackRate)
                let selector = FrameSelector(selection) { output.copyNextSampleBuffer() }
                selectors.append(selector)
                copies.append(TrackCopy(to: input, next: selector.next))
            } else {
                copies.append(TrackCopy(to: input) { output.copyNextSampleBuffer() })
            }
        }
        if let timecode = rewrite.timecode {
            var sample = TimecodeSample.make(timecode, duration: duration)
            try require(sample != nil)
            let input = AVAssetWriterInput(mediaType: .timecode, outputSettings: nil, sourceFormatHint: sample?.formatDescription)
            for picture in copies where picture.input.mediaType == .video {
                picture.input.addTrackAssociation(
                    withTrackOf: input, type: AVAssetTrack.AssociationType.timecode.rawValue)
            }
            try require(writer.canAdd(input))
            writer.add(input)
            copies.append(
                TrackCopy(to: input) {
                    defer { sample = nil }
                    return sample
                })
        }
        try require(reader.startReading(), else: reader.error)
        try require(writer.startWriting(), else: writer.error)
        writer.startSession(atSourceTime: .zero)
        await withTaskGroup(of: Void.self) { group in
            for track in copies { group.addTask { await track.run() } }
        }
        writer.endSession(atSourceTime: duration)
        await writer.finishWriting()
        // A copy cut short by either side is not a copy, nor is one without a frame it should have.
        try require(selectors.allSatisfy(\.isComplete))
        try require(reader.status == .completed, else: reader.error)
        try require(writer.status == .completed, else: writer.error)
    }
}

/// Copies one track's samples into the new file.
///
/// `@unchecked Sendable`: the input and the samples' source are used only on ``queue`` once
/// ``run()`` was called, and by nothing else before.
private final class TrackCopy: @unchecked Sendable {
    /// Where the samples are written.
    let input: AVAssetWriterInput
    /// Gives the next sample, or `nil` after the last.
    private let next: () -> CMSampleBuffer?
    /// Runs the copying, apart from the other tracks, which the writer interleaves.
    private let queue = DispatchQueue(label: "movie.copy")

    /// Creates the copy of one track.
    ///
    /// - Parameters:
    ///   - input: Where the samples are written.
    ///   - next: Gives the next sample, or `nil` after the last.
    init(to input: AVAssetWriterInput, next: @escaping () -> CMSampleBuffer?) {
        self.input = input
        self.next = next
    }

    /// Copies every sample; returns after the last, or when the writer refuses one, which its
    /// status then says.
    func run() async {
        await withCheckedContinuation { continuation in
            input.requestMediaDataWhenReady(on: queue) { [self] in
                while input.isReadyForMoreMediaData {
                    guard let sample = next(), input.append(sample) else {
                        input.markAsFinished()
                        continuation.resume()
                        return
                    }
                }
            }
        }
    }
}
