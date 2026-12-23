import Foundation
import Testing

@testable import NopeCore

/// DaVinci Resolve's `.cube` files (issue #393): a one-dimensional table before a
/// three-dimensional one, and input ranges. Every table here is generated in code.
struct ShapedCubeFileTests {
    typealias Color = ColorLookupTable.Color

    /// A file with both tables: three curves of `curve`, then a cube of `size`.
    ///
    /// - Parameters:
    ///   - header: The lines before the entries; the usual four when `nil`.
    ///   - curve: The one-dimensional entries, one number for all three channels.
    ///   - size: The three-dimensional size.
    ///   - value: The cube's output at a sample position from 0 to 1.
    /// - Returns: The file's text.
    static func shaped(
        header: [String]? = nil, curve: [Double] = [0, 0.25, 1], size: Int = 2,
        value: (Double, Double, Double) -> (Double, Double, Double) = { ($0, $1, $2) }
    ) -> String {
        let usual = [
            "LUT_1D_SIZE \(curve.count)", "LUT_1D_INPUT_RANGE 0.0 1.0", "LUT_3D_SIZE \(size)", "LUT_3D_INPUT_RANGE 0.0 1.0",
        ]
        // The cube's own size line is dropped: the header has it.
        let cube = CubeText.threeDimensional(size: size, value: value).split(separator: "\n").dropFirst()
        return ((header ?? usual) + curve.map { "\($0) \($0) \($0)" } + cube.map(String.init)).joined(separator: "\n") + "\n"
    }

    /// Reads a file from text.
    func file(_ text: String) throws(ColorLookupTableError) -> ShapedCubeFile {
        try ShapedCubeFile(data: CubeText.data(text))
    }

    /// The error reading a text throws, or `nil`.
    func error(_ text: String) -> ColorLookupTableError? {
        do throws(ColorLookupTableError) {
            _ = try file(text)
            return nil
        } catch {
            return error
        }
    }

    /// Whether two colors are the same within a tolerance.
    func isClose(_ a: Color, _ b: Color, within tolerance: Float = 1e-6) -> Bool {
        abs(a.red - b.red) <= tolerance && abs(a.green - b.green) <= tolerance && abs(a.blue - b.blue) <= tolerance
    }

    // MARK: - Reading

    @Test func bothTablesAreReadInOrder() throws {
        let header = [
            "TITLE \"Log to Video\"", "# A comment", "LUT_1D_SIZE 3", "LUT_1D_INPUT_RANGE -0.5 1.5", "LUT_3D_SIZE 2",
            "LUT_3D_INPUT_RANGE 0 4",
        ]
        let text = Self.shaped(header: header, curve: [0, 1, 4]) { (1 - $0, $1, $2) }
        guard case .cube(let table, let shaper?) = try file(text) else { Issue.record("no shaper"); return }
        #expect(shaper.size == 3)
        #expect(shaper.entries.map(\.red) == [0, 1, 4])
        #expect(shaper.domainMinimum == Color(red: -0.5, green: -0.5, blue: -0.5))
        #expect(shaper.domainMaximum == Color(red: 1.5, green: 1.5, blue: 1.5))
        #expect(shaper.title == "Log to Video")
        #expect(table.size == 2)
        #expect(table.entries[0] == Color(red: 1, green: 0, blue: 0))
        #expect(table.entries[7] == Color(red: 0, green: 1, blue: 1))
        #expect(table.domainMinimum == Color(red: 0, green: 0, blue: 0))
        #expect(table.domainMaximum == Color(red: 4, green: 4, blue: 4))
        #expect(table.title == "Log to Video")
    }

