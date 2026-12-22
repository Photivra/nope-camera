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
}
