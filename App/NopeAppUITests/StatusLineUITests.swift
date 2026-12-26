import XCTest

/// UI tests for the status line of the 1.0.0 design (docs/design/BUILD-SPEC.md, 3.2, 3.3, 3.7 and
/// 3.8, chunk E): the format status and the "Processed" marker with its note, the state pills,
/// the warning chips, the capture feedback, and the screens before the camera is ready, each with
/// an accessibility audit at the default and largest text sizes, right to left, in night mode,
/// sideways and in the column layout where the screen appears.
extension NopeAppUITests {
    /// The VoiceOver value of the format status on the simulated lenses without RAW.
    private static let processedValue = "Processed: no RAW on this lens, HEIF"

    /// The VoiceOver value of the format status on a lens with RAW at the factory formats, RAW and
    /// HEIF (from 1.2).
    private static let factoryValue = "single-frame RAW with a HEIF copy, RAW + HEIF"

    /// Night mode on at launch.
    private static let statusNightMode = ["-NopeSettings.isNightModeOn", "YES"]

    /// Full auto's fast shutter at 1/500 s, for one pill.
    private static let fastShutterPill = ["-NopeSettings.fastShutter", "freezeMotion"]

    /// The format status.
    @MainActor
    private func formatStatus(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["Photo Format"]
    }

