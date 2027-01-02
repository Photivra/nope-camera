import Testing

@testable @_spi(NopeInternals) import NopeCore

/// When something that failed is replaced.
struct RenewableTests {
    @Test func aFailureReplacesTheOneInUse() {
        var renewable = Renewable("first", at: 10)
        #expect(renewable.value == "first" && renewable.number == 0)
        renewable.renew(afterFailureOf: 0, at: 11) { "second" }
        #expect(renewable.value == "second" && renewable.number == 1)
    }

    /// Failures that go on make one a second, counted from the last one made.
    @Test func oneThatIsTooNewStays() {
        var renewable = Renewable(0, at: 0)
        var made = 0
        for frame in 0...90 { renewable.renew(afterFailureOf: renewable.number, at: Double(frame) / 30) { made += 1; return made } }
        #expect(made == 3 && renewable.value == 3 && renewable.number == 3)
    }

    /// A late failure of one replaced since leaves the new one, however old that is.
    @Test func anOldFailureChangesNothing() {
        var renewable = Renewable("first", at: 0)
        renewable.renew(afterFailureOf: 0, at: 5) { "second" }
        renewable.renew(afterFailureOf: 0, at: 50) { "third" }
        #expect(renewable.value == "second" && renewable.number == 1)
    }

    /// Without another the one in use stays, and the next failure tries again at once.
    @Test func whatCannotBeMadeIsTriedAgain() {
        var renewable = Renewable("first", at: 0)
        renewable.renew(afterFailureOf: 0, at: 1) { nil }
        #expect(renewable.value == "first" && renewable.number == 0)
        renewable.renew(afterFailureOf: 0, at: 1.1) { "second" }
        #expect(renewable.value == "second")
    }
}
