import Foundation
import NopeCore
import Testing

/// Red Viewfinder's table (`App/NopeUI/Configs/RedViewfinderConfig.swift`; issue #350, decision
/// 204 (a), plan 1.2.0, 5.11): rules 1 to 5, and pure green and pure blue lights stay visible,
/// where 1.1.0's red multiply showed them black.
struct RedViewfinderTableTests {
    typealias Config = RedViewfinderConfig

    /// The table, built.
    func table() throws -> ColorLookupTable {
        try #require(Config.table)
    }

    /// The placeholders are pinned, so a change made in device check 8 is a reviewed change.
    @Test func thePlaceholdersArePinned() throws {
        #expect(Config.size == 33)
        #expect(Config.brightnessCap == 0.5)
        #expect(Config.shadowLiftExponent == 0.8)
        let table = try table()
        #expect(table.size == 33 && table.entries.count == 33 * 33 * 33)
        #expect(table.hasDefaultDomain)
    }

    /// Rule 1: deep red only.
    @Test func everyEntryIsRedOnly() throws {
        #expect(try table().entries.allSatisfy { $0.green == 0 && $0.blue == 0 })
    }

    /// Rule 2: black stays black.
    @Test func blackStaysBlack() throws {
        #expect(try table().entry(red: 0, green: 0, blue: 0) == .init(red: 0, green: 0, blue: 0))
        #expect(Config.output(red: 0, green: 0, blue: 0) == 0)
    }

    /// Rule 3: the brightest output is the cap, below full red, and it is white's.
    @Test func theBrightestRedIsCappedBelowFull() throws {
        let table = try table()
        let brightest = try #require(table.entries.map(\.red).max())
        #expect(Config.brightnessCap < 1)
        #expect(abs(Double(brightest) - Config.brightnessCap) < 1e-6)
        #expect(table.entry(red: 32, green: 32, blue: 32).red == brightest)
    }

    /// Rule 4: brightness comes from all three channels, as luminance.
    @Test func brightnessIsLuminance() {
        #expect(Config.luminanceWeights == (red: 0.2126, green: 0.7152, blue: 0.0722))
        // A color and a gray of the same luminance show the same red.
        for (red, green, blue) in [(1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0), (0.2, 0.6, 0.9)] {
            let luminance =
                0.2126 * Config.linear(red) + 0.7152 * Config.linear(green) + 0.0722 * Config.linear(blue)
            let gray = Config.encoded(luminance)
            #expect(abs(Config.output(red: red, green: green, blue: blue) - Config.output(red: gray, green: gray, blue: gray)) < 1e-12)
        }
    }

    /// Rule 4: pure green and pure blue lights stay visible, as do pure red and a dim blue star.
    /// Each shows at least a tenth of the cap (this test's line for "visible"; device check 8
    /// judges it by eye): with the placeholders, green about 0.44 of full red, red about 0.29,
    /// blue about 0.19, and a blue star at half of full blue about 0.10.
    @Test func pureGreenAndPureBlueLightsStayVisible() throws {
        let table = try table()
        let green = table.color(for: .init(red: 0, green: 1, blue: 0))
        let blue = table.color(for: .init(red: 0, green: 0, blue: 1))
        let red = table.color(for: .init(red: 1, green: 0, blue: 0))
        let faintBlueStar = table.color(for: .init(red: 0, green: 0, blue: 0.5))
        for color in [green, blue, red, faintBlueStar] {
            #expect(Double(color.red) > Config.brightnessCap / 10)
            #expect(color.green == 0 && color.blue == 0)
        }
        // Green is the brightest of the three primaries, blue the dimmest, as the eye sees them.
        #expect(green.red > red.red && red.red > blue.red)
    }

    /// Rule 4: the darkest tones are lifted: a dark gray shows brighter, as a share of the cap,
    /// than its own encoded value.
    @Test func theDarkestTonesAreLifted() {
        for gray in [0.02, 0.05, 0.1, 0.2] {
            #expect(Config.output(red: gray, green: gray, blue: gray) / Config.brightnessCap > gray)
        }
    }

    /// Rule 5: smooth; the output rises with each input channel, at every entry.
    @Test func theOutputRisesWithEveryChannel() throws {
        let table = try table()
        let last = table.size - 1
        var reversals = 0
        for blue in 0...last {
            for green in 0...last {
                for red in 0...last {
                    let here = table.entry(red: red, green: green, blue: blue).red
                    if red < last && table.entry(red: red + 1, green: green, blue: blue).red <= here { reversals += 1 }
                    if green < last && table.entry(red: red, green: green + 1, blue: blue).red <= here { reversals += 1 }
                    if blue < last && table.entry(red: red, green: green, blue: blue + 1).red <= here { reversals += 1 }
                }
            }
        }
        #expect(reversals == 0)
    }

    /// The sRGB transfer function, at its two ends and both sides of its break points.
    @Test func theTransferFunctionRoundTrips() {
        for value in [0.0, 0.002, 0.04, 0.3, 1.0] {
            #expect(abs(Config.encoded(Config.linear(value)) - value) < 1e-12)
        }
        #expect(abs(Config.linear(1) - 1) < 1e-12 && abs(Config.encoded(1) - 1) < 1e-12)
    }
}
