import CoreGraphics
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Where a menu or an explanation drawn on an iPhone held sideways goes, and that each form of it is
/// drawn.
@MainActor
struct TurnedPopupPlacementTests {
    /// The picture of a 402-point iPhone as it is held sideways, less the popup's margin.
    private let bounds = CGRect(x: 8, y: 8, width: 520, height: 386)
    private let menu = CGSize(width: 160, height: 236)

    @Test func aButtonNearTheLowerEdgeOpensItsMenuAboveIt() {
        // The White Balance dial's Presets.
        let button = CGRect(x: 420, y: 260, width: 90, height: 44)
        let frame = TurnedPopupPlacement.frame(size: menu, anchor: button, in: bounds, gap: 8)
        #expect(frame == CGRect(x: 350, y: 16, width: 160, height: 236))
    }

    @Test func aButtonNearTheUpperEdgeOpensItsMenuBelowIt() {
        let pill = CGRect(x: 20, y: 8, width: 70, height: 44)
        let frame = TurnedPopupPlacement.frame(size: menu, anchor: pill, in: bounds, gap: 8)
        #expect(frame == CGRect(x: 20, y: 60, width: 160, height: 236))
    }

    @Test func thePopupNeverLeavesTheBounds() {
        for x in stride(from: CGFloat(0), through: 500, by: 50) {
            for y in stride(from: CGFloat(0), through: 380, by: 20) {
                for size in [menu, CGSize(width: 900, height: 900), CGSize(width: 372, height: 60)] {
                    let frame = TurnedPopupPlacement.frame(
                        size: size, anchor: CGRect(x: x, y: y, width: 44, height: 44), in: bounds, gap: 8)
                    #expect(bounds.contains(frame), "\(size) at \(x), \(y): \(frame)")
                }
            }
        }
    }

    @Test func aMenuTallerThanTheBoundsTakesTheirHeightAndScrolls() {
        let frame = TurnedPopupPlacement.frame(
            size: CGSize(width: 160, height: 900), anchor: CGRect(x: 300, y: 180, width: 60, height: 44), in: bounds, gap: 8)
        #expect(frame.height == bounds.height)
        #expect(frame.minY == bounds.minY)
    }

    // MARK: - The views

    @Test func openPopupsAreJoined() {
        var popups = TurnedPopups.defaultValue
        TurnedPopups.reduce(value: &popups) { [] }
        #expect(popups.isEmpty)
    }

    /// VoiceOver goes back to the button when the app's own popup closes, however it closed, and is left
    /// to the system for a system menu or popover.
    @Test func voiceOverReturnsToTheButtonWhenTheAppsPopupCloses() {
        #expect(TurnedPopupPlacement.returnsFocusToButton(isOpen: false, isDrawnByApp: true))
        #expect(!TurnedPopupPlacement.returnsFocusToButton(isOpen: true, isDrawnByApp: true))
        #expect(!TurnedPopupPlacement.returnsFocusToButton(isOpen: false, isDrawnByApp: false))
        #expect(!TurnedPopupPlacement.returnsFocusToButton(isOpen: true, isDrawnByApp: false))
    }

    @Test func aMenusRowsAreDrawnAtLeast44PointsHigh() throws {
        let options = [true, false].map { QuickControlItem.Option(id: "\($0)", title: Text(verbatim: "Value"), isSelected: $0) {} }
        let item = QuickControlItem(id: "test", title: Text(verbatim: "Test"), systemImage: "grid", kind: .menu(options))
        let rows = TurnedMenuItems(close: {}) {
            UprightMenuHeader(Text(verbatim: "Name"))
            QuickMenuPicker(item: item, options: options)
        }
        let image = try #require(ImageRenderer(content: rows).uiImage)
        #expect(image.size.height >= 2 * NopeSize.minTarget + 2 * NopeSpace.xs)
    }

    @Test func theMenusButtonIsDrawnInBothForms() {
        for isTurned in [false, true] {
            let menu = UprightMenu {
                UprightMenuHeader(Text(verbatim: "Name"))
                Button(String("Choice")) {}
            } label: {
                Text(verbatim: "Menu")
            }
            #expect(ImageRenderer(content: menu.frame(width: 300, height: 300).hostsTurnedPopups(isTurned)).uiImage != nil)
        }
    }

    @Test func anOpenPopupIsDrawnOnlyWhereTheBlockIsTurned() throws {
        /// The image's data with an open popup in a block that is turned or not.
        func data(isTurned: Bool) throws -> Data {
            let block = Color.black.frame(width: 60, height: 44)
                .turnedPopup(isPresented: .constant(true)) { Text(verbatim: "Explanation") }
                .frame(width: 300, height: 300)
                .hostsTurnedPopups(isTurned)
            return try #require(ImageRenderer(content: block).uiImage?.pngData())
        }
        #expect(try data(isTurned: true) != data(isTurned: false))
    }
}
