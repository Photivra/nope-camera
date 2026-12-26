import SwiftUI
import Testing

@testable import NopeUI

/// The background of a row whose swipe buttons are uncovered (``SwipedRowBackground``).
@MainActor
struct SwipedRowBackgroundTests {
    @Test func onlyAnOpenRowIsRoundBesideItsButtons() {
        #expect(SwipedRowBackground.trailingRadius(isOpen: true) == SwipedRowBackground.radius)
        #expect(SwipedRowBackground.trailingRadius(isOpen: false) == 0)
    }

    @Test func onlyAnOpenRowWithStandardTakesTheSystemsGray() {
        #expect(SwipedRowBackground.color(isOpen: true, isNightMode: false, themeRow: nil) == NopeColor.systemSwipedRow)
        #expect(SwipedRowBackground.color(isOpen: false, isNightMode: false, themeRow: nil) == NopeColor.systemGroupedRow)
        for isOpen in [false, true] {
            #expect(SwipedRowBackground.color(isOpen: isOpen, isNightMode: false, themeRow: NopeColor.nightInk) == NopeColor.nightInk)
            #expect(
                SwipedRowBackground.color(isOpen: isOpen, isNightMode: true, themeRow: nil)
                    == NopeColor.nightRowUnderMultiply)
        }
    }

    @Test func theBackgroundAndARowWithButtonsDraw() {
        for isOpen in [false, true] {
            let background = SwipedRowBackground(isOpen: isOpen).frame(width: 100, height: 52)
            #expect(ImageRenderer(content: background).uiImage != nil)
        }
        let row = Text(verbatim: "Astro").modifier(NopeSwipeActions {
            NopeSwipeButton(Text(verbatim: "Delete"), systemImage: "trash", role: .destructive) {}
        })
        #expect(ImageRenderer(content: row).uiImage != nil)
    }
}
