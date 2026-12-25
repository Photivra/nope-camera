import CoreImage
import os

/// Looks colors up in a table on the GPU by tetrahedral interpolation, as
/// `ColorLookupTable.color(for:)` does on the CPU (issue #393).
///
/// Core Image's own `CIColorCube` interpolates trilinearly (measured on 2026-12-25 in the iOS 27.2
/// Simulator; its documentation doesn't say). For Log video the way matters: the tables bend sharply there, and luts-from-aces measured trilinear
/// interpolation to be less exact than tetrahedral on every kind of color (its docs/ACCURACY.md).
///
/// The kernel is part of the app's code, as text that Core Image compiles on the device: a Swift
/// package can't pass Xcode the build settings a compiled Core Image kernel needs. Nothing is
/// loaded or downloaded.
enum TetrahedralTableKernel {
    /// The kernel, compiled the first time it is asked for, or `nil` if Core Image refuses it.
    ///
    /// Compiling it the first time ever took 2.6 seconds on a Mac (2026-12-25), so a frame never waits
    /// for it: drawing uses ``ready``.
    static let kernel = make(from: source)

    /// The kernel once it is compiled.
    private static let compiled = OSAllocatedUnfairLock<CIKernel?>(initialState: nil)

    /// The kernel if ``prepare(then:)`` has compiled it, otherwise `nil`. Never waits.
    static var ready: CIKernel? {
        compiled.withLock { $0 }
    }

    /// Compiles the kernel in the background, once however often it is called.
    ///
    /// - Parameter completion: Called on a background queue when ``ready`` is set.
    static func prepare(then completion: @escaping @Sendable () -> Void = {}) {
        // A dispatch queue, because compiling blocks its thread and Swift's own pool has few.
        DispatchQueue.global(qos: .userInitiated).async {
            let made = kernel
            compiled.withLock { $0 = made }
            completion()
        }
    }

    /// Compiles a kernel.
    ///
    /// - Parameter source: The Metal source.
    /// - Returns: Its first kernel, or `nil` when it doesn't compile.
    static func make(from source: String) -> CIKernel? {
        (try? CIKernel.kernels(withMetalString: source))?.first
    }

    /// The Metal source. The table is a picture `size²` wide and `size` high: red changes fastest
    /// along a row, then green, and each row is one blue, the first at the top. A color's cell is cut
    /// into six tetrahedra; the color lies in the one whose corners are reached by stepping along the
    /// axes in the order of the color's fractions, largest first.
    static let source = """
        #include <CoreImage/CoreImage.h>
        using namespace metal;

        static float3 entry(coreimage::sampler table, float3 point, float size) {
            float2 place = float2(point.r + point.g * size + 0.5, size - point.b - 0.5);
            return table.sample(table.transform(place)).rgb;
        }

        [[stitchable]] float4 tetrahedralTable(coreimage::sampler picture, coreimage::sampler table, float size) {
            float4 color = picture.sample(picture.coord());
            float3 position = saturate(color.rgb) * (size - 1.0);
            float3 cell = min(floor(position), size - 2.0);
            float3 part = position - cell;

            float3 red = float3(1.0, 0.0, 0.0);
            float3 green = float3(0.0, 1.0, 0.0);
            float3 blue = float3(0.0, 0.0, 1.0);
            float3 first;
            float3 last;
            if (part.r >= part.g) {
                first = part.r >= part.b ? red : blue;
                last = part.g >= part.b ? blue : green;
            } else {
                first = part.g >= part.b ? green : blue;
                last = part.r >= part.b ? blue : red;
            }
            float largest = max3(part.r, part.g, part.b);
            float smallest = min3(part.r, part.g, part.b);
            float middle = part.r + part.g + part.b - largest - smallest;

            float3 result = (1.0 - largest) * entry(table, cell, size)
                + (largest - middle) * entry(table, cell + first, size)
                + (middle - smallest) * entry(table, cell + 1.0 - last, size)
                + smallest * entry(table, cell + 1.0, size);
            return float4(result, color.a);
        }
        """

    /// A picture looked up in a table, with no color conversion before or after.
    ///
    /// - Parameters:
    ///   - picture: The picture; its values are the table's input, held to 0 to 1.
    ///   - cube: The table's size and Core Image data (``TableCubeData``).
    ///   - kernel: The kernel.
    /// - Returns: The picture, or `nil` when Core Image can't make it.
    static func looked(_ picture: CIImage, cube: (size: Int, data: Data), kernel: CIKernel) -> CIImage? {
        let area = CGSize(width: cube.size * cube.size, height: cube.size)
        let bytesPerTexel = 4 * MemoryLayout<Float>.size
        let table = CIImage(
            bitmapData: cube.data, bytesPerRow: cube.size * cube.size * bytesPerTexel, size: area, format: .RGBAf,
            colorSpace: nil)
        let whole = table.extent
        return kernel.apply(
            extent: picture.extent,
            // Each pixel needs the same pixel of the picture, and may need any of the table.
            roiCallback: { @Sendable index, area in index == 0 ? area : whole },
            arguments: [picture.samplingNearest(), table.samplingNearest(), Float(cube.size)])
    }
}
