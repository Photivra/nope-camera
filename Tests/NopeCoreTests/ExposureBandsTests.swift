import Foundation
import Testing

@testable import NopeCore

/// Zebras and false color (issue #207; docs/design/release-1.1-final.md, section 12): every band
/// edge and every zebra level on each side, agreement with the histogram, the spoken shares, the
/// rule that no table indexed by brightness is used, the analysis needs, and the three settings
/// with presets.
struct ExposureBandsTests {
    /// Every brightness code, 0 to 255.
    static let allLuma: [UInt8] = (0...255).map { UInt8($0) }

    /// A frame with every brightness code once, 16 × 16.
    static let everyCode = LumaFrame(width: 16, height: 16, luma: allLuma, edges: [UInt8](repeating: 0, count: 256))

    // MARK: Bands

    @Test(arguments: [
        (ExposureBand.highlightsClipped, UInt8(252), UInt8(255)),
        (.nearClipping, 242, 251),
        (.bright, 199, 241),
        (.middleGray, 107, 128),
        (.deepShadows, 4, 26),
        (.shadowsClipped, 0, 3),
    ])
    func eachBandHasTheDesignsRange(band: ExposureBand, lowest: UInt8, highest: UInt8) {
        #expect(band.lowestLuma == lowest)
        #expect(band.highestLuma == highest)
        // Both edges are in the band.
        #expect(ExposureBand.band(forLuma: lowest) == band)
        #expect(ExposureBand.band(forLuma: highest) == band)
    }

    @Test func aValueOnEachSideOfEveryBandEdge() {
        // Highlights clipped / near clipping.
        #expect(ExposureBand.band(forLuma: 252) == .highlightsClipped)
        #expect(ExposureBand.band(forLuma: 251) == .nearClipping)
        // Near clipping / bright.
        #expect(ExposureBand.band(forLuma: 242) == .nearClipping)
        #expect(ExposureBand.band(forLuma: 241) == .bright)
        // Bright / no band.
        #expect(ExposureBand.band(forLuma: 199) == .bright)
        #expect(ExposureBand.band(forLuma: 198) == nil)
        // No band / middle gray / no band.
        #expect(ExposureBand.band(forLuma: 129) == nil)
        #expect(ExposureBand.band(forLuma: 128) == .middleGray)
        #expect(ExposureBand.band(forLuma: 107) == .middleGray)
        #expect(ExposureBand.band(forLuma: 106) == nil)
        // No band / deep shadows / shadows clipped.
        #expect(ExposureBand.band(forLuma: 27) == nil)
        #expect(ExposureBand.band(forLuma: 26) == .deepShadows)
        #expect(ExposureBand.band(forLuma: 4) == .deepShadows)
        #expect(ExposureBand.band(forLuma: 3) == .shadowsClipped)
        #expect(ExposureBand.band(forLuma: 0) == .shadowsClipped)
        #expect(ExposureBand.band(forLuma: 255) == .highlightsClipped)
    }

    @Test func everyCodeIsInAtMostOneBandAndTheBandsDontOverlap() {
        for value in Self.allLuma {
            let containing = ExposureBand.allCases.filter { value >= $0.lowestLuma && value <= $0.highestLuma }
            #expect(containing.count <= 1)
            #expect(ExposureBand.band(forLuma: value) == containing.first)
        }
        // Brightest first, the legend's order.
        #expect(ExposureBand.allCases.map(\.lowestLuma) == ExposureBand.allCases.map(\.lowestLuma).sorted(by: >))
    }

    // MARK: Bands in Log

    /// Where a preview code's light is in the Log signal, 0 to 255: undoes the sRGB curve
    /// (IEC 61966-2-1), then applies Apple's log curve.
    static func logCode(ofPreview code: UInt8) -> UInt8 {
        let signal = Double(code) / 255
        let light = signal <= 0.04045 ? signal / 12.92 : pow((signal + 0.055) / 1.055, 2.4)
        return UInt8((AppleLogCurve.signal(forLight: light) * 255).rounded())
    }

