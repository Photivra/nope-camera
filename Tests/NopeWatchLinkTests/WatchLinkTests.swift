import Foundation
@_spi(NopeInternals) import NopeCore
import Testing
import WatchConnectivity

@testable import NopeWatchLink

/// A list that any thread may add to, for what happens on WatchConnectivity's queues.
final class SharedLog<Entry: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [Entry] = []

    var entries: [Entry] {
        lock.withLock { stored }
    }

    func add(_ entry: Entry) {
        lock.withLock { stored.append(entry) }
    }
}

/// A fake WatchConnectivity session: two of them joined as a pair carry each message to the other
/// end's link and its reply back, as the system's session does between a paired iPhone and watch,
/// in the same order (`IncomingMessage`).
@MainActor
final class FakeWatchSession: WatchConnectivitySession {
    var isSupported = true
    var isActivated = false
    var isReachable = true
    /// Whether messages are delivered; `false` makes every message fail with ``failure``.
    var delivers = true
    /// The error a failed message reports, as WatchConnectivity's error handler gets it.
    var failure: any Error = WCError(.messageReplyTimedOut)
    /// The other end.
    weak var peer: FakeWatchSession?
    /// The link that activated this session.
    private(set) weak var events: (any WatchSessionEvents)?
    /// Every message sent from this end, as the link gave it.
    private(set) var sent: [Data] = []
    /// Every reply this end got back, in order.
    let replyLog = SharedLog<Data>()
    /// What happened at the receiving end, in order: "reply" when the reply was sent, "received"
    /// when the message reached the receiving link.
    let order = SharedLog<String>()

    var replies: [Data] {
        replyLog.entries
    }

    func activate(events: any WatchSessionEvents) {
        self.events = events
        isActivated = true
    }

    func send(
        _ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable (any Error) -> Void
    ) {
        sent.append(message)
        guard delivers, let receiver = peer?.events else { return failure(self.failure) }
        let replyLog = replyLog
        let order = order
        IncomingMessage.deliver(
            message, confirmsAtOnce: receiver.confirmsPackageMessagesAtOnce,
            reply: { answer in
                order.add("reply")
                replyLog.add(answer)
                reply(answer)
            },
            receive: { message in
                await MainActor.run { order.add("received") }
                return await receiver.received(message)
            })
    }

    /// A phone's session and a watch's, joined.
    static func pair() -> (phone: FakeWatchSession, watch: FakeWatchSession) {
        let phone = FakeWatchSession()
        let watch = FakeWatchSession()
        phone.peer = watch
        watch.peer = phone
        return (phone, watch)
    }
}

/// Both ends of the Watch link (issue #63; decisions 199, 200) over a fake session pair: the
/// package's messages keep their 1.1.0 bytes, and an app's own messages travel beside them.
@MainActor
struct WatchLinkTests {
    /// The timings of 1.1.0, written out (decision 211, item A18); the package has no default.
    static let timing = TimingOptions(
        idlePause: .seconds(180), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
        lowStoragePhotoCount: 25, lowBatteryLevel: 0.03, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.1,
        liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
        liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
        liveActivityEndedDuration: 120)

    /// The lists and limits of 1.1.0, written out (decision 211, item A17); the package has no
    /// default.
    static let drive = DriveOptions(
        exposureBracketFrameCounts: [3, 5, 7], exposureBracketSteps: [1.0 / 3.0, 2.0 / 3.0, 1, 2],
        focusBracketFrameCounts: [3, 5, 7, 10, 12, 15, 20, 30, 40, 50],
        astroFrameCounts: [5, 10, 20, 30, 50, 100, 200, 300],
        listedIntervals: [1, 2, 3, 5, 10, 15, 20, 30, 60, 120, 300, 600, 900, 1800, 3600],
        listedPhotoCounts: [2, 3, 5, 10, 20, 30, 50, 100, 200, 500, 999], maximumBurstFrames: 50,
        torchLevels: [0.1, 0.25, 0.5, 0.75, 1], maximumPresetNameLength: 40)!

    /// A request of the app's own message family, from the watch.
    struct Zoom: Codable, Sendable, Equatable {
        let factor: Double
    }

    /// A second family, from the phone.
    struct Battery: Codable, Sendable, Equatable {
        let percent: Int
    }

    let zoom = WatchAppChannel<Zoom, Bool>("com.example.camera.zoom")
    let battery = WatchAppChannel<Battery, String>("com.example.camera.battery")

    /// The two ends, joined and activated.
    final class Ends {
        let phoneSession: FakeWatchSession
        let watchSession: FakeWatchSession
        let phone: PhoneWatchSession
        let watch: WatchSessionLink
        let remote: WatchRemote

