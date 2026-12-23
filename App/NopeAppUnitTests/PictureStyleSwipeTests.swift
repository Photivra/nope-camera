import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The horizontal swipe on the picture that steps through picture styles (issue #362, plan 4.4).
@MainActor
struct PictureStyleSwipeTests {
    @Test func aLongSidewaysSwipeIsAStep() {
        #expect(PictureStyleSwipe.step(width: -60, height: 10, minimumDistance: 60) == .next)
        #expect(PictureStyleSwipe.step(width: 80, height: -20, minimumDistance: 60) == .previous)
    }

    @Test func aShortOrMostlyVerticalSwipeIsNoStep() {
        #expect(PictureStyleSwipe.step(width: -59, height: 0, minimumDistance: 60) == nil)
        #expect(PictureStyleSwipe.step(width: 70, height: 70, minimumDistance: 60) == nil)
        #expect(PictureStyleSwipe.step(width: 70, height: -90, minimumDistance: 60) == nil)
    }

    @Test func withStylesTheSwipeChoosesTheNextOne() {
        var library = PictureStyleLibrary(capacity: 25)
        let id = PictureStyleID(rawValue: UUID())
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: PictureStylesTextTests.identityCube)]) { id }
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, showsHint: true) == .choose(id))
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: id, showsHint: true) == .choose(nil))
        #expect(PictureStyleSwipe.outcome(of: .previous, library: library, current: nil, showsHint: false) == .choose(id))
    }

    @Test func withNoStyleTurnedOnTheSwipeShowsTheHintIfTheAppDoes() {
        var library = PictureStyleLibrary(capacity: 25)
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, showsHint: true) == .showHint)
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, showsHint: false) == .none)
        let id = PictureStyleID(rawValue: UUID())
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: PictureStylesTextTests.identityCube)]) { id }
        library.setEnabled(id, false)
        #expect(PictureStyleSwipe.outcome(of: .previous, library: library, current: nil, showsHint: true) == .showHint)
    }
}

/// The viewfinder's color table: the red table wins over a picture style (issue #362, PS18).
@MainActor
struct ViewfinderTableChoiceTests {
    /// A style made from the 2-point identity table.
    static func style() throws -> PictureStyle {
        var library = PictureStyleLibrary(capacity: 25)
        let id = PictureStyleID(rawValue: UUID())
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: PictureStylesTextTests.identityCube)]) { id }
        return try #require(library.style(id))
    }

    @Test func theRedTableWinsAtNight() throws {
        let style = try Self.style()
        let red = try #require(RedViewfinderConfig.table)
        #expect(ViewfinderTableChoice.table(drawsInRed: true, redTable: red, style: style) == red)
        #expect(ViewfinderTableChoice.table(drawsInRed: true, redTable: nil, style: style) == nil)
    }

    @Test func otherwiseTheStylesTableIsShown() throws {
        let style = try Self.style()
        let red = try #require(RedViewfinderConfig.table)
        #expect(ViewfinderTableChoice.table(drawsInRed: false, redTable: red, style: style) == style.table)
        #expect(ViewfinderTableChoice.table(drawsInRed: false, redTable: red, style: nil) == nil)
    }
}

/// The format status names the style in use only while a copy is saved (issue #362, PS4).
@MainActor
struct FormatChipStyleNameTests {
    @Test func theNameShowsWithACopyFromTheRAW() {
        let raw = CaptureFormat.bayerRAW(pixelFormat: "bgg4")
        #expect(FormatChip.shownStyleName("Warm", format: raw, savedFormats: [.raw, .heif]) == "Warm")
        #expect(FormatChip.shownStyleName("Warm", format: raw, savedFormats: [.jpeg]) == "Warm")
        #expect(FormatChip.shownStyleName(nil, format: raw, savedFormats: [.raw, .heif]) == nil)
    }

    @Test func noNameWithTheRAWAloneOrAProcessedLens() {
        #expect(FormatChip.shownStyleName("Warm", format: .bayerRAW(pixelFormat: "bgg4"), savedFormats: [.raw]) == nil)
        #expect(FormatChip.shownStyleName("Warm", format: .processedFallback(.heif), savedFormats: [.heif]) == nil)
    }
}

/// Which style name the format status shows (issue #362).
@MainActor
struct PictureStyleStatusTests {
    @Test func theAppliedStyleIsShown() {
        #expect(PictureStyleStatus.of(applied: "Warm", showsName: true) == .style("Warm"))
        #expect(PictureStyleText.statusName(.style("Warm")) == "Warm")
    }

    /// No applied style, as on the Lock Screen camera or with a chosen style turned off,
    /// shows nothing (the maintainer's decision of 2026-12-22).
    @Test func nothingIsShownWithoutAnAppliedStyle() {
        #expect(PictureStyleStatus.of(applied: nil, showsName: true) == PictureStyleStatus.none)
        #expect(PictureStyleStatus.of(applied: nil, showsName: false) == PictureStyleStatus.none)
        #expect(PictureStyleText.statusName(PictureStyleStatus.none) == nil)
    }

    /// Show Style Name off hides the applied style's name.
    @Test func showStyleNameOffHidesTheName() {
        #expect(PictureStyleStatus.of(applied: "Warm", showsName: false) == PictureStyleStatus.none)
    }

    /// A chosen style while only the RAW is saved gets the note; None, or a saved copy, doesn't.
    @Test func aStyleWithOnlyRAWGetsTheNote() {
        let id = PictureStyleID(rawValue: UUID())
        #expect(PictureStyleSwipe.showsRAWOnlyNote(chosen: id, savesCopy: false))
        #expect(!PictureStyleSwipe.showsRAWOnlyNote(chosen: id, savesCopy: true))
        #expect(!PictureStyleSwipe.showsRAWOnlyNote(chosen: nil, savesCopy: false))
    }

    /// With only the RAW saved, a swipe neither changes the style nor shows the hint.
    @Test func aSwipeDoesNothingWithOnlyRAW() {
        var library = PictureStyleLibrary(capacity: 25)
        let id = PictureStyleID(rawValue: UUID())
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: PictureStylesTextTests.identityCube)]) { id }
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, savesCopy: false, showsHint: true) == .none)
        #expect(PictureStyleSwipe.outcome(of: .next, library: PictureStyleLibrary(capacity: 1), current: nil, savesCopy: false, showsHint: true) == .none)
        #expect(PictureStyleSwipe.outcome(of: .next, library: library, current: nil, savesCopy: true, showsHint: true) == .choose(id))
    }
}
