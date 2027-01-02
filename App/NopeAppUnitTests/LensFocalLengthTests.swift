import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// What a lens is called while Lens Buttons in mm is on, and the switch in Settings with its
/// search entry (the maintainer's decision of 2026-12-29).
@MainActor
struct LensFocalLengthTests {
    static let ultraWide = Lens(id: "u", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5, equivalentFocalLength: 13.4)
    static let wide = Lens(id: "w", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, equivalentFocalLength: 23.6)
    static let telephoto = Lens(id: "t", kind: .telephoto, bayerRAWFormat: "bgg4", magnification: 5, equivalentFocalLength: 120)
    static let unknown = Lens(id: "x", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1)

    /// A front lens with a magnification and a focal length, as a device with two front cameras has.
    static func front(_ id: String, magnification: Double?, focalLength: Double?) -> Lens {
        Lens(id: id, kind: .front, bayerRAWFormat: nil, magnification: magnification, equivalentFocalLength: focalLength)
    }

    @Test func theFocalLengthIsRoundedToAWholeMillimeter() {
        #expect(LensFocalLength.millimeters(of: Self.ultraWide) == 13)
        #expect(LensFocalLength.millimeters(of: Self.wide) == 24)
        #expect(LensFocalLength.millimeters(of: Self.telephoto) == 120)
    }

    @Test(arguments: [nil, 0, 0.49, -24, Double.nan, Double.infinity, 10_000])
    func aLensWithoutAUsableFocalLengthHasNone(_ length: Double?) {
        let lens = Lens(id: "l", kind: .wide, bayerRAWFormat: nil, magnification: 1, equivalentFocalLength: length)
        #expect(LensFocalLength.millimeters(of: lens) == nil)
        #expect(LensFocalLength.buttonLabel(for: lens, isOn: true) == nil)
        #expect(LensFocalLength.label(for: lens, isOn: true) == nil)
        #expect(LensFocalLength.spoken(for: lens, isOn: true) == nil)
    }

    @Test func theLimitsAreShown() {
        let shortest = Lens(id: "s", kind: .wide, bayerRAWFormat: nil, equivalentFocalLength: 0.5)
        let longest = Lens(id: "l", kind: .telephoto, bayerRAWFormat: nil, equivalentFocalLength: LensFocalLength.largestShown)
        #expect(LensFocalLength.millimeters(of: shortest) == 1)
        #expect(LensFocalLength.millimeters(of: longest) == 9999)
        // No grouping separator: a button shows digits only.
        #expect(LensFocalLength.buttonLabel(for: longest, isOn: true) == "9999")
    }

    @Test func theButtonShowsTheNumberAloneAndTheOtherViewsAddTheUnit() {
        #expect(LensFocalLength.buttonLabel(for: Self.wide, isOn: true) == "24")
        #expect(LensFocalLength.buttonLabel(for: Self.telephoto, isOn: true) == "120")
        #expect(LensFocalLength.label(for: Self.wide, isOn: true) == "24 mm")
        #expect(LensFocalLength.spoken(for: Self.wide, isOn: true) == "24 millimeters")
    }

    @Test func withTheSwitchOffALensKeepsItsMagnification() {
        #expect(LensFocalLength.buttonLabel(for: Self.wide, isOn: false) == nil)
        #expect(LensFocalLength.label(for: Self.wide, isOn: false) == nil)
        #expect(LensFocalLength.spoken(for: Self.wide, isOn: false) == nil)
        #expect(LensFocalLength.buttonLabel(for: Self.unknown, isOn: true) == nil)
    }

    @Test func theLensViewsShowMagnificationsWhereNoCameraSetsTheSwitch() {
        #expect(!EnvironmentValues().showsLensFocalLengths)
    }

    @Test func theSwitchIsOfferedWhereLensButtonsWouldShowMillimeters() {
        #expect(!LensFocalLength.isOffered(on: []))
        // One rear lens: the camera shows no lens buttons.
        #expect(!LensFocalLength.isOffered(on: [Self.wide]))
        #expect(!LensFocalLength.isOffered(on: [Self.wide, Self.front("f", magnification: nil, focalLength: 23)]))
        // Two rear lenses, focal lengths unknown.
        #expect(!LensFocalLength.isOffered(on: [Self.unknown, Lens(id: "y", kind: .ultraWide, bayerRAWFormat: nil, magnification: 0.5)]))
        #expect(LensFocalLength.isOffered(on: [Self.ultraWide, Self.wide]))
        #expect(LensFocalLength.isOffered(on: [Self.unknown, Self.telephoto]))
        // One rear lens and a choice of two front lenses, as on some iPads.
        let fronts = [Self.front("f1", magnification: 0.5, focalLength: 14), Self.front("f2", magnification: 1, focalLength: 28)]
        #expect(LensFocalLength.isOffered(on: [Self.unknown] + fronts))
        #expect(!LensFocalLength.isOffered(on: [Self.wide, Self.front("f1", magnification: 0.5, focalLength: nil), Self.front("f2", magnification: 1, focalLength: nil)]))
    }

    @Test func theRowIsInScreenAfterTooCloseHintWithAStableIdentifier() throws {
        let id = SettingsID.lensButtonsInMillimeters
        #expect(id.rawValue == "settings.lensButtonsInMillimeters")
        #expect(id.group == .screen)
        #expect(id.page == nil)
        #expect(id.scrollTarget == id)
        #expect(String(localized: SettingsText.title(of: id)) == "Lens Buttons in mm")
        #expect(SettingsSearch.place(of: id) == "Screen")
        let order = SettingsID.allCases
        let row = try #require(order.firstIndex(of: id))
        #expect(order[row - 1] == .tooCloseHint)
        #expect(order[row + 1] == .nightMode)
        // The lens buttons are the same in Photo and in Video, so a camera that offers one of them keeps the row.
        #expect(SettingsSearch.offerToName(for: [id], offer: .videoOnly) == nil)
    }

    @Test(arguments: ["Lens Buttons in mm", "focal length", "millimeters", "24 mm", "lens labels", "35 mm equivalent"])
    func searchFindsTheRow(_ word: String) {
        #expect(
            SettingsSearch.settings(matching: word, availability: .init(offersLensFocalLengths: true)).contains(.lensButtonsInMillimeters),
            "\(word)")
    }

    @Test func theEntryExistsOnlyWhereTheCameraShowsLensButtons() {
        #expect(!SettingsSearch.settings(matching: "focal length", availability: .init()).contains(.lensButtonsInMillimeters))
        #expect(SettingsSearch.Availability(offersLensFocalLengths: true).offers(.lensButtonsInMillimeters))
        #expect(!SettingsSearch.Availability().offers(.lensButtonsInMillimeters))
    }
}
