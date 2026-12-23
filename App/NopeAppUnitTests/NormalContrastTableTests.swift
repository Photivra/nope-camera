import Foundation
import NopeCore
import Testing

/// Viewfinder Look's Normal Contrast tables (`App/NopeUI/Configs/NormalContrastConfig.swift`; issue
/// #393, decision V25).
struct NormalContrastTableTests {
    typealias Config = NormalContrastConfig

    /// The choices of this app's own, pinned so a change is a reviewed change.
    @Test func theChoicesArePinned() {
        #expect(Config.size == 65)
        #expect(Config.knee == 0.7)
    }

    @Test(arguments: VideoFormat.LogCurve.allCases)
    func everyLogFormatHasATable(curve: VideoFormat.LogCurve) throws {
        let table = try #require(Config.table(for: curve))
        #expect(table.size == 65 && table.entries.count == 65 * 65 * 65 && table.hasDefaultDomain)
        #expect(table.entry(red: 0, green: 0, blue: 0) == .init(red: 0, green: 0, blue: 0))
        #expect(table.entry(red: 64, green: 64, blue: 64) == .init(red: 1, green: 1, blue: 1))
        // A gray stays gray, and rises.
        let grays = (0..<65).map { table.entry(red: $0, green: $0, blue: $0) }
        #expect(grays.allSatisfy { abs($0.red - $0.green) < 1e-4 && abs($0.blue - $0.green) < 1e-4 })
        #expect(zip(grays, grays.dropFirst()).allSatisfy { $0.green <= $1.green })
    }

    /// The linear light in Rec. 709 primaries, as OpenColorIO 2.6.0 gives it for the same recorded
    /// values ("Apple Log" and "Apple Log 2" to "Linear Rec.709 (sRGB)" of its built-in config
    /// studio-config-v5.0.0_aces-v2.1_ocio-v2.6, read on 2026-12-23).
    @Test(arguments: [
        (VideoFormat.LogCurve.appleLog, SIMD3(0.6, 0.4, 0.3), SIMD3(0.7118389, 0.03662506, 0.01863198)),
        (.appleLog, SIMD3(0.3, 0.6, 0.5), SIMD3(-0.2320633, 0.5149481, 0.17574397)),
        (.appleLog2, SIMD3(0.6, 0.4, 0.3), SIMD3(0.7353939, 0.04578848, 0.00306433)),
        (.appleLog2, SIMD3(0.3, 0.6, 0.5), SIMD3(-0.22201262, 0.56238586, 0.15639028)),
        (.appleLog, SIMD3(0, 0, 0), SIMD3(-0.05641088, -0.05641088, -0.05641088)),
        (.appleLog2, SIMD3(1, 1, 1), SIMD3(12.000002, 12.000002, 12.000002)),
    ])
    func theLightIsOpenColorIOs(curve: VideoFormat.LogCurve, recorded: SIMD3<Double>, expected: SIMD3<Double>) {
        let light = SIMD3(Config.linear(recorded.x), Config.linear(recorded.y), Config.linear(recorded.z))
        for (index, row) in Config.matrix(for: curve).enumerated() {
            #expect(abs((light * row).sum() - expected[index]) < 2e-5 * max(1, expected[index]))
        }
    }

    /// An 18% gray card is recorded at 0.4883 and keeps its BT.709 signal; a white card shows at
    /// 0.85, below white, which is the brightest light Log holds.
    @Test func grayKeepsItsContrastAndHighlightsAreRolledOff() {
        #expect(abs(Config.linear(0.4882724) - 0.18) < 1e-6)
        #expect(abs(Config.signal(0.18) - 0.409) < 1e-3)
        #expect(Config.rolledOff(Config.signal(0.18)) == Config.signal(0.18))
        #expect(abs(Config.rolledOff(Config.signal(1)) - 0.852) < 1e-3)
        #expect(abs(Config.rolledOff(Config.brightestSignal) - 1) < 1e-12)
        #expect(Config.rolledOff(Config.brightestSignal * 2) == 1)
        #expect(Config.rolledOff(-0.1) == 0)
        // No step at the knee, and none where the BT.709 curve changes.
        #expect(abs(Config.rolledOff(Config.knee + 1e-9) - Config.knee) < 1e-8)
        #expect(abs(Config.signal(0.018 - 1e-9) - Config.signal(0.018)) < 1e-3)
    }

    /// The table's grays are the exact conversion's.
    @Test func theTableHoldsTheConversion() throws {
        let table = try #require(Config.table(for: .appleLog))
        for step in [8, 24, 31, 48] {
            let value = Config.rolledOff(Config.signal(Config.linear(Double(step) / 64)))
            #expect(abs(Double(table.entry(red: step, green: step, blue: step).green) - value) < 1e-5)
        }
    }
}
