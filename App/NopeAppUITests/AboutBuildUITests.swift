import XCTest

/// UI tests for About's first section (issue #203; `docs/design/release-1.1.md`, section 42): the
/// Version row's "1.1.0 (build 7)", and Built from Commit in its three states, simulated with
/// `-NopeSimulatedSourceCommit` (Debug builds only): a commit from a clean tree (a link, with the
/// full hash under it as selectable text), a commit from a tree with uncommitted changes, and no
/// commit recorded (plain text). Audits at the default and largest text sizes, right to left and in
/// Night Mode, on iPhone and in the iPad's Settings popover.
///
/// The tests never tap the link, so no browser opens and nothing goes online; opening the commit is
/// device check 42. XCUITest can't read an element's VoiceOver hint or hear how a value is spoken,
/// so the hint ("Opens in your browser.") and the spelled-out hash are checked on the manual
/// VoiceOver pass (`docs/TESTING.md`).
///
/// The first section ends with the copyright line (issue #209; design, section 43): the holder from
/// the bundled notice, the years to the current year on the device's clock. Its years and holder are
/// unit-tested with fixed years (`CopyrightNoticeTests`, `AboutScreenTests`).
extension NopeAppUITests {
    /// The commit the clean-tree tests simulate.
    static let simulatedCommit = "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d"

    /// The hash `-NopeSimulatedSourceCommit modified` simulates (`SimulatedBuildInfo.modifiedHash`).
    static let simulatedModifiedCommit = "0123456789abcdef0123456789abcdef01234567"

    /// A build from a clean tree at ``simulatedCommit``.
    static let cleanCommit = ["-NopeSimulatedSourceCommit", simulatedCommit]

    /// A build from a tree with uncommitted changes.
    static let modifiedCommit = ["-NopeSimulatedSourceCommit", "modified"]

    /// A build that recorded no commit, as one started from Xcode.
    static let noCommit = ["-NopeSimulatedSourceCommit", "none"]

    /// The Version row's identifier.
    static let versionRow = "settings.about.version"

    /// Built from Commit's identifier.
    static let commitRow = "settings.about.commit"

    /// The full hash's identifier.
    static let fullCommit = "settings.about.fullCommit"

    /// The footer with a commit (string 304).
    static let commitFooter =
        "The source commit recorded when this build was made. It opens on GitHub in your browser. It is not proof that the app on your device matches that source."

    /// The footer without a commit (string 305).
    static let noCommitFooter = "This build did not record a source commit."

    /// The commit row, scrolled into view.
    @MainActor
    func commitRowElement(_ app: XCUIApplication) -> XCUIElement {
        settingsElement(app, Self.commitRow)
    }

