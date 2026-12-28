import CoreGraphics
import XCTest

/// UI tests for disabled controls (issue #142; release-1.1.md, 18.1; decision 51): every disabled
/// state is measured from a screenshot of its frame with ``MeasuredContrast``, against 3:1 in
/// normal colors and Night Mode, and 4.5:1 with Increase Contrast outside Night Mode. Each keeps
/// the not-enabled trait, and in Night Mode its frame has no pixel that isn't red or black.
///
/// Increase Contrast is a system setting with no launch argument, so its look is measured in the
/// button gallery (`-NopeButtonGallery`), which draws each kind of disabled control as Increase
/// Contrast does (`DisabledIncreasedContrastSample`); `NopeControlAppearanceTests` covers the rule.
///
/// The disabled states of the design's list and where each is measured:
/// - every custom button type (capsule, icon, tile on and off, destructive, drive words, lens,
///   shutter, the switch the app draws), and the Increase Contrast look of each: the gallery,
///   normal, at the largest text size and in Night Mode;
/// - the other lenses and Switch Camera during a countdown: the camera, normal and Night Mode.
///   Since 1.2.0 (issue #303) they are disabled but keep their look, so the test checks that they
///   measure the same during the countdown as after it;
/// - the drive words that aren't selected during a countdown: the camera on iPhone, normal and
///   Night Mode. On iPad the switch is set aside while a countdown runs and the running card takes
///   its place (decision 107 (a)), so the test checks that instead;
/// - a format that can't be turned off, and RAW on a device without it, on the Format page
///   (`FormatsSettingsView`, also the format sheet's list on a lens with RAW): normal and Night
///   Mode;
/// - Continue in the share step before a choice: normal and Night Mode.
///
/// Not measured on the camera yet (the gallery measures the same styles): a Q tile that can't be
/// used, Start in the Interval sheet, the bracket kind on a lens with one kind, Try Again and the
/// shutter while no photo can be taken, and the lock switches in Manual Tools.
extension NopeAppUITests {
    /// The floor of a disabled control's text and symbols in normal colors and Night Mode.
    static let disabledFloor = 3.0

    /// The floor with Increase Contrast, outside Night Mode.
    static let disabledHighContrastFloor = 4.5

    /// Launches the button gallery.
    ///
    /// - Parameter arguments: More launch arguments, such as Night Mode's.
    @MainActor
    private func launchDisabledGallery(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeButtonGallery"] + arguments
        app.launchAfterThePreviousRunExits()
        XCTAssertTrue(app.buttons["Switch Camera"].appears(timeout: 15))
        return app
    }

    /// A part of an element's frame cut from a screenshot of the app, read once, so the element
    /// isn't looked up again in between; attached to the result.
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The element.
    ///   - trailingInset: Points left out at the trailing end, such as a system switch beside a
    ///     row's name.
    ///   - verticalInset: Points left out at the top and at the bottom, such as the part of a
    ///     44-point target above and below a shorter capsule.
    ///   - horizontalInset: Points left out at each end.
    /// - Returns: The image, or `nil` when it can't be cut.
    @MainActor
    private func disabledCut(
        _ app: XCUIApplication, _ element: XCUIElement, trailingInset: CGFloat = 0, verticalInset: CGFloat = 0,
        horizontalInset: CGFloat = 0
    ) -> CGImage? {
        var frame = element.frame.insetBy(dx: horizontalInset, dy: verticalInset)
        frame.size.width -= trailingInset
        let appFrame = app.frame
        guard !frame.isEmpty, appFrame.width > 0, let whole = app.screenshot().image.cgImage else { return nil }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        let image = whole.cropping(to: cut)
        if let image {
            let attachment = XCTAttachment(image: UIImage(cgImage: image))
            attachment.name = "Disabled: \(element.label) at \(frame)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return image
    }

    /// An image's pixels as 8-bit sRGB, four bytes each.
    private func disabledPixels(_ image: CGImage) -> [UInt8]? {
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? bytes : nil
    }

    /// The pixels that aren't black or red: green or blue above a quarter of the red, and visible
    /// (the rule of `nonRedPixels(_:outside:)`).
    private func disabledNonRedPixels(_ bytes: [UInt8]) -> Int {
        var count = 0
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            let red = Int(bytes[offset]), green = Int(bytes[offset + 1]), blue = Int(bytes[offset + 2])
            if max(green, blue) > max(24, red / 4) { count += 1 }
        }
        return count
    }

    /// Scrolls until an element is wholly in the window.
    @MainActor
    private func scrollIntoWindow(_ app: XCUIApplication, _ element: XCUIElement) {
        var swipes = 0
        while !(element.exists && app.windows.firstMatch.frame.contains(element.frame)) && swipes < 12 {
            app.swipeUp()
            swipes += 1
        }
        settle()
    }

