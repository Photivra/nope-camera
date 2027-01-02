import XCTest

/// The contrast findings the maintainer set aside on 2026-12-31 and 2027-01-02, each on one element in one
/// state (docs/TESTING.md, "Contrast findings set aside on 2026-12-31" and "The contrast of "No sound" on iPad").
extension NopeAppUITests {
    /// The manual controls' VoiceOver names, in the row's order.
    static let manualRowNames = ["ISO", "Shutter", "Aperture", "Exposure Compensation", "Focus", "White Balance"]

    /// `NopeSpace.xs`: the space between the row and Manual Tools.
    private static let manualRowGap: CGFloat = 8

    /// How far the fade reaches from Manual Tools into the row: `ManualControlRow.fade` (26 points) from
    /// the row's end, which is the gap less `ManualControlRow.ringRoom` (5 points) from Manual Tools.
    static let manualRowFadeReach: CGFloat = 26 + manualRowGap - 5

    /// Whether a control of the manual row reaches into the fade beside Manual Tools, or is under it. There
    /// is no fade while the row's last control is whole in view.
    ///
    /// - Parameters:
    ///   - control: The control's frame.
    ///   - controls: The frames of all controls, in the row's order, the first one farthest from Manual Tools.
    ///   - tools: The frame of Manual Tools, after the row, or before it from right to left.
    static func isInTheManualRowsFade(_ control: CGRect, among controls: [CGRect], tools: CGRect) -> Bool {
        guard let first = controls.first, let last = controls.last else { return false }
        let isMirrored = controls.count > 1 ? first.midX > last.midX : first.midX > tools.midX
        // Whether a frame's far end is past a place beside Manual Tools, `distance` points from it.
        func passes(_ frame: CGRect, _ distance: CGFloat) -> Bool {
            isMirrored ? frame.minX < tools.maxX + distance - 0.5 : frame.maxX > tools.minX - distance + 0.5
        }
        guard controls.contains(where: { passes($0, manualRowGap) }) else { return false }
        return passes(control, manualRowFadeReach)
    }

    /// The frames of the manual row's controls, by name, and of Manual Tools; `nil` with no row on screen.
    @MainActor
    static func manualRowFrames(_ app: XCUIApplication) -> (controls: [String: CGRect], tools: CGRect)? {
        let tools = app.buttons["manualRowManualTools"].firstMatch
        guard tools.exists else { return nil }
        var controls: [String: CGRect] = [:]
        for name in manualRowNames {
            // A fixed aperture is a value, not a button (issue #442).
            let button = app.buttons[name].firstMatch, value = app.staticTexts[name].firstMatch
            if button.exists { controls[name] = button.frame } else if value.exists { controls[name] = value.frame }
        }
        return (controls, tools.frame)
    }

    /// Whether an issue is the contrast finding on a manual control while it fades at the end of the row,
    /// beside Manual Tools (the maintainer's decision of 2026-12-31), in every theme and in Night Mode. The
    /// same control slid whole into view is audited: `testAControlSlidOutOfTheFadeIsAudited`.
    @MainActor
    static func isFadingManualControlFinding(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .contrast, let element = issue.currentElement, let row = manualRowFrames(app),
            let control = row.controls.values.first(where: { $0.insetBy(dx: -0.5, dy: -0.5).contains(element.frame) })
        else { return false }
        return isInTheManualRowsFade(control, among: manualRowNames.compactMap { row.controls[$0] }, tools: row.tools)
    }

    /// Which way an iPhone Duo is: `nil` on any other device.
    ///
    /// - Parameters:
    ///   - displays: How many displays the device has.
    ///   - window: The size of the app's window.
    static func isOpenDuo(displays: Int, window: CGSize) -> Bool? {
        displays > 1 ? min(window.width, window.height) > 500 : nil
    }

    /// Whether an issue is one of the two contrast findings set aside on an iPhone Duo (the maintainer's
    /// decision of 2026-12-31):
    ///
    /// - open, on "Save Current Settings", while this measures the text at 4.5:1 or more on the display
    ///   that shows it (13.9:1);
    /// - closed, on the placeholder "Search", which iOS draws in its own empty search field.
    @MainActor
    func isApprovedDuoContrastFinding(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        let window = app.windows.firstMatch.frame
        guard issue.auditType == .contrast, let element = issue.currentElement,
            let isOpen = Self.isOpenDuo(displays: XCUIScreen.screens.count, window: window.size)
        else { return false }
        if isOpen {
            guard element.label == "Save Current Settings", window.contains(element.frame),
                let ratio = contrastOnTheDisplay(element.frame, window: window)
            else { return false }
            NSLog("Save Current Settings on the open Duo measured %.2f:1 (at least %.1f)", ratio, MeasuredContrast.nightSetAsideMinimum)
            return ratio >= MeasuredContrast.nightSetAsideMinimum
        }
        let field = app.searchFields.firstMatch
        guard element.label == "Search", field.exists, field.placeholderValue == "Search" else { return false }
        let typed = field.value as? String ?? ""
        return (typed.isEmpty || typed == "Search") && field.frame.insetBy(dx: -0.5, dy: -0.5).contains(element.frame)
    }

