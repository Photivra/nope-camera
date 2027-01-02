import Foundation

/// Adds finished recordings to where the person keeps them.
///
/// Stability: stable since 1.3.
public protocol MovieLibrary: Sendable {
    /// Adds a movie to the photo library by moving its file, so nothing is copied.
    ///
    /// May ask for add-only Photos access the first time. Sets no location or date on the asset:
    /// what the file says is what the person chose.
    ///
    /// - Parameters:
    ///   - url: The movie's file, which the library moves when it succeeds.
    ///   - fileName: The name Photos keeps for it, with its extension.
    /// - Throws: ``RecordingError/photosAccessDenied`` or ``RecordingError/saveFailed``.
    func add(_ url: URL, named fileName: String) async throws(RecordingError)
}

/// The files a save works with, beside the recording: the app's own on the device, or the drive's.
///
/// A recording on a drive never touches the device's storage: its copies are made on the drive too
/// (issue #251).
struct RecordingFiles: Sendable {
    /// The drive's identifier and the storage it is reached through, or `nil` on the device.
    let drive: (id: String, storage: any ExternalStorage)?

    /// Creates the places for a recording's copies.
    ///
    /// - Parameter drive: The drive's identifier and storage, or `nil` on the device.
    init(drive: (id: String, storage: any ExternalStorage)?) {
        self.drive = drive
    }

    /// A new place for a copy of a file. On the device it is in the same folder, so it has the same
    /// protection and the same clean-up at the next launch.
    ///
    /// - Parameter url: The file to be copied.
    /// - Returns: Where to write.
    /// - Throws: The drive's error.
    func newFile(beside url: URL) async throws(RecordingError) -> URL {
        if let drive { return try await drive.storage.newFile(on: drive.id) }
        return url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(url.pathExtension)
    }

    /// Whether the drive has room for a copy, as far as it says.
    ///
    /// - Parameter byteCount: The copy's size, in bytes.
    /// - Returns: `false` only when the drive says that less is free. `true` on the device, and for a
    ///   drive that is gone or doesn't say.
    func mayHaveRoom(for byteCount: Int) async -> Bool {
        guard let drive, let free = await drive.storage.drives().first(where: { $0.id == drive.id })?.freeBytes
        else { return true }
        return free >= Int64(byteCount)
    }

    /// The free space copies made at the same time leave on the device, in bytes: as much as a
    /// time-lapse and a recording with a picture style leave (`TimeLapseWriter` in NopeCapture).
    static let reservedBytes: Int64 = 200_000_000

    /// Whether the device has room for copies of all these files at once, and ``reservedBytes`` beside
    /// them.
    ///
    /// - Parameters:
    ///   - urls: The files.
    ///   - freeBytes: Reads the free space where a file is.
    /// - Returns: `false` on a drive, where files are copied one after the other, and when a size or the
    ///   free space can't be read.
    func haveRoomForCopies(of urls: [URL], freeBytes: (URL) -> Int64?) -> Bool {
        guard drive == nil, let first = urls.first, let free = freeBytes(first) else { return false }
        var needed = Self.reservedBytes
        for url in urls {
            guard let file = try? MovieFile(url: url) else { return false }
            needed += Int64(file.count)
        }
        return free >= needed
    }

    /// Deletes a file, if it is still there.
    ///
    /// - Parameter url: The file.
    func discard(_ url: URL) {
        if let drive { drive.storage.discard(url) } else { try? FileManager.default.removeItem(at: url) }
    }
}

