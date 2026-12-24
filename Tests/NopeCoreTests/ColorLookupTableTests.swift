import Foundation
import Testing

@testable import NopeCore

/// Writes the text of a `.cube` file for the tests. Every table here is generated in code.
enum CubeText {
    /// A three-dimensional file whose entry at red, green and blue index is a function of the
    /// sample position from 0 to 1.
    ///
    /// - Parameters:
    ///   - size: The size to declare and write.
    ///   - header: Lines written before the size keyword.
    ///   - entries: How many entries to write; `size³` when `nil`.
    ///   - value: The output at a sample position.
    /// - Returns: The file's text, each line ending in a newline.
    static func threeDimensional(
        size: Int, header: [String] = [], entries: Int? = nil,
        value: (Double, Double, Double) -> (Double, Double, Double) = { ($0, $1, $2) }
    ) -> String {
        var lines = header + ["LUT_3D_SIZE \(size)"]
        let last = Double(max(size - 1, 1))
        var written = 0
        let wanted = entries ?? size * size * size
        outer: for blue in 0..<max(size, 1) {
            for green in 0..<max(size, 1) {
                for red in 0..<max(size, 1) {
                    if written == wanted { break outer }
                    let out = value(Double(red) / last, Double(green) / last, Double(blue) / last)
                    lines.append("\(out.0) \(out.1) \(out.2)")
                    written += 1
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// A one-dimensional file of `size` samples rising from 0 to 1.
    ///
    /// - Parameters:
    ///   - size: The size.
    ///   - header: Lines written before the size keyword.
    /// - Returns: The file's text.
    static func oneDimensional(size: Int, header: [String] = []) -> String {
        var lines = header + ["LUT_1D_SIZE \(size)"]
        for index in 0..<size {
            let value = Double(index) / Double(size - 1)
            lines.append("\(value) \(value) \(value)")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The bytes of a text.
    ///
    /// - Parameter text: The text.
    /// - Returns: Its UTF-8 bytes.
    static func data(_ text: String) -> Data {
        Data(text.utf8)
    }
}

/// The color lookup table (issue #350, decision 203): its checks, its lookup and the `.cube`
/// reader, with its limits and every refusal.
struct ColorLookupTableTests {
    typealias Color = ColorLookupTable.Color

    /// Reads a three-dimensional table from text.
    func table(_ text: String) throws(ColorLookupTableError) -> ColorLookupTable {
        try ColorLookupTable(cubeFile: CubeText.data(text))
    }

    /// The error reading a text throws, or `nil`.
    func error(_ text: String) -> ColorLookupTableError? {
        error(CubeText.data(text))
    }

    /// The error reading bytes throws, or `nil`.
    func error(_ data: Data) -> ColorLookupTableError? {
        do throws(ColorLookupTableError) {
            _ = try CubeFile(data: data)
            return nil
        } catch {
            return error
        }
    }

    /// The 2 × 2 × 2 table whose outputs are, at each corner, the product of the corner's
    /// coordinates (red), its red coordinate (green), and whether any coordinate is 1 (blue).
    /// Tetrahedral interpolation of it gives, by hand: the smallest input component, the red
    /// input, and the largest input component.
    func cornerTable() throws -> ColorLookupTable {
        try table(
            CubeText.threeDimensional(size: 2) { red, green, blue in
                (red * green * blue, red, max(red, green, blue))
            })
    }

    // MARK: - Making a table in code

    @Test func aTableMadeInCodeKeepsItsValues() throws {
        let entries = (0..<8).map { Color(red: Float($0), green: 0, blue: -1) }
        let table = try ColorLookupTable(
            size: 2, entries: entries, domainMinimum: Color(red: -1, green: 0, blue: 0),
            domainMaximum: Color(red: 1, green: 2, blue: 3), title: "Mine")
        #expect(table.size == 2)
        #expect(table.entries == entries)
        #expect(table.title == "Mine")
        #expect(!table.hasDefaultDomain)
        #expect(table.entry(red: 1, green: 1, blue: 0) == entries[3])
        #expect(table.entry(red: 0, green: 0, blue: 1) == entries[4])
    }

    // MARK: - Core Image's cube layout

    @Test func theCubeDataIsTheEntriesAsLittleEndianFloatTexels() throws {
        let entries = (0..<8).map { Color(red: Float($0), green: 0.5, blue: -2) }
        let table = try ColorLookupTable(size: 2, entries: entries)
        #expect(table.unitDomainEntries == entries)
        let data = table.cubeData
        #expect(data.count == 8 * ColorLookupTable.texelByteCount)
        let floats = stride(from: 0, to: data.count, by: 4).map { offset in
            Float(bitPattern: data[offset..<offset + 4].reversed().reduce(0) { $0 << 8 | UInt32($1) })
        }
        #expect(Array(floats[0..<8]) == [0, 0.5, -2, 1, 1, 0.5, -2, 1])
        #expect(floats[28] == 7)
        var bytes: [UInt8] = [9]
        ColorLookupTable.appendLittleEndian(Float(bitPattern: 0x0403_0201), to: &bytes)
        #expect(bytes == [9, 1, 2, 3, 4])
    }

    @Test func aTableWithAnotherDomainIsSampledOverZeroToOneForTheCube() throws {
        // The domain is -1 to 1 and the outputs equal the inputs, so over 0 to 1 the samples are
        // 0, 0.5 and 1.
        var entries: [Color] = []
        for blue in 0..<3 { for green in 0..<3 { for red in 0..<3 {
            entries.append(Color(red: Float(red - 1), green: Float(green - 1), blue: Float(blue - 1)))
        } } }
        let table = try ColorLookupTable(
            size: 3, entries: entries, domainMinimum: Color(red: -1, green: -1, blue: -1),
            domainMaximum: Color(red: 1, green: 1, blue: 1))
        let colors = table.unitDomainEntries
        #expect(colors.count == 27)
        #expect(colors[0] == Color(red: 0, green: 0, blue: 0))
        #expect(colors[1] == Color(red: 0.5, green: 0, blue: 0))
        #expect(colors[26] == Color(red: 1, green: 1, blue: 1))
        #expect(table.cubeData.count == 27 * 16)
    }

    @Test func theDefaultsAreTheSpecificationsOwn() throws {
        let table = try ColorLookupTable(size: 2, entries: Array(repeating: Color(red: 0, green: 0, blue: 0), count: 8))
        #expect(table.domainMinimum == Color(red: 0, green: 0, blue: 0))
        #expect(table.domainMaximum == Color(red: 1, green: 1, blue: 1))
        #expect(table.hasDefaultDomain)
        #expect(table.title == nil)
        #expect(ColorLookupTable.sizeRange == 2...65)
        #expect(ColorLookupTable.valueLimit == 1e37)
        #expect(OneDimensionalColorLookupTable.sizeRange == 2...65_536)
        #expect(CubeFile.maximumFileSize == 16_777_216)
        #expect(CubeFile.maximumLineLength == 250)
    }

    @Test func aTableMadeInCodeIsChecked() {
        let black = Color(red: 0, green: 0, blue: 0)
        #expect(throws: ColorLookupTableError.sizeOutOfRange(size: 1)) {
            try ColorLookupTable(size: 1, entries: [black])
        }
        #expect(throws: ColorLookupTableError.sizeOutOfRange(size: 66)) {
            try ColorLookupTable(size: 66, entries: [])
        }
        #expect(throws: ColorLookupTableError.wrongEntryCount(expected: 8, found: 7)) {
            try ColorLookupTable(size: 2, entries: Array(repeating: black, count: 7))
        }
        for bad in [Float.nan, .infinity, -.infinity, 2e37, -2e37] {
            var entries = Array(repeating: black, count: 8)
            entries[5] = Color(red: 0, green: bad, blue: 0)
            #expect(throws: ColorLookupTableError.invalidEntry(index: 5)) {
                try ColorLookupTable(size: 2, entries: entries)
            }
            entries[5] = Color(red: 0, green: 0, blue: bad)
            #expect(throws: ColorLookupTableError.invalidEntry(index: 5)) {
                try ColorLookupTable(size: 2, entries: entries)
            }
        }
        let entries = Array(repeating: black, count: 8)
        let domains: [(Color, Color)] = [
            (Color(red: 1, green: 0, blue: 0), Color(red: 1, green: 1, blue: 1)),
            (Color(red: 0, green: 2, blue: 0), Color(red: 1, green: 1, blue: 1)),
            (Color(red: 0, green: 0, blue: 1), Color(red: 1, green: 1, blue: 1)),
            (Color(red: .nan, green: 0, blue: 0), Color(red: 1, green: 1, blue: 1)),
            (Color(red: 0, green: 0, blue: 0), Color(red: 1, green: .infinity, blue: 1)),
        ]
        for (minimum, maximum) in domains {
            #expect(throws: ColorLookupTableError.invalidDomain) {
                try ColorLookupTable(size: 2, entries: entries, domainMinimum: minimum, domainMaximum: maximum)
            }
        }
    }

