import Foundation
import Testing

@testable import NopeCore

/// The picture style library (issue #362, plan groups PL): names, one-dimensional expansion,
/// import with every refusal, edits and the swipe's steps.
struct PictureStyleLibraryTests {
    /// Identifiers 1, 2, 3 and so on, so results can be compared exactly.
    final class IDSequence {
        var next = 0
        func make() -> PictureStyleID {
            next += 1
            return id(next)
        }
    }

    /// The identifier numbered `number`.
    static func id(_ number: Int) -> PictureStyleID {
        PictureStyleID(rawValue: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!)
    }

    func id(_ number: Int) -> PictureStyleID { Self.id(number) }

    /// A picked file holding a three-dimensional identity table of size 2.
    func cube(_ name: String, header: [String] = []) -> PictureStyleFile {
        PictureStyleFile(fileName: name, data: CubeText.data(CubeText.threeDimensional(size: 2, header: header)))
    }

    /// A library holding styles 1 to `count`, imported from files named S1.cube and so on.
    func library(_ count: Int, capacity: Int = 25) -> PictureStyleLibrary {
        var library = PictureStyleLibrary(capacity: capacity)
        let ids = IDSequence()
        _ = library.importFiles((1...max(count, 1)).prefix(count).map { cube("S\($0).cube") }, newID: ids.make)
        return library
    }

    // MARK: Names

    @Test func namesLoseControlFormatAndPrivateCharacters() {
        #expect(PictureStyleName.cleaned("Warm\u{202E} Film") == "Warm Film")
        #expect(PictureStyleName.cleaned("Zero\u{200B}Width\u{FEFF}") == "ZeroWidth")
        #expect(PictureStyleName.cleaned("Bell\u{07}") == "Bell")
        #expect(PictureStyleName.cleaned("Private\u{E000}") == "Private")
        #expect(PictureStyleName.cleaned("Unassigned\u{0378}") == "Unassigned")
    }

    @Test func namesCollapseSpacesAndTrimBothEnds() {
        #expect(PictureStyleName.cleaned("  Teal \t\n  Orange  ") == "Teal Orange")
        #expect(PictureStyleName.cleaned("a\u{2028}b") == "a b")
    }

    @Test func namesWithNothingReadableAreNil() {
        #expect(PictureStyleName.cleaned("") == nil)
        #expect(PictureStyleName.cleaned(" \t\u{202E}\u{200B} ") == nil)
    }

    @Test func longNamesAreCutAndLoseATrailingSpace() {
        let long = String(repeating: "a", count: 59) + " b" + String(repeating: "c", count: 10)
        let cleaned = PictureStyleName.cleaned(long)
        #expect(cleaned == String(repeating: "a", count: 59))
        #expect(PictureStyleName.cleaned(String(repeating: "é", count: 70))?.count == PictureStyleName.maximumLength)
    }

    /// A name can't grow past its byte limit with combining marks, and keeps at most three
    /// marks on a character (the attack test's name of one character and 65 KB).
    @Test func namesAreLimitedInBytesAndMarks() {
        let stacked = "a" + String(repeating: "\u{0301}", count: 30_000)
        #expect(PictureStyleName.cleaned(stacked) == "a\u{0301}\u{0301}\u{0301}")
        let many = String(repeating: "e\u{0301}\u{0302}\u{0303}", count: 60)
        let cleaned = PictureStyleName.cleaned(many)
        #expect((cleaned?.utf8.count ?? 0) <= PictureStyleName.maximumByteCount)
        #expect(cleaned?.count == PictureStyleName.maximumByteCount / 7)
        // Four-byte characters: 60 of them are exactly the byte limit.
        #expect(PictureStyleName.cleaned(String(repeating: "\u{1F3A8}", count: 70))?.utf8.count == 240)
        #expect(PictureStyleName.cleaned("Caf\u{0065}\u{0301}") == "Caf\u{0065}\u{0301}")
    }