/// Makes each recording hold only what the person's details allow, signs it when signing is on, and
/// adds it to Photos, or keeps it on the external drive it was recorded to. A picture style is in the
/// recording already: the camera applied it while it recorded (``RecordingLook``).
///
/// Stability: stable since 1.3.
///
/// Privacy rules it enforces (AGENTS.md):
/// - **Fail closed.** The finished file is read back with the project's own reader
///   (``MovieReader``). One with anything its ``MovieMetadataPlan`` doesn't allow is copied without
///   it, and the copy is read back the same way. If that doesn't pass either, nothing is saved.
/// - **A signature adds the signature and nothing else.** The signed copy is made last, and read
///   back too: it must hold what the checked file held plus one Content Credentials box. One that
///   doesn't is deleted; the video is saved unsigned, and says so (AGENTS.md, "Honesty").
/// - **Photos never linger.** The recording's file, and any copy, is gone when
///   ``save(_:plan:end:settings:details:to:progress:)`` returns or throws: moved into Photos, or
///   deleted. On a drive only the finished file is left.
///
/// A copy is written in the recording's own folder, so it has the same file protection and the same
/// clean-up at the next launch if the app is closed meanwhile; a copy of a recording on a drive is
/// written on that drive. For that time both files take space, which ``RecordingTimeLeft`` keeps free.
///
/// ```swift
/// model.video.saver = RecordingSaver(
///     library: PhotoKitMovieLibrary(brand: .app), rewriter: SystemMovieRewriter(brand: .app), signer: signer)
/// ```
public struct RecordingSaver: RecordingSaving {
    /// Where recordings go.
    private let library: any MovieLibrary
    /// Checks each recording, and copies it when it has to.
    private let preparer: MoviePreparer

    /// Signs recordings, or `nil` in an app that has no signer.
    private let signer: (any RecordingSigning)?

    /// The external drives, or `nil` in an app that records to none.
    private let storage: (any ExternalStorage)?

    /// Makes the pictures Last Photo shows, or `nil` in an app that shows none.
    private let pictures: MoviePictures?

    /// Reads the free space where a file is, or `nil` in an app that doesn't. NopeCore doesn't read it
    /// itself: that needs a reason in the privacy manifest of every target it is linked into.
    private let freeBytes: (@Sendable (URL) -> Int64?)?

    /// Creates a saver.
    ///
    /// - Parameters:
    ///   - library: Where recordings go.
    ///   - rewriter: Copies a recording without what isn't allowed and with its timecode, or `nil`
    ///     to save only recordings that already pass, without a timecode.
    ///   - signer: Signs recordings. With `nil`, a recording made with signing on is saved unsigned
    ///     and says so.
    ///   - storage: The external drives, the same as ``VideoModel/storage``, or `nil`.
    ///   - pictures: Makes the first frame's pictures, or `nil`, the default, for none.
    ///   - freeBytes: Reads the free space where a file is, in bytes, or `nil` when it can't be read
    ///     (`SystemFreeSpace` in NopeCapture). With `nil`, the default, the two files of a recording are
    ///     made ready one after the other.
    public init(
        library: any MovieLibrary, rewriter: (any MovieRewriting)?, signer: (any RecordingSigning)?,
        storage: (any ExternalStorage)? = nil, pictures: MoviePictures? = nil, freeBytes: (@Sendable (URL) -> Int64?)? = nil
    ) {
        self.freeBytes = freeBytes
        self.library = library
        self.storage = storage
        self.pictures = pictures
        self.signer = signer
        preparer = MoviePreparer(rewriter: rewriter)
    }

