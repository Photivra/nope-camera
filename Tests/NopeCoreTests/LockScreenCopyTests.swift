import Foundation
import Testing

@testable import NopeCore

/// A hand-off to the Lock Screen camera that does what a test sets, and can hold a hand-off until
/// the test lets it finish.
@MainActor
final class FakeLockScreenHandOff: LockScreenCopyHandOff {
    /// What a read-back returns.
    enum ReadBack {
        /// The copy last sent.
        case stored
        /// A copy that isn't the one sent.
        case other
        /// Nothing.
        case nothing
        /// An error: the copy can't be read back.
        case fails
    }

    /// The error a failing step throws.
    struct Failure: Error {}

    /// Whether ``send(_:)`` throws.
    var sendFails = false

    /// What ``readBack()`` returns.
    var readBack = ReadBack.stored

    /// Whether the next ``send(_:)`` waits for ``release()``.
    var holdsNextSend = false

    /// Every copy sent, in order.
    private(set) var sent: [NopeSettingsSnapshot] = []

    /// The held hand-off's wait.
    private var held: CheckedContinuation<Void, Never>?

    /// Whether a hand-off is held.
    var isHolding: Bool { held != nil }

    func send(_ snapshot: NopeSettingsSnapshot) async throws {
        if holdsNextSend {
            holdsNextSend = false
            await withCheckedContinuation { held = $0 }
        }
        if sendFails { throw Failure() }
        sent.append(snapshot)
    }

    func readBack() async throws -> NopeSettingsSnapshot? {
        switch readBack {
        case .stored: sent.last
        case .other: NopeSettingsSnapshot(values: Data("another".utf8))
        case .nothing: nil
        case .fails: throw Failure()
        }
    }

    /// Lets the held hand-off go on.
    func release() {
        held?.resume()
        held = nil
    }
}

@MainActor
struct LockScreenCopyTests {
    /// A small copy that fits the limit.
    static let small = NopeSettingsSnapshot(values: Data([1, 2, 3]))

