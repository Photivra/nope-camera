import Testing

@testable import NopeCore

/// Which system bars each screen hides (issues #175, #176; `docs/design/release-1.1.md`, section
/// 30.2), and the top inset the camera keeps while the status bar is hidden.
struct SystemBarsRuleTests {
    /// One row of the design's table.
    struct Row: Sendable, CustomTestStringConvertible {
        let screen: SystemBarsRule.Screen
        let isCleanView: Bool
        let isNightMode: Bool
        let expected: SystemBarsRule.Bars

        var testDescription: String { "\(screen), clean view \(isCleanView), Night Mode \(isNightMode)" }
    }

    /// Every combination of screen, clean view and Night Mode, with what the table says.
    static let table: [Row] = [
        Row(screen: .camera, isCleanView: false, isNightMode: false, expected: bars(false, false, false)),
        Row(screen: .camera, isCleanView: true, isNightMode: false, expected: bars(true, true, false)),
        Row(screen: .camera, isCleanView: false, isNightMode: true, expected: bars(true, true, true)),
        Row(screen: .camera, isCleanView: true, isNightMode: true, expected: bars(true, true, true)),
        Row(screen: .viewer, isCleanView: false, isNightMode: false, expected: bars(false, false, false)),
        Row(screen: .viewer, isCleanView: true, isNightMode: false, expected: bars(false, false, false)),
        Row(screen: .viewer, isCleanView: false, isNightMode: true, expected: bars(true, true, true)),
        Row(screen: .viewer, isCleanView: true, isNightMode: true, expected: bars(true, true, true)),
        // Outside the rule: the status bar shows, the Home indicator hides in Night Mode (1.0.0).
        Row(screen: .cameraAccess, isCleanView: false, isNightMode: false, expected: bars(false, false, false)),
        Row(screen: .cameraAccess, isCleanView: true, isNightMode: false, expected: bars(false, false, false)),
        Row(screen: .cameraAccess, isCleanView: false, isNightMode: true, expected: bars(false, true, false)),
        Row(screen: .cameraAccess, isCleanView: true, isNightMode: true, expected: bars(false, true, false)),
    ]

    /// Shorthand for a ``SystemBarsRule/Bars``.
    static func bars(_ status: Bool, _ home: Bool, _ night: Bool) -> SystemBarsRule.Bars {
        SystemBarsRule.Bars(hidesStatusBar: status, hidesHomeIndicator: home, showsNightStatus: night)
    }

    @Test("Each combination of screen, clean view and Night Mode follows the table", arguments: table)
    func followsTheTable(row: Row) {
        #expect(SystemBarsRule.bars(on: row.screen, isCleanView: row.isCleanView, isNightMode: row.isNightMode) == row.expected)
    }

    @Test("The table covers every screen")
    func tableCoversEveryScreen() {
        for screen in SystemBarsRule.Screen.allCases {
            #expect(Self.table.filter { $0.screen == screen }.count == 4)
        }
    }

    @Test("The camera screen is the camera while it starts or is ready")
    func cameraStates() {
        #expect(SystemBarsRule.screen(for: .starting) == .camera)
        #expect(SystemBarsRule.screen(for: .ready(DeviceCapabilities(lenses: []))) == .camera)
    }

    @Test(
        "First run, camera access declined and no camera are outside the rule",
        arguments: [CameraState.needsPermission, .permissionDenied, .unavailable])
    func cameraAccessStates(state: CameraState) {
        #expect(SystemBarsRule.screen(for: state) == .cameraAccess)
    }

    // MARK: - The kept top inset

    /// An iPad Air 11-inch window, upright.
    static let upright = KeptTopInset.Size(width: 820, height: 1180)

    /// The same window, turned.
    static let turned = KeptTopInset.Size(width: 1180, height: 820)

