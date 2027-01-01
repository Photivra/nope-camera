import XCTest

/// UI tests for the clean-view swipe in the empty area below the picture, or beside it in the
/// iPad's column layout (issue #166; `docs/design/release-1.1.md`, 30.1): it hides and shows the
/// controls as the picture's swipe does, never starts on a control, leaves the bottom 24 points
/// to the system, and is off in the scrolling layout and while Q is open.
///
/// The drags are made from points of the window, worked out from the controls' frames, so each
/// one starts where the test says: in a row's gap, on a control, or in the bottom margin.
extension NopeAppUITests {
    /// Whether clean view is on: Show Controls is in Last Photo's place.
    @MainActor
    func isCleanView(_ app: XCUIApplication) -> Bool {
        app.buttons["Show Controls"].exists
    }

    /// Waits up to five seconds for clean view to be on or off.
    @MainActor
    func waitForCleanView(_ app: XCUIApplication, _ isOn: Bool) -> Bool {
        waitUntil(timeout: .seconds(5)) { self.isCleanView(app) == isOn }
    }

    /// Whether clean view stays as it is for a second and a half after a drag that must not
    /// change it.
    @MainActor
    func cleanViewStays(_ app: XCUIApplication, _ isOn: Bool) -> Bool {
        !waitUntil(timeout: .milliseconds(1500)) { self.isCleanView(app) != isOn }
    }

