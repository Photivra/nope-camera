import Foundation
import Testing

@testable import NopeCore

/// An app's own Watch messages beside the package's (decision 200): the routes, the errors, and
/// the package's messages left alone.
@MainActor
struct WatchAppMessagesTests {
    /// A request of a second message family.
    struct Ping: Codable, Sendable, Equatable {
        let text: String
    }

    /// The reply to ``Ping``.
    struct Pong: Codable, Sendable, Equatable {
        let count: Int
    }

    /// A body that can't be encoded: JSON has no infinite numbers.
    struct Reading: Codable, Sendable, Equatable {
        let value: Double
    }

    let ping = WatchAppChannel<Ping, Pong>("com.example.ping")

    /// Two ends joined directly: `sender`'s messages reach `receiver.reply(to:)`.
    func pair() -> (sender: WatchAppMessages, receiver: WatchAppMessages) {
        let receiver = WatchAppMessages { _ in nil }
        let sender = WatchAppMessages { await receiver.reply(to: $0) }
        return (sender, receiver)
    }

    /// A message's JSON, to compare with a written-out value whatever the order of its keys.
    func json(_ data: Data) -> NSDictionary? {
        try? JSONSerialization.jsonObject(with: data) as? NSDictionary
    }

    func json(_ text: String) -> NSDictionary? {
        json(Data(text.utf8))
    }

    // MARK: - Routes

    @Test func aRequestReachesItsHandlerAndTheReplyComesBack() async throws {
        let (sender, receiver) = pair()
        receiver.register(ping) { Pong(count: $0.text.count) }
        #expect(try await sender.send(Ping(text: "abc"), on: ping) == Pong(count: 3))
    }

    @Test func theRequestAndTheReplyCarryTheChannel() async throws {
        let receiver = WatchAppMessages { _ in nil }
        receiver.register(ping) { Pong(count: $0.text.count) }
        var sent: [Data] = []
        var replies: [Data] = []
        let sender = WatchAppMessages { message in
            sent.append(message)
            let reply = await receiver.reply(to: message)
            if let reply { replies.append(reply) }
            return reply
        }
        _ = try await sender.send(Ping(text: "ab"), on: ping)
        #expect(json(sent[0]) == json(#"{"version":2,"channel":"com.example.ping","body":{"text":"ab"}}"#))
        #expect(json(replies[0]) == json(#"{"version":2,"channel":"com.example.ping","body":{"count":2}}"#))
    }

    @Test func thePackagesMessagesAreLeftToThePackage() async {
        let receiver = WatchAppMessages { _ in nil }
        receiver.register(ping) { _ in Pong(count: 0) }
        #expect(await receiver.reply(to: WatchMessageCoding.encode(WatchCommand.requestStatus)) == nil)
        #expect(await receiver.reply(to: WatchMessageCoding.encode(PhoneUpdate(status: .ready))) == nil)
        #expect(await receiver.reply(to: Data("photo".utf8)) == nil)
        #expect(await receiver.reply(to: Data(#"{"body":{}}"#.utf8)) == nil)
        #expect(await receiver.reply(to: Data()) == nil)
    }

    @Test func onlyAMessageWithAChannelIsAnAppMessage() {
        #expect(WatchAppMessages.isAppMessage(Data(#"{"version":2,"channel":"x","body":{}}"#.utf8)))
        #expect(WatchAppMessages.isAppMessage(Data(#"{"version":3,"channel":"x"}"#.utf8)))
        #expect(!WatchAppMessages.isAppMessage(WatchMessageCoding.encode(PhoneUpdate(status: .ready))))
        #expect(!WatchAppMessages.isAppMessage(Data("photo".utf8)))
        #expect(!WatchAppMessages.isAppMessage(Data()))
    }

