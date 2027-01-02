import Foundation
import Observation

/// Hands the Lock Screen camera its copy of the settings, and reads back what it holds
/// (issue #134).
///
/// Stability: stable since 1.2.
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
    /// - Throws: ``LockScreenSettingsCopy/Unreadable`` when the copy is there but damaged or fails
    ///   its checksum, so the Lock Screen camera would use its first-launch settings; any other
    ///   error when the copy can't be read back at all, so the hand-off can't be confirmed.
    func readBack() async throws -> NopeSettingsSnapshot?
}

/// How one hand-off of the settings copy ended (issue #134; docs/plans/1.1.0.md, 3.11).
///
/// Stability: stable since 1.2.
public enum LockScreenCopyOutcome: Equatable, Sendable {
    /// The copy was read back and is what was sent, or, after a hand-off that threw, what would
    /// have been sent: the Lock Screen camera has these settings.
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
    ///   - makeSnapshot: Makes the copy (``NopeSettings/makeLockScreenSnapshot()``).
    ///   - handOff: Sends it and reads it back.
    /// - Returns: How the hand-off ended.
    @MainActor
    public static func handOver(
        _ makeSnapshot: @MainActor () throws -> NopeSettingsSnapshot, using handOff: any LockScreenCopyHandOff
    ) async -> LockScreenCopyOutcome {
        let snapshot: NopeSettingsSnapshot
        do {
            snapshot = try makeSnapshot()
        } catch {
            return await whatTheLockScreenCameraHas(using: handOff, insteadOf: nil, hasACopy: .handOffFailed, hasNone: .noUsableCopy)
        }
        do {
            guard try LockScreenSettingsCopy(snapshot).encodedSize() <= NopeSettingsSnapshot.appContextLimit else {
                return await whatTheLockScreenCameraHas(
                    using: handOff, insteadOf: snapshot, hasACopy: .tooLarge, hasNone: .tooLargeNoUsableCopy)
            }
            try await handOff.send(snapshot)
        } catch {
            return await whatTheLockScreenCameraHas(
                using: handOff, insteadOf: snapshot, hasACopy: .handOffFailed, hasNone: .noUsableCopy)
        }
        let readBack: NopeSettingsSnapshot?
        do {
            readBack = try await handOff.readBack()
        } catch is LockScreenSettingsCopy.Unreadable {
            return .notReceived(.noUsableCopy)
        } catch {
            return .unconfirmed
        }
        guard let readBack else { return .notReceived(.noUsableCopy) }
        return readBack == snapshot ? .confirmed : .notReceived(.readBackDiffers)
    }

    /// After a copy that wasn't sent, too large or thrown by the system: reads back what the Lock
    /// Screen camera has instead, so the notice says "earlier settings" only when it has some, and
    /// nothing at all when it already has this very copy (the settings didn't change since a
    /// hand-off that arrived).
    ///
    /// - Parameters:
    ///   - handOff: Reads the copy back.
    ///   - snapshot: The copy that wasn't sent, or `nil` when it couldn't be made.
    ///   - hasACopy: The cause when it has another copy, or when that can't be read back either.
    ///   - hasNone: The cause when it has no copy or a damaged one.
    /// - Returns: How the hand-off ended.
    @MainActor
    private static func whatTheLockScreenCameraHas(
        using handOff: any LockScreenCopyHandOff, insteadOf snapshot: NopeSettingsSnapshot?,
        hasACopy: LockScreenCopyStatus.Cause, hasNone: LockScreenCopyStatus.Cause
    ) async -> LockScreenCopyOutcome {
        do {
            guard let copy = try await handOff.readBack() else { return .notReceived(hasNone) }
            return copy == snapshot ? .confirmed : .notReceived(hasACopy)
        } catch is LockScreenSettingsCopy.Unreadable {
            return .notReceived(hasNone)
        } catch {
            // Reviewed for issue #236 and kept: a read-back that fails for another reason says
            // nothing about what the Lock Screen camera has. The copy certainly wasn't received
            // (it wasn't sent, or the system threw), so a notice is shown, and it doesn't say
            // "first-launch settings", which only a read-back that found no copy or a damaged one
            // shows. Each cause's own documentation names this case ("or what it has can't be
            // read back"), and `aFailedHandOffThatCantBeReadBackIsHandOffFailed` and
            // `aCopyOverTheLimitWithAnEarlierCopyIsTooLarge` test it.
            return .notReceived(hasACopy)
        }
    }
}

