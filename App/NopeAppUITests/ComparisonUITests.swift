import XCTest

/// UI tests for the comparison shot (issue #55) against the simulated backend: the Compare switch,
/// its pill and hint, the compare view's pictures and its details list, the failure of the second
/// photo, and accessibility audits of each state at the default and largest text sizes,
/// right-to-left and in night mode.
extension NopeAppUITests {
    /// The width of Details in the Compare bar at the default text size, outside Night Mode, in
    /// points: 61.7 on the iPhone 18 Pro Simulator and 62 on the iPad Air 11-inch (M4) (iOS 27.2),
    /// the word and its 4-point inset a side, rounded up.
    static let compareDetailsDefaultWidth: CGFloat = 62

    /// Allows the camera in the `allow` scenario and waits for the shutter.
    @MainActor
    private func allowCamera(_ app: XCUIApplication) {
        let allow = app.buttons["Continue"]
        if allow.appears(timeout: 10) { allow.tap() }
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
    }

    /// Turns Compare on from Q, closes Q (its panel covers the hints on the picture's lower
    /// edge), checks the hint, and takes the photos.
    @MainActor
    private func takeComparisonShot(_ app: XCUIApplication) {
        quickControl(app, "Compare")
        closeTray(app)
        XCTAssertTrue(
            element(app, containing: "Two photos are taken, a moment apart.").appears(timeout: 5))
        app.buttons["Take Photo"].tap()
    }

    /// Waits for the compare view's Pictures tab.
    @MainActor
    private func waitForPictures(_ app: XCUIApplication) -> XCUIElement {
        let picture = app.descendants(matching: .any)["ComparisonPicture"]
        XCTAssertTrue(picture.appears(timeout: 20))
        return picture
    }

    /// Closes the compare view with Done and waits until it is gone.
    @MainActor
    private func closeComparison(_ app: XCUIApplication) {
        let view = app.descendants(matching: .any)["Comparison"]
        app.navigationBars.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(view.waitForNonExistence(timeout: 10), app.debugDescription)
        // The camera's elements come back once the dismissal has finished.
        settle()
    }

    /// RAW only, the default (issue #80): the compare view shows the DNG next to the phone's
    /// version, and its details compare the DNG's metadata.
    @MainActor
    func testComparisonOfARAWOnlyPhotoPassesTheAudit() throws {
        let app = launch("allow")
        allowCamera(app)
        takeComparisonShot(app)
        _ = waitForPictures(app)
        try audit(app)
        app.buttons["Details"].tap()
        XCTAssertTrue(app.staticTexts[deviceText("Only in Phone Version", iPad: "Only in iPad Version")].appears(timeout: 5))
        try audit(app)
        closeComparison(app)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
    }