    // MARK: - Lookup

    @Test func eachOfTheSixTetrahedraGivesTheHandWorkedValue() throws {
        let table = try cornerTable()
        let inputs: [(Float, Float, Float)] = [
            (0.6, 0.4, 0.2), (0.6, 0.2, 0.4), (0.4, 0.2, 0.6), (0.2, 0.4, 0.6), (0.2, 0.6, 0.4), (0.4, 0.6, 0.2),
        ]
        for (red, green, blue) in inputs {
            let output = table.color(for: Color(red: red, green: green, blue: blue))
            #expect(abs(output.red - min(red, green, blue)) < 1e-6)
            #expect(abs(output.green - red) < 1e-6)
            #expect(abs(output.blue - max(red, green, blue)) < 1e-6)
        }
    }

    @Test func samplesComeBackExactly() throws {
        let table = try table(CubeText.threeDimensional(size: 3) { ($2, $0 * $0, 1 - $1) })
        for blue in 0..<3 {
            for green in 0..<3 {
                for red in 0..<3 {
                    let input = Color(red: Float(red) / 2, green: Float(green) / 2, blue: Float(blue) / 2)
                    #expect(table.color(for: input) == table.entry(red: red, green: green, blue: blue))
                }
            }
        }
    }

    @Test func theDomainMapsOntoTheSamplesAndClampsOutside() throws {
        let text = CubeText.threeDimensional(size: 3, header: ["DOMAIN_MIN -1 0 0", "DOMAIN_MAX 1 2 4"]) { red, green, blue in
            (red * 2 - 1, green * 2, blue * 4)
        }
        let table = try table(text)
        #expect(table.domainMinimum == Color(red: -1, green: 0, blue: 0))
        #expect(table.domainMaximum == Color(red: 1, green: 2, blue: 4))
        let middle = table.color(for: Color(red: 0.5, green: 1.5, blue: 1))
        #expect(abs(middle.red - 0.5) < 1e-6 && abs(middle.green - 1.5) < 1e-6 && abs(middle.blue - 1) < 1e-6)
        // Outside the domain each component is clamped; NaN reads as the lower bound.
        #expect(table.color(for: Color(red: 5, green: -3, blue: .nan)) == Color(red: 1, green: 0, blue: 0))
    }

