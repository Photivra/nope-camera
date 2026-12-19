import Foundation
import Testing

@testable import NopeCore

/// The build information About shows (issue #203; `docs/design/release-1.1.md`, section 42): the
/// version and build number, and the source commit in its three states, read from Info.plist
/// values. Only a full lowercase hash is a commit, and the address is built only from one.
struct BuildInfoTests {
    /// A full commit hash.
    static let hash = "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d"

    /// Info.plist values with the version, the build and the two source keys.
    static func info(commit: Any? = hash, modified: Any? = "NO") -> [String: Any] {
        var info: [String: Any] = ["CFBundleShortVersionString": "1.1.0", "CFBundleVersion": "7"]
        info[BuildInfo.commitKey] = commit
        info[BuildInfo.modifiedKey] = modified
        return info
    }

    /// A source address that is not this app's: the package names no repository.
    static let source = URL(string: "https://example.org/camera")!

    @Test func theKeys() {
        #expect(BuildInfo.commitKey == "NopeSourceCommit")
        #expect(BuildInfo.modifiedKey == "NopeSourceModified")
        #expect(Self.hash.count == BuildInfo.commitLength)
    }

    @Test func theCommitsAddressIsUnderTheAppsSource() {
        let build = BuildInfo(info: Self.info())
        #expect(build.commitURL(source: Self.source)?.absoluteString == "https://example.org/camera/commit/\(Self.hash)")
        #expect(
            build.commitURL(source: URL(string: "https://example.org/camera/")!)?.absoluteString
                == "https://example.org/camera/commit/\(Self.hash)")
        #expect(build.commitURL(source: nil) == nil)
    }

    @Test func aCommitFromACleanTree() {
        let build = BuildInfo(info: Self.info())
        #expect(build.version == "1.1.0")
        #expect(build.build == "7")
        #expect(build.source == .commit(Self.hash, modified: false))
        #expect(build.commit == Self.hash)
        #expect(!build.isModified)
        #expect(build.shortCommit == "1a2b3c4")
        #expect(build.commitURL(source: Self.source) == URL(string: "https://example.org/camera/commit/\(Self.hash)"))
    }

    @Test func aCommitFromATreeWithUncommittedChanges() {
        for modified: Any in ["YES", "yes", true] {
            let build = BuildInfo(info: Self.info(modified: modified))
            #expect(build.source == .commit(Self.hash, modified: true), "\(modified)")
            #expect(build.isModified)
            #expect(build.shortCommit == "1a2b3c4")
            // The link still opens the commit.
            #expect(build.commitURL(source: Self.source) == URL(string: "https://example.org/camera/commit/\(Self.hash)"))
        }
    }

    @Test func anythingElseIsNotModified() {
        for modified: Any? in ["NO", "", "1", "true", false, 1, nil] {
            #expect(!BuildInfo(info: Self.info(modified: modified)).isModified, "\(String(describing: modified))")
        }
    }

    @Test func noCommitIsNotRecorded() {
        let build = BuildInfo(info: Self.info(commit: nil, modified: "YES"))
        #expect(build.source == .notRecorded)
        #expect(build.commit == nil)
        #expect(!build.isModified)
        #expect(build.shortCommit == nil)
        #expect(build.commitURL(source: Self.source) == nil)
        #expect(build.version == "1.1.0")
        #expect(build.build == "7")
    }

    @Test(arguments: [
        "",  // the build setting's default: a build started from Xcode
        "1a2b3c4",  // short
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4",  // 39 characters
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5",  // 41 characters
        "1A2B3C4D5E6F708192A3B4C5D6E7F8091A2B3C4D",  // upper-case
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4g",  // not hexadecimal
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4/",  // a character just below 0 and above 9
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4:",
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4`",
        "../../../../../../../../../../../../../.",  // 40 characters, none of them hexadecimal
        "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4é",  // 40 characters, 41 bytes
        "$(NOPE_SOURCE_COMMIT)",  // an unexpanded setting
    ])
    func aValueThatIsNotAFullLowercaseHashIsNotRecorded(value: String) {
        let build = BuildInfo(info: Self.info(commit: value, modified: "YES"))
        #expect(build.source == .notRecorded)
        #expect(build.commitURL(source: Self.source) == nil)
        #expect(!BuildInfo.isFullCommit(value))
    }

    @Test func aCommitThatIsNotAStringIsNotRecorded() {
        #expect(BuildInfo(info: Self.info(commit: 1234567)).source == .notRecorded)
        #expect(BuildInfo(info: Self.info(commit: Data(Self.hash.utf8))).source == .notRecorded)
    }

    @Test func everyHexadecimalDigitIsAccepted() {
        let digits = "0123456789abcdef"
        let hash = String(repeating: digits, count: 3).prefix(40)
        #expect(BuildInfo.isFullCommit(String(hash)))
    }

    @Test func versionAndBuildMayBeMissing() {
        let none = BuildInfo(info: [:])
        #expect(none.version == nil)
        #expect(none.build == nil)
        #expect(none.source == .notRecorded)
        let wrongType = BuildInfo(info: ["CFBundleShortVersionString": 1, "CFBundleVersion": 7])
        #expect(wrongType.version == nil)
        #expect(wrongType.build == nil)
    }

    @Test func withSourceKeepsTheVersionAndReplacesTheSource() {
        let build = BuildInfo(info: Self.info(commit: nil))
        let simulated = build.withSource(from: [BuildInfo.commitKey: Self.hash, BuildInfo.modifiedKey: "YES"])
        #expect(simulated == BuildInfo(version: "1.1.0", build: "7", source: .commit(Self.hash, modified: true)))
        let invalid = BuildInfo(info: Self.info()).withSource(from: [BuildInfo.commitKey: "abc"])
        #expect(invalid == BuildInfo(version: "1.1.0", build: "7", source: .notRecorded))
    }
}
