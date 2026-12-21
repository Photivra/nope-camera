import XCTest

/// The manual readout row holds still (docs/design/release-1.1-final.md, section 2A; issue 229):
/// with every control on A and the simulated light stepping through short and long values
/// (`-NopeSimulatedLightSteps`), no readout's frame changes; nor when a control moves to manual
/// and back, nor when the lens changes; upright, sideways or in landscape, on iPhone and iPad, and
/// in Night Mode. Each state is audited for clipped text and contrast. At the largest text size
/// the list still replaces the row.
extension NopeAppUITests {
    /// Manual controls on, in changing light.
    private static let steppingLight = ["-NopeSettings.showsManualControls", "YES", "-NopeSimulatedLightSteps"]

    /// The readouts' VoiceOver names, in the row's order.
    private static let widthReadoutNames = ["Exposure Compensation", "ISO", "Shutter", "Aperture", "Focus", "White Balance"]

    /// How far a frame may move and still be the same: half a point of rounding.
    private static let frameTolerance: CGFloat = 0.5

    /// How many light steps a test watches: two rounds of short, middle, long and middle, at half
    /// a second each.
    private static let watchedSteps = 8

    /// The frames of the six readouts and the Manual Tools button, in order.
    @MainActor
    private func readoutRowFrames(_ app: XCUIApplication) -> [CGRect] {
        Self.widthReadoutNames.map { app.buttons[$0].firstMatch.frame } + [manualToolsButton(app).frame]
    }

    /// Fails when two sets of row frames differ by more than ``frameTolerance``: each tile's
    /// position along the row, its width and height, and its height above the row's first tile.
    /// The row as a whole may rise: the meter scale shows under it while ISO or the shutter is
    /// set by hand (release-1.1.md, 36.2), which design 2A leaves as it is.
    @MainActor
    private func assertSameFrames(
        _ first: [CGRect], _ second: [CGRect], _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(first.count, second.count, context, file: file, line: line)
        for (index, (before, after)) in zip(first, second).enumerated() {
            let name = index < Self.widthReadoutNames.count ? Self.widthReadoutNames[index] : "Manual Tools"
            let rowBefore = before.minY - first[0].minY
            let rowAfter = after.minY - second[0].minY
            let moved = [before.minX - after.minX, rowBefore - rowAfter, before.width - after.width, before.height - after.height]
            XCTAssertTrue(
                moved.allSatisfy { abs($0) <= Self.frameTolerance },
                "\(context): \(name) moved from \(before) to \(after)", file: file, line: line)
        }
    }

    /// The row's frames once they hold still for half a second, after a launch or a rotation has
    /// finished moving them; the frames read last after ten seconds otherwise.
    @MainActor
    private func settledRowFrames(_ app: XCUIApplication) -> [CGRect] {
        var last = readoutRowFrames(app)
        for _ in 0..<20 {
            // Fixed wait: the pause between two readings of a condition (the row holding still).
            Thread.sleep(forTimeInterval: 0.5)
            let now = readoutRowFrames(app)
            if now == last { return now }
            last = now
        }
        return last
    }

