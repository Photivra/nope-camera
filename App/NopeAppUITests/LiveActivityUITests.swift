import XCTest

/// UI tests for the Live Activity (issue #64). XCTest can't reach the Lock Screen or the Dynamic
/// Island, so the layouts are audited in the app's Debug gallery (`-NopeLiveActivityGallery`),
/// which draws the same views as the NopeControls extension; the Settings switch is tested on the
/// camera's Settings screen.
extension NopeAppUITests {
    /// Launches the gallery of Live Activity layouts.
    @MainActor
    private func launchLiveActivityGallery(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeLiveActivityGallery"] + extraArguments
        app.launchAfterThePreviousRunExits()
        return app
    }

    /// Audits the gallery at its top and at its end.
    @MainActor
    private func auditLiveActivityGallery(_ app: XCUIApplication, checksDynamicType: Bool = true) throws {
        XCTAssertTrue(
            element(app, containing: "Paused: 42 of 120 photos taken. Open nope. to continue.").waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Stop"].firstMatch.exists, "Stop is offered while an interval series runs or is paused")
        try audit(app, checksDynamicType: checksDynamicType)
        let last = element(app, containing: "A photo wasn't saved. Open nope. for details.")
        var swipes = 0
        while !(last.exists && last.isHittable) && swipes < 40 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(last.exists)
        XCTAssertTrue(element(app, containing: "Not signed. Open nope. for details.").exists)
        XCTAssertTrue(element(app, containing: "Not signed: signing is off in Settings.").exists)
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    @MainActor
    func testLiveActivityLayoutsPassAccessibilityAudits() throws {
        let app = launchLiveActivityGallery()
        XCTAssertTrue(element(app, containing: "Photo in").waitForExistence(timeout: 15))
        XCTAssertTrue(element(app, containing: "Frame 5 of 20").exists)
        try auditLiveActivityGallery(app)
        app.terminate()

        let large = launchLiveActivityGallery(Self.largestTextSize)
        try auditLiveActivityGallery(large)
        large.terminate()

        let rightToLeft = launchLiveActivityGallery(Self.rightToLeft)
        try auditLiveActivityGallery(rightToLeft, checksDynamicType: false)
        rightToLeft.terminate()

        let night = launchLiveActivityGallery(["-NopeLiveActivityGallery.night", "YES"])
        try auditLiveActivityGallery(night, checksDynamicType: false)
    }

    /// Issue #150: each state that can go out of date, drawn a second time in the gallery as the
    /// system draws it after its stale date: "May be out of date" with the warning triangle, the
    /// last count and where to look, with no Stop, read by VoiceOver as one element. Audited in
    /// the gallery's four variants.
    @MainActor
    private func checkOutOfDateLayouts(_ app: XCUIApplication, checksDynamicType: Bool = true) throws {
        let stale = app.descendants(matching: .any).matching(identifier: "staleActivity")
        let first = stale.firstMatch
        var swipes = 0
        while !(first.exists && first.isHittable) && swipes < 40 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(first.exists, "the gallery shows the out-of-date layouts")
        // The first out-of-date card is the self-timer's countdown: no countdown out of date.
        XCTAssertTrue(first.label.contains("Self-Timer"), first.label)
        XCTAssertTrue(first.label.contains("Warning"), first.label)
        XCTAssertTrue(first.label.contains("May be out of date"), first.label)
        XCTAssertTrue(first.label.contains("No photo saved when last updated"), first.label)
        XCTAssertTrue(first.label.contains("Open nope. to check. Photos already saved are in Photos."), first.label)
        XCTAssertFalse(first.label.contains("Photo in"), "no countdown: \(first.label)")
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
        // Every card that can go out of date, each once more, and none with Stop.
        let lines = [
            "12 of 120 photos taken when last updated", "42 of 120 photos taken when last updated",
            "108 photos taken when last updated",
            "4 of 20 frames taken when last updated", "6 of 20 frames taken when last updated",
            "7 of 12 photos saved when last updated", "6 of 9 photos saved when last updated",
        ]
        for line in lines {
            let card = stale.matching(NSPredicate(format: "label CONTAINS %@", line)).firstMatch
            swipes = 0
            while !(card.exists && card.isHittable) && swipes < 40 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(card.exists, line)
            let stops = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Stop")).allElementsBoundByIndex
            XCTAssertFalse(stops.contains { $0.frame.intersects(card.frame) }, "no Stop out of date: \(line)")
        }
        XCTAssertEqual(stale.count, 11, "every state but the ended ones")
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    @MainActor
    func testOutOfDateLiveActivityLayoutsPassAccessibilityAudits() throws {
        let app = launchLiveActivityGallery()
        try checkOutOfDateLayouts(app)
        app.terminate()

        let large = launchLiveActivityGallery(Self.largestTextSize)
        try checkOutOfDateLayouts(large)
        large.terminate()

        let rightToLeft = launchLiveActivityGallery(Self.rightToLeft)
        try checkOutOfDateLayouts(rightToLeft, checksDynamicType: false)
        rightToLeft.terminate()

        let night = launchLiveActivityGallery(["-NopeLiveActivityGallery.night", "YES"])
        try checkOutOfDateLayouts(night, checksDynamicType: false)
    }

    @MainActor
    func testLiveActivitySwitchIsOffByDefaultAndTurnsOn() throws {
        let app = launch("photosDenied")
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 10))
        openSettings(app)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Live Activity")).firstMatch
        // Short drags inside the list, below the navigation bar: full-window swipes fling the
        // iPad popover's lazy list past the row, or leave it under the bar.
        scrollSettings(app, to: toggle)
        XCTAssertTrue(toggle.exists, "Settings offers the Live Activity where the device shows them")
        XCTAssertEqual(toggle.value as? String, "0", "off by default")
        XCTAssertTrue(element(app, containing: "Counts only; nope. sends nothing.").exists)
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        // Dynamic Type is checked at the largest size by the Settings audits
        // (testSettingsAtTheLargestTextSize), which include this switch.
        try audit(app, afterScrolling: true, checksDynamicType: false)
    }

    /// At the largest text size the explanation goes below the switch, at the row's full width:
    /// beside the switch it was a column 261 of 402 points wide and the row about 1,146 points
    /// tall. Below the switch the row is about 890 points tall on an iPhone 18 Pro.
    @MainActor
    func testLiveActivitySwitchAtTheLargestTextSize() throws {
        let app = launch("photosDenied", extraArguments: Self.largestTextSize)
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 10))
        openSettings(app)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Live Activity")).firstMatch
        // The switch itself in view below the navigation bar: the row can be taller than the
        // list, and the switch is at its top.
        let liveActivitySwitch = app.switches.matching(NSPredicate(format: "label == %@", "Live Activity")).firstMatch
            .switches.firstMatch
        scrollSettings(app, to: liveActivitySwitch)
        XCTAssertTrue(toggle.exists)
        XCTAssertTrue(toggle.label.contains("nope. sends nothing."), "the explanation is read with the switch: \(toggle.label)")
        // The form's width: the window on iPhone, the Settings sheet on iPad.
        let form = app.navigationBars["Settings"].frame
        XCTAssertGreaterThan(toggle.frame.width, form.width * 0.8, "the explanation runs across the row")
        XCTAssertLessThan(toggle.frame.height, 1000, "the row is shorter than with the explanation beside the switch")
        XCTAssertEqual(toggle.value as? String, "0")
        // The switch itself, at the trailing end of the name; the text below it isn't a button.
        liveActivitySwitch.tap()
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: toggle)], timeout: 5)
                == .completed)
        try audit(app, afterScrolling: true)
    }
}
