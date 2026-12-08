import XCTest

/// UI tests for the 1.0.0 button types (docs/design/BUILD-SPEC.md, section 8, chunk 0). The types
/// are audited in the app's Debug gallery (`-NopeButtonGallery`), which draws each type in each
/// state, before the camera's views move to them.
extension NopeAppUITests {
    /// Launches the gallery of button types.
    @MainActor
    private func launchButtonGallery(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeButtonGallery"] + extraArguments
        app.launchAfterThePreviousRunExits()
        return app
    }

    /// Checks the gallery shows its types, then audits it at its top and at its end.
    @MainActor
    private func auditButtonGallery(_ app: XCUIApplication, checksDynamicType: Bool = true) throws {
        XCTAssertTrue(app.buttons["Switch Camera"].appears(timeout: 15))
        XCTAssertTrue(app.buttons["Stop"].exists)
        // The filled icon (Show Controls in clean view, issue #231) is a button that isn't
        // selected, though it has the selected look.
        let filled = app.buttons["Show Controls"]
        XCTAssertTrue(filled.exists)
        XCTAssertFalse(filled.isSelected)
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: false)
        try auditContrastOfEnabledControls(app)
        let last = app.buttons["5×"]
        var swipes = 0
        while !(last.exists && last.isHittable) && swipes < 20 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(last.exists)
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
    }

    /// Runs the contrast audit and fails on every finding.
    ///
    /// The gallery shows each type's disabled state in the disabled color on the dimmed fill
    /// (issue #142). The audit reports text under 4.5:1 ("Contrast nearly passed"); a finding on
    /// a control that isn't enabled is set aside only when the control, measured from a
    /// screenshot, is at or above its 3:1 floor (`isSetAsideByMeasuredContrast`), and every
    /// enabled state is held to the full check. The findings are judged after the audit, because
    /// querying the app from inside its handler can make it time out.
    @MainActor
    private func auditContrastOfEnabledControls(_ app: XCUIApplication) throws {
        settle()
        var issues: [XCUIAccessibilityAuditIssue] = []
        try app.performCompleteAccessibilityAudit(for: .contrast) { issue in
            issues.append(issue)
            return true
        }
        // A control cut by the window's edge (the gallery scrolls past the iPad's window) is
        // measured at its clipped edge; it is measured whole on iPhone and after scrolling.
        let window = app.windows.firstMatch.frame
        for issue in issues {
            if let element = issue.currentElement, !window.contains(element.frame) { continue }
            XCTFail(issue.failureDescription)
        }
    }

    @MainActor
    func testButtonTypesPassAccessibilityAudits() throws {
        let app = launchButtonGallery()
        try auditButtonGallery(app)
        app.terminate()

        let large = launchButtonGallery(Self.largestTextSize)
        try auditButtonGallery(large)
        large.terminate()

        let rightToLeft = launchButtonGallery(Self.rightToLeft)
        try auditButtonGallery(rightToLeft, checksDynamicType: false)
        rightToLeft.terminate()

        let night = launchButtonGallery(["-NopeButtonGallery.night", "YES"])
        try auditButtonGallery(night, checksDynamicType: false)
    }
}
