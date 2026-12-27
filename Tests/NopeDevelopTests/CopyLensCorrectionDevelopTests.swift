import CoreGraphics
import Foundation
import Testing

@testable import NopeCore
@testable import NopeDevelop

/// A renderer that records the lens correction choice of each copy and returns a fixed image.
final class ChoiceRecordingRenderer: RAWRendering, @unchecked Sendable {
    private let lock = NSLock()
    private var choices: [Bool?] = []
    /// The image every copy is given.
    private let image: CGImage

    init(image: CGImage) {
        self.image = image
    }

    /// The choices it was given, in order.
    var recorded: [Bool?] { lock.withLock { choices } }

    func render(_ dng: Data, rendering: CopyRendering) throws(CaptureError) -> RenderedRAW {
        RenderedRAW(image: image, properties: [:])
    }

    func render(_ dng: Data, rendering: CopyRendering, lensCorrection: Bool?) throws(CaptureError) -> RenderedRAW {
        lock.withLock { choices.append(lensCorrection) }
        return try render(dng, rendering: rendering)
    }
}

extension ImageIOTests {
    /// The person's choice of lens correction for the copies (`DevelopedFileOptions.lensCorrection`)
    /// on its way to the RAW decoder.
    struct CopyLensCorrectionDevelopTests {
        /// The metadata plan the copies are written with.
        static let plan = MetadataPlan(
            policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)

        /// The developer hands the renderer the choice of the file options, for a copy with the
        /// app's rendering and for one with its own.
        @Test(arguments: [nil, true, false] as [Bool?])
        func theDeveloperPassesTheChoiceToTheRenderer(choice: Bool?) async throws {
            let renderer = ChoiceRecordingRenderer(image: try testImage())
            let developer = RAWDeveloper(renderer: renderer)
            var options = DevelopedFileOptions()
            options.lensCorrection = choice
            _ = try await developer.develop(RAWDeveloperTests.raw, to: .heif, options: options, metadata: Self.plan)
            _ = try await developer.develop(
                RAWDeveloperTests.raw, to: .jpeg, rendering: .neutral, options: options, metadata: Self.plan)
            #expect(renderer.recorded == [choice, choice])
        }

        /// A renderer without lens correction of its own renders as it does without a choice.
        @Test func aRendererWithoutLensCorrectionIgnoresTheChoice() throws {
            let renderer = FakeRenderer(image: try testImage(), properties: ["key": 1])
            let rendered = try renderer.render(Data(), rendering: .neutral, lensCorrection: true)
            #expect(rendered.properties["key"] as? Int == 1)
            #expect(throws: CaptureError.developmentFailed) {
                try FakeRenderer(image: nil, properties: [:]).render(Data(), rendering: .neutral, lensCorrection: nil)
            }
        }

        /// The Core Image renderer refuses bytes that are no DNG with or without a choice.
        @Test(arguments: [nil, true] as [Bool?])
        func theCoreImageRendererRefusesWhatIsNoDNG(choice: Bool?) {
            let renderer = CoreImageRAWRenderer(options: .neutral)
            #expect(throws: CaptureError.developmentFailed) {
                try renderer.render(Data([1, 2, 3]), rendering: .neutral, lensCorrection: choice)
            }
            #expect(throws: CaptureError.developmentFailed) {
                try renderer.render(Data([1, 2, 3]), rendering: .neutral)
            }
        }
    }
}

extension NeutralDevelopmentTests {
    /// The person's choice decides lens correction, on and off, whatever the app's value is;
    /// without one the app's value does. Nothing else changes with it.
    @Test(arguments: [true, false])
    func thePersonsChoiceOfLensCorrectionGoesBeforeTheApps(appValue: Bool) {
        var options = DevelopmentOptions.neutral
        options.lensCorrection = appValue
        for choice in [true, false] {
            let decoder = FakeDecoder(supportsEverything: true)
            decoder.isLensCorrectionEnabled = !choice
            NeutralDevelopment.apply(to: decoder, toneCurveAmount: 0, options: options, lensCorrection: choice)
            #expect(decoder.isLensCorrectionEnabled == choice)
            #expect(decoder.sharpnessAmount == 0 && decoder.luminanceNoiseReductionAmount == 0 && decoder.boostAmount == 0)
        }
        let unchosen = FakeDecoder(supportsEverything: true)
        NeutralDevelopment.apply(to: unchosen, toneCurveAmount: 0, options: options, lensCorrection: nil)
        #expect(unchosen.isLensCorrectionEnabled == appValue)

        // A decoder that doesn't offer lens correction for the file is left as it is.
        let unsupported = FakeDecoder(supportsEverything: false)
        NeutralDevelopment.apply(to: unsupported, toneCurveAmount: 0, options: options, lensCorrection: false)
        #expect(unsupported.isLensCorrectionEnabled)
    }
}
