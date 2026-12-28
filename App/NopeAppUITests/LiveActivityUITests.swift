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
            element(app, containing: "Paused: 42 of 120 photos taken. Open the app to continue.").appears(timeout: 15))
        XCTAssertTrue(app.buttons["Stop"].firstMatch.exists, "Stop is offered while an interval series runs or is paused")
        try audit(app, checksDynamicType: checksDynamicType)
        let last = element(app, containing: "A photo wasn't saved. Open the app for details.")
        var swipes = 0
        while !(last.exists && last.isHittable) && swipes < 40 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(last.exists)
        XCTAssertTrue(element(app, containing: "Not signed. Open the app for details.").exists)
        XCTAssertTrue(element(app, containing: "Not signed: signing is off in Settings.").exists)
        // Issue #227: the lines call the app "the app", since iOS shows its icon beside them
        // (decision 109); no line says "nope.".
        for line in [
            "Paused: 6 of 20 frames. Open the app to continue.", "Saving paused. Open the app to finish.",
            "Not every photo is signed. Open the app for details.",
        ] {
            XCTAssertTrue(element(app, containing: line).exists, line)
        }
        XCTAssertFalse(element(app, containing: "nope.").exists, "no Live Activity line says \"nope.\"")
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    @MainActor
    func testLiveActivityLayoutsPassAccessibilityAudits() throws {
        let app = launchLiveActivityGallery()
        XCTAssertTrue(element(app, containing: "Photo in").appears(timeout: 15))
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

    /// Issue #213: the lines of an interval series with photos missed, running and paused, counted
    /// and timed, and of a series that finished with photos missed or stopped for the battery or
    /// the storage, as the gallery draws them from the string catalog. The audit runs at the
    /// longest line of the running and paused ones, and at the last of the ended ones.
    @MainActor
    private func checkMissedAndStoppedSeriesLines(_ app: XCUIApplication, checksDynamicType: Bool = true) throws {
        XCTAssertTrue(element(app, containing: "Photo in").waitForExistence(timeout: 15))
        let lines = [
            "30 of 120 photos taken, 2 missed",
            "Paused: 31 of 120 photos taken, 1 missed. Open the app to continue.",
            "1 photo taken, 1 missed · ",
            "Paused: 10 photos taken, 1 missed · ",
            "Interval series finished. Photos saved: 118. Missed: 2.",
            "Interval series stopped: the battery is low. Photos saved: 57",
            "Interval series stopped: storage is full. Photos saved: 64",
        ]
        for line in lines {
            let shown = element(app, containing: line)
            var swipes = 0
            while !(shown.exists && shown.isHittable) && swipes < 40 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(shown.exists, line)
            if line.hasPrefix("Paused: 10") || line.hasSuffix("64") {
                try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
            }
        }
        // The timed lines end with the time left, and the paused one with how to continue.
        XCTAssertTrue(element(app, containing: " left. Open the app to continue.").exists)
    }

    @MainActor
    func testLiveActivityLinesForMissedPhotosAndSeriesThatStopped() throws {
        let app = launchLiveActivityGallery()
        try checkMissedAndStoppedSeriesLines(app)
        app.terminate()

        let large = launchLiveActivityGallery(Self.largestTextSize)
        try checkMissedAndStoppedSeriesLines(large)
        large.terminate()

        let night = launchLiveActivityGallery(["-NopeLiveActivityGallery.night", "YES"])
        try checkMissedAndStoppedSeriesLines(night, checksDynamicType: false)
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
        // The first out-of-date card is the self-timer's countdown, read once and in order: the
        // title (the symbol is hidden, its label being the title), the warning, the last count and
        // the last sentence; no countdown.
        XCTAssertEqual(
            first.label,
            "Self-Timer, Warning, May be out of date, No photo saved when last updated, Open the app to check. Photos already saved are in Photos.")
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
        // Every card that can go out of date, each once more, and none with Stop.
        let lines = [
            "12 of 120 photos taken when last updated", "42 of 120 photos taken when last updated",
            "108 photos taken when last updated",
            // A series with photos missed keeps the count of photos taken as its last count.
            "30 of 120 photos taken when last updated", "31 of 120 photos taken when last updated",
            "10 photos taken when last updated",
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
        XCTAssertEqual(stale.count, 15, "every state but the ended ones")
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    /// Whether a screenshot of an element shows a progress bar: a pixel row with one color, not
    /// the background's, across at least two fifths of the element's width. Text never makes
    /// such a run; the bar's track does. The bars are hidden from VoiceOver, so they are found by
    /// their pixels.
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The element.
    /// - Returns: Whether a bar is drawn in its frame.
    @MainActor
    private func showsAProgressBar(_ app: XCUIApplication, _ element: XCUIElement) throws -> Bool {
        let frame = element.frame
        let whole = try XCTUnwrap(app.screenshot().image.cgImage)
        let scale = CGFloat(whole.width) / app.frame.width
        let cut = CGRect(
            x: (frame.minX - app.frame.minX) * scale, y: (frame.minY - app.frame.minY) * scale,
            width: frame.width * scale, height: frame.height * scale
        ).integral
        let image = try XCTUnwrap(whole.cropping(to: cut))
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = "progress check: \(element.label)"
        add(attachment)
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        XCTAssertTrue(drawn)
        func pixel(_ x: Int, _ y: Int) -> (Int, Int, Int) {
            let index = (y * width + x) * 4
            return (Int(bytes[index]), Int(bytes[index + 1]), Int(bytes[index + 2]))
        }
        func near(_ first: (Int, Int, Int), _ second: (Int, Int, Int), _ tolerance: Int) -> Bool {
            abs(first.0 - second.0) <= tolerance && abs(first.1 - second.1) <= tolerance && abs(first.2 - second.2) <= tolerance
        }
        let background = pixel(1, 1)
        let longest = width * 2 / 5
        for y in 0..<height {
            var run = 0
            var color = pixel(0, y)
            for x in 0..<width {
                let here = pixel(x, y)
                if near(here, color, 6), !near(here, background, 12) {
                    run += 1
                    if run >= longest { return true }
                } else {
                    run = 0
                    color = here
                }
            }
        }
        return false
    }

    /// No progress bar out of date (design, 21.2): the current interval series card shows one,
    /// which the check finds; none of the out-of-date cards does.
    @MainActor
    private func checkNoProgressBarOutOfDate(_ app: XCUIApplication) throws {
        let running = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "12 of 120 photos taken")).allElementsBoundByIndex
            .max { $0.frame.height < $1.frame.height }
        let current = try XCTUnwrap(running, "the running series' status lines")
        var swipes = 0
        while !current.isHittable && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(try showsAProgressBar(app, current), "the check finds the current card's bar")
        let stale = app.descendants(matching: .any).matching(identifier: "staleActivity")
        for line in ["12 of 120 photos taken when last updated", "4 of 20 frames taken when last updated", "7 of 12 photos saved when last updated"] {
            let card = stale.matching(NSPredicate(format: "label CONTAINS %@", line)).firstMatch
            swipes = 0
            while !(card.exists && card.isHittable) && swipes < 40 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertFalse(try showsAProgressBar(app, card), "no progress bar out of date: \(line)")
        }
    }

    @MainActor
    func testOutOfDateLiveActivityLayoutsPassAccessibilityAudits() throws {
        let app = launchLiveActivityGallery()
        XCTAssertTrue(element(app, containing: "Photo in").appears(timeout: 15))
        try checkNoProgressBarOutOfDate(app)
        app.terminate()
        let fresh = launchLiveActivityGallery()
        try checkOutOfDateLayouts(fresh)
        fresh.terminate()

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
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        openSettings(app)
        // On All Photo Settings since 1.3.0: the Live Activity shows a photo series.
        openAllPhotoSettings(app)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Live Activity")).firstMatch
        // Short drags inside the list, below the navigation bar: full-window swipes fling the
        // iPad popover's lazy list past the row, or leave it under the bar.
        scrollSettings(app, to: toggle)
        XCTAssertTrue(toggle.exists, "Settings offers the Live Activity where the device shows them")
        XCTAssertEqual(toggle.value as? String, "0", "off by default")
        XCTAssertTrue(element(app, containing: "Counts only; the app sends nothing.").exists)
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
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        openSettings(app)
        // On All Photo Settings since 1.3.0: the Live Activity shows a photo series.
        openAllPhotoSettings(app)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Live Activity")).firstMatch
        // The switch itself in view below the navigation bar: the row can be taller than the
        // list, and the switch is at its top.
        let liveActivitySwitch = app.switches.matching(NSPredicate(format: "label == %@", "Live Activity")).firstMatch
            .switches.firstMatch
        scrollSettings(app, to: liveActivitySwitch)
        XCTAssertTrue(toggle.exists)
        XCTAssertTrue(toggle.label.contains("the app sends nothing."), "the explanation is read with the switch: \(toggle.label)")
        // The form's width: the window on iPhone, the Settings sheet on iPad.
        let form = app.navigationBars[Self.allPhotoSettingsTitle].frame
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
