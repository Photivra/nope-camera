import XCTest

/// UI tests for the buttons of the top bar (issue #242 and Appearance's Done of issue #234;
/// docs/design/release-1.1-final.md, 19 and 27): back, "?" and Done, measured from the screen.
///
/// The accessibility audit can't read a glass bar button's colors, so each button is cut from a
/// screenshot: its mark has 3:1 or more against the most common color inside its frame (the
/// glass, or the page in Night Mode, where the glass is left out), and its mark's vertical
/// center is the title's, within a point. Every button of the bar is at least 44 by 44 points.
///
/// One launch for each appearance: light, dark, two provided themes and Night Mode. Each visits
/// a Settings page (a page pushed in Settings), the Settings list, a camera sheet (Appearance,
/// whose Done was 36 by 36), the Manual Tools sheet and a page pushed in it (Light Meter). Increase
/// Contrast can't be turned on from a UI test; it only darkens what these measure.
extension NopeAppUITests {
    /// The least contrast of a bar button's mark against what is around it: WCAG 2.2's 3:1 for
    /// the parts of a control (1.4.11).
    static let barMarkMinimumContrast = 3.0

    /// How far a mark's vertical center may be from the title's, in points (design 19).
    static let barMarkCenterTolerance: CGFloat = 1

    /// The smallest side of a bar button's target, in points.
    static let barButtonMinimumSide: CGFloat = 44

    /// The appearances measured: a name, the system's setting and the launch arguments.
    static let barAppearances: [(name: String, appearance: XCUIDevice.Appearance, arguments: [String])] = [
        ("light", .light, []),
        ("dark", .dark, []),
        ("Hot Pink", .light, theme("hotPink")),
        ("White", .dark, theme("white")),
        ("Night Mode", .light, nightModeOn),
    ]

    /// A bar button's mark, from a screenshot of the button's frame: its measured contrast
    /// (``MeasuredContrast``) and the vertical center, in points, of the rows that hold pixels
    /// clearly unlike the frame's most common color.
    ///
    /// - Returns: `nil` when the frame can't be read or holds a single color.
    @MainActor
    func barMark(_ app: XCUIApplication, _ button: XCUIElement) -> (contrast: Double, center: CGFloat)? {
        let frame = button.frame
        guard let pixels = themePixels(app, in: frame), let contrast = MeasuredContrast.ratio(ofRGBA: pixels.bytes) else {
            return nil
        }
        var counts: [UInt32: Int] = [:]
        for index in 0..<(pixels.width * pixels.height) {
            let offset = index * 4
            counts[UInt32(pixels.bytes[offset]) << 16 | UInt32(pixels.bytes[offset + 1]) << 8 | UInt32(pixels.bytes[offset + 2]), default: 0] += 1
        }
        guard let background = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        let backgroundLuminance = MeasuredContrast.relativeLuminance(
            red: UInt8(background >> 16 & 0xFF), green: UInt8(background >> 8 & 0xFF), blue: UInt8(background & 0xFF))
        // A pixel of the mark: at least half the measured contrast, so the glass's own soft edge
        // and shading don't count.
        let threshold = max(1.5, (contrast + 1) / 2)
        var rows: [Int] = []
        for row in 0..<pixels.height {
            var marked = 0
            for column in 0..<pixels.width {
                let offset = (row * pixels.width + column) * 4
                let luminance = MeasuredContrast.relativeLuminance(
                    red: pixels.bytes[offset], green: pixels.bytes[offset + 1], blue: pixels.bytes[offset + 2])
                if MeasuredContrast.ratio(luminance, backgroundLuminance) >= threshold { marked += 1 }
            }
            if marked >= 2 { rows.append(row) }
        }
        guard let first = rows.first, let last = rows.last else { return nil }
        let scale = CGFloat(pixels.height) / frame.height
        return (contrast, frame.minY + CGFloat(first + last + 1) / 2 / scale)
    }

    /// How far a pixel's red, green or blue must differ from the bar's to count as the glass or
    /// its outline: the light glass is within a few levels of a light page inside, and its
    /// outline is about 30 levels darker.
    static let glassEdgeDifference = 8

