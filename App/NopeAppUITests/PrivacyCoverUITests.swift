import XCTest
import notify

/// UI tests for the privacy cover (issue #136; docs/design/release-1.1.md, section 10): while the
/// scene isn't active, the camera, the Last Photo viewer, Photo Details and the compare view are
/// covered by the app's black with the launch mark, in normal and in Night Mode, behind an open
/// Settings sheet too; first run, which shows no photo, and the Lock Screen camera are not;
/// nothing under the cover takes a tap, and the cover leaves the screen as it was when the scene
/// is active again.
///
/// While the scene really isn't active XCTest can't query the app or capture what it draws, so
/// the tests launch with `-NopeSimulatedSceneInactive` and post `notify` names that draw and
/// remove the cover (`SimulatedSceneInactive`, Debug only). The cover is hidden from assistive
/// technologies, so it isn't an element: it is found in the screenshot. That the system's own
/// snapshot holds the cover is device check 17 (docs/TESTING.md, "On-device checks").
extension NopeAppUITests {
    /// The launch arguments of every cover test: the simulated scene state, and a pure yellow
    /// viewfinder, so any pixel of the picture is easy to find.
    private static let coverArguments = ["-NopeSimulatedSceneInactive", "-NopeSimulatedViewfinder", "yellow"]

    /// The notification that draws the cover (`SimulatedSceneInactive.inactiveName`).
    private static let sceneInactive = "com.photivra.nope.debug.simulatedSceneInactive"

    /// The notification that removes it (`SimulatedSceneInactive.activeName`).
    private static let sceneActive = "com.photivra.nope.debug.simulatedSceneActive"

    /// The side of the launch mark, in points (`NopeSize.startMark`).
    private static let markSide: CGFloat = 96

    /// The status bar's band, in points, left out of every count: the system draws it over the
    /// app, outside the app's views.
    private static let coverStatusBar: CGFloat = 60

    /// The home indicator's band at the bottom, in points, left out of every count: the system
    /// draws it over the app.
    private static let coverHomeIndicator: CGFloat = 20

    /// Draws the cover, as the scene going inactive does, and waits until the screen shows it.
    ///
    /// - Parameter drawn: Whether the screen shows the cover, read from a screenshot.
    @MainActor
    private func makeSceneInactive(file: StaticString = #filePath, line: UInt = #line, until drawn: () -> Bool) {
        notify_post(Self.sceneInactive)
        XCTAssertTrue(waitUntil(timeout: .seconds(10), poll: .milliseconds(300), drawn), "the cover wasn't drawn", file: file, line: line)
    }

    /// Removes the cover, as the scene becoming active again does, and waits until it is gone.
    ///
    /// - Parameter removed: Whether the screen is back, such as a control that is hittable again.
    @MainActor
    private func makeSceneActive(file: StaticString = #filePath, line: UInt = #line, until removed: () -> Bool) {
        notify_post(Self.sceneActive)
        XCTAssertTrue(waitUntil(timeout: .seconds(10), poll: .milliseconds(300), removed), "the cover didn't go", file: file, line: line)
    }

    /// Whether the mark is drawn in one of the squares and the picture shows nowhere.
    @MainActor
    private func showsCover(_ app: XCUIApplication, marks: [CGRect], ignoring excluded: [CGRect] = []) -> Bool {
        guard let reading = readCover(app, marks: marks, ignoring: excluded) else { return false }
        return reading.mark > 0 && reading.yellow == 0
    }

    /// Whether the simulated yellow picture shows somewhere on the screen.
    @MainActor
    private func showsPicture(_ app: XCUIApplication, ignoring excluded: [CGRect] = []) -> Bool {
        (readCover(app, marks: [], ignoring: excluded)?.yellow ?? 0) > 0
    }

    /// The square the launch mark is drawn in, centered on a point, with a margin for
    /// anti-aliasing.
    private static func markSquare(centeredOn center: CGPoint) -> CGRect {
        let side = markSide + 8
        return CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
    }

    /// The window's center, where a full-screen cover draws the mark.
    @MainActor
    private func windowCenter(_ app: XCUIApplication) -> CGPoint {
        let window = app.windows.firstMatch.frame
        return CGPoint(x: window.midX, y: window.midY)
    }

    /// What a screenshot shows, sampled every fourth point between the status bar and the home
    /// indicator, and outside the window's corner control on iPad.
    private struct CoverReading {
        /// Pixels outside the mark squares that aren't black: anything the cover lets through.
        var lit = 0

        /// Pure-yellow-like pixels anywhere: the simulated picture.
        var yellow = 0

