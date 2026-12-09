import Foundation

/// Where a text field lives in App Store Connect.
public enum TextResource: Sendable, Equatable {
    /// The app information localization (`appInfoLocalizations`): the name, subtitle and privacy
    /// policy address, shared by every version.
    case appInfoLocalization
    /// The version localization (`appStoreVersionLocalizations`).
    case versionLocalization
    /// The version itself (`appStoreVersions`).
    case version
}

/// A length limit of App Store Connect.
public enum TextLimit: Sendable, Equatable {
    /// At most this many characters.
    case characters(Int)
    /// At most this many bytes of UTF-8.
    case bytes(Int)
}

/// One text field of the store page, kept in `store/metadata/<locale>/<file>` (the layout
/// fastlane `deliver` reads; `store/metadata/README.md`).
///
/// Limits: Apple, "Platform version information" and "App information"
/// (https://developer.apple.com/help/app-store-connect/reference/platform-version-information/),
/// as recorded in `docs/store/README.md`, "Field limits". Attribute names: Apple's
/// `AppInfoLocalization`, `AppStoreVersionLocalization` and `AppStoreVersion` attributes.
public enum TextField: String, CaseIterable, Sendable {
    case name, subtitle, privacyPolicyURL, description, keywords, promotionalText, marketingURL, supportURL, copyright

    /// The file in `store/metadata/<locale>/`.
    public var fileName: String {
        switch self {
        case .name: "name.txt"
        case .subtitle: "subtitle.txt"
        case .privacyPolicyURL: "privacy_url.txt"
        case .description: "description.txt"
        case .keywords: "keywords.txt"
        case .promotionalText: "promotional_text.txt"
        case .marketingURL: "marketing_url.txt"
        case .supportURL: "support_url.txt"
        case .copyright: "copyright.txt"
        }
    }

    /// The API attribute.
    public var attribute: String {
        switch self {
        case .name: "name"
        case .subtitle: "subtitle"
        case .privacyPolicyURL: "privacyPolicyUrl"
        case .description: "description"
        case .keywords: "keywords"
        case .promotionalText: "promotionalText"
        case .marketingURL: "marketingUrl"
        case .supportURL: "supportUrl"
        case .copyright: "copyright"
        }
    }

    /// The resource that holds it.
    public var resource: TextResource {
        switch self {
        case .name, .subtitle, .privacyPolicyURL: .appInfoLocalization
        case .description, .keywords, .promotionalText, .marketingURL, .supportURL: .versionLocalization
        case .copyright: .version
        }
    }

    /// The store's limit, if it has one.
    public var limit: TextLimit? {
        switch self {
        case .name, .subtitle: .characters(30)
        case .promotionalText: .characters(170)
        case .description: .characters(4000)
        case .keywords: .bytes(100)
        case .privacyPolicyURL, .marketingURL, .supportURL, .copyright: nil
        }
    }

    /// Whether the value is a web address, which must start with `https://`.
    public var isAddress: Bool {
        self == .privacyPolicyURL || self == .marketingURL || self == .supportURL
    }
}

/// The text of one locale's store page, as the repository holds it.
public struct StoreText: Sendable, Equatable {
    /// Each field that has a file. A field without one is left as App Store Connect has it.
    public var values: [TextField: String]

    /// Creates the text from values.
    public init(values: [TextField: String]) {
        self.values = values
    }

    /// Reads `folder` (`store/metadata/<locale>`). Trailing line breaks are dropped: the files
    /// end with one, the fields don't.
    /// - Throws: a file system error when a file exists but can't be read as UTF-8.
    public static func read(folder: URL) throws -> StoreText {
        var values: [TextField: String] = [:]
        for field in TextField.allCases {
            let file = folder.appendingPathComponent(field.fileName)
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            var text = try String(contentsOf: file, encoding: .utf8)
            while text.hasSuffix("\n") || text.hasSuffix("\r") { text.removeLast() }
            values[field] = text
        }
        return StoreText(values: values)
    }

    /// Every field over its limit, empty, or (for an address) not `https://`.
    public func problems() -> [String] {
        var problems: [String] = []
        for field in TextField.allCases {
            guard let value = values[field] else { continue }
            if value.isEmpty {
                problems.append("\(field.fileName) is empty")
            }
            switch field.limit {
            case .characters(let limit) where value.count > limit:
                problems.append("\(field.fileName) has \(value.count) characters; the limit is \(limit)")
            case .bytes(let limit) where value.utf8.count > limit:
                problems.append("\(field.fileName) has \(value.utf8.count) bytes; the limit is \(limit)")
            default:
                break
            }
            if field.isAddress && !value.hasPrefix("https://") {
                problems.append("\(field.fileName) must be an https:// address")
            }
        }
        return problems
    }
}

/// The lines only in one of two texts, in order: what a compare prints for a long field.
public enum LineDifference {
    /// The lines of `old` that `new` lacks (prefixed "- ") and the lines of `new` that `old`
    /// lacks (prefixed "+ "), from a longest common subsequence of the lines. Where a line is
    /// replaced, its removal is listed before the addition. An empty text has no lines, so an
    /// empty field against a new text lists only the added lines.
    public static func lines(old: String, new: String) -> [String] {
        let a = textLines(old)
        let b = textLines(new)
        var table = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                table[i][j] = a[i] == b[j] ? table[i + 1][j + 1] + 1 : max(table[i + 1][j], table[i][j + 1])
            }
        }
        var result: [String] = []
        var i = 0
        var j = 0
        while i < a.count || j < b.count {
            if i < a.count && j < b.count && a[i] == b[j] {
                i += 1
                j += 1
            } else if i < a.count && (j == b.count || table[i + 1][j] >= table[i][j + 1]) {
                result.append("- " + a[i])
                i += 1
            } else {
                result.append("+ " + b[j])
                j += 1
            }
        }
        return result
    }

    /// The lines of a text: none for an empty text, where splitting would give one empty line.
    private static func textLines(_ text: String) -> [String] {
        text.isEmpty ? [] : text.components(separatedBy: "\n")
    }
}
