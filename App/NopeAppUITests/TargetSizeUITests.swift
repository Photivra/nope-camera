import XCTest

/// UI tests for the five targets of issue #234 (docs/design/release-1.1-final.md, 27; plan 3.29):
/// Appearance's Done, a saved preset's row, the Exposure Mode row of Manual Tools, Use in the
/// Light Meter's For This Photo and the comparison's divider slider. Each was measured under 44
/// points before (36, 20, 34, under 44 and 31 high).
///
/// An element's frame can grow without its touch area growing (the divider slider's did, 2026-12-09),
/// so each target is also touched near the edge of its 44 points, and the control must answer:
/// 3 points inside the lower edge of the 44-point frame, or, for Done, whose element stays 36 by
/// 36 inside the bar, 20 points below its center (as `BarButtonUITests` does). Before the change
/// the frames measured 20, 34, 34 and 31 high on the iPhone 18 Pro Simulator, and the row, the
/// picker and Use already answered such a touch, so the frame is what tells the change apart.
/// The divider slider answers only on its thumb, so its 44 points are completed by two clear
/// bands above and below the thumb (design 27): a drag from 3 points inside either edge at the
/// thumb moves the divider, at Split, Phone Only and This App Only, and a tap there or 3 points
/// inside the lower edge away from the thumb changes nothing.
///
/// Two launches a device (plan 3.29): Appearance, Presets and the comparison in one, and Manual
/// Tools with the Light Meter page pushed in it in the other.
///
/// A target must not cost a row its height (issue #262; docs/design/release-1.1-final.md, 34;
/// plan 3.34): the rows of Manual Tools' group Exposure Mode, Metering, Light Meter are each the
/// form's standard row, at the default and the largest standard text size (a third launch a
/// device), and a saved preset's row is as tall as a plain row of the Presets list.
extension NopeAppUITests {
    /// The smallest side of a target, in points (AGENTS.md "Touch targets"; `NopeSize.minTarget`).
    static let targetMinimumSide: CGFloat = 44

    /// How far inside a target's lower edge the touch that uses it lands, in points.
    static let targetEdgeInset: CGFloat = 3

