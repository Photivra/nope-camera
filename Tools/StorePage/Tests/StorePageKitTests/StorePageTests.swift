import CryptoKit
import Foundation
import Testing
@testable import StorePageKit

@Suite struct TextTests {
    @Test func compareprintsEachFieldAndChangesNothing() async throws {
        let transport = RecordedTransport(baseRoutes())
        let output = Collected()
        let root = try repository(text: [
            "name.txt": "Example Name",
            "subtitle.txt": "A new subtitle",
            "description.txt": "First line\nA new line\nLast line",
            "promotional_text.txt": "Same promotional text",
        ])
        let count = try await tool(transport, output).run(Options(mode: .compare, version: "1.1.0", send: .text, root: root))

        #expect(count == 2)
        let text = output.text
        #expect(text.contains("com.photivra.nope 1.1.0: PREPARE_FOR_SUBMISSION"))
        #expect(text.contains("same    name.txt"))
        #expect(text.contains("differs subtitle.txt\n    App Store Connect: An old subtitle\n    repository:        A new subtitle"))
        #expect(text.contains("differs description.txt\n    - An old line\n    + A new line"))
        #expect(text.contains("same    promotional_text.txt"))
        #expect(text.contains("skip    keywords.txt"))
        #expect(text.contains("compared: 2 difference(s); nothing was changed"))
        #expect(transport.requests.allSatisfy { $0.method == "GET" })
        #expect(transport.requests.allSatisfy { $0.headers["Authorization"] == "Bearer test-token" })
    }

