import XCTest

/// UI tests of the watch remote's rows (issue #226; docs/design/release-1.1-final.md, 9): every
/// row is a rounded rectangle the main button's width, with the main button's leading and
/// trailing edges; its icon in a fixed column; its title, forward mark and secondary lines inside
/// the row's inset; and each secondary line, wrapped or not, starting at the title's text edge.
/// The rows are drawn at the accessibility text sizes; at the default sizes the bottom bar's
/// Delay item and result chip stand in for them and don't change.
///
/// The parts' frames come from the Debug build's report in the `WatchScreen` element's value
/// (`WatchRowLayout`), in each row's own coordinates; the row's own frame and the main button's
/// come from the accessibility tree. Run on the 46 mm Simulator in CI and on the 40 mm Simulator
/// on the Mac (plan 1.1.0-final, 3.7 and section 8). The phone is simulated.
extension NopeWatchUITests {
    /// The row's side padding, in points (design 9).
    static let rowSidePadding: CGFloat = 12

    /// The row's padding above and below, in points (design 9).
    static let rowVerticalPadding: CGFloat = 8

    /// The smallest height of a row, in points: the smallest target.
    static let rowMinHeight: CGFloat = 44

    /// How far, in points, a measured frame may differ and still count as the same edge: the
    /// accessibility frames are rounded to half a point.
    static let rowTolerance: CGFloat = 1

    /// The launch argument that shows the Try Again row (Debug builds only), until the remote
    /// reports that it stopped asking (decision 144 (a)).
    static let tryAgainRow = ["-NopeWatchTryAgainRow"]

    // MARK: The tests

    /// Connecting, at the largest text size: the Delay row's value is inside its inset, under
    /// the title's text, and the row shares the main button's edges.
    @MainActor
    func testTheDelayRowWhileConnectingAtTheLargestTextSize() throws {
        let app = launchAtTheLargestTextSize("connecting", status: "Connecting…")
        let delay = app.buttons["WatchDelay"]
        scroll(to: delay, in: app)
        XCTAssertEqual(delay.label, "Delay")
        XCTAssertEqual(delay.value as? String, "Off")
        expectRow("WatchDelay", lines: 1, opensSomething: true, in: app)
        attachScreenshot(of: app, named: "watch-rows-connecting-largest")
        try audit(app)
    }

    /// Ready, after a photo, at the largest text size: the Last photo row's age and result are
    /// each under the title's text, the result wrapped or not, and both rows share the main
    /// button's edges. VoiceOver reads the row as before.
    @MainActor
    func testTheRowsAfterAPhotoAtTheLargestTextSize() throws {
        let app = launchAtTheLargestTextSize("ready", status: "Camera ready")
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        expectLastPhoto("Saved and signed", in: app)
        scroll(to: lastResult(in: app), in: app)
        expectRow("WatchResult", lines: 2, opensSomething: true, in: app)
        attachScreenshot(of: app, named: "watch-rows-ready-largest")
        try audit(app)
        let delay = app.buttons["WatchDelay"]
        scroll(to: delay, in: app)
        expectRow("WatchDelay", lines: 1, opensSomething: true, in: app)
        XCTAssertGreaterThan(delay.frame.minY, lastResult(in: app).frame.maxY, "Delay is under Last photo")
        attachScreenshot(of: app, named: "watch-rows-ready-largest-delay")
        try audit(app)
    }

    /// At the default text size there are no rows: Delay and the last result stay in the bottom
    /// bar, as before (design 9), and the column reports no row.
    @MainActor
    func testTheDefaultTextSizeKeepsTheBottomBar() throws {
        let app = takePhoto(in: "ready")
        expectLastPhoto("Saved and signed", in: app)
        XCTAssertEqual(lastResult(in: app).value as? String, "whole", "the chip's words are cut short")
        XCTAssertTrue(app.buttons["WatchDelay"].exists)
        XCTAssertTrue(rowLayouts(in: app).isEmpty, "rows at the default size: \(screenValue(in: app))")
        XCTAssertLessThan(
            app.buttons["WatchDelay"].frame.width, shutter(in: app).frame.width,
            "Delay is the bar's item, not a row the main button's width")
        attachScreenshot(of: app, named: "watch-rows-default")
    }