    /// The size of the system's glass behind a bar button, from a screenshot: across and down
    /// through the button's center, the farthest pixel within 26 points that differs from the
    /// bar's color (a corner of a square 60 points wide, which no glass reaches). It looks no
    /// farther, so the next item's glass, 12 points away, isn't counted.
    ///
    /// - Returns: `nil` when the screen can't be read.
    @MainActor
    func glassSize(_ app: XCUIApplication, _ button: XCUIElement) -> CGSize? {
        let element = button.frame
        let around = CGRect(x: element.midX - 30, y: element.midY - 30, width: 60, height: 60)
        guard let pixels = themePixels(app, in: around) else { return nil }
        let width = pixels.width, height = pixels.height
        let scale = CGFloat(width) / around.width
        func color(_ x: Int, _ y: Int) -> [Int] {
            let offset = (y * width + x) * 4
            return [Int(pixels.bytes[offset]), Int(pixels.bytes[offset + 1]), Int(pixels.bytes[offset + 2])]
        }
        let corner = Int(2 * scale)
        let bar = color(corner, corner)
        func differs(_ x: Int, _ y: Int) -> Bool {
            zip(color(x, y), bar).contains { abs($0.0 - $0.1) > Self.glassEdgeDifference }
        }
        let centerX = width / 2, centerY = height / 2, limit = Int(26 * scale)
        func reach(dx: Int, dy: Int) -> Int {
            var farthest = 0
            for step in 0...limit where differs(centerX + dx * step, centerY + dy * step) { farthest = step }
            return farthest + 1
        }
        return CGSize(
            width: CGFloat(reach(dx: -1, dy: 0) + reach(dx: 1, dy: 0)) / scale,
            height: CGFloat(reach(dx: 0, dy: -1) + reach(dx: 0, dy: 1)) / scale)
    }

    /// How far from a bar button's center a tap must still reach it, in points: half the least
    /// side less the half point by which the target checks allow a rounded frame.
    static let barButtonReach: CGFloat = barButtonMinimumSide / 2 - 0.5

    /// A bar button's target, in points: its element's frame; where that is smaller than 44
    /// points, the system's glass around it, measured from the screen (``glassSize(_:_:)``);
    /// and where no glass can be measured either, for a "?", where taps reach it
    /// (``helpButtonAnswersAcrossItsTarget(_:_:)``).
    ///
    /// On iOS 27.2 a "?" is an element of 44 by 44 points. On iOS 26.5 the bar gives its element
    /// 36 points (36 by 36 on glass, 36 by 44 in Night Mode) while taps reach it across 44 by 44
    /// (iPhone 17 Pro Simulator: at 21 points from its center on every side and at the corners,
    /// not at 24), and the glass can't always be measured: Night Mode leaves it out, and in the
    /// iPad's Settings popover iPadOS 26.5 draws it without an outline, within 7 levels of the
    /// bar in light and 2 in dark. There the target is found by tapping.
    @MainActor
    func barButtonTarget(_ app: XCUIApplication, _ button: XCUIElement) -> CGSize {
        let minimum = Self.barButtonMinimumSide
        let frame = button.frame
        func isSmall(_ size: CGSize) -> Bool { size.width < minimum - 0.5 || size.height < minimum - 0.5 }
        guard isSmall(frame.size) else { return frame.size }
        let glass = glassSize(app, button) ?? frame.size
        guard isSmall(glass), button.identifier.hasPrefix("help.button.") else { return glass }
        guard helpButtonAnswersAcrossItsTarget(app, button) else { return glass }
        return CGSize(width: max(glass.width, minimum), height: max(glass.height, minimum))
    }

