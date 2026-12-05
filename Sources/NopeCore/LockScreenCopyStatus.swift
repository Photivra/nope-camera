import Foundation
import Observation

/// Hands the Lock Screen camera its copy of the settings, and reads back what it holds
/// (issue #134).
///
/// The app's implementation writes and reads the `appContext` of its `CameraCaptureIntent`
/// (App Intents, iOS 18), which the Lock Screen camera reads when it opens; Debug builds can
/// replace it for the UI tests (`-NopeSimulatedHandOff`). Tests use a fake.
@MainActor
public protocol LockScreenCopyHandOff {
    /// Hands the copy over, replacing the one the Lock Screen camera had.
    ///
    /// - Parameter snapshot: The copy, already checked against
    ///   ``NopeSettingsSnapshot/appContextLimit`` in its ``LockScreenSettingsCopy`` encoding.
    /// - Throws: Any error from the system; the Lock Screen camera then keeps the copy it had.
    func send(_ snapshot: NopeSettingsSnapshot) async throws

    /// Reads back the copy the Lock Screen camera would open with.
    ///
    /// - Returns: The copy, or `nil` when there is none.
    /// - Throws: When the copy can't be read back at all, so the hand-off can't be confirmed.
    func readBack() async throws -> NopeSettingsSnapshot?
}

/// How one hand-off of the settings copy ended (issue #134; docs/plans/1.1.0.md, 3.11).
public enum LockScreenCopyOutcome: Equatable, Sendable {
    /// The copy was read back and is what was sent.
    case confirmed

    /// The copy was sent without an error, but it can't be read back, so nothing is known
    /// about whether it arrived. Settings shows nothing for it: a notice would follow every
    /// change, and "hasn't received" is said only when a read-back showed it (design,
    /// release-1.1.md, 9.3 and 40).
    case unconfirmed

    /// The Lock Screen camera doesn't have this copy.
    case notReceived(LockScreenCopyStatus.Cause)

    /// Makes a copy of the settings, checks its size, hands it over and reads it back.
    ///
    /// A copy over ``NopeSettingsSnapshot/appContextLimit`` is never sent, not even in part
    /// (the plan's decision 43): a partial copy is another out-of-date copy.
    ///
    /// - Parameters:
    ///   - makeSnapshot: Makes the copy (``NopeSettings/makeSnapshot()``).
    ///   - handOff: Sends it and reads it back.
    /// - Returns: How the hand-off ended.
    @MainActor
    public static func handOver(
        _ makeSnapshot: @MainActor () throws -> NopeSettingsSnapshot, using handOff: any LockScreenCopyHandOff
    ) async -> LockScreenCopyOutcome {
        let snapshot: NopeSettingsSnapshot
        do {
            snapshot = try makeSnapshot()
            guard try LockScreenSettingsCopy(snapshot).encodedSize() <= NopeSettingsSnapshot.appContextLimit else {
                return .notReceived(.tooLarge)
            }
            try await handOff.send(snapshot)
        } catch {
            return .notReceived(.handOffFailed)
        }
        let readBack: NopeSettingsSnapshot?
        do {
            readBack = try await handOff.readBack()
        } catch {
            return .unconfirmed
        }
        guard let readBack else { return .notReceived(.readBackEmpty) }
        return readBack == snapshot ? .confirmed : .notReceived(.readBackDiffers)
    }
}

/// Whether the Lock Screen camera has the person's current settings, as far as the app knows
/// (issue #134; docs/plans/1.1.0.md, 3.11; design, release-1.1.md, 9.3).
///
/// The Lock Screen camera can't read the App Group, so the app hands it a copy after every
/// change (``settingsDidChange()``), each time the app returns to the foreground
/// (``returnedToForeground()``) and when the person taps Try Again (``tryAgain()``). Each
/// hand-off is read back and compared with what was sent. Settings shows a notice while
/// ``state`` is ``State/notReceived(_:)``; the notice is drawn from this object and holds no
/// rule of its own.
///
/// - A hand-off that is still running when the next one starts is replaced: only the newest
///   decides the state.
/// - The state changes only when a hand-off has finished, never while it runs, so no notice
///   flashes up on a change (``isChecking``).
/// - A failed or oversized hand-off is never reported as current.
///
/// ```swift
/// let status = LockScreenCopyStatus(settings: settings, handOff: handOff)
/// status.settingsDidChange()
/// ```
@MainActor
@Observable
public final class LockScreenCopyStatus {
    /// Why the Lock Screen camera doesn't have the current copy.
    public enum Cause: Equatable, Sendable {
        /// The copy couldn't be made or handed over: the system threw.
        case handOffFailed

