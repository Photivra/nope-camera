import XCTest

/// UI tests for Camera Body Look (issue #449): its two switches in the Appearance sheet, and the camera
/// screen drawn as a camera's body, with accessibility audits. What is drawn where, and each color's
/// contrast in every theme, is unit-tested (`NopeSkinTests`, `NopeSkinLayoutTests`, `SkinDrawingTests`);
/// only the running app shows the textures under real text, which Apple's audit measures.
extension NopeAppUITests {
    /// The launch arguments that turn Camera Body Look on: the stored form of the skin's name.
    static var cameraBodyLookOn: [String] {
        let stored = Data("\"cameraBody\"".utf8).map { String(format: "%02x", $0) }.joined()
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
    func testCameraBodyLookIsTurnedOnInAppearance() throws {
        let app = launch("aids")
        openAppearance(app)
        let look = app.switches["appearance.bodyLook"].firstMatch
        let logo = app.switches["appearance.showLogo"].firstMatch
        XCTAssertTrue(look.appears(timeout: 5))
        XCTAssertEqual(look.value as? String, "0", "off at first")
        XCTAssertFalse(logo.exists, "Show Logo only with the look")
        flipSwitch(look)
        XCTAssertTrue(logo.appears(timeout: 5))
        XCTAssertEqual(look.value as? String, "1")
        XCTAssertEqual(logo.value as? String, "1", "on at first")
        settle()
        attachQuickScreenshot("Appearance with Camera Body Look")
        try audit(app, checksDynamicType: false)
        flipSwitch(logo)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { logo.value as? String == "0" })
        closeAppearance(app)
        settle()
        attachQuickScreenshot("Camera Body Look without its logo")
    }
}