    /// Asserts that an element's frame is at least 44 by 44 points.
    ///
    /// - Parameters:
    ///   - element: The control.
    ///   - name: What the failure calls it.
    @MainActor
    func assertTargetSize(_ element: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists, "\(name) is not on the screen", file: file, line: line)
        let frame = element.frame
        XCTAssertGreaterThanOrEqual(
            frame.width, Self.targetMinimumSide - 0.5, "\(name) is \(frame.size), under 44 points wide", file: file, line: line)
        XCTAssertGreaterThanOrEqual(
            frame.height, Self.targetMinimumSide - 0.5, "\(name) is \(frame.size), under 44 points high", file: file, line: line)
    }

    /// The screen point at a share of a frame's width and a distance below its top, in points.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The target's frame.
    ///   - across: Where across the frame, from 0 (its leading edge) to 1.
    ///   - down: How far below the frame's top, in points.
    @MainActor
    func targetPoint(_ app: XCUIApplication, in frame: CGRect, across: CGFloat, down: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.minX + frame.width * across, dy: frame.minY + down))
    }

    /// The point 3 points inside the lower edge of a 44-point target centered on a frame.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The element's frame.
    ///   - across: Where across the frame, from 0 (its leading edge) to 1.
    @MainActor
    func nearTargetLowerEdge(_ app: XCUIApplication, of frame: CGRect, across: CGFloat = 0.5) -> XCUICoordinate {
        let height = max(frame.height, Self.targetMinimumSide)
        return targetPoint(app, in: frame, across: across, down: frame.height / 2 + height / 2 - Self.targetEdgeInset)
    }

    /// The form's cell (row) that holds an element.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - identifier: The element's identifier.
    @MainActor
    func formCell(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.cells.containing(.any, identifier: identifier).firstMatch
    }

    /// Asserts that rows of one form are within 0.5 points of a reference row's height.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - identifiers: The rows, by an element's identifier in each.
    ///   - reference: The plain row they are measured against, by an element's identifier.
    ///   - context: What the failure calls the state.
    @MainActor
    func assertRowHeights(
        _ app: XCUIApplication, _ identifiers: [String], as reference: String, _ context: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let plain = formCell(app, reference)
        XCTAssertTrue(plain.exists, "no row for \(reference)", file: file, line: line)
        let height = plain.frame.height
        for identifier in identifiers {
            let cell = formCell(app, identifier)
            XCTAssertTrue(cell.exists, "no row for \(identifier)", file: file, line: line)
            NSLog("Row %@ is %.1f points high, %@ %.1f (%@)", identifier, cell.frame.height, reference, height, context)
            XCTAssertEqual(
                cell.frame.height, height, accuracy: 0.5,
                "\(identifier)'s row is \(cell.frame.height) points high, the plain row \(reference) \(height) (\(context))", file: file,
                line: line)
        }
    }

    /// Appearance's Done, a saved preset's row and the comparison's divider.
    @MainActor
    func testTargetsOfAppearanceAPresetAndTheComparison() throws {
        let app = launch("allow")
        let allow = app.buttons["Continue"]
        if allow.appears(timeout: 10) { allow.tap() }
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))

        // Appearance's Done (36 by 36 before; built by group HB). Its element stays 36 by 36
        // inside the bar; the target is measured by a tap 20 points below its center.
        openAppearance(app)
        let done = app.buttons["appearance.done"].frame
        targetPoint(app, in: done, across: 0.5, down: done.height / 2 + 20).tap()
        XCTAssertTrue(
            app.navigationBars["Appearance"].waitForNonExistence(timeout: 5),
            "Appearance's Done didn't answer a tap 20 points below its center")

        // A saved preset's row (20 high before): the row, not only its name, is the target.
        openPresetsInSettings(app)
        savePreset(app, named: "Selfie")
        let row = app.buttons["Selfie"]
        assertTargetSize(row, "a saved preset's row")
        // The target doesn't make the row taller than a plain row of the list (issue #262).
        let presetCell = app.cells.containing(NSPredicate(format: "label == %@", "Selfie")).firstMatch
        let plainCell = formCell(app, "settings.presets.saveCurrent")
        NSLog("Preset row %.1f points high, Save Current Settings %.1f", presetCell.frame.height, plainCell.frame.height)
        XCTAssertEqual(
            presetCell.frame.height, plainCell.frame.height, accuracy: 0.5,
            "a saved preset's row is \(presetCell.frame.height) points high, Save Current Settings' \(plainCell.frame.height)")
        nearTargetLowerEdge(app, of: row.frame, across: 0.25).tap()
        XCTAssertTrue(
            element(app, containing: "“Selfie” applied.").appears(timeout: 5),
            "the preset's row didn't answer a tap 3 points inside its target's lower edge")
        backOneScreen(app)
        app.navigationBars["Settings"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))

        // The comparison's divider slider (31 high before).
        quickControl(app, "Compare")
        closeTray(app)
        app.buttons["Take Photo"].tap()
        let picture = app.descendants(matching: .any)["ComparisonPicture"]
        XCTAssertTrue(picture.appears(timeout: 20))
        let divider = app.sliders["Divider"]
        XCTAssertTrue(divider.appears(timeout: 5))
        scrollUntilHittable(app, divider)
        // The divider slider keeps the system's look; its row is 44 high, and two clear bands
        // above and below the thumb complete the thumb's 44-point target (design 27).
        assertTargetSize(divider, "the comparison's divider")
        let phoneOnly = deviceText("Phone Only", iPad: "iPad Only")
        for (choice, place) in [("Split", 0.5), (phoneOnly, 0.0), ("This App Only", 1.0)] {
            app.buttons[choice].tap()
            assertDividerBands(app, divider: divider, picture: picture, choice: choice, place: place)
        }
    }

    /// The width of the system slider's thumb, in points (`DividerThumbGeometry.thumbWidth`,
    /// measured 2026-12-09 on the iPhone 18 Pro Simulator, iOS 27.2).
    static let dividerThumbWidth: CGFloat = 37

    /// How far a band's drag moves, in points.
    static let dividerDragDistance: CGFloat = 80

    /// How far from the thumb's center the tap away from it lands, in points, where the slider is
    /// wide enough: 60 or more (design 27). Beside its word and the zoom buttons (design 30)
    /// the slider is narrower, and the tap lands as far as fits 8 points inside it.
    static let dividerAwayDistance: CGFloat = 100

    /// The least distance from the thumb's center for the tap away from it, in points (design 27).
    static let dividerAwayMinimumDistance: CGFloat = 60

    /// Checks the bands above and below the divider slider's thumb at one view choice: a tap at
    /// the thumb's center 3 points inside the row's lower or upper edge changes nothing, a tap 3
    /// points inside the lower edge away from the thumb changes nothing, and a drag starting at
    /// either place moves the divider.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - divider: The divider slider.
    ///   - picture: The comparison picture, whose value says where the divider is.
    ///   - choice: The view choice just chosen, for failure messages.
    ///   - place: Where the divider is at that choice, from 0 to 1.
    @MainActor
    func assertDividerBands(
        _ app: XCUIApplication, divider: XCUIElement, picture: XCUIElement, choice: String, place: CGFloat,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let frame = divider.frame
        let travel = frame.width - Self.dividerThumbWidth
        // Left to right in this test: the thumb's center from the frame's left edge.
        let thumb = (Self.dividerThumbWidth / 2 + place * travel) / frame.width
        let towardTheMiddle: CGFloat = place < 0.5 ? 1 : -1
        let drag = towardTheMiddle * Self.dividerDragDistance / frame.width
        // Toward the middle, as far as the slider leaves room for, 8 points inside its end.
        let room = place < 0.5 ? frame.width - 8 - thumb * frame.width : thumb * frame.width - 8
        let awayDistance = min(Self.dividerAwayDistance, room)
        XCTAssertGreaterThanOrEqual(
            awayDistance, Self.dividerAwayMinimumDistance,
            "the divider slider (\(frame)) leaves no room for a tap 60 points from the thumb, \(choice)", file: file, line: line)
        let away = thumb + towardTheMiddle * awayDistance / frame.width
        let lower = Self.targetMinimumSide - Self.targetEdgeInset
        let upper = Self.targetEdgeInset
        let top = frame.height / 2 - Self.targetMinimumSide / 2
        let start = picture.value as? String

        for (down, edge) in [(lower, "lower"), (upper, "upper")] {
            targetPoint(app, in: frame, across: thumb, down: top + down).tap()
            assertPictureValue(picture, staysAt: start, "a tap 3 points inside the \(edge) edge at the thumb, \(choice)", file: file, line: line)
        }
        targetPoint(app, in: frame, across: away, down: top + lower).tap()
        assertPictureValue(picture, staysAt: start, "a tap 3 points inside the lower edge away from the thumb, \(choice)", file: file, line: line)

        for (down, edge) in [(lower, "lower"), (upper, "upper")] {
            app.buttons[choice].tap()
            XCTAssertEqual(picture.value as? String, start, file: file, line: line)
            targetPoint(app, in: frame, across: thumb, down: top + down)
                .press(forDuration: 0.1, thenDragTo: targetPoint(app, in: frame, across: thumb + drag, down: top + down))
            XCTAssertTrue(
                XCTWaiter().wait(
                    for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", start ?? ""), object: picture)],
                    timeout: 5) == .completed,
                "the divider didn't answer a drag 3 points inside its target's \(edge) edge, \(choice): \(picture.value ?? "nil")",
                file: file, line: line)
        }
    }

    /// Asserts that the comparison picture's value doesn't change within a second.
    ///
    /// - Parameters:
    ///   - picture: The comparison picture.
    ///   - value: Its value before the touch.
    ///   - touch: The touch, for the failure message.
    @MainActor
    func assertPictureValue(
        _ picture: XCUIElement, staysAt value: String?, _ touch: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let changed = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", value ?? ""), object: picture)],
            timeout: 1)
        XCTAssertNotEqual(changed, .completed, "\(touch) moved the divider: \(picture.value ?? "nil")", file: file, line: line)
    }

    /// The Exposure Mode row of Manual Tools and Use in the Light Meter.
    @MainActor
    func testTargetsOfManualToolsAndTheLightMeter() throws {
        let app = launch("lightMeter", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        // A manual shutter, so For This Photo has a Use (as in LightMeterUITests).
        let shutter = app.buttons["Shutter"].firstMatch
        XCTAssertTrue(shutter.appears(timeout: 20))
        shutter.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.appears(timeout: 5))
        increase.tap()
        shutter.tap()
        XCTAssertTrue((shutter.value as? String)?.hasPrefix("Manual") ?? false, "\(shutter.value ?? "nil")")

        // The Exposure Mode row (34 high before) and the Metering row: each picker's target is
        // its row, and the rows are as tall as the plain Light Meter row (issue #262).
        openManualTools(app)
        assertManualToolsPickerRows(app, "the default text size")

        // Use in For This Photo (under 44 before).
        let meter = app.buttons["manualTools.lightMeter"]
        scrollUntilHittable(app, meter)
        meter.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10))
        // Hold keeps the reading, and with it For This Photo's suggestions: the simulated reading
        // turns between over and under every two seconds, so Use's value read here could change
        // before the tap lands (build run 50292800840: the label read 1/160 and Use set 1/640).
        let hold = app.buttons["lightMeterHold"]
        XCTAssertTrue(hold.appears(timeout: 10))
        hold.tap()
        XCTAssertEqual(hold.label, "Resume", "the reading isn't held")
        let use = app.buttons["lightMeterUse-shutter"]
        XCTAssertTrue(use.appears(timeout: 5))
        scrollUntilHittable(app, use)
        assertTargetSize(use, "the Light Meter's Use")
        let suggested = use.label.contains("1/640") ? "Manual, 1/640 second" : "Manual, 1/160 second"
        nearTargetLowerEdge(app, of: use.frame).tap()
        // Use sets the manual shutter to the value it names.
        app.navigationBars.buttons.firstMatch.tap()
        let done = app.buttons["Done"]
        scrollUntilHittable(app, done)
        done.tap()
        XCTAssertTrue(shutter.appears(timeout: 10))
        XCTAssertEqual(
            shutter.value as? String, suggested,
            "Use didn't answer a tap 3 points inside its target's lower edge")
    }

    /// The pickers of Manual Tools' first group, each with choices only its open menu shows.
    static let manualToolsPickers: KeyValuePairs<String, [String]> = [
        "manualTools.exposureMode": ["Program"], "manualTools.metering": ["Spot", "Whole Frame"],
    ]

    /// Checks Manual Tools' group Exposure Mode, Metering, Light Meter (issue #262; design 34):
    /// the pickers' rows are as tall as the plain Light Meter row; each picker's target is its
    /// whole row, at least 44 points high, so a tap 3 points inside the row's upper or lower edge
    /// opens the picker's menu.
    ///
    /// - Parameters:
    ///   - app: The app, with Manual Tools open.
    ///   - context: What the failure calls the state.
    @MainActor
    func assertManualToolsPickerRows(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            app.descendants(matching: .any)["manualTools.exposureMode"].firstMatch.appears(timeout: 10),
            "Manual Tools offers Exposure Mode", file: file, line: line)
        let pickers = Self.manualToolsPickers.filter { app.descendants(matching: .any)[$0.key].firstMatch.exists }
        assertRowHeights(app, pickers.map(\.key), as: "manualTools.lightMeter", context, file: file, line: line)
        let title = app.navigationBars["Manual Tools"].staticTexts["Manual Tools"]
        for (identifier, choices) in pickers {
            let cell = formCell(app, identifier)
            assertTargetSize(cell, "\(identifier)'s row (\(context))", file: file, line: line)
            let frame = cell.frame
            for (down, edge) in [(Self.targetEdgeInset, "upper"), (frame.height - Self.targetEdgeInset, "lower")] {
                targetPoint(app, in: frame, across: 0.5, down: down).tap()
                let menu = choices.map { app.buttons[$0] }
                let opened = XCTWaiter().wait(
                    for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in menu.contains(where: \.exists) }, object: nil)],
                    timeout: 5)
                XCTAssertEqual(
                    opened, .completed, "\(identifier) didn't open its menu from a tap 3 points inside its row's \(edge) edge (\(context))",
                    file: file, line: line)
                // Closed without a choice: a tap on the title, outside the menu.
                title.tap()
                for choice in menu {
                    XCTAssertTrue(choice.waitForNonExistence(timeout: 5), "\(identifier)'s menu stayed open (\(context))", file: file, line: line)
                }
            }
        }
    }

    /// At the largest standard text size the group's rows still keep the form's standard height,
    /// and each picker's row is its target (issue #262). At the accessibility sizes the system's
    /// picker puts its value under its title, so its row is two lines high whatever its target:
    /// Exposure Mode measured 174.7 points against Light Meter's 93.3 with TT's frame and without
    /// it (iPhone 18 Pro Max Simulator, iOS 27.2).
    @MainActor
    func testManualToolsPickerRowsAtTheLargestStandardTextSize() throws {
        let app = launch("lightMeter", extraArguments: ["-NopeSettings.showsManualControls", "YES"] + Self.largestStandardTextSize)
        openManualTools(app)
        assertManualToolsPickerRows(app, "the largest standard text size")
    }
}