    @Test func thePositionOfTheUpperBoundIsTheLastCell() {
        let top = ColorLookupTable.position(1, from: 0, to: 1, size: 5)
        #expect(top.index == 3 && top.fraction == 1)
        let inside = ColorLookupTable.position(0.6, from: 0, to: 1, size: 3)
        #expect(inside.index == 1 && abs(inside.fraction - 0.2) < 1e-6)
    }

    // MARK: - Reading .cube files

    @Test func aFullFileIsRead() throws {
        let text = [
            "# A comment, with \"quotes\" and a tab\tinside", "", "  \t ", "TITLE \"Warm look\"",
            "\tDOMAIN_MIN 0 0 0  ", "DOMAIN_MAX 1.0 1. 1e0", "LUT_3D_SIZE 2", "0 0 0", "1 0 0",
            "# Comments may go anywhere", " 0 .75 0\t", "1 0.75 0", "0 .25 1", "+1 2.5E-1 1", "0 1 1", "-0.0e+0 1 1",
        ].joined(separator: "\n")
        let table = try table(text)
        #expect(table.title == "Warm look")
        #expect(table.size == 2)
        #expect(table.entries[2] == Color(red: 0, green: 0.75, blue: 0))
        #expect(table.entries[5] == Color(red: 1, green: 0.25, blue: 1))
        #expect(table.entries[7] == Color(red: 0, green: 1, blue: 1))
        #expect(table.hasDefaultDomain)
    }

