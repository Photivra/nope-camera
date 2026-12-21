import Foundation

/// One family of an app's own messages on the Watch session (decision 200): a request type, the
/// reply type, and the identifier that routes them. Both ends declare the same channel.
///
/// Stability: stable since 1.2.
///
/// Use an identifier the app owns, such as a reverse-DNS name (`com.example.camera.zoom`), so it
/// can't meet another app's channel.
public struct WatchAppChannel<Request: Codable & Sendable, Response: Codable & Sendable>: Sendable {
    /// The identifier that routes the channel's messages to its handler at the other end.
    public let identifier: String

    /// Creates a channel.
    ///
    /// - Parameter identifier: The identifier that routes the channel's messages.
    public init(_ identifier: String) {
        self.identifier = identifier
    }
}

/// An app's own typed messages, beside the package's commands, on one Watch session (decision
/// 200).
///
/// Stability: stable since 1.2.
///
/// The package's messages (``WatchCommand``, ``PhoneUpdate``) keep their bytes:
/// `{"version":2,"body":…}`. An app's message adds one key: `{"version":2,"channel":"<identifier>",
/// "body":…}`. Each end passes every message that arrives to ``reply(to:)`` first, which answers
/// the app's messages and leaves every other message to the package's handler:
///
/// 1. Not a JSON object with a `version`, or no `channel` key: the package's message
///    (``reply(to:)`` returns `nil`).
/// 2. A `channel` key and another `version`: the reply is the error `otherVersion`, and the
///    sender throws ``WatchMessageError/otherVersion(_:)`` with the replying end's version.
/// 3. A `channel` key with no registered handler: the error `unknownChannel`; the sender throws
///    ``WatchMessageError/unknownChannel(_:)``. Nothing is guessed.
/// 4. A registered channel whose body isn't its request type: the error `unreadable`.
/// 5. Otherwise the handler runs on the main actor and its reply goes back as
///    `{"version":2,"channel":…,"body":…}`.
///
/// Both ends work the same way: each registers handlers for the other's requests and sends its
/// own. Both ends of an app are built from the same package version: an end without channels
/// reads an app's message as the package's, and the sender reports another version.
///
/// Privacy rule (issue #63): the session carries only what each message holds. An app decides
/// what its own messages carry; the package's messages never carry image data or metadata.
@MainActor
public final class WatchAppMessages {
    /// Sends a message to the other end and returns its reply, or `nil` when the other end is not
    /// reachable or the message or its reply was not delivered.
    public typealias Transport = @MainActor (Data) async -> Data?

    /// How a message reaches the other end.
    private let transport: Transport

    /// The handlers of the channels registered at this end, by identifier. Each takes the whole
    /// message and returns the encoded reply.
    private var handlers: [String: @MainActor (Data) async -> Data] = [:]

    /// Creates the app's messages over a link's transport. The Watch link of each end makes one
    /// (`PhoneWatchSession.appMessages`, `WatchSessionLink.appMessages` in `NopeWatchLink`).
    ///
    /// - Parameter transport: How a message reaches the other end.
    public init(transport: @escaping Transport) {
        self.transport = transport
    }

    /// Answers the requests of a channel that arrive at this end. Registering a channel's
    /// identifier again replaces its handler.
    ///
    /// - Parameters:
    ///   - channel: The channel.
    ///   - handler: Makes the reply to a request, on the main actor.
    public func register<Request, Response>(
        _ channel: WatchAppChannel<Request, Response>,
        handler: @escaping @MainActor (Request) async -> Response
    ) {
        let identifier = channel.identifier
        handlers[identifier] = { message in
            guard let request = try? JSONDecoder().decode(AppEnvelope<Request>.self, from: message).body else {
                return Self.errorReply(.unreadable, channel: identifier)
            }
            let response = await handler(request)
            guard let reply = Self.encode(response, channel: identifier) else {
                return Self.errorReply(.unencodable, channel: identifier)
            }
            return reply
        }
    }