    @Test func aChannelMessageOfAnotherVersionIsRefused() async {
        let receiver = WatchAppMessages { _ in nil }
        receiver.register(ping) { _ in Pong(count: 0) }
        let reply = await receiver.reply(to: Data(#"{"version":3,"channel":"com.example.ping","body":{"text":"a"}}"#.utf8))
        #expect(reply == Data(#"{"version":2,"channel":"com.example.ping","error":"otherVersion"}"#.utf8))
    }

    @Test func anUnknownChannelIsRefusedAndNeverGuessed() async {
        let (sender, receiver) = pair()
        receiver.register(WatchAppChannel<Ping, Pong>("com.example.other")) { _ in Pong(count: 1) }
        await #expect(throws: WatchMessageError.unknownChannel("com.example.ping")) {
            try await sender.send(Ping(text: "a"), on: ping)
        }
        let reply = await receiver.reply(to: Data(#"{"version":2,"channel":"x","body":{}}"#.utf8))
        #expect(reply == Data(#"{"version":2,"channel":"x","error":"unknownChannel"}"#.utf8))
    }

    @Test func aBodyThatIsNotTheRequestTypeIsUnreadable() async {
        let (sender, receiver) = pair()
        receiver.register(ping) { _ in Pong(count: 0) }
        let wrongBody = WatchAppChannel<Pong, Pong>("com.example.ping")
        await #expect(throws: WatchMessageError.unreadable) { try await sender.send(Pong(count: 1), on: wrongBody) }
        let noBody = await receiver.reply(to: Data(#"{"version":2,"channel":"com.example.ping"}"#.utf8))
        #expect(noBody == Data(#"{"version":2,"channel":"com.example.ping","error":"unreadable"}"#.utf8))
    }

    @Test func registeringAChannelAgainReplacesItsHandler() async throws {
        let (sender, receiver) = pair()
        receiver.register(ping) { _ in Pong(count: 1) }
        receiver.register(ping) { _ in Pong(count: 2) }
        #expect(try await sender.send(Ping(text: "a"), on: ping) == Pong(count: 2))
    }

    // MARK: - Errors at the sender

    @Test func aRequestThatCantBeEncodedIsNeverSent() async {
        var sends = 0
        let sender = WatchAppMessages { _ in
            sends += 1
            return nil
        }
        let channel = WatchAppChannel<Reading, Pong>("com.example.reading")
        await #expect(throws: WatchMessageError.unencodable) {
            try await sender.send(Reading(value: .infinity), on: channel)
        }
        #expect(sends == 0)
    }

    @Test func aReplyThatCantBeEncodedIsReported() async {
        let (sender, receiver) = pair()
        let channel = WatchAppChannel<Ping, Reading>("com.example.reading")
        receiver.register(channel) { _ in Reading(value: .nan) }
        await #expect(throws: WatchMessageError.unencodable) { try await sender.send(Ping(text: "a"), on: channel) }
    }

    @Test func aMessageNotDeliveredIsReported() async {
        let sender = WatchAppMessages { _ in nil }
        await #expect(throws: WatchMessageError.notDelivered) { try await sender.send(Ping(text: "a"), on: ping) }
    }

    /// Replies written out, as another end might send them.
    @Test(arguments: [
        (#"photo"#, WatchMessageError.unreadable),
        (#"{"version":3,"channel":"com.example.ping","body":{"count":1}}"#, .otherVersion(3)),
        // The package's own reply: the other end has no channels.
        (#"{"version":2,"body":{"status":{"ready":{}}}}"#, .otherVersion(2)),
        (#"{"version":2,"channel":"com.example.other","body":{"count":1}}"#, .unreadable),
        (#"{"version":2,"channel":"com.example.ping","error":"otherVersion"}"#, .otherVersion(2)),
        (#"{"version":2,"channel":"com.example.ping","error":"unknownChannel"}"#, .unknownChannel("com.example.ping")),
        (#"{"version":2,"channel":"com.example.ping","error":"unencodable"}"#, .unencodable),
        (#"{"version":2,"channel":"com.example.ping","error":"unreadable"}"#, .unreadable),
        (#"{"version":2,"channel":"com.example.ping","error":"later"}"#, .unreadable),
        (#"{"version":2,"channel":"com.example.ping"}"#, .unreadable),
        (#"{"version":2,"channel":"com.example.ping","body":{"text":"a"}}"#, .unreadable),
    ])
    func aReplyIsReadStrictly(reply: String, error: WatchMessageError) async {
        let sender = WatchAppMessages { _ in Data(reply.utf8) }
        await #expect(throws: error) { try await sender.send(Ping(text: "a"), on: ping) }
    }

    // MARK: - Both directions, a second family

    @Test func bothEndsSendAndAnswerTheirOwnFamilies() async throws {
        var phone: WatchAppMessages?
        var watch: WatchAppMessages?
        phone = WatchAppMessages { await watch?.reply(to: $0) }
        watch = WatchAppMessages { await phone?.reply(to: $0) }
        let level = WatchAppChannel<Reading, Bool>("com.example.level")
        phone?.register(ping) { Pong(count: $0.text.count) }
        watch?.register(level) { $0.value > 0.5 }
        #expect(try await watch?.send(Ping(text: "four"), on: ping) == Pong(count: 4))
        #expect(try await phone?.send(Reading(value: 0.75), on: level) == true)
        await #expect(throws: WatchMessageError.unknownChannel("com.example.level")) {
            try await watch?.send(Reading(value: 1), on: level)
        }
    }

    // MARK: - The error reply

    @Test func theErrorReplyEscapesTheIdentifier() throws {
        let identifier = "a\"b\\c\nd\u{1}é"
        let reply = WatchAppMessages.errorReply(.unknownChannel, channel: identifier)
        #expect(json(reply)?["channel"] as? String == identifier)
        #expect(WatchAppMessages.jsonString(identifier) == #""a\"b\\c\u000ad\u0001é""#)
    }
}
