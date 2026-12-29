import Foundation
import Testing

@testable import NopeCore

/// A hand-off to the Lock Screen camera that does what a test sets, and can hold a hand-off until
/// the test lets it finish.
@MainActor
final class FakeLockScreenHandOff: LockScreenCopyHandOff {
    /// What a read-back returns.
    enum ReadBack {
        /// The copy last sent, or ``earlier`` before the first.
        case stored
        /// A copy that isn't the one sent.
        case other
        /// Nothing.
        case nothing
        /// An error: the copy can't be read back.
        case fails
        /// A copy that is there but damaged (``LockScreenSettingsCopy/Unreadable``).
        case damaged
    }

    /// The error a failing step throws.
    struct Failure: Error {}

    /// Whether ``send(_:)`` throws.
    var sendFails = false

    /// What ``readBack()`` returns.
    var readBack = ReadBack.stored

    /// The copy the Lock Screen camera has before the first hand-off; `nil` for none.
    var earlier: NopeSettingsSnapshot? = NopeSettingsSnapshot(values: Data("earlier".utf8))

    /// Whether the next ``send(_:)`` waits for ``release()``.
    var holdsNextSend = false

    /// Every copy sent, in order.
    private(set) var sent: [NopeSettingsSnapshot] = []

    /// How many times ``send(_:)`` was called, whether it threw or not.
    private(set) var attempts = 0

    /// The held hand-off's wait.
    private var held: CheckedContinuation<Void, Never>?

    /// Whether a hand-off is held.
    var isHolding: Bool { held != nil }

    /// How many hand-offs are inside ``send(_:)`` or ``readBack()`` now.
    private var running = 0

    /// The most hand-offs that were ever under way together.
    private(set) var mostRunningTogether = 0

    func send(_ snapshot: NopeSettingsSnapshot) async throws {
        attempts += 1
        running += 1
        mostRunningTogether = max(mostRunningTogether, running)
        defer { running -= 1 }
        // Whether it fails is settled when the hand-off starts, as the system's would be.
        let fails = sendFails
        if holdsNextSend {
            holdsNextSend = false
            await withCheckedContinuation { held = $0 }
        }
        if fails { throw Failure() }
        sent.append(snapshot)
    }

    func readBack() async throws -> NopeSettingsSnapshot? {
        switch readBack {
        case .stored: return sent.last ?? earlier
        case .other: return NopeSettingsSnapshot(values: Data("another".utf8))
        case .nothing: return nil
        case .fails: throw Failure()
        case .damaged: throw LockScreenSettingsCopy.Unreadable()
        }
    }

    /// Lets the held hand-off go on.
    func release() {
        held?.resume()
        held = nil
    }
}

/// The wait before an automatic retry, which a test ends by hand.
@MainActor
final class FakeRetryWait {
    /// The error a canceled wait throws.
    struct Canceled: Error {}

    /// Every wait asked for, in order.
    private(set) var delays: [Duration] = []

    /// The waits that haven't ended, oldest first.
    private var waiting: [CheckedContinuation<Void, any Error>] = []

    /// Waits until the test ends this wait. It doesn't notice its task's cancellation, so a test
    /// decides how each wait ends.
    func sleep(_ delay: Duration) async throws {
        delays.append(delay)
        try await withCheckedThrowingContinuation { waiting.append($0) }
    }

    /// Ends the oldest wait: the time has passed.
    func finish() {
        waiting.removeFirst().resume()
    }

    /// Ends the oldest wait as a canceled one.
    func cancel() {
        waiting.removeFirst().resume(throwing: Canceled())
    }
}

/// Settings that change between hand-offs.
@MainActor
final class ChangingSettings {
    /// The values a copy made now holds.
    var values = Data([1])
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

    @Test func aReadBackOfNothingIsNoUsableCopy() async {
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = .nothing
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.settingsDidChange().value
        #expect(status.state == .notReceived(.noUsableCopy))
        #expect(status.showsNotice)
    }

