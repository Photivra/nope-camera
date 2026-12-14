import Foundation

/// Where the tool's report goes.
public protocol Output: Sendable {
    /// Writes one line.
    func line(_ text: String)
}

/// Writes the report to standard output. This is a command-line tool's own output, not app
/// logging: the app's logging rule (`Logger`, private values) is for app code.
public struct StandardOutput: Output {
    /// Creates the output.
    public init() {}

    /// Writes `text` and a line break to standard output.
    public func line(_ text: String) {
        FileHandle.standardOutput.write(Data((text + "\n").utf8))
    }
}

/// What a run does.
public enum Mode: String, Sendable, CaseIterable {
    /// Prints the differences between the repository and App Store Connect, and changes nothing.
    case compare
    /// Writes the repository's text and pictures to the version being prepared.
    case publish
    /// Prints App Store Connect's placement groups and their picture sizes, and changes nothing.
    case reference
}

/// What a compare or publish covers.
public enum Send: String, Sendable, CaseIterable {
    case text, screenshots, both

    var includesText: Bool { self != .screenshots }
    var includesMedia: Bool { self != .text }
}

/// A run's options.
public struct Options: Sendable {
    /// Compare, publish or reference.
    public var mode: Mode
    /// The version being prepared, `MAJOR.MINOR.PATCH`; it must already exist in App Store Connect.
    public var version: String
    /// Text, screenshots or both.
    public var send: Send
    /// The App Store locale, which is also the folder name under `store/metadata/` and
    /// `store/screenshots/`.
    public var locale: String
    /// The app's bundle identifier.
    public var bundleIdentifier: String
    /// The repository's root.
    public var root: URL

    /// Creates options; the locale is `en-US` and the app `com.photivra.nope` unless given.
    public init(
        mode: Mode, version: String, send: Send, root: URL,
        locale: String = "en-US", bundleIdentifier: String = "com.photivra.nope"
    ) {
        self.mode = mode
        self.version = version
        self.send = send
        self.root = root
        self.locale = locale
        self.bundleIdentifier = bundleIdentifier
    }
}

/// An error the tool stops with: a refusal or a problem in the repository or in App Store Connect.
public struct StorePageError: Error, Equatable, CustomStringConvertible {
    /// What went wrong and what to do.
    public let description: String

    init(_ description: String) {
        self.description = description
    }
}

/// Compares and publishes the store page (issue #161; Tools/StorePage/README.md).
///
/// It never creates a version or a localization, never submits anything for review, and never
/// touches App Privacy, the age rating or pricing: those stay the maintainer's, by hand
/// (AGENTS.md, rule 5). Publishing writes only to a version that can still be edited, and uploads
/// and checks every new picture before it removes any picture App Store Connect shows.
public struct StorePage: Sendable {
    /// The version states in which publishing may change the version's text and pictures: Apple,
    /// "App and submission statuses", the states in which metadata can be edited, without the
    /// states in which a submission is waiting or in review.
    /// https://developer.apple.com/help/app-store-connect/reference/app-and-submission-statuses/
    public static let editableVersionStates: Set<String> = [
        "PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY",
    ]
    /// The app information states in which publishing may change the name, subtitle and privacy
    /// policy address (the same rule applied to `AppInfo`'s `state`).
    public static let editableAppInfoStates: Set<String> = ["PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED"]
    /// Asset states after processing succeeded (Apple, "Understanding the App Asset Library").
    static let readyAssetStates: Set<String> = [
        "PREPARE_FOR_SUBMISSION", "READY_FOR_REVIEW", "WAITING_FOR_REVIEW", "IN_REVIEW", "ACCEPTED", "APPROVED",
    ]

    let api: APIClient
    let output: any Output
    let pause: @Sendable () async throws -> Void
    let maxPolls: Int

    /// Creates the tool.
    /// - Parameters:
    ///   - api: the API client.
    ///   - output: where the report goes.
    ///   - pause: waits between two reads of an asset that is being processed (5 seconds).
    ///   - maxPolls: how many reads to wait for processing before giving up (120, 10 minutes).
    public init(
        api: APIClient, output: any Output,
        pause: @escaping @Sendable () async throws -> Void = { try await Task.sleep(for: .seconds(5)) },
        maxPolls: Int = 120
    ) {
        self.api = api
        self.output = output
        self.pause = pause
        self.maxPolls = maxPolls
    }

