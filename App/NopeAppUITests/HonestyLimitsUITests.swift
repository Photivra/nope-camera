import XCTest

/// UI tests for the Honesty entries of group K (docs/plans/1.1.0.md, 3.14, 3.55 and 3.73;
/// docs/design/release-1.1.md, sections 12, 34 and 47): No AI Image Processing and the entries on
/// the RAW preview, sharing, what the app leaves and the Lock Screen camera in What the App Never
/// Does; the App Store's totals beside Share with App Developers; the three limits after This
/// Build and the Source; Settings search finds the page by their words. Audited at the default and
/// the largest text size, right to left and in Night Mode.
extension NopeAppUITests {
    /// The identifiers of the entries in What the App Never Does, in the screen's order.
    static let honestyNeverEntries = [
        "honesty.noAI", "honesty.dngPreview", "honesty.sharing", "honesty.leftBehind", "honesty.lockScreenCopy",
        "honesty.lightMeter",
    ]

    /// The identifiers of the three limits, in the screen's order, after This Build and the Source.
    static let honestyLimitEntries = ["honesty.copiesOutside", "honesty.backups", "honesty.updates"]

    /// Opens Settings › Honesty.
    @MainActor
    func openHonesty(_ app: XCUIApplication) {
        openSettings(app)
        // Through search: at the largest text size the Honesty row is far down the list.
        searchSettings(app, for: "machine learning")
        let result = app.buttons["settings.search.settings.honesty"]
        XCTAssertTrue(result.appears(timeout: 5), "search for \"machine learning\" finds Honesty")
        result.tap()
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 5))
    }

    /// An entry by its identifier.
    @MainActor
    func honestyEntry(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Whether part of the element is on screen. At the largest text size an entry can be taller
    /// than the screen, so its center, which `isHittable` checks, may never be on it.
    @MainActor
    func isOnScreen(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        element.exists && app.windows.firstMatch.frame.intersects(element.frame)
    }

    /// Scrolls the Honesty page until part of the entry is on screen. At the largest text size the
    /// page is dozens of screens long, so while the entry is more than a screen away it swipes
    /// fast, and it swipes back if a fast swipe went past it.
    @MainActor
    func scrollToHonestyEntry(_ app: XCUIApplication, _ element: XCUIElement) {
        let window = app.windows.firstMatch.frame
        var swipes = 0
        while !isOnScreen(app, element) && swipes < 60 {
            let frame = element.exists ? element.frame : .null
            if !frame.isNull && frame.maxY < window.minY {
                app.swipeDown()
            } else if !frame.isNull && frame.minY > window.maxY + window.height {
                app.swipeUp(velocity: .fast)
            } else {
                app.swipeUp()
            }
            swipes += 1
        }
    }

    /// The Honesty page's first headings, measured by `testHonestyHeadingsGrowWithTheTextSize`.
    static let measuredHonestyHeadings = [
        "No Network", measuredHonestyHeading, "Your Photo Library Is Never Read", "Check It Yourself", "The RAW Is Never Changed",
        "LUTs Only When You Choose",
    ]

    /// The heading whose Dynamic Type finding ``isMeasuredHonestyHeadingFinding(_:in:)`` sets aside.
    static let measuredHonestyHeading = "No Data Collected"

    /// Whether an issue is a Dynamic Type finding on ``measuredHonestyHeading`` on the Honesty page,
    /// scrolled, at the largest text size. The page keeps its scroll distance while the audit
    /// changes the text size, so the heading is on screen only at the largest size. GitHub's iPhone
    /// runner (Xcode 27.2) reported it in all three rounds of build run 51038575635; a Mac (Xcode
    /// 27.3) with the page at the same place reported nothing, and its recording shows the same
    /// frames. `testHonestyHeadingsGrowWithTheTextSize` measures the heading instead. Only this
    /// check, on this text, on this page, is skipped, and only by the audit that is passed it.
    @MainActor
    static func isMeasuredHonestyHeadingFinding(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .dynamicType, let element = issue.currentElement, element.elementType == .staticText,
            element.label == measuredHonestyHeading
        else { return false }
        return app.navigationBars["Honesty"].exists
    }

    /// The Honesty page's first headings are taller at each of three text sizes: the default, the
    /// largest before the accessibility sizes and the largest. The page is one column that isn't
    /// lazy, so a heading has its frame wherever it is.
    @MainActor
    func testHonestyHeadingsGrowWithTheTextSize() throws {
        var heights: [String: [CGFloat]] = [:]
        for category in ["L", "XXXL", "AccessibilityXXXL"] {
            let app = launch("denied", extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category])
            openHonesty(app)
            for heading in Self.measuredHonestyHeadings {
                let element = app.staticTexts[heading].firstMatch
                XCTAssertTrue(element.appears(timeout: 5), "no heading \(heading) at \(category)")
                heights[heading, default: []].append(element.frame.height)
            }
            app.terminate()
        }
        for heading in Self.measuredHonestyHeadings {
            let measured = heights[heading] ?? []
            NSLog("Honesty heading %@: %@", heading, String(describing: measured))
            XCTAssertEqual(measured.count, 3, heading)
            XCTAssertNil(Self.firstSizeNotLarger(measured), "\(heading) isn't taller at each size: \(measured)")
        }
    }

    @MainActor
    func testHonestyLimitsEntriesAreThereInOrder() throws {
        let app = launch("denied")
        openHonesty(app)
        let noAI = honestyEntry(app, "honesty.noAI")
        XCTAssertTrue(noAI.appears(timeout: 5))
        XCTAssertTrue(noAI.label.hasPrefix("No AI Image Processing"), noAI.label)
        XCTAssertTrue(noAI.label.contains("Photivra Nope Camera adds no AI image processing."), noAI.label)
        XCTAssertTrue(noAI.label.contains("the app can't turn that off or say what it includes"), noAI.label)

        // The page is one scrolling column, so every entry exists with its frame wherever it is.
        var previous: XCUIElement?
        for id in Self.honestyNeverEntries {
            let entry = honestyEntry(app, id)
            XCTAssertTrue(entry.exists, id)
            if let previous { XCTAssertLessThan(previous.frame.minY, entry.frame.minY, "\(id) follows the one before it") }
            previous = entry
        }
        let leaves = honestyEntry(app, "honesty.leftBehind")
        XCTAssertTrue(leaves.label.hasPrefix(isPad ? "What the App Leaves on This iPad" : "What the App Leaves on This iPhone"), leaves.label)
        XCTAssertTrue(honestyEntry(app, "honesty.lockScreenCopy").label.contains("Settings tells you when it knows one has not arrived"))
        XCTAssertTrue(honestyEntry(app, "honesty.lightMeter").label.contains("Readings are approximate."))
        let signing = element(app, containing: "A cryptographically signed file lets anyone check")
        XCTAssertTrue(signing.exists, "Signing Is Your Choice says cryptographically (string 132)")

        XCTAssertTrue(element(app, containing: "The Comparison Photo Is Never Saved").exists)

        // The App Store's totals, in the Share with App Developers entry (string 176).
        let developers = element(app, containing: "If you opt in, Apple may share aggregated")
        XCTAssertTrue(developers.exists)
        XCTAssertTrue(developers.label.contains("The App Store gives the developer totals from Apple's own records"), developers.label)

        // The limits, after This Build and the Source.
        let build = element(app, containing: "Apple encrypts and re-signs App Store apps")
        previous = build
        for id in Self.honestyLimitEntries {
            let entry = honestyEntry(app, id)
            XCTAssertTrue(entry.exists, id)
            if let previous { XCTAssertLessThan(previous.frame.minY, entry.frame.minY, "\(id) follows the one before it") }
            previous = entry
        }
        XCTAssertTrue(
            honestyEntry(app, "honesty.backups").label.contains(
                isPad ? "A backup of this iPad to a Mac or PC" : "A backup of this iPhone to a Mac or PC"))
        let updates = honestyEntry(app, "honesty.updates")
        scrollToHonestyEntry(app, updates)
        XCTAssertTrue(isOnScreen(app, updates))
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    @MainActor
    func testSettingsSearchFindsHonestyByItsNewWords() throws {
        // A fresh launch for each word: on iPad, after a second search in one launch the app never
        // reported its animations as done, and each step waited a minute for it.
        for word in ["machine learning", "backup", "update", "shared", "App Store", "downloads", "AI"] {
            let app = launch("denied")
            openSettings(app)
            searchSettings(app, for: word)
            let result = app.buttons["settings.search.settings.honesty"]
            // "AI" is in many titles ("Details"), so Honesty can be below the first screen of results.
            if !result.appears(timeout: 5) { scrollToHonestyEntry(app, result) }
            XCTAssertTrue(result.exists, "search for \"\(word)\" finds Honesty")
            if word == "machine learning" { try audit(app, checksDynamicType: false, checksContrast: !isPad) }
        }
    }

    @MainActor
    func testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft, Self.nightModeOn] {
            let app = launch("denied", extraArguments: arguments)
            openHonesty(app)
            for id in Self.honestyNeverEntries + Self.honestyLimitEntries {
                let entry = honestyEntry(app, id)
                scrollToHonestyEntry(app, entry)
                XCTAssertTrue(isOnScreen(app, entry), id)
            }
            try audit(app, afterScrolling: true, checksContrast: !isPad || arguments != Self.nightModeOn)
        }
    }
}