    /// Checks one disabled element: it exists, isn't enabled, is wholly in the window, measures at
    /// or above the floor, and in Night Mode shows only red and black.
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The disabled element.
    ///   - floor: The least measured contrast, or `nil` to measure and log only.
    ///   - isNightMode: Whether Night Mode is on.
    ///   - trailingInset: Points left out at the trailing end (a system switch).
    ///   - verticalInset: Points left out at the top and at the bottom (a 44-point target around
    ///     a shorter capsule).
    ///   - horizontalInset: Points left out at each end.
    ///   - checksEnabled: Whether the element itself must report not enabled; `false` for a text
    ///     inside a disabled row, which the row reports.
    /// - Returns: The measured contrast.
    @MainActor
    @discardableResult
    private func assertDisabledMeetsTheFloor(
        _ app: XCUIApplication, _ element: XCUIElement, floor: Double?, isNightMode: Bool, trailingInset: CGFloat = 0,
        verticalInset: CGFloat = 0, horizontalInset: CGFloat = 0, checksEnabled: Bool = true, file: StaticString = #filePath, line: UInt = #line
    ) throws -> Double {
        XCTAssertTrue(element.appears(timeout: 10), "\(element) exists", file: file, line: line)
        scrollIntoWindow(app, element)
        if checksEnabled {
            XCTAssertFalse(element.isEnabled, "\(element.label) is not enabled", file: file, line: line)
        }
        XCTAssertTrue(app.windows.firstMatch.frame.contains(element.frame), "\(element.label) is on screen", file: file, line: line)
        let image = try XCTUnwrap(
            disabledCut(
                app, element, trailingInset: trailingInset, verticalInset: verticalInset, horizontalInset: horizontalInset),
            file: file, line: line)
        let bytes = try XCTUnwrap(disabledPixels(image), file: file, line: line)
        let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes), "\(element.label) has a foreground", file: file, line: line)
        NSLog(
            "%@ \"%@\"%@: measured %.2f:1 (floor %@)", checksEnabled ? "Disabled" : "Measured", element.label,
            isNightMode ? ", night" : "", measured,
            floor.map { String(format: "%.1f:1", $0) } ?? "not held")
        if let floor {
            XCTAssertGreaterThanOrEqual(measured, floor, "\(element.label)", file: file, line: line)
        }
        if isNightMode {
            XCTAssertEqual(disabledNonRedPixels(bytes), 0, "\(element.label): only red and black", file: file, line: line)
        }
        return measured
    }

    /// The first button whose label begins with the text.
    @MainActor
    private func button(_ app: XCUIApplication, beginningWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    /// The labels of the disabled buttons in a snapshot, in screen order: one reading of the
    /// screen, so a list that lays its rows out again can't change it while it is read.
    ///
    /// - Parameter snapshot: The snapshot of the screen.
    /// - Returns: The labels.
    @MainActor
    private func disabledButtonLabels(in snapshot: any XCUIElementSnapshot) -> [String] {
        let own = snapshot.elementType == .button && !snapshot.isEnabled ? [snapshot.label] : []
        return own + snapshot.children.flatMap { disabledButtonLabels(in: $0) }
    }

    /// Every custom button type, disabled, in the gallery: at 3:1 or more in normal colors, at the
    /// largest text size and in Night Mode; the samples of the Increase Contrast look at 4.5:1 or
    /// more (3:1 in Night Mode). A disabled control stays dimmer than an enabled one.
    @MainActor
    func testDisabledButtonTypesMeetTheFloor() throws {
        for (arguments, isNight) in [([String](), false), (Self.largestTextSize, false), (["-NopeButtonGallery.night", "YES"], true)] {
            let app = launchDisabledGallery(arguments)
            let floor = Self.disabledFloor
            // Enabled text and symbols are 12.6:1 or more on their fill (white), or 5.25:1 for
            // the night red; disabled stays clearly below.
            let enabled = isNight ? 5.0 : 7.0
            let elements: [XCUIElement] = [
                button(app, beginningWith: "Close-Up"), button(app, beginningWith: "Level"),
                app.buttons["Increase, disabled"], app.buttons["Try Again (disabled)"], app.buttons["Stop (disabled)"],
                app.buttons["Manual (disabled)"], app.buttons["Photo"], app.buttons["Bracket"],
                app.buttons["Take Photo"],
            ]
            for element in elements {
                let measured = try assertDisabledMeetsTheFloor(app, element, floor: floor, isNightMode: isNight)
                XCTAssertLessThan(measured, enabled, "\(element.label) is dimmer than an enabled control")
            }
            // The switches: in Night Mode the app draws them; otherwise the system's switch keeps
            // its own disabled drawing, and only the name, left of it, is measured.
            for name in ["Exposure Lock (disabled)", "Focus Lock (disabled)"] {
                let toggle = app.switches[name]
                try assertDisabledMeetsTheFloor(
                    app, toggle, floor: floor, isNightMode: isNight, trailingInset: isNight ? 0 : 63)
            }
            for kind in ["Capsule", "Selected", "Word", "Stop"] {
                let sample = app.buttons["disabledIncreasedContrast.\(kind)"]
                try assertDisabledMeetsTheFloor(
                    app, sample, floor: isNight ? Self.disabledFloor : Self.disabledHighContrastFloor, isNightMode: isNight)
            }
            // The lens without RAW is last, as on the camera's lens row.
            try assertDisabledMeetsTheFloor(app, app.buttons["2×"], floor: floor, isNightMode: isNight)
            app.terminate()
        }
    }

    /// During a countdown the other lenses and Switch Camera are disabled but keep their look
    /// (issue #303): with their trait, each measures the same as after the countdown is canceled,
    /// normal and in Night Mode. On iPhone the drive words that aren't selected are disabled and
    /// measured at 3:1 or more, still with their trait. On iPad the switch is set aside while the countdown runs (decision 107 (a)):
    /// the test checks that it is gone, that the countdown's card takes its place with an enabled
    /// Cancel at 4.5:1 or more, and in Night Mode that Cancel is drawn in red and black only. The
    /// countdown is 60 seconds long, started by a simulated Take Photo request, as in
    /// `testLensControlsAreDisabledInPlaceDuringTheCountdown`.
    @MainActor
    func testDisabledLensesMeetTheFloorDuringACountdown() throws {
        for (arguments, isNight) in [([String](), false), (Self.nightModeOn, true)] {
            let app = launch(
                "slowSaving",
                extraArguments: [
                    "-NopeSimulatedShortcut", "60", "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk",
                    "never",
                ] + arguments)
            XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 20))
            // The lenses are disabled during a countdown but never drawn dimmed
            // (LensBusyState.isDrawnDimmed, issue #303).
            let lenses = ["Ultra Wide", "Telephoto", "Switch Camera"].map {
                app.buttons.matching(NSPredicate(format: "label == %@", $0)).firstMatch
            }
            var duringCountdown: [Double] = []
            for lens in lenses {
                duringCountdown.append(try assertDisabledMeetsTheFloor(app, lens, floor: Self.disabledFloor, isNightMode: isNight))
            }
            let strip = app.descendants(matching: .any)["driveStrip"]
            if isPad {
                // Over the picture the switch is set aside while the countdown runs, and the
                // running card takes its place, 8 points above the picture's lower edge
                // (decision 107 (a); `CameraReadyView`): no drive word is left to draw disabled.
                XCTAssertTrue(strip.waitForNonExistence(timeout: 5), "the switch is set aside during a countdown")
                let card = app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
                XCTAssertTrue(card.exists, "the countdown's card is shown")
                XCTAssertEqual(
                    app.otherElements["Viewfinder"].frame.maxY - card.frame.maxY, 8, accuracy: 1.5, "the card takes the switch's place")
                XCTAssertTrue(
                    card.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Photo in")).firstMatch.exists,
                    "the card counts down")
                let cancel = app.buttons["Cancel Timer"]
                XCTAssertTrue(cancel.isEnabled && cancel.isHittable, "the countdown can be canceled")
                XCTAssertTrue(card.frame.contains(cancel.frame), "Cancel is on the card")
                // Enabled, so it is held to the text floor, 4.5:1 (measured on a real iPad Air:
                // 13.76:1, and 5.10:1 in Night Mode), and in Night Mode to red and black only.
                try assertDisabledMeetsTheFloor(app, cancel, floor: 4.5, isNightMode: isNight, checksEnabled: false)
            } else {
                // The drive words that aren't selected are disabled too, in the disabled color
                // without a fill (`DriveWordStyle`). Only the word's capsule, 32 points high in
                // its 44-point target, is measured: the target's top and bottom, and the last 2
                // points of the last word, reach past the capsule.
                XCTAssertTrue(strip.exists, "on iPhone the switch stays in its row")
                let words = app.otherElements["Drive"].buttons.allElementsBoundByIndex.filter { !$0.isSelected }
                XCTAssertEqual(words.count, 3, "the drive words that aren't selected")
                for word in words {
                    let measured = try assertDisabledMeetsTheFloor(
                        app, word, floor: Self.disabledFloor, isNightMode: isNight, verticalInset: 6, horizontalInset: 4)
                    XCTAssertLessThan(measured, isNight ? 5.0 : 7.0, "\(word.label) is dimmer than an enabled word")
                }
            }
            XCTAssertTrue(app.buttons["Cancel Timer"].exists, "measured during the countdown")
            app.buttons["Cancel Timer"].tap()
            for (lens, measured) in zip(lenses, duringCountdown) {
                XCTAssertTrue(waitUntil(timeout: .seconds(5)) { lens.isEnabled }, "\(lens.label) is enabled after the countdown")
                let enabled = try assertDisabledMeetsTheFloor(app, lens, floor: nil, isNightMode: isNight, checksEnabled: false)
                XCTAssertEqual(measured, enabled, accuracy: 0.05, "\(lens.label) keeps its look while disabled")
            }
            app.terminate()
        }
    }

    /// Continue in the share step before an option is chosen (When Sharing: Ask Each Time): not
    /// enabled, with its name at 3:1 or more on its row, normal and in Night Mode.
    @MainActor
    func testDisabledContinueMeetsTheFloorBeforeAChoice() throws {
        for (arguments, isNight) in [([String](), false), (Self.nightModeOn, true)] {
            let app = launch(
                "manual", extraArguments: Self.shareNothingKept + Self.whenSharing("askEachTime") + arguments)
            takeAPhotoAndOpenTheViewer(app)
            tapShare(app)
            XCTAssertTrue(shareElement(app, "share.step.asSaved").appears(timeout: 5), "the share step wasn't shown")
            let proceed = revealShareElement(app, "share.continue")
            // The name's end of the row only, without the separator under it: across an iPad's
            // wide row the separator has more pixels than the name and would be measured instead.
            try assertDisabledMeetsTheFloor(
                app, proceed, floor: Self.disabledFloor, isNightMode: isNight,
                trailingInset: max(0, proceed.frame.width - 200), verticalInset: 4)
            app.terminate()
        }
    }

    /// Settings, Format on a device without RAW: RAW can't be chosen and the one format left can't be
    /// turned off. Each row's name is measured at 3:1 or more in the light and dark appearances
    /// (the pair worked out on the system's rows) and in Night Mode; the caption under RAW is the
    /// reason and keeps its own color. On iPad Settings is a popover; in the dark appearance its
    /// page and rows are drawn opaque in the system's grouped colors, as in the iPhone's sheet
    /// (`CameraScreen`, `NightModeRowBackground`), so the same floor holds there.
    @MainActor
    func testDisabledPhotoFormatRowsMeetTheFloor() throws {
        defer { useAppearance(.light) }
        for (arguments, isNight, appearance) in [
            ([String](), false, XCUIDevice.Appearance.light), ([String](), false, .dark), (Self.nightModeOn, true, .light),
        ] {
            useAppearance(appearance)
            let app = launch("noRAW", extraArguments: arguments)
            // Settings, Format: the page that chooses the formats.
            openSettings(app)
            let formats = app.descendants(matching: .any)["settings.formats"].firstMatch
            XCTAssertTrue(formats.appears(timeout: 5))
            formats.tap()
            let raw = button(app, beginningWith: "RAW")
            var swipes = 0
            while !(raw.exists && button(app, beginningWith: "JPEG").exists) && swipes < 8 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(raw.appears(timeout: 5))
            XCTAssertFalse(raw.isEnabled, "RAW can't be chosen on this device")
            XCTAssertTrue(
                element(app, containing: "Not available on this device").exists, "the reason is still shown")
            // The disabled format rows, read from one snapshot of the screen and found again by
            // their whole label. Bound by index (`allElementsBoundByIndex`), each row was looked up
            // again by its place among every button on the screen, and when the list laid its
            // rows out again during the loop the last places were gone ("No matches found for
            // Element at index 16").
            let names = ["RAW (DNG)", "HEIF", "JPEG"]
            let disabledLabels = disabledButtonLabels(in: try app.snapshot()).filter { label in
                names.contains { label.hasPrefix($0) }
            }
            XCTAssertGreaterThanOrEqual(disabledLabels.count, 2, "RAW and the format that can't be turned off")
            for label in disabledLabels {
                let row = app.buttons.matching(NSPredicate(format: "label == %@ AND enabled == false", label)).firstMatch
                XCTAssertTrue(row.exists, "\(label) is still shown, disabled")
                let name = try XCTUnwrap(names.first { label.hasPrefix($0) })
                let text = row.staticTexts[name]
                try assertDisabledMeetsTheFloor(
                    app, text.exists ? text : row, floor: Self.disabledFloor, isNightMode: isNight, checksEnabled: false)
            }
            app.terminate()
        }
    }
}