    @Test func theLogBandsHoldTheSameLightAsThePreviews() {
        for band in [ExposureBand.bright, .middleGray] {
            #expect(band.lumaRange(in: .log).lowerBound == Self.logCode(ofPreview: band.lowestLuma))
            #expect(band.lumaRange(in: .log).upperBound == Self.logCode(ofPreview: band.highestLuma))
        }
        #expect(ExposureBand.shadowsClipped.lumaRange(in: .log) == 0...Self.logCode(ofPreview: 3))
        // Just above clipped, as in the preview.
        #expect(ExposureBand.deepShadows.lumaRange(in: .log) == (Self.logCode(ofPreview: 3) + 1)...Self.logCode(ofPreview: 26))
        // No light at all is clipped, and an 18% gray card is middle gray.
        #expect(ExposureBand.band(forLuma: UInt8(AppleLogCurve.signal(forLight: 0) * 255), in: .log) == .shadowsClipped)
        #expect(ExposureBand.band(forLuma: UInt8((AppleLogCurve.signal(forLight: 0.18) * 255).rounded()), in: .log) == .middleGray)
    }

    @Test func theLogBandsAtTheTop() {
        // Near clipping starts one stop below the brightest light the curve holds.
        let oneStopDown = AppleLogCurve.signal(forLight: AppleLogCurve.light(forSignal: 1) / 2) * 255
        #expect(ExposureBand.nearClipping.lumaRange(in: .log) == UInt8(oneStopDown.rounded())...251)
        #expect(ExposureBand.highlightsClipped.lumaRange(in: .log) == Histogram.highlightThreshold...255)
    }

    @Test(arguments: HistogramSignal.allCases)
    func everyCodeIsInAtMostOneBandOfEachSignal(signal: HistogramSignal) {
        for value in Self.allLuma {
            let containing = ExposureBand.allCases.filter { $0.lumaRange(in: signal).contains(value) }
            #expect(containing.count <= 1)
            #expect(ExposureBand.band(forLuma: value, in: signal) == containing.first)
        }
        let lowest = ExposureBand.allCases.map { $0.lumaRange(in: signal).lowerBound }
        #expect(lowest == lowest.sorted(by: >))
    }

    @Test func aFrameIsClassifiedByWhatItHolds() {
        // The preview's middle gray is outside Log's, and an 18% gray card in Log is in the middle
        // of both.
        let frame = LumaFrame(width: 4, height: 1, luma: [110, 125, 165, 20], edges: [0, 0, 0, 0])
        #expect(FalseColorMap(frame: frame).bands == [.middleGray, .middleGray, nil, .deepShadows])
        let log = FalseColorMap(frame: frame, signal: .log)
        #expect(log.bands == [nil, .middleGray, .bright, .shadowsClipped])
        #expect(log.shares == [.middleGray: 0.25, .bright: 0.25, .shadowsClipped: 0.25])
        #expect(FrameAnalysis(frame: frame, needs: .falseColor, signal: .log).falseColor == log)
        #expect(FrameAnalysis(frame: frame, needs: .falseColor).falseColor == FalseColorMap(frame: frame))
    }

    // MARK: Zebras

    @Test(arguments: [
        (ZebraLevel.clipping, UInt8(252), nil as Double?),
        (.percent95, 242, 0.95),
        (.percent90, 230, 0.9),
        (.percent80, 204, 0.8),
        (.percent70, 179, 0.7),
    ])
    func eachZebraLevelOnEachSide(level: ZebraLevel, lowest: UInt8, share: Double?) {
        #expect(level.lowestLuma == lowest)
        #expect(level.share == share)
        #expect(level.includes(lowest))
        #expect(level.includes(255))
        #expect(!level.includes(lowest - 1))
        #expect(!level.includes(0))
    }

