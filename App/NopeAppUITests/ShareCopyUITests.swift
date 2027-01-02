import XCTest
import notify

/// UI tests for Share… in the Last Photo viewer (issues #132 and #133; docs/design/release-1.1.md,
/// section 7): each When Sharing choice; the share step with nothing chosen and Continue
/// unavailable; the summary of a copy without optional details; "Making the copy…" and the two
/// failures (`-NopeSimulatedShare slow`, `fails` and `readBackFails`, Debug builds only); the
/// location confirmation for one file and for a pair; Share… unavailable once the app no longer
/// holds the files; no Share… in the Lock Screen camera; the names given to the shared files.
///
/// The system's share sheet isn't driven: in a Debug build it holds a hidden element,
/// `share.sheet.record`, whose label lists the file names and the actions removed from the sheet
/// (`ShareSheetAnchor`), so a test asserts what was presented and then closes the sheet.
extension NopeAppUITests {
    /// The launch argument that simulates a share condition.
    static func simulatedShare(_ condition: String) -> [String] {
        ["-NopeSimulatedShare", condition]
    }

    /// RAW and HEIF with nothing optional kept and signing off: the saved files hold no date, so
    /// their name is random.
    static let shareNothingKept = detailsSettings(formats: ["raw", "heif"], items: [], signs: false)

    /// A file name the app makes at random: eight characters from the neutral name's alphabet.
    static let randomNamePattern = "[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{8}"

    /// The dated name of the simulated full tags' date, 2026:11:18 14:41:07.
    static let simulatedDatedName = "2026-11-18 14.41.07"

