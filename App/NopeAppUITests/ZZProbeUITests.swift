import XCTest

extension NopeAppUITests {
    @MainActor
    func dump(_ name: String, _ text: String) {
        let a = XCTAttachment(string: text)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        let dir = "/private/tmp/claude-501/s/578809717110/scratchpad/probe"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let os = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        try? text.write(toFile: "\(dir)/\(name)-\(os)-\(isPad ? "pad" : "phone").txt", atomically: true, encoding: .utf8)
    }

    @MainActor
    func testZZProbeStatusBar() throws {
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        dump("statusbar-shown", sb.debugDescription)
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
        settle()
        sleep(2)
        dump("statusbar-hidden", sb.debugDescription)
        let bar = sb.statusBars.firstMatch
        dump("statusbar-hidden-props", "exists \(bar.exists) hittable \(bar.exists ? bar.isHittable : false) frame \(bar.exists ? bar.frame : .zero)")
    }

    @MainActor
    func testZZProbeHint() throws {
        let app = launch("dimLight")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        sleep(4)
        dump("hint", app.debugDescription)
    }

    @MainActor
    func testZZProbeLiveActivity() throws {
        let app = launch("photosDenied", extraArguments: Self.largestTextSize)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        openSettings(app)
        let liveActivitySwitch = app.switches.matching(NSPredicate(format: "label == %@", "Live Activity")).firstMatch
            .switches.firstMatch
        scrollSettings(app, to: liveActivitySwitch)
        dump("liveactivity", app.debugDescription)
    }

    @MainActor
    func testZZProbeShare() throws {
        let app = launch(
            "manual",
            extraArguments: Self.shareNothingKept + Self.whenSharing("withoutOptionalDetails") + Self.simulatedShare("fails"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let failed = shareElement(app, "share.failed")
        XCTAssertTrue(failed.appears(timeout: 15))
        dump("share", app.debugDescription)
    }

    @MainActor
    func testZZProbePresets() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Presets")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        savePreset(app, named: "Astro")
        tapListButton(app, "Save Current Settings")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        field.tap()
        field.typeText("Astro")
        sleep(1)
        dump("presets", app.debugDescription)
    }

    @MainActor
    func testZZProbeAToZ() throws {
        let app = launchHelp("a-z", title: "A to Z")
        settle()
        dump("atoz", app.debugDescription)
        var found: [String] = []
        try app.performAccessibilityAudit(for: [.contrast]) { issue in
            if let e = issue.element { found.append("\(issue.compactDescription): label=\(e.label) id=\(e.identifier) type=\(e.elementType.rawValue) frame=\(e.frame)") }
            return true
        }
        dump("atoz-audit", found.joined(separator: "\n"))
    }

    @MainActor
    func testZZProbeHintDark() throws {
        useAppearance(.dark)
        var misses = 0
        for round in 1...5 {
            let app = launch("dimLight")
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            let hint = element(app, containing: Self.steadyHint)
            if !hint.appears(timeout: 10) {
                misses += 1
                dump("hint-miss-\(round)", app.debugDescription)
                attachQuickScreenshot("miss \(round)")
            }
            app.terminate()
        }
        dump("hint-misses", "\(misses)")
    }

    @MainActor
    func testZZProbeNightBar() throws {
        let app = launchOnSettingsPage(
            "manual", page: "settings.formats", title: "Formats", extraArguments: Self.nightModeOn + Self.manualControlsOnForShots)
        settle()
        dump("nightbar-formats", app.debugDescription)
        attachQuickScreenshot("night formats launched")
        var taps: [String] = []
        for (dx, dy) in [(-21.0, 0.0), (21.0, 0.0), (0.0, -21.0), (0.0, 21.0), (-21.0, -21.0), (21.0, 21.0), (-24.0, 0.0), (24.0, 0.0), (0, -24.0), (0, 24.0)] {
            let help = app.buttons["help.button.settings.formats"]
            let f = help.frame
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX + dx, dy: f.midY + dy)).tap()
            let opened = app.navigationBars["Shoot RAW"].waitForExistence(timeout: 3)
            taps.append("frame \(f) tap \(dx),\(dy): opened \(opened)")
            if opened {
                if taps.count == 1 { dump("nightbar-topic", app.debugDescription) }
                let bar = app.navigationBars["Shoot RAW"]
                let done = bar.buttons.allElementsBoundByIndex.last!
                done.tap()
                _ = app.navigationBars["Shoot RAW"].waitForNonExistence(timeout: 5)
            }
            if !app.navigationBars["Formats"].exists { taps.append("left Formats"); break }
        }
        dump("nightbar-taps", taps.joined(separator: "\n"))
        guard app.navigationBars["Formats"].exists else { return }
        app.navigationBars["Formats"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10))
        settingsElement(app, "settings.formats").tap()
        XCTAssertTrue(app.navigationBars["Formats"].appears(timeout: 10))
        settle()
        attachQuickScreenshot("night formats tapped")
        app.navigationBars["Formats"].buttons["BackButton"].tap()
        app.navigationBars["Settings"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        settle()
        attachQuickScreenshot("night camera after settings")
        openManualTools(app)
        settle()
        attachQuickScreenshot("night manual tools")
        dump("nightbar-manualtools", app.debugDescription)
    }

    @MainActor
    func testZZProbeLockScreenCopy() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launchWithHandOff("tooLarge", extraArguments: Self.largestTextSize)
        changeASetting(app)
        XCUIDevice.shared.orientation = .landscapeLeft
        settle()
        sleep(2)
        attachQuickScreenshot("lockscreen landscape")
        dump("lockscreen-landscape", app.debugDescription)
    }

    @MainActor
    func testZZProbePhotoHelp() throws {
        let app = launch("manual", extraArguments: Self.detailsKept)
        openPhotoDetails(app)
        let help = helpControl(app, "button", "sheet.photoDetails")
        XCTAssertTrue(help.appears(timeout: 5))
        help.tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].waitForExistence(timeout: 5))
        settle()
        attachQuickScreenshot("photo help open")
        dump("photohelp-open", app.debugDescription)
        let bars = app.navigationBars.matching(identifier: "What's in This Photo")
        let done = bars.allElementsBoundByIndex.map { $0.buttons["Done"] }.filter(\.exists).max { $0.frame.minY < $1.frame.minY }!
        done.tap()
        sleep(3)
        attachQuickScreenshot("photo help after done")
        dump("photohelp-after", app.debugDescription)
    }
}