    /// The Try Again row (strings 514 and 513), at the default and the largest text sizes: no
    /// forward mark, the reason under the title's text, the main button's edges, and VoiceOver's
    /// name and value.
    @MainActor
    func testTheTryAgainRow() throws {
        let app = launch("unreachable", extraArguments: Self.tryAgainRow)
        XCTAssertTrue(waitForLabel(status(in: app), "Can't reach your phone"), status(in: app).label)
        let row = app.buttons["WatchTryAgain"]
        scroll(to: row, in: app)
        XCTAssertEqual(row.label, "Try Again")
        XCTAssertEqual(row.value as? String, "Can't reach your iPhone.")
        XCTAssertTrue(row.isEnabled)
        expectRow("WatchTryAgain", lines: 1, opensSomething: false, in: app)
        attachScreenshot(of: app, named: "watch-rows-try-again")
        try audit(app)
        app.terminate()

        let largest = launchAtTheLargestTextSize("unreachable", status: "Can't reach your phone", extraArguments: Self.tryAgainRow)
        scroll(to: largest.buttons["WatchTryAgain"], in: largest)
        expectRow("WatchTryAgain", lines: 1, opensSomething: false, in: largest)
        attachScreenshot(of: largest, named: "watch-rows-try-again-largest")
        try audit(largest)
    }

    // MARK: Checks

    /// Checks one row: the drawn row is the reported one, at least 44 points high, with the main
    /// button's leading and trailing edges; the icon, title, forward mark and every line inside
    /// the row's inset; the title after the icon's column; every line starting at the title's
    /// text edge; the forward mark at the inset's trailing edge, on the title's first line.
    ///
    /// - Parameters:
    ///   - name: The row's accessibility identifier.
    ///   - lines: How many secondary lines it has.
    ///   - opensSomething: Whether it shows the forward mark.
    ///   - app: The running app.
    @MainActor
    func expectRow(_ name: String, lines: Int, opensSomething: Bool, in app: XCUIApplication) {
        let element = app.buttons[name]
        XCTAssertTrue(element.waitForExistence(timeout: 10), name)
        guard let layout = rowLayouts(in: app)[name] else {
            XCTFail("\(name) reports no layout: \(screenValue(in: app))")
            return
        }
        let tolerance = Self.rowTolerance
        let frame = element.frame
        let button = mainButton(in: app).frame
        XCTContext.runActivity(named: "\(name): \(frame) by the main button \(button); \(layout)") { _ in }

        // The drawn row is the measured one, and its size.
        XCTAssertEqual(frame.width, layout.size.width, accuracy: tolerance, "\(name): the report is the drawn row")
        XCTAssertGreaterThanOrEqual(frame.height, Self.rowMinHeight - tolerance, "\(name) is at least 44 points high")
        // The main button's edges.
        XCTAssertEqual(frame.minX, button.minX, accuracy: tolerance, "\(name) shares the main button's leading edge")
        XCTAssertEqual(frame.maxX, button.maxX, accuracy: tolerance, "\(name) shares the main button's trailing edge")

        // Every part inside the inset.
        let inset = CGRect(origin: .zero, size: layout.size)
            .insetBy(dx: Self.rowSidePadding, dy: Self.rowVerticalPadding)
            .insetBy(dx: -tolerance, dy: -tolerance)
        for (part, partFrame) in layout.parts {
            XCTAssertTrue(inset.contains(partFrame), "\(name): \(part) \(partFrame) is inside the row's inset \(inset)")
        }

        guard let icon = layout.parts["icon"], let title = layout.parts["title"] else {
            XCTFail("\(name) has no icon or title: \(layout)")
            return
        }
        XCTAssertGreaterThanOrEqual(title.minX, icon.maxX - tolerance, "\(name): the title starts after the icon's column")
        for index in stride(from: 1, through: lines, by: 1) {
            guard let line = layout.parts["line\(index)"] else {
                XCTFail("\(name) has no line \(index): \(layout)")
                continue
            }
            XCTAssertEqual(line.minX, title.minX, accuracy: tolerance, "\(name): line \(index) starts at the title's text edge")
            XCTAssertGreaterThanOrEqual(line.minY, title.maxY - tolerance, "\(name): line \(index) is under the title")
        }
        XCTAssertNil(layout.parts["line\(lines + 1)"], "\(name) has \(lines) lines")

        guard opensSomething else {
            XCTAssertNil(layout.parts["mark"], "\(name) opens nothing, so it has no forward mark")
            return
        }
        guard let mark = layout.parts["mark"] else {
            XCTFail("\(name) has no forward mark: \(layout)")
            return
        }
        XCTAssertEqual(
            mark.maxX, layout.size.width - Self.rowSidePadding, accuracy: tolerance,
            "\(name): the forward mark is at the inset's trailing edge")
        XCTAssertGreaterThanOrEqual(mark.minX, title.maxX - tolerance, "\(name): the forward mark follows the title")
        XCTAssertLessThanOrEqual(
            mark.midY, title.minY + min(title.height, 2 * mark.height), "\(name): the forward mark is on the title's first line")
    }

