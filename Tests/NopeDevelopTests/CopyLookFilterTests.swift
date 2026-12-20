import CoreGraphics
import CoreImage
import Foundation
import Testing

@testable import NopeCore
@testable import NopeDevelop

/// An app's look on its copies (decision 208, issue #358; `docs/plans/notes-1.2/DB-LT.md`, 3.1):
/// the curve's table against a reference worked out here from the same points, Core Image's
/// output against it, monotonic curves kept monotonic, the order of curve and table, and the
/// copies unchanged byte for byte with no look or with an identity curve.
enum CopyLookReference {
    typealias Point = ToneCurve.Point

    /// The curve's value at `x`, worked out here from the points by Fritsch and Carlson's method
    /// (SIAM Journal on Numerical Analysis 17(2), 1980), independently of ``ToneCurveTable``: the
    /// interval holding `x`, the two end slopes from the neighboring secants, limited to the
    /// circle of radius 3, then the cubic Hermite polynomial.
    static func value(of curve: ToneCurve, at x: Double) -> Double {
        let p = curve.points
        let n = p.count
        func secant(_ k: Int) -> Double { (p[k + 1].output - p[k].output) / (p[k + 1].input - p[k].input) }
        func startSlope(_ k: Int) -> Double {
            if k == 0 { return secant(0) }
            if k == n - 1 { return secant(n - 2) }
            let left = secant(k - 1), right = secant(k)
            return left * right > 0 ? (left + right) / 2 : 0
        }
        // The slopes after every interval's limit, in order, as each limit may lower a shared slope.
        var slopes = (0..<n).map(startSlope)
        for k in 0..<n - 1 {
            let d = secant(k)
            if d == 0 {
                slopes[k] = 0
                slopes[k + 1] = 0
            } else {
                let a = slopes[k] / d, b = slopes[k + 1] / d
                let r = (a * a + b * b).squareRoot()
                if r > 3 {
                    slopes[k] = 3 * a / r * d
                    slopes[k + 1] = 3 * b / r * d
                }
            }
        }
        var k = 0
        while k < n - 2 && x > p[k + 1].input { k += 1 }
        let h = p[k + 1].input - p[k].input
        let s = (x - p[k].input) / h
        let value =
            p[k].output * (1 + 2 * s) * (1 - s) * (1 - s) + h * slopes[k] * s * (1 - s) * (1 - s)
            + p[k + 1].output * s * s * (3 - 2 * s) - h * slopes[k + 1] * s * s * (1 - s)
        return min(max(value, 0), 1)
    }

    /// A curve of two points: (0, 0) and (1, 1), the only one with two.
    static func twoPoints() throws -> ToneCurve {
        try ToneCurve(points: [ToneCurve.blackPoint, ToneCurve.whitePoint])
    }

    /// A five-point S-curve.
    static func fivePoints() throws -> ToneCurve {
        try ToneCurve(points: [
            Point(input: 0, output: 0), Point(input: 0.25, output: 0.15), Point(input: 0.5, output: 0.5),
            Point(input: 0.75, output: 0.85), Point(input: 1, output: 1),
        ])
    }

    /// The largest curve: 64 points on `x^0.6`, which rises steeply near black.
    static func sixtyFourPoints() throws -> ToneCurve {
        try ToneCurve(points: (0..<64).map { index in
            let x = Double(index) / 63
            return Point(input: x, output: index == 63 ? 1 : pow(x, 0.6))
        })
    }

    /// Monotonic points on which the natural cubic spline overshoots to about 1.19 and then falls
    /// (`DB-LT.md`, 3.1).
    static func naturalSplineOvershoot() throws -> ToneCurve {
        try ToneCurve(points: [
            Point(input: 0, output: 0), Point(input: 0.25, output: 0.2), Point(input: 0.3, output: 0.7),
            Point(input: 0.6, output: 0.75), Point(input: 1, output: 1),
        ])
    }

    /// The color spaces of the tests.
    static let linearDisplayP3 = CGColorSpace(name: CGColorSpace.linearDisplayP3)!
    static let displayP3 = CGColorSpace(name: CGColorSpace.displayP3)!

    /// A one-row image of 32-bit float colors in a color space.
    static func image(_ colors: [SIMD3<Float>], in space: CGColorSpace) -> CIImage {
        var data = Data()
        for color in colors {
            for component in [color.x, color.y, color.z, 1] {
                withUnsafeBytes(of: component.bitPattern.littleEndian) { data.append(contentsOf: $0) }
            }
        }
        return CIImage(
            bitmapData: data, bytesPerRow: colors.count * 16, size: CGSize(width: colors.count, height: 1), format: .RGBAf,
            colorSpace: space)
    }