    /// Watches the row through ``watchedSteps`` light steps, and fails when a frame changes or
    /// when the values don't change (the light isn't stepping).
    @MainActor
    private func watchRowThroughLightSteps(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20), file: file, line: line)
        let first = settledRowFrames(app)
        var values = Set<String>()
        for _ in 0..<Self.watchedSteps {
            // Fixed wait: the row is watched as the light changes step by step, at each half second.
            Thread.sleep(forTimeInterval: 0.5)
            values.insert(iso.value as? String ?? "")
            assertSameFrames(first, readoutRowFrames(app), context, file: file, line: line)
        }
        // The light steps every half second through short, middle, long and middle values. Read
        // at a fixed pace, the row can be read in step with the light: when a pass of the loop
        // above takes a whole number of steps, every reading falls on the same step. In an iPhone
        // run (build 50777708348, ui-tests 2/9) all eight read the middle step ("Auto, 400"),
        // which comes every other step. So when the loop saw one value,
        // ISO is read again without a pause, at whatever moment each reading returns, until it
        // shows another value or five seconds pass.
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(5)
        while values.count < 2 && clock.now < deadline {
            values.insert(iso.value as? String ?? "")
        }
        XCTAssertGreaterThan(values.count, 1, "\(context): the light didn't step (ISO read \(values))", file: file, line: line)
    }

    /// Every control on A in changing light: no frame changes, upright on iPhone and in the
    /// iPad's window as it launches.
    @MainActor
    func testReadoutWidthsHoldInChangingLight() throws {
        let app = launch("manual", extraArguments: Self.steppingLight)
        watchRowThroughLightSteps(app, "upright, every control on A")
        try audit(app)
    }

    /// A control moved to manual and back, a dial opened and closed, and a change of lens: no
    /// frame changes.
    @MainActor
    func testReadoutWidthsHoldWhenAControlMovesAndTheLensChanges() throws {
        let app = launch("manual", extraArguments: Self.steppingLight)
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20))
        let first = settledRowFrames(app)
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        assertSameFrames(first, readoutRowFrames(app), "ISO's dial open")
        app.buttons["Increase"].tap()
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Manual") ?? false)
        assertSameFrames(first, readoutRowFrames(app), "ISO on manual")
        try audit(app)
        app.buttons["Auto"].firstMatch.tap()
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Auto") ?? false)
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].waitForNonExistence(timeout: 5))
        assertSameFrames(first, readoutRowFrames(app), "ISO back on A")
        let ultraWide = app.buttons["Ultra Wide"]
        XCTAssertTrue(ultraWide.exists)
        ultraWide.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { (app.buttons["Aperture"].firstMatch.value as? String)?.hasPrefix("Fixed") ?? false })
        assertSameFrames(first, readoutRowFrames(app), "after changing to the ultra wide lens")
        watchRowThroughLightSteps(app, "ultra wide, every control on A")
        try audit(app)
    }

    /// Sideways on iPhone, where the row turns upright as one block, and landscape on iPad, where
    /// the window rotates: no frame changes as the light steps.
    @MainActor
    func testReadoutWidthsHoldSidewaysOrInLandscape() throws {
        let app = launch("manual", extraArguments: Self.steppingLight)
        XCTAssertTrue(app.buttons["ISO"].firstMatch.appears(timeout: 20))
        defer { XCUIDevice.shared.orientation = .portrait }
        if isPad {
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height })
        } else {
            try turnSideways(app)
        }
        watchRowThroughLightSteps(app, isPad ? "landscape" : "sideways")
        guard isPad else {
            // Text drawn a quarter turn is measured unturned by the audit (testManualControlsSideways).
            try app.performCompleteAccessibilityAudit { issue in
                guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
                guard let element = issue.currentElement, issue.auditType == .contrast else { return false }
                return element.frame.height > element.frame.width || ["A", "M"].contains(element.label)
            }
            return
        }
        try audit(app)
    }

    /// Night Mode: no frame changes as the light steps, and the row passes its audits in red on
    /// black.
    @MainActor
    func testReadoutWidthsHoldInNightMode() throws {
        let app = launch("manual", extraArguments: Self.steppingLight + ["-NopeSettings.isNightModeOn", "YES"])
        watchRowThroughLightSteps(app, "Night Mode")
        try audit(app)
    }

    /// At the largest text size the list still replaces the row, whatever the values.
    @MainActor
    func testReadoutListAtTheLargestTextSizeInChangingLight() throws {
        let app = launch("manual", extraArguments: Self.steppingLight + Self.largestTextSize)
        XCTAssertTrue(manualToolsButton(app).appears(timeout: 20))
        XCTAssertTrue(app.steppers.firstMatch.exists || app.switches.firstMatch.exists, "no list at the largest text size")
        waitForStillLayout(app, timeout: .seconds(1))
        try auditScrollingScreen(app)
    }
}
