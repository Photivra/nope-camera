import XCTest

/// UI tests for Burst as continuous shooting (docs/design/BURST.md; docs/design/burst.html): a
/// tap takes one photo, holding the shutter takes photos until it is let go, Start Burst runs a
/// burst without holding, the Burst sheet, the cards while held, saving and after, and the
/// shutter's VoiceOver value, hint and action. Each state is audited, also at the largest text
/// size, right to left, in night mode, sideways and on iPad. The `burst` scenario's camera takes
/// 0.4 s for each photo and its saves 0.5 s, so a tap ends before a second photo.
extension NopeAppUITests {
    /// The drive strip's word of that name: the lowest button with the label.
    @MainActor
    private func burstStripWord(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", name))
        let lowest = matches.allElementsBoundByIndex.enumerated().max { $0.element.frame.minY < $1.element.frame.minY }
        return matches.element(boundBy: lowest?.offset ?? 0)
    }

    /// Launches the burst scenario and chooses Burst on the strip.
    @MainActor
    private func launchBurst(_ scenario: String = "burst", extraArguments: [String] = []) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments)
        let word = burstStripWord(app, "Burst")
        XCTAssertTrue(word.appears(timeout: 20))
        word.tap()
        let selected = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Burst")).firstMatch
        XCTAssertTrue(selected.appears(timeout: 5))
        return app
    }

    /// Waits until an element's value contains the text.
    @MainActor
    private func burstWaitForValue(_ element: XCUIElement, containing text: String, timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: "value CONTAINS %@", text)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// The idle card: the speed, what the shutter does and Start Burst; it covers no more than a
    /// quarter of the picture.
    @MainActor
    func testBurstIdleCardShowsSpeedAndStart() throws {
        let app = launchBurst()
        XCTAssertTrue(element(app, containing: "Fast burst").appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Hold the shutter. A tap takes one photo.").exists)
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.exists)
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        let picture = app.otherElements["Viewfinder"].frame
        let card = app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
        if !isPad {
            XCTAssertLessThanOrEqual(max(picture.maxY - card.frame.minY, 0) / picture.height, 0.25)
        }
        try audit(app)

        // The text and the arrow each open the Burst sheet from a touch near the edge of their 44
        // points. The arrow is hidden from assistive technologies, so it is found by its place: 44
        // points wide, inside the card's 16 point margin, level with Start Burst.
        let options = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Fast burst")).firstMatch
        assertTargetSize(options, "the Burst card's text")
        let arrow = CGRect(x: card.frame.maxX - 16 - 44, y: start.frame.midY - 22, width: 44, height: 44)
        for (target, name) in [(options.frame, "text"), (arrow, "arrow")] {
            nearTargetLowerEdge(app, of: target).tap()
            XCTAssertTrue(
                app.navigationBars["Burst"].appears(timeout: 5),
                "the Burst card's \(name) didn't answer a tap 3 points inside its target's lower edge")
            app.navigationBars.buttons["Done"].tap()
            XCTAssertTrue(app.navigationBars["Burst"].waitForNonExistence(timeout: 5))
        }
    }

    /// A tap takes one photo: no summary, and the photo reads as a single photo.
    @MainActor
    func testBurstTapTakesOnePhoto() throws {
        let app = launchBurst(extraArguments: Self.signingOn)
        app.buttons["Take Photo"].tap()
        let lastPhoto = app.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(burstWaitForValue(lastPhoto, containing: "Saved and signed."))
        XCTAssertFalse((lastPhoto.value as? String)?.contains("photos saved") == true)
        XCTAssertFalse(element(app, containing: "photos saved").appears(timeout: 2), "one photo has no summary")
        XCTAssertTrue(element(app, containing: "Fast burst").exists, "the idle card is back")
        try audit(app)
    }

    /// Holding the shutter takes photos until it is let go, then the summary stays, with the
    /// count, the time and the measured rate. XCUITest can't look at the screen while a press
    /// lasts, so "Release to stop" and the missing Stop Burst while held are covered by the unit
    /// tests of the card (`burstRunningDetail`, the running card's accessory).
    @MainActor
    func testBurstHoldTakesPhotosUntilRelease() throws {
        let app = launchBurst(extraArguments: Self.signingOn)
        let shutter = app.buttons["Take Photo"]
        shutter.press(forDuration: 3.5)
        let summary = burstSummary(app)
        XCTAssertTrue(summary.appears(timeout: 15))
        XCTAssertGreaterThanOrEqual(photosSaved(summary) ?? 0, 3, summary.label)
        XCTAssertTrue(summary.label.contains("a second"), summary.label)
        XCTAssertFalse(app.buttons["Stop Burst"].exists)
        let lastPhoto = app.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(burstWaitForValue(lastPhoto, containing: "photos saved and signed."))
        XCTAssertTrue(shutter.isEnabled)
        try audit(app)
    }

    /// Sliding the finger off the shutter ends the burst, though the finger stays down.
    @MainActor
    func testBurstSlideOffStops() throws {
        let app = launchBurst()
        let shutter = app.buttons["Take Photo"]
        let start = shutter.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let away = start.withOffset(CGVector(dx: 0, dy: -250))
        // Off the shutter within half a second, then held there for three seconds: about six
        // more photos if sliding off didn't stop the burst.
        start.press(forDuration: 0.3, thenDragTo: away, withVelocity: .fast, thenHoldForDuration: 3)
        let summary = burstSummary(app)
        let saved = summary.appears(timeout: 10) ? photosSaved(summary) : 1
        XCTAssertLessThanOrEqual(saved ?? 0, 3, summary.label)
    }

    /// The burst's summary card, "12 photos saved …", and not the progress before it ("Saving: 8
    /// of 17 photos saved"): frames taken while earlier ones save may still be saving after the
    /// shutter is let go.
    @MainActor
    private func burstSummary(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", "(?s)[0-9]+ photos saved.*"))
            .firstMatch
    }

    /// The count of a summary card, from "12 photos saved", or `nil`.
    @MainActor
    private func photosSaved(_ summary: XCUIElement) -> Int? {
        Int(summary.label.prefix { $0.isNumber })
    }

    /// Start Burst: the stop square, Stop Burst, "Burst started." for VoiceOver; Stop Burst
    /// ends it, then the summary; the shutter also stops one.
    @MainActor
    func testBurstStartButtonRunsAndStops() throws {
        let app = launchBurst()
        let shutter = app.buttons["Take Photo"]
        app.buttons["Start Burst"].tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(burstWaitForValue(shutter, containing: "Taking a burst. Press to stop."))
        XCTAssertTrue(element(app, containing: "a second").appears(timeout: 10), "the measured rate from the third photo")
        if isPad {
            // Over the picture the switch is set aside while the burst runs (decision 107 (a)).
            XCTAssertFalse(app.descendants(matching: .any)["driveStrip"].exists, "the switch is set aside")
        } else {
            XCTAssertFalse(app.buttons["Interval"].isEnabled, "the other words are disabled")
        }
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        XCTAssertTrue(burstSummary(app).appears(timeout: 15))
        // The shutter stops a started burst too.
        app.buttons["Start Burst"].tap()
        XCTAssertTrue(stop.appears(timeout: 5))
        // The burst is running, as the shutter says, instead of a fixed second (issue #334).
        XCTAssertTrue(burstWaitForValue(shutter, containing: "Taking a burst. Press to stop."))
        shutter.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        // The running burst is audited in a third, which may end on its own at 50 photos (about
        // 20 seconds here) while the audit runs.
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 15))
        start.tap()
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(stop.waitForNonExistence(timeout: 60), "the burst didn't end at 50 photos")
    }

    /// The selected Burst word opens the Burst sheet, as the card does (issue #225; decision 95
    /// (a): no pop-up menu): Speed, with Fast and Slow and their explanations; choosing Slow keeps
    /// the sheet open; after Done the card's title, the word's value and the shutter's value say
    /// Slow. The choice through the card is in `ModeOptionsUITests`.
    @MainActor
    func testBurstSpeedSheetFromTheSelectedWord() throws {
        let app = launchBurst()
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(burstWaitForValue(shutter, containing: "Burst, fast."))
        let word = burstStripWord(app, "Burst")
        XCTAssertEqual(word.value as? String, "Fast")
        word.tap()
        XCTAssertTrue(app.navigationBars["Burst"].appears(timeout: 5), "the Burst sheet opens")
        // In the sheet's list: the card behind it also begins with the speed's name.
        let slow = app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Slow")).firstMatch
        XCTAssertTrue(slow.exists)
        XCTAssertTrue(app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast")).firstMatch.exists)
        XCTAssertTrue(element(app, containing: "As fast as the camera is ready").exists)
        XCTAssertTrue(element(app, containing: "Up to 2 photos a second").exists)
        XCTAssertTrue(element(app, containing: "Speed").exists, "the group's header")
        try auditOptionsSheet(app, texts: Self.burstTexts)
        slow.tap()
        XCTAssertTrue(modeOptionWaitForSelection(slow, true))
        XCTAssertTrue(app.navigationBars["Burst"].exists, "choosing doesn't close the sheet")
        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(element(app, containing: "Slow burst: up to 2 a second").appears(timeout: 5))
        XCTAssertTrue(burstWaitForValue(shutter, containing: "Burst, slow."))
        XCTAssertTrue(burstWaitForValue(burstStripWord(app, "Burst"), containing: "Slow"))
        XCTAssertFalse(app.descendants(matching: .any)["Burst Speed"].exists, "no menu remains")
        try audit(app)
    }

    /// The summary stays until the next action: a lens change clears it.
    @MainActor
    func testBurstSummaryStaysUntilNextAction() throws {
        let app = launchBurst()
        app.buttons["Start Burst"].tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        // Photos are being taken: the measured rate shows from the third photo, instead of a
        // fixed 1.5 seconds (issue #334).
        XCTAssertTrue(element(app, containing: "a second").appears(timeout: 10), "the burst took no photos")
        stop.tap()
        let summary = burstSummary(app)
        XCTAssertTrue(summary.appears(timeout: 15))
        // Fixed wait: the test checks that the summary doesn't leave on a timer, so time has to pass.
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(summary.exists, "nothing disappears on a timer")
        let ultraWide = app.buttons["Ultra Wide"]
        XCTAssertTrue(ultraWide.appears(timeout: 5))
        ultraWide.tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 5))
        XCTAssertTrue(element(app, containing: "Fast burst").appears(timeout: 5))
    }

    /// VoiceOver: the shutter's value and hint, the Start Burst action, and activation takes
    /// one photo.
    @MainActor
    func testBurstVoiceOverValueHintAndAction() throws {
        let app = launchBurst(extraArguments: Self.signingOn)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(burstWaitForValue(shutter, containing: "Burst, fast."))
        // The hint and the action aren't exposed to XCUITest; the snapshot has the value. The
        // Start Burst action is the card's button by the same name, which the audit checks.
        XCTAssertTrue(app.buttons["Start Burst"].exists)
        shutter.tap()
        XCTAssertTrue(burstWaitForValue(app.descendants(matching: .any)["Last Photo"], containing: "Saved and signed."))
    }

    /// The largest text size: the scrolling layout, the Burst row's speed, the idle and running
    /// cards.
    @MainActor
    func testBurstLargestText() throws {
        let app = launchBurst(extraArguments: Self.largestTextSize)
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Fast burst").exists)
        try auditScrollingScreen(app)
        start.tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        try auditScrollingScreen(app)
        tapIfStillThere(stop)
        // The ended card: the summary when the tap stopped the burst, or why it stopped when it
        // ended on its own at 50 photos during the audit. "Saving: … photos saved" comes first,
        // so the card is waited for by Start Burst, which only the ended card has here.
        XCTAssertTrue(stop.waitForNonExistence(timeout: 30))
        // A burst's last saves may end well after its last photo.
        XCTAssertTrue(start.appears(timeout: 60))
        XCTAssertTrue(
            element(app, containing: "photos saved").exists || element(app, containing: "Burst stopped at 50 photos").exists,
            "the ended card")
        try auditScrollingScreen(app)
    }

    /// Right to left: the card mirrors, with Start Burst and Stop Burst trailing on the left.
    @MainActor
    func testBurstRightToLeft() throws {
        let app = launchBurst(extraArguments: Self.rightToLeft)
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 5))
        let text = element(app, containing: "Fast burst")
        XCTAssertLessThan(start.frame.midX, text.frame.midX, "Start Burst trails on the left")
        try audit(app)
        start.tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertLessThan(stop.frame.midX, element(app, containing: "Photos taken").frame.midX)
        try audit(app)
        // No Stop after the audit: the burst may have ended on its own at 50 photos.
        XCTAssertTrue(stop.waitForNonExistence(timeout: 60), "the burst didn't end at 50 photos")
    }

    /// Night mode: the cards are red on black.
    @MainActor
    func testBurstNightModeIsAllRed() throws {
        let app = launchBurst(extraArguments: Self.nightModeOn)
        XCTAssertTrue(app.buttons["Start Burst"].appears(timeout: 5))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        app.buttons["Start Burst"].tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        // No Stop after the audit: nothing stops this burst, so it ends on its own at 50 photos,
        // and the ended card says why ("Burst stopped at 50 photos, the most one burst takes.",
        // docs/design/BURST.md, 3.6). Only a burst the person stops has the "photos saved"
        // summary.
        XCTAssertTrue(stop.waitForNonExistence(timeout: 60), "the burst didn't end at 50 photos")
        // Frames are taken while earlier ones save, so the last saves may end well after the
        // 50th photo; the card comes after them.
        XCTAssertTrue(element(app, containing: "Burst stopped at 50 photos").appears(timeout: 60))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
    }

    /// Sideways on an iPhone, the idle card turns upright and Start Burst can be used.
    @MainActor
    func testBurstSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real; testBurstOnIPad covers it.") }
        let app = launchBurst()
        XCTAssertTrue(app.buttons["Start Burst"].appears(timeout: 5))
        try turnSideways(app, mode: "Burst")
        defer { XCUIDevice.shared.orientation = .portrait }
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(window.height, window.width, "the iPhone camera layout turned")
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.isHittable)
        // Text drawn a quarter turn is measured unturned by the audit; those findings are
        // skipped, as in testDriveCardsSideways.
        try app.performCompleteAccessibilityAudit { issue in
            guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
            guard let element = issue.currentElement else { return false }
            return issue.auditType == .contrast && element.frame.height > element.frame.width
        }
    }

    /// A burst count stored by 1.0.0 (issue #180; docs/plans/1.1.0.md, 3.48) changes nothing:
    /// the idle card says what the shutter does and has Start Burst, the shutter's value has no
    /// count, and a tap takes one photo.
    @MainActor
    func testAStoredBurstLimitChangesNothing() throws {
        let app = launchBurst(extraArguments: Self.signingOn + ["-NopeSettings.burstLimit", "ten"])
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(element(app, containing: "Hold the shutter. A tap takes one photo.").appears(timeout: 5))
        XCTAssertTrue(app.buttons["Start Burst"].exists)
        XCTAssertTrue(burstWaitForValue(shutter, containing: "Burst, fast."))
        XCTAssertFalse(element(app, containing: "10 photos").exists)
        shutter.tap()
        let lastPhoto = app.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(burstWaitForValue(lastPhoto, containing: "Saved and signed."))
        XCTAssertFalse(element(app, containing: "photos saved").appears(timeout: 2), "one photo has no summary")
        try audit(app)
    }

    /// iPad: the column layout, a press and hold, and a tap for one photo.
    @MainActor
    func testBurstOnIPad() throws {
        guard isPad else { throw XCTSkip("The column layout is the iPad's.") }
        let app = launchBurst(extraArguments: Self.signingOn)
        XCTAssertTrue(app.buttons["Start Burst"].appears(timeout: 5))
        try audit(app)
        let shutter = app.buttons["Take Photo"]
        shutter.tap()
        let lastPhoto = app.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(burstWaitForValue(lastPhoto, containing: "Saved and signed."))
        shutter.press(forDuration: 3)
        XCTAssertTrue(burstSummary(app).appears(timeout: 15))
        XCTAssertTrue(burstWaitForValue(lastPhoto, containing: "photos saved and signed."))
        try audit(app)
    }

    /// The viewer's photo count, from a label that starts "Photo 3 of 3" ("Photo" alone is one),
    /// or `nil`.
    @MainActor
    private func viewerPhotoCount(_ app: XCUIApplication) -> Int? {
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        guard photo.appears(timeout: 10) else { return nil }
        if photo.label == "Photo" { return 1 }
        let words = photo.label.split(separator: " ")
        guard words.count >= 4, words[0] == "Photo", words[2] == "of" else { return nil }
        return Int(words[3].trimmingCharacters(in: .punctuationCharacters))
    }

    /// A burst that ends by itself under the finger takes no photo when the finger comes up
    /// (issue 29b of the 1.1 device findings): the `burstFailsLater` camera's fourth photo
    /// fails while the shutter is still held. The message stays, and the viewer has only
    /// the photos before the failure. Before the fix the shutter was disabled under the finger,
    /// the lift ran its tap action, and one more photo replaced the message.
    @MainActor
    func testABurstThatFailsUnderTheFingerTakesNoPhotoOnTheLift() throws {
        let app = launchBurst("burstFailsLater")
        let shutter = app.buttons["Take Photo"]
        // The fourth request fails within about 2 seconds; the finger stays down for 6.
        shutter.press(forDuration: 6)
        let banner = failureBanner(app, "No Photo Taken", saying: "Try again.")
        XCTAssertTrue(banner.appears(timeout: 10))
        // A photo taken on the lift would replace the message once it is saved (0.4 s + 0.5 s).
        XCTAssertFalse(banner.waitForNonExistence(timeout: 3), "the lift took a photo, which replaced the message")
        let lastPhoto = app.buttons["Last Photo"]
        XCTAssertTrue(lastPhoto.appears(timeout: 10))
        lastPhoto.tap()
        XCTAssertEqual(viewerPhotoCount(app), 3, "only the photos before the failure")
    }

    /// A burst held past its 50-photo limit ends by itself with 50 photos, and the lift takes no
    /// 51st (issue 29b of the 1.1 device findings). A burst that reaches its limit ends with "Burst
    /// stopped at 50 photos", not the "N photos saved" summary (`BurstOutcome.hasSummary`), so Last
    /// Photo and the viewer's count say what was saved.
    @MainActor
    func testABurstHeldPastItsLimitSavesFiftyAndTheLiftTakesNone() throws {
        let app = launchBurst("manual", extraArguments: Self.signingOn)
        let shutter = app.buttons["Take Photo"]
        shutter.press(forDuration: 25)
        let lastPhoto = app.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(burstWaitForValue(lastPhoto, containing: "50 photos saved and signed.", timeout: 30))
        // A photo taken on the lift would replace it once saved.
        XCTAssertFalse(burstWaitForValue(lastPhoto, containing: "Saved and signed.", timeout: 3), "the lift took a photo")
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10))
        thumbnail.tap()
        XCTAssertEqual(viewerPhotoCount(app), 50, "the limit's 50 photos and no more")
    }
}