    @Test("Nothing is added before the first measurement")
    func nothingBeforeMeasuring() {
        let kept = KeptTopInset()
        #expect(kept.windowSize == nil)
        #expect(!kept.knowsInsetWithStatusBar)
        #expect(kept.extraInset == 0)
    }

    @Test("A hidden bar that shrinks the safe area keeps the inset it had")
    func keepsTheInsetWithTheBar() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        #expect(kept.knowsInsetWithStatusBar)
        #expect(kept.extraInset == 0)
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        #expect(kept.keptInset == 24)
        #expect(kept.extraInset == 24)
        // The bar returns: nothing added.
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        #expect(kept.extraInset == 0)
    }

    @Test("A safe area that doesn't change when the bar hides adds nothing")
    func islandAddsNothing() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 62, isStatusBarHidden: false)
        kept.update(windowSize: Self.upright, inset: 62, isStatusBarHidden: true)
        #expect(kept.keptInset == 62)
        #expect(kept.extraInset == 0)
    }

    @Test("A larger inset than the remembered one is used as it is")
    func largerCurrentInset() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 20, isStatusBarHidden: false)
        kept.update(windowSize: Self.upright, inset: 30, isStatusBarHidden: true)
        #expect(kept.keptInset == 30)
        #expect(kept.extraInset == 0)
    }

    @Test("A measurement made before the bar is back doesn't lower the remembered inset")
    func rememberedInsetNeverDropsInOneWindow() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: false)
        #expect(kept.rememberedInset == 24)
        #expect(kept.extraInset == 24)
    }

    @Test("A window size not measured yet has no remembered inset")
    func rotationForgets() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        kept.update(windowSize: Self.turned, inset: 0, isStatusBarHidden: true)
        #expect(kept.windowSize == Self.turned)
        #expect(!kept.knowsInsetWithStatusBar)
        #expect(kept.extraInset == 0)
        // Measured again with the bar in the new size.
        kept.update(windowSize: Self.turned, inset: 24, isStatusBarHidden: false)
        kept.update(windowSize: Self.turned, inset: 0, isStatusBarHidden: true)
        #expect(kept.extraInset == 24)
    }

    @Test("Turning back to a measured size keeps the inset remembered for it")
    func turningBackRemembers() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        kept.update(windowSize: Self.turned, inset: 0, isStatusBarHidden: true)
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        #expect(kept.knowsInsetWithStatusBar)
        #expect(kept.extraInset == 24)
    }

    @Test("A new window size first seen with the bar hidden keeps an inset the bar didn't take")
    func islandInANewSizeIsKnownAtOnce() {
        var kept = KeptTopInset()
        kept.update(windowSize: KeptTopInset.Size(width: 402, height: 874), inset: 62, isStatusBarHidden: false)
        // The window changes size while the bar is hidden, and the island's inset is still there.
        kept.update(windowSize: KeptTopInset.Size(width: 874, height: 760), inset: 59, isStatusBarHidden: true)
        #expect(kept.knowsInsetWithStatusBar)
        #expect(kept.rememberedInset == 59)
        #expect(kept.extraInset == 0)
        // A larger inset seen later with the bar hidden is used, not remembered.
        kept.update(windowSize: KeptTopInset.Size(width: 874, height: 760), inset: 70, isStatusBarHidden: true)
        #expect(kept.rememberedInset == 59)
        #expect(kept.keptInset == 70)
    }

    @Test("A fraction of a point from layout is the same window size")
    func fractionIsTheSameSize() {
        var kept = KeptTopInset()
        kept.update(windowSize: KeptTopInset.Size(width: 402, height: 874), inset: 62, isStatusBarHidden: false)
        kept.update(windowSize: KeptTopInset.Size(width: 402.000_001, height: 873.999_999), inset: 62, isStatusBarHidden: true)
        #expect(kept.windowSize == KeptTopInset.Size(width: 402, height: 874))
        #expect(kept.knowsInsetWithStatusBar)
        #expect(kept.extraInset == 0)
    }
}