    /// Sends a request to the other end and returns its reply.
    ///
    /// - Parameters:
    ///   - request: The request.
    ///   - channel: The channel it belongs to.
    /// - Returns: The other end's reply.
    /// - Throws: ``WatchMessageError``: `unencodable` when the request or the reply can't be
    ///   encoded, `notDelivered` when the other end is not reachable or the system reported a
    ///   failure, `otherVersion` when the other end uses another protocol version or has no
    ///   channels, `unknownChannel` when the other end has no handler for the channel, and
    ///   `unreadable` when the request or the reply isn't the channel's type.
    public func send<Request, Response>(
        _ request: Request, on channel: WatchAppChannel<Request, Response>
    ) async throws(WatchMessageError) -> Response {
        guard let message = Self.encode(request, channel: channel.identifier) else { throw .unencodable }
        guard let reply = await transport(message) else { throw .notDelivered }
        guard let header = Self.appHeader(of: reply) else { throw .unreadable }
        // A reply without a channel is the package's own reply: the other end has no channels.
        guard header.version == WatchMessageCoding.version, let replyChannel = header.channel else {
            throw .otherVersion(header.version)
        }
        guard replyChannel == channel.identifier else { throw .unreadable }
        if let error = header.error {
            switch AppError(rawValue: error) {
            case .otherVersion: throw .otherVersion(header.version)
            case .unknownChannel: throw .unknownChannel(replyChannel)
            case .unencodable: throw .unencodable
            case .unreadable, nil: throw .unreadable
            }
        }
        guard let response = try? JSONDecoder().decode(AppEnvelope<Response>.self, from: reply).body else {
            throw .unreadable
        }
        return response
    }

    /// The reply to a message that arrived at this end, when it is an app's message.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: The encoded reply to an app's message, or `nil` for any other message, which
    ///   the package's handler answers as before.
    public func reply(to message: Data) async -> Data? {
        guard let header = Self.appHeader(of: message), let identifier = header.channel else { return nil }
        guard header.version == WatchMessageCoding.version else { return Self.errorReply(.otherVersion, channel: identifier) }
        guard let handler = handlers[identifier] else { return Self.errorReply(.unknownChannel, channel: identifier) }
        return await handler(message)
    }

    /// Whether a message is an app's message, with a `channel` key, which ``reply(to:)`` answers.
    /// Every other message is the package's. Reads only the message, so a link can decide on any
    /// thread, before the main actor, how to confirm it.
    ///
    /// - Parameter message: The bytes received.
    /// - Returns: `true` for a JSON object with a `version` and a `channel`.
    public nonisolated static func isAppMessage(_ message: Data) -> Bool {
        appHeader(of: message)?.channel != nil
    }

    /// The routing keys of a message.
    ///
    /// - Parameter message: The bytes.
    /// - Returns: The keys, or `nil` when the bytes aren't a JSON object with a `version`.
    private nonisolated static func appHeader(of message: Data) -> AppHeader? {
        try? JSONDecoder().decode(AppHeader.self, from: message)
    }

    /// Encodes an app's message: a request or a reply.
    ///
    /// - Parameters:
    ///   - body: The request or the reply.
    ///   - channel: The channel's identifier.
    /// - Returns: The bytes, or `nil` when the body can't be encoded.
    private static func encode<Body: Codable>(_ body: Body, channel: String) -> Data? {
        try? JSONEncoder().encode(AppEnvelope(version: WatchMessageCoding.version, channel: channel, body: body))
    }

    /// The reply that says why an app's message got no answer:
    /// `{"version":2,"channel":"<identifier>","error":"<error>"}`.
    ///
    /// Written out rather than encoded, so making it can't fail.
    ///
    /// - Parameters:
    ///   - error: Why.
    ///   - channel: The channel's identifier, as received.
    /// - Returns: The bytes.
    static func errorReply(_ error: AppError, channel: String) -> Data {
        let text = #"{"version":\#(WatchMessageCoding.version),"channel":\#(jsonString(channel)),"error":"\#(error.rawValue)"}"#
        return Data(text.utf8)
    }

    /// A string as a JSON string literal, with quotes, backslashes and control characters escaped
    /// (RFC 8259, section 7).
    ///
    /// - Parameter text: The string.
    /// - Returns: The literal, in quotes.
    static func jsonString(_ text: String) -> String {
        var literal = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": literal += "\\\""
            case "\\": literal += "\\\\"
            case "\u{0}"..."\u{1F}": literal += String(format: "\\u%04x", scalar.value)
            default: literal.unicodeScalars.append(scalar)
            }
        }
        return literal + "\""
    }
}

/// Why an app's message got no answer, as the reply names it.
enum AppError: String {
    /// The body isn't the channel's request type.
    case unreadable
    /// The receiving end uses another protocol version.
    case otherVersion
    /// The receiving end has no handler for the channel.
    case unknownChannel
    /// The reply can't be encoded.
    case unencodable
}

/// The keys read first from any message, to route it.
private struct AppHeader: Decodable {
    /// The protocol version the sender uses.
    let version: Int
    /// The app channel's identifier, or `nil` for the package's own messages.
    let channel: String?
    /// Why an app's message got no answer, in a reply.
    let error: String?
}

/// An app's message: a request or a reply.
private struct AppEnvelope<Body: Codable>: Codable {
    /// The protocol version the sender uses.
    let version: Int
    /// The channel's identifier.
    let channel: String
    /// The request or the reply; `nil` when a reply carries an error instead.
    let body: Body?
}
