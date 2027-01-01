import XCTest

/// UI tests for the picture's space (docs/design/BUILD-SPEC.md, 3.1, "One owner of the picture's
/// space"): nothing the camera draws over the picture lies on anything else, in every
/// arrangement, text size, direction and theme. An element that doesn't fit is removed and
/// comes back when there is room; it is never covered.
///
/// ``OverlapCheck`` compares every button, every element with an identifier and every labeled
/// container in one snapshot of the screen.
final class OverlapUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    override func tearDown() {
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    // MARK: Launches

    /// The launch arguments for right-to-left layout.
    private static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// The largest text size below the accessibility sizes.
    private static let extraLargeText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    /// Another text size, by the end of its category's name.
    private static func textSize(_ size: String) -> [String] {
        ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"]
    }

    /// The largest accessibility text size.
    private static let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// Switches the named overlays on.
    private static func overlays(_ names: [String]) -> [String] {
        names.flatMap { ["-NopeSettings.overlays.\($0)", "YES"] }
    }

    /// Every overlay with false color.
    private static let everyOverlayWithFalseColor = overlays([
        "showsGrid", "showsLevel", "showsFocusPeaking", "showsHistogram", "showsLiveReadout", "showsZebras", "showsFalseColor",
    ])

    /// Every overlay with zebras (false color off, so zebras show).
    private static let everyOverlayWithZebras = overlays([
        "showsGrid", "showsLevel", "showsFocusPeaking", "showsHistogram", "showsLiveReadout", "showsZebras",
    ])

    /// The histogram, the readout and false color.
    private static let someAids = overlays(["showsHistogram", "showsLiveReadout", "showsFalseColor"])

    /// Status that adds pills and warnings: the flash on, a fast shutter and Battery Low.
    private static let busyStatus = [
        "-NopeSettings.flashMode", "on", "-NopeSettings.fastShutter", "freezeMotion", "-NopeSimulatedDeviceStatus", "lowBattery",
    ]

    /// ``busyStatus`` without the fast shutter, for the hint scenarios. The simulated `dimLight`
    /// and `tooClose` cameras send their one reading at start, slower than 1/500 s; with Fast
    /// Shutter's limit in use, full auto sets that reading aside as taken before the limit
    /// applied (`AutoShutter.predatesLimit`), and no later reading comes, so neither hint
    /// shows. Measured on the iPhone 18 Pro Simulator, iOS 27.2: both hints show with the
    /// flash and Battery Low, in portrait and landscape, and neither with Fast Shutter.
    private static let busyStatusForHints = [
        "-NopeSettings.flashMode", "on", "-NopeSimulatedDeviceStatus", "lowBattery",
    ]

    /// Manual controls on.
    private static let manual = ["-NopeSimulatedCamera", "manual", "-NopeSettings.showsManualControls", "YES"]

    /// Whether the tests run on an iPad.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Launches the app turned to an orientation, and waits for the shutter.
    @MainActor
    private func launch(_ arguments: [String], orientation: UIDeviceOrientation = .portrait) -> XCUIApplication {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = orientation
        app.launchArguments = arguments
        app.launchAfterThePreviousRunExits()
        XCUIDevice.shared.orientation = orientation
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
        // The live analysis's first frames, and the turn: until the layout holds still, at most
        // the 2.5 seconds this used to sleep (issue #334).
        waitForStillLayout(app, timeout: .milliseconds(2500))
        return app
    }

