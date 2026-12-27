import Compression
import Foundation
import Testing

@testable import NopeCore

/// The develop settings a DNG carries for a picture style (issue #362;
/// docs/research/dng-look-settings.md). The expected bytes were computed apart from this code,
/// by a script that writes the same format and whose files a RAW editor opened styled.
struct DNGLookSettingsTests {
    /// A table of 2 points per axis: red and blue swapped, green at a quarter.
    static func swap() throws -> ColorLookupTable {
        var entries: [ColorLookupTable.Color] = []
        for blue in 0..<2 {
            for green in 0..<2 {
                for red in 0..<2 {
                    entries.append(.init(red: Float(blue), green: Float(green) * 0.25, blue: Float(red)))
                }
            }
        }
        return try ColorLookupTable(size: 2, entries: entries)
    }

    /// A table that changes nothing.
    static func identity(size: Int) throws -> ColorLookupTable {
        let last = Float(size - 1)
        var entries: [ColorLookupTable.Color] = []
        for blue in 0..<size {
            for green in 0..<size {
                for red in 0..<size {
                    entries.append(.init(red: Float(red) / last, green: Float(green) / last, blue: Float(blue) / last))
                }
            }
        }
        return try ColorLookupTable(size: size, entries: entries)
    }

    /// ``swap()``'s block.
    static let swapBlock =
        "01000000010000000300000002000000fffffffffffffeffffff0000ffff0040fffffeff004000000000fffffeff"
        + "ffffffffffff00000040feffffff0040ffff00000000010000000000000000000000000000000000000000000040"

    /// ``swap()``'s block as the text of the packet's table.
    static let swapText =
        "71000I|BMt{[OS019rr03r@@02iSS003r@@0cSn%#8Sn%06r@@:Oc3%#5rr0:0000##q@@0cSn%09rr0-C*Y@09rr0:6rr019rr000000000"
        + "00000000000000000Gjb%|h/@3"

    static func hex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    /// The value of the packet's one property with this name.
    static func attribute(_ name: String, in packet: Data) throws -> String {
        let text = try #require(String(data: packet, encoding: .utf8))
        let parts = text.components(separatedBy: "\(name)=\"")
        try #require(parts.count >= 2)
        return String(parts[1].prefix { $0 != "\"" })
    }

    // MARK: The base curve

    @Test func aCurveNeedsTwoSamplesFromZeroToOnePerChannel() {
        let line = [0.0, 1.0]
        #expect(DNGLookBaseCurve(red: line, green: line, blue: line) != nil)
        #expect(DNGLookBaseCurve(red: [0], green: line, blue: line) == nil)
        #expect(DNGLookBaseCurve(red: line, green: [], blue: line) == nil)
        #expect(DNGLookBaseCurve(red: line, green: line, blue: [0, 1.01]) == nil)
        #expect(DNGLookBaseCurve(red: [-0.01, 1], green: line, blue: line) == nil)
        #expect(DNGLookBaseCurve(red: [.nan, 1], green: line, blue: line) == nil)
    }

    @Test func aCurveIsReadBetweenItsSamplesAndClampedAtItsEnds() {
        let samples = [0.1, 0.5, 0.7]
        #expect(DNGLookBaseCurve.value(at: 0, in: samples) == 0.1)
        #expect(DNGLookBaseCurve.value(at: 0.5, in: samples) == 0.5)
        #expect(abs(DNGLookBaseCurve.value(at: 0.25, in: samples) - 0.3) < 1e-12)
        #expect(abs(DNGLookBaseCurve.value(at: 0.75, in: samples) - 0.6) < 1e-12)
        #expect(abs(DNGLookBaseCurve.value(at: 1, in: samples) - 0.7) < 1e-12)
        #expect(DNGLookBaseCurve.value(at: -1, in: samples) == 0.1)
        #expect(abs(DNGLookBaseCurve.value(at: 2, in: samples) - 0.7) < 1e-12)
        #expect(DNGLookBaseCurve.value(at: .nan, in: samples) == 0.1)
    }

    // MARK: The table block

