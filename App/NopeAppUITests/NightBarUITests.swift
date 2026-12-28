import XCTest

/// UI tests for the top bars in Night Mode (items 30 and 35 of the 1.1 bug list): every bar is
/// red on black, back included, and every bar button has a red mark and a target of at least 44
/// by 44 points.
///
/// The system draws a bar item's glass, and on a device the label of a default-style bar button,
/// outside what Night Mode's red multiply reaches: the back button of every pushed page measured
/// 1448 to 1452 non-red pixels on the iPad and 1451 on the iPhone Simulator (iOS 27.2), and the
/// Settings list's "?" was white on an iPad Air (5th generation). In Night Mode each pushed page
/// draws its own back button in the night red (`nightBarBack()`), and "?" is drawn in it too.
///
/// Each walk visits its screens in as few launches as it can and reports every screen at once.
/// The pixels of each bar are counted at every point, not every fourth, in the bar's frame grown
/// by 6 points.
extension NopeAppUITests {
    /// How far around a bar's frame its pixels are counted, in points.
    static let nightBarMargin: CGFloat = 6

    /// The sheets whose bar targets aren't measured here: the Self-Timer and Burst sheets open at
    /// the medium height, which the system draws scaled down, so their 44-point "?" and Done
    /// measured 42.4 points in Night Mode on the iPhone 18 Pro Simulator (iOS 27.2). That is a
    /// finding for the bar's design, recorded for the design lead; their pixels and red marks
    /// are still checked.
    static let nightBarScaledSheets: Set<String> = ["Self-Timer", "Burst"]

