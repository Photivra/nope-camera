import XCTest
import notify

/// UI tests for Settings › Photo Size while the camera takes a series (item 51 of the 1.1.0
/// release bugs): every size is dimmed, the page says why, and the sizes can be changed again
/// once the series ends. A new size restarts the camera, which failed the photos the series had
/// left. The `noRAW` scenario's lenses offer sizes (Front: 12 MP and 48 MP).
extension NopeAppUITests {
    /// The reason the page shows while the sizes are dimmed (`PhotoSizeBusyState.seriesReason`).
    private static let photoSizeBusyReason = "The camera is taking photos. You can change the photo size when it's done."

    /// The Front lens's size row on the Photo Size page.
    @MainActor
    private func frontSizeRow(_ app: XCUIApplication) -> XCUIElement {
        // By identifier: at the largest text size another "Front" row, on the Settings list
        // under this page, can come first.
        app.buttons["settings.photoSize.simulated-front-no-raw"]
    }

    /// The reason shown above the dimmed sizes.
    @MainActor
    private func photoSizeBusyReason(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["settings.photoSize.busy"]
    }

    /// Opens Settings › Photo Size from the camera.
    @MainActor
    private func openPhotoSizePage(_ app: XCUIApplication) {
        openSettings(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
        open(app, row: "Photo Size")
        XCTAssertTrue(app.navigationBars["Photo Size"].appears(timeout: 10))
    }

    /// Closes Settings from the Photo Size page: back to the Settings list and Done on iPhone
    /// (Done is only on the list), a tap outside the popover on iPad.
    @MainActor
    private func closeSettingsSheet(_ app: XCUIApplication) {
        if isPad {
            app.otherElements["PopoverDismissRegion"].firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Photo Size"].waitForNonExistence(timeout: 5))
        } else {
            closeSettingsToCamera(app)
        }
    }

    /// Checks that the sizes are dimmed with the reason, and the Front size is still the default.
    @MainActor
    private func assertPhotoSizesAreBusy(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let reason = photoSizeBusyReason(app)
        XCTAssertTrue(reason.appears(timeout: 10), "no reason", file: file, line: line)
        XCTAssertEqual(reason.label, Self.photoSizeBusyReason, file: file, line: line)
        let front = frontSizeRow(app)
        XCTAssertTrue(front.appears(timeout: 5), file: file, line: line)
        XCTAssertFalse(front.isEnabled, "Front's size can be changed during the series", file: file, line: line)
        // At the largest text size the size is an element of its own inside the row.
        XCTAssertTrue(
            row(front, shows: "12 MP") || (front.value as? String ?? "").contains("12 MP"), front.debugDescription,
            file: file, line: line)
    }

    /// During a self-timer countdown the sizes are dimmed with the reason: at the default and the
    /// largest text size, in Night Mode and right to left, each with the accessibility audit.
    /// After Cancel Timer they can be changed again. The countdown is the 60-second one a
    /// simulated Take Photo request starts (as `LensWhileBusyUITests`), so the checks and the
    /// audit end long before it does. The default variant opens the page by tapping; the others
    /// open it at launch, since the quick menu at the largest text size needs scrolling to reach
    /// Settings.
    @MainActor
    func testPhotoSizeIsDimmedWithItsReasonDuringACountdown() throws {
        let countdown = [
            "-NopeSimulatedShortcut", "60", "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk", "never",
        ]
        for arguments in [[], Self.largestTextSize, Self.nightModeOn, Self.rightToLeft] {
            let cancel: XCUIElement
            let app: XCUIApplication
            if arguments.isEmpty {
                // Tapped in once; the other variants open the page at launch.
                app = launch("noRAW", extraArguments: countdown)
                cancel = app.buttons["Cancel Timer"]
                XCTAssertTrue(cancel.appears(timeout: 20))
                openPhotoSizePage(app)
            } else {
                app = launch("noRAW", extraArguments: countdown + arguments + Self.settingsPageArguments("settings.photoSize"))
                cancel = app.buttons["Cancel Timer"]
                XCTAssertTrue(app.navigationBars["Photo Size"].appears(timeout: 20))
            }
            assertPhotoSizesAreBusy(app)
            let largest = arguments == Self.largestTextSize
            try audit(app, checksDynamicType: largest, checksContrast: !isPad)
            // The audit ran on the dimmed page: the countdown hadn't ended.
            XCTAssertTrue(photoSizeBusyReason(app).exists, "the countdown ended during the audit")
            guard arguments.isEmpty else { continue }
            closeSettingsSheet(app)
            XCTAssertTrue(cancel.exists, "the countdown ended")
            cancel.tap()
            XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
            openPhotoSizePage(app)
            XCTAssertFalse(photoSizeBusyReason(app).exists)
            XCTAssertTrue(frontSizeRow(app).isEnabled)
        }
    }

    /// A Front size page open when a series starts (here a hardware shutter press, simulated,
    /// with the 10-second timer) closes to the Photo Size page, which shows the dimmed sizes and
    /// the reason. When the timer's photo is taken the sizes are enabled again on the same page,
    /// and a new size can be chosen.
    @MainActor
    func testTheSizePageClosesWhenASeriesStartsAndReturnsAfterIt() throws {
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedHardwareButton"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        chooseDrive(app, "Timer: 10s")
        openPhotoSizePage(app)
        frontSizeRow(app).tap()
        XCTAssertTrue(app.navigationBars["Front"].appears(timeout: 10))
        notify_post("com.photivra.nope.debug.simulatedHardwareButton")
        XCTAssertTrue(app.navigationBars["Photo Size"].appears(timeout: 10), "the size page didn't close")
        assertPhotoSizesAreBusy(app)
        // The timer's 10 seconds, the photo and its save.
        XCTAssertTrue(photoSizeBusyReason(app).waitForNonExistence(timeout: 40), "the sizes stayed dimmed")
        let front = frontSizeRow(app)
        XCTAssertTrue(front.isEnabled)
        front.tap()
        let large = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "48 MP")).firstMatch
        XCTAssertTrue(large.appears(timeout: 10))
        large.tap()
        // Choosing a size goes back to the Photo Size page by itself.
        XCTAssertTrue(app.navigationBars["Photo Size"].appears(timeout: 10))
        let row = frontSizeRow(app)
        XCTAssertTrue(row.appears(timeout: 5))
        XCTAssertTrue(self.row(row, shows: "48 MP") || (row.value as? String ?? "").contains("48 MP"), row.debugDescription)
    }
}