    @Test func theBlockHoldsTheTableAsDifferencesFromTheIdentity() throws {
        #expect(Self.hex(DNGLookSettings.tableBlock(of: try Self.swap(), baseCurve: nil)) == Self.swapBlock)
    }

    @Test(arguments: [2, 17, 32])
    func anIdentityTableIsAllZeros(size: Int) throws {
        let block = DNGLookSettings.tableBlock(of: try Self.identity(size: size), baseCurve: nil)
        #expect(block.count == 16 + size * size * size * 6 + 28)
        #expect(block[12] == UInt8(size))
        // The identity's rounding and a table's own differ by at most one step of 16 bits.
        let samples = block.dropFirst(16).dropLast(28)
        let steps = stride(from: samples.startIndex, to: samples.endIndex, by: 2).map {
            Int16(bitPattern: UInt16(samples[$0]) | UInt16(samples[$0 + 1]) << 8)
        }
        #expect(steps.allSatisfy { abs($0) <= 1 })
    }

    @Test func aTableLargerThanTheFormatAllowsIsSampledAtItsMost() throws {
        #expect(DNGLookSettings.storedSize(of: try Self.identity(size: 33), baseCurve: nil) == 32)
        #expect(DNGLookSettings.storedSize(of: try Self.identity(size: 17), baseCurve: nil) == 17)
        #expect(DNGLookSettings.tableBlock(of: try Self.identity(size: 33), baseCurve: nil).count == 196_652)
    }

    /// The curve goes in front of the table, on each channel, and gets every point the format
    /// has, also with a small table.
    @Test func aBaseCurveIsComposedInFrontOfTheTable() throws {
        let curve = try #require(DNGLookBaseCurve(red: [0, 0.2, 1], green: [0, 1], blue: [1, 0]))
        let size = 32
        let block = DNGLookSettings.tableBlock(of: try Self.swap(), baseCurve: curve)
        #expect(block[12] == 32)
        #expect(block.count == 196_652)
        for (red, green, blue) in [(0, 0, 0), (10, 20, 5), (31, 31, 31), (16, 0, 31)] {
            let start = 16 + ((red * size + green) * size + blue) * 6
            let stored = [red, green, blue].enumerated().map { channel, index in
                let delta = Int(block[start + channel * 2]) | Int(block[start + channel * 2 + 1]) << 8
                return Double((delta + (index * 65_535 + 16) / 31) & 0xFFFF) / 65_535
            }
            // The table swaps red and blue and quarters green.
            let position = Double(red) / 31
            let curvedRed = position < 0.5 ? position * 0.4 : 0.2 + (position - 0.5) * 1.6
            #expect(abs(stored[0] - (1 - Double(blue) / 31)) < 1e-4)
            #expect(abs(stored[1] - Double(green) / 31 * 0.25) < 1e-4)
            #expect(abs(stored[2] - curvedRed) < 1e-4)
        }
    }

    @Test func aSampleIsClampedAndANaNIsZero() {
        #expect(DNGLookSettings.sample(-0.5) == 0)
        #expect(DNGLookSettings.sample(1.5) == 65_535)
        #expect(DNGLookSettings.sample(.nan) == 0)
        #expect(DNGLookSettings.sample(0.5) == 32_768)
        #expect((0..<5).map { DNGLookSettings.identity(at: $0, size: 5) } == [0, 16_384, 32_768, 49_151, 65_535])
    }

    // MARK: The encodings

    @Test func theChecksumIsAdler32() {
        #expect(DNGLookSettings.adler32(of: Array("Wikipedia".utf8)) == 0x11E6_0398)
        #expect(DNGLookSettings.adler32(of: (0..<100_000).map { UInt8($0 % 251) }) == 0x84CB_A994)
        #expect(DNGLookSettings.adler32(of: []) == 1)
    }

