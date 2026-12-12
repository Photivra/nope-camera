import XCTest

/// UI tests of the notice forms (issue #221, part 1; docs/design/release-1.1-final.md, 3.3 to 3.6;
/// docs/design/NOTICES.md). The forms are audited in the app's Debug gallery
/// (`-NopeNoticeGallery`), which draws one of each in its states, before the camera's and
/// Settings' notices move to them (groups NA and NS). Each launch audits contrast, clipped text,
/// hit regions and Dynamic Type at the top and at the end of the page, and on the camera page at
/// the Increase Contrast samples too.
extension NopeAppUITests {
    /// The height limit of the gallery's scrolling banner and card (`NopeNoticeGallery.scrollingHeight`).
    static let noticeScrollingHeight: CGFloat = 120

    /// Launches the notice gallery.
    ///
    /// - Parameters:
    ///   - page: `camera` or `settings`.
    ///   - extraArguments: More launch arguments.
    @MainActor
    func launchNoticeGallery(page: String = "camera", _ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeNoticeGallery", "-NopeNoticeGallery.page", page] + extraArguments
        app.launchAfterThePreviousRunExits()
        return app
    }

    /// The failure banner of the gallery's camera page: its words element, "Not done. Photo Not
    /// Saved", whose value is the sentence.
    @MainActor
    func noticeGalleryFailureText(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND value BEGINSWITH %@", "Not done. Photo Not Saved", "The photo library"))
            .firstMatch
    }

