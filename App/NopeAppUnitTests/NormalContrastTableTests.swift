import Foundation
import NopeCore
import Testing

/// Viewfinder Look's Normal Contrast tables (`App/NopeUI/Configs/NormalContrastConfig.swift`; issue
/// #393, decision V25).
struct NormalContrastTableTests {
    typealias Config = NormalContrastConfig

    @Test(arguments: VideoFormat.LogCurve.allCases)
    func everyLogFormatHasATable(curve: VideoFormat.LogCurve) throws {
        let table = try #require(Config.table(for: curve))
        #expect(Config.size == 33 && table.size == Config.size && table.hasDefaultDomain)
        #expect(table.entry(red: 0, green: 0, blue: 0) == .init(red: 0, green: 0, blue: 0))
        // A gray stays gray, and rises.
        let grays = (0..<33).map { table.entry(red: $0, green: $0, blue: $0) }
        #expect(grays.allSatisfy { $0.red == $0.green && $0.blue == $0.green })
        #expect(zip(grays, grays.dropFirst()).allSatisfy { $0.green <= $1.green })
    }

    /// The conversion of OpenColorIO 2.6.0 at the tables' own samples ("ACES 2.0 - SDR 100 nits
    /// (Rec.709)" on "Rec.1886 Rec.709 - Display"), pinned so a change is a reviewed change.
    @Test(arguments: [
        (VideoFormat.LogCurve.appleLog, SIMD3(16, 16, 16), SIMD3<Float>(0.40223, 0.40223, 0.40223)),
        (.appleLog, SIMD3(24, 24, 24), SIMD3(0.79641, 0.79641, 0.79641)),
        (.appleLog, SIMD3(32, 32, 32), SIMD3(0.96736, 0.96736, 0.96736)),
        (.appleLog, SIMD3(20, 14, 12), SIMD3(0.76149, 0.23735, 0.22281)),
        (.appleLog, SIMD3(14, 18, 22), SIMD3(0.14301, 0.52009, 0.74023)),
        (.appleLog2, SIMD3(20, 14, 12), SIMD3(0.77082, 0.25492, 0.18602)),
        (.appleLog2, SIMD3(26, 20, 14), SIMD3(1, 0.60276, 0.38685)),
    ])
    func theTablesHoldOpenColorIOsConversion(curve: VideoFormat.LogCurve, sample: SIMD3<Int>, expected: SIMD3<Float>) throws {
        let color = try #require(Config.table(for: curve)).entry(red: sample.x, green: sample.y, blue: sample.z)
        #expect(abs(color.red - expected.x) < 2e-5)
        #expect(abs(color.green - expected.y) < 2e-5)
        #expect(abs(color.blue - expected.z) < 2e-5)
    }

    /// A gray card and a white card, recorded with the app's own copy of Apple's curve, show at the
    /// levels ACES 2.0 gives them: 0.383 and 0.721 (10.0 and 45.6 nits of 100).
    @Test(arguments: [(0.18, Float(0.383)), (1.0, Float(0.721))])
    func grayAndWhiteCardsShowAtTheLevelsOfACES(light: Double, expected: Float) throws {
        let signal = Float(AppleLogCurve.signal(forLight: light))
        for curve in VideoFormat.LogCurve.allCases {
            let shown = try #require(Config.table(for: curve)).color(for: .init(red: signal, green: signal, blue: signal))
            #expect(abs(shown.green - expected) < 0.004)
        }
    }

    /// A file that isn't the tables', or a table with a color missing, gives none.
    @Test func aDamagedFileGivesNoTable() throws {
        #expect(Config.tables(from: Data("{}".utf8)).isEmpty)
        let whole = Data(repeating: 0xFF, count: 2 * 2 * 2 * 6).base64EncodedString()
        let short = Data(repeating: 0xFF, count: 2 * 2 * 2 * 6 - 1).base64EncodedString()
        let tables = Config.tables(from: Data(#"{"size": 2, "appleLog": "\#(whole)", "appleLog2": "\#(short)"}"#.utf8))
        #expect(tables[.appleLog]?.entry(red: 1, green: 1, blue: 1) == .init(red: 1, green: 1, blue: 1))
        #expect(tables[.appleLog2] == nil)
    }

    /// The bytes are little-endian, red first.
    @Test func theColorsAreReadLowByteFirst() {
        let colors = Config.entries(from: Data([0x01, 0x00, 0x00, 0x01, 0xFF, 0xFF]))
        #expect(colors == [.init(red: 1 / 65_535, green: 256 / 65_535, blue: 1)])
    }
}