    /// Waits until an element's VoiceOver value is the text.
    @MainActor
    private func waitForStatusValue(_ element: XCUIElement, _ value: String, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// Waits until an element is gone.
    @MainActor
    private func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// Swipes up in the open sheet's list until the element can be tapped or the list is at its
    /// end (a swipe no longer changes the screen). On iPad it drags inside the popover, so it
    /// scrolls the popover, not the camera.
    ///
    /// The number of swipes isn't capped at a few: at the largest text size the processing note
    /// is several popovers long on iPad, and eight swipes ended before the rows after it.
    ///
    /// - Returns: How many swipes it took.
    @MainActor
    @discardableResult
    func scrollSheet(_ app: XCUIApplication, to element: XCUIElement) -> Int {
        var swipes = 0
        var last = XCUIScreen.main.screenshot().pngRepresentation
        while !(element.exists && element.isHittable) && swipes < 60 {
            // On iPad the sheet is a popover: drag inside it, since a swipe in the middle of the
            // screen lands on the camera.
            let popover = app.popovers.firstMatch
            if popover.exists {
                let start = popover.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                start.press(forDuration: 0.05, thenDragTo: popover.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)))
            } else {
                app.swipeUp()
            }
            swipes += 1
            guard !(element.exists && element.isHittable) else { break }
            // Fixed wait: the pause between two screenshots compared to see the scrolling end; the scroll
            // indicator fades only after it.
            Thread.sleep(forTimeInterval: 1.5)
            let now = XCUIScreen.main.screenshot().pngRepresentation
            if now == last { break }
            last = now
        }
        return swipes
    }

    /// Opens the Photo Format sheet from the format status and waits for its list.
    @MainActor
    private func openFormatSheet(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let status = formatStatus(app)
        XCTAssertTrue(status.appears(timeout: 15), file: file, line: line)
        status.tap()
        XCTAssertTrue(app.buttons["Done"].appears(timeout: 5), file: file, line: line)
    }

    /// Audits the open Photo Format sheet: every check, then contrast on every element (a
    /// disabled one, such as the RAW row on a device without RAW, is held to its 3:1 floor by
    /// measurement; issue #142) except a row cut by the window's edge, which the audit measures at
    /// its clipped edge (or reports with no element); such rows are measured whole after
    /// scrolling, as in `auditVisibleElements`. Contrast is checked on iPhone only, as in the other sheet tests: the
    /// iPad popover is measured against the camera behind it.
    ///
    /// After scrolling, clipped-text findings are skipped too. The finding says the text "may be
    /// clipped at larger Dynamic Type sizes": the audit reported the Show Processed Marker
    /// explanation on iPhone and the switch's title in the iPad popover (at the default size,
    /// 184.5 points wide beside the switch) after they were scrolled into view, while screenshots
    /// show both whole, the title also at the largest text size, where it wraps onto three lines.
    /// Every other check still runs.
    ///
    /// On iPad the scrolled popover's Dynamic Type check is left out as well, an open finding
    /// (docs/TESTING.md): at the largest text size the audit reported the same title, scrolled to
    /// the popover's top, as "Dynamic Type font sizes are unsupported" while the failing run's
    /// screenshot shows it at the largest size. The same rows pass the Dynamic Type check on
    /// iPhone, in the same tests.
    ///
    /// A Dynamic Type finding with no element is skipped after scrolling. The audit steps through
    /// the text sizes; at the small ones the whole sheet nearly fits, so the list goes back to its
    /// top, and at the largest again the text it was measuring is off the screen. On an iPhone SE
    /// (3rd generation) Simulator (iOS 27.2) that was reported in each run, with RAW alone and
    /// with RAW and HEIF chosen, while the recording shows the text at every size. A finding on
    /// an element still fails.
    @MainActor
    private func auditFormatSheet(_ app: XCUIApplication, afterScrolling: Bool = false, checksDynamicType: Bool = false) throws {
        if afterScrolling {
            settle()
            let checksDynamicType = checksDynamicType && !isPad
            try app.performCompleteAccessibilityAudit { issue in
                issue.auditType == .textClipped || issue.auditType == .contrast
                    || (issue.auditType == .dynamicType && (!checksDynamicType || issue.element == nil))
                    || Self.isTextCutByAPopover(issue, in: app)
            }
            return
        }
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: false)
        guard !isPad else { return }
        let window = app.windows.firstMatch.frame
        try app.performCompleteAccessibilityAudit(for: .contrast) { issue in
            guard issue.element != nil else { return true }
            guard let element = issue.currentElement else { return false }
            return !window.contains(element.frame)
        }
    }

    /// A text of the Photo Format sheet, and what it takes to show it whole.
    private struct SheetText {
        /// Where the text is, which sets the room its row leaves around its lines.
        enum Place: String { case row, header, footer }

        /// The text.
        let label: String

        /// Where it is.
        let place: Place

        /// Whether a warning symbol about as wide as the text is high comes before it.
        var hasSymbol = false

        /// Whether a chevron comes after it.
        var hasChevron = false

        /// The explanation under it, when the text is a switch's name: the switch is beside both, and
        /// beside the name only at the accessibility sizes.
        var explanation: String?

        /// The text style it is drawn in.
        var style: UIFont.TextStyle { place == .row ? .body : place == .header ? .headline : .footnote }

        /// The least height of the text's lines in a row, in points: its lines when each is filled
        /// before the next. The app can wrap a text onto more lines than that, never fewer.
        ///
        /// - Parameters:
        ///   - rowWidth: The row's width, in points: the text has 16 points on each side in it.
        ///   - category: The text size, a name of ``NopeAppUITests/textSizeCategories``.
        /// - Returns: The height of all its lines, and of one.
        @MainActor
        func lines(rowWidth: CGFloat, category: String) -> (all: CGFloat, one: CGFloat) {
            let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + category))
            let font = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
            let small = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traits)
            var width = rowWidth - 32
            if hasSymbol { width -= font.pointSize + 12 }
            if hasChevron { width -= small.pointSize / 2 + 8 }
            if explanation != nil { width -= 71 }
            func height(_ text: String, _ font: UIFont, _ width: CGFloat) -> CGFloat {
                (text as NSString).boundingRect(
                    with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: [.font: font], context: nil
                ).height
            }
            let below = explanation.map { height($0, small, category.hasPrefix("Accessibility") ? rowWidth - 32 : width) } ?? 0
            return (height(label, font, width) + below, height("H", explanation == nil ? font : small, width))
        }
    }

    /// The texts of the Photo Format sheet on a lens without RAW, from its top to its end. The
    /// switch's two texts are one element with the switch and are measured as one.
    private static let processedLensTexts = [
        SheetText(label: "This lens can't save unprocessed RAW. Its photos have some device processing.", place: .row, hasSymbol: true),
        SheetText(label: "What the Phone Does on This Lens", place: .header),
        SheetText(label: "The phone's camera processes this file before Photivra Nope Camera receives it. The app can't turn that processing off.", place: .row),
        SheetText(
            label: "Distortion correction: this lens doesn't let apps turn it off or report whether it's used, so its photos may be corrected for lens distortion.",
            place: .row),
        SheetText(label: "What the App Does", place: .header),
        SheetText(
            label: "Nothing more to this lens's file. By default, copies developed from its RAW get no tone curve, noise reduction, sharpening or local tone mapping.",
            place: .row),
        SheetText(label: "This Lens Saves", place: .header),
        SheetText(label: "HEIF", place: .row),
        SheetText(label: "This lens saves one processed file. The formats you choose in Settings are for the other lenses.", place: .footer),
        SheetText(
            label: "Show Processed Marker", place: .row, explanation: "Shows Processed on the camera when a lens can't save RAW."),
        SheetText(label: "Formats for Other Lenses", place: .row, hasChevron: true),
    ]

    /// Drags the open sheet's list up in short, slow steps until the element shows, so that no
    /// row is passed over: the list makes no element for a row it hasn't laid out.
    @MainActor
    private func dragSheet(_ app: XCUIApplication, to element: XCUIElement) {
        let window = app.windows.firstMatch
        var drags = 0
        while !(element.exists && element.isHittable) && drags < 60 {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).press(
                forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                withVelocity: .default, thenHoldForDuration: 0.1)
            drags += 1
        }
    }

    /// The texts of the Photo Format sheet on a lens without RAW, measured instead of judged by the
    /// audit's Dynamic Type check, which reports them with no element after a scroll
    /// (``auditFormatSheet(_:afterScrolling:checksDynamicType:)``): at every one of the nine text
    /// sizes each text can be scrolled into view, is larger than at the size before, and is whole.
    ///
    /// An element's frame is its whole row, with the room around the text. A text that lost a line
    /// would have less room than the row "HEIF", one line at every size, or than a header of one
    /// line (18.5 to 20.5 points on the iPhone SE (3rd generation) Simulator, iOS 27.2). A text the
    /// app wraps onto more lines than ``SheetText/lines(rowWidth:category:)`` has more room, so a
    /// single line lost from such a text isn't seen here.
    @MainActor
    func testFormatSheetTextsGrowAtEveryTextSize() throws {
        try XCTSkipIf(isPad, "The iPad popover isn't asked the Dynamic Type check after a scroll")
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var areas: [String: [CGFloat]] = [:]
        for category in Self.textSizeCategories {
            let app = launch("allow", extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category])
            continuePastFirstRun(app)
            let telephoto = app.buttons["Telephoto"]
            XCTAssertTrue(telephoto.appears(timeout: 5), category)
            telephoto.tap()
            XCTAssertTrue(waitForStatusValue(formatStatus(app), Self.processedValue), category)
            openFormatSheet(app)
            let window = app.windows.firstMatch.frame
            var rooms: [(text: SheetText, room: CGFloat, line: CGFloat)] = []
            for text in Self.processedLensTexts {
                // By a predicate: a label over 128 characters can't be used as a subscript. The
                // switch's label is its name and its explanation.
                let predicate = NSPredicate(format: text.explanation == nil ? "label == %@" : "label BEGINSWITH %@", text.label)
                let element = app.descendants(matching: text.explanation == nil ? .any : .switch).matching(predicate).firstMatch
                dragSheet(app, to: element)
                XCTAssertTrue(element.exists && element.isHittable, "\(text.label) can't be scrolled into view at \(category)")
                if let explanation = text.explanation { XCTAssertTrue(element.label.contains(explanation), "\(element.label) at \(category)") }
                let frame = element.frame
                XCTAssertTrue(frame.minX >= window.minX && frame.maxX <= window.maxX, "\(text.label) runs off the side at \(category)")
                let lines = text.lines(rowWidth: frame.width, category: category)
                rooms.append((text, frame.height - lines.all, lines.one))
                NSLog(
                    "Format sheet %@: %@ %@ (%lu), %.1f of lines, %.1f around them", category, text.label, NSCoder.string(for: frame),
                    element.elementType.rawValue, lines.all, frame.height - lines.all)
                areas[text.label, default: []].append(frame.width * frame.height)
            }
            let rowRoom = try XCTUnwrap(rooms.first { $0.text.label == "HEIF" }?.room)
            for (text, room, line) in rooms {
                let least = text.place == .row ? rowRoom : text.place == .header ? 18.5 : line / 2
                XCTAssertGreaterThan(room, least - line / 2, "\(text.label) is cut at \(category)")
            }
            app.terminate()
        }
        for label in Self.processedLensTexts.map(\.label) {
            let grown = areas[label] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, label)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(label) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    /// Hides the controls from Q, leaving clean view.
    @MainActor
    private func hideControls(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let quick = app.buttons["Quick Menu"]
        XCTAssertTrue(quick.appears(timeout: 10), file: file, line: line)
        quick.tap()
        let hide = app.buttons["Hide Controls"]
        XCTAssertTrue(hide.appears(timeout: 5), file: file, line: line)
        hide.tap()
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 5), file: file, line: line)
    }

    /// Turns on one of Q's switches and closes Q again.
    @MainActor
    private func turnOnInQ(_ app: XCUIApplication, _ names: [String], file: StaticString = #filePath, line: UInt = #line) {
        let quick = app.buttons["Quick Menu"]
        XCTAssertTrue(quick.appears(timeout: 10), file: file, line: line)
        quick.tap()
        for name in names {
            let tile = app.buttons[name]
            XCTAssertTrue(tile.appears(timeout: 5), file: file, line: line)
            tile.tap()
        }
        quick.tap()
        XCTAssertTrue(waitUntilGone(app.buttons["Hide Controls"]), file: file, line: line)
    }

    // MARK: - Status line (3.1, 3.3)

    /// The status line: the format status leading, the pills trailing, and the warnings on the
    /// picture's upper edge.
    @MainActor
    func testStatusLineFormatLeadingPillsTrailing() throws {
        let app = launch("aids", extraArguments: Self.fastShutterPill + ["-NopeSimulatedDeviceStatus", "lowBattery"])
        let status = formatStatus(app)
        XCTAssertTrue(waitForStatusValue(status, Self.factoryValue))
        XCTAssertTrue(app.buttons["FormatStatus.raw"].exists)
        let pill = app.buttons["Fast Shutter"]
        XCTAssertTrue(pill.appears(timeout: 5))
        let picture = app.otherElements["Viewfinder"].frame
        let window = app.windows.firstMatch.frame
        if !isPad {
            XCTAssertLessThan(status.frame.midY, picture.minY, "the format status isn't above the picture")
            XCTAssertLessThan(pill.frame.midY, picture.minY, "the pill isn't on the status line")
            XCTAssertGreaterThan(pill.frame.midX, window.midX, "the pill isn't trailing")
            XCTAssertLessThan(status.frame.midX, window.midX, "the format status isn't leading")
        }
        let battery = app.buttons["Warning. Battery Low"]
        XCTAssertTrue(battery.appears(timeout: 5))
        XCTAssertTrue(picture.contains(CGPoint(x: battery.frame.midX, y: battery.frame.midY)), "the warning isn't on the picture")
        try audit(app)
        // The pill's one action resets the setting.
        pill.tap()
        XCTAssertTrue(waitUntilGone(pill))
    }

    /// No pill repeats what the Manual Controls button or the drive strip shows.
    @MainActor
    func testNoPillRepeatsManualControlsOrTheDriveStrip() throws {
        let app = launch("astro")
        let manual = app.buttons["ManualControlsButton"]
        XCTAssertTrue(manual.appears(timeout: 20))
        manual.tap()
        XCTAssertTrue(app.buttons["ISO"].appears(timeout: 5))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", "Manual Controls")).count, 1)
        for word in ["Burst", "Interval"] {
            let matches = app.buttons.matching(NSPredicate(format: "label == %@", word))
            XCTAssertTrue(matches.firstMatch.appears(timeout: 5))
            matches.firstMatch.tap()
            if word == "Interval", app.navigationBars.firstMatch.appears(timeout: 2) {
                app.buttons["Done"].tap()
            }
            settle()
            if app.buttons["Done"].exists { app.buttons["Done"].tap() }
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", word)).count, 1, "\(word) has a pill")
        }
        // Astro is turned on in Interval Shooting (issue #214): the mode pill says Astro, and
        // nothing else on the camera repeats it as a button.
        turnOnAstro(app)
        XCTAssertLessThanOrEqual(app.buttons.matching(NSPredicate(format: "label == %@", "Astro")).count, 1, "Astro has a pill")
        try audit(app)
    }

    /// Whether an issue is a contrast finding on "+n" that the pill's own pixels contradict, at the
    /// minimum of every measured finding (``MeasuredContrast/setAsideMinimum(isEnabled:isNightRed:)``).
    ///
    /// The element is the 44-point target, larger than the 28-point pill drawn in it
    /// (`NopeSize.pill`), so its frame takes in the picture around the pill. In night mode the
    /// picture's gray (31, 31, 31) was the frame's most common color: the red "+1" measured
    /// 4.12:1 against it, not against its pill (20, 0, 0), where it is 5.10:1. Only the part
    /// inside the pill is measured here.
    @MainActor
    private func isContrastFindingMeasuredInItsPill(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .contrast, let element = issue.currentElement, element.label.hasPrefix("+") else { return false }
        // 10 points off each side of a 44-point target leaves 24, less than the pill's 28.
        let inside = element.frame.insetBy(dx: 10, dy: 10)
        guard !inside.isEmpty, let pixels = themePixels(app, in: inside), let measured = MeasuredContrast.ratio(ofRGBA: pixels.bytes)
        else { return false }
        let minimum = MeasuredContrast.setAsideMinimum(
            isEnabled: element.isEnabled, isNightRed: MeasuredContrast.isNightRed(ofRGBA: pixels.bytes))
        NSLog("Contrast finding on \"%@\" measured inside its pill: %.2f:1, minimum %.1f:1", element.label, measured, minimum)
        return measured >= minimum
    }

    /// At most three pills, fewer when they don't fit on one line, then "+n" for the rest, whose
    /// menu reaches every action; audited in night mode and right to left too.
    @MainActor
    func testThreePillsAndMore() throws {
        for arguments in [[], Self.statusNightMode, Self.rightToLeft] {
            let app = launch("aids", extraArguments: Self.fastShutterPill + arguments)
            turnOnInQ(app, ["Close-Up", "Magnify", "Compare"])
            let more = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "More Settings Changed")).firstMatch
            XCTAssertTrue(more.appears(timeout: 5))
            // The first pill always shows; the fourth, Compare, is always in "+n".
            XCTAssertTrue(app.buttons["Fast Shutter"].exists)
            XCTAssertFalse(app.buttons["Compare"].exists)
            try audit(app, alsoIgnoring: { self.isContrastFindingMeasuredInItsPill($0, in: app) })
            more.tap()
            let off = app.buttons["Turn Off Compare"]
            XCTAssertTrue(off.appears(timeout: 5))
            off.tap()
            XCTAssertTrue(waitUntilGone(app.buttons["Turn Off Compare"]))
            app.terminate()
        }
    }

    // MARK: - Processed marker (3.2)

    /// The marker shows before the shot and opens the processing note, then the lens's one file,
    /// the switch and Formats for Other Lenses; it stays in clean view.
    @MainActor
    func testProcessedMarkerAndNote() throws {
        let app = launch("noRAW")
        let status = formatStatus(app)
        XCTAssertTrue(waitForStatusValue(status, Self.processedValue))
        XCTAssertTrue(app.buttons["FormatStatus.processedMarker"].exists)
        try audit(app)
        openFormatSheet(app)
        XCTAssertTrue(element(app, containing: "This lens can't save unprocessed RAW").exists)
        XCTAssertTrue(element(app, containing: deviceText("What the Phone Does on This Lens", iPad: "What the iPad Does on This Lens")).exists)
        XCTAssertTrue(element(app, containing: "processes this file before Photivra Nope Camera receives it").exists)
        XCTAssertTrue(element(app, containing: "this lens lets apps turn it off, and Photivra Nope Camera does").exists)
        XCTAssertTrue(element(app, containing: "What the App Does").exists)
        XCTAssertTrue(element(app, containing: "get no tone curve, noise reduction").exists)
        try auditFormatSheet(app)
        let marker = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Show Processed Marker")).firstMatch
        let swipes = scrollSheet(app, to: marker)
        XCTAssertEqual(marker.value as? String, "1")
        let formats = app.buttons["Formats for Other Lenses"]
        let more = scrollSheet(app, to: formats)
        XCTAssertTrue(formats.exists)
        try auditFormatSheet(app, afterScrolling: swipes + more > 0)
        app.buttons["Done"].tap()
        // Clean view keeps the marker.
        hideControls(app)
        XCTAssertTrue(waitForStatusValue(formatStatus(app), Self.processedValue))
        XCTAssertTrue(app.buttons["FormatStatus.processedMarker"].exists)
        try audit(app)
    }

    /// Show Processed Marker hides only the marker: the status names the file with no symbol,
    /// VoiceOver still says it is processed, the lens keeps its "No RAW" caption, and clean view
    /// shows no format status.
    @MainActor
    func testProcessedMarkerSwitch() throws {
        let app = launch("noRAW")
        openFormatSheet(app)
        let marker = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Show Processed Marker")).firstMatch
        scrollSheet(app, to: marker)
        marker.switches.firstMatch.tap()
        XCTAssertEqual(marker.value as? String, "0")
        app.buttons["Done"].tap()
        let status = formatStatus(app)
        XCTAssertTrue(waitForStatusValue(status, Self.processedValue), "VoiceOver no longer says the photo is processed")
        XCTAssertTrue(app.buttons["FormatStatus.processedName"].exists, "the status doesn't name the file without a symbol")
        XCTAssertFalse(app.buttons["FormatStatus.processedMarker"].exists)
        XCTAssertTrue(element(app, containing: "No RAW").exists)
        XCTAssertEqual(
            app.otherElements["Viewfinder"].value as? String, "Lens: Wide. Format: HEIF with some device processing.")
        try audit(app)
        hideControls(app)
        XCTAssertTrue(waitUntilGone(status))
        try audit(app)
    }

    /// A lens without RAW on a device with RAW: the marker, and a read-only sheet (owner decision
    /// of 2026-11-18) that names the one file the lens saves, says the format choices are for the
    /// other lenses, and offers no format to tick; audited at the default and largest text sizes,
    /// right to left and in night mode.
    @MainActor
    func testProcessedMarkerOnALensWithoutRAW() throws {
        for arguments in [[], Self.largestTextSize, Self.rightToLeft, Self.statusNightMode] {
            let app = launch("allow", extraArguments: arguments)
            continuePastFirstRun(app)
            let status = formatStatus(app)
            XCTAssertTrue(waitForStatusValue(status, Self.factoryValue))
            let telephoto = app.buttons["Telephoto"]
            XCTAssertTrue(telephoto.appears(timeout: 5))
            telephoto.tap()
            XCTAssertTrue(waitForStatusValue(status, Self.processedValue))
            openFormatSheet(app)
            for name in ["RAW (DNG)", "HEIF", "JPEG"] {
                XCTAssertFalse(app.buttons[name].exists, "\(name) can be ticked on a lens without RAW")
            }
            let file = app.descendants(matching: .any)["formatSheet.lensFile"]
            var swipes = scrollSheet(app, to: file)
            XCTAssertEqual(file.label, "HEIF")
            XCTAssertTrue(element(app, containing: "This Lens Saves").exists)
            // The footer is the next row of a lazy list: at the largest text size on iPad it
            // isn't there yet when the file row first shows at the popover's lower edge.
            let footer = element(app, containing: "are for the other lenses")
            swipes += scrollSheet(app, to: footer)
            XCTAssertTrue(footer.exists)
            try auditFormatSheet(app, afterScrolling: swipes > 0, checksDynamicType: arguments == Self.largestTextSize)
            let formats = app.buttons["Formats for Other Lenses"]
            let more = scrollSheet(app, to: formats)
            XCTAssertTrue(formats.exists)
            try auditFormatSheet(app, afterScrolling: swipes + more > 0, checksDynamicType: arguments == Self.largestTextSize)
            app.terminate()
        }
    }

    /// The marker and its note at the largest text size, right to left and in night mode.
    @MainActor
    func testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode() throws {
        let large = launch("noRAW", extraArguments: Self.largestTextSize)
        XCTAssertTrue(waitForStatusValue(formatStatus(large), Self.processedValue))
        try auditVisibleElements(large)
        openFormatSheet(large)
        try auditFormatSheet(large, checksDynamicType: true)
        large.terminate()

        for arguments in [Self.rightToLeft, Self.statusNightMode] {
            let app = launch("noRAW", extraArguments: arguments + Self.fastShutterPill)
            XCTAssertTrue(waitForStatusValue(formatStatus(app), Self.processedValue))
            XCTAssertTrue(app.buttons["Fast Shutter"].appears(timeout: 5))
            try audit(app)
            openFormatSheet(app)
            try auditFormatSheet(app)
            app.terminate()
        }
    }

    /// All Photo Settings closes the sheet and opens Settings at the Photos group; on a lens
    /// without RAW, Formats for Other Lenses opens Formats. There is no Look row, with a copy
    /// saved or not (issue #353).
    @MainActor
    func testFormatSheetOpensSettings() throws {
        let app = launch("aids")
        openFormatSheet(app)
        // The factory formats hold a HEIF copy (from 1.2).
        XCTAssertTrue(app.buttons["HEIF"].isSelected)
        let look = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Look")).firstMatch
        XCTAssertFalse(look.exists, "The Look setting is removed")
        try auditFormatSheet(app)
        app.terminate()
        // A fresh launch: All Photo Settings opens Settings at the Photos group.
        app.launch()
        openFormatSheet(app)
        let all = app.buttons["All Photo Settings"]
        scrollSheet(app, to: all)
        all.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
        XCTAssertTrue(element(app, containing: "Formats").appears(timeout: 5))
        app.terminate()

        let processed = launch("noRAW")
        openFormatSheet(processed)
        let formats = processed.buttons["Formats for Other Lenses"]
        scrollSheet(processed, to: formats)
        formats.tap()
        XCTAssertTrue(processed.navigationBars["Formats"].appears(timeout: 10))
        XCTAssertTrue(element(processed, containing: "RAW (DNG)").exists)
        try audit(processed, checksDynamicType: false, checksContrast: !isPad)
    }

    // MARK: - Warnings and capture feedback (3.3, 3.7)

    /// Warning chips sit on the picture in their order and explain themselves; audited in night
    /// mode and right to left too.
    @MainActor
    func testWarningChips() throws {
        for arguments in [[], Self.statusNightMode, Self.rightToLeft] {
            let app = launch("lightUnavailable", extraArguments: ["-NopeSimulatedDeviceStatus", "lowBattery"] + arguments)
            turnOnInQ(app, ["Light"])
            let battery = app.buttons["Warning. Battery Low"]
            let light = app.buttons["Warning. Light Unavailable"]
            XCTAssertTrue(light.appears(timeout: 10))
            XCTAssertTrue(battery.exists)
            let isRightToLeft = arguments == Self.rightToLeft
            XCTAssertEqual(battery.frame.midX < light.frame.midX, !isRightToLeft, "the warnings are out of order")
            try audit(app)
            light.tap()
            XCTAssertTrue(element(app, containing: "Turn Light off and on again in Q").appears(timeout: 5))
            app.terminate()
        }
    }

    /// "Not Signed" only when signing was on and a photo couldn't be signed; with signing off by
    /// choice there is no chip and no badge, and the message still says it isn't signed.
    @MainActor
    func testNotSignedOnlyWhenSigningFailed() throws {
        let failed = launch("signingFails", extraArguments: Self.signingOn)
        XCTAssertTrue(failed.buttons["Take Photo"].appears(timeout: 15))
        failed.buttons["Take Photo"].tap()
        XCTAssertTrue(failed.buttons["Warning. Not Signed"].appears(timeout: 10))
        let thumbnail = failed.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(waitForStatusValue(thumbnail, "Saved. Not signed: the signature couldn't be created."))
        try audit(failed)
        failed.terminate()

        let off = launch("signingFails")
        XCTAssertTrue(off.buttons["Take Photo"].appears(timeout: 15))
        off.buttons["Take Photo"].tap()
        let offThumbnail = off.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(waitForStatusValue(offThumbnail, "Saved. Not signed: signing is off in Settings."))
        XCTAssertFalse(off.buttons["Warning. Not Signed"].exists)
        try audit(off)
    }

    /// The failure banner sits on the picture with its one action and Dismiss at the default text
    /// size. At the largest size the camera is in its scrolling layout, on iPhone and iPad alike
    /// (`CameraLayout.arrangement`; `CameraLayoutTests` covers every window shape, the iPhone
    /// sideways included), and the banner sits above the picture at the height it needs, so it
    /// has no height limit to scroll inside (release-1.1-final.md, 3.5): its actions are reached
    /// by scrolling the camera's content.
    @MainActor
    func testFailureBannerOnThePicture() throws {
        for arguments in [[], Self.largestTextSize] {
            let app = launch("captureFails", extraArguments: arguments)
            let shutter = app.buttons["Take Photo"]
            XCTAssertTrue(shutter.appears(timeout: 15))
            shutter.tap()
            let sentence = failureBanner(app, "No Photo Taken", saying: "Try again.")
            XCTAssertTrue(sentence.appears(timeout: 5))
            XCTAssertTrue(app.buttons["Try Again"].exists)
            XCTAssertTrue(app.buttons["Dismiss"].exists)
            if arguments.isEmpty {
                let picture = app.otherElements["Viewfinder"].frame
                XCTAssertTrue(picture.contains(CGPoint(x: sentence.frame.midX, y: sentence.frame.midY)), "the banner isn't on the picture")
                try audit(app)
            } else {
                let viewfinder = app.otherElements["Viewfinder"]
                XCTAssertTrue(viewfinder.identifier.hasPrefix("camera.layout.scrolling."), "not the scrolling layout: \(viewfinder.identifier)")
                let banner = app.descendants(matching: .any).matching(identifier: "failureBanner").firstMatch
                XCTAssertTrue(banner.exists)
                XCTAssertLessThanOrEqual(banner.frame.maxY, viewfinder.frame.minY + 1, "the banner is over the picture, not above it")
                try auditVisibleElements(app)
                // Try Again, then Dismiss, each in reach by scrolling the camera's content.
                for name in ["Try Again", "Dismiss"] {
                    let button = app.buttons[name]
                    var swipes = 0
                    while !button.isHittable && swipes < 6 {
                        let target = button.frame.midY
                        let window = app.windows.firstMatch.frame
                        if target < window.midY { app.scrollViews.firstMatch.swipeDown(velocity: .slow) } else { app.scrollViews.firstMatch.swipeUp(velocity: .slow) }
                        swipes += 1
                    }
                    XCTAssertTrue(button.isHittable, "\(name) can't be reached by scrolling")
                }
            }
            app.buttons["Dismiss"].tap()
            XCTAssertTrue(waitUntilGone(sentence))
            app.terminate()
        }
    }

    // MARK: - Status on the picture (3.1 sideways, 3.11)

    /// Sideways on an iPhone the format status and the pills move onto the picture, with the
    /// backing.
    @MainActor
    func testStatusOnThePictureSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real; the column layout covers it.") }
        let app = launch("noRAW", extraArguments: Self.fastShutterPill)
        XCTAssertTrue(waitForStatusValue(formatStatus(app), Self.processedValue))
        try turnSideways(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        let picture = app.otherElements["Viewfinder"].frame
        for element in [formatStatus(app), app.buttons["Fast Shutter"]] {
            XCTAssertTrue(element.exists)
            XCTAssertTrue(picture.contains(CGPoint(x: element.frame.midX, y: element.frame.midY)), "\(element) isn't on the picture")
        }
        // Text drawn a quarter turn is measured unturned by the audit; those findings are skipped,
        // as in testCameraShellSideways.
        try app.performCompleteAccessibilityAudit { issue in
            guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
            guard let element = issue.currentElement else { return false }
            return issue.auditType == .contrast && element.frame.height > element.frame.width
        }
    }

    /// In the column layout the format status sits on the picture's top leading corner and the
    /// pills on its top trailing corner, both with the backing; right to left too.
    @MainActor
    func testStatusOnThePictureInTheColumn() throws {
        guard isPad else { throw XCTSkip("The column layout is checked on iPad.") }
        for arguments in [[], Self.rightToLeft, Self.statusNightMode] {
            let app = launch("noRAW", extraArguments: Self.fastShutterPill + ["-NopeSimulatedDeviceStatus", "lowBattery"] + arguments)
            let status = formatStatus(app)
            XCTAssertTrue(waitForStatusValue(status, Self.processedValue))
            let pill = app.buttons["Fast Shutter"]
            XCTAssertTrue(pill.appears(timeout: 5))
            let picture = app.otherElements["Viewfinder"].frame
            XCTAssertTrue(picture.contains(CGPoint(x: status.frame.midX, y: status.frame.midY)), "the format status isn't on the picture")
            XCTAssertLessThan(status.frame.minY - picture.minY, picture.height / 4, "the format status isn't at the top")
            XCTAssertLessThan(pill.frame.minY - picture.minY, picture.height / 4, "the pill isn't at the top")
            let leading = arguments == Self.rightToLeft ? status.frame.midX > pill.frame.midX : status.frame.midX < pill.frame.midX
            XCTAssertTrue(leading, "the format status isn't leading and the pill trailing")
            try audit(app)
            app.terminate()
        }
    }

    // MARK: - Before the camera is ready (3.8)

    /// First run in the dark and light appearances: the reworded signing statement, and Continue
    /// full width at the bottom, before the system prompt.
    @MainActor
    func testFirstRunDarkAndLight() throws {
        for appearance in [XCUIDevice.Appearance.dark, .light] {
            useAppearance(appearance)
            let app = launch("allow")
            let statement = element(app, labeled: "You can cryptographically sign each photo, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on.")
            XCTAssertTrue(statement.appears(timeout: 10))
            let next = app.buttons["Continue"]
            let window = app.windows.firstMatch.frame
            XCTAssertGreaterThan(next.frame.minY, window.midY, "Continue isn't at the bottom")
            XCTAssertGreaterThan(next.frame.width, min(window.width - 4 * 24, 480) - 1, "Continue isn't full width")
            try audit(app)
            app.terminate()
        }
    }

    /// First run at the largest text size and right to left.
    @MainActor
    func testFirstRunLargestTextAndRightToLeft() throws {
        let large = launch("allow", extraArguments: Self.largestTextSize)
        XCTAssertTrue(large.buttons["Continue"].appears(timeout: 10))
        try auditVisibleElements(large)
        large.terminate()
        let mirrored = launch("allow", extraArguments: Self.rightToLeft)
        XCTAssertTrue(mirrored.buttons["Continue"].appears(timeout: 10))
        continuePastFirstRun(mirrored)
    }

    /// Camera access declined: Open Settings full width at the bottom, in both appearances, at
    /// the largest text size and right to left; and the no-camera screen.
    @MainActor
    func testDeniedAndUnavailableScreens() throws {
        for appearance in [XCUIDevice.Appearance.dark, .light] {
            useAppearance(appearance)
            let app = launch("denied")
            let open = app.buttons["Open Settings"]
            XCTAssertTrue(open.appears(timeout: 10))
            let window = app.windows.firstMatch.frame
            XCTAssertGreaterThan(open.frame.minY, window.midY, "Open Settings isn't at the bottom")
            XCTAssertGreaterThan(open.frame.width, min(window.width - 4 * 24, 480) - 1, "Open Settings isn't full width")
            XCTAssertTrue(app.buttons["Settings"].exists, "Settings isn't reachable")
            try audit(app)
            app.terminate()
        }
        let large = launch("denied", extraArguments: Self.largestTextSize)
        XCTAssertTrue(large.buttons["Open Settings"].appears(timeout: 10))
        try auditVisibleElements(large)
        large.terminate()
        let mirrored = launch("denied", extraArguments: Self.rightToLeft)
        XCTAssertTrue(mirrored.buttons["Open Settings"].appears(timeout: 10))
        try audit(mirrored)
        mirrored.terminate()
        let none = launch("noCamera")
        XCTAssertTrue(none.staticTexts["No Camera Available"].appears(timeout: 10))
        try audit(none)
    }
}
