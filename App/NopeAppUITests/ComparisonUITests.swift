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
    func allowCamera(_ app: XCUIApplication) {
        let allow = app.buttons["Continue"]
        if allow.appears(timeout: 10) { allow.tap() }
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
    }

    /// Turns Compare on from Q, closes Q (its panel covers the hints on the picture's lower
    /// edge), checks the hint, and takes the photos.
    @MainActor
    func takeComparisonShot(_ app: XCUIApplication) {
        quickControl(app, "Compare")
        closeTray(app)
        XCTAssertTrue(
            element(app, containing: "Two photos are taken, a moment apart.").appears(timeout: 5))
        app.buttons["Take Photo"].tap()
    }

    /// Waits for the compare view's Pictures tab.
    @MainActor
    func waitForPictures(_ app: XCUIApplication) -> XCUIElement {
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

    /// RAW only: the compare view shows the DNG next to the phone's
    /// version, and its details compare the DNG's metadata.
    @MainActor
    func testComparisonOfARAWOnlyPhotoPassesTheAudit() throws {
        let app = launch("allow", extraArguments: Self.rawOnly)
        allowCamera(app)
        takeComparisonShot(app)
        _ = waitForPictures(app)
        // What each side is, is on Details: under the pictures the lower edge of a 402-point and a
        // 375-point iPhone cut it (issue #290).
        let rawDisplay = element(app, containing: "Shown in Compare as iOS displays RAW files.")
        XCTAssertFalse(rawDisplay.exists, "text under the saved status row")
        try audit(app)
        app.buttons["Details"].tap()
        XCTAssertTrue(app.staticTexts[deviceText("Only in Phone Version", iPad: "Only in iPad Version")].appears(timeout: 5))
        XCTAssertTrue(rawDisplay.exists, "Details doesn't say what the app's side is")
        XCTAssertTrue(element(app, containing: "A second photo, started").exists, "Details doesn't say what the phone's side is")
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
        XCTAssertEqual(savedStatus(app, phone: true).value as? String, "Not saved: it is discarded when you close this view.")
        XCTAssertEqual(savedStatus(app, phone: false).value as? String, "Saved to Photos.")
        XCTAssertEqual(picture.value as? String, deviceText("Split: 50% this app, 50% phone processing", iPad: "Split: 50% this app, 50% iPad processing"))
        XCTAssertTrue(app.buttons["Split"].isSelected)
        try audit(app)

        // The divider has a slider (and is adjustable with VoiceOver), and each full picture has
        // its own button. Beside its name and the zoom buttons the slider is 183 points wide on
        // the iPhone 18 Pro, where XCTest's drag lands within about 0.3 of the position asked
        // for (0.8 gave 0.67 to 0.99, Simulator, iOS 27.2), so the test checks the divider moved
        // past the middle and that the picture's value follows it. In build run 51967427486 the
        // drag reached the slider's end, where the picture shows this app's side alone and says
        // "This App Only".
        let divider = app.sliders["Divider"]
        let middle = picture.value as? String ?? ""
        divider.adjust(toNormalizedSliderPosition: 0.8)
        // The picture's value follows the slider a moment later; on the CI runner it was read
        // before it had changed.
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(
                    predicate: NSPredicate(
                        format: "(value BEGINSWITH %@ AND value != %@) OR value == %@", "Split: ", middle, "This App Only"),
                    object: picture)],
                timeout: 10) == .completed,
            String(describing: picture.value))
        XCTAssertGreaterThan(divider.normalizedSliderPosition, 0.55, String(describing: picture.value))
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

        // Done discards the comparison. That only the app's photo is saved is checked by the unit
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

    /// The inset at the bottom of the window that the screen's content should stay above: 34
    /// points on the iPhone 18 Pro Simulator (window 874 points high, safe bottom at 840; iOS
    /// 27.2), 20 on the iPad Air 11-inch (M4).
    @MainActor var compareSafeBottomInset: CGFloat { isPad ? 20 : 34 }

    /// The element of one side's sentence in the row under the compare view's controls: its
    /// label is the side's name, its value the sentence.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - phone: The phone's side, "Not saved: …"; else the app's side, "Saved to Photos.".
    @MainActor
    func savedStatus(_ app: XCUIApplication, phone: Bool) -> XCUIElement {
        app.descendants(matching: .any)[phone ? "comparison.notSaved" : "comparison.saved"]
    }

    /// Design 30 (docs/design/release-1.1-final.md): which side is saved is said in a row
    /// under the controls, both sentences on screen without scrolling at the default text size,
    /// the app's on the left in every language; the controls and the row are whole above the safe
    /// bottom, and the slider, the zoom buttons and the view buttons are 44 points high or more.
    /// At the largest text size the row stacks and is reached by scrolling.
    @MainActor
    func testCompareSavedStatusShowsUnderTheControls() throws {
        for arguments in [[], Self.rightToLeft, Self.largestTextSize] {
            let app = launch("allow", extraArguments: arguments)
            allowCamera(app)
            takeComparisonShot(app)
            let picture = waitForPictures(app)
            let saved = savedStatus(app, phone: false), notSaved = savedStatus(app, phone: true)
            XCTAssertTrue(saved.appears(timeout: 5) && notSaved.exists, "the saved status row isn't there")
            XCTAssertEqual(saved.label, "nope")
            XCTAssertEqual(saved.value as? String, "Saved to Photos.")
            XCTAssertEqual(notSaved.label, deviceText("Phone Processing", iPad: "iPad Processing"))
            XCTAssertEqual(notSaved.value as? String, "Not saved: it is discarded when you close this view.")
            let window = app.windows.firstMatch.frame
            let safeBottom = window.maxY - compareSafeBottomInset
            let divider = app.sliders["Divider"], zoomOut = app.buttons["Zoom Out"], zoomIn = app.buttons["Zoom In"]
            let split = app.buttons["Split"]
            let name = arguments.isEmpty ? "default" : arguments.joined(separator: " ")
            NSLog(
                "Compare layout, %@: window %@, picture %@, Split %@, divider %@, zoom out %@, zoom in %@, saved %@, not saved %@",
                name, String(describing: window), String(describing: picture.frame), String(describing: split.frame),
                String(describing: divider.frame), String(describing: zoomOut.frame), String(describing: zoomIn.frame),
                String(describing: saved.frame), String(describing: notSaved.frame))
            if arguments == Self.largestTextSize {
                scrollUntilHittable(app, notSaved)
                // Hittable as soon as a part of it shows; the sentence is measured whole.
                for _ in 0..<4 where !window.contains(notSaved.frame) { app.swipeUp() }
                settle()
                for (element, what) in [(saved, "Saved to Photos."), (notSaved, "Not saved")] {
                    XCTAssertTrue(element.isHittable, "\(what) can't be reached by scrolling at the largest text size")
                    XCTAssertTrue(window.contains(element.frame), "\(what) isn't whole in the window after scrolling: \(element.frame)")
                }
                // Stacked: each sentence under its side's name, the app's first.
                XCTAssertLessThan(saved.frame.minY, notSaved.frame.minY)
            } else {
                for (element, what) in [(saved, "Saved to Photos."), (notSaved, "Not saved")] {
                    XCTAssertTrue(
                        element.frame.minY >= window.minY && element.frame.maxY <= safeBottom,
                        "\(what) isn't above the safe bottom (\(safeBottom)) without scrolling, \(name): \(element.frame)")
                }
                // The pictures' order in every language: the app's sentence on the left.
                XCTAssertLessThan(saved.frame.maxX, notSaved.frame.minX, "the app's sentence isn't on the left, \(name)")
                for (element, what) in [(divider, "the divider"), (zoomOut, "Zoom Out"), (zoomIn, "Zoom In"), (split, "Split")] {
                    XCTAssertGreaterThanOrEqual(element.frame.height, 43.5, "\(what) is under 44 points high, \(name): \(element.frame)")
                    XCTAssertLessThanOrEqual(element.frame.maxY, safeBottom, "\(what) is below the safe bottom, \(name): \(element.frame)")
                }
                // Nothing is cut by the window's bottom edge: the controls and the row end above
                // it, and the picture is whole.
                XCTAssertTrue(window.contains(picture.frame), "the picture isn't whole, \(name): \(picture.frame)")
                // On the design's 402-point iPhone and wider, the picture is as wide as the screen
                // (docs/design/screens/sheet-compare.png): nothing in the bar takes its height.
                if !isPad, window.width >= 402 {
                    XCTAssertEqual(picture.frame.width, window.width, accuracy: 1, "the picture isn't full width, \(name): \(picture.frame)")
                }
            }
            app.terminate()
        }
    }

    @MainActor
    func testCompareViewAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("allow", extraArguments: arguments)
            allowCamera(app)
            takeComparisonShot(app)
            let picture = waitForPictures(app)
            // At the largest size the names are above the pictures, whole and as large as the text
            // size asks (issue #416); at the default size they are on them.
            let names = ["comparison.name.nope", "comparison.name.phone"].map { app.staticTexts[$0] }
            if arguments == Self.largestTextSize {
                let window = app.windows.firstMatch.frame
                for name in names {
                    XCTAssertTrue(name.appears(timeout: 5), "a side has no name above the pictures")
                    NSLog("Compare name at the largest size: %@, picture %@", String(describing: name.frame), String(describing: picture.frame))
                    XCTAssertTrue(window.contains(name.frame), "a name isn't whole: \(name.frame)")
                    XCTAssertLessThanOrEqual(name.frame.maxY, picture.frame.minY, "a name is on the pictures")
                    XCTAssertGreaterThan(name.frame.height, 40, "a name didn't grow")
                }
                XCTAssertLessThan(names[0].frame.midX, names[1].frame.midX, "the names aren't on their sides")
            } else {
                XCTAssertFalse(names[0].exists || names[1].exists, "names above the pictures at the default text size")
            }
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

    /// The first group's heading on Compare's Details page is larger at each of three text sizes,
    /// the default, the largest before the accessibility sizes and the largest: the measurement
    /// behind `isMeasuredCompareHeadingFinding`, on iPad, where the audit reported the heading. A
    /// UI test, because the size the system draws a list's heading at can only be measured in the
    /// running app.
    @MainActor
    func testCompareDetailsHeadingGrowsWithTheTextSize() throws {
        guard isPad else { throw XCTSkip("The audit checks the heading's Dynamic Type on iPhone.") }
        var areas: [CGFloat] = []
        for category in ["L", "XXXL", "AccessibilityXXXL"] {
            let app = launch("allow", extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category])
            allowCamera(app)
            takeComparisonShot(app)
            _ = waitForPictures(app)
            app.buttons["Details"].tap()
            XCTAssertTrue(app.navigationBars["Details"].appears(timeout: 5), category)
            let heading = app.staticTexts[Self.measuredCompareHeading].firstMatch
            // At the largest size the heading starts below the window, and the list makes no
            // element for a row it hasn't laid out.
            scrollUntilHittable(app, heading)
            XCTAssertTrue(heading.isHittable, "the heading at \(category)")
            NSLog("Compare heading at %@: %@", category, String(describing: heading.frame))
            areas.append(heading.frame.width * heading.frame.height)
            app.terminate()
        }
        XCTAssertNil(Self.firstSizeNotLarger(areas), "the heading doesn't grow at each size: \(areas)")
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

    /// How much wider the glass around Details measured than its element on iOS 26.5, in points:
    /// 70.0 around 62.0 on the iPad Air 11-inch (M4) Simulator and 69.7 around 61.7 on the iPhone
    /// 17 Pro Simulator, in light and dark (the 26.5 run of 1.1.0).
    static let compareDetailsGlassOverElement: CGFloat = 8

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
        if !isNightMode, ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27,
            hasGlass(app, details, title: compareBar.staticTexts["Compare"]) == false
        {
            // On iOS 26.5, with the Hot Pink and White themes, the glass is filled with the bar's
            // own white (255, 255, 255) and its edge is only a shadow of 247 to 252, within
            // ``glassEdgeDifference``, so ``glassWidth`` finds only the word's ink: 51.5 points on
            // the iPad Air 11-inch (M4) and 51.7 on the iPhone 17 Pro Simulator, where the
            // screenshot shows the capsule whole around the word. There the glass is judged by
            // the element it is drawn around: in light and dark on the same Simulators the glass
            // measured 8 points wider than the element (70.0 around 62.0, 69.7 around 61.7).
            let narrowest = Self.compareDetailsMinimumGlassWidth - Self.compareDetailsGlassOverElement
            NSLog("Glass of Details, %@: the bar's own color, element %.1f", name, details.frame.width)
            if details.frame.width < narrowest {
                problems.append(String(format: "%@: Details is %.1f points wide, under %.0f, in glass the bar's color", name, details.frame.width, narrowest))
            }
        } else if !isNightMode {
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
        // The system's back button is named by the page it returns to; the night one every pushed
        // page has (nightBarBack()) is named Back.
        let backName = isNightMode ? "Back" : "Compare"
        if back.label != backName { problems.append("\(name): the back button is named \(back.label), not \(backName)") }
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

    /// Compare and its Details page in Night Mode, by the rule of the other night bar walks
    /// (`NightBarUITests`): no pixel of either bar other than red or black, and every bar button
    /// with a red mark and a 44-point target. `testCompareBarButtonsAreReadable` measures their
    /// contrast only, which a white mark passes (item 50 of the 1.1 bug list).
    @MainActor
    func testNightBarsInCompare() throws {
        let app = launch("allow", extraArguments: Self.nightModeOn)
        allowCamera(app)
        takeComparisonShot(app)
        _ = waitForPictures(app)
        var findings = nightBarFindings(app, "Compare")
        findings += nightBarsOnPushedPage(app, opening: app.navigationBars["Compare"].buttons["Details"], title: "Details")
        assertNoNightBarFindings(findings)
    }

    /// The system's white time and battery don't show over Compare or Manual Tools in Night Mode
    /// (issue #414). Each covers the whole camera and decides about the status bar itself. A UI
    /// test, because the system draws the bar.
    @MainActor
    func testTheCoversInNightModeShowNoStatusBar() throws {
        let app = launch("allow", extraArguments: Self.nightModeOn)
        allowCamera(app)
        takeComparisonShot(app)
        _ = waitForPictures(app)
        settle()
        // The band above the pictures, whose highlights are light too.
        XCTAssertEqual(lightPixelsInTheTopBandNow(height: app.navigationBars["Compare"].frame.minY), 0, "over Compare")
        app.terminate()
        let manual = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"] + Self.nightModeOn)
        openManualTools(manual)
        settle()
        XCTAssertEqual(lightPixelsInTheTopBandNow(height: 200), 0, "over Manual Tools")
    }

    /// Compare on an iPhone held sideways: the pictures are as tall as the space under the bar and
    /// the controls are beside them (issue #415), all in the window. Below the pictures, the
    /// controls left them half of that height. The sizes are unit-tested
    /// (`ComparisonLayoutTests`); this checks the arrangement in the turned window.
    @MainActor
    func testCompareSidewaysPutsTheControlsBesideThePictures() throws {
        guard !isPad else { throw XCTSkip("An iPad's window has room below the pictures.") }
        let app = launch("allow")
        allowCamera(app)
        takeComparisonShot(app)
        let picture = waitForPictures(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let window = app.windows.firstMatch
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { window.frame.width > window.frame.height }, "Compare didn't rotate")
        settle()
        let split = app.buttons["Split"], divider = app.sliders["Divider"], zoomIn = app.buttons["Zoom In"]
        NSLog(
            "Compare sideways: window %@, picture %@, Split %@, divider %@, zoom in %@", String(describing: window.frame),
            String(describing: picture.frame), String(describing: split.frame), String(describing: divider.frame),
            String(describing: zoomIn.frame))
        let space = window.frame.maxY - app.navigationBars["Compare"].frame.maxY
        XCTAssertGreaterThan(picture.frame.height, space * 0.7, "the picture is small: \(picture.frame)")
        XCTAssertTrue(window.frame.contains(picture.frame), "the picture isn't whole: \(picture.frame)")
        for control in [split, divider, zoomIn] {
            XCTAssertTrue(control.isHittable, "\(control)")
            XCTAssertGreaterThanOrEqual(control.frame.minX, picture.frame.maxX, "\(control) isn't beside the picture")
        }
        try audit(app)
    }

    /// The most common color in a small square of the screen, as red, green and blue.
    @MainActor
    private func commonColor(_ app: XCUIApplication, at point: CGPoint, side: CGFloat = 2) -> [UInt8]? {
        guard let pixels = themePixels(app, in: CGRect(x: point.x - side / 2, y: point.y - side / 2, width: side, height: side))
        else { return nil }
        var counts: [[UInt8]: Int] = [:]
        for index in 0..<(pixels.width * pixels.height) {
            let offset = index * 4
            counts[Array(pixels.bytes[offset..<offset + 3]), default: 0] += 1
        }
        return counts.max { $0.value < $1.value }?.key
    }

    /// The WCAG contrast of two colors.
    private func contrast(_ first: [UInt8], _ second: [UInt8]) -> Double {
        MeasuredContrast.ratio(
            MeasuredContrast.relativeLuminance(red: first[0], green: first[1], blue: first[2]),
            MeasuredContrast.relativeLuminance(red: second[0], green: second[1], blue: second[2]))
    }

    /// Design 31 (docs/design/release-1.1-final.md): the divider slider's filled track was the
    /// system's blue with the Standard theme. It now takes the dials' tint: white with Standard on
    /// the dark screen, the theme's text color in a theme, night mode's dark red in Night Mode.
    /// With the slider at 80%, the filled track is read at 30% of the slider's width and the
    /// background just above the track; in Night Mode the thumb too.
    @MainActor
    func testCompareDividerTrackFollowsTheAppearance() throws {
        let appearances: [(name: String, appearance: XCUIDevice.Appearance, arguments: [String])] = [
            ("Standard", .dark, []),
            ("Night Mode", .light, Self.nightModeOn),
            ("White", .dark, Self.theme("white")),
            ("Purple and Yellow", .dark, Self.theme("purpleAndYellow")),
        ]
        var problems: [String] = []
        for (name, appearance, arguments) in appearances {
            useAppearance(appearance)
            let app = launch("allow", extraArguments: arguments)
            allowCamera(app)
            takeComparisonShot(app)
            _ = waitForPictures(app)
            let divider = app.sliders["Divider"]
            XCTAssertTrue(divider.appears(timeout: 5))
            divider.adjust(toNormalizedSliderPosition: 0.8)
            settle()
            let frame = divider.frame
            // At 30% of the width, or half way to the thumb if XCTest's drag left it lower.
            let fillPoint = CGPoint(x: frame.minX + frame.width * min(0.3, divider.normalizedSliderPosition / 2), y: frame.midY)
            // Above the track and clear of the thumb, in the 44-point row.
            let backgroundPoint = CGPoint(x: fillPoint.x, y: frame.midY - 12)
            // The thumb: the color along the track's line that differs most from the filled
            // track, beyond the fill's sample. Read in Night Mode only, where the red thumb sits
            // on the dark red fill; elsewhere the thumb and the fill are both the tint's color,
            // and this finds the unfilled track.
            func thumbColor(fill: [UInt8]) -> [UInt8]? {
                let line = CGRect(x: fillPoint.x, y: frame.midY - 0.5, width: frame.maxX - fillPoint.x, height: 1)
                guard let pixels = themePixels(app, in: line) else { return nil }
                return (0..<(pixels.width * pixels.height)).map { index in
                    Array(pixels.bytes[index * 4..<index * 4 + 3])
                }.max { contrast($0, fill) < contrast($1, fill) }
            }
            guard let fill = commonColor(app, at: fillPoint, side: 1), let background = commonColor(app, at: backgroundPoint),
                let thumb = thumbColor(fill: fill)
            else {
                problems.append("\(name): the slider couldn't be read")
                app.terminate()
                continue
            }
            let fillOnBackground = contrast(fill, background)
            NSLog("Divider track, %@: picture value %@", name, String(describing: app.descendants(matching: .any)["ComparisonPicture"].value))
            NSLog(
                "Divider track, %@: slider %@, fill %@, background %@, thumb %@, fill to background %.2f:1, thumb to fill %.2f:1, thumb to background %.2f:1",
                name, String(describing: frame), fill.description, background.description, thumb.description, fillOnBackground,
                contrast(thumb, fill), contrast(thumb, background))
            if name == "Night Mode" {
                if contrast(thumb, fill) < 3 { problems.append("\(name): the thumb is under 3:1 on the filled track") }
                if contrast(thumb, background) < 3 { problems.append("\(name): the thumb is under 3:1 on the background") }
            } else if fillOnBackground < 3 {
                problems.append("\(name): the filled track is \(fillOnBackground):1 on the background, under 3:1")
            }
            if name == "Standard" {
                if fill.contains(where: { $0 < 250 }) { problems.append("Standard: the filled track is \(fill), not white") }
                if Int(fill[2]) - Int(fill[0]) > 40 { problems.append("Standard: the filled track is blue, \(fill)") }
            }
            app.terminate()
        }
        useAppearance(.light)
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
