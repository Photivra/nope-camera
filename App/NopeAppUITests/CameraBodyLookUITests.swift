import XCTest

/// UI tests for Camera Body Look (issue #449): its two switches in the Appearance sheet, and the camera
/// screen drawn as a camera's body, with accessibility audits. What is drawn where, and each color's
/// contrast in every theme, is unit-tested (`NopeSkinTests`, `NopeSkinLayoutTests`, `SkinDrawingTests`);
/// only the running app shows the textures under real text, which Apple's audit measures.
extension NopeAppUITests {
    /// The launch arguments that turn Camera Body Look on, and off.
    static var cameraBodyLookOn: [String] { skin("cameraBody") }
    static var cameraBodyLookOff: [String] { skin("none") }

    /// The launch arguments for a skin: the stored form of its name.
    private static func skin(_ name: String) -> [String] {
        let stored = Data("\"\(name)\"".utf8).map { String(format: "%02x", $0) }.joined()
        return ["-NopeSettings.app.skin", "<\(stored)>"]
    }

    /// The launch arguments for a photo in the viewfinder, the one of the store's pictures.
    private static var photoInTheViewfinder: [String] {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return [
            "-NopeSimulatedViewfinderImage",
            root.appending(path: "store/screenshots/source/viewfinder-creek.heic").path(percentEncoded: false),
        ]
    }

    /// Opens the camera with Camera Body Look on in a theme, keeps a picture of it and audits it.
    @MainActor
    private func checkCameraBodyLook(_ theme: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let app = launch("aids", extraArguments: Self.cameraBodyLookOn + Self.theme(theme) + Self.photoInTheViewfinder)
        waitForTheShutter(app, file: file, line: line)
        settle()
        attachQuickScreenshot("Camera Body Look, \(theme)")
        try audit(app, file: file, line: line)
    }

    @MainActor func testCameraBodyLookInStandard() throws { try checkCameraBodyLook("standard") }

    @MainActor func testCameraBodyLookInWhite() throws { try checkCameraBodyLook("white") }

    @MainActor func testCameraBodyLookInAColor() throws { try checkCameraBodyLook("blue") }

    @MainActor func testCameraBodyLookInADarkColor() throws { try checkCameraBodyLook("darkPurpleAndYellow") }

    @MainActor
    func testCameraBodyLookSideways() throws {
        let app = launch("aids", extraArguments: Self.cameraBodyLookOn + Self.photoInTheViewfinder)
        waitForTheShutter(app)
        if isPad {
            XCUIDevice.shared.orientation = .landscapeLeft
            waitForStillLayout(app, timeout: .seconds(3))
        } else {
            try turnSideways(app)
        }
        attachQuickScreenshot("Camera Body Look, sideways")
        try audit(app)
    }

