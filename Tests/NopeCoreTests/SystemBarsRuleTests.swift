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

    @Test("A first inset of zero with the bar showing is not taken for the bar's")
    func firstZeroInsetSaysNothing() {
        // A 4.7-inch iPhone launched into clean view: iOS reports 0 before it draws the bar.
        let window = KeptTopInset.Size(width: 375, height: 667)
        let clean = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
        var kept = KeptTopInset()
        kept.update(windowSize: window, inset: 0, isStatusBarHidden: false)
        #expect(kept.windowSize == window)
        #expect(kept.rememberedInset == nil)
        #expect(kept.borrowableInsets.isEmpty)
        #expect(!kept.hidesStatusBar(clean))
        // The bar is drawn: its inset is the one kept when it hides.
        kept.update(windowSize: window, inset: 20, isStatusBarHidden: false)
        #expect(kept.hidesStatusBar(clean))
        kept.update(windowSize: window, inset: 0, isStatusBarHidden: true)
        #expect(kept.keptInset == 20)
        // A vertically compact window has no bar: its zero is remembered at once.
        var sideways = KeptTopInset()
        sideways.update(windowSize: KeptTopInset.Size(width: 667, height: 375), inset: 0, isStatusBarHidden: false, isCompactHeight: true)
        #expect(sideways.rememberedInset == 0)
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

    // MARK: - Night Mode borrows the inset (issue #176)

    @Test("Night Mode borrows the inset of the same height class in a size not measured yet")
    func nightModeBorrowsAfterATurn() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        // Turned with the bar hidden: the new size has no inset of its own.
        kept.update(windowSize: Self.turned, inset: 0, isStatusBarHidden: true)
        #expect(kept.rememberedInset == nil)
        // Clean view alone shows the bar to measure it, as before.
        #expect(!kept.knowsInsetWithStatusBar(borrowing: false))
        #expect(kept.insetWithStatusBar(borrowing: false) == nil)
        #expect(kept.extraInset(borrowing: false) == 0)
        // Night Mode keeps the bar hidden and keeps the upright inset.
        #expect(kept.knowsInsetWithStatusBar(borrowing: true))
        #expect(kept.insetWithStatusBar(borrowing: true) == 24)
        #expect(kept.keptInset(borrowing: true) == 24)
        #expect(kept.extraInset(borrowing: true) == 24)
    }

    @Test("A borrowed inset is replaced by the first measurement with the bar in that size")
    func borrowedInsetIsNotRemembered() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        kept.update(windowSize: Self.turned, inset: 0, isStatusBarHidden: true)
        #expect(kept.insetWithStatusBar(borrowing: true) == 24)
        // Night Mode off: the bar shows in the turned size and measures 20.
        kept.update(windowSize: Self.turned, inset: 20, isStatusBarHidden: false)
        #expect(kept.rememberedInset == 20)
        #expect(kept.insetWithStatusBar(borrowing: true) == 20)
        // Back upright, the upright size keeps its own.
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        #expect(kept.insetWithStatusBar(borrowing: true) == 24)
    }

    @Test("A vertically compact window doesn't borrow from a regular one")
    func heightClassesAreKeptApart() {
        var kept = KeptTopInset()
        kept.update(windowSize: KeptTopInset.Size(width: 375, height: 667), inset: 20, isStatusBarHidden: false)
        #expect(!kept.isCompactHeight)
        kept.update(windowSize: KeptTopInset.Size(width: 667, height: 375), inset: 0, isStatusBarHidden: true, isCompactHeight: true)
        #expect(kept.isCompactHeight)
        #expect(!kept.knowsInsetWithStatusBar(borrowing: true))
        #expect(kept.keptInset(borrowing: true) == 0)
        // Measured sideways (iOS shows no bar there): the compact class has its own.
        kept.update(windowSize: KeptTopInset.Size(width: 667, height: 375), inset: 0, isStatusBarHidden: false, isCompactHeight: true)
        kept.update(windowSize: KeptTopInset.Size(width: 640, height: 360), inset: 0, isStatusBarHidden: true, isCompactHeight: true)
        #expect(kept.insetWithStatusBar(borrowing: true) == 0)
        #expect(kept.extraInset(borrowing: true) == 0)
    }

    @Test("A vertically compact window keeps no inset, even one measured during a turn")
    func compactHeightKeepsNothing() {
        var kept = KeptTopInset()
        let sideways = KeptTopInset.Size(width: 874, height: 402)
        // Measured during the turn, with the upright inset still in place.
        kept.update(windowSize: sideways, inset: 62, isStatusBarHidden: false, isCompactHeight: true)
        kept.update(windowSize: sideways, inset: 44, isStatusBarHidden: false, isCompactHeight: true)
        #expect(kept.rememberedInset == 62)
        #expect(kept.keptInset(borrowing: false) == 44)
        #expect(kept.extraInset(borrowing: false) == 0)
        #expect(kept.extraInset(borrowing: true) == 0)
        // The same measurements in a regular window keep the larger inset, as before.
        kept.update(windowSize: sideways, inset: 44, isStatusBarHidden: false, isCompactHeight: false)
        #expect(kept.extraInset == 18)
    }

    @Test("Nothing is borrowed before the first measurement with the bar")
    func nothingToBorrowAtFirst() {
        var kept = KeptTopInset()
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        #expect(!kept.knowsInsetWithStatusBar(borrowing: true))
        #expect(kept.extraInset(borrowing: true) == 0)
    }

    @Test("A screen opened later borrows what another screen measured, and only in Night Mode")
    func aLaterScreenBorrows() {
        let night = SystemBarsRule.bars(on: .viewer, isCleanView: false, isNightMode: true)
        let clean = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
        var camera = KeptTopInset()
        #expect(camera.borrowableInsets.isEmpty)
        camera.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        #expect(camera.borrowableInsets == [false: 24])
        // The viewer opens over the camera with the bar hidden: its first layout.
        var viewer = KeptTopInset(borrowableInsets: camera.borrowableInsets)
        #expect(viewer.rememberedInset == nil)
        #expect(viewer.hidesStatusBar(night))
        #expect(!viewer.hidesStatusBar(clean))
        // Nothing is added before the viewer's window is measured.
        #expect(viewer.keptInset(borrowing: true) == 0)
        #expect(viewer.extraInset(borrowing: true) == 0)
        viewer.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        #expect(viewer.hidesStatusBar(night))
        #expect(viewer.keptInset(borrowing: true) == 24)
        #expect(viewer.extraInset(borrowing: true) == 24)
        #expect(viewer.extraInset(borrowing: false) == 0)
        #expect(viewer.borrowableInsets == camera.borrowableInsets)
    }

    @Test("After a turn, Night Mode keeps the bar hidden and clean view alone shows it to measure")
    func hidesStatusBarAfterATurn() {
        let night = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: true)
        let clean = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
        let plain = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: false)
        #expect(KeptTopInset.borrows(for: night))
        #expect(!KeptTopInset.borrows(for: clean))
        var kept = KeptTopInset()
        // The first layout after the start: nothing is known, so the bar shows to measure it.
        kept.update(windowSize: Self.upright, inset: 0, isStatusBarHidden: true)
        #expect(!kept.hidesStatusBar(night))
        kept.update(windowSize: Self.upright, inset: 24, isStatusBarHidden: false)
        #expect(kept.hidesStatusBar(night))
        #expect(kept.hidesStatusBar(clean))
        #expect(!kept.hidesStatusBar(plain))
        // Turned to a size not measured yet.
        kept.update(windowSize: Self.turned, inset: 0, isStatusBarHidden: true)
        #expect(kept.hidesStatusBar(night))
        #expect(!kept.hidesStatusBar(clean))
        #expect(!kept.hidesStatusBar(plain))
    }

    @Test("A bar beside the content hides at once: its top inset of zero is no measurement still to come")
    func aBarBesideTheContentHidesAtOnce() {
        // The closed iPhone Duo, which the app marks as a window without a bar above the content.
        let window = KeptTopInset.Size(width: 466, height: 678)
        let clean = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
        let night = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: true)
        var kept = KeptTopInset()
        kept.update(windowSize: window, inset: 0, isStatusBarHidden: false, isCompactHeight: true)
        #expect(kept.hidesStatusBar(clean))
        #expect(kept.hidesStatusBar(night))
        kept.update(windowSize: window, inset: 0, isStatusBarHidden: true, isCompactHeight: true)
        #expect(kept.hidesStatusBar(clean))
        #expect(kept.keptInset(borrowing: true) == 0)
        // Not marked, as before the app knew the closed iPhone Duo, the bar never hid.
        var unmarked = KeptTopInset()
        unmarked.update(windowSize: window, inset: 0, isStatusBarHidden: false)
        #expect(!unmarked.hidesStatusBar(clean))
        #expect(!unmarked.hidesStatusBar(night))
    }

    @Test("In a vertically compact window the bar hides at once and an upright inset adds nothing")
    func compactHeightHidesTheBarAtOnce() {
        let night = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: true)
        let clean = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
        let plain = SystemBarsRule.bars(on: .camera, isCleanView: false, isNightMode: false)
        let duoUpright = KeptTopInset.Size(width: 669, height: 951)
        let duoSideways = KeptTopInset.Size(width: 951, height: 669)
        var kept = KeptTopInset()
        kept.update(windowSize: duoUpright, inset: 82, isStatusBarHidden: false)
        // Turning: the new size is measured once with the upright inset, then with its own.
        kept.update(windowSize: duoSideways, inset: 82, isStatusBarHidden: false, isCompactHeight: true)
        kept.update(windowSize: duoSideways, inset: 0, isStatusBarHidden: false, isCompactHeight: true)
        #expect(kept.keptInset == 0)
        #expect(kept.extraInset == 0)
        // The same turn in Night Mode, with nothing measured in a compact window.
        var turned = KeptTopInset()
        turned.update(windowSize: duoUpright, inset: 82, isStatusBarHidden: false)
        turned.update(windowSize: duoSideways, inset: 0, isStatusBarHidden: true, isCompactHeight: true)
        #expect(!turned.knowsInsetWithStatusBar(borrowing: true))
        #expect(turned.hidesStatusBar(night))
        #expect(turned.hidesStatusBar(clean))
        #expect(!turned.hidesStatusBar(plain))
        #expect(turned.extraInset(borrowing: true) == 0)
    }
}