    /// Runs a compare, a publish or a reference listing.
    /// - Returns: the number of fields and picture rows that differ (compare) or were written
    ///   (publish); 0 for a reference listing.
    /// - Throws: ``StorePageError`` for a refusal or a problem found before anything is written;
    ///   ``APIError`` for a failed request.
    @discardableResult
    public func run(_ options: Options) async throws -> Int {
        if options.mode == .reference {
            try await printReference()
            return 0
        }
        guard options.version.range(of: "^[0-9]+\\.[0-9]+\\.[0-9]+$", options: .regularExpression) != nil else {
            throw StorePageError("the version must be MAJOR.MINOR.PATCH, not \(options.version)")
        }
        let publish = options.mode == .publish
        var text: StoreText?
        if options.send.includesText {
            text = try StoreText.read(folder: options.root.appendingPathComponent("store/metadata/\(options.locale)"))
        }
        var media: StoreMedia?
        if options.send.includesMedia {
            media = try StoreMedia.read(folder: options.root.appendingPathComponent("store/screenshots/\(options.locale)"))
        }
        let problems = (text?.problems() ?? []) + (media?.problems() ?? [])
        guard problems.isEmpty else {
            throw StorePageError("the repository's store page has problems:\n  " + problems.joined(separator: "\n  "))
        }

        let app = try await findApp(options.bundleIdentifier)
        let version = try await findVersion(options.version, app: app)
        let state = Self.state(of: version)
        output.line("\(options.bundleIdentifier) \(options.version): \(state)")
        if publish && !Self.editableVersionStates.contains(state) {
            throw StorePageError("refused: version \(options.version) is \(state), which can't be edited; publish writes only to a version in "
                + Self.editableVersionStates.sorted().joined(separator: ", "))
        }
        let versionID = version["id"]?.string ?? ""
        let localizations = try await api.list("/v1/appStoreVersions/\(versionID)/appStoreVersionLocalizations").data
        guard let localization = localizations.first(where: { $0["attributes"]?["locale"]?.string == options.locale }) else {
            throw StorePageError("version \(options.version) has no \(options.locale) localization; add it in App Store Connect")
        }

        var count = 0
        if let text {
            count += try await syncText(text, app: app, version: version, localization: localization, locale: options.locale, publish: publish)
        }
        if let media {
            count += try await syncMedia(media, app: app, localization: localization["id"]?.string ?? "", publish: publish)
        }
        output.line(publish ? "published: \(count) change(s)" : "compared: \(count) difference(s); nothing was changed")
        return count
    }

    // MARK: - Finding the app and version

    func findApp(_ bundleIdentifier: String) async throws -> String {
        let apps = try await api.send("GET", "/v1/apps", query: [("filter[bundleId]", bundleIdentifier)])
        guard let id = apps["data"]?.array?.first?["id"]?.string else {
            throw StorePageError("App Store Connect has no app \(bundleIdentifier) that this key can see")
        }
        return id
    }

    func findVersion(_ versionString: String, app: String) async throws -> JSONValue {
        let versions = try await api.send(
            "GET", "/v1/apps/\(app)/appStoreVersions",
            query: [("filter[versionString]", versionString), ("filter[platform]", "IOS")])
        guard let version = versions["data"]?.array?.first else {
            throw StorePageError("App Store Connect has no iOS version \(versionString); create it there (the tool never creates a version)")
        }
        return version
    }

    /// A resource's state: `appVersionState` (or `state`), else the deprecated `appStoreState`.
    static func state(of resource: JSONValue) -> String {
        let attributes = resource["attributes"]
        return attributes?["appVersionState"]?.string ?? attributes?["state"]?.string
            ?? attributes?["appStoreState"]?.string ?? "UNKNOWN"
    }

    // MARK: - Text

