import XCTest

/// UI tests of the control strip beside the picture on a closed iPhone Duo: every control has its place in the
/// strip's height, in Photo with two and with three lenses and in Video with Pause with two, at the default and the
/// largest regular text size. They run on an iPhone Duo Simulator only, which no CI runner has
/// (docs/TESTING.md); the rule is tested in `aSideStripsControlsFitBesideTheLensesFixedSpace`.
extension NopeAppUITests {
    /// The strip's buttons from top to bottom, as they are on screen; not the drive strip, which slides under it.
    @MainActor
    private func sideStripButtons(_ app: XCUIApplication) -> [(name: String, frame: CGRect)] {
        let window = app.windows.firstMatch.frame, picture = app.otherElements["Viewfinder"].frame
        return app.buttons.allElementsBoundByIndex
            .map { (name: $0.identifier.isEmpty ? $0.label : $0.identifier, frame: $0.frame) }
            .filter { !$0.frame.isEmpty && window.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) && $0.frame.minX > picture.maxX - 1 }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    /// Checks that no two controls of the strip overlap, that all are inside the window, and that Manual
    /// Controls is drawn whole: its circle's lower edge is as bright as its upper one. Camera Body Look shades
    /// the circle from top to bottom by less than ten of 255 levels; cut off, the strip shows there, about
    /// forty levels darker.
    @MainActor
    private func assertSideStripHoldsItsControls(
        _ app: XCUIApplication, _ context: String, lenses: Int, shading: Int, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        settle()
        let window = app.windows.firstMatch.frame, buttons = sideStripButtons(app)
        for button in buttons { NSLog("Side strip, %@: %@ %@", context, button.name, "\(button.frame)") }
        XCTAssertEqual(
            buttons.filter { ["Ultra Wide", "Wide", "Telephoto"].contains($0.name) }.count, lenses, "\(context): the lenses", file: file, line: line)
        for (upper, lower) in zip(buttons, buttons.dropFirst()) {
            XCTAssertLessThanOrEqual(
                upper.frame.maxY, lower.frame.minY + 0.5, "\(context): \(upper.name) \(upper.frame) overlaps \(lower.name) \(lower.frame)",
                file: file, line: line)
        }
        for button in buttons { XCTAssertTrue(window.contains(button.frame), "\(context): \(button.name) is cut off", file: file, line: line) }
        let manual = try XCTUnwrap(buttons.first { $0.name == "ManualControlsButton" }, context, file: file, line: line).frame
        let screen = try XCTUnwrap(pictureOfTheDisplay(showing: window.size, isUpsideDown: false), context, file: file, line: line)
        let scale = CGFloat(screen.width) / window.width
        /// The mean brightness of a short line across the circle, `inset` points in from its upper or lower edge.
        func brightness(_ y: CGFloat) -> Int? {
            let band = CGRect(x: (manual.midX - 4) * scale, y: y * scale, width: 8 * scale, height: 1).integral
            guard let cut = screen.cropping(to: band), let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            context.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            guard let pixel = context.data?.bindMemory(to: UInt8.self, capacity: 4) else { return nil }
            return Int(max(pixel[0], pixel[1], pixel[2]))
        }
        let top = try XCTUnwrap(brightness(manual.minY + 2), context, file: file, line: line)
        let bottom = try XCTUnwrap(brightness(manual.maxY - 2), context, file: file, line: line)
        NSLog("Side strip, %@: Manual Controls is %d at its upper edge and %d at its lower one", context, top, bottom)
        XCTAssertGreaterThan(top, 20, "\(context): no circle at Manual Controls' upper edge", file: file, line: line)
        XCTAssertEqual(top, bottom, accuracy: 6 + shading, "\(context): Manual Controls is cut off", file: file, line: line)
    }

    /// Every control of the closed iPhone Duo's strip is whole, with two lenses and with three.
    @MainActor
    func testTheClosedDuosStripHoldsItsControls() throws {
        try checkTheClosedDuosStrip(Self.cameraBodyLookOff, shading: 0)
    }

    /// The same with Camera Body Look on.
    @MainActor
    func testTheClosedDuosStripHoldsItsControlsInCameraBodyLook() throws {
        try checkTheClosedDuosStrip(Self.cameraBodyLookOn, shading: 6)
    }

    @MainActor
    private func checkTheClosedDuosStrip(_ look: [String], shading: Int) throws {
        try XCTSkipUnless(XCUIScreen.screens.count > 1, "only an iPhone Duo has a side strip")
        continueAfterFailure = true
        let sizes = [("default", []), ("XXXL", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])]
        for (scenario, lenses) in [("manual", 2), ("slowSaving", 3)] {
            for (size, arguments) in sizes {
                let app = launch(scenario, extraArguments: ["-NopeSimulatedVideo"] + look + arguments)
                XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
                try XCTSkipIf(app.windows.firstMatch.frame.width > 500, "the iPhone Duo is open")
                try assertSideStripHoldsItsControls(app, "\(lenses) lenses, Photo, \(size)", lenses: lenses, shading: shading)
                // The simulated camera with three lenses has no Video.
                guard lenses == 2 else {
                    app.terminate()
                    continue
                }
                app.buttons["cameraModeButton"].tap()
                XCTAssertTrue(app.buttons["pauseRecording"].appears(timeout: 10))
                try assertSideStripHoldsItsControls(app, "\(lenses) lenses, Video, \(size)", lenses: lenses, shading: shading)
                app.terminate()
            }
        }
    }
}