    @Test func aDamagedReadBackIsNoUsableCopy() async {
        // The copy fails its checksum: the Lock Screen camera would use its first-launch settings.
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = .damaged
        let outcome = await LockScreenCopyOutcome.handOver({ Self.small }, using: handOff)
        #expect(outcome == .notReceived(.noUsableCopy))
        #expect(handOff.sent == [Self.small])
    }

    @Test func aFailedHandOffWithAnEarlierCopyIsHandOffFailed() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let outcome = await LockScreenCopyOutcome.handOver({ Self.small }, using: handOff)
        #expect(outcome == .notReceived(.handOffFailed))
    }

    @Test func aFailedHandOffWhenTheCopyThereIsTheCurrentOneShowsNoNotice() async {
        // The settings didn't change since a hand-off that arrived, and this one threw: the
        // read-back shows the Lock Screen camera has them, so "hasn't received" would be untrue.
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        handOff.earlier = Self.small
        let status = LockScreenCopyStatus(handOff: handOff) { Self.small }
        await status.returnedToForeground().value
        #expect(status.state == .current)
        #expect(!status.showsNotice)
        #expect(handOff.sent.isEmpty)
    }

    @Test(arguments: [FakeLockScreenHandOff.ReadBack.stored, .nothing, .damaged])
    func aFailedHandOffWithNoUsableCopyIsNoUsableCopy(readBack: FakeLockScreenHandOff.ReadBack) async {
        // Never received one (`stored` with no earlier copy, or nothing), or the copy is damaged.
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        handOff.earlier = nil
        handOff.readBack = readBack
        let outcome = await LockScreenCopyOutcome.handOver({ Self.small }, using: handOff)
        #expect(outcome == .notReceived(.noUsableCopy))
        #expect(handOff.sent.isEmpty)
    }

    @Test func aFailedHandOffThatCantBeReadBackIsHandOffFailed() async {
        // What the Lock Screen camera has isn't known, so the notice doesn't say first-launch.
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        handOff.readBack = .fails
        let outcome = await LockScreenCopyOutcome.handOver({ Self.small }, using: handOff)
        #expect(outcome == .notReceived(.handOffFailed))
    }

    @Test(arguments: [FakeLockScreenHandOff.ReadBack.stored, .fails])
    func aCopyOverTheLimitWithAnEarlierCopyIsTooLarge(readBack: FakeLockScreenHandOff.ReadBack) async {
        // An earlier copy, or what the Lock Screen camera has can't be read back: 112 as written.
        let handOff = FakeLockScreenHandOff()
        handOff.readBack = readBack
        let outcome = await LockScreenCopyOutcome.handOver({ Self.overTheLimit }, using: handOff)
        #expect(outcome == .notReceived(.tooLarge))
        #expect(handOff.sent.isEmpty)
    }

    @Test(arguments: [FakeLockScreenHandOff.ReadBack.stored, .nothing, .damaged])
    func aCopyOverTheLimitWithNoUsableCopyIsTooLargeNoUsableCopy(readBack: FakeLockScreenHandOff.ReadBack) async {
        let handOff = FakeLockScreenHandOff()
        handOff.earlier = nil
        handOff.readBack = readBack
        let outcome = await LockScreenCopyOutcome.handOver({ Self.overTheLimit }, using: handOff)
        #expect(outcome == .notReceived(.tooLargeNoUsableCopy))
        #expect(handOff.sent.isEmpty)
    }

    /// Random bytes past the limit, so the compressed copy is over it too.
    static let overTheLimit = NopeSettingsSnapshot(
        values: Data((0..<NopeSettingsSnapshot.appContextLimit * 2).map { _ in UInt8.random(in: 0...255) }))

    @Test func aCopyThatCantBeMadeWithNoCopyThereIsNoUsableCopy() async {
        let handOff = FakeLockScreenHandOff()
        handOff.earlier = nil
        let outcome = await LockScreenCopyOutcome.handOver({ throw FakeLockScreenHandOff.Failure() }, using: handOff)
        #expect(outcome == .notReceived(.noUsableCopy))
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
        #expect(handOff.sent == [try settings.makeLockScreenSnapshot()])
        #expect(status.state == .current)
    }

    /// Changes the video settings, one of them a name the Lock Screen camera has no use for.
    ///
    /// - Parameter settings: The settings.
    private static func changeVideo(_ settings: NopeSettings) {
        var video = settings.video
        video.recordsSound.toggle()
        video.clipScene = "Scene"
        settings.setVideo(video)
        settings.setCameraMode(.video)
        settings.setCameraModeOffer(.videoOnly)
    }

    @Test func theCopyHoldsOnlyTheVideoSettingsTheLockScreenCameraUses() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setNightMode(true)
        Self.changeVideo(settings)
        let all = try FactorySettingsValuesTests.keys(of: settings.makeSnapshot())
        let copy = try FactorySettingsValuesTests.keys(of: settings.makeLockScreenSnapshot())
        #expect(copy == all && copy.isSuperset(of: [NopeSettings.Key.video, NopeSettings.Key.cameraMode]))
        let values = try #require(
            PropertyListSerialization.propertyList(from: settings.makeLockScreenSnapshot().values, format: nil) as? [String: Any])
        let video = try #require(values[NopeSettings.Key.video] as? Data)
        let names = try #require(JSONSerialization.jsonObject(with: video) as? [String: Any]).keys
        #expect(Array(names) == ["recordsSound"], "only what differs from the factory settings, and no scene")
    }

    /// Settings that differ only in what the Lock Screen camera doesn't use leave no video settings in
    /// the copy.
    @Test func theCopyLeavesOutVideoSettingsItHasNoUseFor() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        var video = settings.video
        video.driveID = "drive"
        video.clipCamera = "A"
        video.clipReel = 2
        video.clipScene = "Scene"
        video.viewfinderLook = .ownTable
        video.alsoSavesUnmodified = true
        settings.setVideo(video)
        #expect(try !FactorySettingsValuesTests.keys(of: settings.makeLockScreenSnapshot()).contains(NopeSettings.Key.video))
        #expect(try FactorySettingsValuesTests.keys(of: settings.makeSnapshot()).contains(NopeSettings.Key.video))
    }

    @Test func onlyAVideoSettingTheLockScreenCameraUsesChangesItsCopy() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setVideo(settings.video)
        settings.setNightMode(true)
        let handOff = FakeLockScreenHandOff()
        let status = LockScreenCopyStatus(settings: settings, handOff: handOff)
        await status.settingsDidChange().value
        #expect(status.state == .current)
        let first = try #require(handOff.sent.last)
        var video = settings.video
        video.clipScene = "Scene"
        settings.setVideo(video)
        // The values, not the bytes: a property list keeps its keys in no fixed order.
        let values = { (snapshot: NopeSettingsSnapshot) in
            try #require(PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? NSDictionary)
        }
        let sent = try values(first), unchanged = try values(settings.makeLockScreenSnapshot())
        #expect(sent == unchanged, "the Lock Screen camera has the current copy")
        video.recordsSound.toggle()
        settings.setVideo(video)
        let changed = try values(settings.makeLockScreenSnapshot())
        #expect(sent != changed)
        await status.settingsDidChange().value
        #expect(status.state == .current)
        let last = try values(#require(handOff.sent.last))
        #expect(last == changed)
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
        // The older change's hand-off will fail, and is still running when the newer one starts.
        let older = status.settingsDidChange()
        await waitUntil { handOff.isHolding }
        handOff.sendFails = false
        let newer = status.settingsDidChange()
        for _ in 0..<10 { await Task.yield() }
        #expect(handOff.sent.isEmpty, "the newer hand-off waits for the older one")
        #expect(status.state == .current, "nothing changes while they run")
        handOff.release()
        await older.value
        #expect(status.state == .current, "the older one failed, but it was replaced: no notice")
        await newer.value
        #expect(status.state == .current)
        #expect(!status.isChecking)
        #expect(handOff.sent == [Self.small])
    }

    @Test func handOffsRunOneAtATimeAndTheNewestSendsTheSettingsAsTheyAre() async {
        // Two hand-offs under way together could reach the system out of order: the newer copy
        // read back and confirmed, then replaced by the older one, with no notice.
        let handOff = FakeLockScreenHandOff()
        handOff.holdsNextSend = true
        let settings = ChangingSettings()
        let status = LockScreenCopyStatus(handOff: handOff) { NopeSettingsSnapshot(values: settings.values) }
        let first = status.settingsDidChange()
        await waitUntil { handOff.isHolding }
        settings.values = Data([2])
        let second = status.settingsDidChange()
        settings.values = Data([3])
        let third = status.settingsDidChange()
        for _ in 0..<10 { await Task.yield() }
        #expect(handOff.sent.isEmpty)
        handOff.release()
        await first.value
        await second.value
        await third.value
        #expect(
            handOff.sent == [NopeSettingsSnapshot(values: Data([1])), NopeSettingsSnapshot(values: Data([3]))],
            "the second was replaced before it began and sent nothing; the newest copy is the last one sent")
        #expect(handOff.mostRunningTogether == 1)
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
        let change = status.settingsDidChange()
        #expect(status.isTryingAgain, "the button stays as it is until the change's hand-off ends")
        handOff.release()
        await retry.value
        await change.value
        #expect(!status.isTryingAgain)
        #expect(
            status.announcement == LockScreenCopyStatus.Announcement(kind: .stillNotReceived, sequence: 1),
            "said once, by the change's hand-off; the replaced retry says nothing")
    }

    // MARK: - The app context's encoding

    // MARK: - Automatic retries

    /// Lets the main actor's waiting work run, for a check that nothing more happens.
    private func settle() async {
        for _ in 0..<100 { await Task.yield() }
    }

    /// A status whose waits before automatic retries the test ends.
    private func retryingStatus(
        _ handOff: FakeLockScreenHandOff, _ wait: FakeRetryWait, delays: [Duration] = [.seconds(5), .seconds(20)]
    ) -> LockScreenCopyStatus {
        LockScreenCopyStatus(handOff: handOff, automaticRetryDelays: delays, sleep: { try await wait.sleep($0) }) { Self.small }
    }

    @Test func aRefusedHandOffIsRetriedAfterEachWaitThenNoMore() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let wait = FakeRetryWait()
        let status = retryingStatus(handOff, wait)
        await status.settingsDidChange().value
        await waitUntil { wait.delays.count == 1 }
        #expect(handOff.attempts == 1, "nothing is sent again before the wait ends")
        wait.finish()
        await waitUntil { wait.delays.count == 2 }
        #expect(handOff.attempts == 2)
        wait.finish()
        await waitUntil { handOff.attempts == 3 && !status.isChecking }
        await settle()
        #expect(wait.delays == [.seconds(5), .seconds(20)], "each wait once, in order, then no more")
        #expect(handOff.attempts == 3)
        #expect(status.state == .notReceived(.handOffFailed), "the notice stays")
        #expect(status.announcement == nil, "an automatic retry that fails says nothing")
        #expect(!status.isTryingAgain)
    }

    @Test func anAutomaticRetryThatArrivesRemovesTheNoticeAndSaysSo() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let wait = FakeRetryWait()
        let status = retryingStatus(handOff, wait)
        await status.settingsDidChange().value
        await waitUntil { wait.delays.count == 1 }
        #expect(status.showsNotice)
        handOff.sendFails = false
        wait.finish()
        await waitUntil { status.state == .current }
        await settle()
        #expect(status.state == .current)
        #expect(status.announcement?.kind == .received)
        #expect(wait.delays == [.seconds(5)], "nothing is retried after a hand-off that arrived")
        #expect(handOff.sent == [Self.small])
    }

    @Test(arguments: [true, false])
    func aCopyOverTheLimitIsNotRetried(hasAnEarlierCopy: Bool) async {
        let handOff = FakeLockScreenHandOff()
        if !hasAnEarlierCopy { handOff.earlier = nil }
        var generator = SystemRandomNumberGenerator()
        let large = NopeSettingsSnapshot(
            values: Data((0..<NopeSettingsSnapshot.appContextLimit).map { _ in UInt8.random(in: 0...255, using: &generator) }))
        let wait = FakeRetryWait()
        let status = LockScreenCopyStatus(
            handOff: handOff, automaticRetryDelays: [.seconds(5)], sleep: { try await wait.sleep($0) }
        ) { large }
        await status.settingsDidChange().value
        await settle()
        #expect(status.state == .notReceived(hasAnEarlierCopy ? .tooLarge : .tooLargeNoUsableCopy))
        #expect(wait.delays.isEmpty, "the same copy would be over the limit again")
    }

    @Test func aHandOffDuringTheWaitStartsTheRetriesOverAndTheOldWaitDoesNothing() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let wait = FakeRetryWait()
        let status = retryingStatus(handOff, wait)
        await status.settingsDidChange().value
        await waitUntil { wait.delays.count == 1 }
        await status.returnedToForeground().value
        await waitUntil { wait.delays.count == 2 }
        #expect(wait.delays == [.seconds(5), .seconds(5)], "the first wait again, not the second")
        #expect(handOff.attempts == 2)
        // The replaced wait ends without having noticed that it was canceled.
        wait.finish()
        await settle()
        #expect(handOff.attempts == 2, "only the newest wait retries")
        wait.finish()
        await waitUntil { wait.delays.count == 3 }
        #expect(handOff.attempts == 3)
        #expect(wait.delays == [.seconds(5), .seconds(5), .seconds(20)])
    }

    @Test func aCanceledWaitRetriesNothing() async {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let wait = FakeRetryWait()
        let status = retryingStatus(handOff, wait)
        await status.settingsDidChange().value
        await waitUntil { wait.delays.count == 1 }
        wait.cancel()
        await settle()
        #expect(handOff.attempts == 1)
        #expect(status.state == .notReceived(.handOffFailed))
    }

    @Test func theAppsWaitsUseTheClock() async throws {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let status = LockScreenCopyStatus(handOff: handOff, automaticRetryDelays: [.milliseconds(20)]) { Self.small }
        await status.settingsDidChange().value
        #expect(status.showsNotice)
        handOff.sendFails = false
        // At most 10 seconds, so that a crowded test run doesn't fail it; it ends as soon as the
        // retry arrived.
        for _ in 0..<1000 where status.state != .current { try await Task.sleep(for: .milliseconds(10)) }
        #expect(status.state == .current)
        #expect(handOff.attempts == 2)
    }

    @Test func aSettingsObjectsStatusRetriesToo() async throws {
        let handOff = FakeLockScreenHandOff()
        handOff.sendFails = true
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let status = LockScreenCopyStatus(settings: settings, handOff: handOff, automaticRetryDelays: [.milliseconds(20)])
        await status.settingsDidChange().value
        handOff.sendFails = false
        for _ in 0..<1000 where status.state != .current { try await Task.sleep(for: .milliseconds(10)) }
        #expect(status.state == .current)
    }

    @Test func theCopyRoundTripsCompressed() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setNightMode(true)
        let snapshot = try settings.makeSnapshot()
        let encoded = try JSONEncoder().encode(LockScreenSettingsCopy(snapshot))
        let decoded = try JSONDecoder().decode(LockScreenSettingsCopy.self, from: encoded)
        #expect(decoded.snapshot == snapshot)
        #expect(try LockScreenSettingsCopy(snapshot).encodedSize() == encoded.count)
    }

    @Test func theUncompressedCopyOf100IsStillRead() throws {
        // What 1.0.0 wrote: the snapshot itself.
        let snapshot = NopeSettingsSnapshot(values: Data([1, 2, 3]))
        let decoded = try JSONDecoder().decode(LockScreenSettingsCopy.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded == LockScreenSettingsCopy(snapshot))
    }

    /// The compressed form as JSON, with a length and checksum that a test may get wrong.
    private func encodedCopy(compressed: Data, length: Int, checksum: Int64) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["z": compressed.base64EncodedString(), "n": length, "c": checksum])
    }

    /// The values compressed as the copy compresses them.
    private func compress(_ values: Data) throws -> Data {
        try (values as NSData).compressed(using: .zlib) as Data
    }

    @Test func aCopyThatCantBeDecompressedIsNotRead() throws {
        #expect(throws: LockScreenSettingsCopy.Unreadable.self) {
            try JSONDecoder().decode(LockScreenSettingsCopy.self, from: Data(#"{"z":"bm9wZQ==","n":4,"c":0}"#.utf8))
        }
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(LockScreenSettingsCopy.self, from: Data("{}".utf8))
        }
        // The compressed form without its length and checksum is not read as either form.
        let values = Data([1, 2, 3])
        let withoutChecksum = try JSONSerialization.data(withJSONObject: ["z": try compress(values).base64EncodedString()])
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(LockScreenSettingsCopy.self, from: withoutChecksum)
        }
        // With both forms' keys it is the compressed form, never 1.0.0's.
        let both = try JSONSerialization.data(withJSONObject: [
            "z": try compress(values).base64EncodedString(), "n": 3, "c": LockScreenSettingsCopy.checksum(values),
            "values": Data([9]).base64EncodedString(),
        ])
        #expect(try JSONDecoder().decode(LockScreenSettingsCopy.self, from: both).snapshot.values == values)
    }

    @Test func aCopyThatDoesNotMatchItsLengthOrChecksumIsNotRead() throws {
        let values = Data("the values".utf8)
        let compressed = try compress(values)
        let checksum = LockScreenSettingsCopy.checksum(values)
        let good = try encodedCopy(compressed: compressed, length: values.count, checksum: checksum)
        #expect(try JSONDecoder().decode(LockScreenSettingsCopy.self, from: good).snapshot.values == values)
        for wrong in [
            try encodedCopy(compressed: compressed, length: values.count + 1, checksum: checksum),
            try encodedCopy(compressed: compressed, length: values.count, checksum: checksum ^ 1),
            // Other values of the same length.
            try encodedCopy(compressed: try compress(Data("the valuez".utf8)), length: values.count, checksum: checksum),
        ] {
            #expect(throws: LockScreenSettingsCopy.Unreadable.self) {
                try JSONDecoder().decode(LockScreenSettingsCopy.self, from: wrong)
            }
        }
    }

    @Test func aDamagedOrCutOffCopyIsNeverReadAsOtherSettings() throws {
        // Foundation's zlib form has no checksum of its own: without the copy's, most single
        // damaged bits still decompress, to a property list with other values.
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setNightMode(true)
        settings.setSignsPhotos(true)
        let snapshot = try settings.makeSnapshot()
        let compressed = try compress(snapshot.values)
        let checksum = LockScreenSettingsCopy.checksum(snapshot.values)
        var readAsSent = 0
        for index in compressed.indices {
            for bit in 0..<8 {
                var damaged = compressed
                damaged[index] ^= UInt8(1 << bit)
                let encoded = try encodedCopy(compressed: damaged, length: snapshot.values.count, checksum: checksum)
                if let read = try? JSONDecoder().decode(LockScreenSettingsCopy.self, from: encoded) {
                    #expect(read.snapshot == snapshot, "bit \(bit) of byte \(index)")
                    readAsSent += 1
                }
            }
        }
        // A bit the stream doesn't use may leave the values as sent; nearly all are refused.
        #expect(readAsSent < compressed.count)
        for count in 0..<compressed.count {
            let encoded = try encodedCopy(compressed: compressed.prefix(count), length: snapshot.values.count, checksum: checksum)
            #expect(throws: LockScreenSettingsCopy.Unreadable.self, "cut off at \(count) bytes") {
                try JSONDecoder().decode(LockScreenSettingsCopy.self, from: encoded)
            }
        }
    }

    @Test func compressedValuesOverTheLimitAreRefusedBeforeDecompression() throws {
        // What decompression can produce is bounded by what goes in. Random bytes don't compress,
        // so these are over the limit compressed, and otherwise a correct copy.
        var generator = SystemRandomNumberGenerator()
        let values = Data((0..<(NopeSettingsSnapshot.appContextLimit + 64)).map { _ in UInt8.random(in: 0...255, using: &generator) })
        let compressed = try compress(values)
        #expect(compressed.count > NopeSettingsSnapshot.appContextLimit)
        let encoded = try encodedCopy(
            compressed: compressed, length: values.count, checksum: LockScreenSettingsCopy.checksum(values))
        #expect(throws: LockScreenSettingsCopy.Unreadable.self) {
            try JSONDecoder().decode(LockScreenSettingsCopy.self, from: encoded)
        }
    }

    @Test func theChecksumIsFNV1a() {
        // Published test vectors of 64-bit FNV-1a.
        #expect(LockScreenSettingsCopy.checksum(Data()) == Int64(bitPattern: 0xcbf2_9ce4_8422_2325))
        #expect(LockScreenSettingsCopy.checksum(Data("a".utf8)) == Int64(bitPattern: 0xaf63_dc4c_8601_ec8c))
        #expect(LockScreenSettingsCopy.checksum(Data("foobar".utf8)) == Int64(bitPattern: 0x8594_4171_f739_67e8))
    }

    @Test func theCopyRoundTripsAsAPropertyListToo() throws {
        // The other encoding an app context may use.
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let snapshot = try settings.makeSnapshot()
        let encoded = try PropertyListEncoder().encode(LockScreenSettingsCopy(snapshot))
        #expect(try PropertyListDecoder().decode(LockScreenSettingsCopy.self, from: encoded).snapshot == snapshot)
    }

    // MARK: - The Lock Screen camera's side

    @Test func theLockScreenCameraWithNoCopyUsesTheFirstLaunchSettings() {
        let scratch = ScratchDefaults()
        let lockScreen = NopeSettings(defaults: scratch.defaults)
        // Left over from an earlier copy: none of it may stay.
        lockScreen.setSignsPhotos(true)
        lockScreen.setRemovesAllOptionalDetails(false)
        lockScreen.setMetadataItem(.lensMakeAndModel, isIncluded: true)
        lockScreen.setShutterSound(false)
        lockScreen.setNightMode(true)
        #expect(!lockScreen.applyLockScreenCopy(nil))
        #expect(lockScreen.metadata.removesAllOptionalDetails, "every optional detail removed")
        #expect(!lockScreen.signsPhotos, "signing off")
        #expect(lockScreen.shutterSound, "Shutter Sound on, the default (issue #233)")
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

    @Test func aCopyWithEveryVideoSettingIsAppliedToo() throws {
        let app = NopeSettings(defaults: ScratchDefaults().defaults)
        app.setSignsPhotos(true)
        Self.changeVideo(app)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.applyLockScreenCopy(try app.makeSnapshot()))
        #expect(lockScreen.signsPhotos)
        #expect(lockScreen.video == app.video)
        // The next copy holds the ones that camera uses, and the others return to the factory's.
        #expect(lockScreen.applyLockScreenCopy(try app.makeLockScreenSnapshot()))
        #expect(lockScreen.signsPhotos)
        var expected = lockScreen.factoryVideo
        expected.recordsSound = app.video.recordsSound
        #expect(lockScreen.video == expected)
        #expect(lockScreen.cameraMode == .video)
        #expect(lockScreen.cameraModeOffer == .videoOnly)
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
