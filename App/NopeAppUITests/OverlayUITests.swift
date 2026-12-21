import XCTest

/// UI tests for the viewfinder overlays (issues #40, #47, #51 and #52) against the simulated
/// backend: the grid and level from Q, the quick menu, the histogram and live readout with
/// the manual controls, their switches in Settings and Manual Tools, and accessibility audits of
/// each state at the default and largest text sizes and right-to-left.
final class OverlayUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    /// The launch arguments for the largest accessibility text size.
    private static let largestTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// The launch arguments for right-to-left layout.
    private static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// Manual controls on, and every live aid on.
    private static let liveAidsOn = [
        "-NopeSettings.showsManualControls", "YES", "-NopeSettings.overlays.showsHistogram", "YES",
        "-NopeSettings.overlays.showsLiveReadout", "YES", "-NopeSettings.overlays.showsFocusPeaking", "YES",
    ]

    /// Launches the app with a simulated camera scenario and a tilted simulated level.
    @MainActor
    private func launch(_ scenario: String = "manual", _ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedCamera", scenario, "-NopeSimulatedGravity", "tilted"] + arguments
        app.launchAfterThePreviousRunExits()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        return app
    }

    /// Runs the accessibility audit. A finding on an element that isn't wholly in the window (a
    /// row below the fold, measured at its clipped edge) is skipped, as in `NopeAppUITests`.
    @MainActor
    private func audit(
        _ app: XCUIApplication, checksDynamicType: Bool = true, checksContrast: Bool = true, visibleBottom: CGFloat? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "Animations finish")], timeout: 2)
        // The text below the fold before the audit: the audit scrolls such text into view itself
        // and measures it while the scroll view moves (on iPad at the largest size it reported a
        // manual control row, 1,324 points down, as low contrast at the place it scrolled it
        // to), and afterwards its frame reads as inside the window.
        let windowBeforeAudit = app.windows.firstMatch.frame
        let belowTheFold = Set(
            app.staticTexts.allElementsBoundByIndex.filter { !windowBeforeAudit.contains($0.frame) }.map(\.label))
        var issues: [XCUIAccessibilityAuditIssue] = []
        try app.performCompleteAccessibilityAudit { issue in
            issues.append(issue)
            return true
        }
        let window = app.windows.firstMatch.frame
        // A form row scrolled under the navigation bar is measured against the bar.
        let navigationBar = app.navigationBars.firstMatch
        let barBottom = navigationBar.exists ? navigationBar.frame.maxY : 0
        for issue in issues {
            if !checksDynamicType && issue.auditType == .dynamicType { continue }
            if !checksContrast && issue.auditType == .contrast { continue }
            // A finding the audit can't attach to any element can't be placed on screen; after a
            // scroll at the largest text size the audit reports such Dynamic Type findings for
            // rows it pushed past the edge. Findings on real elements still fail.
            if issue.element == nil && [.contrast, .textClipped, .dynamicType].contains(issue.auditType) { continue }
            // Text of the camera screen cut by the edge of the Settings popover on iPad.
            if NopeAppUITests.isTextCutByAPopover(issue, in: app) { continue }
            let element = issue.currentElement
            if let element, !window.contains(element.frame) { continue }
            if let element, belowTheFold.contains(element.label) { continue }
            if issue.auditType == .contrast, let element, element.frame.minY < barBottom { continue }
            // In the scrolling layout the shutter row is pinned over the bottom of the scroll
            // view; an element partly under it is measured against the shutter row.
            if let visibleBottom, let element, element.frame.maxY > visibleBottom { continue }
            if isMeasuredGridStyleFinding(issue) || isMeasuredKeepReadoutFinding(issue) { continue }
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }

    /// Whether an issue is the audit's "Dynamic Type font sizes are partially unsupported"
    /// finding on the Grid Style text (`settings.overlays.gridStyle`) in
    /// `testOverlaySettingsAtTheLargestTextSize`, an exception the owner approved after the
    /// third code review of 1.0.0 (S5; docs/TESTING.md). The inline picker's label is the
    /// section's title, and the audit reports it at the largest text size on the iPhone 18 Pro
    /// Simulator, while `testGridStyleTextGrowsAtEveryTextSize` measures it growing at every
    /// size, from 52 points high at Large to 93.3 at the largest (iOS 27.2, 2026-11-19). Only
    /// this type, on this text, in this test; every other finding still fails.
    @MainActor
    private func isMeasuredGridStyleFinding(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard name.contains("testOverlaySettingsAtTheLargestTextSize"), issue.auditType == .dynamicType,
            let element = issue.currentElement
        else { return false }
        return element.identifier == "settings.overlays.gridStyle" && element.label == "Grid Style"
    }

    /// The Keep Readout in Clean View row's two texts, measured growing at every text size by
    /// `testKeepReadoutTextGrowsAtEveryTextSize`.
    private static let keepReadoutTexts = [
        "Keep Readout in Clean View", "Keeps the readout on screen when the other controls are hidden.",
    ]

    /// Whether an issue is a Dynamic Type finding ("unsupported" or "partially unsupported") on
    /// the Keep Readout in Clean View row's title or explanation in
    /// `testOverlaySettingsAtTheLargestTextSize`. On the iPad Air 11-inch (M4) Simulator (iOS
    /// 27.2, 2026-12-09) the audit reported it after the two swipes once the Live Aids section
    /// grew by the zebra and false color rows (issue #207); at the commit before them the audit
    /// already reported it on the explanation, then below the window, where the finding is
    /// skipped. `testKeepReadoutTextGrowsAtEveryTextSize` measures both texts growing at every
    /// size, from 20.5 and 34 points high at Large to 125.5 and 157 at the largest, so the finding
    /// is taken to be a false one, as for Grid Style (docs/TESTING.md). Only this type, on these
    /// two texts, in this test; every other finding still fails.
    @MainActor
    private func isMeasuredKeepReadoutFinding(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard name.contains("testOverlaySettingsAtTheLargestTextSize"), issue.auditType == .dynamicType,
            let element = issue.currentElement
        else { return false }
        return element.elementType == .staticText && Self.keepReadoutTexts.contains(element.label)
    }

    /// Q, the quick menu that replaced the quick-controls tray (docs/design/BUILD-SPEC.md, 3.6).
    @MainActor
    private func quickMenuButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'quickMenuButton' OR label == 'Quick Menu'")).firstMatch
    }

    /// Opens Q.
    @MainActor
    private func openTray(_ app: XCUIApplication) {
        let quick = quickMenuButton(app)
        XCTAssertTrue(quick.appears(timeout: 10))
        quick.tap()
    }

    /// Opens Settings: from its button in the iPad's column, otherwise from Q.
    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        let settings = app.buttons["Settings"]
        if !settings.exists {
            openTray(app)
            // At the largest text sizes Settings is the last row of Q's list, created only as
            // it scrolls into view.
            var swipes = 0
            while !(settings.exists && settings.isHittable) && swipes < 8 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(settings.exists)
        }
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
    }

    @MainActor
    func testGridAndLevelFromTheQuickControls() throws {
        let app = launch()
        XCTAssertFalse(app.otherElements["Level"].exists)
        openTray(app)
        let level = app.buttons["Level"]
        XCTAssertTrue(level.appears(timeout: 5))
        XCTAssertFalse(level.isSelected)
        level.tap()
        XCTAssertTrue(level.isSelected)
        let levelOverlay = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Level' AND value CONTAINS 'clockwise'")).firstMatch
        XCTAssertTrue(levelOverlay.appears(timeout: 5))
        XCTAssertEqual(levelOverlay.value as? String, "Tilted 5° clockwise")

        let grid = app.buttons["Grid"]
        grid.tap()
        // The golden grids were removed (issue #76); 4 × 4 is a menu choice like them.
        let fourByFour = app.buttons["4 × 4"]
        XCTAssertTrue(fourByFour.appears(timeout: 5))
        fourByFour.tap()
        // Q stays open after a menu choice; Q itself is audited with every tile in
        // QuickMenuUITests.
        let hide = app.buttons["Hide Controls"]
        XCTAssertTrue(hide.appears(timeout: 5))
        XCTAssertEqual(grid.value as? String, "4 × 4")
        for _ in 0..<3 where hide.exists {
            quickMenuButton(app).tap()
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "Q closes")], timeout: 1)
        }
        XCTAssertFalse(hide.exists)
        try audit(app)
        app.terminate()

        // Both stay on for the next launch and show in clean view; the tray shows them as on.
        let again = launch("manual", ["-NopeSimulatedViewfinder", "white", "-NopeSettings.overlays.showsGrid", "YES", "-NopeSettings.overlays.showsLevel", "YES"])
        XCTAssertTrue(again.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'clockwise'")).firstMatch.appears(timeout: 5))
        try audit(again)
    }

    @MainActor
    func testGridOnlyAndLevelOnly() throws {
        let grid = launch("manual", ["-NopeSettings.overlays.showsGrid", "YES"])
        try audit(grid)
        grid.terminate()
        let level = launch("manual", ["-NopeSettings.overlays.showsLevel", "YES"])
        XCTAssertTrue(level.otherElements["Level"].appears(timeout: 5))
        try audit(level)
    }

    @MainActor
    func testFlatLevelSaysItPointsDown() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedCamera", "manual", "-NopeSimulatedGravity", "flat", "-NopeSettings.overlays.showsLevel", "YES"]
        app.launchAfterThePreviousRunExits()
        let level = app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'Pointing straight down'")).firstMatch
        XCTAssertTrue(level.appears(timeout: 20))
    }

    @MainActor
    func testHistogramAndReadoutShowWithTheManualControls() throws {
        let app = launch("manual", Self.liveAidsOn)
        let histogram = app.otherElements["Histogram"]
        XCTAssertTrue(histogram.appears(timeout: 10))
        XCTAssertEqual(histogram.value as? String, "Highlights and shadows clipped")
        let readout = app.otherElements["Live Camera Readout"]
        XCTAssertTrue(readout.appears(timeout: 5))
        // One VoiceOver item that speaks every line (owner's decision of 2026-12-21, issue #259).
        XCTAssertTrue((readout.value as? String)?.contains("1/120 · ISO 100 · f/1.8 · Auto") == true)
        XCTAssertFalse(app.staticTexts["1/120 · ISO 100 · f/1.8 · Auto"].exists, "the lines aren't elements of their own")
        try audit(app)

        // Clean view hides both; the guides and peaking would stay.
        openTray(app)
        app.buttons["Hide Controls"].tap()
        XCTAssertFalse(histogram.appears(timeout: 2))
        XCTAssertFalse(app.otherElements["Live Camera Readout"].exists)
    }

    /// The readout pinned from Q stays in clean view (issue #52).
    @MainActor
    func testPinnedReadoutStaysInCleanView() throws {
        let app = launch("manual", ["-NopeSettings.overlays.showsLiveReadout", "YES"])
        let readout = app.otherElements["Live Camera Readout"]
        XCTAssertTrue(readout.appears(timeout: 10))
        openTray(app)
        let menu = app.buttons["Readout"]
        XCTAssertTrue(menu.appears(timeout: 5))
        menu.tap()
        let pin = app.buttons["Keep Readout in Clean View"]
        XCTAssertTrue(pin.appears(timeout: 5))
        pin.tap()
        let hide = app.buttons["Hide Controls"]
        XCTAssertTrue(hide.appears(timeout: 5))
        hide.tap()
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 5))
        // Waited for, not read at once (issue #158): clean view lays the camera out again, and
        // the new copy of the overlays shows the readout only once its first reading arrives,
        // which can be after Show Controls appears.
        XCTAssertTrue(readout.appears(timeout: 10), "the pinned readout stays in clean view")
        try audit(app)
        app.terminate()

        // Starting in clean view: the readout shows only when pinned. (UI test launches start
        // from empty settings, so each launch sets the switches it needs.)
        let unpinned = launch("manual", ["-NopeSettings.overlays.showsLiveReadout", "YES", "-NopeSettings.startsInCleanView", "YES"])
        XCTAssertTrue(unpinned.buttons["Show Controls"].appears(timeout: 10))
        XCTAssertFalse(unpinned.otherElements["Live Camera Readout"].appears(timeout: 3))
        unpinned.terminate()
        let pinned = launch("manual", [
            "-NopeSettings.overlays.showsLiveReadout", "YES", "-NopeSettings.overlays.pinsLiveReadout", "YES",
            "-NopeSettings.startsInCleanView", "YES",
        ])
        XCTAssertTrue(pinned.otherElements["Live Camera Readout"].appears(timeout: 10))
    }

    @MainActor
    func testHistogramIsNeverShownInFullAuto() throws {
        let app = launch("manual", ["-NopeSettings.overlays.showsHistogram", "YES", "-NopeSettings.overlays.showsLiveReadout", "YES"])
        XCTAssertTrue(app.otherElements["Live Camera Readout"].appears(timeout: 10))
        XCTAssertFalse(app.otherElements["Histogram"].exists)
    }

    @MainActor
    func testLiveAidsAtTheLargestTextSizeAndRightToLeft() throws {
        let large = launch("manual", Self.liveAidsOn + Self.largestTextSize)
        XCTAssertTrue(large.otherElements["Histogram"].appears(timeout: 10))
        XCTAssertTrue(large.otherElements["Live Camera Readout"].exists)
        try audit(large, visibleBottom: large.scrollViews.firstMatch.frame.maxY)
        large.terminate()

        let mirrored = launch("manual", Self.liveAidsOn + Self.rightToLeft)
        XCTAssertTrue(mirrored.otherElements["Histogram"].appears(timeout: 10))
        try audit(mirrored)
    }

    @MainActor
    func testOverlaySettingsAndManualTools() throws {
        let app = launch("manual", ["-NopeSettings.showsManualControls", "YES", "-NopeSettings.overlays.showsLiveReadout", "YES"])
        // Short drags inside the popover, not full swipes: on iPad a swipe flung the lazy list
        // past the row, which the list then removed, so the row was never found (docs/TESTING.md,
        // "Findings on an element that is gone").
        openOverlaySettings(app)
        // Dynamic Type is audited at the largest size (testOverlaySettingsAtTheLargestTextSize):
        // at the default size the iOS 27.2 Simulator reports form rows as "partially
        // unsupported", as for the other settings screens (NopeAppUITests). iPad: Settings is a
        // popover, whose rows the audit reports as low contrast against its material, an open
        // finding (docs/TESTING.md); contrast is checked on iPhone.
        try audit(app, checksDynamicType: false, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)

        // A switch row toggles from its switch, at the trailing end.
        let gridSwitch = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Grid'")).firstMatch
        gridSwitch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(gridSwitch.value as? String, "1")

        // A grid style; the golden grids and Turn Spiral were removed (issue #76).
        let fourByFour = app.buttons["4 × 4"].firstMatch
        let popover = app.popovers.firstMatch
        let page: XCUIElement = popover.exists ? popover : app
        var styleSwipes = 0
        while !(fourByFour.exists && fourByFour.isHittable && page.frame.contains(fourByFour.frame)) && styleSwipes < 12 {
            scrollUp(page)
            styleSwipes += 1
        }
        fourByFour.tap()
        XCTAssertTrue(fourByFour.isSelected)
        XCTAssertFalse(app.buttons["Golden Spiral"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Turn Spiral'")).firstMatch.exists)
        try audit(app, checksDynamicType: false, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)

        // Manual Tools has the live aid switches too.
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        app.buttons["Done"].firstMatch.tap()
        app.buttons["manualRowManualTools"].tap()
        XCTAssertTrue(app.navigationBars["Manual Tools"].waitForExistence(timeout: 10))
        // The form loads rows as they scroll in; the live aids are its last section.
        for name in ["Focus Peaking", "Histogram", "Live Camera Readout", "Keep Readout in Clean View"] {
            let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            var proSwipes = 0
            while !(toggle.exists && toggle.isHittable) && proSwipes < 8 {
                app.swipeUp()
                proSwipes += 1
            }
            XCTAssertTrue(toggle.exists, name)
        }
    }

    /// Opens Settings › Viewfinder Overlays, scrolling Settings itself: on iPad it is a popover,
    /// which a swipe outside it would close.
    @MainActor
    private func openOverlaySettings(_ app: XCUIApplication) {
        openSettings(app)
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Viewfinder Overlays'")).firstMatch
        let popover = app.popovers.firstMatch
        let list: XCUIElement = popover.appears(timeout: 2) ? popover : app
        // Inside the popover's frame: below it, a row of the lazy list still reads as hittable.
        var swipes = 0
        while !(row.exists && row.isHittable && list.frame.contains(row.frame)) && swipes < 80 {
            scrollUp(list)
            swipes += 1
        }
        row.tap()
        XCTAssertTrue(app.navigationBars["Viewfinder Overlays"].appears(timeout: 5))
    }

    /// Scrolls a list up by about a third of its height: a swipe can pass a row of a lazy list
    /// in the iPad's popover, which then removes it. The drag is slow and held at its end, so the
    /// list doesn't coast on past the row.
    @MainActor
    private func scrollUp(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            .press(
                forDuration: 0.05, thenDragTo: element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
                withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// Scrolls a list until every one of the texts lies wholly in it, below the navigation bar.
    ///
    /// While none of the texts is there yet, the list moves by ``scrollUp(_:)``. Once one is,
    /// a slow drag that ends held moves the middle of the texts to the middle of the list's
    /// visible part, so the row can't be stepped over; the search stops when a drag no longer
    /// moves them. The texts are placed by their frames: a text inside a switch row, which is one
    /// accessibility element (issue #261), is never hittable by itself, so a search that waited
    /// for `isHittable` ran to the list's end every time, and at the largest text size the list
    /// had removed the row by then.
    ///
    /// - Parameters:
    ///   - page: The popover, or the app when Settings is a sheet.
    ///   - app: The app.
    ///   - texts: The texts to bring into view together.
    /// - Returns: Whether every text is wholly in view.
    @MainActor
    private func scroll(_ page: XCUIElement, of app: XCUIApplication, untilInView texts: [XCUIElement]) -> Bool {
        var last: CGRect?
        for _ in 0..<24 {
            // The page below its navigation bar, which the popover's list runs under.
            let pageFrame = page.frame
            let barBottom = (try? app.navigationBars.firstMatch.snapshot())?.frame.maxY ?? pageFrame.minY
            let top = min(max(pageFrame.minY, barBottom), pageFrame.maxY)
            let visible = CGRect(x: pageFrame.minX, y: top, width: pageFrame.width, height: pageFrame.maxY - top)
            let frames = texts.filter(\.exists).map(\.frame)
            if frames.count == texts.count, frames.allSatisfy({ visible.contains($0) }) { return true }
            guard let first = frames.first else {
                scrollUp(page)
                continue
            }
            let together = frames.dropFirst().reduce(first) { $0.union($1) }
            // The same place as after the last drag: the list is at its end, or the texts don't fit.
            if together == last { return false }
            last = together
            let shift = max(-0.35, min(0.35, (visible.midY - together.midY) / pageFrame.height))
            page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(
                    forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5 + shift)),
                    withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        return false
    }

    /// The "Grid Style" text grows at every text size, the measurement behind the audit's
    /// Dynamic Type finding on it (third review of 1.0.0, S5; docs/TESTING.md): its height at
    /// each size from Large to the largest, attached to the result, each taller than the last.
    @MainActor
    func testGridStyleTextGrowsAtEveryTextSize() throws {
        let categories = [
            "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL",
            "AccessibilityXXXL",
        ]
        var previous: CGFloat?
        var measured: [String] = []
        for category in categories {
            // Opened at launch on the page, scrolled to Grid Style (issue #157): the page is opened
            // by tapping in the other tests of this file.
            let app = launch("manual", [
                "-NopeSettings.overlays.showsGrid", "YES", "-NopeSettings.overlays.gridStyle", "fourByFour",
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category,
            ] + NopeAppUITests.settingsPageArguments("settings.overlays", row: "settings.overlays.gridStyle"))
            XCTAssertTrue(app.navigationBars["Viewfinder Overlays"].appears(timeout: 20), category)
            let title = app.staticTexts["Grid Style"]
            let popover = app.popovers.firstMatch
            let page: XCUIElement = popover.exists ? popover : app
            var swipes = 0
            while !(title.exists && title.isHittable && page.frame.contains(title.frame)) && swipes < 12 {
                scrollUp(page)
                swipes += 1
            }
            XCTAssertTrue(title.exists, category)
            let frame = title.frame
            measured.append("\(category): \(frame.width) × \(frame.height)")
            if let previous { XCTAssertGreaterThan(frame.height, previous, "Grid Style isn't taller at \(category)") }
            previous = frame.height
            if category == categories.last {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Grid Style at the largest text size"
                shot.lifetime = .keepAlways
                add(shot)
            }
            app.terminate()
        }
        let attachment = XCTAttachment(string: measured.joined(separator: "\n"))
        attachment.name = "Grid Style heights"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The Keep Readout in Clean View row's title and explanation grow at every text size, the
    /// measurement behind `isMeasuredKeepReadoutFinding`: their heights at each size from Large
    /// to the largest, attached to the result, each taller than the last.
    @MainActor
    func testKeepReadoutTextGrowsAtEveryTextSize() throws {
        let categories = [
            "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL",
            "AccessibilityXXXL",
        ]
        var previous: [String: CGFloat] = [:]
        var measured: [String] = []
        for category in categories {
            // Opened at launch on the page, scrolled to the row (issue #157).
            let app = launch("manual", [
                "-NopeSettings.overlays.showsLiveReadout", "YES",
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category,
            ] + NopeAppUITests.settingsPageArguments("settings.overlays", row: "settings.overlays.keepReadout"))
            XCTAssertTrue(app.navigationBars["Viewfinder Overlays"].appears(timeout: 20), category)
            let texts = Self.keepReadoutTexts.map { app.staticTexts[$0] }
            let popover = app.popovers.firstMatch
            let page: XCUIElement = popover.exists ? popover : app
            // In view by their frames, not by `isHittable` (docs/TESTING.md, "UI test repairs from
            // the 1.1.0 Mac proof"): the row is one switch element, and a text inside it isn't
            // hittable by itself.
            XCTAssertTrue(scroll(page, of: app, untilInView: texts), "the row's texts aren't in view at \(category)")
            for (label, text) in zip(Self.keepReadoutTexts, texts) {
                XCTAssertTrue(text.exists, "\(label) at \(category)")
                let frame = text.frame
                measured.append("\(category), \(label): \(frame.width) × \(frame.height)")
                if let height = previous[label] {
                    XCTAssertGreaterThan(frame.height, height, "\(label) isn't taller at \(category)")
                }
                previous[label] = frame.height
            }
            if category == categories.last {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Keep Readout in Clean View at the largest text size"
                shot.lifetime = .keepAlways
                add(shot)
            }
            app.terminate()
        }
        let attachment = XCTAttachment(string: measured.joined(separator: "\n"))
        attachment.name = "Keep Readout in Clean View heights"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testOverlaySettingsAtTheLargestTextSize() throws {
        // The readout on, so its Keep Readout in Clean View switch is audited too.
        let app = launch("manual", Self.largestTextSize + [
            "-NopeSettings.overlays.showsGrid", "YES", "-NopeSettings.overlays.gridStyle", "fourByFour",
            "-NopeSettings.overlays.showsLiveReadout", "YES",
        ])
        openOverlaySettings(app)
        // iPad: Settings is a popover, whose section headers the audit reports as low contrast
        // against its material, an open finding (docs/TESTING.md); contrast is checked on iPhone.
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        try audit(app, checksContrast: !isPad)
        app.swipeUp()
        app.swipeUp()
        try audit(app, checksContrast: !isPad)
    }
}
