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
        attachQuickScreenshot("Camera Body Look, largest text")
        try audit(app)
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