    /// The full hash under the row, by its identifier, without scrolling.
    @MainActor
    func fullCommitElement(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: Self.fullCommit).firstMatch
    }

    /// The label and value of an element as one string, for an element the system may read either
    /// way.
    @MainActor
    func spokenText(_ element: XCUIElement) -> String {
        [element.label, element.value as? String ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Checks the Version row: the version, then "(build N)".
    @MainActor
    func assertVersionNamesTheBuild(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let version = settingsElement(app, Self.versionRow)
        XCTAssertTrue(version.exists, file: file, line: line)
        let pattern = NSPredicate(format: "label MATCHES %@", #"^[0-9]+\.[0-9]+\.[0-9]+ \(build [0-9]+\)$"#)
        let text = app.staticTexts.matching(pattern).firstMatch
        XCTAssertTrue(
            text.exists || pattern.evaluate(with: ["label": version.value as? String ?? ""]),
            "Version reads \(spokenText(version))", file: file, line: line)
    }

    @MainActor
    func testBuiltFromCommitLinksTheCommit() throws {
        let app = openAbout(Self.cleanCommit)
        assertVersionNamesTheBuild(app)
        let row = commitRowElement(app)
        XCTAssertTrue(row.exists)
        // One element, a link, not a button, like the other links on About.
        XCTAssertEqual(row.elementType, .link, "\(row.elementType.rawValue)")
        XCTAssertEqual(row.label, "Built from Commit")
        XCTAssertEqual(row.value as? String, "1a2b3c4")
        // The full hash under it: one element, text, not a button.
        let hash = fullCommitElement(app)
        XCTAssertTrue(hash.exists)
        XCTAssertEqual(hash.label, Self.simulatedCommit)
        XCTAssertEqual(hash.elementType, .staticText, "\(hash.elementType.rawValue)")
        XCTAssertFalse(app.buttons[Self.simulatedCommit].exists)
        // In order: Version, the row, the hash. About has no Quick Start row (issue #228).
        let version = settingsElement(app, Self.versionRow)
        XCTAssertLessThan(version.frame.minY, row.frame.minY)
        XCTAssertLessThan(row.frame.minY, hash.frame.minY)
        XCTAssertFalse(app.descendants(matching: .any)["settings.about.howToUse"].exists)
        XCTAssertFalse(app.buttons["Quick Start"].exists)
        XCTAssertTrue(settingsElement(app, Self.fullCommit).exists)
        XCTAssertTrue(element(app, containing: Self.commitFooter).appears(timeout: 5))
        XCTAssertFalse(element(app, containing: Self.noCommitFooter).exists)
        XCTAssertFalse(element(app, containing: "with uncommitted changes").exists)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

        // Further down, the page's two web addresses: links that say their address and that they
        // leave the app. Checked here so that no other launch opens About only for them.
        let privacy = scrollSettings(app, to: app.links["Privacy Policy"])
        XCTAssertTrue(privacy.exists)
        XCTAssertEqual(privacy.value as? String, "https://nope.photivra.com/privacy/")
        let source = scrollSettings(app, to: app.links["Source code address"])
        XCTAssertTrue(source.exists)
        XCTAssertEqual(source.value as? String, "https://github.com/Photivra/nope-camera")
        XCTAssertTrue(element(app, containing: "Opens in your browser").exists)
    }

    /// The copyright line: one text element at the foot of the first section, under Help, read as
    /// words ("Copyright 2026" and the holder, or "Copyright 2026 to 2027" and the holder), not as
    /// the sign and the dash. Its last year is the Simulator's clock's, the same clock the test
    /// reads, so the test passes in any year.
    @MainActor
    func testTheCopyrightLineEndsTheFirstSection() throws {
        let app = openAbout(Self.cleanCommit)
        let line = settingsElement(app, "settings.about.copyright")
        XCTAssertTrue(line.exists)
        XCTAssertEqual(line.elementType, .staticText, "\(line.elementType.rawValue)")
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        XCTAssertTrue(line.label.hasPrefix(year <= 2026 ? "Copyright 2026 " : "Copyright 2026 to \(year) "), line.label)
        XCTAssertFalse(line.label.contains("\u{00A9}"), line.label)
        let help = settingsElement(app, "settings.about.help")
        if help.exists { XCTAssertLessThan(help.frame.minY, line.frame.minY) }
        let footer = element(app, containing: Self.commitFooter)
        if footer.exists { XCTAssertLessThanOrEqual(line.frame.maxY, footer.frame.minY + 1) }
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testBuiltFromCommitWithUncommittedChanges() throws {
        let app = openAbout(Self.modifiedCommit)
        let row = commitRowElement(app)
        XCTAssertTrue(row.exists)
        // Still a link to the commit.
        XCTAssertEqual(row.elementType, .link, "\(row.elementType.rawValue)")
        XCTAssertEqual(row.label, "Built from Commit")
        XCTAssertEqual(row.value as? String, "0123456, with uncommitted changes")
        let hash = fullCommitElement(app)
        XCTAssertTrue(hash.exists)
        XCTAssertEqual(hash.label, Self.simulatedModifiedCommit)
        XCTAssertTrue(settingsElement(app, Self.fullCommit).exists)
        XCTAssertTrue(element(app, containing: Self.commitFooter).appears(timeout: 5))
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testBuiltFromCommitNotRecorded() throws {
        let app = openAbout(Self.noCommit)
        assertVersionNamesTheBuild(app)
        let row = commitRowElement(app)
        XCTAssertTrue(row.exists)
        // Plain text, one element: "Built from Commit, Not recorded"; no link, no hash.
        XCTAssertNotEqual(row.elementType, .link, "\(row.elementType.rawValue)")
        XCTAssertNotEqual(row.elementType, .button, "\(row.elementType.rawValue)")
        XCTAssertTrue(spokenText(row).contains("Built from Commit"), spokenText(row))
        XCTAssertTrue(spokenText(row).contains("Not recorded"), spokenText(row))
        XCTAssertFalse(fullCommitElement(app).exists)
        XCTAssertFalse(app.links.matching(NSPredicate(format: "label == %@", "Built from Commit")).firstMatch.exists)
        XCTAssertTrue(element(app, containing: Self.noCommitFooter).appears(timeout: 5))
        XCTAssertFalse(element(app, containing: Self.commitFooter).exists)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testTheFullCommitCanBeSelected() throws {
        let app = openAbout(Self.cleanCommit)
        let hash = settingsElement(app, Self.fullCommit)
        XCTAssertTrue(hash.exists)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(hash.frame), "the hash isn't wholly on screen")
        // Touch and hold on the drawn text, near its leading edge: the system's own menu offers
        // Copy. The app has no clipboard code.
        hash.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).press(forDuration: 1.2)
        let copy = app.menuItems["Copy"]
        let copyButton = app.buttons["Copy"]
        waitUntil(timeout: .seconds(5)) { copy.exists || copyButton.exists }
        XCTAssertTrue(copy.exists || copyButton.exists, "no Copy after touch and hold on the hash")
        // Dismiss the menu without copying.
        app.navigationBars["About and Licenses"].tap()
    }

    @MainActor
    func testBuiltFromCommitAtTheLargestTextSize() throws {
        let app = openAbout(Self.modifiedCommit + Self.largestTextSize)
        let row = commitRowElement(app)
        XCTAssertTrue(row.exists)
        XCTAssertEqual(row.label, "Built from Commit")
        let hash = settingsElement(app, Self.fullCommit)
        XCTAssertTrue(hash.exists)
        // The hash wraps inside the window.
        XCTAssertLessThanOrEqual(hash.frame.maxX, app.windows.firstMatch.frame.maxX)
        // The footer is below the rows, out of view at this size until scrolled to.
        XCTAssertTrue(scrollSettings(app, to: element(app, containing: Self.commitFooter)).exists)
        // The audit's Dynamic Type and clipped-text checks cover the rows and the footer.
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    @MainActor
    func testBuiltFromCommitRightToLeft() throws {
        let app = openAbout(Self.cleanCommit + Self.rightToLeft)
        let row = commitRowElement(app)
        XCTAssertTrue(row.exists)
        XCTAssertEqual(row.value as? String, "1a2b3c4")
        let hash = settingsElement(app, Self.fullCommit)
        XCTAssertTrue(hash.exists)
        // The hash keeps its characters in order.
        XCTAssertEqual(hash.label, Self.simulatedCommit)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testBuiltFromCommitInNightModeIsAllRed() throws {
        let app = openAbout(Self.modifiedCommit + Self.nightModeOn)
        XCTAssertTrue(commitRowElement(app).exists)
        XCTAssertTrue(settingsElement(app, Self.fullCommit).exists)
        settle()
        // The back button included: Night Mode draws it in the night red (items 30 and 35).
        let pixels = nonRedPixelsOnPage(app)
        if pixels != 0 {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "About, Built from Commit, night mode"
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertEqual(pixels, 0, "white, blue or other colors remain on About")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }
}