    @Test func windowsLineEndingsAreRead() throws {
        let text = CubeText.threeDimensional(size: 2, header: ["TITLE \"\""]).replacingOccurrences(of: "\n", with: "\r\n")
        let table = try table(text)
        #expect(table.title == "")
        #expect(table.size == 2)
    }

    @Test func theLargestTablesAreRead() throws {
        let large = try table(CubeText.threeDimensional(size: 65))
        #expect(large.entries.count == 274_625)
        guard case .oneDimensional(let curves) = try CubeFile(data: CubeText.data(CubeText.oneDimensional(size: 65_536)))
        else { Issue.record("not one-dimensional"); return }
        #expect(curves.entries.count == 65_536)
    }

    @Test func aOneDimensionalFileIsReadButNotAsAThreeDimensionalTable() throws {
        let text = CubeText.oneDimensional(size: 3, header: ["TITLE \"Curve\"", "DOMAIN_MIN 0 0 0", "DOMAIN_MAX 1 2 3"])
        guard case .oneDimensional(let curves) = try CubeFile(data: CubeText.data(text)) else {
            Issue.record("not one-dimensional")
            return
        }
        #expect(curves.size == 3)
        #expect(curves.title == "Curve")
        #expect(curves.entries[1] == Color(red: 0.5, green: 0.5, blue: 0.5))
        #expect(curves.domainMinimum == Color(red: 0, green: 0, blue: 0))
        #expect(curves.domainMaximum == Color(red: 1, green: 2, blue: 3))
        #expect(throws: ColorLookupTableError.oneDimensionalTable(size: 3)) { try table(text) }
        // A one-dimensional file is checked like any other.
        #expect(error(CubeText.oneDimensional(size: 65_537)) == .sizeOutOfRange(size: 65_537))
        #expect(error("LUT_1D_SIZE 1\n0 0 0\n") == .sizeOutOfRange(size: 1))
        #expect(error("LUT_1D_SIZE 2\n0 0 0\n") == .wrongEntryCount(expected: 2, found: 1))
        #expect(error("LUT_1D_SIZE 2\n0 0 0\n1 1 1\n1 1 1\n") == .tooManyEntries(line: 4))
        #expect(error("LUT_1D_SIZE 2\n0 0 nan\n") == .malformedLine(line: 2))
        #expect(error("LUT_1D_SIZE 2\n0 0 1e38\n") == .numberOutOfRange(line: 2))
        #expect(error("DOMAIN_MAX 0 1 1\nLUT_1D_SIZE 2\n0 0 0\n1 1 1\n") == .invalidDomain)
    }

    @Test func aThreeDimensionalFileIsReadAsSuch() throws {
        guard case .threeDimensional(let table) = try CubeFile(data: CubeText.data(CubeText.threeDimensional(size: 2)))
        else { Issue.record("not three-dimensional"); return }
        #expect(table.size == 2)
    }

    @Test func theLimitsAreEnforced() {
        #expect(error(Data(count: CubeFile.maximumFileSize + 1)) == .fileTooLarge(byteCount: 16_777_217))
        #expect(error(CubeText.threeDimensional(size: 66)) == .sizeOutOfRange(size: 66))
        #expect(error(CubeText.threeDimensional(size: 1)) == .sizeOutOfRange(size: 1))
        #expect(error("LUT_3D_SIZE 0\n") == .sizeOutOfRange(size: 0))
        #expect(error("LUT_3D_SIZE 999999999\n") == .sizeOutOfRange(size: 999_999_999))
        let longest = "#" + String(repeating: "x", count: 249)
        #expect(error(longest + "\n" + CubeText.threeDimensional(size: 2)) == nil)
        #expect(error(longest + "x\n" + CubeText.threeDimensional(size: 2)) == .lineTooLong(line: 1))
        // A long last line without a newline is refused too.
        #expect(error(CubeText.threeDimensional(size: 2) + longest + "x") == .lineTooLong(line: 10))
    }