    func syncText(
        _ text: StoreText, app: String, version: JSONValue, localization: JSONValue, locale: String, publish: Bool
    ) async throws -> Int {
        var infoLocalization: JSONValue?
        if text.values.keys.contains(where: { $0.resource == .appInfoLocalization }) {
            let infos = try await api.list("/v1/apps/\(app)/appInfos").data
            guard let info = infos.first(where: { Self.editableAppInfoStates.contains(Self.state(of: $0)) }) ?? infos.first else {
                throw StorePageError("App Store Connect has no app information for this app")
            }
            let state = Self.state(of: info)
            if publish && !Self.editableAppInfoStates.contains(state) {
                throw StorePageError("refused: the app information is \(state), so the name, subtitle and privacy policy address can't be edited")
            }
            let infoLocalizations = try await api.list("/v1/appInfos/\(info["id"]?.string ?? "")/appInfoLocalizations").data
            infoLocalization = infoLocalizations.first { $0["attributes"]?["locale"]?.string == locale }
            guard infoLocalization != nil else {
                throw StorePageError("the app information has no \(locale) localization; add it in App Store Connect")
            }
        }

        var changes: [(type: String, resource: JSONValue, attributes: [String: JSONValue])] = []
        func record(_ type: String, _ resource: JSONValue, _ attribute: String, _ value: String) {
            if let index = changes.firstIndex(where: { $0.type == type }) {
                changes[index].attributes[attribute] = .string(value)
            } else {
                changes.append((type, resource, [attribute: .string(value)]))
            }
        }

        var differences = 0
        for field in TextField.allCases {
            guard let wanted = text.values[field] else {
                output.line("skip    \(field.fileName): no file in the repository, left as App Store Connect has it")
                continue
            }
            let type: String
            let resource: JSONValue
            switch field.resource {
            case .appInfoLocalization:
                type = "appInfoLocalizations"
                resource = infoLocalization ?? .null
            case .versionLocalization:
                type = "appStoreVersionLocalizations"
                resource = localization
            case .version:
                type = "appStoreVersions"
                resource = version
            }
            let current = resource["attributes"]?[field.attribute]?.string ?? ""
            if current == wanted {
                output.line("same    \(field.fileName)")
                continue
            }
            differences += 1
            output.line("differs \(field.fileName)")
            if current.contains("\n") || wanted.contains("\n") {
                for line in LineDifference.lines(old: current, new: wanted) {
                    output.line("    " + line)
                }
            } else {
                output.line("    App Store Connect: \(current.isEmpty ? "(empty)" : current)")
                output.line("    repository:        \(wanted)")
            }
            record(type, resource, field.attribute, wanted)
        }

        if publish {
            for change in changes {
                let id = change.resource["id"]?.string ?? ""
                try await api.send("PATCH", "/v1/\(change.type)/\(id)", body: .object([
                    "data": .object(["type": .string(change.type), "id": .string(id), "attributes": .object(change.attributes)]),
                ]))
                output.line("wrote   \(change.attributes.keys.sorted().joined(separator: ", ")) (\(change.type))")
            }
        }
        return differences
    }

    // MARK: - Screenshots and previews

    /// One placement App Store Connect shows: its ID and its asset's reference name.
    struct Placement: Equatable {
        let id: String
        let referenceName: String?
    }