    /// Whether a finding is the contrast finding on the words "No sound" in Video on iPad, while they measure
    /// 4.5:1 or more in the picture (the maintainer's decision of 2027-01-02). With Camera Body Look's metal
    /// behind them the audit reports them, mostly without naming an element, once in an audit.
    ///
    /// - Parameters:
    ///   - type: The finding's type.
    ///   - label: The text of the element it names, or `nil` without one.
    ///   - isPad: Whether the device is an iPad.
    ///   - ratio: The contrast of "No sound", measured in the picture, or `nil` if it can't be measured.
    ///   - earlier: How many findings were set aside by this rule before, in the same audit.
    static func isApprovedNoSoundContrastFinding(
        _ type: XCUIAccessibilityAuditType, label: String?, isPad: Bool, ratio: Double?, earlier: Int
    ) -> Bool {
        type == .contrast && (label == nil || label == "No sound") && isPad && (ratio ?? 0) >= MeasuredContrast.nightSetAsideMinimum && earlier == 0
    }

    /// The complete audit of the camera in Video while "No sound" is on screen, with the one finding of
    /// ``isApprovedNoSoundContrastFinding(_:label:isPad:ratio:earlier:)`` set aside.
    @MainActor
    func auditVideoWithNoSound(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        let words = app.descendants(matching: .any)["noSound"].firstMatch
        XCTAssertTrue(words.exists, "\"No sound\" isn't on screen", file: file, line: line)
        let window = app.windows.firstMatch.frame
        let ratio = isPad ? contrastOnTheDisplay(words.frame, window: window) : nil
        var setAside = 0
        try app.performCompleteAccessibilityAudit(file: file, line: line) { issue in
            // An element that is gone again is not one the audit named none for.
            if issue.element != nil, issue.currentElement == nil { return false }
            guard Self.isApprovedNoSoundContrastFinding(
                issue.auditType, label: issue.currentElement?.label, isPad: self.isPad, ratio: ratio, earlier: setAside)
            else { return false }
            setAside += 1
            NSLog("No sound measured %.2f:1, its contrast finding is set aside", ratio ?? 0)
            return true
        }
    }

    /// The contrast of a text in the display that shows the app's window, or `nil` if it can't be measured.
    /// `XCUIScreen.main` is the outer display, which is dark while the iPhone is open.
    @MainActor
    func contrastOnTheDisplay(_ frame: CGRect, window: CGRect) -> Double? {
        guard let picture = pictureOfTheDisplay(showing: window.size, isUpsideDown: false), window.width > 0 else { return nil }
        let scale = CGFloat(picture.width) / window.width
        let cut = CGRect(
            x: (frame.minX - window.minX) * scale, y: (frame.minY - window.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        return picture.cropping(to: cut).flatMap { MeasuredContrast.ratio(of: $0) }
    }

    /// The control under the fade at first is audited like any other once it is slid whole into view, in the
    /// system appearance and in Night Mode. Nothing is set aside on it there, because its frame is clear of
    /// the fade. On an iPad and an open iPhone Duo every control is in view at the default text size.
    @MainActor
    func testAControlSlidOutOfTheFadeIsAudited() throws {
        for arguments in [[], ["-NopeSettings.isNightModeOn", "YES"]] {
            let app = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"] + arguments)
            XCTAssertTrue(app.buttons["ISO"].appears(timeout: 20))
            settle()
            let first = try XCTUnwrap(Self.manualRowFrames(app), "no manual row")
            func isFading(_ name: String, _ row: (controls: [String: CGRect], tools: CGRect)) -> Bool {
                row.controls[name].map { Self.isInTheManualRowsFade($0, among: Self.manualRowNames.compactMap { row.controls[$0] }, tools: row.tools) } ?? true
            }
            let isWide = app.windows.firstMatch.frame.width > 500
            guard let name = Self.manualRowNames.first(where: { isFading($0, first) }) else {
                XCTAssertTrue(isWide, "every control is in view on a narrow screen")
                return
            }
            let control = try XCTUnwrap(first.controls[name])
            // From a control in full view, as far as brings this one out of the fade and a little more.
            let distance = control.maxX - (first.tools.minX - Self.manualRowFadeReach) + 12
            let from = try XCTUnwrap(first.controls["Aperture"])
            let origin = app.asHeld.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: from.midX, dy: from.midY))
            start.press(
                forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: from.midX - distance - 10, dy: from.midY)), withVelocity: 200,
                thenHoldForDuration: 0.3)
            settle()
            let slid = try XCTUnwrap(Self.manualRowFrames(app), "no manual row after the slide")
            XCTAssertFalse(isFading(name, slid), "\(name) is still in the fade: \(slid)")
            XCTAssertGreaterThanOrEqual(slid.controls[name]?.minX ?? 0, 16, "\(name) is whole in view")
            NSLog("%@ slid from %@ to %@", name, "\(control)", "\(slid.controls[name] ?? .zero)")
            try audit(app)
            app.terminate()
        }
    }
}

