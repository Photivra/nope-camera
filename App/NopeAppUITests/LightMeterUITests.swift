import XCTest
import notify

/// UI tests for the Light Meter (issue #184; docs/design/release-1.1.md, section 36): the meter
/// scale above the controls with a manual shutter or ISO, the Light Meter page opened from Pro
/// Tools, following the simulated reading, Hold, Use, Calculate, out of range, the camera not
/// running, the scale as a row of the Manual list at the largest text size, Night Mode, right to
/// left (the scale is not mirrored), the privacy cover, and audits. Added for 1.1.0's final
/// build (`docs/design/release-1.1-final.md`): a tap places the spot in Spot (issue #243,
/// section 20), the group for another camera without a heading (issue #244, section 21),
/// Manual Controls starting on Auto (issue #247, section 24), and the page in full auto, opened
/// from Q's tile (issue #245, section 22).
///
/// The `lightMeter` scenario's reading is ISO 400 at 1/250 s and f/1.48 on the wide lens, 1.3
/// stops over the meter (EV 8.4 at ISO 100) for two seconds, then 0.7 under (EV 6.4) for two, in
/// turn (`SimulatedMeterReading`). A test that needs one of the two waits for it. In Spot the
/// reading moves with the spot: a stop per column and three tenths per row away from the middle
/// (`SimulatedMeterReading.shift(at:)`), so at the top left it is EV 7.1, then EV 5.1.
extension NopeAppUITests {
    /// Manual controls on at launch.
    private static let meterManualOn = ["-NopeSettings.showsManualControls", "YES"]

    /// Night mode on at launch.
    private static let meterNightMode = ["-NopeSettings.isNightModeOn", "YES"]

    /// The scale's two VoiceOver texts in the `lightMeter` scenario.
    private static let scaleOver = "Meter, 1.3 stops over"
    private static let scaleUnder = "Meter, 0.7 stops under"

    /// The page's two readings in the `lightMeter` scenario.
    private static let readingOver = "EV 8.4"
    private static let readingUnder = "EV 6.4"

    /// The notifications that draw and remove the privacy cover (`SimulatedSceneInactive`).
    private static let meterSceneInactive = "com.photivra.nope.debug.simulatedSceneInactive"
    private static let meterSceneActive = "com.photivra.nope.debug.simulatedSceneActive"

    /// The page's audit at the default size: every check but Dynamic Type (see above). After a
    /// scroll, contrast is left out too, as in `audit`'s scrolled checks, and the lower fifth's
    /// "Text clipped" findings are set aside there (`audit`, `afterScrolling`).
    @MainActor
    private func pageAudit(_ app: XCUIApplication, afterScrolling: Bool = false, file: StaticString = #filePath, line: UInt = #line) throws {
        try audit(
            app, afterScrolling: afterScrolling, checksDynamicType: false, checksContrast: !afterScrolling, file: file,
            line: line)
    }

    /// The meter scale above the controls.
    @MainActor
    private func meterScale(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["meterScale"]
    }

    /// The page's reading.
    @MainActor
    private func meterReading(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["lightMeterReading"]
    }

