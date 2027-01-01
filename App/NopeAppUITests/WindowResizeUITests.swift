import XCTest

/// The camera in an iPad window that is made smaller and larger while it shows.
extension NopeAppUITests {
    /// The screen stays inside the window after every change of its size, and nothing on it moves on its own.
    ///
    /// Made shorter, a narrow window kept the controls laid out for its earlier height: they stood 25 points
    /// above the window's upper edge, and the shutter was cut off at its lower one (375 x 703 points, iPad Pro
    /// 11-inch Simulator, iOS 27.2).
    ///
    /// It came where the window lost its height quickly, so the drags here are quick, and there are several.
    ///
    /// The Simulator opens apps in full screen: the tests turn on Windowed Apps in iPadOS's Settings and turn
    /// Full Screen Apps on again at their end.
    @MainActor
    func testAResizedWindowHoldsTheWholeCamera() throws {
        try checkResizedWindows(.portrait, tallest: 890)
    }

    /// The same with the iPad on its side, where a window is at most as high as the screen's shorter side.
    @MainActor
    func testAResizedWindowHoldsTheWholeCameraSideways() throws {
        try checkResizedWindows(.landscapeLeft, tallest: 790)
    }

    /// In Video a wide, low window answers, at several heights, and as it is made narrow again.
    ///
    /// Two measurements that differed only in their last digits drew the camera again without end there, and the
    /// app hung (1210 x 539 points, iPad Pro 11-inch Simulator, iOS 27.2). Every check below then times out.
    @MainActor
    func testAWideLowWindowAnswersInVideo() throws {
        try XCTSkipUnless(isPad, "Only iPadOS has windows")
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.orientation = .portrait
            self.chooseMultitasking("Full Screen Apps")
        }
        chooseMultitasking("Windowed Apps")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        app.buttons["cameraModeButton"].tap()
        XCTAssertTrue(app.buttons["Record"].appears(timeout: 10))
        for height: CGFloat in [530, 560, 545, 518, 506] {
            dragWindow(of: app, to: CGSize(width: 1200, height: height), velocity: .slow)
            dragWindow(of: app, to: CGSize(width: 1200, height: height), velocity: .slow)
            let asked = Date()
            XCTAssertTrue(app.buttons["Record"].isHittable, "\(height)")
            XCTAssertLessThan(Date().timeIntervalSince(asked), 5, "\(height): seconds to answer")
            assertTheWindowHoldsTheCamera(app, shutter: "Record", "Video, wide, \(height)")
            dragWindow(of: app, to: CGSize(width: 375, height: 703), velocity: .slow)
            XCTAssertTrue(app.buttons["Record"].isHittable, "narrow after \(height)")
        }
    }

    /// At an accessibility text size the camera is a list: its first line starts beside iPadOS's window buttons,
    /// in Photo and in Video, and no line moves sideways while the list scrolls under them.
    @MainActor
    func testTheFirstLineOfTheListIsBesideTheWindowButtons() throws {
        try XCTSkipUnless(isPad, "Only iPadOS has windows")
        continueAfterFailure = true
        addTeardownBlock { @MainActor in self.chooseMultitasking("Full Screen Apps") }
        chooseMultitasking("Windowed Apps")
        for isVideo in [false, true] {
            let app = launch(
                "manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedDeviceStatus", "lowBattery"] + Self.largestTextSize)
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            if isVideo {
                let mode = app.buttons["cameraModeButton"]
                scrollUntilHittable(app, mode)
                mode.tap()
                XCTAssertTrue(app.buttons["Record"].appears(timeout: 10))
            }
            let place = isVideo ? "Video" : "Photo"
            let buttons = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons
                .matching(NSPredicate(format: "identifier BEGINSWITH 'window-controls:' AND identifier ENDSWITH 'nope.dev'")).firstMatch
            let format = app.buttons
                .matching(NSPredicate(format: "identifier BEGINSWITH 'FormatStatus' OR identifier == 'videoFormatStatus'")).firstMatch
            let warning = app.buttons["Warning. Battery Low"]
            for width: CGFloat in [800, 375] {
                resizeWindow(of: app, to: CGSize(width: width, height: 703))
                let middle = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                for _ in 0..<3 { middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 250))) }
                settle()
                XCTAssertTrue(buttons.exists && format.exists && warning.exists, "\(place), \(width): the buttons, the format and the warning")
                let corner = buttons.frame, first = format.frame, second = warning.frame
                NSLog("%@", "Window buttons at the largest text size, \(place), \(width): \(corner), the format \(first), the warning \(second)")
                XCTAssertFalse(corner.intersects(first), "\(place), \(width): the buttons \(corner) cover the format \(first)")
                XCTAssertFalse(corner.intersects(second), "\(place), \(width): the buttons \(corner) cover the warning \(second)")
                func scroll(_ points: CGFloat) {
                    // The first ten points are the system's to tell a drag from a tap.
                    let end = middle.withOffset(CGVector(dx: 0, dy: -points - 10))
                    middle.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
                    settle()
                }
                // A message that isn't there takes no place: one step of space up to the picture.
                let picture = app.descendants(matching: .any)["Viewfinder"].firstMatch.frame
                XCTAssertEqual(picture.minY - second.maxY, 12, accuracy: 0.5, "\(place), \(width): the space under the warning")
                // A little, with the format still in view: a line outside the window has no place on the screen.
                scroll(20)
                XCTAssertLessThan(format.frame.minY, first.minY - 5, "\(place), \(width): the list didn't scroll")
                XCTAssertEqual(format.frame.minX, first.minX, accuracy: 0.5, "\(place), \(width): the format moved sideways")
                XCTAssertEqual(warning.frame.minX, second.minX, accuracy: 0.5, "\(place), \(width): the warning moved sideways")
                // Then until the warning is under the buttons.
                scroll(warning.frame.midY - corner.midY)
                XCTAssertLessThan(warning.frame.minY, second.minY - 50, "\(place), \(width): the list didn't scroll on")
                XCTAssertEqual(warning.frame.minX, second.minX, accuracy: 0.5, "\(place), \(width): the warning moved sideways under the buttons")
            }
            app.terminate()
        }
    }

    /// Makes a narrow window shorter four times, quickly, then low, and wide, in Photo and in Video.
    @MainActor
    private func checkResizedWindows(_ orientation: UIDeviceOrientation, tallest: CGFloat) throws {
        try XCTSkipUnless(isPad, "Only iPadOS has windows")
        continueAfterFailure = true
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.orientation = .portrait
            self.chooseMultitasking("Full Screen Apps")
        }
        chooseMultitasking("Windowed Apps")
        XCUIDevice.shared.orientation = orientation
        for isVideo in [false, true] {
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedDeviceStatus", "lowBattery"])
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            if isVideo {
                app.buttons["cameraModeButton"].tap()
                XCTAssertTrue(app.buttons["Record"].appears(timeout: 10))
            }
            func check(_ step: String) {
                assertTheWindowHoldsTheCamera(
                    app, shutter: isVideo ? "Record" : "Take Photo", "\(isVideo ? "Video" : "Photo"), \(step)")
            }
            resizeWindow(of: app, to: CGSize(width: 375, height: tallest))
            for shrink in 1...4 {
                dragWindow(of: app, to: CGSize(width: 375, height: 703), velocity: .fast)
                check("made shorter \(shrink)")
                dragWindow(of: app, to: CGSize(width: 375, height: tallest), velocity: .fast)
            }
            check("made taller")
            resizeWindow(of: app, to: CGSize(width: 375, height: 500))
            check("low")
            resizeWindow(of: app, to: CGSize(width: 800, height: 530))
            check("wide")
            assertTheStatusIsBesideTheWindowButtons(app, isVideo ? "Video" : "Photo")
            app.terminate()
        }
    }

    /// iPadOS's window buttons cover neither the format line nor a warning, which takes the line's place in Photo
    /// once the controls are hidden.
    @MainActor
    private func assertTheStatusIsBesideTheWindowButtons(_ app: XCUIApplication, _ mode: String) {
        let buttons = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'window-controls:' AND identifier ENDSWITH 'nope.dev'")).firstMatch
        XCTAssertTrue(buttons.exists, "\(mode): the window's buttons")
        let corner = buttons.frame
        let format = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'FormatStatus' OR identifier == 'videoFormatStatus'")).firstMatch
        let warning = app.buttons["Warning. Battery Low"]
        XCTAssertTrue(format.exists && warning.exists, "\(mode): the format and the warning")
        XCTAssertFalse(corner.intersects(format.frame), "\(mode): the buttons \(corner) cover the format \(format.frame)")
        XCTAssertFalse(corner.intersects(warning.frame), "\(mode): the buttons \(corner) cover the warning \(warning.frame)")
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        settle()
        XCTAssertTrue(warning.exists, "\(mode): the warning with the controls hidden")
        NSLog("%@", "Window buttons, \(mode): \(corner), the warning with the controls hidden \(warning.frame)")
        XCTAssertFalse(
            corner.intersects(warning.frame), "\(mode), controls hidden: the buttons \(corner) cover the warning \(warning.frame)")
    }

    /// Every button of the camera is inside the window, and for three seconds each stays where it is.
    @MainActor
    private func assertTheWindowHoldsTheCamera(_ app: XCUIApplication, shutter: String, _ place: String) {
        let window = app.windows.firstMatch.frame.insetBy(dx: -0.5, dy: -0.5)
        let layout = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camera.layout.'")).firstMatch
        let names = [shutter, "openPhotos", "quickMenuButton", "cameraModeButton"]
        func frames() -> [CGRect] { names.map { app.buttons[$0].frame } }
        let first = frames()
        let arrangement = layout.identifier
        NSLog("%@", "Resized window, \(place): \(window), \(arrangement), shutter \(first[0])")
        for (name, frame) in zip(names, first) {
            XCTAssertTrue(window.contains(frame), "\(place): \(name) \(frame) in \(window)")
        }
        let format = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'FormatStatus' OR identifier == 'videoFormatStatus'"))
        if format.firstMatch.exists {
            XCTAssertTrue(window.contains(format.firstMatch.frame), "\(place): the format \(format.firstMatch.frame) in \(window)")
        }
        for _ in 0..<6 {
            // Fixed wait: it checks that nothing moves during three seconds, so there is no change to wait for.
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertEqual(frames(), first, "\(place): moved on its own")
            XCTAssertEqual(layout.identifier, arrangement, "\(place): changed its layout on its own")
        }
    }

    /// Chooses how iPadOS shows apps, in its Settings.
    @MainActor
    private func chooseMultitasking(_ choice: String) {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let page = settings.staticTexts["Multitasking & Gestures"].firstMatch
        for _ in 0..<6 where !(page.exists && page.isHittable) { settings.swipeUp() }
        page.tap()
        let option = settings.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", choice)).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 10), choice)
        option.tap()
        settle()
        settings.terminate()
    }

    /// Drags the window's lower trailing corner until the window has a size, within 20 points of its height.
    @MainActor
    private func resizeWindow(of app: XCUIApplication, to size: CGSize) {
        let window = app.windows.firstMatch
        for _ in 0..<5 {
            let frame = window.frame
            if abs(frame.width - size.width) < 40, abs(frame.height - size.height) < 20 { return }
            dragWindow(of: app, to: size, velocity: .slow)
        }
        XCTAssertEqual(window.frame.height, size.height, accuracy: 20, "the window's height")
    }

    /// Drags the window's lower trailing corner once. iPadOS keeps a window's middle where it is while it has
    /// room, so its height changes by about twice the drag.
    @MainActor
    private func dragWindow(of app: XCUIApplication, to size: CGSize, velocity: XCUIGestureVelocity) {
        let window = app.windows.firstMatch
        let frame = window.frame
        let corner = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -6, dy: -6))
        corner.press(
            forDuration: 0.3,
            thenDragTo: corner.withOffset(CGVector(dx: size.width - frame.width, dy: (size.height - frame.height) / 1.94)),
            withVelocity: velocity, thenHoldForDuration: 0.5)
        settle()
    }
}
