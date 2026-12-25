import XCTest

/// UI test for the Standard File Tags switch in Details in Each File (owner decision
/// 2026-11-16): on by default, outside "Remove All Optional Details", with an accessibility audit.
extension NopeAppUITests {
    @MainActor
    func testStandardFileTagsAreOnByDefaultAndCanBeTurnedOff() throws {
        let app = launch("denied")
        openSettings(app)
        let details = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Details in Each File")).firstMatch
        XCTAssertTrue(details.appears(timeout: 10))
        details.tap()
        let tags = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Standard File Tags")).firstMatch
        var swipes = 0
        while !(tags.exists && tags.isHittable) && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(tags.exists)
        XCTAssertEqual(tags.value as? String, "1")
        XCTAssertTrue(tags.label.contains(deviceText("Nothing in them identifies you or your phone", iPad: "Nothing in them identifies you or your iPad")), tags.label)
        // The master switch is on, and the standard tags stay on with it.
        tags.switches.firstMatch.tap()
        XCTAssertEqual(tags.value as? String, "0")
        try audit(app, afterScrolling: swipes > 0, checksDynamicType: false, checksContrast: !isPad)
    }

    /// Noise Data and Preview in RAW Files are on, can be turned off, stay off after the page is
    /// left, and leave Remove All Optional Details on.
    @MainActor
    func testNoiseDataAndRAWPreviewCanBeTurnedOff() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        let rows = ["settings.details.noiseData", "settings.details.rawPreview"]
        for row in rows {
            let toggle = settingsElement(app, row).switches.firstMatch
            XCTAssertEqual(toggle.value as? String, "1", row)
            toggle.tap()
            waitUntil(timeout: .seconds(5)) { (toggle.value as? String) == "0" }
            XCTAssertEqual(toggle.value as? String, "0", row)
        }
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        let details = settingsElement(app, "settings.details")
        XCTAssertTrue(details.label.contains("Fewest Details"), details.label)
        details.tap()
        for row in rows {
            XCTAssertEqual(settingsElement(app, row).switches.firstMatch.value as? String, "0", row)
        }
    }
}