    @Test func publishWritesOnlyTheFieldsThatDiffer() async throws {
        var routes = baseRoutes()
        routes["PATCH /v1/appInfoLocalizations/500"] = [ok("app-info-localizations")]
        routes["PATCH /v1/appStoreVersionLocalizations/300"] = [ok("version-localizations")]
        routes["PATCH /v1/appStoreVersions/200"] = [ok("versions-editable")]
        let transport = RecordedTransport(routes)
        let root = try repository(text: [
            "name.txt": "Example Name",
            "subtitle.txt": "A new subtitle",
            "keywords.txt": "raw,dng,privacy",
            "copyright.txt": "2026 Example",
        ])
        let count = try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .text, root: root))

        #expect(count == 2)
        let patches = transport.requests.filter { $0.method == "PATCH" }
        #expect(patches.map(RecordedTransport.key) == [
            "PATCH /v1/appInfoLocalizations/500", "PATCH /v1/appStoreVersionLocalizations/300",
        ])
        #expect(try body(patches[0]) == .object(["data": .object([
            "type": .string("appInfoLocalizations"), "id": .string("500"),
            "attributes": .object(["subtitle": .string("A new subtitle")]),
        ])]))
        #expect(try body(patches[1])["data"]?["attributes"] == .object(["keywords": .string("raw,dng,privacy")]))
    }

    @Test func publishRefusesAVersionThatCantBeEdited() async throws {
        let transport = RecordedTransport(baseRoutes(version: "versions-waiting"))
        let root = try repository(text: ["subtitle.txt": "A new subtitle"])
        await #expect(throws: StorePageError.self) {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .both, root: root))
        }
        #expect(transport.requests.allSatisfy { $0.method == "GET" })
        #expect(!transport.sent.contains("GET /v1/appStoreVersions/200/appStoreVersionLocalizations"))
    }

    @Test func compareStillWorksOnAVersionThatCantBeEdited() async throws {
        let transport = RecordedTransport(baseRoutes(version: "versions-waiting"))
        let output = Collected()
        let root = try repository(text: ["subtitle.txt": "An old subtitle"])
        let count = try await tool(transport, output).run(Options(mode: .compare, version: "1.1.0", send: .text, root: root))
        #expect(count == 0)
        #expect(output.text.contains("WAITING_FOR_REVIEW"))
    }

    @Test func aFieldOverItsLimitStopsBeforeAnyRequest() async throws {
        let transport = RecordedTransport(baseRoutes())
        let root = try repository(text: ["subtitle.txt": String(repeating: "x", count: 31)])
        do {
            try await tool(transport, Collected()).run(Options(mode: .compare, version: "1.1.0", send: .text, root: root))
            Issue.record("expected an error")
        } catch let error as StorePageError {
            #expect(error.description.contains("subtitle.txt has 31 characters; the limit is 30"))
        }
        #expect(transport.requests.isEmpty)
    }

    @Test func aMissingVersionIsNeverCreated() async throws {
        let transport = RecordedTransport(baseRoutes(version: "versions-none"))
        let root = try repository(text: ["subtitle.txt": "A"])
        await #expect(throws: StorePageError.self) {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .text, root: root))
        }
        #expect(transport.requests.allSatisfy { $0.method == "GET" })
    }

    @Test func anAPIErrorCarriesApplesDetailAndNoToken() async throws {
        var routes = baseRoutes()
        routes["PATCH /v1/appInfoLocalizations/500"] = [HTTPResponse(status: 409, body: fixture("error-409"))]
        let transport = RecordedTransport(routes)
        let root = try repository(text: ["subtitle.txt": "A new subtitle"])
        do {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .text, root: root))
            Issue.record("expected an error")
        } catch let error as APIError {
            #expect(error.status == 409)
            #expect(error.description == "PATCH /v1/appInfoLocalizations/500 failed with status 409: STATE_ERROR.INVALID_STATE: The version can't be edited in its current state.")
            #expect(!error.description.contains("test-token"))
        }
    }

    @Test func limitsFollowTheStoresRules() {
        let text = StoreText(values: [
            .name: String(repeating: "n", count: 30),
            .keywords: String(repeating: "é", count: 51),
            .promotionalText: String(repeating: "p", count: 171),
            .supportURL: "http://example.com",
            .copyright: "",
        ])
        let problems = text.problems()
        #expect(problems.contains("keywords.txt has 102 bytes; the limit is 100"))
        #expect(problems.contains("promotional_text.txt has 171 characters; the limit is 170"))
        #expect(problems.contains("support_url.txt must be an https:// address"))
        #expect(problems.contains("copyright.txt is empty"))
        #expect(!problems.contains { $0.hasPrefix("name.txt") })
    }

    @Test func theRepositorysOwnListingIsWithinTheLimits() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let text = try StoreText.read(folder: root.appendingPathComponent("store/metadata/en-US"))
        #expect(text.values[.name] == "Photivra Nope Camera")
        #expect(text.problems() == [])
    }

    @Test func lineDifferencesListOnlyChangedLines() {
        #expect(LineDifference.lines(old: "a\nb\nc", new: "a\nx\nc\nd") == ["- b", "+ x", "+ d"])
        #expect(LineDifference.lines(old: "same", new: "same") == [])
        #expect(LineDifference.lines(old: "a\nc", new: "a\nb\nc") == ["+ b"])
        #expect(LineDifference.lines(old: "a\nb\nc", new: "a\nc") == ["- b"])
        #expect(LineDifference.lines(old: "a\nb", new: "x\ny") == ["- a", "- b", "+ x", "+ y"])
    }

    /// An empty text has no lines, so an empty field lists no removed empty line
    /// (docs/plans/1.1.0-final.md, 3.31, item 2).
    @Test func anEmptyTextHasNoLines() {
        #expect(LineDifference.lines(old: "", new: "a") == ["+ a"])
        #expect(LineDifference.lines(old: "", new: "a\nb") == ["+ a", "+ b"])
        #expect(LineDifference.lines(old: "a", new: "") == ["- a"])
        #expect(LineDifference.lines(old: "", new: "") == [])
    }

    /// Old lines left after the new text is used up are removed (the `j == b.count` guard).
    @Test func oldLinesLeftAfterTheNewTextAreRemoved() {
        #expect(LineDifference.lines(old: "a\nb", new: "a") == ["- b"])
        #expect(LineDifference.lines(old: "a\nb\nc", new: "a") == ["- b", "- c"])
    }
}

@Suite struct MediaTests {
    let png = Data("PNGDATA!".utf8)