    @Test func onlyPrintableTextAndTabsAreAllowed() {
        let valid = CubeText.threeDimensional(size: 2)
        #expect(error("TITLE \"a\u{0}b\"\n" + valid) == .invalidCharacter(line: 1))
        #expect(error("# \u{7F}\n" + valid) == .invalidCharacter(line: 1))
        // A carriage return is allowed only right before a newline.
        #expect(error("LUT_3D_SIZE 2\r0 0 0\n") == .invalidCharacter(line: 1))
        #expect(error(valid + "\r") == .invalidCharacter(line: 10))
        var bytes = [UInt8](CubeText.data(valid))
        bytes.insert(0xFF, at: 0)
        #expect(error(Data(bytes)) == .invalidCharacter(line: 1))
    }

    /// A comment may hold text beyond ASCII, as real files' copyright lines do; it is never read.
    @Test func aCommentMayHoldTextBeyondASCII() {
        let valid = CubeText.threeDimensional(size: 2)
        #expect(error("#Website: \u{A9} example\n" + valid) == nil)
        #expect(error("# caf\u{E9} \u{1F3A8}\t\n" + valid) == nil)
        // Control bytes are still refused in a comment.
        #expect(error("# a\u{0}b\n" + valid) == .invalidCharacter(line: 1))
        #expect(error("# a\u{1B}b\n" + valid) == .invalidCharacter(line: 1))
        // A comment's character doesn't make a keyword or table line beyond ASCII allowed.
        #expect(error("#\n" + valid + "0 0 0 \u{A9}\n") == .invalidCharacter(line: 11))
    }

    /// A title may hold well-formed UTF-8, as downloaded files' accented names do.
    @Test func aTitleMayHoldUTF8() throws {
        let valid = CubeText.threeDimensional(size: 2)
        #expect(try table("TITLE \"Caf\u{E9} \u{A9}\"\n" + valid).title == "Caf\u{E9} \u{A9}")
        // Malformed UTF-8 and control bytes are refused.
        #expect(error(CubeText.data("TITLE \"a") + Data([0xC3]) + CubeText.data("\"\n" + valid)) == .invalidCharacter(line: 1))
        #expect(error(CubeText.data("TITLE \"a") + Data([0xFF, 0xFE]) + CubeText.data("\"\n" + valid)) == .invalidCharacter(line: 1))
        #expect(error("TITLE \"a\u{1B}\"\n" + valid) == .invalidCharacter(line: 1))
        // C1 controls and bidirectional formatting characters are refused in a title.
        for refused in ["\u{85}", "\u{9F}", "\u{61C}", "\u{200E}", "\u{200F}", "\u{2028}", "\u{2029}", "\u{202A}", "\u{202E}", "\u{2066}", "\u{2069}"] {
            #expect(error("TITLE \"a\(refused)b\"\n" + valid) == .invalidCharacter(line: 1))
        }
        #expect(!CubeReader.isRefusedInTitle("\u{2065}"))
        #expect(!CubeReader.isRefusedInTitle("\u{A0}"))
        // Other keywords and table data stay ASCII only.
        #expect(error("DOMAIN_MIN 0 0 0\u{A0}\n" + valid) == .invalidCharacter(line: 1))
        #expect(error("LUT_3D_SIZE 2\n0 0 0\u{E9}\n") == .invalidCharacter(line: 2))
    }

