import XCTest

/// The manual's watch pictures (`docs/design/manual-1.1.md`, sections 11.2 and 20.5;
/// `docs/TESTING.md`, "The manual's pictures"): one test for each watch picture of
/// `manual/shots.json`, named `testManualShot` plus the picture's name in camel case. As the
/// iPhone's (`ManualShotsUITests.swift`): each test reaches the screen, checks the three rules of
/// 20.5, and attaches the screen and its crop for `scripts/capture-manual-shots.sh`. A watch
/// picture is the whole screen, which is small, so each is `whole`.
extension NopeWatchUITests {
    /// Why a watch picture is the whole screen (`shots.json`'s `whole`).
    static let wholeWatchScreen = "The watch screen is small: the whole screen is the subject"

    /// The element types the 44-point rule measures: controls, not text.
    static let manualShotControlTypes: Set<XCUIElement.ElementType> = [.button, .switch, .toggle, .slider, .cell, .picker]

    /// Checks the three rules of 20.5 and attaches the picture: the whole screen.
    @MainActor
    func captureManualShot(
        _ name: String, _ app: XCUIApplication, shows: [(String, XCUIElement)],
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        for (key, element) in shows {
            XCTAssertTrue(element.waitForExistence(timeout: 10), "\(name): \(key) is not on the screen", file: file, line: line)
        }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "Animations finish")], timeout: 2)
        let screen = app.windows.firstMatch.frame
        XCTAssertGreaterThan(screen.width, 0, "\(name): no window", file: file, line: line)
        for (key, element) in shows {
            XCTAssertTrue(
                screen.insetBy(dx: -0.5, dy: -0.5).contains(element.frame),
                "\(name): \(key) at \(element.frame) is not wholly on the screen \(screen)", file: file, line: line)
            if Self.manualShotControlTypes.contains(element.elementType) {
                let size = element.frame.size
                XCTAssertTrue(
                    size.width >= 44 - 0.5 && size.height >= 44 - 0.5, "\(name): \(key) is \(size), under 44 points",
                    file: file, line: line)
            }
        }
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = "manual-shot.\(name).png"
        picture.lifetime = .keepAlways
        add(picture)
        let record: [String: Any] = [
            "name": name, "device": "watch",
            "screen": ["width": screen.width, "height": screen.height],
            "crop": ["x": 0, "y": 0, "width": screen.width, "height": screen.height],
            "shows": shows.map(\.0), "whole": Self.wholeWatchScreen,
        ]
        let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
        let crops = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        crops.name = "manual-shot.\(name).json"
        crops.lifetime = .keepAlways
        add(crops)
    }

    @MainActor
    func testManualShotWatchReady() throws {
        let app = launch("ready")
        XCTAssertTrue(waitForLabel(status(in: app), "Camera ready"))
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        try captureManualShot("watch-ready", app, shows: [("WatchStatus", status(in: app)), ("WatchShutter", shutter(in: app))])
    }

    @MainActor
    func testManualShotWatchDelay() throws {
        let app = launch("ready")
        let delay = app.buttons["WatchDelay"]
        XCTAssertTrue(delay.waitForExistence(timeout: 10))
        delay.tap()
        XCTAssertTrue(app.buttons["3 seconds"].waitForExistence(timeout: 10))
        try captureManualShot("watch-delay", app, shows: [("3 seconds", app.buttons["3 seconds"])])
    }

    @MainActor
    func testManualShotWatchLastResult() throws {
        let app = takePhoto(in: "notSignedByChoice")
        expectLastPhoto("Saved, not signed", in: app)
        try captureManualShot("watch-last-result", app, shows: [("WatchResult", lastResult(in: app))])
    }

    @MainActor
    func testManualShotWatchBurstStart() throws {
        let app = launch("burst")
        XCTAssertTrue(waitForLabel(status(in: app), "Burst ready"))
        XCTAssertEqual(shutter(in: app).label, "Start Burst")
        try captureManualShot("watch-burst-start", app, shows: [("WatchStatus", status(in: app)), ("WatchShutter", shutter(in: app))])
    }

    @MainActor
    func testManualShotWatchStatusUnreachable() throws {
        let app = launch("unreachable")
        XCTAssertTrue(waitForLabel(status(in: app), "Can't reach your phone"))
        try captureManualShot("watch-status-unreachable", app, shows: [("WatchStatus", status(in: app))])
    }

    @MainActor
    func testManualShotWatchStatusUnavailable() throws {
        let app = launch("notRunning")
        XCTAssertTrue(waitForLabel(status(in: app), "Camera not available"))
        try captureManualShot("watch-status-unavailable", app, shows: [("WatchStatus", status(in: app))])
    }
}
