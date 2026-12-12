import XCTest
import notify

/// UI tests for Timer and Burst options on the card (issue #225; docs/design/release-1.1-final.md,
/// section 8; decision 95 (a)): a tap on the Timer card opens the Self-Timer sheet, and on the
/// Burst card the Burst sheet, where each delay and each speed is chosen; choosing keeps the
/// sheet open and Done closes it; the shutter then uses the value. On iPhone and iPad, at the
/// default and the largest text sizes, with the audit; at the default size the sheet is half
/// height on iPhone and the centered form sheet on iPad.
extension NopeAppUITests {
    /// Waits until an element's selected state is the given one.
    @MainActor
    func modeOptionWaitForSelection(_ element: XCUIElement, _ isSelected: Bool, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "selected == %@", NSNumber(value: isSelected))
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// Waits until an element's value contains the text.
    @MainActor
    private func modeOptionWaitForValue(_ element: XCUIElement, containing text: String, timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: "value CONTAINS %@", text)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// Chooses a drive word and waits until it is selected.
    @MainActor
    private func modeOptionChoose(_ app: XCUIApplication, _ word: String) {
        driveStripWord(app, word).tap()
        let selected = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", word)).firstMatch
        XCTAssertTrue(selected.appears(timeout: 5), word)
    }

    /// The Self-Timer sheet's texts and the styles the app sets them in.
    /// A header is measured in the footnote style, the smallest a section header is set in, as
    /// `checkInThisSheetHeader` does.
    static let selfTimerTexts: [(String, UIFont.TextStyle)] = [
        ("Delay", .footnote), ("3 seconds", .body), ("10 seconds", .body),
    ]

    /// The Burst sheet's texts and the styles the app sets them in. Each choice is one text of
    /// two lines, its name over its explanation, measured in the explanation's footnote style:
    /// the smaller of its two, so the check is a lower bound.
    static let burstTexts: [(String, UIFont.TextStyle)] = [
        ("Speed", .footnote), ("Fast\nAs fast as the camera is ready", .footnote), ("Slow\nUp to 2 photos a second", .footnote),
    ]