    /// An image's colors, rendered as 32-bit floats in a color space.
    ///
    /// The context works in 32-bit floats, so the result shows the filters' own error. The
    /// developer's context keeps Core Image's default working format, which on the Simulator is
    /// 16-bit half floats (measured: a plain ramp comes back up to about 0.00049 off with it, and
    /// exactly with 32-bit floats); that rounding is the same with or without a look.
    static func colors(of image: CIImage, count: Int, in space: CGColorSpace) -> [SIMD3<Float>] {
        var floats = [Float](repeating: 0, count: count * 4)
        floats.withUnsafeMutableBytes { buffer in
            CIContext(options: [.workingFormat: CIFormat.RGBAf]).render(
                image, toBitmap: buffer.baseAddress!, rowBytes: count * 16,
                bounds: CGRect(x: 0, y: 0, width: count, height: 1), format: .RGBAf, colorSpace: space)
        }
        return (0..<count).map { SIMD3(floats[$0 * 4], floats[$0 * 4 + 1], floats[$0 * 4 + 2]) }
    }

    /// A ramp of `count` grays from 0 to 1.
    static func ramp(_ count: Int) -> [SIMD3<Float>] {
        (0..<count).map { let v = Float($0) / Float(count - 1); return SIMD3(v, v, v) }
    }