    /// Drags one finger from a point of the window, by a distance, as a quick swipe.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - point: Where the finger lands, in the window's points.
    ///   - dy: How far it moves down (negative: up), in points.
    ///   - dx: How far it moves toward the right, in points.
    @MainActor
    func swipe(_ app: XCUIApplication, from point: CGPoint, dy: CGFloat, dx: CGFloat = 0) {
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: point.x, dy: point.y))
        let end = origin.withOffset(CGVector(dx: point.x + dx, dy: point.y + dy))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// A point in the empty area that is in every state, with the controls shown or hidden: on
    /// iPhone the shutter row's space between the shutter and Q (beside the shutter in clean
    /// view); on iPad the space below the picture in the column layout, or, where the picture
    /// fills the height, the control column's space between the shutter and Last Photo's spot.
    @MainActor
    func emptyPointBelowThePicture(_ app: XCUIApplication) -> CGPoint {
        let shutter = app.buttons["Take Photo"].frame
        if isPad {
            let picture = app.otherElements["Viewfinder"].frame
            let window = app.windows.firstMatch.frame
            // 30 points below the picture: closer, SwiftUI's hit test for a finger can still give
            // the touch to the picture, whose own swipe would then be measured (seen 8 points
            // below it on the iPad Air 11-inch Simulator). The swipe down must end on screen. Near the
            // picture's leading side: in its middle lies the drive strip, whose touches are its own.
            if window.maxY - picture.maxY >= 30 + 72 {
                return CGPoint(x: picture.minX + 40, y: picture.maxY + 30)
            }
            return CGPoint(x: shutter.midX, y: shutter.maxY + 8)
        }
        let quick = app.buttons["Quick Menu"].frame
        return CGPoint(x: (shutter.maxX + quick.minX) / 2, y: startOfSwipeDown(app, shutter))
    }

    /// How high a 70-point swipe down over a control starts: at the control's middle, or higher
    /// where the swipe would leave the screen before its 60 points are done. On a 375 × 667 point
    /// iPhone the shutter's middle is 42 points above the lower edge. It always starts on the control.
    @MainActor
    func startOfSwipeDown(_ app: XCUIApplication, _ control: CGRect) -> CGFloat {
        min(control.midY, max(app.windows.firstMatch.frame.maxY - 72, control.minY + 4))
    }

    /// The camera with its controls, ready.
    @MainActor
    func launchForTheEmptyAreaSwipe(_ arguments: [String] = [], inCleanView: Bool = false) -> XCUIApplication {
        let app = launch("manual", extraArguments: arguments)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        XCTAssertTrue(app.buttons[inCleanView ? "Show Controls" : "Quick Menu"].appears(timeout: 10))
        settle()
        return app
    }

    /// A swipe down that starts below the picture (beside it in the iPad's column) hides the
    /// controls, and a swipe up there shows them again; the picture doesn't move. On iPhone the
    /// swipe starts in the shutter row's space between the shutter and Q, and the swipe up starts
    /// beside the shutter in clean view.
    @MainActor
    func testSwipeBelowThePictureHidesAndShowsTheControls() throws {
        let app = launchForTheEmptyAreaSwipe()
        let point = emptyPointBelowThePicture(app)
        let picture = pictureFrame(app)
        swipe(app, from: point, dy: 70)
        XCTAssertTrue(waitForCleanView(app, true), "a swipe down below the picture didn't hide the controls")
        XCTAssertFalse(app.buttons["Quick Menu"].exists)
        XCTAssertEqual(pictureFrame(app), picture, "the picture moved")
        try audit(app)
        swipe(app, from: point, dy: -120)
        XCTAssertTrue(waitForCleanView(app, false), "a swipe up beside the shutter didn't show the controls")
        XCTAssertTrue(app.buttons["Quick Menu"].appears(timeout: 5))
        XCTAssertEqual(pictureFrame(app), picture, "the picture moved")
    }

    /// A sideways drag, or one shorter than 60 points, in the empty area does nothing.
    @MainActor
    func testShortOrSidewaysDragBelowThePictureDoesNothing() throws {
        let app = launchForTheEmptyAreaSwipe()
        let point = emptyPointBelowThePicture(app)
        swipe(app, from: point, dy: 40)
        XCTAssertTrue(cleanViewStays(app, false), "a 40-point drag hid the controls")
        swipe(app, from: point, dy: 30, dx: isPad ? 60 : -80)
        XCTAssertTrue(cleanViewStays(app, false), "a sideways drag hid the controls")
    }

    /// A swipe that starts on the shutter, on Q or on Last Photo is that control's: clean view
    /// doesn't change. In clean view a swipe up that starts on the shutter doesn't show the
    /// controls either.
    @MainActor
    func testSwipeStartingOnAControlDoesntToggle() throws {
        let app = launchForTheEmptyAreaSwipe()
        // A photo first, so Last Photo is there.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved."))
        let quick = app.buttons["Quick Menu"]
        swipe(app, from: CGPoint(x: quick.frame.midX, y: startOfSwipeDown(app, quick.frame)), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from Q hid the controls")
        // A press on Q opens it; close it again if the drag counted as one.
        if app.descendants(matching: .any)["quickMenu"].exists { quick.tap() }
        let shutter = app.buttons["Take Photo"].frame
        swipe(app, from: CGPoint(x: shutter.midX, y: startOfSwipeDown(app, shutter)), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from the shutter hid the controls")
        // Clean view from Q, then a swipe up from the shutter, where clean view puts it (the
        // shutter row takes the rows' height on iPhone).
        quickControl(app, "Hide Controls")
        XCTAssertTrue(waitForCleanView(app, true))
        settle()
        let cleanShutter = app.buttons["Take Photo"].frame
        swipe(app, from: CGPoint(x: cleanShutter.midX, y: cleanShutter.midY), dy: -120)
        XCTAssertTrue(cleanViewStays(app, true), "a swipe up from the shutter showed the controls")
        app.buttons["Show Controls"].tap()
        XCTAssertTrue(waitForCleanView(app, false))
        // Last: a press on Last Photo opens the viewer.
        let last = app.descendants(matching: .any)["Last Photo"].frame
        swipe(app, from: CGPoint(x: last.midX, y: last.midY), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from Last Photo hid the controls")
    }

    /// A swipe that starts on the shutter while it is unavailable (the camera paused for heat) is
    /// still the shutter's: clean view doesn't change.
    @MainActor
    func testSwipeStartingOnAnUnavailableShutterDoesntToggle() throws {
        let app = launch("hot")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        XCTAssertTrue(app.buttons["Quick Menu"].appears(timeout: 10))
        settle()
        XCTAssertFalse(shutter.isEnabled)
        swipe(app, from: CGPoint(x: shutter.frame.midX, y: startOfSwipeDown(app, shutter.frame)), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from the unavailable shutter hid the controls")
        // The empty area beside it still takes the swipe.
        swipe(app, from: emptyPointBelowThePicture(app), dy: 70)
        XCTAssertTrue(waitForCleanView(app, true), "a swipe beside the unavailable shutter didn't hide the controls")
    }

    /// A swipe that starts on a lens button or on Switch Camera while they are unavailable (a
    /// countdown blocks the lens, issue #96) is still theirs: a disabled control takes no touch of
    /// its own, and the layer behind it leaves its frame out. The countdown is 60 seconds, started
    /// by a simulated Take Photo request, as in `LensWhileBusyUITests.swift`.
    @MainActor
    func testSwipeStartingOnAnUnavailableLensDoesntToggle() throws {
        let app = launch(
            "slowSaving",
            extraArguments: [
                "-NopeSimulatedShortcut", "60", "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk", "never",
            ])
        XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 20))
        let telephoto = app.buttons.matching(NSPredicate(format: "label == %@", "Telephoto")).firstMatch
        XCTAssertTrue(telephoto.appears(timeout: 5))
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !telephoto.isEnabled }, "Telephoto isn't disabled during the countdown")
        swipe(app, from: CGPoint(x: telephoto.frame.midX, y: telephoto.frame.midY), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from the unavailable Telephoto button hid the controls")
        let flip = app.buttons["Switch Camera"]
        XCTAssertFalse(flip.isEnabled)
        swipe(app, from: CGPoint(x: flip.frame.midX, y: flip.frame.midY), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from the unavailable Switch Camera hid the controls")
    }

    /// A swipe that starts in the bottom 24 points of the window does nothing: that margin is the
    /// system's Home gesture's. If the system takes the swipe and leaves the app, the app is
    /// brought back and clean view is still on.
    @MainActor
    func testSwipeInTheBottomMarginDoesNothing() throws {
        let app = launchForTheEmptyAreaSwipe(["-NopeSettings.startsInCleanView", "YES"], inCleanView: true)
        XCTAssertTrue(waitForCleanView(app, true))
        let window = app.windows.firstMatch.frame
        let shutter = app.buttons["Take Photo"].frame
        let x = isPad ? app.otherElements["Viewfinder"].frame.midX : (shutter.maxX + window.maxX) / 2
        swipe(app, from: CGPoint(x: x, y: window.maxY - 20), dy: -100)
        if app.state != .runningForeground {
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        }
        XCTAssertTrue(cleanViewStays(app, true), "a swipe from the bottom margin showed the controls")
    }

    /// While Q is open the empty area takes no swipe; Q stays open.
    @MainActor
    func testSwipeIsOffWhileQIsOpen() throws {
        let app = launchForTheEmptyAreaSwipe()
        let point = emptyPointBelowThePicture(app)
        app.buttons["Quick Menu"].tap()
        let menu = app.descendants(matching: .any)["quickMenu"]
        XCTAssertTrue(menu.appears(timeout: 5))
        swipe(app, from: point, dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe hid the controls while Q was open")
        XCTAssertTrue(menu.exists, "the swipe closed Q")
    }

    /// A swipe that starts on a drive word's target selects nothing new and doesn't hide the
    /// controls, and a sideways drag on the drive strip is still the strip's (iPhone; the iPad's
    /// strip is on the picture).
    @MainActor
    func testDriveStripKeepsItsTouches() throws {
        guard !isPad else { throw XCTSkip("On iPad the drive strip is on the picture") }
        let app = launchForTheEmptyAreaSwipe()
        let single = app.buttons["Single"]
        XCTAssertTrue(single.isSelected)
        let word = app.buttons["Burst"].frame
        swipe(app, from: CGPoint(x: word.midX, y: word.midY), dy: 70)
        XCTAssertTrue(cleanViewStays(app, false), "a swipe from a drive word hid the controls")
        let before = single.frame
        swipe(app, from: CGPoint(x: single.frame.midX, y: single.frame.midY), dy: 0, dx: -150)
        XCTAssertTrue(cleanViewStays(app, false), "a sideways drag on the strip hid the controls")
        // Where the words don't all fit, the strip scrolled; where they fit, it bounced back.
        settle()
        XCTAssertLessThanOrEqual(single.frame.minX, before.minX + 1, "the strip moved the wrong way")
    }

    /// In the scrolling layout (the largest text sizes) a vertical drag still scrolls the camera
    /// and never toggles clean view.
    @MainActor
    func testScrollingLayoutStillScrolls() throws {
        let app = launch("manual", extraArguments: Self.largestTextSize)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        settle()
        let picture = app.otherElements["Viewfinder"]
        let before = picture.frame
        let window = app.windows.firstMatch.frame
        swipe(app, from: CGPoint(x: window.midX, y: window.midY), dy: -200)
        XCTAssertTrue(cleanViewStays(app, false), "a drag in the scrolling layout hid the controls")
        settle()
        XCTAssertLessThan(picture.frame.minY, before.minY, "the camera didn't scroll")
    }
}
