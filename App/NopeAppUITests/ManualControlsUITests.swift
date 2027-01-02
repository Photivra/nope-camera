import XCTest

/// UI tests for the manual controls (docs/design/manual-controls-1.3.md; issue #442): the
/// sliding row on the picture's lower edge, each control's dial, the hold that puts a control back on
/// Auto, the Manual Tools button and
/// sheet (docs/design/release-1.1-final.md, sections 2B and 16) with Set All Controls to Auto and
/// without an Interval section, and the row hidden while a series runs, with accessibility audits
/// at the default size, the largest text size, right to left, in night mode and sideways. The
/// `manual` scenario's wide lens has a variable aperture; its ultra wide has a fixed one. The
/// row's widths are tested in `ReadoutWidthUITests`.
extension NopeAppUITests {
    /// Manual controls on at launch.
    private static let manualControlsOn = ["-NopeSettings.showsManualControls", "YES"]

    /// Night mode on at launch.
    private static let manualNightMode = ["-NopeSettings.isNightModeOn", "YES"]

    /// The f-numbers of the simulated wide lens (`SimulatedCameraLaunch`), as the aperture's picker
    /// lists them.
    private static let wideStops = ["f/1.48", "f/1.8", "f/2.8", "f/4"]

    /// The readouts' VoiceOver names, in the row's order.
    private static let readoutNames = ["ISO", "Shutter", "Aperture", "Exposure Compensation", "Focus", "White Balance"]

