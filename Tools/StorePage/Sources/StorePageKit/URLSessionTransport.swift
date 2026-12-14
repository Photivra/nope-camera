import Foundation

/// The real transport, for the App Store Connect API and its upload addresses.
///
/// This is the only file of the repository outside tests allowed to use networking, a reviewed
/// exception in `security/allowed-networking.txt`: the tool is the maintainer's, run in CI, and
/// never part of the app (AGENTS.md, "No network, no analytics", covers the app). It uses an
/// ephemeral session, so nothing is cached or stored on disk.
public struct NetworkTransport: HTTPTransport {
    private let session: URLSession

    /// Creates a transport with an ephemeral session.
    public init() {
        session = URLSession(configuration: .ephemeral)
    }

    /// Sends `request` and returns the status code and body.
    /// - Throws: the session's error when no response arrived.
    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        for (name, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: name)
        }
        let (data, response) = try await session.data(for: urlRequest)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return HTTPResponse(status: status, body: data)
    }
}