    @Test func base85GroupsAreLittleEndianWordsAndShortEnds() {
        let known: [([UInt8], String)] = [
            (Array(1...11), "aYOo1qLpN2ubf1"), ([0xFF], "03"), ([0xFF, 0xFF], "069"), ([0xFF, 0xFF, 0xFF], "09rr"),
            ([0xFF, 0xFF, 0xFF, 0xFF], "0cSn%"), ([0, 0, 0, 0], "00000"), ([84, 0, 0, 0], "#0000"), ([], ""),
        ]
        for (bytes, text) in known { #expect(DNGLookSettings.base85(bytes) == text) }
        #expect(Set(DNGLookSettings.base85Alphabet).count == 85)
    }

    @Test func aFingerprintIs32DigitsOfTheBytes() throws {
        #expect(DNGLookSettings.fingerprint(of: Array("foobar".utf8)) == "85944171F73967E80EACEE9155645B45")
        #expect(DNGLookSettings.fingerprint(of: []) == "CBF29CE484222325CBF29CE484222325")
        // A hash with leading zeros keeps all its digits.
        for index in 0..<200 { #expect(DNGLookSettings.fingerprint(of: Array("\(index)".utf8)).count == 32) }
    }

    /// The system's own zlib decoder reads the stored blocks back, across block limits.
    @Test(arguments: [0, 1, 92, 65_534, 65_535, 65_536, 131_070, 196_652])
    func theStreamIsAZlibStreamOfStoredBlocks(count: Int) throws {
        let block = (0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ $0 >> 8) }
        let stream = DNGLookSettings.compressed(block)
        #expect(Array(stream.prefix(4)) == DNGLookSettings.littleEndian(UInt32(count)))
        #expect(Array(stream[4..<6]) == [0x78, 0x01])
        #expect((Int(stream[4]) << 8 | Int(stream[5])) % 31 == 0)
        #expect(stream.suffix(4) == DNGLookSettings.littleEndian(DNGLookSettings.adler32(of: block)).reversed()[...])
        let deflated = Array(stream.dropFirst(6).dropLast(4))
        var output = [UInt8](repeating: 0, count: count + 16)
        let written = compression_decode_buffer(&output, output.count, deflated, deflated.count, nil, COMPRESSION_ZLIB)
        #expect(Array(output.prefix(written)) == block)
    }

    // MARK: The packet

    @Test func thePacketHoldsTheLookAndItsTable() throws {
        let look = DNGLookSettings(table: try Self.swap(), name: "Blue & Red", group: "Picture <Styles>", baseCurve: nil)
        #expect(DNGLookSettings.tag == 700)
        let name = "15FDC1DCFF9709B5A7825B23E105BF45"
        #expect(try Self.attribute("crs:Table_\(name)", in: look.packet) == Self.swapText)
        #expect(try Self.attribute("crs:RGBTable", in: look.packet) == name)
        #expect(try Self.attribute("crs:UUID", in: look.packet) == "B3234592ECAED57868EB73885CF075F9")
        #expect(try Self.attribute("crs:Name", in: look.packet) == "Blue &amp; Red")
        #expect(try Self.attribute("crs:Amount", in: look.packet) == "1")
        let text = try #require(String(data: look.packet, encoding: .utf8))
        #expect(text.contains("<rdf:li xml:lang=\"x-default\">Picture &lt;Styles&gt;</rdf:li>"))
        #expect(text.hasPrefix("<?xpacket begin=\"\u{FEFF}\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>\n"))
        #expect(text.hasSuffix("<?xpacket end=\"w\"?>"))
    }

    /// A system XML parser reads the packet, and the table's text comes back whole.
    @Test func thePacketIsWellFormedXMLWhateverTheName() throws {
        let look = DNGLookSettings(
            table: try Self.identity(size: 9), name: "\"Quoted\" <b> & 'it'\u{1}\n\t 写真 🎞", group: "Group",
            baseCurve: nil)
        let reader = PacketReader()
        let parser = XMLParser(data: look.packet)
        parser.delegate = reader
        #expect(parser.parse())
        #expect(reader.attributes["crs:Name"] == "\"Quoted\" <b> & 'it' 写真 🎞")
        let block = DNGLookSettings.tableBlock(of: try Self.identity(size: 9), baseCurve: nil)
        #expect(
            reader.attributes["crs:Table_\(DNGLookSettings.fingerprint(of: block))"]
                == DNGLookSettings.base85(DNGLookSettings.compressed(block)))
    }