    func syncMedia(_ media: StoreMedia, app: String, localization: String, publish: Bool) async throws -> Int {
        let path = "/v1/appStoreVersionLocalizations/\(localization)/placements"
        var remote: [MediaSlot: [Placement]] = [:]
        for slot in media.files.keys {
            remote[slot] = try await placements(path, slot: slot)
        }
        // Rows App Store Connect shows that the repository has no folder for are left alone.
        let all = try await api.list(path).data
        let others = Set(all.compactMap { placement -> MediaSlot? in
            let attributes = placement["attributes"]
            guard let type = attributes?["placementType"]?.string, let group = attributes?["placementGroup"]?.string,
                  let kind = MediaKind.allCases.first(where: { $0.placementType == type }) else { return nil }
            return MediaSlot(group: group, kind: kind)
        }).subtracting(media.files.keys)

        var differing: [MediaSlot] = []
        for slot in media.files.keys.sorted() {
            let wanted = (media.files[slot] ?? []).map(\.referenceName)
            let current = (remote[slot] ?? []).map { $0.referenceName ?? "(an asset without a reference name, placed by hand)" }
            if wanted == current {
                output.line("same    \(slot): \(wanted.count) file(s)")
                continue
            }
            differing.append(slot)
            output.line("differs \(slot)")
            output.line("    App Store Connect:")
            for (index, name) in current.enumerated() { output.line("      \(index + 1). \(name)") }
            if current.isEmpty { output.line("      (none)") }
            output.line("    repository:")
            for (index, name) in wanted.enumerated() { output.line("      \(index + 1). \(name)") }
        }
        for slot in others.sorted() {
            output.line("left    \(slot): shown in App Store Connect, no folder in the repository")
        }
        guard publish, !differing.isEmpty else { return differing.count }

        let library = try await api.send("GET", "/v1/apps/\(app)/assetLibrary")
        guard let libraryID = library["data"]?["id"]?.string else {
            throw StorePageError("App Store Connect returned no asset library for this app")
        }
        let reference = try await referenceData()

        // 1. Every new file uploaded, processed and matched to a size its group accepts, before
        //    anything App Store Connect shows is removed.
        var assets: [MediaSlot: [String]] = [:]
        for slot in differing {
            let accepted = try Self.acceptedSpecs(reference, slot: slot)
            for file in media.files[slot] ?? [] {
                let id = try await asset(for: file, library: libraryID, accepted: accepted)
                assets[slot, default: []].append(id)
            }
        }

        // 2. Each differing row replaced and put in the repository's order.
        for slot in differing {
            for old in remote[slot] ?? [] {
                try await api.send("DELETE", "/v1/appAssetLibraryPlacements/\(old.id)")
            }
            var created: [JSONValue] = []
            for assetID in assets[slot] ?? [] {
                let placement = try await api.send("POST", "/v1/appAssetLibraryPlacements", body: .object([
                    "data": .object([
                        "type": .string("appAssetLibraryPlacements"),
                        "attributes": .object([
                            "placementType": .string(slot.kind.placementType), "placementGroup": .string(slot.group),
                        ]),
                        "relationships": .object([
                            slot.kind.relationship: Self.link(slot.kind.assetType, assetID),
                            "appStoreVersionLocalization": Self.link("appStoreVersionLocalizations", localization),
                        ]),
                    ]),
                ]))
                created.append(.object(["type": .string("appAssetLibraryPlacements"), "id": placement["data"]?["id"] ?? .null]))
            }
            if created.count > 1 {
                try await api.send("POST", "/v1/appAssetLibraryPlacementOrderingRequests", body: .object([
                    "data": .object([
                        "type": .string("appAssetLibraryPlacementOrderingRequests"),
                        "attributes": .object(["placementGroup": .string(slot.group)]),
                        "relationships": .object([
                            "orderedPlacements": .object(["data": .array(created)]),
                            "appStoreVersionLocalization": Self.link("appStoreVersionLocalizations", localization),
                        ]),
                    ]),
                ]))
            }
            output.line("wrote   \(slot): \(created.count) file(s)")
        }
        return differing.count
    }

    /// The placements of one row, in display order, with their assets' reference names.
    func placements(_ path: String, slot: MediaSlot) async throws -> [Placement] {
        let result = try await api.list(path, query: [
            ("filter[placementType]", slot.kind.placementType), ("filter[placementGroup]", slot.group),
            ("sort", "placementGroupPosition"), ("include", slot.kind.relationship),
        ])
        var names: [String: String] = [:]
        for asset in result.included {
            if let id = asset["id"]?.string, let name = asset["attributes"]?["referenceName"]?.string {
                names[id] = name
            }
        }
        return result.data.compactMap { placement in
            guard let id = placement["id"]?.string else { return nil }
            let assetID = placement["relationships"]?[slot.kind.relationship]?["data"]?["id"]?.string
            return Placement(id: id, referenceName: assetID.flatMap { names[$0] })
        }
    }