    /// Takes a photo, waits until it is saved, and opens the viewer.
    @MainActor
    func takeAPhotoAndOpenTheViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        takeAPhotoAndWait(app, for: "Saved", file: file, line: line)
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10), file: file, line: line)
        thumbnail.tap()
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(photo.appears(timeout: 10), "the viewer didn't open", file: file, line: line)
        settle()
    }

    /// Share… in the viewer, scrolled into view where the controls scroll.
    @MainActor
    func shareButton(_ app: XCUIApplication) -> XCUIElement {
        let share = app.buttons["viewer.share"]
        var swipes = 0
        while share.exists && !share.isHittable && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        return share
    }

    /// Taps Share….
    @MainActor
    func tapShare(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let share = shareButton(app)
        XCTAssertTrue(share.appears(timeout: 5), "the viewer has Share…", file: file, line: line)
        XCTAssertTrue(share.isEnabled, "Share… is available", file: file, line: line)
        share.tap()
    }

    /// An element of the share's screens by its identifier.
    @MainActor
    func shareElement(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// A note line (`NoticeLine`) by its identifier: its words, which are the element VoiceOver
    /// reads, with the severity's word first. The line's mark is hidden from VoiceOver but carries
    /// the line's identifier too, and the iOS 26.5 Simulator lists it before the words (iOS 27.2
    /// lists the words first), so the line is looked up as text, not as the first element with
    /// the identifier.
    @MainActor
    func noteLine(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.staticTexts.matching(identifier: identifier).firstMatch
    }

    /// An element of the share's screens, scrolled into view. The step and the summary are lists
    /// that draw only the rows on screen, so a row further down exists only once it is scrolled
    /// to. The sheet scrolls down only: a swipe down at the top would close it.
    @MainActor @discardableResult
    func revealShareElement(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let element = shareElement(app, identifier)
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 12 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        return element
    }

    /// The share sheet's debug record, once the sheet is shown.
    @MainActor
    func shareSheetRecord(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let record = shareElement(app, "share.sheet.record")
        XCTAssertTrue(record.appears(timeout: 15), "the share sheet wasn't shown", file: file, line: line)
        return record
    }

    /// The file names in the share sheet's record, in order.
    @MainActor
    func sharedFileNames(_ record: XCUIElement) -> [String] {
        let names = record.label.components(separatedBy: " | ").first ?? ""
        return names.components(separatedBy: ", ")
    }

    /// Checks the share sheet's record: the file names match the patterns, in order, and Copy,
    /// Save Image, Assign to Contact and Print are removed from the sheet (decision 38).
    @MainActor
    func checkShareSheet(
        _ app: XCUIApplication, names patterns: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        let record = shareSheetRecord(app, file: file, line: line)
        let names = sharedFileNames(record)
        XCTAssertEqual(names.count, patterns.count, record.label, file: file, line: line)
        for (name, pattern) in zip(names, patterns) {
            XCTAssertNotNil(name.range(of: "^\(pattern)$", options: .regularExpression), "\(name) isn't \(pattern)", file: file, line: line)
        }
        for excluded in [
            "com.apple.UIKit.activity.CopyToPasteboard", "com.apple.UIKit.activity.SaveToCameraRoll",
            "com.apple.UIKit.activity.AssignToContact", "com.apple.UIKit.activity.Print",
        ] {
            XCTAssertTrue(record.label.contains(excluded), "\(excluded) isn't removed: \(record.label)", file: file, line: line)
        }
    }

    /// A point of the app outside a sheet or popover whose top edge is at `corner.minY` and left
    /// edge at `corner.minX`: above it, at the window's mid-width, where that is at least 60 points
    /// below the window's top (the status bar's strip, about that tall on an iPhone with a Dynamic
    /// Island, doesn't pass taps to the app); or else left of it, at the window's mid-height,
    /// where at least 88 points (two targets) are free. `nil` when neither fits.
    ///
    /// A fixed point doesn't do: the share sheet's popover on iPad is centered on Share…, and with
    /// the system's people row on a real iPad its top is at 22% of the height (item 37 of the 1.1
    /// device findings).
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - corner: A frame whose top-left corner is the sheet's, or lies inside its top part.
    ///   - clearance: How far above the sheet the point is, enough to clear an upward arrow.
    /// - Returns: The point, in the app's coordinates, or `nil`.
    @MainActor
    func pointOutside(_ app: XCUIApplication, corner: CGRect, clearance: CGFloat = 44) -> CGPoint? {
        let window = app.windows.firstMatch.frame
        let above = CGPoint(x: window.midX, y: corner.minY - clearance)
        if above.y >= window.minY + 60 { return above }
        if corner.minX - window.minX >= 88 { return CGPoint(x: (window.minX + corner.minX) / 2, y: window.midY) }
        return nil
    }

    /// Taps the app at a point in its own coordinates.
    @MainActor
    func tapApp(_ app: XCUIApplication, at point: CGPoint) {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }

    /// Closes the share sheet without sharing, as a person does by tapping outside it, and waits
    /// until it is gone and the viewer is usable again.
    ///
    /// The sheet is a card over the lower part of the screen (a popover on iPad). The tap goes
    /// above the sheet's own frame, read from its debug record, which sits at the top-left corner
    /// of the sheet's view (`ShareSheetAnchor`); on a sheet too tall for that, beside it.
    /// No drag (it could close the viewer) and no Escape key (a device has no hardware keyboard).
    @MainActor
    func closeShareSheet(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let record = shareElement(app, "share.sheet.record")
        guard record.exists else {
            XCTFail("the share sheet isn't shown", file: file, line: line)
            return
        }
        let window = app.windows.firstMatch.frame
        let corner = record.frame
        XCTAssertTrue(window.contains(corner.origin), "the sheet's corner \(corner) is in the window \(window)", file: file, line: line)
        guard let point = pointOutside(app, corner: corner) else {
            XCTFail("no point outside the sheet at \(corner) in \(window)", file: file, line: line)
            return
        }
        NSLog("closeShareSheet: sheet corner %@, window %@, tap at %@", "\(corner)", "\(window)", "\(point)")
        tapApp(app, at: point)
        if !waitUntil(timeout: .seconds(5), { !record.exists }) {
            // The sheet may have moved (a card that changed detent): once more, from where it is
            // now, and only while it is still shown, so the tap can't land on the viewer.
            if record.exists {
                let moved = record.frame
                if window.contains(moved.origin), let again = pointOutside(app, corner: moved) {
                    NSLog("closeShareSheet: still shown, sheet corner %@, tap at %@", "\(moved)", "\(again)")
                    tapApp(app, at: again)
                }
            }
        }
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { !record.exists }, "the share sheet didn't close", file: file, line: line)
        // On iPad the popover's dismiss region goes with it. (An iPhone has none; there the check
        // that Share… is hittable again, below, is the one that shows nothing covers the viewer.)
        let dismissRegion = app.otherElements["PopoverDismissRegion"].firstMatch
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { !dismissRegion.exists }, "no popover is left over the viewer", file: file, line: line)
        // Share… was tapped where it is, so it is hittable again once nothing covers it.
        let share = app.buttons["viewer.share"]
        XCTAssertTrue(share.appears(timeout: 10), "back in the viewer", file: file, line: line)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { share.isHittable }, "nothing covers the viewer", file: file, line: line)
        XCTAssertTrue(
            app.descendants(matching: .any)["ViewerPhoto"].exists, "the tap closed only the sheet, not the viewer", file: file, line: line)
    }

    /// A button of the location confirmation: by its identifier, or by its title where the
    /// system's dialog doesn't keep the identifier.
    @MainActor
    func locationButton(_ app: XCUIApplication, _ identifier: String, title: String) -> XCUIElement {
        let byIdentifier = app.buttons.matching(identifier: identifier).firstMatch
        return byIdentifier.exists ? byIdentifier : app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
    }

    /// Waits until the share's screens have closed.
    @MainActor
    func waitForTheShareToClose(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for identifier in ["share.continue", "share.close", "share.sheet.record"] {
            let element = shareElement(app, identifier)
            XCTAssertTrue(waitUntil(timeout: .seconds(10)) { !element.exists }, "\(identifier) is still shown", file: file, line: line)
        }
    }

    // MARK: - As Saved

    @MainActor
    func testShareAsSavedSharesTheSavedFilesUnderARandomName() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept)
        takeAPhotoAndOpenTheViewer(app)
        let share = shareButton(app)
        XCTAssertTrue(share.exists && share.isEnabled)
        XCTAssertEqual(share.label, "Share…")
        XCTAssertFalse(shareElement(app, "viewer.share.unavailable").exists)
        try audit(app, checksContrast: !isPad)
        share.tap()
        // As Saved, the default, and no location: straight to the sheet, both files, one name.
        checkShareSheet(app, names: ["\(Self.randomNamePattern)\\.dng", "\(Self.randomNamePattern)\\.heic"])
        let names = sharedFileNames(shareSheetRecord(app))
        XCTAssertEqual(Set(names.map { $0.prefix(8) }).count, 1, "a pair shares one name: \(names)")
        XCTAssertFalse(shareElement(app, "share.continue").exists, "no step for As Saved")
        closeShareSheet(app)
    }

    @MainActor
    func testShareAsSavedNamesTheFilesByTheDateTheyHold() throws {
        let app = launch("manual", extraArguments: Self.detailsKept + Self.signingOn)
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let name = NSRegularExpression.escapedPattern(for: Self.simulatedDatedName)
        checkShareSheet(app, names: ["\(name)\\.dng", "\(name)\\.heic"])
        closeShareSheet(app)
    }

    @MainActor
    func testNeutralFileNamesGivesTheSavedFilesARandomName() throws {
        let app = launch("manual", extraArguments: Self.detailsKept + Self.signingOn + ["-NopeSettings.neutralFileNames", "YES"])
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        checkShareSheet(app, names: ["\(Self.randomNamePattern)\\.dng", "\(Self.randomNamePattern)\\.heic"])
        closeShareSheet(app)
    }

    // MARK: - The location confirmation

    @MainActor
    func testAsSavedConfirmsAFileThatHoldsItsLocation() throws {
        let app = launch("manual", extraArguments: Self.locationKept)
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let title = element(app, containing: "This file includes its location.")
        XCTAssertTrue(title.appears(timeout: 5), "the confirmation wasn't shown")
        let confirm = locationButton(app, "share.location.share", title: "Share")
        // The dialog is the system's: not audited here (its text has no element of the app's).
        XCTAssertTrue(confirm.exists)

        // Cancel shares nothing. On iOS 27.2 the dialog is a popover without Cancel on iPad and
        // on iPhone too (iPhone 18 Pro Simulator: no Cancel button by identifier or title), so a
        // tap outside cancels it; where the system does draw Cancel, Cancel is used. Either way
        // the checks below show the dialog closed and nothing was shared.
        let cancel = locationButton(app, "share.location.cancel", title: "Cancel")
        if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            // The title and Share lie inside the popover's top part, hence 60 points above them.
            let dialog = title.frame.union(confirm.frame)
            guard let point = pointOutside(app, corner: dialog, clearance: 60) else {
                XCTFail("no point outside the confirmation at \(dialog)")
                return
            }
            tapApp(app, at: point)
        }
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !title.exists }, "the confirmation closed")
        XCTAssertFalse(shareElement(app, "share.sheet.record").exists, "a canceled confirmation shares nothing")

        // Share shares the file as saved.
        tapShare(app)
        XCTAssertTrue(title.appears(timeout: 5))
        locationButton(app, "share.location.share", title: "Share").tap()
        checkShareSheet(app, names: ["\(Self.randomNamePattern)\\.dng"])
        closeShareSheet(app)
        app.terminate()

        // Ask Each Time, answered As Saved: the confirmation follows the step, before the sheet.
        let asking = launch("manual", extraArguments: Self.locationKept + Self.whenSharing("askEachTime"))
        takeAPhotoAndOpenTheViewer(asking)
        tapShare(asking)
        let asSaved = shareElement(asking, "share.step.asSaved")
        XCTAssertTrue(asSaved.appears(timeout: 5), "the share step wasn't shown")
        asSaved.tap()
        revealShareElement(asking, "share.continue").tap()
        let asked = element(asking, containing: "This file includes its location.")
        XCTAssertTrue(asked.appears(timeout: 10), "the confirmation wasn't shown after the step")
        XCTAssertFalse(shareElement(asking, "share.sheet.record").exists, "nothing is shared before the confirmation")
        locationButton(asking, "share.location.share", title: "Share").tap()
        checkShareSheet(asking, names: ["\(Self.randomNamePattern)\\.dng"])
        closeShareSheet(asking)
    }

    @MainActor
    func testAsSavedConfirmsAPairThatHoldsItsLocation() throws {
        let app = launch(
            "manual",
            extraArguments: Self.detailsSettings(formats: ["raw", "heif"], items: ["location"], signs: false) + ["-NopeSimulatedFileTags", "full"])
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let title = element(app, containing: "These files include their location.")
        XCTAssertTrue(title.appears(timeout: 5), "the pair's confirmation wasn't shown")
        locationButton(app, "share.location.share", title: "Share").tap()
        checkShareSheet(app, names: ["\(Self.randomNamePattern)\\.dng", "\(Self.randomNamePattern)\\.heic"])
        closeShareSheet(app)
    }

    // MARK: - Without Optional Details

    @MainActor
    func testWithoutOptionalDetailsShowsTheSummaryAndSharesTheCopy() throws {
        let app = launch(
            "manual", extraArguments: Self.detailsKept + Self.signingOn + Self.whenSharing("withoutOptionalDetails"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let title = shareElement(app, "share.summary.title")
        XCTAssertTrue(title.appears(timeout: 15), "the summary wasn't shown")
        XCTAssertEqual(title.label, "Without Optional Details")
        XCTAssertTrue(shareElement(app, "share.note").exists || element(app, containing: "keeps its own copy").exists)

        // One row per optional detail: what the saved file held is removed.
        // Location is the first row.
        let location = revealShareElement(app, "share.summary.location")
        XCTAssertTrue(location.exists)
        XCTAssertTrue(self.row(location, shows: "Not in the file"), location.label)
        XCTAssertLessThan(location.frame.minY, revealShareElement(app, "share.summary.dateAndTime").frame.minY)
        // In the order of Details in Each File.
        let removed = ["dateAndTime", "cameraMakeAndModel", "lensMakeAndModel", "exposureSettings", "appNameAndVersion"]
        for item in removed {
            let row = revealShareElement(app, "share.summary.\(item)")
            XCTAssertTrue(row.exists, "\(item) has a row")
            XCTAssertTrue(self.row(row, shows: "Removed"), "\(item): \(row.label)")
        }
        let signature = revealShareElement(app, "share.summary.signature")
        XCTAssertTrue(self.row(signature, shows: "Removed"), signature.label)
        XCTAssertTrue(
            self.row(signature, shows: "The copy is not signed: a signature does not survive a change to the file."), signature.label)

        // The copy holds no date, so its name is random; VoiceOver reads which kind it is.
        let name = revealShareElement(app, "share.fileName")
        XCTAssertTrue(name.exists)
        XCTAssertEqual(name.label, "File name, random")
        let value = name.value as? String ?? ""
        XCTAssertNotNil(
            value.range(of: "^\(Self.randomNamePattern)\\.dng, \(Self.randomNamePattern)\\.heic$", options: .regularExpression), value)
        let stays = revealShareElement(app, "share.summary.whatStays")
        XCTAssertTrue(stays.exists)
        XCTAssertTrue(stays.label.hasSuffix("The picture itself is not changed."), stays.label)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

        // Continue shares the copies under the summary's name.
        let proceed = revealShareElement(app, "share.continue")
        XCTAssertTrue(proceed.isEnabled)
        proceed.tap()
        let names = value.components(separatedBy: ", ").map(NSRegularExpression.escapedPattern(for:))
        checkShareSheet(app, names: names)
        closeShareSheet(app)
    }

    /// An entry the app doesn't recognize stays in the copy, and the summary names it under What
    /// Stays in the File. A UI test, because only the running app shows that the row is there and
    /// read as one element; its names are unit-tested (`PhotoSaverShareTests`, `ShareCopyTests`).
    @MainActor
    func testTheSummaryNamesAnEntryTheAppDoesNotRecognize() throws {
        let app = launch(
            "manual",
            extraArguments: Self.shareNothingKept + Self.whenSharing("withoutOptionalDetails")
                + Self.simulatedShare("unrecognizedEntry"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15), "the summary wasn't shown")
        // In small steps from the row two above it, so the list stops before its end. At the end the
        // audit's enlarged text pushed Continue past the lower edge and left the list 95 points higher
        // than it found it, so the finding named a place where the whole button had not been
        // (docs/TESTING.md, "The summary's audit before the list's end").
        revealShareElement(app, "share.fileName")
        let entry = shareElement(app, "share.summary.notRecognized")
        let window = app.windows.firstMatch.frame
        var steps = 0
        while !(entry.exists && entry.isHittable && window.contains(entry.frame)) && steps < 12 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -60)), withVelocity: .slow,
                thenHoldForDuration: 0.3)
            steps += 1
        }
        XCTAssertTrue(entry.exists && window.contains(entry.frame), "the whole row isn't on screen")
        XCTAssertTrue(self.row(entry, shows: "Not recognized"), entry.label)
        XCTAssertTrue(self.row(entry, shows: "primary 0xC7FF"), entry.label)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        XCTAssertTrue(revealShareElement(app, "share.continue").isEnabled)
    }

    @MainActor
    func testCancelOnTheSummarySharesNothing() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept + Self.whenSharing("withoutOptionalDetails"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15))
        XCTAssertFalse(shareElement(app, "share.summary.notRecognized").exists, "every entry is recognized")
        // Nothing optional was saved, and the photo wasn't signed: every row says so.
        let location = revealShareElement(app, "share.summary.location")
        XCTAssertTrue(self.row(location, shows: "Not in the file"), location.label)
        let signature = revealShareElement(app, "share.summary.signature")
        XCTAssertTrue(self.row(signature, shows: "Not in the file"), signature.label)
        XCTAssertFalse(self.row(signature, shows: "The copy is not signed"), signature.label)
        let cancel = revealShareElement(app, "share.cancel")
        cancel.tap()
        waitForTheShareToClose(app)
        XCTAssertTrue(app.buttons["viewer.share"].exists, "back in the viewer")
    }

    @MainActor
    func testMakingTheCopyShowsProgressWithContinueUnavailable() throws {
        let app = launch(
            "manual",
            extraArguments: Self.shareNothingKept + Self.whenSharing("withoutOptionalDetails") + Self.simulatedShare("slow"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let making = shareElement(app, "share.making")
        XCTAssertTrue(making.appears(timeout: 5), "\"Making the copy…\" wasn't shown")
        XCTAssertTrue(making.label.contains("Making the copy…"), making.label)
        XCTAssertFalse(shareElement(app, "share.continue").isEnabled, "Continue waits for the copy")
        XCTAssertTrue(shareElement(app, "share.cancel").isEnabled)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        // Then the summary.
        XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15))
        XCTAssertFalse(making.exists)
        XCTAssertTrue(revealShareElement(app, "share.continue").isEnabled)
    }

    @MainActor
    func testACopyThatCantBeMadeOrCheckedSharesNothing() throws {
        let failures = [
            ("fails", "Not shared: the copy couldn't be made."),
            ("readBackFails", "Not shared: Photivra Nope Camera couldn't confirm that the copy holds only the details listed."),
        ]
        for (condition, message) in failures {
            let app = launch(
                "manual",
                extraArguments: Self.shareNothingKept + Self.whenSharing("withoutOptionalDetails") + Self.simulatedShare(condition))
            takeAPhotoAndOpenTheViewer(app)
            tapShare(app)
            let failed = noteLine(app, "share.failed")
            XCTAssertTrue(failed.appears(timeout: 15), "\(condition): no failure shown")
            // A note line with the failure mark (issue #221): VoiceOver reads "Not done." first.
            XCTAssertEqual(failed.label, "Not done. " + message, "\(condition)")
            // Close is the only action: no Continue, no summary.
            XCTAssertTrue(shareElement(app, "share.close").exists)
            XCTAssertFalse(shareElement(app, "share.continue").exists)
            XCTAssertFalse(shareElement(app, "share.summary.title").exists)
            try audit(app, checksDynamicType: false, checksContrast: !isPad)
            shareElement(app, "share.close").tap()
            waitForTheShareToClose(app)
            XCTAssertFalse(shareElement(app, "share.sheet.record").exists, "\(condition): nothing was shared")
            app.terminate()
        }
    }

    // MARK: - Ask Each Time

    @MainActor
    func testAskEachTimeOffersBothWithNeitherChosen() throws {
        // Before file names were marked as no language, this name was hyphenated at the largest
        // text size ("KHDSGX-" / "UT.dng") and the audit, which tries every text size, reported
        // it as "Text clipped" in every run; it stays so that a return of that hyphen fails here.
        // `testWithoutOptionalDetailsShowsTheSummaryAndSharesTheCopy` keeps a random name.
        let app = launch(
            "manual",
            extraArguments: Self.detailsKept + Self.signingOn + Self.whenSharing("askEachTime") + ["-NopeSimulatedShareName", "KHDSGXUT"])
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        XCTAssertTrue(app.navigationBars["Share a Copy"].appears(timeout: 5), "the share step wasn't shown")
        let without = shareElement(app, "share.step.withoutOptionalDetails")
        let asSaved = shareElement(app, "share.step.asSaved")
        XCTAssertTrue(without.exists && asSaved.exists)
        XCTAssertTrue(without.label.hasPrefix("Share Without Optional Details"), without.label)
        XCTAssertTrue(without.label.contains("It has no date and no signature."), without.label)
        XCTAssertTrue(asSaved.label.hasPrefix("As Saved"), asSaved.label)
        XCTAssertTrue(asSaved.label.contains("Every detail in the file, and its signature."), asSaved.label)
        XCTAssertLessThan(without.frame.minY, asSaved.frame.minY, "Without Optional Details comes first")
        XCTAssertFalse(without.isSelected || asSaved.isSelected, "neither is chosen")
        let proceed = shareElement(app, "share.continue")
        XCTAssertFalse(proceed.isEnabled, "Continue waits for a choice")
        XCTAssertTrue(shareElement(app, "share.chooseOne").exists || element(app, containing: "Choose one to continue.").exists)
        XCTAssertFalse(shareElement(app, "share.fileName").exists, "no name before a choice")
        try audit(app, checksDynamicType: false)

        // As Saved: the saved files' dated name.
        assertTargetSize(without, "Without Optional Details")
        assertTargetSize(asSaved, "As Saved")
        nearTargetLowerEdge(app, of: asSaved.frame).tap()
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { asSaved.isSelected }, "As Saved didn't answer a tap 3 points inside its target's lower edge")
        XCTAssertFalse(without.isSelected)
        XCTAssertTrue(proceed.isEnabled)
        let name = shareElement(app, "share.fileName")
        XCTAssertTrue(name.appears(timeout: 5))
        XCTAssertEqual(name.label, "File name, with the date and time")
        XCTAssertEqual(name.value as? String, "\(Self.simulatedDatedName).dng, \(Self.simulatedDatedName).heic")

        // Without Optional Details: a random name, since a copy holds no date.
        without.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { without.isSelected })
        XCTAssertEqual(name.label, "File name, random")
        XCTAssertEqual(name.value as? String, "KHDSGXUT.dng, KHDSGXUT.heic")
        try audit(app, afterScrolling: true, checksDynamicType: false)

        // Cancel closes the step and shares nothing.
        shareElement(app, "share.cancel").tap()
        waitForTheShareToClose(app)

        // Again, with the copy: Continue makes it, the summary follows, then the sheet.
        tapShare(app)
        XCTAssertTrue(without.appears(timeout: 5))
        XCTAssertFalse(without.isSelected, "each share starts with neither chosen")
        without.tap()
        proceed.tap()
        let summary = shareElement(app, "share.summary.title")
        XCTAssertTrue(summary.appears(timeout: 15))
        let continueAgain = revealShareElement(app, "share.continue")
        continueAgain.tap()
        checkShareSheet(app, names: ["\(Self.randomNamePattern)\\.dng", "\(Self.randomNamePattern)\\.heic"])
        closeShareSheet(app)

        // As Saved from the step: the saved files, straight to the sheet.
        tapShare(app)
        XCTAssertTrue(asSaved.appears(timeout: 5))
        asSaved.tap()
        proceed.tap()
        let dated = NSRegularExpression.escapedPattern(for: Self.simulatedDatedName)
        checkShareSheet(app, names: ["\(dated)\\.dng", "\(dated)\\.heic"])
        closeShareSheet(app)
    }

    /// A file name is not hyphenated at the largest text size: it breaks between characters and
    /// so takes the row's whole text width. Before the names were marked as no language
    /// (`ShareFileNameRow`), "KHDSGXUT.dng, KHDSGXUT.heic" was drawn 230 points wide as
    /// "KHDSGX-" / "UT.dng," on an iPhone 18 Pro Simulator, and the "4MBJHXCS" names 263.3;
    /// after, 314.7 and 313.7 (392 and 391 on an iPad Air 11-inch (M4) Simulator).
    @MainActor
    func testShareFileNameIsNotHyphenatedAtTheLargestTextSize() throws {
        for shareName in ["KHDSGXUT", "4MBJHXCS"] {
            let app = launch(
                "manual",
                extraArguments: Self.largestTextSize + Self.detailsKept + Self.signingOn
                    + Self.whenSharing("withoutOptionalDetails") + ["-NopeSimulatedShareName", shareName])
            takeAPhotoAndOpenTheViewer(app)
            tapShare(app)
            XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15), "the summary wasn't shown")
            let row = revealShareElement(app, "share.fileName")
            let names = "\(shareName).dng, \(shareName).heic"
            XCTAssertEqual(row.value as? String, names)
            let text = row.staticTexts.matching(NSPredicate(format: "label == %@", names)).firstMatch
            XCTAssertTrue(text.exists, "the names aren't one text of the row: \(row.debugDescription)")
            settle()
            NSLog("%@ at the largest text size: %.1f points wide", names, text.frame.width)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "\(shareName) at the largest text size"
            shot.lifetime = .keepAlways
            add(shot)
            XCTAssertGreaterThanOrEqual(
                text.frame.width, 300, "\(names) is \(text.frame.width) points wide: a hyphenated line is shorter")
            app.terminate()
        }
    }

    // MARK: - The privacy cover

    /// The share step is covered while the scene isn't active (issue #136): nothing under the
    /// cover takes a tap, and the step is as it was when the scene is active again. The scene
    /// state is simulated, as in the privacy cover's own tests (`SimulatedSceneInactive`).
    @MainActor
    func testPrivacyCoverHidesTheShareStep() throws {
        let app = launch(
            "manual", extraArguments: Self.detailsKept + Self.whenSharing("askEachTime") + ["-NopeSimulatedSceneInactive"])
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let asSaved = shareElement(app, "share.step.asSaved")
        XCTAssertTrue(asSaved.appears(timeout: 5), "the share step wasn't shown")
        settle()
        // The cover is hidden from assistive technologies, so it isn't an element: a tap where
        // the option is drawn must not reach it.
        notify_post("com.photivra.nope.debug.simulatedSceneInactive")
        settle()
        asSaved.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        settle()
        XCTAssertFalse(asSaved.isSelected, "a tap reached the step under the cover")
        notify_post("com.photivra.nope.debug.simulatedSceneActive")
        // Without the cover the same tap chooses the option.
        XCTAssertTrue(
            waitUntil(timeout: .seconds(15), poll: .seconds(1)) {
                asSaved.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                return asSaved.isSelected
            }, "the cover didn't go")
        shareElement(app, "share.cancel").tap()
        waitForTheShareToClose(app)
    }

    /// The system's share sheet is drawn above the privacy cover, so the share ends when the app
    /// goes to the background: the sheet goes, and it doesn't come back on the return (owner
    /// decision, 2026-12-07, "Background only").
    @MainActor
    func testTheShareSheetClosesWhenTheAppGoesToTheBackground() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept)
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let record = shareSheetRecord(app)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.wait(for: .runningBackgroundSuspended, timeout: 5))
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        settle()
        XCTAssertFalse(record.exists, "the share ended in the background; the sheet doesn't come back")
    }

    /// A share at the choice, before the system's sheet is up, also ends when the app goes to
    /// the background, so its files aren't kept in memory (issue #236; AGENTS.md, "Photos never
    /// linger"): on the return there is no share step and nothing was shared. The viewer itself
    /// also closes when the app leaves the foreground (decision V7), which ends any share as it
    /// disappears; this test holds the end-to-end result either way, and `ShareCopyTests` holds
    /// the rule for each step.
    @MainActor
    func testAShareAtTheChoiceEndsWhenTheAppGoesToTheBackground() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept + Self.whenSharing("askEachTime"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let asSaved = shareElement(app, "share.step.asSaved")
        XCTAssertTrue(asSaved.appears(timeout: 5), "the share step wasn't shown")
        asSaved.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { asSaved.isSelected })
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.wait(for: .runningBackgroundSuspended, timeout: 5))
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        settle()
        XCTAssertFalse(app.navigationBars["Share a Copy"].exists, "the share ended in the background; the step doesn't come back")
        XCTAssertFalse(shareElement(app, "share.step.asSaved").exists)
        XCTAssertFalse(shareElement(app, "share.sheet.record").exists, "nothing was shared")
    }

    /// A brief inactive state, such as Control Center, a system alert or a share extension's own
    /// prompt, doesn't end the share: the sheet stays while the privacy cover is drawn and after
    /// it goes (owner decision, 2026-12-07, "Background only"). The scene state is simulated, as
    /// in `testPrivacyCoverHidesTheShareStep`.
    @MainActor
    func testABriefInactiveSceneDoesNotEndTheShare() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept + ["-NopeSimulatedSceneInactive"])
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let record = shareSheetRecord(app)
        notify_post("com.photivra.nope.debug.simulatedSceneInactive")
        settle()
        XCTAssertTrue(record.exists, "the share sheet stays while the scene is inactive")
        notify_post("com.photivra.nope.debug.simulatedSceneActive")
        settle()
        XCTAssertTrue(record.exists, "the share sheet is still there once the scene is active again")
        closeShareSheet(app)
    }

    // MARK: - Unavailable, and the Lock Screen camera

    @MainActor
    func testShareIsUnavailableOnceTheFilesAreReleased() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept)
        takeAPhotoAndWait(app, for: "Saved")
        // A memory warning releases the held files and keeps the record (decision 36); leaving
        // the foreground drops the record too (issue #327).
        simulateMemoryWarning()
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10))
        thumbnail.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 10))
        settle()
        let share = shareButton(app)
        XCTAssertTrue(share.exists, "Share… stays in place, dimmed")
        XCTAssertFalse(share.isEnabled)
        // The preview went too, so the fallback's one sentence says where to share from, and no
        // note line repeats it (issue #263; release-1.1-final.md, 35.4).
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(
            (photo.value as? String ?? "").contains(
                "To see this one in full or share it, open the Photos app. The When Sharing setting doesn't apply to photos shared from there."),
            photo.value as? String ?? "")
        XCTAssertFalse(shareElement(app, "viewer.share.unavailable").exists)
        try audit(app, checksContrast: !isPad)
    }

    /// Share… is available on the newest frame of an exposure bracket: series frames hold their
    /// files as single photos do (the owner's decision of 2026-12-09, item 32). Before, the viewer
    /// said string 106, "no longer holds this photo's file", on a frame just taken.
    @MainActor
    func testShareIsAvailableOnTheNewestBracketFrame() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept)
        chooseBracket(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(bracketLastPhoto(app, says: "Saved"))
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10))
        thumbnail.tap()
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(photo.appears(timeout: 10))
        XCTAssertTrue(photo.label.hasPrefix("Photo 3 of 3."), "the viewer shows the bracket's newest frame: \(photo.label)")
        settle()
        let share = shareButton(app)
        XCTAssertTrue(share.appears(timeout: 5), "the viewer has Share…")
        XCTAssertTrue(share.isEnabled, "Share… is available on the bracket's newest frame")
        XCTAssertFalse(shareElement(app, "viewer.share.unavailable").exists)
    }

    @MainActor
    func testTheLockScreenCameraHasNoShare() throws {
        let app = launch("manual", extraArguments: Self.shareNothingKept + ["-NopeSimulatedLockScreenCamera"])
        takeAPhotoAndOpenTheViewer(app)
        XCTAssertTrue(app.buttons["Photo Details"].exists)
        XCTAssertFalse(app.buttons["viewer.share"].exists)
        XCTAssertFalse(shareElement(app, "viewer.share.unavailable").exists)
    }

    // MARK: - Night Mode, the largest text size, right to left

    @MainActor
    func testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize, Self.rightToLeft] {
            let app = launch(
                "manual", extraArguments: arguments + Self.detailsKept + Self.signingOn + Self.whenSharing("askEachTime"))
            takeAPhotoAndOpenTheViewer(app)
            let isLargest = arguments == Self.largestTextSize
            try audit(app, checksDynamicType: isLargest, checksContrast: !isPad)
            tapShare(app)
            let without = shareElement(app, "share.step.withoutOptionalDetails")
            XCTAssertTrue(without.appears(timeout: 5))
            XCTAssertTrue(without.label.contains("It has no date and no signature."), "the option isn't cut: \(without.label)")
            if arguments == Self.nightModeOn {
                settle()
                XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the share step isn't red")
            }
            try audit(app, afterScrolling: isLargest, checksDynamicType: isLargest, checksContrast: !isPad)
            without.tap()
            let proceed = revealShareElement(app, "share.continue")
            proceed.tap()
            XCTAssertTrue(shareElement(app, "share.summary.title").appears(timeout: 15))
            let stays = revealShareElement(app, "share.summary.whatStays")
            XCTAssertTrue(stays.label.hasSuffix("The picture itself is not changed."), "the summary isn't cut: \(stays.label)")
            if arguments == Self.nightModeOn {
                settle()
                XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the summary isn't red")
            }
            try audit(app, afterScrolling: true, checksDynamicType: isLargest, checksContrast: !isPad)
            app.terminate()
        }
    }
}
