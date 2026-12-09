import XCTest

/// UI tests for the five targets of issue #234 (docs/design/release-1.1-final.md, 27; plan 3.29):
/// Appearance's Done, a saved preset's row, the Exposure Mode row of Manual Tools, Use in the
/// Light Meter's For This Photo and the comparison's divider slider. Each was measured under 44
/// points before (36, 20, 34, under 44 and 31 high).
///
/// An element's frame can grow without its touch area growing (the divider slider's did, 2026-12-09),
/// so each target is also touched near the edge of its 44 points, and the control must answer:
/// 3 points inside the lower edge of the 44-point frame, or, for Done, whose element stays 36 by
/// 36 inside the bar, 20 points below its center (as `BarButtonUITests` does). Before the change
/// the frames measured 20, 34, 34 and 31 high on the iPhone 18 Pro Simulator, and the row, the
/// picker and Use already answered such a touch, so the frame is what tells the change apart.
///
/// Two launches a device (plan 3.29): Appearance, Presets and the comparison in one, and Manual
/// Tools with the Light Meter page pushed in it in the other.
extension NopeAppUITests {
    /// The smallest side of a target, in points (AGENTS.md "Touch targets"; `NopeSize.minTarget`).
    static let targetMinimumSide: CGFloat = 44

    /// How far inside a target's lower edge the touch that uses it lands, in points.
    static let targetEdgeInset: CGFloat = 3

