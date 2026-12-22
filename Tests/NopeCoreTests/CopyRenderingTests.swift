import Testing

@testable import NopeCore

/// One copy's rendering (decisions PS23 and PS24).
struct CopyRenderingTests {
    @Test func theAmountIsKeptFromZeroToOne() {
        #expect(CopyRendering(toneCurveAmount: 0.5, look: .none).toneCurveAmount == 0.5)
        #expect(CopyRendering(toneCurveAmount: -1, look: .none).toneCurveAmount == 0)
        #expect(CopyRendering(toneCurveAmount: 2, look: .none).toneCurveAmount == 1)
        #expect(CopyRendering(toneCurveAmount: .nan, look: .none).toneCurveAmount == 0)
        var rendering = CopyRendering.neutral
        rendering.toneCurveAmount = 3
        #expect(rendering.toneCurveAmount == 1)
        rendering.toneCurveAmount = 0.75
        #expect(rendering.toneCurveAmount == 0.75)
    }

    /// A plain copy's rendering is the app's amount and look (decision 211, question 2 (a)).
    @Test(arguments: [0.0, 0.5, 1])
    func theAppsOptionsGiveThePlainRendering(amount: Double) throws {
        let table = try ColorLookupTable(size: 2, entries: (0..<8).map { _ in ColorLookupTable.Color(red: 0, green: 0, blue: 0) })
        let look = CopyLook(toneCurve: nil, colorTable: table, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
        var options = DevelopmentOptions.neutral
        options.toneCurveAmount = amount
        options.look = look
        #expect(CopyRendering(options) == CopyRendering(toneCurveAmount: amount, look: look))
        #expect(CopyRendering(DevelopmentOptions.neutral) == .neutral)
    }

    @Test func neutralHasNoCurveAndNoLook() {
        #expect(CopyRendering.neutral.toneCurveAmount == 0)
        #expect(CopyRendering.neutral.look == .none)
    }
}