    /// Audits an open mode options sheet. The audit reported the sheets' list texts as "Text
    /// clipped" on the iPhone 18 Pro Simulator (iOS 27.2) while the screen recording at the same
    /// moment shows each one whole. At half height the sheet floats, drawn at about 0.96 of its
    /// size (its list measured 355.3 points wide in a 402-point window whose full-height sheet
    /// gives it 370), and the frames XCTest reports are the scaled ones, narrower than the text
    /// laid out at its font. So each text is measured instead, in the sheet's own points (the
    /// frame divided by that scale: the list's width over the window's on iPhone, 1 on iPad,
    /// whose form sheet doesn't fill the window), as
    /// ``assertHoldsItsWholeText(_:_:style:category:in:file:line:)`` measures, and only the
    /// "Text clipped" finding on those texts is skipped. Every other finding fails.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - texts: The sheet's texts with their styles.
    ///   - category: The text size the app runs at.
    @MainActor
    func auditOptionsSheet(
        _ app: XCUIApplication, texts: [(String, UIFont.TextStyle)], category: UIContentSizeCategory = .large,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        settle()
        let list = app.collectionViews.firstMatch.frame
        let window = app.windows.firstMatch.frame
        let scale = isPad ? 1 : min(max(list.width / window.width, 0.5), 1)
        for (text, style) in texts {
            let element = app.collectionViews.descendants(matching: .any).matching(NSPredicate(format: "label == %@", text)).firstMatch
            XCTAssertTrue(element.exists, text, file: file, line: line)
            let frame = element.frame
            let font = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
            let needed = (text as NSString).boundingRect(
                with: CGSize(width: frame.width / scale + 1, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil
            ).height
            NSLog("Measured sheet text \"%@\": frame %@ at scale %.3f, needs %.1f", text, NSCoder.string(for: frame), scale, needed)
            XCTAssertGreaterThanOrEqual(
                frame.height / scale, needed - font.lineHeight / 2, "\"\(text)\" is cut: \(frame) at scale \(scale)", file: file, line: line)
            XCTAssertTrue(frame.minX >= window.minX && frame.maxX <= window.maxX, "\"\(text)\" runs past the window", file: file, line: line)
        }
        guard isPad else {
            try audit(app, measuredTexts: texts.map(\.0), file: file, line: line)
            return
        }
        // On iPad the form sheet leaves the camera's rows showing beside it, and its edge cuts
        // their words ("Fast bur", "Ultra Wi"): the audit reports those as "Potentially
        // inaccessible text" with no element, as it does beside a popover
        // (`isTextCutByAPopover`). The sheet is modal, and each word is an element of the camera
        // under it. Only that element-less finding is skipped while the sheet is up; every finding
        // on an element still fails.
        let measured = Set(texts.map(\.0))
        try app.performAccessibilityAudit { issue in
            if issue.auditType == .elementDetection, issue.element == nil { return true }
            return issue.auditType == .textClipped && measured.contains(issue.element?.label ?? "\u{0}")
        }
    }

    /// Checks where an open mode options sheet sits at the default text size (design 8): on
    /// iPhone at half height, its top below the window's upper third and its list reaching the
    /// lower edge; on iPad the form sheet, centered in the window within a few points and taller
    /// than half of it, not a panel at the lower edge. The sheet is measured as its top bar and
    /// list together, which fill it.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - title: The sheet's title.
    @MainActor
    func assertOptionsSheetPlacement(_ app: XCUIApplication, title: String, file: StaticString = #filePath, line: UInt = #line) {
        settle()
        let window = app.windows.firstMatch.frame
        let sheet = app.navigationBars[title].frame.union(app.collectionViews.firstMatch.frame)
        NSLog("Measured \"%@\" sheet: %@ in window %@", title, NSCoder.string(for: sheet), NSCoder.string(for: window))
        if isPad {
            // A few points: the top bar starts at the sheet's top, the list ends at its bottom.
            let centerTolerance: CGFloat = 10
            XCTAssertEqual(sheet.midY, window.midY, accuracy: centerTolerance, "\(title): the form sheet is centered: \(sheet)", file: file, line: line)
            XCTAssertGreaterThan(sheet.height, window.height / 2, "\(title): the form sheet is taller than half the window: \(sheet)", file: file, line: line)
            XCTAssertLessThan(sheet.width, window.width, "\(title): a form sheet, not full width", file: file, line: line)
        } else {
            XCTAssertGreaterThan(sheet.minY, window.height / 3, "\(title): half height: \(sheet)", file: file, line: line)
            XCTAssertLessThan(sheet.minY, window.height * 2 / 3, "\(title): half height, not a strip: \(sheet)", file: file, line: line)
        }
    }

    /// Chooses a delay in the open Self-Timer sheet: the sheet stays open with the choice
    /// selected.
    @MainActor
    private func chooseDelay(_ app: XCUIApplication, _ delay: String, file: StaticString = #filePath, line: UInt = #line) {
        let choice = app.buttons[delay].firstMatch
        XCTAssertTrue(choice.appears(timeout: 5), delay, file: file, line: line)
        choice.tap()
        XCTAssertTrue(modeOptionWaitForSelection(choice, true), "\(delay) is selected", file: file, line: line)
        XCTAssertTrue(app.navigationBars["Self-Timer"].exists, "choosing doesn't close the sheet", file: file, line: line)
    }

    /// Timer: the card opens the Self-Timer sheet (title, Delay, both delays, no footer since issue
    /// #265, Done in the bar); each delay is chosen through it, and the shutter's value and the countdown use
    /// it. A second tap on the selected word opens the same sheet.
    @MainActor
    func testSelfTimerDelaysAreChosenThroughTheCard() throws {
        let app = launch("noRAW")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        modeOptionChoose(app, "Timer")
        let card = app.buttons["Timer Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        XCTAssertTrue(modeOptionWaitForValue(card, containing: "Photo after 3 seconds"))
        card.tap()
        XCTAssertTrue(app.navigationBars["Self-Timer"].appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Delay").exists, "the group's header")
        XCTAssertFalse(element(app, containing: "The delay goes back").exists, "the footer is gone (issue #265)")
        XCTAssertTrue(app.buttons["3 seconds"].firstMatch.isSelected, "3 seconds at first")
        XCTAssertTrue(app.navigationBars["Self-Timer"].buttons["Done"].exists, "Done is in the top bar")
        assertOptionsSheetPlacement(app, title: "Self-Timer")
        try auditOptionsSheet(app, texts: Self.selfTimerTexts)
        chooseDelay(app, "10 seconds")
        app.navigationBars["Self-Timer"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Self-Timer"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(modeOptionWaitForValue(card, containing: "Photo after 10 seconds"))
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Self-timer: 10 seconds"))
        XCTAssertEqual(driveStripWord(app, "Timer").value as? String, "10 seconds", "the word reads Timer, 10 seconds")
        // The shutter uses it: the countdown starts at 10 (or 9, a second having passed).
        shutter.tap()
        let countdown = element(app, containing: "Photo in")
        XCTAssertTrue(countdown.appears(timeout: 5))
        XCTAssertTrue(countdown.label.contains("10") || countdown.label.contains("9"), countdown.label)
        app.buttons["Cancel Timer"].tap()
        XCTAssertTrue(card.appears(timeout: 5))

        // The selected word opens the same sheet; 3 seconds is chosen back.
        driveStripWord(app, "Timer").tap()
        XCTAssertTrue(app.navigationBars["Self-Timer"].appears(timeout: 5))
        chooseDelay(app, "3 seconds")
        app.navigationBars["Self-Timer"].buttons["Done"].tap()
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Self-timer: 3 seconds"))
        shutter.tap()
        XCTAssertTrue(countdown.appears(timeout: 5))
        XCTAssertTrue(countdown.label.contains("3") || countdown.label.contains("2"), countdown.label)
        app.buttons["Cancel Timer"].tap()
        XCTAssertTrue(card.appears(timeout: 5))
    }

    /// Burst: where the lens offers both speeds, the card (not Start Burst) opens the Burst
    /// sheet; each speed is chosen through it, and the shutter's value and the card use it.
    @MainActor
    func testBurstSpeedsAreChosenThroughTheCard() throws {
        let app = launch("burst")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        modeOptionChoose(app, "Burst")
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast burst")).firstMatch
        XCTAssertTrue(card.appears(timeout: 5), "the card's text is the button that opens the sheet")
        XCTAssertTrue(app.buttons["Start Burst"].exists, "Start Burst stays its own button")
        try audit(app)
        card.tap()
        XCTAssertTrue(app.navigationBars["Burst"].appears(timeout: 5))
        assertOptionsSheetPlacement(app, title: "Burst")
        try auditOptionsSheet(app, texts: Self.burstTexts)
        // In the sheet's list: the card behind it also begins with the speed's name.
        let fast = app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast")).firstMatch
        let slow = app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Slow")).firstMatch
        XCTAssertTrue(fast.isSelected, "Fast at first")
        slow.tap()
        XCTAssertTrue(modeOptionWaitForSelection(slow, true))
        app.navigationBars["Burst"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Burst"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(element(app, containing: "Slow burst: up to 2 a second").appears(timeout: 5))
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Burst, slow."))

        let slowCard = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Slow burst")).firstMatch
        XCTAssertTrue(slowCard.exists)
        slowCard.tap()
        XCTAssertTrue(app.navigationBars["Burst"].appears(timeout: 5))
        fast.tap()
        XCTAssertTrue(modeOptionWaitForSelection(fast, true))
        app.navigationBars["Burst"].buttons["Done"].tap()
        XCTAssertTrue(element(app, containing: "Fast burst").appears(timeout: 5))
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Burst, fast."))
    }

    /// The largest text size: the cards' lines wrap with the forward mark on the first line; the
    /// Self-Timer and Burst sheets are full height and pass the audit; the shutter uses the
    /// choice.
    @MainActor
    func testModeOptionsAtTheLargestTextSize() throws {
        let app = launch("burst", extraArguments: Self.largestTextSize)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        modeOptionChoose(app, "Timer")
        let card = app.buttons["Timer Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        try auditScrollingScreen(app)
        card.tap()
        XCTAssertTrue(app.navigationBars["Self-Timer"].appears(timeout: 5))
        try auditOptionsSheet(app, texts: Self.selfTimerTexts, category: .accessibilityExtraExtraExtraLarge)
        chooseDelay(app, "10 seconds")
        app.navigationBars["Self-Timer"].buttons["Done"].tap()
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Self-timer: 10 seconds"))

        modeOptionChoose(app, "Burst")
        let burstCard = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast burst")).firstMatch
        XCTAssertTrue(burstCard.appears(timeout: 5))
        try auditScrollingScreen(app)
        burstCard.tap()
        XCTAssertTrue(app.navigationBars["Burst"].appears(timeout: 5))
        try auditOptionsSheet(app, texts: Self.burstTexts, category: .accessibilityExtraExtraExtraLarge)
        let slow = app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Slow")).firstMatch
        slow.tap()
        XCTAssertTrue(modeOptionWaitForSelection(slow, true))
        app.navigationBars["Burst"].buttons["Done"].tap()
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Burst, slow."))
    }

    /// The notification that sets Single from outside the camera screen (`SimulatedDriveChange`).
    private static let simulatedDriveChange = "com.photivra.nope.debug.simulatedDriveChange"

    /// The Self-Timer and Burst sheets close, as Bracket Settings does, when the drive mode
    /// changes from outside the camera screen (Siri, Shortcuts or a preset), so neither is left
    /// open over a camera in another mode. `-NopeSimulatedDriveChange` sets Single each time the
    /// test posts the notification (Debug only).
    @MainActor
    func testOptionsSheetsCloseWhenTheModeChangesElsewhere() throws {
        let app = launch("burst", extraArguments: ["-NopeSimulatedDriveChange"])
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        modeOptionChoose(app, "Timer")
        app.buttons["Timer Settings"].tap()
        let timerSheet = app.navigationBars["Self-Timer"]
        XCTAssertTrue(timerSheet.appears(timeout: 5))
        // Choosing a delay keeps Timer, so the sheet stays.
        chooseDelay(app, "10 seconds")
        notify_post(Self.simulatedDriveChange)
        XCTAssertTrue(timerSheet.waitForNonExistence(timeout: 5), "the Self-Timer sheet stayed open in Single")
        XCTAssertTrue(modeOptionWaitForSelection(driveStripWord(app, "Single"), true), "Single isn't the camera's mode")

        modeOptionChoose(app, "Burst")
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast burst")).firstMatch
        XCTAssertTrue(card.appears(timeout: 5))
        card.tap()
        let burstSheet = app.navigationBars["Burst"]
        XCTAssertTrue(burstSheet.appears(timeout: 5))
        notify_post(Self.simulatedDriveChange)
        XCTAssertTrue(burstSheet.waitForNonExistence(timeout: 5), "the Burst sheet stayed open in Single")
        XCTAssertTrue(modeOptionWaitForSelection(driveStripWord(app, "Single"), true), "Single isn't the camera's mode")
        try audit(app)
    }

    /// Timer and Burst remembered (issue #265; docs/design/release-1.1-final.md, section 37;
    /// decision 149 (a)): Slow and 10 seconds are chosen, the camera is left on Timer, and the app
    /// is opened again on the same settings store. It opens on Timer, the word selected and reading
    /// "10 seconds", the card saying "Photo after 10 seconds" before any press; the shutter uses
    /// 10 seconds; Burst then shows Slow, chosen in the earlier launch. One relaunch.
    @MainActor
    func testTimerAndBurstAreRememberedAfterARelaunch() throws {
        let first = launch("burst")
        let shutter = first.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        modeOptionChoose(first, "Burst")
        let fastCard = first.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast burst")).firstMatch
        XCTAssertTrue(fastCard.appears(timeout: 5))
        fastCard.tap()
        XCTAssertTrue(first.navigationBars["Burst"].appears(timeout: 5))
        let slow = first.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Slow")).firstMatch
        slow.tap()
        XCTAssertTrue(modeOptionWaitForSelection(slow, true))
        first.navigationBars["Burst"].buttons["Done"].tap()
        XCTAssertTrue(first.navigationBars["Burst"].waitForNonExistence(timeout: 5))
        modeOptionChoose(first, "Timer")
        first.buttons["Timer Settings"].tap()
        XCTAssertTrue(first.navigationBars["Self-Timer"].appears(timeout: 5))
        chooseDelay(first, "10 seconds")
        first.navigationBars["Self-Timer"].buttons["Done"].tap()
        XCTAssertTrue(modeOptionWaitForValue(shutter, containing: "Self-timer: 10 seconds"))
        settle()

        let app = launch("burst", extraArguments: ["-NopeSimulatedKeepSettings"])
        let next = app.buttons["Take Photo"]
        XCTAssertTrue(next.appears(timeout: 20))
        let timerWord = driveStripWord(app, "Timer")
        XCTAssertTrue(modeOptionWaitForSelection(timerWord, true), "the camera opens on Timer")
        XCTAssertEqual(timerWord.value as? String, "10 seconds", "the word reads Timer, 10 seconds")
        let card = app.buttons["Timer Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        XCTAssertTrue(modeOptionWaitForValue(card, containing: "Photo after 10 seconds"), "the card names the delay before a press")
        XCTAssertTrue(modeOptionWaitForValue(next, containing: "Self-timer: 10 seconds"))
        try audit(app)
        card.tap()
        XCTAssertTrue(app.navigationBars["Self-Timer"].appears(timeout: 5))
        XCTAssertTrue(app.buttons["10 seconds"].firstMatch.isSelected, "10 seconds is kept")
        app.navigationBars["Self-Timer"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Self-Timer"].waitForNonExistence(timeout: 5))
        // The shutter uses it: the countdown starts at 10 (or 9, a second having passed).
        next.tap()
        let countdown = element(app, containing: "Photo in")
        XCTAssertTrue(countdown.appears(timeout: 5))
        XCTAssertTrue(countdown.label.contains("10") || countdown.label.contains("9"), countdown.label)
        app.buttons["Cancel Timer"].tap()
        XCTAssertTrue(card.appears(timeout: 5))
        // Burst keeps Slow.
        modeOptionChoose(app, "Burst")
        XCTAssertTrue(element(app, containing: "Slow burst: up to 2 a second").appears(timeout: 5))
        XCTAssertTrue(modeOptionWaitForValue(next, containing: "Burst, slow."))
    }
}