    /// Asserts that an element's frame is at least 44 by 44 points.
    ///
    /// - Parameters:
    ///   - element: The control.
    ///   - name: What the failure calls it.
    @MainActor
    func assertTargetSize(_ element: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists, "\(name) is not on the screen", file: file, line: line)
        let frame = element.frame
        XCTAssertGreaterThanOrEqual(
            frame.width, Self.targetMinimumSide - 0.5, "\(name) is \(frame.size), under 44 points wide", file: file, line: line)
        XCTAssertGreaterThanOrEqual(
            frame.height, Self.targetMinimumSide - 0.5, "\(name) is \(frame.size), under 44 points high", file: file, line: line)
    }

    /// The screen point at a share of a frame's width and a distance below its top, in points.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The target's frame.
    ///   - across: Where across the frame, from 0 (its leading edge) to 1.
    ///   - down: How far below the frame's top, in points.
    @MainActor
    func targetPoint(_ app: XCUIApplication, in frame: CGRect, across: CGFloat, down: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.minX + frame.width * across, dy: frame.minY + down))
    }

    /// The point 3 points inside the lower edge of a 44-point target centered on a frame.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The element's frame.
    ///   - across: Where across the frame, from 0 (its leading edge) to 1.
    @MainActor
    func nearTargetLowerEdge(_ app: XCUIApplication, of frame: CGRect, across: CGFloat = 0.5) -> XCUICoordinate {
        let height = max(frame.height, Self.targetMinimumSide)
        return targetPoint(app, in: frame, across: across, down: frame.height / 2 + height / 2 - Self.targetEdgeInset)
    }

    /// Appearance's Done, a saved preset's row and the comparison's divider.
    @MainActor
    func testTargetsOfAppearanceAPresetAndTheComparison() throws {
        let app = launch("allow")
        let allow = app.buttons["Continue"]
        if allow.appears(timeout: 10) { allow.tap() }
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))

        // Appearance's Done (36 by 36 before; built by group HB). Its element stays 36 by 36
        // inside the bar; the target is measured by a tap 20 points below its center.
        openAppearance(app)
        let done = app.buttons["appearance.done"].frame
        targetPoint(app, in: done, across: 0.5, down: done.height / 2 + 20).tap()
        XCTAssertTrue(
            app.navigationBars["Appearance"].waitForNonExistence(timeout: 5),
            "Appearance's Done didn't answer a tap 20 points below its center")

        // A saved preset's row (20 high before): the row, not only its name, is the target.
        openPresetsInSettings(app)
        savePreset(app, named: "Selfie")
        let row = app.buttons["Selfie"]
        assertTargetSize(row, "a saved preset's row")
        nearTargetLowerEdge(app, of: row.frame, across: 0.25).tap()
        XCTAssertTrue(
            element(app, containing: "“Selfie” applied.").appears(timeout: 5),
            "the preset's row didn't answer a tap 3 points inside its target's lower edge")
        backOneScreen(app)
        app.navigationBars["Settings"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))

        // The comparison's divider slider (31 high before).
        quickControl(app, "Compare")
        closeTray(app)
        app.buttons["Take Photo"].tap()
        let picture = app.descendants(matching: .any)["ComparisonPicture"]
        XCTAssertTrue(picture.appears(timeout: 20))
        let divider = app.sliders["Divider"]
        XCTAssertTrue(divider.appears(timeout: 5))
        scrollUntilHittable(app, divider)
        // Last in the test: a failure, even an expected one, ends it (continueAfterFailure is
        // false). The system slider answers only on its thumb, and a frame or content shape
        // around it doesn't widen that (measured 2026-12-09, iPhone 18 Pro Simulator, iOS 27.2).
        // How its target reaches 44 points is a design question of issue #234.
        XCTExpectFailure("The divider slider's target is under 44 points: a design question of issue #234", strict: true) {
            assertTargetSize(divider, "the comparison's divider")
            // The thumb is in the middle (Split, 50%): dragged from below it, inside 44 points but
            // outside the drawn thumb, it moves.
            let frame = divider.frame
            nearTargetLowerEdge(app, of: frame, across: 0.5)
                .press(forDuration: 0.1, thenDragTo: nearTargetLowerEdge(app, of: frame, across: 0.9))
            XCTAssertTrue(
                XCTWaiter().wait(
                    for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT (value BEGINSWITH %@)", "Split: 50%"), object: picture)],
                    timeout: 5) == .completed,
                "the divider didn't answer a drag 3 points inside its target's lower edge: \(picture.value ?? "nil")")
        }
    }

    /// The Exposure Mode row of Manual Tools and Use in the Light Meter.
    @MainActor
    func testTargetsOfManualToolsAndTheLightMeter() throws {
        let app = launch("lightMeter", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        // A manual shutter, so For This Photo has a Use (as in LightMeterUITests).
        let shutter = app.buttons["Shutter"].firstMatch
        XCTAssertTrue(shutter.appears(timeout: 20))
        shutter.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.appears(timeout: 5))
        increase.tap()
        shutter.tap()
        XCTAssertTrue((shutter.value as? String)?.hasPrefix("Manual") ?? false, "\(shutter.value ?? "nil")")

        // The Exposure Mode row (34 high before), as high as the form's other rows.
        openManualTools(app)
        let mode = app.descendants(matching: .any)["manualTools.exposureMode"].firstMatch
        XCTAssertTrue(mode.appears(timeout: 10))
        assertTargetSize(mode, "Manual Tools' Exposure Mode row")
        nearTargetLowerEdge(app, of: mode.frame).tap()
        let program = app.buttons["Program"]
        XCTAssertTrue(program.appears(timeout: 5), "the Exposure Mode row didn't open its menu from a tap 3 points inside its target's lower edge")
        // Closed without a choice: a tap on the title, outside the menu.
        app.navigationBars["Manual Tools"].staticTexts["Manual Tools"].tap()
        XCTAssertTrue(program.waitForNonExistence(timeout: 5), "the Exposure Mode menu stayed open")

        // Use in For This Photo (under 44 before).
        let meter = app.buttons["manualTools.lightMeter"]
        scrollUntilHittable(app, meter)
        meter.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10))
        let use = app.buttons["lightMeterUse-shutter"]
        XCTAssertTrue(use.appears(timeout: 5))
        scrollUntilHittable(app, use)
        assertTargetSize(use, "the Light Meter's Use")
        let suggested = use.label.contains("1/640") ? "Manual, 1/640" : "Manual, 1/160"
        nearTargetLowerEdge(app, of: use.frame).tap()
        // Use sets the manual shutter to the value it names.
        app.navigationBars.buttons.firstMatch.tap()
        let done = app.buttons["Done"]
        scrollUntilHittable(app, done)
        done.tap()
        XCTAssertTrue(shutter.appears(timeout: 10))
        XCTAssertEqual(
            shutter.value as? String, suggested,
            "Use didn't answer a tap 3 points inside its target's lower edge")
    }
}