    /// Resolve's input range is accepted as 0 to 1 only, the default domain (issue #362).
    @Test func resolvesStandardInputRangeIsAccepted() throws {
        let valid = CubeText.threeDimensional(size: 2)
        let plain = try table(valid)
        #expect(try table("LUT_3D_INPUT_RANGE 0 1\n" + valid) == plain)
        #expect(try table("LUT_3D_INPUT_RANGE 0.0 1.000000\n" + valid) == plain)
        #expect(error("LUT_3D_INPUT_RANGE 0 2\n" + valid) == .unsupportedKeyword(line: 1))
        #expect(error("LUT_3D_INPUT_RANGE -1 1\n" + valid) == .unsupportedKeyword(line: 1))
        #expect(error("LUT_3D_INPUT_RANGE 0 1 1\n" + valid) == .unsupportedKeyword(line: 1))
        #expect(error("LUT_3D_INPUT_RANGE 0\n" + valid) == .unsupportedKeyword(line: 1))
        #expect(error("LUT_3D_INPUT_RANGE 0 x\n" + valid) == .malformedLine(line: 1))
        #expect(error("LUT_3D_INPUT_RANGE 0 1e99\n" + valid) == .numberOutOfRange(line: 1))
        #expect(error("LUT_3D_INPUT_RANGE 0 1\nLUT_3D_INPUT_RANGE 0 1\n" + valid) == .repeatedKeyword(line: 2))
        // It can't stand beside another domain, or in a curve file.
        #expect(error("LUT_3D_INPUT_RANGE 0 1\nDOMAIN_MAX 2 2 2\n" + valid) == .invalidDomain)
        #expect(error("LUT_3D_INPUT_RANGE 0 1\nDOMAIN_MIN -1 0 0\n" + valid) == .invalidDomain)
        #expect(error("LUT_3D_INPUT_RANGE 0 1\nDOMAIN_MIN 0 0 0\nDOMAIN_MAX 1 1 1\n" + valid) == nil)
        #expect(error("LUT_3D_INPUT_RANGE 0 1\nLUT_1D_SIZE 2\n0 0 0\n1 1 1\n") == .invalidDomain)
    }

    /// A UTF-8 byte order mark at the start is skipped; anywhere else it is refused.
    @Test func aByteOrderMarkAtTheStartIsSkipped() throws {
        let valid = CubeText.threeDimensional(size: 2)
        let withMark = Data([0xEF, 0xBB, 0xBF]) + CubeText.data(valid)
        #expect(try CubeFile(data: withMark) == CubeFile(data: CubeText.data(valid)))
        #expect(error(Data([0xEF, 0xBB, 0xBF]) + CubeText.data("# first\n" + valid)) == nil)
        #expect(error(CubeText.data("# first\n") + Data([0xEF, 0xBB, 0xBF]) + CubeText.data(valid)) == .invalidCharacter(line: 2))
        #expect(error(Data([0xEF, 0xBB, 0xBF])) == .missingSize)
    }

    @Test func numbersAreWrittenAsTheSpecificationAllows() {
        for good in ["1", "-1", "+1", ".5", "1.", "1.5", "1e3", "1E-3", "1.5e+2", "-.5e1", "0"] {
            #expect(CubeReader.isNumber(ArraySlice(good.utf8)), "\(good)")
        }
        for bad in ["", "-", "+", ".", "-.", "1e", "1e+", "e1", "1.2.3", "0x10", "1f", "--1", "1e1.5", "1,5", "nan", "inf"] {
            #expect(!CubeReader.isNumber(ArraySlice(bad.utf8)), "\(bad)")
        }
        for bad in ["0x10 0 0", "-nan 0 0", "+inf 0 0", "1.2.3 0 0", "- 0 0", "0 0", "0 0 0 0", "1e 0 0"] {
            #expect(error("LUT_3D_SIZE 2\n" + bad + "\n") == .malformedLine(line: 2), "\(bad)")
        }
        for big in ["1e38 0 0", "0 -2e37 0", "0 0 1e400", "0 0 -1e400"] {
            #expect(error("LUT_3D_SIZE 2\n" + big + "\n") == .numberOutOfRange(line: 2), "\(big)")
        }
        #expect(error("DOMAIN_MIN 0 0 1e99\n") == .numberOutOfRange(line: 1))
        #expect(error("LUT_3D_SIZE 2\n1e37 -1e37 0\n") == .wrongEntryCount(expected: 8, found: 1))
    }

