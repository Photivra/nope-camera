import CoreGraphics
import XCTest

/// UI tests for the room around the camera's controls (docs/design/tokens.md, "Spacing";
/// docs/design/screens camera-auto, camera-small, landscape-*, ipad-*, ax-camera): the gap
/// between the picture and the first control row, between the rows, between the items on the
/// picture and its edges, and no two controls overlapping, in portrait, sideways (both ways), on
/// iPad and at the largest text size, each with an accessibility audit.
///
/// The gaps are the design's, in points: 4 (`NopeSpace.xxs`), 8 (`NopeSpace.xs`), 12
/// (`NopeSpace.s`), at least 6 between the picture and the lens row, half of what the 56-point
/// row leaves around a 44-point control (`CameraLayout.lensRowInset`), more where the screen has
/// spare height (`CameraLayout.lensRowTopGap(spareHeight:)`), and at least 8 between two rows'
/// targets (`NopeSize.targetGap`; issue #116, docs/design/finish-1.0.md, section 1).
extension NopeAppUITests {
    /// `NopeSpace.xs`: items on the picture are inset this far from its edges.
    private static let pictureInset: CGFloat = 8

    /// `CameraLayout.lensRowInset`: the gap above and below the lens row's controls, before what
    /// the spare height adds.
    private static let lensRowGap: CGFloat = 6

    /// The gap between the top of the rows and the lens row's controls where the rows overlay
    /// the picture: the lens row's inset less the 2 points the controls move up to keep 8
    /// points from the drive strip (`CameraLayout.lensRowLift(rowGap:)`).
    private static let overlayLensRowGap: CGFloat = 4

    /// The smallest gap between two rows' targets: the lens controls and the drive strip, the
    /// drive strip and the shutter row (`NopeSize.targetGap`, issue #116).
    private static let rowTargetGap: CGFloat = 8

    /// `NopeSpace.s`: the gap between the rows of the scrolling layout.
    private static let scrollingRowGap: CGFloat = 12

    /// Half a point of rounding in the frames the accessibility tree reports.
    private static let rounding: CGFloat = 1

    /// Manual controls on at launch.
    private static let spacingManualOn = ["-NopeSettings.showsManualControls", "YES"]

    /// The camera's controls, by accessibility identifier or label, that must never overlap.
    private static let controlNames = [
        "Photo Format", "ManualControlsButton", "Ultra Wide", "Wide", "Telephoto", "Switch Camera", "Single", "Timer",
        "Burst", "Interval", "Take Photo", "Quick Menu", "Settings", "manualRowManualTools",
        "Exposure Compensation", "ISO", "Aperture", "Focus", "White Balance",
    ]

    /// The frames of the controls that are on screen, by name.
    @MainActor
    private func controlFrames(_ app: XCUIApplication) -> [(name: String, frame: CGRect)] {
        let window = app.windows.firstMatch.frame
        return Self.controlNames.compactMap { name in
            let button = app.buttons[name].firstMatch
            guard button.exists, !button.frame.isEmpty, window.intersects(button.frame) else { return nil }
            // The manual controls slide under Manual Tools where the row is wider than the picture, as on
            // a 375-point iPhone; the accessibility tree reports the whole control. What counts is what shows.
            guard Self.slidingControls.contains(name) else { return (name, button.frame) }
            guard let frame = shownPart(app, of: button.frame) else { return nil }
            return (name, frame)
        }
    }

    /// The manual controls, which slide as one row beside Manual Tools.
    private static let slidingControls = ["ISO", "Shutter", "Aperture", "Exposure Compensation", "Focus", "White Balance"]

    /// `ManualControlRow.fade`: how far the row fades beside Manual Tools.
    private static let rowFade: CGFloat = 26

    /// The part of a manual control's frame that isn't under Manual Tools, which stays at the row's end, or
    /// `nil` when it is wholly past it. The row runs along x; upright-held frames of an iPhone on its side
    /// run along y.
    @MainActor
    private func shownPart(_ app: XCUIApplication, of frame: CGRect) -> CGRect? {
        let tools = app.buttons["manualRowManualTools"].firstMatch
        guard tools.exists else { return frame }
        let end = tools.frame, first = app.buttons["ISO"].firstMatch.frame
        var shown = frame
        if abs(first.midY - end.midY) < end.height / 2 {
            if first.midX < end.midX {
                shown.size.width = min(frame.maxX, end.minX) - frame.minX
            } else {
                shown.origin.x = max(frame.minX, end.maxX)
                shown.size.width = frame.maxX - shown.minX
            }
        } else if first.midY < end.midY {
            shown.size.height = min(frame.maxY, end.minY) - frame.minY
        } else {
            shown.origin.y = max(frame.minY, end.maxY)
            shown.size.height = frame.maxY - shown.minY
        }
        // `CGRect.width` is never negative, so the size itself tells whether anything is left.
        return shown.size.width > 0 && shown.size.height > 0 ? shown : nil
    }

