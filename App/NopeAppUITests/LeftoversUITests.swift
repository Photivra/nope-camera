import XCTest

/// UI tests for leaving less behind (issue #135; docs/plans/1.1.0.md, 3.12): the container scan
/// (`-NopeContainerScan`, Debug builds only) finds nothing after a save in each format, each
/// scanned on its own, and after a failed save, and finds a file a save or share left in a
/// temporary folder until the next launch's sweep removes it.
///
/// The scan lists the app's container as the last session left it, read at launch before the
/// sweep, so each test ends its session and launches the scan. The simulated save pipeline
/// stages no file (`SimulatedPhotoLibrary`); the staged file of a RAW pair is covered by
/// `LeftBehindTests` and by the scan on a device (docs/TESTING.md, "Container scan").
///
/// The share (issue #132): the scan finds nothing after a share of the saved files and of a copy
/// without optional details, each closed from the share sheet, and after a share canceled before
/// the sheet; and the share sheet offers no Copy.
extension NopeAppUITests {
    /// The format choices saved in turn: each format alone and both RAW pairs.
    static let leftoverFormatSets = [["raw"], ["heif"], ["jpeg"], ["raw", "heif"], ["raw", "jpeg"]]

    /// The UI tests' own settings file while iOS replaces it: the preferences system writes the new
    /// file beside the old one, the same name with seven letters or digits added, and then renames
    /// it. The scan once read the folder at that moment and listed
    /// `NopeUITestSettings.plist.oVHgOXT` (build run 51880106408, iPhone 18 Pro, iOS 27.2). The
    /// file it becomes is counted as settings; no other file of the app matches.
    static let testSettingsBeingWritten = #"^Library/Preferences/NopeUITestSettings\.plist\.[A-Za-z0-9]{7}$"#

