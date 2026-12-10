import XCTest

/// Slide to select on the lens row and the mode row (issue #239; docs/design/release-1.1-final.md,
/// section 17; decisions 125 and 126): a slide changes the lens or the mode on lift, to the item
/// under the finger; a slide away from the row cancels; a slide while a countdown runs changes
/// nothing; a tap still works; on the iPhone where the modes don't all fit, a slide to the last
/// mode brings it in and selects it; and the outline passes the accessibility audit. They run on
/// iPhone (stacked layout, the rows side by side) and iPad (column layout, the lens row standing
/// up).
///
/// A test can't look at the screen while its finger is down, so "once, on lift" is checked as
/// what is selected after the lift: the item under the finger, and not an item the finger passed
/// over. Whether the slide feels right at its distances is a device check (docs/TESTING.md).
extension NopeAppUITests {
    /// The rear lenses of the `slowSaving` scenario, in the row's order, by their VoiceOver names:
    /// 0.5×, 1× and 5× (the telephoto says "No RAW").
    private static let slideLenses = ["Ultra Wide", "Wide", "Telephoto"]

    /// The lens or drive word of that name that is drawn lowest (the status line may name the
    /// mode too).
    @MainActor
    private func rowItem(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", name))
        XCTAssertTrue(matches.firstMatch.appears(timeout: 20), "\(name) isn't shown")
        return matches.allElementsBoundByIndex.filter { !$0.frame.isEmpty }.max { $0.frame.minY < $1.frame.minY } ?? matches.firstMatch
    }

    /// Whether the item of that name is selected, waiting up to the timeout for it to become so.
    @MainActor
    private func isSelected(_ app: XCUIApplication, _ name: String, timeout: TimeInterval = 5) -> Bool {
        app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", name)).firstMatch.appears(timeout: timeout)
    }