    /// The table's text is in the packet as it is, apostrophes included: Camera Raw drops a table
    /// whose text holds `&apos;` (docs/research/dng-look-settings.md).
    @Test func theTablesTextIsNotEscaped() throws {
        let table = try Self.identity(size: 9)
        let text = DNGLookSettings.base85(DNGLookSettings.compressed(DNGLookSettings.tableBlock(of: table, baseCurve: nil)))
        #expect(text.contains("'"))
        let look = DNGLookSettings(table: table, name: "Name", group: "Group", baseCurve: nil)
        #expect(look.packet.range(of: Data("=\"\(text)\"".utf8)) != nil)
    }

    /// Collects every attribute of a packet.
    final class PacketReader: NSObject, XMLParserDelegate {
        var attributes: [String: String] = [:]

        func parser(
            _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName: String?,
            attributes found: [String: String]
        ) {
            attributes.merge(found) { first, _ in first }
        }
    }

    @Test func thePacketIsTheSameForTheSameStyleAndDiffersWithTheNameOrTable() throws {
        let one = DNGLookSettings(table: try Self.swap(), name: "One", group: "G", baseCurve: nil)
        #expect(one == DNGLookSettings(table: try Self.swap(), name: "One", group: "G", baseCurve: nil))
        let two = DNGLookSettings(table: try Self.swap(), name: "Two", group: "G", baseCurve: nil)
        #expect(try Self.attribute("crs:RGBTable", in: one.packet) == Self.attribute("crs:RGBTable", in: two.packet))
        #expect(try Self.attribute("crs:UUID", in: one.packet) != Self.attribute("crs:UUID", in: two.packet))
        let other = DNGLookSettings(table: try Self.identity(size: 2), name: "One", group: "G", baseCurve: nil)
        #expect(try Self.attribute("crs:RGBTable", in: one.packet) != Self.attribute("crs:RGBTable", in: other.packet))
    }

    @Test func charactersXMLDoesNotAllowAreLeftOut() {
        #expect(DNGLookSettings.escaped("a\u{0}\u{7F}\u{FFFE}\u{FFFF}\r\nb&<>\"'") == "ab&amp;&lt;&gt;&quot;'")
    }

    // MARK: From the save settings

    static let line = [0.0, 0.25, 1.0]

    static func options() throws -> DNGLookOptions {
        let curve: DNGLookBaseCurve = try #require(DNGLookBaseCurve(red: line, green: line, blue: line))
        return DNGLookOptions(baseCurve: curve, groupName: "Styles", genericName: "Style")
    }

    @Test(arguments: [false, true], [false, true])
    func theStyleItsNameAndTheCurveFollowTheSettings(names: Bool, toneCurve: Bool) throws {
        let style = PictureStyle(id: .random(), name: "Warm", isEnabled: true, table: try Self.swap())
        var settings = SaveSettings()
        settings.pictureStyle = style
        settings.metadata.namesPictureStyle = names
        settings.toneCurveWithStyles = toneCurve
        let options = try Self.options()
        var expected = DNGLookSettings(
            table: try Self.swap(), name: names ? "Warm" : "Style", group: "Styles",
            baseCurve: toneCurve ? nil : options.baseCurve)
        // The claim's name is the style's own, never the app's fixed word.
        expected.styleName = names ? "Warm" : nil
        #expect(DNGLookSettings(settings: settings, options: options) == expected)
    }

    @Test func noStyleOrADamagedTableGivesNoSettings() throws {
        var settings = SaveSettings()
        #expect(DNGLookSettings(settings: settings, options: try Self.options()) == nil)
        settings.pictureStyle = PictureStyle(
            id: .random(), name: "Damaged", isEnabled: true, source: PictureStyleTableSource(read: { nil }))
        #expect(DNGLookSettings(settings: settings, options: try Self.options()) == nil)
    }
}
