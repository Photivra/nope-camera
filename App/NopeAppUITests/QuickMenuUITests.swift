import XCTest

/// UI tests for Q, the quick menu (docs/design/BUILD-SPEC.md, 3.6): the panel of tiles, its
/// menus and foot, and the list at accessibility text sizes, with accessibility audits at the
/// default and largest text sizes, right to left, in night mode and with double-length text.
/// Added for 1.1.0's final build (`docs/design/release-1.1-final.md`): the Light Meter tile
/// (issue #245, section 22) and the space above the foot (issue #248, section 23).
extension NopeAppUITests {
    /// The tiles' identifiers in display order (``QuickControls/builders``).
    static let quickTileOrder = [
        "flash", "light", "exposure", "closeUp", "farFocus", "fastShutter", "magnifier", "focusPeaking", "grid", "level",
        "liveReadout", "night", "lockControls", "lightMeter", "compare", "presets", "appearance",
    ]

    /// The launch arguments that turn manual controls on.
    static let quickManualOn = ["-NopeSettings.showsManualControls", "YES"]

    /// The launch arguments that turn night mode on.
    static let quickNightModeOn = ["-NopeSettings.isNightModeOn", "YES"]

    /// The launch arguments for Apple's double-length pseudo-language: every localized string is
    /// shown twice ("Grid Grid"), which stands in for a long language while the app ships in
    /// English only. Xcode's App Language option "Double-Length Pseudolanguage" sets the same.
    static let quickDoubleLength = ["-NSDoubleLocalizedStrings", "YES"]

