import CoreImage
import CoreImage.CIFilterBuiltins
@_spi(NopeInternals) import NopeCapture
@_spi(NopeInternals) import NopeCore
import SwiftUI

// The viewfinder's color table mode (issue #350, decision 203; plan 1.2.0, 5.11). With a table,
// the viewfinder draws the live video frames through the table with Core Image; with none, it is
// the session's preview layer, unchanged. The decisions are here, in plain types the unit tests
// run with a fake frame source; TableFrameRenderer.swift only draws.

extension EnvironmentValues {
    /// The color table the viewfinder draws the live picture through, or `nil` for the preview
    /// layer as it is. Set it with ``SwiftUICore/View/viewfinderColorTable(_:)``.
    @Entry var viewfinderColorTable: ColorLookupTable? = nil

    /// What the color table reads. Set it with
    /// ``SwiftUICore/View/viewfinderColorTable(_:input:)``.
    @Entry var viewfinderColorTableInput: ViewfinderTableInput = .displayedColor
}

/// What a viewfinder's color table reads from the live picture.
///
/// Stability: stable since 1.3.
public enum ViewfinderTableInput: Equatable, Sendable {
    /// The color the viewfinder would show, sRGB-encoded: for a table made for ordinary pictures.
    case displayedColor
    /// The values the camera records, with no color conversion before the table: for a table made
    /// for log video, which reads the log signal itself. The table's output is drawn as Rec. 709
    /// video.
    ///
    /// **Assumptions,** to be checked on a device (docs/plans/1.3.0.md, VS2 and VS13): while the
    /// camera records Log, its live frames hold the log signal too; and the table was made for
    /// Rec. 709 output, which the file doesn't say.
    case recordedSignal
    /// The values the camera records, as for ``recordedSignal``, for a table whose output is made
    /// for an sRGB screen: it is drawn as sRGB, with no other curve in between.
    case recordedSignalToSRGB

    /// The color space a table's output is read in.
    var outputColorSpace: CFString {
        self == .recordedSignal ? CGColorSpace.itur_709 : CGColorSpace.sRGB
    }
}

extension View {
    /// Draws the live picture of every ``Viewfinder`` and ``CameraPreviewView`` inside this view
    /// through a color lookup table, or shows the preview layer as it is with `nil`.
    ///
    /// The table changes only the screen: photos, RAW files and developed copies are not
    /// affected, whatever the table. While a table is set, the viewfinder reads the session's
    /// live video frames (the same video output the histogram reads) and draws each through the
    /// table on the GPU with Core Image's `CIColorCubeWithColorSpace`, at most
    /// ``TableFrameRate/normalInterval`` apart (``TableFrameRate/reducedInterval`` in Low Power
    /// Mode or when the device is hot). Tap to focus, rotation and the front camera's mirroring
    /// work as without a table.
    ///
    /// The table's input is each pixel's sRGB-encoded color, red, green and blue from 0 to 1,
    /// mapped onto the table's input domain; its output is drawn as sRGB-encoded color. On a
    /// device without Metal the viewfinder shows the preview layer as it is.
    ///
    /// ```swift
    /// Viewfinder(source: model.previewSource)
    ///     .viewfinderColorTable(isNight ? redTable : nil)
    /// ```
    ///
    /// - Parameter table: The table, or `nil` for none.
    /// - Returns: The view with the table set for its viewfinders.
    public func viewfinderColorTable(_ table: ColorLookupTable?) -> some View {
        viewfinderColorTable(table, input: .displayedColor)
    }

    /// Draws the live picture through a color lookup table, as ``viewfinderColorTable(_:)`` does,
    /// with a choice of what the table reads (issue #393). A table that reads the recorded signal is
    /// looked up by tetrahedral interpolation, as `ColorLookupTable.color(for:)` does.
    ///
    /// ```swift
    /// Viewfinder(source: model.previewSource)
    ///     .viewfinderColorTable(logTable, input: .recordedSignal)
    /// ```
    ///
    /// - Parameters:
    ///   - table: The table, or `nil` for none.
    ///   - input: What the table reads.
    /// - Returns: The view with the table set for its viewfinders.
    public func viewfinderColorTable(_ table: ColorLookupTable?, input: ViewfinderTableInput) -> some View {
        environment(\.viewfinderColorTable, table).environment(\.viewfinderColorTableInput, input)
    }
}

/// A preview handle that can send its live video frames to a handler: the capture session's,
/// or a fake in the tests.
protocol PreviewFrameSource: AnyObject, Sendable {
    /// Starts or stops sending frames to one viewfinder; the newest of several gets them.
    ///
    /// - Parameters:
    ///   - handler: Called for each frame, or `nil` to stop.
    ///   - viewer: The identity of the viewfinder the handler belongs to.
    func setPreviewFrameHandler(_ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier) async
}

extension CaptureSessionPreviewSource: PreviewFrameSource {}

