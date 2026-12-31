import Foundation

/// How to make a recording's file again: the same samples in a new file that holds only what the
/// plan allows.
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

    /// Creates instructions.
    ///
    /// - Parameters:
    ///   - keptKeys: See ``keptKeys``.
    ///   - items: See ``items``.
    ///   - timecode: See ``timecode``.
    ///   - selection: See ``selection``.
    public init(
        keptKeys: Set<String>, items: [MovieMetadataItem], timecode: MovieTimecode?,
        selection: MovieFrameSelection? = nil
    ) {
        self.keptKeys = keptKeys
        self.items = items
        self.timecode = timecode
        self.selection = selection
    }

    /// Creates the instructions of a plan.
    ///
    /// - Parameters:
    ///   - plan: The recording's metadata plan.
    ///   - selection: The frames to keep, or `nil` for all.
    init(_ plan: MovieMetadataPlan, selection: MovieFrameSelection? = nil) {
        self.init(keptKeys: plan.keptKeys, items: plan.items, timecode: plan.timecode, selection: selection)
    }
}

/// Copies a recording into a new file through the system's own movie writer (AGENTS.md: "remove
/// metadata through system APIs, never by editing bytes"), without encoding anything again.
///
/// Stability: stable since 1.3.
public protocol MovieRewriting: Sendable {
    /// Writes the new file.
    ///
    /// - Parameters:
    ///   - source: The recording, which is left as it is.
    ///   - target: Where the new file goes. No file is there yet; the caller deletes or moves it.
    ///   - rewrite: What the new file holds.
    /// - Throws: ``RecordingError/storageFull`` or ``RecordingError/saveFailed``; no new file is
    ///   left then.
    func rewrite(_ source: URL, to target: URL, as rewrite: MovieRewrite) async throws(RecordingError)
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
        /// What it holds against its plan, when the person chose to keep it all the same; empty
        /// for a recording that passed.
        var heldDetails: [HeldDetail] = []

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
    ///   - attempt: What ``attempt(_:plan:selection:files:)`` already made of it, or `nil`, the default,
    ///     to do that now.
    ///   - keeps: Asks the person whether to keep a recording that holds the details it is given,
    ///     or `nil`, the default, to refuse such a recording.
    /// - Returns: The file to save.
    /// - Throws: ``RecordingError/metadataNotAllowed`` when neither passes and the recording isn't
    ///   kept by the person's choice.
    func prepare(
        _ url: URL, plan: MovieMetadataPlan, selection: MovieFrameSelection? = nil, files: RecordingFiles,
        attempt: Attempt? = nil, keeps: (@Sendable ([HeldDetail]) async -> Bool)? = nil
    ) async throws(RecordingError) -> Prepared {
        let made = if let attempt { attempt } else { await self.attempt(url, plan: plan, selection: selection, files: files) }
        if let passed = made.passed { return passed }
        // Privacy rule: a recording that holds what its plan leaves out is saved only when the
        // person, shown what it holds, says so (the maintainer's decision of 2026-12-30).
        guard let keeps, var held = Self.held(url, plan), await keeps(held.heldDetails) else { throw .metadataNotAllowed }
        held.isUnevenlySpaced = selection != nil
        return held
    }

    /// What came of making a recording pass without asking anyone.
    struct Attempt: Equatable, Sendable {
        /// The file that passed, or `nil` when neither the recording nor a copy did.
        let passed: Prepared?

        /// Creates what the checks found.
        ///
        /// - Parameter passed: The file that passed, or `nil`.
        init(passed: Prepared?) {
            self.passed = passed
        }
    }

    /// Checks a recording and copies it when it has to, and asks the person nothing: so two files can
    /// be made ready at the same time, and a question still comes when it is that file's turn.
    ///
    /// Side effects: as ``prepare(_:plan:selection:files:attempt:keeps:)``.
    ///
    /// - Parameters:
    ///   - url: The recording.
    ///   - plan: Its metadata plan.
    ///   - selection: The frames to keep, or `nil` for all.
    ///   - files: Where the copy goes.
    /// - Returns: The file that passed, if one did.
    func attempt(
        _ url: URL, plan: MovieMetadataPlan, selection: MovieFrameSelection?, files: RecordingFiles
    ) async -> Attempt {
        let original = Self.passing(url, plan.allowlist())
        if let original, selection == nil { return Attempt(passed: original) }
        if let rewriter, let copy = try? await files.newFile(beside: url) {
            if (try? await rewriter.rewrite(url, to: copy, as: MovieRewrite(plan, selection: selection))) != nil,
                let passed = Self.passing(copy, plan.allowlist())
            {
                files.discard(url)
                return Attempt(passed: passed)
            }
            files.discard(copy)
        }
        var passed = original ?? Self.passing(url, plan.allowlist(withTimecode: false), hasPlannedTimecode: false)
        passed?.isUnevenlySpaced = selection != nil
        return Attempt(passed: passed)
    }

    /// Reads a recording that didn't pass and names what it holds against its plan.
    ///
    /// The times in its headers can be set to zero in any file (``MovieHeaderTimes``), so where the
    /// plan leaves them out they are, before the person is asked: the question names only what
    /// couldn't be removed, and a recording the person keeps doesn't hold them.
    ///
    /// Side effects: writes zeros over the header times of the recording where the plan leaves them
    /// out. Called only for an app that asks (``BlockedEntries/asked``).
    ///
    /// - Parameters:
    ///   - url: The recording.
    ///   - plan: Its metadata plan.
    /// - Returns: The recording with its held details, without the plan's timecode; `nil` when it
    ///   can't be read or what it holds can't be named (``MovieMetadataPlan/heldDetails(for:)``).
    private static func held(_ url: URL, _ plan: MovieMetadataPlan) -> Prepared? {
        guard let file = try? MovieFile(url: url) else { return nil }
        let allowlist = plan.allowlist(withTimecode: false)
        var inventory = MovieInventory(reading: file)
        var violations = allowlist.blocking(in: inventory)
        // Privacy rule (AGENTS.md, "Prevention first"): the header times are removed here as in a
        // recording that passes otherwise. A failed write shows in the second reading, and the
        // person is then asked about the date too.
        if !inventory.datedHeaders.isEmpty, !allowlist.allowsHeaderDates {
            try? MovieHeaderTimes.blank(in: url)
            inventory = MovieInventory(reading: file)
            violations = allowlist.blocking(in: inventory)
        }
        guard let details = plan.heldDetails(for: violations) else { return nil }
        var prepared = Prepared(url: url, inventory: inventory, byteCount: file.count, hasPlannedTimecode: false)
        prepared.heldDetails = details
        return prepared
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
        var violations = allowlist.blocking(in: inventory)
        if !violations.isEmpty, violations == inventory.datedHeaders.map(MovieViolation.unexpectedDate) {
            // A failed write shows in the second reading, and the file isn't saved.
            try? MovieHeaderTimes.blank(in: url)
            inventory = MovieInventory(reading: file)
            violations = allowlist.blocking(in: inventory)
        }
        guard violations.isEmpty else { return nil }
        return Prepared(url: url, inventory: inventory, byteCount: file.count, hasPlannedTimecode: hasPlannedTimecode)
    }
}
