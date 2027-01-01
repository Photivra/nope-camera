import XCTest

/// Pictures of the app's common screens and states, one test each, for looking through a version on every
/// kind of device. Not part of the app's tests: it lives only on a throwaway branch and is never merged.
extension NopeAppUITests {
    /// A picture for the simulated viewfinder: upright or held sideways, for photos (4:3) or video (16:9).
    private func still(_ name: String) -> [String] {
        guard let folder = ProcessInfo.processInfo.environment["NOPE_GRAB_STILLS"], !folder.isEmpty else { return [] }
        return ["-NopeSimulatedViewfinderImage", folder + "/" + name + ".jpg"]
    }
    private var grabStill: [String] { still("photo") }
    /// iPad and an open iPhone Duo turn the whole interface; an iPhone turns only its controls.
    @MainActor
    private var turnsWholeInterface: Bool { isPad || ProcessInfo.processInfo.environment["NOPE_GRAB_OPEN"] == "1" }

    @MainActor
    private func open(_ scenario: String, _ arguments: [String] = [], still: Bool = true) -> XCUIApplication {
        continueAfterFailure = true
        let idle = arguments.contains("-NopeSimulatedIdlePauseSeconds") ? [] : ["-NopeSimulatedIdlePauseSeconds", "900"]
        return launch(scenario, extraArguments: arguments + idle + (still ? grabStill : []))
    }