/// Tests of the rules above that need no app (issue #336).
final class ApprovedContrastFindingsTests: XCTestCase {
    /// Manual Tools on a 402-point iPhone, and a row that goes on under it.
    private let tools = CGRect(x: 342, y: 542, width: 44, height: 44)

    /// A control of the row, from `start` to `end`.
    private func control(_ start: CGFloat, _ end: CGFloat) -> CGRect { CGRect(x: start, y: 542, width: end - start, height: 44) }

    /// Only a control that reaches into the fade, 29 points from Manual Tools, is in it.
    func testOnlyAControlReachingIntoTheFadeIsInIt() {
        let row = [control(16, 101), control(109, 205), control(213, 283), control(291, 346), control(354, 441)]
        XCTAssertEqual(row.map { NopeAppUITests.isInTheManualRowsFade($0, among: row, tools: tools) }, [false, false, false, true, true])
        XCTAssertFalse(NopeAppUITests.isInTheManualRowsFade(control(240, 313), among: row, tools: tools))
    }

    /// At the row's end nothing fades, so the last control beside Manual Tools is audited.
    func testNothingIsInTheFadeAtTheRowsEnd() {
        let row = [control(140, 230), control(238, 334)]
        XCTAssertEqual(row.map { NopeAppUITests.isInTheManualRowsFade($0, among: row, tools: tools) }, [false, false])
    }

    /// From right to left Manual Tools is at the left, and so is the fade.
    func testTheFadeIsMirroredFromRightToLeft() {
        let left = CGRect(x: 16, y: 542, width: 44, height: 44)
        let row = [control(301, 386), control(197, 293), control(56, 111), control(-40, 48)]
        XCTAssertEqual(row.map { NopeAppUITests.isInTheManualRowsFade($0, among: row, tools: left) }, [false, false, true, true])
    }

    /// Only the contrast finding, on "No sound" or naming no element, on an iPad, once, while the words
    /// measure 4.5:1 or more.
    func testOnlyOneReadableNoSoundOnIPadIsSetAside() {
        func isApproved(
            _ type: XCUIAccessibilityAuditType = .contrast, _ label: String? = nil, isPad: Bool = true, ratio: Double? = 20, earlier: Int = 0
        ) -> Bool {
            NopeAppUITests.isApprovedNoSoundContrastFinding(type, label: label, isPad: isPad, ratio: ratio, earlier: earlier)
        }
        XCTAssertTrue(isApproved())
        XCTAssertTrue(isApproved(.contrast, "No sound"))
        XCTAssertTrue(isApproved(ratio: 4.5))
        XCTAssertFalse(isApproved(ratio: 4.49), "words that are hard to read fail")
        XCTAssertFalse(isApproved(ratio: nil), "not measured")
        XCTAssertFalse(isApproved(isPad: false), "another device")
        XCTAssertFalse(isApproved(earlier: 1), "a second finding")
        XCTAssertFalse(isApproved(.contrast, "RAW + HEIF"), "another text")
        for type: XCUIAccessibilityAuditType in [.textClipped, .dynamicType, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(isApproved(type), "\(type.rawValue)")
        }
    }

    /// Only a device with two displays is an iPhone Duo, open when its window is wide both ways.
    func testWhichWayAnIPhoneDuoIs() {
        XCTAssertNil(NopeAppUITests.isOpenDuo(displays: 1, window: CGSize(width: 834, height: 1194)))
        XCTAssertEqual(NopeAppUITests.isOpenDuo(displays: 2, window: CGSize(width: 951, height: 669)), true)
        XCTAssertEqual(NopeAppUITests.isOpenDuo(displays: 2, window: CGSize(width: 466, height: 678)), false)
    }
}
