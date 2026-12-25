import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Viewfinder Look's Normal Contrast tables (`App/NopeUI/Configs/NormalContrastConfig.swift`; issue
/// #393, decision V25) and the reader of their files.
struct NormalContrastTableTests {
    typealias Config = NormalContrastConfig

    /// A log format's table, read from its file as the app reads it.
    private func table(for curve: VideoFormat.LogCurve) -> ColorLookupTable? {
        PreviewTableFile.table(named: Config.fileName(for: curve), size: Config.size)
    }

    @Test(arguments: VideoFormat.LogCurve.allCases)
    func everyLogFormatHasATable(curve: VideoFormat.LogCurve) throws {
        let table = try #require(self.table(for: curve))
        #expect(Config.size == 65)
        #expect(table.size == 65 && table.entries.count == 65 * 65 * 65 && table.hasDefaultDomain)
        #expect(table.entry(red: 0, green: 0, blue: 0) == .init(red: 0, green: 0, blue: 0))
        // A gray stays gray, and never falls.
        let grays = (0..<65).map { table.entry(red: $0, green: $0, blue: $0) }
        #expect(grays.allSatisfy { abs($0.red - $0.green) < 1e-4 && abs($0.blue - $0.green) < 1e-4 })
        #expect(zip(grays, grays.dropFirst()).allSatisfy { $0.green <= $1.green })
    }

    /// The tables against the exact view, "ACES 2.0 - SDR 100 nits (Rec.709)" on "sRGB - Display", as
    /// OpenColorIO 2.6.0 works it out for the same recorded values (its built-in config
    /// studio-config-v5.0.0_aces-v2.1_ocio-v2.6, read on 2026-12-24). The first two are an 18% gray
    /// card and a gray over two stops brighter. The last value is how far the table may be off, in
    /// steps of 10-bit video.
    @Test(arguments: [
        (VideoFormat.LogCurve.appleLog, SIMD3<Float>(0.4882724, 0.4882724, 0.4882724), SIMD3<Float>(0.349188, 0.349188, 0.349188), Float(0.5)),
        (.appleLog, SIMD3(0.6815, 0.6815, 0.6815), SIMD3(0.686274, 0.686274, 0.686274), 0.5),
        (.appleLog, SIMD3(0.6, 0.4, 0.3), SIMD3(0.681455, 0.131578, 0.079674), 5),
        (.appleLog, SIMD3(0.52, 0.47, 0.4), SIMD3(0.45256, 0.308621, 0.204134), 0.5),
        (.appleLog2, SIMD3(0.4882724, 0.4882724, 0.4882724), SIMD3(0.349188, 0.349188, 0.349188), 0.5),
        (.appleLog2, SIMD3(0.3, 0.6, 0.5), SIMD3(0.004058, 0.568548, 0.402648), 0.5),
        (.appleLog2, SIMD3(0.45, 0.5, 0.55), SIMD3(0.168966, 0.354762, 0.478686), 2.5),
        (.appleLog2, SIMD3(0.52, 0.47, 0.4), SIMD3(0.461496, 0.324685, 0.186777), 0.5),
    ])
    func theTablesAreTheACESView(
        curve: VideoFormat.LogCurve, recorded: SIMD3<Float>, expected: SIMD3<Float>, steps: Float
    ) throws {
        let table = try #require(self.table(for: curve))
        let shown = table.color(for: .init(red: recorded.x, green: recorded.y, blue: recorded.z))
        let limit = steps / 1023
        #expect(abs(shown.red - expected.x) <= limit, "\(shown)")
        #expect(abs(shown.green - expected.y) <= limit, "\(shown)")
        #expect(abs(shown.blue - expected.z) <= limit, "\(shown)")
    }

    /// A file of a 2-point table, packed as `scripts/build_log_preview_tables.py` packs one: the values
    /// come back, a falling one among them.
    @Test func aFileHoldsItsValues() throws {
        let millionths: [[UInt32]] = [
            [0, 1_000_000, 250_000, 250_001, 0, 7, 999_999, 500_000],
            [1, 2, 3, 4, 5, 6, 7, 8], [1_000_000, 0, 1_000_000, 0, 1_000_000, 0, 1_000_000, 0],
        ]
        let table = try #require(PreviewTableFile.table(from: try packed(millionths), size: 2))
        #expect(table.entries.map(\.red) == millionths[0].map { Float(Double($0) / 1_000_000) })
        #expect(table.entries.map(\.green) == millionths[1].map { Float(Double($0) / 1_000_000) })
        #expect(table.entries.map(\.blue) == millionths[2].map { Float(Double($0) / 1_000_000) })
    }

    @Test func aFileThatIsNotATableIsRefused() throws {
        #expect(PreviewTableFile.table(named: "Missing", size: 65) == nil)
        #expect(PreviewTableFile.table(from: Data("not a table".utf8), size: 2) == nil)
        // The right kind of file, for another size.
        let file = try packed([[UInt32]](repeating: [UInt32](repeating: 0, count: 8), count: 3))
        #expect(PreviewTableFile.table(from: file, size: 2) != nil)
        #expect(PreviewTableFile.table(from: file, size: 3) == nil)
    }

    /// Packs a table's values, in millionths, one list for each channel.
    private func packed(_ channels: [[UInt32]]) throws -> Data {
        let differences = channels.flatMap { channel in zip(channel, [0] + channel).map { $0 &- $1 } }
        let planes = (0..<4).flatMap { place in differences.map { UInt8(truncatingIfNeeded: $0 >> (8 * place)) } }
        return try (Data(planes) as NSData).compressed(using: .zlib) as Data
    }
}