    /// A 16-bit Display P3 image with every pixel different, as the RAW renderer returns.
    static func gradientImage(width: Int = 64, height: Int = 48) throws -> CIImage {
        let space = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 16, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue))
        for y in 0..<height {
            for x in 0..<width {
                context.setFillColor(
                    red: Double(x) / Double(width - 1), green: Double(y) / Double(height - 1),
                    blue: Double((x * 7 + y * 13) % 64) / 63, alpha: 1)
                context.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return CIImage(cgImage: try #require(context.makeImage()))
    }

    /// The bytes of an image rendered as the developer renders it.
    static func bytes(_ image: CIImage, look: CopyLook) throws -> Data {
        let rendered = try #require(CopyLookFilter.render(image, look: look, colorSpace: displayP3))
        return try #require(rendered.dataProvider?.data as Data?)
    }

    /// A 2 × 2 × 2 table that halves every component: `out = in / 2`.
    static func halvingTable() throws -> ColorLookupTable {
        var entries: [ColorLookupTable.Color] = []
        for blue in 0...1 { for green in 0...1 { for red in 0...1 {
            entries.append(.init(red: Float(red) / 2, green: Float(green) / 2, blue: Float(blue) / 2))
        } } }
        return try ColorLookupTable(size: 2, entries: entries)
    }

    /// The sRGB transfer function, which Display P3 uses (IEC 61966-2-1): encoded to linear.
    static func linear(_ encoded: Double) -> Double {
        encoded <= 0.04045 ? encoded / 12.92 : pow((encoded + 0.055) / 1.055, 2.4)
    }

    /// The sRGB transfer function's inverse: linear to encoded.
    static func encoded(_ linear: Double) -> Double {
        linear <= 0.0031308 ? linear * 12.92 : 1.055 * pow(linear, 1 / 2.4) - 0.055
    }
}

/// The curve's table, without Core Image.
struct ToneCurveTableTests {
    typealias Point = ToneCurve.Point

    @Test(arguments: [0, 1, 2, 3])
    func theTableMatchesTheReference(curveIndex: Int) throws {
        let curve = try [
            CopyLookReference.twoPoints(), CopyLookReference.fivePoints(), CopyLookReference.sixtyFourPoints(),
            CopyLookReference.naturalSplineOvershoot(),
        ][curveIndex]
        let samples = ToneCurveTable.samples(of: curve)
        #expect(samples.count == 4096)
        #expect(ToneCurveTable.entryCount == 4096)
        for (index, sample) in samples.enumerated() {
            let reference = CopyLookReference.value(of: curve, at: Double(index) / 4095)
            #expect(abs(sample - reference) < 1e-12, "sample \(index)")
        }
    }

    @Test func twoPointsAreTheStraightLine() throws {
        let samples = ToneCurveTable.samples(of: try CopyLookReference.twoPoints())
        for (index, sample) in samples.enumerated() { #expect(abs(sample - Double(index) / 4095) < 1e-15) }
    }

    /// Hand-worked on the five-point S-curve, whose points are (0, 0), (0.25, 0.15), (0.5, 0.5),
    /// (0.75, 0.85) and (1, 1). The secants are 0.6, 1.4, 1.4 and 0.6, so the slopes are 0.6,
    /// 1, 1.4, 1 and 0.6 (the ends take their secant, the inner points the mean of theirs), and
    /// none needs limiting. At 0.375, the middle of the second interval (width 0.25), the Hermite
    /// weights are 1/2, 1/8, 1/2 and −1/8: 0.15/2 + 0.25 × 1/8 + 0.5/2 − 0.25 × 1.4/8 = 0.3125.
    @Test func theCurvePassesThroughItsPointsAndMatchesTheHandWorkedValue() throws {
        let curve = try CopyLookReference.fivePoints()
        #expect(ToneCurveTable.samples(of: curve, count: 5) == [0, 0.15, 0.5, 0.85, 1])
        #expect(ToneCurveTable.tangents(inputs: [0, 0.25, 0.5, 0.75, 1], outputs: [0, 0.15, 0.5, 0.85, 1])
            .enumerated().allSatisfy { abs($0.element - [0.6, 1, 1.4, 1, 0.6][$0.offset]) < 1e-12 })
        #expect(abs(ToneCurveTable.samples(of: curve, count: 9)[3] - 0.3125) < 1e-12)
    }

    @Test(arguments: [0, 1, 2, 3])
    func monotonicCurvesStayMonotonic(curveIndex: Int) throws {
        let curve = try [
            CopyLookReference.twoPoints(), CopyLookReference.fivePoints(), CopyLookReference.sixtyFourPoints(),
            CopyLookReference.naturalSplineOvershoot(),
        ][curveIndex]
        let samples = ToneCurveTable.samples(of: curve)
        for index in 1..<samples.count { #expect(samples[index] >= samples[index - 1], "sample \(index)") }
        #expect(samples.allSatisfy { (0...1).contains($0) })
    }

    @Test func theNaturalSplinesOvershootIsGone() throws {
        let samples = ToneCurveTable.samples(of: try CopyLookReference.naturalSplineOvershoot())
        // From 0.3 to 0.6 the points go from 0.7 to 0.75, and so does the curve.
        for index in Int((0.3 * 4095).rounded(.up))...Int(0.6 * 4095) {
            #expect((0.7...0.75).contains(samples[index]), "sample \(index)")
        }
    }

    @Test func aFlatStretchStaysFlatAndAPeakIsNotOvershot() throws {
        let flat = try ToneCurve(points: [
            Point(input: 0, output: 0), Point(input: 0.25, output: 0.5), Point(input: 0.75, output: 0.5), Point(input: 1, output: 1),
        ])
        let flatSamples = ToneCurveTable.samples(of: flat)
        for index in Int((0.25 * 4095).rounded(.up))...Int(0.75 * 4095) { #expect(flatSamples[index] == 0.5) }
        // A curve that falls is allowed; its peak stays at the point's own output.
        let peaked = try ToneCurve(points: [
            Point(input: 0, output: 0), Point(input: 0.5, output: 0.8), Point(input: 0.7, output: 0.3), Point(input: 1, output: 1),
        ])
        let peakedSamples = ToneCurveTable.samples(of: peaked)
        let peak = try #require(peakedSamples[...Int(0.7 * 4095)].max())
        #expect(peak <= 0.8 && peak > 0.8 - 1e-3)
        let dip = try #require(peakedSamples[Int(0.7 * 4095)...].min())
        #expect(dip >= 0.3 && dip < 0.3 + 1e-3)
    }

    @Test func theCurvesDataIsThreeEqualLittleEndianFloatsASample() throws {
        let curve = try CopyLookReference.fivePoints()
        let data = ToneCurveTable.curvesData(for: curve)
        #expect(data.count == 4096 * 12)
        let floats = stride(from: 0, to: data.count, by: 4).map { offset in
            Float(bitPattern: data[offset..<offset + 4].reversed().reduce(0) { $0 << 8 | UInt32($1) })
        }
        let samples = ToneCurveTable.samples(of: curve)
        for index in [0, 1, 1024, 2048, 4095] {
            #expect(floats[index * 3] == Float(samples[index]))
            #expect(floats[index * 3 + 1] == floats[index * 3] && floats[index * 3 + 2] == floats[index * 3])
        }
    }
}

/// The look through Core Image, as the developer renders it.
extension ImageIOTests {
    struct CopyLookFilterTests {
        typealias Reference = CopyLookReference

        /// The largest difference allowed between Core Image's output and the reference, from 0
        /// to 1: half of one 10-bit step, the HEIF copy's depth. The filters sample their tables
        /// with a small error of their own (measured: about 1/4,096 with an identity curve).
        static let tolerance: Float = 1.0 / 2046

        /// The largest difference allowed for a color table's output: 1/400. Core Image's cube
        /// keeps its outputs to about 8 bits (measured on the iOS 27.3 Simulator and macOS 27.3:
        /// outputs are whole multiples of 1/255 for tables of size 4 or more, up to 0.00196 off at
        /// size 17), so a table can't be held to the curve's tolerance.
        static let tableTolerance: Float = 1.0 / 400

        @Test(arguments: [1, 2, 3])
        func curvesMatchTheReference(curveIndex: Int) throws {
            let curve = try [
                Reference.twoPoints(), Reference.fivePoints(), Reference.sixtyFourPoints(), Reference.naturalSplineOvershoot(),
            ][curveIndex]
            let ramp = Reference.ramp(4096)
            let look = CopyLook(toneCurve: curve, colorTable: nil, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
            let output = Reference.colors(
                of: CopyLookFilter.applying(look, to: Reference.image(ramp, in: Reference.linearDisplayP3)), count: ramp.count,
                in: Reference.linearDisplayP3)
            var largest: Float = 0
            for (input, result) in zip(ramp, output) {
                let expected = Float(Reference.value(of: curve, at: Double(input.x)))
                largest = max(largest, abs(result.x - expected), abs(result.y - expected), abs(result.z - expected))
            }
            #expect(largest <= Self.tolerance, "largest difference \(largest)")
        }

        @Test(arguments: [1, 2, 3])
        func monotonicCurvesStayMonotonicInTheOutput(curveIndex: Int) throws {
            let curve = try [
                Reference.twoPoints(), Reference.fivePoints(), Reference.sixtyFourPoints(), Reference.naturalSplineOvershoot(),
            ][curveIndex]
            let ramp = Reference.ramp(4096)
            let look = CopyLook(toneCurve: curve, colorTable: nil, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
            let output = Reference.colors(
                of: CopyLookFilter.applying(look, to: Reference.image(ramp, in: Reference.linearDisplayP3)), count: ramp.count,
                in: Reference.linearDisplayP3)
            for index in 1..<output.count { #expect(output[index].x >= output[index - 1].x, "pixel \(index)") }
        }

        /// With two points the curve is the identity, which isn't run: the copy is the same, byte
        /// for byte, as with no look.
        @Test func theIdentityCurveLeavesTheImageUnchanged() throws {
            let image = try Reference.gradientImage()
            let none = try Reference.bytes(image, look: .none)
            for curve in [try Reference.twoPoints(), try ToneCurve(points: (0..<64).map { .init(input: Double($0) / 63, output: Double($0) / 63) })] {
                let look = CopyLook(toneCurve: curve, colorTable: nil, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
                #expect(try Reference.bytes(image, look: look) == none)
            }
        }

        /// With neither a curve nor a table, the image is rendered exactly as the developer
        /// rendered it before looks existed: the same call, the same bytes.
        @Test func neutralIsUnchangedByteForByte() throws {
            let image = try Reference.gradientImage()
            let before = try #require(
                CIContext().createCGImage(image, from: image.extent, format: .RGBA16, colorSpace: Reference.displayP3))
            let beforeBytes = try #require(before.dataProvider?.data as Data?)
            #expect(try Reference.bytes(image, look: .none) == beforeBytes)
            #expect(CopyLookFilter.applying(.none, to: image) === image)
            // A profile name and size alone change nothing either.
            let profileOnly = CopyLook(
                toneCurve: nil, colorTable: nil, colorTableSpace: .displayP3, profileName: try ProfileName("Name"),
                dngLookTableSize: try DNGLookTableSize(hue: 90, saturation: 30, value: 32))
            #expect(try Reference.bytes(image, look: profileOnly) == beforeBytes)
        }

        /// A table's samples come back at its grid points, in Display P3 with the sRGB transfer
        /// function, within ``tableTolerance``.
        @Test func theTableIsAppliedInDisplayP3() throws {
            let size = 17
            let last = Float(size - 1)
            var entries: [ColorLookupTable.Color] = []
            var inputs: [SIMD3<Float>] = []
            for blue in 0..<size { for green in 0..<size { for red in 0..<size {
                let input = SIMD3(Float(red) / last, Float(green) / last, Float(blue) / last)
                inputs.append(input)
                // Each output component a different function of the input, so no two agree.
                entries.append(.init(red: input.z, green: input.x * input.x, blue: 1 - input.y))
            } } }
            let table = try ColorLookupTable(size: size, entries: entries)
            let look = CopyLook(toneCurve: nil, colorTable: table, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
            let output = Reference.colors(
                of: CopyLookFilter.applying(look, to: Reference.image(inputs, in: Reference.displayP3)), count: inputs.count,
                in: Reference.displayP3)
            var largest: Float = 0
            for (entry, result) in zip(entries, output) {
                largest = max(largest, abs(result.x - entry.red), abs(result.y - entry.green), abs(result.z - entry.blue))
            }
            #expect(largest <= Self.tableTolerance, "largest difference \(largest)")
        }

        /// A table applied in sRGB clips a Display P3 color outside sRGB (plan decision PS25):
        /// Display P3's pure red through an identity table comes back as sRGB's pure red,
        /// which is about (0.917, 0.200, 0.139) in Display P3. Applied in Display P3, it comes
        /// back unchanged. A color inside sRGB comes back unchanged either way.
        @Test func aTableInSRGBClipsColorsOutsideSRGB() throws {
            func largestDifference(_ first: SIMD3<Float>, _ second: SIMD3<Float>) -> Float {
                let difference = first - second
                return max(abs(difference.x), abs(difference.y), abs(difference.z))
            }
            let identity = try ColorLookupTable(
                size: 2,
                entries: (0..<8).map { .init(red: Float($0 & 1), green: Float(($0 >> 1) & 1), blue: Float(($0 >> 2) & 1)) })
            let inputs: [SIMD3<Float>] = [SIMD3(1, 0, 0), SIMD3(0.5, 0.5, 0.5)]
            func output(_ space: ColorTableSpace) -> [SIMD3<Float>] {
                let look = CopyLook(
                    toneCurve: nil, colorTable: identity, colorTableSpace: space, profileName: nil, dngLookTableSize: nil)
                return Reference.colors(
                    of: CopyLookFilter.applying(look, to: Reference.image(inputs, in: Reference.displayP3)),
                    count: inputs.count, in: Reference.displayP3)
            }
            let clipped = output(.sRGB)
            let sRGBRedInDisplayP3 = SIMD3<Float>(0.917, 0.200, 0.139)
            #expect(largestDifference(clipped[0], sRGBRedInDisplayP3) <= 0.01, "\(clipped[0])")
            #expect(largestDifference(clipped[1], inputs[1]) <= Self.tableTolerance)
            let kept = output(.displayP3)
            #expect(largestDifference(kept[0], inputs[0]) <= Self.tableTolerance, "\(kept[0])")
            #expect(CopyLookFilter.colorSpace(for: .sRGB)?.name == CGColorSpace.sRGB)
            #expect(CopyLookFilter.colorSpace(for: .displayP3)?.name == CGColorSpace.displayP3)
        }

        /// The curve comes first, then the table: the output is table(curve(x)), which here is
        /// far from curve(table(x)).
        @Test func theCurveComesBeforeTheTable() throws {
            let curve = try ToneCurve(points: [
                .init(input: 0, output: 0), .init(input: 0.1, output: 0.5), .init(input: 1, output: 1),
            ])
            let look = CopyLook(toneCurve: curve, colorTable: try Reference.halvingTable(), colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
            let grays: [Double] = [0.5, 0.7, 0.9]
            let inputs = grays.map { SIMD3(Float($0), Float($0), Float($0)) }
            let output = Reference.colors(
                of: CopyLookFilter.applying(look, to: Reference.image(inputs, in: Reference.displayP3)), count: inputs.count,
                in: Reference.displayP3)
            for (gray, result) in zip(grays, output) {
                // The curve works in linear light, the table on encoded values.
                let curveThenTable = Reference.encoded(Reference.value(of: curve, at: Reference.linear(gray))) / 2
                let tableThenCurve = Reference.encoded(Reference.value(of: curve, at: Reference.linear(gray / 2)))
                #expect(abs(Double(result.x) - curveThenTable) <= Double(Self.tolerance + Self.tableTolerance), "gray \(gray)")
                #expect(abs(tableThenCurve - curveThenTable) > 0.05, "gray \(gray)")
            }
        }
    }
}
