import XCTest

/// The sheet title's place (issue #285; `docs/design/release-1.2.md`, section 6): What's in This
/// Photo's inline title moved to the bar's leading edge on a 402-point-wide iPhone, pushed aside by
/// "?" and Done. Sheets now use the system's large title, under "?" and Done, in the same place on
/// every iPhone. A UI test, because where the system bar places its title can only be measured in
/// the running app. Run it on a 402-point iPhone and a larger one.
extension NopeAppUITests {
    /// How far the title's leading edge may sit from the bar's layout margin, in points: the
    /// system's large-title inset, measured at 16 points, with room for rounding.
    static let sheetTitleLeadingInset: ClosedRange<CGFloat> = 8...24

    /// Checks that a sheet's title is the large title at the bar's leading margin, below "?" and
    /// Done, and that both buttons can still be tapped. The buttons' 44-point targets are measured
    /// by `BarButtonUITests`: their elements stay 36 by 36 inside the bar.
    ///
    /// - Parameters:
    ///   - app: The app, with the sheet open.
    ///   - title: The sheet's title.
    ///   - helpIdentifier: The accessibility identifier of the sheet's "?" button.
    @MainActor
    func checkSheetLargeTitle(
        _ app: XCUIApplication, title: String, helpIdentifier: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.appears(timeout: 5), file: file, line: line)
        let text = bar.staticTexts[title]
        XCTAssertTrue(text.exists, bar.debugDescription, file: file, line: line)
        let barFrame = bar.frame
        let help = bar.buttons[helpIdentifier]
        let done = bar.buttons["Done"]
        for button in [help, done] {
            XCTAssertTrue(button.isHittable, button.debugDescription, file: file, line: line)
            // The title is on its own row, under the buttons.
            XCTAssertGreaterThanOrEqual(
                text.frame.minY, button.frame.maxY - 1, "title \(text.frame) button \(button.frame)",
                file: file, line: line)
        }
        let isRightToLeft = help.frame.midX < barFrame.midX
        let inset = isRightToLeft ? barFrame.maxX - text.frame.maxX : text.frame.minX - barFrame.minX
        XCTAssertTrue(
            Self.sheetTitleLeadingInset.contains(inset), "title \(text.frame) in bar \(barFrame)",
            file: file, line: line)
    }

    /// The identifier of What's in This Photo's "?" button, whose label is "Help: What's in This
    /// Photo".
    static let photoDetailsHelpIdentifier = "help.button.sheet.photoDetails"

    @MainActor
    func testWhatsInThisPhotoTitleIsTheLargeTitle() throws {
        let app = launch("manual")
        openPhotoDetails(app)
        checkSheetLargeTitle(app, title: "What's in This Photo", helpIdentifier: Self.photoDetailsHelpIdentifier)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// On iPad the large title fits; on iPhone it doesn't, and the title is the bar's small one.
    @MainActor
    func testWhatsInThisPhotoLargeTitleAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.largestTextSize)
        openPhotoDetails(app)
        if isPad {
            checkSheetLargeTitle(app, title: "What's in This Photo", helpIdentifier: Self.photoDetailsHelpIdentifier)
        }
        // The audit doesn't notice a title the bar cuts, so the title is measured too.
        checkSheetTitleIsWhole(app, "What's in This Photo", at: .accessibilityExtraExtraExtraLarge)
        try audit(app)
    }

    /// Checks that a sheet's title shows all of its text at a text size, by its element's width, and
    /// that "?" and Done beside or above it can be tapped. The system's large title stays on one line
    /// and is cut where it doesn't fit ("What's in T…"), which the accessibility audit doesn't report.
    ///
    /// - Parameters:
    ///   - app: The app, with the sheet open.
    ///   - title: The sheet's title.
    ///   - size: The text size the app was launched at.
    @MainActor
    func checkSheetTitleIsWhole(
        _ app: XCUIApplication, _ title: String, at size: UIContentSizeCategory,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.appears(timeout: 10), title, file: file, line: line)
        settle()
        // Only the bar's title: the camera behind the sheet can have the same word.
        func titleFrames() -> [CGRect] {
            bar.staticTexts.matching(NSPredicate(format: "label == %@", title)).allElementsBoundByIndex.map(\.frame)
        }
        // A sheet is drawn smaller while it opens.
        var frames: [CGRect] = []
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) {
                let last = frames
                frames = titleFrames()
                return !frames.isEmpty && frames == last
            }, "\(title) is in \(frames)", file: file, line: line)
        XCTAssertEqual(frames.count, 1, "\(title) is in \(frames)", file: file, line: line)
        guard let frame = frames.first else { return }
        // The large title, or, where that doesn't fit on one line, the bar's small one, which grows
        // less than the text; its font is told from its height. A cut title is narrower than its text.
        let traits = UITraitCollection(preferredContentSizeCategory: size)
        let large = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle, compatibleWith: traits)
        let small = UIFontDescriptor.preferredFontDescriptor(
            withTextStyle: .headline, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        let largeFont = UIFont(descriptor: large.withSymbolicTraits(.traitBold) ?? large, size: 0)
        let smallFont = UIFont(descriptor: small, size: 0)
        let isSmall = frame.height < 0.9 * largeFont.lineHeight
        let font = isSmall ? smallFont.withSize(smallFont.pointSize * frame.height / smallFont.lineHeight) : largeFont
        // At half height iOS draws a sheet at about 0.96 of its size.
        let needed = (title as NSString).size(withAttributes: [.font: font]).width * 0.95
        let details = "\(title) at \(size.rawValue): title \(frame), \(isSmall ? "small" : "large"), needs \(needed)"
        XCTAssertGreaterThanOrEqual(frame.width, needed, details, file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.minX, bar.frame.minX, details, file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxX, bar.frame.maxX, details, file: file, line: line)
        for button in bar.buttons.allElementsBoundByIndex {
            XCTAssertTrue(button.isHittable, button.debugDescription, file: file, line: line)
            XCTAssertFalse(button.frame.intersects(frame), "\(button.label) \(button.frame), \(details)", file: file, line: line)
        }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Sheet \(title)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Opens each sheet that has the large title, one launch each, and hands it over with its title.
    ///
    /// - Parameters:
    ///   - arguments: The launch arguments, with the text size.
    ///   - check: Called with the app and the title while the sheet is open.
    @MainActor
    private func forEachSheetTitle(_ arguments: [String], check: (XCUIApplication, String) -> Void) {
        func opened(_ scenario: String, _ title: String, _ extra: [String] = [], _ open: (XCUIApplication) -> Void) {
            let app = launch(scenario, extraArguments: arguments + extra)
            waitForTheShutter(app)
            open(app)
            check(app, title)
            app.terminate()
        }
        func tapScrolledTo(_ app: XCUIApplication, _ element: XCUIElement) {
            if !element.appears(timeout: 5) || !element.isHittable { scrollUntilHittable(app, element) }
            // A card that just came in moves the rows under it.
            settle()
            element.tap()
        }
        opened("manual", "What's in This Photo") { openPhotoDetails($0) }
        opened("manual", "Light Meter") { openQuickMenu($0); tapScrolledTo($0, quickTile($0, "lightMeter")) }
        opened("manual", "Presets") { openQuickMenu($0); tapScrolledTo($0, quickTile($0, "presets")) }
        opened("manual", "Appearance") { openAppearance($0) }
        opened("manual", "Manual Tools", Self.manualControlsOnForShots) { openManualTools($0) }
        opened("manual", "Bracket Settings") { chooseBracket($0); openBracketSettings($0) }
        opened("manual", "Interval Shooting") { chooseDrive($0, "Interval Shooting") }
        opened("manual", "Formats") { tapScrolledTo($0, $0.buttons["Photo Format"]) }
        for (word, card, title) in [("Timer", "Timer Settings", "Self-Timer"), ("Burst", "Fast burst", "Burst")] {
            opened("burst", title) {
                modeOptionChoose($0, word)
                // The mode's card comes in at the top, above the word at the largest text size.
                let top = $0.buttons["Photo Format"]
                for _ in 0..<8 where !top.isHittable { $0.swipeDown() }
                tapScrolledTo($0, $0.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", card)).firstMatch)
            }
        }
    }

    @MainActor
    func testEverySheetTitleIsWholeAtTheLargestTextSize() {
        forEachSheetTitle(Self.largestTextSize) { app, title in
            checkSheetTitleIsWhole(app, title, at: .accessibilityExtraExtraExtraLarge)
        }
    }

    /// The largest text size that isn't an accessibility size: "What's in This Photo" is cut there
    /// too when the system draws it, on an iPhone 402 points wide or narrower.
    @MainActor
    func testEverySheetTitleIsWholeAtTheLargestStandardTextSize() {
        forEachSheetTitle(["-UIPreferredContentSizeCategoryName", UIContentSizeCategory.extraExtraExtraLarge.rawValue]) { app, title in
            checkSheetTitleIsWhole(app, title, at: .extraExtraExtraLarge)
        }
    }
}
