import XCTest

/// UI tests for the system's bars: clean view hides the status bar (issue #175), and Night Mode
/// hides it and draws the app's own red time and battery (issue #176;
/// `docs/design/release-1.1.md`, sections 30.2 and 31).
///
/// The status bar belongs to the system, so the tests ask SpringBoard for it. The Home indicator
/// can't be seen by a UI test: the rule's unit tests (`SystemBarsRuleTests`) and device check 31
/// cover it.
extension NopeAppUITests {
    /// The launch arguments that fix the night status's time at 22:42.
    static let simulatedClock = ["-NopeSimulatedClock", "22:42"]

    /// SpringBoard, which draws the status bar.
    @MainActor
    private var springboard: XCUIApplication {
        XCUIApplication(bundleIdentifier: "com.apple.springboard")
    }

    /// Whether the system's status bar is shown, waiting up to five seconds for it to become so.
    ///
    /// The bar is shown when it has items: the time, the battery. On iOS 27.2 SpringBoard has
    /// no status bar element while the bar is hidden; on iOS 26.5 the element stays, with its
    /// frame, and only its items go (iPhone 17 Pro and iPad Air 11-inch (M4) Simulators), so
    /// the element's existence alone says nothing there.
    ///
    /// The iPhone Duo has a bar for each display, and SpringBoard lists the items of both with the
    /// same frames whether they are drawn or not (iOS 27.2 Simulator). There the test looks at the
    /// screen instead (``drawsTheTime()``).
    ///
    /// - Parameter shown: The state to wait for.
    @MainActor
    func statusBar(isShown shown: Bool) -> Bool {
        let items = springboard.statusBars.descendants(matching: .any)
        if XCUIScreen.screens.count > 1 { return waitUntil(timeout: .seconds(5)) { self.drawsTheTime() == shown } }
        return waitUntil(timeout: .seconds(5)) { items.firstMatch.exists == shown }
    }

    /// Whether a display shows the system's time where SpringBoard says its bar has it: light and dark
    /// pixels side by side. Without the time the place has the plain color behind it. The display that is
    /// off is black, so it never counts.
    @MainActor
    private func drawsTheTime() -> Bool {
        springboard.statusBars.allElementsBoundByIndex.contains { bar in
            let time = bar.staticTexts.firstMatch
            guard time.exists else { return false }
            return (brightnessRange(in: time.frame, ofTheScreenSized: bar.frame.size) ?? 0) > 100
        }
    }

    /// The night status element.
    @MainActor
    func nightStatus(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["NightStatus"]
    }

