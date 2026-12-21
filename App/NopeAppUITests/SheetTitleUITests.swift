import XCTest

/// The sheet title centered in the top bar (issue #285; `docs/design/release-1.2.md`,
/// section 6): What's in This Photo's title sat at the bar's leading edge on a 402-point-wide
/// iPhone, moved aside by "?" and Done. A UI test, because where the system bar places its items
/// can only be measured in the running app. Run it on a 402-point iPhone and a larger one.
extension NopeAppUITests {
    /// How far the title's center may be from the bar's center, in points: the measured
    /// rounding of the bar's layout, well under the 80 or more points the title moved.
    static let sheetTitleCenterTolerance: CGFloat = 2

    /// Checks that a sheet's title is centered in its top bar, wholly between the leading edge
    /// and the "?", and that "?" and Done keep their 44-point targets.
    ///
    /// - Parameters:
    ///   - app: The app, with the sheet open.
    ///   - title: The sheet's title.
    @MainActor
    func checkSheetTitleCentered(
        _ app: XCUIApplication, title: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.appears(timeout: 5), file: file, line: line)
        let text = bar.staticTexts["sheetTitle"]
        XCTAssertTrue(text.exists, bar.debugDescription, file: file, line: line)
        XCTAssertEqual(text.label, title, file: file, line: line)
        let barFrame = bar.frame
        XCTAssertEqual(
            text.frame.midX, barFrame.midX, accuracy: Self.sheetTitleCenterTolerance,
            "title \(text.frame) in bar \(barFrame)", file: file, line: line)
        let help = bar.buttons["Help"]
        let done = bar.buttons["Done"]
        for button in [help, done] {
            XCTAssertTrue(button.isHittable, button.debugDescription, file: file, line: line)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, button.debugDescription, file: file, line: line)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, button.debugDescription, file: file, line: line)
        }
        // The title isn't under the buttons.
        let isRightToLeft = help.frame.midX < barFrame.midX
        if isRightToLeft {
            XCTAssertGreaterThanOrEqual(text.frame.minX, help.frame.maxX, file: file, line: line)
        } else {
            XCTAssertLessThanOrEqual(text.frame.maxX, help.frame.minX, file: file, line: line)
        }
    }

    @MainActor
    func testWhatsInThisPhotoTitleIsCentered() throws {
        let app = launch("manual")
        openPhotoDetails(app)
        checkSheetTitleCentered(app, title: "What's in This Photo")
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testWhatsInThisPhotoTitleIsCenteredAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.largestTextSize)
        openPhotoDetails(app)
        let bar = app.navigationBars["What's in This Photo"]
        XCTAssertTrue(bar.appears(timeout: 5))
        let text = bar.staticTexts["sheetTitle"]
        XCTAssertEqual(text.frame.midX, bar.frame.midX, accuracy: Self.sheetTitleCenterTolerance)
        // The audit fails on a cut title.
        try audit(app)
    }
}
