import XCTest

/// UI tests for When Sharing and Neutral File Names (issues #132 and #133;
/// docs/design/release-1.1.md, 7.2 and section 8): the When Sharing row after Sign Each Photo
/// with its value, the page's three choices and its footer; Neutral File Names under Date and
/// Time on Details in Each Photo, off by default, with its explanation, and left as it is by
/// Remove All Optional Details and by Factory Defaults; search for both. Each screen is audited,
/// also in Night Mode, at the largest text size and right to left.
extension NopeAppUITests {
    /// The end of the When Sharing footer (string 103).
    static let whenSharingFooterEnd = "This applies to Share in Photivra Nope Camera, not to sharing from the Photos app."

    /// The start of the Neutral File Names explanation (string 292).
    static let neutralFileNamesExplanation = "A copy's name includes the date and time only when the file itself holds them."

    /// The launch arguments that set When Sharing.
    static func whenSharing(_ choice: String) -> [String] {
        ["-NopeSettings.whenSharing", choice]
    }

    /// Opens Settings and checks the When Sharing row: after Sign Each Photo, with its title and
    /// value.
    @MainActor @discardableResult
    func checkWhenSharingRow(
        _ app: XCUIApplication, value: String, file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        openSettingsScreen(app, file: file, line: line)
        let sign = settingsElement(app, "settings.signEachPhoto")
        XCTAssertTrue(sign.exists, "Sign Each Photo is in Settings", file: file, line: line)
        let row = settingsElement(app, "settings.whenSharing")
        XCTAssertTrue(row.exists && row.isHittable, "When Sharing is in Settings", file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "When Sharing"), row.debugDescription, file: file, line: line)
        XCTAssertTrue(self.row(row, shows: value), row.debugDescription, file: file, line: line)
        if sign.exists {
            XCTAssertLessThan(sign.frame.minY, row.frame.minY, "When Sharing follows Sign Each Photo", file: file, line: line)
        }
        return row
    }

    /// Opens the When Sharing page from its row.
    @MainActor
    func openWhenSharingPage(_ app: XCUIApplication, value: String = "As Saved", file: StaticString = #filePath, line: UInt = #line) {
        checkWhenSharingRow(app, value: value, file: file, line: line).tap()
        XCTAssertTrue(app.navigationBars["When Sharing"].waitForExistence(timeout: 5), file: file, line: line)
    }

    /// A choice on the When Sharing page.
    @MainActor
    func whenSharingChoice(_ app: XCUIApplication, _ choice: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "settings.whenSharing.\(choice)").firstMatch
    }

    /// Opens Details in Each Photo and returns the Neutral File Names row, scrolled into view.
    @MainActor
    func openNeutralFileNamesRow(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        openSettingsScreen(app, file: file, line: line)
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each Photo"].waitForExistence(timeout: 5), file: file, line: line)
        let row = settingsElement(app, "settings.details.neutralFileNames")
        XCTAssertTrue(row.exists && row.isHittable, "Neutral File Names is on Details in Each Photo", file: file, line: line)
        return row
    }

    @MainActor
    func testWhenSharingRowAndPageOfferThreeChoices() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("denied")
            openWhenSharingPage(app)
            let choices = ["asSaved", "withoutOptionalDetails", "askEachTime"]
            let names = ["As Saved", "Without Optional Details", "Ask Each Time"]
            var previous: XCUIElement?
            for (choice, name) in zip(choices, names) {
                let element = whenSharingChoice(app, choice)
                XCTAssertTrue(element.waitForExistence(timeout: 5), "\(choice) is offered")
                XCTAssertTrue(element.label.contains(name), element.label)
                XCTAssertEqual(element.isSelected, choice == "asSaved", "As Saved is the default: \(choice)")
                if let previous { XCTAssertLessThan(previous.frame.minY, element.frame.minY, "\(name) in order") }
                previous = element
            }
            let footer = app.descendants(matching: .any)["settings.whenSharing.footer"]
            XCTAssertTrue(footer.exists)
            XCTAssertTrue(footer.label.hasPrefix("As Saved shares the file as it is"), footer.label)
            XCTAssertTrue(footer.label.contains("The copy has no date and no signature"), footer.label)
            XCTAssertTrue(footer.label.hasSuffix(Self.whenSharingFooterEnd), footer.label)
            try audit(app, checksDynamicType: false, checksContrast: !isPad)

            // Choosing one selects it, and the row shows it.
            whenSharingChoice(app, "askEachTime").tap()
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { self.whenSharingChoice(app, "askEachTime").isSelected })
            XCTAssertFalse(whenSharingChoice(app, "asSaved").isSelected)
            backOneScreen(app)
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            XCTAssertTrue(self.row(settingsElement(app, "settings.whenSharing"), shows: "Ask Each Time"))
            app.terminate()
        }
        useAppearance(.light)
    }

    @MainActor
    func testWhenSharingInNightModeAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments + Self.whenSharing("withoutOptionalDetails"))
            openWhenSharingPage(app, value: "Without Optional Details")
            let chosen = whenSharingChoice(app, "withoutOptionalDetails")
            XCTAssertTrue(chosen.waitForExistence(timeout: 5))
            XCTAssertTrue(chosen.isSelected)
            let footer = settingsElement(app, "settings.whenSharing.footer")
            XCTAssertTrue(footer.exists && footer.isHittable, "the footer is on the page")
            XCTAssertTrue(footer.label.hasSuffix(Self.whenSharingFooterEnd), "the footer isn't cut: \(footer.label)")
            if arguments == Self.nightModeOn {
                // The back button is the system's glass, outside night mode's reach.
                let back = app.navigationBars.buttons.element(boundBy: 0).frame.insetBy(dx: -6, dy: -6)
                XCTAssertEqual(nonRedPixels(app, outside: back), 0)
            }
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testSettingsSearchFindsWhenSharingAndNeutralFileNames() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        let searches = [
            ("share", "settings.search.settings.whenSharing", "When Sharing"),
            ("metadata", "settings.search.settings.whenSharing", "When Sharing"),
            ("AirDrop", "settings.search.settings.whenSharing", "When Sharing"),
            ("file name", "settings.search.settings.details.neutralFileNames", "Neutral File Names"),
            ("rename", "settings.search.settings.details.neutralFileNames", "Neutral File Names"),
        ]
        for (index, (word, identifier, name)) in searches.enumerated() {
            let field = app.searchFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            if index > 0 {
                field.buttons.firstMatch.tap()
                field.tap()
            }
            field.typeText(word + "\n")
            let result = app.buttons[identifier]
            XCTAssertTrue(result.waitForExistence(timeout: 5), "search for \"\(word)\" finds \(name)")
            XCTAssertTrue(result.label.contains(name), result.label)
        }
        try audit(app, checksDynamicType: false, checksContrast: !isPad)

        // Choosing Neutral File Names opens Details in Each Photo at the switch.
        app.buttons["settings.search.settings.details.neutralFileNames"].tap()
        XCTAssertTrue(app.navigationBars["Details in Each Photo"].waitForExistence(timeout: 5))
        let neutral = app.descendants(matching: .any).matching(identifier: "settings.details.neutralFileNames").firstMatch
        XCTAssertTrue(neutral.waitForExistence(timeout: 5))
        settle()
        XCTAssertTrue(neutral.isHittable, "choosing the result scrolls to the switch")
        backOneScreen(app)

        // Choosing When Sharing opens its page, as every result for a page does.
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let clear = field.buttons.firstMatch
        if clear.exists {
            clear.tap()
            // On iPad clearing ends editing: the field is tapped again before typing.
            field.tap()
        }
        field.typeText("share\n")
        let result = app.buttons["settings.search.settings.whenSharing"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        XCTAssertTrue(app.navigationBars["When Sharing"].waitForExistence(timeout: 5), "choosing the result opens the page")
        XCTAssertTrue(whenSharingChoice(app, "asSaved").waitForExistence(timeout: 5))
    }

    @MainActor
    func testNeutralFileNamesIsOffAndStaysWithRemoveAllOptionalDetails() throws {
        let app = launch("denied")
        let row = openNeutralFileNamesRow(app)
        XCTAssertEqual(switchValue(row), "0", "off by default")
        XCTAssertTrue(self.row(row, shows: "Neutral File Names"), row.debugDescription)
        XCTAssertTrue(self.row(row, shows: Self.neutralFileNamesExplanation), row.debugDescription)
        XCTAssertTrue(self.row(row, shows: "Photos may show or keep a name of its own."), row.debugDescription)
        // Under Date and Time.
        let date = app.descendants(matching: .any).matching(identifier: "settings.details.dateAndTime").firstMatch
        XCTAssertTrue(date.exists)
        XCTAssertLessThan(date.frame.minY, row.frame.minY, "Neutral File Names follows Date and Time")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

        // Found again: the audit scrolls the list.
        flipSwitch(settingsElement(app, "settings.details.neutralFileNames"))
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { self.switchValue(self.settingsElement(app, "settings.details.neutralFileNames")) == "1" },
            "Neutral File Names turns on")

        // Remove All Optional Details, off and on again, leaves it as it is: it isn't a detail in
        // the file.
        let master = settingsElement(app, "settings.details.removeAll")
        XCTAssertTrue(master.exists)
        XCTAssertEqual(switchValue(master), "1", "all optional details are removed by default")
        flipSwitch(master)
        XCTAssertEqual(switchValue(settingsElement(app, "settings.details.removeAll")), "0")
        XCTAssertEqual(switchValue(settingsElement(app, "settings.details.neutralFileNames")), "1")
        flipSwitch(settingsElement(app, "settings.details.removeAll"))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.details.removeAll")), "1")
        XCTAssertEqual(switchValue(settingsElement(app, "settings.details.neutralFileNames")), "1", "Remove All leaves it on")
    }

    @MainActor
    func testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments + ["-NopeSettings.neutralFileNames", "YES"])
            let row = openNeutralFileNamesRow(app)
            XCTAssertEqual(switchValue(row), "1")
            XCTAssertTrue(self.row(row, shows: "Photos may show or keep a name of its own."), "the explanation isn't cut: \(row.debugDescription)")
            if arguments == Self.nightModeOn {
                let back = app.navigationBars.buttons.element(boundBy: 0).frame.insetBy(dx: -6, dy: -6)
                XCTAssertEqual(nonRedPixels(app, outside: back), 0)
            }
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testFactoryDefaultsSetsWhenSharingToAsSavedAndKeepsNeutralFileNames() throws {
        // Both set in the app, not by launch arguments, which would outlast Factory Defaults.
        let app = launch("denied")
        flipSwitch(openNeutralFileNamesRow(app))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.details.neutralFileNames")), "1")
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        settingsElement(app, "settings.whenSharing").tap()
        XCTAssertTrue(app.navigationBars["When Sharing"].waitForExistence(timeout: 5))
        whenSharingChoice(app, "askEachTime").tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { self.whenSharingChoice(app, "askEachTime").isSelected })
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(self.row(settingsElement(app, "settings.whenSharing"), shows: "Ask Each Time"))
        openPresetsRow(app)
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").waitForExistence(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(self.row(settingsElement(app, "settings.whenSharing"), shows: "As Saved"), "Factory Defaults sets As Saved")
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each Photo"].waitForExistence(timeout: 5))
        XCTAssertEqual(
            switchValue(settingsElement(app, "settings.details.neutralFileNames")), "1",
            "Factory Defaults leaves Neutral File Names as it is (decision 40)")
    }
}