    /// Waits until a condition holds, yielding to the main actor's other work.
    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<1000 where !condition() { await Task.yield() }
    }

    // MARK: - Each outcome

    @Test func aConfirmedHandOffIsCurrent() async {
        let handOff = FakeLockScreenHandOff()
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        #expect(status.state == .current, "before any change in this launch")
        await status.settingsDidChange().value
        #expect(status.state == .current)
        #expect(!status.showsNotice)
        #expect(!status.isChecking)
        #expect(status.announcement == nil, "nothing to say without a notice")
        #expect(handOff.sent == [Self.small])
    }

    @Test func aHandOffThatThrowsIsNotReceived() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        #expect(status.state == .notReceived(.handOffFailed))
        #expect(status.showsNotice)
        #expect(status.state != .current)
    }

    @Test func aCopyThatCantBeMadeIsNotReceived() async {
        let handOff = FakeLockScreenHandOff()
        let status = LockScreenCopyStatus(handOff: handOff) { throw FakeLockScreenHandOff.Failure() }
        await status.settingsDidChange().value
        #expect(status.state == .notReceived(.handOffFailed))
        #expect(handOff.sent.isEmpty)
    }

    @Test func aCopyOverTheLimitIsNeverSent() async {
        let handOff = FakeLockScreenHandOff()
        // Random bytes don't compress: over the limit once encoded.
        var generator = SystemRandomNumberGenerator()
        let large = NopeSettingsSnapshot(
            values: Data((0..<NopeSettingsSnapshot.appContextLimit).map { _ in UInt8.random(in: 0...255, using: &generator) }))
        let status = LockScreenCopyStatus(handOff: handOff) { large }
        await status.settingsDidChange().value
        #expect(status.state == .notReceived(.tooLarge))
        #expect(status.showsNotice)
        #expect(handOff.sent.isEmpty, "nothing is sent, not even in part (decision 43)")
    }

    @Test func aCopyAtTheLimitIsSent() async throws {
        // The JSON encoding adds the key and base64; find the largest payload that still fits.
        // Random bytes don't compress, so the copy's size follows the payload's.
        var generator = SystemRandomNumberGenerator()
        let random = Data((0..<NopeSettingsSnapshot.appContextLimit).map { _ in UInt8.random(in: 0...255, using: &generator) })
        var bytes = random.count
        while try LockScreenSettingsCopy(NopeSettingsSnapshot(values: random.prefix(bytes))).encodedSize()
            > NopeSettingsSnapshot.appContextLimit
        {
            bytes -= 16
        }
        let atLimit = NopeSettingsSnapshot(values: random.prefix(bytes))
        let outcome = await LockScreenCopyOutcome.handOver({ atLimit }, using: FakeLockScreenHandOff())
        #expect(outcome == .confirmed)
    }

    @Test func aReadBackThatDiffersIsNotReceived() async {
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = .other
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        #expect(status.state == .notReceived(.readBackDiffers))
        #expect(status.showsNotice)
    }

    @Test func aReadBackOfNothingIsNotReceived() async {
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = .nothing
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        #expect(status.state == .notReceived(.readBackEmpty))
        #expect(status.showsNotice)
    }

    @Test func aHandOffThatCantBeReadBackShowsNoNotice() async {
        // The R8 fallback: sent without an error, so nothing is said either way.
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = .fails
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        #expect(status.state == .sentUnconfirmed)
        #expect(!status.showsNotice)
        #expect(status.announcement == nil)
    }

    @Test func anUnconfirmedHandOffAfterANoticeRemovesItSilently() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        handOff.sendFails = false
        handOff.readBack = .fails
        await status.settingsDidChange().value
        #expect(status.state == .sentUnconfirmed)
        #expect(status.announcement == nil, "string 113 says it arrived, which isn't known")
    }

    @Test func theSettingsCopyIsWhatIsSent() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setNightMode(true)
        let handOff = FakeLockScreenHandOff()
        let status = LockScreenCopyStatus(settings: settings, handOff: handOff)
        await status.settingsDidChange().value
        #expect(handOff.sent == [try settings.makeSnapshot()])
        #expect(status.state == .current)
    }

    // MARK: - Try Again and the foreground

    @Test func tryAgainConfirmsAndAnnouncesOnce() async throws {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        handOff.sendFails = false
        handOff.holdsNextSend = true
        let retry = try #require(status.tryAgain())
        #expect(status.isTryingAgain, "the button reads Trying… and is disabled")
        #expect(status.tryAgain() == nil, "a second tap does nothing while the first runs")
        await waitUntil { handOff.isHolding }
        #expect(status.showsNotice, "the notice stays while the retry runs")
        handOff.release()
        await retry.value
        #expect(!status.isTryingAgain)
        #expect(status.state == .current)
        #expect(status.announcement?.kind == .received)
        #expect(status.announcement?.sequence == 1)
    }

    @Test func aRetryThatFailsSaysStillNotReceivedOnceEachTime() async throws {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        #expect(status.announcement == nil, "the notice itself is announced by the interface")
        await status.tryAgain()?.value
        #expect(status.state == .notReceived(.handOffFailed))
        #expect(status.announcement == LockScreenCopyStatus.Announcement(kind: .stillNotReceived, sequence: 1))
        // A later change that fails isn't a retry the person made.
        await status.settingsDidChange().value
        #expect(status.announcement?.sequence == 1)
        await status.tryAgain()?.value
        #expect(status.announcement == LockScreenCopyStatus.Announcement(kind: .stillNotReceived, sequence: 2))
    }

    @Test func returningToTheForegroundRetries() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        handOff.sendFails = false
        await status.returnedToForeground().value
        #expect(status.state == .current)
        #expect(status.announcement?.kind == .received)
        #expect(handOff.sent.count == 1)
    }

    @Test func aLaterChangeRetriesToo() async {
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = .nothing
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        handOff.readBack = .stored
        await status.settingsDidChange().value
        #expect(status.state == .current)
    }

    @Test func theStateLastsUntilAHandOffChangesIt() async {
        // Settings reads the state from this object, which outlives the Settings screen: closing
        // and opening Settings again shows the same notice.
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        handOff.sendFails = false
        for _ in 0..<10 { await Task.yield() }
        #expect(status.state == .notReceived(.handOffFailed))
    }

    // MARK: - While a hand-off runs

    @Test func nothingChangesOnScreenWhileAHandOffRuns() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        handOff.holdsNextSend = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        let first = status.settingsDidChange()
        await waitUntil { handOff.isHolding }
        #expect(status.isChecking)
        #expect(status.state == .current, "no notice while a hand-off runs")
        handOff.release()
        await first.value
        #expect(status.state == .notReceived(.handOffFailed))
        // A notice already shown stays as it is while the next hand-off runs.
        handOff.sendFails = false
        handOff.holdsNextSend = true
        let second = status.settingsDidChange()
        await waitUntil { handOff.isHolding }
        #expect(status.showsNotice)
        #expect(!status.isTryingAgain, "a change isn't Try Again")
        handOff.release()
        await second.value
        #expect(!status.showsNotice)
    }

    @Test func onlyTheNewestOfTwoChangesDecides() async {
        let handOff = FakeLockScreenHandOff()
        handOff.holdsNextSend = true
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        let older = status.settingsDidChange()
        await waitUntil { handOff.isHolding }
        // The newer change succeeds while the older one is still running.
        handOff.sendFails = false
        await status.settingsDidChange().value
        #expect(status.state == .current)
        // The older one then fails: replaced, so it changes nothing.
        handOff.sendFails = true
        handOff.release()
        await older.value
        #expect(status.state == .current)
        #expect(!status.isChecking)
    }

    @Test func aRetryReplacedByAChangeStillCountsAsTheRetry() async throws {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        handOff.holdsNextSend = true
        let retry = try #require(status.tryAgain())
        await waitUntil { handOff.isHolding }
        await status.settingsDidChange().value
        #expect(!status.isTryingAgain)
        #expect(status.announcement?.kind == .stillNotReceived)
        handOff.release()
        await retry.value
        #expect(status.announcement?.sequence == 1, "the replaced retry says nothing more")
    }

    // MARK: - The app context's encoding

    @Test func theCopyRoundTripsCompressed() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setNightMode(true)
        let snapshot = try settings.makeSnapshot()
        let encoded = try JSONEncoder().encode(LockScreenSettingsCopy(snapshot))
        let decoded = try JSONDecoder().decode(LockScreenSettingsCopy.self, from: encoded)
        #expect(decoded.snapshot == snapshot)
        #expect(try LockScreenSettingsCopy(snapshot).encodedSize() == encoded.count)
        #expect(encoded.count < (try snapshot.encodedSize()), "compressed")
    }

    @Test func theUncompressedCopyOf100IsStillRead() throws {
        // What 1.0.0 wrote: the snapshot itself.
        let snapshot = NopeSettingsSnapshot(values: Data([1, 2, 3]))
        let decoded = try JSONDecoder().decode(LockScreenSettingsCopy.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded == LockScreenSettingsCopy(snapshot))
    }

    @Test func aCopyThatCantBeDecompressedIsNotRead() {
        #expect(throws: LockScreenSettingsCopy.Unreadable.self) {
            try JSONDecoder().decode(LockScreenSettingsCopy.self, from: Data(#"{"z":"bm9wZQ=="}"#.utf8))
        }
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(LockScreenSettingsCopy.self, from: Data("{}".utf8))
        }
    }

    // MARK: - The Lock Screen camera's side

    @Test func theLockScreenCameraWithNoCopyUsesTheFirstLaunchSettings() {
        let scratch = ScratchDefaults()
        let lockScreen = NopeSettings(defaults: scratch.defaults)
        // Left over from an earlier copy: none of it may stay.
        lockScreen.setSignsPhotos(true)
        lockScreen.setRemovesAllOptionalDetails(false)
        lockScreen.setMetadataItem(.lensMakeAndModel, isIncluded: true)
        lockScreen.setShutterSound(true)
        lockScreen.setNightMode(true)
        #expect(!lockScreen.applyLockScreenCopy(nil))
        #expect(lockScreen.metadata.removesAllOptionalDetails, "every optional detail removed")
        #expect(!lockScreen.signsPhotos, "signing off")
        #expect(!lockScreen.shutterSound)
        #expect(!lockScreen.isNightModeOn)
        let fresh = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.save == fresh.save)
    }

    @Test func anUnreadableCopyGivesTheFirstLaunchSettings() {
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        lockScreen.setSignsPhotos(true)
        #expect(!lockScreen.applyLockScreenCopy(NopeSettingsSnapshot(values: Data("nope".utf8))))
        #expect(!lockScreen.signsPhotos)
    }

    @Test func aReadableCopyIsApplied() throws {
        let app = NopeSettings(defaults: ScratchDefaults().defaults)
        app.setSignsPhotos(true)
        app.setShutterSound(true)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.applyLockScreenCopy(try app.makeSnapshot()))
        #expect(lockScreen.signsPhotos)
        #expect(lockScreen.shutterSound)
    }
}
