import CoreGraphics
import CoreImage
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

/// Opt-in measurement with a real DNG, which can't be committed (docs/TESTING.md, "Developed
/// looks"). Run the unit tests with `TEST_RUNNER_NOPE_TEST_DNG=/path/to/photo.dng`, once with a DNG
/// saved with Lens Correction Instructions on and once with one saved with it off. It measures
/// what the decoder's lens correction changes: the camera's instructions correct darker corners
/// (docs/PRIVACY.md, "Lens correction instructions"), so with them the corners of a corrected
/// copy are brighter against the center than those of an uncorrected one, and without them the
/// two copies are the same.
extension ImageIOTests {
    struct LensCorrectionMeasurementTests {
        /// The DNG to use, from the environment.
        static let dngPath = ProcessInfo.processInfo.environment["NOPE_TEST_DNG"]

        /// The mean green value (linear Display P3) of the four corner patches over that of the
        /// center patch, each patch a tenth of the width and height, in a render at one eighth
        /// of the size.
        static func cornerToCenter(_ dng: Data, lensCorrection: Bool) throws -> (ratio: Float, isSupported: Bool) {
            let linear = try #require(CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3))
            let context = CIContext(options: [.workingColorSpace: linear])
            let filter = try #require(CIRAWFilter(imageData: dng, identifierHint: "com.adobe.raw-image"))
            CoreImageRAWRenderer.configure(filter, toneCurveAmount: 0, options: .neutral, lensCorrection: lensCorrection)
            filter.scaleFactor = 0.125
            let image = try #require(filter.outputImage)
            let width = Int(image.extent.width), height = Int(image.extent.height)
            var pixels = [Float](repeating: 0, count: width * height * 4)
            context.render(image, toBitmap: &pixels, rowBytes: width * 16, bounds: image.extent, format: .RGBAf, colorSpace: linear)
            let patchWidth = max(width / 10, 1), patchHeight = max(height / 10, 1)
            func mean(x: Int, y: Int) -> Float {
                var sum: Float = 0
                for row in y..<(y + patchHeight) {
                    for column in x..<(x + patchWidth) { sum += pixels[(row * width + column) * 4 + 1] }
                }
                return sum / Float(patchWidth * patchHeight)
            }
            let corners = [
                mean(x: 0, y: 0), mean(x: width - patchWidth, y: 0), mean(x: 0, y: height - patchHeight),
                mean(x: width - patchWidth, y: height - patchHeight),
            ]
            let center = mean(x: (width - patchWidth) / 2, y: (height - patchHeight) / 2)
            return (corners.reduce(0, +) / 4 / center, filter.isLensCorrectionSupported)
        }

        @Test(.enabled(if: dngPath != nil))
        func lensCorrectionBrightensTheCornersOnlyWithTheCamerasInstructions() throws {
            let dng = try Data(contentsOf: URL(fileURLWithPath: try #require(Self.dngPath)))
            let holdsInstructions = MetadataFileReader.read(dng, format: .raw).lensCorrections != nil
            let off = try Self.cornerToCenter(dng, lensCorrection: false)
            let on = try Self.cornerToCenter(dng, lensCorrection: true)
            let measured = "instructions: \(holdsInstructions), supported: \(on.isSupported), off: \(off.ratio), on: \(on.ratio)"
            if holdsInstructions {
                #expect(on.isSupported, "\(measured)")
                #expect(on.ratio > off.ratio * 1.01, "\(measured)")
            } else {
                #expect(abs(on.ratio - off.ratio) <= off.ratio * 0.005, "\(measured)")
            }
        }
    }
}
