import Foundation

/// What a build of the app says about itself: its version, its build number, and the source
/// commit recorded when it was made (issue #203; `docs/design/release-1.1.md`, section 42).
///
/// Stability: stable since 1.2.
///
/// The values come from a bundle's Info.plist. The commit is in two keys, ``commitKey`` and
/// ``modifiedKey``, filled from the build settings `NOPE_SOURCE_COMMIT` and
/// `NOPE_SOURCE_MODIFIED` (`Config/Base.xcconfig`). `scripts/archive-app.sh` passes them from
/// `scripts/source-commit.sh`; no build phase runs `git`, so a build started from Xcode records
/// none. The app, the Lock Screen camera, the controls and the watch app carry the same two keys,
/// and `scripts/check-archive.sh` checks that they agree.
///
/// A recorded commit says which source the build was made from, as the build reported it. It is
/// not proof that an installed app matches that source, and an interface must not present it as
/// one.
///
/// ```swift
/// let build = BuildInfo(info: Bundle.main.infoDictionary ?? [:])
/// let source = URL(string: "https://example.org/camera")
/// if let address = build.commitURL(source: source) { /* a link to the commit */ }
/// ```
public struct BuildInfo: Equatable, Sendable {
    /// The Info.plist key of the source commit: 40 lowercase hexadecimal characters, or empty
    /// when none was recorded.
    public static let commitKey = "NopeSourceCommit"

    /// The Info.plist key that says whether the tree the build was made from had uncommitted
    /// changes: `YES` or `NO`.
    public static let modifiedKey = "NopeSourceModified"

    /// The length of a full commit hash: a SHA-1 object name, 40 hexadecimal characters
    /// (Git's documentation, gitglossary, "object name").
    public static let commitLength = 40

    /// The length of the short form shown on screen: Git's default abbreviation of 7 characters
    /// (git-config, `core.abbrev`).
    public static let shortCommitLength = 7

    /// The source a build records.
    public enum Source: Equatable, Sendable {
        /// A commit, by its full hash, and whether the tree had uncommitted changes when the
        /// build was made.
        case commit(String, modified: Bool)

        /// No commit was recorded, or the value was not a full lowercase hash.
        case notRecorded
    }

    /// The version (`CFBundleShortVersionString`), or `nil` when missing.
    public let version: String?

    /// The build number (`CFBundleVersion`), or `nil` when missing.
    public let build: String?

    /// The recorded source.
    public let source: Source

    /// Creates the build information from its parts.
    ///
    /// - Parameters:
    ///   - version: The version, or `nil`.
    ///   - build: The build number, or `nil`.
    ///   - source: The recorded source.
    public init(version: String?, build: String?, source: Source) {
        self.version = version
        self.build = build
        self.source = source
    }

    /// Reads the build information from an Info.plist dictionary.
    ///
    /// A commit is accepted only as exactly 40 lowercase hexadecimal characters; anything else
    /// (empty, short, upper-case, not hexadecimal, not a string) is ``Source/notRecorded``, so
    /// no address is ever built from another value. The modified flag counts only with an
    /// accepted commit: `YES` (any case) or a Boolean `true` marks it modified; anything else
    /// does not.
    ///
    /// - Parameter info: A bundle's Info.plist values, such as `Bundle.main.infoDictionary`.
    public init(info: [String: Any]) {
        let version = info["CFBundleShortVersionString"] as? String
        let build = info["CFBundleVersion"] as? String
        guard let commit = info[Self.commitKey] as? String, Self.isFullCommit(commit) else {
            self.init(version: version, build: build, source: .notRecorded)
            return
        }
        self.init(version: version, build: build, source: .commit(commit, modified: Self.isModified(info[Self.modifiedKey])))
    }

    /// Whether a value is a full commit hash: 40 characters, each `0`–`9` or `a`–`f`.
    ///
    /// - Parameter value: The value.
    /// - Returns: `true` for a full lowercase hash.
    public static func isFullCommit(_ value: String) -> Bool {
        value.utf8.count == commitLength && value.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) }
    }

    /// Whether the modified key's value marks the tree as modified.
    ///
    /// - Parameter value: The value of ``modifiedKey``, or `nil`.
    /// - Returns: `true` for the string `YES` in any case, or a Boolean `true`.
    static func isModified(_ value: Any?) -> Bool {
        if let flag = value as? Bool { return flag }
        return (value as? String)?.uppercased() == "YES"
    }

    /// The full commit hash, or `nil` when none was recorded.
    public var commit: String? {
        guard case let .commit(hash, _) = source else { return nil }
        return hash
    }

    /// Whether the tree the build was made from had uncommitted changes; `false` without a
    /// commit.
    public var isModified: Bool {
        guard case let .commit(_, modified) = source else { return false }
        return modified
    }

    /// The short commit shown on screen: the hash's first 7 characters, or `nil` without a
    /// commit.
    public var shortCommit: String? {
        commit.map { String($0.prefix(Self.shortCommitLength)) }
    }

    /// The commit's address under the app's source address, `<source>/commit/<hash>`, or `nil`
    /// without a commit or without a source address. It is built only from an accepted hash. The
    /// app hands it to the system when the person taps the row; it makes no request itself.
    ///
    /// The source address is the app's own (decision 209, `docs/plans/1.2.0-developer-base.md`,
    /// section 5.2): the package names no repository.
    ///
    /// - Parameter source: Where the app's source code is published, such as
    ///   `https://example.org/camera`, or `nil` when it isn't.
    /// - Returns: The commit's address, or `nil`.
    public func commitURL(source: URL?) -> URL? {
        guard let source, let commit else { return nil }
        return source.appending(path: "commit").appending(path: commit)
    }

    /// Returns the same build with another recorded source, for the Debug simulation of a build
    /// in the UI tests.
    ///
    /// - Parameter info: Info.plist values that hold ``commitKey`` and ``modifiedKey``; read as
    ///   ``init(info:)`` reads them.
    /// - Returns: This build's version and build number, with the source read from `info`.
    public func withSource(from info: [String: Any]) -> BuildInfo {
        BuildInfo(version: version, build: build, source: BuildInfo(info: info).source)
    }
}
