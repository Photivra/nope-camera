import XCTest

/// UI tests for Help's entry points in Settings and on the camera's sheets
/// (`docs/design/manual-1.1.md`, 5, 6.1, 20.3, 20.4 and 20.7): the "?" on every Settings page and
/// on the Settings list, Learn More under the rows of the help map, the Help rows of Settings ›
/// More and About, Settings search's Help section, Quick Start's Open Help, and the "?" of each
/// sheet. Inside Settings a topic is pushed and Back returns to the page; on a sheet it opens as
/// a sheet of its own and Done returns to the sheet below. The Lock Screen camera draws none.
///
/// The screens outside Settings (Every Tag, share, camera access, warnings, the Lock Screen
/// notice) are in `LearnMoreUITests`. A screen whose topic isn't in the file draws no control:
/// `HelpLinkTests` checks the lookup with a file that lacks the topic.
extension NopeAppUITests {
    /// Each Settings page with its "?": the row that opens it, the page's title and the title of
    /// the topic its "?" opens (the help map in the manual's file). Photo Size is on the pages
    /// only where a lens offers a choice, and is checked where it is drawn.
    static let settingsPagesWithHelp: [(page: String, title: String, topic: String)] = [
        ("settings.formats", "Format", "Shoot RAW"),
        ("settings.allPhotoSettings", allPhotoSettingsTitle, "All Photo Settings"),
        ("settings.copies", "HEIF and JPEG Copies", "File options for HEIF and JPEG copies"),
        ("settings.details", "Details in Each File", "Choose the details in each file"),
        ("settings.whenSharing", "When Sharing", "Share a copy"),
        ("settings.assistantAccess", "Assistant Access", "Assistant Access"),
        ("settings.fastShutter", "Fast Shutter", "Fast Shutter"),
        ("settings.shootingModes", "Shooting Modes", "Shooting Modes"),
        ("settings.overlays", "Viewfinder Overlays", "Viewfinder Overlays"),
        ("settings.overlayOpacity", "Overlay Opacity", "Overlay Opacity"),
        ("settings.manualControls", "Manual Controls", "Choose the manual controls"),
        ("settings.accessibility", "Accessibility", "The Accessibility page"),
        ("settings.honesty", "Honesty", "The Honesty screen"),
        ("settings.about", "About and Licenses", "About and Licenses"),
        ("settings.presets", "Presets", "Presets"),
    ]

    /// The Learn More links of the Settings list, by group: at most three in each
    /// (`docs/design/manual-1.1.md`, 20.10, decision 1). Mirror Front Camera's and Shutter Sound's
    /// are on All Photo Settings, with their rows.
    static let settingsListLearnMore: [String: [String]] = [
        "Privacy": ["settings.signEachPhoto"],
        "Camera": ["settings.focusOnFaces"],
        "Screen": ["settings.startInCleanView", "settings.nightMode", "settings.dimAfter"],
    ]

    /// Every element whose identifier starts with a prefix.
    @MainActor
    private func elements(_ app: XCUIApplication, startingWith prefix: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
    }

