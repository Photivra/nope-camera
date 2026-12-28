import Foundation
import Testing

@testable import NopeUI

/// Where Settings opens at launch for the UI tests (issue #157; docs/design/release-1.1.md, 22.1).
@MainActor
struct SettingsAtLaunchTests {
    @Test func settingsNamesTheList() {
        #expect(SettingsAtLaunch.named(page: "settings", row: nil) == .list)
    }

    @Test(arguments: SettingsPage.allCases)
    func eachPageIsNamedByTheRowThatOpensIt(_ page: SettingsPage) {
        #expect(SettingsAtLaunch.named(page: page.rawValue, row: nil) == .item(page.id))
        // Opening it pushes that page and scrolls nowhere, as the row does. A page whose row is on
        // a page (Video's own pages, HEIF and JPEG Copies) opens above that page, so Back returns
        // there.
        let navigation = SettingsNavigation()
        navigation.open(page.id)
        #expect(navigation.path == [page.id.page, page].compactMap { $0 })
        #expect(navigation.scrollTarget == nil)
    }

    @Test func aRowOpensItsPageScrolledToIt() {
        #expect(SettingsAtLaunch.named(page: "settings.copies", row: "settings.copies.colorSpace") == .item(.colorSpace))
        let navigation = SettingsNavigation()
        navigation.open(.colorSpace)
        #expect(navigation.path == [.allPhotoSettings, .copies])
        #expect(navigation.scrollTarget == .colorSpace)
    }

    @Test func aRowOnTheListScrollsTheList() {
        #expect(SettingsAtLaunch.named(page: "settings", row: "settings.dimAfter") == .item(.dimAfter))
        let navigation = SettingsNavigation()
        navigation.open(.dimAfter)
        #expect(navigation.path.isEmpty)
        #expect(navigation.scrollTarget == .dimAfter)
    }

    @Test func theRowWinsOverAPageThatDoesntHoldIt() {
        #expect(SettingsAtLaunch.named(page: "settings.formats", row: "settings.overlays.grid") == .item(.overlaysGrid))
    }

    @Test(arguments: [
        (nil, nil), ("", nil), ("formats", nil), ("settings.formats.pairedWithRAW", nil), ("settings.dimAfter", nil),
        (nil, "settings.unknown"), ("SETTINGS", nil),
    ] as [(String?, String?)])
    func anUnknownValueOpensNothing(_ page: String?, _ row: String?) {
        #expect(SettingsAtLaunch.named(page: page, row: row) == nil)
    }
}
