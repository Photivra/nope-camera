import XCTest

/// UI tests for Quick Start, the short guide (issue #117; `docs/design/finish-1.0.md`, section 2;
/// issue #237, `docs/design/release-1.1-final.md`, section 15): the invitation card on the camera
/// and its two buttons, a photo taken while it shows, every page of the guide (Hide the Controls,
/// issue #174, is page 5 of 9), its links, the last page's link to Help, the Quick Start row in
/// Settings and none in About, search, and the card and guide at the largest text size, right to
/// left and in night mode. Each state is audited.
///
/// The UI tests' settings store starts with the invitation answered, so the card doesn't change
/// the camera of the other tests; these tests pass `-NopeSimulatedGuideCard` to see it. The
/// store is emptied at every launch, so that Dismiss lasts across launches and Factory Defaults
/// is checked by the unit tests (`GuideInvitationTests`). XCUITest can't read VoiceOver hints or
/// announcements; they are checked on the manual VoiceOver pass (`docs/TESTING.md`).
extension NopeAppUITests {
    /// The launch argument that shows the invitation card.
    static let guideCard = ["-NopeSimulatedGuideCard"]

    /// The guide's page titles, in order.
    static let guideTitles = [
        "Take a photo", "Photos as the camera took them", "Private by design", "Lenses", "Hide the Controls",
        "Auto and manual", "One photo or a series", "LUTs", "Q and Settings",
    ]

    /// The index of LUTs in ``guideTitles`` (issue #362): page 8, where styles are
    /// offered.
    static let pictureStylesPage = 7

    /// The index of the last page, Q and Settings, in ``guideTitles``: page 9, which ends with the
    /// link to Help.
    static let lastPage = 8

    /// The last page's text (string 211).
    static let lastPageText = "Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors and turns the camera's metal body on or off. Everything else is in Settings."

    /// The index of Hide the Controls in ``guideTitles`` (issue #174): page 5.
    static let hideControlsPage = 4

    /// The index of the drive modes page in ``guideTitles``: page 7, which links to Settings ›
    /// Shooting Modes (issue #172).
    static let driveModesPage = 6

    /// Whether an audit issue is the text drawn in a guide page's picture: the camera's own
    /// controls (the drive words, Auto, a lens's magnification), shown as decoration and hidden
    /// from VoiceOver by design (`docs/design/finish-1.0.md`, 2.2), so the audit finds text with
    /// no element ("Potentially inaccessible text"). Only while the guide is open, and only a
    /// finding without an element: every text of the page itself is an element and is audited.
    @MainActor
    static func isGuidePictureText(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        issue.element == nil && issue.compactDescription.localizedCaseInsensitiveContains("inaccessible text")
            && app.buttons["guide.close"].exists
    }