/// What draws the frames of the table mode: the GPU renderer, or a fake in the tests.
protocol TableFrameReceiving: AnyObject, Sendable {
    /// Uses a new table, or none.
    ///
    /// - Parameters:
    ///   - table: The table.
    ///   - input: What the table reads.
    func setTable(_ table: ColorLookupTable?, input: ViewfinderTableInput)

    /// Draws a frame, if one is due. Called on the video queue.
    ///
    /// - Parameter frame: The frame.
    func receive(_ frame: PreviewFrame)
}

/// Switches a viewfinder between the preview layer and the table mode.
///
/// The mode is on while a table is set and the viewfinder is on screen. Turning it on asks the
/// source for frames; turning it off stops them, so the video output leaves the session again
/// unless an analysis or another viewfinder needs it. The requests reach the source in the order they were made.
@MainActor
final class TableMode {
    /// The preview handle whose frames to draw.
    private let source: any PreviewFrameSource

    /// What draws the frames.
    private let receiver: any TableFrameReceiving

    /// The table in use, or `nil`.
    private(set) var table: ColorLookupTable?

    /// What the table reads.
    private(set) var input = ViewfinderTableInput.displayedColor

    /// Whether the mode is on: the frames are drawn and the preview layer is hidden.
    private(set) var isActive = false

    /// The latest request to the source; each waits for the one before.
    private var pending: Task<Void, Never>?

    /// Creates the mode, off.
    ///
    /// - Parameters:
    ///   - source: The preview handle whose frames to draw.
    ///   - receiver: What draws the frames.
    init(source: any PreviewFrameSource, receiver: any TableFrameReceiving) {
        self.source = source
        self.receiver = receiver
    }

    /// Follows the viewfinder's table and whether it is on screen.
    ///
    /// - Parameters:
    ///   - table: The table set on the viewfinder, or `nil`.
    ///   - input: What the table reads.
    ///   - isOnScreen: Whether the viewfinder is on screen.
    /// - Returns: Whether the mode is on afterwards.
    @discardableResult
    func update(
        table: ColorLookupTable?, input: ViewfinderTableInput = .displayedColor, isOnScreen: Bool
    ) -> Bool {
        if table != self.table || input != self.input {
            self.table = table
            self.input = input
            receiver.setTable(table, input: input)
        }
        let shouldBeActive = table != nil && isOnScreen
        guard shouldBeActive != isActive else { return isActive }
        isActive = shouldBeActive
        let receiver = receiver
        let handler: PreviewFrameHandler? = shouldBeActive ? { @Sendable frame in receiver.receive(frame) } : nil
        let previous = pending
        let source = source
        let viewer = ObjectIdentifier(self)
        pending = Task {
            await previous?.value
            await source.setPreviewFrameHandler(handler, for: viewer)
        }
        return isActive
    }

    /// Waits until every request so far has reached the source.
    func settled() async {
        await pending?.value
    }
}

/// How often the table mode draws a frame (plan 1.2.0, 5.11: "at a capped frame rate").
///
/// Provisional values: device check 8 measures the frame rate, the delay and the energy against
/// the preview layer and may change them.
enum TableFrameRate {
    /// The normal shortest time between two drawn frames, in seconds: 30 a second, the camera's
    /// usual preview rate (**assumption** for the formats the app uses, to be measured in device
    /// check 8). The camera delivers no more than its own rate.
    static let normalInterval = 1.0 / 30

    /// The shortest time between two drawn frames in Low Power Mode or at a serious or critical
    /// heat level, in seconds: 15 a second, half the normal rate, as the analyses halve theirs
    /// (`LiveUpdateRate`).
    static let reducedInterval = 1.0 / 15

    /// The shortest time between two drawn frames.
    ///
    /// The picture keeps moving at every heat level: at a critical level the camera pauses
    /// anyway (`HeatLevel.requiresPause`).
    ///
    /// - Parameters:
    ///   - isLowPowerMode: Whether Low Power Mode is on.
    ///   - heat: The device's heat level.
    /// - Returns: The interval in seconds.
    static func interval(isLowPowerMode: Bool, heat: HeatLevel) -> Double {
        isLowPowerMode || heat >= .serious ? reducedInterval : normalInterval
    }
}

/// The table as Core Image's color cube data.
enum TableCubeData {
    /// The cube's size and its data: `ColorLookupTable.cubeData`, 32-bit float RGBA texels over
    /// inputs from 0 to 1, red changing fastest, then green, then blue, alpha 1.
    ///
    /// - Parameter table: The table.
    /// - Returns: The size along each axis and the texel data, `size³ × 16` bytes.
    static func make(from table: ColorLookupTable) -> (size: Int, data: Data) {
        (table.size, table.cubeData)
    }
}

