import Foundation

/// An error from the App Store Connect API, or from an upload part.
public struct APIError: Error, Equatable, CustomStringConvertible {
    /// The method and path of the request that failed, without its query or any header.
    public let request: String
    /// The status code.
    public let status: Int
    /// Apple's error details, from the response's `errors` array.
    public let details: [String]

    /// A one-line description, safe to print: it never contains the token.
    public var description: String {
        let reason = details.isEmpty ? "no details" : details.joined(separator: "; ")
        return "\(request) failed with status \(status): \(reason)"
    }
}

/// The App Store Connect API's JSON:API requests (https://developer.apple.com/documentation/appstoreconnectapi).
///
/// Every request carries a fresh token (``Token``). Upload parts go to the addresses App Store
/// Connect returns, without the token, as Apple's "Uploading assets to App Store Connect" says.
public struct APIClient: Sendable {
    /// The API's address.
    public static let base = URL(string: "https://api.appstoreconnect.apple.com")!

    let transport: any HTTPTransport
    let token: @Sendable () throws -> String

    /// Creates a client.
    /// - Parameters:
    ///   - transport: sends the requests.
    ///   - token: makes a token for each request.
    public init(transport: any HTTPTransport, token: @escaping @Sendable () throws -> String) {
        self.transport = transport
        self.token = token
    }

    /// Sends one request to the API and returns its JSON document (``JSONValue/null`` for an
    /// empty body, as a `204 No Content` has).
    /// - Parameters:
    ///   - method: `GET`, `POST`, `PATCH` or `DELETE`.
    ///   - path: the path, for example `/v1/apps`, or a full `links.next` address.
    ///   - query: query items, in order.
    ///   - body: the JSON:API document to send.
    /// - Throws: ``APIError`` for a status outside 200 to 299.
    @discardableResult
    public func send(
        _ method: String, _ path: String, query: [(String, String)] = [], body: JSONValue? = nil
    ) async throws -> JSONValue {
        let url: URL
        if path.hasPrefix("https://") {
            guard let full = URL(string: path), full.host == Self.base.host else {
                throw APIError(request: "\(method) (an address outside the API)", status: 0, details: [])
            }
            url = full
        } else {
            var components = URLComponents(url: Self.base, resolvingAgainstBaseURL: false)!
            components.path = path
            if !query.isEmpty {
                components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
            }
            url = components.url!
        }
        let bearer = try token()
        var headers = ["Authorization": "Bearer \(bearer)", "Accept": "application/json"]
        var data: Data?
        if let body {
            headers["Content-Type"] = "application/json"
            data = try body.data()
        }
        let response = try await transport.send(
            HTTPRequest(method: method, url: url, headers: headers, body: data))
        let name = "\(method) \(url.path)"
        guard (200..<300).contains(response.status) else {
            throw APIError(request: name, status: response.status, details: Self.details(response.body))
        }
        return response.body.isEmpty ? .null : try JSONValue.parse(response.body)
    }

    /// Reads every page of a list: its `data` and `included` resources, following `links.next`.
    /// - Throws: ``APIError`` when a page fails.
    public func list(_ path: String, query: [(String, String)] = []) async throws -> (data: [JSONValue], included: [JSONValue]) {
        var data: [JSONValue] = []
        var included: [JSONValue] = []
        var page = try await send("GET", path, query: query + [("limit", "200")])
        while true {
            data += page["data"]?.array ?? []
            included += page["included"]?.array ?? []
            guard let next = page["links"]?["next"]?.string else { break }
            page = try await send("GET", next)
        }
        return (data, included)
    }

    /// Uploads a file in the parts App Store Connect returned in `uploadOperations`.
    ///
    /// Each operation names its method, address, headers, and the offset and length of its
    /// part. The parts are sent one after another.
    /// - Throws: ``APIError`` naming the part that failed; an operation that doesn't fit the file
    ///   fails before anything is sent.
    public func upload(_ file: Data, operations: [JSONValue]) async throws {
        var requests: [HTTPRequest] = []
        for (index, operation) in operations.enumerated() {
            guard let method = operation["method"]?.string,
                  let address = operation["url"]?.string, let url = URL(string: address),
                  let offset = operation["offset"]?.integer, let length = operation["length"]?.integer,
                  offset >= 0, length >= 0, offset + length <= file.count
            else {
                throw APIError(request: "upload part \(index + 1)", status: 0, details: ["the upload operation doesn't fit the file"])
            }
            var headers: [String: String] = [:]
            for header in operation["requestHeaders"]?.array ?? [] {
                if let name = header["name"]?.string, let value = header["value"]?.string {
                    headers[name] = value
                }
            }
            let part = file.subdata(in: file.startIndex + offset..<file.startIndex + offset + length)
            requests.append(HTTPRequest(method: method, url: url, headers: headers, body: part))
        }
        for (index, request) in requests.enumerated() {
            let response = try await transport.send(request)
            guard (200..<300).contains(response.status) else {
                throw APIError(request: "upload part \(index + 1) of \(requests.count)", status: response.status, details: [])
            }
        }
    }

    /// The `detail` (or `title`) of each error in an error response.
    static func details(_ body: Data) -> [String] {
        guard let document = try? JSONValue.parse(body) else { return [] }
        return (document["errors"]?.array ?? []).compactMap { error in
            let code = error["code"]?.string.map { "\($0): " } ?? ""
            return (error["detail"]?.string ?? error["title"]?.string).map { code + $0 }
        }
    }
}
