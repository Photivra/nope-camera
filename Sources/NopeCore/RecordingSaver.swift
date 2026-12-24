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

    /// Deletes a file, if it is still there.
    ///
    /// - Parameter url: The file.
    func discard(_ url: URL) {
        if let drive { drive.storage.discard(url) } else { try? FileManager.default.removeItem(at: url) }
    }
}

/// Makes each recording hold only what the person's details allow, applies their picture style, signs
/// it when signing is on, and adds it to Photos, or keeps it on the external drive it was recorded to.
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

    /// How picture styles are applied, or `nil` in an app without styles.
    private let pictureStyleOptions: PictureStyleRenderingOptions?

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
    ///   - pictureStyleOptions: How picture styles are applied, the same as the photo saver's, or
    ///     `nil`, the default, in an app without styles. The rewriter applies them.
    public init(
        library: any MovieLibrary, rewriter: (any MovieRewriting)?, signer: (any RecordingSigning)?,
        storage: (any ExternalStorage)? = nil, pictures: MoviePictures? = nil,
        pictureStyleOptions: PictureStyleRenderingOptions? = nil
    ) {
        self.library = library
        self.storage = storage
        self.pictures = pictures
        self.pictureStyleOptions = pictureStyleOptions
        self.signer = signer
        preparer = MoviePreparer(rewriter: rewriter)
    }

    /// Prepares a recording, applies its picture style, signs it if signing was on, adds it to Photos
    /// or names it on its drive, and deletes what is left of its files.
    ///
    /// The style is applied to a copy, once the recording has ended (docs/plans/1.3.0.md, VS8). A
    /// recording is never lost for its style: when the copy can't be made, for example because the app
    /// left the foreground or there is no room, the recording is saved unmodified and says so.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started, with its
    ///     picture style and whether the unmodified recording is saved too.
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
        let files: RecordingFiles
        switch destination {
        case .photos:
            files = RecordingFiles(drive: nil)
        case .drive(let drive, _):
            guard let storage else {
                try? FileManager.default.removeItem(at: movie.url)
                throw .savingUnavailable
            }
            files = RecordingFiles(drive: (drive.id, storage))
        }
        let job = Job(
            movie: movie, plan: plan, end: end, settings: settings, details: details, destination: destination,
            files: files, progress: progress)
        // The one file a drive keeps; discarding never touches it.
        var kept: URL?
        defer { if kept != movie.url { files.discard(movie.url) } }
        let (copy, style) = await styledCopy(of: job)
        let keepsBoth = copy != nil && settings.alsoSaveUnmodified
        let first: Stored
        if let copy {
            // Without Also Save Unmodified the recording goes now: the signed copy may need the room.
            if !keepsBoth { files.discard(movie.url) }
            first = try await store(copy, style: style, of: job)
        } else {
            first = try await store(prepared(job), style: .off, of: job)
            kept = first.file
        }
        var unmodified = UnmodifiedRecording.off
        if keepsBoth {
            do throws(RecordingError) {
                let second = try await store(prepared(job), style: .off, of: job)
                kept = second.file
                unmodified = .saved(second.signature)
            } catch {
                // The styled one is saved, so the recording is; the interface says what isn't.
                unmodified = .failed
            }
        }
        let selection = first.prepared.isUnevenlySpaced ? nil : movie.selection
        return SavedRecording(
            duration: selection?.duration ?? movie.duration, byteCount: Int64(first.byteCount), plan: plan, end: end,
            signature: first.signature, isMissingTimecode: !first.prepared.hasPlannedTimecode,
            isUnevenlySpaced: first.prepared.isUnevenlySpaced, style: style, unmodified: unmodified, place: first.place,
            contents: RecordingContents(
                preview: first.frame?.preview, thumbnail: first.frame?.thumbnail,
                details: VideoDetails(
                    first.signature == .signed ? first.prepared.inventory.signed : first.prepared.inventory,
                    plan: details, hasTimecode: first.prepared.hasPlannedTimecode)))
    }

    /// One save: what was recorded, what the person chose and where it goes.
    private struct Job {
        /// The recording.
        let movie: RecordedMovie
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
    }

    /// One saved file.
    private struct Stored {
        /// The file it was before it was signed.
        let prepared: MoviePreparer.Prepared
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

    /// The recording itself, holding only what its plan allows.
    ///
    /// - Parameter job: The save.
    /// - Returns: The file to save.
    /// - Throws: ``RecordingError/metadataNotAllowed``.
    private func prepared(_ job: Job) async throws(RecordingError) -> MoviePreparer.Prepared {
        try await preparer.prepare(
            job.movie.url, plan: job.details, selection: job.movie.selection, files: job.files)
    }

    /// Makes the copy with the picture style, when there is one.
    ///
    /// - Parameter job: The save.
    /// - Returns: The copy, or `nil` for none, and what became of the style.
    private func styledCopy(of job: Job) async -> (copy: MoviePreparer.Prepared?, style: RecordingStyle) {
        // Log and RAW video never take a style (decision V9), whatever the settings hold.
        guard let style = job.settings.pictureStyle, let pictureStyleOptions, job.plan.format.takesPictureStyles
        else { return (nil, .off) }
        let look = CopyRendering.styled(with: style, toneCurve: false, options: pictureStyleOptions).look
        // A style whose table can't be read changes nothing, so the recording can't be said to have it.
        guard look.changesCopies else { return (nil, .failed) }
        job.progress(.styling(0))
        defer { job.progress(.saving) }
        do throws(RecordingError) {
            let copy = try await preparer.styled(
                job.movie.url, look: look, plan: job.details, selection: job.movie.selection, files: job.files
            ) { job.progress(.styling($0)) }
            return (copy, .applied(name: style.name))
        } catch {
            if error == .storageFull { return (nil, .noRoom) }
            // A drive may only fail the write; it says how much is free.
            return (nil, await job.files.mayHaveRoom(for: Int(clamping: job.movie.byteCount)) ? .failed : .noRoom)
        }
    }

    /// Signs one checked file if signing was on, and adds it to Photos or names it on its drive. Its
    /// file is gone afterwards, except on a drive.
    ///
    /// - Parameters:
    ///   - prepared: The checked file.
    ///   - style: What became of the picture style in this file.
    ///   - job: The save.
    /// - Returns: The saved file.
    /// - Throws: The library's error.
    private func store(
        _ prepared: MoviePreparer.Prepared, style: RecordingStyle, of job: Job
    ) async throws(RecordingError) -> Stored {
        // Before the file is signed and moved. A frame that can't be read is only missing.
        let frame = await pictures?.pictures(of: prepared.url)
        let files = job.files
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
            prepared: prepared, file: kept, byteCount: byteCount, signature: signature, place: place, frame: frame)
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
