import Testing

@testable import NopeUI

/// How the watch's last-result chip decides whether its words are whole
/// (`App/NopeUI/Logic/ChipFit.swift`; issue #316): measuring until every width is measured for
/// the words shown, whole when some option fits the width the drawn words take, cut when none does.
struct ChipFitTests {
    /// The just-now chip's options: "Just now", or "now" where it doesn't fit.
    static let options = ["Just now", "now"]

    /// Each option's width on one line, in points, as measured on the Apple Watch Series 12
    /// (46 mm) Simulator.
    static let needed: [String: Double] = ["Just now": 61.5, "now": 28.5]

    @Test("Measuring before the width taken is measured")
    func measuringWithoutTheWidthTaken() {
        #expect(ChipFit(options: Self.options, needed: Self.needed, given: nil) == .measuring)
    }

    @Test("Measuring when the width taken was measured for other words")
    func measuringForStaleWords() {
        let given = ChipSpace(options: ["1 min ago"], width: 61.5)
        #expect(ChipFit(options: Self.options, needed: Self.needed, given: given) == .measuring)
    }

    @Test("Measuring while an option's width is missing")
    func measuringWithAMissingWidth() {
        let given = ChipSpace(options: Self.options, width: 61.5)
        #expect(ChipFit(options: Self.options, needed: ["Just now": 61.5], given: given) == .measuring)
    }

    @Test("Whole when the first option fits")
    func wholeWhenTheFirstFits() {
        let given = ChipSpace(options: Self.options, width: 61.5)
        #expect(ChipFit(options: Self.options, needed: Self.needed, given: given) == .whole)
    }

    @Test("Whole when only the last option fits")
    func wholeWhenOnlyTheLastFits() {
        let given = ChipSpace(options: Self.options, width: 28.5)
        #expect(ChipFit(options: Self.options, needed: Self.needed, given: given) == .whole)
    }

    @Test("Whole at exactly half a point over, cut just beyond")
    func theTolerance() {
        let options = ["now"]
        let atTheEdge = ChipSpace(options: options, width: 28.0)
        let beyond = ChipSpace(options: options, width: 27.9)
        #expect(ChipFit(options: options, needed: ["now": 28.5], given: atTheEdge) == .whole)
        #expect(ChipFit(options: options, needed: ["now": 28.5], given: beyond) == .cut)
    }

    @Test("Cut when no option fits")
    func cutWhenNoneFits() {
        let given = ChipSpace(options: Self.options, width: 3.5)
        #expect(ChipFit(options: Self.options, needed: Self.needed, given: given) == .cut)
    }

    @Test("The raw values the watch UI tests read")
    func rawValues() {
        #expect(ChipFit.whole.rawValue == "whole")
        #expect(ChipFit.measuring.rawValue == "measuring")
        #expect(ChipFit.cut.rawValue == "cut")
    }
}
