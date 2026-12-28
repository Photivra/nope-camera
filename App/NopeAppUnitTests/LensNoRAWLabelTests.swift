import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Whether the lens views say "No RAW", and the Show No RAW on Lens Buttons switch in Settings and
/// its search entry (issue #267; docs/design/release-1.2.md, section 2.3).
@MainActor
struct LensNoRAWLabelTests {
    static let withoutRAW = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil, magnification: 1)
    static let withRAW = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5)

    /// What a device with a lens without Bayer RAW offers.
    static let withALensWithoutRAW = SettingsSearch.Availability(offersProcessedMarker: true)

    @Test func aLensWithoutRAWSaysNoRAWWhileTheSwitchIsOn() {
        #expect(LensNoRAWLabel.isShown(for: Self.withoutRAW, isOn: true))
    }

    @Test func withTheSwitchOffNoLensSaysNoRAW() {
        #expect(!LensNoRAWLabel.isShown(for: Self.withoutRAW, isOn: false))
        #expect(!LensNoRAWLabel.isShown(for: Self.withRAW, isOn: false))
    }

    @Test func aLensWithRAWNeverSaysNoRAW() {
        #expect(!LensNoRAWLabel.isShown(for: Self.withRAW, isOn: true))
    }

    @Test func inVideoNoLensSaysNoRAWAndVoiceOverReadsNoReason() {
        // "No RAW" is about a lens's photos: in Video the switch is taken as off and the hint is gone.
        #expect(LensNoRAWLabel.isOn(setting: true, inVideo: false))
        #expect(!LensNoRAWLabel.isOn(setting: true, inVideo: true))
        #expect(!LensNoRAWLabel.isOn(setting: false, inVideo: false))
        #expect(!LensNoRAWLabel.isOn(setting: false, inVideo: true))
        #expect(LensNoRAWLabel.hasHint(for: Self.withoutRAW, inVideo: false))
        #expect(!LensNoRAWLabel.hasHint(for: Self.withoutRAW, inVideo: true))
        #expect(!LensNoRAWLabel.hasHint(for: Self.withRAW, inVideo: false))
        #expect(!LensNoRAWLabel.hasHint(for: Self.withRAW, inVideo: true))
        #expect(!EnvironmentValues().lensesAreInVideo)
    }

    @Test func theLensViewsSayNoRAWWhereNoCameraSetsTheSwitch() {
        #expect(EnvironmentValues().showsNoRAWOnLensButtons)
    }

    @Test func theRowIsOnAllPhotoSettingsAfterShowProcessedMarkerWithAStableIdentifier() throws {
        let id = SettingsID.showNoRAWOnLensButtons
        #expect(id.rawValue == "settings.showNoRAWOnLensButtons")
        #expect(id.group == .photos)
        #expect(id.page == .allPhotoSettings)
        #expect(id.navigationPath == [.allPhotoSettings])
        #expect(String(localized: SettingsText.title(of: id)) == "Show No RAW on Lens Buttons")
        #expect(SettingsSearch.place(of: id) == "Photos › All Photo Settings")
        let order = SettingsID.allCases
        let row = try #require(order.firstIndex(of: id))
        #expect(order[row - 1] == .showProcessedMarker)
        #expect(order[row + 1] == .showSteadyHint)
    }

    @Test(arguments: ["no raw", "lens labels", "lens buttons", "Show No RAW"])
    func searchFindsTheRow(_ word: String) {
        #expect(
            SettingsSearch.settings(matching: word, availability: Self.withALensWithoutRAW).contains(.showNoRAWOnLensButtons), "\(word)")
    }

    @Test func theEntryExistsOnlyWhereALensCantSaveRAW() {
        #expect(!SettingsSearch.settings(matching: "lens labels", availability: .init()).contains(.showNoRAWOnLensButtons))
        #expect(Self.withALensWithoutRAW.offers(.showNoRAWOnLensButtons))
        #expect(!SettingsSearch.Availability().offers(.showNoRAWOnLensButtons))
    }
}