    @Test func zebraMapFollowsTheLevelWithoutANewFrame() {
        let map = ZebraMap(frame: Self.everyCode)
        #expect(map.width == 16 && map.height == 16 && map.luma == Self.allLuma)
        for level in ZebraLevel.allCases {
            let cells = map.cells(at: level)
            #expect(cells.count == 256)
            #expect(cells.enumerated().allSatisfy { index, striped in striped == (index >= Int(level.lowestLuma)) })
            #expect(map.share(at: level) == Double(256 - Int(level.lowestLuma)) / 256)
        }
        let empty = ZebraMap(frame: LumaFrame(width: 0, height: 0, luma: [], edges: []))
        #expect(empty.share(at: .clipping) == 0)
        #expect(empty.cells(at: .clipping).isEmpty)
    }

    // MARK: Agreement with the histogram

    @Test func theClippingZebraIsExactlyTheHistogramsClippedCells() {
        #expect(ZebraLevel.clipping.lowestLuma == Histogram.highlightThreshold)
        #expect(ExposureBand.highlightsClipped.lowestLuma == Histogram.highlightThreshold)
        #expect(ExposureBand.shadowsClipped.highestLuma == Histogram.shadowThreshold)
        // On a frame of every code, and on the simulated frame the UI tests show.
        for frame in [Self.everyCode, SimulatedCaptureBackend.placeholderFrame] {
            let histogram = Histogram(luma: frame.luma)
            let zebras = ZebraMap(frame: frame)
            let falseColor = FalseColorMap(frame: frame)
            #expect(zebras.share(at: .clipping) == histogram.highlightShare)
            #expect(falseColor.shares[.highlightsClipped] == histogram.highlightShare)
            #expect(falseColor.shares[.shadowsClipped] == histogram.shadowShare)
            // Cell by cell: striped exactly where the histogram counts a clipped highlight.
            for (striped, value) in zip(zebras.cells(at: .clipping), frame.luma) {
                #expect(striped == (value >= Histogram.highlightThreshold))
            }
        }
    }

    // MARK: False color and the spoken shares

    @Test func falseColorClassifiesEachCellAndCountsTheShares() {
        let frame = LumaFrame(width: 4, height: 2, luma: [255, 255, 245, 210, 118, 60, 10, 0], edges: [UInt8](repeating: 0, count: 8))
        let map = FalseColorMap(frame: frame)
        #expect(map.width == 4 && map.height == 2 && map.luma == frame.luma)
        #expect(map.bands == [.highlightsClipped, .highlightsClipped, .nearClipping, .bright, .middleGray, nil, .deepShadows, .shadowsClipped])
        #expect(map.shares[.highlightsClipped] == 0.25)
        #expect(map.shares[.middleGray] == 0.125)
        #expect(map.presentBands.map(\.band) == ExposureBand.allCases)
        #expect(map.presentBands.map(\.share) == [0.25, 0.125, 0.125, 0.125, 0.125, 0.125])
    }

    @Test func onlyBandsPresentAreSpokenBrightestFirst() {
        let frame = LumaFrame(width: 4, height: 1, luma: [60, 118, 255, 60], edges: [0, 0, 0, 0])
        let map = FalseColorMap(frame: frame)
        #expect(map.presentBands.map(\.band) == [.highlightsClipped, .middleGray])
        #expect(map.presentBands.map(\.share) == [0.25, 0.25])
        #expect(map.shares[.bright] == nil)

        let noBand = FalseColorMap(frame: LumaFrame(width: 2, height: 1, luma: [60, 160], edges: [0, 0]))
        #expect(noBand.presentBands.isEmpty)
        let empty = FalseColorMap(frame: LumaFrame(width: 0, height: 0, luma: [], edges: []))
        #expect(empty.presentBands.isEmpty && empty.bands.isEmpty)
    }

    @Test func theSimulatedFrameShowsEveryBandAndEveryZebraLevel() {
        let map = FalseColorMap(frame: SimulatedCaptureBackend.placeholderFrame)
        #expect(map.presentBands.map(\.band) == ExposureBand.allCases)
        let zebras = ZebraMap(frame: SimulatedCaptureBackend.placeholderFrame)
        let shares = ZebraLevel.allCases.map { zebras.share(at: $0) }
        // Each lower level stripes more of the frame, so a UI test can tell the levels apart.
        #expect(shares == shares.sorted())
        #expect(Set(shares).count == ZebraLevel.allCases.count)
    }