    @MainActor
    private func openVideo(_ arguments: [String] = [], picture: String? = "video") -> XCUIApplication {
        let app = open("manual", ["-NopeSimulatedVideo"] + arguments + (picture.map { still($0) } ?? []), still: false)
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 30))
        mode.tap()
        XCTAssertTrue(app.buttons["Record"].appears(timeout: 15))
        return app
    }

    /// Keeps the picture of the display that shows the app.
    @MainActor
    private func grab(_ id: String, _ app: XCUIApplication) {
        settle()
        let window = app.windows.firstMatch.frame.size
        let screens = XCUIScreen.screens
        NSLog("Grab %@: window %@, displays %d", id, "\(window)", screens.count)
        for (index, screen) in screens.enumerated() {
            let shot = screen.screenshot()
            let own = shot.image.size
            if screens.count > 1 {
                let same = abs(own.width - window.width) < 2 && abs(own.height - window.height) < 2
                let turned = abs(own.width - window.height) < 2 && abs(own.height - window.width) < 2
                if !same && !turned { continue }
            }
            // Drawn again, so that the picture is upright whatever its orientation tag says.
            let format = UIGraphicsImageRendererFormat()
            format.scale = shot.image.scale
            let image = UIGraphicsImageRenderer(size: own, format: format).image { _ in shot.image.draw(at: .zero) }
            guard let data = image.pngData() else { continue }
            let picture = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            picture.name = "grab.\(id).\(index).png"
            picture.lifetime = .keepAlways
            add(picture)
        }
    }

    @MainActor
    private func word(_ app: XCUIApplication, _ name: String) {
        let element = bracketWord(app, name)
        XCTAssertTrue(element.appears(timeout: 20), name)
        element.tap()
    }

    /// Used only by scripts/extra, on a build of another branch.
    @MainActor
    func grabLook(_ id: String, _ arguments: [String], video: Bool = false) {
        if video { grab(id, openVideo(arguments)) } else {
            let app = open("aids", arguments); waitForTheShutter(app); grab(id, app)
        }
    }

    @MainActor
    private func grabPage(_ id: String, _ page: String, _ title: String, _ arguments: [String] = [], row: String? = nil) {
        continueAfterFailure = true
        // On iPad from the gear button, where its panel belongs; a page opened at launch has no button to sit at.
        let rows = ["settings": nil, "settings.details": "Details in Each File", "settings.pictureStyles": "LUTs",
                    "settings.honesty": "Honesty", "settings.presets": "Presets"] as [String: String?]
        if isPad, let rowTitle = rows[page] {
            let app = open("manual", arguments); waitForTheShutter(app); openSettings(app)
            if let rowTitle { self.open(app, row: rowTitle); XCTAssertTrue(app.navigationBars[title].appears(timeout: 10), title) }
            grab(id, app)
            return
        }
        let app = launchOnSettingsPage("manual", page: page, row: row, title: title, extraArguments: arguments + grabStill)
        grab(id, app)
    }

    // MARK: First start

    @MainActor func testGrab01Welcome() { let app = open("allow"); _ = app.buttons["Continue"].appears(timeout: 20); grab("01-first-start", app) }
    @MainActor func testGrab02GuideCard() {
        let app = open("allow", Self.guideCard); continuePastFirstRun(app)
        _ = guideCard(app).appears(timeout: 10); grab("02-quick-start-card", app)
        openGuideFromCard(app); grab("03-quick-start", app)
    }

    // MARK: Photo

    @MainActor func testGrab10Camera() { let app = open("aids"); waitForTheShutter(app); grab("10-photo", app) }
    @MainActor func testGrab11Sideways() throws {
        let app = open("aids", still(turnsWholeInterface ? "photo-wide" : "photo-sideways"), still: false); waitForTheShutter(app)
        if turnsWholeInterface { XCUIDevice.shared.orientation = .landscapeLeft; waitForStillLayout(app, timeout: .seconds(3)) } else { try turnSideways(app) }
        grab("11-photo-sideways", app)
    }
    @MainActor func testGrab12QuickMenu() { let app = open("aids"); waitForTheShutter(app); openQuickMenu(app); grab("12-quick-menu", app) }
    @MainActor func testGrab13FocusLock() {
        let app = open("aids", Self.assistiveTechnologyOn); waitForTheShutter(app)
        app.otherElements["Viewfinder"].tap(); _ = app.buttons["Lock Focus and Exposure"].appears(timeout: 5); grab("13-focus-square", app)
    }
    @MainActor func testGrab14Manual() {
        let app = open("manual", Self.manualControlsOnForShots); waitForTheShutter(app); grab("14-manual-controls", app)
        let shutter = app.buttons["Shutter"].firstMatch; XCTAssertTrue(shutter.appears(timeout: 10)); shutter.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5)); grab("15-manual-dial", app)
    }
    @MainActor func testGrab16Tools() { let app = open("manual", Self.manualControlsOnForShots); waitForTheShutter(app); openManualTools(app); grab("16-manual-tools", app) }
    @MainActor func testGrab17Overlays() {
        // Without the still: the histogram and readout measure the simulated picture.
        let app = open("manual", ["-NopeSettings.overlays.showsGrid", "YES", "-NopeSettings.overlays.showsLevel", "YES",
            "-NopeSettings.overlays.showsHistogram", "YES", "-NopeSettings.overlays.showsLiveReadout", "YES"], still: false)
        waitForTheShutter(app); grab("17-guides-and-histogram", app)
    }
    @MainActor func testGrab18Clean() {
        let app = open("aids"); waitForTheShutter(app); quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10)); grab("18-controls-hidden", app)
    }
    @MainActor func testGrab19Night() { let app = open("aids", Self.nightModeOn); waitForTheShutter(app); grab("19-night-mode", app) }
    @MainActor func testGrab20NoRAW() { let app = open("noRAW"); waitForTheShutter(app); grab("20-no-raw", app) }
    @MainActor func testGrab21Front() {
        let app = open("aids"); waitForTheShutter(app); app.buttons["Switch Camera"].firstMatch.tap(); waitForTheShutter(app); grab("21-front-camera", app)
    }
    @MainActor func testGrab22Largest() { let app = open("aids", Self.largestTextSize); _ = app.buttons["Take Photo"].appears(timeout: 30); grab("22-largest-text", app) }

    // MARK: Drive modes

    @MainActor func testGrab30Timer() {
        let app = open("manual"); waitForTheShutter(app)
        if XCUIScreen.screens.count > 1 { word(app, "Timer") } else { chooseDrive(app, "Timer: 10s") }
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 5)); grab("30-self-timer", app)
    }
    @MainActor func testGrab31Burst() {
        let app = open("burst"); waitForTheShutter(app); word(app, "Burst"); XCTAssertTrue(app.buttons["Start Burst"].appears(timeout: 5)); grab("31-burst", app)
        app.buttons["Start Burst"].tap(); XCTAssertTrue(app.buttons["Stop Burst"].appears(timeout: 5)); grab("32-burst-running", app)
    }
    @MainActor func testGrab33Bracket() {
        let app = open("manual"); waitForTheShutter(app); chooseBracket(app); grab("33-bracket", app); openBracketSettings(app); grab("34-bracket-settings", app)
    }
    @MainActor func testGrab35Interval() {
        let app = open("manual"); waitForTheShutter(app); word(app, "Interval"); XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5)); grab("35-interval", app)
        app.buttons["Take Photo"].tap(); let brighten = app.buttons["Brighten Screen"]; XCTAssertTrue(brighten.appears(timeout: 20)); brighten.tap()
        XCTAssertTrue(element(app, containing: "Next photo in").appears(timeout: 15)); grab("36-interval-running", app)
    }
    @MainActor func testGrab37Astro() { let app = open("astro"); waitForTheShutter(app); turnOnAstro(app); grab("37-astro", app) }

    // MARK: After the photo

    @MainActor func testGrab40Viewer() {
        let app = open("manual", Self.signingOn); waitForTheShutter(app); app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15)); grab("40-photo-saved", app)
        app.buttons["Last Photo"].tap(); XCTAssertTrue(app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 10)); grab("41-viewer", app)
        app.buttons["Photo Details"].tap(); XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 10)); grab("42-photo-details", app)
    }
    @MainActor func testGrab43Compare() { let app = open("allow"); allowCamera(app); takeComparisonShot(app); _ = waitForPictures(app); grab("43-compare", app) }
    @MainActor func testGrab44Meter() {
        let app = open("lightMeter", Self.manualControlsOnForShots); waitForTheShutter(app); openManualTools(app)
        let row = app.buttons["manualTools.lightMeter"]; XCTAssertTrue(row.appears(timeout: 10)); row.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].appears(timeout: 10)); app.buttons["lightMeterHold"].tap(); grab("44-light-meter", app)
    }

    // MARK: Video

    @MainActor func testGrab50Video() { grab("50-video", openVideo()) }
    @MainActor func testGrab51Recording() {
        let app = openVideo(); app.buttons["Record"].tap(); XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 10)); grab("51-recording", app)
        let pause = app.buttons["pauseRecording"]; XCTAssertTrue(pause.appears(timeout: 5)); pause.tap(); grab("52-recording-paused", app)
    }
    @MainActor func testGrab53Saving() {
        let app = openVideo(["-NopeSimulatedSlowSave"]); app.buttons["Record"].tap(); let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 10)); stop.tap(); XCTAssertTrue(stop.waitForNonExistence(timeout: 5)); grab("53-video-saving", app)
    }
    @MainActor func testGrab54VideoSideways() {
        let app = openVideo(picture: turnsWholeInterface ? "video-wide" : "video-sideways"); app.buttons["Record"].tap(); XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 10))
        XCUIDevice.shared.orientation = .landscapeLeft; waitForStillLayout(app, timeout: .seconds(3)); grab("54-recording-sideways", app)
    }
    @MainActor func testGrab55VideoManual() { grab("55-video-manual", openVideo(Self.manualControlsOnForShots)) }
    @MainActor func testGrab56VideoScopes() {
        grab("56-video-waveform", openVideo(["-NopeSettings.overlays.showsWaveform", "YES", "-NopeSettings.overlays.showsVectorscope", "YES"], picture: nil))
    }
    @MainActor func testGrab57VideoNight() {
        let app = openVideo(Self.nightModeOn); app.buttons["Record"].tap(); XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 10)); grab("57-recording-night", app)
    }
    @MainActor func testGrab58VideoDetails() {
        let app = openVideo(); app.buttons["Record"].tap(); let stop = app.buttons["Stop Recording"]; XCTAssertTrue(stop.appears(timeout: 10)); stop.tap()
        let last = app.buttons["Last Photo"]; XCTAssertTrue(last.appears(timeout: 15)); XCTAssertTrue(app.buttons["Record"].appears(timeout: 10)); settle(); last.tap()
        XCTAssertTrue(app.buttons["Video Details"].appears(timeout: 10)); app.buttons["Video Details"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Video"].appears(timeout: 10)); grab("58-video-details", app)
    }

    // MARK: Settings

    @MainActor func testGrab60Settings() { grabPage("60-settings", "settings", "Settings", ["-NopeSimulatedVideo"]) }
    @MainActor func testGrab61Format() { grabPage("61-photo-format", "settings.formats", "Format") }
    @MainActor func testGrab62VideoFormat() { grabPage("62-video-format", "settings.video.format", "Format", ["-NopeSimulatedVideo"]) }
    @MainActor func testGrab63Video() { grabPage("63-video-settings", "settings.video", "Video", ["-NopeSimulatedVideo"]) }
    @MainActor func testGrab64Details() { grabPage("64-details-in-each-file", "settings.details", "Details in Each File") }
    @MainActor func testGrab65LUTs() { grabPage("65-luts", "settings.pictureStyles", "LUTs", ["-NopeSimulatedPictureStyles", "Warm Film,Soft Green,Black and White"]) }
    @MainActor func testGrab66Honesty() { grabPage("66-honesty", "settings.honesty", "Honesty") }
    @MainActor func testGrab67Presets() { grabPage("67-presets", "settings.presets", "Presets") }
    @MainActor func testGrab68Night() { grabPage("68-settings-night-mode", "settings", "Settings", Self.nightModeOn) }
    @MainActor func testGrab69Appearance() { let app = open("aids"); waitForTheShutter(app); openAppearance(app); grab("69-appearance", app) }

    // MARK: Themes

    @MainActor func testGrab70White() { let app = open("aids", Self.theme("white")); waitForTheShutter(app); grab("70-theme-white", app) }
    @MainActor func testGrab71Pink() { let app = open("aids", Self.theme("hotPink")); waitForTheShutter(app); grab("71-theme-pink", app) }
    @MainActor func testGrab72DarkBlue() { let app = open("aids", Self.theme("darkBlue")); waitForTheShutter(app); grab("72-theme-dark-blue", app) }

    // MARK: Messages

    @MainActor func testGrab80Denied() { let app = open("denied"); _ = app.buttons["Settings"].appears(timeout: 15); grab("80-camera-not-allowed", app) }
    @MainActor func testGrab81InUse() { let app = open("interrupted"); XCTAssertTrue(element(app, containing: "in use by another app").appears(timeout: 15)); grab("81-camera-in-use", app) }
    @MainActor func testGrab82Hot() { let app = open("hot"); XCTAssertTrue(element(app, containing: "cool down").appears(timeout: 15)); grab("82-too-hot", app) }
    @MainActor func testGrab83NotSaved() {
        let app = open("photosDenied"); waitForTheShutter(app); app.buttons["Take Photo"].tap()
        XCTAssertTrue(failureBanner(app, "Photo Not Saved").appears(timeout: 10)); grab("83-photo-not-saved", app)
    }
    @MainActor func testGrab84Storage() { let app = open("aids", ["-NopeSimulatedDeviceStatus", "lowStorage"]); waitForTheShutter(app); grab("84-low-storage", app) }
    @MainActor func testGrab85Steady() { let app = open("dimLight"); waitForTheShutter(app); grab("85-hold-it-steady", app) }
    @MainActor func testGrab86Paused() { let app = open("aids", Self.shortIdlePause); _ = app.buttons["Take Photo"].appears(timeout: 20); Thread.sleep(forTimeInterval: 8); grab("86-camera-paused", app) }
    @MainActor func testGrab87LockScreen() { let app = open("aids", ["-NopeSimulatedLockScreenCamera"]); waitForTheShutter(app); grab("87-lock-screen-camera", app) }
}