    @Test func keywordsFollowTheRules() {
        let valid = CubeText.threeDimensional(size: 2)
        #expect(error("LUT_3D_INPUT_RANGE 0 2\n" + valid) == .unsupportedKeyword(line: 1))
        #expect(error("lut_3d_size 2\n") == .unsupportedKeyword(line: 1))
        #expect(error("nan 0 0\n") == .unsupportedKeyword(line: 1))
        #expect(error("TITLE \"a\"\nTITLE \"b\"\n" + valid) == .repeatedKeyword(line: 2))
        #expect(error("DOMAIN_MIN 0 0 0\nDOMAIN_MIN 0 0 0\n") == .repeatedKeyword(line: 2))
        #expect(error(valid + "TITLE \"late\"\n") == .keywordAfterTableData(line: 10))
        #expect(error("LUT_3D_SIZE 2\n0 0 0\nDOMAIN_MAX 1 1 1\n") == .keywordAfterTableData(line: 3))
        #expect(error("LUT_1D_SIZE 2\nLUT_3D_SIZE 2\n") == .conflictingTableKinds(line: 2))
        #expect(error("LUT_3D_SIZE 2\nLUT_1D_SIZE 2\n") == .conflictingTableKinds(line: 2))
        #expect(error("0 0 0\nLUT_3D_SIZE 2\n") == .tableDataBeforeSize(line: 1))
        // A comment starts in the first column (section 5.8); an indented "#" is not a comment.
        #expect(error("LUT_3D_SIZE 2\n  # indented\n") == .malformedLine(line: 2))
    }

    @Test func keywordValuesAreChecked() {
        for bad in ["TITLE", "TITLE x", "TITLE \"x", "TITLE x\"", "TITLE \"", "TITLE \"a\"b\"", "TITLE \"a\" b"] {
            #expect(error(bad + "\n") == .malformedLine(line: 1), "\(bad)")
        }
        #expect(error("TITLE\t \"spaced  out\" \t\n" + CubeText.threeDimensional(size: 2)) == nil)
        for bad in ["LUT_3D_SIZE", "LUT_3D_SIZE 2 2", "LUT_3D_SIZE 2.0", "LUT_3D_SIZE -2", "LUT_3D_SIZE +2",
            "LUT_3D_SIZE 1234567890", "LUT_1D_SIZE x2"]
        {
            #expect(error(bad + "\n") == .malformedLine(line: 1), "\(bad)")
        }
        for bad in ["DOMAIN_MIN 0 0", "DOMAIN_MAX 1 1 1 1", "DOMAIN_MIN a 0 0"] {
            #expect(error(bad + "\n") == .malformedLine(line: 1), "\(bad)")
        }
    }

    @Test func theFileMustBeComplete() {
        #expect(error("") == .missingSize)
        #expect(error("TITLE \"no table\"\n# nothing else\n") == .missingSize)
        #expect(error(CubeText.threeDimensional(size: 2, entries: 7)) == .wrongEntryCount(expected: 8, found: 7))
        #expect(error(CubeText.threeDimensional(size: 2) + "1 1 1\n") == .tooManyEntries(line: 10))
        let reversed = CubeText.threeDimensional(size: 2, header: ["DOMAIN_MIN 0 1 0", "DOMAIN_MAX 1 1 1"])
        #expect(error(reversed) == .invalidDomain)
    }

    @Test func theCharacterClassesAreTheSpecificationsOwn() {
        #expect(CubeReader.isTextOrTab(0x20) && CubeReader.isTextOrTab(0x7E) && CubeReader.isTextOrTab(0x09))
        #expect(!CubeReader.isTextOrTab(0x1F) && !CubeReader.isTextOrTab(0x7F) && !CubeReader.isTextOrTab(0x0D))
        #expect(CubeReader.isSpace(0x20) && CubeReader.isSpace(0x09) && !CubeReader.isSpace(0x41))
        #expect(CubeReader.isLetter(UInt8(ascii: "a")) && CubeReader.isLetter(UInt8(ascii: "Z")))
        #expect(!CubeReader.isLetter(UInt8(ascii: "_")) && !CubeReader.isLetter(UInt8(ascii: "1")))
        #expect(CubeFile.maximumSizeDigits == 9)
    }

