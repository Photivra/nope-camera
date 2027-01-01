import XCTest

/// UI tests for the running cards' one anatomy (issue #224; docs/design/release-1.1-final.md,
/// section 7; decisions 96 (a) and 107 (a)): 16 points of padding, Stop at least 44 by 88 points
/// and the same in every mode, centered on the text column, the bar 12 points under the text;
/// the card with the mode switch's leading and trailing edges, 12 points above it; on iPad the
/// switch set aside while a series runs; Stop full width at the largest text size; and Stop
/// stops each mode, the focus bracket's own card included. Running cards are slow (a series must
/// run), so each launch serves every assertion and audit of its mode.
extension NopeAppUITests {
    /// The design's padding inside a card, in points (`NopeSpace.m`).
    private static let cardPadding: CGFloat = 16

    /// The design's space between the text and the bar, plus the bar, in points (12 + 4).
    private static let barBlock: CGFloat = 16

    /// The least size of Stop, in points (design 7).
    private static let stopLeastSize = CGSize(width: 88, height: 44)

    /// How far a measured edge may be from the design's, in points: frames are rounded to the
    /// pixel, and a text element's frame can be a point inside its line.
    private static let edgeTolerance: CGFloat = 1.5

    /// The mode card on screen.
    @MainActor
    private func layoutCard(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
    }

    /// The card's one Stop, whatever the mode's name for it.
    @MainActor
    private func layoutStop(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(identifier: "Stop").firstMatch
    }

    /// Chooses Bracket, then Focus in Bracket Settings, with no start delay and `frames` frames,
    /// and closes the sheet, as the focus bracket tests do.
    @MainActor
    private func layoutChooseFocusBracket(_ app: XCUIApplication, frames: String) {
        chooseBracket(app)
        openBracketSettings(app)
        let segment = app.segmentedControls.buttons["Focus"]
        if segment.appears(timeout: 3) {
            segment.tap()
        } else {
            chooseInBracketSettings(app, "Type", "Focus")
        }
        XCTAssertTrue(element(app, containing: "Focus Range").appears(timeout: 5), "no focus sections")
        chooseInBracketSettings(app, "Start Delay", "Off")
        chooseInBracketSettings(app, "Frames", frames)
        closeBracketSettings(app)
        XCTAssertTrue(waitForValue(bracketCard(app), containing: "Focus bracket:"))
    }

