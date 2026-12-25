import Foundation

/// How to make a recording's file again: the same samples in a new file that holds only what the
/// plan allows, or with a look, the picture made again through it.
///
/// Stability: stable since 1.3.
public struct MovieRewrite: Equatable, Sendable {
    /// The keys of the metadata items to keep from the recording, in QuickTime's `mdta` namespace;
    /// every other item, and every track that is neither picture nor sound, is left out.
    public let keptKeys: Set<String>
    /// The items to write, in place of the recording's own with the same key.
    public let items: [MovieMetadataItem]
    /// The timecode to add, or `nil` for none.
    public let timecode: MovieTimecode?
    /// The picture's frames to keep, played one after the other at the selection's rate, or `nil`
    /// to keep all of them at their own times.
    public let selection: MovieFrameSelection?
    /// The look to apply to every frame, or `nil` to keep the picture's samples as they are. With a
    /// look the picture is decoded and encoded again; the sound never is.
    public let look: CopyLook?

    /// Creates instructions.
    ///
    /// - Parameters:
    ///   - keptKeys: See ``keptKeys``.
    ///   - items: See ``items``.
    ///   - timecode: See ``timecode``.
    ///   - selection: See ``selection``.
    ///   - look: See ``look``.
    public init(
        keptKeys: Set<String>, items: [MovieMetadataItem], timecode: MovieTimecode?,
        selection: MovieFrameSelection? = nil, look: CopyLook? = nil
    ) {
        self.keptKeys = keptKeys
        self.items = items
        self.timecode = timecode
        self.selection = selection
        self.look = look
    }

    /// Creates the instructions of a plan.
    ///
    /// - Parameters:
    ///   - plan: The recording's metadata plan.
    ///   - selection: The frames to keep, or `nil` for all.
    ///   - look: The look to apply, or `nil` for none.
    init(_ plan: MovieMetadataPlan, selection: MovieFrameSelection? = nil, look: CopyLook? = nil) {
        self.init(
            keptKeys: plan.keptKeys, items: plan.items, timecode: plan.timecode, selection: selection, look: look)
    }
}

/// Copies a recording into a new file through the system's own movie writer (AGENTS.md: "remove
/// metadata through system APIs, never by editing bytes"), without encoding it again unless it gets
/// a look (``MovieRewrite/look``).
///
/// Stability: stable since 1.3.
public protocol MovieRewriting: Sendable {
    /// Writes the new file.
    ///
    /// - Parameters:
    ///   - source: The recording, which is left as it is.
    ///   - target: Where the new file goes. No file is there yet; the caller deletes or moves it.
    ///   - rewrite: What the new file holds.
    ///   - progress: Called with the part done, from 0 to 1, rising, at most once per percent. Only a
    ///     copy with a look calls it.
    /// - Throws: ``RecordingError/storageFull`` or ``RecordingError/saveFailed``; no new file is
    ///   left then.
    func rewrite(
        _ source: URL, to target: URL, as rewrite: MovieRewrite, progress: @escaping @Sendable (Double) -> Void
    ) async throws(RecordingError)
}

/// Makes a finished recording hold exactly what its plan allows, or refuses it (AGENTS.md, "Fail
/// closed").
struct MoviePreparer: Sendable {
    /// A recording that passed the read-back.
    struct Prepared: Equatable, Sendable {
        /// The file to save: the recording, or a copy that replaced it.
        let url: URL
        /// What the read-back found in it.
        let inventory: MovieInventory
        /// The file's size, in bytes.
        let byteCount: Int
        /// Whether it holds the plan's timecode, or the plan has none.
        let hasPlannedTimecode: Bool
        /// Whether frames that were to be left out are still in it.
        var isUnevenlySpaced = false

        /// Creates the outcome of a read-back that passed, with every frame that was to be there.
        ///
        /// - Parameters:
        ///   - url: The file to save.
        ///   - inventory: What the read-back found in it.
        ///   - byteCount: The file's size, in bytes.
        ///   - hasPlannedTimecode: Whether it holds the plan's timecode, or the plan has none.
        init(url: URL, inventory: MovieInventory, byteCount: Int, hasPlannedTimecode: Bool) {
            self.url = url
            self.inventory = inventory
            self.byteCount = byteCount
            self.hasPlannedTimecode = hasPlannedTimecode
        }
    }

