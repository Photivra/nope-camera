import XCTest

/// UI tests for the flash and the torch (issue #38) and night mode (issue #61), against the
/// simulated backend: its wide lens has a flash and a torch; the other lenses have neither.
extension NopeAppUITests {
    /// The launch arguments that start in night mode.
    static let nightModeOn = ["-NopeSettings.isNightModeOn", "YES"]

    /// The launch arguments that start in night mode with the viewfinder tinted red.
    static let redViewfinder = nightModeOn + ["-NopeSettings.tintsViewfinderInNightMode", "YES"]

    @MainActor
    func testLightStaysOnWhileTakingPhotosAndTurnsOffFromItsPill() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        quickControl(app, "Light")
        let lightPill = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Light", "25%")).firstMatch
        XCTAssertTrue(lightPill.appears(timeout: 5), "the Light pill shows the brightness")
        closeTray(app)
        try audit(app)
        // The light stays on through a capture.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Last Photo"].appears(timeout: 10))
        XCTAssertTrue(lightPill.exists, "the light is still on after the photo")
        // A brightness from the pill's menu.
        lightPill.tap()
        let half = app.buttons["Brightness 50%"]
        XCTAssertTrue(half.appears(timeout: 5))
        half.tap()
        let halfPill = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Light", "50%")).firstMatch
        XCTAssertTrue(halfPill.appears(timeout: 5))
        // The pill stays in clean view, so the light can always be turned off in one place.
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 5))
        XCTAssertTrue(halfPill.exists)
        try audit(app)
        halfPill.tap()
        let off = app.buttons["Turn Off Light"]
        XCTAssertTrue(off.appears(timeout: 5))
        off.tap()
        XCTAssertTrue(halfPill.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testFlashMenuPillAndLensesWithoutALight() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        quickControl(app, "Flash")
        let flashOn = app.buttons["Flash On"]
        XCTAssertTrue(flashOn.appears(timeout: 5))
        flashOn.tap()
        let flashPill = app.buttons["Flash On"]
        XCTAssertTrue(flashPill.appears(timeout: 5), "the flash pill shows a flash that isn't off")
        try audit(app)
        // The steady light replaces the flash: no flash pill while the light is on.
        app.buttons["Light"].tap()
        let lightPill = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Light", "25%")).firstMatch
        XCTAssertTrue(lightPill.appears(timeout: 5))
        XCTAssertFalse(flashPill.exists)
        closeTray(app)
        lightPill.tap()
        app.buttons["Turn Off Light"].tap()
        // The pill's action turns the flash off.
        XCTAssertTrue(flashPill.appears(timeout: 5))
        flashPill.tap()
        XCTAssertTrue(flashPill.waitForNonExistence(timeout: 5))
        // The ultra wide has neither: Q doesn't offer them.
        closeTray(app)
        app.buttons["Ultra Wide"].tap()
        quickMenuButton(app).tap()
        XCTAssertTrue(app.buttons["Hide Controls"].appears(timeout: 5))
        XCTAssertFalse(app.buttons["Light"].exists)
        XCTAssertFalse(app.buttons["Flash"].exists)
        XCTAssertTrue(app.buttons["Night Mode"].exists)
    }

    @MainActor
    func testRefusedLightIsExplainedAndCanBeCleared() throws {
        let app = launch("lightUnavailable")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        quickControl(app, "Light")
        let warning = app.buttons["Warning. Light Unavailable"]
        XCTAssertTrue(warning.appears(timeout: 5))
        XCTAssertTrue((warning.value as? String)?.contains("didn't allow it") == true)
        try audit(app)
        // Turning the switch off clears the warning.
        app.buttons["Light"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testNightModeFromTheTrayIsRedOnBlack() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedViewfinder", "white"])
        continuePastFirstRun(app)
        XCTAssertGreaterThan(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0, "the check sees white")
        quickControl(app, "Night Mode")
        XCTAssertTrue(app.buttons["Night Mode"].isSelected)
        closeTray(app)
        // The status bar's band too: the camera hides the bar in Night Mode (issue #176).
        XCTAssertEqual(nonRedPixelsWithTheTopBand(app, outside: app.otherElements["Viewfinder"].frame), 0, "white, blue or other colors remain")
        // The viewfinder keeps its natural colors by default.
        XCTAssertEqual(centerColor(app, of: app.otherElements["Viewfinder"].frame), .white)
        try audit(app)
    }

    /// What's in This Photo is red on black in night mode, as the camera's other sheets are.
    @MainActor
    func testNightModeCameraWithPhotoWarningAndLight() throws {
        let app = launch("signingFails", extraArguments: Self.signingOn + Self.nightModeOn)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.buttons["Warning. Not Signed"].appears(timeout: 10))
        quickControl(app, "Light")
        XCTAssertTrue(app.buttons["Light"].firstMatch.appears(timeout: 5))
        XCTAssertEqual(nonRedPixelsWithTheTopBand(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        app.terminate()

        let large = launch("signingFails", extraArguments: Self.signingOn + Self.nightModeOn + Self.largestTextSize)
        XCTAssertTrue(large.buttons["Take Photo"].appears(timeout: 10))
        try auditScrollingScreen(large)
    }

    @MainActor
    func testRedViewfinderOption() throws {
        let app = launch("photosDenied", extraArguments: Self.redViewfinder + ["-NopeSimulatedViewfinder", "white"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        settle()
        // White through Red Viewfinder's table: its capped red.
        XCTAssertEqual(centerColor(app, of: app.otherElements["Viewfinder"].frame), .dimRed)
    }

    /// The viewfinder is drawn behind the camera interface in every mode, so it stays the same
    /// view when night mode changes; in the scrolling layout it must still move with the
    /// picture.
    ///
    /// The manual controls list is shown so the scrolling layout is taller than the screen on
    /// the iPad too: without it, a portrait iPad fits the whole layout at the largest text size,
    /// so a drag only bounced and the picture returned to where it was.
    @MainActor
    func testViewfinderFollowsThePictureInTheScrollingLayout() throws {
        let app = launch(
            "manual",
            extraArguments: Self.largestTextSize + ["-NopeSettings.showsManualControls", "YES", "-NopeSimulatedViewfinder", "white"])
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 10))
        settle()
        let before = viewfinder.frame
        XCTAssertEqual(centerColor(app, of: before), .white)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)))
        settle()
        let after = viewfinder.frame
        XCTAssertLessThan(after.minY, before.minY - 40, "the layout scrolled")
        // The white picture is where the viewfinder element is now, and not below it, where it
        // was before the scroll.
        let visible = after.intersection(app.windows.firstMatch.frame)
        XCTAssertEqual(centerColor(app, of: visible), .white)
        let below = CGRect(x: after.minX, y: after.maxY + 8, width: after.width, height: 2)
        XCTAssertNotEqual(centerColor(app, of: below), .white)
    }

    @MainActor
    func testNightModeSettingsScreensPassAccessibilityAudits() throws {
        let app = launch("photosDenied", extraArguments: Self.nightModeOn)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        openSettings(app)
        let tint = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Red Viewfinder")).firstMatch
        // Short drags inside Settings, not swipes across the app: on iPad the Night Mode sheet
        // shows about 390 points of the list, and a swipe flung the lazy list past the row.
        // Each drag moves the list 150 points, from 300 to 150 points under Settings' bar.
        let bar = app.navigationBars["Settings"].frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        var drags = 0
        while !(tint.exists && tint.isHittable) && drags < 40 {
            origin.withOffset(CGVector(dx: bar.midX, dy: bar.maxY + 300))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: bar.midX, dy: bar.maxY + 150)))
            drags += 1
        }
        XCTAssertTrue(tint.exists && tint.isHittable, "the Red Viewfinder option shows while night mode is on")
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "white, blue or other colors remain in Settings")
        app.buttons["Done"].tap()
        // As in testSettingsScreensPassAccessibilityAudits: Dynamic Type is checked at the
        // largest size below.
        try auditSettingsScreens(app, checksDynamicType: false)
    }

    // The largest text size and right to left are separate tests: together with the default
    // size they took 770 seconds in one CI test (build 43786103024), most of a shard.

    @MainActor
    func testNightModeSettingsScreensAtTheLargestTextSize() throws {
        let large = launch("photosDenied", extraArguments: Self.nightModeOn + Self.largestTextSize)
        XCTAssertTrue(large.buttons["Take Photo"].appears(timeout: 10))
        try auditSettingsScreens(large, checksContrast: !isPad) { Self.isMeasuredHonestyHeadingFinding($0, in: large) }
    }

    @MainActor
    func testNightModeSettingsScreensRightToLeft() throws {
        let rightToLeft = launch("photosDenied", extraArguments: Self.nightModeOn + Self.rightToLeft)
        XCTAssertTrue(rightToLeft.buttons["Take Photo"].appears(timeout: 10))
        try auditSettingsScreens(rightToLeft, checksDynamicType: false, checksContrast: !isPad)
    }

    /// The Details in Each File footer and header (Choose Details before 1.0.0), which the
    /// audit's Dynamic Type check is not asked about (``NopeAppUITests/measuredDynamicTypeLabels``),
    /// are measured here instead: each is larger at every one of the nine text sizes than at the
    /// size before, in night mode, where Settings is a sheet on iPad too.
    @MainActor
    func testChooseDetailsTextGrowsAtEveryTextSize() throws {
        // The master switch's title isn't measured here since 1.0.0: in night mode its row is the
        // switch (NightModeSwitch), whose title has no element of its own and whose row keeps its
        // height until the title wraps. It is measured in the light setting
        // (testDetailsSwitchTextsGrowAtEveryTextSize).
        let labels = Self.measuredNightDetailsLabels
        var previous: [String: CGFloat] = [:]
        try atEveryTextSize { size in
            // Opened at launch: the page is opened by tapping in the Settings audit tests.
            launchOnSettingsPage(
                "photosDenied", page: "settings.details", title: "Details in Each File", extraArguments: Self.nightModeOn + size)
        } measure: { app, category in
            for label in labels {
                // "Location" is also the switch's title; the header is the first match, above it.
                // Not a subscript: XCUITest refuses an identifier longer than 128 characters.
                let text = app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
                // At the largest sizes on a 375 by 667 point iPhone (SE, 3rd generation) the
                // header is below the list's lower edge, and the list makes no element for a row
                // it hasn't laid out: drag it into view, a short step at a time.
                var drags = 0
                while !text.appears(timeout: 2) && drags < 6 {
                    let list = app.windows.firstMatch
                    list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(
                        forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
                        withVelocity: .slow, thenHoldForDuration: 0.3)
                    drags += 1
                }
                XCTAssertTrue(text.exists, "\(label) at \(category)")
                // The text's area: a line that wraps gets narrower and taller.
                let area = text.frame.width * text.frame.height
                TextSizeRun.record(label, at: category, text.frame.size)
                if let before = previous[label] {
                    XCTAssertGreaterThan(area, before, "\(label) isn't larger at \(category) than at the size before")
                }
                previous[label] = area
            }
        }
    }

    /// The master switch's title and the Location switch's explanation on Details in Each File
    /// (``NopeAppUITests/measuredLightDetailsLabels``; issue #340), which the audit's Dynamic Type
    /// check is not asked about, are measured here instead: each is larger at every one of the nine
    /// text sizes than at the size before.
    @MainActor
    func testDetailsSwitchTextsGrowAtEveryTextSize() throws {
        var areas: [String: [CGFloat]] = [:]
        try atEveryTextSize { size in
            // Opened at launch: the page is opened by tapping in the Settings audit tests.
            launchOnSettingsPage("photosDenied", page: "settings.details", title: "Details in Each File", extraArguments: size)
        } measure: { app, category in
            for label in Self.measuredLightDetailsLabels {
                let text = app.staticTexts[label].firstMatch
                // At the largest sizes the explanation can start below the list's lower edge, and
                // the list makes no element for a row it hasn't laid out: scroll it into view.
                if !text.appears(timeout: 2) { scrollSettings(app, to: text) }
                XCTAssertTrue(text.exists, "\(label) at \(category)")
                TextSizeRun.record(label, at: category, text.frame.size)
                areas[label, default: []].append(text.frame.width * text.frame.height)
            }
        }
        for label in Self.measuredLightDetailsLabels {
            let grown = areas[label] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, label)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(label) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    // MARK: - Pixels

    /// A color class of a sampled pixel.
    enum PixelColor: Equatable {
        /// Red only, bright: green and blue near zero.
        case red
        /// Red only, dimmed: green and blue near zero, red neither dark nor bright. Red
        /// Viewfinder's table caps its brightest red below full red (decision 204 (a); its cap
        /// is a placeholder until device check 8, half of full red now).
        case dimRed
        /// All three channels high.
        case white
        /// Anything else.
        case other
    }

    /// The status bar's height, in points: the system draws it, outside the app's views. The
    /// camera hides it in Night Mode (issue #176), so the camera's checks count this band too
    /// (``nonRedPixelsWithTheTopBand(_:outside:)``); the other screens' checks still leave it out.
    private static var statusBarHeight: CGFloat { 60 }

    /// The band at the bottom where the system draws the home indicator, which is skipped: night
    /// mode hides it (`persistentSystemOverlays`), but the system shows it again for a few
    /// seconds after a swipe, such as the one that scrolls the quick-controls tray to a later
    /// item.
    private static var homeIndicatorHeight: CGFloat { 20 }

    /// The window's bottom trailing corner, where iPadOS draws the window's resize handle: a
    /// gray arc of the system's, outside the app's views, so night mode's red can't reach it
    /// (seen in the night mode screenshot on the iPad Simulator, iOS 27.2).
    /// `persistentSystemOverlays(.hidden)` hides it only after a delay. Empty on iPhone.
    @MainActor
    func windowCorner(_ app: XCUIApplication) -> CGRect {
        guard isPad else { return .null }
        let window = app.windows.firstMatch.frame
        let side: CGFloat = 40
        return CGRect(x: window.maxX - side, y: window.maxY - side, width: side, height: side)
    }

    /// Counts sampled screen pixels outside a frame (and below the status bar) that aren't
    /// black or red: any white, green or blue light. Samples every fourth point. On iPad the
    /// system's window corner control is left out too (``windowCorner(_:)``; docs/TESTING.md).
    @MainActor
    func nonRedPixels(_ app: XCUIApplication, outside excluded: CGRect) -> Int {
        // Anti-aliased edges and the system's glass highlights mix in a little green and blue;
        // a pixel counts when green or blue is more than a quarter of its red (and visible).
        nonRedPixels(app, outsideAll: [excluded])
    }

    /// Counts sampled screen pixels outside several frames (and below the status bar) that
    /// aren't black or red, as the one-frame `nonRedPixels(_:outside:)` does, and, on iPad,
    /// outside the system's window corner control (``windowCorner(_:)``).
    @MainActor
    func nonRedPixels(_ app: XCUIApplication, outsideAll excluded: [CGRect]) -> Int {
        countPixels(app, outside: excluded + [windowCorner(app)], test: Self.isNotRed)
    }

    /// Counts sampled screen pixels outside a frame that aren't black or red, as
    /// ``nonRedPixels(_:outside:)`` does, with the status bar's band counted too: the camera
    /// hides the status bar in Night Mode and draws its own red time and battery there (issue
    /// #176), so nothing in that band may be white.
    @MainActor
    func nonRedPixelsWithTheTopBand(_ app: XCUIApplication, outside excluded: CGRect) -> Int {
        countPixels(app, outside: [excluded, windowCorner(app)], from: 0, test: Self.isNotRed)
    }

    /// Counts the pixels inside a frame that aren't black or red, sampled every point, by the
    /// rule of ``nonRedPixels(_:outside:)``; -1 when the screenshot can't be read.
    @MainActor
    func nonRedPixels(_ app: XCUIApplication, inside frame: CGRect) -> Int {
        countPixels(app, inside: frame, test: Self.isNotRed)
    }

    /// Counts the visibly red pixels inside a frame, sampled every point: red high, green and
    /// blue low. -1 when the screenshot can't be read.
    @MainActor
    func redPixels(_ app: XCUIApplication, inside frame: CGRect) -> Int {
        countPixels(app, inside: frame) { red, green, blue in red > 96 && max(green, blue) < 24 }
    }

    /// Whether a pixel isn't black or red: green or blue more than a quarter of its red, and
    /// visible. Anti-aliased edges and the system's glass highlights mix in a little green and
    /// blue, which this allows.
    private static func isNotRed(_ red: Int, _ green: Int, _ blue: Int) -> Bool {
        max(green, blue) > max(24, red / 4)
    }

    /// At the largest text size the camera scrolls, and the viewfinder, drawn behind the
    /// interface, stays inside the scroll view: no yellow from a pure yellow viewfinder shows in
    /// the pinned shutter row or above the scroll view, before or after scrolling the picture
    /// past the top. It ran into the shutter row on short screens (iPhone SE, the iPhone Duo's
    /// outer display) and past the top when scrolled.
    @MainActor
    func testViewfinderStaysInsideTheScrollingLayout() throws {
        let app = launch(
            "manual",
            extraArguments: ["-NopeSettings.showsManualControls", "YES", "-NopeSimulatedViewfinder", "yellow"]
                + Self.largestTextSize)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let scrollView = app.scrollViews.firstMatch
        XCTAssertTrue(scrollView.appears(timeout: 5))
        XCTAssertGreaterThan(yellowPixels(app, outside: scrollView.frame), -1)
        XCTAssertEqual(yellowPixels(app, outside: scrollView.frame), 0, "the viewfinder shows outside the scroll view")
        // Scroll the picture partly past the scroll view's top edge.
        let start = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.6))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -250)))
        XCTAssertEqual(yellowPixels(app, outside: scrollView.frame), 0, "the scrolled viewfinder shows outside the scroll view")
    }

    /// In right-to-left layout the viewfinder, drawn behind the interface, fills the picture's
    /// frame and nothing else. Beside the control column (iPad) it was drawn a column's width
    /// to the left, under the column, which left the picture's right edge black; the warning
    /// chips then crossed the picture's edge, and their contrast audit failed on some runs.
    @MainActor
    func testViewfinderFillsThePictureRightToLeft() throws {
        let app = launch("manual", extraArguments: Self.rightToLeft + ["-NopeSimulatedViewfinder", "yellow"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 5))
        let frame = viewfinder.frame
        XCTAssertEqual(yellowPixels(app, outside: frame), 0, "the viewfinder shows outside the picture's frame")
        // Halfway down, just inside each side edge, where no control is drawn over the picture.
        XCTAssertTrue(isYellow(app, at: CGPoint(x: frame.minX + 8, y: frame.midY)), "the picture's left edge isn't the viewfinder")
        XCTAssertTrue(isYellow(app, at: CGPoint(x: frame.maxX - 8, y: frame.midY)), "the picture's right edge isn't the viewfinder")
    }

    /// Whether the screen is pure yellow (the simulated yellow viewfinder) at a point.
    @MainActor
    private func isYellow(_ app: XCUIApplication, at point: CGPoint) -> Bool {
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = Pixels(image) else { return false }
        let (red, green, blue) = pixels.color(x: Int(point.x * image.scale), y: Int(point.y * image.scale))
        return red > 200 && green > 200 && blue < 60
    }

    /// Counts sampled pure yellow pixels (the simulated yellow viewfinder) outside a frame, or
    /// -1 when the screenshot can't be read.
    @MainActor
    private func yellowPixels(_ app: XCUIApplication, outside frame: CGRect) -> Int {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = Pixels(image) else { return -1 }
        let scale = image.scale
        let size = app.windows.firstMatch.frame.size
        // A point's margin inside the frame's edges, for anti-aliasing.
        let inside = frame.insetBy(dx: -1, dy: -1)
        var count = 0
        for y in stride(from: CGFloat(0), to: size.height, by: 4) {
            for x in stride(from: CGFloat(0), to: size.width, by: 4) where !inside.contains(CGPoint(x: x, y: y)) {
                let (red, green, blue) = pixels.color(x: Int(x * scale), y: Int(y * scale))
                if red > 200, green > 200, blue < 60 { count += 1 }
            }
        }
        return count
    }

    /// Closes Q, the quick menu that replaced the quick-controls tray, if it is open.
    @MainActor
    func closeTray(_ app: XCUIApplication) {
        let quick = quickMenuButton(app)
        guard quick.exists, quick.isSelected else { return }
        quick.tap()
        _ = app.descendants(matching: .any)["quickMenu"].waitForNonExistence(timeout: 5)
    }

    /// Counts sampled pixels of a screenshot that match a test.
    ///
    /// - Parameter top: Where the sampling starts, in points: below the status bar by default.
    @MainActor
    private func countPixels(
        _ app: XCUIApplication, outside excluded: [CGRect], from top: CGFloat = statusBarHeight, test: (Int, Int, Int) -> Bool
    ) -> Int {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = Pixels(image) else { return -1 }
        let scale = image.scale
        var count = 0
        let size = app.windows.firstMatch.frame.size
        for y in stride(from: top, to: size.height - Self.homeIndicatorHeight, by: 4) {
            for x in stride(from: CGFloat(0), to: size.width, by: 4) where !excluded.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) {
                let (red, green, blue) = pixels.color(x: Int(x * scale), y: Int(y * scale))
                if test(red, green, blue) { count += 1 }
            }
        }
        return count
    }

    /// Counts the light pixels in the band along the screen's top edge, as it is now: no wait for
    /// animations, so a test can sample the screen while it changes (a turn of the iPad in Night
    /// Mode, issue #176). A light pixel has green and blue above 100, as the system status bar's
    /// white or gray text and symbols do; Night Mode's red and black and the simulated
    /// viewfinder's dark gray never do. The screenshot is drawn upright first, so the band is the
    /// top of the screen as the person holds it. Sampled every point; -1 when the screenshot can't
    /// be read.
    ///
    /// - Parameter height: The band's height, in points.
    @MainActor
    func lightPixelsInTheTopBandNow(height: CGFloat) -> Int {
        let screenshot = XCUIScreen.main.screenshot().image
        let format = UIGraphicsImageRendererFormat()
        format.scale = screenshot.scale
        let image = UIGraphicsImageRenderer(size: screenshot.size, format: format).image { _ in
            screenshot.draw(at: .zero)
        }
        guard let pixels = Pixels(image) else { return -1 }
        let scale = image.scale
        var count = 0
        for y in stride(from: CGFloat(0), to: height, by: 1) {
            for x in stride(from: CGFloat(0), to: image.size.width, by: 1) {
                let (_, green, blue) = pixels.color(x: Int(x * scale), y: Int(y * scale))
                if min(green, blue) > 100 { count += 1 }
            }
        }
        return count
    }

    /// How far apart the lightest and the darkest pixel in a place are, on the display of a size, sampled
    /// every point.
    ///
    /// - Parameters:
    ///   - frame: The place, in the display's points.
    ///   - size: The display's size in points; the iPhone Duo has two displays.
    /// - Returns: The difference, from 0 to 255, or `nil` when no display has the size.
    @MainActor
    func brightnessRange(in frame: CGRect, ofTheScreenSized size: CGSize) -> Int? {
        for screen in XCUIScreen.screens {
            let screenshot = screen.screenshot().image, own = screenshot.size
            // The bar's size stays upright while the open iPhone Duo is held like a book.
            guard abs(min(own.width, own.height) - min(size.width, size.height)) < 2,
                abs(max(own.width, own.height) - max(size.width, size.height)) < 2
            else { continue }
            // Drawn upright first, so the place is where the person sees it.
            let format = UIGraphicsImageRendererFormat()
            format.scale = screenshot.scale
            let image = UIGraphicsImageRenderer(size: own, format: format).image { _ in screenshot.draw(at: .zero) }
            guard let pixels = Pixels(image) else { continue }
            // XCTest gives the picture of the open iPhone Duo held upright upside down (iOS 27.2 Simulator),
            // so the place is looked up there from the other end too.
            let isOpenAndUpright = XCUIScreen.screens.count > 1 && own.width > 500 && own.height > own.width
            let turned = CGRect(x: own.width - frame.maxX, y: own.height - frame.maxY, width: frame.width, height: frame.height)
            return (isOpenAndUpright ? [frame, turned] : [frame]).map { place in
                var values: [Int] = []
                for y in stride(from: place.minY, to: place.maxY, by: 1) {
                    for x in stride(from: place.minX, to: place.maxX, by: 1) {
                        let (red, green, blue) = pixels.color(x: Int(x * image.scale), y: Int(y * image.scale))
                        values.append(max(Int(red), Int(green), Int(blue)))
                    }
                }
                return (values.max() ?? 0) - (values.min() ?? 0)
            }.max()
        }
        return nil
    }

    /// Counts the pixels inside a frame that match a test, sampled every point.
    @MainActor
    private func countPixels(_ app: XCUIApplication, inside frame: CGRect, test: (Int, Int, Int) -> Bool) -> Int {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = Pixels(image) else { return -1 }
        let scale = image.scale
        var count = 0
        for y in stride(from: frame.minY, to: frame.maxY, by: 1) {
            for x in stride(from: frame.minX, to: frame.maxX, by: 1) {
                let (red, green, blue) = pixels.color(x: Int(x * scale), y: Int(y * scale))
                if test(red, green, blue) { count += 1 }
            }
        }
        return count
    }

    /// Counts the pixels of text or symbols inside a frame, sampled every point: pixels whose
    /// red, green or blue differs by more than 60 from the background, read at the middle of the
    /// frame's top edge (3 points in, where a vertically centered row draws nothing). Returns -1
    /// when the screenshot can't be read.
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - frame: The region to count, such as half of a list row.
    ///   - background: The point whose color is the background, such as the row's top middle.
    @MainActor
    func inkPixels(_ app: XCUIApplication, in frame: CGRect, background: CGPoint) -> Int {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = Pixels(image) else { return -1 }
        let scale = image.scale
        let paper = pixels.color(x: Int(background.x * scale), y: Int(background.y * scale))
        var count = 0
        for y in stride(from: frame.minY, to: frame.maxY, by: 1) {
            for x in stride(from: frame.minX, to: frame.maxX, by: 1) {
                let (red, green, blue) = pixels.color(x: Int(x * scale), y: Int(y * scale))
                if max(abs(red - paper.0), abs(green - paper.1), abs(blue - paper.2)) > 60 { count += 1 }
            }
        }
        return count
    }

    /// The color class of the pixel at the center of a frame.
    @MainActor
    func centerColor(_ app: XCUIApplication, of frame: CGRect) -> PixelColor {
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = Pixels(image) else { return .other }
        let (red, green, blue) = pixels.color(x: Int(frame.midX * image.scale), y: Int(frame.midY * image.scale))
        if min(red, green, blue) > 230 { return .white }
        if red > 230 && max(green, blue) < 24 { return .red }
        if red > 60 && max(green, blue) < 24 { return .dimRed }
        return .other
    }
}

/// A screenshot's pixels as 8-bit sRGB, for sampling colors.
private struct Pixels {
    /// The bytes, four per pixel (red, green, blue, alpha).
    let bytes: [UInt8]
    /// The width in pixels.
    let width: Int
    /// The height in pixels.
    let height: Int

    /// Draws the image into an sRGB bitmap.
    ///
    /// - Parameter image: The screenshot.
    init?(_ image: UIImage) {
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
        self.width = width
        self.height = height
    }

    /// The color at a pixel, clamped to the image.
    ///
    /// - Parameters:
    ///   - x: The column, from the left.
    ///   - y: The row, from the top.
    func color(x: Int, y: Int) -> (Int, Int, Int) {
        let index = (min(max(y, 0), height - 1) * width + min(max(x, 0), width - 1)) * 4
        return (Int(bytes[index]), Int(bytes[index + 1]), Int(bytes[index + 2]))
    }
}