    @MainActor
    func testComparisonShotShowsBothPicturesAndTheirDetails() throws {
        let app = launch("allow")
        allowCamera(app)
        takeComparisonShot(app)
        let picture = waitForPictures(app)
        XCTAssertTrue(app.staticTexts[deviceText("Phone Processing", iPad: "iPad Processing")].exists)
        XCTAssertTrue(element(app, containing: "Not saved: it is discarded when you close this view.").exists)
        XCTAssertEqual(picture.value as? String, deviceText("Split: 50% this app, 50% phone processing", iPad: "Split: 50% this app, 50% iPad processing"))
        XCTAssertTrue(app.buttons["Split"].isSelected)
        try audit(app)

        // The divider has a slider (and is adjustable with VoiceOver), and each full picture has
        // its own button.
        app.sliders["Divider"].adjust(toNormalizedSliderPosition: 0.8)
        // The picture's value follows the slider a moment later; on the CI runner it was read
        // before it had changed.
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "Split: 8"), object: picture)],
                timeout: 10) == .completed,
            String(describing: picture.value))
        app.buttons["This App Only"].tap()
        XCTAssertTrue(app.buttons["This App Only"].isSelected)
        XCTAssertEqual(picture.value as? String, "This App Only")
        let phoneOnly = deviceText("Phone Only", iPad: "iPad Only")
        app.buttons[phoneOnly].tap()
        XCTAssertEqual(picture.value as? String, phoneOnly)
        app.buttons["Zoom In"].tap()
        XCTAssertEqual(app.buttons["Zoom Out"].value as? String, "2×")
        try audit(app)

        // The metadata, grouped, with the identifying value hidden until asked.
        app.buttons["Details"].tap()
        XCTAssertTrue(app.staticTexts[deviceText("Only in Phone Version", iPad: "Only in iPad Version")].appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Make").exists)
        try audit(app)
        let uniqueID = element(app, containing: "ImageUniqueID")
        let show = app.buttons["Show Value"].firstMatch
        // Slow drags that hold at the end, not swipes: a swipe's fling kept the list moving, so on
        // the iPad runner Show Value was found hittable and had scrolled away when it was tapped.
        // Down the list first, then back up: the audit can leave the list below Show Value, where
        // more drags down never find it (iPhone, iOS 27.2).
        func scrollToShowValue() {
            for distance in [-250.0, 250.0] {
                var drags = 0
                while !(uniqueID.exists && show.exists && show.isHittable) && drags < 12 {
                    let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: distance < 0 ? 0.7 : 0.4))
                    start.press(
                        forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                        withVelocity: .slow, thenHoldForDuration: 0.3)
                    drags += 1
                }
            }
            settle()
        }
        scrollToShowValue()
        XCTAssertTrue(show.isHittable, "Show Value isn't on screen")
        XCTAssertFalse(element(app, containing: "0A1B2C3D4E5F6071").exists)
        try audit(app, afterScrolling: true)
        // The audit can scroll the list while it measures; Show Value is brought back first.
        scrollToShowValue()
        show.tap()
        XCTAssertTrue(element(app, containing: "0A1B2C3D4E5F6071").appears(timeout: 5))

        // Done discards the comparison. That only nope.'s photo is saved is checked by the unit
        // tests (ComparisonTests), which see what reaches the library.
        closeComparison(app)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["ComparisonPicture"].exists)

        // The pill turns Compare off, and the hint goes with it.
        app.buttons["Compare"].firstMatch.tap()
        let turnOff = app.buttons["Turn Off Compare"]
        if turnOff.appears(timeout: 3) { turnOff.tap() }
        XCTAssertFalse(element(app, containing: "Two photos are taken, a moment apart.").appears(timeout: 3))
    }

    @MainActor
    func testCompareViewAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("allow", extraArguments: arguments)
            allowCamera(app)
            takeComparisonShot(app)
            _ = waitForPictures(app)
            try audit(app, afterScrolling: true)
            // Details is bar text, which grows only within the bar's limit; its Dynamic Type
            // finding is set aside (`isCompareBarTextFinding`) because this measures it: at the
            // largest size it is wider than at the default size (61.7 points on the iPhone 18
            // Pro, 62 on the iPad Air 11-inch (M4); 72.7 and 73 at the largest) and 44 high.
            let details = app.navigationBars["Compare"].buttons["Details"]
            NSLog("Details in the Compare bar, %@: %@", arguments.joined(separator: " "), String(describing: details.frame))
            if arguments == Self.largestTextSize {
                XCTAssertGreaterThan(details.frame.width, Self.compareDetailsDefaultWidth, "Details didn't grow at the largest text size")
                XCTAssertGreaterThanOrEqual(details.frame.height, Self.barButtonMinimumSide - 0.5)
            }
            details.tap()
            XCTAssertTrue(app.navigationBars["Details"].appears(timeout: 5))
            try audit(app, afterScrolling: true)
            app.terminate()
        }
    }

    /// Whether the system's glass is drawn behind a bar button: the most common color inside the
    /// button's frame differs from the bar's own color, read halfway between the button and the
    /// title, by more than ``glassEdgeDifference`` in red, green or blue.
    ///
    /// - Returns: `nil` when the screen can't be read.
    @MainActor
    private func hasGlass(_ app: XCUIApplication, _ button: XCUIElement, title: XCUIElement) -> Bool? {
        func mostCommon(in frame: CGRect) -> [Int]? {
            guard let pixels = themePixels(app, in: frame) else { return nil }
            var counts: [[Int]: Int] = [:]
            for index in 0..<(pixels.width * pixels.height) {
                let offset = index * 4
                counts[[Int(pixels.bytes[offset]), Int(pixels.bytes[offset + 1]), Int(pixels.bytes[offset + 2])], default: 0] += 1
            }
            return counts.max { $0.value < $1.value }?.key
        }
        let frame = button.frame, titleFrame = title.frame
        // The gap between the button and the title, on whichever side of it the title is.
        let gapX = frame.midX < titleFrame.midX ? (frame.maxX + titleFrame.minX) / 2 : (frame.minX + titleFrame.maxX) / 2
        guard let inside = mostCommon(in: frame),
            let bar = mostCommon(in: CGRect(x: gapX - 2, y: titleFrame.midY - 2, width: 4, height: 4))
        else { return nil }
        NSLog("Glass check %@: inside %@, bar %@", button.label, inside.description, bar.description)
        return zip(inside, bar).contains { abs($0.0 - $0.1) > Self.glassEdgeDifference }
    }

    /// The width of the system's glass behind a bar button, from a screenshot: along a row
    /// through the button's center, from 16 points before the button to 16 points after it, the
    /// first and last pixel that differs from the bar's own color (read as in ``hasGlass``) by
    /// more than ``glassEdgeDifference``, which finds the glass's outline. A row, not a square
    /// as ``glassSize`` reads, so a word wider than 52 points is measured whole and the status
    /// bar above isn't read.
    ///
    /// - Returns: `nil` when the screen can't be read.
    @MainActor
    private func glassWidth(_ app: XCUIApplication, _ button: XCUIElement, title: XCUIElement) -> CGFloat? {
        let frame = button.frame, titleFrame = title.frame
        let gapX = frame.midX < titleFrame.midX ? (frame.maxX + titleFrame.minX) / 2 : (frame.minX + titleFrame.maxX) / 2
        let minX = max(0, frame.minX - 16), maxX = min(app.frame.maxX, frame.maxX + 16)
        guard let row = themePixels(app, in: CGRect(x: minX, y: frame.midY - 1, width: maxX - minX, height: 2)),
            let barPixel = themePixels(app, in: CGRect(x: gapX - 1, y: titleFrame.midY - 1, width: 2, height: 2))
        else { return nil }
        let bar = [Int(barPixel.bytes[0]), Int(barPixel.bytes[1]), Int(barPixel.bytes[2])]
        let columns = (0..<row.width).filter { column in
            let offset = column * 4
            return zip([Int(row.bytes[offset]), Int(row.bytes[offset + 1]), Int(row.bytes[offset + 2])], bar)
                .contains { abs($0.0 - $0.1) > Self.glassEdgeDifference }
        }
        guard let first = columns.first, let last = columns.last else { return 0 }
        return CGFloat(last - first + 1) * (maxX - minX) / CGFloat(row.width)
    }

    /// The narrowest the glass around Details may be outside Night Mode, in points: the design's
    /// prototype, with the default button style, measured about 66; the plain style without an
    /// inset measured 61.7, the word 4.7 points from the capsule's ends.
    static let compareDetailsMinimumGlassWidth: CGFloat = 64

    /// Taps 20 points below an element's center: outside a 36-point mark, inside a 44-point target.
    @MainActor
    private func tapBelowCenter(_ app: XCUIApplication, _ element: XCUIElement) {
        let frame = element.frame
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY + 20)).tap()
    }

    /// The Compare bar and the Details page's bar in one appearance (issue #242's measuring):
    /// Details is the word, readable on the glass; the Details page
    /// has back, "?" and Done (decision 128); in Night Mode neither Details nor the back button
    /// has the system's glass, as the "?" hasn't.
    ///
    /// - Returns: What fails, one line each.
    @MainActor
    private func measureCompareBars(_ name: String, appearance: XCUIDevice.Appearance, arguments: [String], opensHelp: Bool) -> [String] {
        useAppearance(appearance)
        let app = launch("allow", extraArguments: arguments)
        allowCamera(app)
        takeComparisonShot(app)
        _ = waitForPictures(app)
        let isNightMode = name.hasPrefix("Night Mode")
        let isRightToLeft = Self.rightToLeft.allSatisfy(arguments.contains)
        var problems = measureBar(app, title: "Compare", expected: ["Details", "help.button.screen.comparison", "Done"], in: name)
        let compareBar = app.navigationBars["Compare"]
        let details = compareBar.buttons["Details"]
        guard details.exists else { return problems + ["\(name): no Details button to tap"] }
        if details.label != "Details" { problems.append("\(name): Details is labeled \(details.label)") }
        // A word, not an icon: wider than a 44-point square.
        if details.frame.width <= Self.barButtonMinimumSide {
            problems.append("\(name): Details is \(details.frame.width) points wide, not a word")
        }
        if isNightMode, hasGlass(app, details, title: compareBar.staticTexts["Compare"]) != false {
            problems.append("\(name): Details has the system's glass in Night Mode")
        }
        let compareTitle = compareBar.staticTexts["Compare"]
        NSLog("Compare bar, %@: Details at %@, the title at %@ (center %.1f), the bar at %@ (center %.1f)", name,
              String(describing: details.frame), String(describing: compareTitle.frame), compareTitle.frame.midX,
              String(describing: compareBar.frame), compareBar.frame.midX)
        if !isNightMode {
            // The word has room in its glass: the capsule at least 64 points wide.
            let width = glassWidth(app, details, title: compareBar.staticTexts["Compare"])
            NSLog("Glass of Details, %@: %.1f points wide, element %.1f", name, width ?? -1, details.frame.width)
            if let width, width < Self.compareDetailsMinimumGlassWidth {
                problems.append(String(format: "%@: the glass around Details is %.1f points wide, under %.0f", name, width, Self.compareDetailsMinimumGlassWidth))
            } else if width == nil {
                problems.append("\(name): the glass around Details couldn't be measured")
            }
        }
        let detailsBar = app.navigationBars["Details"]
        if isNightMode {
            // Without the glass the target is still 44 points: a tap 20 points below the word's
            // center opens Details.
            tapBelowCenter(app, details)
            if !detailsBar.appears(timeout: 5) {
                problems.append("\(name): Details didn't answer a tap 20 points below its center")
                details.tap()
            }
        } else {
            details.tap()
        }
        problems += measureBar(app, title: "Details", expected: ["help.button.screen.comparison", "Done"], in: name)
        let help = detailsBar.buttons["help.button.screen.comparison"]
        let done = detailsBar.buttons["Done"]
        // Done after the "?" in the writing direction.
        if help.exists, done.exists, isRightToLeft ? help.frame.midX <= done.frame.midX : help.frame.midX >= done.frame.midX {
            problems.append("\(name): Done isn't after the \"?\" on Details")
        }
        // Back: the bar's leading button, on the right in right to left.
        let buttons = detailsBar.buttons.allElementsBoundByIndex.filter { $0.exists && !$0.frame.isEmpty }
        let back = isRightToLeft ? buttons.max { $0.frame.maxX < $1.frame.maxX } : buttons.min { $0.frame.minX < $1.frame.minX }
        guard let back, back.identifier != "help.button.screen.comparison", back.label != "Done" else {
            app.terminate()
            return problems + ["\(name): no back button on Details"]
        }
        if isNightMode, hasGlass(app, back, title: detailsBar.staticTexts["Details"]) != false {
            problems.append("\(name): the back button on Details has the system's glass in Night Mode")
        }
        if opensHelp, !help.exists {
            problems.append("\(name): no \"?\" to tap on Details")
        } else if opensHelp {
            // The Details page's "?" opens Compare's topic, and Done returns to Details.
            // Not audited here: Help topics are audited in the Help tests.
            help.tap()
            let topicTitle = app.descendants(matching: .any).matching(identifier: "help.title").firstMatch
            if !topicTitle.appears(timeout: 5) || topicTitle.label != "Compare" {
                problems.append("\(name): the \"?\" on Details didn't open the Compare topic")
            }
            // The topic's sheet is titled Compare too, as the pictures' bar below it; its Done is
            // the one drawn lowest.
            let topicDone = app.navigationBars.matching(identifier: "Compare").allElementsBoundByIndex
                .map { $0.buttons["Done"] }.filter(\.exists).max { $0.frame.minY < $1.frame.minY }
            topicDone?.tap()
            if !detailsBar.appears(timeout: 5) || topicTitle.exists {
                problems.append("\(name): the topic's Done didn't return to Details")
            }
        }
        NSLog("Back on Details, %@: label %@, identifier %@", name, back.label, back.identifier)
        // Named by the page it returns to, the system's back button and the app's own in Night Mode.
        if back.label != "Compare" { problems.append("\(name): the back button is named \(back.label), not Compare") }
        // In Night Mode, 20 points below the chevron's center: inside its 44-point target.
        if isNightMode { tapBelowCenter(app, back) } else { back.tap() }
        if !compareBar.appears(timeout: 5) || detailsBar.exists {
            problems.append("\(name): back on Details didn't return to Compare")
        }
        // A swipe from the leading edge goes back too, in Night Mode with the app's own button.
        compareBar.buttons["Details"].tap()
        if detailsBar.appears(timeout: 5) {
            let edge = app.coordinate(withNormalizedOffset: CGVector(dx: isRightToLeft ? 0.995 : 0.005, dy: 0.5))
            edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: isRightToLeft ? 0.2 : 0.8, dy: 0.5)))
            if !compareBar.appears(timeout: 3) || detailsBar.exists {
                problems.append("\(name): a swipe from the leading edge of Details didn't return to Compare")
            }
        } else {
            problems.append("\(name): Details didn't open a second time")
        }
        app.terminate()
        return problems
    }

    /// The Compare bar's Details was a dim icon in the tint, measured at 1.39:1 on the dark glass
    /// with the Standard theme. Every bar button of Compare and of its Details page is measured
    /// in five appearances and in Night Mode right to left: 3:1 or more, at least 44 points, and
    /// centered on the title.
    @MainActor
    func testCompareBarButtonsAreReadable() throws {
        var problems: [String] = []
        // The five appearances, then Night Mode right to left, where the app draws the back
        // button and handles the swipe from the leading edge itself.
        let appearances = Self.barAppearances + [("Night Mode, right to left", .light, Self.nightModeOn + Self.rightToLeft)]
        for (index, entry) in appearances.enumerated() {
            problems += measureCompareBars(entry.name, appearance: entry.appearance, arguments: entry.arguments, opensHelp: index == 0)
        }
        XCTAssertEqual(problems, [], problems.joined(separator: "\n"))
    }

    @MainActor
    func testFailedSecondPhotoIsExplainedAndNopesPhotoIsSaved() throws {
        let app = launch("comparisonFails", extraArguments: Self.nightModeOn)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        takeComparisonShot(app)
        XCTAssertTrue(app.staticTexts["Nothing to Compare"].appears(timeout: 20))
        XCTAssertTrue(element(app, containing: "Your photo was saved.").exists)
        try audit(app)
        closeComparison(app)
    }

    @MainActor
    func testHonestyScreenSaysTheComparisonPhotoIsNeverSaved() throws {
        let app = launch("denied")
        openSettings(app)
        let honesty = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Honesty")).firstMatch
        var rowSwipes = 0
        while !honesty.isHittable && rowSwipes < 8 {
            app.swipeUp()
            rowSwipes += 1
        }
        honesty.tap()
        let statement = element(app, containing: "The Comparison Photo Is Never Saved")
        var swipes = 0
        while !statement.exists && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(statement.exists)
    }
}