    /// Characters that draw nothing are dropped or read as spaces, so a name can't be blank, and
    /// a mark with nothing under it is dropped.
    @Test func namesNeedAVisibleCharacter() {
        #expect(PictureStyleName.cleaned("\u{3164}") == nil)
        #expect(PictureStyleName.cleaned("\u{2800}\u{2800}") == nil)
        #expect(PictureStyleName.cleaned("\u{FFA0}") == nil)
        #expect(PictureStyleName.cleaned("\u{115F}\u{1160}") == nil)
        #expect(PictureStyleName.cleaned("\u{0301}\u{0301}") == nil)
        #expect(PictureStyleName.cleaned("Warm\u{2800}Film") == "Warm Film")
        #expect(PictureStyleName.cleaned("Warm \u{0301}Film") == "Warm Film")
        #expect(PictureStyleName.cleaned("Film\u{20DD}") == "Film\u{20DD}")
        // Emoji keep their joiners and presentation selectors, but not on their own.
        #expect(PictureStyleName.cleaned("\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}") == "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}")
        #expect(PictureStyleName.cleaned("\u{2764}\u{FE0F} Film") == "\u{2764}\u{FE0F} Film")
        #expect(PictureStyleName.cleaned("\u{200D}\u{FE0F}") == nil)
    }

    @Test func fileNamesLoseFoldersAndTheCubeExtension() {
        #expect(PictureStyleName.cleaned(fileName: "Warm.cube") == "Warm")
        #expect(PictureStyleName.cleaned(fileName: "Folder/Cool.CUBE") == "Cool")
        #expect(PictureStyleName.cleaned(fileName: "notes.txt") == "notes.txt")
        #expect(PictureStyleName.cleaned(fileName: ".cube") == nil)
        #expect(PictureStyleName.isCubeFileName("A.Cube"))
        #expect(!PictureStyleName.isCubeFileName("A.cube.txt"))
    }

    // MARK: One-dimensional tables

    @Test func oneDimensionalTablesExpandToCurvesPerChannel() throws {
        let text = "TITLE \"Curves\"\nDOMAIN_MIN 0 0 0\nDOMAIN_MAX 1 2 1\nLUT_1D_SIZE 3\n0 0 1\n0.25 0.5 0.5\n1 1 0\n"
        guard case .oneDimensional(let curves) = try CubeFile(data: CubeText.data(text)) else {
            Issue.record("expected a one-dimensional table")
            return
        }
        let table = ColorLookupTable(expanding: curves)
        let size = ColorLookupTable.expandedSize
        #expect(table.size == size)
        #expect(table.entries.count == size * size * size)
        #expect(table.title == "Curves")
        #expect(table.domainMaximum == .init(red: 1, green: 2, blue: 1))
        // Red at sample 8 of 32 is input 0.25: halfway along the first segment, 0 to 0.25.
        #expect(abs(table.entry(red: 8, green: 0, blue: 0).red - 0.125) < 1e-6)
        // Green's domain is 0 to 2, so sample 32 is input 2: the last sample, 1.
        #expect(table.entry(red: 0, green: 32, blue: 0).green == 1)
        // Blue falls from 1 to 0.
        #expect(table.entry(red: 0, green: 0, blue: 0).blue == 1)
        #expect(table.entry(red: 0, green: 0, blue: 32).blue == 0)
        #expect(table.entry(red: 0, green: 0, blue: 16).blue == 0.5)
    }

    @Test func aCurveClampsInputOutsideItsDomain() throws {
        guard case .oneDimensional(let curves) = try CubeFile(data: CubeText.data(CubeText.oneDimensional(size: 2)))
        else {
            Issue.record("expected a one-dimensional table")
            return
        }
        #expect(curves.curve(\.red, at: -1) == 0)
        #expect(curves.curve(\.red, at: 2) == 1)
    }

    // MARK: Identifiers

    @Test func identifiersAreRandomAndCodable() throws {
        #expect(PictureStyleID.random() != PictureStyleID.random())
        let data = try JSONEncoder().encode(id(7))
        #expect(try JSONDecoder().decode(PictureStyleID.self, from: data) == id(7))
    }

    // MARK: Import

