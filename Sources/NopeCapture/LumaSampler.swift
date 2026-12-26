import CoreVideo
import Foundation
import NopeCore

/// How the brightness of a live video frame is stored: the bi-planar formats the analysis can read.
///
/// The video output is asked for 8-bit frames, and for 10-bit ones while the camera records Log
/// (``LiveFrameFormat``).
enum LumaFormat: Equatable, CaseIterable {
    /// 8 bits, 0 to 255 (`kCVPixelFormatType_420YpCbCr8BiPlanarFullRange`).
    case fullRange8
    /// 8 bits, 16 to 235.
    case videoRange8
    /// 10 bits in the high bits of two bytes, the full range.
    case fullRange10
    /// 10 bits in the high bits of two bytes, 64 to 940.
    case videoRange10

    /// Recognizes a pixel format.
    ///
    /// - Parameter pixelFormat: The frame's pixel format (`CVPixelBufferGetPixelFormatType(_:)`).
    /// - Returns: `nil` for a format without a brightness plane the analysis can read, such as RAW.
    init?(pixelFormat: OSType) {
        switch pixelFormat {
        case kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, kCVPixelFormatType_422YpCbCr8BiPlanarFullRange:
            self = .fullRange8
        case kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, kCVPixelFormatType_422YpCbCr8BiPlanarVideoRange:
            self = .videoRange8
        case kCVPixelFormatType_420YpCbCr10BiPlanarFullRange, kCVPixelFormatType_422YpCbCr10BiPlanarFullRange:
            self = .fullRange10
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange, kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange:
            self = .videoRange10
        default: return nil
        }
    }

    /// Whether black is at 16 and white at 235 of 255, rather than at 0 and 255.
    var isVideoRange: Bool {
        self == .videoRange8 || self == .videoRange10
    }

    /// The bytes of one pixel's brightness.
    var bytesPerSample: Int {
        switch self {
        case .fullRange8, .videoRange8: 1
        case .fullRange10, .videoRange10: 2
        }
    }
}

/// The brightness plane of one live video frame, read one byte at a time.
///
/// ``SystemCaptureHardware`` makes it from the Y plane of a preview-sized video frame; tests make
/// it from an array. Privacy rule: it is read once for one analysis and never copied whole,
/// stored or logged.
struct LumaPlane {
    /// The width in pixels.
    let width: Int

    /// The height in pixels.
    let height: Int

    /// The bytes from the start of one row to the start of the next.
    let bytesPerRow: Int

    /// Whether the plane is video range (16 black to 235 white) rather than full range (0 to
    /// 255), as `kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange` is.
    let isVideoRange: Bool

    /// The bytes of one pixel: 1, or 2 for a 10-bit frame, of which only the high byte is read. 8
    /// bits are more than the histogram's 64 bins need.
    let bytesPerSample: Int

    /// Reads the byte at an offset from the start of the plane.
    let read: (Int) -> UInt8

    /// Creates a plane.
    ///
    /// - Parameters:
    ///   - width: The width in pixels.
    ///   - height: The height in pixels.
    ///   - bytesPerRow: The bytes from the start of one row to the start of the next.
    ///   - isVideoRange: Whether the plane is video range.
    ///   - bytesPerSample: The bytes of one pixel. Defaults to 1.
    ///   - read: Reads the byte at an offset; called only with offsets inside the plane.
    init(width: Int, height: Int, bytesPerRow: Int, isVideoRange: Bool, bytesPerSample: Int = 1, read: @escaping (Int) -> UInt8) {
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow
        self.isVideoRange = isVideoRange
        self.bytesPerSample = bytesPerSample
        self.read = read
    }

