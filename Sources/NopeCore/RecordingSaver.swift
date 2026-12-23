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

/// Makes each recording hold only what the person's details allow, signs it when signing is on, and
/// adds it to Photos, or keeps it on the external drive it was recorded to.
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
    public init(
        library: any MovieLibrary, rewriter: (any MovieRewriting)?, signer: (any RecordingSigning)?,
        storage: (any ExternalStorage)? = nil, pictures: MoviePictures? = nil
    ) {
        self.library = library
        self.storage = storage
        self.pictures = pictures
        self.signer = signer
        preparer = MoviePreparer(rewriter: rewriter)
    }

    /// Prepares a recording, signs it if signing was on, adds it to Photos or names it on its drive,
    /// and deletes what is left of its files.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started.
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
        // The one file a drive keeps; discarding never touches it.
        var kept: URL?
        defer { if kept != movie.url { files.discard(movie.url) } }
        let prepared = try await preparer.prepare(movie.url, plan: details, selection: movie.selection, files: files)
        // Before the file is signed and moved. A frame that can't be read is only missing.
        let frame = await pictures?.pictures(of: prepared.url)
        var file = prepared.url, byteCount = prepared.byteCount, signature = RecordingSignature.off
        defer { if kept != file { files.discard(file) } }
        if settings.metadata.signsPhotos {
            var copy: URL?
            do throws(RecordingSigningError) {
                let place = try await signedCopyPlace(for: prepared, in: files)
                copy = place
                byteCount = try await sign(prepared, to: place, plan: plan, progress: progress)
                signature = .signed
            } catch {
                signature = error == .storageFull ? .noRoom : .failed
            }
            // Only one of the two is saved. The other goes now: Photos may need the room.
            if let copy {
                files.discard(signature == .signed ? prepared.url : copy)
                if signature == .signed { file = copy }
            }
            progress(.saving)
        }
        let name = ClipName.base(for: prepared.inventory, neutral: settings.neutralFileNames)
        let place: SavedRecordingPlace
        if case .drive(let drive, let clipName) = destination, let storage {
            kept = file
            let fileName = await storage.finish(file, named: clipName ?? name)
            place = .drive(drive, fileName: fileName, clipName: clipName)
        } else {
            try await library.add(file, named: "\(name).mov")
            place = .photos
        }
        let selection = prepared.isUnevenlySpaced ? nil : movie.selection
        return SavedRecording(
            duration: selection?.duration ?? movie.duration, byteCount: Int64(byteCount), plan: plan, end: end, signature: signature,
            isMissingTimecode: !prepared.hasPlannedTimecode, isUnevenlySpaced: prepared.isUnevenlySpaced,
            place: place,
            contents: RecordingContents(
                preview: frame?.preview, thumbnail: frame?.thumbnail,
                details: VideoDetails(
                    signature == .signed ? prepared.inventory.signed : prepared.inventory, plan: details,
                    hasTimecode: prepared.hasPlannedTimecode)))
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
    ///   - plan: What was recorded.
    ///   - progress: Called as signing goes on.
    /// - Returns: The copy's size, in bytes.
    /// - Throws: Why there is no copy that may be saved.
    private func sign(
        _ movie: MoviePreparer.Prepared, to copy: URL, plan: VideoPlan,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingSigningError) -> Int {
        guard let signer else { throw .signingFailed }
        progress(.signing(0))
        try await signer.sign(movie.url, to: copy, plan: plan) { progress(.signing($0)) }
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