    /// Makes the copy, or `nil` when the app has no way to.
    let rewriter: (any MovieRewriting)?

    /// Creates a preparer.
    ///
    /// - Parameter rewriter: Makes the copy, or `nil` when the app has no way to.
    init(rewriter: (any MovieRewriting)?) {
        self.rewriter = rewriter
    }

    /// Checks a recording. One that already passes is used as it is; otherwise a copy without what
    /// isn't allowed, and with the timecode, is made and checked in the same way.
    ///
    /// A recording is never lost for its timecode alone: when only that is missing and the copy
    /// can't be made, for example for lack of room, the recording is used without it. The same goes
    /// for frames that were to be left out: then all of them stay.
    ///
    /// Side effects: deletes the recording once a copy replaces it, and a copy that doesn't pass.
    /// The recording itself is left when an error is thrown.
    ///
    /// - Parameters:
    ///   - url: The recording.
    ///   - plan: Its metadata plan.
    ///   - selection: The frames to keep, or `nil` for all.
    ///   - files: Where the copy goes.
    /// - Returns: The file to save.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when neither passes.
    func prepare(
        _ url: URL, plan: MovieMetadataPlan, selection: MovieFrameSelection? = nil, files: RecordingFiles
    ) async throws(RecordingError) -> Prepared {
        let original = Self.passing(url, plan.allowlist())
        if let original, selection == nil { return original }
        if let rewriter, let copy = try? await files.newFile(beside: url) {
            if (try? await rewriter.rewrite(url, to: copy, as: MovieRewrite(plan, selection: selection)) { _ in }) != nil,
                let passed = Self.passing(copy, plan.allowlist())
            {
                files.discard(url)
                return passed
            }
            files.discard(copy)
        }
        guard
            var passed = original ?? Self.passing(url, plan.allowlist(withTimecode: false), hasPlannedTimecode: false)
        else { throw .metadataNotAllowed }
        passed.isUnevenlySpaced = selection != nil
        return passed
    }

    /// Makes a copy with a look, holding only what the plan allows, and checks it. The recording is
    /// left as it is, whatever happens.
    ///
    /// - Parameters:
    ///   - url: The recording.
    ///   - look: The look.
    ///   - plan: The recording's metadata plan.
    ///   - selection: The frames to keep, or `nil` for all.
    ///   - files: Where the copy goes.
    ///   - progress: Called with the part done, from 0 to 1.
    /// - Returns: The copy, with every frame and the timecode it should have.
    /// - Throws: ``RecordingError/storageFull`` for lack of room, or ``RecordingError/saveFailed``.
    ///   No copy is left then.
    func styled(
        _ url: URL, look: CopyLook, plan: MovieMetadataPlan, selection: MovieFrameSelection?, files: RecordingFiles,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws(RecordingError) -> Prepared {
        guard let rewriter else { throw .saveFailed }
        let copy = try await files.newFile(beside: url)
        do throws(RecordingError) {
            try await rewriter.rewrite(
                url, to: copy, as: MovieRewrite(plan, selection: selection, look: look), progress: progress)
            guard let passed = Self.passing(copy, plan.allowlist()) else { throw .saveFailed }
            return passed
        } catch {
            files.discard(copy)
            throw error
        }
    }

    /// Reads a file back. When the times in its headers are all that isn't allowed, they are set to
    /// zero (``MovieHeaderTimes``) and the whole file is read again.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - allowlist: What it may hold.
    ///   - hasPlannedTimecode: Whether the allowlist asks for the plan's timecode.
    /// - Returns: The file, or `nil` when it can't be read or holds anything else.
    private static func passing(
        _ url: URL, _ allowlist: MovieAllowlist, hasPlannedTimecode: Bool = true
    ) -> Prepared? {
        guard let file = try? MovieFile(url: url) else { return nil }
        var inventory = MovieInventory(reading: file)
        var violations = allowlist.violations(in: inventory)
        if !violations.isEmpty, violations == inventory.datedHeaders.map(MovieViolation.unexpectedDate) {
            // A failed write shows in the second reading, and the file isn't saved.
            try? MovieHeaderTimes.blank(in: url)
            inventory = MovieInventory(reading: file)
            violations = allowlist.violations(in: inventory)
        }
        guard violations.isEmpty else { return nil }
        return Prepared(url: url, inventory: inventory, byteCount: file.count, hasPlannedTimecode: hasPlannedTimecode)
    }
}