    /// A point on the screen, in the app's points.
    @MainActor
    private func point(_ app: XCUIApplication, _ location: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: location.x, dy: location.y))
    }

    /// Touches a point, slides to another at 300 points a second, holds there, and lifts.
    @MainActor
    private func slide(_ app: XCUIApplication, from start: CGPoint, to end: CGPoint, holdAtEnd: TimeInterval = 0.3) {
        point(app, start).press(forDuration: 0.1, thenDragTo: point(app, end), withVelocity: 300, thenHoldForDuration: holdAtEnd)
    }

    /// The middle of an element's frame.
    @MainActor
    private func center(_ element: XCUIElement) -> CGPoint {
        CGPoint(x: element.frame.midX, y: element.frame.midY)
    }

    /// A point of the item, moved across its row by a distance: down for the side-by-side rows,
    /// sideways (toward the screen's middle) for the iPad's lens column.
    @MainActor
    private func across(_ element: XCUIElement, by distance: CGFloat, rowIsVertical: Bool) -> CGPoint {
        let middle = center(element)
        return rowIsVertical ? CGPoint(x: middle.x - distance, y: middle.y) : CGPoint(x: middle.x, y: middle.y - distance)
    }

    /// Whether the lens row stands up: the lenses one above the other (the iPad's column).
    @MainActor
    private func lensRowIsVertical(_ app: XCUIApplication) -> Bool {
        let first = rowItem(app, Self.slideLenses[0]).frame, last = rowItem(app, Self.slideLenses[2]).frame
        return abs(first.midX - last.midX) < abs(first.midY - last.midY)
    }

    /// A slide from Ultra Wide over Wide to Telephoto selects Telephoto on lift, and Wide, passed
    /// over, isn't selected; a slide that leaves the row by more than 44 points before the lift
    /// changes nothing; and a tap on a lens still selects it.
    @MainActor
    func testASlideAlongTheLensRowSelectsTheLensOnLift() throws {
        let app = launch("slowSaving")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        settle()
        XCTAssertTrue(isSelected(app, "Wide"), "the wide lens is in use at launch")
        let ultraWide = rowItem(app, "Ultra Wide"), telephoto = rowItem(app, "Telephoto")
        slide(app, from: center(ultraWide), to: center(telephoto))
        XCTAssertTrue(isSelected(app, "Telephoto"), "the lens under the finger on lift isn't selected")
        XCTAssertFalse(isSelected(app, "Wide", timeout: 1), "the lens passed over is selected")
        XCTAssertFalse(isSelected(app, "Ultra Wide", timeout: 1), "the lens the slide started on is selected")
        settle()

        // Slide back toward Ultra Wide, then away from the row: cancelled, nothing changes.
        let vertical = lensRowIsVertical(app)
        let start = rowItem(app, "Telephoto"), target = rowItem(app, "Ultra Wide")
        let away = across(target, by: 44 + 22 + 40, rowIsVertical: vertical)
        slide(app, from: center(start), to: away)
        settle()
        XCTAssertTrue(isSelected(app, "Telephoto"), "a slide lifted away from the row changed the lens")
        XCTAssertFalse(isSelected(app, "Ultra Wide", timeout: 1), "a slide lifted away from the row selected a lens")

        // A tap still works.
        rowItem(app, "Wide").tap()
        XCTAssertTrue(isSelected(app, "Wide"), "a tap on a lens no longer selects it")
        app.terminate()
    }

    /// A slide from Single over Timer to Burst selects Burst on lift, Timer passed over isn't
    /// selected and no sheet opens; a slide lifted on the selected word opens nothing; a slide
    /// that leaves the row changes nothing; a tap still selects a word.
    @MainActor
    func testASlideAlongTheModeRowSelectsTheModeOnLift() throws {
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        settle()
        XCTAssertTrue(isSelected(app, "Single"))
        let single = rowItem(app, "Single"), burst = rowItem(app, "Burst")
        XCTAssertTrue(burst.isHittable, "Burst isn't in view at launch")
        slide(app, from: center(single), to: center(burst))
        XCTAssertTrue(isSelected(app, "Burst"), "the mode under the finger on lift isn't selected")
        XCTAssertFalse(isSelected(app, "Timer", timeout: 1), "the mode passed over is selected")
        XCTAssertFalse(app.navigationBars["Self-Timer"].exists, "the Self-Timer sheet opened during the slide")
        settle()

        // Backward, from Burst to Timer.
        slide(app, from: center(rowItem(app, "Burst")), to: center(rowItem(app, "Timer")))
        XCTAssertTrue(isSelected(app, "Timer"), "a slide from Burst to Timer didn't select Timer")
        settle()
        // From Single to Timer, the selected word: nothing changes and the Self-Timer sheet doesn't
        // open (a tap on the selected word would open it).
        slide(app, from: center(rowItem(app, "Single")), to: center(rowItem(app, "Timer")))
        settle()
        XCTAssertTrue(isSelected(app, "Timer"))
        XCTAssertFalse(app.navigationBars["Self-Timer"].exists, "lifting a slide on the selected word opened its options")

        // From Timer toward Single, then away from the row: nothing changes.
        let away = across(rowItem(app, "Single"), by: 44 + 16 + 40, rowIsVertical: false)
        slide(app, from: center(rowItem(app, "Timer")), to: away)
        settle()
        XCTAssertTrue(isSelected(app, "Timer"), "a slide lifted away from the row changed the mode")

        // A tap still works.
        rowItem(app, "Single").tap()
        XCTAssertTrue(isSelected(app, "Single"), "a tap on a mode no longer selects it")
        app.terminate()
    }

    /// While a countdown runs, a slide on the lens row and a slide on the mode row change nothing
    /// (design 17, "Busy"). On iPad the countdown's card takes the mode row's place (design 7), so
    /// there only the lens row is slid. The countdown is the 60-second one a Take Photo request can start
    /// (`-NopeSimulatedShortcut`, as in `LensWhileBusyUITests`), the same self-timer that blocks
    /// the lens and the drive, so it outlasts the slides on the slower iPad Simulator, where the
    /// shutter's 10 seconds ended before the checks.
    @MainActor
    func testASlideWhileACountdownRunsChangesNothing() throws {
        let app = launch(
            "slowSaving",
            extraArguments: [
                "-NopeSimulatedShortcut", "60", "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk", "never",
            ])
        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.appears(timeout: 20))
        let words = ["Single", "Timer", "Burst", "Interval"]
        let selectedWord = words.first { isSelected(app, $0, timeout: 1) }
        if !isPad { XCTAssertNotNil(selectedWord, "the iPhone's mode row isn't shown during the countdown") }
        slide(app, from: center(rowItem(app, "Wide")), to: center(rowItem(app, "Telephoto")))
        if let selectedWord {
            let otherWord = selectedWord == "Burst" ? "Interval" : "Burst"
            slide(app, from: center(rowItem(app, selectedWord)), to: center(rowItem(app, otherWord)))
            XCTAssertTrue(isSelected(app, selectedWord, timeout: 1), "a slide during the countdown changed the mode")
            XCTAssertFalse(isSelected(app, otherWord, timeout: 1), "a slide during the countdown selected a mode")
        }
        XCTAssertTrue(cancel.exists, "the countdown ended before the slides were checked")
        XCTAssertTrue(isSelected(app, "Wide", timeout: 1), "a slide during the countdown changed the lens")
        XCTAssertFalse(isSelected(app, "Telephoto", timeout: 1), "a slide during the countdown selected a lens")
        cancel.tap()
        app.terminate()
    }

    /// With every mode shown, a slide from Single to the row's far end selects the last mode,
    /// Interval. On the iPhone where the words don't all fit, the finger held within 44 points of
    /// the end moves the row under it until Interval is in view (decision 126); where they fit,
    /// Interval is under the finger at once. Left to right and right to left, where the last mode
    /// is at the left; and on iPhone at the largest text size below the accessibility sizes, where
    /// the five words don't fit the 402-point iPhone and the row must scroll.
    @MainActor
    func testASlideToTheEndOfTheModeRowBringsInAndSelectsTheLastMode() throws {
        let larger = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]
        let passes = [[String](), Self.rightToLeft] + (isPad ? [] : [larger, larger + Self.rightToLeft])
        for arguments in passes {
            let isRightToLeft = arguments.contains("-AppleTextDirection")
            let mustScroll = arguments.contains("UICTContentSizeCategoryXXXL")
            let app = launch("manual", extraArguments: arguments)
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            settle()
            XCTAssertTrue(isSelected(app, "Single"))
            // The scrolling row's own identifier is driveStripScroll; where the scroll view is the
            // strip's only element (measured at the XXXL text size on the 402-point iPhone, on
            // this branch and on its base) it carries the strip's identifier, driveStrip.
            let scrolling = app.scrollViews.matching(NSPredicate(format: "identifier IN %@", ["driveStripScroll", "driveStrip"])).firstMatch
            let row = scrolling.exists ? scrolling.frame : app.descendants(matching: .any)["driveStrip"].frame
            let interval = rowItem(app, "Interval")
            let scrolls = scrolling.exists && (isRightToLeft ? interval.frame.minX < row.minX - 1 : interval.frame.maxX > row.maxX + 1)
            if mustScroll {
                XCTAssertTrue(scrolls, "at the larger text size Interval \(interval.frame) is in view in the row \(row): the scrolling case isn't tested")
            }
            // Scrolling: 20 points inside the far end, in the 44-point zone, on Interval once it is
            // in view. A row that fits may be wider than its words (the iPad's capsule), so there
            // the finger ends on Interval itself.
            let end = scrolls ? CGPoint(x: isRightToLeft ? row.minX + 20 : row.maxX - 20, y: row.midY) : center(interval)
            slide(app, from: center(rowItem(app, "Single")), to: end, holdAtEnd: scrolls ? 3 : 0.3)
            let context = "\(isRightToLeft ? "right to left" : "left to right"), \(scrolls ? "scrolling row" : "row that fits")\(mustScroll ? ", larger text" : "")"
            XCTAssertTrue(isSelected(app, "Interval"), "\(context): the last mode isn't selected")
            settle()
            let shown = rowItem(app, "Interval").frame
            XCTAssertTrue(
                shown.minX >= row.minX - 1 && shown.maxX <= row.maxX + 1, "\(context): Interval \(shown) isn't wholly in the row \(row)")
            app.terminate()
        }
    }

    /// The outline on an item that isn't in use, on the lens row and on the mode row, passes the
    /// accessibility audit, contrast included (`-NopeSimulatedSlideOutline`, Debug builds: the
    /// outline as a slide draws it, held for the audit).
    @MainActor
    func testTheSlideOutlinePassesTheAudit() throws {
        for (scenario, outline, name) in [("slowSaving", "lensButtonsSlide:0", "lens row"), ("manual", "driveStripSlide:2", "mode row")] {
            let app = launch(scenario, extraArguments: ["-NopeSimulatedSlideOutline", outline])
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20), name)
            settle()
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Slide outline on the \(name)"
            shot.lifetime = .keepAlways
            add(shot)
            try audit(app)
            app.terminate()
        }
    }
}
