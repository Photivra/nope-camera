import XCTest

/// Switching Night Mode while Settings shows changes colors and moves nothing: every row, the
/// navigation bar's buttons and the search field keep their places, and the list keeps
/// its scroll position. Reported from an iPhone on build 26 of 1.3.0, where the whole list was
/// built again and every row moved (`NightSearchable`, `NopeSwitchRow`).
///
/// These need the running app: where the system puts its search field, how tall it draws a row
/// and whether the scroll view keeps its place can't be read in a unit test. The room a row keeps
/// for its switch and the row's height in both looks are unit-tested (`NightModeLayoutTests`).
///
/// On iPhone only (`scripts/ui-test-shards.txt`): on iPad, Night Mode turned on in Settings moves
/// it from a popover to a sheet (`AdaptivePresentation`), so its place changes by design;
/// `testNightModeInTheSettingsPopoverSwitchesToTheSheet` covers that.
extension NopeAppUITests {
    /// How far a frame may differ between two readings, in points: the rounding of a frame to
    /// the screen's pixels.
    private static let unmovedTolerance: CGFloat = 0.5

    /// How far the search field's top edge and height may differ between the system's field and
    /// the red one, in points. The red field's place is read from screenshots to within a point
    /// (`NightSearchField.standardHeight`), and the two fields report their frames differently.
    private static let searchFieldTolerance: CGFloat = 2

    /// The frames of what must not move in Settings, by name: every element in view whose
    /// identifier is a Settings row's or the Help button's, and Done. The navigation bar itself
    /// is left out: it holds the system search field, so it is taller outside Night Mode (108
    /// and 54 points on the iPhone 18 Pro Simulator, iOS 27.2).
    ///
    /// - Parameter app: The app, with Settings open.
    /// - Returns: The frames, by identifier.
    @MainActor
    private func settingsFramesInView(_ app: XCUIApplication) -> [String: CGRect] {
        let window = app.windows.firstMatch.frame
        var frames: [String: CGRect] = [:]
        let done = app.buttons["Done"]
        if done.exists { frames["Done"] = done.frame }
        guard let snapshot = try? app.snapshot() else { return frames }
        var pending: [XCUIElementSnapshot] = [snapshot]
        while let element = pending.popLast() {
            pending.append(contentsOf: element.children)
            let identifier = element.identifier
            guard identifier.hasPrefix("settings.") || identifier.hasPrefix(Self.barButtonPrefix), frames[identifier] == nil,
                !element.frame.isEmpty, window.contains(element.frame)
            else { continue }
            frames[identifier] = element.frame
        }
        return frames
    }

    /// The identifier prefix of the navigation bar's Help button. A bar button is compared by
    /// its center: in Night Mode its mark has the 44-point target of the app's own bar buttons
    /// in place of the system's 36-point glass, around the same center (290, 82, 36, 36 became
    /// 286, 78, 44, 44 on the iPhone 18 Pro Simulator, iOS 27.2).
    private static let barButtonPrefix = "help.button."

    /// Whether an element is compared by its center only (``barButtonPrefix``, and Done).
    ///
    /// - Parameter name: The element's name in ``settingsFramesInView(_:)``.
    /// - Returns: `true` for a bar button.
    private func isComparedByCenter(_ name: String) -> Bool {
        name == "Done" || name.hasPrefix(Self.barButtonPrefix)
    }

    /// The differences between two readings of ``settingsFramesInView(_:)``: an element that
    /// came, went, moved or changed size.
    ///
    /// - Parameters:
    ///   - before: The first reading.
    ///   - after: The second reading.
    /// - Returns: One line for each difference; empty when nothing moved.
    private func movedElements(from before: [String: CGRect], to after: [String: CGRect]) -> [String] {
        var differences: [String] = []
        for name in Set(before.keys).union(after.keys).sorted() {
            guard let was = before[name] else {
                differences.append("\(name) came into view")
                continue
            }
            guard let now = after[name] else {
                differences.append("\(name) left the view")
                continue
            }
            let offsets =
                isComparedByCenter(name)
                ? [was.midX - now.midX, was.midY - now.midY]
                : [was.minX - now.minX, was.minY - now.minY, was.width - now.width, was.height - now.height]
            let moved = offsets.contains { abs($0) > Self.unmovedTolerance }
            if moved { differences.append("\(name): \(was) became \(now)") }
        }
        return differences
    }