    /// Whether a "?" answers a tap ``barButtonReach`` points from its center to the left, the
    /// right, above and below: each tap must open its topic (a sheet over the screen, or a page
    /// pushed in Settings), which is then closed again. `false` at the first tap that opens
    /// nothing, or when the screen doesn't come back.
    @MainActor
    func helpButtonAnswersAcrossItsTarget(_ app: XCUIApplication, _ button: XCUIElement) -> Bool {
        let name = button.identifier
        let center = CGPoint(x: button.frame.midX, y: button.frame.midY)
        // The bars on screen, in the tree's order: a topic adds one (a sheet) or replaces the
        // last (a pushed page).
        func bars() -> [String] { app.navigationBars.allElementsBoundByIndex.map(\.identifier) }
        // Every topic starts with its summary (`ManualTopicView`): a tap opened the topic only
        // when a summary shows that didn't before, or, for the Settings list's "?", which opens
        // Help's home page (no summary), when a Help bar shows that didn't before. A tap that
        // reached a neighboring button doesn't count. That also tells a topic pushed over a page of the same title, whose bar
        // reads as before: the Presets topic over the Presets page in the iPad's Settings on
        // iPadOS 26.5, where the page's "?" also stays in the tree, hittable, under the topic.
        let summary = app.descendants(matching: .any).matching(identifier: "help.topic.summary")
        let summariesBefore = summary.count
        func isOnTheScreenItOpenedFrom(_ before: [String]) -> Bool { bars() == before && summary.count == summariesBefore }
        let helpBarsBefore = app.navigationBars.matching(identifier: "Help").count
        func openedItsTopic() -> Bool {
            summary.count > summariesBefore || app.navigationBars.matching(identifier: "Help").count > helpBarsBefore
        }
        let before = bars()
        let reach = Self.barButtonReach
        for (dx, dy) in [(-reach, 0), (reach, 0), (0, -reach), (0, reach)] {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: center.x + dx, dy: center.y + dy)).tap()
            guard waitUntil(timeout: .seconds(3), { openedItsTopic() }) else {
                NSLog("Bar button %@: a tap %.1f, %.1f points from its center opened nothing", name, dx, dy)
                return false
            }
            settle()
            // A sheet: its Done is the one that can be tapped. A pushed page: its back button.
            let isSheet = bars().count > before.count
            let close = app.navigationBars.buttons.matching(NSPredicate(format: isSheet ? "label == 'Done'" : "identifier == 'BackButton'"))
                .allElementsBoundByIndex.first { $0.exists && $0.isHittable }
            guard let close else {
                NSLog("Bar button %@: no way back from its topic", name)
                return false
            }
            close.tap()
            guard waitUntil(timeout: .seconds(5), { isOnTheScreenItOpenedFrom(before) }) else {
                NSLog("Bar button %@: its topic didn't close", name)
                return false
            }
            settle()
        }
        NSLog("Bar button %@: answers taps %.1f points from its center on every side", name, reach)
        return true
    }

    /// Measures every button of a navigation bar: its target, its mark's contrast and its mark's
    /// vertical center against the title's.
    ///
    /// - Parameters:
    ///   - title: The bar's title.
    ///   - expected: The names of buttons the bar must have, by label or identifier.
    ///   - where: The appearance, for the messages.
    ///   - hasLargeTitle: Whether the bar shows a sheet's large title on its own row under the
    ///     buttons (issue #285). The marks are then measured against each other's centers, since
    ///     the title isn't on their row.
    /// - Returns: What fails, one line each.
    @MainActor
    func measureBar(
        _ app: XCUIApplication, title: String, expected: [String], in place: String, hasLargeTitle: Bool = false
    ) -> [String] {
        let bar = app.navigationBars[title]
        guard bar.appears(timeout: 10) else { return ["\(place): no bar titled \(title)"] }
        settle()
        var problems: [String] = []
        for name in expected where !bar.buttons[name].exists {
            problems.append("\(place), \(title): no \(name) in the bar")
        }
        let titleText = bar.staticTexts[title]
        guard titleText.exists else { return problems + ["\(place), \(title): the title isn't text in the bar"] }
        var titleCenter: CGFloat? = hasLargeTitle ? nil : titleText.frame.midY
        attachQuickScreenshot("Bar of \(title), \(place)")
        for button in bar.buttons.allElementsBoundByIndex where button.exists && !button.frame.isEmpty {
            let name = button.identifier.isEmpty ? button.label : button.identifier
            let frame = button.frame
            // On the system's glass the element is the 36-point content and the target is the
            // glass around it: measure the glass where the element is smaller, or, for a "?"
            // whose glass can't be measured, where taps reach it.
            let target = barButtonTarget(app, button)
            NSLog("Bar button %@ on %@, %@: element %.1f × %.1f, target %.1f × %.1f", name, title, place, frame.width, frame.height, target.width, target.height)
            if target.width < Self.barButtonMinimumSide - 1 || target.height < Self.barButtonMinimumSide - 1 {
                problems.append("\(place), \(title): \(name) is \(target.width) × \(target.height), under 44 points")
            }
            guard let mark = barMark(app, button) else {
                problems.append("\(place), \(title): \(name)'s mark couldn't be measured")
                continue
            }
            NSLog("Bar mark %@ on %@, %@: %.2f:1, center %.1f against %.1f", name, title, place, mark.contrast, mark.center, titleCenter ?? mark.center)
            if mark.contrast < Self.barMarkMinimumContrast {
                problems.append(String(format: "%@, %@: %@ measures %.2f:1, under 3:1", place, title, name, mark.contrast))
            }
            // Under a large title, the first mark sets the row the others are measured against.
            let rowCenter = titleCenter ?? mark.center
            titleCenter = rowCenter
            if abs(mark.center - rowCenter) > Self.barMarkCenterTolerance {
                problems.append(String(format: "%@, %@: %@'s center is %.1f points from the title's", place, title, name, mark.center - rowCenter))
            }
        }
        return problems
    }

    /// One appearance: a Settings page and the list, Appearance, Manual Tools and Light Meter.
    ///
    /// - Returns: What fails, one line each.
    @MainActor
    func measureBars(_ name: String, appearance: XCUIDevice.Appearance, arguments: [String]) -> [String] {
        useAppearance(appearance)
        let app = launchOnSettingsPage(
            "manual", page: "settings.formats", title: "Formats",
            extraArguments: arguments + Self.manualControlsOnForShots)
        // The marks are only measured in the named appearance if the app is in it: a Simulator can
        // stop passing the setting on (``StuckAppearance``). A theme and Night Mode set their own
        // light or dark look in every setting.
        if arguments.isEmpty {
            assertAppearance(
                app, isLight: appearance == .light, in: presentedSample(app, navigationBar: "Formats"), "\(name): Formats")
        }
        var problems = measureBar(app, title: "Formats", expected: ["help.button.settings.formats"], in: name)
        if arguments.contains(Self.nightModeOn[0]) {
            // The night back button (items 30 and 35): the element itself is the 44-point target,
            // with no glass around it, and nothing in the bar is outside the red.
            let back = app.navigationBars["Formats"].buttons["BackButton"]
            if !back.exists || back.frame.width < Self.barButtonMinimumSide - 0.5 || back.frame.height < Self.barButtonMinimumSide - 0.5 {
                problems.append("\(name), Formats: the night back button is \(back.frame.size), not 44 by 44")
            }
            problems += nightBarFindings(app, "\(name), Formats", pushed: "Formats")
        }
        app.navigationBars["Formats"].buttons["BackButton"].tap()
        problems += measureBar(app, title: "Settings", expected: ["help.button.settings", "Done"], in: name)
        app.navigationBars["Settings"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        // A camera sheet: Appearance, from Q.
        openAppearance(app)
        problems += measureBar(
            app, title: "Appearance", expected: ["help.button.sheet.appearance", "appearance.done"], in: name,
            hasLargeTitle: true)
        // Appearance's Done (issue #234) answers a tap 20 points below its center: outside the
        // 36-point element, inside its 44-point target.
        let appearanceDone = app.buttons["appearance.done"].frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: appearanceDone.midX, dy: appearanceDone.midY + 20)).tap()
        if !app.navigationBars["Appearance"].waitForNonExistence(timeout: 5) {
            problems.append("\(name): Appearance's Done didn't answer a tap 20 points below its center")
            closeAppearance(app)
        }
        // Manual Tools, then Light Meter pushed in it: back, "?" and the sheet's Done.
        openManualTools(app)
        problems += measureBar(
            app, title: "Manual Tools", expected: ["help.button.sheet.manualTools", "Done"], in: name, hasLargeTitle: true)
        let meter = app.buttons["manualTools.lightMeter"]
        scrollUntilHittable(app, meter)
        meter.tap()
        problems += measureBar(
            app, title: "Light Meter", expected: ["help.button.sheet.lightMeter", "Done"], in: name)
        // The Light Meter's Done closes the whole sheet, not only the page.
        let done = app.navigationBars["Light Meter"].buttons["Done"]
        if done.exists {
            done.tap()
            if !app.navigationBars["Light Meter"].waitForNonExistence(timeout: 5) || app.navigationBars["Manual Tools"].exists {
                problems.append("\(name): Done on Light Meter didn't close the sheet")
            }
        } else {
            problems.append("\(name): no Done on Light Meter to close the sheet")
        }
        app.terminate()
        return problems
    }

    /// Measures the bars in each appearance, and fails with every finding at once.
    @MainActor
    func measureBars(_ appearances: ArraySlice<(name: String, appearance: XCUIDevice.Appearance, arguments: [String])>) {
        let problems = appearances.flatMap { measureBars($0.name, appearance: $0.appearance, arguments: $0.arguments) }
        XCTAssertEqual(problems, [], problems.joined(separator: "\n"))
    }

    @MainActor
    func testBarButtonsLightAndDark() throws {
        measureBars(Self.barAppearances.prefix(2))
    }

    @MainActor
    func testBarButtonsThemesAndNightMode() throws {
        measureBars(Self.barAppearances.suffix(3))
    }

    /// The most a pixel's green or blue may be and still count as the night red or black: Night
    /// Mode's multiply leaves both at 0, and this allows for compression of the screenshot.
    static let nightRedTolerance = 24

    /// The pixels of a frame that are the night red (red above half, green and blue at most
    /// ``nightRedTolerance``) and those that are neither red nor black.
    ///
    /// - Returns: `nil` when the frame can't be read.
    @MainActor
    func nightRedPixels(_ app: XCUIApplication, in frame: CGRect) -> (red: Int, other: Int)? {
        guard let pixels = themePixels(app, in: frame) else { return nil }
        var red = 0, other = 0
        for index in 0..<(pixels.width * pixels.height) {
            let offset = index * 4
            let greenOrBlue = max(Int(pixels.bytes[offset + 1]), Int(pixels.bytes[offset + 2]))
            if greenOrBlue > Self.nightRedTolerance {
                other += 1
            } else if pixels.bytes[offset] > 128 {
                red += 1
            }
        }
        return (red, other)
    }

    /// In Night Mode the "?" of the Settings list and of a pushed Settings page is the night red,
    /// with no pixel of another color (issue 30 of the 1.1 device findings). On a real iPad the
    /// system draws the mark outside Night Mode's multiply and took only the button's tint: white
    /// before the fix. The Simulator draws it inside the multiply, so there this passes either way;
    /// it guards the rule on a device (docs/TESTING.md, device checks).
    @MainActor
    func testHelpMarksAreNightRedInNightMode() throws {
        useAppearance(.light)
        let app = launchOnSettingsPage(
            "manual", page: "settings.formats", title: "Formats", extraArguments: Self.nightModeOn)
        var problems: [String] = []
        func measure(_ identifier: String, on title: String) {
            let button = app.navigationBars[title].buttons[identifier]
            guard button.appears(timeout: 10) else {
                problems.append("no \(identifier) on \(title)")
                return
            }
            settle()
            attachQuickScreenshot("Night Mode ? on \(title)")
            guard let counts = nightRedPixels(app, in: button.frame) else {
                problems.append("\(identifier) couldn't be read")
                return
            }
            NSLog("Night Mode ? %@ on %@: %d red, %d other", identifier, title, counts.red, counts.other)
            if counts.other > 0 { problems.append("\(identifier) on \(title): \(counts.other) pixels not red") }
            if counts.red == 0 { problems.append("\(identifier) on \(title): no red pixel") }
        }
        measure("help.button.settings.formats", on: "Formats")
        app.navigationBars["Formats"].buttons["BackButton"].tap()
        measure("help.button.settings", on: "Settings")
        XCTAssertEqual(problems, [], problems.joined(separator: "\n"))
    }
}