    /// Prepares a recording, signs it if signing was on, adds it to Photos or names it on its drive,
    /// and deletes what is left of its files.
    ///
    /// A recording with an unmodified one beside it is saved first, then the unmodified one, each in
    /// the same way. On the device both are checked and copied at the same time when there is room for
    /// two copies; on a drive, or with less room, one after the other. When the one with the picture style can't be saved, the unmodified one is saved in
    /// its place and says so: what was recorded is never lost for its style.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started, with its
    ///     picture style.
    ///   - details: What the file may hold: its codec is the only one it may use.
    ///   - destination: Where to keep it.
    ///   - progress: Called when the step changes.
    /// - Returns: What was saved.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when the file didn't pass,
    ///   ``RecordingError/savingUnavailable`` for a drive without ``ExternalStorage``, or the
    ///   library's error.
    public func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        try await save(movie, plan: plan, end: end, settings: settings, details: details, to: destination, keeps: nil, progress: progress)
    }

    /// Saves a recording as ``save(_:plan:end:settings:details:to:progress:)`` does, asking the
    /// person about a recording that still holds what its plan leaves out.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started.
    ///   - details: What the file may say about the recording.
    ///   - destination: Where to keep it.
    ///   - keeps: Asks the person whether to keep a recording that holds the details it is given,
    ///     or `nil` to refuse such a recording. Asked at most once for each file; the file stays
    ///     where it was recorded until the answer, and is deleted after a "no".
    ///   - progress: Called when the step changes.
    /// - Returns: What was saved.
    /// - Throws: Why it wasn't saved.
    public func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, keeps: (@Sendable ([HeldDetail]) async -> Bool)?,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        let files: RecordingFiles
        switch destination {
        case .photos:
            files = RecordingFiles(drive: nil)
        case .drive(let drive, _):
            guard let storage else {
                for file in movie.files { try? FileManager.default.removeItem(at: file) }
                throw .savingUnavailable
            }
            files = RecordingFiles(drive: (drive.id, storage))
        }
        let job = Job(
            duration: movie.duration, missedFrames: movie.missedFrames, pauses: movie.pauses, plan: plan, end: end, settings: settings,
            details: details, destination: destination, files: files, progress: progress, keeps: keeps)
        // The files a drive keeps; discarding never touches them.
        var kept: Set<URL> = []
        defer { for file in movie.files where !kept.contains(file) { files.discard(file) } }
        var style = Self.style(of: movie, settings: settings, format: plan.format)
        var unmodified = UnmodifiedRecording.off
        // The second file is made ready while the first is, checked and saved: neither waits for the
        // other's failure. What the person may have to be asked about it, and its signature, wait their turn.
        async let readied = readyBeside(movie, of: job)
        let first: Stored
        do throws(RecordingError) {
            first = try await store(movie.url, selection: movie.selection, style: style, of: job)
        } catch {
            // The unmodified recording is then all there is: it is the recording.
            guard case .recorded(let second, let selection) = movie.unmodified else { throw error }
            style = .failed
            first = try await store(second, selection: selection, style: style, attempt: await readied, of: job)
            if let file = first.file { kept.insert(file) }
            return saved(first, style: style, unmodified: unmodified, of: job)
        }
        if let file = first.file { kept.insert(file) }
        var second: Stored?
        switch movie.unmodified {
        case .none: break
        case .failed: unmodified = .failed
        case .recorded(let url, let selection):
            do throws(RecordingError) {
                let other = try await store(url, selection: selection, style: .off, attempt: await readied, of: job)
                if let file = other.file { kept.insert(file) }
                unmodified = .saved(other.signature)
                second = other
            } catch {
                // The one with the style is saved, so the recording is; the interface says what isn't.
                unmodified = .failed
            }
        }
        return saved(first, style: style, unmodified: unmodified, beside: second, of: job)
    }

    /// Checks the unmodified recording, and copies it when it has to, while the one with the picture
    /// style is saved.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - job: The save.
    /// - Returns: What came of it; `nil` with no such file, on a drive, without room for copies of
    ///   both files or with nothing that reads the free space, when it is made ready after the first one.
    private func readyBeside(_ movie: RecordedMovie, of job: Job) async -> MoviePreparer.Attempt? {
        guard let freeBytes, case .recorded(let url, let selection) = movie.unmodified,
            job.files.haveRoomForCopies(of: [movie.url, url], freeBytes: freeBytes)
        else { return nil }
        return await preparer.attempt(url, plan: job.details, selection: selection, files: job.files)
    }

    /// Whether a recording has the picture style it was to have.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - settings: The person's choices when it started, with the style.
    ///   - format: What was recorded.
    /// - Returns: What became of the style.
    private static func style(of movie: RecordedMovie, settings: SaveSettings, format: VideoFormat) -> RecordingStyle {
        // Log and RAW video never take a style (decision V9), whatever the settings hold.
        guard let style = settings.pictureStyle, format.takesPictureStyles else { return .off }
        // A table that can't be read changed nothing, so the video isn't said to have the style.
        return movie.hasLook && style.table != nil ? .applied(name: style.name) : .failed
    }

    /// Describes a saved recording.
    ///
    /// - Parameters:
    ///   - first: Its file, or the first of two.
    ///   - style: What became of its picture style.
    ///   - unmodified: What became of the second file.
    ///   - second: The second file, or `nil` when none was saved.
    ///   - job: The save.
    /// - Returns: What was saved.
    private func saved(
        _ first: Stored, style: RecordingStyle, unmodified: UnmodifiedRecording, beside second: Stored? = nil, of job: Job
    ) -> SavedRecording {
        let missing = first.droppedFrames ?? 0, missingInSecond = second?.droppedFrames ?? 0
        return SavedRecording(
            duration: first.duration, byteCount: Int64(first.byteCount), plan: job.plan, end: job.end,
            signature: first.signature, isMissingTimecode: !first.prepared.hasPlannedTimecode,
            isUnevenlySpaced: first.prepared.isUnevenlySpaced, style: style, unmodified: unmodified,
            droppedFrames: second.map { MovieFrameTimes.most(first.droppedFrames, $0.droppedFrames) } ?? first.droppedFrames,
            droppedFramesFile: second == nil || missing == missingInSecond
                ? nil : missing > missingInSecond ? .recording : .unmodified,
            unmodifiedFileName: second?.place.fileName, place: first.place,
            contents: RecordingContents(
                preview: first.frame?.preview, thumbnail: first.frame?.thumbnail,
                details: VideoDetails(
                    first.signature == .signed ? first.prepared.inventory.signed : first.prepared.inventory,
                    plan: job.details, hasTimecode: first.prepared.hasPlannedTimecode)))
    }

    /// One save: what was recorded, what the person chose and where it goes.
    private struct Job {
        /// How long the recording is, in seconds.
        let duration: Double
        /// The frames missing from a time-lapse, as the camera says.
        let missedFrames: Int?
        /// Where it was paused, in seconds.
        let pauses: [Double]
        /// What was recorded.
        let plan: VideoPlan
        /// Why it ended.
        let end: RecordingEnd
        /// The person's choices when it started.
        let settings: SaveSettings
        /// What its files may hold.
        let details: MovieMetadataPlan
        /// Where to keep it.
        let destination: RecordingDestination
        /// Where its copies go.
        let files: RecordingFiles
        /// Called when the step changes.
        let progress: @Sendable (RecordingSaveStep) -> Void
        /// Asks the person whether to keep a recording that holds the details it is given, or `nil`.
        let keeps: (@Sendable ([HeldDetail]) async -> Bool)?
    }

    /// One saved file.
    private struct Stored {
        /// The file it was before it was signed.
        let prepared: MoviePreparer.Prepared
        /// How long it plays, in seconds.
        let duration: Double
        /// The frames missing from it, or `nil` when unknown.
        let droppedFrames: Int?
        /// Where it was written: gone when it was moved into Photos, kept on a drive.
        let file: URL?
        /// Its size, in bytes.
        let byteCount: Int
        /// Whether it is signed.
        let signature: RecordingSignature
        /// Where it is.
        let place: SavedRecordingPlace
        /// The pictures of its first frame, or `nil`.
        let frame: (preview: PhotoPreview?, thumbnail: PhotoThumbnail?)?
    }

    /// Makes one recorded file hold only what its plan allows, signs it if signing was on, and adds it
    /// to Photos or names it on its drive. The checked file is gone afterwards, except on a drive.
    ///
    /// - Parameters:
    ///   - recorded: The recorded file, which the caller deletes if it is still there.
    ///   - selection: The frames to keep, or `nil` for all.
    ///   - style: What became of the picture style in this file.
    ///   - attempt: What came of checking and copying it already, or `nil`, the default, to do that now.
    ///   - job: The save.
    /// - Returns: The saved file.
    /// - Throws: ``RecordingError/metadataNotAllowed``, or the library's error.
    private func store(
        _ recorded: URL, selection: MovieFrameSelection?, style: RecordingStyle, attempt: MoviePreparer.Attempt? = nil,
        of job: Job
    ) async throws(RecordingError) -> Stored {
        let files = job.files
        let prepared = try await preparer.prepare(
            recorded, plan: job.details, selection: selection, files: files, attempt: attempt, keeps: job.keeps)
        // Before the file is signed and moved. A frame that can't be read is only missing.
        let frame = await pictures?.pictures(of: prepared.url)
        let droppedFrames = Self.droppedFrames(in: prepared.url, of: job)
        var kept: URL?
        var file = prepared.url, byteCount = prepared.byteCount, signature = RecordingSignature.off
        defer { if kept != file { files.discard(file) } }
        if job.settings.metadata.signsPhotos {
            var copy: URL?
            do throws(RecordingSigningError) {
                let place = try await signedCopyPlace(for: prepared, in: files)
                copy = place
                byteCount = try await sign(prepared, to: place, style: style, of: job)
                signature = .signed
            } catch {
                signature = error == .storageFull ? .noRoom : .failed
            }
            // Only one of the two is saved. The other goes now: Photos may need the room.
            if let copy {
                files.discard(signature == .signed ? prepared.url : copy)
                if signature == .signed { file = copy }
            }
            job.progress(.saving)
        }
        let name = ClipName.base(for: prepared.inventory, neutral: job.settings.neutralFileNames)
        let place: SavedRecordingPlace
        if case .drive(let drive, let clipName) = job.destination, let storage {
            kept = file
            let fileName = await storage.finish(file, named: clipName ?? name)
            place = .drive(drive, fileName: fileName, clipName: clipName)
        } else {
            try await library.add(file, named: "\(name).mov")
            place = .photos
        }
        return Stored(
            prepared: prepared, duration: prepared.isUnevenlySpaced ? job.duration : selection?.duration ?? job.duration,
            droppedFrames: droppedFrames, file: kept, byteCount: byteCount, signature: signature, place: place, frame: frame)
    }

    /// How many frames are missing from a checked file. The count is only shown: it is never written into
    /// the file, and a file that doesn't say is saved like any other.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - job: The save.
    /// - Returns: The count, or `nil` when it can't be told.
    private static func droppedFrames(in url: URL, of job: Job) -> Int? {
        guard job.plan.timeLapse == nil else { return job.missedFrames }
        return (try? MovieFile(url: url)).flatMap {
            MovieReader.frameTimes(in: $0)?.droppedFrames(frameRate: job.plan.frameRate, pauses: job.pauses)
        }
    }

    /// Chooses where the signed copy goes.
    ///
    /// - Parameters:
    ///   - movie: The checked file.
    ///   - files: The files the save works with.
    /// - Returns: Where to write.
    /// - Throws: ``RecordingSigningError/storageFull`` when a drive gives no file and says it has less
    ///   free than the copy needs, otherwise ``RecordingSigningError/signingFailed``.
    private func signedCopyPlace(
        for movie: MoviePreparer.Prepared, in files: RecordingFiles
    ) async throws(RecordingSigningError) -> URL {
        do throws(RecordingError) {
            return try await files.newFile(beside: movie.url)
        } catch {
            throw await files.mayHaveRoom(for: movie.byteCount) ? .signingFailed : .storageFull
        }
    }

    /// Writes the signed copy and checks it.
    ///
    /// - Parameters:
    ///   - movie: The checked file.
    ///   - copy: Where the copy goes.
    ///   - style: What became of the picture style in the file, which the manifest states.
    ///   - job: The save.
    /// - Returns: The copy's size, in bytes.
    /// - Throws: Why there is no copy that may be saved.
    private func sign(
        _ movie: MoviePreparer.Prepared, to copy: URL, style: RecordingStyle, of job: Job
    ) async throws(RecordingSigningError) -> Int {
        guard let signer else { throw .signingFailed }
        job.progress(.signing(0))
        // Privacy: the style's name goes into the file only with the person's switch on (PS8).
        let applied: AppliedPictureStyle? =
            if case .applied(let name) = style {
                AppliedPictureStyle(name: job.settings.metadata.namesPictureStyle ? name : nil)
            } else {
                nil
            }
        try await signer.sign(movie.url, to: copy, plan: job.plan, pictureStyle: applied) { job.progress(.signing($0)) }
        guard let signed = try? MovieFile(url: copy),
            Self.isSignedCopy(MovieInventory(reading: signed), of: movie.inventory)
        else { throw .signingFailed }
        return signed.count
    }

    /// Whether a signed copy holds what the checked file held, with the Content Credentials box right
    /// after `ftyp` and nothing else added, lost or changed.
    ///
    /// - Parameters:
    ///   - signed: The copy's read-back.
    ///   - source: The checked file's, which has passed its allowlist.
    /// - Returns: `false` for any other difference.
    static func isSignedCopy(_ signed: MovieInventory, of source: MovieInventory) -> Bool {
        signed == source.signed
    }
}

extension MovieInventory {
    /// What a file with this inventory holds once it is signed: one more box, after the first.
    fileprivate var signed: MovieInventory {
        var inventory = self
        inventory.boxes.insert(Self.contentCredentialsBox, at: min(1, inventory.boxes.count))
        return inventory
    }
}
