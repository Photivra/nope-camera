import Foundation
@testable import NopeCore
import Testing

@testable import NopeUI

/// The site's words for where a setting is (`manual/settings.json`, `manual/FORMAT.md`) are the
/// app's own: each entry's title is the one Settings shows (`SettingsText.title(of:)`) and its
/// place the one Settings search shows (`SettingsSearch.place(of:)`), so a link to a setting says
/// the same in the app and on the site (`docs/design/manual-1.1.md`, 20.7).
struct ManualSettingsPlacesTests {
    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// One entry of `manual/settings.json`.
    struct Place: Decodable {
        /// The setting's title.
        let title: String
        /// Where it is.
        let place: String
    }

    /// The entries, by `SettingsID` raw value.
    static func places() throws -> [String: Place] {
        try JSONDecoder().decode(
            [String: Place].self, from: Data(contentsOf: repositoryRoot.appending(path: "manual/settings.json")))
    }

    /// The identifiers of the entries, for the test's arguments.
    static func identifiers() throws -> [String] {
        try places().keys.sorted()
    }

    @Test func thereAreEntries() throws {
        #expect(try !Self.places().isEmpty)
    }

    @MainActor
    @Test(arguments: try identifiers())
    func anEntrySaysWhatSettingsSays(id: String) throws {
        let setting = try #require(SettingsID(rawValue: id), "\(id) is no SettingsID")
        let place = try #require(try Self.places()[id])
        #expect(place.title == String(localized: SettingsText.title(of: setting)), "the title of \(id)")
        #expect(place.place == SettingsSearch.place(of: setting), "the place of \(id)")
    }
}