    // MARK: No table indexed by brightness

    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    @Test(arguments: ["Sources/NopeCore/ExposureBands.swift"])
    func noTableIndexedByBrightnessIsBuiltOrUsed(path: String) throws {
        // Design 12.1: each cell is classified by comparing its own value with the thresholds,
        // on every path that draws it. A lookup table would be an array of 256 entries, or an
        // array subscripted by a cell's brightness. The app's two drawing files are checked by
        // the same rule in App/NopeAppUnitTests/ExposureAidsTableTests.swift (decision 209).
        let source = try String(contentsOf: Self.repositoryRoot.appending(path: path), encoding: .utf8)
        let code = source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
        for pattern in [#"count:\s*256"#, #"\[\s*Int\(\s*(luma|value|brightness|\$0)"#, #"0\s*\.\.[.<]\s*25[56]"#, #"\[\s*(luma|value|brightness)\s*\]"#] {
            #expect(code.range(of: pattern, options: .regularExpression) == nil, "\(path) matches \(pattern)")
        }
    }

    // MARK: Nothing reaches a photo

    /// The only files of the capture, development and signing modules that may name the
    /// exposure aids: where they are measured, stored and shown on screen.
    static let filesThatNameTheAids: Set<String> = [
        "ExposureBands.swift", "FrameAnalysis.swift", "OverlayOptions.swift", "LiveViewModel.swift",
        "SimulatedCaptureBackend+LiveView.swift", "SystemLiveView.swift", "LumaSampler.swift", "Waveform.swift",
        "ColorScopes.swift", "OverlayPlacement.swift",
    ]

    @Test func noCaptureMetadataOrSigningCodeReadsTheAids() throws {
        // Acceptance check 9: a photo taken with an aid on has the same metadata tag set as one
        // taken with it off. The aids are on-screen only: no file that builds a capture request,
        // a metadata plan, a developed copy or a signature names them, so the capture path
        // can't depend on them, and the metadata tests' exact tag sets hold for either setting.
        // The waveform, the RGB waveform and the vectorscope (issue #417) are held to the same rule.
        let pattern =
            #"showsZebras|zebraLevel|showsFalseColor|ZebraMap|FalseColorMap|ExposureBand|ZebraLevel|\.zebras\b|\.falseColor\b"#
            + #"|showsWaveform|waveformStyle|showsVectorscope|\bWaveform|Vectorscope|RGBParade|ChromaSamples|\.rgbParade\b|\.vectorscope\b"#
        for folder in ["Sources/NopeCore", "Sources/NopeCapture", "Sources/NopeDevelop", "Sources/NopeSigning"] {
            let url = Self.repositoryRoot.appending(path: folder)
            let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
            let swiftFiles = files.filter { $0.pathExtension == "swift" }
            #expect(!swiftFiles.isEmpty, "\(folder) is read")
            for file in swiftFiles where !Self.filesThatNameTheAids.contains(file.lastPathComponent) {
                let source = try String(contentsOf: file, encoding: .utf8)
                #expect(source.range(of: pattern, options: .regularExpression) == nil, "\(file.lastPathComponent) names an exposure aid")
            }
        }
    }

    // MARK: The analysis

    @Test func zebrasAndFalseColorAreMeasuredOnlyWhenNeeded() throws {
        let frame = SimulatedCaptureBackend.placeholderFrame
        let all = FrameAnalysis(frame: frame, needs: [.histogram, .focusPeaking, .zebras, .falseColor])
        #expect(all.zebras == ZebraMap(frame: frame))
        #expect(all.falseColor == FalseColorMap(frame: frame))
        #expect(FrameAnalysis(frame: frame, needs: .histogram).zebras == nil)
        #expect(FrameAnalysis(frame: frame, needs: .histogram).falseColor == nil)

        let zebrasOnly = try #require(all.keeping(.zebras))
        #expect(zebrasOnly.zebras != nil && zebrasOnly.falseColor == nil && zebrasOnly.histogram == nil && zebrasOnly.focusPeaking == nil)
        let falseColorOnly = try #require(all.keeping(.falseColor))
        #expect(falseColorOnly.falseColor != nil && falseColorOnly.zebras == nil)
        #expect(FrameAnalysis(frame: frame, needs: .zebras).keeping(.falseColor) == nil)
        #expect(FrameAnalysis(frame: frame, needs: .falseColor).keeping(.histogram) == nil)
    }