    /// Reads the frames once Settings holds still.
    ///
    /// - Parameter app: The app, with Settings open.
    /// - Returns: The frames, by identifier.
    @MainActor
    private func settledSettingsFrames(_ app: XCUIApplication) -> [String: CGRect] {
        waitUntilUnchanged(timeout: .seconds(5)) { settingsFramesInView(app) }
        return settingsFramesInView(app)
    }

    /// Turns Night Mode on and off again from its own row, in the middle of the Settings list,
    /// and compares every frame in view before, between and after.
    ///
    /// - Parameter arguments: Launch arguments besides the scenario, such as the text size.
    @MainActor
    private func checkNightModeRowMovesNothing(_ arguments: [String], file: StaticString = #filePath, line: UInt = #line) throws {
        let app = launch("denied", extraArguments: arguments)
        openSettingsScreen(app)
        let row = settingsElement(app, "settings.nightMode")
        XCTAssertTrue(row.exists, "no Night Mode row", file: file, line: line)
        let normal = settledSettingsFrames(app)
        XCTAssertNotNil(normal["settings.nightMode"], "the Night Mode row isn't in view", file: file, line: line)
        XCTAssertGreaterThan(normal.count, 3, "too few elements to compare: \(normal.keys.sorted())", file: file, line: line)

        flipSwitch(row)
        XCTAssertTrue(nightSearchField(app).appears(timeout: 10), "Night Mode didn't turn on", file: file, line: line)
        let night = settledSettingsFrames(app)
        XCTAssertEqual(
            movedElements(from: normal, to: night), [], "turning Night Mode on moved Settings", file: file, line: line)

        flipSwitch(settingsFrameRow(app, "settings.nightMode"))
        XCTAssertTrue(nightSearchField(app).waitForNonExistence(timeout: 10), "Night Mode didn't turn off", file: file, line: line)
        let normalAgain = settledSettingsFrames(app)
        XCTAssertEqual(
            movedElements(from: night, to: normalAgain), [], "turning Night Mode off moved Settings", file: file, line: line)
    }

    /// A Settings row as it is, without scrolling to it: scrolling would hide a list that moved.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - identifier: The row's identifier.
    /// - Returns: The row.
    @MainActor
    private func settingsFrameRow(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// The report from the iPhone: the Night Mode switch, used in the middle of the list.
    @MainActor
    func testNightModeSwitchMovesNothingInSettings() throws {
        try checkNightModeRowMovesNothing([])
    }

    /// The same at the largest text size, where a switch's explanation is under the switch.
    @MainActor
    func testNightModeSwitchMovesNothingInSettingsAtTheLargestTextSize() throws {
        try checkNightModeRowMovesNothing(Self.largestTextSize)
    }

    /// Night Mode switched from outside Settings, as Siri or the control do, with the list at
    /// its top: the rows under the search field keep their places, and the red field is where
    /// the system's was. The field's own frame is compared at the standard text size only: at
    /// the accessibility sizes the two fields grow differently (the system's room was 134 points
    /// and the red field 72 at the largest size), and only the rows are held in place.
    @MainActor
    func testNightModeMovesNothingAtTheTopOfSettings() throws {
        // On 40 seconds after launch, off again 20 seconds later: time for a slow runner to open
        // Settings and read the frames first.
        let app = launch("denied", extraArguments: ["-NopeSimulatedNightModeSwitch", "40,20"])
        openSettingsScreen(app)
        let systemField = systemSearchField(app)
        XCTAssertTrue(systemField.appears(timeout: 5), "no system search field")
        let systemFrame = systemField.frame
        let normal = settledSettingsFrames(app)
        XCTAssertGreaterThan(normal.count, 3, "too few elements to compare: \(normal.keys.sorted())")

        let nightField = nightSearchField(app)
        XCTAssertTrue(nightField.appears(timeout: 60), "Night Mode didn't turn on")
        let night = settledSettingsFrames(app)
        XCTAssertEqual(movedElements(from: normal, to: night), [], "turning Night Mode on moved the top of Settings")
        let nightFrame = nightField.frame
        XCTAssertEqual(nightFrame.minY, systemFrame.minY, accuracy: Self.searchFieldTolerance, "the search field's top edge moved")
        XCTAssertEqual(nightFrame.height, systemFrame.height, accuracy: Self.searchFieldTolerance, "the search field changed height")

        XCTAssertTrue(nightField.waitForNonExistence(timeout: 40), "Night Mode didn't turn off")
        let normalAgain = settledSettingsFrames(app)
        XCTAssertEqual(movedElements(from: night, to: normalAgain), [], "turning Night Mode off moved the top of Settings")
    }
}
