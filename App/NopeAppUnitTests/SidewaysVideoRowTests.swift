import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// The sound meter with the size, the frame rate and the time left beside it, on an iPhone held sideways
/// in Video (issue #425).
@MainActor
struct SidewaysVideoRowTests {
    /// The parts of the row.
    private enum Part: Hashable {
        /// The sound meter.
        case meter
        /// The format line, with its target.
        case line
    }

    /// The parts' bounds, as they are laid out.
    private struct Parts: PreferenceKey {
        static let defaultValue: [Part: Anchor<CGRect>] = [:]
        static func reduce(value: inout [Part: Anchor<CGRect>], nextValue: () -> [Part: Anchor<CGRect>]) {
            value.merge(nextValue()) { _, new in new }
        }
    }

    /// Keeps the frames a drawing found.
    private final class Frames {
        /// The frames, by part.
        var parts: [Part: CGRect] = [:]
    }

    /// A simulated camera in Video, with a recording's plan.
    ///
    /// - Parameter change: Changes Video's settings.
    /// - Returns: The camera.
    private func camera(_ change: (inout VideoSettings) -> Void = { _ in }) async throws -> CameraModel {
        let option = VideoFormatOption(
            format: .standard, resolution: .openGate, dimensions: PhotoDimensions(width: 4032, height: 3024), frameRates: [24, 30],
            stabilization: [.cinematic: [24, 30]])
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized,
                capabilities: DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")]),
                recordable: VideoCapabilities(options: ["wide": [option]]), capturePreference: .bayerRAWWhereAvailable))
        model.video.options = VideoConfig.options
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.changeVideo {
            $0.format = .standard
            change(&$0)
        }
        await model.send(.start)
        await model.send(.video(.setSettings(settings.video)))
        await model.send(.video(.setMode(.video)))
        _ = try #require(model.video.plan)
        return model
    }

    /// The row as the camera draws it, with a meter that shows levels.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - isClipped: Whether the sound clipped.
    ///   - textSize: The text size.
    private func row(_ model: CameraModel, isClipped: Bool = false, textSize: DynamicTypeSize = .large) -> some View {
        SidewaysVideoBottomRow {
            SoundMeterView(meter: SoundMeter(levels: SoundLevels(peaks: [-20, -20], isClipping: isClipped)), isAtLowerEdge: true) {}
                .anchorPreference(key: Parts.self, value: .bounds) { [.meter: $0] }
        } line: {
            VideoFormatLine(model: model, isBesideMeter: true)
                .anchorPreference(key: Parts.self, value: .bounds) { [.line: $0] }
        }
        .environment(\.openSettingsAt, OpenSettingsAction { _ in })
        .environment(\.dynamicTypeSize, textSize)
    }

    /// The frames the parts are drawn in, at a width.
    private func frames(of row: some View, width: CGFloat) -> [Part: CGRect] {
        let frames = Frames()
        let view = row.frame(width: width).overlayPreferenceValue(Parts.self) { parts in
            GeometryReader { proxy in
                let _ = frames.parts = parts.mapValues { proxy[$0] }
                Color.clear
            }
        }
        _ = ImageRenderer(content: view).uiImage
        return frames.parts
    }

    /// The row's height at a width.
    private func height(of row: some View, width: CGFloat) -> CGFloat {
        UIHostingController(rootView: row).sizeThatFits(in: CGSize(width: width, height: 2000)).height
    }

    /// The pill of 28 points gets a target of 44, whose lower part fills the space the rows keep from the
    /// picture's edge.
    @Test func theLinesTargetEndsAtThePicturesEdge() {
        #expect(NopeSize.pill + 2 * SidewaysVideoRow.targetReach == NopeSize.minTarget)
        #expect(SidewaysVideoRow.targetReach == NopeSpace.xs)
    }

    /// On one line at the default text size, from the smallest iPhone's picture to the largest's: the line
    /// follows the meter, and the row takes the pill and the target above it.
    @Test(arguments: [399.0, 484, 570]) func theLineIsBesideTheMeterOnOneLine(width: Double) async throws {
        let row = row(try await camera())
        let parts = frames(of: row, width: width)
        let meter = try #require(parts[.meter])
        let line = try #require(parts[.line])
        #expect(meter.minX == 0)
        #expect(abs(line.minX - meter.maxX - NopeSpace.xs) < 0.5, "\(parts)")
        #expect(line.maxX <= width + 0.5)
        #expect(abs(line.height - NopeSize.minTarget) < 0.5, "more than one line: \(parts)")
        // The pill's lower edge is level with the meter's.
        #expect(abs(line.maxY - SidewaysVideoRow.targetReach - meter.maxY) < 0.5, "\(parts)")
        #expect(abs(height(of: row, width: width) - (NopeSize.minTarget - SidewaysVideoRow.targetReach)) < 0.5)
    }

    /// With more values, larger text and a clipped meter the line wraps beside the meter: neither covers
    /// the other or leaves the row, and their lower edges stay level.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge], [false, true])
    func aLongLineWrapsBesideTheMeter(textSize: DynamicTypeSize, isClipped: Bool) async throws {
        let model = try await camera {
            $0.stabilization = .cinematic
            $0.frameGuide = .scope
        }
        let row = row(model, isClipped: isClipped, textSize: textSize)
        let width: CGFloat = 340
        let parts = frames(of: row, width: width)
        let meter = try #require(parts[.meter])
        let line = try #require(parts[.line])
        #expect(line.height > NopeSize.minTarget + 0.5, "it fits one line, so this checks nothing: \(parts)")
        #expect(meter.minX >= -0.5 && line.maxX <= width + 0.5, "\(parts)")
        #expect(meter.maxX <= line.minX + 0.5, "\(parts)")
        #expect(abs(line.maxY - SidewaysVideoRow.targetReach - meter.maxY) < 0.5, "\(parts)")
    }

    /// "Clipped" makes the meter's target 44 points high. On the picture's lower edge the pill stays at the
    /// bottom of it; in the picture's upper corner, at the top.
    @Test(arguments: [false, true]) func aClippedMeterKeepsItsPlace(isAtLowerEdge: Bool) throws {
        let meter = SoundMeterView(
            meter: SoundMeter(levels: SoundLevels(peaks: [-20], isClipping: true)), isAtLowerEdge: isAtLowerEdge) {}
        #expect(height(of: meter, width: 400) >= NopeSize.minTarget)
        let image = try #require(ImageRenderer(content: meter).cgImage)
        // Nothing is drawn in the part of the target away from the edge the pill is on.
        let clearRow = isAtLowerEdge ? 2 : image.height - 3
        let drawnRow = isAtLowerEdge ? image.height - 3 : 2
        #expect(try alpha(in: image, row: clearRow) == 0)
        #expect(try alpha(in: image, row: drawnRow) > 0)
    }

    /// How opaque an image is in the middle of a row of its pixels.
    private func alpha(in image: CGImage, row: Int) throws -> UInt8 {
        let pixel = try #require(image.cropping(to: CGRect(x: image.width / 2, y: row, width: 1, height: 1)))
        var bytes: [UInt8] = [0, 0, 0, 0]
        let context = try #require(
            CGContext(
                data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return bytes[3]
    }
}
