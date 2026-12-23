import XCTest

/// UI tests for moving the histogram, the false-color legend and the live camera readout (issue
/// #259; docs/design/release-1.2.md, section 13). The rules (where an overlay may stay, the steps,
/// the stored places, presets and Factory Defaults) are unit-tested in `OverlayPlacementTests` and
/// `MovableOverlayFramesTests`; these check what needs the running app: that a drag
/// moves an overlay and a tap doesn't, that stored places are drawn in every layout without
/// covering a control or another overlay (the no-overlap matrix), right to left, and the audits.
final class MoveOverlaysUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    override func tearDown() {
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    /// The launch arguments for right-to-left layout.
    private static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// The manual camera with the histogram, the readout and false color on, so all three
    /// movable overlays show.
    private static let threeOverlays = [
        "-NopeSimulatedCamera", "manual", "-NopeSettings.showsManualControls", "YES", "-NopeSettings.overlays.showsHistogram", "YES",
        "-NopeSettings.overlays.showsLiveReadout", "YES", "-NopeSettings.overlays.showsFalseColor", "YES",
    ]

    /// The accessibility identifiers of the three overlays.
    private static let identifiers = ["histogram", "liveReadout", "falseColorLegend"]

    /// Whether the tests run on an iPad.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// The stored form of all three overlays placed at one spot in a layout, so each but the
    /// first must move aside (`OverlayPlaces`).
    ///
    /// - Parameters:
    ///   - x: The spot's distance from the leading edge, as a fraction of the picture.
    ///   - y: The spot's distance from the top, as a fraction of the picture.
    ///   - layout: `upright`, `sideways` or `column`.
    /// - Returns: The launch arguments.
    private static func allAt(x: Double, y: Double, layout: String) -> [String] {
        let place = String(format: "%.3f,%.3f", x, y)
        let value = ["histogram", "legend", "readout"].map { "\($0)@\(layout)=\(place)" }.joined(separator: ";")
        return ["-NopeSettings.overlays.places", value]
    }

    /// Launches the app turned to an orientation, and waits for the overlays.
    @MainActor
    private func launch(_ arguments: [String], orientation: UIDeviceOrientation = .portrait) -> XCUIApplication {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = orientation
        app.launchArguments = arguments
        app.launchAfterThePreviousRunExits()
        XCUIDevice.shared.orientation = orientation
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
        XCTAssertTrue(overlay(app, "histogram").appears(timeout: 10), "the histogram shows")
        // The live analysis's first frames, and the turn.
        waitForStillLayout(app, timeout: .seconds(2.5))
        return app
    }

