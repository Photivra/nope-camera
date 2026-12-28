import Foundation
import Testing

@testable import NopeCore

/// Focus peaking's color and strength: which edges each strength marks, on fixed pictures, and how
/// both settings are stored (docs/ARCHITECTURE.md, "Viewfinder overlays").
struct FocusPeakingStrengthTests {
    /// The grid's size, as `LumaSampler` makes it.
    private static let width = 160, height = 120

    /// A frame of a picture, with each cell's edge measured as `LumaSampler` measures it: the
    /// differences to the pixels right and below.
    ///
    /// - Parameter pixel: The picture's brightness at a column and a row, 0 to 255.
    private static func frame(_ pixel: (Int, Int) -> Double) -> LumaFrame {
        let brightness = (0...height).map { row in (0...width).map { Int(min(max(pixel($0, row), 0), 255).rounded()) } }
        var luma: [UInt8] = []
        var edges: [UInt8] = []
        for row in 0..<height {
            for column in 0..<width {
                let center = brightness[row][column]
                luma.append(UInt8(center))
                edges.append(UInt8(min(abs(brightness[row][column + 1] - center) + abs(brightness[row + 1][column] - center), 255)))
            }
        }
        return LumaFrame(width: width, height: height, luma: luma, edges: edges)
    }

    /// An upright edge from brightness 40 to 200, spread evenly over a number of pixels: the more
    /// pixels, the further out of focus.
    ///
    /// - Parameter pixels: How many pixels the edge is spread over.
    private static func edge(over pixels: Int) -> LumaFrame {
        frame { column, _ in 40 + 160 * min(max(Double(column - 70) / Double(pixels), 0), 1) }
    }

    /// The strengths that mark anything in a frame.
    private static func marking(_ frame: LumaFrame) -> [FocusPeakingStrength] {
        let map = FocusPeakingMap(frame: frame)
        return FocusPeakingStrength.allCases.filter { map.cells(at: $0).contains(true) }
    }

    @Test(arguments: [
        (2, [FocusPeakingStrength.low, .medium, .high]), (4, [.medium, .high]), (8, [.high]), (16, []),
    ])
    func aHigherStrengthMarksASofterEdge(pixels: Int, strengths: [FocusPeakingStrength]) {
        #expect(Self.marking(Self.edge(over: pixels)) == strengths)
    }

    @Test func theMarksLieOnTheEdge() {
        let map = FocusPeakingMap(frame: Self.edge(over: 4))
        for (index, isMarked) in map.cells(at: .high).enumerated() {
            #expect(isMarked == (70..<74).contains(index % Self.width))
        }
    }

    /// A picture that is sharp all over: each strength marks its share of it, the sharpest cells.
    @Test func eachStrengthMarksItsShareOfASharpPicture() {
        let count = 10_000
        let edges = (0..<count).map { UInt8(100 + $0 * 150 / count) }
        let map = FocusPeakingMap(
            frame: LumaFrame(width: 100, height: 100, luma: [UInt8](repeating: 0, count: count), edges: edges))
        for (strength, share) in zip(FocusPeakingStrength.allCases, [0.05, 0.1, 0.2]) {
            #expect(strength.sharpestShare == share)
            let marked = Double(map.cells(at: strength).filter { $0 }.count) / Double(count)
            #expect(marked <= share && marked > share - 0.01, "\(strength): \(marked)")
        }
    }