    @Test func importAddsEnabledStylesNamedFromTitleOrFileName() {
        var library = PictureStyleLibrary(capacity: 25)
        let ids = IDSequence()
        let result = library.importFiles(
            [
                cube("Warm.cube", header: ["TITLE \"Warm Film\""]),
                cube("Cool.cube"),
                cube("Blank.cube", header: ["TITLE \"   \""]),
            ], newID: ids.make)
        #expect(result == .finished([.added(id(1)), .added(id(2)), .added(id(3))]))
        #expect(library.styles.map(\.name) == ["Warm Film", "Cool", "Blank"])
        #expect(library.styles.allSatisfy { $0.isEnabled })
        #expect(library.room == 22)
    }

    /// A file name with nothing readable in it and no usable title still gives the style a
    /// name: the store drops a style without one at the next launch.
    @Test func importNamesAStyleWhoseFileNameAndTitleHoldNothingReadable() {
        var library = PictureStyleLibrary(capacity: 25)
        let ids = IDSequence()
        let result = library.importFiles(
            [cube(" .cube"), cube("\u{200B}.cube", header: ["TITLE \"\u{200B}\""])], newID: ids.make)
        #expect(result == .finished([.added(id(1)), .added(id(2))]))
        #expect(library.styles.map(\.name) == ["Style", "Style"])
        #expect(library.styles.allSatisfy { PictureStyleName.cleaned($0.name) == $0.name })
    }

    @Test func importExpandsAOneDimensionalFile() {
        var library = PictureStyleLibrary(capacity: 25)
        let file = PictureStyleFile(fileName: "Curve.cube", data: CubeText.data(CubeText.oneDimensional(size: 4)))
        _ = library.importFiles([file])
        #expect(library.styles.first?.table?.size == ColorLookupTable.expandedSize)
    }

