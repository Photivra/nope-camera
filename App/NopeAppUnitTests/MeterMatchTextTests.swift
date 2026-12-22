import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Match Your Meter's words, its Settings row and where search finds it (issue #391), in the
/// English the tests run in.
@MainActor
struct MeterMatchTextTests {
    @Test func theValueIsOffOrTheThirdsOfAStopWithTheirSign() {
        #expect(MeterMatchText.value(.off) == "Off")
        #expect(MeterMatchText.value(MeterMatch(thirds: 1)) == "+1/3 stop")
        #expect(MeterMatchText.value(MeterMatch(thirds: 2)) == "+2/3 stops")
        #expect(MeterMatchText.value(MeterMatch(thirds: 3)) == "+1 stop")
        #expect(MeterMatchText.value(MeterMatch(thirds: -1)) == "\u{2212}1/3 stop")
        #expect(MeterMatchText.value(MeterMatch(thirds: -4)) == "\u{2212}1 1/3 stops")
        #expect(MeterMatchText.value(MeterMatch(thirds: 5)) == "+1 2/3 stops")
        #expect(MeterMatchText.value(MeterMatch(thirds: -6)) == "\u{2212}2 stops")
        #expect(MeterMatchText.amount(MeterMatch(thirds: -5)) == "\u{2212}1 2/3")
    }

    @Test func thePageLineSaysStopOrStops() {
        let line = { (thirds: Int) in MeterMatchText.pageLineWords(MeterMatch(thirds: thirds)) }
        #expect(line(1) == "Matched to your meter: +1/3 stop")
        #expect(line(2) == "Matched to your meter: +2/3 stops")
        #expect(line(3) == "Matched to your meter: +1 stop")
        #expect(line(-6) == "Matched to your meter: \u{2212}2 stops")
    }

    @Test func theTextsRender() {
        for view in [
            AnyView(MeterMatchText.pageLine(MeterMatch(thirds: 1))), AnyView(MeterMatchText.explanation),
            AnyView(MeterMatchSettingRow(settings: NopeSettings(store: InMemorySettingsStore(), configuration: .app))),
        ] {
            #expect(ImageRenderer(content: view.frame(width: 360)).uiImage != nil)
        }
    }

    @Test func itIsInItsOwnGroupAfterScreenAndSearchFindsIt() {
        #expect(SettingsID.matchYourMeter.group == .lightMeter)
        #expect(SettingsID.lightMeter.group == .lightMeter)
        #expect(SettingsID.lightMeter.scrollTarget == .matchYourMeter)
        #expect(SettingsID.matchYourMeter.navigationPath.isEmpty)
        #expect(String(localized: SettingsText.title(of: .matchYourMeter)) == "Match Your Meter")
        #expect(String(localized: SettingsText.title(of: .lightMeter)) == "Light Meter")
        #expect(SettingsSearch.place(of: .matchYourMeter) == "Light Meter")
        #expect(!SettingsSearch.searchable.contains(.lightMeter))
        let all = SettingsSearch.Availability()
        for query in ["Match Your Meter", "calibrate", "offset"] {
            #expect(SettingsSearch.settings(matching: query, availability: all).contains(.matchYourMeter), "\(query)")
        }
    }

    @Test func itIsOfferedWhereTheLightMeterIs() {
        let none = SettingsSearch.Availability(offersLightMeter: false)
        #expect(!none.offers(.matchYourMeter))
        #expect(!none.offers(.lightMeter))
        #expect(!SettingsSearch.settings(matching: "Match Your Meter", availability: none).contains(.matchYourMeter))
        #expect(SettingsSearch.Availability().offers(.matchYourMeter))
    }
}