    /// Opens Astro's settings from its card, chooses how many frames it takes and closes them.
    @MainActor
    private func layoutChooseAstroFrames(_ app: XCUIApplication, _ frames: String) {
        app.buttons["Astro Settings"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Frames")).firstMatch
        XCTAssertTrue(row.appears(timeout: 10), "no Frames row")
        row.tap()
        let option = app.buttons[frames].firstMatch
        XCTAssertTrue(option.appears(timeout: 10), frames)
        option.tap()
        XCTAssertTrue(row.appears(timeout: 10), "back from the Frames list")
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
    }

    /// Brightens the screen if a series dimmed it, so the card can be used and measured.
    @MainActor
    private func layoutBrighten(_ app: XCUIApplication) {
        let brighten = app.buttons["Brighten Screen"]
        if brighten.appears(timeout: 3) {
            brighten.tap()
            _ = brighten.waitForNonExistence(timeout: 3)
        }
    }

    /// The height of the focus bracket's track as the running card draws it at the default text
    /// size, in points: the 16-point line with its marks (`NopeSpace.m`) over the Closest and Far
    /// labels in the footnote style. The track is hidden from VoiceOver, so it has no frame to
    /// read and is computed instead.
    private static var focusTrackHeight: CGFloat {
        16 + UIFont.preferredFont(
            forTextStyle: .footnote, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).lineHeight
    }

    /// Checks a running card's anatomy and returns its Stop's size: the padding on the leading
    /// and trailing sides, Stop's least size and its center on the text column's, and the space
    /// under the text (16 points, or 32 with the bar, or 16 + 12 + the track for the focus
    /// bracket).
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - text: The card's text column.
    ///   - hasBar: Whether the mode shows a bar.
    ///   - trackHeight: The height of the focus track in the bar's place, or `nil` for none.
    ///   - mode: The mode, for the messages.
    /// - Returns: Stop's size.
    @MainActor
    private func assertRunningAnatomy(
        _ app: XCUIApplication, text: XCUIElement, hasBar: Bool, trackHeight: CGFloat? = nil, mode: String,
        file: StaticString = #filePath, line: UInt = #line
    ) -> CGSize {
        // Read once the card has stopped moving: a running card changes as the series goes (a
        // burst adds its rate line), and SwiftUI animates the change. In CI (run 49976211729, an
        // iPad shard) Stop was read mid-move, 8.8 points off the text's middle, as the rate line
        // came in. Two readings a moment apart that agree count as still.
        func readFrames() -> [CGRect] { [layoutCard(app).frame, layoutStop(app).frame, text.frame] }
        var frames = readFrames()
        _ = waitUntil(timeout: .seconds(5), poll: .milliseconds(300)) {
            let next = readFrames()
            defer { frames = next }
            return next == frames
        }
        let card = frames[0], stop = frames[1], words = frames[2]
        let tolerance = Self.edgeTolerance
        XCTAssertGreaterThanOrEqual(stop.width, Self.stopLeastSize.width, "\(mode): Stop's width", file: file, line: line)
        // A hundredth of a point of rounding: a Stop 44 points high was read as 43.99997 (iPhone 13 mini).
        XCTAssertGreaterThanOrEqual(stop.height, Self.stopLeastSize.height - 0.01, "\(mode): Stop's height", file: file, line: line)
        XCTAssertEqual(words.minX - card.minX, Self.cardPadding, accuracy: tolerance, "\(mode): leading padding", file: file, line: line)
        XCTAssertEqual(card.maxX - stop.maxX, Self.cardPadding, accuracy: tolerance, "\(mode): trailing padding", file: file, line: line)
        XCTAssertEqual(stop.midY, words.midY, accuracy: tolerance, "\(mode): Stop is centered on the text", file: file, line: line)
        let rowBottom = max(words.maxY, stop.maxY)
        let barSpace: CGFloat = 12
        let under = Self.cardPadding + (hasBar ? Self.barBlock : 0) + (trackHeight.map { barSpace + $0 } ?? 0)
        // The track's labels are a SwiftUI text line, which can round a point either way of the
        // font's line height; a 4-point gap would still be 8 points short.
        let underTolerance = tolerance + (trackHeight == nil ? 1 : 2.5)
        XCTAssertEqual(card.maxY - rowBottom, under, accuracy: underTolerance, "\(mode): the space under the text", file: file, line: line)
        return stop.size
    }

    /// Stop is the same size in every mode, the cards share one anatomy, and Stop stops each
    /// mode: an interval series, a burst started with Start Burst, Astro's frames and a focus
    /// bracket.
    @MainActor
    func testStopIsTheSameAndStopsEveryMode() throws {
        var sizes: [String: CGSize] = [:]

        // Interval.
        var app = launch("noRAW")
        driveStripWord(app, "Interval").tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        app.buttons["Take Photo"].tap()
        let intervalText = element(app, containing: "photos taken")
        XCTAssertTrue(intervalText.appears(timeout: 20))
        layoutBrighten(app)
        XCTAssertTrue(element(app, containing: "Next photo in").appears(timeout: 15))
        let intervalStop = layoutStop(app)
        XCTAssertEqual(intervalStop.label, "Stop Interval", "VoiceOver keeps the mode's name (string 449)")
        sizes["Interval"] = assertRunningAnatomy(app, text: intervalText, hasBar: true, mode: "Interval")
        try audit(app)
        layoutBrighten(app)
        intervalStop.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5), "Stop stopped the series")
        app.terminate()