    /// Opens a pushed topic from a control inside Settings, checks it, and goes Back.
    ///
    /// - Parameters:
    ///   - control: The "?" or Learn More.
    ///   - title: The topic's title.
    ///   - from: The navigation title of the page the control is on.
    @MainActor
    private func pushHelpTopic(
        _ app: XCUIApplication, from control: XCUIElement, title: String, on page: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(control.appears(timeout: 5), "no control for \(title) on \(page)", file: file, line: line)
        control.tap()
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.appears(timeout: 5), "\(title) didn't open from \(page)", file: file, line: line)
        // Pushed: the bar has Back, and the topic has All Help Topics at its foot.
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { !control.exists || !control.isHittable }, "the topic covers \(page)", file: file,
            line: line)
        bar.buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars[page].appears(timeout: 5), "Back didn't return to \(page)", file: file, line: line)
    }

    @MainActor
    func testEverySettingsPageHelpOpensItsTopic() throws {
        let app = launch("manual")
        openSettings(app)
        for (page, title, topic) in Self.settingsPagesWithHelp {
            let row = settingsListElement(app, page)
            XCTAssertTrue(row.exists, "no \(page) row")
            row.tap()
            XCTAssertTrue(app.navigationBars[title].appears(timeout: 5), "\(page) didn't open")
            let help = helpControl(app, "button", page)
            XCTAssertTrue(help.appears(timeout: 5), "no \"?\" on \(title)")
            XCTAssertEqual(help.label, "Help: \(topic)")
            XCTAssertTrue(app.navigationBars[title].buttons["help.button.\(page)"].exists, "the \"?\" of \(title) is in the bar")
            pushHelpTopic(app, from: help, title: topic, on: title)
            app.navigationBars[title].buttons["BackButton"].tap()
            leaveAllPhotoSettings(app, after: page)
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        }
        // Pages with no "?" on purpose: the License (a document).
        settingsElement(app, "settings.about").tap()
        let license = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "GNU General Public License")).firstMatch
        scrollUntilHittable(app, license)
        license.tap()
        XCTAssertTrue(element(app, containing: "GNU GENERAL PUBLIC LICENSE").appears(timeout: 5))
        // The bar of About goes with the push's transition.
        let anyHelp = elements(app, startingWith: "help.button.").firstMatch
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !anyHelp.exists }, "a \"?\" on the License")
    }

    @MainActor
    func testSettingsListHelpOpensHelpAndAllHelpTopicsReachesIt() throws {
        let app = launch("manual")
        openSettings(app)
        let help = helpControl(app, "button", "settings")
        XCTAssertTrue(help.appears(timeout: 5))
        XCTAssertEqual(help.label, "Help", "the list's \"?\" reads Help alone")
        let done = app.navigationBars["Settings"].buttons["Done"]
        XCTAssertLessThan(help.frame.midX, done.frame.midX, "the \"?\" is the item before Done")
        help.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "the list's \"?\" didn't open Help")
        app.navigationBars["Help"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        // A topic opened from a page's "?" ends with All Help Topics, which pushes Help's home.
        settingsElement(app, "settings.formats").tap()
        helpControl(app, "button", "settings.formats").tap()
        XCTAssertTrue(app.navigationBars["Shoot RAW"].appears(timeout: 5))
        let allTopics = app.descendants(matching: .any)["help.allTopics"]
        scrollUntilHittable(app, allTopics)
        XCTAssertTrue(allTopics.exists, "no All Help Topics under a topic opened from \"?\"")
        allTopics.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "All Help Topics didn't open Help")
        // Back returns through the topic to the page.
        app.navigationBars["Help"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Shoot RAW"].appears(timeout: 5))
        app.navigationBars["Shoot RAW"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Format"].appears(timeout: 5))
    }

    @MainActor
    func testSettingsListLearnMoreAtMostThreeInEachGroupAndBackKeepsTheScroll() throws {
        let app = launch("manual")
        openSettings(app)
        // Each expected Learn More is there, and no other is seen on the way down the list.
        var found = Set<String>()
        let links = elements(app, startingWith: "help.learnMore.")
        func collect() {
            for link in links.allElementsBoundByIndex where link.exists {
                found.insert(link.identifier.replacingOccurrences(of: "help.learnMore.", with: ""))
            }
        }
        let expected = Set(Self.settingsListLearnMore.values.flatMap { $0 })
        for row in ["settings.signEachPhoto", "settings.focusOnFaces", "settings.startInCleanView", "settings.nightMode", "settings.dimAfter"] {
            XCTAssertTrue(settingsElement(app, "help.learnMore.\(row)").exists, "no Learn More under \(row)")
            collect()
        }
        scrollToTheEndOfTheSettingsPage(app)
        collect()
        XCTAssertEqual(found, expected, "the Learn More links of the Settings list")
        for (group, rows) in Self.settingsListLearnMore {
            XCTAssertLessThanOrEqual(rows.count, 3, "more than three Learn More in \(group)")
        }
        // A Learn More opens its topic; Back returns to the same place on the list.
        let link = settingsElement(app, "help.learnMore.settings.dimAfter")
        XCTAssertEqual(link.label, "Learn more about Keep Screen On")
        XCTAssertGreaterThanOrEqual(link.frame.height, 44, "a full-size target")
        let place = link.frame
        pushHelpTopic(app, from: link, title: "Keep Screen On", on: "Settings")
        XCTAssertTrue(link.appears(timeout: 5))
        XCTAssertEqual(link.frame.minY, place.minY, accuracy: 2, "Back returned to another scroll position")
        // The row keeps its own action: the switch above the link still turns.
        let focus = settingsElement(app, "help.learnMore.settings.focusOnFaces")
        pushHelpTopic(app, from: focus, title: "Focus on Faces", on: "Settings")
        // Mirror Front Camera's Learn More is on All Photo Settings, under its row.
        settingsListElement(app, "settings.mirrorFrontCamera")
        let mirror = settingsElement(app, "help.learnMore.settings.mirrorFrontCamera")
        pushHelpTopic(app, from: mirror, title: "Mirror Front Camera", on: Self.allPhotoSettingsTitle)
        // Shutter Sound's too, since the row moved there from the Camera group: two on the page.
        let shutterSound = settingsElement(app, "help.learnMore.settings.shutterSound")
        XCTAssertEqual(shutterSound.label, "Learn more about Shutter Sound")
        pushHelpTopic(app, from: shutterSound, title: "Shutter Sound", on: Self.allPhotoSettingsTitle)
    }

    @MainActor
    func testSettingsPagesLearnMoreOpenTheirTopics() throws {
        let app = launch("manual")
        openSettings(app)
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        for (screen, title) in [("settings.details.location", "Location"), ("settings.details.colorSpaceTags", "Color Space Tags")] {
            let link = settingsElement(app, "help.learnMore.\(screen)")
            XCTAssertEqual(link.label, "Learn more about \(title)")
            pushHelpTopic(app, from: link, title: title, on: "Details in Each File")
        }
        app.navigationBars["Details in Each File"].buttons["BackButton"].tap()
        settingsListElement(app, "settings.copies").tap()
        XCTAssertTrue(app.navigationBars["HEIF and JPEG Copies"].appears(timeout: 5))
        let development = settingsElement(app, "help.learnMore.settings.copies.development")
        pushHelpTopic(app, from: development, title: "How HEIF and JPEG copies are developed", on: "HEIF and JPEG Copies")
        // No page has more than three Learn More links.
        XCTAssertLessThanOrEqual(elements(app, startingWith: "help.learnMore.").count, 3)
    }

    @MainActor
    func testHelpRowsSearchAndTheGuideOpenHelp() throws {
        let app = launch("manual")
        openSettings(app)
        // Settings › More: Help, under Quick Start.
        let row = settingsElement(app, "settings.help")
        XCTAssertEqual(row.label, "Help")
        XCTAssertGreaterThan(row.frame.minY, settingsElement(app, "settings.howToUse").frame.minY, "under Quick Start")
        settingsElement(app, "settings.help").tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "the Help row didn't open Help")
        app.navigationBars["Help"].buttons["BackButton"].tap()
        // About's Help row.
        settingsElement(app, "settings.about").tap()
        let about = app.descendants(matching: .any)["settings.about.help"]
        scrollUntilHittable(app, about)
        XCTAssertEqual(about.label, "Help")
        about.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "About's Help row didn't open Help")
        app.navigationBars["Help"].buttons["BackButton"].tap()
        app.navigationBars["About and Licenses"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        // Search: each word of R29 finds the Help row (here, two); a search with topics shows the
        // Help section, and Search Help for opens Help with the same text.
        searchSettings(app, for: "user guide")
        let result = app.descendants(matching: .any)["settings.search.settings.help"]
        XCTAssertTrue(result.appears(timeout: 5), "the Help row isn't found by \"user guide\"")
        app.searchFields.firstMatch.buttons["Clear text"].tap()
        searchSettings(app, for: "raw")
        let searchHelp = app.descendants(matching: .any)["settings.search.help.searchHelp"]
        scrollUntilHittable(app, searchHelp)
        XCTAssertTrue(searchHelp.exists, "no Help section in Settings search")
        XCTAssertEqual(searchHelp.label, "Search Help for “raw”")
        let topics = elements(app, startingWith: "settings.search.help.").count - 1
        XCTAssertTrue((1...3).contains(topics), "\(topics) topics in the Help section")
        searchHelp.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "Search Help for didn't open Help")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        XCTAssertEqual(field.value as? String, "raw", "Help didn't open with the search")
        app.navigationBars["Help"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        // Help's own search lists settings, but not the Help row, which would only reopen Help
        // (20.3); "user guide" finds it in Settings search above. Last, as the active search
        // hides Back on iPad.
        searchHelp.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5))
        XCTAssertTrue(field.appears(timeout: 5))
        field.buttons["Clear text"].tap()
        searchSettings(app, for: "user guide")
        let answered = waitUntil(timeout: .seconds(5)) {
            app.descendants(matching: .any)["help.noResults"].exists
                || self.elements(app, startingWith: "help.result.").firstMatch.exists
                || self.elements(app, startingWith: "help.setting.").firstMatch.exists
        }
        XCTAssertTrue(answered, "Help's search showed nothing for \"user guide\"")
        XCTAssertFalse(app.descendants(matching: .any)["help.setting.help"].exists, "Help's search lists the Help row")
    }

    /// Quick Start's last page from Settings (issue #237, decision 122): Open Help closes the
    /// guide and Settings moves to Help's home in place.
    @MainActor
    func testGuideOpenHelpOpensHelpAfterTheGuideCloses() throws {
        let app = launch("manual")
        openSettings(app)
        settingsElement(app, "settings.howToUse").tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]))
        moveToGuidePage(app, Self.lastPage)
        let openHelp = app.buttons["guide.link"]
        XCTAssertTrue(openHelp.label.hasPrefix("Open Help"), openHelp.label)
        openHelp.tap()
        XCTAssertTrue(guideIsClosed(app), "Open Help didn't close the guide")
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 10), "Open Help didn't open Help")
        XCTAssertTrue(app.searchFields["Search Help"].appears(timeout: 5), "Open Help didn't open Help's home")
        // In place: Back returns to the Settings list.
        app.navigationBars["Help"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), "Help wasn't opened inside Settings")
    }

    @MainActor
    func testSheetHelpOpensASheetAndDoneReturnsToTheSheet() throws {
        let app = launch("aids")
        openAppearance(app)
        // On iPad the dimmed Appearance popover shows beside the topic's sheet, and the audit
        // measures the contrast of its dimmed footer; the topic is audited on iPhone here, and on
        // iPad over Manual Tools below.
        try openSheetHelp(app, sheet: "Appearance", screen: "sheet.appearance", topic: "Appearance", audits: !isPad)
        app.buttons["appearance.done"].tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForNonExistence(timeout: 5))
        app.terminate()

        let manual = launch("manual", extraArguments: Self.manualControlsOnForShots)
        waitForTheShutter(manual)
        openManualTools(manual)
        XCTAssertTrue(manual.navigationBars["Manual Tools"].appears(timeout: 10))
        try openSheetHelp(manual, sheet: "Manual Tools", screen: "sheet.manualTools", topic: "Manual Tools")
        // Light Meter, pushed in Manual Tools, has its own "?".
        let meter = manual.buttons["manualTools.lightMeter"]
        scrollUntilHittable(manual, meter)
        meter.tap()
        XCTAssertTrue(manual.navigationBars["Light Meter"].appears(timeout: 10))
        try openSheetHelp(manual, sheet: "Light Meter", screen: "sheet.lightMeter", topic: "Light Meter", audits: false)
    }

    @MainActor
    func testPhotoSheetsHelp() throws {
        let app = launch("manual", extraArguments: Self.detailsKept)
        openPhotoDetails(app)
        try openSheetHelp(app, sheet: "What's in This Photo", screen: "sheet.photoDetails", topic: "What's in This Photo", audits: false)
        app.navigationBars["What's in This Photo"].buttons["Done"].tap()
        app.terminate()

        let bracket = launch("manual")
        chooseBracket(bracket)
        openBracketSettings(bracket)
        try openSheetHelp(bracket, sheet: "Bracket Settings", screen: "sheet.bracket", topic: "Bracketing", audits: false)
        closeBracketSettings(bracket)
        bracket.terminate()

        // The Interval sheet in Astro mode opens Astro's topic, not Interval Shooting's. Audited
        // here, in Night Mode (Astro turns it on); the two topics above are audited elsewhere.
        let astro = launch("manual")
        waitForTheShutter(astro)
        turnOnAstro(astro, closesSheet: false)
        // The device offers Astro, so its topic doesn't say this iPhone lacks the feature.
        try openSheetHelp(astro, sheet: "Interval Shooting", screen: "sheet.astro", topic: "Astro", lacksFeature: false, inNightMode: true)
    }

    /// Opens a sheet's "?", checks the topic's sheet, and closes it with Done, back on the sheet.
    @MainActor
    private func openSheetHelp(
        _ app: XCUIApplication, sheet: String, screen: String, topic: String, audits: Bool = true,
        lacksFeature: Bool? = nil, inNightMode: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let help = helpControl(app, "button", screen)
        XCTAssertTrue(help.appears(timeout: 5), "no \"?\" on \(sheet)", file: file, line: line)
        XCTAssertEqual(help.label, "Help: \(topic)", file: file, line: line)
        XCTAssertTrue(app.navigationBars[sheet].buttons["help.button.\(screen)"].exists, "in the bar", file: file, line: line)
        // Done is in the same bar, after the "?" (docs/design/release-1.1-final.md, 19; decision
        // 128). Pro Tools, Bracket and Interval had it at the foot of the form until their
        // groups moved it, from docs/plans/notes-1.1/HB.md.
        let done = app.navigationBars[sheet].buttons["Done"]
        if done.exists {
            XCTAssertLessThan(help.frame.midX, done.frame.midX, "Done isn't after the \"?\" on \(sheet)", file: file, line: line)
            XCTAssertEqual(help.frame.midY, done.frame.midY, accuracy: 1, "the \"?\" and Done on \(sheet)", file: file, line: line)
        }
        try openHelpTopic(app, from: help, title: topic, audits: audits, lacksFeature: lacksFeature, inNightMode: inNightMode, file: file, line: line)
        XCTAssertTrue(app.navigationBars[sheet].appears(timeout: 5), "Done didn't return to \(sheet)", file: file, line: line)
    }

    @MainActor
    func testTheLockScreenCameraSettingsHaveNoHelp() throws {
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedLockScreenCamera"])
        openSettings(app)
        XCTAssertFalse(helpControl(app, "button", "settings").exists, "a \"?\" in the Lock Screen camera")
        settingsElement(app, "settings.about")
        XCTAssertFalse(app.descendants(matching: .any)["settings.help"].exists, "a Help row in the Lock Screen camera")
        XCTAssertFalse(elements(app, startingWith: "help.").firstMatch.exists, "Help in the Lock Screen camera")
        settingsElement(app, "settings.formats").tap()
        XCTAssertTrue(app.navigationBars["Format"].appears(timeout: 5))
        XCTAssertFalse(elements(app, startingWith: "help.").firstMatch.exists, "a \"?\" on a page in the Lock Screen camera")
        // Without picture styles, Quick Start has eight pages; without Help, its last page has no
        // link.
        app.navigationBars["Format"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        settingsElement(app, "settings.howToUse").tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]))
        XCTAssertEqual(app.staticTexts["guide.pageNumber"].value as? String, "1 of 8")
        for _ in 0..<7 {
            let next = app.buttons["guide.next"]
            scrollUntilHittable(app, next)
            next.tap()
        }
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[Self.lastPage]))
        XCTAssertEqual(app.staticTexts["guide.pageNumber"].value as? String, "8 of 8")
        XCTAssertFalse(app.buttons["guide.link"].exists, "Open Help without Help")
        XCTAssertEqual(app.buttons["guide.done"].label, "Done")
        app.buttons["guide.done"].tap()
        XCTAssertTrue(guideIsClosed(app))
    }

    @MainActor
    func testHelpControlsPassAudits() throws {
        for arguments in [[], Self.nightModeOn, Self.largestTextSize, Self.rightToLeft] {
            let app = launch("manual", extraArguments: arguments)
            openSettings(app)
            // A page with a "?" and Learn More: Details in Each File.
            settingsElement(app, "settings.details").tap()
            XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
            XCTAssertTrue(helpControl(app, "button", "settings.details").appears(timeout: 5))
            try audit(app, checksDynamicType: arguments == Self.largestTextSize)
            let link = settingsElement(app, "help.learnMore.settings.details.location")
            XCTAssertTrue(link.exists)
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize)
            app.terminate()
        }
    }
}
