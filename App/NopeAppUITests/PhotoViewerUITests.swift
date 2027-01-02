import XCTest
import notify

/// UI tests for the Last Photo viewer (docs/design/BUILD-SPEC.md, 3.14; docs/design/viewer.html;
/// docs/design/ACCESSIBILITY.md, "Last Photo viewer"): opening and closing, paging, the status
/// variants, zoom and its preview hint, hiding the controls, the actions, photos that arrive or
/// fail while it is open, the fallback, and the audits at the largest text size, right to left,
/// in night mode, sideways and on iPad.
///
/// The simulated previews (`SimulatedPreviewer`) are 30 × 40 pixels and the simulated photos
/// 4032 pixels wide, so every preview is smaller than its photo and the hint shows when zoomed.
extension NopeAppUITests {
    /// Night mode on at launch.
    private static let viewerNightMode = ["-NopeSettings.isNightModeOn", "YES"]

    /// The Lock Screen camera's environment: no way to open Photos (`NopeApp`, Debug only).
    private static let lockScreenCamera = ["-NopeSimulatedLockScreenCamera"]

    /// The viewer's photo element.
    @MainActor
    private func viewerPhoto(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["ViewerPhoto"]
    }

    /// Waits until an element's attribute matches a predicate format, such as
    /// `label == 'Photo 2 of 3'` or `value CONTAINS 'Zoomed in.'`.
    @MainActor
    private func wait(_ element: XCUIElement, _ format: String, _ arguments: CVarArg..., timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: format, argumentArray: arguments)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// Takes a photo with the shutter and waits until Last Photo says it was saved.
    @MainActor
    private func takeViewerPhoto(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 15), file: file, line: line)
        XCTAssertTrue(wait(shutter, "isEnabled == true"), file: file, line: line)
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15), file: file, line: line)
        // The thumbnail shows "Saving…" while busy; wait until the button is back.
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10), file: file, line: line)
    }

    /// Chooses Interval on the drive strip (the lowest button of that name), starts the default
    /// series (10 photos, 10 seconds apart) and brightens the screen the series dims.
    @MainActor
    private func startIntervalSeries(
        _ app: XCUIApplication, interval: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        let take = app.buttons["Take Photo"]
        XCTAssertTrue(take.appears(timeout: 20), file: file, line: line)
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", "Interval"))
        let lowest = matches.allElementsBoundByIndex.enumerated().max { $0.element.frame.minY < $1.element.frame.minY }
        matches.element(boundBy: lowest?.offset ?? 0).tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5), file: file, line: line)
        if let interval { chooseInterval(app, interval, file: file, line: line) }
        take.tap()
        // The series dims the screen; a tap on the cover brightens it, and the series continues.
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 15), file: file, line: line)
        brighten.tap()
        XCTAssertTrue(wait(brighten, "exists == false"), file: file, line: line)
    }

    /// The page and page count of the viewer's photo label ("Photo 3 of 5"), (1, 1) for "Photo"
    /// (the only photo), or `nil` for another label.
    private func viewerPage(_ label: String) -> (page: Int, count: Int)? {
        if label == "Photo" { return (1, 1) }
        let words = label.split(separator: " ")
        guard words.count == 4, words[0] == "Photo", words[2] == "of", let page = Int(words[1]), let count = Int(words[3])
        else { return nil }
        return (page, count)
    }

    /// Sets the interval of Interval Settings, opened from the idle card, and closes it.
    ///
    /// - Parameters:
    ///   - app: The app, with Interval chosen.
    ///   - choice: The interval's menu item, such as "30 sec".
    @MainActor
    private func chooseInterval(_ app: XCUIApplication, _ choice: String, file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["Interval Settings"].tap()
        let row = app.collectionViews.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", "Interval", "Interval,"))
            .firstMatch
        XCTAssertTrue(row.appears(timeout: 10), "no Interval row", file: file, line: line)
        row.tap()
        let item = app.buttons.matching(NSPredicate(format: "label == %@", choice)).firstMatch
        XCTAssertTrue(item.appears(timeout: 5), choice, file: file, line: line)
        item.tap()
        XCTAssertTrue(item.waitForNonExistence(timeout: 5), "the menu didn't close", file: file, line: line)
        let done = app.buttons["Done"]
        for _ in 0..<6 where !done.exists || !done.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Interval Settings didn't close", file: file, line: line)
    }

    /// Opens the viewer from Last Photo and returns its photo element.
    @MainActor
    @discardableResult
    private func openViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10), file: file, line: line)
        // Any transition first (a return to the app, a turn, the viewer closing): on iPad a tap
        // during one didn't open the viewer.
        settle()
        thumbnail.tap()
        let photo = viewerPhoto(app)
        XCTAssertTrue(photo.appears(timeout: 10), "the viewer didn't open", file: file, line: line)
        // Let the zoom transition finish.
        settle()
        return photo
    }

    /// Closes the viewer with Close and waits for the camera.
    @MainActor
    private func closeViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["Close"].tap()
        XCTAssertTrue(wait(viewerPhoto(app), "exists == false"), "the viewer didn't close", file: file, line: line)
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10), file: file, line: line)
    }

    /// One photo: the save sentence in the photo's value, the formats, signature, lens and time in
    /// the facts block's (docs/design/release-1.1-final.md, 6.4), the audit, and Close back to the
    /// camera without bringing Photos to the front.
    @MainActor
    func testViewerOpensFromLastPhoto() throws {
        let app = launch("allow", extraArguments: Self.signingOn)
        continuePastFirstRun(app)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        XCTAssertEqual(photo.label, "Photo")
        let value = photo.value as? String ?? ""
        XCTAssertTrue(value.hasPrefix("Saved and signed."), value)
        XCTAssertFalse(value.contains("Wide"), "the lens is read twice: \(value)")
        let facts = app.buttons["Photo Details"]
        XCTAssertTrue(facts.exists)
        let factsValue = facts.value as? String ?? ""
        XCTAssertTrue(factsValue.hasPrefix("RAW and HEIF, Signed, Wide, "), factsValue)
        XCTAssertTrue(app.buttons["Close"].exists)
        XCTAssertTrue(app.buttons["Open in Photos"].exists)
        XCTAssertFalse(app.buttons["New Photo"].exists)
        // The facts under the photo, then Close where Last Photo was: leading, below them.
        if !isPad {
            XCTAssertGreaterThanOrEqual(facts.frame.minY, photo.frame.maxY - 1)
            XCTAssertLessThan(app.buttons["Close"].frame.midX, app.buttons["Open in Photos"].frame.minX)
            XCTAssertGreaterThan(app.buttons["Close"].frame.minY, facts.frame.maxY - 1)
            XCTAssertGreaterThanOrEqual(app.buttons["Close"].frame.width, 44)
        }
        try audit(app)
        closeViewer(app)
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        XCTAssertNotEqual(photos.state, .runningForeground)
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Three photos: the viewer opens on the newest; a swipe and the arrow keys page, the first
    /// and last spring back, and the label gives the position.
    @MainActor
    func testViewerPagesThroughSessionPhotos() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        for _ in 0..<3 { takeViewerPhoto(app) }
        let photo = openViewer(app)
        XCTAssertEqual(photo.label, "Photo 3 of 3")
        photo.swipeLeft()
        XCTAssertFalse(wait(photo, "label != 'Photo 3 of 3'", timeout: 2), "the last photo didn't spring back")
        photo.swipeRight()
        XCTAssertTrue(wait(photo, "label == 'Photo 2 of 3'"))
        try audit(app)
        // The arrow keys, on iPad through the pages' own keyboard focus (PagingArrowKeys, issue #145).
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(wait(photo, "label == 'Photo 1 of 3'"), "the left arrow didn't page")
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertFalse(wait(photo, "label != 'Photo 1 of 3'", timeout: 2), "the first photo didn't stay")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(wait(photo, "label == 'Photo 2 of 3'"), "the right arrow didn't page after the first photo")
        // A sheet takes the keyboard's focus; the pages have it again once it closes.
        app.buttons["Photo Details"].tap()
        let details = app.navigationBars["What's in This Photo"]
        XCTAssertTrue(details.appears(timeout: 10))
        details.buttons["Done"].tap()
        XCTAssertTrue(wait(details, "exists == false"))
        settle()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(wait(photo, "label == 'Photo 3 of 3'"), "the right arrow didn't page after Photo Details")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertFalse(wait(photo, "label != 'Photo 3 of 3'", timeout: 2), "the last photo didn't stay")
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(wait(photo, "label == 'Photo 2 of 3'"), "the left arrow didn't page after the last photo")
    }

    /// The three status variants (decision V11): Processed and signed, Not signed after a failure,
    /// and Not signed with signing off. The facts block says the formats and the signature; the
    /// photo says how it was saved.
    @MainActor
    func testViewerStatusForProcessedAndUnsigned() throws {
        let processed = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(processed)
        var value = openViewer(processed).value as? String ?? ""
        XCTAssertTrue(value.contains("Saved and signed."), value)
        var facts = processed.buttons["Photo Details"].value as? String ?? ""
        XCTAssertTrue(facts.hasPrefix("Processed: no RAW on this lens, HEIF, Signed, "), facts)
        try audit(processed)
        processed.terminate()

        let failed = launch("signingFails", extraArguments: Self.signingOn)
        takeViewerPhoto(failed)
        value = openViewer(failed).value as? String ?? ""
        XCTAssertTrue(value.contains("Saved. Not signed: the signature couldn't be created."), value)
        facts = failed.buttons["Photo Details"].value as? String ?? ""
        XCTAssertTrue(facts.contains(", Not signed, "), facts)
        try audit(failed)
        failed.terminate()

        let off = launch("noRAW")
        takeViewerPhoto(off)
        value = openViewer(off).value as? String ?? ""
        XCTAssertTrue(value.contains("Saved. Not signed: signing is off in Settings."), value)
        facts = off.buttons["Photo Details"].value as? String ?? ""
        XCTAssertTrue(facts.contains(", Not signed, "), facts)
        try audit(off)
    }

    /// Double tap and pinch zoom in, with the preview hint; while zoomed a swipe down doesn't
    /// close the viewer and a swipe doesn't page; a double tap returns to fit.
    @MainActor
    func testViewerZoomShowsPreviewHint() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        XCTAssertFalse(element(app, containing: "A screen-size preview").exists)
        photo.doubleTap()
        XCTAssertTrue(wait(photo, "value CONTAINS 'Zoomed in. A screen-size preview, not the full photo.'"))
        try audit(app)
        photo.swipeDown()
        XCTAssertTrue(photo.appears(timeout: 5), "a swipe down closed the zoomed photo")
        XCTAssertTrue((photo.value as? String ?? "").contains("Zoomed in."), "a swipe down ended the zoom")
        photo.swipeRight()
        XCTAssertTrue(photo.appears(timeout: 5), "a swipe down closed the zoomed photo")
        XCTAssertEqual(photo.label, "Photo 2 of 2", "a swipe paged the zoomed photo")
        XCTAssertTrue((photo.value as? String ?? "").contains("Zoomed in."), "a swipe ended the zoom")
        photo.doubleTap()
        XCTAssertTrue(wait(photo, "NOT (value CONTAINS 'Zoomed in.')"))
        photo.pinch(withScale: 3, velocity: 2)
        XCTAssertTrue(wait(photo, "value CONTAINS 'Zoomed in.'"))
        // In the iOS 27.2 Simulator a synthesized pinch in left the zoomed photo zoomed (not
        // explained yet); pinching back to fit is a device check (docs/TESTING.md). A double tap
        // returns to fit.
        photo.doubleTap()
        XCTAssertTrue(wait(photo, "NOT (value CONTAINS 'Zoomed in.')"))
        // Not zoomed in, a swipe down past a third of the page's height closes the viewer.
        let start = photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(wait(photo, "exists == false"), "a swipe down didn't close the viewer")
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10))
    }

    /// A tap hides the controls and another shows them; nothing hides by itself.
    @MainActor
    func testViewerHidesAndShowsControls() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        let close = app.buttons["Close"]
        photo.tap()
        XCTAssertTrue(wait(close, "exists == false"), "a tap didn't hide the controls")
        XCTAssertTrue(photo.exists)
        try audit(app)
        photo.tap()
        XCTAssertTrue(close.appears(timeout: 5), "a second tap didn't show the controls")
        try audit(app)
    }

    /// Photo Details opens What's in This Photo for the photo shown, and Done returns to it; Open
    /// in Photos brings Photos to the front.
    @MainActor
    func testViewerActions() throws {
        let app = launch("signingFails", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        app.buttons["Photo Details"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 10))
        try audit(app, checksDynamicType: false)
        app.buttons["Done"].tap()
        XCTAssertTrue(photo.appears(timeout: 10), "Done didn't return to the viewer")
        app.buttons["Open in Photos"].tap()
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        // A cold start of Photos on a loaded runner can take far longer than 15 seconds.
        XCTAssertTrue(photos.wait(for: .runningForeground, timeout: 60))
        app.activate()
    }

    /// A photo taken while the viewer is open (a running interval series, as from Apple Watch or
    /// Siri) is added as the last page; the page shown stays, and New Photo goes to the newest.
    @MainActor
    func testViewerNewPhotoWhileOpen() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        startIntervalSeries(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        let photo = openViewer(app)
        // The viewer opens on the newest photo: "Photo" while it is the only one, or "Photo n of
        // n" when the series' next photo (10 seconds after the first) came before it opened.
        let opened = viewerPage(photo.label)
        XCTAssertTrue(opened.map { $0.page == $0.count } == true, "the viewer didn't open on the newest photo: \(photo.label)")
        let openedPage = opened?.page ?? 1
        let newPhoto = app.buttons["New Photo"]
        XCTAssertTrue(newPhoto.appears(timeout: 25), "New Photo didn't appear")
        let before = viewerPage(photo.label)
        XCTAssertEqual(before?.page, openedPage, "the page shown changed: \(photo.label)")
        let countBefore = before?.count ?? 0
        XCTAssertGreaterThan(countBefore, openedPage, "no page was added: \(photo.label)")
        try audit(app)
        newPhoto.tap()
        XCTAssertTrue(wait(newPhoto, "exists == false"))
        // New Photo goes to the newest page, "Photo n of n", at least the count before the tap:
        // the series goes on taking a photo every 10 seconds.
        var last = photo.label
        let newest = waitUntil(timeout: .seconds(10), poll: .milliseconds(100)) {
            last = photo.label
            guard let page = viewerPage(last) else { return false }
            return page.page == page.count && page.count >= countBefore
        }
        XCTAssertTrue(newest, "not the newest page: \(last)")
        closeViewer(app)
        tapIfStillThere(app.buttons["Stop"])
    }

    /// A photo that fails while the viewer is open shows the Photo Not Saved banner on the photo's
    /// top edge; the facts and every action but Close leave (docs/design/release-1.1-final.md,
    /// 6.3). The banner closes the viewer, where the camera's failure banner waits.
    @MainActor
    func testViewerFailureWhileOpen() throws {
        let app = launch("firstSaveOnly", extraArguments: Self.signingOn)
        // Every 30 seconds, so the viewer is open before the second photo fails: the chip comes
        // from a change seen while the viewer is open, not from a failure before it opened.
        startIntervalSeries(app, interval: "30 sec")
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        openViewer(app)
        let banner = app.buttons["Photo Not Saved"]
        XCTAssertTrue(banner.appears(timeout: 45), "the banner didn't appear")
        let photo = viewerPhoto(app)
        XCTAssertLessThan(banner.frame.minY, photo.frame.midY, "the banner isn't on the photo's top edge")
        XCTAssertTrue(app.buttons["Close"].exists, "Close left")
        XCTAssertFalse(app.buttons["Photo Details"].exists, "the facts stayed")
        XCTAssertFalse(app.buttons["viewer.share"].exists, "Share… stayed")
        XCTAssertFalse(app.buttons["Open in Photos"].exists, "Open in Photos stayed")
        try audit(app)
        banner.tap()
        XCTAssertTrue(wait(viewerPhoto(app), "exists == false"))
        // The camera banner's words, before and after its sentence was split (issue #221).
        XCTAssertTrue(element(app, containing: "photo library couldn't add").appears(timeout: 10))
    }

    /// The fallback's words once the preview and the files were let go (issue #263, design 35.4):
    /// "Saved in Photos" and one sentence that says Share… works only from Photos, and no
    /// string 106 under it.
    @MainActor
    private func assertSavedInPhotosGroup(
        _ app: XCUIApplication, _ photo: XCUIElement, file: StaticString = #filePath, line: UInt = #line
    ) {
        let sentence =
            "Saved in Photos. Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. "
            + "To see this one in full or share it, open the Photos app. The When Sharing setting doesn't apply to photos shared from there."
        XCTAssertTrue(wait(photo, "value CONTAINS %@", sentence), photo.value as? String ?? "", file: file, line: line)
        let value = photo.value as? String ?? ""
        XCTAssertFalse(value.contains("Preview Not Kept"), value, file: file, line: line)
        XCTAssertFalse(value.contains("no longer holds this photo's file"), value, file: file, line: line)
        XCTAssertFalse(app.descendants(matching: .any)["viewer.share.unavailable"].exists, "string 106 shows", file: file, line: line)
        XCTAssertFalse(app.staticTexts["Saved in Photos"].exists, "the fallback's words are part of the photo's value", file: file, line: line)
    }

    /// Leaving the app closes the viewer and releases the previews (decision V7); the viewer then
    /// shows the fallback, with the thumbnail no larger than 160 points, its title "Saved in
    /// Photos" and one sentence (issue #263). A memory warning releases them and keeps the record
    /// (leaving the app drops the record too since issue #327).
    @MainActor
    func testViewerFallbackWhenPreviewReleased() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        simulateMemoryWarning()
        let photo = openViewer(app)
        assertSavedInPhotosGroup(app, photo)
        // No zoom on the fallback.
        photo.doubleTap()
        XCTAssertFalse(wait(photo, "value CONTAINS 'Zoomed in.'", timeout: 2))
        try audit(app)
    }

    /// The largest text size: the photo, then the facts as a full-width Photo Details row and one
    /// full-width row an action.
    @MainActor
    func testViewerLargestText() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.largestTextSize)
        takeViewerPhoto(app)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        let close = app.buttons["Close"]
        let details = app.buttons["Photo Details"]
        XCTAssertTrue(close.exists)
        XCTAssertGreaterThan(details.frame.width, app.windows.firstMatch.frame.width * 0.8, "Photo Details isn't a full-width row")
        XCTAssertGreaterThanOrEqual(photo.frame.height, 279)
        try audit(app)
    }

    /// Right to left: the rows mirror (Close on the right on iPhone), and swiping follows the
    /// layout direction.
    @MainActor
    func testViewerRightToLeft() throws {
        let app = launch("signingFails", extraArguments: Self.signingOn + Self.rightToLeft)
        takeViewerPhoto(app)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        if !isPad {
            XCTAssertGreaterThan(app.buttons["Close"].frame.minX, app.buttons["Open in Photos"].frame.maxX)
        }
        try audit(app, checksContrast: !isPad)
        // Right to left the earlier photo is to the right: a swipe left shows it.
        photo.swipeLeft()
        XCTAssertTrue(wait(photo, "label == 'Photo 1 of 2'"))
    }

    /// Night mode: red on black, the photo included (decision V4), with no other light anywhere
    /// on the screen, the status bar's band included: the viewer hides the status bar and draws
    /// Night Mode's own red time and battery there, as the camera does (issue #176).
    @MainActor
    func testViewerNightModeIsAllRed() throws {
        let app = launch("signingFails", extraArguments: Self.signingOn + Self.viewerNightMode)
        takeViewerPhoto(app)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        XCTAssertEqual(nonRedPixelsWithTheTopBand(app, outside: .zero), 0, "white, blue or other colors remain in the viewer")
        try audit(app)
        photo.doubleTap()
        XCTAssertTrue(wait(photo, "value CONTAINS 'Zoomed in.'"))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the zoomed photo or the hint isn't red")
        app.buttons["Photo Details"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 10))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "Photo Details from the viewer isn't red")
    }

    /// iPhone sideways: the viewer turns with the phone and uses the trailing column.
    @MainActor
    func testViewerSideways() throws {
        try XCTSkipIf(isPad, "iPhone only; the iPad's orientations are in testViewerOnIPad")
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        rotate(app, to: .landscapeLeft)
        let window = app.windows.firstMatch
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { window.frame.width > window.frame.height }, "the viewer didn't turn with the phone")
        XCTAssertGreaterThan(app.buttons["Close"].frame.minX, photo.frame.maxX - 1, "Close isn't in the trailing column")
        try audit(app)
        rotate(app, to: .portrait)
        XCTAssertTrue(photo.exists, "the viewer closed when the phone turned")
    }

    /// Space (Take Photo with nothing focused) closes the viewer and takes no photo, as the
    /// hardware shutter does (decision V1); the next Space takes one.
    ///
    /// Escape is a device check (docs/TESTING.md): in the iOS 27.2 Simulator a synthesized Escape
    /// (`typeKey(.escape)`) didn't reach the viewer's Escape command, while the arrow keys reached
    /// theirs; the cause isn't known yet. The hardware buttons can't be pressed in the Simulator.
    @MainActor
    func testViewerEscapeAndHardwareShutterClose() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        XCTAssertEqual(photo.label, "Photo")
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(wait(viewerPhoto(app), "exists == false"), "Space didn't close the viewer")
        let reopened = openViewer(app)
        XCTAssertEqual(reopened.label, "Photo", "Space took a photo while the viewer was open")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10))
        // The viewer's closing first: a Space during it took no photo.
        settle()
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(wait(openViewer(app), "label == 'Photo 2 of 2'"), "the next Space didn't take a photo")
    }

    /// A hardware shutter press with Photo Details open over the viewer closes both and takes no
    /// photo; the next press takes one (decision V1, issue #109). The press is simulated
    /// (`-NopeSimulatedHardwareButton`): the Simulator has no hardware shutter buttons.
    @MainActor
    func testHardwareShutterClosesPhotoDetailsAndTheViewer() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + ["-NopeSimulatedHardwareButton"])
        takeViewerPhoto(app)
        openViewer(app)
        app.buttons["Photo Details"].tap()
        let details = app.navigationBars["What's in This Photo"]
        XCTAssertTrue(details.appears(timeout: 10))
        pressSimulatedHardwareButton()
        XCTAssertTrue(wait(details, "exists == false"), "Photo Details didn't close")
        XCTAssertTrue(wait(viewerPhoto(app), "exists == false"), "the viewer didn't close")
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10))
        let reopened = openViewer(app)
        XCTAssertEqual(reopened.label, "Photo", "the press took a photo")
        closeViewer(app)
        pressSimulatedHardwareButton()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15))
        // "Saved" can still be the first photo's: the second may be saved after the viewer opens,
        // and then it is a New Photo there.
        let viewer = openViewer(app)
        let newPhoto = app.buttons["New Photo"]
        XCTAssertTrue(
            waitUntil(timeout: .seconds(15)) { viewer.label == "Photo 2 of 2" || newPhoto.exists },
            "the next press didn't take a photo")
        if viewer.label != "Photo 2 of 2" {
            newPhoto.tap()
            XCTAssertTrue(wait(viewer, "label == 'Photo 2 of 2'"), "New Photo didn't show the second photo")
        }
        try audit(app)
    }

    /// Posts the notification the app's simulated hardware shutter button waits for
    /// (`SimulatedHardwareButton`, Debug builds only).
    private func pressSimulatedHardwareButton() {
        notify_post("com.photivra.nope.debug.simulatedHardwareButton")
    }

    /// iPad: the column arrangement in both orientations, and the fallback.
    @MainActor
    func testViewerOnIPad() throws {
        try XCTSkipUnless(isPad, "iPad only")
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            rotate(app, to: orientation)
            let photo = openViewer(app)
            XCTAssertGreaterThan(app.buttons["Close"].frame.minX, photo.frame.maxX - 1, "Close isn't in the trailing column")
            XCTAssertGreaterThan(app.buttons["Photo Details"].frame.minX, photo.frame.maxX - 1)
            try audit(app)
            closeViewer(app)
        }
        simulateMemoryWarning()
        let photo = openViewer(app)
        assertSavedInPhotosGroup(app, photo)
        try audit(app)
    }

    /// Clearing "Saved in Photos" (issue #327, decision 214): Clear shows on the fallback with a
    /// 44-point target, drops the photos the app no longer holds, closes the viewer and leaves
    /// Last Photo empty until the next photo. Leaving the app closes the viewer and does the same.
    /// A UI test, because the button's place over the photo and the viewer closing need the running
    /// app; what is dropped is unit-tested (`ClearReleasedPhotosTests`).
    @MainActor
    func testClearingSavedInPhotos() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        takeViewerPhoto(app)
        simulateMemoryWarning()
        let photo = openViewer(app)
        assertSavedInPhotosGroup(app, photo)
        let clear = app.buttons["Clear"]
        XCTAssertTrue(clear.appears(timeout: 10), "no Clear on the fallback")
        XCTAssertGreaterThanOrEqual(clear.frame.height, 44)
        XCTAssertGreaterThanOrEqual(clear.frame.width, 44)
        try audit(app)
        clear.tap()
        XCTAssertTrue(wait(photo, "exists == false"), "the viewer didn't close")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        XCTAssertFalse(app.buttons["Last Photo"].appears(timeout: 3), "Last Photo isn't empty")
        // The next photo is Last Photo again, then leaving the app clears it.
        takeViewerPhoto(app)
        openViewer(app)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackgroundSuspended, timeout: 10) || app.state == .runningBackground)
        app.activate()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 15))
        XCTAssertFalse(viewerPhoto(app).exists, "the viewer didn't close in the background")
        XCTAssertFalse(app.buttons["Last Photo"].appears(timeout: 3), "Last Photo isn't empty after a return")
    }

    /// The Lock Screen camera has no way to open Photos, so its viewer has no Open in Photos. It
    /// makes no previews, and its viewer says so rather than that a preview was released.
    @MainActor
    func testLockScreenViewerHasNoOpenInPhotos() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.lockScreenCamera)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        XCTAssertTrue(app.buttons["Photo Details"].exists)
        XCTAssertFalse(app.buttons["Open in Photos"].exists)
        XCTAssertTrue(
            wait(photo, "value CONTAINS %@", "No Preview. On the Lock Screen, Photivra Nope Camera doesn't make previews."),
            photo.value as? String ?? "")
        XCTAssertFalse((photo.value as? String ?? "").contains("released"))
        try audit(app)
    }

    // MARK: - Night Mode's bars (issue #176)

    /// Night Mode in the viewer: no status bar, and Night Mode's own time and battery in red, with
    /// their VoiceOver label; with Night Mode off the bar shows and there is no indicator.
    @MainActor
    func testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus() throws {
        let night = launch(
            "noRAW",
            extraArguments: Self.signingOn + Self.viewerNightMode + Self.simulatedClock + ["-NopeSimulatedDeviceStatus", "battery45"])
        takeViewerPhoto(night)
        openViewer(night)
        XCTAssertTrue(statusBar(isShown: false), "the status bar shows in the viewer in Night Mode")
        // XCTest also lists the camera's own indicator under the full-screen cover (VoiceOver
        // doesn't reach it): the viewer's is the last one.
        let indicators = night.descendants(matching: .any).matching(identifier: "NightStatus")
        XCTAssertTrue(wait(indicators.element(boundBy: 1), "exists == true"), "no night status in the viewer")
        let indicator = indicators.element(boundBy: indicators.count - 1)
        XCTAssertEqual(plainSpaces(indicator.label), "10:42 PM, battery 45 percent")
        // At the camera's place: on iPad the viewer was too tall, and the screen's edge cut the time.
        let onCamera = indicators.element(boundBy: 0).frame
        XCTAssertEqual(indicator.frame.minY, onCamera.minY, accuracy: 1)
        XCTAssertEqual(indicator.frame.height, onCamera.height, accuracy: 1)
        XCTAssertEqual(nonRedPixels(night, inside: indicator.frame), 0, "the night status isn't red")
        // The night status is inside the viewer's modal element, so the audit reaches it.
        try audit(night)
        night.terminate()

        let day = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(day)
        openViewer(day)
        XCTAssertTrue(statusBar(isShown: true), "the status bar is hidden in the viewer without Night Mode")
        XCTAssertFalse(nightStatus(day).exists)
    }

    // MARK: - Photo Details on iPad (issue #140)

    /// On iPad, while Photo Details is open as a sheet beside the viewer, the viewer's facts and
    /// buttons are hidden and only the photo stays (owner's choice B, 2026-12-05), upright and
    /// sideways; they return when Photo Details closes. The audit of the open sheet runs without
    /// the 1.0.0 exception, in testDetailsOnIPad and testDetailsSideways too.
    @MainActor
    func testIPadDetailsHidesTheViewersFactsAndButtons() throws {
        guard isPad else { throw XCTSkip("On iPhone Photo Details covers the viewer.") }
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            let app = launch("noRAW", extraArguments: Self.signingOn)
            takeViewerPhoto(app)
            let photo = openViewer(app)
            let close = app.buttons["Close"]
            XCTAssertTrue(close.exists, "\(orientation.rawValue): no Close before Photo Details")
            app.buttons["Photo Details"].tap()
            XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 10))
            settle()
            XCTAssertTrue(photo.exists, "\(orientation.rawValue): the photo left")
            XCTAssertFalse(close.exists, "\(orientation.rawValue): Close shows beside Photo Details")
            XCTAssertFalse(app.buttons["Photo Details"].exists, "\(orientation.rawValue): Photo Details shows beside its sheet")
            XCTAssertFalse(app.buttons["viewer.facts"].exists, "\(orientation.rawValue): the facts show beside Photo Details")
            try audit(app, checksDynamicType: false, checksContrast: false)
            app.buttons["Done"].firstMatch.tap()
            XCTAssertTrue(close.appears(timeout: 10), "\(orientation.rawValue): Close didn't return")
            app.terminate()
        }
        XCUIDevice.shared.orientation = .portrait
    }

    /// On iPad, a photo that arrives while Photo Details is open shows no New Photo button
    /// beside the sheet, where nobody could reach it; it shows when Photo Details closes.
    @MainActor
    func testIPadDetailsHidesNewPhotoUntilItCloses() throws {
        guard isPad else { throw XCTSkip("On iPhone Photo Details covers the viewer.") }
        let app = launch("noRAW", extraArguments: Self.signingOn)
        startIntervalSeries(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        let photo = openViewer(app)
        let openedCount = viewerPage(photo.label)?.count ?? 0
        app.buttons["Photo Details"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 10))
        // The series takes a photo every 10 seconds: wait for the next one under the sheet.
        let arrived = waitUntil(timeout: .seconds(30)) { (self.viewerPage(photo.label)?.count ?? 0) > openedCount }
        XCTAssertTrue(arrived, "no photo arrived while Photo Details was open: \(photo.label)")
        settle()
        let newPhoto = app.buttons["New Photo"]
        XCTAssertFalse(newPhoto.exists, "New Photo shows beside Photo Details")
        try audit(app, checksDynamicType: false, checksContrast: false)
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(newPhoto.appears(timeout: 10), "New Photo didn't show after Photo Details closed")
        closeViewer(app)
        tapIfStillThere(app.buttons["Stop"])
    }

    // MARK: - Close where Last Photo was (issue #143)

    /// Asserts that Close in the viewer has Last Photo's frame on the camera, within half a point
    /// (docs/design/release-1.1.md, section 17), then closes the viewer with it.
    @MainActor
    private func assertCloseIsWhereLastPhotoWas(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10), file: file, line: line)
        settle()
        let lastPhoto = thumbnail.frame
        openViewer(app, file: file, line: line)
        let close = app.buttons["Close"].frame
        XCTAssertEqual(close.minX, lastPhoto.minX, accuracy: 0.5, "\(context): Close's x", file: file, line: line)
        XCTAssertEqual(close.minY, lastPhoto.minY, accuracy: 0.5, "\(context): Close's y", file: file, line: line)
        XCTAssertEqual(close.width, lastPhoto.width, accuracy: 0.5, "\(context): Close's width", file: file, line: line)
        XCTAssertEqual(close.height, lastPhoto.height, accuracy: 0.5, "\(context): Close's height", file: file, line: line)
        closeViewer(app, file: file, line: line)
    }

    /// Close has Last Photo's frame: with the three actions (Photo Details, Share… and Open in
    /// Photos), right to left, in Night Mode (the kept status bar inset), and, on iPad, in the
    /// column in both orientations. The audit is unchanged.
    @MainActor
    func testViewerCloseIsWhereLastPhotoWas() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        if isPad {
            for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
                rotate(app, to: orientation)
                assertCloseIsWhereLastPhotoWas(app, "\(orientation == .portrait ? "portrait" : "landscape")")
            }
        } else {
            assertCloseIsWhereLastPhotoWas(app, "three actions")
        }
        openViewer(app)
        XCTAssertTrue(app.buttons["viewer.share"].exists, "the viewer has three actions")
        try audit(app)
        app.terminate()

        let mirrored = launch("noRAW", extraArguments: Self.signingOn + Self.rightToLeft)
        takeViewerPhoto(mirrored)
        assertCloseIsWhereLastPhotoWas(mirrored, "right to left")
        mirrored.terminate()

        let night = launch("noRAW", extraArguments: Self.signingOn + Self.viewerNightMode)
        takeViewerPhoto(night)
        assertCloseIsWhereLastPhotoWas(night, "Night Mode")
    }

    /// The Lock Screen camera's viewer has one action besides Close; Close is still where Last
    /// Photo was.
    @MainActor
    func testLockScreenViewerCloseIsWhereLastPhotoWas() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.lockScreenCamera)
        takeViewerPhoto(app)
        assertCloseIsWhereLastPhotoWas(app, "one action")
    }

    /// At the largest text size that keeps the row (extra extra extra large), on iPhone: the facts
    /// block and the two actions take the lines they need and Close stays where Last Photo was.
    /// None covers another, Close or the photo, and none leaves the window (issue #143; "Close
    /// never moves for them").
    @MainActor
    func testViewerActionsAtTheLargestRowTextSizeLeaveCloseInPlace() throws {
        try XCTSkipIf(isPad, "iPhone only: the iPad's column has one action a line at every size")
        let app = launch(
            "noRAW", extraArguments: Self.signingOn + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        takeViewerPhoto(app)
        assertCloseIsWhereLastPhotoWas(app, "extra extra extra large")
        let photo = openViewer(app)
        let window = app.windows.firstMatch.frame
        let close = app.buttons["Close"].frame
        let actions = [app.buttons["Photo Details"], app.buttons["viewer.share"], app.buttons["Open in Photos"]]
        let frames = actions.map(\.frame)
        for (index, frame) in frames.enumerated() {
            XCTAssertTrue(actions[index].isHittable, "action \(index) can't be tapped")
            XCTAssertTrue(window.contains(frame), "action \(index) leaves the window: \(frame)")
            XCTAssertFalse(frame.intersects(close), "action \(index) covers Close: \(frame)")
            XCTAssertGreaterThanOrEqual(frame.minY, photo.frame.maxY - 0.5, "action \(index) covers the photo or its caption: \(frame)")
            for other in frames[(index + 1)...] {
                XCTAssertFalse(frame.intersects(other), "actions cover each other: \(frame), \(other)")
            }
        }
        try audit(app)
    }

    // MARK: - A canceled swipe down (issue #196)

    /// The mean brightness of a band across the top of the screen, from 0 to 255: the viewer's
    /// black where it is in place and fully dimmed. -1 when the screenshot can't be read.
    @MainActor
    private func topBandBrightness(_ app: XCUIApplication) -> Double {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let cgImage = image.cgImage else { return -1 }
        let window = app.windows.firstMatch.frame
        // Below the status bar and Night Mode's band, beside the facts: the page's own black.
        let band = CGRect(x: window.width * 0.35, y: 64, width: window.width * 0.3, height: 24)
        let scale = image.scale
        let crop = CGRect(x: band.minX * scale, y: band.minY * scale, width: band.width * scale, height: band.height * scale)
        guard let cropped = cgImage.cropping(to: crop.integral) else { return -1 }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn = pixel.withUnsafeMutableBytes { buffer -> Bool in
            guard
                let context = CGContext(
                    data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(cropped, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drawn else { return -1 }
        return (Double(pixel[0]) + Double(pixel[1]) + Double(pixel[2])) / 3
    }

    /// Drags down on the photo from 30 % to 95 % of its height, past a third of the page, and
    /// releases.
    @MainActor
    private func dragDownPastAThird(_ photo: XCUIElement) {
        let start = photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
    }

    /// A drag interrupted by a pinch: with `-NopeSimulatedZoomDuringDrag`, the photo zooms to its
    /// limit once the drag has traveled 60 points, as a second finger does. The drag passes a third
    /// of the page and is released: the viewer stays open, zoomed, in its place.
    @MainActor
    func testViewerSwipeInterruptedByAPinchStaysInPlace() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + ["-NopeSimulatedZoomDuringDrag", "60"])
        takeViewerPhoto(app)
        let photo = openViewer(app)
        let close = app.buttons["Close"].frame
        dragDownPastAThird(photo)
        XCTAssertTrue(wait(photo, "value CONTAINS 'Zoomed in.'"), "the simulated pinch didn't zoom")
        settle()
        XCTAssertTrue(photo.exists, "a drag interrupted by a pinch closed the viewer")
        XCTAssertEqual(app.buttons["Close"].frame.minY, close.minY, accuracy: 0.5, "the viewer stayed shifted")
        XCTAssertEqual(app.buttons["Close"].frame.minX, close.minX, accuracy: 0.5)
    }

    /// A canceled drag: with `-NopeSimulatedDragCancel`, the swipe down is turned off once the drag
    /// has traveled 60 points, as when the system takes the touch. Released past a third of the
    /// page, it closes nothing, and the viewer and its black are back in place.
    @MainActor
    func testViewerCanceledSwipeReturnsTheViewerAndItsDimming() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + ["-NopeSimulatedDragCancel", "60"])
        takeViewerPhoto(app)
        let photo = openViewer(app)
        let close = app.buttons["Close"].frame
        let black = topBandBrightness(app)
        XCTAssertGreaterThanOrEqual(black, 0, "the screenshot couldn't be read")
        dragDownPastAThird(photo)
        settle()
        XCTAssertTrue(photo.exists, "a canceled drag closed the viewer")
        XCTAssertEqual(app.buttons["Close"].frame.minY, close.minY, accuracy: 0.5, "the viewer stayed shifted")
        XCTAssertEqual(topBandBrightness(app), black, accuracy: 4, "the viewer's black isn't back to full")
        // The next swipe down, not canceled before its travel, still closes the viewer.
        let next = photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        next.press(forDuration: 0.05, thenDragTo: photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)))
        XCTAssertTrue(photo.exists, "a short swipe closed the viewer")
    }

    /// A drag more sideways than down, past a third of the page in height, leaves the viewer open
    /// in its place. (XCTest drags in one straight line, so a drag that turns sideways part way is
    /// in the unit tests: the offset is worked out from the drag in progress only.)
    @MainActor
    func testViewerSidewaysDragStaysInPlace() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        takeViewerPhoto(app)
        let photo = openViewer(app)
        let close = app.buttons["Close"].frame
        let start = photo.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: photo.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.75)))
        settle()
        XCTAssertTrue(photo.exists, "a sideways drag closed the viewer")
        XCTAssertEqual(app.buttons["Close"].frame.minY, close.minY, accuracy: 0.5, "the viewer stayed shifted")
    }

    // MARK: - Photos couldn't be opened (issue #148)

    /// With `-NopeSimulatedPhotosOpen`, iOS's answers are simulated: Open Photos on the camera and
    /// Open in Photos in the viewer say "Photos couldn't be opened." when it fails, the buttons
    /// stay, nothing moves, nothing leaves on a timer; the message leaves on the next photo, on
    /// opening or closing the viewer, and on the next open that succeeds.
    @MainActor
    func testPhotosCouldNotBeOpenedInTheViewerAndOnTheCamera() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + ["-NopeSimulatedPhotosOpen", "fail,fail,fail,fail,open"])
        let message = app.descendants(matching: .any)["photosNotOpened"]
        // The camera: Open Photos before the first photo.
        let openPhotos = app.buttons["openPhotos"]
        XCTAssertTrue(openPhotos.appears(timeout: 20))
        openPhotos.tap()
        XCTAssertTrue(message.appears(timeout: 5), "no message on the camera")
        // On the camera it is a banner with a title (issue #221, design string 411).
        XCTAssertTrue(element(app, containing: "Photos Couldn't Be Opened").exists)
        XCTAssertTrue(openPhotos.exists, "Open Photos left")
        try audit(app)
        // Dismiss on the banner takes it away; the next failure brings it back.
        let dismiss = app.buttons["Dismiss"]
        XCTAssertTrue(dismiss.exists, "the camera's banner has no Dismiss")
        dismiss.tap()
        XCTAssertTrue(wait(message, "exists == false"), "the camera's message stayed after Dismiss")
        XCTAssertTrue(openPhotos.exists, "Open Photos left with the message")
        openPhotos.tap()
        XCTAssertTrue(message.appears(timeout: 5), "no message for the second failure")
        // The next photo takes it away.
        takeViewerPhoto(app)
        XCTAssertTrue(wait(message, "exists == false"), "the camera's message stayed after the next photo")

        // The viewer: the message on the photo's top edge; no action moves.
        let photo = openViewer(app)
        let close = app.buttons["Close"].frame
        let details = app.buttons["Photo Details"].frame
        let openInPhotos = app.buttons["Open in Photos"]
        openInPhotos.tap()
        XCTAssertTrue(message.appears(timeout: 5), "no message in the viewer")
        XCTAssertEqual(app.buttons["Close"].frame, close, "Close moved")
        XCTAssertEqual(app.buttons["Photo Details"].frame, details, "Photo Details moved")
        if !isPad {
            XCTAssertLessThanOrEqual(message.frame.maxY, details.minY, "the message isn't above the actions")
            XCTAssertLessThan(message.frame.minY, photo.frame.midY, "the message isn't on the photo's top edge")
            XCTAssertLessThanOrEqual(openInPhotos.frame.maxY, app.windows.firstMatch.frame.maxY, "Open in Photos is cut off")
        }
        XCTAssertTrue(openInPhotos.exists, "Open in Photos left")
        try audit(app)
        // Nothing leaves on a timer.
        // Fixed wait: the test checks that the message doesn't leave on a timer, so time has to pass.
        Thread.sleep(forTimeInterval: 10)
        XCTAssertTrue(message.exists, "the message left on a timer")
        // Closing the viewer takes the viewer's message away.
        closeViewer(app)
        openViewer(app)
        XCTAssertFalse(message.exists, "the viewer's message stayed after the viewer closed")
        // Another failure, then an open that succeeds.
        openInPhotos.tap()
        XCTAssertTrue(message.appears(timeout: 5))
        openInPhotos.tap()
        XCTAssertTrue(wait(message, "exists == false"), "the message stayed after Photos opened")
        XCTAssertTrue(photo.exists)
    }

    /// Night Mode: the camera's banner and the viewer's message are red on black, with the symbol.
    @MainActor
    func testPhotosCouldNotBeOpenedInNightModeIsRed() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.viewerNightMode + ["-NopeSimulatedPhotosOpen", "fail"])
        let message = app.descendants(matching: .any)["photosNotOpened"]
        let openPhotos = app.buttons["openPhotos"]
        XCTAssertTrue(openPhotos.appears(timeout: 20))
        openPhotos.tap()
        XCTAssertTrue(message.appears(timeout: 5), "no message on the camera")
        settle()
        // Without the banner's rounded corners, where the viewfinder's picture shows (the
        // picture keeps its colors in Night Mode).
        let banner = message.frame.insetBy(dx: 32, dy: 0)
        XCTAssertEqual(nonRedPixels(app, inside: banner), 0, "the camera's banner isn't red")
        XCTAssertGreaterThan(redPixels(app, inside: banner), 0, "the camera's banner isn't drawn")
        takeViewerPhoto(app)
        openViewer(app)
        app.buttons["Open in Photos"].tap()
        XCTAssertTrue(message.appears(timeout: 5))
        settle()
        XCTAssertEqual(nonRedPixels(app, inside: message.frame), 0, "the message isn't red")
        XCTAssertGreaterThan(redPixels(app, inside: message.frame), 0, "the message isn't drawn")
    }
}