        // Burst, started from the card so Stop is shown.
        app = launch("burst")
        driveStripWord(app, "Burst").tap()
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 5))
        start.tap()
        let burstStop = layoutStop(app)
        XCTAssertTrue(burstStop.appears(timeout: 5))
        XCTAssertEqual(burstStop.label, "Stop Burst")
        sizes["Burst"] = assertRunningAnatomy(app, text: element(app, containing: "Photos taken"), hasBar: false, mode: "Burst")
        burstStop.tap()
        XCTAssertTrue(burstStop.waitForNonExistence(timeout: 10), "Stop stopped the burst")
        app.terminate()

        // Astro: its frames run after the 10-second start delay, then show the bar. 300 frames,
        // not the 20 by default: in CI (run 49976211729, an iPad shard) the 20 had all been taken
        // while the card was measured and audited, and Stop was gone before it was tapped.
        app = launch("astro")
        turnOnAstro(app)
        let astroCard = app.buttons["Astro Settings"]
        XCTAssertTrue(astroCard.appears(timeout: 5))
        layoutChooseAstroFrames(app, "300")
        XCTAssertTrue(element(app, containing: "Astro frames: 300").appears(timeout: 10))
        app.buttons["Take Photo"].tap()
        let astroStop = layoutStop(app)
        XCTAssertTrue(astroStop.appears(timeout: 5))
        XCTAssertEqual(astroStop.label, "Stop Frames")
        let frame = element(app, containing: "Frame ")
        XCTAssertTrue(frame.appears(timeout: 25))
        layoutBrighten(app)
        sizes["Astro"] = assertRunningAnatomy(app, text: frame, hasBar: true, mode: "Astro")
        try audit(app)
        layoutBrighten(app)
        astroStop.tap()
        XCTAssertTrue(astroCard.appears(timeout: 10), "Stop stopped the frames")
        app.terminate()

        // The focus bracket: its own card (`FocusBracketCard`), with the track in the bar's place.
        // Fifty frames, half a second each here, so the series is still running when measured.
        app = launch("astro")
        layoutChooseFocusBracket(app, frames: "50")
        app.buttons["Take Photo"].tap()
        layoutBrighten(app)
        let bracketStop = layoutStop(app)
        XCTAssertTrue(bracketStop.appears(timeout: 10))
        XCTAssertEqual(bracketStop.label, "Stop Bracket")
        let bracketFrame = element(app, containing: "Frame ")
        XCTAssertTrue(bracketFrame.appears(timeout: 5))
        sizes["Focus bracket"] = assertRunningAnatomy(
            app, text: bracketFrame, hasBar: false, trackHeight: Self.focusTrackHeight, mode: "Focus bracket")
        layoutBrighten(app)
        bracketStop.tap()
        XCTAssertTrue(element(app, containing: "Bracket stopped:").appears(timeout: 15), "Stop stopped the bracket")

        let reference = try XCTUnwrap(sizes["Interval"])
        for (mode, size) in sizes {
            XCTAssertEqual(size.width, reference.width, accuracy: 1, "\(mode): Stop's width is Interval's")
            XCTAssertEqual(size.height, reference.height, accuracy: 1, "\(mode): Stop's height is Interval's")
        }
    }

    /// On iPhone the card is the picture's width less 8 points each side. On iPad the switch's
    /// capsule fits its words and is centered under the card, 12 points below it, never wider
    /// than the card, in portrait and landscape (docs/design/release-1.2.md, section 8; issue
    /// #293). While a
    /// series runs on iPad the strip is set aside and the running card sits 8 points above the
    /// picture's lower edge; it returns when the series ends. On iPhone the strip stays, its other
    /// words disabled.
    @MainActor
    func testModeCardSharesTheSwitchsEdges() throws {
        let app = launch("noRAW")
        driveStripWord(app, "Interval").tap()
        let idle = app.buttons["Interval Settings"]
        XCTAssertTrue(idle.appears(timeout: 5))
        let tolerance = Self.edgeTolerance
        let orientations: [UIDeviceOrientation] = isPad ? [.portrait, .landscapeLeft] : [.portrait]
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in orientations {
            XCUIDevice.shared.orientation = orientation
            settle()
            let context = "\(orientation == .portrait ? "portrait" : "landscape")"
            let card = idle.frame
            let picture = app.otherElements["Viewfinder"].frame
            if isPad {
                let strip = app.descendants(matching: .any)["driveStrip"].frame
                XCTAssertEqual(card.midX, strip.midX, accuracy: tolerance, "\(context): the switch is centered under the card")
                XCTAssertLessThanOrEqual(strip.width, card.width + tolerance, "\(context): the switch is no wider than the card")
                // Four short words need far less than the card's width: the capsule no longer
                // takes the stack's width (1.1.0 left empty space at both ends).
                XCTAssertLessThan(strip.width, card.width - 2 * 8, "\(context): the capsule fits its words")
                // Where there is space under the picture the switch hangs there, 8 points below its edge, and
                // the card stays 8 points above it; on the picture the two are 12 points apart.
                let hangs = strip.minY >= picture.maxY
                XCTAssertEqual(strip.minY - card.maxY, hangs ? 16 : 12, accuracy: tolerance, "\(context): the gap between card and switch, \(hangs ? "under" : "on") the picture")
                XCTAssertLessThanOrEqual(card.width, 480 + tolerance, "\(context): at most 480 points wide")
            } else {
                XCTAssertEqual(card.minX - picture.minX, 8, accuracy: tolerance, "the picture's width less 8 points: leading")
                XCTAssertEqual(picture.maxX - card.maxX, 8, accuracy: tolerance, "the picture's width less 8 points: trailing")
            }
        }

        XCUIDevice.shared.orientation = .portrait
        settle()
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        layoutBrighten(app)
        let strip = app.descendants(matching: .any)["driveStrip"]
        if isPad {
            XCTAssertTrue(strip.waitForNonExistence(timeout: 5), "the switch is set aside while the series runs")
            let picture = app.otherElements["Viewfinder"].frame
            XCTAssertEqual(picture.maxY - layoutCard(app).frame.maxY, 8, accuracy: tolerance, "the card takes the switch's place")
        } else {
            XCTAssertTrue(strip.exists, "on iPhone the switch stays in its row")
            XCTAssertFalse(driveStripWord(app, "Single").isEnabled, "dimmed: its other words are disabled")
        }
        try audit(app)
        layoutBrighten(app)
        layoutStop(app).tap()
        XCTAssertTrue(idle.appears(timeout: 5))
        XCTAssertTrue(strip.appears(timeout: 5), "the switch returns when the series ends")
    }

    /// At the largest text size the text takes the card's width, and Stop is a full-width
    /// button, 64 points high, under it; the scrolling screen passes the audit.
    @MainActor
    func testRunningCardAtTheLargestTextSize() throws {
        let app = launch("noRAW", extraArguments: Self.largestTextSize)
        let interval = app.buttons["Interval"]
        XCTAssertTrue(interval.appears(timeout: 20))
        interval.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        app.buttons["Take Photo"].tap()
        let text = element(app, containing: "photos taken")
        XCTAssertTrue(text.appears(timeout: 20))
        layoutBrighten(app)
        let stop = layoutStop(app)
        XCTAssertTrue(stop.appears(timeout: 5))
        let card = layoutCard(app).frame
        XCTAssertEqual(stop.frame.width, card.width - 2 * Self.cardPadding, accuracy: Self.edgeTolerance, "Stop is full width")
        XCTAssertGreaterThanOrEqual(stop.frame.height, 64, "the scrolling layout's row button")
        XCTAssertGreaterThan(stop.frame.minY, text.frame.maxY, "Stop is under the text")
        try auditScrollingScreen(app)
        layoutBrighten(app)
        tapIfStillThere(stop)
    }

    /// Sideways on an iPhone the running card turns upright with the bottom stack, and Stop can
    /// be used.
    @MainActor
    func testRunningCardSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real; testModeCardSharesTheSwitchsEdges covers landscape.") }
        let app = launch("noRAW")
        driveStripWord(app, "Interval").tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        try turnSideways(app, mode: "Interval")
        defer { XCUIDevice.shared.orientation = .portrait }
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        layoutBrighten(app)
        let stop = layoutStop(app)
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(stop.isHittable)
        XCTAssertGreaterThanOrEqual(min(stop.frame.width, stop.frame.height), 44)
        // Text drawn a quarter turn is measured unturned by the audit; those findings are
        // skipped, as in testDriveCardsSideways.
        try app.performCompleteAccessibilityAudit { issue in
            guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
            guard let element = issue.currentElement else { return false }
            return issue.auditType == .contrast && element.frame.height > element.frame.width
        }
        layoutBrighten(app)
        stop.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
    }
}