    @Test func importRefusesEachBadFileOnItsOwn() {
        var library = PictureStyleLibrary(capacity: 25)
        let ids = IDSequence()
        let result = library.importFiles(
            [
                PictureStyleFile(fileName: "Notes.txt", data: Data()),
                PictureStyleFile(fileName: "Big.cube", data: Data(count: CubeFile.maximumFileSize + 1)),
                PictureStyleFile(fileName: "Tiny.cube", data: CubeText.data("LUT_3D_SIZE 1\n0 0 0\n")),
                PictureStyleFile(fileName: "Bad.cube", data: CubeText.data("LUT_3D_SIZE 2\nnan 0 0\n")),
                PictureStyleFile(fileName: "\u{202E}.cube", data: Data("x".utf8)),
                cube("Good.cube"),
            ], newID: ids.make)
        #expect(
            result
                == .finished([
                    .refused(fileName: "Notes.txt", reason: .notCubeFile),
                    .refused(fileName: "Big", reason: .tooLarge),
                    .refused(fileName: "Tiny", reason: .unsupportedTableSize),
                    .refused(fileName: "Bad", reason: .malformed),
                    .refused(fileName: "", reason: .malformed),
                    .added(id(1)),
                ]))
        #expect(library.styles.map(\.name) == ["Good"])
    }

    @Test func importAddsNothingWhenTheSelectionDoesNotFit() {
        var library = library(2, capacity: 3)
        let before = library
        let result = library.importFiles([cube("A.cube"), cube("B.cube"), PictureStyleFile(fileName: "x.txt", data: Data())])
        #expect(result == .notEnoughRoom(selected: 2, room: 1))
        #expect(library == before)
    }

    @Test func everyReaderErrorMapsToAPlainRefusal() {
        let malformed: [ColorLookupTableError] = [
            .lineTooLong(line: 1), .invalidCharacter(line: 1), .malformedLine(line: 1), .numberOutOfRange(line: 1),
            .unsupportedKeyword(line: 1), .repeatedKeyword(line: 1), .keywordAfterTableData(line: 1),
            .conflictingTableKinds(line: 1), .tableDataBeforeSize(line: 1), .missingSize, .invalidDomain,
            .tooManyEntries(line: 1), .wrongEntryCount(expected: 8, found: 1), .invalidEntry(index: 0),
            .oneDimensionalTable(size: 2),
        ]
        #expect(malformed.allSatisfy { PictureStyleRefusal($0) == .malformed })
        #expect(PictureStyleRefusal(.fileTooLarge(byteCount: 1)) == .tooLarge)
        #expect(PictureStyleRefusal(.sizeOutOfRange(size: 1)) == .unsupportedTableSize)
    }

    // MARK: Library

    @Test func capacityIsNeverNegativeAndDropsExtraStyles() {
        let full = library(3)
        #expect(PictureStyleLibrary(capacity: -1).capacity == 0)
        #expect(PictureStyleLibrary(styles: full.styles, capacity: 2).styles.map(\.id) == [id(1), id(2)])
        #expect(full.style(id(2))?.name == "S2")
        #expect(full.style(id(9)) == nil)
    }

    @Test func renameCleansTheNameAndRefusesNothingReadable() {
        var library = library(1)
        let renamed = library.rename(id(1), to: "  New\u{202E} name ")
        #expect(renamed)
        #expect(library.style(id(1))?.name == "New name")
        let blank = library.rename(id(1), to: "\u{200B}")
        #expect(!blank)
        let missing = library.rename(id(9), to: "Other")
        #expect(!missing)
        #expect(library.style(id(1))?.name == "New name")
    }

    @Test func enableDeleteAndMove() {
        var library = library(3)
        library.setEnabled(id(2), false)
        library.setEnabled(id(9), false)
        #expect(library.enabledStyles.map(\.id) == [id(1), id(3)])
        library.move(id(3), to: 0)
        #expect(library.styles.map(\.id) == [id(3), id(1), id(2)])
        library.move(id(3), to: 99)
        #expect(library.styles.map(\.id) == [id(1), id(2), id(3)])
        library.move(id(2), to: -5)
        #expect(library.styles.map(\.id) == [id(2), id(1), id(3)])
        library.move(id(9), to: 0)
        library.delete(id(1))
        library.delete(id(9))
        #expect(library.styles.map(\.id) == [id(2), id(3)])
    }

    // MARK: Swipe

    @Test func theSwipeStepsThroughNoneAndTheEnabledStylesAndWraps() {
        var library = library(3)
        library.setEnabled(id(2), false)
        #expect(library.step(.next, from: nil) == id(1))
        #expect(library.step(.next, from: id(1)) == id(3))
        #expect(library.step(.next, from: id(3)) == nil)
        #expect(library.step(.previous, from: nil) == id(3))
        #expect(library.step(.previous, from: id(1)) == nil)
        // A disabled or deleted style reads as None.
        #expect(library.step(.next, from: id(2)) == id(1))
        #expect(library.step(.next, from: id(9)) == id(1))
    }

    @Test func theSwipeStaysOnNoneWithNoEnabledStyle() {
        var library = library(1)
        library.setEnabled(id(1), false)
        #expect(library.step(.next, from: nil) == nil)
        #expect(library.step(.previous, from: nil) == nil)
        #expect(PictureStyleLibrary(capacity: 25).step(.next, from: nil) == nil)
    }
}

/// The rendering of a styled copy (plan decisions PS23 to PS25).
struct PictureStyleRenderingTests {
    @Test func aStyledCopyGetsTheTableInTheAppsSpaceAndTheCurveOnlyWhenOn() throws {
        var library = PictureStyleLibrary(capacity: 1)
        _ = library.importFiles([
            PictureStyleFile(fileName: "A.cube", data: CubeText.data(CubeText.threeDimensional(size: 2)))
        ])
        let style = try #require(library.styles.first)
        let options = PictureStyleRenderingOptions(tableSpace: .sRGB)
        let flat = CopyRendering.styled(with: style, toneCurve: false, options: options)
        #expect(flat.toneCurveAmount == 0)
        #expect(flat.look.colorTable == style.table)
        #expect(flat.look.colorTableSpace == .sRGB)
        #expect(flat.look.toneCurve == nil)
        let curved = CopyRendering.styled(with: style, toneCurve: true, options: PictureStyleRenderingOptions(tableSpace: .displayP3))
        #expect(curved.toneCurveAmount == 1)
        #expect(curved.look.colorTableSpace == .displayP3)
    }
}