    /// The Q button, by its identifier, or by its name where the layout doesn't set one.
    @MainActor
    func quickMenuButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'quickMenuButton' OR label == 'Quick Menu'")).firstMatch
    }

    /// Opens Q and returns the panel (or the list at accessibility sizes).
    @MainActor
    @discardableResult
    func openQuickMenu(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let button = quickMenuButton(app)
        XCTAssertTrue(button.appears(timeout: 20), file: file, line: line)
        button.tap()
        let panel = app.descendants(matching: .any)["quickMenu"]
        XCTAssertTrue(panel.appears(timeout: 5), file: file, line: line)
        settle()
        attachQuickScreenshot("Q open")
        return panel
    }

    /// A tile by its item's identifier.
    @MainActor
    func quickTile(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.buttons["quick.\(id)"]
    }

    /// The identifiers of the tiles shown, in reading order: row by row, and within a row from
    /// the leading edge.
    @MainActor
    func shownQuickTiles(_ app: XCUIApplication, rightToLeft: Bool = false) -> [String] {
        let shown = Self.quickTileOrder.filter { quickTile(app, $0).exists }
        return shown.sorted { first, second in
            let a = quickTile(app, first).frame, b = quickTile(app, second).frame
            if abs(a.minY - b.minY) > 1 { return a.minY < b.minY }
            return rightToLeft ? a.maxX > b.maxX : a.minX < b.minX
        }
    }

    /// Attaches a screenshot to the test, kept for review.
    @MainActor
    func attachQuickScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Runs only the contrast audit, failing on any finding.
    @MainActor
    func auditContrastOnly(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        var issues: [XCUIAccessibilityAuditIssue] = []
        try app.performCompleteAccessibilityAudit(for: .contrast) { issue in
            issues.append(issue)
            return true
        }
        for issue in issues where issue.element != nil {
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }

    @MainActor
    func testQuickMenuTiles() throws {
        let app = launch("aids")
        let panel = openQuickMenu(app)
        XCTAssertTrue(quickMenuButton(app).isSelected)
        // The tiles keep the registry's order, in rows from the leading edge; nothing that moved
        // to the drive strip or the foot is a tile, and Far Focus waits for manual controls.
        let shown = shownQuickTiles(app)
        XCTAssertEqual(shown, Self.quickTileOrder.filter(shown.contains))
        XCTAssertTrue(shown.contains("focusPeaking"))
        XCTAssertFalse(shown.contains("farFocus"))
        XCTAssertFalse(app.buttons["quick.drive"].exists)
        XCTAssertFalse(app.buttons["quick.astro"].exists)
        // Three to a row at the default size, and every tile names its value.
        let first = quickTile(app, shown[0]).frame, third = quickTile(app, shown[2]).frame
        XCTAssertEqual(first.minY, third.minY, accuracy: 1)
        XCTAssertEqual(quickTile(app, "focusPeaking").value as? String, "Off")
        XCTAssertEqual(quickTile(app, "grid").value as? String, "Off")
        // The foot, under the tiles; the shutter row stays clear.
        let hide = app.buttons["quick.hideControls"], settings = app.buttons["quick.settings"]
        XCTAssertTrue(hide.exists && settings.exists)
        XCTAssertGreaterThan(hide.frame.minY, quickTile(app, shown.last!).frame.maxY)
        let shutter = app.buttons["Take Photo"].frame
        // Beside the picture the shutter may be level with the panel, never under it.
        XCTAssertTrue(
            hasControlsBesideThePicture(app) ? !panel.frame.intersects(shutter) : panel.frame.maxY <= shutter.minY,
            "Q's panel \(panel.frame) runs into the shutter \(shutter)")
        attachQuickScreenshot("Q, full auto")
        try audit(app)
        // Q closes it again; so do the shutter and a tap on the picture above the panel.
        quickMenuButton(app).tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
        openQuickMenu(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
        let reopened = openQuickMenu(app)
        // Halfway between the picture's top and the panel's; under the panel where it reaches past
        // the picture's top or leaves less than a fingertip there (an iPhone Duo with its controls
        // beside the picture).
        let viewfinder = app.otherElements["Viewfinder"].frame, panelFrame = reopened.frame
        let top = max(viewfinder.minY, app.buttons["Photo Format"].frame.maxY)
        let y = panelFrame.minY > top + 8 ? (top + panelFrame.minY) / 2 : (panelFrame.maxY + viewfinder.maxY) / 2
        // From the picture's own origin: on the iPhone Duo Simulator held turned, a point from the
        // app's origin lands elsewhere (iOS 27.2).
        app.otherElements["Viewfinder"].coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: viewfinder.width / 2, dy: y - viewfinder.minY)).tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testPresetsAndAppearanceTilesAddNoHeight() throws {
        // Issue #167 and decision 69: the Presets tile says "None" and the Appearance tile shows
        // no value, so their row is no taller than Q's shortest, in Standard and in a theme.
        for arguments in [[], ["-NopeSettings.appearance", "purpleAndYellow"]] {
            let app = launch("aids", extraArguments: arguments)
            openQuickMenu(app)
            let presets = quickTile(app, "presets")
            XCTAssertEqual(presets.value as? String, "None saved", "VoiceOver reads it in full")
            XCTAssertTrue(presets.label.hasPrefix("Presets"))
            let heights = shownQuickTiles(app).map { quickTile(app, $0).frame.height }
            XCTAssertGreaterThanOrEqual(heights.count, 12, "the scenario's tiles")
            // A row is as tall as its tallest tile; the row of Presets and Appearance is no
            // taller than the shortest row.
            XCTAssertEqual(quickTile(app, "presets").frame.height, heights.min()!, accuracy: 0.5, "\(heights)")
            XCTAssertEqual(quickTile(app, "appearance").frame.height, heights.min()!, accuracy: 0.5, "\(heights)")
            XCTAssertEqual(shownQuickTiles(app).last, "appearance")
            try auditContrastOnly(app)
            app.terminate()
        }
        // With one saved preset the tile says "1 Saved"; Settings' row keeps "None Saved" for none.
        let app = launch("aids")
        openSettings(app)
        XCTAssertTrue(element(app, containing: "None Saved").exists)
        open(app, row: "Presets")
        savePreset(app, named: "One")
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        app.buttons["Done"].tap()
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "presets").value as? String, "1 saved")
        XCTAssertTrue(element(app, containing: "1 Saved").exists, "the tile shows 1 Saved")
        let heights = shownQuickTiles(app).map { quickTile(app, $0).frame.height }
        XCTAssertEqual(quickTile(app, "presets").frame.height, heights.min()!, accuracy: 0.5, "\(heights)")
        XCTAssertEqual(quickTile(app, "appearance").frame.height, heights.min()!, accuracy: 0.5, "\(heights)")
    }

    @MainActor
    func testQuickMenuTogglesStayOpen() throws {
        let app = launch("aids")
        let panel = openQuickMenu(app)
        // A switch tile changes and the panel stays open.
        let level = quickTile(app, "level")
        level.tap()
        XCTAssertTrue(level.isSelected)
        XCTAssertEqual(level.value as? String, "On")
        XCTAssertTrue(panel.exists)
        let peaking = quickTile(app, "focusPeaking")
        peaking.tap()
        XCTAssertEqual(peaking.value as? String, "On")
        XCTAssertTrue(panel.exists)
        try audit(app)
        level.tap()
        peaking.tap()
        XCTAssertEqual(level.value as? String, "Off")
        // Hide Controls closes the panel and turns on clean view.
        app.buttons["quick.hideControls"].tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.appears(timeout: 5))
        show.tap()
        // Settings closes the panel and opens Settings.
        openQuickMenu(app)
        app.buttons["quick.settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
        XCTAssertFalse(panel.exists)
    }

    @MainActor
    func testQuickMenuMenuTile() throws {
        let app = launch("aids")
        let panel = openQuickMenu(app)
        // Grid is a menu of its styles; choosing one keeps the panel open and shows it.
        let grid = quickTile(app, "grid")
        grid.tap()
        let thirds = app.buttons["Thirds"]
        XCTAssertTrue(thirds.appears(timeout: 5))
        attachQuickScreenshot("Q, Grid menu")
        thirds.tap()
        XCTAssertTrue(panel.appears(timeout: 5))
        XCTAssertEqual(grid.value as? String, "Thirds")
        // Fast Shutter's value is the short form of the choice.
        let fastShutter = quickTile(app, "fastShutter")
        XCTAssertEqual(fastShutter.value as? String, "Standard")
        fastShutter.tap()
        let freeze = app.buttons["Freeze Motion (1/500 s)"]
        XCTAssertTrue(freeze.appears(timeout: 5))
        freeze.tap()
        XCTAssertEqual(fastShutter.value as? String, "1/500 s")
        attachQuickScreenshot("Q, tiles on")
        try audit(app)
        // Exposure is a button tile: it closes the panel and opens its dial.
        let exposure = quickTile(app, "exposure")
        XCTAssertTrue(exposure.exists)
        exposure.tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Reset Exposure"].exists || app.sliders.firstMatch.appears(timeout: 5))
    }

    /// With Q open, exactly one element is named "Settings", Q's row, and it opens Settings, so
    /// Voice Control's "Tap Settings" needs no numbers (docs/plans/1.1.0-final.md, 3.31, item 3).
    /// Q's row keeps the word it shows. On iPad the column's gear button is not a second
    /// "Settings" while Q is open beside it: it is hidden from assistive technologies, not renamed
    /// (no "App Settings"), and is named "Settings" again once Q closes; on
    /// iPhone the stacked layout has no gear, and Settings opens from Q.
    @MainActor
    func testQuickMenuOpenNamesOneControlSettings() throws {
        let app = launch("manual")
        // The elements Voice Control and VoiceOver offer by the name: not the text inside a
        // button, which has the button's frame and is read as part of it.
        let named = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == 'Settings' AND elementType != %d", XCUIElement.ElementType.staticText.rawValue))
        let namedButtons = app.buttons.matching(NSPredicate(format: "label == 'Settings'"))
        var panel = openQuickMenu(app)
        XCTAssertEqual(named.count, 1, "one element named Settings with Q open: \(named.debugDescription)")
        XCTAssertEqual(app.buttons["quick.settings"].label, "Settings", "Q's row keeps the word it shows")
        XCTAssertEqual(named.firstMatch.identifier, "quick.settings", "the one named Settings is Q's row")
        // The gear is hidden while Q is open, not given another name.
        XCTAssertFalse(app.buttons["App Settings"].exists, "the gear is renamed, not hidden")
        XCTAssertEqual(
            app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Settings'")).count, 1,
            "a second button with Settings in its name while Q is open")
        quickMenuButton(app).tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
        XCTAssertEqual(namedButtons.count, isPad ? 1 : 0, "with Q closed the column's gear is Settings again on iPad")
        // The one element named Settings opens Settings.
        panel = openQuickMenu(app)
        XCTAssertEqual(named.count, 1)
        XCTAssertEqual(named.firstMatch.identifier, "quick.settings")
        app.buttons["quick.settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "the element named Settings didn't open Settings")
    }

    @MainActor
    func testQuickMenuWithManualControls() throws {
        let app = launch("manual", extraArguments: Self.quickManualOn)
        openQuickMenu(app)
        let shown = shownQuickTiles(app)
        XCTAssertEqual(shown, Self.quickTileOrder.filter(shown.contains))
        // Exposure and Fast Shutter are full-auto controls; Focus Peaking stays.
        XCTAssertFalse(shown.contains("exposure"))
        XCTAssertFalse(shown.contains("fastShutter"))
        XCTAssertTrue(shown.contains("focusPeaking"))
        attachQuickScreenshot("Q, manual")
        try audit(app)
    }

    @MainActor
    func testQuickMenuLargestText() throws {
        let app = launch("aids", extraArguments: Self.largestTextSize)
        // The scrolling layout shows Q as a list with Done, ending with Hide Controls and
        // Settings, which is the only way to Settings there.
        let list = openQuickMenu(app)
        XCTAssertTrue(app.buttons["quick.done"].exists)
        XCTAssertTrue(quickTile(app, "exposure").appears(timeout: 5))
        attachQuickScreenshot("Q, largest text")
        try audit(app)
        let level = quickTile(app, "closeUp")
        level.tap()
        XCTAssertEqual(level.value as? String, "On")
        level.tap()
        app.buttons["quick.done"].tap()
        XCTAssertTrue(list.waitForNonExistence(timeout: 5))
        // On the list, not the app: on an open iPhone Duo a swipe of the app lands beside it (iOS 27.2 Simulator).
        let reopened = openQuickMenu(app)
        let settings = app.buttons["quick.settings"]
        var swipes = 0
        while !settings.isHittable && swipes < 8 {
            reopened.swipeUp()
            swipes += 1
        }
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
    }

    @MainActor
    func testQuickMenuRightToLeft() throws {
        let app = launch("aids", extraArguments: Self.rightToLeft)
        openQuickMenu(app)
        // Rows start at the trailing edge, which is on the right.
        let shown = shownQuickTiles(app, rightToLeft: true)
        XCTAssertEqual(shown, Self.quickTileOrder.filter(shown.contains))
        XCTAssertGreaterThan(quickTile(app, shown[0]).frame.minX, quickTile(app, shown[1]).frame.minX)
        attachQuickScreenshot("Q, right to left")
        try audit(app)
    }

    @MainActor
    func testQuickMenuNightMode() throws {
        let app = launch("aids", extraArguments: Self.quickNightModeOn)
        let panel = openQuickMenu(app)
        let night = quickTile(app, "night")
        XCTAssertTrue(night.isSelected)
        attachQuickScreenshot("Q, night mode")
        try audit(app)
        // Turning night mode off from its tile leaves the panel open.
        night.tap()
        XCTAssertFalse(night.isSelected)
        XCTAssertTrue(panel.exists)
        try audit(app)
    }

    @MainActor
    func testQuickMenuLongLanguage() throws {
        // The app ships in English only, so long text is tested with Apple's double-length
        // pseudo-language (every string twice, as Xcode's App Language option sets it), at the
        // largest size below the accessibility sizes, where the tiles are at their widest:
        // names and values wrap between words, nothing is cut, and the column count drops
        // rather than breaking a word. The second run adds right-to-left layout.
        let extraLarge = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]
        for (name, rightToLeft) in [("double length", false), ("double length, right to left", true)] {
            let direction = rightToLeft ? Self.rightToLeft : []
            let app = launch("aids", extraArguments: Self.quickDoubleLength + direction + extraLarge)
            openQuickMenu(app)
            let shown = shownQuickTiles(app, rightToLeft: rightToLeft)
            XCTAssertEqual(shown, Self.quickTileOrder.filter(shown.contains), name)
            // The pseudo-language is on: the tile's name is the English name twice.
            XCTAssertEqual(quickTile(app, "grid").label, "Grid Grid", name)
            attachQuickScreenshot("Q, \(name), extra large text")
            try audit(app)
        }
    }

    // MARK: - The Light Meter tile and the foot's space (issues #245, #248)

    /// The Light Meter tile: after Night Mode, no value, its hint; a tap closes Q and opens the
    /// Light Meter as a sheet with its own top bar (title, Help and Done); Done returns to the
    /// camera with Q closed. The tile adds no height (issue #167), with Manual Controls off and on.
    @MainActor
    func testLightMeterTileOpensTheLightMeter() throws {
        for manualOn in [false, true] {
            let app = launch("lightMeter", extraArguments: manualOn ? Self.quickManualOn : [])
            let panel = openQuickMenu(app)
            let context = manualOn ? "Manual Controls on" : "Manual Controls off"
            let shown = shownQuickTiles(app)
            XCTAssertEqual(shown, Self.quickTileOrder.filter(shown.contains), context)
            let index = try XCTUnwrap(shown.firstIndex(of: "lightMeter"), "\(context): no Light Meter tile")
            XCTAssertEqual(shown[index - 1], "night", context)
            XCTAssertLessThanOrEqual(shown.count, 15, context)
            let tile = quickTile(app, "lightMeter")
            XCTAssertEqual(tile.label, "Light Meter", context)
            XCTAssertEqual(tile.value as? String ?? "", "", "\(context): the tile shows a value")
            let heights = shown.map { quickTile(app, $0).frame.height }
            XCTAssertEqual(tile.frame.height, heights.min()!, accuracy: 0.5, "\(context): \(heights)")
            try audit(app)
            tile.tap()
            XCTAssertTrue(panel.waitForNonExistence(timeout: 5), "\(context): Q stays open")
            XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10), context)
            let done = app.buttons["lightMeter.done"]
            XCTAssertTrue(done.exists, "\(context): no Done in the sheet's top bar")
            attachQuickScreenshot("Light Meter from Q, \(context)")
            done.tap()
            XCTAssertTrue(app.navigationBars["Light Meter"].waitForNonExistence(timeout: 5), context)
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 5), context)
            XCTAssertFalse(app.descendants(matching: .any)["quickMenu"].exists, "\(context): Q came back")
            app.terminate()
        }
    }

    /// How far apart two rectangles are, along whichever axis separates them: the iPhone's camera
    /// layout stays upright when the phone turns, and XCUITest then reports frames in the turned
    /// coordinates, so "under" may be along x.
    private func separation(_ a: CGRect, _ b: CGRect) -> CGFloat {
        max(b.minY - a.maxY, a.minY - b.maxY, b.minX - a.maxX, a.minX - b.maxX)
    }

    /// Hide Controls and Settings sit 16 points under the last row of tiles, which keep 8
    /// between them, and the panel shows everything without scrolling: upright and sideways, on
    /// iPhone and iPad (design 23), except sideways on the iPhone SE size (below). The `aids` scenario has 13 tiles in five rows of three, as
    /// many rows as the fullest set of 15.
    ///
    /// On an iPhone held sideways the foot is beside the tiles instead, 16 points away, its two
    /// buttons one above the other 8 points apart, symbols only, 44 points round, within the
    /// tiles' extent and level with the last row; the tiles keep their width, and the
    /// turned status keeps at least 120 points beside the panel (owner decisions of 2026-12-12).
    /// On the iPhone SE size (a 667-point window) that leaves room for two tiles to a row, and
    /// only there the tiles scroll, with the foot in view.
    @MainActor
    func testQuickMenuFootIsSixteenPointsUnderTheTiles() throws {
        let app = launch("aids")
        defer { XCUIDevice.shared.orientation = .portrait }
        var uprightTile = CGSize.zero
        var sidewaysTile: CGSize?
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft, .landscapeRight] {
            if orientation != .portrait { rotate(app, to: orientation) }
            let panel = openQuickMenu(app)
            let shown = shownQuickTiles(app)
            let context = "\(orientation.isLandscape ? "sideways \(orientation.rawValue)" : "upright"), \(shown.count) tiles"
            XCTAssertTrue(shown.contains("lightMeter"), context)
            let frames = shown.map { quickTile(app, $0).frame }
            let tiles = frames.dropFirst().reduce(frames[0]) { $0.union($1) }
            XCTAssertEqual(separation(frames[0], frames[1]), 8, accuracy: 0.5, "\(context): the gap between tiles")
            let hide = app.buttons["quick.hideControls"].frame, settings = app.buttons["quick.settings"].frame
            let measured = "panel \(panel.frame), tiles \(tiles), Hide Controls \(hide), Settings \(settings)"
            XCTAssertEqual(separation(tiles, hide), 16, accuracy: 0.5, "\(context): the foot's gap: \(measured)")
            let isBeside = !isPad && orientation.isLandscape
            let scrolls = isBeside && app.windows.firstMatch.frame.height < 700
            // The first tile in reading order (the panel's order, `quickTileOrder`), not
            // `shown[0]`, which is sorted by screen position and so, turned, is a tile of the
            // first or the last row depending on the way round.
            let firstID = Self.quickTileOrder.first(where: shown.contains) ?? shown[0]
            let first = quickTile(app, firstID).frame
            if orientation == .portrait { uprightTile = first.size }
            if isBeside {
                // Turned, so the tile's width is its height on screen. The foot beside them
                // doesn't shrink them: they keep the width they have with the foot under them in
                // a panel at most 372 points wide (`NopeSize.panelMaxWidth`, 108-point tiles), or
                // the upright width where that is narrower; and they are the same either way round.
                let keptWidth = min(uprightTile.width, (372 - 2 * 16 - 2 * 8) / 3)
                XCTAssertGreaterThanOrEqual(first.height, keptWidth - 0.5, "\(context): the tiles shrank: \(measured)")
                if let sideways = sidewaysTile {
                    XCTAssertEqual(first.height, sideways.height, accuracy: 0.5, "\(context): the tiles changed size: \(measured)")
                    XCTAssertEqual(first.width, sideways.width, accuracy: 0.5, "\(context): the tiles changed size: \(measured)")
                }
                sidewaysTile = first.size
                checkTheFootBesideTheTiles(
                    app, tiles: tiles, hide: hide, settings: settings, panel: panel.frame, scrolls: scrolls, context: "\(context): \(measured)")
            } else {
                // Settings is beside Hide Controls, or under it where both don't fit side by side
                // (375 points wide), 8 points apart as the foot's buttons are.
                let besideOrUnder = abs(settings.minY - hide.minY) < 0.5 ? separation(tiles, settings) - 8 : separation(hide, settings)
                XCTAssertEqual(besideOrUnder, 8, accuracy: 0.5, "\(context): Settings isn't with Hide Controls")
            }
            // Nothing is cut off, and a swipe in the panel moves nothing: it doesn't scroll. On
            // the iPhone SE size the tiles scroll sideways instead, and the foot stays.
            let inside = panel.frame.insetBy(dx: -0.5, dy: -0.5)
            XCTAssertTrue(inside.contains(hide) && inside.contains(settings), "\(context): the foot is cut off: \(measured)")
            XCTAssertTrue(app.windows.firstMatch.frame.contains(panel.frame), "\(context): the panel leaves the window: \(measured)")
            if scrolls {
                XCTAssertTrue(inside.contains(first), "\(context): the first tile \(first) is cut off: \(measured)")
                XCTAssertFalse(inside.contains(tiles), "\(context): every tile fits, so nothing scrolls: \(measured)")
                let footBefore = app.buttons["quick.settings"].frame
                // Drag (a swipe can be taken as a tap on the tile) away from the side the hidden
                // tiles are on, to bring them in: turned, the tiles scroll across the window.
                let awayFromHidden: CGFloat = tiles.minX < panel.frame.minX ? 160 : -160
                let start = quickTile(app, firstID).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: awayFromHidden, dy: 0)))
                // Q stays open (the drag isn't taken as a tap). Scrolled out of view, the tile
                // leaves the accessibility tree; either way it moved.
                XCTAssertTrue(panel.exists && app.buttons["quick.settings"].exists, "\(context): the drag closed Q")
                let after = quickTile(app, firstID)
                XCTAssertTrue(!after.exists || after.frame != first, "\(context): the tiles don't scroll: \(measured)")
                XCTAssertEqual(app.buttons["quick.settings"].frame, footBefore, "\(context): the foot scrolls with the tiles")
            } else {
                XCTAssertTrue(inside.contains(tiles), "\(context): a tile is cut off: \(measured)")
                panel.swipeUp()
                XCTAssertEqual(quickTile(app, firstID).frame, first, "\(context): the panel scrolls: \(measured)")
            }
            // On iPad upright the panel's bottom is level with Q's. Where it is too tall for that it starts
            // at the picture's top, under the status (`QuickPanelMetrics.columnTopInset`), and ends lower.
            if isPad, !orientation.isLandscape {
                let quick = quickMenuButton(app).frame, picture = app.otherElements["Viewfinder"].frame
                let bottom = max(quick.maxY, picture.minY + panel.frame.height)
                XCTAssertEqual(
                    panel.frame.maxY, bottom, accuracy: 0.5,
                    "\(context): Q's bottom \(quick.maxY), the picture's top \(picture.minY), \(measured)")
            }
            attachQuickScreenshot("Q's foot, \(context)")
            quickMenuButton(app).tap()
            XCTAssertTrue(panel.waitForNonExistence(timeout: 5))
        }
    }

    /// Checks Q's foot beside the tiles on an iPhone held sideways: both buttons 16 points from
    /// the tiles, 8 apart, 44 points round with their symbols only and still named for
    /// VoiceOver, within the tiles' extent and level with the last row (where the tiles scroll,
    /// 12 points from the panel's edge, where the last row is until they scroll); and the turned
    /// status keeps at least 120 points between the panel and the picture's far end, inside
    /// the overlay's 8-point padding.
    @MainActor
    private func checkTheFootBesideTheTiles(
        _ app: XCUIApplication, tiles: CGRect, hide: CGRect, settings: CGRect, panel: CGRect, scrolls: Bool, context: String
    ) {
        let picture = app.otherElements["Viewfinder"].frame
        let statusRoom = max(panel.minY - picture.minY, picture.maxY - panel.maxY) - 16
        XCTAssertGreaterThanOrEqual(statusRoom, 119.5, "\(context): the status has \(statusRoom) points beside Q, picture \(picture)")
        XCTAssertEqual(separation(tiles, settings), 16, accuracy: 0.5, "\(context): Settings isn't beside the tiles")
        XCTAssertEqual(separation(hide, settings), 8, accuracy: 0.5, "\(context): the foot's buttons aren't 8 apart")
        XCTAssertEqual(hide.width, settings.width, accuracy: 0.5, "\(context): the foot's buttons differ in size")
        XCTAssertEqual(hide.height, settings.height, accuracy: 0.5, "\(context): the foot's buttons differ in size")
        // The axis the foot is beside the tiles along, and the one its buttons share with them.
        let besideAlongX = hide.minX >= tiles.maxX - 0.5 || hide.maxX <= tiles.minX + 0.5
        let foot = hide.union(settings)
        // Within the tiles' extent, and level with the last row: Settings' far edge is the
        // tiles' far edge, beyond Hide Controls.
        // Where the tiles scroll, the last row is out of view, so the foot is measured against
        // the panel's edge, 12 points in.
        let end = scrolls ? panel.insetBy(dx: 12, dy: 12) : tiles
        if besideAlongX {
            XCTAssertTrue(foot.minY >= tiles.minY - 0.5 && foot.maxY <= tiles.maxY + 0.5, "\(context): the foot passes the tiles")
            let level = settings.minY > hide.minY ? abs(settings.maxY - end.maxY) : abs(settings.minY - end.minY)
            XCTAssertEqual(level, 0, accuracy: 0.5, "\(context): the foot isn't level with the last row")
        } else {
            XCTAssertTrue(foot.minX >= tiles.minX - 0.5 && foot.maxX <= tiles.maxX + 0.5, "\(context): the foot passes the tiles")
            let level = settings.minX > hide.minX ? abs(settings.maxX - end.maxX) : abs(settings.minX - end.minX)
            XCTAssertEqual(level, 0, accuracy: 0.5, "\(context): the foot isn't level with the last row")
        }
        for (name, frame) in [("Hide Controls", hide), ("Settings", settings)] {
            XCTAssertEqual(frame.width, 44, accuracy: 0.5, "\(context): \(name) isn't a 44-point symbol button")
            XCTAssertEqual(frame.height, 44, accuracy: 0.5, "\(context): \(name) isn't a 44-point symbol button")
        }
        XCTAssertEqual(app.buttons["quick.hideControls"].label, "Hide Controls", context)
        XCTAssertEqual(app.buttons["quick.settings"].label, "Settings", context)
    }

    /// The lengths, in points, of the runs of near-black pixels (the list's background, darker
    /// than a row's button) down one column of the screen between two heights.
    @MainActor
    private func backgroundRuns(x: CGFloat, from top: CGFloat, to bottom: CGFloat) throws -> [CGFloat] {
        settle()
        let image = XCUIScreen.main.screenshot().image
        let cgImage = try XCTUnwrap(image.cgImage)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let width = cgImage.width, height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        XCTAssertTrue(drawn)
        let column = min(max(Int(x * image.scale), 0), width - 1)
        var runs: [CGFloat] = [], run = 0
        for row in max(Int(top * image.scale), 0)..<min(Int(bottom * image.scale), height) {
            let index = (row * width + column) * 4
            // The background is black; a row's button is a gray of about 44 in each component.
            let isBackground = Int(bytes[index]) < 20 && Int(bytes[index + 1]) < 20 && Int(bytes[index + 2]) < 20
            if isBackground {
                run += 1
            } else if run > 0 {
                runs.append(CGFloat(run) / image.scale)
                run = 0
            }
        }
        return runs
    }

    /// In the list at the largest text size the Light Meter is a row in the same place, and Hide
    /// Controls and Settings are a group of their own 16 points under the tiles' rows, which are
    /// 8 apart (design 22 and 23).
    @MainActor
    func testQuickMenuListFootIsAGroupOfItsOwn() throws {
        let app = launch("aids", extraArguments: Self.largestTextSize)
        openQuickMenu(app)
        // The list's rows exist only while on screen: scroll to the Light Meter, then to the end.
        // Its place in the order is the grid's (`QuickControls.current`, one list for both),
        // checked by `QuickPanelTests` and `testLightMeterTileOpensTheLightMeter`.
        let light = quickTile(app, "lightMeter")
        var swipes = 0
        while !light.isHittable && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(light.isHittable, "no Light Meter row in the list")
        let settingsRow = app.buttons["quick.settings"]
        swipes = 0
        while !settingsRow.isHittable && swipes < 20 {
            app.swipeUp()
            swipes += 1
        }
        // XCUITest reports the rows with their insets, so the gaps are measured in the screen:
        // down a column through the middle of the rows, from Presets to Settings, the runs of the
        // list's background between the row buttons are 8 points (Presets to Appearance), 16
        // (Appearance to Hide Controls) and 8 (Hide Controls to Settings).
        let presets = quickTile(app, "presets").frame, settings = settingsRow.frame
        // The last three runs: a short row can scroll under the title, which adds a run above.
        let runs = try backgroundRuns(x: presets.midX, from: presets.midY, to: settings.midY)
        let gaps = Array(runs.suffix(3))
        XCTAssertGreaterThanOrEqual(runs.count, 3, "\(runs)")
        if gaps.count == 3 {
            XCTAssertEqual(gaps[0], 8, accuracy: 1, "rows of the tiles' group: \(gaps)")
            XCTAssertEqual(gaps[1], 16, accuracy: 1, "the gap between the groups: \(gaps)")
            XCTAssertEqual(gaps[2], 8, accuracy: 1, "rows of the foot's group: \(gaps)")
        }
        attachQuickScreenshot("Q list, the foot's group")
        try audit(app)
    }
}