    func uploadRoutes(processing: [HTTPResponse]) -> [String: [HTTPResponse]] {
        var routes = baseRoutes()
        routes["GET /v1/appStoreVersionLocalizations/300/placements"] = [ok("placements-one"), ok("placements-all")]
        routes["GET /v1/apps/100/assetLibrary"] = [ok("asset-library")]
        routes["GET /v1/appAssetLibraryRefData"] = [ok("reference-data")]
        routes["GET /v1/appAssetLibraries/lib-1/images"] = [ok("images-none")]
        routes["POST /v1/appAssetLibraryImages"] = [created("image-reserved")]
        routes["PUT https://upload.example.invalid/part-1"] = [noContent]
        routes["PUT https://upload.example.invalid/part-2"] = [noContent]
        routes["PATCH /v1/appAssetLibraryImages/img-new"] = [ok("image-committed")]
        routes["GET /v1/appAssetLibraryImages/img-new"] = processing
        routes["DELETE /v1/appAssetLibraryPlacements/p-old"] = [noContent]
        routes["POST /v1/appAssetLibraryPlacements"] = [created("placement-created")]
        routes["POST /v1/appAssetLibraryPlacementOrderingRequests"] = [created("ordering-created")]
        return routes
    }

    @Test func compareListsEachRowByFileAndChecksum() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: []))
        let output = Collected()
        let root = try repository(screenshots: ["\(group)/01-camera.png": png])
        let count = try await tool(transport, output).run(Options(mode: .compare, version: "1.1.0", send: .screenshots, root: root))

        #expect(count == 1)
        let sha = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined()
        #expect(output.text.contains("differs \(group) screenshots\n    App Store Connect:\n      1. Placed by hand\n    repository:\n      1. 01-camera.png sha256:\(sha)"))
        #expect(output.text.contains("left    IPAD_EXAMPLE_PROFILE screenshots: shown in App Store Connect, no folder in the repository"))
        #expect(transport.requests.allSatisfy { $0.method == "GET" })
        let filtered = try #require(transport.requests.first { $0.url.path.hasSuffix("/placements") })
        let query = URLComponents(url: filtered.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(query.contains(URLQueryItem(name: "filter[placementGroup]", value: group)))
        #expect(query.contains(URLQueryItem(name: "sort", value: "placementGroupPosition")))
    }

    @Test func publishUploadsChecksAndThenReplacesTheRow() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: [ok("image-processing"), ok("image-ready")]))
        let root = try repository(screenshots: ["\(group)/01-camera.png": png, "\(group)/02-settings.png": png])
        let count = try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .screenshots, root: root))
        #expect(count == 1)

        let changes = transport.sent.filter { !$0.hasPrefix("GET") }
        #expect(changes == [
            "POST /v1/appAssetLibraryImages", "PUT https://upload.example.invalid/part-1", "PUT https://upload.example.invalid/part-2",
            "PATCH /v1/appAssetLibraryImages/img-new",
            "POST /v1/appAssetLibraryImages", "PUT https://upload.example.invalid/part-1", "PUT https://upload.example.invalid/part-2",
            "PATCH /v1/appAssetLibraryImages/img-new",
            "DELETE /v1/appAssetLibraryPlacements/p-old",
            "POST /v1/appAssetLibraryPlacements", "POST /v1/appAssetLibraryPlacements",
            "POST /v1/appAssetLibraryPlacementOrderingRequests",
        ])
        let parts = transport.requests.filter { $0.method == "PUT" }
        #expect(parts[0].body == Data("PNGD".utf8) && parts[1].body == Data("ATA!".utf8))
        #expect(parts.allSatisfy { $0.headers["Authorization"] == nil && $0.headers["Content-Type"] == "image/png" })

        let reservation = try body(try #require(transport.requests.first { $0.method == "POST" }))
        #expect(reservation["data"]?["attributes"]?["fileSize"] == .integer(8))
        #expect(reservation["data"]?["attributes"]?["category"] == .string("APP_SCREENSHOTS_AND_PREVIEWS"))
        #expect(reservation["data"]?["relationships"]?["assetLibrary"]?["data"]?["id"] == .string("lib-1"))
        let commit = try body(try #require(transport.requests.first { $0.method == "PATCH" }))
        #expect(commit["data"]?["attributes"] == .object(["uploaded": .bool(true)]))
        let placement = try body(try #require(transport.requests.first { RecordedTransport.key($0) == "POST /v1/appAssetLibraryPlacements" }))
        #expect(placement["data"]?["attributes"] == .object([
            "placementType": .string("APP_SCREENSHOT"), "placementGroup": .string(group),
        ]))
        #expect(placement["data"]?["relationships"]?["appStoreVersionLocalization"]?["data"]?["id"] == .string("300"))
        let ordering = try body(try #require(transport.requests.last))
        #expect(ordering["data"]?["relationships"]?["orderedPlacements"]?["data"]?.array?.count == 2)
    }

    @Test func aFailedUploadPartRemovesNothing() async throws {
        var routes = uploadRoutes(processing: [ok("image-ready")])
        routes["PUT https://upload.example.invalid/part-2"] = [HTTPResponse(status: 500)]
        let transport = RecordedTransport(routes)
        let root = try repository(screenshots: ["\(group)/01-camera.png": png])
        do {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .screenshots, root: root))
            Issue.record("expected an error")
        } catch let error as APIError {
            #expect(error.request == "upload part 2 of 2")
        }
        #expect(!transport.sent.contains { $0.hasPrefix("PATCH") || $0.hasPrefix("DELETE") })
        #expect(!transport.sent.contains("POST /v1/appAssetLibraryPlacements"))
    }

    @Test func aFileMatchedToTheWrongSizeRemovesNothing() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: [ok("image-wrong-size")]))
        let root = try repository(screenshots: ["\(group)/01-camera.png": png])
        do {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .screenshots, root: root))
            Issue.record("expected an error")
        } catch let error as StorePageError {
            #expect(error.description.contains("matched App Store Connect's specification spec-ipad"))
        }
        #expect(!transport.sent.contains { $0.hasPrefix("DELETE") })
    }

    @Test func aFailedProcessingSaysWhy() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: [ok("image-failed")]))
        let root = try repository(screenshots: ["\(group)/01-camera.png": png])
        do {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .screenshots, root: root))
            Issue.record("expected an error")
        } catch let error as StorePageError {
            #expect(error.description.contains("IMAGE_INCORRECT_DIMENSIONS"))
        }
        #expect(!transport.sent.contains { $0.hasPrefix("DELETE") })
    }

    @Test func processingThatNeverEndsGivesUp() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: [ok("image-processing")]))
        let root = try repository(screenshots: ["\(group)/01-camera.png": png])
        await #expect(throws: StorePageError.self) {
            try await tool(transport, Collected(), maxPolls: 3).run(Options(mode: .publish, version: "1.1.0", send: .screenshots, root: root))
        }
        #expect(transport.sent.filter { $0 == "GET /v1/appAssetLibraryImages/img-new" }.count == 3)
    }

    @Test func aGroupTheStoreDoesntListIsRefusedBeforeAnyUpload() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: []))
        let root = try repository(screenshots: ["IPHONE_UNKNOWN_PROFILE/01-camera.png": png])
        do {
            try await tool(transport, Collected()).run(Options(mode: .publish, version: "1.1.0", send: .screenshots, root: root))
            Issue.record("expected an error")
        } catch let error as StorePageError {
            #expect(error.description.contains("IPHONE_UNKNOWN_PROFILE isn't a placement group App Store Connect accepts"))
        }
        #expect(transport.sent.allSatisfy { $0.hasPrefix("GET") })
    }

    @Test func tooManyScreenshotsInARowStopBeforeAnyRequest() async throws {
        let transport = RecordedTransport(uploadRoutes(processing: []))
        var files: [String: Data] = [:]
        for index in 1...11 { files["\(group)/\(String(format: "%02d", index)).png"] = png }
        let root = try repository(screenshots: files)
        await #expect(throws: StorePageError.self) {
            try await tool(transport, Collected()).run(Options(mode: .compare, version: "1.1.0", send: .screenshots, root: root))
        }
        #expect(transport.requests.isEmpty)
    }

    @Test func theReferenceModeListsGroupsAndSizes() async throws {
        let transport = RecordedTransport(["GET /v1/appAssetLibraryRefData": [ok("reference-data")]])
        let output = Collected()
        try await tool(transport, output).run(Options(mode: .reference, version: "", send: .both, root: URL(fileURLWithPath: "/")))
        #expect(output.text == """
            \(group)  IOS  IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY
                APP_SCREENSHOT: 1290x2796, 1320x2868
                APP_PREVIEW: 886x1920
            """)
    }
}

@Suite struct TokenAndCommandTests {
    @Test func theTokenIsAnES256JWTWithApplesClaims() throws {
        let privateKey = P256.Signing.PrivateKey()
        let key = try APIKey(keyID: "ABC123DEFG", issuerID: "00000000-0000-0000-0000-000000000000", pem: privateKey.pemRepresentation)
        let token = try Token.make(key: key, now: Date(timeIntervalSince1970: 1_800_000_000))
        let parts = token.split(separator: ".").map(String.init)
        #expect(parts.count == 3)
        func decode(_ part: String) throws -> Data {
            var base64 = part.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            while base64.count % 4 != 0 { base64 += "=" }
            return try #require(Data(base64Encoded: base64))
        }
        #expect(try JSONValue.parse(decode(parts[0])) == .object([
            "alg": .string("ES256"), "kid": .string("ABC123DEFG"), "typ": .string("JWT"),
        ]))
        #expect(try JSONValue.parse(decode(parts[1])) == .object([
            "aud": .string("appstoreconnect-v1"), "iss": .string("00000000-0000-0000-0000-000000000000"),
            "iat": .integer(1_800_000_000), "exp": .integer(1_800_000_900),
        ]))
        let signature = try P256.Signing.ECDSASignature(rawRepresentation: decode(parts[2]))
        #expect(privateKey.publicKey.isValidSignature(signature, for: Data("\(parts[0]).\(parts[1])".utf8)))
    }

    @Test func aKeyThatIsntP256IsRefused() {
        #expect(throws: (any Error).self) { _ = try APIKey(keyID: "A", issuerID: "B", pem: "not a key") }
    }

    @Test func theCommandParsesItsOptions() throws {
        let here = URL(fileURLWithPath: "/repo")
        let options = try Command.parse(["publish", "--version", "1.1.0", "--send", "text"], currentDirectory: here)
        #expect(options.mode == .publish && options.version == "1.1.0" && options.send == .text && options.locale == "en-US")
        #expect(try Command.parse(["reference"], currentDirectory: here).mode == .reference)
        #expect(throws: StorePageError.self) { _ = try Command.parse(["compare"], currentDirectory: here) }
        #expect(throws: StorePageError.self) { _ = try Command.parse(["submit", "--version", "1.1.0"], currentDirectory: here) }
        #expect(throws: StorePageError.self) { _ = try Command.parse(["compare", "--version", "1.1.0", "--send", "all"], currentDirectory: here) }
        #expect(throws: StorePageError.self) { _ = try Command.parse(["compare", "--version"], currentDirectory: here) }
    }

    @Test func aMissingSecretIsNamed() {
        do {
            _ = try Command.key(from: ["ASC_KEY_ID": "A", "ASC_ISSUER_ID": "B"])
            Issue.record("expected an error")
        } catch {
            #expect("\(error)" == "ASC_KEY_P8 is not set (an app-store environment secret)")
        }
    }

    @Test func aVersionThatIsntSemanticIsRefused() async throws {
        let transport = RecordedTransport([:])
        await #expect(throws: StorePageError.self) {
            try await tool(transport, Collected()).run(Options(mode: .compare, version: "1.1", send: .text, root: URL(fileURLWithPath: "/")))
        }
        #expect(transport.requests.isEmpty)
    }

    @Test func listsFollowTheNextPage() async throws {
        let first = Data(#"{"data":[{"id":"1"}],"links":{"next":"https://api.appstoreconnect.apple.com/v1/apps/100/appInfos?cursor=2"}}"#.utf8)
        let second = Data(#"{"data":[{"id":"2"}],"links":{}}"#.utf8)
        let transport = RecordedTransport(["GET /v1/apps/100/appInfos": [HTTPResponse(status: 200, body: first), HTTPResponse(status: 200, body: second)]])
        let result = try await client(transport).list("/v1/apps/100/appInfos")
        #expect(result.data.compactMap { $0["id"]?.string } == ["1", "2"])
    }

    @Test func aNextPageOutsideTheAPIIsRefused() async throws {
        let first = Data(#"{"data":[],"links":{"next":"https://elsewhere.example/v1/x"}}"#.utf8)
        let transport = RecordedTransport(["GET /v1/apps": [HTTPResponse(status: 200, body: first)]])
        await #expect(throws: APIError.self) { try await client(transport).list("/v1/apps") }
        #expect(transport.requests.count == 1)
    }
}