        /// The copy is over the system's limit (``NopeSettingsSnapshot/appContextLimit``), so
        /// nothing was sent.
        case tooLarge

        /// The copy read back isn't what was sent.
        case readBackDiffers

        /// Nothing was read back after the hand-off.
        case readBackEmpty
    }

    /// What Settings shows.
    public enum State: Equatable, Sendable {
        /// The last hand-off was confirmed, or none was made yet in this launch. Settings shows
        /// nothing.
        case current

        /// The last hand-off returned without an error and couldn't be read back
        /// (``LockScreenCopyOutcome/unconfirmed``). Settings shows nothing.
        case sentUnconfirmed

        /// The Lock Screen camera doesn't have the current copy. Settings shows the notice with
        /// Try Again.
        case notReceived(Cause)
    }

    /// Something VoiceOver says once, beyond the notice itself, which the interface announces
    /// when it appears.
    public struct Announcement: Equatable, Sendable {
        /// What to say.
        public enum Kind: Equatable, Sendable {
            /// A hand-off was confirmed while the notice was shown (string 113).
            case received

            /// Try Again ended with the copy still not received (string 193).
            case stillNotReceived
        }

        /// What to say.
        public let kind: Kind

        /// Counts announcements, so the same kind twice in a row is still a change.
        public let sequence: Int
    }

    /// What Settings shows.
    public private(set) var state: State = .current

    /// Whether a hand-off or its read-back is running. Nothing on screen changes for it.
    public private(set) var isChecking = false

    /// Whether a hand-off started by Try Again is running: the button reads "Trying…" and is
    /// disabled.
    public private(set) var isTryingAgain = false

    /// The last announcement, or `nil` before the first.
    public private(set) var announcement: Announcement?

    /// Whether Settings shows the notice.
    public var showsNotice: Bool {
        if case .notReceived = state { return true }
        return false
    }

    /// Makes the copy to hand over.
    private let makeSnapshot: @MainActor () throws -> NopeSettingsSnapshot

    /// Hands it over and reads it back.
    private let handOff: any LockScreenCopyHandOff

    /// Counts hand-offs, so a result from one that was replaced is ignored.
    private var generation = 0

    /// Creates the status for a settings object.
    ///
    /// - Parameters:
    ///   - settings: The settings to copy.
    ///   - handOff: Sends the copy and reads it back.
    public convenience init(settings: NopeSettings, handOff: any LockScreenCopyHandOff) {
        self.init(handOff: handOff) { try settings.makeSnapshot() }
    }

    /// Creates the status.
    ///
    /// - Parameters:
    ///   - handOff: Sends the copy and reads it back.
    ///   - makeSnapshot: Makes the copy to hand over.
    public init(handOff: any LockScreenCopyHandOff, makeSnapshot: @escaping @MainActor () throws -> NopeSettingsSnapshot) {
        self.handOff = handOff
        self.makeSnapshot = makeSnapshot
    }

    /// Hands the copy over after a settings change, in the app or in a control.
    ///
    /// - Returns: The hand-off's task, which tests can wait for.
    @discardableResult
    public func settingsDidChange() -> Task<Void, Never> {
        start(isRetry: false)
    }

    /// Hands the copy over again when the app returns to the foreground: a retry while the notice
    /// shows, and the confirmation of a change a Control Center control handed over itself.
    ///
    /// - Returns: The hand-off's task.
    @discardableResult
    public func returnedToForeground() -> Task<Void, Never> {
        start(isRetry: false)
    }

    /// Try Again: hands the copy over again. Ignored while a Try Again is already running.
    ///
    /// - Returns: The hand-off's task, or `nil` when one is already running.
    @discardableResult
    public func tryAgain() -> Task<Void, Never>? {
        guard !isTryingAgain else { return nil }
        return start(isRetry: true)
    }

    /// Starts a hand-off that replaces any still running.
    ///
    /// - Parameter isRetry: Whether the person asked for it with Try Again.
    /// - Returns: The hand-off's task.
    private func start(isRetry: Bool) -> Task<Void, Never> {
        generation += 1
        let current = generation
        isChecking = true
        if isRetry { isTryingAgain = true }
        return Task {
            let outcome = await LockScreenCopyOutcome.handOver(makeSnapshot, using: handOff)
            finish(outcome, generation: current)
        }
    }

