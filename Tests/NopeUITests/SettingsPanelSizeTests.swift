import CoreGraphics
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The iPad Settings panel's size at the accessibility text sizes (issue #220, finding 3.7), and
/// the words a row measures to keep a one-word title whole (finding 3.3).
@MainActor
struct SettingsPanelSizeTests {
    static let iPadWindow = CGSize(width: 820, height: 1180)

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
    func thePanelIsItsRegularSizeBelowTheAccessibilitySizes(_ size: DynamicTypeSize) {
        #expect(SettingsScreen.panelSize(in: Self.iPadWindow, textSize: size) == CGSize(width: 480, height: 720))
    }

    @Test(arguments: [DynamicTypeSize.accessibility1, .accessibility5])
    func atTheAccessibilitySizesThePanelIsTheWindowLess64PointsEachSide(_ size: DynamicTypeSize) {
        #expect(SettingsScreen.panelSize(in: Self.iPadWindow, textSize: size) == CGSize(width: 692, height: 1052))
    }

    @Test func aSmallWindowKeepsTheRegularSizeAndALargerOneNeverExceedsTheWindow() {
        // A narrow Split View window: never smaller than 480 × 720, never larger than the window.
        #expect(SettingsScreen.panelSize(in: CGSize(width: 500, height: 760), textSize: .accessibility5) == CGSize(width: 480, height: 720))
        #expect(SettingsScreen.panelSize(in: CGSize(width: 400, height: 600), textSize: .accessibility5) == CGSize(width: 400, height: 600))
    }

    @Test func anUnknownWindowGivesTheRegularSize() {
        #expect(SettingsScreen.panelSize(in: .zero, textSize: .accessibility5) == CGSize(width: 480, height: 720))
    }

    @Test func aRowTitleGivenAsAResourceKnowsItsWords() {
        let row = SettingsValueRow(title: SettingsText.heifCompression, value: nil, mark: .menu)
        #expect(row.titleWords == ["HEIF", "Compression"])
        #expect(SettingsValueRow(title: Text(verbatim: "Ultra Wide"), value: nil, mark: .chevron).titleWords.isEmpty)
    }
}