    /// The full-range brightness of one pixel, 0 to 255.
    ///
    /// - Parameters:
    ///   - x: The column, 0 to `width` − 1.
    ///   - y: The row, 0 to `height` − 1.
    func brightness(x: Int, y: Int) -> Int {
        // Little endian: a 10-bit pixel's high byte is its last.
        let value = Int(read(y * bytesPerRow + (x + 1) * bytesPerSample - 1))
        guard isVideoRange else { return value }
        // Video range puts black at 16 and white at 235 (ITU-R BT.601 and BT.709).
        return min(max((value - 16) * 255 / 219, 0), 255)
    }
}

/// The color plane of one live video frame: the blue and red differences of each color sample,
/// side by side (the second plane of the bi-planar formats ``LumaFormat`` reads), with the
/// standard its values follow.
///
/// ``SystemCaptureHardware`` makes it only while the RGB waveform or the vectorscope is shown
/// (issue #417); tests make it from an array. Privacy rule: as ``LumaPlane``, it is read once for
/// one analysis and never copied whole, stored or logged.
struct ChromaPlane {
    /// The width in color samples: half the brightness plane's for 4:2:0 and 4:2:2 frames.
    let width: Int

    /// The height in color samples: half the brightness plane's for 4:2:0 frames.
    let height: Int

    /// The bytes from the start of one row to the start of the next.
    let bytesPerRow: Int

    /// Whether the plane is video range (16 to 240, 128 for no color) rather than full range (0 to
    /// 255).
    let isVideoRange: Bool

    /// The bytes of one value: 1, or 2 for a 10-bit frame, of which only the high byte is read.
    let bytesPerSample: Int

    /// The standard the frame's values follow.
    let matrix: YCbCrMatrix

    /// Reads the byte at an offset from the start of the plane.
    let read: (Int) -> UInt8

    /// Creates a plane.
    ///
    /// - Parameters:
    ///   - width: The width in color samples.
    ///   - height: The height in color samples.
    ///   - bytesPerRow: The bytes from the start of one row to the start of the next.
    ///   - isVideoRange: Whether the plane is video range.
    ///   - bytesPerSample: The bytes of one value. Defaults to 1.
    ///   - matrix: The standard the frame's values follow.
    ///   - read: Reads the byte at an offset; called only with offsets inside the plane.
    init(
        width: Int, height: Int, bytesPerRow: Int, isVideoRange: Bool, bytesPerSample: Int = 1, matrix: YCbCrMatrix,
        read: @escaping (Int) -> UInt8
    ) {
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow
        self.isVideoRange = isVideoRange
        self.bytesPerSample = bytesPerSample
        self.matrix = matrix
        self.read = read
    }

    /// One of the two full-range color differences of a color sample, 0 to 255 with 128 for none.
    ///
    /// - Parameters:
    ///   - x: The column, 0 to `width` − 1.
    ///   - y: The row, 0 to `height` − 1.
    ///   - isRed: `true` for the red difference (Cr), `false` for the blue difference (Cb), which
    ///     comes first in each pair.
    func difference(x: Int, y: Int, isRed: Bool) -> UInt8 {
        // Little endian: a 10-bit value's high byte is its last.
        let value = Int(read(y * bytesPerRow + (2 * x + (isRed ? 2 : 1)) * bytesPerSample - 1))
        guard isVideoRange else { return UInt8(value) }
        // Video range puts the color differences at 16 to 240 around 128 (ITU-R BT.601 and BT.709).
        return UInt8(min(max((value - 128) * 255 / 224 + 128, 0), 255))
    }
}

extension YCbCrMatrix {
    /// Recognizes the standard a frame names.
    ///
    /// - Parameter attachment: The frame's `kCVImageBufferYCbCrMatrixKey` attachment, or `nil` when
    ///   it has none.
    /// - Returns: `nil` for a frame that names no standard or one the scopes don't know. Its color
    ///   is then not sampled, and no value is guessed.
    init?(attachment: String?) {
        switch attachment {
        case (kCVImageBufferYCbCrMatrix_ITU_R_601_4 as String): self = .bt601
        case (kCVImageBufferYCbCrMatrix_ITU_R_709_2 as String): self = .bt709
        case (kCVImageBufferYCbCrMatrix_ITU_R_2020 as String): self = .bt2020
        default: return nil
        }
    }
}