    /// Launches the container scan and returns the files it lists; empty when it says "Nothing
    /// left behind".
    @MainActor
    func scanTheContainer(file: StaticString = #filePath, line: UInt = #line) -> [String] {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedCamera", "manual", "-NopeContainerScan"]
        app.launchAfterThePreviousRunExits()
        XCTAssertTrue(app.navigationBars["Container scan"].appears(timeout: 15), "the scan didn't open", file: file, line: line)
        let nothingLeft = app.staticTexts["containerScan.nothingLeft"]
        let files = app.staticTexts.matching(identifier: "containerScan.file")
        let listed = waitUntil(timeout: .seconds(10)) { nothingLeft.exists || files.count > 0 }
        XCTAssertTrue(listed, "the scan listed nothing at all", file: file, line: line)
        // What the system keeps for every app (the shader cache, the scene records) and the
        // settings files are listed apart; they are recorded with the test, not counted as
        // left behind.
        for (identifier, name) in [("containerScan.system", "Kept by the system"), ("containerScan.settings", "Settings")] {
            let rows = app.staticTexts.matching(identifier: identifier).allElementsBoundByIndex.map(\.label)
            let attachment = XCTAttachment(string: rows.joined(separator: "\n"))
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        if nothingLeft.exists {
            XCTAssertEqual(nothingLeft.label, "Nothing left behind", file: file, line: line)
            return []
        }
        return files.allElementsBoundByIndex.map(\.label).filter { path in
            guard path.range(of: Self.testSettingsBeingWritten, options: .regularExpression) != nil else { return true }
            XCTContext.runActivity(named: "The tests' settings file while iOS replaced it, not counted: \(path)") { _ in }
            return false
        }
    }

    /// Takes one photo and waits until its save has ended with the message.
    @MainActor
    func takeAPhotoAndWait(_ app: XCUIApplication, for message: String, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10), file: file, line: line)
        waitForTheShutter(app, file: file, line: line)
        shutter.tap()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", message, message))
                .firstMatch.appears(timeout: 15),
            "the save didn't end with \"\(message)\"", file: file, line: line)
    }

    @MainActor
    func testNothingIsLeftAfterSavesInEachFormat() throws {
        // The scan follows each format's session, so a file left by one format is found.
        for formats in Self.leftoverFormatSets {
            let app = launch("manual", extraArguments: Self.detailsSettings(formats: formats, items: [], signs: false))
            takeAPhotoAndWait(app, for: "Saved")
            XCTAssertTrue(lastPhoto(app, says: "Saved"), "\(formats)")
            XCTAssertEqual(scanTheContainer(), [], "after saving \(formats)")
        }
    }

    @MainActor
    func testNothingIsLeftAfterAFailedSave() throws {
        let app = launch("metadataRejected", extraArguments: Self.detailsSettings(formats: ["raw", "heif"], items: [], signs: false))
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        waitForTheShutter(app)
        shutter.tap()
        // The failure banner (issue #221) and the spot marked not saved, as in
        // testAMetadataFailureKeepsNoPreview.
        XCTAssertTrue(
            failureBanner(
                app, "Photo Not Saved",
                saying: "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose."
            ).appears(timeout: 15), "the save didn't end with the Photo Not Saved banner")
        XCTAssertTrue(spot(app, "Last photo, not saved").appears(timeout: 5), "the spot isn't marked not saved")
        XCTAssertEqual(scanTheContainer(), [])
    }

    /// A save and a share the app was closed during leave a file in each temporary folder
    /// (`-NopeSimulatedLeftover`): the scan lists both, and the sweep of the next launch (the
    /// scan's own) removes them.
    @MainActor
    func testTheScanFindsALeftoverAndTheNextLaunchSweepsIt() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedLeftover"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        let found = scanTheContainer()
        XCTAssertEqual(found.count, 2, "\(found)")
        XCTAssertEqual(found.filter { $0.hasPrefix("tmp/NopeStaging/") && $0.hasSuffix(".dng") }.count, 1, "\(found)")
        XCTAssertEqual(found.filter { $0.hasPrefix("tmp/NopeShare/") && $0.hasSuffix(".dng") }.count, 1, "\(found)")
        XCTAssertEqual(scanTheContainer(), [])
    }

    /// A share writes its files to the share folder for the share sheet and removes them when
    /// the sheet closes: nothing is left after As Saved or after the copy. The share sheet's
    /// record also shows Copy removed (decision 38), and no Copy action is on screen.
    @MainActor
    func testNothingIsLeftAfterAShare() throws {
        for choice in ["asSaved", "withoutOptionalDetails"] {
            let app = launch("manual", extraArguments: Self.shareNothingKept + Self.whenSharing(choice))
            takeAPhotoAndOpenTheViewer(app)
            tapShare(app)
            if choice == "withoutOptionalDetails" {
                XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15))
                revealShareElement(app, "share.continue").tap()
            }
            let record = shareSheetRecord(app)
            XCTAssertTrue(record.label.contains("excluded: com.apple.UIKit.activity.CopyToPasteboard"), record.label)
            XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Copy")).firstMatch.exists, "the sheet offers no Copy")
            XCTAssertFalse(app.cells.matching(NSPredicate(format: "label == %@", "Copy")).firstMatch.exists, "the sheet offers no Copy")
            closeShareSheet(app)
            XCTAssertEqual(scanTheContainer(), [], "after a share \(choice)")
        }
    }

    /// A share canceled on the summary, after the copy was made but before the sheet, leaves
    /// nothing; nor does one canceled at the step.
    @MainActor
    func testNothingIsLeftAfterACanceledShare() throws {
        for choice in ["withoutOptionalDetails", "askEachTime"] {
            let app = launch("manual", extraArguments: Self.shareNothingKept + Self.whenSharing(choice))
            takeAPhotoAndOpenTheViewer(app)
            tapShare(app)
            if choice == "withoutOptionalDetails" {
                XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15))
            } else {
                XCTAssertTrue(shareElement(app, "share.step.withoutOptionalDetails").appears(timeout: 5))
                shareElement(app, "share.step.withoutOptionalDetails").tap()
            }
            revealShareElement(app, "share.cancel").tap()
            waitForTheShareToClose(app)
            XCTAssertEqual(scanTheContainer(), [], "after a share canceled from \(choice)")
        }
    }
}