/// Whether the Lock Screen camera has the person's current settings, as far as the app knows
/// (issue #134; docs/plans/1.1.0.md, 3.11; design, release-1.1.md, 9.3).
///
/// Stability: stable since 1.2.
///
/// The Lock Screen camera can't read the App Group, so the app hands it a copy after every
/// change (``settingsDidChange()``), each time the app returns to the foreground
/// (``returnedToForeground()``) and when the person taps Try Again (``tryAgain()``). Each
/// hand-off is read back and compared with what was sent. After one that wasn't received, it
/// tries again by itself after each of the waits the app passes (`automaticRetryDelays`), then
/// stops: iOS can refuse a hand-off for a while and accept the same one later, with no change of
/// the app (seen on an iPhone in the minute after a restart, 2026-12-29; Apple documents no rule
/// for it). Settings shows a notice while
/// ``state`` is ``State/notReceived(_:)``; the notice is drawn from this object and holds no
/// rule of its own.
///
/// - Hand-offs run one at a time. One that is still running when the next one starts is
///   replaced: the next waits for it, then sends the settings as they are, and only the newest
///   decides the state. One replaced before it began sends nothing.
/// - The state changes only when a hand-off has finished, never while it runs, so no notice
///   flashes up on a change (``isChecking``).
/// - A failed or oversized hand-off is never reported as current.
/// - The automatic retries are few and end (AGENTS.md, "Battery": no timer that keeps running).
///   A change, a return to the foreground or Try Again starts them over; a copy over the limit
///   is never retried, as it would be over the limit again.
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
        /// The copy couldn't be made or handed over: the system threw. The Lock Screen camera
        /// still has another, earlier copy, or what it has can't be read back.
        case handOffFailed

        /// The copy is over the system's limit (``NopeSettingsSnapshot/appContextLimit``), so
        /// nothing was sent. The Lock Screen camera still has an earlier copy, or what it has
        /// can't be read back.
        case tooLarge

        /// The copy is over the system's limit, so nothing was sent, and the Lock Screen camera
        /// has no copy it can use: it opens with its first-launch settings.
        case tooLargeNoUsableCopy

        /// The copy read back isn't what was sent.
        case readBackDiffers

        /// The Lock Screen camera has no copy it can use: nothing was read back, or the copy read
        /// back is damaged or fails its checksum, after a hand-off or one that threw. It opens with
        /// its first-launch settings (``NopeSettings/applyLockScreenCopy(_:)``).
        case noUsableCopy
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

        /// Creates an announcement.
        ///
        /// - Parameters:
        ///   - kind: What to say.
        ///   - sequence: The announcement's count.
        init(kind: Kind, sequence: Int) {
            self.kind = kind
            self.sequence = sequence
        }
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

    /// The hand-off started last, which the next one waits for: hand-offs run one at a time, so
    /// an older copy can never be sent, or arrive, after a newer one was read back.
    private var newest: Task<Void, Never>?

    /// The wait before each automatic retry, in order; empty for none.
    private let automaticRetryDelays: [Duration]

    /// Waits before an automatic retry; throws when the wait is canceled.
    private let sleep: @Sendable (Duration) async throws -> Void

    /// How many automatic retries were scheduled since the last hand-off that wasn't one.
    private var automaticRetriesScheduled = 0

    /// The wait for the next automatic retry, canceled when any hand-off starts.
    private var automaticRetry: Task<Void, Never>?

    /// Creates the status for a settings object.
    ///
    /// - Parameters:
    ///   - settings: The settings to copy.
    ///   - handOff: Sends the copy and reads it back.
    ///   - automaticRetryDelays: The wait before each automatic retry after a hand-off that wasn't
    ///     received, in order; empty, the package's own value, for none.
    public convenience init(
        settings: NopeSettings, handOff: any LockScreenCopyHandOff, automaticRetryDelays: [Duration] = []
    ) {
        self.init(handOff: handOff, automaticRetryDelays: automaticRetryDelays) { try settings.makeLockScreenSnapshot() }
    }

    /// Creates the status.
    ///
    /// - Parameters:
    ///   - handOff: Sends the copy and reads it back.
    ///   - automaticRetryDelays: The wait before each automatic retry after a hand-off that wasn't
    ///     received, in order; empty, the package's own value, for none.
    ///   - makeSnapshot: Makes the copy to hand over.
    public convenience init(
        handOff: any LockScreenCopyHandOff, automaticRetryDelays: [Duration] = [],
        makeSnapshot: @escaping @MainActor () throws -> NopeSettingsSnapshot
    ) {
        self.init(
            handOff: handOff, automaticRetryDelays: automaticRetryDelays, sleep: { try await Task.sleep(for: $0) },
            makeSnapshot: makeSnapshot)
    }

    /// Creates the status with its own way to wait, for tests.
    ///
    /// - Parameters:
    ///   - handOff: Sends the copy and reads it back.
    ///   - automaticRetryDelays: The wait before each automatic retry, in order; empty for none.
    ///   - sleep: Waits that long, and throws when the wait is canceled.
    ///   - makeSnapshot: Makes the copy to hand over.
    init(
        handOff: any LockScreenCopyHandOff, automaticRetryDelays: [Duration],
        sleep: @escaping @Sendable (Duration) async throws -> Void,
        makeSnapshot: @escaping @MainActor () throws -> NopeSettingsSnapshot
    ) {
        self.handOff = handOff
        self.automaticRetryDelays = automaticRetryDelays
        self.sleep = sleep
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

    /// Starts a hand-off that replaces any still running, and any wait for an automatic retry.
    ///
    /// - Parameters:
    ///   - isRetry: Whether the person asked for it with Try Again.
    ///   - isAutomatic: Whether it is an automatic retry. Any other hand-off starts the automatic
    ///     retries over.
    /// - Returns: The hand-off's task.
    @discardableResult
    private func start(isRetry: Bool, isAutomatic: Bool = false) -> Task<Void, Never> {
        automaticRetry?.cancel()
        automaticRetry = nil
        if !isAutomatic { automaticRetriesScheduled = 0 }
        generation += 1
        let current = generation
        isChecking = true
        if isRetry { isTryingAgain = true }
        let previous = newest
        let task = Task {
            // One at a time, in order. Two hand-offs running together could reach the system out
            // of order: the newer copy read back and confirmed, then replaced by the older one.
            await previous?.value
            // Replaced while it waited: the newest hand-off sends the settings as they are now.
            guard current == generation else { return }
            let outcome = await LockScreenCopyOutcome.handOver(makeSnapshot, using: handOff)
            finish(outcome, generation: current)
        }
        newest = task
        return task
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
            scheduleAutomaticRetry(after: cause)
        }
    }

    /// After a hand-off that wasn't received: waits, then hands the copy over again, while
    /// automatic retries are left. The retry says nothing if it fails too; the notice stays.
    ///
    /// - Parameter cause: Why the copy wasn't received. A copy over the limit isn't retried.
    private func scheduleAutomaticRetry(after cause: Cause) {
        guard cause != .tooLarge, cause != .tooLargeNoUsableCopy else { return }
        guard automaticRetriesScheduled < automaticRetryDelays.count else { return }
        let delay = automaticRetryDelays[automaticRetriesScheduled]
        automaticRetriesScheduled += 1
        let current = generation
        automaticRetry = Task { [sleep] in
            do { try await sleep(delay) } catch { return }
            // A hand-off that started during the wait decides instead, also when the wait didn't
            // notice it was canceled.
            guard current == generation else { return }
            start(isRetry: false, isAutomatic: true)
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
        for key in storedSettingsKeys() {
            store.removeValue(forKey: key)
        }
        reload()
        return false
    }
}

