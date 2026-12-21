import CoreGraphics
import CoreImage
import Foundation
@testable import NopeCore
import Testing

@testable import NopeDevelop

/// A renderer standing in for `CoreImageRAWRenderer`, which needs a camera DNG: it sets a
/// recording decoder through the same ``NeutralDevelopment`` call, then gives a fixed image the
/// global tone curve that decoder holds (a stand-in curve, the square root at full amount, mixed
/// in by `boostAmount`) and the copy's look through ``CopyLookFilter``, as the real renderer does.
/// The real decoder's curve is read back by the opt-in test with a camera DNG
/// (`ImageIOTests.ToneCurveTests`).
struct ToneCurveFixtureRenderer: RAWRendering {
    /// The app's development options, set on the decoder for every copy.
    let options: DevelopmentOptions

    func render(_ dng: Data, rendering: CopyRendering) throws(CaptureError) -> RenderedRAW {
        let decoder = NeutralDevelopmentTests.FakeDecoder(supportsEverything: true)
        NeutralDevelopment.apply(to: decoder, toneCurveAmount: rendering.toneCurveAmount, options: options)
        guard let base = try? testImage(), let space = CGColorSpace(name: CGColorSpace.displayP3) else {
            throw .developmentFailed
        }
        let amount = CGFloat(decoder.boostAmount)
        let curved = CIImage(cgImage: base).applyingFilter(
            "CIGammaAdjust", parameters: ["inputPower": 1 - amount / 2])
        guard let image = CopyLookFilter.render(curved, look: rendering.look, colorSpace: space) else {
            throw .developmentFailed
        }
        return RenderedRAW(image: image, properties: [:])
    }
}

extension ImageIOTests {
    /// Decisions PS23 and PS24: each copy of one RAW is rendered with its own tone curve amount
    /// and look.
    struct CopyRenderingDevelopTests {
        /// The metadata plan the copies are written with.
        static let plan = MetadataPlan(
            policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)

        /// One RAW developed twice, as a styled copy (the full tone curve and a table) and as an
        /// unmodified copy (``CopyRendering/neutral``): the two differ, and the unmodified one is,
        /// byte for byte, the copy Neutral development gives (no curve, no look).
        @Test(arguments: [PhotoFormat.heif, .jpeg])
        func oneRAWGivesAStyledAndAnUnmodifiedCopy(format: PhotoFormat) async throws {
            let developer = RAWDeveloper(renderer: ToneCurveFixtureRenderer(options: .neutral))
            let raw = RAWDeveloperTests.raw
            let styled = CopyRendering(
                toneCurveAmount: 1,
                look: CopyLook(
                    toneCurve: nil, colorTable: try CopyLookReference.halvingTable(), colorTableSpace: .displayP3, profileName: nil,
                    dngLookTableSize: nil))
            let styledFile = try await developer.develop(
                raw, to: format, rendering: styled, options: DevelopedFileOptions(), metadata: Self.plan)
            let unmodified = try await developer.develop(
                raw, to: format, rendering: .neutral, options: DevelopedFileOptions(), metadata: Self.plan)
            let neutral = try await developer.develop(
                raw, to: format, options: DevelopedFileOptions(), metadata: Self.plan)
            #expect(styledFile.data != unmodified.data)
            #expect(unmodified.data == neutral.data)

            // Each value counts on its own: the curve alone and the table alone also differ.
            let curveOnly = try await developer.develop(
                raw, to: format, rendering: CopyRendering(toneCurveAmount: 1, look: .none),
                options: DevelopedFileOptions(), metadata: Self.plan)
            let tableOnly = try await developer.develop(
                raw, to: format, rendering: CopyRendering(toneCurveAmount: 0, look: styled.look),
                options: DevelopedFileOptions(), metadata: Self.plan)
            #expect(Set([styledFile.data, unmodified.data, curveOnly.data, tableOnly.data]).count == 4)
        }

        /// A copy without its own rendering gets the app's tone curve amount and look (decision
        /// 211, question 2 (a)): 0, 1 and a value between.
        @Test(arguments: [0.0, 0.5, 1])
        func theAppsRenderingIsUsedForPlainCopies(amount: Double) async throws {
            let table = try CopyLookReference.halvingTable()
            let look = CopyLook(toneCurve: nil, colorTable: table, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
            let rendering = CopyRendering(toneCurveAmount: amount, look: look)
            let withLook = RAWDeveloper(renderer: ToneCurveFixtureRenderer(options: .neutral), appRendering: rendering)
            let raw = RAWDeveloperTests.raw
            let options = DevelopedFileOptions()
            let plain = try await withLook.develop(raw, to: .jpeg, options: options, metadata: Self.plan)
            let viaRendering = try await withLook.develop(
                raw, to: .jpeg, rendering: rendering, options: options, metadata: Self.plan)
            #expect(plain.data == viaRendering.data)
        }

        /// `RAWDeveloper(options:)` takes the app's amount and look; the neutral options give
        /// ``CopyRendering/neutral``.
        @Test func theDeveloperKeepsTheAppsRendering() throws {
            let look = CopyLook(
                toneCurve: nil, colorTable: try CopyLookReference.halvingTable(), colorTableSpace: .displayP3,
                profileName: nil, dngLookTableSize: nil)
            #expect(RAWDeveloper(options: .neutral).appRendering == .neutral)
            let options = DevelopmentOptions(
                luminanceNoiseReduction: 0, colorNoiseReduction: 0, sharpness: 0, lensCorrection: false, detail: 0,
                moireReduction: 0, localContrast: 0, localToneMapping: 0, toneCurveAmount: 0.5, look: look)
            #expect(RAWDeveloper(options: options).appRendering == CopyRendering(toneCurveAmount: 0.5, look: look))
        }

        @Test func aRAWFormatIsRefused() async throws {
            let developer = RAWDeveloper(renderer: ToneCurveFixtureRenderer(options: .neutral))
            await #expect(throws: CaptureError.developmentFailed) {
                try await developer.develop(
                    RAWDeveloperTests.raw, to: .raw, rendering: .neutral, options: DevelopedFileOptions(),
                    metadata: Self.plan)
            }
        }
    }
}

/// The decoder setting each copy's tone curve amount reaches.
struct CopyRenderingDecoderTests {
    @Test(arguments: [0.0, 0.25, 1])
    func theAmountReachesTheDecoder(amount: Double) {
        let decoder = NeutralDevelopmentTests.FakeDecoder(supportsEverything: true)
        NeutralDevelopment.apply(to: decoder, toneCurveAmount: amount, options: .neutral)
        #expect(decoder.boostAmount == Float(amount))
        #expect(decoder.sharpnessAmount == 0 && !decoder.isLensCorrectionEnabled)
    }
}
