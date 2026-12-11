import XCTest

/// UI tests for the picture's space (docs/design/BUILD-SPEC.md, 3.1, "One owner of the picture's
/// space"): nothing the camera draws over the picture lies on anything else, in every
/// arrangement, text size, direction and theme. An element that doesn't fit is removed and
/// comes back when there is room; it is never covered.
///
/// ``OverlapCheck`` compares every button, every element with an identifier and every labeled
/// container in one snapshot of the screen.
final class OverlapUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    override func tearDown() {
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    // MARK: Launches

    /// The launch arguments for right-to-left layout.
    private static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// The largest text size below the accessibility sizes.
    private static let extraLargeText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    /// The largest accessibility text size.
    private static let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// Switches the named overlays on.
    private static func overlays(_ names: [String]) -> [String] {
        names.flatMap { ["-NopeSettings.overlays.\($0)", "YES"] }
    }

    /// Every overlay with false color.
    private static let everyOverlayWithFalseColor = overlays([
        "showsGrid", "showsLevel", "showsFocusPeaking", "showsHistogram", "showsLiveReadout", "showsZebras", "showsFalseColor",
    ])

    /// Every overlay with zebras (false color off, so zebras show).
    private static let everyOverlayWithZebras = overlays([
        "showsGrid", "showsLevel", "showsFocusPeaking", "showsHistogram", "showsLiveReadout", "showsZebras",
    ])

    /// The histogram, the readout and false color.
    private static let someAids = overlays(["showsHistogram", "showsLiveReadout", "showsFalseColor"])

    /// Status that adds pills and warnings: the flash on, a fast shutter and Battery Low.
    private static let busyStatus = [
        "-NopeSettings.flashMode", "on", "-NopeSettings.fastShutter", "freezeMotion", "-NopeSimulatedDeviceStatus", "lowBattery",
    ]

    /// Manual controls on.
    private static let manual = ["-NopeSimulatedCamera", "manual", "-NopeSettings.showsManualControls", "YES"]

    /// Whether the tests run on an iPad.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Launches the app turned to an orientation, and waits for the shutter.
    @MainActor
    private func launch(_ arguments: [String], orientation: UIDeviceOrientation = .portrait) -> XCUIApplication {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = orientation
        app.launchArguments = arguments
        app.launchAfterThePreviousRunExits()
        XCUIDevice.shared.orientation = orientation
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
        // The live analysis's first frames, and the turn.
        Thread.sleep(forTimeInterval: 2.5)
        return app
    }