    /// Taps the element with this identifier or label, and lets the screen settle.
    @MainActor
    @discardableResult
    private func tap(_ app: XCUIApplication, _ name: String) -> Bool {
        // A button first: a dial's header and slider carry the same name as its readout tile.
        let button = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", name, name)).firstMatch
        let element = button.exists ? button : overlapElement(app, name)
        guard element.appears(timeout: 2) else { return false }
        slideTheReadoutRow(app, to: element)
        if element.isHittable { element.tap() } else { element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        // The screen settles: until the layout holds still, at most 0.8 seconds (issue #334).
        waitForStillLayout(app, timeout: .milliseconds(800))
        return true
    }

    /// Slides the readout row until the element is wholly in sight, when it is one of the row's
    /// readouts and stands past the row's edge: on an iPhone White Balance does, and a tap on the
    /// middle of its frame meets Manual Tools or the picture instead. On an iPhone held sideways the
    /// content is turned in an upright window, so there the row runs down the window.
    @MainActor
    private func slideTheReadoutRow(_ app: XCUIApplication, to element: XCUIElement) {
        let row = app.scrollViews.containing(.button, identifier: "ISO").firstMatch
        let name = element.identifier.isEmpty ? element.label : element.identifier
        guard row.exists, row.buttons[name].firstMatch.exists else { return }
        let rowFrame = row.frame
        let isUpright = rowFrame.height > rowFrame.width
        // The accessibility sizes list the controls below each other, in a view as wide as the window.
        guard min(rowFrame.width, rowFrame.height) < 100 else { return }
        let span = { (frame: CGRect) in isUpright ? (start: frame.minY, end: frame.maxY) : (start: frame.minX, end: frame.maxX) }
        for _ in 0..<6 {
            var (start, end) = span(rowFrame)
            let more = app.buttons["manualRowManualTools"].firstMatch
            if more.exists {
                let place = span(more.frame)
                if place.start + place.end > start + end { end = min(end, place.start) } else { start = max(start, place.end) }
            }
            let (from, to) = span(element.frame)
            guard from < start - 1 || to > end + 1 else { return }
            let reach = (end - start) * 0.6
            let distance = to > end ? max(end - to - 12, -reach) : min(start - from + 12, reach)
            let middle = (start + end) / 2
            let screen = app.asHeld.coordinate(withNormalizedOffset: .zero)
            let point = { (along: CGFloat) in
                screen.withOffset(isUpright ? CGVector(dx: rowFrame.midX, dy: along) : CGVector(dx: along, dy: rowFrame.midY))
            }
            point(middle - distance / 2).press(
                forDuration: 0.05, thenDragTo: point(middle + distance / 2), withVelocity: 300, thenHoldForDuration: 0.3)
            waitForStillLayout(app, timeout: .milliseconds(800))
        }
    }

    /// Opens or closes the White Balance dial and checks that it did: its step buttons come or go.
    @MainActor
    private func setWhiteBalanceDial(_ app: XCUIApplication, open: Bool, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(tap(app, "White Balance"), "\(name): no White Balance", file: file, line: line)
        let step = app.buttons["Increase"].firstMatch
        let isRight = open ? step.appears(timeout: 5) : step.waitForNonExistence(timeout: 5)
        XCTAssertTrue(isRight, "\(name): the White Balance dial didn't \(open ? "open" : "close")", file: file, line: line)
    }

    /// The frame of the element with this identifier or label, or `nil` when there is none.
    @MainActor
    private func frame(_ app: XCUIApplication, _ name: String) -> CGRect? {
        let element = overlapElement(app, name)
        return element.exists ? element.frame : nil
    }

    /// Asserts that two frames don't intersect by more than the check's tolerance.
    private func assertApart(_ first: CGRect?, _ second: CGRect?, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let first, let second else { return }
        let overlap = first.intersection(second)
        let intersects = !overlap.isNull && overlap.width > OverlapCheck.tolerance && overlap.height > OverlapCheck.tolerance
        XCTAssertFalse(intersects, "\(message): \(first) and \(second)", file: file, line: line)
    }

    // MARK: Targeted

    /// The reported case (an iPad Air (5th generation), 2026-12-09): with false color on, the
    /// legend and the format status don't intersect, with RAW and with the Processed marker, in
    /// both directions; the same with Battery Low and the failure banner.
    @MainActor
    func testTheFormatStatusNeverLiesOnTheLegend() {
        for direction in [[], Self.rightToLeft] {
            for (scenario, chip) in [("manual", "FormatStatus.raw"), ("noRAW", "FormatStatus.processedMarker")] {
                let app = launch(["-NopeSimulatedCamera", scenario] + Self.someAids + direction)
                XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5))
                XCTAssertTrue(overlapElement(app, chip).exists, "\(chip) is shown")
                assertApart(frame(app, "falseColorLegend"), frame(app, chip), "\(scenario) \(direction): legend and \(chip)")
            }
            let app = launch(["-NopeSimulatedCamera", "captureFails"] + Self.someAids + Self.busyStatus + direction)
            tap(app, "Take Photo")
            // The failure banner, instead of a fixed two seconds (issue #334).
            _ = app.descendants(matching: .any)["failureBanner"].appears(timeout: 10)
            let legend = frame(app, "falseColorLegend")
            assertApart(legend, frame(app, "warningChip.battery"), "\(direction): legend and Battery Low")
            assertApart(legend, frame(app, "FormatStatus.raw"), "\(direction): legend and RAW with the banner")
            assertNoOverlaps(app, "failure banner \(direction)")
        }
    }

    /// The pills and the readout don't intersect; with Q open in landscape no pill lies under
    /// its panel (and none is left in the accessibility tree there).
    @MainActor
    func testPillsStayClearOfTheReadoutAndOfQ() {
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            let app = launch(["-NopeSimulatedCamera", "aids"] + Self.someAids + ["-NopeSimulatedDeviceStatus", "lowBattery"], orientation: orientation)
            tap(app, "quickMenuButton")
            for item in ["quick.light", "quick.closeUp", "quick.magnifier", "quick.compare"] { tap(app, item) }
            waitForStillLayout(app, timeout: .seconds(1))
            if let panel = frame(app, "quickMenu") {
                let pills = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'statePill.'"))
                for pill in pills.allElementsBoundByIndex where pill.exists {
                    assertApart(panel, pill.frame, "\(orientation.rawValue): pill \(pill.identifier) under Q's panel")
                }
            }
            assertNoOverlaps(app, "Q open with pills \(orientation.rawValue)")
            tap(app, "quickMenuButton")
            waitForStillLayout(app, timeout: .seconds(1))
            assertNoOverlaps(app, "pills \(orientation.rawValue)")
            let readout = frame(app, "liveReadout")
            let pills = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'statePill.'"))
            for pill in pills.allElementsBoundByIndex where pill.exists {
                assertApart(readout, pill.frame, "\(orientation.rawValue): readout and pill \(pill.identifier)")
            }
        }
    }

    /// The aids the overlap tests follow, by identifier.
    private static let aidNames = ["histogram", "liveReadout", "falseColorLegend", "zebraLine"]

    /// The aids on screen now, by identifier.
    @MainActor
    private func shownAids(_ app: XCUIApplication) -> Set<String> {
        Set(Self.aidNames.filter { overlapElement(app, $0).exists })
    }

    /// An aid that doesn't fit is removed, not covered, and comes back when there is room again,
    /// on the iPhone: on the manual camera the White Balance dial and the Timer card take the
    /// room of at least one aid that showed before; each one that left comes back when the card
    /// and the dial close. On the iPhone 18 Pro Simulator (402 points) the readout leaves in
    /// portrait, with every aid and zebras at the default text size. At the largest text size below
    /// the accessibility sizes nothing has to leave there since the dials are lower (#442), so only
    /// the overlaps are checked. On the iPad, sideways at that text size, the readout leaves: below the
    /// histogram it ends lower than the open dial begins (iPad Pro 11-inch Simulator, iOS 27.2). A
    /// 13-inch iPad has room for every aid, and the test checks that none leaves without need. The
    /// 375-point iPhone's own steps are `testAnAidThatDoesNotFitIsRemovedAndComesBack`.
    @MainActor
    func testAnAidLeavesForADialAndACardAndComesBack() {
        let extraLarge = Self.everyOverlayWithFalseColor + Self.extraLargeText
        openAndCloseDialAndCard(extraLarge, "XXXL", needsRoom: isPad)
        if !isPad { openAndCloseDialAndCard(Self.everyOverlayWithZebras, "default size", needsRoom: true) }
    }

    /// Opens the White Balance dial and the Timer card over the aids and closes them again.
    /// Nothing may overlap, and every aid that left must come back.
    ///
    /// - Parameters:
    ///   - aids: The aids and the text size, as launch arguments.
    ///   - name: What a failure calls them.
    ///   - needsRoom: Whether at least one aid must leave.
    @MainActor
    private func openAndCloseDialAndCard(_ aids: [String], _ name: String, needsRoom: Bool) {
        let app = launch(Self.manual + aids + Self.busyStatus, orientation: isPad ? .landscapeLeft : .portrait)
        let before = shownAids(app)
        NSLog("Aids before, %@: %@", name, before.sorted().joined(separator: ", "))
        XCTAssertFalse(before.isEmpty, "\(name): no aid is shown before the dial and the card open")
        setWhiteBalanceDial(app, open: true, name)
        XCTAssertTrue(tap(app, "Timer"), "\(name): no Timer card")
        waitForStillLayout(app, timeout: .seconds(1))
        let squeezed = shownAids(app)
        let removed = before.subtracting(squeezed)
        NSLog(
            "Aids with the dial and the card, %@: %@; removed: %@", name, squeezed.sorted().joined(separator: ", "),
            removed.sorted().joined(separator: ", "))
        if statusBarFrame().map(Self.isBesideThePicture) == true, !app.isOnTheOpenDuoLikeABook {
            // The closed iPhone Duo, with the controls beside the picture: there is room for the dial,
            // the card and every aid (measured on its Simulator, iOS 27.2), so none may leave.
            XCTAssertEqual(removed, [], "\(name): an aid left though the closed iPhone Duo has room")
        } else if isPad, min(app.windows.firstMatch.frame.width, app.windows.firstMatch.frame.height) >= 1000 {
            XCTAssertEqual(removed, [], "\(name): an aid left though the 13-inch iPad has room")
        } else if needsRoom {
            XCTAssertFalse(removed.isEmpty, "\(name): no aid made room for the dial and the card: \(squeezed.sorted())")
        }
        assertNoOverlaps(app, "White Balance dial and Timer card, \(name)")
        XCTAssertTrue(tap(app, "Single"), "\(name): the Timer card didn't close")
        setWhiteBalanceDial(app, open: false, name)
        for aid in removed.sorted() {
            XCTAssertTrue(overlapElement(app, aid).appears(timeout: 5), "\(name): \(aid) didn't come back")
        }
        assertNoOverlaps(app, "dial and card closed, \(name)")
    }

    /// On a 375-point iPhone in portrait with the manual controls on, an aid that doesn't fit is
    /// removed, not covered, and comes back when there is room again. Since the dials are lower
    /// (#442) it takes larger text: the readout alone leaves for the White Balance dial above
    /// the Burst card at the second largest size below the accessibility sizes. With every aid and
    /// false color the legend shows, the readout, which never fits beside it in 359 points, is
    /// removed from the start, and at the third largest size the legend leaves for the same two. It
    /// runs only on a 375-point iPhone (the iPhone 13 mini Simulator; docs/TESTING.md, "The
    /// 375-point overlap checks"), not on CI's devices;
    /// `testAnAidLeavesForADialAndACardAndComesBack` runs everywhere.
    @MainActor
    func testAnAidThatDoesNotFitIsRemovedAndComesBack() throws {
        var app = launch(Self.manual + Self.overlays(["showsLiveReadout"]) + Self.busyStatus + Self.textSize("XXL"))
        try XCTSkipUnless(!isPad && app.windows.firstMatch.frame.width <= 380, "a 375-point iPhone")
        XCTAssertTrue(overlapElement(app, "liveReadout").appears(timeout: 5), "the readout is shown with no dial open")
        XCTAssertTrue(tap(app, "Burst"))
        XCTAssertTrue(overlapElement(app, "liveReadout").appears(timeout: 5), "the readout is shown with the Burst card")
        setWhiteBalanceDial(app, open: true, "readout")
        XCTAssertFalse(overlapElement(app, "liveReadout").exists, "the readout is removed while the dial and the card need the room")
        assertNoOverlaps(app, "White Balance dial and Burst card, readout")
        setWhiteBalanceDial(app, open: false, "readout")
        XCTAssertTrue(overlapElement(app, "liveReadout").appears(timeout: 5), "the readout comes back")
        assertNoOverlaps(app, "dial closed, readout")

        app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus)
        XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5), "the legend is shown")
        XCTAssertFalse(overlapElement(app, "liveReadout").exists, "the readout doesn't fit beside the legend")
        assertNoOverlaps(app, "every aid, false color")
        setWhiteBalanceDial(app, open: true, "false color")
        assertNoOverlaps(app, "White Balance dial, false color")
        setWhiteBalanceDial(app, open: false, "false color")
        XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5), "the legend stays or comes back")

        app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus + Self.textSize("XL"))
        XCTAssertTrue(tap(app, "Burst"))
        XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5), "the legend is shown with the Burst card")
        setWhiteBalanceDial(app, open: true, "false color, Burst card")
        XCTAssertFalse(overlapElement(app, "falseColorLegend").exists, "the legend is removed while the dial and the card need the room")
        assertNoOverlaps(app, "White Balance dial and Burst card, false color")
        setWhiteBalanceDial(app, open: false, "false color, Burst card")
        XCTAssertTrue(overlapElement(app, "falseColorLegend").appears(timeout: 5), "the legend comes back")
    }

    /// The picture beside the bottom stack keeps its taps: while the stack fits it is in no
    /// scroll view (`ScrollingWhenTaller`), and a tap on the picture beside the Quick Start card,
    /// in the stack's row, sets the focus point and shows Lock.
    /// Where the stack is as wide as the picture (an iPhone in portrait, where the stack's
    /// largest width, 480 points, is wider than the picture) there is no picture beside it.
    @MainActor
    func testThePictureBesideTheBottomStackKeepsItsTaps() throws {
        let app = launch(["-NopeSimulatedCamera", "aids", "-NopeSimulatedGuideCard"] + Self.someAids)
        let card = app.descendants(matching: .any)["GuideCard"]
        XCTAssertTrue(card.appears(timeout: 5), "no Quick Start card")
        let picture = app.otherElements["Viewfinder"].frame
        let room = card.frame.minX - picture.minX
        NSLog("Quick Start card %@, picture %@", NSCoder.string(for: card.frame), NSCoder.string(for: picture))
        try XCTSkipIf(room < 44, "no picture beside the bottom stack at this width")
        XCTAssertFalse(app.descendants(matching: .any)["focusLock"].exists, "Lock showed before the tap")
        app.asHeld.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: picture.minX + room / 2, dy: card.frame.midY)).tap()
        XCTAssertTrue(app.descendants(matching: .any)["focusLock"].appears(timeout: 3), "the tap beside the card didn't reach the picture")
    }

    /// Sideways on an iPhone no aid lies on the lens row or the drive strip.
    @MainActor
    func testAidsStayClearOfTheRowsSideways() throws {
        try XCTSkipIf(isPad, "the iPhone turns its content upright")
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            let app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus, orientation: orientation)
            let rows = [frame(app, "driveStrip")] + app.buttons.matching(NSPredicate(format: "label ENDSWITH '×'")).allElementsBoundByIndex.map { $0.frame }
            for aid in ["histogram", "liveReadout", "falseColorLegend", "zebraLine"] {
                for row in rows { assertApart(frame(app, aid), row, "\(orientation.rawValue): \(aid) and the rows") }
            }
            assertNoOverlaps(app, "sideways \(orientation.rawValue)")
        }
    }

    /// Whether a status bar is the closed iPhone Duo's, in the strip beside the picture. SpringBoard
    /// reports that one 223 × 317 points large, not where it is drawn (Simulator, iOS 27.2); a bar at
    /// the top is at most 62 points high.
    private static func isBesideThePicture(_ bar: CGRect) -> Bool { bar.height > 100 }

    /// The system's status bar, or `nil` when XCTest doesn't list it.
    @MainActor
    private func statusBarFrame() -> CGRect? {
        let bar = XCUIApplication(bundleIdentifier: "com.apple.springboard").statusBars.firstMatch
        return bar.exists && !bar.frame.isEmpty ? bar.frame : nil
    }

    /// On every device, at the largest text size below the accessibility sizes, with the White
    /// Balance dial and the Timer card open on the manual camera with every aid: the format status
    /// stays below the status bar, the shutter on screen, and nothing overlaps. The 375-point
    /// iPhone's own run is `testADialAndACardKeepTheShutterOnScreen`.
    @MainActor
    func testADialAndACardAtXXXLKeepTheStatusAndTheShutterOnScreen() throws {
        let app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus + Self.extraLargeText)
        setWhiteBalanceDial(app, open: true, "XXXL")
        XCTAssertTrue(tap(app, "Timer"), "no Timer card")
        waitForStillLayout(app, timeout: .seconds(1))
        let window = app.windows.firstMatch.frame
        let chip = try XCTUnwrap(frame(app, "FormatStatus.raw"))
        let statusBar = statusBarFrame()
        NSLog("Format status %@, status bar %@, window %@", NSCoder.string(for: chip), String(describing: statusBar), NSCoder.string(for: window))
        if !isPad {
            let bar = try XCTUnwrap(statusBar, "the status bar isn't listed")
            if Self.isBesideThePicture(bar) {
                // The closed iPhone Duo: the clock is in the strip with the shutter, beside the picture.
                XCTAssertLessThanOrEqual(chip.maxX, app.buttons["Take Photo"].frame.minX, "the format status is beside the status bar")
            } else {
                XCTAssertGreaterThanOrEqual(chip.minY, bar.maxY - OverlapCheck.tolerance, "the format status is below the status bar")
            }
        }
        XCTAssertGreaterThanOrEqual(chip.minY, window.minY, "the format status is on screen")
        XCTAssertLessThanOrEqual(app.buttons["Take Photo"].frame.maxY, window.maxY, "the shutter is on screen")
        assertNoOverlaps(app, "dial and Timer card at XXXL")
    }

    /// On a 375-point iPhone at the largest text size below the accessibility sizes, with the
    /// White Balance dial and the Timer card open, the format status stays below the status bar
    /// and the shutter on screen. It runs only on a 375-point iPhone (docs/TESTING.md, "The
    /// 375-point overlap checks"); `testADialAndACardAtXXXLKeepTheStatusAndTheShutterOnScreen`
    /// runs everywhere.
    @MainActor
    func testADialAndACardKeepTheShutterOnScreen() throws {
        let app = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus + Self.extraLargeText)
        try XCTSkipUnless(!isPad && app.windows.firstMatch.frame.width <= 380, "a 375-point iPhone")
        setWhiteBalanceDial(app, open: true, "XXXL")
        XCTAssertTrue(tap(app, "Timer"))
        waitForStillLayout(app, timeout: .seconds(1))
        let window = app.windows.firstMatch.frame
        let chip = try XCTUnwrap(frame(app, "FormatStatus.raw"))
        // The status bar of a 4.7-inch iPhone is 20 points tall.
        XCTAssertGreaterThanOrEqual(chip.minY, window.minY + 20 - OverlapCheck.tolerance, "the format status is below the status bar")
        XCTAssertLessThanOrEqual(app.buttons["Take Photo"].frame.maxY, window.maxY, "the shutter is on screen")
        assertNoOverlaps(app, "dial and Timer card at XXXL")
    }

    /// A burst's summary stays while a dial opens and closes under it and the legend leaves for the
    /// dial and comes back. It runs only on a 375-point iPhone (docs/TESTING.md, "The 375-point
    /// overlap checks"). The case it was written for, where the dial made the bottom stack scroll
    /// and rebuilt its views (issue #275), no longer comes up below the accessibility text sizes
    /// since the dials are lower (#442), so the test expects no scrolling: if it returns, this
    /// fails and the summary has to be checked across it again. What clears a summary is
    /// unit-tested (`EndedRunsTests`).
    @MainActor
    func testABurstSummaryStaysWhileADialOpensAndCloses() throws {
        let app = launch(
            Self.manual + Self.everyOverlayWithFalseColor + ["-NopeSimulatedDeviceStatus", "lowBattery"] + Self.extraLargeText)
        try XCTSkipUnless(!isPad && app.windows.firstMatch.frame.width <= 380, "a 375-point iPhone")
        XCTAssertTrue(tap(app, "Burst"))
        // The simulated manual camera reaches a burst's limit at once, so the card says why it ended.
        app.buttons["Take Photo"].press(forDuration: 1.5)
        let isSummary = NSPredicate(format: "label CONTAINS %@", "Burst stopped at 50 photos")
        let summary = app.descendants(matching: .any).matching(isSummary).firstMatch
        XCTAssertTrue(summary.appears(timeout: 15), "the burst ends with a message")
        let scrolling = app.scrollViews.containing(isSummary).firstMatch
        XCTAssertFalse(scrolling.exists, "the stack fits before the dial opens")
        setWhiteBalanceDial(app, open: true, "burst")
        XCTAssertFalse(scrolling.exists, "the stack fits with the dial")
        XCTAssertTrue(summary.exists, "the summary stays while the dial is open")
        assertNoOverlaps(app, "White Balance dial and a burst's summary")
        setWhiteBalanceDial(app, open: false, "burst")
        XCTAssertTrue(summary.exists, "the summary stays")
    }

    // MARK: Matrix

    /// One way the screen is set up for the matrix.
    private struct Configuration {
        let name: String
        let arguments: [String]
        let orientation: UIDeviceOrientation
        /// Whether every step runs, or only the base, a dial, Q and the banner.
        let isFull: Bool
    }

    /// Default portrait, every step.
    @MainActor
    func testMatrixPortrait() {
        runMatrix(Configuration(name: "portrait", arguments: [], orientation: .portrait, isFull: true))
    }

    /// Landscape, every step.
    @MainActor
    func testMatrixLandscapeLeft() {
        runMatrix(Configuration(name: "landscapeLeft", arguments: [], orientation: .landscapeLeft, isFull: true))
    }

    /// The other landscape.
    @MainActor
    func testMatrixLandscapeRight() {
        runMatrix(Configuration(name: "landscapeRight", arguments: [], orientation: .landscapeRight, isFull: false))
    }

    /// Right to left.
    @MainActor
    func testMatrixRightToLeft() {
        runMatrix(Configuration(name: "rightToLeft", arguments: Self.rightToLeft, orientation: .portrait, isFull: false))
    }

    /// The largest text size below the accessibility sizes.
    @MainActor
    func testMatrixExtraLargeText() {
        runMatrix(Configuration(name: "XXXL", arguments: Self.extraLargeText, orientation: .portrait, isFull: false))
    }

    /// The largest accessibility text size (the scrolling layout).
    @MainActor
    func testMatrixLargestText() {
        runMatrix(Configuration(name: "largest", arguments: Self.largestText, orientation: .portrait, isFull: false))
    }

    /// Night Mode.
    @MainActor
    func testMatrixNightMode() {
        runMatrix(Configuration(name: "night", arguments: ["-NopeSettings.isNightModeOn", "YES"], orientation: .portrait, isFull: false))
    }

    /// The White theme.
    @MainActor
    func testMatrixWhiteTheme() {
        runMatrix(Configuration(name: "white", arguments: ["-NopeSettings.appearance", "white"], orientation: .portrait, isFull: false))
    }

    /// The Purple and Yellow theme.
    @MainActor
    func testMatrixPurpleAndYellowTheme() {
        runMatrix(Configuration(
            name: "purpleAndYellow", arguments: ["-NopeSettings.appearance", "purpleAndYellow"], orientation: .portrait, isFull: false))
    }

    /// Checks the screen, and that the Processed marker and the warning chips the launch shows are
    /// there (status and notices are never removed).
    @MainActor
    private func check(_ app: XCUIApplication, _ state: String, expects: [String]) {
        assertNoOverlaps(app, state)
        for name in expects {
            XCTAssertTrue(overlapElement(app, name).exists, "\(state): \(name) is shown")
        }
    }

    /// Walks the camera through the launches and steps of the matrix in one configuration,
    /// checking after each step. A step every configuration has (Q, the ISO dial, the Timer card,
    /// the countdown, clean view, the failure banner) asserts that it ran; a step whose control
    /// may be missing says why where it is conditional.
    @MainActor
    private func runMatrix(_ configuration: Configuration) {
        let name = configuration.name
        let extra = configuration.arguments
        let orientation = configuration.orientation
        let manualLaunches: [(String, [String])] = [
            ("false color", Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus),
            ("zebras", Self.manual + Self.everyOverlayWithZebras + Self.busyStatus),
        ]
        for (launchName, arguments) in configuration.isFull ? manualLaunches : Array(manualLaunches.prefix(1)) {
            let app = launch(arguments + extra, orientation: orientation)
            let expects = ["warningChip.battery"]
            let prefix = "\(name) \(launchName)"
            check(app, "\(prefix) base", expects: expects)
            let dials = configuration.isFull ? ["Exposure", "ISO", "Shutter", "Aperture", "Focus", "White Balance"] : ["ISO"]
            // At accessibility text sizes no dial opens over the picture (`pictureBottomStack()`),
            // so the ISO dial is required at the other sizes only.
            let offersDials = configuration.arguments != Self.largestText
            for dial in dials {
                let button = app.buttons.matching(NSPredicate(format: "label == %@", dial)).firstMatch
                if button.exists { slideTheReadoutRow(app, to: button) }
                if dial == "ISO", offersDials {
                    XCTAssertTrue(button.exists && button.isEnabled && button.isHittable, "\(prefix): no ISO dial to open")
                }
                // The other readouts can be off in the exposure mode the camera starts in, or out
                // of reach at the largest text size, so their dials are checked when they open.
                guard button.exists, button.isEnabled, button.isHittable else {
                    NSLog("Matrix %@: the %@ dial isn't offered", prefix, dial)
                    continue
                }
                button.tap()
                waitForStillLayout(app, timeout: .milliseconds(800))
                check(app, "\(prefix) \(dial) dial", expects: expects)
                if button.exists, button.isHittable { button.tap() }
                waitForStillLayout(app, timeout: .milliseconds(500))
            }
            XCTAssertTrue(tap(app, "quickMenuButton"), "\(prefix): Q didn't open")
            check(app, "\(prefix) Q open", expects: [])
            XCTAssertTrue(tap(app, "quickMenuButton"), "\(prefix): Q didn't close")
            guard configuration.isFull else { continue }
            setWhiteBalanceDial(app, open: true, prefix)
            XCTAssertTrue(tap(app, "Timer"), "\(prefix): no Timer card")
            check(app, "\(prefix) White Balance dial and Timer card", expects: expects)
            setWhiteBalanceDial(app, open: false, prefix)
            // Each mode once from another: a tap on the selected mode opens its sheet.
            XCTAssertTrue(tap(app, "Single"), "\(prefix): no Single")
            for mode in ["Timer", "Burst", "Bracket", "Interval"] {
                XCTAssertTrue(tap(app, mode), "\(prefix): no \(mode)")
                check(app, "\(prefix) \(mode) card", expects: expects)
            }
            XCTAssertTrue(tap(app, "Single"), "\(prefix): no Single")
            XCTAssertTrue(tap(app, "Timer") && tap(app, "Take Photo"), "\(prefix): the countdown didn't start")
            // The countdown runs while Cancel Timer shows, and has ended when it goes (issue #334).
            let cancelTimer = app.buttons["Cancel Timer"]
            XCTAssertTrue(cancelTimer.appears(timeout: 5), "\(prefix): no countdown")
            check(app, "\(prefix) countdown", expects: expects)
            XCTAssertTrue(cancelTimer.waitForNonExistence(timeout: 20), "\(prefix): the countdown didn't end")
            XCTAssertTrue(tap(app, "Single"), "\(prefix): no Single after the countdown")
            XCTAssertTrue(tap(app, "quickMenuButton") && tap(app, "quick.hideControls"), "\(prefix): clean view didn't open")
            waitForStillLayout(app, timeout: .seconds(1))
            check(app, "\(prefix) clean view", expects: [])
        }
        if configuration.isFull {
            // Lock near each corner, with every overlay: on the aids camera, and on the manual
            // camera with its readout row, then with the ISO dial open, then with the Timer card.
            let aids = launch(
                ["-NopeSimulatedCamera", "aids"] + Self.everyOverlayWithFalseColor + Self.busyStatus + extra, orientation: orientation)
            pressLockNearTheCorners(aids, "\(name) aids")
            let manual = launch(Self.manual + Self.everyOverlayWithFalseColor + Self.busyStatus + extra, orientation: orientation)
            pressLockNearTheCorners(manual, "\(name) manual, readout row")
            XCTAssertTrue(tap(manual, "ISO"), "\(name): no ISO dial for Lock")
            pressLockNearTheCorners(manual, "\(name) manual, ISO dial")
            XCTAssertTrue(tap(manual, "ISO"), "\(name): the ISO dial didn't close")
            XCTAssertTrue(tap(manual, "Timer"), "\(name): no Timer card for Lock")
            pressLockNearTheCorners(manual, "\(name) manual, Timer card")
        }
        // The Processed marker (a lens without RAW), with Q.
        let noRAW = launch(["-NopeSimulatedCamera", "noRAW"] + Self.someAids + Self.busyStatus + extra, orientation: orientation)
        check(noRAW, "\(name) noRAW base", expects: ["FormatStatus.processedMarker", "warningChip.battery"])
        XCTAssertTrue(tap(noRAW, "quickMenuButton"), "\(name): Q didn't open without RAW")
        check(noRAW, "\(name) noRAW Q open", expects: [])
        // The failure banner.
        let fails = launch(["-NopeSimulatedCamera", "captureFails"] + Self.someAids + Self.busyStatus + extra, orientation: orientation)
        XCTAssertTrue(tap(fails, "Take Photo"), "\(name): no shutter for the failure banner")
        // The failure banner, instead of a fixed two seconds (issue #334).
        XCTAssertTrue(fails.descendants(matching: .any)["failureBanner"].appears(timeout: 10), "\(name): no failure banner")
        check(fails, "\(name) failure banner", expects: ["warningChip.battery"])
        guard configuration.isFull else { return }
        // Hints and cards of the other scenarios: each launch's own state, checked as it is.
        // Each scenario's hint, waited for instead of a fixed one or two seconds (issue #334): the
        // steady hint in dim light, the close-up hint too close (as DeviceFeedbackUITests finds them).
        let scenarios: [(String, [String], String?)] = [
            ("aids", [], nil), ("dimLight", [], "Hold it steady or use a tripod."), ("tooClose", [], "About Close-Up Focus"),
            ("aids", ["-NopeSimulatedGuideCard"], nil),
        ]
        for (scenario, extraArguments, hint) in scenarios {
            let status = hint == nil ? Self.busyStatus : Self.busyStatusForHints
            let app = launch(["-NopeSimulatedCamera", scenario] + extraArguments + Self.someAids + status + extra, orientation: orientation)
            if let hint {
                let shown = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", hint)).firstMatch
                XCTAssertTrue(shown.appears(timeout: 20), "\(name) \(scenario): the hint didn't show")
                waitForStillLayout(app, timeout: .seconds(1))
            }
            check(app, "\(name) \(scenario) \(extraArguments)", expects: ["warningChip.battery"])
        }
        // The pills, with Q open and closed, Q open while the device turns, and the Exposure dial.
        // The aids camera has no light; the Light pill is checked on the default lenses below.
        let pills = launch(["-NopeSimulatedCamera", "aids"] + Self.someAids + ["-NopeSimulatedDeviceStatus", "lowBattery"] + extra, orientation: orientation)
        XCTAssertTrue(tap(pills, "quickMenuButton"), "\(name): Q didn't open for the pills")
        for item in ["quick.closeUp", "quick.magnifier", "quick.compare"] {
            XCTAssertTrue(tap(pills, item), "\(name): no \(item) tile")
        }
        check(pills, "\(name) pills Q open", expects: [])
        assertClearOfQ(pills, "\(name) pills Q open")
        // Turned with Q open: Q moves to its other place, and what it covered moves clear of it.
        XCUIDevice.shared.orientation = orientation == .portrait ? .landscapeLeft : .portrait
        // The turn: until the layout holds still, at most two seconds (issue #334).
        waitForStillLayout(pills, timeout: .seconds(2))
        check(pills, "\(name) pills Q open, turned", expects: [])
        assertClearOfQ(pills, "\(name) pills Q open, turned")
        XCUIDevice.shared.orientation = orientation
        waitForStillLayout(pills, timeout: .seconds(2))
        assertClearOfQ(pills, "\(name) pills Q open, turned back")
        XCTAssertTrue(tap(pills, "quickMenuButton"), "\(name): Q didn't close for the pills")
        check(pills, "\(name) pills", expects: ["warningChip.battery"])
        XCTAssertTrue(tap(pills, "quickMenuButton") && tap(pills, "quick.exposure"), "\(name): no Exposure dial from Q")
        check(pills, "\(name) Exposure dial", expects: ["warningChip.battery"])
        // The Light pill, on the default lenses, whose wide lens has a light (the `captureFails`
        // scenario only because it starts with access allowed; no photo is taken).
        let light = launch(["-NopeSimulatedCamera", "captureFails"] + Self.someAids + ["-NopeSimulatedDeviceStatus", "lowBattery"] + extra, orientation: orientation)
        XCTAssertTrue(tap(light, "quickMenuButton"), "\(name): Q didn't open for the Light pill")
        XCTAssertTrue(tap(light, "quick.light"), "\(name): no quick.light tile")
        XCTAssertTrue(overlapElement(light, "statePill.light").appears(timeout: 3), "\(name): no Light pill")
        check(light, "\(name) Light pill Q open", expects: [])
        assertClearOfQ(light, "\(name) Light pill Q open")
        XCTAssertTrue(tap(light, "quickMenuButton"), "\(name): Q didn't close for the Light pill")
        check(light, "\(name) Light pill", expects: ["statePill.light"])
    }

    /// Asserts that Q's panel is open and that no pill or aid lies under it.
    @MainActor
    private func assertClearOfQ(_ app: XCUIApplication, _ state: String) {
        guard let panel = frame(app, "quickMenu") else {
            XCTFail("\(state): Q's panel isn't open")
            return
        }
        let pills = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'statePill.'"))
        for pill in pills.allElementsBoundByIndex where pill.exists {
            assertApart(panel, pill.frame, "\(state): pill \(pill.identifier) under Q's panel")
        }
        for aid in Self.aidNames {
            assertApart(panel, frame(app, aid), "\(state): \(aid) under Q's panel")
        }
    }

    /// Presses the picture near its four corners, clear of what lies over it, and checks that Lock
    /// shows and nothing overlaps after each press. Each press goes to the free point nearest its
    /// corner: at least 12 points from every unit over the picture, measured on screen, and 30
    /// points inside the picture's edges. A press on a chip, the legend or the readout is that
    /// element's own (a press at (0.1, 0.1) opened the Battery Low chip's note on the iPad Air
    /// 11-inch (M4) Simulator, iOS 27.2), and with an iPhone sideways the units lie along the
    /// picture's sides, not its top and bottom.
    @MainActor
    private func pressLockNearTheCorners(_ app: XCUIApplication, _ state: String) {
        let viewfinder = app.otherElements["Viewfinder"]
        guard viewfinder.exists else {
            XCTFail("\(state): no viewfinder")
            return
        }
        let picture = viewfinder.frame
        let corners = [
            CGPoint(x: picture.minX, y: picture.minY), CGPoint(x: picture.maxX, y: picture.minY),
            CGPoint(x: picture.minX, y: picture.maxY), CGPoint(x: picture.maxX, y: picture.maxY),
        ]
        // A press locks at its point and Lock stays, so Lock is unlocked before each press and
        // must read Unlock after it: a press that landed on something else wouldn't lock. On the
        // iPad Simulator a 1.2-second press arrives as a tap and a 2-second one locks
        // (docs/TESTING.md, issue #146), as in testTapToFocusLocksWithTheButtonAndUnlocksWithThePill.
        let lock = app.descendants(matching: .any)["focusLock"]
        for corner in corners {
            if lock.exists, lock.label == "Unlock Focus and Exposure" {
                lock.tap()
                waitUntil(timeout: .seconds(2)) { !lock.exists || lock.label != "Unlock Focus and Exposure" }
            }
            // Read before each press, not once for all four: while Lock shows, the picture's aids
            // have less room and the false color legend can be hidden; it comes back when Lock
            // goes, over picture that was free before.
            guard let free = freePicturePoints(app, picture: picture, state) else { return }
            // Not on Lock itself, which lingers after the unlock: a press there would lock
            // without reaching the picture.
            let lockArea = lock.exists ? lock.frame.insetBy(dx: -12, dy: -12) : .null
            let candidates = free.filter { !lockArea.contains($0) }
            guard let point = candidates.min(by: { hypot($0.x - corner.x, $0.y - corner.y) < hypot($1.x - corner.x, $1.y - corner.y) }) else {
                XCTFail("\(state): no free picture to press")
                return
            }
            app.asHeld.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).press(forDuration: isPad ? 2 : 1.2)
            // Lock reads Unlock once the press has locked, instead of a fixed 0.8 seconds (issue
            // #334); the assertions below say what was missing if it never does.
            waitUntil(timeout: .seconds(3)) { lock.exists && lock.label == "Unlock Focus and Exposure" }
            XCTAssertTrue(lock.exists, "\(state): Lock at \(point), near \(corner), didn't show")
            XCTAssertEqual(lock.label, "Unlock Focus and Exposure", "\(state): the press at \(point), near \(corner), didn't lock")
            check(app, "\(state) Lock near \(corner)", expects: ["warningChip.battery"])
        }
    }

    /// The points of the picture, 4 points apart and 30 in from its sides, that nothing drawn
    /// over it covers now.
    ///
    /// - Parameters:
    ///   - app: The app, on its camera.
    ///   - picture: The viewfinder's frame.
    ///   - state: The state's name, for the log and a failure's message.
    /// - Returns: The points, or `nil` when the screen can't be read, which fails the test.
    @MainActor
    private func freePicturePoints(_ app: XCUIApplication, picture: CGRect, _ state: String) -> [CGPoint]? {
        guard let units = try? OverlapCheck.overlayFrames(app).units else {
            XCTFail("\(state): the screen couldn't be read")
            return nil
        }
        // Lock itself moves with each press; a unit as large as half the picture is the layer
        // that holds the others, not something drawn over the picture.
        var blocked = units.filter {
            $0.identifier != "focusLock" && $0.frame.intersects(picture)
                && $0.frame.width * $0.frame.height < picture.width * picture.height / 2
        }.map { $0.frame.insetBy(dx: -12, dy: -12) }
        // Where the lens row and drive strip overlay the picture (a 667-point-high iPhone SE),
        // they lie on a solid backing across the picture's width that has no element of its
        // own: a press between two lenses landed on it and didn't reach the picture (iPhone SE
        // (3rd generation) Simulator, iOS 27.2). The camera keeps that part clear as well
        // (`rowsOverPicture`).
        let bands = ["ManualControlsButton", "driveStrip"].map { app.descendants(matching: .any)[$0] }
            .filter(\.exists).map(\.frame).filter { $0.intersects(picture) }
        if let bandsTop = bands.map(\.minY).min() {
            blocked.append(CGRect(x: picture.minX, y: bandsTop, width: picture.width, height: picture.maxY - bandsTop).insetBy(dx: -12, dy: -12))
        }
        let inset: CGFloat = 30
        let step: CGFloat = 4
        var free: [CGPoint] = []
        var y = picture.minY + inset
        while y <= picture.maxY - inset {
            var x = picture.minX + inset
            while x <= picture.maxX - inset {
                let point = CGPoint(x: x, y: y)
                if !blocked.contains(where: { $0.contains(point) }) { free.append(point) }
                x += step
            }
            y += step
        }
        let legend = units.first { $0.identifier == "falseColorLegend" }.map { NSCoder.string(for: $0.frame) } ?? "hidden"
        NSLog("Lock %@: picture %@, %d units over it, %d free points, legend %@", state, NSCoder.string(for: picture), blocked.count, free.count, legend)
        return free
    }
}