/// The settings copy as the Lock Screen camera's `appContext` holds it: the snapshot's values
/// compressed with zlib (Foundation, `NSData.compressed(using:)`), with their length and a
/// checksum, so the full copy stays under Apple's four KB with room to spare (issue #134): at most
/// 3,584 bytes, which a test checks with every setting at its longest value.
///
/// Stability: stable since 1.2.
///
/// Foundation's zlib form is a bare deflate stream with no checksum of its own, and a damaged
/// stream can still decompress to a property list with other values. So the copy carries the
/// length and a checksum of the values, and one that doesn't match is unreadable: the Lock Screen
/// camera then uses its first-launch settings (``NopeSettings/applyLockScreenCopy(_:)``), never
/// values nobody chose. The checksum finds damage; it is not a signature.
///
/// It reads the uncompressed form of 1.0.0 too (a ``NopeSettingsSnapshot`` encoded as is), so after
/// an update the Lock Screen camera keeps the copy it had until the app hands it a new one. The
/// two forms share no key: a copy with `CodingKeys.compressed` is the compressed form, and any
/// other is read as 1.0.0's or not at all. 1.0.0's Lock Screen camera finds no key it knows in
/// the compressed form, so it would use its first-launch settings. The copy holds the values of
/// ``NopeSettings/makeLockScreenSnapshot()``: every stored setting, with only the video settings
/// this camera uses.
public struct LockScreenSettingsCopy: Codable, Sendable, Equatable {
    /// The settings it carries.
    public let snapshot: NopeSettingsSnapshot

