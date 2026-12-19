import Foundation
import NopeCore
import Testing

@testable import NopeWatchLink

/// A fake WatchConnectivity session: two of them joined as a pair carry each message to the other
/// end's link and its reply back, as the system's session does between a paired iPhone and watch.
@MainActor
final class FakeWatchSession: WatchConnectivitySession {
    var isSupported = true
    var isActivated = false
    var isReachable = true
    /// Whether messages are delivered; `false` makes every message fail.
    var delivers = true
    /// The other end.
    weak var peer: FakeWatchSession?
    /// The link that activated this session.
    private(set) weak var events: (any WatchSessionEvents)?
    /// Every message sent from this end, as the link gave it.
    private(set) var sent: [Data] = []
    /// Every reply this end got back, in order.
    private(set) var replies: [Data] = []

    func activate(events: any WatchSessionEvents) {
        self.events = events
        isActivated = true
    }

    func send(_ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable () -> Void) {
        sent.append(message)
        guard delivers, let receiver = peer?.events else { return failure() }
        Task {
            let answer = await receiver.received(message)
            replies.append(answer)
            reply(answer)
        }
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
        CameraModel(backend: SimulatedCaptureBackend(permission: .authorized))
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
        #expect(ends.remote.display == .ready)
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
        await #expect(throws: WatchMessageError.notDelivered) {
            try await ends.watch.send(WatchMessageCoding.encode(WatchCommand.requestStatus))
        }
        #expect(await ends.phone.send(WatchMessageCoding.encode(PhoneUpdate(status: .ready))) == false)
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

    @Test func theWatchFollowsThePhonesReachability() async {
        let ends = Ends()
        ends.watchSession.isReachable = false
        #expect(!ends.watch.isPhoneReachable)
        await ends.watch.sessionChanged()
        #expect(ends.remote.display == .phoneNotReachable)
        ends.watchSession.isReachable = true
        #expect(ends.watch.isPhoneReachable)
        await ends.watch.sessionChanged()
        // Reachable again: the watch asked for the phone's status.
        #expect(ends.watchSession.sent.last == WatchMessageCoding.encode(WatchCommand.requestStatus))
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
        #expect(!phone.isServing)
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
