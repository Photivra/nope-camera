import CoreGraphics
import XCTest

// The measurement itself, ``MeasuredContrast``, is in Tests/ContrastMeasurementTests, where unit
// tests cover it without the app (issue #336); this target builds that file too.

extension XCUIApplication {
    /// Whether a contrast finding is set aside because the element, measured from a screenshot
    /// of its frame, has a contrast of at least ``MeasuredContrast/setAsideMinimum`` (7:1), or,
    /// for a control that isn't enabled, at least ``MeasuredContrast/disabledSetAsideMinimum``
    /// (3:1, the floor of a disabled control; issue #142), or, for an element whose frame is
    /// drawn only in Night Mode's red and black, at least
    /// ``MeasuredContrast/nightSetAsideMinimum`` (4.5:1), or, for text in the list of a sheet or popover
    /// on iPad, at least ``MeasuredContrast/padSheetSetAsideMinimum`` (4.5:1). There a text that the
    /// title bar or the sheet's lower edge cuts off is set aside without a measurement, since the
    /// picture of its frame shows what covers it (the maintainer's decision of 2026-12-27; docs/TESTING.md,
    /// "Contrast on iPad sheets"). Each finding set aside is written to
    /// the test log with the element, the measured ratio and the iOS version, and its screenshot
    /// is attached to the test result.
    ///
    /// Only a contrast finding on an element that exists and lies wholly in the window is
    /// measured; any other finding, and one below its minimum, is never set aside. A disabled
    /// control has no other exemption: the audit helpers dropped every contrast finding on one
    /// until 1.1.0. The element's part is
    /// cut from a screenshot of the screen at the frame read in one snapshot
    /// (``XCUIAccessibilityAuditIssue/currentElement``): a screenshot of the element itself
    /// looks it up again and fails the test if it went in between ("Findings on an element that
    /// is gone", docs/TESTING.md).
    ///
    /// - Parameter issue: A finding of the accessibility audit.
    @MainActor
    func isSetAsideByMeasuredContrast(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .contrast, let element = issue.currentElement else { return false }
        let frame = element.frame
        let sheet = padSheet(holding: element)
        if let sheet, !frame.isEmpty, MeasuredContrast.isCutOff(frame, visible: sheet) {
            NSLog("Contrast finding set aside: \"%@\" at %@ is cut off by the sheet, which shows %@", element.label, "\(frame)", "\(sheet)")
            return true
        }
        guard !frame.isEmpty, windows.firstMatch.frame.contains(frame) else { return false }
        let appFrame = self.frame
        // The screen's screenshot, not the app's: with the iPad on its side the app's was a wide
        // canvas with the upright picture cut off in it, and a button at the trailing edge was
        // plain black there. The screen's keeps the device's upright pixels whole.
        guard let whole = XCUIScreen.main.screenshot().image.cgImage, appFrame.width > 0 else { return false }
        let cut = NopeAppUITests.screenshotCut(
            of: frame.offsetBy(dx: -appFrame.minX, dy: -appFrame.minY), in: appFrame, screenshotWidth: CGFloat(whole.width),
            screenshotHeight: CGFloat(whole.height), orientation: XCUIDevice.shared.orientation)
        guard let image = whole.cropping(to: cut), let measured = MeasuredContrast.ratio(of: image) else {
            NSLog("Contrast finding kept: \"%@\" at %@, not measured in the cut %@", element.label, "\(frame)", "\(cut)")
            return false
        }
        let system = "iOS \(UIDevice.current.systemVersion)"
        let minimum = MeasuredContrast.setAsideMinimum(
            isEnabled: element.isEnabled, isNightRed: MeasuredContrast.isNightRed(image), isOnPadSheet: sheet != nil)
        guard measured >= minimum else {
            NSLog(
                "Contrast finding kept: \"%@\" (%@) at %@, measured %.2f:1, below %.1f:1, %@", element.label,
                element.identifier, "\(frame)", measured, minimum, system)
            return false
        }
        NSLog(
            "Contrast finding set aside: %@ on \"%@\" (%@) at %@, measured %.2f:1, %@", issue.compactDescription,
            element.label, element.identifier, "\(frame)", measured, system)
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = String(format: "Contrast set aside, %.2f to 1, %@: %@", measured, system, element.label)
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "Contrast finding set aside: \(element.label), \(String(format: "%.2f", measured)):1, \(system)") {
            $0.add(attachment)
        }
        return true
    }

    /// The visible part of the sheet's or popover's list or page that holds an element, on iPad: between the
    /// title bar and the lower edge. `nil` on iPhone, for an element in no such list (one on the camera
    /// behind it, say), and with no title bar, as on the camera.
    ///
    /// - Parameter element: The element, as the audit's finding names it.
    @MainActor
    private func padSheet(holding element: any XCUIElementSnapshot) -> CGRect? {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return nil }
        func holds(_ parent: any XCUIElementSnapshot) -> Bool {
            parent.children.contains {
                $0.elementType == element.elementType && $0.label == element.label && $0.frame == element.frame || holds($0)
            }
        }
        let bars = navigationBars.allElementsBoundByIndex.compactMap { (try? $0.snapshot())?.frame }
        // Settings' pages are lists; Honesty and other pages of text are plain scroll views.
        for list in collectionViews.allElementsBoundByIndex + scrollViews.allElementsBoundByIndex {
            guard let snapshot = try? list.snapshot(), holds(snapshot) else { continue }
            let frame = snapshot.frame
            // The bar as wide as the list and above its end, as Settings' list is found.
            guard let bar = bars.first(where: { abs($0.minX - frame.minX) < 2 && abs($0.width - frame.width) < 2 && $0.maxY < frame.maxY })
            else { continue }
            let top = max(frame.minY, bar.maxY)
            let shown = CGRect(x: frame.minX, y: top, width: frame.width, height: frame.maxY - top)
            let popover = popovers.firstMatch
            guard popover.exists, let edges = (try? popover.snapshot())?.frame, edges.intersects(shown) else { return shown }
            return shown.intersection(edges)
        }
        return nil
    }

    /// Whether a contrast finding on a one-letter section header, such as the A to Z's "A", is
    /// set aside by measuring the letter alone (docs/TESTING.md,
    /// "The iOS 26.5 run of 1.1.0"). The header's element is as wide as the list, 370 by 40
    /// points on the iPhone 17 Pro Simulator, and its one letter covers less of that frame than
    /// ``MeasuredContrast/foregroundShare``, so the whole frame measured 1.05:1 while the
    /// screenshot showed a black "A" on the list's light gray. The letter sits at the leading
    /// end of the frame, which is its right end in right-to-left layout, so a square as tall as
    /// the frame is cut at each end, and the letter's end is the one with the most pixels other
    /// than its background (``MeasuredContrast/foregroundPixels(of:)``); only that end is
    /// measured, so a light letter can't pass on the other end's marks. On the iPhone 17 Pro
    /// Simulator (iOS 26.5) both ends returned a ratio, so a rule of one measuring end set
    /// nothing aside. The label must be one capital letter, as the A to Z's headers are. The
    /// minimum and the record are those of ``isSetAsideByMeasuredContrast(_:)``.
    ///
    /// - Parameter issue: A finding of the accessibility audit.
    /// - Returns: `false` for any finding other than contrast on an element whose label is one
    ///   character, and when neither end measures at least the minimum.
    @MainActor
    func isSetAsideByMeasuredLetterHeader(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .contrast, let element = issue.currentElement, element.label.count == 1,
            element.label.first?.isUppercase == true
        else { return false }
        let frame = element.frame
        guard !frame.isEmpty, frame.width > frame.height, windows.firstMatch.frame.contains(frame) else { return false }
        let appFrame = self.frame
        guard let whole = screenshot().image.cgImage, appFrame.width > 0 else { return false }
        let scale = CGFloat(whole.width) / appFrame.width
        let ends = [
            CGRect(x: frame.minX, y: frame.minY, width: frame.height, height: frame.height),
            CGRect(x: frame.maxX - frame.height, y: frame.minY, width: frame.height, height: frame.height),
        ]
        let images = ends.compactMap { end in
            whole.cropping(
                to: CGRect(
                    x: (end.minX - appFrame.minX) * scale, y: (end.minY - appFrame.minY) * scale, width: end.width * scale,
                    height: end.height * scale
                ).integral)
        }
        let letterEnd = images.max { MeasuredContrast.foregroundPixels(of: $0) < MeasuredContrast.foregroundPixels(of: $1) }
        let measuredEnds = letterEnd.flatMap { image in MeasuredContrast.ratio(of: image).map { [(ratio: $0, image: image)] } } ?? []
        let best = measuredEnds.first
        let system = "iOS \(UIDevice.current.systemVersion)"
        let minimum = MeasuredContrast.setAsideMinimum(
            isEnabled: element.isEnabled, isNightRed: best.map { MeasuredContrast.isNightRed($0.image) } ?? false)
        guard let best, best.ratio >= minimum else {
            NSLog(
                "Letter header contrast finding kept: \"%@\" at %@, the letter's end measured %.2f:1, %@", element.label, "\(frame)",
                best?.ratio ?? 0, system)
            return false
        }
        NSLog(
            "Contrast finding set aside: %@ on the letter header \"%@\" at %@, measured %.2f:1, %@", issue.compactDescription,
            element.label, "\(frame)", best.ratio, system)
        let attachment = XCTAttachment(image: UIImage(cgImage: best.image))
        attachment.name = String(format: "Contrast set aside, %.2f to 1, %@: letter header %@", best.ratio, system, element.label)
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "Contrast finding set aside: letter header \(element.label), \(String(format: "%.2f", best.ratio)):1, \(system)") {
            $0.add(attachment)
        }
        return true
    }
}