    /// Fine grain on an even surface, of 2 levels (standard deviation), isn't taken for an edge at
    /// any strength.
    @Test func grainOnAnEvenSurfaceIsNotMarked() {
        var state: UInt64 = 420
        /// The next number of a fixed sequence, from 0 up to 1 (SplitMix64).
        func next() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var bits = state
            bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
            bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
            return Double((bits ^ (bits >> 31)) >> 11) / Double(1 << 53)
        }
        let grainy = Self.frame { _, _ in
            60 + 2 * (-2 * log(1 - next())).squareRoot() * cos(2 * .pi * next())
        }
        let map = FocusPeakingMap(frame: grainy)
        for strength in FocusPeakingStrength.allCases {
            let marked = map.cells(at: strength).filter { $0 }.count
            #expect(Double(marked) / Double(map.cells.count) < 0.001, "\(strength): \(marked)")
        }
    }

    /// What a strength marks, the next one marks too, and Medium is what was marked before there was
    /// a choice.
    @Test func eachStrengthMarksWhatTheOneBelowItMarks() {
        let mixed = Self.frame { column, row in
            128 + 100 * sin(Double(column * column) / 900) * cos(Double(row) / 7)
        }
        for frame in [mixed, SimulatedCaptureBackend.placeholderFrame] + [2, 4, 8].map(Self.edge(over:)) {
            let map = FocusPeakingMap(frame: frame)
            let (low, medium, high) = (map.cells(at: .low), map.cells(at: .medium), map.cells(at: .high))
            #expect(zip(low, medium).allSatisfy { !$0 || $1 } && zip(medium, high).allSatisfy { !$0 || $1 })
            #expect(medium == map.cells)
        }
        #expect(FocusPeakingMap.minimumEdge == 40 && FocusPeakingMap.sharpestShare == 0.1)
    }

    @Test func aMapMadeFromCellsIsTheSameAtEveryStrength() {
        let map = FocusPeakingMap(width: 2, height: 1, cells: [true, false])
        for strength in FocusPeakingStrength.allCases { #expect(map.cells(at: strength) == [true, false]) }
    }

    @Test @MainActor func theLiveModelKeepsTheColorAndTheStrength() {
        let live = LiveViewModel(backend: nil)
        #expect(live.focusPeakingColor == .magenta && live.focusPeakingStrength == .medium)
        live.setFocusPeaking(color: .green, strength: .high)
        #expect(live.focusPeakingColor == .green && live.focusPeakingStrength == .high)
    }

    // MARK: Settings

    @Test @MainActor func bothSettingsAreSavedAndAloneTurnNothingOn() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.overlays.focusPeakingColor == .magenta && settings.overlays.focusPeakingStrength == .medium)
        settings.setFocusPeakingColor(.blue)
        settings.setFocusPeakingStrength(.low)
        #expect(!settings.overlays.isAnyOn)
        #expect(scratch.defaults.string(forKey: "NopeSettings.overlays.peakingColor") == "blue")
        #expect(scratch.defaults.string(forKey: "NopeSettings.overlays.peakingStrength") == "low")
        let reloaded = NopeSettings(defaults: scratch.defaults).overlays
        #expect(reloaded.focusPeakingColor == .blue && reloaded.focusPeakingStrength == .low)
    }

    @Test func unknownValuesReadAsMagentaAndMedium() {
        let scratch = ScratchDefaults()
        scratch.defaults.set("teal", forKey: OverlayOptions.Key.focusPeakingColor)
        scratch.defaults.set("extreme", forKey: OverlayOptions.Key.focusPeakingStrength)
        let options = OverlayOptions(reader: OverlayOptionsTests.reader(scratch.defaults))
        #expect(options.focusPeakingColor == .magenta && options.focusPeakingStrength == .medium)
        // Stored values are the raw values, which presets carry: never renamed.
        #expect(FocusPeakingColor.allCases.map(\.rawValue) == ["magenta", "red", "green", "blue", "white"])
        #expect(FocusPeakingStrength.allCases.map(\.rawValue) == ["low", "medium", "high"])
    }

    @Test @MainActor func presetsCarryBothAndFactoryDefaultsReturnThem() async throws {
        let source = NopeSettings(defaults: ScratchDefaults().defaults)
        source.setFocusPeakingColor(.white)
        source.setFocusPeakingStrength(.high)
        let preset = try SettingsPresets(settings: source).saveCurrent(named: "Soft lens", camera: nil)

        let target = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(target.apply(preset.settings))
        #expect(target.overlays.focusPeakingColor == .white && target.overlays.focusPeakingStrength == .high)

        _ = await SettingsPresets(settings: target).apply(.factoryDefaults, camera: nil, location: nil)
        #expect(target.overlays.focusPeakingColor == .magenta && target.overlays.focusPeakingStrength == .medium)
    }
}
