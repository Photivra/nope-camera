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

    @MainActor
    func testWhatsInThisPhotoLargeTitleAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.largestTextSize)
        openPhotoDetails(app)
        checkSheetLargeTitle(app, title: "What's in This Photo", helpIdentifier: Self.photoDetailsHelpIdentifier)
        // The audit fails on a cut title or one that doesn't grow.
        try audit(app)
    }
}