/// Samples a small grid from a live frame's brightness plane, for the histogram, the waveform,
/// focus peaking, zebras and false color (issues #47, #51, #207 and #417), and from its color
/// plane too while the RGB waveform or the vectorscope is shown. The one grid serves all of them,
/// so the aids agree with each other and cost one sampling per update.
///
/// Only about 160 × 120 pixels of a preview-sized frame are read, so an analysis costs little
/// (AGENTS.md, "Battery"). Each cell takes the brightness of one pixel and, for its sharpness,
/// the brightness differences to its neighbors right and below in the full frame, so fine detail
/// still counts although the grid is small.
enum LumaSampler {
    /// The cells along the frame's long side. A tool setting: about 2.5 points per cell on a
    /// phone's viewfinder, fine enough to show which edges are sharp.
    static let longSideCells = 160

    /// Samples a plane.
    ///
    /// - Parameters:
    ///   - plane: The brightness plane.
    ///   - chroma: The color plane, or `nil` to sample no color. Defaults to `nil`.
    /// - Returns: The grid, in the plane's orientation; empty for a plane smaller than 3 × 3
    ///   pixels. It holds color only when `chroma` is given and has samples.
    static func sample(_ plane: LumaPlane, chroma: ChromaPlane? = nil) -> LumaFrame {
        guard plane.width >= 3, plane.height >= 3 else { return LumaFrame(width: 0, height: 0, luma: [], edges: []) }
        let longSide = max(plane.width, plane.height)
        let cells = min(longSideCells, longSide - 2)
        let columns = max(1, plane.width * cells / longSide)
        let rows = max(1, plane.height * cells / longSide)
        var luma: [UInt8] = []
        var edges: [UInt8] = []
        luma.reserveCapacity(columns * rows)
        edges.reserveCapacity(columns * rows)
        let color = chroma.flatMap { $0.width > 0 && $0.height > 0 ? $0 : nil }
        var cb: [UInt8] = []
        var cr: [UInt8] = []
        cb.reserveCapacity(color == nil ? 0 : columns * rows)
        cr.reserveCapacity(color == nil ? 0 : columns * rows)
        for row in 0..<rows {
            let y = position(of: row, count: rows, length: plane.height)
            for column in 0..<columns {
                let x = position(of: column, count: columns, length: plane.width)
                let center = plane.brightness(x: x, y: y)
                luma.append(UInt8(center))
                // Differences to the next pixel right and below catch detail one pixel wide.
                let horizontal = abs(plane.brightness(x: x + 1, y: y) - center)
                let vertical = abs(plane.brightness(x: x, y: y + 1) - center)
                edges.append(UInt8(min(horizontal + vertical, 255)))
                if let color {
                    // The color sample that covers the cell's pixel: one for every two pixels
                    // across, and down in 4:2:0 frames.
                    let colorX = min(x * color.width / plane.width, color.width - 1)
                    let colorY = min(y * color.height / plane.height, color.height - 1)
                    cb.append(color.difference(x: colorX, y: colorY, isRed: false))
                    cr.append(color.difference(x: colorX, y: colorY, isRed: true))
                }
            }
        }
        return LumaFrame(
            width: columns, height: rows, luma: luma, edges: edges,
            chroma: color.map { ChromaSamples(cb: cb, cr: cr, matrix: $0.matrix) })
    }

    /// The pixel at the middle of a cell, kept one pixel inside the edges so its neighbors
    /// exist.
    ///
    /// - Parameters:
    ///   - cell: The cell, 0 to `count` − 1.
    ///   - count: The cells along this side.
    ///   - length: The pixels along this side, at least 3.
    static func position(of cell: Int, count: Int, length: Int) -> Int {
        min(max((2 * cell + 1) * length / (2 * count), 1), length - 2)
    }
}
