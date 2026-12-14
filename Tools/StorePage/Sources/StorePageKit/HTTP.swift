import Foundation

/// One HTTP request.
public struct HTTPRequest: Sendable, Equatable {
    /// The method, for example `GET` or `PATCH`.
    public var method: String
    /// The full address.
    public var url: URL
    /// Header fields.
    public var headers: [String: String]
    /// The body, if any.
    public var body: Data?

    /// Creates a request.
    public init(method: String, url: URL, headers: [String: String] = [:], body: Data? = nil) {
        self.method = method
        self.url = url
        self.headers = headers
        self.body = body
    }
}

/// One HTTP response: its status code and body.
public struct HTTPResponse: Sendable, Equatable {
    /// The status code, for example 200.
    public var status: Int
    /// The body.
    public var body: Data

    /// Creates a response.
    public init(status: Int, body: Data = Data()) {
        self.status = status
        self.body = body
    }
}

/// Sends HTTP requests. ``NetworkTransport`` is the real one; the tests use recorded responses,
/// so no test reaches the network.
public protocol HTTPTransport: Sendable {
    /// Sends `request` and returns the response, whatever its status.
    /// - Throws: an error when no response arrived.
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}