    /// Slides the row of manual controls until a control is whole and clear of the fade beside Manual Tools.
    @MainActor
    private func slideIntoView(_ app: XCUIApplication, _ tile: XCUIElement) {
        let tools = app.buttons["manualRowManualTools"].firstMatch
        guard tools.exists, tile.exists else { return }
        let window = app.windows.firstMatch.frame
        for _ in 0..<4 {
            let end = tools.frame, frame = tile.frame
            let isAtRight = end.midX > window.midX
            let area = isAtRight
                ? CGRect(x: window.minX, y: 0, width: end.minX - Self.rowFade - window.minX, height: window.maxY)
                : CGRect(x: end.maxX + Self.rowFade, y: 0, width: window.maxX - end.maxX - Self.rowFade, height: window.maxY)
            guard !area.contains(frame) else { return }
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: area.midX, dy: end.midY))
            let shift = max(-area.width / 3, min(area.width / 3, area.midX - frame.midX))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: shift, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.3)
            settle()
        }
    }

    /// Fails when any two controls overlap by more than the rounding.
    @MainActor
    private func assertNoOverlap(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let frames = controlFrames(app)
        for (index, first) in frames.enumerated() {
            for second in frames.dropFirst(index + 1) {
                let overlap = first.frame.intersection(second.frame)
                let overlaps = !overlap.isNull && overlap.width > Self.rounding && overlap.height > Self.rounding
                XCTAssertFalse(overlaps, "\(context): \(first.name) \(first.frame) overlaps \(second.name) \(second.frame)", file: file, line: line)
            }
        }
    }

    /// Fails when `upper` doesn't end at least `gap` points above `lower`.
    private func assertGap(
        _ upper: CGRect, above lower: CGRect, atLeast gap: CGFloat, _ message: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertGreaterThanOrEqual(
            lower.minY - upper.maxY, gap - Self.rounding, "\(message): \(upper) and \(lower)", file: file, line: line)
    }

    /// Fails when the element isn't inside the area inset by `inset` on every side.
    private func assertInside(
        _ frame: CGRect, _ area: CGRect, inset: CGFloat, _ message: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let inner = area.insetBy(dx: inset - Self.rounding, dy: inset - Self.rounding)
        XCTAssertTrue(inner.contains(frame), "\(message): \(frame) isn't \(inset) points inside \(area)", file: file, line: line)
    }

    /// The frames of the stacked layout's rows, top to bottom.
    @MainActor
    private func stackedRows(_ app: XCUIApplication) -> (picture: CGRect, lensRow: CGRect, strip: CGRect, shutter: CGRect) {
        let lensRow = ["ManualControlsButton", "Ultra Wide", "Wide", "Telephoto", "Switch Camera"]
            .map { app.buttons[$0].firstMatch }
            .filter(\.exists)
            .map(\.frame)
            .reduce(CGRect.null) { $0.union($1) }
        let strip = ["Single", "Timer", "Burst", "Interval"]
            .map { app.buttons[$0].firstMatch }
            .filter(\.exists)
            .map(\.frame)
            .reduce(CGRect.null) { $0.union($1) }
        return (app.otherElements["Viewfinder"].frame, lensRow, strip, app.buttons["Take Photo"].frame)
    }

    /// Checks the stacked layout's gaps: the status above the picture; the lens row 6 points
    /// below the picture (or, where the rows overlay it, 4 points inside their band); the drive
    /// strip at least 8 points below the lens row; the shutter at least 8 points below the strip;
    /// the manual readouts 8 points inside the picture and above the rows; nothing overlapping.
    @MainActor
    private func assertStackedSpacing(
        _ app: XCUIApplication, _ context: String, isSideways: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) {
        let rows = stackedRows(app)
        let rowsOverlay = rows.lensRow.minY - Self.overlayLensRowGap < rows.picture.maxY - Self.rounding
        if !rowsOverlay {
            assertGap(rows.picture, above: rows.lensRow, atLeast: Self.lensRowGap, "\(context): the lens row touches the picture", file: file, line: line)
        }
        assertGap(rows.lensRow, above: rows.strip, atLeast: Self.rowTargetGap, "\(context): the drive strip touches the lens row", file: file, line: line)
        assertGap(rows.strip, above: rows.shutter, atLeast: Self.rowTargetGap, "\(context): the shutter touches the drive strip", file: file, line: line)
        let format = app.buttons["Photo Format"]
        if format.exists, !isSideways {
            XCTAssertLessThanOrEqual(format.frame.maxY, rows.picture.minY + Self.rounding, "\(context): the status runs onto the picture", file: file, line: line)
        }
        // The visible picture: above the rows where they overlay it.
        var visible = rows.picture
        if rowsOverlay { visible.size.height = rows.lensRow.minY - Self.overlayLensRowGap - visible.minY }
        let readouts = ["Exposure Compensation", "ISO", "manualRowManualTools"].map { app.buttons[$0].firstMatch }.filter(\.exists)
        for readout in readouts {
            assertInside(readout.frame, visible, inset: Self.pictureInset, "\(context): \(readout.label) is too close to the picture's edge", file: file, line: line)
        }
        assertNoOverlap(app, context, file: file, line: line)
    }

    /// Portrait iPhone, in full auto and with manual controls on, and with Q open: every gap is
    /// at least the design's, and nothing overlaps. On a 4.7-inch iPhone the rows overlay the
    /// picture and the readouts stay above them.
    @MainActor
    func testCameraSpacingPortrait() throws {
        let app = launch("manual")
        let manual = app.buttons["ManualControlsButton"]
        XCTAssertTrue(manual.appears(timeout: 20))
        guard !hasControlsBesideThePicture(app) else {
            throw XCTSkip("The controls are beside the picture here; testCameraSpacingOnIPad checks the column.")
        }
        settle()
        assertStackedSpacing(app, "full auto")
        try audit(app)
        manual.tap()
        XCTAssertTrue(app.buttons["manualRowManualTools"].appears(timeout: 5))
        settle()
        assertStackedSpacing(app, "manual")
        // Q's panel: 8 points inside the screen's sides and 8 points above the shutter row.
        app.buttons["Quick Menu"].tap()
        let hide = app.buttons["Hide Controls"]
        XCTAssertTrue(hide.appears(timeout: 5))
        settle()
        let window = app.windows.firstMatch.frame
        let shutter = app.buttons["Take Photo"].frame
        for tile in [hide, app.buttons["Settings"]] {
            // The tiles sit 16 points inside the panel, which is 8 inside the screen.
            XCTAssertGreaterThanOrEqual(tile.frame.minX - window.minX, 3 * Self.pictureInset - Self.rounding, tile.label)
            XCTAssertGreaterThanOrEqual(window.maxX - tile.frame.maxX, 3 * Self.pictureInset - Self.rounding, tile.label)
            assertGap(tile.frame, above: shutter, atLeast: 3 * Self.pictureInset, "Q's panel runs into the shutter row")
        }
        try audit(app)
    }

    /// Sideways, both ways: the picture keeps its size and moves at most the status line's height
    /// toward the far end; the lens row keeps its gap
    /// from the picture (it touched it, with the lenses turned upright, at 0.5× wider than the
    /// row); the shutter keeps its gap from the strip; the turned status, mode name and readouts
    /// stay 8 points inside the picture, above any rows over it; nothing overlaps.
    @MainActor
    func testCameraSpacingSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real; testCameraSpacingOnIPad covers it.") }
        let app = launch("manual", extraArguments: Self.spacingManualOn)
        XCTAssertTrue(app.buttons["manualRowManualTools"].appears(timeout: 20))
        settle()
        let portraitPicture = app.otherElements["Viewfinder"].frame
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            try turnSideways(app, to: orientation)
            let context = "sideways \(orientation.rawValue)"
            let rows = stackedRows(app)
            // Held sideways the picture keeps its size and moves up into the empty status line,
            // at most by that line's height, so that the black on both sides of it as held is
            // more even (the maintainer's request of 2026-12-30; 106 to 62 points on a 402
            // point wide iPhone, measured in the Simulator).
            XCTAssertEqual(rows.picture.size.width, portraitPicture.width, accuracy: Self.rounding, "\(context): the picture changed size when the iPhone turned")
            XCTAssertEqual(rows.picture.size.height, portraitPicture.height, accuracy: Self.rounding, "\(context): the picture changed size when the iPhone turned")
            XCTAssertEqual(rows.picture.minX, portraitPicture.minX, accuracy: Self.rounding, "\(context): the picture moved sideways when the iPhone turned")
            XCTAssertLessThanOrEqual(rows.picture.minY, portraitPicture.minY + Self.rounding, "\(context): the picture moved toward the rows when the iPhone turned")
            XCTAssertGreaterThanOrEqual(rows.picture.minY, portraitPicture.minY - Self.statusRow - Self.rounding, "\(context): the picture moved further than the status line's height")
            assertStackedSpacing(app, context, isSideways: true)
            var visible = rows.picture
            if rows.lensRow.minY - Self.overlayLensRowGap < rows.picture.maxY - Self.rounding { visible.size.height = rows.lensRow.minY - Self.overlayLensRowGap - visible.minY }
            for element in [app.buttons["Photo Format"].firstMatch, app.staticTexts["Single"].firstMatch] where element.exists {
                assertInside(element.frame, visible, inset: Self.pictureInset, "\(context): \(element.label) is too close to the picture's edge")
            }
            // Text drawn a quarter turn is measured unturned by the audit (see
            // testCameraShellSideways); those findings are skipped here.
            try app.performCompleteAccessibilityAudit { issue in
                guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
                guard let element = issue.currentElement else { return false }
                return issue.auditType == .contrast && element.frame.height > element.frame.width
            }
        }
        XCUIDevice.shared.orientation = .portrait
    }

    /// iPad, portrait and landscape: the column's controls keep 8 points from the picture; the
    /// format status, pills, readouts and drive strip stay 8 points inside it; nothing overlaps;
    /// Q's panel stays inside the picture beside the column.
    @MainActor
    func testCameraSpacingOnIPad() throws {
        guard isPad else { throw XCTSkip("The column layout is checked on iPad.") }
        let app = launch("manual", extraArguments: Self.spacingManualOn)
        XCTAssertTrue(app.buttons["manualRowManualTools"].appears(timeout: 20))
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            // The turn: until the layout holds still, at most 1.5 seconds (issue #334).
            waitForStillLayout(app, timeout: .milliseconds(1500))
            settle()
            let context = "iPad \(orientation.rawValue)"
            let picture = app.otherElements["Viewfinder"].frame
            for name in ["Settings", "ManualControlsButton", "Quick Menu", "Take Photo", "Switch Camera", "Wide"] {
                let control = app.buttons[name].firstMatch
                guard control.exists else { continue }
                XCTAssertGreaterThanOrEqual(control.frame.minX - picture.maxX, Self.pictureInset - Self.rounding, "\(context): \(name) is too close to the picture")
            }
            for name in ["Photo Format", "Single", "Interval", "Exposure Compensation", "manualRowManualTools"] {
                let item = app.buttons[name].firstMatch
                guard item.exists else { continue }
                // Where the space above and under the picture holds them (held upright), the format
                // and the drive strip lie beside the picture, not on it.
                if item.frame.intersects(picture) {
                    assertInside(item.frame, picture, inset: Self.pictureInset, "\(context): \(name) is too close to the picture's edge")
                } else {
                    XCTAssertTrue(
                        item.frame.maxY <= picture.minY || item.frame.minY >= picture.maxY,
                        "\(context): \(name) is beside the picture, not above or under it: \(item.frame)")
                }
            }
            assertNoOverlap(app, context)
            try audit(app)
            app.buttons["Quick Menu"].tap()
            let hide = app.buttons["Hide Controls"]
            XCTAssertTrue(hide.appears(timeout: 5))
            settle()
            // The tiles are 16 points inside the panel, which is 8 points from the column and
            // inside the window.
            let column = ["ManualControlsButton", "quickMenuButton"].map { app.buttons[$0].firstMatch.frame.minX }.min() ?? 0
            let panelTiles = hide.frame.union(app.buttons["quick.settings"].frame)
            XCTAssertGreaterThanOrEqual(column - panelTiles.maxX, 3 * Self.pictureInset - Self.rounding, "\(context): Q's panel runs into the column")
            assertInside(panelTiles, app.windows.firstMatch.frame, inset: 3 * Self.pictureInset, "\(context): Q's panel is too close to the window's edge")
            try audit(app)
            app.buttons["Quick Menu"].tap()
            XCTAssertTrue(waitUntilSpacingGone(hide))
        }
        XCUIDevice.shared.orientation = .portrait
    }

    /// The largest text size (the scrolling layout, in every window): the rows are 12 points
    /// apart and don't overlap, the picture's neighbors keep 12 points from it, and the pinned
    /// shutter row's Q and shutter don't overlap.
    @MainActor
    func testCameraSpacingAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.largestTextSize + Self.spacingManualOn)
        let manual = app.buttons["ManualControlsButton"]
        XCTAssertTrue(manual.appears(timeout: 20))
        settle()
        let picture = app.otherElements["Viewfinder"].frame
        let format = app.buttons["Photo Format"]
        if format.exists {
            assertGap(format.frame, above: picture, atLeast: Self.scrollingRowGap, "the format status touches the picture")
        }
        let quick = app.buttons["Quick Menu"].frame
        let shutter = app.buttons["Take Photo"].frame
        XCTAssertGreaterThanOrEqual(quick.minX - shutter.maxX, Self.pictureInset - Self.rounding, "Q touches the shutter")
        // The rows below the picture, in order, each fully on screen.
        let window = app.windows.firstMatch.frame
        let rows = ["ManualControlsButton", "Ultra Wide", "Wide", "Single", "Timer"]
            .map { app.buttons[$0].firstMatch }
            .filter { $0.exists && window.contains($0.frame) && $0.frame.maxY < quick.minY }
            .map(\.frame)
            .sorted { $0.minY < $1.minY }
        for (upper, lower) in zip(rows, rows.dropFirst()) {
            assertGap(upper, above: lower, atLeast: Self.scrollingRowGap, "two rows are closer than the design's 12 points")
        }
        if let first = rows.first, first.minY > picture.maxY {
            assertGap(picture, above: first, atLeast: Self.scrollingRowGap, "the first row touches the picture")
        }
        try auditScrollingScreen(app, checksContrast: false)
    }

    // MARK: - The spare height shared between the rows (issue #116)

    /// `NopeSize.minTarget`: the smallest target.
    private static let minTarget: CGFloat = 44

    /// `NopeSize.shutterRowMin`: the shutter row's smallest height.
    private static let shutterRowMin: CGFloat = 88

    /// `CameraLayout.minimumRowGap`, `maximumRowGap`: the row gap's first share and its cap.
    private static let rowGapFirst: CGFloat = 2
    private static let rowGapCap: CGFloat = 24

    /// The status line's height (`NopeSize.statusRow`) at the default text size.
    private static let statusRow: CGFloat = 44

    /// The picture's top edge, the gap between the lens row and the drive strip, and the space
    /// the spare height adds above the lens row, by screen size, from docs/design/finish-1.0.md,
    /// 1.3 and 1.7: the picture is where it was before issue #116, below the safe area's top
    /// inset and the status line, as measured on the iOS 27.2 Simulators. Screens not listed are
    /// checked against the rule alone.
    /// Since the rows reach through the whole Home indicator's inset and the spare height is
    /// shared in quarters (the maintainer's decisions of 2026-12-30), the gaps are those of
    /// `CameraShellTests`' table. Measured on the iOS 27.2 Simulators: 375 x 667, 375 x 812,
    /// 402 x 874, 430 x 932 and 440 x 956; the others are worked out from the rule.
    private static let designedRows: [(size: CGSize, pictureTop: CGFloat, rowGap: CGFloat, topGap: CGFloat)] = [
        (CGSize(width: 375, height: 667), 64, 0, 0),
        (CGSize(width: 375, height: 812), 94, 7, 7),
        (CGSize(width: 393, height: 852), 103, 9, 9),
        (CGSize(width: 402, height: 874), 106, 11, 11),
        (CGSize(width: 390, height: 844), 91, 11, 11),
        (CGSize(width: 414, height: 896), 92, 16, 16),
        (CGSize(width: 430, height: 932), 103, 16, 16),
        (CGSize(width: 440, height: 956), 106, 18, 18),
        (CGSize(width: 428, height: 926), 91, 19, 19),
    ]

    /// The gap the design gives a spare height (`CameraLayout.rowGap(spareHeight:)`): a quarter
    /// of it, and at least its first 2 points.
    private static func designedRowGap(spareHeight: CGFloat) -> CGFloat {
        guard spareHeight > 0 else { return 0 }
        return min(max(min(spareHeight, rowGapFirst), spareHeight / 4).rounded(.down), rowGapCap)
    }

    /// The space the design adds above the lens row for a spare height
    /// (`CameraLayout.lensRowTopGap(spareHeight:)`): a quarter of it.
    private static func designedTopGap(spareHeight: CGFloat) -> CGFloat {
        guard spareHeight > 0 else { return 0 }
        return min((spareHeight / 4).rounded(.down), rowGapCap)
    }

    /// The frames of every target in the stacked layout's rows, by name.
    @MainActor
    private func stackedTargets(_ app: XCUIApplication) -> (lensRow: [(String, CGRect)], strip: [(String, CGRect)], shutterRow: [(String, CGRect)]) {
        func frames(_ names: [String]) -> [(String, CGRect)] {
            names.map { (name: $0, element: app.buttons[$0].firstMatch) }
                .filter { $0.element.exists && !$0.element.frame.isEmpty }
                .map { ($0.name, $0.element.frame) }
        }
        return (
            frames(["ManualControlsButton", "Ultra Wide", "Wide", "Telephoto", "Switch Camera"]),
            frames(["Single", "Timer", "Burst", "Bracket", "Interval"]),
            frames(["openPhotos", "Last Photo", "Take Photo", "quickMenuButton"])
        )
    }

    /// Waits up to ten seconds until the camera has finished appearing: the shutter is drawn at
    /// its full 76 points and its frame stops changing. On a busy Simulator the screen was still
    /// growing into place after the usual pause (a 30 × 15 point Manual Controls button, right
    /// to left on a 402 × 874 point iPhone).
    @MainActor
    private func waitUntilCameraIsInPlace(_ app: XCUIApplication) {
        let shutter = app.buttons["Take Photo"]
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(10)
        var last = CGRect.null
        while clock.now < deadline {
            let frame = shutter.exists ? shutter.frame : .null
            if frame.width >= 76 - Self.rounding, frame == last { return }
            last = frame
            // Fixed wait: the pause between two checks of a condition (the shutter in place).
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "Camera in place")], timeout: 0.5)
        }
    }

    /// Records the measured rows of the stacked layout with a screenshot, so the run's result
    /// bundle holds the numbers and the picture of each case.
    @MainActor
    private func recordRows(_ app: XCUIApplication, _ context: String, _ summary: String) {
        XCTContext.runActivity(named: "\(context): \(summary)") { activity in
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "spacing \(context)"
            shot.lifetime = .keepAlways
            activity.add(shot)
        }
    }

    /// Checks issue #116's rule in the stacked layout: the picture is the window's width and
    /// 4:3, where it was; every target in the rows is at least 44 points and 8 points from the
    /// targets of the next row; the space above the lens row and the gap between it and the
    /// drive strip are the ones the spare height gives (the design's table where the screen is
    /// listed); and the shutter row takes the rest, with the shutter centered where it has 8
    /// points above it.
    @MainActor
    private func assertRowsShareTheSpareHeight(
        _ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let window = app.windows.firstMatch.frame
        let rows = stackedRows(app)
        let targets = stackedTargets(app)
        XCTAssertFalse(targets.lensRow.isEmpty || targets.strip.isEmpty, "\(context): the rows aren't shown", file: file, line: line)
        // The picture keeps its size.
        XCTAssertEqual(rows.picture.minX, window.minX, accuracy: Self.rounding, "\(context): the picture moved sideways", file: file, line: line)
        XCTAssertEqual(rows.picture.width, window.width, accuracy: Self.rounding, "\(context): the picture isn't the window's width", file: file, line: line)
        XCTAssertEqual(rows.picture.height, rows.picture.width * 4 / 3, accuracy: Self.rounding, "\(context): the picture isn't 4:3", file: file, line: line)
        // Every target is at least 44 points, and 8 points from the next row's targets.
        for (name, frame) in targets.lensRow + targets.strip + targets.shutterRow {
            XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), Self.minTarget - Self.rounding, "\(context): \(name) \(frame) is smaller than 44 points", file: file, line: line)
        }
        let lens = targets.lensRow.map(\.1).reduce(CGRect.null) { $0.union($1) }
        let strip = targets.strip.map(\.1).reduce(CGRect.null) { $0.union($1) }
        for (name, frame) in targets.shutterRow {
            assertGap(strip, above: frame, atLeast: Self.rowTargetGap, "\(context): \(name) is closer than 8 points to the drive strip", file: file, line: line)
        }
        assertGap(lens, above: strip, atLeast: Self.rowTargetGap, "\(context): the lens controls are closer than 8 points to the drive strip", file: file, line: line)
        // The shares of the spare height. The shutter row starts at the strip's lower edge. Where
        // the shutter has more than 8 points above it, it is centered in the row, so the row's
        // height, and with it the spare height, follows from where the shutter is; a shorter row
        // moves it down to keep 8 points above it.
        let shutter = rows.shutter
        let aboveShutter = shutter.minY - strip.maxY
        let isCentered = aboveShutter > Self.rowTargetGap + Self.rounding / 2
        // The rows overlay the picture when their top edge, 4 points above the lens controls
        // there, is above the picture's lower edge (on a 5.4-inch iPhone by 4 points).
        let rowsOverlay = lens.minY - Self.overlayLensRowGap < rows.picture.maxY - Self.rounding
        let gap = strip.minY - lens.maxY - Self.lensRowGap
        // What the spare height adds above the lens row, beyond the row's own 6 points.
        let topGap = rowsOverlay ? 0 : max(lens.minY - rows.picture.maxY - Self.lensRowGap, 0)
        let shutterRow = 2 * aboveShutter + shutter.height
        let spare = rowsOverlay || !isCentered ? 0 : max(shutterRow - Self.shutterRowMin + gap + topGap, 0)
        let summary = String(
            format: "window %.0f × %.0f, picture %.1f to %.1f (%.1f × %.1f), lens controls %.1f to %.1f, drive strip %.1f to %.1f, shutter %.1f to %.1f; picture-to-lens %.1f, lens-to-strip %.1f, strip-to-shutter %.1f, rows %@, spare %@, row gap %.1f",
            window.width, window.height, rows.picture.minY, rows.picture.maxY, rows.picture.width, rows.picture.height, lens.minY,
            lens.maxY, strip.minY, strip.maxY, shutter.minY, shutter.maxY, lens.minY - rows.picture.maxY, strip.minY - lens.maxY,
            shutter.minY - strip.maxY,
            rowsOverlay ? "over the picture" : "below the picture", isCentered ? String(format: "%.1f", spare) : "under 6", max(gap, 0))
        recordRows(app, context, summary)
        if rowsOverlay {
            // No spare height: the lens controls move up 2 points inside the rows instead, and the
            // shutter row is at its smallest with the shutter 8 points below the strip.
            XCTAssertEqual(strip.minY - lens.maxY, Self.rowTargetGap, accuracy: Self.rounding, "\(context): \(summary)", file: file, line: line)
            XCTAssertEqual(shutter.minY - strip.maxY, Self.rowTargetGap, accuracy: Self.rounding, "\(context): \(summary)", file: file, line: line)
        } else {
            assertGap(rows.picture, above: lens, atLeast: Self.lensRowGap, "\(context): the lens row touches the picture", file: file, line: line)
            if isCentered {
                XCTAssertEqual(gap, Self.designedRowGap(spareHeight: spare), accuracy: Self.rounding, "\(context): \(summary)", file: file, line: line)
                XCTAssertEqual(topGap, Self.designedTopGap(spareHeight: spare), accuracy: Self.rounding, "\(context): not the rule's space above the lens row: \(summary)", file: file, line: line)
            }
        }
        let size = CGSize(width: min(window.width, window.height), height: max(window.width, window.height))
        if let designed = Self.designedRows.first(where: { $0.size == size }) {
            XCTAssertEqual(rows.picture.minY, designed.pictureTop, accuracy: Self.rounding, "\(context): the picture moved: \(summary)", file: file, line: line)
            if !rowsOverlay {
                XCTAssertEqual(gap, designed.rowGap, accuracy: Self.rounding, "\(context): not the design's gap: \(summary)", file: file, line: line)
                XCTAssertEqual(topGap, designed.topGap, accuracy: Self.rounding, "\(context): not the design's space above the lens row: \(summary)", file: file, line: line)
            }
        }
        assertNoOverlap(app, context, file: file, line: line)
    }

    /// On an iPad the column's shutter stands in the middle between the picture and the screen's
    /// edge, within a point, and the picture and the column's buttons are inside the screen, left to
    /// right and right to left, in Photo and in Video (the maintainer's decision of 2026-12-30). A UI
    /// test, because how SwiftUI mirrors a moved view shows only in the laid-out frames: right to
    /// left the column once ran off the screen in Video.
    @MainActor
    func testColumnControlsAreCenteredBesideThePictureOnIPad() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "an iPhone has no column beside the picture")
        defer { XCUIDevice.shared.orientation = .portrait }
        for (direction, arguments) in [("left to right", []), ("right to left", Self.rightToLeft)] {
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + arguments)
            let mode = app.buttons["cameraModeButton"].firstMatch
            XCTAssertTrue(mode.appears(timeout: 20), direction)
            for (name, shutterName) in [("Photo", "Take Photo"), ("Video", "Record")] {
                if name == "Video" { mode.tap() }
                let shutter = app.buttons[shutterName].firstMatch
                XCTAssertTrue(shutter.appears(timeout: 10), "\(name), \(direction)")
                for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                    XCUIDevice.shared.orientation = orientation
                    settle()
                    let window = app.windows.firstMatch.frame
                    let picture = app.otherElements["Viewfinder"].firstMatch.frame
                    let frame = shutter.frame
                    let context = "\(name), \(direction), \(orientation == .portrait ? "upright" : "sideways"): shutter \(frame), picture \(picture), window \(window)"
                    let isTrailing = frame.midX > picture.midX
                    let toPicture = isTrailing ? frame.minX - picture.maxX : picture.minX - frame.maxX
                    let toEdge = isTrailing ? window.maxX - frame.maxX : frame.minX - window.minX
                    XCTAssertEqual(toPicture, toEdge, accuracy: 1 + Self.rounding / 2, context)
                    XCTAssertTrue(window.insetBy(dx: -Self.rounding, dy: -Self.rounding).contains(picture), context)
                    for control in ["quickMenuButton", "ManualControlsButton", "cameraModeButton"] {
                        XCTAssertTrue(window.contains(app.buttons[control].firstMatch.frame), "\(control), \(context)")
                    }
                }
                XCUIDevice.shared.orientation = .portrait
                settle()
            }
            app.terminate()
        }
    }

    /// Checks the rows of a sideways iPhone: every target stands as high as it stands upright, and
    /// the shutter row's targets in the same place, within a point. The controls stay in place when
    /// the iPhone turns, and only the picture moves, up into the empty status line (the maintainer's
    /// request of 2026-12-30). So the space between the picture and the lens row grows by that move
    /// and isn't spare height to share: the shares are checked upright only
    /// (``assertRowsShareTheSpareHeight(_:_:file:line:)``).
    ///
    /// - Parameters:
    ///   - app: The app, sideways.
    ///   - upright: The targets measured upright, from ``stackedTargets(_:)``.
    ///   - context: The case, for the messages.
    @MainActor
    private func assertRowsStandWhereUpright(
        _ app: XCUIApplication, _ upright: [(String, CGRect)], _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let rows = stackedTargets(app)
        let sideways = rows.lensRow + rows.strip + rows.shutterRow
        XCTAssertFalse(rows.lensRow.isEmpty || rows.strip.isEmpty || rows.shutterRow.isEmpty, "\(context): the rows aren't shown", file: file, line: line)
        XCTAssertEqual(sideways.map(\.0), upright.map(\.0), "\(context): not the upright controls", file: file, line: line)
        for ((name, frame), (_, before)) in zip(sideways, upright) {
            let message = "\(context): \(name) is at \(frame), upright at \(before)"
            XCTAssertEqual(frame.minY, before.minY, accuracy: Self.rounding, message, file: file, line: line)
            XCTAssertEqual(frame.maxY, before.maxY, accuracy: Self.rounding, message, file: file, line: line)
            // Across, Manual Controls and the drive strip are their symbols alone sideways, without
            // their words, so they are narrower and the strip closes up.
            if rows.shutterRow.contains(where: { $0.0 == name }) {
                XCTAssertEqual(frame.minX, before.minX, accuracy: Self.rounding, message, file: file, line: line)
                XCTAssertEqual(frame.maxX, before.maxX, accuracy: Self.rounding, message, file: file, line: line)
            }
        }
        recordRows(app, context, sideways.map { "\($0.0) \($0.1)" }.joined(separator: ", "))
        assertNoOverlap(app, context, file: file, line: line)
    }

    /// Issue #116 on iPhone: the spare height below the picture is shared between the gap under
    /// the lens row and the shutter row; the picture keeps its size, and its place while upright; every target is 44
    /// points and 8 points from the next row. Checked in full auto, with manual controls on, right
    /// to left and in night mode, each with an accessibility audit. Sideways, both ways, the rows
    /// stand where they stand upright.
    @MainActor
    func testCameraRowsShareTheSpareHeight() throws {
        guard !isPad else { throw XCTSkip("The stacked layout is the iPhone's; testCameraColumnGivesTheShutterRoom checks the column.") }
        let cases: [(name: String, arguments: [String], turns: Bool)] = [
            ("full auto", [], true),
            ("manual", Self.spacingManualOn, false),
            ("right to left", Self.rightToLeft, false),
            ("night mode", ["-NopeSettings.isNightModeOn", "YES"], false),
        ]
        for testCase in cases {
            let app = launch("manual", extraArguments: testCase.arguments)
            XCTAssertTrue(app.buttons["ManualControlsButton"].appears(timeout: 20))
            settle()
            waitUntilCameraIsInPlace(app)
            assertRowsShareTheSpareHeight(app, testCase.name)
            // Full auto in portrait is audited by testCameraSpacingPortrait (docs/TESTING.md, "Audit coverage").
            if testCase.name != "full auto" { try audit(app) }
            guard testCase.turns else { continue }
            let portraitPicture = app.otherElements["Viewfinder"].frame
            let portraitRows = stackedTargets(app)
            let portraitTargets = portraitRows.lensRow + portraitRows.strip + portraitRows.shutterRow
            for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
                try turnSideways(app, to: orientation)
                let context = "\(testCase.name), sideways \(orientation.rawValue)"
                // Held sideways the picture keeps its size and moves up into the empty status
                // line, at most by that line's height (testCameraSpacingSideways; the maintainer's
                // request of 2026-12-30: 106 to 62 points on a 402 point wide iPhone).
                let picture = app.otherElements["Viewfinder"].frame
                XCTAssertEqual(picture.width, portraitPicture.width, accuracy: Self.rounding, "\(context): the picture changed size when the iPhone turned")
                XCTAssertEqual(picture.height, portraitPicture.height, accuracy: Self.rounding, "\(context): the picture changed size when the iPhone turned")
                XCTAssertEqual(picture.minX, portraitPicture.minX, accuracy: Self.rounding, "\(context): the picture moved sideways when the iPhone turned")
                XCTAssertLessThanOrEqual(picture.minY, portraitPicture.minY + Self.rounding, "\(context): the picture moved toward the rows when the iPhone turned")
                XCTAssertGreaterThanOrEqual(picture.minY, portraitPicture.minY - Self.statusRow - Self.rounding, "\(context): the picture moved further than the status line's height")
                assertRowsStandWhereUpright(app, portraitTargets, context)
            }
            XCUIDevice.shared.orientation = .portrait
        }
    }

    /// Issue #116 on iPad (the column layout): in a window at least 644 points tall Q and Last
    /// Photo are 16 points from the shutter, in portrait and landscape, also right to left and in
    /// night mode; the picture is 4:3 and beside the column; nothing overlaps.
    @MainActor
    func testCameraColumnGivesTheShutterRoom() throws {
        guard isPad else { throw XCTSkip("The column layout is checked on iPad.") }
        let cases: [(name: String, arguments: [String])] = [
            ("full auto", []), ("right to left", Self.rightToLeft), ("night mode", ["-NopeSettings.isNightModeOn", "YES"]),
        ]
        for testCase in cases {
            try checkColumnShutterRoom(launch("manual", extraArguments: testCase.arguments), testCase.name)
        }
    }

    /// The column's checks of ``testCameraColumnGivesTheShutterRoom()`` in portrait and landscape.
    @MainActor
    private func checkColumnShutterRoom(_ app: XCUIApplication, _ name: String) throws {
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            // The turn: until the layout holds still, at most 1.5 seconds (issue #334).
            waitForStillLayout(app, timeout: .milliseconds(1500))
            settle()
            waitUntilCameraIsInPlace(app)
            let context = "iPad \(name) \(orientation.rawValue)"
            let window = app.windows.firstMatch.frame
            let picture = app.otherElements["Viewfinder"].frame
            let quick = app.buttons["quickMenuButton"].frame
            let shutter = app.buttons["Take Photo"].frame
            let photos = app.buttons["openPhotos"].exists ? app.buttons["openPhotos"].frame : app.buttons["Last Photo"].firstMatch.frame
            let gap: CGFloat = window.height >= 644 ? 16 : Self.rowTargetGap
            let summary = String(
                format: "window %.0f × %.0f, picture %.1f × %.1f, Q to shutter %.1f, shutter to Last Photo %.1f", window.width, window.height,
                picture.width, picture.height, shutter.minY - quick.maxY, photos.minY - shutter.maxY)
            recordRows(app, context, summary)
            XCTAssertEqual(shutter.minY - quick.maxY, gap, accuracy: Self.rounding, "\(context): \(summary)")
            XCTAssertEqual(photos.minY - shutter.maxY, gap, accuracy: Self.rounding, "\(context): \(summary)")
            let ratio = max(picture.width, picture.height) / min(picture.width, picture.height)
            XCTAssertEqual(ratio, 4 / 3, accuracy: 0.01, "\(context): the picture isn't 4:3: \(summary)")
            // Beside the column: right to left, the column is on the left.
            let besideColumn = picture.maxX <= quick.minX - Self.pictureInset + Self.rounding || picture.minX >= quick.maxX + Self.pictureInset - Self.rounding
            XCTAssertTrue(besideColumn, "\(context): the picture runs under the column: \(picture), Q \(quick)")
            assertNoOverlap(app, context)
            try audit(app)
        }
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Camera rows: gaps, tile insets and the edge fade (issue #169)

    /// `NopeSpace.xs`: the least gap between the visible shapes of two drive words.
    private static let driveWordGap: CGFloat = 8

    /// `NopeSpace.xxs`: the least inset of a readout's text from its tile's sides.
    private static let readoutTextInset: CGFloat = 4

    /// `NopeSize.edgeFade`: how far the edge fade reaches into a scrolling row.
    private static let edgeFade: CGFloat = 16

    /// One pixel, in points: the most a measured gap or inset may fall short by (the frames and
    /// the screenshot are in whole pixels).
    ///
    /// - Parameter app: The app on screen, whose screenshot gives the pixels per point.
    @MainActor
    private func onePixel(_ app: XCUIApplication) -> CGFloat {
        guard let image = app.screenshot().image.cgImage, app.frame.width > 0 else { return 1 }
        return app.frame.width / CGFloat(image.width)
    }

    /// The drive words, in the strip's order.
    private static let driveWords = ["Single", "Timer", "Burst", "Bracket", "Interval"]

    /// The manual readouts, in the row's order.
    private static let readouts = ["Exposure Compensation", "ISO", "Shutter", "Aperture", "Focus", "White Balance"]

    /// Reduce Transparency, simulated: the system setting has no launch argument
    /// (`EdgeFadeRule.simulatesReduceTransparency`, Debug builds only).
    private static let reduceTransparency = ["-NopeSimulatedReduceTransparency", "YES"]

    /// Launches the camera in Astro, which turns the Manual bar on with the lens's highest ISO,
    /// "12,096" on the simulated wide lens: the five-digit value of the design (25.2).
    @MainActor
    private func launchInAstro(_ arguments: [String]) -> XCUIApplication {
        let app = launch("manual", extraArguments: arguments)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        turnOnAstro(app)
        settle()
        return app
    }

    /// The drive strip's words that are drawn, each by its lowest button with the name (the
    /// status line may name the mode too), with its frame.
    @MainActor
    private func driveWordFrames(_ app: XCUIApplication) -> [(name: String, frame: CGRect)] {
        Self.driveWords.compactMap { name in
            let matches = app.buttons.matching(NSPredicate(format: "label == %@", name)).allElementsBoundByIndex
            guard let lowest = matches.filter({ !$0.frame.isEmpty }).max(by: { $0.frame.minY < $1.frame.minY }) else { return nil }
            return (name, lowest.frame)
        }
    }

    /// Fails when two neighboring drive words are closer than 8 points: side by side in the
    /// strip, or one above the other in the scrolling layout's rows. A word's frame is its target,
    /// at least its visible capsule, so the shapes are at least as far apart as the frames.
    @MainActor
    private func assertDriveWordGaps(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let words = driveWordFrames(app)
        let pixel = onePixel(app)
        XCTAssertGreaterThanOrEqual(words.count, 5, "\(context): the drive words aren't shown", file: file, line: line)
        let sideBySide = words.count > 1 && abs(words[0].frame.midY - words[1].frame.midY) < 1
        let ordered = words.sorted { sideBySide ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY }
        for (first, second) in zip(ordered, ordered.dropFirst()) {
            let gap = sideBySide ? second.frame.minX - first.frame.maxX : second.frame.minY - first.frame.maxY
            XCTAssertGreaterThanOrEqual(
                gap, Self.driveWordGap - pixel,
                "\(context): \(first.name) \(first.frame) and \(second.name) \(second.frame) are \(gap) points apart", file: file, line: line)
        }
    }

    /// The screenshot's pixels of a rectangle of the app, as 8-bit sRGB (four bytes a pixel),
    /// with the image's scale; attached to the test.
    @MainActor
    private func pixels(_ app: XCUIApplication, in frame: CGRect, _ name: String) -> (bytes: [UInt8], width: Int, height: Int, scale: CGFloat)? {
        let appFrame = app.frame
        guard !frame.isEmpty, appFrame.width > 0, let whole = app.screenshot().image.cgImage else { return nil }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        guard let image = whole.cropping(to: cut), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = "\(name) at \(frame)"
        attachment.lifetime = .keepAlways
        add(attachment)
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? (bytes, width, height, scale) : nil
    }

    /// The brightest channel of a pixel: white text and Night Mode's red text both read high.
    private static func brightness(_ bytes: [UInt8], _ offset: Int) -> UInt8 {
        max(bytes[offset], bytes[offset + 1], bytes[offset + 2])
    }

    /// Fails when a readout's text is closer than 4 points to its tile's sides. The text is found
    /// in a screenshot of the tile as its brightest pixels (the label's white, or red in Night
    /// Mode), away from the tile's outline; the ink of the letters is inside the text's frame. A
    /// control set by hand is a bright tile with dark text, so there it is the darkest pixels.
    @MainActor
    private func assertReadoutTextInsets(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        var measured = 0
        for name in Self.readouts {
            let tile = app.buttons[name].firstMatch
            slideIntoView(app, tile)
            guard tile.exists, !tile.frame.isEmpty, app.windows.firstMatch.frame.contains(tile.frame) else { continue }
            let frame = tile.frame
            guard let shot = pixels(app, in: frame, "\(context): \(name)") else {
                XCTFail("\(context): no screenshot of \(name)", file: file, line: line)
                continue
            }
            // Skip the outline (1 point, at each side) and the rounded corners (12 points,
            // `NopeRadius.small`, at the top and bottom, where the outline curves inward); the
            // value's line is in the band between them.
            let edge = Int((2 * shot.scale).rounded(.up)), band = Int((12 * shot.scale).rounded(.up))
            let fill = Self.brightness(shot.bytes, (shot.height / 2 * shot.width + edge) * 4)
            let isText: (UInt8) -> Bool = fill > 127 ? { $0 < 64 } : { $0 > 190 }
            var columns = [Int]()
            for x in edge..<max(shot.width - edge, edge) {
                for y in band..<max(shot.height - band, band) where isText(Self.brightness(shot.bytes, (y * shot.width + x) * 4)) {
                    columns.append(x)
                    break
                }
            }
            guard let first = columns.min(), let last = columns.max() else {
                XCTFail("\(context): no text found in \(name) \(frame)", file: file, line: line)
                continue
            }
            measured += 1
            let leading = CGFloat(first) / shot.scale, trailing = CGFloat(shot.width - 1 - last) / shot.scale
            XCTContext.runActivity(named: "\(context): \(name) text \(leading) and \(trailing) points from the sides of \(frame)") { _ in }
            XCTAssertGreaterThanOrEqual(min(leading, trailing), Self.readoutTextInset - 1 / shot.scale, "\(context): \(name)'s text is \(min(leading, trailing)) points from its tile's side", file: file, line: line)
        }
        XCTAssertGreaterThanOrEqual(measured, 4, "\(context): the readouts aren't shown", file: file, line: line)
    }

    /// Issue #169 (design, 25.2): in Astro with the Manual bar open and ISO 12,096, no two drive
    /// words are closer than 8 points and no readout's text is closer than 4 points to its tile's
    /// sides, at the default and the largest text size, in Night Mode and right to left, on
    /// iPhone and iPad; the ISO readout still reads its whole value; audits pass.
    @MainActor
    func testCameraRowsKeepTheirGapsAndInsets() throws {
        let cases: [(name: String, arguments: [String])] = [
            ("default", []), ("largest text", Self.largestTextSize), ("night mode", ["-NopeSettings.isNightModeOn", "YES"]),
            ("right to left", Self.rightToLeft),
        ]
        for testCase in cases {
            let app = launchInAstro(testCase.arguments)
            let context = testCase.name
            assertDriveWordGaps(app, context)
            let iso = app.buttons["ISO"].firstMatch
            if testCase.arguments == Self.largestTextSize {
                // The list of the scrolling layout replaces the readouts: the value is whole.
                XCTAssertTrue(element(app, containing: "12,096").exists, "\(context): the ISO value isn't whole")
                try auditScrollingScreen(app)
            } else {
                XCTAssertTrue(iso.appears(timeout: 5), "\(context): no ISO readout")
                XCTAssertEqual(iso.value as? String, "Manual, 12,096", "\(context): VoiceOver reads the whole value")
                assertReadoutTextInsets(app, context)
                try audit(app)
            }
            app.terminate()
        }
    }

    /// The drive strip's scrolling row on iPhone (design, 25.2): it fades toward the edge that
    /// hides words, and with Reduce Transparency the cut word is at full strength there; a word
    /// under the fade is hittable, and choosing it scrolls it clear of the fade; the row scrolls
    /// to its last word, and the fade moves to the other edge. Left to right and right to left.
    /// On iPad the strip fits, so it neither scrolls nor fades.
    @MainActor
    func testDriveStripFadesTowardHiddenWords() throws {
        if isPad {
            // The iPad's strip fits its capsule with every word, so it doesn't scroll and has no
            // fade (design, 25.2: a row that fits has none).
            let app = launch("manual")
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            settle()
            XCTAssertEqual(driveWordFrames(app).count, Self.driveWords.count, "every word is offered")
            XCTAssertFalse(app.scrollViews["driveStripScroll"].exists, "the iPad's drive strip scrolls")
            // On the picture or under it (upright, where the space holds it), the strip is there
            // and takes touches: it was once left out where the format lies above the picture.
            for name in Self.driveWords {
                XCTAssertTrue(driveStripWord(app, name).isHittable, "\(name) isn't hittable")
            }
            return
        }
        // With five words (issue #214: Astro left the row) the strip fits wider iPhones at the
        // default text size; there it neither scrolls nor fades, as on iPad.
        let fits = launch("manual")
        XCTAssertTrue(fits.buttons["Take Photo"].appears(timeout: 20))
        settle()
        if !fits.scrollViews["driveStripScroll"].appears(timeout: 3) {
            XCTAssertEqual(driveWordFrames(fits).count, Self.driveWords.count, "every word is offered")
            for name in Self.driveWords {
                XCTAssertTrue(driveStripWord(fits, name).isHittable, "\(name) isn't hittable")
            }
            return
        }
        fits.terminate()
        for (direction, arguments) in [("left to right", [String]()), ("right to left", Self.rightToLeft)] {
            let isRightToLeft = !arguments.isEmpty
            // The edge that hides words at the start: trailing, which is the left right to left.
            let faded = try fadedEdgeStrength(arguments, isRightToLeft: isRightToLeft, "\(direction), faded")
            let plain = try fadedEdgeStrength(arguments + Self.reduceTransparency, isRightToLeft: isRightToLeft, "\(direction), Reduce Transparency")
            XCTAssertGreaterThan(plain.strongest, 190, "\(direction): with Reduce Transparency the cut word isn't at full strength")
            XCTAssertLessThan(faded.total, plain.total * 0.75, "\(direction): the edge that hides words doesn't fade")
            XCTAssertGreaterThan(faded.oppositeStrongest, 190, "\(direction): the edge with nothing beyond it fades")
            try selectingAWordUnderTheFadeScrollsItClear(arguments, isRightToLeft: isRightToLeft, direction)
        }
    }

    /// The drive words' light in the 16 points of the scrolling row at the edge that hides words
    /// at the start, where the fade is: its brightest pixel and the sum of every pixel's brightest
    /// channel; and the brightest pixel in the outer 4 points of the opposite edge. After a launch
    /// with the arguments. Fails unless a word is cut by that edge.
    @MainActor
    private func fadedEdgeStrength(_ arguments: [String], isRightToLeft: Bool, _ context: String) throws -> (strongest: UInt8, total: Double, oppositeStrongest: UInt8) {
        let app = launch("manual", extraArguments: arguments)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let row = app.scrollViews["driveStripScroll"]
        XCTAssertTrue(row.appears(timeout: 5), "\(context): the drive strip doesn't scroll on this iPhone")
        settle()
        let frame = row.frame
        let hidingEdge = isRightToLeft ? frame.minX : frame.maxX
        let cut = driveWordFrames(app).first { underTheFade($0.frame, row: frame, isRightToLeft: isRightToLeft) }
        XCTAssertNotNil(cut, "\(context): no word is under the fade at \(hidingEdge)")
        // The word's capsule is unfilled; its letters are in the middle band of the row.
        let middle = frame.insetBy(dx: 0, dy: frame.height * 0.3)
        func light(in band: CGRect, _ name: String) -> (strongest: UInt8, total: Double) {
            guard let shot = pixels(app, in: band, "\(context): \(name)") else { return (0, 0) }
            let values = stride(from: 0, to: shot.bytes.count, by: 4).map { Self.brightness(shot.bytes, $0) }
            return (values.max() ?? 0, values.reduce(0) { $0 + Double($1) })
        }
        let fade = CGRect(x: isRightToLeft ? frame.minX : frame.maxX - Self.edgeFade, y: middle.minY, width: Self.edgeFade, height: middle.height)
        let opposite = CGRect(x: isRightToLeft ? frame.maxX - 4 : frame.minX, y: middle.minY, width: 4, height: middle.height)
        // At the start the selected word, Single, is at the opposite edge; its filled capsule
        // reaches it.
        let hiding = light(in: fade, "hiding edge")
        let result = (hiding.strongest, hiding.total, light(in: opposite, "opposite edge").strongest)
        app.terminate()
        return result
    }

    /// Whether a word reaches into the fade at the edge that hides words at the start (the
    /// trailing 16 points of the row), with more than 4 points of it in the row. The edge can
    /// fall in the 8-point gap between two words, so the word need not be cut by it.
    private func underTheFade(_ word: CGRect, row: CGRect, isRightToLeft: Bool) -> Bool {
        isRightToLeft
            ? word.minX < row.minX + Self.edgeFade && word.maxX > row.minX + 4
            : word.maxX > row.maxX - Self.edgeFade && word.minX < row.maxX - 4
    }

    /// Taps the word under the fade at the edge that hides words, and checks that it is selected and
    /// scrolled clear of the fade; then scrolls to the last word, which is wholly in view.
    @MainActor
    private func selectingAWordUnderTheFadeScrollsItClear(_ arguments: [String], isRightToLeft: Bool, _ context: String) throws {
        let app = launch("manual", extraArguments: arguments)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let row = app.scrollViews["driveStripScroll"]
        XCTAssertTrue(row.appears(timeout: 5))
        settle()
        let frame = row.frame
        let hidingEdge = isRightToLeft ? frame.minX : frame.maxX
        guard let cut = driveWordFrames(app).first(where: { underTheFade($0.frame, row: frame, isRightToLeft: isRightToLeft) }) else {
            XCTFail("\(context): no word is under the fade at \(hidingEdge)")
            return
        }
        let word = app.buttons.matching(NSPredicate(format: "label == %@", cut.name)).allElementsBoundByIndex
            .max { $0.frame.minY < $1.frame.minY }
        let target = try XCTUnwrap(word)
        XCTAssertTrue(target.isHittable, "\(context): \(cut.name) under the fade isn't hittable")
        // A person taps the part of the word that shows, under the fade: the middle of the part
        // of its frame inside the row.
        let shown = cut.frame.intersection(frame)
        XCTAssertGreaterThan(shown.width, 4, "\(context): too little of \(cut.name) shows")
        target.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: shown.midX - cut.frame.minX, dy: shown.midY - cut.frame.minY))
            .tap()
        let selected = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", cut.name)).firstMatch
        XCTAssertTrue(selected.appears(timeout: 5), "\(context): \(cut.name) isn't selected")
        settle()
        // Clear of the fade: 16 points inside an edge, or at an edge with nothing beyond it (the
        // row's first or last word scrolled to that end), where there is no fade.
        let words = driveWordFrames(app)
        let chosen = words.first { $0.name == cut.name }?.frame ?? .null
        let rowStart = words.map(\.frame.minX).min() ?? 0, rowEnd = words.map(\.frame.maxX).max() ?? 0
        let clearOfLeft = chosen.minX >= frame.minX + Self.edgeFade - Self.rounding
            || (abs(chosen.minX - rowStart) < Self.rounding && rowStart >= frame.minX - Self.rounding)
        let clearOfRight = chosen.maxX <= frame.maxX - Self.edgeFade + Self.rounding
            || (abs(chosen.maxX - rowEnd) < Self.rounding && rowEnd <= frame.maxX + Self.rounding)
        XCTAssertTrue(clearOfLeft && clearOfRight, "\(context): \(cut.name) \(chosen) isn't scrolled clear of the fade in \(frame)")
        // A bracket, interval or burst word may open nothing; back to Single, then to the end.
        driveStripWord(app, "Single").tap()
        settle()
        for _ in 0..<4 {
            if isRightToLeft { row.swipeRight() } else { row.swipeLeft() }
        }
        settle()
        let last = driveWordFrames(app).last?.frame ?? .null
        XCTAssertTrue(
            last.minX >= frame.minX - Self.rounding && last.maxX <= frame.maxX + Self.rounding,
            "\(context): the row doesn't scroll to its last word: \(last) in \(frame)")
        XCTAssertTrue(driveStripWord(app, "Interval").isHittable, "\(context): the last word isn't hittable")
        try audit(app)
        app.terminate()
    }

    /// Waits until an element is gone.
    @MainActor
    private func waitUntilSpacingGone(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }
}