    // MARK: - Fuzzing (AGENTS.md: byte-level code is fuzzed)

    /// A table that was read is always valid, whatever the bytes were.
    func expectValid(_ file: CubeFile) {
        switch file {
        case .threeDimensional(let table):
            #expect(ColorLookupTable.sizeRange.contains(table.size))
            #expect(table.entries.count == table.size * table.size * table.size)
            #expect(table.entries.allSatisfy { $0.isAllowed })
            #expect(ColorLookupTable.isValidDomain(minimum: table.domainMinimum, maximum: table.domainMaximum))
        case .oneDimensional(let table):
            #expect(OneDimensionalColorLookupTable.sizeRange.contains(table.size))
            #expect(table.entries.count == table.size)
            #expect(table.entries.allSatisfy { $0.isAllowed })
            #expect(ColorLookupTable.isValidDomain(minimum: table.domainMinimum, maximum: table.domainMaximum))
        }
    }

    @Test func mutatedFilesAreReadOrRefusedNeverTrusted() {
        let seeds = [
            CubeText.threeDimensional(size: 2, header: ["TITLE \"Seed\"", "# comment"]),
            CubeText.threeDimensional(size: 3, header: ["DOMAIN_MIN -1 -1 -1", "DOMAIN_MAX 1 1 1"]) { ($0, $2, $1) },
            CubeText.oneDimensional(size: 4, header: ["TITLE \"Curve\""]),
        ].map { [UInt8]($0.utf8) }
        let interesting: [UInt8] = Array("\n\r \t#.-+eE09\"xTL_".utf8) + [0x00, 0x7F, 0xFF]
        let keywordLines = ["LUT_3D_SIZE 2", "LUT_1D_SIZE 2", "TITLE \"t\"", "DOMAIN_MIN 1 1 1", "DOMAIN_MAX 0 0 0",
            "LUT_3D_SIZE 65", "1e99 0 0", "nan nan nan"].map { [UInt8](($0 + "\n").utf8) }
        var random = SeededGenerator(seed: 0x350)
        var accepted = 0
        var refused = 0
        for _ in 0..<3_000 {
            var bytes = seeds[Int.random(in: 0..<seeds.count, using: &random)]
            for _ in 0..<Int.random(in: 1...4, using: &random) where !bytes.isEmpty {
                let at = Int.random(in: 0..<bytes.count, using: &random)
                switch Int.random(in: 0..<6, using: &random) {
                case 0: bytes[at] = UInt8.random(in: 0...255, using: &random)
                case 1: bytes.insert(interesting[Int.random(in: 0..<interesting.count, using: &random)], at: at)
                case 2: bytes.removeSubrange(at..<min(bytes.count, at + Int.random(in: 1...8, using: &random)))
                case 3: bytes.removeSubrange(at...)
                case 4: bytes.insert(contentsOf: keywordLines[Int.random(in: 0..<keywordLines.count, using: &random)], at: at)
                default: bytes.insert(contentsOf: bytes[at..<min(bytes.count, at + 12)], at: at)
                }
            }
            do {
                expectValid(try CubeFile(data: Data(bytes)))
                accepted += 1
            } catch {
                refused += 1
            }
        }
        // The mutations reach both outcomes, so both paths are fuzzed.
        #expect(accepted > 0 && refused > 0)
    }

    @Test func randomBytesAreRefusedOrReadSafely() {
        var random = SeededGenerator(seed: 0xC0BE)
        for _ in 0..<1_000 {
            let count = Int.random(in: 0...600, using: &random)
            let bytes = (0..<count).map { _ in UInt8.random(in: 0...255, using: &random) }
            if let file = try? CubeFile(data: Data(bytes)) { expectValid(file) }
        }
    }
}