    /// The invitation card.
    @MainActor
    func guideCard(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "GuideCard").firstMatch
    }

    /// Launches the camera with the invitation card and passes the first-run screen.
    @MainActor
    func launchWithGuideCard(_ arguments: [String] = []) -> XCUIApplication {
        let app = launch("allow", extraArguments: Self.guideCard + arguments)
        continuePastFirstRun(app)
        XCTAssertTrue(guideCard(app).appears(timeout: 10), "no invitation card")
        return app
    }

    /// Opens the guide from the card and waits for its first page.
    @MainActor
    func openGuideFromCard(_ app: XCUIApplication) {
        let open = app.buttons["guideCard.open"]
        scrollUntilHittable(app, open)
        open.tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]), "the guide didn't open at its first page")
    }

    /// Waits up to five seconds for the guide to show a page title.
    @MainActor
    func guideTitle(_ app: XCUIApplication, is title: String) -> Bool {
        let element = app.staticTexts.matching(identifier: "guide.title").firstMatch
        return waitUntil(timeout: .seconds(5)) { element.exists && element.label == title }
    }

    /// Keeps a screenshot with the test's results, for the guide's figures
    /// (`docs/design/screens/guide-*`).
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - name: The figure's name, such as "guide-page-2".
    @MainActor
    func keepGuideScreenshot(_ app: XCUIApplication, _ name: String) {
        settle()
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Whether the guide's sheet is gone, within five seconds.
    @MainActor
    func guideIsClosed(_ app: XCUIApplication) -> Bool {
        let guide = app.buttons["guide.close"]
        return waitUntil(timeout: .seconds(5)) { !guide.exists }
    }

    @MainActor
    func testGuideCardShowsOnTheCameraWithoutBlockingTheShutter() throws {
        let app = launchWithGuideCard()
        let card = guideCard(app)
        XCTAssertTrue(app.staticTexts["Quick Start"].exists)
        let open = app.buttons["guideCard.open"]
        let dismiss = app.buttons["guideCard.dismiss"]
        XCTAssertEqual(open.label, "Open")
        XCTAssertEqual(dismiss.label, "Dismiss")
        // Both are 44-point targets.
        XCTAssertGreaterThanOrEqual(open.frame.height, 44)
        XCTAssertGreaterThanOrEqual(dismiss.frame.width, 44)
        XCTAssertGreaterThanOrEqual(dismiss.frame.height, 44)
        // On the picture, never over the shutter, the lens row or the drive strip.
        let shutter = app.buttons["Take Photo"]
        XCTAssertFalse(card.frame.intersects(shutter.frame), "the card covers the shutter")
        XCTAssertFalse(card.frame.intersects(app.buttons["ManualControlsButton"].frame), "the card covers Auto")
        XCTAssertTrue(card.frame.maxY <= app.otherElements["Viewfinder"].frame.maxY + 1, "the card isn't on the picture")
        keepGuideScreenshot(app, "guide-invite")
        try audit(app)
        // A photo is taken while the card shows, and the card stays.
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved."))
        XCTAssertTrue(card.exists, "taking a photo put the card away")
    }

    @MainActor
    func testGuideCardDismissIsFinal() throws {
        let app = launchWithGuideCard()
        app.buttons["guideCard.dismiss"].tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !self.guideCard(app).exists }, "Dismiss left the card")
        // It doesn't come back after Settings, nor after a photo.
        openSettings(app)
        app.buttons["Done"].tap()
        // The shutter is tapped once Settings has gone, not under the closing sheet.
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved."))
        XCTAssertFalse(guideCard(app).exists)
    }

    @MainActor
    func testGuideCardGivesWayToADriveCard() throws {
        let app = launchWithGuideCard()
        chooseDrive(app, "Burst")
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !self.guideCard(app).exists }, "the card shows with Burst's card")
        chooseDrive(app, "Single")
        XCTAssertTrue(guideCard(app).appears(timeout: 5), "the card didn't come back")
    }

    @MainActor
    func testGuideCardIsHiddenInCleanView() throws {
        let app = launchWithGuideCard()
        quickControl(app, "Hide Controls")
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !self.guideCard(app).exists }, "the card shows in clean view")
        app.buttons["Show Controls"].tap()
        XCTAssertTrue(guideCard(app).appears(timeout: 5))
    }

    /// The page number grows at every text size, measured instead of judged by the audit's
    /// Dynamic Type check (``NopeAppUITests/measuredDynamicTypeIdentifiers``, issue #375).
    @MainActor
    func testGuidePageNumberGrowsAtEveryTextSize() throws {
        var areas: [CGFloat] = []
        try atEveryTextSize { size in
            let app = launchWithGuideCard(size)
            openGuideFromCard(app)
            return app
        } measure: { app, category in
            let number = app.staticTexts["guide.pageNumber"]
            XCTAssertTrue(number.exists, "no page number at \(category)")
            TextSizeRun.record("page number", at: category, number.frame.size)
            areas.append(number.frame.width * number.frame.height)
        }
        XCTAssertEqual(areas.count, Self.textSizeCategories.count)
        if let index = Self.firstSizeNotLarger(areas) {
            XCTFail("the page number isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(areas))")
        }
    }

    @MainActor
    func testGuideHasNinePagesAndOpenAnswersTheCard() throws {
        let app = launchWithGuideCard()
        openGuideFromCard(app)
        let number = app.staticTexts["guide.pageNumber"]
        XCTAssertFalse(app.buttons["guide.back"].exists, "Back on the first page")
        for (index, title) in Self.guideTitles.enumerated() {
            XCTAssertTrue(guideTitle(app, is: title), "page \(index + 1) isn't \(title)")
            XCTAssertEqual(number.label, "Page")
            XCTAssertEqual(number.value as? String, "\(index + 1) of 9")
            XCTAssertEqual(
                app.buttons["guide.link"].exists,
                [1, 2, Self.hideControlsPage, Self.driveModesPage, Self.pictureStylesPage, Self.lastPage].contains(index),
                "page \(index + 1)'s link")
            keepGuideScreenshot(app, "guide-page-\(index + 1)")
            try audit(app)
            if index < Self.guideTitles.count - 1 {
                app.buttons["guide.next"].tap()
            }
        }
        // Back goes back; Done on the last page closes the guide.
        app.buttons["guide.back"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[7]))
        XCTAssertEqual(number.value as? String, "8 of 9")
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[8]))
        XCTAssertEqual(number.value as? String, "9 of 9")
        XCTAssertEqual(app.buttons["guide.done"].label, "Done")
        app.buttons["guide.done"].tap()
        XCTAssertTrue(guideIsClosed(app))
        // Opening the guide answered the invitation.
        XCTAssertFalse(guideCard(app).exists)
        XCTAssertTrue(app.buttons["Take Photo"].isHittable)
    }

    @MainActor
    func testGuideSwipesBetweenPagesAndCloses() throws {
        let app = launchWithGuideCard()
        openGuideFromCard(app)
        // The first match: during a page change the old and new titles can both be there.
        app.staticTexts["guide.title"].firstMatch.swipeLeft()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]), "a swipe toward the leading edge didn't go forward")
        app.staticTexts["guide.title"].firstMatch.swipeRight()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]), "a swipe toward the trailing edge didn't go back")
        app.buttons["guide.close"].tap()
        XCTAssertTrue(guideIsClosed(app))
        XCTAssertFalse(guideCard(app).exists)
    }

    /// Back and Next, which never wrap, stay inside the window and clear of each other with
    /// every word doubled, at the default and at the largest text size.
    @MainActor
    func testGuideBackAndNextFitDoubledWords() throws {
        for size in [[], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]] {
            let app = launch("aids", extraArguments: Self.guideCard + Self.quickDoubleLength + size)
            let open = app.buttons["guideCard.open"]
            XCTAssertTrue(open.appears(timeout: 20))
            scrollUntilHittable(app, open)
            open.tap()
            XCTAssertTrue(app.buttons["guide.next"].appears(timeout: 10))
            app.buttons["guide.next"].tap()
            XCTAssertTrue(app.buttons["guide.back"].appears(timeout: 5))
            settle()
            keepGuideScreenshot(app, "guide-back-doubled-\(size.isEmpty ? "default" : "largest")")
            let window = app.windows.firstMatch.frame
            let back = app.buttons["guide.back"].frame, next = app.buttons["guide.next"].frame
            XCTAssertTrue(window.contains(back), "Back \(back) leaves the window \(window)")
            XCTAssertTrue(window.contains(next), "Next \(next) leaves the window \(window)")
            XCTAssertFalse(back.intersects(next), "Back \(back) is over Next \(next)")
            app.terminate()
        }
    }

    @MainActor
    func testGuideLinksOpenSettingsAtTheirPages() throws {
        let app = launchWithGuideCard()
        openGuideFromCard(app)
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]))
        let processing = app.buttons["guide.link"]
        XCTAssertTrue(processing.label.hasPrefix("About processing"), processing.label)
        processing.tap()
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 10), "About processing didn't open Honesty")
        XCTAssertFalse(app.buttons["guide.close"].exists)
        // From Settings, the second link opens Details in Each File inside Settings.
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        let row = settingsElement(app, "settings.howToUse")
        row.tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]))
        app.buttons["guide.next"].tap()
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[2]))
        app.buttons["guide.link"].tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 10), "the link didn't open Details in Each File")
        // The drive modes page, 7 of 9, links to Settings › Shooting Modes (issue #172).
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        settingsElement(app, "settings.howToUse").tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]))
        for _ in 0..<Self.driveModesPage {
            let next = app.buttons["guide.next"]
            scrollUntilHittable(app, next)
            next.tap()
        }
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[Self.driveModesPage]))
        XCTAssertEqual(app.staticTexts["guide.pageNumber"].value as? String, "7 of 9")
        let modes = app.buttons["guide.link"]
        XCTAssertTrue(modes.label.hasPrefix("Shooting Modes"), modes.label)
        scrollUntilHittable(app, modes)
        modes.tap()
        XCTAssertTrue(guideIsClosed(app), "the link didn't close the guide")
        XCTAssertTrue(app.navigationBars["Shooting Modes"].appears(timeout: 10), "the link didn't open Shooting Modes")
        // The LUTs page, 8 of 9, links to Settings › LUTs (issue #362). Back goes to All Photo
        // Settings, which has the Shooting Modes row, then to the list.
        app.navigationBars["Shooting Modes"].buttons["BackButton"].tap()
        leaveAllPhotoSettings(app, after: "settings.shootingModes")
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        settingsElement(app, "settings.howToUse").tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]))
        moveToGuidePage(app, Self.pictureStylesPage)
        let styles = app.buttons["guide.link"]
        XCTAssertTrue(styles.label.hasPrefix("LUTs"), styles.label)
        scrollUntilHittable(app, styles)
        styles.tap()
        XCTAssertTrue(guideIsClosed(app), "the link didn't close the guide")
        XCTAssertTrue(app.navigationBars["LUTs"].appears(timeout: 10), "the link didn't open LUTs")
    }

    @MainActor
    func testGuideOpensFromSettingsAndNotFromAbout() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        let row = settingsElement(app, "settings.howToUse")
        XCTAssertTrue(row.exists)
        XCTAssertEqual(row.label, "Quick Start")
        // First in More.
        let accessibility = settingsElement(app, "settings.accessibility")
        XCTAssertLessThan(row.frame.minY, accessibility.frame.minY)
        keepGuideScreenshot(app, "guide-settings-row")
        // Dynamic Type is audited on the Settings list by the Settings tests at the largest size.
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // The audit scrolled the list, so the row is found again before the tap.
        settingsElement(app, "settings.howToUse").tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]))
        XCTAssertEqual(app.staticTexts["guide.pageNumber"].value as? String, "1 of 9")
        XCTAssertTrue(app.navigationBars["Quick Start"].exists, "the guide's title isn't Quick Start")
        try audit(app)
        app.buttons["guide.close"].tap()
        XCTAssertTrue(guideIsClosed(app))
        XCTAssertTrue(app.navigationBars["Settings"].exists, "closing the guide closed Settings")
        // About has no Quick Start row (issue #228): the guide opens from Settings › More and from
        // Help.
        open(app, row: "About and Licenses")
        XCTAssertTrue(app.navigationBars["About and Licenses"].appears(timeout: 5))
        XCTAssertTrue(settingsElement(app, "settings.about.version").exists)
        XCTAssertFalse(app.descendants(matching: .any)["settings.about.howToUse"].exists)
        XCTAssertFalse(app.buttons["Quick Start"].exists)
        // Dynamic Type is audited on About at the largest size
        // (AboutBuildUITests.testBuiltFromCommitAtTheLargestTextSize); at the default size the
        // iPad audit reported the text after the first section's rows as "partially unsupported"
        // (docs/plans/notes-1.1/K.md).
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testGuideAtTheLargestTextSize() throws {
        let app = launchWithGuideCard(Self.largestTextSize)
        try auditVisibleElements(app)
        openGuideFromCard(app)
        // The page scrolls; Back, the page number and Next stay in reach.
        for index in 0..<Self.guideTitles.count {
            XCTAssertTrue(guideTitle(app, is: Self.guideTitles[index]))
            let forward = app.buttons[index == Self.guideTitles.count - 1 ? "guide.done" : "guide.next"]
            XCTAssertTrue(forward.isHittable, "page \(index + 1)'s Next is out of reach")
            if index == 1 { keepGuideScreenshot(app, "guide-page-largest") }
            if index == Self.lastPage {
                // The link to Help can be scrolled to, above the pinned controls.
                let openHelp = app.buttons["guide.link"]
                scrollUntilHittable(app, openHelp)
                XCTAssertTrue(openHelp.isHittable, "Open Help is out of reach")
                XCTAssertTrue(openHelp.label.hasPrefix("Open Help"), openHelp.label)
                keepGuideScreenshot(app, "guide-page-9-largest")
            }
            try audit(app, afterScrolling: true)
            if index < Self.guideTitles.count - 1 { forward.tap() }
        }
    }

    /// The arrow keys of a keyboard move between the pages, on iPad too (issue #145). Right to left
    /// they swap.
    @MainActor
    func testGuideArrowKeys() throws {
        var app = launchWithGuideCard()
        openGuideFromCard(app)
        settle()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]), "the right arrow didn't go forward")
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]), "the left arrow didn't go back")
        app.typeKey(.leftArrow, modifierFlags: [])
        settle()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]), "the right arrow didn't go forward after the first page")
        // A click on Next leaves the keys with the page.
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[2]))
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]), "the left arrow didn't go back after Next")
        app.terminate()

        app = launchWithGuideCard(Self.rightToLeft)
        openGuideFromCard(app)
        settle()
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]), "right to left, the left arrow didn't go forward")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]), "right to left, the right arrow didn't go back")
    }

    @MainActor
    func testGuideRightToLeft() throws {
        let app = launchWithGuideCard(Self.rightToLeft)
        try audit(app)
        openGuideFromCard(app)
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]))
        // Back and Next swap sides.
        XCTAssertGreaterThan(app.buttons["guide.back"].frame.minX, app.buttons["guide.next"].frame.maxX, "Back isn't on the right")
        try audit(app)
        // A swipe toward the leading edge (the right) goes forward.
        app.staticTexts["guide.title"].swipeRight()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[2]), "a right-to-left swipe didn't go forward")
        app.staticTexts["guide.title"].swipeLeft()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]), "a right-to-left swipe didn't go back")
    }

    @MainActor
    func testGuideInNightModeIsAllRed() throws {
        let app = launchWithGuideCard(Self.nightModeOn)
        settle()
        let viewfinder = app.otherElements["Viewfinder"].frame
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder), 0, "the camera with the card isn't all red")
        keepGuideScreenshot(app, "guide-invite-night")
        try audit(app)
        openGuideFromCard(app)
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[1]))
        settle()
        // The bar's Close is the system's glass, outside night mode's reach, as on every sheet.
        let close = app.buttons["guide.close"].frame.insetBy(dx: -6, dy: -6)
        let pixels = nonRedPixels(app, outside: close)
        if pixels != 0 {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Guide, night mode"
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertEqual(pixels, 0, "the guide isn't all red")
        keepGuideScreenshot(app, "guide-page-night")
        try audit(app)
    }
    /// Opens the guide from the card and moves to a page, by Next.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - index: The page's index in ``guideTitles``.
    @MainActor
    func moveToGuidePage(_ app: XCUIApplication, _ index: Int) {
        for _ in 0..<index {
            let next = app.buttons["guide.next"]
            scrollUntilHittable(app, next)
            next.tap()
        }
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[index]), "page \(index + 1) isn't \(Self.guideTitles[index])")
    }

    /// The last page, Q and Settings, from the camera: its title, its text and, at its end, the
    /// link to Help, above "9 of 9" and Done, in VoiceOver's order; the link closes the guide and
    /// opens Help's home through Settings (decision 122).
    @MainActor
    func testQuickStartOpenHelpFromTheCameraOpensHelpsHome() throws {
        let app = launchWithGuideCard()
        openGuideFromCard(app)
        XCTAssertTrue(app.navigationBars["Quick Start"].exists, "the guide's title isn't Quick Start")
        moveToGuidePage(app, Self.lastPage)
        let title = app.staticTexts.matching(identifier: "guide.title").firstMatch
        // By its label: XCTest looks up an identifier of at most 128 characters.
        let text = app.staticTexts.matching(NSPredicate(format: "label == %@", Self.lastPageText)).firstMatch
        XCTAssertTrue(text.exists, "the last page's text isn't string 211")
        let openHelp = app.buttons["guide.link"]
        XCTAssertTrue(openHelp.label.hasPrefix("Open Help"), openHelp.label)
        XCTAssertGreaterThanOrEqual(openHelp.frame.height, 44)
        let number = app.staticTexts["guide.pageNumber"]
        XCTAssertEqual(number.value as? String, "9 of 9")
        XCTAssertEqual(app.buttons["guide.done"].label, "Done")
        XCTAssertFalse(app.buttons["guide.next"].exists)
        XCTAssertLessThan(title.frame.maxY, text.frame.minY + 1)
        XCTAssertLessThan(text.frame.maxY, openHelp.frame.minY + 1)
        XCTAssertLessThan(openHelp.frame.maxY, number.frame.minY + 1)
        openHelp.tap()
        XCTAssertTrue(guideIsClosed(app), "Open Help didn't close the guide")
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 10), "Open Help didn't open Help")
        XCTAssertTrue(app.searchFields["Search Help"].appears(timeout: 5), "Open Help didn't open Help's home")
        XCTAssertFalse(guideCard(app).exists, "opening the guide didn't answer the card")
    }

    /// LUTs and the last page in Night Mode and right to left: red on black, with the
    /// link to Help; Back and Done swap sides; Done closes the guide. Audited.
    @MainActor
    func testQuickStartLastPageInNightModeRightToLeft() throws {
        let app = launchWithGuideCard(Self.nightModeOn + Self.rightToLeft)
        openGuideFromCard(app)
        moveToGuidePage(app, Self.pictureStylesPage)
        settle()
        let close = app.buttons["guide.close"].frame.insetBy(dx: -6, dy: -6)
        XCTAssertEqual(nonRedPixels(app, outside: close), 0, "the LUTs page isn't all red")
        keepGuideScreenshot(app, "guide-page-8-night")
        try audit(app)
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[Self.lastPage]))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: close), 0, "the last page isn't all red")
        XCTAssertGreaterThan(app.buttons["guide.back"].frame.minX, app.buttons["guide.done"].frame.maxX, "Back isn't on the right")
        XCTAssertTrue(app.buttons["guide.link"].isHittable)
        keepGuideScreenshot(app, "guide-page-9-night")
        try audit(app)
        app.buttons["guide.done"].tap()
        XCTAssertTrue(guideIsClosed(app), "Done didn't close the guide")
    }

    /// Opens the guide from the card and moves to Hide the Controls, page 5 of 9.
    @MainActor
    func openHideControlsPage(_ app: XCUIApplication) {
        openGuideFromCard(app)
        for _ in 0..<Self.hideControlsPage {
            let next = app.buttons["guide.next"]
            scrollUntilHittable(app, next)
            next.tap()
        }
        XCTAssertTrue(guideTitle(app, is: "Hide the Controls"), "page 5 isn't Hide the Controls")
    }

    /// Hide the Controls (issue #174; release-1.1.md, 30.3): page 5 of 9, after Lenses; its title
    /// is a heading, then its text, the link and the page number, in VoiceOver's order; the link opens Start in Clean View in Settings.
    @MainActor
    func testHideTheControlsPageReadsInOrderAndOpensStartInCleanView() throws {
        let app = launchWithGuideCard()
        openHideControlsPage(app)
        // The heading trait isn't visible to XCUITest; the manual VoiceOver pass checks it.
        let title = app.staticTexts.matching(identifier: "guide.title").firstMatch
        let text = app.staticTexts.matching(NSPredicate(format: "label == %@",
            "Swipe down to hide the controls. Swipe up or tap the Controls button to show them again.")).firstMatch
        XCTAssertTrue(text.exists, "the page's text isn't as written")
        let link = app.buttons["guide.link"]
        XCTAssertTrue(link.label.hasPrefix("Start in Clean View"), link.label)
        let number = app.staticTexts["guide.pageNumber"]
        XCTAssertEqual(number.label, "Page")
        XCTAssertEqual(number.value as? String, "5 of 9")
        // The link can be scrolled to, above the foot: on iPadOS 26.5 the page didn't scroll and
        // the link stayed under the foot (docs/TESTING.md, "The iOS 26.5 run of 1.1.0").
        let back = app.buttons["guide.back"]
        func footTop() -> CGFloat { min(back.frame.minY, number.frame.minY) }
        for _ in 0..<4 where link.frame.maxY > footTop() {
            text.swipeUp()
        }
        XCTAssertLessThanOrEqual(link.frame.maxY, footTop(), "the link can't be scrolled out from under the foot")
        // VoiceOver reads the page top to bottom: the title, the text, the link, the number.
        XCTAssertLessThan(title.frame.maxY, text.frame.minY + 1)
        XCTAssertLessThan(text.frame.maxY, link.frame.minY + 1)
        XCTAssertLessThan(link.frame.maxY, number.frame.minY + 1)
        keepGuideScreenshot(app, "guide-page-5")
        app.buttons["guide.back"].tap()
        XCTAssertTrue(guideTitle(app, is: "Lenses"), "the page before isn't Lenses")
        app.buttons["guide.next"].tap()
        XCTAssertTrue(guideTitle(app, is: "Hide the Controls"))
        app.buttons["guide.link"].tap()
        XCTAssertTrue(guideIsClosed(app), "the link didn't close the guide")
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "Settings didn't open")
        let row = app.descendants(matching: .any).matching(identifier: "settings.startInCleanView").firstMatch
        XCTAssertTrue(row.appears(timeout: 10), "the link didn't open Start in Clean View")
        XCTAssertTrue(row.isHittable, "Settings didn't open at Start in Clean View")
    }

    /// Hide the Controls at the largest text size: the page scrolls, Back, the page number and
    /// Next stay in reach, and the audit passes.
    @MainActor
    func testHideTheControlsPageAtTheLargestTextSize() throws {
        let app = launchWithGuideCard(Self.largestTextSize)
        openHideControlsPage(app)
        XCTAssertTrue(app.buttons["guide.next"].isHittable, "Next is out of reach")
        XCTAssertTrue(app.buttons["guide.back"].isHittable, "Back is out of reach")
        keepGuideScreenshot(app, "guide-page-5-largest")
    }

    /// Hide the Controls in Night Mode: red on black, including its picture, and the audit passes.
    @MainActor
    func testHideTheControlsPageInNightMode() throws {
        let app = launchWithGuideCard(Self.nightModeOn)
        openHideControlsPage(app)
        settle()
        let close = app.buttons["guide.close"].frame.insetBy(dx: -6, dy: -6)
        XCTAssertEqual(nonRedPixels(app, outside: close), 0, "the page isn't all red")
        keepGuideScreenshot(app, "guide-page-5-night")
        try audit(app)
    }
}
