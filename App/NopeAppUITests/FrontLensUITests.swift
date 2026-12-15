import XCTest

/// Two front cameras (docs/plans/notes-1.1/FL.md), with the simulated backend's `twoFront`
/// scenario: a rear ultra wide and wide with Bayer RAW, and a front ultra wide (0.5×) and front
/// (1×) camera without it, as on the iPad Air (5th generation).
///
/// While a front lens is in use, the lens group shows the front lenses in place of the rear ones,
/// named "Front Ultra Wide" and "Front" with their zoom names as values, each with "No RAW";
/// Switch Camera returns to the front lens last used, and to the rear lens last used. Each state
/// is audited. On a device with one front camera the lens buttons keep showing the rear lenses,
/// with none selected, while it is in use (`testOneFrontCameraShowsTheRearLensButtons`). On
/// either, Switch Camera is selected while a front camera is in use (issue #295).
extension NopeAppUITests {
    /// Launches the `twoFront` scenario and waits for the camera.
    @MainActor
    private func launchTwoFront(_ extraArguments: [String] = []) -> XCUIApplication {
        launchReady("twoFront", extraArguments)
    }

    /// Launches a scenario and waits until the camera is ready.
    @MainActor
    private func launchReady(_ scenario: String, _ extraArguments: [String] = []) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 30))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: shutter)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 30), .completed, "the camera didn't start")
        return app
    }

    /// The lens control with that name.
    @MainActor
    private func frontLens(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    /// Waits until the viewfinder names the lens: "Lens: Front Ultra Wide. …".
    @MainActor
    private func waitForLens(_ app: XCUIApplication, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let named = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value BEGINSWITH %@", "Lens: \(name)."), object: app.otherElements["Viewfinder"])
        XCTAssertEqual(XCTWaiter().wait(for: [named], timeout: 10), .completed, "the lens isn't \(name)", file: file, line: line)
    }

    /// Checks which lens buttons the group shows, and which one is selected.
    @MainActor
    private func assertGroup(
        _ app: XCUIApplication, shows shown: [String], hides hidden: [String], selected: String?,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        settle()
        for name in shown {
            let button = frontLens(app, name)
            scrollUntilHittable(app, button)
            XCTAssertTrue(button.exists, "\(name) isn't shown", file: file, line: line)
            XCTAssertEqual(button.isSelected, name == selected, "\(name) selected: \(button.isSelected)", file: file, line: line)
        }
        for name in hidden {
            XCTAssertFalse(frontLens(app, name).exists, "\(name) is shown", file: file, line: line)
        }
    }

    /// The front lenses appear only while a front lens is in use, in place of the rear lenses;
    /// Switch Camera returns to the front lens and the rear lens last used.
    @MainActor
    func testTwoFrontLensesShowOnlyOnTheFrontCamera() throws {
        let app = launchTwoFront()
        waitForLens(app, "Wide")
        assertGroup(app, shows: ["Ultra Wide", "Wide"], hides: ["Front", "Front Ultra Wide"], selected: "Wide")
        assertSwitchCamera(app, selected: false, "rear")
        let flip = app.buttons["Switch Camera"]
        frontLens(app, "Ultra Wide").tap()
        waitForLens(app, "Ultra Wide")
        // To the front: the default front lens, 1×.
        flip.tap()
        waitForLens(app, "Front")
        assertGroup(app, shows: ["Front Ultra Wide", "Front"], hides: ["Ultra Wide", "Wide"], selected: "Front")
        XCTAssertEqual(frontLens(app, "Front").value as? String, "1×")
        XCTAssertEqual(frontLens(app, "Front Ultra Wide").value as? String, "0.5×")
        // Switch Camera stays where it was, so focus and the thumb don't have to move.
        XCTAssertTrue(flip.exists)
        assertSwitchCamera(app, selected: true, "front")
        try audit(app)
        frontLens(app, "Front Ultra Wide").tap()
        waitForLens(app, "Front Ultra Wide")
        assertGroup(app, shows: ["Front Ultra Wide", "Front"], hides: ["Ultra Wide", "Wide"], selected: "Front Ultra Wide")
        assertSwitchCamera(app, selected: true, "front ultra wide")
        try audit(app)
        // Back to the rear lens last used, then to the front lens last used.
        flip.tap()
        waitForLens(app, "Ultra Wide")
        assertGroup(app, shows: ["Ultra Wide", "Wide"], hides: ["Front", "Front Ultra Wide"], selected: "Ultra Wide")
        assertSwitchCamera(app, selected: false, "rear again")
        flip.tap()
        waitForLens(app, "Front Ultra Wide")
    }

    /// Checks Switch Camera's selected state (issue #295): the selected trait, and the fill
    /// between the top of its symbol and the top of its disc (at 12 % of its height, in the
    /// middle). With Standard the fill is light when selected (red, green and blue each at least
    /// 200) and dark when not (each at most 120). In Night Mode it is red when selected (red at
    /// least 120, green and blue at most 60) and dark when not (each at most 60).
    @MainActor
    func assertSwitchCamera(
        _ app: XCUIApplication, selected: Bool, night: Bool = false, _ context: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let flip = app.buttons["Switch Camera"]
        XCTAssertTrue(flip.exists, "\(context): no Switch Camera", file: file, line: line)
        XCTAssertEqual(flip.isSelected, selected, "\(context): Switch Camera's selected trait", file: file, line: line)
        guard let image = flip.screenshot().image.cgImage, image.width > 0, image.height > 0,
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return XCTFail("\(context): Switch Camera couldn't be read", file: file, line: line) }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let bitmap = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            bitmap.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return XCTFail("\(context): Switch Camera couldn't be drawn", file: file, line: line) }
        let offset = (Int(Double(height) * 0.12) * width + width / 2) * 4
        let pixel = [Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2])]
        let looksSelected = night
            ? pixel[0] >= 120 && pixel[1] <= 60 && pixel[2] <= 60 : pixel.allSatisfy { $0 >= 200 }
        let looksIdle = night ? pixel.allSatisfy { $0 <= 60 } : pixel.allSatisfy { $0 <= 120 }
        if selected {
            XCTAssertTrue(looksSelected, "\(context): Switch Camera isn't filled: \(pixel)", file: file, line: line)
        } else {
            XCTAssertTrue(looksIdle, "\(context): Switch Camera is filled: \(pixel)", file: file, line: line)
        }
    }


    /// On a device with one front camera the lens buttons keep showing the rear lenses while it
    /// is in use, with none selected, and Switch Camera is selected (issue #295): upright and, on
    /// the iPhone, sideways, each with the audit; Switch Camera returns to the rear lens last used.
    @MainActor
    func testOneFrontCameraShowsTheRearLensButtons() throws {
        // `slowSaving` has the default four lenses: ultra wide, wide, telephoto and one front camera.
        let app = launchReady("slowSaving")
        waitForLens(app, "Wide")
        assertSwitchCamera(app, selected: false, "rear, upright")
        let flip = app.buttons["Switch Camera"]
        flip.tap()
        waitForLens(app, "Front")
        settle()
        assertRearLensesNoneSelected(app, "front, upright")
        assertSwitchCamera(app, selected: true, "front, upright")
        try audit(app)
        if !isPad {
            try turnSideways(app)
            assertRearLensesNoneSelected(app, "front, sideways")
            assertSwitchCamera(app, selected: true, "front, sideways")
            try audit(app)
            rotate(app, to: .portrait)
            settle()
        }
        // Back to the rear lens last used.
        flip.tap()
        waitForLens(app, "Wide")
        settle()
        XCTAssertTrue(frontLens(app, "Wide").isSelected)
        assertSwitchCamera(app, selected: false, "rear again")
    }

    /// In Night Mode, Switch Camera has the night selected look while the front camera is in use
    /// (issue #295), with the audit.
    @MainActor
    func testSwitchCameraSelectedInNightMode() throws {
        let app = launchReady("slowSaving", Self.nightModeOn)
        waitForLens(app, "Wide")
        assertSwitchCamera(app, selected: false, night: true, "night, rear")
        app.buttons["Switch Camera"].tap()
        waitForLens(app, "Front")
        settle()
        assertRearLensesNoneSelected(app, "night, front")
        assertSwitchCamera(app, selected: true, night: true, "night, front")
        try audit(app)
    }

    /// Checks that the rear lens buttons are shown and can be pressed, with none selected, and
    /// that no front lens button is shown.
    @MainActor
    private func assertRearLensesNoneSelected(
        _ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        for name in ["Ultra Wide", "Wide", "Telephoto"] {
            let lens = frontLens(app, name)
            XCTAssertTrue(lens.exists, "\(context): \(name) isn't shown", file: file, line: line)
            XCTAssertTrue(lens.isHittable, "\(context): \(name) can't be pressed", file: file, line: line)
            XCTAssertFalse(lens.isSelected, "\(context): \(name) is selected", file: file, line: line)
        }
        XCTAssertFalse(frontLens(app, "Front").exists, "\(context): Front is shown", file: file, line: line)
    }

    /// Each front lens says "No RAW" under its zoom name: the two-line lens item, upright and on
    /// the iPhone sideways; each with the audit.
    @MainActor
    func testFrontLensesSayNoRAW() throws {
        let app = launchTwoFront()
        app.buttons["Switch Camera"].tap()
        waitForLens(app, "Front")
        for name in ["Front", "Front Ultra Wide"] {
            let button = frontLens(app, name)
            if !button.isSelected { button.tap() }
            waitForLens(app, name)
            settle()
            guard let item = noRAWItem(app, in: button.frame, linesAlongX: false, "\(name) upright") else {
                return XCTFail("\(name): the selected item couldn't be measured")
            }
            XCTAssertGreaterThanOrEqual(item.lines, 2, "\(name): no second line")
        }
        try audit(app)
        guard !isPad else { return }
        try turnSideways(app)
        let selected = frontLens(app, "Front Ultra Wide")
        XCTAssertTrue(selected.isSelected)
        guard let item = noRAWItem(app, in: selected.frame, linesAlongX: true, "Front Ultra Wide sideways") else {
            return XCTFail("sideways: the selected item couldn't be measured")
        }
        // "0.5×" over "No" over "RAW".
        XCTAssertGreaterThanOrEqual(item.lines, 3, "sideways: the lines run together")
        assertGroup(app, shows: ["Front Ultra Wide", "Front"], hides: ["Ultra Wide", "Wide"], selected: "Front Ultra Wide")
        try audit(app)
    }

    /// At the largest text size the scrolling layout lists every lens, both front lenses with
    /// their names and zoom names; choosing one selects it.
    @MainActor
    func testTwoFrontLensesAtTheLargestTextSize() throws {
        let app = launchTwoFront(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let ultra = frontLens(app, "Front Ultra Wide")
        scrollUntilHittable(app, ultra)
        XCTAssertTrue(ultra.exists)
        XCTAssertEqual(ultra.value as? String, "0.5×")
        XCTAssertEqual(frontLens(app, "Front").value as? String, "1×")
        ultra.tap()
        waitForLens(app, "Front Ultra Wide")
        XCTAssertTrue(ultra.isSelected)
        XCTAssertFalse(frontLens(app, "Front").isSelected)
        try auditScrollingScreen(app, checksContrast: !isPad)
    }

    /// The launch arguments that send Siri or Shortcuts requests (`SimulatedShortcut`), with
    /// Assistant Access on and no question, as `ShortcutUITests` sends them.
    static func frontShortcut(_ requests: String) -> [String] {
        [
            "-NopeSimulatedShortcut", requests, "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk",
            "never",
        ]
    }

    /// Siri and Shortcuts: Switch Lens with Front Ultra Wide selects the front ultra wide lens and
    /// says so; Front then selects the 1× front lens.
    @MainActor
    func testShortcutsSwitchBetweenTheFrontLenses() throws {
        let app = launch("twoFront", extraArguments: Self.frontShortcut("lens-frontUltraWide"))
        let message = app.staticTexts["SimulatedShortcutResult"]
        XCTAssertTrue(message.appears(timeout: 20))
        XCTAssertEqual(message.label, "Now using the front ultra wide camera.")
        waitForLens(app, "Front Ultra Wide")
        XCTAssertTrue(frontLens(app, "Front Ultra Wide").isSelected)
        let again = launch("twoFront", extraArguments: Self.frontShortcut("lens-frontUltraWide,lens-front"))
        let answer = again.staticTexts["SimulatedShortcutResult"]
        XCTAssertTrue(answer.appears(timeout: 20))
        XCTAssertEqual(answer.label, "Now using the front camera.")
        waitForLens(again, "Front")
        XCTAssertTrue(frontLens(again, "Front").isSelected)
    }

    /// Quick Start's Lenses page says how to choose a front camera on a device with two.
    @MainActor
    func testQuickStartNamesTheTwoFrontCameras() throws {
        let app = launch("twoFront", extraArguments: Self.guideCard)
        XCTAssertTrue(guideCard(app).appears(timeout: 30), "no invitation card")
        openGuideFromCard(app)
        for _ in 0..<3 { app.buttons["guide.next"].tap() }
        XCTAssertTrue(guideTitle(app, is: "Lenses"))
        let text = element(
            app,
            containing: "Tap a lens to switch to it. Switch Camera turns to the front cameras and back; on the front, the lens buttons choose between them.")
        XCTAssertTrue(text.appears(timeout: 5))
        try audit(app)
    }
}