        @MainActor init() {
            (phoneSession, watchSession) = FakeWatchSession.pair()
            phone = PhoneWatchSession(session: phoneSession)
            watch = WatchSessionLink(session: watchSession)
            remote = WatchRemote(link: watch)
            phone.activate()
            watch.connect(to: remote)
        }
    }

    /// A message's JSON, to compare with a written-out 1.1.0 message. JSONEncoder doesn't keep
    /// the keys in one order from run to run, so the bytes are compared as JSON values.
    func json(_ data: Data) -> NSDictionary? {
        try? JSONSerialization.jsonObject(with: data) as? NSDictionary
    }

    func json(_ text: String) -> NSDictionary? {
        json(Data(text.utf8))
    }

    func camera() -> CameraModel {
        CameraModel(
            driveOptions: Self.drive, timingOptions: Self.timing,
            backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
    }

    /// Starts serving the watch and waits until the camera screen's server is in place.
    func serve(_ phone: PhoneWatchSession, _ model: CameraModel) async -> Task<Void, Never> {
        let serving = Task { await phone.serve(model: model, inbox: ShortcutInbox()) }
        while !phone.isServing { await Task.yield() }
        return serving
    }

    // MARK: - The package's messages

    @Test func aCommandWithoutACameraScreenGetsTheNotRunningReply() async throws {
        let ends = Ends()
        let command = WatchMessageCoding.encode(WatchCommand.requestStatus)
        let reply = try await ends.watch.send(command)
        // The link passes the package's bytes as they are, both ways.
        #expect(ends.watchSession.sent == [command])
        #expect(json(command) == json(#"{"version":2,"body":{"requestStatus":{}}}"#))
        #expect(reply == WatchCommandServer.notServingReply)
        #expect(json(reply) == json(#"{"version":2,"body":{"status":{"unavailable":{"_0":"notRunning"}}}}"#))
    }

    @Test func aCommandIsAnsweredByTheCameraScreen() async throws {
        let ends = Ends()
        let model = camera()
        let serving = await serve(ends.phone, model)
        let command = WatchMessageCoding.encode(WatchCommand.takePhoto(delay: .threeSeconds))
        #expect(json(command) == json(#"{"version":2,"body":{"takePhoto":{"delay":3}}}"#))
        let reply = try await ends.watch.send(command)
        #expect(reply != WatchCommandServer.notServingReply)
        #expect((try? WatchMessageCoding.decodeUpdate(reply)) != nil)
        serving.cancel()
        await serving.value
        #expect(!ends.phone.isServing)
    }

    @Test func anUpdateFromThePhoneIsConfirmedWithAnEmptyReply() async throws {
        let ends = Ends()
        let update = WatchMessageCoding.encode(PhoneUpdate(status: .ready))
        #expect(json(update) == json(#"{"version":2,"body":{"status":{"ready":{}}}}"#))
        #expect(await ends.phone.send(update))
        #expect(ends.phoneSession.sent == [update])
        #expect(ends.phoneSession.replies == [Data()])
        // The model gets the update after the confirmation (1.1.0's order).
        while ends.remote.display != .ready { await Task.yield() }
    }

    @Test func anUnreadableUpdateGoesToTheModelAsBefore() async {
        let ends = Ends()
        #expect(await ends.watch.received(Data("photo".utf8)) == Data())
        #expect(ends.remote.display == .otherVersion)
    }

    @Test func aMalformedCommandIsNotUnderstood() async throws {
        let ends = Ends()
        let serving = await serve(ends.phone, camera())
        let reply = try await ends.watch.send(Data(#"{"version":2,"body":{"zoom":{}}}"#.utf8))
        #expect(try WatchMessageCoding.decodeUpdate(reply).result == .notUnderstood)
        serving.cancel()
        await serving.value
    }

    @Test func aMessageNotDeliveredFailsBothWays() async {
        let ends = Ends()
        ends.watchSession.delivers = false
        ends.phoneSession.delivers = false
        #expect(await ends.phone.send(WatchMessageCoding.encode(PhoneUpdate(status: .ready))) == false)
        // The watch throws WatchConnectivity's own error, as 1.1.0 did: not a package error.
        do {
            _ = try await ends.watch.send(WatchMessageCoding.encode(WatchCommand.requestStatus))
            Issue.record("the send succeeded")
        } catch let error as WCError {
            #expect(error.code == .messageReplyTimedOut)
        } catch {
            Issue.record("another error: \(error)")
        }
    }

    // MARK: - 1.1.0's order of reply and delivery

    @Test func theWatchConfirmsAnUpdateBeforeTheModelGetsIt() async {
        let ends = Ends()
        #expect(ends.watch.confirmsPackageMessagesAtOnce)
        let update = WatchMessageCoding.encode(PhoneUpdate(status: .ready))
        let replies = SharedLog<Data>()
        let watch = ends.watch
        IncomingMessage.deliver(
            update, confirmsAtOnce: watch.confirmsPackageMessagesAtOnce, reply: { replies.add($0) },
            receive: { await watch.received($0) })
        // Confirmed on the calling queue, before the update reached the model.
        #expect(replies.entries == [Data()])
        #expect(ends.remote.display == .connecting)
        while ends.remote.display != .ready { await Task.yield() }
        #expect(replies.entries == [Data()])
    }

    @Test func theConfirmationGoesBeforeTheUpdateOverTheLink() async {
        let ends = Ends()
        #expect(await ends.phone.send(WatchMessageCoding.encode(PhoneUpdate(status: .ready))))
        while ends.phoneSession.order.entries.count < 2 { await Task.yield() }
        #expect(ends.phoneSession.order.entries == ["reply", "received"])
        // An unreadable message is confirmed at once too, as in 1.1.0.
        let log = ends.phoneSession.replyLog
        IncomingMessage.deliver(
            Data("photo".utf8), confirmsAtOnce: true, reply: { log.add($0) },
            receive: { _ in Data("never sent".utf8) })
        #expect(ends.phoneSession.replies.last == Data())
    }

    @Test func thePhoneRepliesAfterItAnswers() async throws {
        let ends = Ends()
        #expect(!ends.phone.confirmsPackageMessagesAtOnce)
        _ = try await ends.watch.send(WatchMessageCoding.encode(WatchCommand.requestStatus))
        #expect(ends.watchSession.order.entries == ["received", "reply"])
    }

    @Test func anAppMessageToTheWatchWaitsForItsHandler() async throws {
        let ends = Ends()
        ends.watch.appMessages.register(battery) { "\($0.percent)" }
        #expect(try await ends.phone.appMessages.send(Battery(percent: 3), on: battery) == "3")
        #expect(ends.phoneSession.order.entries == ["received", "reply"])
    }

    @Test func aSecondServerReplacesTheFirstUntilItEnds() async {
        let ends = Ends()
        let model = camera()
        let first = await serve(ends.phone, model)
        while ends.phoneSession.sent.isEmpty { await Task.yield() }
        let second = Task { await ends.phone.serve(model: model, inbox: ShortcutInbox()) }
        // Each server sends the status once when it starts; the second has replaced the first.
        while ends.phoneSession.sent.count < 2 { await Task.yield() }
        // The first server's end leaves the second in place.
        first.cancel()
        await first.value
        #expect(ends.phone.isServing)
        second.cancel()
        await second.value
        #expect(!ends.phone.isServing)
    }

    // MARK: - Reachability

    @Test func theWatchFollowsThePhonesReachability() async throws {
        let ends = Ends()
        ends.watchSession.isReachable = false
        #expect(!ends.watch.isPhoneReachable)
        await ends.watch.sessionChanged()
        #expect(ends.remote.display == .phoneNotReachable)
        ends.watchSession.isReachable = true
        #expect(ends.watch.isPhoneReachable)
        await ends.watch.sessionChanged()
        // Reachable again: the watch asked for the phone's status. The message is compared as
        // a command, not as bytes: JSONEncoder doesn't keep the envelope's keys in one order
        // from run to run, so two encodings of the same command can differ.
        let sent = try #require(ends.watchSession.sent.last)
        #expect(try WatchMessageCoding.decodeCommand(sent) == .requestStatus)
    }

    @Test func thePhoneSendsItsStatusWhenTheWatchBecomesReachable() async {
        let ends = Ends()
        await ends.phone.sessionChanged()
        #expect(ends.phoneSession.sent.isEmpty)
        let serving = await serve(ends.phone, camera())
        while ends.phoneSession.sent.isEmpty { await Task.yield() }
        let before = ends.phoneSession.sent.count
        await ends.phone.sessionChanged()
        while ends.phoneSession.sent.count == before { await Task.yield() }
        #expect(ends.phone.isWatchReachable)
        serving.cancel()
        await serving.value
    }

    @Test func aWatchNotYetActivatedIsNotReachable() {
        let (phoneSession, _) = FakeWatchSession.pair()
        let phone = PhoneWatchSession(session: phoneSession)
        #expect(!phone.isWatchReachable)
    }

    // MARK: - iPad

    /// Try on Apple Watch works while the watch app is open and the camera screen serves it, and the
    /// recording screen follows the phone's Night Mode (issue #22).
    @Test func aHapticCanBeTriedWhileTheWatchIsServed() async {
        let ends = Ends()
        ends.remote.isActive = true
        ends.phone.isNightModeOn = { true }
        let trial = ends.phone.hapticTrial
        trial.tryPattern(.success)
        #expect(!trial.isAvailable && ends.remote.hapticCue == nil, "no camera screen is open")
        let serving = await serve(ends.phone, camera())
        #expect(trial.isAvailable)
        trial.tryPattern(.success)
        for _ in 0..<1_000 where ends.remote.hapticCue == nil { await Task.yield() }
        #expect(ends.remote.hapticCue?.pattern == .success)
        ends.phoneSession.isReachable = false
        await ends.phone.sessionChanged()
        #expect(!trial.isAvailable)
        ends.phoneSession.isReachable = true
        await ends.phone.sessionChanged()
        #expect(trial.isAvailable)
        serving.cancel()
        await serving.value
        #expect(!trial.isAvailable)
    }

    @Test func withoutWatchConnectivityThePhoneEndDoesNothing() async {
        let (phoneSession, _) = FakeWatchSession.pair()
        phoneSession.isSupported = false
        let phone = PhoneWatchSession(session: phoneSession)
        phone.activate()
        #expect(phoneSession.events == nil)
        #expect(!phone.isWatchReachable)
        #expect(await phone.send(WatchMessageCoding.encode(PhoneUpdate(status: .ready))) == false)
        #expect(phoneSession.sent.isEmpty)
        await phone.serve(model: camera(), inbox: ShortcutInbox())
        #expect(!phone.isServing && !phone.isSupported)
        #expect(Ends().phone.isSupported)
    }

    // MARK: - An app's own messages (decision 200)

    @Test func bothEndsSendTheirOwnFamilies() async throws {
        let ends = Ends()
        ends.phone.appMessages.register(zoom) { $0.factor >= 1 }
        ends.watch.appMessages.register(battery) { "\($0.percent) %" }
        #expect(try await ends.watch.appMessages.send(Zoom(factor: 2), on: zoom) == true)
        #expect(try await ends.phone.appMessages.send(Battery(percent: 80), on: battery) == "80 %")
        // Neither reached the package's handlers: the watch's model saw no update.
        #expect(ends.remote.display != .otherVersion)
        #expect(json(ends.watchSession.sent[0]) == json(#"{"version":2,"channel":"com.example.camera.zoom","body":{"factor":2}}"#))
        #expect(json(ends.phoneSession.replies[0]) == json(#"{"version":2,"channel":"com.example.camera.battery","body":"80 %"}"#))
    }

    @Test func anAppMessageIsAnsweredWithoutACameraScreen() async throws {
        let ends = Ends()
        ends.phone.appMessages.register(zoom) { _ in true }
        #expect(try await ends.watch.appMessages.send(Zoom(factor: 1), on: zoom))
    }

    @Test func anUnknownIdentifierIsRefusedAtEitherEnd() async {
        let ends = Ends()
        await #expect(throws: WatchMessageError.unknownChannel("com.example.camera.zoom")) {
            try await ends.watch.appMessages.send(Zoom(factor: 2), on: zoom)
        }
        await #expect(throws: WatchMessageError.unknownChannel("com.example.camera.battery")) {
            try await ends.phone.appMessages.send(Battery(percent: 1), on: battery)
        }
    }

    @Test func aMalformedBodyIsUnreadable() async {
        let ends = Ends()
        ends.phone.appMessages.register(zoom) { _ in true }
        let wrong = WatchAppChannel<Battery, Bool>("com.example.camera.zoom")
        await #expect(throws: WatchMessageError.unreadable) {
            try await ends.watch.appMessages.send(Battery(percent: 5), on: wrong)
        }
    }

    @Test func anAppMessageToAnUnreachableEndIsNotSent() async {
        let ends = Ends()
        ends.phone.appMessages.register(zoom) { _ in true }
        ends.watchSession.isReachable = false
        await #expect(throws: WatchMessageError.notDelivered) {
            try await ends.watch.appMessages.send(Zoom(factor: 2), on: zoom)
        }
        #expect(ends.watchSession.sent.isEmpty)
        ends.watchSession.isReachable = true
        ends.watchSession.isActivated = false
        await #expect(throws: WatchMessageError.notDelivered) {
            try await ends.watch.appMessages.send(Zoom(factor: 2), on: zoom)
        }
        ends.watchSession.isActivated = true
        // A failure the system reports is notDelivered for an app's message.
        ends.watchSession.delivers = false
        await #expect(throws: WatchMessageError.notDelivered) {
            try await ends.watch.appMessages.send(Zoom(factor: 2), on: zoom)
        }
    }

    // MARK: - The system session

    @Test func theLinksCanBeMadeOverTheSystemSession() {
        _ = PhoneWatchSession()
        _ = WatchSessionLink()
    }
}