    /// Sets a control to Manual from its readout's dial, and closes the dial.
    @MainActor
    private func setManual(_ app: XCUIApplication, _ name: String) {
        let readout = app.buttons[name].firstMatch
        XCTAssertTrue(readout.appears(timeout: 20), name)
        readout.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.appears(timeout: 5), name)
        increase.tap()
        readout.tap()
        XCTAssertTrue((readout.value as? String)?.hasPrefix("Manual") ?? false, name)
    }

    /// Opens Manual Tools with one tap, then the Light Meter page from its row.
    @MainActor
    private func openLightMeter(_ app: XCUIApplication) {
        openManualTools(app)
        let row = app.buttons["manualTools.lightMeter"]
        XCTAssertTrue(row.appears(timeout: 10), "no Light Meter row in Manual Tools")
        XCTAssertEqual(row.label, "Light Meter")
        row.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10))
    }

    /// Waits until an element's label is one of some texts, and returns it.
    @MainActor
    private func waitForLabel(_ element: XCUIElement, containing texts: [String], timeout: Duration = .seconds(12)) -> String? {
        var found: String?
        _ = waitUntil(timeout: timeout) {
            guard element.exists else { return false }
            found = texts.first { element.label.contains($0) }
            return found != nil
        }
        return found
    }

    /// Holds the page's reading when it is the one wanted: waits for it, holds, and tries again
    /// if the reading changed between the two.
    @MainActor
    private func hold(_ app: XCUIApplication, at text: String) {
        let hold = app.buttons["lightMeterHold"]
        for _ in 0..<4 {
            XCTAssertNotNil(waitForLabel(meterReading(app), containing: [text]), "the reading never showed \(text)")
            hold.tap()
            if meterReading(app).label.contains(text) { return }
            hold.tap()  // Resume, and wait for the reading again.
        }
        XCTFail("couldn't hold \(text)")
    }

    // MARK: - The scale

    /// The scale shows only with a manual shutter or ISO, above the controls, follows the reading
    /// and reads "Meter, 1.3 stops over" and "Meter, 0.7 stops under"; Auto removes it.
    @MainActor
    func testMeterScaleShowsOnlyWithAManualShutterOrISO() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20))
        XCTAssertFalse(meterScale(app).exists, "the scale shows in full auto")
        setManual(app, "ISO")
        let scale = meterScale(app)
        XCTAssertTrue(scale.appears(timeout: 5), "no scale with a manual ISO")
        XCTAssertLessThan(scale.frame.maxY, iso.frame.minY + 1, "the scale isn't above the controls")
        XCTAssertGreaterThanOrEqual(scale.frame.width, iso.frame.width * 3)
        // It follows the reading, both ways.
        XCTAssertNotNil(waitForLabel(scale, containing: [Self.scaleOver]))
        XCTAssertNotNil(waitForLabel(scale, containing: [Self.scaleUnder]))
        try audit(app)
        setAllControlsToAuto(app)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !scale.exists }, "the scale stays in full auto")
        // A manual shutter alone shows it too.
        setManual(app, "Shutter")
        XCTAssertTrue(meterScale(app).appears(timeout: 5), "no scale with a manual shutter")
    }

    /// Right to left the scale is a number line that is not mirrored: the marker of a reading over
    /// the meter is to the right of the marker of one under it, in both directions. Night Mode:
    /// the scale and the page pass the audit.
    @MainActor
    func testMeterScaleIsNotMirroredAndNightMode() throws {
        for (arguments, context) in [(Self.rightToLeft, "right to left"), ([], "left to right")] {
            let app = launch("lightMeter", extraArguments: Self.meterManualOn + arguments)
            setManual(app, "ISO")
            let scale = meterScale(app)
            XCTAssertTrue(scale.appears(timeout: 5))
            let over = try XCTUnwrap(markerX(app, scale, when: Self.scaleOver), context)
            let under = try XCTUnwrap(markerX(app, scale, when: Self.scaleUnder), context)
            XCTAssertGreaterThan(over, under + 20, "\(context): the scale is mirrored (over \(over), under \(under))")
            if context == "right to left" { try audit(app) }
        }
        // The camera's idle pause is held off for this part: in CI (run 49976211729, an iPad
        // shard) the night audit of the camera took over 3 minutes, the idle pause's period, so
        // the camera had paused and the tap on Manual Tools only woke it. The pause has its own
        // tests (CameraPausedUITests).
        let app = launch(
            "lightMeter", extraArguments: Self.meterManualOn + Self.meterNightMode + ["-NopeSimulatedIdlePauseSeconds", "900"])
        setManual(app, "ISO")
        XCTAssertTrue(meterScale(app).appears(timeout: 5))
        try audit(app)
        openLightMeter(app)
        XCTAssertTrue(meterReading(app).appears(timeout: 5))
        try pageAudit(app)
    }

    /// The marker's x in the screen, in points, found in a screenshot of the scale as the tallest
    /// bright vertical bar (taller than the number's digits), taken while the scale reads `text`.
    @MainActor
    private func markerX(_ app: XCUIApplication, _ scale: XCUIElement, when text: String) -> CGFloat? {
        for _ in 0..<4 {
            guard waitForLabel(scale, containing: [text]) != nil else { return nil }
            let frame = scale.frame
            guard let whole = app.screenshot().image.cgImage, app.frame.width > 0 else { return nil }
            // The reading may have changed while the screenshot was taken.
            guard scale.label.contains(text) else { continue }
            let pixelScale = CGFloat(whole.width) / app.frame.width
            let cut = CGRect(
                x: frame.minX * pixelScale, y: frame.minY * pixelScale, width: frame.width * pixelScale,
                height: frame.height * pixelScale
            ).integral
            guard let image = whole.cropping(to: cut), let bytes = rgba(image) else { return nil }
            let attachment = XCTAttachment(image: UIImage(cgImage: image))
            attachment.name = "meter scale: \(text)"
            add(attachment)
            // The marker is 16 points tall; the numbers' digits are about 10.
            let minimumRun = Int(14 * pixelScale)
            var columns: [Int] = []
            for x in 0..<image.width {
                var run = 0
                var longest = 0
                for y in 0..<image.height {
                    let offset = (y * image.width + x) * 4
                    let bright = max(bytes[offset], bytes[offset + 1], bytes[offset + 2]) >= 200
                    run = bright ? run + 1 : 0
                    longest = max(longest, run)
                }
                if longest >= minimumRun { columns.append(x) }
            }
            guard !columns.isEmpty else { return nil }
            let mean = CGFloat(columns.reduce(0, +)) / CGFloat(columns.count)
            return frame.minX + mean / pixelScale
        }
        return nil
    }

    /// An image's pixels as 8-bit sRGB, four bytes a pixel.
    private func rgba(_ image: CGImage) -> [UInt8]? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return drawn ? bytes : nil
    }

    // MARK: - The page

    /// Manual Tools has the Light Meter row; its page follows the reading (EV 8.4, then EV 6.4), at
    /// ISO 100 and of reflected light; in full auto there is no For This Photo. What the meter
    /// measures is in Help, not on the page (the maintainer, 2026-12-22).
    @MainActor
    func testLightMeterPageFollowsTheReading() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        let reading = meterReading(app)
        XCTAssertNotNil(waitForLabel(reading, containing: [Self.readingOver]))
        XCTAssertNotNil(waitForLabel(reading, containing: [Self.readingUnder]))
        XCTAssertTrue(reading.label.contains("at ISO 100 · reflected light"))
        XCTAssertFalse(app.staticTexts["Held"].exists)
        // The group for another camera is found by its rows; it has no heading (issue #244).
        XCTAssertTrue(app.descendants(matching: .any)["lightMeterISO"].exists, "no group for another camera")
        XCTAssertTrue(app.segmentedControls["lightMeterCalculate"].exists)
        XCTAssertFalse(element(app, containing: "For Another Camera").exists, "the heading is still shown")
        XCTAssertFalse(element(app, containing: "For This Photo").exists, "For This Photo shows in full auto")
        // Center: no line under the picture, and the picture is hidden from VoiceOver.
        XCTAssertFalse(app.staticTexts["lightMeterSpotHint"].exists)
        XCTAssertFalse(spot(app).exists, "the picture is an element outside Spot")
        try pageAudit(app)
        let result = app.descendants(matching: .any)["lightMeterResult"]
        scrollUntilHittable(app, result)
        XCTAssertTrue(result.exists, "no result")
        XCTAssertFalse(element(app, containing: "Readings are approximate.").exists, "the limits are still on the page")
        XCTAssertFalse(element(app, containing: "What This Measures").exists, "the limits are still on the page")
        try pageAudit(app, afterScrolling: true)
    }

    /// The page shows the live picture above the reading, with the metered area outlined, and
    /// keeps it while the reading is held. The simulated picture is yellow; the outline is
    /// white, so it is the only part of the picture with blue in it.
    @MainActor
    func testLightMeterPageShowsTheLivePicture() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn + ["-NopeSimulatedViewfinder", "yellow"])
        openLightMeter(app)
        let reading = meterReading(app)
        XCTAssertTrue(reading.appears(timeout: 10))
        let bar = app.navigationBars["Light Meter"]
        let picture = CGRect(x: 0, y: bar.frame.maxY, width: app.frame.width, height: reading.frame.minY - bar.frame.maxY)
        XCTAssertGreaterThan(picture.height, 80, "no room for the picture above the reading")
        let (yellow, white) = pictureColors(app, in: picture)
        XCTAssertGreaterThan(yellow, 2000, "the live picture isn't shown")
        XCTAssertGreaterThan(white, 20, "the metered area isn't outlined")
        hold(app, at: Self.readingOver)
        XCTAssertGreaterThan(pictureColors(app, in: picture).yellow, 2000, "the picture went away while held")
    }

    /// Hold keeps the reading and shows "Held" while the camera's reading changes; Resume
    /// returns to the live reading.
    @MainActor
    func testHoldKeepsTheReading() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        hold(app, at: Self.readingOver)
        let holdButton = app.buttons["lightMeterHold"]
        XCTAssertEqual(holdButton.label, "Resume")
        XCTAssertTrue(meterReading(app).label.contains("Held"))
        // Longer than one turn of the simulated reading.
        _ = waitUntil(timeout: .seconds(5)) { false }
        XCTAssertTrue(meterReading(app).label.contains(Self.readingOver), "the held reading changed")
        try pageAudit(app)
        holdButton.tap()
        XCTAssertEqual(holdButton.label, "Hold")
        XCTAssertFalse(meterReading(app).label.contains("Held"))
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingUnder]), "Resume didn't return to the live reading")
    }

    /// With a manual shutter, For This Photo shows the values now and a suggestion with Use,
    /// read as "Use 1/640 second" (or 1/160 for the reading under); Use sets the manual shutter.
    @MainActor
    func testUseSetsTheManualValue() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        setManual(app, "Shutter")
        openLightMeter(app)
        XCTAssertTrue(element(app, containing: "For This Photo").appears(timeout: 5) || app.staticTexts["FOR THIS PHOTO"].exists)
        XCTAssertTrue(element(app, containing: "1/250 s · ISO 400").exists, "no Now row")
        XCTAssertTrue(element(app, containing: "Each line changes one manual value so the meter reads 0.").exists)
        let use = app.buttons["lightMeterUse-shutter"]
        XCTAssertTrue(use.appears(timeout: 5))
        XCTAssertFalse(app.buttons["lightMeterUse-iso"].exists, "a suggestion for an automatic ISO")
        XCTAssertTrue(["Use 1/640 second", "Use 1/160 second"].contains(use.label), use.label)
        try pageAudit(app)
        use.tap()
        app.navigationBars.buttons.firstMatch.tap()
        let done = app.buttons["Done"]
        scrollUntilHittable(app, done)
        done.tap()
        let shutter = app.buttons["Shutter"].firstMatch
        XCTAssertTrue(shutter.appears(timeout: 10))
        XCTAssertTrue(
            ["Manual, 1/640 second", "Manual, 1/160 second"].contains(shutter.value as? String ?? ""), "\(shutter.value ?? "nil")")
    }

    /// Calculate works out the shutter (with the nearest third and the exact value) or the
    /// aperture; a result outside f/1 to f/32 is the exact value alone.
    @MainActor
    func testCalculateAndAResultOutsideTheRange() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        hold(app, at: Self.readingUnder)
        let result = app.descendants(matching: .any)["lightMeterResult"]
        scrollUntilHittable(app, result)
        // EV 6.4 at ISO 100 and f/8: 0.76 s, the nearest third 0.8 s.
        XCTAssertTrue(result.label.contains("Nearest third of a stop. Exact:"), result.label)
        XCTAssertTrue(result.label.contains("0.8"), result.label)
        XCTAssertTrue(result.label.contains("Exact: 0.76"), result.label)
        // Read as a full phrase, the control's name first, without the removed heading (issue #244).
        XCTAssertTrue(result.label.hasPrefix("Shutter"), result.label)
        let calculate = app.segmentedControls["lightMeterCalculate"]
        XCTAssertTrue(calculate.exists)
        calculate.buttons["Aperture"].tap()
        // At 1/125 s: f/0.82, wider than f/1, so no nearest third.
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { result.label.contains("f/0.82") }, result.label)
        XCTAssertFalse(result.label.contains("Nearest third"), result.label)
        XCTAssertTrue(result.label.hasPrefix("Aperture"), result.label)
        try pageAudit(app, afterScrolling: true)
        calculate.buttons["Shutter"].tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { result.label.contains("Nearest third") }, result.label)
    }

    /// Calculate's third segment works out the ISO (issue #256; `docs/plans/1.2.0-developer-base.md`,
    /// 5.9): Film or Sensor ISO is hidden, Aperture and Shutter are the given values, and the
    /// result reads "ISO, 2,500. Nearest third of a stop. Exact: ISO 2,370." for EV 8.4 at f/8
    /// and 1/125 s; for EV 6.4 the ISO, 9,490, is past 6400, so the exact value alone. Shutter
    /// brings Film or Sensor ISO back. Audited with ISO worked out.
    @MainActor
    func testCalculateTheISO() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        hold(app, at: Self.readingOver)
        let calculate = app.segmentedControls["lightMeterCalculate"]
        scrollUntilHittable(app, calculate)
        XCTAssertTrue(calculate.buttons["ISO"].exists, "no ISO segment")
        calculate.buttons["ISO"].tap()
        let isoRow = app.descendants(matching: .any)["lightMeterISO"]
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !isoRow.exists }, "Film or Sensor ISO still shows")
        XCTAssertTrue(app.descendants(matching: .any)["lightMeterAperture"].exists, "no Aperture row")
        XCTAssertTrue(app.descendants(matching: .any)["lightMeterShutter"].exists, "no Shutter row")
        let result = app.descendants(matching: .any)["lightMeterResult"]
        scrollUntilHittable(app, result)
        XCTAssertEqual(result.label, "ISO, 2,500. Nearest third of a stop. Exact: ISO 2,370.")
        try pageAudit(app, afterScrolling: true)
        // Resume and hold the reading under: ISO 9,490 at f/8 and 1/125 s, past 6400.
        app.buttons["lightMeterHold"].tap()
        let reading = meterReading(app)
        scrollUntilHittable(app, reading)
        hold(app, at: Self.readingUnder)
        scrollUntilHittable(app, result)
        XCTAssertEqual(result.label, "ISO, 9,490.")
        calculate.buttons["Shutter"].tap()
        XCTAssertTrue(isoRow.appears(timeout: 5), "Film or Sensor ISO didn't come back")
    }

    /// Sideways on an iPhone the page is two columns (the maintainer, 2026-12-22): the picture
    /// alone on the leading side, and the reading with Resume above Calculate on the trailing
    /// side, which scrolls on its own to the result, and the page passes the audit there. A UI test, because the
    /// layout follows the window's height class, which only a turned device gives; the choice
    /// itself is unit-tested in LightMeterLayoutTests.
    @MainActor
    func testLightMeterSideBySideInLandscape() throws {
        guard !isPad else { throw XCTSkip("An iPad window keeps a regular height, so the page stays one column.") }
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        hold(app, at: Self.readingOver)
        let bar = app.navigationBars["Light Meter"]
        let upright = bar.frame.width
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { bar.frame.width > upright + 100 }, "the page didn't turn")
        let reading = meterReading(app)
        let resume = app.buttons["lightMeterHold"]
        let calculate = app.segmentedControls["lightMeterCalculate"]
        let result = app.descendants(matching: .any)["lightMeterResult"]
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { reading.isHittable }, "the reading needs scrolling")
        XCTAssertTrue(resume.isHittable, "Resume needs scrolling")
        XCTAssertTrue(calculate.isHittable, "Calculate needs scrolling")
        XCTAssertLessThan(reading.frame.maxY, calculate.frame.minY, "the reading isn't above Calculate")
        XCTAssertGreaterThan(reading.frame.minX, app.windows.firstMatch.frame.midX, "the reading isn't on the trailing side")
        try pageAudit(app)
        // The trailing side scrolls on its own; a swipe on it reaches the result. The swipe starts
        // on the reading, which is text: on Calculate it was taken as a drag across the segments
        // and chose Aperture, and on Film or Sensor ISO as a tap that opened its menu (PR 392's
        // landscape failure).
        var swipes = 0
        while !result.isHittable && swipes < 4 && reading.isHittable {
            reading.swipeUp()
            swipes += 1
        }
        XCTAssertEqual(calculate.buttons["Shutter"].isSelected, true, "a swipe changed Calculate")
        XCTAssertTrue(result.isHittable, "the trailing side didn't scroll to the result")
        XCTAssertTrue(result.label.hasPrefix("Shutter"), result.label)
        XCTAssertTrue(result.label.contains("Nearest third of a stop."), result.label)
    }

    /// With ISO worked out, at the largest text size Calculate is a menu row (5.9), in Night
    /// Mode and right to left, and the page passes the audit there.
    @MainActor
    func testCalculateTheISOAtTheLargestTextSizeNightModeAndRightToLeft() throws {
        let app = launch(
            "lightMeter", extraArguments: Self.meterManualOn + Self.meterNightMode + Self.largestTextSize + Self.rightToLeft)
        // At this size Manual Tools' Light Meter row is below the visible part of the list.
        openManualTools(app)
        let row = app.buttons["manualTools.lightMeter"]
        scrollUntilHittable(app, row)
        XCTAssertTrue(row.appears(timeout: 10), "no Light Meter row in Manual Tools")
        row.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10))
        hold(app, at: Self.readingOver)
        let calculate = app.buttons["lightMeterCalculate"].firstMatch
        scrollUntilHittable(app, calculate)
        XCTAssertTrue(calculate.exists, "Calculate isn't a menu row at the largest size")
        XCTAssertFalse(app.segmentedControls["lightMeterCalculate"].exists, "Calculate is still segmented")
        calculate.tap()
        let iso = app.buttons.matching(NSPredicate(format: "label == %@", "ISO")).allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(iso, "no ISO in the Calculate menu")
        iso?.tap()
        let isoRow = app.descendants(matching: .any)["lightMeterISO"]
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !isoRow.exists }, "Film or Sensor ISO still shows")
        let result = app.descendants(matching: .any)["lightMeterResult"]
        scrollUntilHittable(app, result)
        XCTAssertTrue(result.label.hasPrefix("ISO, 2,500."), result.label)
        try audit(app, afterScrolling: true)
    }

    /// At the top of the lens's ranges with the scene darker still: "Too dark to meter" with the
    /// reason, no number and neither section.
    @MainActor
    func testTooDarkToMeter() throws {
        let app = launch("lightMeterDark", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        let reading = meterReading(app)
        XCTAssertNotNil(waitForLabel(reading, containing: ["Too dark to meter"]))
        XCTAssertTrue(reading.label.contains("The meter is at the end of its range, so no value is shown."))
        XCTAssertFalse(reading.label.contains("EV"))
        XCTAssertFalse(app.descendants(matching: .any)["lightMeterISO"].exists)
        try pageAudit(app)
    }

    /// With the camera in use by another app the page shows the camera's message and no reading.
    @MainActor
    func testLightMeterWithTheCameraNotRunning() throws {
        let app = launch("lightMeterInterrupted", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        XCTAssertTrue(element(app, containing: "The camera is in use by another app or a call.").appears(timeout: 10))
        XCTAssertFalse(meterReading(app).exists)
        XCTAssertFalse(app.buttons["lightMeterHold"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["lightMeterISO"].exists)
        XCTAssertFalse(element(app, containing: "Readings are approximate.").exists, "the limits are still on the page")
        try pageAudit(app)
    }

    /// At the largest text size the scale is a row of the Manual list, "Meter", with the same
    /// VoiceOver words; the page passes the audit at that size.
    @MainActor
    func testLightMeterAtTheLargestTextSize() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn + Self.largestTextSize)
        XCTAssertTrue(app.steppers.firstMatch.appears(timeout: 20), "no manual controls list")
        XCTAssertFalse(app.descendants(matching: .any)["meterRow"].exists, "the meter row shows in full auto")
        let stepper = app.steppers.matching(NSPredicate(format: "label CONTAINS %@", "ISO")).firstMatch
        let increment = stepper.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "Increment")).firstMatch
        scrollUntilHittable(app, increment)
        XCTAssertTrue(increment.isHittable, "ISO can't be set")
        increment.tap()
        let row = app.descendants(matching: .any)["meterRow"]
        scrollUntilHittable(app, row)
        XCTAssertTrue(row.exists, "no meter row with a manual ISO")
        XCTAssertNotNil(waitForLabel(row, containing: [Self.scaleOver, Self.scaleUnder]))
        XCTAssertFalse(meterScale(app).exists, "the scale shows beside the list")
        // At the top of the list, found by a row that scrolls: the shutter is pinned at this size and
        // never moves, so watching it stops in the middle of the list, where the contrast check doesn't
        // finish at one place (docs/TESTING.md, "The camera list's place at the largest text size").
        let scrolling = app.staticTexts["Aperture"].firstMatch
        var isAtTop = false, swipes = 0
        while !isAtTop && swipes < 10 {
            let before = scrolling.frame.minY
            app.asHeld.swipeDown()
            settle()
            isAtTop = scrolling.frame.minY == before
            swipes += 1
        }
        XCTAssertTrue(isAtTop, "the list still moves after \(swipes) swipes")
        try auditScrollingScreen(app, watching: scrolling)
        openManualTools(app)
        let lightMeter = app.buttons["manualTools.lightMeter"]
        scrollUntilHittable(app, lightMeter)
        lightMeter.tap()
        XCTAssertTrue(meterReading(app).appears(timeout: 10))
        try audit(app)
        // The page's end, the result, at this size.
        let result = app.descendants(matching: .any)["lightMeterResult"]
        scrollUntilHittable(app, result)
        XCTAssertTrue(result.isHittable, "the result can't be reached")
        try audit(app, afterScrolling: true)
    }

    /// The privacy cover is drawn over the page while the scene isn't active: the live picture
    /// is gone from the screen, a tap on Hold doesn't reach the page, and the page is as it was
    /// when the scene is active again. The cover is hidden from assistive technologies, so it is
    /// found in the screenshot: the picture, yellow on the page, is black under the cover. (The
    /// reading is not used: the cover's mark, in the middle of the window, is over it.)
    @MainActor
    func testPrivacyCoverOverTheLightMeterPage() throws {
        let app = launch(
            "lightMeter",
            extraArguments: Self.meterManualOn + ["-NopeSimulatedSceneInactive", "-NopeSimulatedViewfinder", "yellow"])
        openLightMeter(app)
        let hold = app.buttons["lightMeterHold"]
        let reading = meterReading(app)
        XCTAssertTrue(hold.appears(timeout: 10))
        XCTAssertTrue(reading.appears(timeout: 10))
        let bar = app.navigationBars["Light Meter"]
        let picture = CGRect(x: 0, y: bar.frame.maxY, width: app.frame.width, height: reading.frame.minY - bar.frame.maxY)
        XCTAssertGreaterThan(pictureColors(app, in: picture).yellow, 2000, "the picture isn't drawn")
        XCTAssertGreaterThan(brightPixels(app, in: reading.frame), 0, "the reading isn't drawn")
        notify_post(Self.meterSceneInactive)
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { self.pictureColors(app, in: picture).yellow == 0 }, "the picture isn't covered")
        hold.tap()
        notify_post(Self.meterSceneActive)
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { self.pictureColors(app, in: picture).yellow > 2000 }, "the cover didn't go")
        XCTAssertEqual(hold.label, "Hold", "a tap reached the page under the cover")
        XCTAssertFalse(reading.label.contains("Held"))
        XCTAssertTrue(app.navigationBars["Light Meter"].exists)
    }

    /// How many pixels of a frame of the screen are yellow (the simulated picture) and how many
    /// white (the outline).
    @MainActor
    private func pictureColors(_ app: XCUIApplication, in frame: CGRect) -> (yellow: Int, white: Int) {
        guard let whole = app.screenshot().image.cgImage, app.frame.width > 0 else { return (0, 0) }
        let pixelScale = CGFloat(whole.width) / app.frame.width
        let cut = CGRect(
            x: frame.minX * pixelScale, y: frame.minY * pixelScale, width: frame.width * pixelScale,
            height: frame.height * pixelScale
        ).integral
        guard let image = whole.cropping(to: cut), let bytes = rgba(image) else { return (0, 0) }
        var yellow = 0
        var white = 0
        for index in stride(from: 0, to: bytes.count, by: 4) {
            let (red, green, blue) = (bytes[index], bytes[index + 1], bytes[index + 2])
            if red >= 200, green >= 200 { if blue >= 200 { white += 1 } else if blue <= 60 { yellow += 1 } }
        }
        return (yellow, white)
    }

    /// How many pixels of a frame of the screen are bright (any channel at 200 or more): the
    /// page's white text; the cover is black, its mark is in the middle of the window.
    @MainActor
    private func brightPixels(_ app: XCUIApplication, in frame: CGRect) -> Int {
        guard let whole = app.screenshot().image.cgImage, app.frame.width > 0 else { return 0 }
        let pixelScale = CGFloat(whole.width) / app.frame.width
        let cut = CGRect(
            x: frame.minX * pixelScale, y: frame.minY * pixelScale, width: frame.width * pixelScale,
            height: frame.height * pixelScale
        ).integral
        guard let image = whole.cropping(to: cut), let bytes = rgba(image) else { return 0 }
        return stride(from: 0, to: bytes.count, by: 4).filter { max(bytes[$0], bytes[$0 + 1], bytes[$0 + 2]) >= 200 }.count
    }

    // MARK: - The spot (issue #243)

    /// The picture as the adjustable element "Metering Spot", in Spot.
    @MainActor
    private func spot(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["lightMeterSpot"]
    }

    /// Chooses a Metering mode on the Light Meter page.
    @MainActor
    private func chooseMetering(_ app: XCUIApplication, _ mode: String) {
        let picker = app.buttons["lightMeterMetering"].firstMatch
        scrollUntilHittable(app, picker)
        XCTAssertTrue(picker.appears(timeout: 10), "no Metering row")
        // The row's value names the mode in use (issue #306). Under Simulator load the menu
        // could stay open after a tap on an item while the item still read as gone or not
        // hittable, so the mode itself is the sign that the choice took: up to three tries, each
        // opening the menu again if it closed without the choice. At the largest text size
        // choosing Spot puts the picture above the row and moves the row out of the list's
        // loaded rows, so the row is read only where it exists, and found again after a choice.
        let chosen = { picker.exists && picker.value as? String == mode }
        for _ in 0..<3 where !chosen() {
            if !picker.exists { scrollUntilHittable(app, picker) }
            if chosen() { break }
            let choices = app.buttons.matching(NSPredicate(format: "label == %@", mode))
            // The row is tapped only while the menu is closed. In an iPad run (build 50777708348,
            // ui-tests-ipad 7/7) the tap on "Center" was lost, the menu stayed open with its
            // items not hittable, and a tap on the row, under the open menu, landed beside the
            // menu and closed it; the try then waited for an item that was gone. An open menu
            // (its "Whole Frame" item exists) is tapped again instead (issue #306).
            let wholeFrame = app.buttons.matching(NSPredicate(format: "label == %@", "Whole Frame"))
            let menuIsOpen = wholeFrame.firstMatch.exists
            if !(choices.firstMatch.exists && choices.firstMatch.isHittable) && !menuIsOpen {
                picker.tap()
            }
            XCTAssertTrue(choices.firstMatch.appears(timeout: 5), mode)
            // The menu's item, not a control of the same name on a page under it.
            let choice = choices.allElementsBoundByIndex.last { $0.isHittable } ?? choices.firstMatch
            // On iPad the menu opens as a popover that grows into place; a tap before it is
            // still lands on no item and leaves the menu open.
            var lastFrame = CGRect.null
            _ = waitUntil(timeout: .seconds(3)) {
                let frame = choice.frame
                defer { lastFrame = frame }
                return choice.isHittable && frame == lastFrame
            }
            choice.tap()
            _ = waitUntil(timeout: .seconds(5)) { chosen() || !picker.exists }
        }
        if !picker.exists { scrollUntilHittable(app, picker) }
        XCTAssertTrue(picker.exists, "\(mode): no Metering row after the choice")
        XCTAssertEqual(picker.value as? String, mode, "\(mode): the choice didn't take")
        let open = app.buttons.matching(NSPredicate(format: "label == %@", mode)).allElementsBoundByIndex
            .filter { $0.isHittable && $0.identifier != "lightMeterMetering" }
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { open.allSatisfy { !$0.exists || !$0.isHittable } }, "\(mode): the menu stayed open")
    }

    /// Taps the picture at a point, 0 to 1 across and down. The element is the list row, as wide
    /// as the page; the picture is centered in it at its full height, in the camera screen's
    /// shape (3:4 on a page taller than wide, otherwise 4:3; `CameraLayout.pictureAspectRatio`).
    @MainActor
    private func tapPicture(_ app: XCUIApplication, _ picture: XCUIElement, x: CGFloat, y: CGFloat) {
        tapPicture(app, row: picture.frame, x: x, y: y)
    }

    /// Taps the picture whose list row has a frame, at a point, 0 to 1 across and down (see
    /// ``tapPicture(_:_:x:y:)``): for Center and Whole Frame, where the picture is no element.
    @MainActor
    private func tapPicture(_ app: XCUIApplication, row: CGRect, x: CGFloat, y: CGFloat) {
        let aspect: CGFloat = app.frame.height > app.frame.width ? 3.0 / 4 : 4.0 / 3
        let width = min(row.width, row.height * aspect)
        let height = width / aspect
        let left = row.midX - width / 2
        let top = row.midY - height / 2
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: left + x * width, dy: top + y * height)).tap()
    }

    /// In Spot the line shows under the picture and the picture is "Metering Spot" at Center; a
    /// tap at the top left moves the spot there and the reading follows (EV 7.1 or 5.1); a tap at
    /// the bottom right moves it again. In Center and Whole Frame the line goes, the picture is
    /// hidden from VoiceOver again, and a tap at the picture's top left leaves the reading the
    /// middle's (the simulated reading would follow a tapped point that auto exposure meters at).
    @MainActor
    func testATapInSpotMovesTheSpotAndTheReading() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        XCTAssertTrue(meterReading(app).appears(timeout: 10))
        chooseMetering(app, "Spot")
        let hint = app.staticTexts["lightMeterSpotHint"]
        XCTAssertTrue(hint.appears(timeout: 5), "no line under the picture in Spot")
        XCTAssertEqual(hint.label, "Tap the picture to move the spot.")
        let picture = spot(app)
        XCTAssertTrue(picture.appears(timeout: 5))
        XCTAssertEqual(picture.label, "Metering Spot")
        XCTAssertEqual(picture.value as? String, "Center")
        XCTAssertGreaterThan(hint.frame.minY, picture.frame.maxY - 1, "the line isn't under the picture")
        XCTAssertLessThan(hint.frame.maxY, meterReading(app).frame.minY + 1, "the line isn't above the reading")
        tapPicture(app, picture, x: 0.05, y: 0.05)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { picture.value as? String == "Top left" }, "\(picture.value ?? "nil")")
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: ["EV 7.1", "EV 5.1"]), "the reading didn't follow the spot")
        try pageAudit(app)
        tapPicture(app, picture, x: 0.95, y: 0.95)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { picture.value as? String == "Bottom right" }, "\(picture.value ?? "nil")")
        let pictureRow = picture.frame
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: ["EV 9.7", "EV 7.7"]), "the reading didn't follow the spot")
        for mode in ["Center", "Whole Frame"] {
            chooseMetering(app, mode)
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !hint.exists }, "\(mode): the line stays")
            XCTAssertFalse(spot(app).exists, "\(mode): the picture is an element")
            // A tap on the picture, where it was in Spot, does nothing: the reading is the
            // middle's, in turn.
            tapPicture(app, row: pictureRow, x: 0.05, y: 0.05)
            XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingOver]), "\(mode): after a tap the reading isn't the middle's")
            XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingUnder]), "\(mode): after a tap the reading isn't the middle's")
            XCTAssertNil(
                waitForLabel(meterReading(app), containing: ["EV 7.1", "EV 5.1", "EV 9.7", "EV 7.7"], timeout: .seconds(3)),
                "\(mode): a tap moved the metering")
        }
    }

    /// While a reading is held the line is hidden and a tap doesn't move the spot; Resume, then a
    /// tap moves it.
    @MainActor
    func testAHeldReadingTakesNoTaps() throws {
        let app = launch("lightMeter", extraArguments: Self.meterManualOn)
        openLightMeter(app)
        XCTAssertTrue(meterReading(app).appears(timeout: 10))
        chooseMetering(app, "Spot")
        let picture = spot(app)
        XCTAssertTrue(picture.appears(timeout: 5))
        tapPicture(app, picture, x: 0.95, y: 0.05)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { picture.value as? String == "Top right" })
        let hold = app.buttons["lightMeterHold"]
        hold.tap()
        XCTAssertEqual(hold.label, "Resume")
        let hint = app.staticTexts["lightMeterSpotHint"]
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !hint.exists }, "the line shows while held")
        tapPicture(app, picture, x: 0.05, y: 0.95)
        _ = waitUntil(timeout: .seconds(2)) { false }
        XCTAssertEqual(picture.value as? String, "Top right", "a held reading's spot moved")
        try pageAudit(app)
        hold.tap()
        XCTAssertTrue(hint.appears(timeout: 5))
        tapPicture(app, picture, x: 0.05, y: 0.95)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { picture.value as? String == "Bottom left" })
    }

    /// In Night Mode, in Spot, the page with the line and the moved spot passes the audit; at the
    /// largest text size the line is whole.
    @MainActor
    func testSpotInNightModeAndAtTheLargestTextSize() throws {
        for (arguments, context) in [(Self.meterNightMode, "Night Mode"), (Self.largestTextSize, "largest text")] {
            let app = launch("lightMeter", extraArguments: Self.meterManualOn + arguments)
            if context == "largest text" {
                openManualTools(app)
                let row = app.buttons["manualTools.lightMeter"]
                scrollUntilHittable(app, row)
                row.tap()
            } else {
                openLightMeter(app)
            }
            XCTAssertTrue(meterReading(app).appears(timeout: 10), context)
            chooseMetering(app, "Spot")
            let picture = spot(app)
            // At the largest size the Metering row is further down: back up to the picture.
            var swipes = 0
            while !(picture.exists && picture.isHittable) && swipes < 6 {
                app.swipeDown()
                swipes += 1
            }
            XCTAssertTrue(picture.appears(timeout: 5), context)
            tapPicture(app, picture, x: 0.5, y: 0.05)
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { picture.value as? String == "Top" }, context)
            let hint = app.staticTexts["lightMeterSpotHint"]
            XCTAssertTrue(hint.exists, context)
            if context == "largest text" {
                scrollUntilHittable(app, hint)
                try audit(app, afterScrolling: true)
            } else {
                try pageAudit(app)
            }
        }
    }

    // MARK: - Manual Controls start on Auto (issue #247)

    /// Exposure set in full auto with Q's Exposure tile goes back to 0 when Manual Controls turn
    /// on: every readout shows Auto, and Manual Tools' Exposure Mode is P.
    @MainActor
    func testManualControlsStartOnAuto() throws {
        let app = launch("lightMeter")
        quickControl(app, "Exposure")
        let slider = app.sliders["Exposure"]
        XCTAssertTrue(slider.appears(timeout: 10))
        app.buttons["Brighter"].tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { slider.value as? String == "+0.3" }, "\(slider.value ?? "nil")")
        app.buttons["Close Exposure"].tap()
        XCTAssertFalse(slider.appears(timeout: 2))
        let manualButton = app.buttons["ManualControlsButton"]
        XCTAssertTrue(manualButton.appears(timeout: 10))
        manualButton.tap()
        let compensation = app.buttons["Exposure Compensation"].firstMatch
        XCTAssertTrue(compensation.appears(timeout: 10))
        for name in ["Exposure Compensation", "ISO", "Shutter", "Aperture", "Focus", "White Balance"] {
            let readout = app.buttons[name].firstMatch
            XCTAssertTrue(readout.exists, name)
            XCTAssertTrue((readout.value as? String)?.hasPrefix("Auto") ?? false, "\(name): \(readout.value ?? "nil")")
        }
        XCTAssertFalse((compensation.value as? String)?.contains("0.3") ?? true, "\(compensation.value ?? "nil")")
        try audit(app)
        openManualTools(app)
        let mode = app.descendants(matching: .any)["manualTools.exposureMode"].firstMatch
        XCTAssertTrue(mode.appears(timeout: 10))
        // The picker's choice is Program (P), as its value or at the end of its label.
        let shown = [mode.label, mode.value as? String ?? ""]
        XCTAssertTrue(
            shown.contains { $0 == "Program" || $0 == "P" || $0.hasSuffix(", Program") }, "\(mode.label) \(mode.value ?? "nil")")
    }

    // MARK: - Full auto, from Q (issue #245)

    /// Checks that the page fits one screen in portrait with no scroll (the maintainer,
    /// 2026-12-22: the picture takes the height the other sections leave): the last card's result
    /// is on screen, and a swipe up doesn't move the reading.
    @MainActor
    private func assertFitsOneScreen(_ app: XCUIApplication, _ context: String) {
        settle()
        let result = app.descendants(matching: .any)["lightMeterResult"].firstMatch
        XCTAssertTrue(result.exists && result.isHittable, "\(context): the result isn't on screen")
        let reading = meterReading(app)
        let top = reading.frame.minY
        reading.swipeUp()
        settle()
        XCTAssertEqual(reading.frame.minY, top, accuracy: 1, "\(context): the page scrolls")
    }

    /// Opens the Light Meter from Q's tile.
    @MainActor
    private func openLightMeterFromQ(_ app: XCUIApplication, _ context: String = "") {
        openQuickMenu(app)
        let tile = quickTile(app, "lightMeter")
        // At the accessibility sizes Q is a list, and the row may be further down.
        if !tile.appears(timeout: 5) { scrollUntilHittable(app, tile) }
        XCTAssertTrue(tile.exists, "\(context): no Light Meter tile in full auto")
        tile.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10), context)
        XCTAssertTrue(meterReading(app).appears(timeout: 10), "\(context): no reading in full auto")
    }

    /// Scrolls back up until an element is hittable.
    @MainActor
    private func scrollBackUntilHittable(_ app: XCUIApplication, _ element: XCUIElement) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 8 {
            app.swipeDown()
            swipes += 1
        }
    }

    /// With Manual Controls off, Q's Light Meter tile opens the page in full auto (design 22,
    /// decision 133): the reading follows the camera, Hold keeps it, Metering is there with no
    /// note under it (that it applies only while the page is open is in Help; the maintainer,
    /// 2026-12-22), the page fits one screen live and held, and the group for another camera is
    /// there; For This Photo is not.
    @MainActor
    func testLightMeterFromQuickMenuInFullAuto() throws {
        let app = launch("lightMeter")
        XCTAssertFalse(app.buttons["ISO"].exists, "Manual Controls are on")
        openLightMeterFromQ(app)
        // The reading follows the camera both ways.
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingOver]))
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingUnder]))
        let metering = app.descendants(matching: .any)["lightMeterMetering"].firstMatch
        XCTAssertTrue(metering.exists, "no Metering in full auto")
        XCTAssertFalse(element(app, containing: "Manual Controls are off").exists, "the note under Metering shows")
        assertFitsOneScreen(app, "live")
        try pageAudit(app)
        hold(app, at: Self.readingOver)
        assertFitsOneScreen(app, "held")
        // Fixed wait: the test checks that a held reading doesn't change while the light does, so time has to
        // pass.
        Thread.sleep(forTimeInterval: 2.5)
        XCTAssertTrue(meterReading(app).label.contains(Self.readingOver), "the held reading changed")
        app.buttons["lightMeterHold"].tap()
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingUnder]), "Resume didn't return to the live reading")
        let iso = app.descendants(matching: .any)["lightMeterISO"].firstMatch
        scrollUntilHittable(app, iso)
        XCTAssertTrue(iso.exists, "no group for another camera")
        XCTAssertFalse(element(app, containing: "For This Photo").exists, "For This Photo shows in full auto")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'lightMeterUse-'")).firstMatch.exists)
        app.buttons["lightMeter.done"].tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 5))
        XCTAssertFalse(meterScale(app).exists, "the scale shows in full auto")
    }

    /// Opens a menu row with one tap and picks an item with one tap, with no second try: the
    /// choice must show within three seconds.
    ///
    /// - Parameters:
    ///   - row: The menu row.
    ///   - item: The item's label.
    ///   - chosen: Whether the choice shows: Metering's row value, or a new result for a value the
    ///     group for another camera is given (those rows report no value).
    @MainActor
    private func pickOnce(_ app: XCUIApplication, _ row: XCUIElement, _ item: String, chosen: @escaping () -> Bool) {
        scrollUntilHittable(app, row)
        XCTAssertTrue(row.appears(timeout: 10), "\(item): no row")
        row.tap()
        let items = app.buttons.matching(NSPredicate(format: "label == %@", item))
        XCTAssertTrue(items.firstMatch.appears(timeout: 5), "\(item): the menu didn't open")
        let choice = items.allElementsBoundByIndex.last { $0.isHittable } ?? items.firstMatch
        // Waits until the menu has stopped growing into place, as `chooseMetering` does.
        var lastFrame = CGRect.null
        _ = waitUntil(timeout: .seconds(3)) {
            let frame = choice.frame
            defer { lastFrame = frame }
            return choice.isHittable && frame == lastFrame
        }
        choice.tap()
        let took = waitUntil(timeout: .seconds(3)) { chosen() }
        XCTAssertTrue(took, "\(item): one tap didn't choose it")
        if !took, items.firstMatch.exists {
            add(XCTAttachment(screenshot: app.screenshot()))
        }
    }

    /// On a device the camera reports its exposure about 30 times a second, each a little
    /// different, and Spot couldn't be chosen in Metering from Q with Manual Controls off: the
    /// item only pulsed (the maintainer, 2026-12-22). With a new reading every frame, one tap
    /// on an item of Metering, Film or Sensor ISO and Aperture chooses it.
    @MainActor
    func testMenusTakeAChoiceWhileTheReadingChangesEveryFrame() throws {
        let app = launch("lightMeterEveryFrame")
        XCTAssertFalse(app.buttons["ISO"].exists, "Manual Controls are on")
        openLightMeterFromQ(app)
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingOver]))
        let metering = app.buttons["lightMeterMetering"].firstMatch
        XCTAssertTrue(metering.appears(timeout: 10), "no Metering row")
        XCTAssertEqual(metering.value as? String, "Center")
        pickOnce(app, metering, "Spot") { metering.value as? String == "Spot" }
        let result = app.descendants(matching: .any)["lightMeterResult"].firstMatch
        let atISO100 = result.label
        pickOnce(app, app.buttons["lightMeterISO"].firstMatch, "400") { result.label != atISO100 }
        let atF8 = result.label
        pickOnce(app, app.buttons["lightMeterAperture"].firstMatch, "f/11") { result.label != atF8 }
    }

    /// In full auto, Spot chosen on the page opened from Q works as with Manual Controls on: the
    /// line and "Metering Spot" at Center, a tap at the top left moves the spot and the reading,
    /// Hold stops taps, and Center removes the line. Done returns to the camera with no meter
    /// scale and no manual readouts; reopened from Q, the page has kept Spot, with the spot back
    /// in the middle.
    @MainActor
    func testSpotInFullAutoFromQuickMenu() throws {
        let app = launch("lightMeter")
        openLightMeterFromQ(app)
        chooseMetering(app, "Spot")
        scrollBackUntilHittable(app, meterReading(app))
        let hint = app.staticTexts["lightMeterSpotHint"]
        XCTAssertTrue(hint.appears(timeout: 5), "no line under the picture in Spot")
        assertFitsOneScreen(app, "Spot")
        let picture = spot(app)
        XCTAssertTrue(picture.appears(timeout: 5))
        XCTAssertEqual(picture.value as? String, "Center")
        tapPicture(app, picture, x: 0.05, y: 0.05)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { picture.value as? String == "Top left" }, "\(picture.value ?? "nil")")
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: ["EV 7.1", "EV 5.1"]), "the reading didn't follow the spot")
        try pageAudit(app)
        // Hold stops taps.
        let hold = app.buttons["lightMeterHold"]
        hold.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !hint.exists }, "the line shows while held")
        tapPicture(app, picture, x: 0.95, y: 0.95)
        _ = waitUntil(timeout: .seconds(2)) { false }
        XCTAssertEqual(picture.value as? String, "Top left", "a held reading's spot moved")
        hold.tap()
        XCTAssertTrue(hint.appears(timeout: 5))
        // Center removes the line and the element.
        chooseMetering(app, "Center")
        scrollBackUntilHittable(app, meterReading(app))
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !hint.exists }, "Center: the line stays")
        XCTAssertFalse(spot(app).exists, "Center: the picture is an element")
        // Spot again, then Done: the camera shows nothing of manual controls.
        chooseMetering(app, "Spot")
        app.buttons["lightMeter.done"].tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 5))
        XCTAssertFalse(meterScale(app).exists, "the scale shows in full auto")
        XCTAssertFalse(app.buttons["ISO"].exists, "manual readouts show in full auto")
        // Reopened, the page has kept Spot, with the spot in the middle and the middle's reading.
        openLightMeterFromQ(app, "reopened")
        let again = spot(app)
        XCTAssertTrue(again.appears(timeout: 5), "reopened: Spot wasn't kept")
        XCTAssertEqual(again.value as? String, "Center")
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [Self.readingOver]), "reopened: the reading isn't the middle's")
    }

    /// In full auto, the page with Metering passes the audit at the largest text size, in Night
    /// Mode and right to left.
    @MainActor
    func testFullAutoMeteringAtTheLargestTextSizeNightModeAndRightToLeft() throws {
        let contexts = [(Self.largestTextSize, "largest text"), (Self.meterNightMode, "Night Mode"), (Self.rightToLeft, "right to left")]
        for (arguments, context) in contexts {
            let app = launch("lightMeter", extraArguments: arguments)
            openLightMeterFromQ(app, context)
            let metering = app.descendants(matching: .any)["lightMeterMetering"].firstMatch
            scrollUntilHittable(app, metering)
            XCTAssertTrue(metering.exists && metering.isHittable, "\(context): no Metering")
            if context == "largest text" {
                try audit(app, afterScrolling: true)
            } else {
                try pageAudit(app)
            }
            app.terminate()
        }
    }

    /// Calibration end to end (issue #391): set to +1/3 stop with the stepper in Settings,
    /// kept after a relaunch, and named under the Light Meter's reading. The words and the
    /// adjusted values are unit-tested (`MeterMatchTextTests`); this checks the wiring.
    @MainActor
    func testMatchYourMeterIsKeptAndShownOnTheLightMeter() throws {
        let matched = "Calibration: +1/3 stop"
        var app = launch("lightMeter")
        openSettings(app)
        var row = app.descendants(matching: .any)["settings.lightMeter.matchYourMeter"].firstMatch
        scrollSettings(app, to: row)
        XCTAssertEqual(row.value as? String, "Off")
        let increment = row.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "Increment")).firstMatch
        XCTAssertTrue(increment.isHittable, "no + on Calibration")
        increment.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { row.value as? String == "+1/3 stop" }, "\(row.value ?? "")")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        settle()
        app.terminate()

        app = launch("lightMeter", extraArguments: ["-NopeSimulatedKeepSettings"])
        openSettings(app)
        row = app.descendants(matching: .any)["settings.lightMeter.matchYourMeter"].firstMatch
        scrollSettings(app, to: row)
        XCTAssertEqual(row.value as? String, "+1/3 stop", "not kept after a relaunch")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        openLightMeterFromQ(app, "matched")
        XCTAssertNotNil(waitForLabel(meterReading(app), containing: [matched]), "no matched line under the reading")
        assertFitsOneScreen(app, "Calibration set")
        try pageAudit(app)
    }

    /// − and + of Calibration are seen in Night Mode, also at the largest text size, and in a
    /// theme: they were drawn in the full night red on the same red. The system draws them, so
    /// their contrast is measured on the screen; at least 3:1, WCAG 2.2's minimum for symbols
    /// (1.4.11). The colors chosen for every theme are unit-tested (`StepperColorsTests`).
    @MainActor
    func testCalibrationsSignsAreSeenInNightModeAndInATheme() {
        let night = ["-NopeSettings.isNightModeOn", "YES"]
        let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let highest = ["-NopeSettings.meterMatch", "6"]
        for (name, arguments) in [
            ("Night Mode", night), ("Night Mode, largest text", night + largest),
            ("purpleAndYellow", Self.theme("purpleAndYellow")),
            // At +2 stops + can't be used: its sign is drawn in the disabled color.
            ("Night Mode, at the end", night + highest),
            ("purpleAndYellow, at the end", Self.theme("purpleAndYellow") + highest),
        ] {
            let app = launch("lightMeter", extraArguments: arguments)
            openSettings(app)
            let row = app.descendants(matching: .any)["settings.lightMeter.matchYourMeter"].firstMatch
            if arguments.contains(highest[0]) {
                scrollSettings(app, to: row)
                XCTAssertEqual(row.value as? String, "+2 stops", "\(name): Calibration isn't at its highest value")
            }
            assertStepperSignsAreSeen(app, in: row, name)
            if name.hasPrefix("Night Mode") {
                settle()
                XCTAssertEqual(nonRedPixels(app, inside: row.frame.intersection(visiblePage(app))), 0, "\(name): light other than red")
            }
            app.terminate()
        }
    }

    /// − and + of the stepper in a row are seen, measured on the screen at 3:1 or more.
    ///
    /// - Parameters:
    ///   - app: The running app, on the page with the row.
    ///   - row: The row, scrolled to if it isn't in view.
    ///   - name: The case, for the log and a failure's message.
    @MainActor
    func assertStepperSignsAreSeen(_ app: XCUIApplication, in row: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        for sign in ["Decrement", "Increment"] {
            let button = row.buttons.matching(NSPredicate(format: "label ENDSWITH %@", sign)).firstMatch
            // The largest text makes the page long. Half a page at a time can't pass the row: a swipe took
            // Take behind the title bar of Night Mode's sheet on iPad, where the bar was measured instead.
            for _ in 0..<32 where !button.exists { dragPage(app, by: -visiblePage(app).height / 2) }
            scrollWhole(app, button)
            settle()
            let visible = visiblePage(app)
            XCTAssertTrue(button.exists && visible.contains(button.frame), "\(name): \(sign) isn't whole in \(visible): \(button.frame)", file: file, line: line)
            // Inside the shape only: its round ends show the row behind it, which would
            // measure as contrast with no sign to be seen.
            let sample = button.exists ? button.frame.insetBy(dx: button.frame.width / 4, dy: button.frame.height / 4) : .zero
            let measured = themePixels(app, in: sample).flatMap { MeasuredContrast.ratio(ofRGBA: $0.bytes) }
            NSLog("Measured %@: %@: %.2f:1", name, sign, measured ?? 0)
            XCTAssertGreaterThanOrEqual(measured ?? 0, 3, "\(name): \(sign)", file: file, line: line)
        }
    }

    /// Where the page can be seen: the list, whose edges cut its rows, below the title bar, which the
    /// list goes on behind. On iPad it ends above the window's edge, in a popover and in Night Mode's
    /// sheet, which isn't one. Measured from ``XCUIApplication/asHeld``: the app's own frame cut off the
    /// signs at the trailing end on an iPhone Duo open like a book.
    @MainActor
    private func visiblePage(_ app: XCUIApplication) -> CGRect {
        let list = app.collectionViews.firstMatch, bar = app.navigationBars.firstMatch
        guard list.exists else { return app.asHeld.frame }
        let page = list.frame.intersection(app.asHeld.frame)
        guard bar.exists, bar.frame.intersects(page), bar.frame.maxY < page.maxY else { return page }
        return CGRect(x: page.minX, y: bar.frame.maxY, width: page.width, height: page.maxY - bar.frame.maxY)
    }

    /// Scrolls in short, slow drags until an element is whole on the page. An element is hittable
    /// as soon as a part of it shows, and a measurement of its middle then reads what is behind the
    /// popover: 1.20:1 for Calibration's minus on the iPad Air 11-inch (iOS 27.2).
    @MainActor
    private func scrollWhole(_ app: XCUIApplication, _ element: XCUIElement) {
        for _ in 0..<8 where element.exists {
            let page = visiblePage(app)
            if element.frame.maxY > page.maxY { dragPage(app, by: -120) }
            else if element.frame.minY < page.minY { dragPage(app, by: 120) }
            else { return }
        }
    }

    /// Drags the page slowly and holds, so that it doesn't go on scrolling.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - distance: How far, in points: negative toward the page's end.
    @MainActor
    private func dragPage(_ app: XCUIApplication, by distance: CGFloat) {
        let page = visiblePage(app)
        let start = app.asHeld.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: page.midX, dy: page.midY - distance / 2))
        start.press(
            forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
            withVelocity: .slow, thenHoldForDuration: 0.3)
    }
}