    /// A notice's words element by its spoken label, whatever its element type.
    @MainActor
    func noticeText(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// Scrolls the gallery until an element is hittable: its hit point, the middle, is on
    /// screen, but its edges may not be.
    @MainActor
    private func scrollNoticeGallery(_ app: XCUIApplication, to element: XCUIElement) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 20 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) isn't on screen")
    }

    /// Scrolls the gallery until an element is wholly on screen: first until it is hittable, then
    /// by held drags of what is missing, so the page doesn't coast on. The drags start at a third
    /// of the height, away from the element, so a nested scroll view in it doesn't take them
    /// (item 38 of the 1.1 device findings: on a real iPad the banner was hittable with its action
    /// below the screen's edge).
    @MainActor
    private func scrollNoticeGalleryWhole(_ app: XCUIApplication, to element: XCUIElement) {
        scrollNoticeGallery(app, to: element)
        let window = app.windows.firstMatch.frame
        // Aimed 24 points inside the window's edges, and 60 below its top, clear of the status
        // bar's strip; the element is then asserted 8 points inside.
        let margin: CGFloat = 24
        let topMargin: CGFloat = 60
        // The page's pan takes about 14 points of a drag before it moves (measured on a real iPad
        // Air: drags of 14 to 16.5 points left the page where it was), so each drag adds that
        // much, and none is shorter than 30 points, which a tap can't be taken for.
        let slop: CGFloat = 16
        let shortest: CGFloat = 30
        var drags = 0
        while element.exists, drags < 6 {
            let frame = element.frame
            let below = frame.maxY - (window.maxY - margin)
            let above = (window.minY + topMargin) - frame.minY
            guard below > 0 || above > 0 else { break }
            let length = min(max((below > 0 ? below : above) + slop, shortest), window.height / 4)
            // Positive drags up, bringing in what is below; negative drags down.
            let distance = below > 0 ? length : -length
            let start = CGVector(dx: window.midX, dy: window.minY + window.height * 0.35)
            let origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(start)
                .press(
                    forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: start.dx, dy: start.dy - distance)),
                    withVelocity: .slow, thenHoldForDuration: 0.2)
            drags += 1
            // A drag that moved nothing won't be helped by another.
            if abs(element.frame.minY - frame.minY) < 1 { break }
        }
        // 8 points inside the window's top and bottom, and inside its sides.
        let inside = window.insetBy(dx: 0, dy: 8)
        XCTAssertTrue(
            inside.minY <= element.frame.minY && element.frame.maxY <= inside.maxY && window.contains(element.frame),
            "\(element) isn't wholly on screen: \(element.frame) in \(window)")
    }

    /// Whether a frame lies inside another, give or take half a point of rounding.
    private func isFrame(_ inner: CGRect, inside outer: CGRect) -> Bool {
        inner.minY >= outer.minY - 0.5 && inner.maxY <= outer.maxY + 0.5 && inner.minX >= outer.minX - 0.5
            && inner.maxX <= outer.maxX + 0.5
    }

    /// Checks the camera page's forms and their layout, then audits it at the top and the end.
    @MainActor
    private func checkCameraPage(_ app: XCUIApplication, checksDynamicType: Bool = true) throws {
        let failure = noticeGalleryFailureText(app)
        let isLargest = app.launchArguments.contains("UICTContentSizeCategoryAccessibilityXXXL")
        // The marks section is first; the chip is an element named with its severity's word.
        XCTAssertTrue(app.buttons["Warning. Storage Low"].appears(timeout: 15))
        XCTAssertEqual(app.buttons["Warning. Storage Low"].value as? String, "About 40 more photos fit on this iPhone.")
        XCTAssertTrue(app.buttons["Location On"].exists, "information adds no word")
        try audit(app, checksDynamicType: checksDynamicType)
        scrollNoticeGallery(app, to: failure)
        // The banner: Dismiss at the top trailing corner, the action under the text at its
        // leading edge. The words are one element, the severity's word first.
        let tryAgain = app.buttons["Try Again"].firstMatch
        let dismiss = app.buttons["Dismiss"].firstMatch
        XCTAssertTrue(tryAgain.exists && dismiss.exists)
        XCTAssertGreaterThanOrEqual(tryAgain.frame.minY, failure.frame.maxY, "the action is under the text")
        XCTAssertLessThanOrEqual(dismiss.frame.minY, failure.frame.minY + 8, "Dismiss is at the top")
        let isRightToLeft = app.launchArguments.contains("-AppleTextDirection")
        if isRightToLeft {
            XCTAssertEqual(tryAgain.frame.maxX, failure.frame.maxX, accuracy: 4, "the action starts at the text's edge")
        } else {
            XCTAssertEqual(tryAgain.frame.minX, failure.frame.minX, accuracy: 4, "the action starts at the text's edge")
        }
        if isRightToLeft {
            XCTAssertLessThan(dismiss.frame.maxX, failure.frame.minX, "Dismiss trails, at the left")
        } else {
            XCTAssertGreaterThan(dismiss.frame.minX, failure.frame.maxX, "Dismiss trails")
        }
        for target in [tryAgain, dismiss] {
            // 43.99999 points is 44 measured in floating point.
            XCTAssertGreaterThanOrEqual(target.frame.height, 43.99, "\(target.label) is a 44-point target")
        }
        // Open Settings and Learn More on the second banner: side by side below the accessibility
        // sizes when they fit, one per line at them.
        let openSettings = app.buttons["noticeGallery.openSettings"]
        // Learn More is a link for VoiceOver, not a button.
        let learnMore = app.descendants(matching: .any)["help.learnMore.screen.warning"].firstMatch
        scrollNoticeGallery(app, to: learnMore)
        XCTAssertTrue(openSettings.exists)
        if isLargest {
            XCTAssertGreaterThanOrEqual(learnMore.frame.minY, openSettings.frame.maxY, "the actions stack")
        } else {
            XCTAssertEqual(learnMore.frame.midY, openSettings.frame.midY, accuracy: 4, "the actions share a row")
        }
        XCTAssertTrue(noticeText(app, "Warning. Photos Couldn't Be Opened").exists)
        // The hint with an action.
        scrollNoticeGallery(app, to: app.buttons["Switch to 0.5×"])
        // The banner with a height limit (design 3.5): never taller than its limit, its words
        // scrolling inside it at the largest text size, its action and Dismiss reachable.
        let scrolling = app.descendants(matching: .any)["noticeGallery.scrollingBanner"].firstMatch
        let scrollingTryAgain = app.buttons["noticeGallery.scrollingBanner.tryAgain"]
        scrollNoticeGalleryWhole(app, to: scrolling)
        XCTAssertLessThanOrEqual(scrolling.frame.height, Self.noticeScrollingHeight + 0.5, "the banner grew past its limit")
        // Whether the words fit under the limit depends on the width as well as the text size: at
        // the default size they fit on an iPad (820 points) and need about 133 points on an
        // iPhone 18 Pro (402), where the banner fills its limit and its action is partly below the
        // box until the words are scrolled (measured on the Simulators, iOS 27.2).
        let fills = scrolling.frame.height >= Self.noticeScrollingHeight - 0.5
        if isLargest {
            XCTAssertEqual(scrolling.frame.height, Self.noticeScrollingHeight, accuracy: 1, "its words need more and scroll")
        }
        XCTAssertTrue(scrollingTryAgain.exists, "the banner has its action")
        if fills {
            // The words scroll inside the banner: held drags between Try Again (leading) and
            // Dismiss (trailing), until the action is wholly inside the box.
            let before = scrolling.frame
            var drags = 0
            while !isFrame(scrollingTryAgain.frame, inside: scrolling.frame), drags < 12 {
                let actionTop = scrollingTryAgain.frame.minY
                scrolling.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.85))
                    .press(
                        forDuration: 0.05, thenDragTo: scrolling.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.15)),
                        withVelocity: .slow, thenHoldForDuration: 0.2)
                drags += 1
                // At the end of the words a drag moves nothing; the assertion below then says why.
                if abs(scrollingTryAgain.frame.minY - actionTop) < 1 { break }
            }
            XCTAssertEqual(scrolling.frame.minY, before.minY, accuracy: 1, "scrolling the words didn't move the page")
        }
        // The banner is wholly on screen, so these check the layout: the action is inside the
        // banner's box, under the words, and can be tapped.
        XCTAssertTrue(
            isFrame(scrollingTryAgain.frame, inside: scrolling.frame),
            "the action is inside the banner: \(scrollingTryAgain.frame) in \(scrolling.frame)")
        XCTAssertTrue(scrollingTryAgain.isHittable, fills ? "the action can be scrolled into view" : "the action is in view when the words fit")
        // Increase Contrast's look (design 3.5): the marks, a chip and a banner, outlined in the
        // text color; audited here.
        let increased = app.descendants(matching: .any)["noticeGallery.increasedContrastBanner"].firstMatch
        scrollNoticeGallery(app, to: increased)
        XCTAssertTrue(app.buttons["Warning. Battery Low"].exists, "the Increase Contrast chip")
        XCTAssertTrue(noticeText(app, "Warning. warning mark, Increase Contrast").exists)
        XCTAssertTrue(noticeText(app, "Not done. failure mark, Increase Contrast").exists)
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
        // The blocking state at the end.
        scrollNoticeGallery(app, to: app.staticTexts["Camera Access Is Off"])
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    /// Checks the Settings page: the card as the first group with Try Again and Learn More, and
    /// the note lines; then audits it.
    @MainActor
    private func checkSettingsPage(_ app: XCUIApplication, checksDynamicType: Bool = true) throws {
        let card = noticeText(app, "Warning. Lock Screen Camera Not Updated")
        XCTAssertTrue(card.appears(timeout: 15))
        XCTAssertEqual(card.value as? String, "It hasn't received your settings and is using its first-launch settings.")
        let tryAgain = app.buttons["noticeGallery.tryAgain"]
        XCTAssertTrue(tryAgain.exists)
        XCTAssertGreaterThanOrEqual(tryAgain.frame.minY, card.frame.maxY)
        try audit(app, checksDynamicType: checksDynamicType)
        // A plain note has no word; a limit says "Warning" first. The rows below the card are
        // laid out only once scrolled to at the largest text size.
        scrollNoticeGallery(app, to: app.staticTexts["Manual Controls are on, so this choice is not used now."])
        scrollNoticeGallery(app, to: app.staticTexts["Warning. About 310 photos fit. The series stops when storage is full."])
        // The card with a height limit (design 3.5): its words scroll inside the limit and its
        // action stays in view under them.
        let scrollingCard = noticeText(app, "Not done. Lock Screen Camera Not Updated")
        let scrollingTryAgain = app.buttons["noticeGallery.scrollingCard.tryAgain"]
        scrollNoticeGallery(app, to: scrollingTryAgain)
        XCTAssertTrue(scrollingCard.exists)
        XCTAssertGreaterThanOrEqual(scrollingTryAgain.frame.minY, scrollingCard.frame.minY, "the action is under the words")
        XCTAssertLessThanOrEqual(
            scrollingTryAgain.frame.minY - scrollingCard.frame.minY, Self.noticeScrollingHeight + 16,
            "the words took more than their limit")
        let failure = app.staticTexts["Not done. The copy couldn't be made. Try again."]
        scrollNoticeGallery(app, to: failure)
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    @MainActor
    func testNoticeFormsOnTheCameraPassAudits() throws {
        let app = launchNoticeGallery()
        try checkCameraPage(app)
        attachQuickScreenshot("Notices, camera")
        app.terminate()

        let large = launchNoticeGallery(Self.largestTextSize)
        try checkCameraPage(large)
        attachQuickScreenshot("Notices, camera, largest text")
        large.terminate()

        let rightToLeft = launchNoticeGallery(Self.rightToLeft)
        try checkCameraPage(rightToLeft, checksDynamicType: false)
        rightToLeft.terminate()

        let night = launchNoticeGallery(["-NopeNoticeGallery.night", "YES"])
        try checkCameraPage(night, checksDynamicType: false)
        attachQuickScreenshot("Notices, camera, night")
        night.terminate()

        let themed = launchNoticeGallery(["-NopeNoticeGallery.theme", "hotPink"])
        try checkCameraPage(themed, checksDynamicType: false)
        attachQuickScreenshot("Notices, camera, Hot Pink")
    }

    @MainActor
    func testNoticeFormsInSettingsPassAudits() throws {
        for scheme in ["light", "dark"] {
            let app = launchNoticeGallery(page: "settings", ["-NopeNoticeGallery.scheme", scheme])
            try checkSettingsPage(app)
            attachQuickScreenshot("Notices, Settings, \(scheme)")
            app.terminate()
        }
        let large = launchNoticeGallery(page: "settings", Self.largestTextSize)
        try checkSettingsPage(large)
        large.terminate()

        let night = launchNoticeGallery(page: "settings", ["-NopeNoticeGallery.night", "YES"])
        try checkSettingsPage(night, checksDynamicType: false)
        night.terminate()

        let themed = launchNoticeGallery(page: "settings", ["-NopeNoticeGallery.theme", "hotPink"])
        try checkSettingsPage(themed, checksDynamicType: false)
        // Try Again while it runs: "Trying…", disabled, in place and at the same width.
        let tryAgain = themed.buttons["noticeGallery.tryAgain"]
        let before = tryAgain.frame
        tryAgain.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { tryAgain.label == "Trying…" })
        XCTAssertFalse(tryAgain.isEnabled)
        // Measured once the press effect (a 0.97 scale) has ended.
        settle()
        let after = tryAgain.frame
        XCTAssertEqual(after.width, before.width, accuracy: 0.5, "Try Again changed width while running")
        XCTAssertEqual(after.midX, before.midX, accuracy: 0.5, "Try Again moved while running")
        XCTAssertEqual(after.midY, before.midY, accuracy: 0.5, "Try Again moved while running")
        attachQuickScreenshot("Notices, Settings, Hot Pink, trying")
    }
}