    /// Keeps a screenshot with the test's results when the run sets
    /// `TEST_RUNNER_NOPE_KEEP_SCREENSHOTS`, to compare the screens with the design's figures.
    @MainActor
    private func keepScreenshot(_ name: String) {
        guard ProcessInfo.processInfo.environment["NOPE_KEEP_SCREENSHOTS"] != nil else { return }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Waits until an element is gone.
    @MainActor
    private func manualWaitForDisappearance(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// A readout of the row, by its VoiceOver name.
    @MainActor
    private func readout(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons[name].firstMatch
    }

    /// The six controls are one row in their order, each at least 44 points on both sides, with Manual
    /// Tools in place at its end. The exposure triangle shows on every device without sliding, and on an
    /// iPad every control does.
    @MainActor
    func testManualReadoutRow() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let more = manualToolsButton(app)
        XCTAssertTrue(more.appears(timeout: 20))
        XCTAssertEqual(more.label, "Manual Tools")
        let frames = Self.readoutNames.map { readout(app, $0).frame }
        let picture = app.otherElements["Viewfinder"].frame
        for (index, (name, frame)) in zip(Self.readoutNames, frames).enumerated() {
            XCTAssertEqual(frame.minY, more.frame.minY, accuracy: 1, "\(name) isn't in the row")
            XCTAssertGreaterThanOrEqual(frame.height, 44, name)
            XCTAssertGreaterThanOrEqual(frame.width, 44, name)
            if index > 0 {
                XCTAssertGreaterThanOrEqual(frame.minX, frames[index - 1].maxX + 7, "\(name) is too near the control before it")
            }
            if index < 3 || isPad {
                XCTAssertTrue(picture.contains(CGPoint(x: frame.midX, y: frame.midY)), "\(name) isn't on the picture")
                XCTAssertLessThan(frame.maxX, more.frame.minX, "\(name) isn't in sight at rest")
            }
        }
        XCTAssertGreaterThanOrEqual(more.frame.width, 44)
        XCTAssertTrue(picture.contains(CGPoint(x: more.frame.midX, y: more.frame.midY)))
        XCTAssertEqual(readout(app, "ISO").value as? String, "Auto, 100")
        keepScreenshot("manual-row")
        try audit(app)
    }

    /// The row of manual controls is the lowest thing over the picture, in Photo and Video, upright and
    /// held sideways, but for Photo's drive strip, which is under it (the maintainer's decisions of
    /// 2027-01-02). A UI test, because the order is the
    /// running app's layout, which holds no logic of its own.
    @MainActor
    func testTheManualRowIsTheLowestOverlay() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch("manual", extraArguments: Self.manualControlsOn + ["-NopeSimulatedVideo"])
        let more = manualToolsButton(app)
        XCTAssertTrue(more.appears(timeout: 20))
        let picture = app.otherElements["Viewfinder"].firstMatch
        /// An element's frame where it is on the picture, or `nil`.
        func frameOnPicture(_ identifier: String) -> CGRect? {
            let element = app.descendants(matching: .any)[identifier].firstMatch
            guard element.exists, picture.frame.contains(CGPoint(x: element.frame.midX, y: element.frame.midY)) else { return nil }
            return element.frame
        }
        // Photo: the drive strip, where it is on the picture and not in a row of its own under it.
        if app.buttons["Take Photo"].frame.minX >= picture.frame.maxX - 0.5, let strip = frameOnPicture("driveStrip") {
            XCTAssertGreaterThanOrEqual(strip.minY, more.frame.maxY - 0.5, "the drive strip is above the manual controls")
        }
        // An open dial is right above its row, with the drive strip under the row.
        let dial = app.descendants(matching: .any)["controlDial"].firstMatch
        readout(app, "ISO").tap()
        XCTAssertTrue(dial.appears(timeout: 5))
        settle()
        XCTAssertEqual(dial.frame.maxY, more.frame.minY, accuracy: 9, "something is between the dial and its row")
        readout(app, "ISO").tap()
        XCTAssertTrue(dial.waitForNonExistence(timeout: 5))
        app.buttons["cameraModeButton"].tap()
        XCTAssertTrue(app.buttons["Record"].appears(timeout: 10))
        settle()
        for identifier in ["soundMeter", "videoFormatLine"] {
            guard let frame = frameOnPicture(identifier) else { continue }
            XCTAssertLessThanOrEqual(frame.maxY, more.frame.minY + 0.5, "\(identifier) is under the manual controls")
        }
        keepScreenshot("manual-row-lowest-video")
        // An iPad's window turns for real, and the iPhone Duo Simulator doesn't pass the turn to the app.
        guard !isPad, !isIPhoneDuoSimulator else { return }
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            XCUIDevice.shared.orientation = orientation
            settle()
            // The camera screen stays upright: the format status is at the top as held, so the lower
            // edge as held is the picture's other side.
            let status = try XCTUnwrap(frameOnPicture("videoFormatStatus"), "no format status, \(orientation.rawValue)")
            let topIsLeft = status.midX < picture.frame.midX
            for identifier in ["soundMeter", "videoFormatLine"] {
                let frame = try XCTUnwrap(frameOnPicture(identifier), "no \(identifier), \(orientation.rawValue)")
                if topIsLeft {
                    XCTAssertLessThanOrEqual(frame.maxX, more.frame.minX + 0.5, "\(identifier), \(orientation.rawValue)")
                } else {
                    XCTAssertGreaterThanOrEqual(frame.minX, more.frame.maxX - 0.5, "\(identifier), \(orientation.rawValue)")
                }
            }
            keepScreenshot("manual-row-lowest-video-\(orientation.rawValue)")
            readout(app, "ISO").tap()
            XCTAssertTrue(dial.appears(timeout: 5), "\(orientation.rawValue)")
            settle()
            let gap = topIsLeft ? more.frame.minX - dial.frame.maxX : dial.frame.minX - more.frame.maxX
            XCTAssertEqual(gap, 0, accuracy: 9, "something is between the dial and its row, \(orientation.rawValue)")
            readout(app, "ISO").tap()
            XCTAssertTrue(dial.waitForNonExistence(timeout: 5), "\(orientation.rawValue)")
        }
    }

    /// Opening a control that is out of sight slides the row to it, and Manual Tools stays where it is.
    /// On an iPad and an open iPhone Duo every control is in sight, and nothing slides.
    /// A UI test, because the row slides only in the running app; which control is in sight is
    /// unit-tested (`ManualControlsTests`).
    @MainActor
    func testTheRowSlidesToAnOpenedControl() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let more = manualToolsButton(app)
        XCTAssertTrue(more.appears(timeout: 20))
        let place = more.frame
        let whiteBalance = readout(app, "White Balance")
        let atRest = whiteBalance.frame
        let holdsAll = isPad || app.isOnTheOpenDuoLikeABook
        XCTAssertEqual(atRest.maxX < place.minX, holdsAll, "White Balance is in sight only on an iPad and an open iPhone Duo: \(atRest)")
        app.scrollViews.containing(.button, identifier: "ISO").firstMatch.swipeLeft()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { whiteBalance.frame.maxX < place.minX }, "the row didn't slide")
        XCTAssertEqual(more.frame, place, "Manual Tools moved")
        keepScreenshot("manual-row-slid")
        try audit(app)
        whiteBalance.tap()
        XCTAssertTrue(app.buttons["Presets"].appears(timeout: 5))
        XCTAssertLessThanOrEqual(whiteBalance.frame.maxX, place.minX)
        XCTAssertGreaterThanOrEqual(whiteBalance.frame.minX, app.windows.firstMatch.frame.minX)
        // By its middle: the ring around an open control is part of its frame.
        if holdsAll { XCTAssertEqual(whiteBalance.frame.midX, atRest.midX, accuracy: 1, "the row slid though it holds every control") }
        XCTAssertEqual(more.frame, place, "Manual Tools moved")
    }

    /// A swipe that starts on a control set by hand slides the row, opens nothing and leaves the control
    /// set by hand, though a hold there would put it on Auto. On an iPad and an open iPhone Duo nothing slides.
    @MainActor
    func testASwipeFromAControlSetByHandSlidesTheRowAndKeepsIt() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let shutter = readout(app, "Shutter")
        XCTAssertTrue(shutter.appears(timeout: 20))
        shutter.tap()
        app.buttons["Increase"].tap()
        XCTAssertTrue((shutter.value as? String)?.hasPrefix("Manual") ?? false)
        shutter.tap()
        XCTAssertTrue(manualWaitForDisappearance(app.buttons["Increase"]))
        let before = shutter.frame
        let start = shutter.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // Slower than the hold takes, so that a hold not ended by the slide would show.
        start.press(
            forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -120, dy: 0)), withVelocity: 100, thenHoldForDuration: 0.6)
        if isPad || app.isOnTheOpenDuoLikeABook {
            XCTAssertEqual(shutter.frame.minX, before.minX, accuracy: 1, "the row slid though it holds every control")
        } else {
            XCTAssertLessThan(shutter.frame.minX, before.minX - 60, "the row didn't slide")
        }
        XCTAssertTrue((shutter.value as? String)?.hasPrefix("Manual") ?? false, "the swipe put the shutter on Auto")
        XCTAssertFalse(app.buttons["Increase"].exists, "the swipe opened the dial")
    }

    /// Touching and holding a control set by hand puts it back on Auto and opens nothing; on Auto the
    /// hold does nothing but what a press does. A UI test, because the gesture needs the running app.
    @MainActor
    func testHoldingAControlPutsItBackOnAuto() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let iso = readout(app, "ISO")
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        app.buttons["Increase"].tap()
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Manual") ?? false)
        iso.tap()
        XCTAssertTrue(manualWaitForDisappearance(app.buttons["Increase"]))
        iso.press(forDuration: 1)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { (iso.value as? String)?.hasPrefix("Auto") ?? false }, "ISO isn't on Auto")
        XCTAssertFalse(app.buttons["Increase"].exists, "the hold opened the dial")
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5), "the next press didn't open the dial")
    }

    /// Each control opens its dial above the row and gets a ring; pressing it again closes the
    /// dial. The dial is one line of 44-point targets; White Balance has a second. Every dial has Decrease, Increase and Auto, white balance adds Tint and Presets, and
    /// a step switches the control to Manual.
    @MainActor
    func testManualDialForEachControl() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        XCTAssertTrue(readout(app, "ISO").appears(timeout: 20))
        for name in ["ISO", "Shutter", "Aperture", "Focus", "White Balance"] {
            let button = readout(app, name)
            button.tap()
            XCTAssertTrue(button.isSelected, "\(name) isn't shown as open")
            XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5), name)
            XCTAssertTrue(app.buttons["Decrease"].exists, name)
            let picker = app.segmentedControls.firstMatch
            if name == "Aperture", picker.exists {
                // Few f-numbers: a picker with all of them, instead of the slider with the lens's range.
                XCTAssertEqual(picker.buttons.allElementsBoundByIndex.map(\.label), Self.wideStops, "the picker's f-numbers")
            } else {
                XCTAssertTrue(element(app, containing: "This lens:").exists, name)
            }
            XCTAssertLessThan(app.buttons["Increase"].frame.maxY, button.frame.minY, "\(name)'s dial isn't above the row")
            if name == "White Balance" {
                XCTAssertTrue(app.buttons["Presets"].exists)
                XCTAssertTrue(app.sliders["Tint"].exists)
            }
            // Less a rounding error: 43.99999999999994 on the closed iPhone Duo.
            for target in ["Auto", "Decrease", "Increase"] {
                XCTAssertGreaterThanOrEqual(app.buttons[target].firstMatch.frame.height, 44 - 0.01, "\(name): \(target)")
                XCTAssertGreaterThanOrEqual(app.buttons[target].firstMatch.frame.width, 44 - 0.01, "\(name): \(target)")
            }
            keepScreenshot("manual-\(name)")
            if name == "Aperture" {
                try auditApertureDial(app)
            } else {
                try audit(app)
            }
            button.tap()
            XCTAssertTrue(manualWaitForDisappearance(app.buttons["Increase"]), "\(name)'s dial didn't close")
        }
        // A step sets the control manually; Auto hands it back.
        let iso = readout(app, "ISO")
        // White Balance, at the row's other end, slid ISO away where the row is wider than its card.
        if iso.frame.minX < app.windows.firstMatch.frame.minX {
            app.scrollViews.containing(.button, identifier: "ISO").firstMatch.swipeRight()
        }
        iso.tap()
        app.buttons["Increase"].tap()
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Manual") ?? false)
        keepScreenshot("manual-iso-manual")
        app.buttons["Auto"].firstMatch.tap()
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Auto") ?? false)
    }

    /// Audits the open aperture dial. The audit reports the f-numbers of the aperture's segmented
    /// picker ("f/1.48") as labels that aren't human-readable; they are the f-numbers as the
    /// lens and every camera write them, and VoiceOver reads them as such. That finding is left
    /// out and listed for review; every other check runs, by the rules of the other dials' audits
    /// (``audit(_:afterScrolling:checksDynamicType:checksContrast:measuredTexts:alsoIgnoring:file:line:)``).
    /// Before, this audit had only the f-number rule: on iPad every dial's audit reports
    /// contrast findings that name no element, which the shared rules set aside and this one
    /// didn't (docs/TESTING.md, "UI test repairs from the 1.1.0 Mac proof").
    @MainActor
    private func auditApertureDial(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        try audit(
            app,
            alsoIgnoring: { issue in
                issue.auditType == .sufficientElementDescription && (issue.currentElement?.label.hasPrefix("f/") ?? false)
            }, file: file, line: line)
    }

    /// Measure shows what to do with a gray card; Cancel leaves the white balance on Auto, and Set
    /// holds the simulated measurement, 4,300 K with a tint of 12, and says so (issue #418). A UI
    /// test, because the dial's buttons and their audit need the running app; the rules and words
    /// are unit-tested (`WhiteBalanceMeasurementTests`, `WhiteBalanceMeasureTests`).
    @MainActor
    func testWhiteBalanceIsMeasuredFromAGrayCard() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let whiteBalance = readout(app, "White Balance")
        XCTAssertTrue(whiteBalance.appears(timeout: 20))
        whiteBalance.tap()
        let measure = app.buttons["whiteBalanceMeasure"]
        XCTAssertTrue(measure.appears(timeout: 5))
        XCTAssertEqual(measure.label, "Measure White Balance")
        measure.tap()
        let cancel = app.buttons["whiteBalanceMeasureCancel"], set = app.buttons["whiteBalanceMeasureSet"]
        XCTAssertTrue(set.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Fill the box with a gray card").exists)
        keepScreenshot("manual-white-balance-measure")
        try audit(app)
        cancel.tap()
        XCTAssertTrue(manualWaitForDisappearance(set), "Cancel didn't close the measurement")
        XCTAssertTrue((whiteBalance.value as? String)?.hasPrefix("Auto") ?? false)

        measure.tap()
        XCTAssertTrue(set.appears(timeout: 5))
        set.tap()
        XCTAssertTrue(manualWaitForDisappearance(set), "Set didn't end the measurement")
        XCTAssertEqual(app.staticTexts["whiteBalanceMeasureLine"].label, "Measured")
        XCTAssertEqual(whiteBalance.value as? String, "Measured, 4,300 K")
        keepScreenshot("manual-white-balance-measured")
        try audit(app, alsoIgnoring: { self.isApprovedTintContrastFinding($0, in: app) })
    }

    /// A lens with a fixed aperture shows it in its place with a lock. It isn't a button and has no dial,
    /// and a dial that was open closes with the change of lens.
    @MainActor
    func testManualFixedAperture() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let ultraWide = app.buttons["Ultra Wide"]
        XCTAssertTrue(ultraWide.appears(timeout: 20))
        let place = readout(app, "Aperture").frame
        readout(app, "Aperture").tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        ultraWide.tap()
        let fixed = app.staticTexts["Aperture"].firstMatch
        XCTAssertTrue(fixed.appears(timeout: 5))
        XCTAssertTrue(manualWaitForDisappearance(app.buttons["Increase"]), "the aperture's dial stayed open")
        XCTAssertFalse(readout(app, "Aperture").exists, "the fixed aperture is a button")
        XCTAssertEqual(fixed.value as? String, "f/2.2, fixed on this lens")
        XCTAssertEqual(fixed.frame.minX, place.minX, accuracy: 1, "the aperture moved")
        XCTAssertEqual(fixed.frame.width, place.width, accuracy: 1, "the aperture changed its width")
        fixed.tap()
        XCTAssertFalse(app.buttons["Increase"].exists)
        keepScreenshot("manual-aperture-fixed")
        try audit(app)
    }

    /// Audits Manual Tools while Set All Controls to Auto may be disabled: the full audit
    /// (``audit(_:afterScrolling:checksDynamicType:checksContrast:measuredTexts:file:line:)``),
    /// which sets a disabled control's contrast finding aside at 3:1 or more, measured
    /// (docs/TESTING.md, "Contrast findings set aside"), without Dynamic Type, as
    /// ``auditManualTools(_:)`` skips it for the form's rows.
    @MainActor
    private func auditManualToolsWithItsDisabledRow(_ app: XCUIApplication) throws {
        try audit(app, checksDynamicType: false)
    }

    /// One tap on the row's last button opens Manual Tools, on iPhone and iPad, and closes an
    /// open dial; no menu is left in the row (design 2B). Set All Controls to Auto is the sheet's
    /// first row, above Exposure Mode, and Done is in the top bar.
    @MainActor
    func testManualToolsOpensInOneTap() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let iso = readout(app, "ISO")
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        let button = manualToolsButton(app)
        XCTAssertEqual(button.label, "Manual Tools")
        button.tap()
        let bar = app.navigationBars["Manual Tools"]
        XCTAssertTrue(bar.appears(timeout: 10), "one tap didn't open Manual Tools")
        XCTAssertFalse(app.buttons["Pro Tools"].exists, "a menu is left in the row")
        XCTAssertTrue(bar.buttons["Done"].exists, "Done isn't in the top bar")
        let setAllAuto = app.buttons["manualTools.setAllAuto"]
        XCTAssertTrue(setAllAuto.appears(timeout: 5))
        XCTAssertEqual(setAllAuto.label, "Set All Controls to Auto")
        let exposureMode = app.descendants(matching: .any)["manualTools.exposureMode"].firstMatch
        XCTAssertTrue(exposureMode.exists)
        XCTAssertLessThan(setAllAuto.frame.maxY, exposureMode.frame.minY, "Set All Controls to Auto isn't first")
        keepScreenshot("manual-tools-set-all-auto")
        try auditManualToolsWithItsDisabledRow(app)
        closeManualTools(app)
        XCTAssertFalse(app.buttons["Increase"].exists, "the dial stayed open")
    }

    /// Set All Controls to Auto returns every control to Auto and turns a lock off, then Manual
    /// Tools closes, so the controls show Auto (decision 116). While every control is on Auto it is
    /// disabled, with its shorter footer.
    @MainActor
    func testSetAllControlsToAuto() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        XCTAssertTrue(readout(app, "ISO").appears(timeout: 20))
        // Nothing to set yet: disabled, with the shorter footer.
        openManualTools(app)
        let setAllAuto = app.buttons["manualTools.setAllAuto"]
        XCTAssertTrue(setAllAuto.appears(timeout: 5))
        XCTAssertFalse(setAllAuto.isEnabled, "enabled with every control on Auto")
        XCTAssertTrue(element(app, containing: "Every manual control is on Auto.").exists)
        try auditManualToolsWithItsDisabledRow(app)
        // A lock on, then a manual ISO.
        let focusLock = app.switches["manualTools.focusLock"]
        XCTAssertTrue(focusLock.exists)
        // In an iPad run (build 50869889390, ui-tests-ipad 2/7) the tap landed on the switch with
        // the panel still, and the runner lost it: the recording shows no change after it. As
        // with the Metering menu (issue #306), a tap that changed nothing in three seconds is
        // made once more; a switch that doesn't turn on after two taps still fails.
        _ = waitForStillLayout(app, timeout: .seconds(5))
        let locked = NSPredicate(format: "value == %@", "1")
        for _ in 0..<2 where focusLock.value as? String != "1" {
            focusLock.switches.firstMatch.tap()
            _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: locked, object: focusLock)], timeout: 3)
        }
        XCTAssertEqual(focusLock.value as? String, "1", "the focus lock didn't turn on")
        closeManualTools(app)
        let iso = readout(app, "ISO")
        iso.tap()
        app.buttons["Increase"].tap()
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Manual") ?? false)
        iso.tap()
        openManualTools(app)
        XCTAssertTrue(setAllAuto.isEnabled)
        XCTAssertTrue(element(app, containing: "both locks turn off").exists, "no footer naming what it does")
        setAllAuto.tap()
        XCTAssertTrue(app.navigationBars["Manual Tools"].waitForNonExistence(timeout: 10), "Manual Tools stayed open")
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { (iso.value as? String)?.hasPrefix("Auto") ?? false }, "ISO isn't on Auto")
        openManualTools(app)
        XCTAssertEqual(app.switches["manualTools.focusLock"].value as? String, "0", "the lock stayed on")
        XCTAssertFalse(app.buttons["manualTools.setAllAuto"].isEnabled)
        closeManualTools(app)
    }

    /// Manual Tools at the largest text size and in Night Mode, with its first group.
    @MainActor
    func testManualToolsLargestTextSizeAndNightMode() throws {
        let large = launch("manual", extraArguments: Self.manualControlsOn + Self.largestTextSize)
        openManualTools(large)
        XCTAssertTrue(large.buttons["manualTools.setAllAuto"].appears(timeout: 5))
        try auditManualToolsWithItsDisabledRow(large)
        let night = launch("manual", extraArguments: Self.manualControlsOn + Self.manualNightMode)
        openManualTools(night)
        XCTAssertTrue(night.buttons["manualTools.setAllAuto"].appears(timeout: 5))
        keepScreenshot("manual-tools-night")
        try auditManualToolsWithItsDisabledRow(night)
    }

    /// Manual Tools keeps exposure mode, metering, the locks and the live aids, and has nothing that
    /// starts or sets up an interval series (docs/design/SETTINGS-PLAN.md, decision 8) or a
    /// bracket (docs/design/BRACKETING.md, decision 1; `testManualToolsHasNoBracketing`).
    @MainActor
    func testManualToolsHasNoIntervalSection() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        openManualTools(app)
        XCTAssertTrue(element(app, containing: "Exposure Mode").appears(timeout: 20))
        XCTAssertFalse(app.switches["Bracketing"].exists)
        XCTAssertTrue(element(app, containing: "Metering").exists)
        keepScreenshot("manual-tools")
        // A live aid's switch reads its name, then its explanation.
        let peaking = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Focus Peaking")).firstMatch
        var swipes = 0
        while !peaking.exists && swipes < 6 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(peaking.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Live Aids")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Interval Shooting"].exists)
        XCTAssertFalse(app.buttons["Start"].exists)
        // Nothing in the form names an interval (the camera's drive strip under the cover does).
        let form = app.collectionViews.firstMatch
        XCTAssertTrue(form.exists)
        XCTAssertFalse(form.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Interval")).firstMatch.exists)
        try audit(app, afterScrolling: true, checksDynamicType: false)
    }

    /// While a series runs the readouts and any open dial give the picture to the mode's card,
    /// and they come back when it ends.
    @MainActor
    func testManualReadoutsHideWhileASeriesRuns() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let iso = readout(app, "ISO")
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        app.buttons["Interval"].firstMatch.tap()
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        XCTAssertFalse(iso.exists, "the readouts stay while the series runs")
        XCTAssertFalse(app.buttons["Increase"].exists, "the dial stays while the series runs")
        XCTAssertFalse(app.buttons["manualRowManualTools"].exists)
        keepScreenshot("manual-series-running")
        // The screen dims during the series; the first tap brightens it.
        let brighten = app.buttons["Brighten Screen"]
        if brighten.exists { brighten.tap() }
        app.buttons["Stop"].firstMatch.tap()
        XCTAssertTrue(readout(app, "ISO").appears(timeout: 10), "the readouts didn't come back")
    }

    /// Night mode: the row and the open dial in red on black.
    @MainActor
    func testManualControlsNightMode() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn + Self.manualNightMode)
        let iso = readout(app, "ISO")
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        app.buttons["Increase"].tap()
        keepScreenshot("manual-night")
        try audit(app)
        readout(app, "White Balance").tap()
        XCTAssertTrue(app.buttons["Presets"].appears(timeout: 5))
        try audit(app)
    }

    /// Right to left: the row runs from the trailing edge and the dial mirrors.
    @MainActor
    func testManualControlsDialRightToLeft() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn + Self.rightToLeft)
        let iso = readout(app, "ISO")
        XCTAssertTrue(iso.appears(timeout: 20))
        XCTAssertGreaterThan(iso.frame.minX, readout(app, "Shutter").frame.minX, "the row isn't mirrored")
        XCTAssertGreaterThan(iso.frame.minX, manualToolsButton(app).frame.minX, "Manual Tools isn't at the row's end")
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        keepScreenshot("manual-rtl")
        try audit(app)
    }

    /// At the largest text size the list replaces the row, with a switch and a stepper per
    /// control, and a full-width Manual Tools row with its name in the tile's place.
    @MainActor
    func testManualReadoutListAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.manualControlsOn + Self.largestTextSize)
        let more = manualToolsButton(app)
        XCTAssertTrue(more.appears(timeout: 20))
        XCTAssertTrue(more.staticTexts["Manual Tools"].exists || more.label == "Manual Tools")
        XCTAssertGreaterThan(more.frame.width, app.windows.firstMatch.frame.width / 2, "the row isn't full width")
        XCTAssertTrue(app.steppers.firstMatch.exists || app.buttons["ISO"].exists)
        XCTAssertTrue(element(app, containing: "White Balance").exists)
        keepScreenshot("manual-largest")
        try auditScrollingScreen(app)
    }

    /// Sideways on an iPhone the row and the dial turn upright as one block on the picture's
    /// lower edge.
    @MainActor
    func testManualControlsSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real; testManualReadoutRow covers it.") }
        let app = launch("manual", extraArguments: Self.manualControlsOn)
        let iso = readout(app, "ISO")
        XCTAssertTrue(iso.appears(timeout: 20))
        try turnSideways(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        // Turned a quarter, the row runs down the screen, one readout above the next.
        let shutter = readout(app, "Shutter").frame
        XCTAssertEqual(shutter.midX, iso.frame.midX, accuracy: 2, "the row didn't turn as one block")
        iso.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        keepScreenshot("manual-sideways")
        // Text drawn a quarter turn is measured unturned by the audit (see isTurnedTextFinding in
        // NopeAppUITests.swift); those findings are skipped here.
        try app.performCompleteAccessibilityAudit { issue in
            guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
            guard let element = issue.currentElement else { return false }
            guard issue.auditType == .contrast else { return false }
            return element.frame.height > element.frame.width
        }
    }
}