    /// The encoded keys.
    private enum CodingKeys: String, CodingKey {
        /// The compressed values.
        case compressed = "z"
        /// The length of the values before compression, in bytes.
        case length = "n"
        /// The checksum of the values before compression (``checksum(_:)``).
        case checksum = "c"
    }

    /// The error for compressed values that can't be decompressed, or that don't have the length
    /// and checksum the copy states. The Lock Screen camera then uses its first-launch settings.
    public struct Unreadable: Error {
        /// Creates the error.
        public init() {}
    }

    /// Wraps a snapshot.
    ///
    /// - Parameter snapshot: The settings to carry.
    public init(_ snapshot: NopeSettingsSnapshot) {
        self.snapshot = snapshot
    }

    /// Reads the compressed form, or the uncompressed form of 1.0.0.
    ///
    /// The compressed values are at most ``NopeSettingsSnapshot/appContextLimit`` bytes, as
    /// nothing larger is ever sent; more is refused before it is decompressed, which bounds what
    /// decompression can produce (deflate expands at most about 1,000 times, so about 4 MB).
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: A `DecodingError` when neither form is there, or ``Unreadable`` when the
    ///   compressed values are too large, can't be decompressed, or don't match their length and
    ///   checksum.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let compressed = try container.decodeIfPresent(Data.self, forKey: .compressed) else {
            snapshot = try NopeSettingsSnapshot(from: decoder)
            return
        }
        let length = try container.decode(Int.self, forKey: .length)
        let checksum = try container.decode(Int64.self, forKey: .checksum)
        guard
            compressed.count <= NopeSettingsSnapshot.appContextLimit,
            let values = try? (compressed as NSData).decompressed(using: .zlib) as Data,
            values.count == length, Self.checksum(values) == checksum
        else { throw Unreadable() }
        snapshot = NopeSettingsSnapshot(values: values)
    }

    /// Writes the compressed form.
    ///
    /// - Parameter encoder: The encoder.
    /// - Throws: An error from the compression or the encoder.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(try (snapshot.values as NSData).compressed(using: .zlib) as Data, forKey: .compressed)
        try container.encode(snapshot.values.count, forKey: .length)
        try container.encode(Self.checksum(snapshot.values), forKey: .checksum)
    }

    /// A checksum of the values: 64-bit FNV-1a, as a signed number so every encoder can hold it.
    ///
    /// - Parameter values: The values before compression.
    /// - Returns: The checksum.
    static func checksum(_ values: Data) -> Int64 {
        Int64(bitPattern: values.reduce(0xcbf2_9ce4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01b3 })
    }

    /// The size once encoded as JSON, the larger of the two encodings an `appContext` may use,
    /// in bytes: the compressed values, their length and checksum, as they are sent. Compare it
    /// with ``NopeSettingsSnapshot/appContextLimit``.
    ///
    /// - Returns: The size in bytes.
    /// - Throws: An `EncodingError` if the copy can't be encoded.
    public func encodedSize() throws -> Int {
        try JSONEncoder().encode(self).count
    }
}
