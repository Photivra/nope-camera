import XCTest

/// UI tests for the 1.0.0 Settings structure and its sheets (`docs/design/BUILD-SPEC.md`, 3.9
/// and 3.10, chunk G): the root rows and their order, Details in Each File, HEIF and JPEG
/// Copies, search with keywords and camera pointers, Show Processed Marker, Red Viewfinder,
/// presets with the More menu and the delete confirmation, and the night mode rule for the
/// iPad popover. Each screen is audited at the default and largest text sizes, right to left
/// and in night mode.
///
/// Most tests use the "denied" scenario, where the Settings button sits above the camera
/// content in every layout; the Processed marker test needs a ready camera without RAW.
extension NopeAppUITests {
    /// Opens Settings: from the Settings button where there is one, otherwise from Q.
    @MainActor
    func openSettingsScreen(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let settings = app.buttons["Settings"]
        if !settings.appears(timeout: 10) {
            let quick = app.buttons["Quick Menu"]
            XCTAssertTrue(quick.appears(timeout: 5), "no Settings button and no Q", file: file, line: line)
            quick.tap()
            XCTAssertTrue(settings.appears(timeout: 5), file: file, line: line)
        }
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), file: file, line: line)
    }

    /// The Settings element with an identifier, scrolled wholly into view: down the list until
    /// it is found or the list stops moving, then back up the same way. A row that is partly in
    /// view and fits is moved to the list's middle by a slow, held drag instead.
    ///
    /// The search doesn't count drags. At the largest text size the list is many screens long
    /// (the Pinch row alone is about 1,000 points high), and an audit's text size changes can
    /// leave it scrolled anywhere, so a fixed number of drags stopped short of rows near the top.
    /// The list has stopped moving when its first visible part and that part's frame are the same
    /// before and after a drag (``settingsListPosition(_:)``), for three drags in a row. One drag is
    /// not enough: in CI (run 51140403445, iPad, the largest text size) the position read the same
    /// after a drag that the recording shows moved the list by about 450 points, and the search
    /// ended far from the list's top. ``maximumSettingsDrags`` only bounds a list that never
    /// reports a position.
    @MainActor @discardableResult
    func settingsElement(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        scrollSettings(app, to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch)
    }

    /// The title of the page the last row of the Photos group opens.
    static let allPhotoSettingsTitle = "All Photo Settings"

    /// The rows of the All Photo Settings page, which were rows of the Settings list before 1.3.0.
    static let rowsOnAllPhotoSettings: Set<String> = [
        "settings.copies", "settings.photoSize", "settings.mirrorFrontCamera",
        "settings.shootingModes", "settings.shutterSound", "settings.opticalStabilization", "settings.fastShutter",
        "settings.showProcessedMarker", "settings.showNoRAWOnLensButtons",
        "settings.showSteadyHint", "settings.liveActivity", "settings.cleanViewScopes", "settings.cleanViewGuides",
    ]

    /// Opens All Photo Settings, the last row of the Photos group, from the Settings list; does
    /// nothing when the page is open already.
    ///
    /// - Parameter app: The app, on the Settings list or on All Photo Settings.
    @MainActor
    func openAllPhotoSettings(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let bar = app.navigationBars[Self.allPhotoSettingsTitle]
        guard !bar.exists else { return }
        settingsElement(app, "settings.allPhotoSettings").tap()
        XCTAssertTrue(bar.appears(timeout: 10), "All Photo Settings didn't open", file: file, line: line)
    }

    /// Goes back from All Photo Settings to the Settings list, which has the Done button; does
    /// nothing on the list.
    ///
    /// - Parameter app: The app, on All Photo Settings or on the Settings list.
    @MainActor
    func leaveAllPhotoSettings(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let bar = app.navigationBars[Self.allPhotoSettingsTitle]
        guard bar.exists else { return }
        app.backButton.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "Back didn't return to Settings", file: file, line: line)
    }

    /// A row that the Settings list shows or, for one of ``rowsOnAllPhotoSettings``, that the All
    /// Photo Settings page shows, opened first from the list unless it is open already. Scrolled
    /// into view as ``settingsElement(_:_:)`` does.
    ///
    /// - Parameters:
    ///   - app: The app, on the Settings list or on All Photo Settings.
    ///   - identifier: The row's identifier.
    /// - Returns: The row.
    @MainActor @discardableResult
    func settingsListElement(
        _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        if Self.rowsOnAllPhotoSettings.contains(identifier) {
            openAllPhotoSettings(app, file: file, line: line)
        }
        return settingsElement(app, identifier)
    }

    /// Goes back from All Photo Settings to the Settings list, after a row of
    /// ``rowsOnAllPhotoSettings``; does nothing after any other row.
    ///
    /// - Parameters:
    ///   - app: The app, on All Photo Settings or on the Settings list.
    ///   - identifier: The row that was shown or opened.
    @MainActor
    func leaveAllPhotoSettings(
        _ app: XCUIApplication, after identifier: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        guard Self.rowsOnAllPhotoSettings.contains(identifier) else { return }
        let bar = app.navigationBars[Self.allPhotoSettingsTitle]
        XCTAssertTrue(bar.appears(timeout: 10), "Back didn't return to All Photo Settings", file: file, line: line)
        app.backButton.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "Back didn't return to Settings", file: file, line: line)
    }

    /// Scrolls the open Settings page to an element as ``settingsElement(_:_:)`` does, for an
    /// element found another way (a switch inside a row): in view below the navigation bar
    /// (``isInSettingsView(_:in:list:)``).
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - element: The element.
    /// - Returns: The element.
    @MainActor @discardableResult
    func scrollSettings(_ app: XCUIApplication, to element: XCUIElement) -> XCUIElement {
        let list = settingsList(app)
        // Read from a snapshot, which fails without failing the test (``settingsList(_:)``).
        let frame = (try? list?.snapshot())?.frame ?? app.windows.firstMatch.frame
        let origin = app.asHeld.coordinate(withNormalizedOffset: .zero)
        func point(_ fraction: CGFloat) -> XCUICoordinate {
            origin.withOffset(CGVector(dx: frame.midX, dy: frame.minY + frame.height * fraction))
        }
        for towardEnd in [true, false] {
            var drags = 0
            var unmovedDrags = 0
            var position = settingsListPosition(list)
            // Below the navigation bar, which the iPad popover's list runs under.
            while !isSettledInSettingsView(element, in: app, list: frame, listElement: list)
                && drags < Self.maximumSettingsDrags {
                let visible = visibleSettingsFrame(frame, in: app)
                let row = element.exists ? element.frame : .null
                if !row.isNull, row.height < visible.height, row.intersects(visible) {
                    // Partly in view and short enough to fit: a slow drag that ends held, so the
                    // list doesn't coast, moves the row's middle to the list's. A row 486 points
                    // tall in the 720-point iPad popover (Keep Night Mode After Astro at the
                    // largest text size) has only 234 points to land in, and a plain drag, which
                    // coasts about 375 points, stepped over them each way.
                    let shift = max(-0.4, min(0.4, (visible.midY - row.midY) / frame.height))
                    point(0.5).press(
                        forDuration: 0.05, thenDragTo: point(0.5 + shift), withVelocity: .slow, thenHoldForDuration: 0.3)
                } else {
                    // After a drag that didn't move the list, from another place: a drag that starts on
                    // a row with a menu can open the menu instead, and the next one only closes it
                    // (Last Photo Opens, right to left, build run 52138370497).
                    let shift = unmovedDrags == 0 ? 0 : 0.15
                    point((towardEnd ? 0.7 : 0.4) - shift)
                        .press(forDuration: 0.05, thenDragTo: point((towardEnd ? 0.4 : 0.7) - shift))
                }
                drags += 1
                let next = settingsListPosition(list)
                if let next, next == position {
                    unmovedDrags += 1
                    // The position is logged, so a search that ends early shows what it read.
                    XCTContext.runActivity(named: "Settings list read as not moved, \(unmovedDrags) in a row: \(next)") { _ in }
                    if unmovedDrags == Self.unmovedDragsAtTheEnd { break }
                } else {
                    unmovedDrags = 0
                }
                position = next
            }
        }
        return element
    }

    /// Whether an element is in view (``isInSettingsView(_:in:list:)``) once the list has stopped
    /// moving: its position (``settingsListPosition(_:)``) read the same twice, a short pause
    /// apart, for up to ``settingsListSettleTimeout``. On the Mac (1.2.0 groups UD and A7,
    /// testSettingsRowsAlignAtTheLargestTextSize, under the load of a full run) the Viewfinder
    /// Overlays row read as in view after a drag, and its screenshot then showed only its top
    /// 14 points on screen, so the list had moved between the two reads; our assumption is that
    /// it was still settling. A list that is still moving is read again.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - app: The app.
    ///   - list: The list's frame.
    ///   - listElement: The list, whose position is read.
    /// - Returns: `false` when the element is not in view after the list stopped, or the list
    ///   didn't stop in time.
    @MainActor
    func isSettledInSettingsView(
        _ element: XCUIElement, in app: XCUIApplication, list: CGRect, listElement: XCUIElement?
    ) -> Bool {
        // Two readings 0.25 s apart, with no fixed wait of its own (issue #334).
        let stopped = waitUntilUnchanged(timeout: .seconds(Self.settingsListSettleTimeout), interval: .milliseconds(250)) {
            settingsListPosition(listElement)
        }
        return stopped && isInSettingsView(element, in: app, list: list)
    }

    /// The most drags ``settingsElement(_:_:)`` makes in one direction: enough for the longest
    /// Settings page at the largest text size (each drag moves about 240 points) when the list
    /// reports no position, and a bound against a list that never stops moving.
    static let maximumSettingsDrags = 80

    /// How many drags in a row must leave the list where it was before ``settingsElement(_:_:)``
    /// and ``open(_:row:)`` take it to be at its end.
    static let unmovedDragsAtTheEnd = 3

    /// Where a list is scrolled to: the identifier, label and frame of its first visible part, read
    /// in one snapshot. On iPad that part can be a whole section, thousands of points tall. `nil`
    /// when there is no list or it can't be read.
    @MainActor
    func settingsListPosition(_ list: XCUIElement?) -> String? {
        guard let list, let snapshot = try? list.snapshot() else { return nil }
        guard let first = snapshot.children.first(where: { !$0.frame.isEmpty }) else { return nil }
        return "\(first.identifier)|\(first.label)|\(first.frame)"
    }

    /// Types a search into the Settings search field.
    @MainActor
    func searchSettings(_ app: XCUIApplication, for text: String) {
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        field.tap()
        // Return ends editing, so the keyboard and its bar are gone before an audit.
        field.typeText(text + "\n")
    }

    /// Flips a Settings switch: the system switch inside a row, or, in night mode, the row
    /// itself, which is the switch (`NightModeSwitch`).
    @MainActor
    func flipSwitch(_ row: XCUIElement) {
        let inner = row.switches.firstMatch
        if inner.exists { inner.tap() } else { row.tap() }
    }

    @MainActor
    func testRedViewfinderAlwaysShown() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        let red = settingsElement(app, "settings.redViewfinder")
        XCTAssertTrue(red.exists, "Red Viewfinder is shown with Night Mode off")
        XCTAssertTrue(red.label.contains("In Night Mode"), red.label)
        // Scrolled: rows under the translucent bar are judged as the other Settings tests do.
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testDetailsInEachPhotoPage() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        let row = settingsElement(app, "settings.details")
        XCTAssertTrue(row.label.contains("Fewest Details"), row.label)
        row.tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        XCTAssertTrue(app.switches["Remove All Optional Details"].exists)
        XCTAssertTrue(app.staticTexts["Date and Time"].exists || app.staticTexts["DATE AND TIME"].exists)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        // The switches about time are together, above Other Details.
        let timeZone = settingsElement(app, "settings.details.timeZone")
        let subSecond = app.descendants(matching: .any).matching(identifier: "settings.details.subSecondTime").firstMatch
        XCTAssertLessThan(subSecond.frame.minY, timeZone.frame.minY, "Sub-Second Time is right above Time Zone")
        settingsElement(app, "settings.details.cameraMakeAndModel")
        XCTAssertTrue(app.staticTexts["Other Details"].exists || app.staticTexts["OTHER DETAILS"].exists)
        // Location turns the master switch off, and the row says so.
        let location = settingsElement(app, "settings.details.location")
        XCTAssertTrue(location.exists)
        location.switches.firstMatch.tap()
        waitUntil(timeout: .seconds(5)) { (location.switches.firstMatch.value as? String) == "1" }
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        let changed = settingsElement(app, "settings.details")
        XCTAssertTrue(changed.label.contains("Custom, Location On"), changed.label)
    }

    /// The Copyright Line switch shows its text field with the example to copy, and what is typed is kept. A UI test because
    /// only the running app shows the field and its keyboard; the rules are in `CopyrightLineTests`.
    @MainActor
    func testTheCopyrightLineIsTypedAndKept() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        let field = app.descendants(matching: .any).matching(identifier: "settings.details.copyrightLine.text").firstMatch
        let row = settingsElement(app, "settings.details.copyrightLine")
        XCTAssertFalse(field.exists)
        row.switches.firstMatch.tap()
        XCTAssertTrue(field.appears(timeout: 5))
        // The example to copy stands under the empty field, and leaves once there is a line. The list
        // has no element for a line below its edge, so the search scrolls to it.
        let sample = settingsElement(app, "settings.details.copyrightLine.sample")
        XCTAssertTrue(sample.appears(timeout: 5))
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // The audit scrolled the list, which drops a field that is out of view.
        settingsElement(app, "settings.details.copyrightLine.text").tap()
        field.typeText("Ada Lovelace\n")
        waitUntil(timeout: .seconds(5)) { (field.value as? String) == "Ada Lovelace" }
        XCTAssertFalse(sample.exists)
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        settingsElement(app, "settings.details").tap()
        XCTAssertEqual(settingsElement(app, "settings.details.copyrightLine.text").value as? String, "Ada Lovelace")
    }

    @MainActor
    func testDetailsInEachPhotoAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize)
        openSettingsScreen(app)
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        settingsElement(app, "settings.details.colorSpaceTags")
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    @MainActor
    func testCopiesPageWithRAWOnly() throws {
        let app = launch("denied", extraArguments: Self.rawOnly)
        openSettingsScreen(app)
        let row = settingsListElement(app, "settings.copies")
        XCTAssertTrue(row.label.contains("Not Saved"), row.label)
        row.tap()
        XCTAssertTrue(app.navigationBars["HEIF and JPEG Copies"].appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "No HEIF or JPEG copy is saved now").exists)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        // Editable with RAW only: a file option changes, and Restore Defaults appears.
        XCTAssertFalse(app.buttons["Restore Defaults"].exists)
        let colorSpace = settingsElement(app, "settings.copies.colorSpace")
        // The menu opens from its value, a button inside the row.
        let menu = colorSpace.buttons.firstMatch
        if menu.exists { menu.tap() } else { colorSpace.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.85)).tap() }
        let sRGB = app.buttons["sRGB"]
        XCTAssertTrue(sRGB.appears(timeout: 5), colorSpace.debugDescription)
        sRGB.tap()
        let restore = settingsElement(app, "settings.copies.restoreDefaults")
        XCTAssertTrue(restore.exists)
        restore.tap()
        XCTAssertFalse(app.buttons["Restore Defaults"].appears(timeout: 2))
    }

    @MainActor
    func testCopiesPageAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize)
        openSettingsScreen(app)
        settingsListElement(app, "settings.copies").tap()
        XCTAssertTrue(app.navigationBars["HEIF and JPEG Copies"].appears(timeout: 5))
        settingsElement(app, "settings.copies.colorSpace")
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    @MainActor
    func testSettingsSearchFindsLocationByKeyword() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        searchSettings(app, for: "gps")
        let result = app.buttons["settings.search.settings.details.location"]
        XCTAssertTrue(result.appears(timeout: 5))
        XCTAssertTrue(result.label.contains("Location"), result.label)
        XCTAssertTrue(result.label.contains("Details in Each File"), result.label)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        result.tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "settings.details.location").firstMatch.appears(timeout: 5))
        // Going back shows the same search: its text and results
        // (docs/design/night-search-field.md, section 3).
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertTrue(result.appears(timeout: 5), "the results are kept on going back")
        XCTAssertEqual(app.searchFields.firstMatch.value as? String, "gps")
    }

    @MainActor
    func testSettingsSearchPointsToCamera() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        searchSettings(app, for: "manual")
        let pointer = app.descendants(matching: .any).matching(identifier: "settings.search.camera.manualControls").firstMatch
        XCTAssertTrue(pointer.appears(timeout: 5))
        XCTAssertTrue(pointer.label.contains("On the camera, beside the lenses"), pointer.label)
        XCTAssertNotEqual(pointer.elementType, .button, "a pointer doesn't navigate")
        XCTAssertFalse(app.buttons["settings.search.camera.manualControls"].exists)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        // "reset" finds Presets and Restore Defaults.
        let field = app.searchFields.firstMatch
        field.tap()
        field.buttons.firstMatch.tap()
        // In the iPad popover, clearing the field ends the search and the keyboard leaves; tapping
        // the field again gives it the focus on both devices.
        field.tap()
        field.typeText("reset\n")
        XCTAssertTrue(app.buttons["settings.search.settings.presets"].appears(timeout: 5))
        XCTAssertTrue(app.buttons["settings.search.settings.copies.restoreDefaults"].exists)
    }

    /// The catalog keys that carry a context prefix ("Drive strip: Burst") and an English value
    /// that differs ("Burst"). A label that starts with one of them is a missing string.
    static let keyPrefixes = [
        "Search keywords", "Assistant action", "Photo details", "Drive strip", "Bracket details",
        "Photo Format sheet", "EXIF program", "Bracket type", "Burst speed", "EXIF metering", "Fast shutter",
        "Flash pill", "Manual Controls button", "Photo size", "Bracket card", "Bracket Settings", "Focus dial",
        "Settings presets", "Settings section", "Details in each photo", "Processed marker", "Viewer status",
        "Ask First",
    ]

    /// Release 1.0.0 ships in English only (issue #86): with Spanish as the device's language
    /// the app falls back to English, the development language, and no text shows a catalog key.
    @MainActor
    func testSpanishDeviceLanguageFallsBackToEnglish() throws {
        let app = launch("manual", extraArguments: ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20), "the camera isn't in English")
        expectNoCatalogKeys(app, "camera")
        openSettingsScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        expectNoCatalogKeys(app, "Settings")
        searchSettings(app, for: "gps")
        XCTAssertTrue(app.buttons["settings.search.settings.details.location"].appears(timeout: 5))
        expectNoCatalogKeys(app, "search results")
    }

    /// Fails when any element's label starts with a prefixed catalog key (``keyPrefixes``).
    @MainActor
    func expectNoCatalogKeys(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        for prefix in Self.keyPrefixes {
            let keys = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", prefix + ": "))
            XCTAssertEqual(keys.count, 0, "\(screen): a missing string shows its key \(prefix): …", file: file, line: line)
        }
    }

    @MainActor
    func testSettingsSearchNoResults() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        searchSettings(app, for: "zqxj")
        XCTAssertTrue(element(app, containing: "No Results").appears(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testShowProcessedMarkerSwitch() throws {
        let app = launch("noRAW")
        openSettingsScreen(app)
        // On All Photo Settings since 1.3.0, with the other rows on what the screen shows for photos.
        let marker = settingsListElement(app, "settings.showProcessedMarker")
        XCTAssertTrue(marker.exists, "Show Processed Marker is offered on a device with a lens without RAW")
        XCTAssertTrue(marker.label.hasPrefix("Show Processed Marker"), marker.label)
        let toggle = marker.switches.firstMatch
        let before = toggle.value as? String
        toggle.tap()
        XCTAssertNotEqual(toggle.value as? String, before)
        // Scrolled: rows under the translucent bar are judged as the other Settings tests do.
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // Photo Size is on All Photo Settings, the Photos group's last row.
        XCTAssertTrue(settingsListElement(app, "settings.photoSize").exists, "Photo Size is offered for a lens without RAW")
    }

    @MainActor
    func testDeletePresetAsksFirst() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        settingsElement(app, "settings.presets").tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        savePreset(app, named: "Street")
        let more = app.buttons["More for Street"]
        XCTAssertTrue(more.appears(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)

        // Rename opens the Rename Preset page, which has no Delete button.
        more.tap()
        app.buttons["Rename"].tap()
        XCTAssertTrue(app.navigationBars["Rename Preset"].appears(timeout: 5))
        XCTAssertFalse(app.buttons["Delete Preset"].exists)
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))

        // Delete asks first; Cancel keeps the preset.
        more.tap()
        app.buttons["Delete"].tap()
        let confirm = app.buttons["Delete Preset"]
        XCTAssertTrue(confirm.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Delete “Street”?").exists)
        // The confirmation is the system's own; it isn't audited here.
        let cancel = app.buttons["Cancel"]
        if cancel.exists {
            cancel.tap()
        } else {
            // An iPad popover has no Cancel button: tapping outside it cancels.
            app.otherElements["PopoverDismissRegion"].firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Street"].appears(timeout: 5))
        more.tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(confirm.appears(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.buttons["Street"].waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSettingsRedesignAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize)
        openSettingsScreen(app)
        settingsElement(app, "settings.redViewfinder")
        try audit(app, afterScrolling: true, checksContrast: !isPad)
        searchSettings(app, for: "flash")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "settings.search.camera.flash").firstMatch.appears(timeout: 5))
        try audit(app, checksContrast: !isPad)
    }

    @MainActor
    func testSettingsRedesignRightToLeft() throws {
        let app = launch("denied", extraArguments: Self.rightToLeft)
        openSettingsScreen(app)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        searchSettings(app, for: "gps")
        XCTAssertTrue(app.buttons["settings.search.settings.details.location"].appears(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.buttons["settings.search.settings.details.location"].tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testSettingsRedesignInNightMode() throws {
        let app = launch("denied", extraArguments: ["-NopeSettings.isNightModeOn", "YES"])
        openSettingsScreen(app)
        settingsListElement(app, "settings.copies").tap()
        XCTAssertTrue(app.navigationBars["HEIF and JPEG Copies"].appears(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        leaveAllPhotoSettings(app, after: "settings.copies")
        // Night Mode has the app's own red search field (issue #88) instead of the system's,
        // which iOS draws as gray glass. Turning Night Mode off brings the system field back,
        // and the Night Mode row, whose switch was just used, stays in view.
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertFalse(systemSearchField(app).exists, "no system search field in Night Mode")
        XCTAssertTrue(nightSearchField(app).exists, "the red search field in Night Mode")
        let nightMode = settingsElement(app, "settings.nightMode")
        flipSwitch(nightMode)
        XCTAssertTrue(systemSearchField(app).appears(timeout: 5), "the system field returns when Night Mode is off")
        XCTAssertFalse(nightSearchField(app).exists)
        settle()
        XCTAssertTrue(nightMode.exists && nightMode.isHittable, "the Night Mode row stays in view")
        searchSettings(app, for: "manual")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "settings.search.camera.manualControls").firstMatch.appears(timeout: 5))
    }

    /// On iPad, turning Night Mode on while the Settings popover is open moves Settings to the
    /// night-mode sheet at once (owner decision of 2026-11-17).
    @MainActor
    func testNightModeInTheSettingsPopoverSwitchesToTheSheet() throws {
        try XCTSkipUnless(isPad, "Settings is a popover only in a regular-width window")
        let app = launch("denied")
        openSettingsScreen(app)
        // The popover hangs from the Settings button at the window's top; the sheet is centered
        // lower in the window.
        let bar = app.navigationBars["Settings"]
        let window = app.windows.firstMatch.frame
        XCTAssertLessThan(bar.frame.minY, window.height * 0.1, "Settings opens as a popover")
        flipSwitch(settingsElement(app, "settings.nightMode"))
        // Read in one snapshot: the bar is replaced while Settings moves to the sheet.
        waitUntil(timeout: .seconds(5)) { ((try? bar.snapshot())?.frame.minY ?? 0) > window.height * 0.1 }
        XCTAssertTrue(bar.exists, "Settings stays open")
        XCTAssertGreaterThan(bar.frame.minY, window.height * 0.1, "Settings is now the night-mode sheet")
        try audit(app, checksDynamicType: false, checksContrast: false)
    }
}