    @Test func aRangeIsOptionalAndIsZeroToOneWithoutOne() throws {
        let plain = Self.shaped(header: ["LUT_1D_SIZE 3", "LUT_3D_SIZE 2"])
        #expect(try file(plain) == file(Self.shaped()))
        // The default domain says the same, so it may stand beside them.
        #expect(try file("DOMAIN_MIN 0 0 0\nDOMAIN_MAX 1 1 1\n" + Self.shaped()) == file(Self.shaped()))
        // The ranges may come before the sizes; blank lines and comments may separate the tables.
        let header = ["LUT_3D_INPUT_RANGE 0 1", "LUT_1D_INPUT_RANGE 0 1", "LUT_1D_SIZE 3", "LUT_3D_SIZE 2"]
        #expect(try file(Self.shaped(header: header)) == file(Self.shaped()))
        #expect(try file(plain.replacingOccurrences(of: "1.0 1.0 1.0\n0.0 0.0 0.0", with: "1.0 1.0 1.0\n\n# cube\n0.0 0.0 0.0"))
            == file(plain))
    }

    @Test func eitherTableAloneIsRead() throws {
        guard case .cube(let table, shaper: nil) = try file("LUT_3D_INPUT_RANGE -1 3\n" + CubeText.threeDimensional(size: 2))
        else { Issue.record("not a cube"); return }
        #expect(table.domainMinimum.green == -1 && table.domainMaximum.blue == 3)
        guard case .curves(let curves) = try file("LUT_1D_INPUT_RANGE -1 3\n" + CubeText.oneDimensional(size: 4))
        else { Issue.record("not curves"); return }
        #expect(curves.size == 4 && curves.domainMinimum.red == -1 && curves.domainMaximum.red == 3)
        // The specification's own domain is still read.
        guard case .curves(let own) = try file("DOMAIN_MAX 1 2 3\n" + CubeText.oneDimensional(size: 2))
        else { Issue.record("not curves"); return }
        #expect(own.domainMaximum == Color(red: 1, green: 2, blue: 3))
    }

    // MARK: - Refusals

    @Test func theSizesAreCheckedAndInOrder() {
        #expect(error("LUT_3D_SIZE 2\nLUT_1D_SIZE 2\n") == .conflictingTableKinds(line: 2))
        #expect(error("LUT_1D_SIZE 2\nLUT_1D_SIZE 2\n") == .repeatedKeyword(line: 2))
        #expect(error("LUT_1D_SIZE 2\nLUT_3D_SIZE 2\nLUT_3D_SIZE 2\n") == .repeatedKeyword(line: 3))
        #expect(error("LUT_1D_SIZE 65537\n") == .sizeOutOfRange(size: 65_537))
        #expect(error("LUT_1D_SIZE 1\n") == .sizeOutOfRange(size: 1))
        #expect(error("LUT_1D_SIZE 2\nLUT_3D_SIZE 66\n") == .sizeOutOfRange(size: 66))
        #expect(error("LUT_1D_SIZE 2\nLUT_3D_SIZE 1\n") == .sizeOutOfRange(size: 1))
        #expect(error("LUT_1D_INPUT_RANGE 0 1\n") == .missingSize)
        #expect(error("0 0 0\n") == .tableDataBeforeSize(line: 1))
    }

    @Test func theEntriesAreExactlyThoseOfBothTables() {
        let whole = Self.shaped()
        #expect(error(whole) == nil)
        #expect(error(whole + "0 0 0\n") == .tooManyEntries(line: 16))
        #expect(error(String(whole.dropLast("1.0 1.0 1.0\n".count))) == .wrongEntryCount(expected: 11, found: 10))
        // A one-dimensional table with nothing after it isn't both.
        #expect(error("LUT_1D_SIZE 2\nLUT_3D_SIZE 2\n0 0 0\n1 1 1\n") == .wrongEntryCount(expected: 10, found: 2))
        // No keyword between the two tables.
        #expect(error("LUT_1D_SIZE 2\n0 0 0\n1 1 1\nLUT_3D_SIZE 2\n") == .keywordAfterTableData(line: 4))
    }

    @Test func theRangesAreChecked() {
        let curves = CubeText.oneDimensional(size: 2)
        let cube = CubeText.threeDimensional(size: 2)
        for (keyword, table) in [("LUT_1D_INPUT_RANGE", curves), ("LUT_3D_INPUT_RANGE", cube)] {
            #expect(error("\(keyword) -0.07 1.09\n" + table) == nil)
            for bad in ["1 0", "1 1", "0 -0.0", "1 1.00000000001"] {
                #expect(error("\(keyword) \(bad)\n" + table) == .invalidDomain, "\(bad)")
            }
            for bad in ["", "0", "0 1 2", "0 x", "nan 1", "0 inf", "0x0 1"] {
                #expect(error("\(keyword) \(bad)\n" + table) == .malformedLine(line: 1), "\(bad)")
            }
            #expect(error("\(keyword) 0 1e38\n" + table) == .numberOutOfRange(line: 1))
            #expect(error("\(keyword) 0 1\n\(keyword) 0 1\n" + table) == .repeatedKeyword(line: 2))
            // The specification's domain can't stand beside a range.
            #expect(error("\(keyword) 0 1\nDOMAIN_MAX 2 2 2\n" + table) == .invalidDomain)
            #expect(error("\(keyword) 0 1\nDOMAIN_MIN -1 0 0\n" + table) == .invalidDomain)
        }
        // A range of a table the file doesn't have.
        #expect(error("LUT_1D_INPUT_RANGE 0 1\n" + cube) == .invalidDomain)
        #expect(error("LUT_3D_INPUT_RANGE 0 1\n" + curves) == .invalidDomain)
        // Nor can a domain stand beside two tables, or be reversed.
        #expect(error("DOMAIN_MAX 2 2 2\n" + Self.shaped(header: ["LUT_1D_SIZE 3", "LUT_3D_SIZE 2"])) == .invalidDomain)
        #expect(error("DOMAIN_MAX 0 1 1\n" + cube) == .invalidDomain)
    }

    @Test func theSharedLimitsHold() {
        let text = Self.shaped()
        #expect(throws: ColorLookupTableError.fileTooLarge(byteCount: CubeFile.maximumFileSize + 1)) {
            try ShapedCubeFile(data: Data(count: CubeFile.maximumFileSize + 1))
        }
        #expect(error("#" + String(repeating: "x", count: 250) + "\n" + text) == .lineTooLong(line: 1))
        #expect(error("TITLE \"a\u{202E}b\"\n" + text) == .invalidCharacter(line: 1))
        #expect(error("LUT_1D_OUTPUT_RANGE 0 1\n" + text) == .unsupportedKeyword(line: 1))
        #expect(error(text.replacingOccurrences(of: "0.25 0.25 0.25", with: "0.25 0.25 nan")) == .malformedLine(line: 6))
        #expect(error(text.replacingOccurrences(of: "0.25 0.25 0.25", with: "0.25 0.25 1e38")) == .numberOutOfRange(line: 6))
        #expect(error(text.replacingOccurrences(of: "\n", with: "\r\n")) == nil)
    }

    /// A picture style is made from the specification's files only: a log table is never one
    /// (decision V33).
    @Test func theSpecificationsReaderStillRefusesThem() {
        #expect(throws: ColorLookupTableError.conflictingTableKinds(line: 2)) {
            try CubeFile(data: CubeText.data(Self.shaped(header: ["LUT_1D_SIZE 3", "LUT_3D_SIZE 2"])))
        }
        #expect(throws: ColorLookupTableError.unsupportedKeyword(line: 1)) {
            try CubeFile(data: CubeText.data("LUT_1D_INPUT_RANGE 0 1\n" + CubeText.oneDimensional(size: 2)))
        }
        #expect(throws: ColorLookupTableError.unsupportedKeyword(line: 1)) {
            try CubeFile(data: CubeText.data("LUT_3D_INPUT_RANGE 0 2\n" + CubeText.threeDimensional(size: 2)))
        }
    }

    // MARK: - Lookup

    /// The curve is (0, 0.25, 1) over 0 to 1, and the cube, over 0 to 1, swaps red and blue. By
    /// hand: 0.25 is halfway to the middle sample, 0.125; 0.5 is it, 0.25; 0.75 is halfway from
    /// it to the last, 0.625.
    @Test func theCurvesComeFirstAndFeedTheCube() throws {
        let file = try file(Self.shaped { ($2, $1, $0) })
        let output = file.color(for: Color(red: 0.25, green: 0.5, blue: 0.75))
        #expect(isClose(output, Color(red: 0.625, green: 0.25, blue: 0.125)))
    }

    /// Curve range -1 to 3 with outputs 0, 2, 4; cube range 0 to 4 with the identity's outputs 0
    /// to 1. By hand: an input of 0 is a quarter of the way along the curve's range, so 1, which
    /// is a quarter of the cube's range, so 0.25; 2 gives 3, so 0.75. Inputs past either end of
    /// the range give the ends.
    @Test func eachRangeMapsItsOwnTablesInputAndClamps() throws {
        let header = ["LUT_1D_SIZE 3", "LUT_1D_INPUT_RANGE -1 3", "LUT_3D_SIZE 2", "LUT_3D_INPUT_RANGE 0 4"]
        let file = try file(Self.shaped(header: header, curve: [0, 2, 4]))
        #expect(isClose(file.color(for: Color(red: 0, green: 1, blue: 2)), Color(red: 0.25, green: 0.5, blue: 0.75)))
        #expect(isClose(file.color(for: Color(red: -9, green: -1, blue: 9)), Color(red: 0, green: 0, blue: 1)))
        #expect(isClose(file.color(for: Color(red: .nan, green: 3, blue: 3)), Color(red: 0, green: 1, blue: 1)))
    }

    /// Curves alone, and a cube alone with a range, give their own table's values.
    @Test func aTableAloneIsLookedUpAlone() throws {
        let curves = try file("LUT_1D_SIZE 3\nLUT_1D_INPUT_RANGE 0 2\n0 0 1\n0.5 0 0\n0 1 0\n")
        #expect(isClose(curves.color(for: Color(red: 0.5, green: 1.5, blue: 0.5)), Color(red: 0.25, green: 0.5, blue: 0.5)))
        let cube = try file("LUT_3D_INPUT_RANGE 0 2\n" + CubeText.threeDimensional(size: 2))
        #expect(isClose(cube.color(for: Color(red: 0.5, green: 1, blue: 2)), Color(red: 0.25, green: 0.5, blue: 1)))
    }

    // MARK: - One table for the viewfinder

    @Test func aPlainTableIsUsedAsItIs() throws {
        let text = CubeText.threeDimensional(size: 3, header: ["TITLE \"Plain\""]) { ($2, $0 * $0, $1) }
        #expect(try file(text).viewfinderTable() == ColorLookupTable(cubeFile: CubeText.data(text)))
    }

    /// The folded table gives the file's own two-step result at every one of its samples, over 0 to
    /// 1, and is close between them for a curve of a log table's shape.
    @Test func theOthersAreFoldedIntoOneTable() throws {
        // An S-shaped curve of 256 samples, as from log to video, then a cube that mixes channels.
        let curve = (0..<256).map { index in
            let x = Double(index) / 255
            return x * x * (3 - 2 * x)
        }
        let file = try file("TITLE \"Folded\"\n" + Self.shaped(curve: curve, size: 17) { red, green, blue in
            (0.8 * red + 0.2 * green, green, 0.9 * blue + 0.1 * red)
        })
        let folded = try file.viewfinderTable()
        #expect(folded.size == ShapedCubeFile.foldedSize && folded.hasDefaultDomain && folded.title == "Folded")
        for (red, green, blue) in [(0, 0, 0), (64, 64, 64), (1, 30, 63), (17, 5, 44)] {
            let input = Color(red: Float(red) / 64, green: Float(green) / 64, blue: Float(blue) / 64)
            #expect(folded.entry(red: red, green: green, blue: blue) == file.color(for: input))
        }
        var random = SeededGenerator(seed: 0x393)
        for _ in 0..<2_000 {
            let input = Color(
                red: Float.random(in: 0...1, using: &random), green: Float.random(in: 0...1, using: &random),
                blue: Float.random(in: 0...1, using: &random))
            // One step of 10-bit video is 1/1023.
            #expect(isClose(folded.color(for: input), file.color(for: input), within: 1 / 1023))
        }
    }

    @Test func aFoldedTableKeepsItsTitleAndRange() throws {
        let curves = try file("TITLE \"Curves\"\nLUT_1D_SIZE 2\nLUT_1D_INPUT_RANGE 0 2\n0 0 0\n1 1 1\n").viewfinderTable()
        #expect(curves.title == "Curves")
        #expect(curves.entry(red: 64, green: 32, blue: 0) == Color(red: 0.5, green: 0.25, blue: 0))
        let cube = try file("LUT_3D_INPUT_RANGE -1 1\n" + CubeText.threeDimensional(size: 2)).viewfinderTable()
        #expect(cube.title == nil && cube.size == 65)
        #expect(isClose(cube.entry(red: 0, green: 32, blue: 64), Color(red: 0.5, green: 0.75, blue: 1)))
    }

    // MARK: - Fuzzing (AGENTS.md: byte-level code is fuzzed)

    /// Tables that were read are always valid, whatever the bytes were, and give finite colors.
    func expectValid(_ file: ShapedCubeFile) {
        func expectValid(_ table: OneDimensionalColorLookupTable) {
            #expect(OneDimensionalColorLookupTable.sizeRange.contains(table.size))
            #expect(table.entries.count == table.size)
            #expect(table.entries.allSatisfy { $0.isAllowed })
            #expect(ColorLookupTable.isValidDomain(minimum: table.domainMinimum, maximum: table.domainMaximum))
        }
        switch file {
        case .cube(let table, let shaper):
            #expect(ColorLookupTable.sizeRange.contains(table.size))
            #expect(table.entries.count == table.size * table.size * table.size)
            #expect(table.entries.allSatisfy { $0.isAllowed })
            #expect(ColorLookupTable.isValidDomain(minimum: table.domainMinimum, maximum: table.domainMaximum))
            if let shaper { expectValid(shaper) }
        case .curves(let table): expectValid(table)
        }
        for value: Float in [-1e37, 0, 0.3, 1, 1e37, .nan, .infinity] {
            let output = file.color(for: Color(red: value, green: 0.5, blue: 1 - value))
            #expect(output.red.isFinite && output.green.isFinite && output.blue.isFinite)
        }
    }

    @Test func mutatedFilesAreReadOrRefusedNeverTrusted() {
        let seeds = [
            Self.shaped(),
            Self.shaped(header: ["TITLE \"Seed\"", "LUT_1D_SIZE 4", "LUT_1D_INPUT_RANGE -0.1 3", "LUT_3D_SIZE 2", "LUT_3D_INPUT_RANGE 0 4"],
                curve: [-1, 0, 2, 4]),
            "LUT_3D_INPUT_RANGE -1 1\n" + CubeText.threeDimensional(size: 2),
            "LUT_1D_INPUT_RANGE 0 2\n" + CubeText.oneDimensional(size: 4),
        ].map { [UInt8]($0.utf8) }
        let interesting: [UInt8] = Array("\n\r \t#.-+eE0139\"xTL_D".utf8) + [0x00, 0x7F, 0xFF]
        let lines = [
            "LUT_1D_SIZE 2", "LUT_1D_SIZE 65536", "LUT_3D_SIZE 2", "LUT_3D_SIZE 65", "LUT_1D_INPUT_RANGE 1 0",
            "LUT_1D_INPUT_RANGE -1e37 1e37", "LUT_3D_INPUT_RANGE 0 1e-45", "LUT_3D_INPUT_RANGE nan inf", "DOMAIN_MAX 2 2 2",
            "1e37 -1e37 1e37", "0 0 0",
        ].map { [UInt8](($0 + "\n").utf8) }
        var random = SeededGenerator(seed: 0x393)
        var shaped = 0
        var other = 0
        var refused = 0
        for _ in 0..<4_000 {
            var bytes = seeds[Int.random(in: 0..<seeds.count, using: &random)]
            for _ in 0..<Int.random(in: 1...3, using: &random) where !bytes.isEmpty {
                let at = Int.random(in: 0..<bytes.count, using: &random)
                switch Int.random(in: 0..<7, using: &random) {
                case 0: bytes[at] = UInt8.random(in: 0...255, using: &random)
                case 1: bytes.insert(interesting[Int.random(in: 0..<interesting.count, using: &random)], at: at)
                case 2: bytes.removeSubrange(at..<min(bytes.count, at + Int.random(in: 1...8, using: &random)))
                case 3: bytes.removeSubrange(at...)
                case 4: bytes[at] = interesting[Int.random(in: 0..<interesting.count, using: &random)]
                case 5:
                    // A whole line, at the start of one: the change most likely to still be read.
                    let start = bytes[..<at].lastIndex(of: CubeFile.newline).map { $0 + 1 } ?? 0
                    bytes.insert(contentsOf: lines[Int.random(in: 0..<lines.count, using: &random)], at: start)
                default: bytes.insert(contentsOf: bytes[at..<min(bytes.count, at + 12)], at: at)
                }
            }
            do {
                let file = try ShapedCubeFile(data: Data(bytes))
                expectValid(file)
                if case .cube(_, shaper: _?) = file { shaped += 1 } else { other += 1 }
            } catch {
                refused += 1
            }
        }
        // The mutations reach every outcome, so every path is fuzzed.
        #expect(shaped > 0 && other > 0 && refused > 0)
    }

    @Test func aFileOfTheLargestValuesFoldsOrIsRefused() throws {
        // The widest range and the largest numbers the grammar allows, at once.
        let text = """
            LUT_1D_SIZE 2
            LUT_1D_INPUT_RANGE -1e37 1e37
            LUT_3D_SIZE 2
            LUT_3D_INPUT_RANGE -1e37 1e37
            -1e37 -1e37 -1e37
            1e37 1e37 1e37

            """ + (0..<8).map { $0 % 2 == 0 ? "-1e37 1e37 0\n" : "1e37 -1e37 0\n" }.joined()
        let folded = try file(text).viewfinderTable()
        #expect(folded.entries.allSatisfy { $0.isAllowed })
    }
}