    /// Sets the state from the newest hand-off's outcome, and what VoiceOver says about it.
    ///
    /// - Parameters:
    ///   - outcome: How the hand-off ended.
    ///   - generation: Which hand-off it was; an older one than the newest changes nothing.
    private func finish(_ outcome: LockScreenCopyOutcome, generation: Int) {
        guard generation == self.generation else { return }
        let wasShowingNotice = showsNotice
        let wasTryingAgain = isTryingAgain
        isChecking = false
        isTryingAgain = false
        switch outcome {
        case .confirmed:
            state = .current
            if wasShowingNotice { announce(.received) }
        case .unconfirmed:
            state = .sentUnconfirmed
        case .notReceived(let cause):
            state = .notReceived(cause)
            if wasTryingAgain { announce(.stillNotReceived) }
        }
    }

    /// Records an announcement for the interface to post.
    ///
    /// - Parameter kind: What to say.
    private func announce(_ kind: Announcement.Kind) {
        announcement = Announcement(kind: kind, sequence: (announcement?.sequence ?? 0) + 1)
    }
}

extension NopeSettings {
    /// Applies the copy the Lock Screen camera was handed, or its first-launch settings when it
    /// has none or the copy can't be read: every optional detail removed and signing off, as
    /// on a new install (design, release-1.1.md, 9.2).
    ///
    /// Only the Lock Screen camera calls this, on its own store, which the system erases when it
    /// closes. Fail closed (AGENTS.md): a copy that can't be read never leaves an older one's
    /// values in place.
    ///
    /// - Parameter snapshot: The copy from the `appContext`, or `nil` when there is none.
    /// - Returns: `true` when the copy was applied, `false` when the first-launch settings were.
    @discardableResult
    public func applyLockScreenCopy(_ snapshot: NopeSettingsSnapshot?) -> Bool {
        if let snapshot, apply(snapshot) { return true }
        for key in defaults.dictionaryRepresentation().keys where SharedSettingsStore.isSettingsKey(key) {
            defaults.removeObject(forKey: key)
        }
        reload()
        return false
    }
}

/// The settings copy as the Lock Screen camera's `appContext` holds it: the snapshot's values
/// compressed with zlib (Foundation, `NSData.compressed(using:)`), so the full copy stays well
/// under half of Apple's four KB (issue #134). Uncompressed, every setting at its longest value
/// was about 2.5 KB once encoded, over the half the size test allows.
///
/// It reads the uncompressed form of 1.0.0 too (a ``NopeSettingsSnapshot`` encoded as is), so after
/// an update the Lock Screen camera keeps the copy it had until the app hands it a new one. What
/// it holds is unchanged: the same values as ``NopeSettings/makeSnapshot()``.
public struct LockScreenSettingsCopy: Codable, Sendable, Equatable {
    /// The settings it carries.
    public let snapshot: NopeSettingsSnapshot

    /// The encoded keys.
    private enum CodingKeys: String, CodingKey {
        /// The compressed values.
        case compressed = "z"
    }

    /// The error for compressed values that can't be decompressed.
    struct Unreadable: Error {}

    /// Wraps a snapshot.
    ///
    /// - Parameter snapshot: The settings to carry.
    public init(_ snapshot: NopeSettingsSnapshot) {
        self.snapshot = snapshot
    }

    /// Reads the compressed form, or the uncompressed form of 1.0.0.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: A `DecodingError` when neither form is there, or ``Unreadable`` when the
    ///   compressed values can't be decompressed.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let compressed = try container.decodeIfPresent(Data.self, forKey: .compressed) else {
            snapshot = try NopeSettingsSnapshot(from: decoder)
            return
        }
        guard let values = try? (compressed as NSData).decompressed(using: .zlib) as Data else { throw Unreadable() }
        snapshot = NopeSettingsSnapshot(values: values)
    }

    /// Writes the compressed form.
    ///
    /// - Parameter encoder: The encoder.
    /// - Throws: An error from the compression or the encoder.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(try (snapshot.values as NSData).compressed(using: .zlib) as Data, forKey: .compressed)
    }

    /// The size once encoded as JSON, the larger of the two encodings an `appContext` may use,
    /// in bytes. Compare it with ``NopeSettingsSnapshot/appContextLimit``.
    ///
    /// - Returns: The size in bytes.
    /// - Throws: An `EncodingError` if the copy can't be encoded.
    public func encodedSize() throws -> Int {
        try JSONEncoder().encode(self).count
    }
}