/// Where and how a frame is drawn in the table mode, as the preview layer shows it.
enum TableFrameGeometry {
    /// The EXIF orientation that turns a frame clockwise by a quarter-turn angle: 1 (none), 6
    /// (90°), 3 (180°) or 8 (270°), for `CIImage.oriented(forExifOrientation:)` (EXIF 2.32,
    /// tag 0x0112, Orientation). The angle is rounded to the nearest quarter turn, as the live
    /// analysis rounds it; the rotation coordinator gives only quarter turns
    /// (`AVCaptureSession.h`, `videoRotationAngle`).
    ///
    /// - Parameter angle: The clockwise angle, in degrees.
    /// - Returns: The EXIF orientation value.
    static func exifOrientation(rotationAngle angle: Double) -> Int32 {
        let quarterTurns = ((Int((angle / 90).rounded()) % 4) + 4) % 4
        return [1, 6, 3, 8][quarterTurns]
    }

    /// The EXIF orientation that mirrors left to right: 2.
    static let mirroredOrientation: Int32 = 2

    /// The scale and offset that fit a picture whole inside a drawing area, centered, as the
    /// preview layer's `resizeAspect` gravity does.
    ///
    /// - Parameters:
    ///   - picture: The picture's extent, in pixels.
    ///   - area: The drawing area's size, in pixels.
    /// - Returns: The transform from the picture's coordinates to the area's, or the identity
    ///   for an empty picture.
    static func aspectFit(_ picture: CGRect, in area: CGSize) -> CGAffineTransform {
        guard picture.width > 0, picture.height > 0 else { return .identity }
        let scale = min(area.width / picture.width, area.height / picture.height)
        let x = (area.width - picture.width * scale) / 2 - picture.minX * scale
        let y = (area.height - picture.height * scale) / 2 - picture.minY * scale
        return CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x, ty: y)
    }

    /// The picture to draw for a frame: turned and mirrored as the viewfinder shows it, through
    /// the table, fitted into the drawing area over black.
    ///
    /// - Parameters:
    ///   - frame: The frame.
    ///   - cube: The table's size and Core Image data (``TableCubeData``).
    ///   - input: What the table reads.
    ///   - area: The drawing area's size, in pixels.
    /// - Returns: The picture, with the drawing area as its extent.
    static func image(
        for frame: PreviewFrame, cube: (size: Int, data: Data), input: ViewfinderTableInput = .displayedColor,
        area: CGSize
    ) -> CIImage {
        var picture = Self.picture(of: frame.pixelBuffer, input: input)
            .oriented(forExifOrientation: exifOrientation(rotationAngle: frame.rotationAngle))
        if frame.isMirrored { picture = picture.oriented(forExifOrientation: mirroredOrientation) }
        let looked = Self.looked(picture, cube: cube, input: input) ?? picture
        let bounds = CGRect(origin: .zero, size: area)
        let fitted = looked.transformed(by: aspectFit(picture.extent, in: area))
        return fitted.composited(over: CIImage(color: .black).cropped(to: bounds)).cropped(to: bounds)
    }

    /// A frame as Core Image reads it for a table.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The frame's pixels.
    ///   - input: What the table reads.
    /// - Returns: The picture, in the sensor's orientation.
    static func picture(of pixelBuffer: CVPixelBuffer, input: ViewfinderTableInput) -> CIImage {
        switch input {
        case .displayedColor: CIImage(cvPixelBuffer: pixelBuffer)
        // A null color space asks Core Image not to convert the image's colors
        // (`CIImageOption.colorSpace`), so the table gets the signal's own values.
        case .recordedSignal, .recordedSignalToSRGB: CIImage(cvPixelBuffer: pixelBuffer, options: [.colorSpace: NSNull()])
        }
    }

    /// A picture through a table.
    ///
    /// - Parameters:
    ///   - picture: The picture, read for the same input (``picture(of:input:)``).
    ///   - cube: The table's size and Core Image data (``TableCubeData``).
    ///   - input: What the table reads.
    ///   - kernel: The lookup for the recorded signal, or `nil` for `CIColorCube`'s, which is used
    ///     until the kernel is compiled, and always if Core Image can't compile it.
    /// - Returns: The picture, in Core Image's working color space, or `nil` when Core Image
    ///   can't make it.
    static func looked(
        _ picture: CIImage, cube: (size: Int, data: Data), input: ViewfinderTableInput,
        kernel: CIKernel? = TetrahedralTableKernel.ready
    ) -> CIImage? {
        switch input {
        case .displayedColor:
            let filter = CIFilter.colorCubeWithColorSpace()
            filter.inputImage = picture
            filter.cubeDimension = Float(cube.size)
            filter.cubeData = cube.data
            // The table works on sRGB-encoded values: Core Image converts into this space before
            // the lookup and back after it ("colorSpace", CIColorCubeWithColorSpace).
            filter.colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
            return filter.outputImage
        case .recordedSignal, .recordedSignalToSRGB:
            // Both lookups take the values as they are; the output is then read in its own space.
            let output: CIImage?
            if let kernel {
                output = TetrahedralTableKernel.looked(picture, cube: cube, kernel: kernel)
            } else {
                let filter = CIFilter.colorCube()
                filter.inputImage = picture
                filter.cubeDimension = Float(cube.size)
                filter.cubeData = cube.data
                output = filter.outputImage
            }
            return CGColorSpace(name: input.outputColorSpace).flatMap { output?.matchedToWorkingSpace(from: $0) }
        }
    }
}