    /// Taps the element with this identifier or label, and lets the screen settle.
    @MainActor
    @discardableResult
    private func tap(_ app: XCUIApplication, _ name: String) -> Bool {
        // A button first: a dial's header and slider carry the same name as its readout tile.
        let button = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", name, name)).firstMatch
        let element = button.exists ? button : overlapElement(app, name)
        guard element.appears(timeout: 2) else { return false }
        if element.isHittable { element.tap() } else { element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        Thread.sleep(forTimeInterval: 0.8)
        return true
    }

    /// The frame of the element with this identifier or label, or `nil` when there is none.
    @MainActor
    private func frame(_ app: XCUIApplication, _ name: String) -> CGRect? {
        let element = overlapElement(app, name)
        return element.exists ? element.frame : nil
    }

    /// Asserts that two frames don't intersect by more than the check's tolerance.
    private func assertApart(_ first: CGRect?, _ second: CGRect?, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let first, let second else { return }
        let overlap = first.intersection(second)
        let intersects = !overlap.isNull && overlap.width > OverlapCheck.tolerance && overlap.height > OverlapCheck.tolerance
        XCTAssertFalse(intersects, "\(message): \(first) and \(second)", file: file, line: line)
    }

    // MARK: Targeted

    /// The reported case (an iPad Air (5th generation), 2026-12-09): with false color on, the
    /// legend and the format status don't intersect, with RAW and with the Processed marker, in
    /// both directions; the same with Battery Low and the failure banner.
    @MainActor
    func testTheFormatStatusNeverLiesOnTheLegend() {
        for direction in [[], Self.rightToLeft] {
            for (scenario, chip) in [("manual", "FormatStatus.raw"), ("noRAW", "FormatStatus.processedMarker")] {
                let app = launch(["-NopeSimulatedCamera", scenario] + Self.someAids + direction)
                XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5))
                XCTAssertTrue(overlapElement(app, chip).exists, "\(chip) is shown")
                assertApart(frame(app, "falseColorLegend"), frame(app, chip), "\(scenario) \(direction): legend and \(chip)")
            }
            let app = launch(["-NopeSimulatedCamera", "captureFails"] + Self.someAids + Self.busyStatus + direction)
            tap(app, "Take Photo")
            Thread.sleep(forTimeInterval: 2)
            let legend = frame(app, "falseColorLegend")
            assertApart(legend, frame(app, "warningChip.battery"), "\(direction): legend and Battery Low")
            assertApart(legend, frame(app, "FormatStatus.raw"), "\(direction): legend and RAW with the banner")
            assertNoOverlaps(app, "failure banner \(direction)")
        }
    }

    /// The pills and the readout don't intersect; with Q open in landscape no pill lies under
    /// its panel (and none is left in the accessibility tree there).
    @MainActor
    func testPillsStayClearOfTheReadoutAndOfQ() {
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            let app = launch(["-NopeSimulatedCamera", "aids"] + Self.someAids + ["-NopeSimulatedDeviceStatus", "lowBattery"], orientation: orientation)
            tap(app, "quickMenuButton")
            for item in ["quick.light", "quick.closeUp", "quick.magnifier", "quick.compare"] { tap(app, item) }
            Thread.sleep(forTimeInterval: 1)
            if let panel = frame(app, "quickMenu") {
                let pills = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'statePill.'"))
                for pill in pills.allElementsBoundByIndex where pill.exists {
                    assertApart(panel, pill.frame, "\(orientation.rawValue): pill \(pill.identifier) under Q's panel")
                }
            }
            assertNoOverlaps(app, "Q open with pills \(orientation.rawValue)")
            tap(app, "quickMenuButton")
            Thread.sleep(forTimeInterval: 1)
            assertNoOverlaps(app, "pills \(orientation.rawValue)")
            let readout = frame(app, "liveReadout")
            let pills = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'statePill.'"))
            for pill in pills.allElementsBoundByIndex where pill.exists {
                assertApart(readout, pill.frame, "\(orientation.rawValue): readout and pill \(pill.identifier)")
            }
        }
    }

    /// On a 375-point iPhone in portrait with the manual controls on, an aid that doesn't fit is
    /// removed, not covered, and comes back when there is room again: the readout alone shows
    /// until the White Balance dial needs its room; with every aid and false color, the legend
    /// shows and the readout, which never fits beside it in 359 points, is removed from the start;
    /// with a dial open the legend goes too, and it comes back when the dial closes.
    @MainActor
    func testAnAidThatDoesNotFitIsRemovedAndComesBack() throws {
        var app = launch(Self.manual + Self.overlays(["showsLiveReadout"]) + Self.busyStatus)
        try XCTSkipUnless(!isPad && app.windows.firstMatch.frame.width <= 380, "a 375-point iPhone")
        XCTAssertTrue(overlapElement(app, "liveReadout").appears(timeout: 5), "the readout is shown with no dial open")
        XCTAssertTrue(tap(app, "White Balance"))
        XCTAssertFalse(overlapElement(app, "liveReadout").exists, "the readout is removed while the dial needs the room")
        assertNoOverlaps(app, "White Balance dial, readout")
        XCTAssertTrue(tap(app, "White Balance"))
        XCTAssertTrue(overlapElement(app, "liveReadout").appears(timeout: 5), "the readout comes back")
        assertNoOverlaps(app, "dial closed, readout")

        app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus)
        XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5), "the legend is shown")
        XCTAssertFalse(overlapElement(app, "liveReadout").exists, "the readout doesn't fit beside the legend")
        assertNoOverlaps(app, "every aid, false color")
        XCTAssertTrue(tap(app, "White Balance"))
        assertNoOverlaps(app, "White Balance dial, false color")
        XCTAssertTrue(tap(app, "White Balance"))
        XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5), "the legend comes back")
    }

    /// Sideways on an iPhone no aid lies on the lens row or the drive strip.
    @MainActor
    func testAidsStayClearOfTheRowsSideways() throws {
        try XCTSkipIf(isPad, "the iPhone turns its content upright")
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            let app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus, orientation: orientation)
            let rows = [frame(app, "driveStrip")] + app.buttons.matching(NSPredicate(format: "label ENDSWITH '×'")).allElementsBoundByIndex.map { $0.frame }
            for aid in ["histogram", "liveReadout", "falseColorLegend", "zebraLine"] {
                for row in rows { assertApart(frame(app, aid), row, "\(orientation.rawValue): \(aid) and the rows") }
            }
            assertNoOverlaps(app, "sideways \(orientation.rawValue)")
        }
    }

    /// On a 375-point iPhone at the largest text size below the accessibility sizes, with the
    /// White Balance dial and the Timer card open, the format status stays below the status bar
    /// and the shutter on screen.
    @MainActor
    func testADialAndACardKeepTheShutterOnScreen() throws {
        let app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus + Self.extraLargeText)
        try XCTSkipUnless(!isPad && app.windows.firstMatch.frame.width <= 380, "a 375-point iPhone")
        XCTAssertTrue(tap(app, "White Balance"))
        XCTAssertTrue(tap(app, "Timer"))
        Thread.sleep(forTimeInterval: 1)
        let window = app.windows.firstMatch.frame
        let chip = try XCTUnwrap(frame(app, "FormatStatus.raw"))
        // The status bar of a 4.7-inch iPhone is 20 points tall.
        XCTAssertGreaterThanOrEqual(chip.minY, window.minY + 20 - OverlapCheck.tolerance, "the format status is below the status bar")
        XCTAssertLessThanOrEqual(app.buttons["Take Photo"].frame.maxY, window.maxY, "the shutter is on screen")
        assertNoOverlaps(app, "dial and Timer card at XXXL")
    }

    // MARK: Matrix

    /// One way the screen is set up for the matrix.
    private struct Configuration {
        let name: String
        let arguments: [String]
        let orientation: UIDeviceOrientation
        /// Whether every step runs, or only the base, a dial, Q and the banner.
        let isFull: Bool
    }

    /// Default portrait, every step.
    @MainActor
    func testMatrixPortrait() {
        runMatrix(Configuration(name: "portrait", arguments: [], orientation: .portrait, isFull: true))
    }

    /// Landscape, every step.
    @MainActor
    func testMatrixLandscapeLeft() {
        runMatrix(Configuration(name: "landscapeLeft", arguments: [], orientation: .landscapeLeft, isFull: true))
    }

    /// The other landscape.
    @MainActor
    func testMatrixLandscapeRight() {
        runMatrix(Configuration(name: "landscapeRight", arguments: [], orientation: .landscapeRight, isFull: false))
    }

    /// Right to left.
    @MainActor
    func testMatrixRightToLeft() {
        runMatrix(Configuration(name: "rightToLeft", arguments: Self.rightToLeft, orientation: .portrait, isFull: false))
    }

    /// The largest text size below the accessibility sizes.
    @MainActor
    func testMatrixExtraLargeText() {
        runMatrix(Configuration(name: "XXXL", arguments: Self.extraLargeText, orientation: .portrait, isFull: false))
    }

    /// The largest accessibility text size (the scrolling layout).
    @MainActor
    func testMatrixLargestText() {
        runMatrix(Configuration(name: "largest", arguments: Self.largestText, orientation: .portrait, isFull: false))
    }

    /// Night Mode.
    @MainActor
    func testMatrixNightMode() {
        runMatrix(Configuration(name: "night", arguments: ["-NopeSettings.isNightModeOn", "YES"], orientation: .portrait, isFull: false))
    }

    /// The White theme.
    @MainActor
    func testMatrixWhiteTheme() {
        runMatrix(Configuration(name: "white", arguments: ["-NopeSettings.appearance", "white"], orientation: .portrait, isFull: false))
    }

    /// The Purple and Yellow theme.
    @MainActor
    func testMatrixPurpleAndYellowTheme() {
        runMatrix(Configuration(
            name: "purpleAndYellow", arguments: ["-NopeSettings.appearance", "purpleAndYellow"], orientation: .portrait, isFull: false))
    }

    /// Checks the screen, and that the Processed marker and the warning chips the launch shows are
    /// there (status and notices are never removed).
    @MainActor
    private func check(_ app: XCUIApplication, _ state: String, expects: [String]) {
        assertNoOverlaps(app, state)
        for name in expects {
            XCTAssertTrue(overlapElement(app, name).exists, "\(state): \(name) is shown")
        }
    }

    /// Walks the camera through the launches and steps of the matrix in one configuration,
    /// checking after each step.
    @MainActor
    private func runMatrix(_ configuration: Configuration) {
        let name = configuration.name
        let extra = configuration.arguments
        let orientation = configuration.orientation
        let manualLaunches: [(String, [String])] = [
            ("false color", Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus),
            ("zebras", Self.manual + Self.everyOverlayWithZebras + Self.busyStatus),
        ]
        for (launchName, arguments) in configuration.isFull ? manualLaunches : Array(manualLaunches.prefix(1)) {
            let app = launch(arguments + extra, orientation: orientation)
            let expects = ["warningChip.battery"]
            let prefix = "\(name) \(launchName)"
            check(app, "\(prefix) base", expects: expects)
            let dials = configuration.isFull ? ["Exposure", "ISO", "Shutter", "Aperture", "Focus", "White Balance"] : ["ISO"]
            for dial in dials {
                let button = app.buttons.matching(NSPredicate(format: "label == %@", dial)).firstMatch
                guard button.exists, button.isEnabled else { continue }
                if button.isHittable { button.tap() } else { continue }
                Thread.sleep(forTimeInterval: 0.8)
                check(app, "\(prefix) \(dial) dial", expects: expects)
                if button.exists, button.isHittable { button.tap() }
                Thread.sleep(forTimeInterval: 0.5)
            }
            if tap(app, "quickMenuButton") {
                check(app, "\(prefix) Q open", expects: [])
                tap(app, "quickMenuButton")
            }
            guard configuration.isFull else { continue }
            if tap(app, "White Balance") {
                if tap(app, "Timer") { check(app, "\(prefix) White Balance dial and Timer card", expects: expects) }
                tap(app, "White Balance")
            }
            // Each mode once from another: a tap on the selected mode opens its sheet.
            tap(app, "Single")
            for mode in ["Timer", "Burst", "Bracket", "Interval"] where tap(app, mode) {
                check(app, "\(prefix) \(mode) card", expects: expects)
            }
            tap(app, "Single")
            if tap(app, "Timer"), tap(app, "Take Photo") {
                Thread.sleep(forTimeInterval: 0.5)
                check(app, "\(prefix) countdown", expects: expects)
                Thread.sleep(forTimeInterval: 4)
            }
            tap(app, "Single")
            if tap(app, "quickMenuButton"), tap(app, "quick.hideControls") {
                Thread.sleep(forTimeInterval: 1)
                check(app, "\(prefix) clean view", expects: [])
            }
        }
        if configuration.isFull {
            // Lock near each corner, with every overlay. The simulated manual camera shows no
            // focus square or Lock after a press or a tap (probed on the iPhone 18 Pro Simulator,
            // iOS 27.2), so Lock is checked on the aids camera, which shows them.
            let app = launch(["-NopeSimulatedCamera", "aids"] + Self.everyOverlayWithFalseColor + Self.busyStatus + extra, orientation: orientation)
            // On iPad the top corners lie under the format and Battery Low chips, the legend and
            // the readout, which take the press themselves (a press at (0.1, 0.1) opened the
            // Battery Low chip's note; iPad Air 11-inch (M4) Simulator, iOS 27.2), so the upper
            // presses go halfway down there.
            let top = isPad ? 0.5 : 0.1
            for (x, y) in [(0.1, top), (0.9, top), (0.1, 0.85), (0.9, 0.85)] {
                app.otherElements["Viewfinder"].coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).press(forDuration: 1.2)
                Thread.sleep(forTimeInterval: 0.8)
                // The step checks Lock only if Lock is there.
                XCTAssertTrue(app.descendants(matching: .any)["focusLock"].exists, "\(name) Lock near (\(x), \(y)) didn't show")
                check(app, "\(name) Lock near (\(x), \(y))", expects: ["warningChip.battery"])
            }
        }
        // The Processed marker (a lens without RAW), with Q.
        let noRAW = launch(["-NopeSimulatedCamera", "noRAW"] + Self.someAids + Self.busyStatus + extra, orientation: orientation)
        check(noRAW, "\(name) noRAW base", expects: ["FormatStatus.processedMarker", "warningChip.battery"])
        if tap(noRAW, "quickMenuButton") { check(noRAW, "\(name) noRAW Q open", expects: []) }
        // The failure banner.
        let fails = launch(["-NopeSimulatedCamera", "captureFails"] + Self.someAids + Self.busyStatus + extra, orientation: orientation)
        if tap(fails, "Take Photo") {
            Thread.sleep(forTimeInterval: 2)
            check(fails, "\(name) failure banner", expects: ["warningChip.battery"])
        }
        guard configuration.isFull else { return }
        // Hints and cards of the other scenarios.
        for (scenario, extraArguments, wait) in [
            ("aids", [String](), 0.0), ("dimLight", [], 1.0), ("tooClose", [], 2.0), ("aids", ["-NopeSimulatedGuideCard"], 0.0),
        ] {
            let app = launch(["-NopeSimulatedCamera", scenario] + extraArguments + Self.someAids + Self.busyStatus + extra, orientation: orientation)
            Thread.sleep(forTimeInterval: wait)
            check(app, "\(name) \(scenario) \(extraArguments)", expects: ["warningChip.battery"])
        }
        // The pills, with Q open and closed, and the Exposure dial.
        let pills = launch(["-NopeSimulatedCamera", "aids"] + Self.someAids + ["-NopeSimulatedDeviceStatus", "lowBattery"] + extra, orientation: orientation)
        tap(pills, "quickMenuButton")
        for item in ["quick.light", "quick.closeUp", "quick.magnifier", "quick.compare"] { tap(pills, item) }
        check(pills, "\(name) pills Q open", expects: [])
        tap(pills, "quickMenuButton")
        check(pills, "\(name) pills", expects: ["warningChip.battery"])
        if tap(pills, "quickMenuButton"), tap(pills, "quick.exposure") {
            check(pills, "\(name) Exposure dial", expects: ["warningChip.battery"])
        }
    }
}