/// The format status over the picture on iPad, shared by the audits of the camera with false color on.
extension XCTestCase {
    /// Whether a frame is the format status's ("FormatStatus.raw" and the other presentations):
    /// the audit reports its text, whose frame is the button's. `false` when the format status
    /// isn't shown, as in the clean view.
    @MainActor
    func isFormatStatus(_ frame: CGRect, in app: XCUIApplication) -> Bool {
        let status = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "FormatStatus.")).firstMatch
        return status.exists && status.frame == frame
    }

    /// Measures the format status's text on its capsule, cut from a screenshot without the
    /// picture around it, at the frame the audit judged. The capsule is at least `NopeSize.pill`
    /// (28 points) tall, in the middle of the button's frame (44 points at the default text
    /// size), with round ends; the cut is a band 24 points tall at its middle, inside the round
    /// ends. At least 7:1, as a finding set aside (``MeasuredContrast/setAsideMinimum``), or in
    /// Night Mode 4.5:1, the floor for text: its red on black reaches about 5.25:1.
    @MainActor
    func assertFormatStatusContrast(_ app: XCUIApplication, at frame: CGRect, file: StaticString, line: UInt) {
        /// The capsule's least height, `NopeSize.pill`.
        let capsuleHeight: CGFloat = 28
        /// Kept clear of the capsule's top and bottom edges, which antialiasing blends with the picture.
        let edgeMargin: CGFloat = 2
        /// Kept clear of each round end: a 14-point radius reaches about 7 points in at 12 points
        /// from the middle line.
        let endInset: CGFloat = 8
        let isNight = app.launchArguments.contains("-NopeSettings.isNightModeOn")
        let minimum = isNight ? 4.5 : 7
        let capsule = frame.insetBy(dx: endInset, dy: (frame.height - capsuleHeight) / 2 + edgeMargin)
        let appFrame = app.frame
        guard !capsule.isEmpty, let whole = app.screenshot().image.cgImage, appFrame.width > 0 else {
            return XCTFail("The format status couldn't be measured: \(frame)", file: file, line: line)
        }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (capsule.minX - appFrame.minX) * scale, y: (capsule.minY - appFrame.minY) * scale,
            width: capsule.width * scale, height: capsule.height * scale
        ).integral
        guard let image = whole.cropping(to: cut), let measured = MeasuredContrast.ratio(of: image) else {
            return XCTFail("The format status couldn't be measured: \(frame)", file: file, line: line)
        }
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = String(format: "Format status on its capsule, %.2f to 1", measured)
        attachment.lifetime = .keepAlways
        add(attachment)
        NSLog("Measured the format status on its capsule: %.2f:1 (at least %.1f)", measured, minimum)
        XCTAssertGreaterThanOrEqual(measured, minimum, "the format status's text on its capsule", file: file, line: line)
    }
}