    /// The ID of a processed asset holding `file`: one the library already has under the same
    /// reference name, or a new upload.
    func asset(for file: MediaFile, library: String, accepted: Set<String>) async throws -> String {
        let existing = try await api.list("/v1/appAssetLibraries/\(library)/\(file.kind == .screenshot ? "images" : "videos")",
                                          query: [("filter[referenceName]", file.referenceName)]).data
        if let ready = existing.first(where: { Self.readyAssetStates.contains(Self.state(of: $0)) }),
           let id = ready["id"]?.string {
            try Self.checkSpec(ready, file: file, accepted: accepted)
            output.line("reuse   \(file.group)/\(file.fileName)")
            return id
        }

        output.line("upload  \(file.group)/\(file.fileName) (\(file.data.count) bytes)")
        // A preview's poster frame (`previewFrameTimeCode`) is left to App Store Connect's default.
        let attributes: [String: JSONValue] = [
            "fileName": .string(file.fileName), "fileSize": .integer(file.data.count),
            "category": .string("APP_SCREENSHOTS_AND_PREVIEWS"), "referenceName": .string(file.referenceName),
        ]
        let reservation = try await api.send("POST", "/v1/\(file.kind.assetType)", body: .object([
            "data": .object([
                "type": .string(file.kind.assetType),
                "attributes": .object(attributes),
                "relationships": .object(["assetLibrary": Self.link("appAssetLibraries", library)]),
            ]),
        ]))
        guard let id = reservation["data"]?["id"]?.string else {
            throw StorePageError("App Store Connect returned no ID for the reservation of \(file.fileName)")
        }
        try await api.upload(file.data, operations: reservation["data"]?["attributes"]?["uploadOperations"]?.array ?? [])
        try await api.send("PATCH", "/v1/\(file.kind.assetType)/\(id)", body: .object([
            "data": .object([
                "type": .string(file.kind.assetType), "id": .string(id),
                "attributes": .object(["uploaded": .bool(true)]),
            ]),
        ]))

        for _ in 0..<maxPolls {
            let current = try await api.send("GET", "/v1/\(file.kind.assetType)/\(id)")["data"] ?? .null
            let state = Self.state(of: current)
            if Self.readyAssetStates.contains(state) {
                try Self.checkSpec(current, file: file, accepted: accepted)
                return id
            }
            if state == "FAILED" {
                var details = "no details"
                if let stateDetails = current["attributes"]?["stateDetails"], let data = try? stateDetails.data() {
                    details = String(decoding: data, as: UTF8.self)
                }
                throw StorePageError("App Store Connect couldn't process \(file.group)/\(file.fileName): \(details)")
            }
            try await pause()
        }
        throw StorePageError("\(file.group)/\(file.fileName) was still being processed after \(maxPolls) checks; run publish again later")
    }

    /// Fails unless App Store Connect matched the file to a size its row accepts.
    static func checkSpec(_ asset: JSONValue, file: MediaFile, accepted: Set<String>) throws {
        let spec = asset["attributes"]?["specId"]?.string ?? "none"
        guard accepted.contains(spec) else {
            throw StorePageError("\(file.group)/\(file.fileName) matched App Store Connect's specification \(spec), which \(file.group) doesn't accept for \(file.kind.rawValue)s; check its pixel size")
        }
    }

    // MARK: - Reference data

    func referenceData() async throws -> JSONValue {
        let reference = try await api.send("GET", "/v1/appAssetLibraryRefData")
        guard let attributes = reference["data"]?.array?.first?["attributes"] else {
            throw StorePageError("App Store Connect returned no asset library reference data")
        }
        return attributes
    }

    /// The specification IDs a row accepts (Apple, "Discovering asset specifications": the
    /// placement type's `specMappings` for the group).
    static func acceptedSpecs(_ reference: JSONValue, slot: MediaSlot) throws -> Set<String> {
        let type = reference["placementTypes"]?.array?.first { $0["placementTypeId"]?.string == slot.kind.placementType }
        let mapping = type?["specMappings"]?.array?.first { $0["placementGroupId"]?.string == slot.group }
        guard let specs = mapping?["specs"]?.array?.compactMap(\.string), !specs.isEmpty else {
            throw StorePageError("\(slot.group) isn't a placement group App Store Connect accepts for \(slot.kind.rawValue)s; run the reference mode for the list")
        }
        return Set(specs)
    }

    /// Prints each placement group and the pixel sizes it accepts for screenshots and previews.
    func printReference() async throws {
        let reference = try await referenceData()
        var sizes: [String: String] = [:]
        for spec in (reference["imageSpecs"]?.array ?? []) + (reference["videoSpecs"]?.array ?? []) {
            guard let id = spec["specId"]?.string, let dimensions = spec["dimensions"] else { continue }
            sizes[id] = "\(dimensions["minWidth"]?.integer ?? 0)x\(dimensions["minHeight"]?.integer ?? 0)"
        }
        for group in reference["placementProfileGroups"]?.array ?? [] {
            let id = group["placementProfileGroupId"]?.string ?? group["placementGroupId"]?.string ?? "?"
            output.line("\(id)  \(group["platform"]?.string ?? "?")  \(group["displayClassId"]?.string ?? "?")")
            for kind in MediaKind.allCases {
                let slot = MediaSlot(group: id, kind: kind)
                guard let specs = try? Self.acceptedSpecs(reference, slot: slot) else { continue }
                output.line("    \(kind.placementType): \(specs.map { sizes[$0] ?? $0 }.sorted().joined(separator: ", "))")
            }
        }
    }

    static func link(_ type: String, _ id: String) -> JSONValue {
        .object(["data": .object(["type": .string(type), "id": .string(id)])])
    }
}