        /// Mark pixels inside the mark squares: the icon's near-white, or in night mode, red.
        var mark = 0

        /// Pixels anywhere that are neither black nor red: what Night Mode must never draw.
        var notRed = 0
    }

    /// Reads the screen, with the mark expected in the given squares.
    @MainActor
    private func readCover(_ app: XCUIApplication, marks: [CGRect], ignoring excluded: [CGRect] = []) -> CoverReading? {
        let image = XCUIScreen.main.screenshot().image
        guard let pixels = CoverPixels(image) else { return nil }
        let scale = image.scale
        let size = app.windows.firstMatch.frame.size
        let skipped = excluded + [windowCorner(app)]
        var reading = CoverReading()
        for y in stride(from: Self.coverStatusBar, to: size.height - Self.coverHomeIndicator, by: 4) {
            for x in stride(from: CGFloat(0), to: size.width, by: 4) {
                let point = CGPoint(x: x, y: y)
                if skipped.contains(where: { $0.contains(point) }) { continue }
                let (red, green, blue) = pixels.color(x: Int(x * scale), y: Int(y * scale))
                if red > 120, green > 120, blue < 60 { reading.yellow += 1 }
                if max(green, blue) > max(24, red / 4) { reading.notRed += 1 }
                if marks.contains(where: { $0.contains(point) }) {
                    if min(red, green, blue) > 200 || (red > 200 && max(green, blue) < 40) { reading.mark += 1 }
                } else if max(red, green, blue) > 24 {
                    reading.lit += 1
                }
            }
        }
        return reading
    }

    /// Asserts that the screen is the cover: black everywhere but the mark, which is drawn, and
    /// no pixel of the simulated picture; in night mode, nothing that isn't black or red.
    @MainActor
    private func assertCovered(
        _ app: XCUIApplication, marks: [CGRect], ignoring excluded: [CGRect] = [], isNightMode: Bool = false,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard let reading = readCover(app, marks: marks, ignoring: excluded) else {
            return XCTFail("the screenshot can't be read", file: file, line: line)
        }
        XCTAssertEqual(reading.yellow, 0, "the picture shows through the cover", file: file, line: line)
        XCTAssertEqual(reading.lit, 0, "something other than the mark is drawn on the cover", file: file, line: line)
        XCTAssertGreaterThan(reading.mark, 0, "the cover has no mark", file: file, line: line)
        if isNightMode {
            XCTAssertEqual(reading.notRed, 0, "the cover isn't only black and red in Night Mode", file: file, line: line)
        }
    }