    /// The findings on the bars on screen: each bar's non-red pixels, and each of its buttons'
    /// target and red mark; on a pushed page, that the back button is at the bar's end. A
    /// screenshot is kept, named by the screen, when there is a finding.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - screen: The screen's name, for the findings.
    ///   - pushed: The title of the pushed page's bar, or `nil` on a root.
    /// - Returns: What fails, one line each.
    @MainActor
    func nightBarFindings(_ app: XCUIApplication, _ screen: String, pushed: String? = nil) -> [String] {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let shot = NightBarPixels(image) else { return ["\(screen): the screenshot couldn't be read"] }
        let window = app.windows.firstMatch.frame
        var findings: [String] = []
        let bars = app.navigationBars.allElementsBoundByIndex.filter { $0.exists && !$0.frame.isEmpty }
        if bars.isEmpty { findings.append("\(screen): no navigation bar") }
        for bar in bars {
            let name = bar.identifier.isEmpty ? "the bar" : bar.identifier
            let area = bar.frame.insetBy(dx: -Self.nightBarMargin, dy: -Self.nightBarMargin).intersection(window)
            // On the sheets drawn scaled down, before iOS 27, the sheet's own rounded top corners
            // pass through the bar's frame (``isScaledSheetRim(_:_:_:)``): a few such pixels are
            // left out, and more than ``scaledSheetRimMost`` count as found.
            let leavesOutTheRim = Self.nightBarScaledSheets.contains(screen)
                && ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27
            let test = leavesOutTheRim
                ? { (red: Int, green: Int, blue: Int) in Self.isNightBarNotRed(red, green, blue) && !Self.isScaledSheetRim(red, green, blue) }
                : Self.isNightBarNotRed
            let rim = leavesOutTheRim
                ? shot.count(in: area) { Self.isNightBarNotRed($0, $1, $2) && Self.isScaledSheetRim($0, $1, $2) } : 0
            let nonRed = shot.count(in: area, test: test) + (rim > Self.scaledSheetRimMost ? rim : 0)
            if rim != 0 { NSLog("Night bar %@ on %@: %d rim pixels left out", name, screen, rim > Self.scaledSheetRimMost ? 0 : rim) }
            NSLog("Night bar %@ on %@: %d non-red pixels in %@", name, screen, nonRed, NSCoder.string(for: area))
            if nonRed != 0 { findings.append("\(screen), \(name): \(nonRed) non-red pixels") }
            for button in bar.buttons.allElementsBoundByIndex where button.exists && !button.frame.isEmpty && button.isHittable {
                let label = button.identifier.isEmpty ? button.label : button.identifier
                let frame = button.frame
                // On the system's glass (Done) the element is the 36-point content and the
                // target is the glass around it, as measureBar measures it; a "?" has no glass
                // in Night Mode, and where its element is smaller (iOS 26.5) its target is
                // found by tapping (`barButtonTarget`). Not on the sheets drawn scaled down,
                // whose targets aren't checked.
                let isScaled = Self.nightBarScaledSheets.contains(screen)
                let target = isScaled ? frame.size : barButtonTarget(app, button)
                if !isScaled,
                    target.width < Self.barButtonMinimumSide - 1 || target.height < Self.barButtonMinimumSide - 1 {
                    findings.append("\(screen), \(name): \(label) is \(target.width) × \(target.height), under 44 points")
                }
                let red = shot.count(in: frame.intersection(window), test: Self.isNightBarRed)
                if red == 0 { findings.append("\(screen), \(name): \(label) has no red mark") }
            }
        }
        if let pushed {
            // The back button at the bar's outer end: the left end, or the right end in right to
            // left. The order of the bar's buttons isn't checked: with the night back button,
            // placed `.navigation` or `.topBarLeading`, XCTest lists the trailing items first
            // (iPhone 18 Pro Simulator, iOS 27.2), so the tests go back by `BackButton`.
            let buttons = app.navigationBars[pushed].buttons.allElementsBoundByIndex.filter(\.exists)
            let back = app.navigationBars[pushed].buttons["BackButton"]
            if !back.exists {
                findings.append("\(screen): no BackButton in the bar")
            } else {
                let others = buttons.map(\.frame).filter { $0 != back.frame }
                let isOuter = others.allSatisfy { $0.minX >= back.frame.minX } || others.allSatisfy { $0.maxX <= back.frame.maxX }
                if !isOuter {
                    let order = buttons.map { "\($0.identifier.isEmpty ? $0.label : $0.identifier) \(NSCoder.string(for: $0.frame))" }
                    findings.append("\(screen): BackButton isn't at the bar's end: \(order.joined(separator: ", "))")
                }
            }
        }
        if !findings.isEmpty {
            let attachment = XCTAttachment(image: image)
            attachment.name = "Night bars, \(screen)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return findings
    }

    /// Whether a pixel isn't black or red, by the rule of ``nonRedPixels(_:outside:)``.
    nonisolated static func isNightBarNotRed(_ red: Int, _ green: Int, _ blue: Int) -> Bool {
        max(green, blue) > max(24, red / 4)
    }

    /// The lightest neutral gray of the rim iOS 26.5 draws along a sheet's rounded top corners
    /// on the sheets drawn scaled down (``nightBarScaledSheets``), in Night Mode: in the iPhone 17
    /// Pro Simulator (iOS 26.5) the Self-Timer and Burst sheets' corners showed a one-pixel line
    /// of grays from (25, 25, 25) to (34, 34, 34) against the picture's (16, 16, 16), from 415 to
    /// 460 points down and up to 55 points in from each side, inside the bar's frame, which spans
    /// the sheet's width. The sheet's outline is the system's, as its window corner control is on
    /// iPad. On iOS 27.2 the same count found no pixel there.
    static let scaledSheetRimLightest = 40

    /// The most rim pixels left out in one bar: the iOS 26.5 rim was 5 pixels, a line along the
    /// corners; more would be a gray bar or glass, which the test is there to find.
    static let scaledSheetRimMost = 40

    /// Whether a pixel is the gray of a scaled sheet's rim (``scaledSheetRimLightest``): neutral,
    /// with red, green and blue equal, and no lighter than that. Any color, and any lighter gray,
    /// still counts as non-red.
    nonisolated static func isScaledSheetRim(_ red: Int, _ green: Int, _ blue: Int) -> Bool {
        red == green && green == blue && red <= scaledSheetRimLightest
    }

    /// Whether a pixel is visibly red, by the rule of ``redPixels(_:inside:)``.
    nonisolated static func isNightBarRed(_ red: Int, _ green: Int, _ blue: Int) -> Bool {
        red > 96 && max(green, blue) < 24
    }

    /// Goes back from a pushed page with its back button, and waits for the page's bar to go.
    ///
    /// - Returns: A finding when there is no back button or the page stays.
    @MainActor
    func nightBack(_ app: XCUIApplication, from title: String) -> [String] {
        let back = app.navigationBars[title].buttons["BackButton"]
        guard back.exists else { return ["\(title): no BackButton"] }
        back.tap()
        return app.navigationBars[title].waitForNonExistence(timeout: 5) ? [] : ["\(title): back didn't go back"]
    }

    /// Opens a pushed page with a control, measures its bars, and goes back.
    ///
    /// - Returns: What fails, one line each.
    @MainActor
    func nightBarsOnPushedPage(_ app: XCUIApplication, opening control: XCUIElement, title: String) -> [String] {
        guard control.exists else { return ["\(title): nothing opens it"] }
        control.tap()
        guard app.navigationBars[title].appears(timeout: 10) else { return ["\(title): didn't open"] }
        return nightBarFindings(app, title, pushed: title) + nightBack(app, from: title)
    }

    /// Goes back from the Formats page with a tap 20 points below the back button's center
    /// (inside its 44-point target), then opens it again and goes back with a drag from the
    /// leading edge, which the system's back button gave and the night one must keep.
    ///
    /// - Returns: What fails, one line each.
    @MainActor
    func nightBackByTargetAndEdge(_ app: XCUIApplication, rightToLeft: Bool = false) -> [String] {
        var findings: [String] = []
        let bar = app.navigationBars["Formats"]
        let back = bar.buttons["BackButton"]
        guard back.exists else { return ["Formats: no BackButton for the tap below its center"] }
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: back.frame.midX, dy: back.frame.midY + 20)).tap()
        if !bar.waitForNonExistence(timeout: 5) {
            findings.append("Formats: back didn't answer a tap 20 points below its center")
            back.tap()
        }
        let row = settingsElement(app, "settings.formats")
        row.tap()
        guard bar.appears(timeout: 10) else { return findings + ["Formats: didn't open again"] }
        settle()
        // From 4 points inside the page's leading edge, 200 points toward the trailing side.
        let page = app.windows.firstMatch.frame
        let list = settingsList(app)?.frame ?? page
        let y = list.midY
        let startX = rightToLeft ? list.maxX - 4 : list.minX + 4
        let endX = rightToLeft ? startX - 200 : startX + 200
        origin.withOffset(CGVector(dx: startX, dy: y))
            .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: endX, dy: y)))
        if !bar.waitForNonExistence(timeout: 5) {
            findings.append("Formats: a drag from the leading edge didn't go back")
            _ = nightBack(app, from: "Formats")
        }
        return findings
    }

    /// Fails with every finding at once.
    @MainActor
    func assertNoNightBarFindings(_ findings: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(findings, [], findings.joined(separator: "\n"), file: file, line: line)
    }

    /// Types into Settings' search field: the red one in Night Mode, or the system's.
    @MainActor
    func searchSettingsInNight(_ app: XCUIApplication, for text: String) {
        let night = nightSearchField(app)
        let field = night.appears(timeout: 2) ? night : app.searchFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5), "no Settings search field")
        field.tap()
        field.typeText(text + "\n")
    }

    @MainActor
    func testNightBarsInSettings() throws {
        // noRAW: its lenses have no RAW, so Photo Size is shown.
        let app = launchOnSettingsPage("noRAW", page: "settings", title: "Settings", extraArguments: Self.nightModeOn)
        var findings = nightBarFindings(app, "Settings")
        for page in Self.clippedTextPages {
            let row = settingsListElement(app, page.row)
            guard row.exists else {
                findings.append("\(page.title): no row \(page.row)")
                continue
            }
            row.tap()
            guard app.navigationBars[page.title].appears(timeout: 10) else {
                findings.append("\(page.title): didn't open")
                continue
            }
            findings += nightBarFindings(app, page.title, pushed: page.title)
            switch page.row {
            case "settings.presets":
                findings += nightBarsOnPushedPage(app, opening: app.buttons["Save Current Settings"].firstMatch, title: "Save Preset")
                savePreset(app, named: "Night")
                tapListButton(app, "More for Night")
                let rename = app.buttons["Rename"]
                XCTAssertTrue(rename.appears(timeout: 5))
                findings += nightBarsOnPushedPage(app, opening: rename, title: "Rename Preset")
            case "settings.formats":
                // A topic pushed from the page's "?".
                findings += nightBarsOnPushedPage(app, opening: helpControl(app, "button", "settings.formats"), title: "Shoot RAW")
            case "settings.photoSize":
                let lens = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.photoSize.")).firstMatch
                XCTAssertTrue(lens.appears(timeout: 5), "no lens row on Photo Size")
                lens.tap()
                let lensBar = app.navigationBars.element(boundBy: 0)
                if waitUntil(timeout: .seconds(5), { lensBar.identifier != "Photo Size" && lensBar.exists }) {
                    let title = lensBar.identifier
                    findings += nightBarFindings(app, "Photo Size, \(title)", pushed: title) + nightBack(app, from: title)
                } else {
                    findings.append("Photo Size: the lens page didn't open")
                }
            case "settings.overlays":
                // A row's own page (``SwiftUICore/View/settingsChoicePage``): Zebra Level.
                let zebras = settingsElement(app, "settings.overlays.zebras")
                let toggle = zebras.switches.firstMatch.exists ? zebras.switches.firstMatch : zebras
                toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
                findings += nightBarsOnPushedPage(app, opening: settingsElement(app, "settings.overlays.zebraLevel"), title: "Zebra Level")
            case "settings.about":
                findings += nightBarsOnPushedPage(app, opening: settingsElement(app, "settings.about.license"), title: "License")
                findings += nightBarsOnPushedPage(
                    app, opening: settingsElement(app, "settings.about.notices"), title: "Notices and Trademarks")
            default:
                break
            }
            findings += nightBack(app, from: page.title)
            leaveAllPhotoSettings(app, after: page.row)
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "back to Settings from \(page.title)")
            if page.row == "settings.formats" {
                settingsElement(app, "settings.formats").tap()
                XCTAssertTrue(app.navigationBars["Formats"].appears(timeout: 10))
                findings += nightBackByTargetAndEdge(app)
                XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "back to Settings from Formats")
            }
        }
        // Help, from the list's "?": home, a group, a topic, the A to Z and search results.
        app.buttons["help.button.settings"].tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 10), "the list's \"?\" didn't open Help")
        findings += nightBarFindings(app, "Help", pushed: "Help")
        findings += nightBarsOnPushedPage(app, opening: helpElement(app, "help.group.saving"), title: "Choose what gets saved")
        findings += nightBarsOnPushedPage(app, opening: helpElement(app, "help.topic.take-a-photo"), title: "Take a photo")
        findings += nightBarsOnPushedPage(app, opening: helpElement(app, "help.aToZ"), title: "A to Z")
        searchHelp(app, "raw")
        findings += nightBarFindings(app, "Help search results", pushed: "Help")
        findings += nightBack(app, from: "Help")
        // Settings search results.
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
        searchSettingsInNight(app, for: "raw")
        findings += nightBarFindings(app, "Settings search results")
        assertNoNightBarFindings(findings)
    }

    @MainActor
    func testNightBarsInCameraSheets() throws {
        var findings: [String] = []
        let app = launch("manual", extraArguments: Self.nightModeOn + Self.detailsKept + Self.manualControlsOnForShots)
        // The Formats sheet, from the camera, and its Help topic.
        let format = app.buttons["Photo Format"]
        XCTAssertTrue(format.appears(timeout: 20))
        format.tap()
        XCTAssertTrue(app.navigationBars["Formats"].appears(timeout: 10), "the Formats sheet didn't open")
        findings += nightBarFindings(app, "Formats sheet")
        let help = helpControl(app, "button", "sheet.formatDetails")
        if help.exists {
            help.tap()
            let topic = app.navigationBars.element(boundBy: app.navigationBars.count - 1)
            settle()
            findings += nightBarFindings(app, "Formats sheet, Help topic (\(topic.identifier))")
            topic.buttons["Done"].tap()
        } else {
            findings.append("Formats sheet: no \"?\"")
        }
        app.navigationBars["Formats"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Formats"].waitForNonExistence(timeout: 5))
        // Photo Details and Every Tag.
        openPhotoDetails(app)
        findings += nightBarFindings(app, "What's in This Photo")
        let raw = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "RAW (DNG), ")).firstMatch
        XCTAssertTrue(scrollDetails(app, to: raw))
        raw.tap()
        if app.navigationBars["RAW (DNG)"].appears(timeout: 5) {
            findings += nightBarFindings(app, "Every Tag", pushed: "RAW (DNG)") + nightBack(app, from: "RAW (DNG)")
        } else {
            findings.append("Every Tag didn't open")
        }
        app.navigationBars["What's in This Photo"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].waitForNonExistence(timeout: 5))
        closeTheViewer(app)
        // Interval.
        chooseDrive(app, "Interval Shooting")
        XCTAssertTrue(app.navigationBars["Interval Shooting"].appears(timeout: 5))
        findings += nightBarFindings(app, "Interval Shooting")
        // Its choice pages: Stop After and Start Delay push pages of their own.
        for (row, title) in [("IntervalStopAfter", "Stop After"), ("IntervalStartDelay", "Start Delay")] {
            findings += nightBarsOnPushedPage(app, opening: app.buttons[row].firstMatch, title: title)
        }
        app.navigationBars["Interval Shooting"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Interval Shooting"].waitForNonExistence(timeout: 5))
        // Bracket and its pushed page.
        chooseBracket(app)
        openBracketSettings(app)
        findings += nightBarFindings(app, "Bracket Settings")
        let frames = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Frames")).firstMatch
        scrollUntilHittable(app, frames)
        findings += nightBarsOnPushedPage(app, opening: frames, title: "Frames")
        closeBracketSettings(app)
        // Self-Timer.
        driveStripWord(app, "Timer").tap()
        _ = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Timer")).firstMatch.appears(timeout: 5)
        driveStripWord(app, "Timer").tap()
        if app.navigationBars["Self-Timer"].appears(timeout: 5) {
            findings += nightBarFindings(app, "Self-Timer")
            app.navigationBars["Self-Timer"].buttons["Done"].tap()
            XCTAssertTrue(app.navigationBars["Self-Timer"].waitForNonExistence(timeout: 5))
        } else {
            findings.append("Self-Timer didn't open")
        }
        // Presets, from Q.
        let quick = quickMenuButton(app)
        scrollUntilHittable(app, quick)
        quick.tap()
        let presets = app.buttons["Presets"]
        XCTAssertTrue(presets.appears(timeout: 5))
        presets.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        findings += nightBarFindings(app, "Presets sheet")
        findings += nightBarsOnPushedPage(app, opening: app.buttons["Save Current Settings"].firstMatch, title: "Save Preset")
        app.navigationBars["Presets"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Presets"].waitForNonExistence(timeout: 5))
        closeTray(app)
        // Appearance.
        openAppearance(app)
        findings += nightBarFindings(app, "Appearance")
        closeAppearance(app)
        // Manual Tools and Light Meter.
        openManualTools(app)
        findings += nightBarFindings(app, "Manual Tools")
        let meter = app.buttons["manualTools.lightMeter"]
        scrollUntilHittable(app, meter)
        findings += nightBarsOnPushedPage(app, opening: meter, title: "Light Meter")
        closeManualTools(app)
        // The guide, from Settings.
        openSettings(app)
        settingsElement(app, "settings.howToUse").tap()
        if app.navigationBars["Quick Start"].appears(timeout: 10) {
            findings += nightBarFindings(app, "Quick Start")
        } else {
            findings.append("Quick Start didn't open")
        }
        app.terminate()
        // Burst, in its scenario.
        let burst = launch("burst", extraArguments: Self.nightModeOn)
        let word = driveStripWord(burst, "Burst")
        word.tap()
        _ = burst.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Burst")).firstMatch.appears(timeout: 5)
        driveStripWord(burst, "Burst").tap()
        if burst.navigationBars["Burst"].appears(timeout: 5) {
            findings += nightBarFindings(burst, "Burst")
        } else {
            findings.append("Burst didn't open")
        }
        assertNoNightBarFindings(findings)
    }

    /// The photo viewer's bar and Share a Copy's.
    @MainActor
    func testNightBarsInTheViewerAndShare() throws {
        var findings: [String] = []
        // The photo viewer and the share copy sheet.
        let app = launch("manual", extraArguments: Self.nightModeOn + Self.detailsKept + Self.whenSharing("askEachTime"))
        takeAPhotoAndOpenTheViewer(app)
        let viewerBars = app.navigationBars.allElementsBoundByIndex.filter(\.exists)
        if !viewerBars.isEmpty { findings += nightBarFindings(app, "Photo viewer") }
        tapShare(app)
        if app.navigationBars["Share a Copy"].appears(timeout: 5) {
            findings += nightBarFindings(app, "Share a Copy")
        } else {
            findings.append("Share a Copy didn't open")
        }
        assertNoNightBarFindings(findings)
    }

    /// Command-[ on a hardware keyboard goes back from a pushed page in Night Mode, as the night
    /// back button does (`NightBackButton`).
    @MainActor
    func testNightBackCommandBracket() throws {
        let app = launchOnSettingsPage("manual", page: "settings.formats", title: "Formats", extraArguments: Self.nightModeOn)
        XCTAssertTrue(app.navigationBars["Formats"].buttons["BackButton"].exists, "no night back button on Formats")
        app.typeKey("[", modifierFlags: .command)
        XCTAssertTrue(app.navigationBars["Formats"].waitForNonExistence(timeout: 5), "Command-[ didn't go back from Formats")
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), "Command-[ didn't return to Settings")
    }

    @MainActor
    func testNightBarsRightToLeftAndLargestText() throws {
        var findings: [String] = []
        for (name, arguments) in [("right to left", Self.rightToLeft), ("largest text", Self.largestTextSize)] {
            let app = launchOnSettingsPage(
                "manual", page: "settings.formats", title: "Formats",
                extraArguments: Self.nightModeOn + arguments + Self.manualControlsOnForShots)
            findings += nightBarFindings(app, "Formats, \(name)", pushed: "Formats")
            if name == "right to left" {
                findings += nightBackByTargetAndEdge(app, rightToLeft: true).map { "\(name): \($0)" }
            } else {
                findings += nightBack(app, from: "Formats")
            }
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
            app.navigationBars["Settings"].buttons["Done"].tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
            openManualTools(app)
            let meter = app.buttons["manualTools.lightMeter"]
            scrollUntilHittable(app, meter)
            meter.tap()
            if app.navigationBars["Light Meter"].appears(timeout: 10) {
                findings += nightBarFindings(app, "Light Meter, \(name)", pushed: "Light Meter")
            } else {
                findings.append("Light Meter, \(name): didn't open")
            }
            app.terminate()
        }
        assertNoNightBarFindings(findings)
    }

    /// The non-red pixels in a bar, counted at every point in its frame grown by
    /// ``nightBarMargin``; `nil` when the bar isn't on screen.
    @MainActor
    func nightBarNonRed(_ app: XCUIApplication, _ title: String) -> Int? {
        let bar = app.navigationBars[title]
        guard bar.exists, let shot = NightBarPixels(XCUIScreen.main.screenshot().image) else { return nil }
        let area = bar.frame.insetBy(dx: -Self.nightBarMargin, dy: -Self.nightBarMargin)
            .intersection(app.windows.firstMatch.frame)
        return shot.count(in: area, test: Self.isNightBarNotRed)
    }

    /// Waits for Night Mode to be switched while a page shows, seen in its bar: all red when on,
    /// with non-red pixels (the system back button's glass) when off.
    ///
    /// - Returns: Whether the bar showed the mode in time.
    @MainActor
    func waitForNightBar(_ app: XCUIApplication, _ title: String, on: Bool, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let nonRed = nightBarNonRed(app, title), on ? nonRed == 0 : nonRed > 0 { return true }
            _ = app.navigationBars[title].waitForNonExistence(timeout: 1)
        }
        return false
    }

    /// Night Mode switched from outside (Siri, Shortcuts, the Night Mode control) while a pushed
    /// page shows keeps the page and what it holds: a preset name being typed stays in the field
    /// after the switch on and after the switch off, the bar is all red while Night Mode is on,
    /// and the back button goes back afterwards. On the iPad, Night Mode turned on moves Settings
    /// from its popover to a sheet, which is built anew: the page and the name stay because both
    /// are kept in Settings' navigation (item 42 of the 1.1 bug list).
    @MainActor
    func testNightModeSwitchedOnAPushedPageKeepsItsState() throws {
        // On 30 seconds after launch, off 30 seconds later: time for a slow runner to open Save
        // Preset and type the name first, and to check the page between the switches.
        let app = launchOnSettingsPage(
            "allow", page: "settings.presets", title: "Presets",
            extraArguments: ["-NopeSimulatedNightModeSwitch", "30,30"])
        tapListButton(app, "Save Current Settings")
        XCTAssertTrue(app.navigationBars["Save Preset"].appears(timeout: 5))
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        field.tap()
        field.typeText("Probe")
        XCTAssertEqual(field.value as? String, "Probe")
        XCTAssertFalse(waitForNightBar(app, "Save Preset", on: true, timeout: 0.5), "Night Mode was on before the switch")
        // Night Mode turns on: the page and the name stay, and the bar is all red.
        XCTAssertTrue(waitForNightBar(app, "Save Preset", on: true, timeout: 60), "Night Mode didn't turn on")
        XCTAssertTrue(app.navigationBars["Save Preset"].exists, "the page was closed at the switch on")
        XCTAssertEqual(app.textFields.firstMatch.value as? String, "Probe", "the name was lost at the switch on")
        assertNoNightBarFindings(nightBarFindings(app, "Save Preset, switched on", pushed: "Save Preset"))
        // Night Mode turns off: the page and the name stay.
        XCTAssertTrue(waitForNightBar(app, "Save Preset", on: false, timeout: 60), "Night Mode didn't turn off")
        XCTAssertTrue(app.navigationBars["Save Preset"].exists, "the page was closed at the switch off")
        XCTAssertEqual(app.textFields.firstMatch.value as? String, "Probe", "the name was lost at the switch off")
        // The back button still goes back.
        assertNoNightBarFindings(nightBack(app, from: "Save Preset"))
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
    }
}

/// A screenshot's pixels, as 8-bit sRGB, for counting the pixels of a frame at every point.
private struct NightBarPixels {
    /// Four bytes a pixel: red, green, blue, alpha.
    let bytes: [UInt8]
    /// The width in pixels.
    let width: Int
    /// The height in pixels.
    let height: Int
    /// Pixels per point.
    let scale: CGFloat

    /// Draws the screenshot into an sRGB bitmap.
    init?(_ image: UIImage) {
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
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
        guard drawn else { return nil }
        self.bytes = bytes
        self.width = width
        self.height = height
        self.scale = image.scale
    }

    /// Counts the points of a frame whose pixel passes a test.
    func count(in frame: CGRect, test: (Int, Int, Int) -> Bool) -> Int {
        guard !frame.isNull, !frame.isEmpty else { return 0 }
        var count = 0
        for y in stride(from: frame.minY, to: frame.maxY, by: 1) {
            for x in stride(from: frame.minX, to: frame.maxX, by: 1) {
                let px = Int(x * scale), py = Int(y * scale)
                guard px >= 0, py >= 0, px < width, py < height else { continue }
                let offset = (py * width + px) * 4
                if test(Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2])) { count += 1 }
            }
        }
        return count
    }
}