    /// The main button, whichever it is in this state.
    @MainActor
    func mainButton(in app: XCUIApplication) -> XCUIElement {
        for identifier in ["WatchShutter", "WatchStopBurst", "WatchCancelTimer"] where app.buttons[identifier].exists {
            return app.buttons[identifier]
        }
        return shutter(in: app)
    }

    /// The `WatchScreen` element's value in Debug builds, or "".
    @MainActor
    func screenValue(in app: XCUIApplication) -> String {
        let screen = app.descendants(matching: .any)["WatchScreen"]
        guard screen.waitForExistence(timeout: 10) else { return "" }
        return screen.value as? String ?? ""
    }

    /// The rows' layouts the Debug build reports, by the row's identifier: the part of the
    /// `WatchScreen` value after "rows", as `Name{size WxH part x y w h …}` for each row.
    @MainActor
    func rowLayouts(in app: XCUIApplication) -> [String: ReportedRowLayout] {
        ReportedRowLayout.parse(screenValue(in: app))
    }
}

/// A row's layout as the Debug build reports it: its size, and its parts' frames in the row's
/// own coordinates (`WatchRowLayout` in the app).
struct ReportedRowLayout: CustomStringConvertible {
    /// The row's size, in points.
    let size: CGSize

    /// The parts' frames by name: "icon", "title", "mark", "line1"….
    let parts: [String: CGRect]

    /// The layout, for failure messages.
    var description: String {
        "size \(size) " + parts.keys.sorted().map { "\($0) \(parts[$0] ?? .zero)" }.joined(separator: " ")
    }

    /// Reads every row from the screen's value: "large, fits, content 84 in 124, rows
    /// WatchDelay{size 150.0x52.0 icon 12.0 10.0 22.0 18.0 title …}".
    ///
    /// - Parameter value: The `WatchScreen` element's value.
    /// - Returns: The rows by name; empty when there are none.
    static func parse(_ value: String) -> [String: ReportedRowLayout] {
        guard let rowsStart = value.range(of: ", rows") else { return [:] }
        var rows: [String: ReportedRowLayout] = [:]
        for chunk in value[rowsStart.upperBound...].split(separator: "}") {
            let pieces = chunk.split(separator: "{", maxSplits: 1)
            guard pieces.count == 2 else { continue }
            let name = pieces[0].trimmingCharacters(in: .whitespaces)
            var tokens = pieces[1].split(separator: " ").map(String.init)
            guard tokens.count >= 2, tokens[0] == "size" else { continue }
            let sizes = tokens[1].split(separator: "x").compactMap { Double($0) }
            guard sizes.count == 2 else { continue }
            tokens.removeFirst(2)
            var parts: [String: CGRect] = [:]
            while tokens.count >= 5 {
                let numbers = tokens[1 ... 4].compactMap { Double($0) }
                if numbers.count == 4 {
                    parts[tokens[0]] = CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
                }
                tokens.removeFirst(5)
            }
            rows[name] = ReportedRowLayout(size: CGSize(width: sizes[0], height: sizes[1]), parts: parts)
        }
        return rows
    }
}