    @Test func needsFollowFocusPeakingsRuleAndFalseColorWins() {
        var options = OverlayOptions()
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false).isEmpty)
        options.showsZebras = true
        // In full auto and in clean view, like focus peaking.
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false) == .zebras)
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: true) == .zebras)
        options.showsFalseColor = true
        // Both on: false color is drawn and zebras are not.
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: true) == .falseColor)
        options.showsZebras = false
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false) == .falseColor)
        options.showsFocusPeaking = true
        options.showsHistogram = true
        #expect(
            LiveAnalysisNeeds.needed(for: options, isCleanView: false) == [.histogram, .focusPeaking, .falseColor])
    }

    @Test @MainActor func theLiveModelKeepsTheZebraLevel() {
        let live = LiveViewModel(backend: nil)
        #expect(live.zebraLevel == .clipping)
        live.setZebraLevel(.percent80)
        #expect(live.zebraLevel == .percent80)
    }

    // MARK: Settings

    @Test @MainActor func theThreeSettingsAreOffByDefaultAndSaved() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!settings.overlays.showsZebras)
        #expect(settings.overlays.zebraLevel == .clipping)
        #expect(!settings.overlays.showsFalseColor)
        #expect(!settings.overlays.isAnyOn)

        settings.setShowsZebras(true)
        #expect(settings.overlays.isAnyOn)
        settings.setZebraLevel(.percent90)
        settings.setShowsFalseColor(true)
        #expect(scratch.defaults.bool(forKey: "NopeSettings.overlays.showsZebras"))
        #expect(scratch.defaults.string(forKey: "NopeSettings.overlays.zebraLevel") == "percent90")
        #expect(scratch.defaults.bool(forKey: "NopeSettings.overlays.showsFalseColor"))

        let reloaded = NopeSettings(defaults: scratch.defaults).overlays
        #expect(reloaded.showsZebras && reloaded.showsFalseColor)
        #expect(reloaded.zebraLevel == .percent90)

        var falseColorOnly = OverlayOptions()
        falseColorOnly.showsFalseColor = true
        #expect(falseColorOnly.isAnyOn)
    }

    @Test func anUnknownZebraLevelReadsAsClipping() {
        let scratch = ScratchDefaults()
        scratch.defaults.set("percent60", forKey: OverlayOptions.Key.zebraLevel)
        #expect(OverlayOptions(reader: OverlayOptionsTests.reader(scratch.defaults)).zebraLevel == .clipping)
        // Stored values are the raw values, which presets carry: never renamed.
        #expect(ZebraLevel.allCases.map(\.rawValue) == ["clipping", "percent95", "percent90", "percent80", "percent70"])
    }

    @Test @MainActor func presetsCarryTheThreeSettingsAndFactoryDefaultsTurnThemOff() async throws {
        let source = NopeSettings(defaults: ScratchDefaults().defaults)
        source.setShowsZebras(true)
        source.setZebraLevel(.percent70)
        source.setShowsFalseColor(true)
        let preset = try SettingsPresets(settings: source).saveCurrent(named: "Exposure aids", camera: nil)

        let target = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(target.apply(preset.settings))
        #expect(target.overlays.showsZebras && target.overlays.showsFalseColor)
        #expect(target.overlays.zebraLevel == .percent70)

        _ = await SettingsPresets(settings: target).apply(.factoryDefaults, camera: nil, location: nil)
        #expect(!target.overlays.showsZebras && !target.overlays.showsFalseColor)
        #expect(target.overlays.zebraLevel == .clipping)
    }
}