    /// The overlay with an identifier.
    @MainActor
    private func overlay(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// A drag, with no hold first, moves the histogram, which stays where it is released; a tap
    /// leaves it where it is. The drag goes down the picture, where a swipe hides the controls,
    /// and the histogram with them: that it is still shown says the picture didn't take the drag.
    @MainActor
    func testDragMovesTheHistogram() throws {
        let app = launch(Self.threeOverlays)
        let histogram = overlay(app, "histogram")
        let picture = app.otherElements["Viewfinder"].frame
        let before = histogram.frame

        histogram.tap()
        // Fixed wait: the test checks that nothing moves after the tap, so time has to pass.
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(histogram.frame.midX, before.midX, accuracy: 1, "a tap doesn't move it")
        XCTAssertEqual(histogram.frame.midY, before.midY, accuracy: 1, "a tap doesn't move it")

        // To the middle of the picture's leading half, clear of every row.
        let start = histogram.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let target = app.coordinate(withNormalizedOffset: .zero).withOffset(
            CGVector(dx: picture.minX + picture.width * 0.3, dy: picture.minY + picture.height * 0.5))
        start.press(forDuration: 0, thenDragTo: target)
        XCTAssertTrue(histogram.exists, "the drag isn't a swipe that hides the controls")
        waitUntilUnchanged(timeout: .seconds(1)) { histogram.frame }
        let after = histogram.frame
        XCTAssertEqual(after.midX, picture.minX + picture.width * 0.3, accuracy: 12, "it stays where it is released")
        XCTAssertEqual(after.midY, picture.minY + picture.height * 0.5, accuracy: 12, "it stays where it is released")
        assertNoOverlaps(app, "after a drag")
        try audit(app)
    }

    /// The no-overlap matrix: all three overlays stored at each corner, each edge's middle and
    /// the center, in each layout the device has; the first keeps the spot and the others move
    /// aside, and nothing covers a control or another overlay.
    ///
    /// An overlay with no free place is left out until there is room, as the aids are
    /// (`OverlayPlacement.resolved`). That happens only to the readout, the widest, with the
    /// iPhone on its side, at the spots in ``sidewaysSpotsWithoutRoomForTheReadout``; everywhere
    /// else all three show.
    @MainActor
    func testStoredPlacesOverlapNothingInEveryLayout() throws {
        let spots: [(Double, Double)] = [(0, 0), (0.5, 0), (1, 0), (0, 0.5), (0.5, 0.5), (1, 0.5), (0, 1), (0.5, 1), (1, 1)]
        let layouts: [(String, UIDeviceOrientation)] =
            isPad ? [("column", .portrait), ("column", .landscapeLeft)] : [("upright", .portrait), ("sideways", .landscapeLeft)]
        for (layout, orientation) in layouts {
            for (x, y) in spots {
                let state = "\(layout) \(orientation.rawValue) at \(x), \(y)"
                let app = launch(Self.threeOverlays + Self.allAt(x: x, y: y, layout: layout), orientation: orientation)
                let mayLeaveOutTheReadout =
                    layout == "sideways" && Self.sidewaysSpotsWithoutRoomForTheReadout.contains { $0 == (x, y) }
                for identifier in Self.identifiers where !(identifier == "liveReadout" && mayLeaveOutTheReadout) {
                    XCTAssertTrue(overlay(app, identifier).exists, "\(state): \(identifier) shows")
                }
                assertNoOverlaps(app, state)
                app.terminate()
            }
        }
    }

    /// The spots where, with the iPhone 18 Pro on its side, the legend and the histogram leave
    /// no free place for the readout (294 by 130 points upright): the picture's uncovered part
    /// is about 520 by 270 points, so with the legend (165 by 137) in the middle of an edge or in
    /// the center no strip is both 294 points wide and 130 high; below the legend at the top
    /// middle, 2 points were missing (measured on the iPhone 18 Pro Simulator, iOS 27.2,
    /// 2026-12-21). At the corners the readout shows.
    private static let sidewaysSpotsWithoutRoomForTheReadout: [(Double, Double)] = [(0.5, 0), (0, 0.5), (0.5, 0.5), (1, 0.5), (0.5, 1)]

    /// Right to left, a place is measured from the leading edge, so a place near the leading
    /// edge is on the right; the screen passes the audit.
    @MainActor
    func testPlacesMirrorRightToLeft() throws {
        let layout = isPad ? "column" : "upright"
        let place = ["-NopeSettings.overlays.places", "histogram@\(layout)=0.150,0.500"]
        let app = launch(Self.threeOverlays + place + Self.rightToLeft)
        let picture = app.otherElements["Viewfinder"].frame
        let histogram = overlay(app, "histogram").frame
        XCTAssertGreaterThan(histogram.midX, picture.midX, "the leading edge is on the right")
        XCTAssertEqual(histogram.midY, picture.minY + picture.height * 0.5, accuracy: 12)
        assertNoOverlaps(app, "right to left")
        try audit(app)
    }

    /// Runs the accessibility audit with the rules `OverlayUITests` and `ExposureAidsUITests`
    /// use over the camera: a contrast, clipped-text or Dynamic Type finding the audit can't tie
    /// to any element can't be placed on screen, and is set aside, as is a finding on an element
    /// outside the window. Every other finding fails the test. Over the moving picture the audit
    /// reported such element-less contrast findings with a moved histogram (iPhone 18 Pro
    /// Simulator, iOS 27.2, 2026-12-21).
    ///
    /// On iPad a contrast finding on the format status, whose frame takes in strips of the false
    /// color around its capsule, is measured on the capsule alone, as in `ExposureAidsUITests`.
    @MainActor
    private func audit(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        // The animations end.
        waitForStillLayout(app, timeout: .seconds(2))
        var issues: [XCUIAccessibilityAuditIssue] = []
        try app.performCompleteAccessibilityAudit { issue in
            issues.append(issue)
            return true
        }
        let window = app.windows.firstMatch.frame
        for issue in issues {
            if issue.element == nil && [.contrast, .textClipped, .dynamicType].contains(issue.auditType) { continue }
            if let element = issue.currentElement, !window.contains(element.frame) { continue }
            if issue.auditType == .contrast, let element = issue.currentElement, UIDevice.current.userInterfaceIdiom == .pad,
                isFormatStatus(element.frame, in: app)
            {
                assertFormatStatusContrast(app, at: element.frame, file: file, line: line)
                continue
            }
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }
}
