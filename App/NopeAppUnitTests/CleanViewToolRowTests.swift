import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The group "When controls are hidden" (issue #447): its four switches, their places in Settings and in
/// search, and what each changes.
@MainActor
struct CleanViewToolRowTests {
    static let rows: [SettingsID] = [.cleanViewScopes, .cleanViewGuides, .videoCleanViewScopes, .videoCleanViewGuides]

    @Test func eachSwitchChangesOneValue() throws {
        for id in Self.rows {
            let row = try #require(CleanViewToolRow(id))
            #expect(!row.isOn(in: .none))
            let on = row.setting(.none, to: true)
            for other in Self.rows {
                #expect(try #require(CleanViewToolRow(other)).isOn(in: on) == (other == id), "\(id), \(other)")
            }
            let all = CleanViewTools(photo: .all, video: .all)
            let off = row.setting(all, to: false)
            for other in Self.rows {
                #expect(try #require(CleanViewToolRow(other)).isOn(in: off) == (other != id), "\(id), \(other)")
            }
            #expect(row.setting(on, to: false) == .none)
        }
        #expect(CleanViewToolRow(.cleanViewScopes)?.isVideo == false)
        #expect(CleanViewToolRow(.videoCleanViewGuides)?.group == .guides)
        #expect(CleanViewToolRow(.overlaysGrid) == nil)
    }

    @Test func photosAreOnAllPhotoSettingsAndVideosOnTheVideoPage() {
        #expect(Self.rows.map(\.page) == [.allPhotoSettings, .allPhotoSettings, .video, .video])
        #expect(Self.rows.map(\.group) == [.photos, .photos, .video, .video])
        #expect(SettingsSearch.place(of: .cleanViewScopes) == "Photos › All Photo Settings")
        #expect(SettingsSearch.place(of: .videoCleanViewScopes) == "Video › All Video Settings")
        for id in Self.rows { #expect(id.scrollTarget == id) }
        #expect(
            Self.rows.map { String(localized: SettingsText.title(of: $0)) } == [
                "Keep Scopes and Readout", "Keep Guides and Exposure Aids", "Keep Scopes and Readout", "Keep Guides and Exposure Aids",
            ])
        #expect(String(localized: CleanViewToolsText.heading) == "When controls are hidden")
        // Without a camera that records, only Photo's.
        let photoOnly = SettingsSearch.Availability()
        #expect(Self.rows.filter(photoOnly.offers) == SettingsRootRows.cleanView)
    }

    @Test(arguments: [
        ("clean view", [SettingsID.cleanViewScopes, .cleanViewGuides]), ("histogram", [.cleanViewScopes]), ("level", [.cleanViewGuides]),
        ("Keep Scopes", [.cleanViewScopes]), ("hide controls", [.cleanViewScopes, .cleanViewGuides]),
    ])
    func searchFindsThem(_ word: String, _ found: [SettingsID]) {
        let results = SettingsSearch.settings(matching: word, availability: .init())
        for id in found { #expect(results.contains(id), "\(word)") }
    }

    /// Each switch draws, and a row that isn't one of them draws nothing.
    @Test func theSwitchesDraw() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        for id in Self.rows {
            #expect(ImageRenderer(content: CleanViewToolToggle(id, settings: settings).frame(width: 340)).uiImage != nil, "\(id)")
        }
        #expect(ImageRenderer(content: CleanViewToolToggle(.overlays, settings: settings)).uiImage == nil)
        #expect(settings.cleanViewTools == .none, "drawing them changes nothing")
    }
}
