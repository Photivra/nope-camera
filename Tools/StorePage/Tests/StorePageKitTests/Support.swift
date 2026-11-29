import Foundation
import Synchronization
@testable import StorePageKit

/// A fixture's bytes.
func fixture(_ name: String) -> Data {
    let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")!
    return try! Data(contentsOf: url)
}

/// Answers requests from fixtures, by method and path (or full address for upload parts), and
/// records every request. A route given several responses answers them in turn and then repeats
/// the last. A request without a route gets a 404, which fails the run.
final class RecordedTransport: HTTPTransport {
    private let routes: Mutex<[String: [HTTPResponse]]>
    private let log = Mutex<[HTTPRequest]>([])

    init(_ routes: [String: [HTTPResponse]]) {
        self.routes = Mutex(routes)
    }

    /// The requests sent so far.
    var requests: [HTTPRequest] { log.withLock { $0 } }

    /// The "METHOD path" of each request sent so far.
    var sent: [String] { requests.map(Self.key) }

    static func key(_ request: HTTPRequest) -> String {
        let place = request.url.host == APIClient.base.host ? request.url.path : request.url.absoluteString
        return "\(request.method) \(place)"
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        log.withLock { $0.append(request) }
        let key = Self.key(request)
        return routes.withLock { routes in
            guard var answers = routes[key], let first = answers.first else {
                return HTTPResponse(status: 404, body: Data("{\"errors\":[{\"detail\":\"no recording for \(key)\"}]}".utf8))
            }
            if answers.count > 1 {
                answers.removeFirst()
                routes[key] = answers
            }
            return first
        }
    }
}

/// A 200 response with a fixture's body.
func ok(_ name: String) -> HTTPResponse { HTTPResponse(status: 200, body: fixture(name)) }
/// A 201 response with a fixture's body.
func created(_ name: String) -> HTTPResponse { HTTPResponse(status: 201, body: fixture(name)) }
/// A 204 response.
let noContent = HTTPResponse(status: 204)

/// Collects the report.
final class Collected: Output {
    private let lines = Mutex<[String]>([])
    func line(_ text: String) { lines.withLock { $0.append(text) } }
    var text: String { lines.withLock { $0.joined(separator: "\n") } }
}

/// The routes every compare and publish starts with: the app, an editable version and its
/// localization.
func baseRoutes(version: String = "versions-editable") -> [String: [HTTPResponse]] {
    [
        "GET /v1/apps": [ok("apps")],
        "GET /v1/apps/100/appStoreVersions": [ok(version)],
        "GET /v1/appStoreVersions/200/appStoreVersionLocalizations": [ok("version-localizations")],
        "GET /v1/apps/100/appInfos": [ok("app-infos")],
        "GET /v1/appInfos/401/appInfoLocalizations": [ok("app-info-localizations")],
    ]
}

/// A repository folder with the given store text files and screenshot files.
func repository(text: [String: String] = [:], screenshots: [String: Data] = [:]) throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("store-page-\(UUID().uuidString)")
    let metadata = root.appendingPathComponent("store/metadata/en-US")
    try FileManager.default.createDirectory(at: metadata, withIntermediateDirectories: true)
    for (name, value) in text {
        try Data((value + "\n").utf8).write(to: metadata.appendingPathComponent(name))
    }
    for (path, data) in screenshots {
        let file = root.appendingPathComponent("store/screenshots/en-US/\(path)")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
    }
    return root
}

/// A client with a fixed token.
func client(_ transport: RecordedTransport) -> APIClient {
    APIClient(transport: transport) { "test-token" }
}

/// The tool with no waiting between processing checks.
func tool(_ transport: RecordedTransport, _ output: Collected, maxPolls: Int = 5) -> StorePage {
    StorePage(api: client(transport), output: output, pause: {}, maxPolls: maxPolls)
}

/// The JSON body of a request.
func body(_ request: HTTPRequest) throws -> JSONValue {
    try JSONValue.parse(request.body ?? Data())
}

let group = "IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE"
