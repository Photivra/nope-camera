import Foundation
import Testing

@testable import NopeCore

/// The look inputs of decision 208 (issue #358): each rule with a passing and a failing case.
struct LookInputsTests {
    typealias Point = ToneCurve.Point

    /// A curve of `count` points from (0, 0) to (1, 1).
    func diagonal(_ count: Int) -> [Point] {
        (0..<count).map { Point(input: Double($0) / Double(count - 1), output: Double($0) / Double(count - 1)) }
    }

    @Test func aCurveKeepsItsPoints() throws {
        let points = [Point(input: 0, output: 0), Point(input: 0.5, output: 0.4), Point(input: 1, output: 1)]
        #expect(try ToneCurve(points: points).points == points)
        #expect(ToneCurve.pointCountRange == 2...64)
    }

    /// The DNG's `ProfileToneCurve` must start at (0, 0) and end at (1, 1); every curve does.
    @Test func theEndPointsAreFixed() throws {
        #expect(ToneCurve.blackPoint == Point(input: 0, output: 0))
        #expect(ToneCurve.whitePoint == Point(input: 1, output: 1))
        for points in [
            [Point(input: 0, output: 0.1), Point(input: 1, output: 1)],
            [Point(input: 0.1, output: 0), Point(input: 1, output: 1)],
            [Point(input: 0, output: 0), Point(input: 1, output: 0.9)],
            [Point(input: 0, output: 0), Point(input: 0.9, output: 1)],
            [Point(input: 0, output: 1), Point(input: 1, output: 0)],
        ] {
            #expect(throws: LookInputError.endPointsNotFixed) { try ToneCurve(points: points) }
        }
    }

    @Test func onlyTheDiagonalIsTheIdentity() throws {
        #expect(try ToneCurve(points: diagonal(2)).isIdentity)
        #expect(try ToneCurve(points: diagonal(64)).isIdentity)
        let bent = [Point(input: 0, output: 0), Point(input: 0.5, output: 0.6), Point(input: 1, output: 1)]
        #expect(try !ToneCurve(points: bent).isIdentity)
    }

    @Test func theNumberOfPointsIsBounded() throws {
        #expect(try ToneCurve(points: diagonal(2)).points.count == 2)
        #expect(try ToneCurve(points: diagonal(64)).points.count == 64)
        #expect(throws: LookInputError.tooFewPoints) { try ToneCurve(points: []) }
        #expect(throws: LookInputError.tooFewPoints) { try ToneCurve(points: [Point(input: 0, output: 0)]) }
        #expect(throws: LookInputError.tooManyPoints) { try ToneCurve(points: diagonal(65)) }
    }

    @Test func everyCoordinateIsFiniteAndFromZeroToOne() throws {
        #expect(try ToneCurve(points: [Point(input: 0, output: 0), Point(input: 1, output: 1)]).points.count == 2)
        for bad in [-0.01, 1.01, .nan, .infinity, -.infinity] {
            #expect(throws: LookInputError.pointOutOfRange(index: 1)) {
                try ToneCurve(points: [Point(input: 0, output: 0), Point(input: bad, output: 1)])
            }
            #expect(throws: LookInputError.pointOutOfRange(index: 0)) {
                try ToneCurve(points: [Point(input: 0, output: bad), Point(input: 1, output: 1)])
            }
        }
    }

    @Test func inputsIncreaseStrictly() {
        #expect(throws: LookInputError.inputsNotIncreasing(index: 2)) {
            try ToneCurve(points: [Point(input: 0, output: 0), Point(input: 0.5, output: 0.5), Point(input: 0.5, output: 1)])
        }
        #expect(throws: LookInputError.inputsNotIncreasing(index: 1)) {
            try ToneCurve(points: [Point(input: 0.6, output: 0), Point(input: 0.4, output: 1)])
        }
    }

    @Test func aNameIsUTF8WithATerminatingNul() throws {
        let name = try ProfileName("Café Noir")
        #expect(name.text == "Café Noir")
        #expect(name.dngBytes == Array("Café Noir".utf8) + [0])
        #expect(ProfileName.maximumByteCount == 255)
    }

    @Test func aNameHasALengthLimitInBytes() throws {
        #expect(try ProfileName(String(repeating: "a", count: 255)).text.utf8.count == 255)
        #expect(throws: LookInputError.nameTooLong) { try ProfileName(String(repeating: "a", count: 256)) }
        // 128 two-byte characters are 256 bytes.
        #expect(throws: LookInputError.nameTooLong) { try ProfileName(String(repeating: "é", count: 128)) }
        #expect(throws: LookInputError.emptyName) { try ProfileName("") }
    }

    @Test func aNameHasNoControlCharacters() throws {
        #expect(try ProfileName("Tab-free name 1").text == "Tab-free name 1")
        for bad in ["a\u{0}b", "a\tb", "a\nb", "a\u{7F}", "a\u{85}", "a\u{2028}b", "a\u{2029}b"] {
            #expect(throws: LookInputError.controlCharacterInName) { try ProfileName(bad) }
        }
    }

    @Test func aNameHasNoBidirectionalFormatting() throws {
        #expect(try ProfileName("שלום look").text == "שלום look")
        for code: UInt32 in [0x061C, 0x200E, 0x200F, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069] {
            let text = "a" + String(Character(try #require(Unicode.Scalar(code)))) + "b"
            #expect(throws: LookInputError.bidirectionalCharacterInName) { try ProfileName(text) }
        }
    }

    @Test func theLookTableSizeIsBoundedBeforeConversion() throws {
        let smallest = try DNGLookTableSize(hue: 1, saturation: 2, value: 1)
        #expect(smallest.dataByteCount == 24)
        let largest = try DNGLookTableSize(hue: 90, saturation: 30, value: 32)
        #expect(largest.dataByteCount == DNGLookTableSize.maximumDataByteCount)
        #expect(largest.dataByteCount == 1_036_800)
        #expect(largest.hue == 90 && largest.saturation == 30 && largest.value == 32)
        let outside = [(0, 2, 1), (91, 2, 1), (1, 1, 1), (1, 31, 1), (1, 2, 0), (1, 2, 33)]
        for (hue, saturation, value) in outside {
            #expect(throws: LookInputError.lookTableSizeOutOfRange) {
                try DNGLookTableSize(hue: hue, saturation: saturation, value: value)
            }
        }
    }
}