    @MainActor
    func testCameraBodyLookInVideo() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + Self.cameraBodyLookOn + Self.photoInTheViewfinder)
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 30))
        mode.tap()
        XCTAssertTrue(app.buttons["Record"].appears(timeout: 15))
        settle()
        attachQuickScreenshot("Camera Body Look, Video")
        try audit(app)
    }

    @MainActor
    func testCameraBodyLookAtTheLargestTextSize() throws {
        let app = launch("aids", extraArguments: Self.cameraBodyLookOn + Self.largestTextSize + Self.photoInTheViewfinder)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
        settle()
        // `NopeSpace.m`: the list's space above its first row, which is at rest now.
        let top = app.scrollViews.firstMatch.buttons.firstMatch.frame.minY - 16
        scrollToWholeRows(app, under: top)
        attachQuickScreenshot("Camera Body Look, largest text")
        // The contrast alone: the checks of Dynamic Type and clipped text change the text size, which takes
        // the list back to its start. They are made last, with every other check.
        try audit(app, beforeAnotherRound: { scrollToWholeRows(app, under: top) }, only: .contrast)
        // The Timer's row with its delay, where the first screen doesn't show it.
        if !isWholeInSight(app, "Timer", under: top) {
            scrollToWholeRows(app, under: top, showing: "Timer")
            attachQuickScreenshot("Camera Body Look, largest text, Timer")
            try audit(app, beforeAnotherRound: { scrollToWholeRows(app, under: top, showing: "Timer") }, only: .contrast)
        }
        XCTAssertTrue(isWholeInSight(app, "Timer", under: top), "the list moved during the audit")
        try audit(app, only: Self.auditTypes(contrast: false, dynamicType: true))
    }

    /// The lower end of the part of the scrolling camera where its rows are in sight: the top of the
    /// shutter row, which is pinned over the screen's lower edge.
    @MainActor
    private func rowsInSightEnd(_ app: XCUIApplication) -> CGFloat {
        // `NopeSpace.xs`: the shutter row's space above the shutter.
        app.buttons["Take Photo"].frame.minY - 8
    }

    /// Whether a row of the scrolling camera is whole in sight, from `top` to the shutter row.
    @MainActor
    private func isWholeInSight(_ app: XCUIApplication, _ row: String, under top: CGFloat) -> Bool {
        let frame = app.scrollViews.firstMatch.buttons[row].frame
        return !frame.isEmpty && frame.minY >= top && frame.maxY <= rowsInSightEnd(app)
    }

    /// Scrolls the camera at the largest text size by the least distance after which each row is either
    /// whole in sight or wholly out of it, measured by the rows' frames. The audit also checks text that
    /// is behind the shutter row, and measured the shutter row's own surface as that text's contrast
    /// ("3s" of a half-hidden Timer row, iPad, iOS 27.2). Where no place has whole rows at both ends (the
    /// Timer's row on an iPhone), the upper end may cut a row; the shutter row never does.
    ///
    /// Each row stays at least 4 points from both ends, which the 12 points between two rows allow: with
    /// the first row's lower edge 2.5 points above the screen, the contrast check didn't finish
    /// (docs/TESTING.md, "The camera list's place at the largest text size").
    ///
    /// - Parameters:
    ///   - app: The app, with the camera on screen.
    ///   - top: The upper end of the part where the rows are in sight, under the status bar.
    ///   - row: A row that has to be whole in sight, or `nil`.
    @MainActor
    private func scrollToWholeRows(
        _ app: XCUIApplication, under top: CGFloat, showing row: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        let list = app.scrollViews.firstMatch
        // The distance to scroll up, 0 where the rows are already in place, or `nil` when none was found.
        func distance() -> CGFloat? {
            let bottom = rowsInSightEnd(app), frames = list.buttons.allElementsBoundByIndex.map(\.frame).filter { !$0.isEmpty }
            guard let first = frames.first, let last = frames.last else { return nil }
            let wanted = row.map { list.buttons[$0].frame }
            func fits(_ distance: CGFloat, margin: CGFloat, cutsAtTop: Bool) -> Bool {
                let isWhole = { (frame: CGRect) in
                    frame.minY - distance >= top + margin && frame.maxY - distance <= bottom - margin
                }
                return (wanted.map(isWhole) ?? true)
                    && frames.allSatisfy {
                        isWhole($0) || $0.minY - distance >= bottom + margin
                            || $0.maxY - distance <= (cutsAtTop ? bottom : top) - margin
                    }
            }
            // The list ends 16 points (`NopeSpace.m`) from its first and its last row.
            let reach = (first.minY - 16 - top)...max(first.minY - 16 - top, last.maxY + 16 - bottom)
            for cutsAtTop in [false, true] {
                if fits(0, margin: 4, cutsAtTop: cutsAtTop) { return 0 }
                // A point to spare, so a drag that ends a point off still counts.
                let nearest = (1...1_500).lazy.flatMap { [CGFloat($0), -CGFloat($0)] }
                    .first { reach.contains($0) && fits($0, margin: 5, cutsAtTop: cutsAtTop) }
                if let nearest { return nearest }
            }
            return nil
        }
        // A drag moves the list only after its first points; how many is measured on each drag.
        var lost: CGFloat = 14
        for _ in 0..<12 {
            guard let missing = distance(), missing != 0 else { break }
            let length = min(abs(missing) + lost, list.frame.height / 2), before = list.buttons.firstMatch.frame.minY
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: missing > 0 ? 0.8 : 0.3))
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: missing > 0 ? -length : length)),
                withVelocity: .slow, thenHoldForDuration: 0.3)
            settle()
            let moved = abs(list.buttons.firstMatch.frame.minY - before)
            if moved <= length { lost = min(length - moved, 40) }
        }
        XCTAssertEqual(distance(), 0, "a row is half in sight", file: file, line: line)
        NSLog(
            "Rows in sight %@: %@", "\(top)...\(rowsInSightEnd(app))",
            list.buttons.allElementsBoundByIndex.map { "\($0.label) \($0.frame.minY)-\($0.frame.maxY)" }.joined(separator: ", "))
    }

    @MainActor
    func testCameraBodyLookIsTurnedOffInAppearance() throws {
        let app = launch("aids", extraArguments: Self.photoInTheViewfinder)
        openAppearance(app)
        let look = app.switches["appearance.bodyLook"].firstMatch
        let logo = app.switches["appearance.showLogo"].firstMatch
        XCTAssertTrue(look.appears(timeout: 5))
        XCTAssertEqual(look.value as? String, "1", "on at first, on a new install")
        XCTAssertEqual(logo.value as? String, "1", "on at first")
        settle()
        attachQuickScreenshot("Appearance with Camera Body Look")
        try audit(app, checksDynamicType: false)
        flipSwitch(logo)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { logo.value as? String == "0" })
        flipSwitch(look)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { look.value as? String == "0" })
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !logo.exists }, "Show Logo only with the look")
        closeAppearance(app)
        waitForTheShutter(app)
        settle()
        attachQuickScreenshot("The camera without Camera Body Look")
        try audit(app)
    }
}