    /// Taps where an element is drawn, through whatever is over it, without XCTest's check that
    /// the element itself would take the tap.
    @MainActor
    private func tapThrough(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// Takes a photo with the shutter and waits until Last Photo says it was saved.
    @MainActor
    private func takeCoverPhoto(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20), file: file, line: line)
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15), file: file, line: line)
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10), file: file, line: line)
    }

    /// The camera with a photo in the Last Photo spot: covered, no tap reaches the shutter or the
    /// thumbnail, and when the scene is active again the cover is gone, the picture is back, the
    /// controls are where they were, and the viewer holds the one photo taken before the cover.
    @MainActor
    func testPrivacyCoverHidesTheCameraAndTheLastPhoto() throws {
        let app = launch("manual", extraArguments: Self.coverArguments)
        takeCoverPhoto(app)
        let shutter = app.buttons["Take Photo"]
        let thumbnail = app.buttons["Last Photo"]
        let shutterFrame = shutter.frame
        let thumbnailFrame = thumbnail.frame
        XCTAssertTrue(showsPicture(app), "the picture isn't on screen before the cover")
        let mark = [Self.markSquare(centeredOn: windowCenter(app))]

        makeSceneInactive { showsCover(app, marks: mark) }
        assertCovered(app, marks: mark)
        // The elements keep their place under the cover (VoiceOver focus stays on them), but no
        // tap reaches them: the viewer doesn't open, and no second photo is taken (checked in the
        // viewer below).
        XCTAssertTrue(shutter.exists)
        tapThrough(shutter)
        tapThrough(thumbnail)
        XCTAssertFalse(
            app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 3), "a tap reached Last Photo under the cover")
        assertCovered(app, marks: mark)

        makeSceneActive { shutter.isHittable && showsPicture(app) }
        XCTAssertTrue(thumbnail.isHittable)
        XCTAssertEqual(shutter.frame, shutterFrame)
        XCTAssertEqual(thumbnail.frame, thumbnailFrame)
        // A photo taken by the tap on the shutter would be the session's second; it would be
        // saving or saved by now, and the viewer would count it.
        thumbnail.tap()
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(photo.appears(timeout: 10))
        // One photo is labeled "Photo"; with two it would be "Photo 2 of 2".
        XCTAssertEqual(photo.label, "Photo", "a tap reached the shutter under the cover")
        let second = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != 'Photo'"), object: photo)
        XCTAssertEqual(XCTWaiter().wait(for: [second], timeout: 3), .timedOut, "a second photo arrived")
    }

    /// Night Mode, with Red Viewfinder off so the yellow picture would show: the cover is black
    /// with a red mark, and nothing on screen is any other color.
    @MainActor
    func testPrivacyCoverInNightModeIsOnlyBlackAndRed() throws {
        let app = launch("manual", extraArguments: Self.coverArguments + Self.nightModeOn)
        takeCoverPhoto(app)
        let mark = [Self.markSquare(centeredOn: windowCenter(app))]
        makeSceneInactive { showsCover(app, marks: mark) }
        assertCovered(app, marks: mark, isNightMode: true)
        makeSceneActive { showsPicture(app) }
    }

    /// Under a theme other than Standard the cover is still black with the mark; only the mark's
    /// period takes the theme's color (`StartIndicatorTests`).
    @MainActor
    func testPrivacyCoverStaysBlackInATheme() throws {
        let app = launch("manual", extraArguments: Self.coverArguments + ["-NopeSettings.appearance", "white"])
        takeCoverPhoto(app)
        let mark = [Self.markSquare(centeredOn: windowCenter(app))]
        makeSceneInactive { showsCover(app, marks: mark) }
        assertCovered(app, marks: mark)
        makeSceneActive { showsPicture(app) }
    }

    /// Settings open over the camera: Settings itself isn't covered, but the camera behind it
    /// is, so no pixel of the picture shows around the sheet or the popover.
    ///
    /// The real check is on iPad, where the camera shows around the Settings popover. On iPhone
    /// the sheet leaves little or none of the camera on screen, so there the test shows only that
    /// Settings stays usable and nothing of the picture shows.
    @MainActor
    func testPrivacyCoverHidesTheCameraBehindSettings() throws {
        let app = launch("manual", extraArguments: Self.coverArguments)
        takeCoverPhoto(app)
        openSettings(app)
        let bar = app.navigationBars["Settings"]
        XCTAssertTrue(bar.appears(timeout: 5))
        settle()
        let settings = bar.frame.union(settingsListFrame(app)).insetBy(dx: -12, dy: -12)
        if isPad {
            // The camera shows around the popover before the cover.
            XCTAssertTrue(showsPicture(app, ignoring: [settings]))
            makeSceneInactive { !showsPicture(app, ignoring: [settings]) }
        } else {
            notify_post(Self.sceneInactive)
            settle()
        }
        XCTAssertFalse(showsPicture(app, ignoring: [settings]), "the camera shows behind Settings")
        // Settings shows no photo and stays uncovered.
        XCTAssertTrue(bar.isHittable)
        makeSceneActive { isPad ? showsPicture(app, ignoring: [settings]) : bar.isHittable }
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { showsPicture(app) }, "the picture didn't come back")
    }

    /// The Last Photo viewer, in normal and in Night Mode: covered, and its controls take no
    /// tap; the photo is back when the scene is active again.
    @MainActor
    func testPrivacyCoverHidesTheViewer() throws {
        for arguments in [[], Self.nightModeOn] {
            let app = launch("manual", extraArguments: Self.coverArguments + arguments)
            takeCoverPhoto(app)
            app.buttons["Last Photo"].tap()
            let photo = app.descendants(matching: .any)["ViewerPhoto"]
            XCTAssertTrue(photo.appears(timeout: 10))
            settle()
            let mark = [Self.markSquare(centeredOn: windowCenter(app))]
            makeSceneInactive { showsCover(app, marks: mark) }
            assertCovered(app, marks: mark, isNightMode: !arguments.isEmpty)
            let close = app.buttons["Close"]
            XCTAssertTrue(close.exists)
            tapThrough(close)
            XCTAssertFalse(photo.waitForNonExistence(timeout: 3), "a tap reached Close under the cover")
            makeSceneActive { close.isHittable }
            close.tap()
            XCTAssertTrue(photo.waitForNonExistence(timeout: 10))
            app.terminate()
        }
    }

    /// Photo Details over the viewer, in normal and in Night Mode: the sheet and the viewer under
    /// it are covered, each with its mark, and no value shows.
    @MainActor
    func testPrivacyCoverHidesPhotoDetails() throws {
        for arguments in [[], Self.nightModeOn] {
            let app = launch("manual", extraArguments: Self.coverArguments + arguments)
            openPhotoDetails(app)
            let details = app.descendants(matching: .any)["PhotoDetails"].firstMatch
            XCTAssertTrue(details.appears(timeout: 5))
            settle()
            let sheet = details.frame
            let marks = [
                Self.markSquare(centeredOn: windowCenter(app)), Self.markSquare(centeredOn: CGPoint(x: sheet.midX, y: sheet.midY)),
            ]
            makeSceneInactive { showsCover(app, marks: marks) }
            assertCovered(app, marks: marks, isNightMode: !arguments.isEmpty)
            let done = app.navigationBars["What's in This Photo"].buttons["Done"]
            XCTAssertTrue(done.exists)
            tapThrough(done)
            XCTAssertFalse(details.waitForNonExistence(timeout: 3), "a tap reached Done under the cover")
            makeSceneActive { done.isHittable }
            app.terminate()
        }
    }

    /// The compare view, in normal and in Night Mode: both pictures are covered, and Done takes
    /// no tap.
    @MainActor
    func testPrivacyCoverHidesTheComparison() throws {
        for arguments in [[], Self.nightModeOn] {
            let app = launch("manual", extraArguments: Self.coverArguments + arguments)
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            quickControl(app, "Compare")
            closeTray(app)
            app.buttons["Take Photo"].tap()
            let picture = app.descendants(matching: .any)["ComparisonPicture"]
            XCTAssertTrue(picture.appears(timeout: 20))
            settle()
            let mark = [Self.markSquare(centeredOn: windowCenter(app))]
            makeSceneInactive { showsCover(app, marks: mark) }
            assertCovered(app, marks: mark, isNightMode: !arguments.isEmpty)
            let done = app.navigationBars.buttons["Done"].firstMatch
            XCTAssertTrue(done.exists)
            tapThrough(done)
            XCTAssertFalse(picture.waitForNonExistence(timeout: 3), "a tap reached Done under the cover")
            makeSceneActive { done.isHittable }
            app.terminate()
        }
    }

    /// The Lock Screen camera has no picture in the app switcher and counts as active while it
    /// runs, so it is never covered: the picture still shows with the scene simulated inactive.
    /// On a device its scene phase stays background while the camera is on screen, which covered
    /// the camera the whole time (`SceneActivitySource`).
    @MainActor
    func testPrivacyCoverLeavesTheLockScreenCameraUncovered() throws {
        let app = launch("manual", extraArguments: Self.coverArguments + ["-NopeSimulatedLockScreenCamera"])
        takeCoverPhoto(app)
        notify_post(Self.sceneInactive)
        XCTAssertFalse(
            waitUntil(timeout: .seconds(3), poll: .milliseconds(300)) { !showsPicture(app) },
            "the Lock Screen camera was covered")
        notify_post(Self.sceneActive)
        app.terminate()
    }

    /// First run shows no photo, so it isn't covered (owner decision on the review of #136): its
    /// Continue button still takes a tap with the scene simulated inactive.
    @MainActor
    func testPrivacyCoverLeavesFirstRunUncovered() throws {
        let app = launch("allow", extraArguments: Self.coverArguments)
        let next = app.buttons["Continue"]
        XCTAssertTrue(next.appears(timeout: 10))
        notify_post(Self.sceneInactive)
        settle()
        XCTAssertTrue(next.isHittable, "first run is covered")
        next.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        // The camera is ready now, and the simulated inactive scene covers it.
        let mark = [Self.markSquare(centeredOn: windowCenter(app))]
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { showsCover(app, marks: mark) }, "the ready camera isn't covered")
        makeSceneActive { showsPicture(app) }
    }
}

/// A screenshot's pixels in sRGB, for the cover tests.
private struct CoverPixels {
    /// The bytes, four per pixel (red, green, blue, alpha).
    let bytes: [UInt8]

    /// The width in pixels.
    let width: Int

    /// The height in pixels.
    let height: Int

    /// Draws the image into an sRGB bitmap.
    ///
    /// - Parameter image: The screenshot.
    init?(_ image: UIImage) {
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
        self.width = width
        self.height = height
    }

    /// The color at a pixel, clamped to the image.
    ///
    /// - Parameters:
    ///   - x: The column, from the left.
    ///   - y: The row, from the top.
    func color(x: Int, y: Int) -> (Int, Int, Int) {
        let index = (min(max(y, 0), height - 1) * width + min(max(x, 0), width - 1)) * 4
        return (Int(bytes[index]), Int(bytes[index + 1]), Int(bytes[index + 2]))
    }
}
