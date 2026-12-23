import Foundation
import Testing

/// The app's Siri phrases, read from the code and their catalog (issue #390): the system runs the
/// provider, not the app, so what a test can hold is the list as written.
@MainActor
struct AppShortcutPhrasesTests {
    /// Apple's limit of App Shortcuts for one app (App Intents, `AppShortcutsProvider`).
    static let limit = 10

    /// The provider's source.
    static func provider() throws -> String {
        try String(
            contentsOf: ManualCoverageTests.repositoryRoot.appending(path: "App/NopeApp/Intents/NopeShortcuts.swift"),
            encoding: .utf8)
    }

    /// The phrases the code registers, written as the catalog's keys.
    static func phrases() throws -> Set<String> {
        let source = try provider()
        return Set(
            try ManualCoverageTests.matches(#""([^"\n]*\\\(\.applicationName\)[^"\n]*)""#, in: [source]).map {
                $0.replacing(#/\\\(\\\.\$(\w+)\)/#) { "${\($0.1)}" }.replacing(#/\\\(\.(\w+)\)/#) { "${\($0.1)}" }
            })
    }

    /// The phrases in the catalog.
    static func catalogPhrases() throws -> Set<String> {
        let data = try Data(
            contentsOf: ManualCoverageTests.repositoryRoot.appending(path: "App/NopeApp/AppShortcuts.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return Set(try #require(catalog["strings"] as? [String: Any]).keys)
    }

    @Test func theAppHasNoMoreShortcutsThanAppleAllows() throws {
        let count = try Self.provider().components(separatedBy: "AppShortcut(\n").count - 1
        #expect(count > 0)
        #expect(count <= Self.limit)
    }

    @Test func everyPhraseIsInTheCatalogAndTheCatalogHasNoOther() throws {
        #expect(try Self.phrases() == Self.catalogPhrases())
    }

    /// The merged pairs and the Light Meter (issues #195 and #390).
    @Test func theMergedPhrasesNameTheirChoice() throws {
        let phrases = try Self.phrases()
        #expect(phrases.contains("${action} interval shooting in ${applicationName}"))
        #expect(phrases.contains("Turn ${state} the light in ${applicationName}"))
        #expect(phrases.contains("Open the Light Meter in ${applicationName}"))
    }

    /// Start Recording took Open Quick Start's place (issue #22, decision V23); Open Help kept its own.
    @Test func startRecordingHasOpenQuickStartsPlace() throws {
        let phrases = try Self.phrases()
        #expect(phrases.contains("Start recording with ${applicationName}"))
        #expect(phrases.contains("Open Help in ${applicationName}"))
        #expect(!phrases.contains { $0.contains("Quick Start") })
    }
}
