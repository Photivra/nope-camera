import CoreGraphics
import XCTest

// The measurement itself, ``MeasuredContrast``, is in Tests/ContrastMeasurementTests, where unit
// tests cover it without the app (issue #336); this target builds that file too.

extension XCUIApplication {
    /// Whether a contrast finding is set aside because the element, measured from a screenshot
    /// of its frame, has a contrast of at least ``MeasuredContrast/setAsideMinimum`` (7:1), or,
    /// for a control that isn't enabled, at least ``MeasuredContrast/disabledSetAsideMinimum``
    /// (3:1, the floor of a disabled control; issue #142). Each finding set aside is written to
    /// the test log with the element, the measured ratio and the iOS version, and its screenshot
    /// is attached to the test result.
    ///
    /// Only a contrast finding on an element that exists and lies wholly in the window is
    /// measured; any other finding, and one below its minimum, is never set aside. A disabled
    /// control has no other exemption: the audit helpers dropped every contrast finding on one
    /// until 1.1.0. The element's part is
    /// cut from a screenshot of the app at the frame read in one snapshot
    /// (``XCUIAccessibilityAuditIssue/currentElement``): a screenshot of the element itself
    /// looks it up again and fails the test if it went in between ("Findings on an element that
    /// is gone", docs/TESTING.md).
    ///
    /// - Parameter issue: A finding of the accessibility audit.
    @MainActor
    func isSetAsideByMeasuredContrast(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .contrast, let element = issue.currentElement else { return false }
        let frame = element.frame
        guard !frame.isEmpty, windows.firstMatch.frame.contains(frame) else { return false }
        let appFrame = self.frame
        guard let whole = screenshot().image.cgImage, appFrame.width > 0 else { return false }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        guard let image = whole.cropping(to: cut), let measured = MeasuredContrast.ratio(of: image) else { return false }
        let system = "iOS \(UIDevice.current.systemVersion)"
        let minimum = MeasuredContrast.setAsideMinimum(isEnabled: element.isEnabled)
        guard measured >= minimum else {
            NSLog(
                "Contrast finding kept: \"%@\" (%@) at %@, measured %.2f:1, below %.0f:1, %@", element.label,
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
        let minimum = MeasuredContrast.setAsideMinimum(isEnabled: element.isEnabled)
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