    /// A label with the narrow and plain no-break spaces the time can hold made plain spaces.
    func plainSpaces(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    /// The picture's frame once it has stopped moving.
    @MainActor
    func pictureFrame(_ app: XCUIApplication) -> CGRect {
        settle()
        return app.otherElements["Viewfinder"].frame
    }

    // MARK: - Clean view (issue #175)

    /// Clean view hides the status bar and the controls bring it back, and the picture doesn't
    /// move either way.
    @MainActor
    func testCleanViewHidesTheStatusBarAndThePictureStays() throws {
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        XCTAssertTrue(statusBar(isShown: true), "the status bar isn't shown with the controls")
        let before = pictureFrame(app)
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        XCTAssertTrue(statusBar(isShown: false), "the status bar is still shown in clean view")
        XCTAssertEqual(pictureFrame(app), before, "the picture moved when the bar hid")
        try audit(app)
        app.buttons["Show Controls"].tap()
        XCTAssertTrue(statusBar(isShown: true), "the status bar didn't come back with the controls")
        XCTAssertEqual(pictureFrame(app), before, "the picture moved when the bar came back")
    }

    /// Held sideways, where a photo's picture on an 11-inch iPad is as tall as the space, the app
    /// still answers after the controls are hidden, and the picture is where it was. The picture's
    /// place once followed from its measured height, whose last digit changed with the place: the
    /// layout never came to rest, and the app hung with its controls hidden.
    @MainActor
    func testCleanViewHeldSidewaysStillAnswers() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        settle()
        let before = pictureFrame(app)
        quickControl(app, "Hide Controls")
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.appears(timeout: 10), "the app doesn't answer with its controls hidden")
        settle()
        XCTAssertEqual(pictureFrame(app), before, "the picture moved when the controls hid")
        show.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10), "the controls didn't come back")
    }

    /// Start in Clean View opens with the status bar hidden, the picture and the shutter where they
    /// are with the controls.
    @MainActor
    func testStartInCleanViewOpensWithoutTheStatusBar() throws {
        let app = launch("manual", extraArguments: ["-NopeSettings.startsInCleanView", "YES"])
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 20))
        XCTAssertTrue(statusBar(isShown: false), "the status bar is shown in clean view")
        let clean = pictureFrame(app), shutter = app.buttons["Take Photo"].frame
        app.buttons["Show Controls"].tap()
        XCTAssertTrue(statusBar(isShown: true))
        XCTAssertEqual(pictureFrame(app), clean, "the picture moved when the controls came back")
        let shown = app.buttons["Take Photo"].frame
        XCTAssertTrue(
            abs(shown.midX - shutter.midX) <= 1 && abs(shown.midY - shutter.midY) <= 1,
            "the shutter moved when the controls came back: \(shutter), then \(shown)")
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        settle()
        let hidden = app.buttons["Take Photo"].frame
        XCTAssertTrue(
            abs(hidden.midX - shown.midX) <= 1 && abs(hidden.midY - shown.midY) <= 1,
            "the shutter moved when the controls hid again: \(shown), then \(hidden)")
    }

    /// A warning about the photo stays on the picture when the bar hides; it doesn't move into the
    /// space the bar leaves. Clean view hides the format badge above it (on iPad), so the warning
    /// may take the badge's place on the picture, never a place above the picture.
    @MainActor
    func testWarningStaysWhenTheStatusBarHides() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedDeviceStatus", "lowBattery"])
        let warning = app.buttons["Warning. Battery Low"]
        XCTAssertTrue(warning.appears(timeout: 20))
        settle()
        let picture = pictureFrame(app)
        let before = warning.frame
        XCTAssertGreaterThanOrEqual(before.minY, picture.minY)
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        XCTAssertTrue(statusBar(isShown: false))
        settle()
        XCTAssertTrue(warning.exists, "the warning shows in clean view")
        XCTAssertEqual(pictureFrame(app), picture, "the picture moved when the bar hid")
        XCTAssertGreaterThanOrEqual(warning.frame.minY, picture.minY, "the warning moved above the picture when the bar hid")
        XCTAssertEqual(warning.frame.minX, before.minX, "the warning moved sideways when the bar hid")
    }

    /// With Settings open as a sheet over the camera, the bar stays hidden when clean view turns
    /// on behind it (Start in Clean View, turned on in Settings, applies at once). On iPad
    /// Settings is a popover, which leaves the bar to the camera too.
    @MainActor
    func testSettingsOverCleanViewKeepsTheStatusBarHidden() throws {
        let app = launch("manual")
        openSettings(app)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Start in Clean View")).firstMatch
        _ = scrollSettings(app, to: toggle)
        XCTAssertTrue(toggle.exists)
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        XCTAssertTrue(app.navigationBars["Settings"].exists, "Settings closed")
        // On the closed iPhone Duo iOS draws the clock in the strip beside Settings, as it does in 1.2.0
        // (iOS 27.2 Simulator); it hides with Settings closed, checked below.
        let isClosedDuo = XCUIScreen.screens.count > 1 && app.windows.firstMatch.frame.width < 500
        XCTAssertTrue(statusBar(isShown: isClosedDuo), "the status bar over clean view with Settings open")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        XCTAssertTrue(statusBar(isShown: false))
    }

    /// On iPad, after a turn in clean view the picture's frame is the frame of a fresh launch in
    /// that orientation: the inset kept for the upright window is forgotten.
    @MainActor
    func testTurnedIPadInCleanViewMatchesAFreshLaunch() throws {
        guard isPad else { throw XCTSkip("The iPhone's camera stays upright; the window doesn't turn.") }
        let app = launch("manual", extraArguments: ["-NopeSettings.startsInCleanView", "YES"])
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 20))
        rotate(app, to: .landscapeLeft)
        XCTAssertTrue(statusBar(isShown: false))
        let turned = pictureFrame(app)
        app.terminate()
        _ = app.wait(for: .notRunning, timeout: 30)

        let fresh = launch("manual")
        XCTAssertTrue(fresh.buttons["Take Photo"].appears(timeout: 20))
        XCTAssertGreaterThan(fresh.windows.firstMatch.frame.width, fresh.windows.firstMatch.frame.height, "not launched turned")
        XCTAssertEqual(pictureFrame(fresh), turned, "the turned clean view's picture isn't where a fresh launch puts it")
    }

    // MARK: - Night Mode (issue #176)

    /// Night Mode hides the status bar and shows the app's time and battery in red, in the band
    /// above the picture, without moving the picture or a warning; with it off the bar is back
    /// and there is no indicator.
    @MainActor
    func testNightModeShowsItsOwnTimeAndBattery() throws {
        let app = launch("manual", extraArguments: Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "lowBattery"])
        let warning = app.buttons["Warning. Battery Low"]
        XCTAssertTrue(warning.appears(timeout: 20))
        XCTAssertTrue(statusBar(isShown: true))
        XCTAssertFalse(nightStatus(app).exists, "the indicator shows without Night Mode")
        let picture = pictureFrame(app)
        let warningFrame = warning.frame
        quickControl(app, "Night Mode")
        closeTray(app)
        let indicator = nightStatus(app)
        XCTAssertTrue(indicator.appears(timeout: 5))
        XCTAssertTrue(statusBar(isShown: false), "the status bar shows in Night Mode")
        XCTAssertEqual(plainSpaces(indicator.label), "10:42 PM, battery 5 percent")
        XCTAssertEqual(pictureFrame(app), picture, "the picture moved")
        XCTAssertEqual(warning.frame, warningFrame, "the warning moved")
        assertInsideTheTopBand(app, indicator)
        XCTAssertEqual(nonRedPixels(app, inside: indicator.frame), 0, "the indicator has a pixel that isn't red")
        XCTAssertGreaterThan(redPixels(app, inside: indicator.frame), 0, "the indicator draws nothing")
        try audit(app)
        quickControl(app, "Night Mode")
        closeTray(app)
        XCTAssertTrue(indicator.waitForNonExistence(timeout: 5), "the indicator stays after Night Mode")
        XCTAssertTrue(statusBar(isShown: true), "the status bar didn't come back")
    }

    /// The three forms of the label: unplugged, charging in a 24-hour locale, plugged in at 100%,
    /// and the time alone where the level is unknown.
    @MainActor
    func testNightStatusLabelForms() throws {
        let cases: [(arguments: [String], label: String)] = [
            (["-NopeSimulatedDeviceStatus", "battery45"], "10:42 PM, battery 45 percent"),
            (["-NopeSimulatedDeviceStatus", "battery80Charging", "-AppleLocale", "en_GB"], "22:42, battery 80 percent, charging"),
            (["-NopeSimulatedDeviceStatus", "fullPluggedIn"], "10:42 PM, battery 100 percent, charging"),
            (["-NopeSimulatedDeviceStatus", "batteryUnknown"], "10:42 PM"),
        ]
        for (arguments, label) in cases {
            let app = launch("manual", extraArguments: Self.nightModeOn + Self.simulatedClock + arguments)
            let indicator = nightStatus(app)
            XCTAssertTrue(indicator.appears(timeout: 20), label)
            XCTAssertEqual(plainSpaces(indicator.label), label)
            XCTAssertTrue(statusBar(isShown: false), label)
            app.terminate()
        }
    }

    /// At the largest text size the indicator stays inside the band, scaled down rather than
    /// grown into the picture, and the scrolling camera's audit passes with it.
    @MainActor
    func testNightStatusAtTheLargestTextSize() throws {
        let app = launch(
            "manual", extraArguments: Self.nightModeOn + Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "battery80Charging"]
                + Self.largestTextSize)
        let indicator = nightStatus(app)
        XCTAssertTrue(indicator.appears(timeout: 20))
        settle()
        assertInsideTheTopBand(app, indicator)
        XCTAssertEqual(nonRedPixels(app, inside: indicator.frame), 0)
        try auditScrollingScreen(app)
    }

    /// At the largest text size the camera and the Last Photo viewer scroll, and nothing scrolled
    /// up shows through Night Mode's time and battery: the band looks the same as before.
    @MainActor
    func testNothingScrollsThroughTheNightStatus() throws {
        let app = launch(
            "manual", extraArguments: Self.nightModeOn + Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "battery45"]
                + Self.largestTextSize)
        let indicator = nightStatus(app)
        XCTAssertTrue(indicator.appears(timeout: 20))
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        settle()
        let band = indicator.frame
        let ink = redPixels(app, inside: band)
        XCTAssertGreaterThan(ink, 0)
        shutter.tap()
        let lastPhoto = app.buttons["Last Photo"]
        XCTAssertTrue(lastPhoto.appears(timeout: 15))
        settle()
        /// Scrolls by steps, so different parts of the content pass the band.
        func scroll(_ screen: String) {
            for step in 1...4 {
                let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.7))
                start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -90)))
                XCTAssertEqual(redPixels(app, inside: band), ink, "\(screen), step \(step): content shows through the time and battery")
            }
        }
        scroll("camera")
        lastPhoto.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 10))
        settle()
        scroll("viewer")
    }

    /// Right to left, the time is on the right: with the battery unknown, the time is the only
    /// ink, and it is all in the band's right half.
    @MainActor
    func testNightStatusRightToLeft() throws {
        let app = launch(
            "manual", extraArguments: Self.nightModeOn + Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "batteryUnknown"]
                + Self.rightToLeft)
        let indicator = nightStatus(app)
        XCTAssertTrue(indicator.appears(timeout: 20))
        settle()
        assertInsideTheTopBand(app, indicator)
        let frame = indicator.frame
        let left = CGRect(x: frame.minX, y: frame.minY, width: frame.width / 2, height: frame.height)
        let right = CGRect(x: frame.midX, y: frame.minY, width: frame.width / 2, height: frame.height)
        XCTAssertEqual(redPixels(app, inside: left), 0, "the time isn't on the right")
        XCTAssertGreaterThan(redPixels(app, inside: right), 0, "the time isn't on the right")
        try audit(app)
    }

    /// No status bar shows beside or above Settings in Night Mode. On the closed iPhone Duo the
    /// system asks the sheet about the bar, and drew its white time beside the red page; other
    /// iPhones keep the camera's choice, so there this passes without the sheet's own.
    @MainActor
    func testSettingsInNightModeShowsNoStatusBar() throws {
        let app = launch("manual", extraArguments: Self.nightModeOn + Self.simulatedClock)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettings(app)
        settle()
        // Pixels, not `statusBar(isShown:)`: closed, that finds the bar of the display that is off.
        let light = lightPixelsInTheTopBandNow(height: 200)
        XCTAssertEqual(light, 0, "\(light) light pixels in the top 200 points with Settings in Night Mode")
    }

    /// A Settings page opened directly, as Assistant Access is from Shortcuts, has the small title
    /// in Night Mode, and its bar ends above the first section. On the iPhone Duo's inner display
    /// the large title was drawn over that section as well: the bar was 110 points high, not 58.
    /// Other iPhones didn't show the fault, so there this passes without the fix too.
    @MainActor
    func testSettingsPageOpenedDirectlyKeepsItsTitleOffTheRows() throws {
        let app = launch("aids", extraArguments: Self.nightModeOn + ["-NopeSimulatedSettingsPage", "settings.overlays"])
        let bar = app.navigationBars["Viewfinder Overlays"], section = app.staticTexts["Guides"].firstMatch
        XCTAssertTrue(bar.appears(timeout: 20))
        XCTAssertTrue(section.appears(timeout: 5))
        settle()
        XCTAssertLessThanOrEqual(bar.frame.maxY, section.frame.minY + 1, "the bar \(bar.frame) is over \(section.frame)")
    }

    /// Whether the display has no band above the picture for Night Mode's time and battery: the iPhone
    /// Duo closed (466 points wide), and open and held like a book. The system's own stand beside the
    /// picture there.
    @MainActor
    private func hasNoBandAboveThePicture(_ app: XCUIApplication) -> Bool {
        guard XCUIScreen.screens.count > 1 else { return false }
        let size = app.windows.firstMatch.frame.size
        return size.width > size.height || size.width < 500
    }

    /// The indicator stays in clean view, and with Settings open as a sheet over the camera. On a display
    /// without a band above the picture there is none in any of these states, and no status bar either.
    @MainActor
    func testNightStatusStaysInCleanViewAndUnderSettings() throws {
        let app = launch("manual", extraArguments: Self.nightModeOn + Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "battery45"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let indicator = nightStatus(app)
        let isExpected = !hasNoBandAboveThePicture(app)
        XCTAssertEqual(indicator.appears(timeout: isExpected ? 20 : 2), isExpected)
        XCTAssertTrue(statusBar(isShown: false))
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        XCTAssertEqual(indicator.exists, isExpected, "the indicator in clean view")
        XCTAssertTrue(statusBar(isShown: false))
        try audit(app)
        app.buttons["Show Controls"].tap()
        openSettings(app)
        XCTAssertEqual(indicator.exists, isExpected, "the indicator under Settings")
        XCTAssertTrue(statusBar(isShown: false), "the status bar shows under Settings in Night Mode")
    }

    /// On iPad, after each turn in Night Mode the system's status bar stays hidden and the band
    /// it would take holds no light pixel, the night status stays, and the picture is where a
    /// fresh launch in Night Mode puts it, so the inset Night Mode borrows for a window size not
    /// measured yet (`KeptTopInset`) is the right one.
    ///
    /// SpringBoard's status bar is sampled through each turn and after it, and the top band once
    /// the system's turn animation is over (during it the system shows the Home Screen around the
    /// turning window). Before the fix the bar showed for about two frames at the start of the
    /// turn to landscape: the system's white Wi-Fi symbol in a recording of the iPad Air 11-inch
    /// (M4) Simulator, iOS 27.2. Neither sample sees a moment that short; the rule that keeps the
    /// bar hidden is unit tested (`SystemBarsRuleTests`, `hidesStatusBarAfterATurn`).
    @MainActor
    func testTurningIPadInNightModeNeverShowsTheStatusBar() throws {
        guard isPad else { throw XCTSkip("The iPhone's camera stays upright; the window doesn't turn.") }
        let arguments = Self.nightModeOn + Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "battery45"]
        let app = launch("manual", extraArguments: arguments)
        XCTAssertTrue(nightStatus(app).appears(timeout: 20))
        XCTAssertTrue(statusBar(isShown: false))
        settle()
        // The bar's items, not the bar: on iOS 26.5 the element stays while the bar is hidden
        // (`statusBar(isShown:)`).
        let barItems = springboard.statusBars.descendants(matching: .any).firstMatch
        // The status bar is 24 points high on this iPad.
        let band: CGFloat = 24
        var seen: [String] = []
        // Landscape is a window size the camera hasn't measured; upright again is one it has.
        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait, .landscapeRight] {
            XCUIDevice.shared.orientation = orientation
            let start = Date.now
            var samples = 0
            while Date.now < start.addingTimeInterval(4) {
                let time = Date.now.timeIntervalSince(start).formatted(.number.precision(.fractionLength(1)))
                if barItems.exists { seen.append("the status bar, turn to \(orientation.rawValue), \(time) s") }
                if Date.now > start.addingTimeInterval(1.2) {
                    let light = lightPixelsInTheTopBandNow(height: band)
                    if light != 0 { seen.append("\(light) light pixels, turn to \(orientation.rawValue), \(time) s") }
                }
                samples += 1
            }
            XCTAssertGreaterThan(samples, 3, "too few samples of the turn")
            XCTAssertTrue(nightStatus(app).exists, "the indicator is gone after the turn")
        }
        XCTAssertEqual(seen, [], "the status bar showed in Night Mode")
        let turned = pictureFrame(app)
        app.terminate()
        _ = app.wait(for: .notRunning, timeout: 30)

        let fresh = launch("manual", extraArguments: arguments)
        XCTAssertTrue(nightStatus(fresh).appears(timeout: 20))
        XCTAssertTrue(statusBar(isShown: false))
        XCTAssertGreaterThan(fresh.windows.firstMatch.frame.width, fresh.windows.firstMatch.frame.height, "not launched turned")
        XCTAssertEqual(pictureFrame(fresh), turned, "the turned Night Mode picture isn't where a fresh launch puts it")
    }

    // MARK: - The camera behind Settings on iPad (issue #177)

    /// The camera's layout identifier: its arrangement and how many times it changed since the
    /// camera appeared (`camera.layout.column.0`), the viewfinder's accessibility identifier.
    @MainActor
    func cameraLayout(_ app: XCUIApplication) -> String {
        app.otherElements["Viewfinder"].identifier
    }

    /// On iPad, an audit run while Settings is open as a popover leaves the camera's layout as it
    /// was (its layout identifier, picture and shutter unchanged), Settings stays a popover, and
    /// the row the test scrolled to can be scrolled back to and takes a tap (plan 3.53). Where
    /// Settings' list is after the audit isn't checked.
    ///
    /// The audit's text checks step the text size through every size, the accessibility sizes
    /// included. The camera behind the popover followed and switched to its scrolling layout and
    /// back; it now keeps its text size while Settings is open (`CameraScreen`). The layout
    /// identifier counts every change of arrangement, so a switch and back during the audit
    /// changes it too: without the held text size this test read `camera.layout.column.2` after
    /// the audit instead of `.0` (iPad Air 11-inch (M4) Simulator, iOS 27.2).
    ///
    /// Settings' own list moves under the same sweep, with and without the held text size (the
    /// row 332 and 405 points higher after the audit in the same run), at times past the
    /// popover's top edge, so its scroll position isn't compared: the test scrolls back to the
    /// row and taps it (docs/TESTING.md, "Settings over the camera on iPad").
    @MainActor
    func testAuditBehindIPadSettingsLeavesTheCameraInPlace() throws {
        guard isPad else { throw XCTSkip("Settings is a sheet on iPhone, not a popover beside the camera.") }
        let app = launch("noRAW")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        let picture = pictureFrame(app)
        let shutterFrame = shutter.frame
        let layout = cameraLayout(app)
        XCTAssertTrue(layout.hasPrefix("camera.layout.column."), "the iPad camera isn't in its column layout: \(layout)")
        openSettings(app)
        XCTAssertTrue(app.popovers.firstMatch.exists, "Settings isn't a popover")
        openAllPhotoSettings(app)
        let row = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Show Processed Marker")).firstMatch
        scrollSettings(app, to: row)
        XCTAssertEqual(row.value as? String, "1")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: false)
        settle()
        XCTAssertTrue(app.popovers.firstMatch.exists, "Settings left its popover")
        // Settings' own list moves under the audit's text-size sweep, by about 330 to 400 points,
        // which sometimes takes the row past the popover's top edge (1 run in 3): scroll back to
        // it. The camera's layout is what this test is about.
        scrollSettings(app, to: row)
        XCTAssertTrue(row.isHittable, "the row can't be scrolled back into view after the audit")
        row.switches.firstMatch.tap()
        XCTAssertEqual(row.value as? String, "0", "the tap after the audit missed the switch")
        leaveAllPhotoSettings(app)
        app.buttons["Done"].tap()
        XCTAssertTrue(shutter.appears(timeout: 10))
        XCTAssertEqual(cameraLayout(app), layout, "the camera changed its layout behind Settings")
        XCTAssertEqual(pictureFrame(app), picture, "the camera's layout changed")
        XCTAssertEqual(shutter.frame, shutterFrame, "the camera's layout changed")
    }

    /// Asserts that an element lies inside the band above the picture: below the window's top
    /// edge and above the picture's frame, not meeting it.
    @MainActor
    func assertInsideTheTopBand(_ app: XCUIApplication, _ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let frame = element.frame
        let window = app.windows.firstMatch.frame
        let picture = app.otherElements["Viewfinder"].frame
        XCTAssertGreaterThanOrEqual(frame.minY, window.minY, "above the window", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxY, picture.minY, "the indicator meets the picture", file: file, line: line)
        XCTAssertFalse(frame.intersects(picture), "the indicator meets the picture", file: file, line: line)
        XCTAssertGreaterThan(frame.height, 0, file: file, line: line)
    }
}
