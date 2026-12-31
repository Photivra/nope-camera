import UIKit
import XCTest

// On trial (docs/TESTING.md, "Trial: text findings settled by measurement"): the rule only writes
// to the test log what it would do. No finding is set aside by it, and every test passes or fails
// as it did without it. The judgment itself, ``MeasuredText``, is in Tests/TextMeasurementTests,
// where unit tests cover it without the app; this target builds that file too.

/// A "Text clipped" or Dynamic Type finding on a text, kept to be measured once the test is over.
struct MeasuredTextFinding {
    /// The audit's own words.
    let description: String
    /// The text, and the identifier of its element.
    let label, identifier: String
    /// The text's frame when the audit reported it.
    let frame: CGRect
    /// The title of the screen's navigation bar, empty where there is none.
    let screen: String
    /// The app's launch arguments in that launch.
    let arguments: [String]
    /// The text as it was measured where the audit reported it, or `nil` if it couldn't be.
    let reading: MeasuredText.Reading?
}

/// The system's text styles, laid out and drawn to compare a text on screen with.
@MainActor
enum MeasuredTextStyles {
    /// The launch argument that sets the text size, and what each size's name starts with.
    static let sizeArgument = "-UIPreferredContentSizeCategoryName"
    static let sizePrefix = "UICTContentSizeCategory"

    /// The text styles by name.
    static let styles: [(name: String, style: UIFont.TextStyle)] = [
        ("largeTitle", .largeTitle), ("title", .title1), ("title2", .title2), ("title3", .title3), ("headline", .headline),
        ("body", .body), ("callout", .callout), ("subheadline", .subheadline), ("footnote", .footnote), ("caption", .caption1),
        ("caption2", .caption2),
    ]

    /// The weights a style is compared in, besides its own.
    static let weights: [(name: String, weight: UIFont.Weight)] = [("medium", .medium), ("semibold", .semibold), ("bold", .bold)]

    /// The text size a launch with these arguments has: the default, "L", unless one is given.
    static func size(of arguments: [String]) -> String {
        guard let index = arguments.lastIndex(of: sizeArgument), arguments.indices.contains(index + 1) else { return "L" }
        return String(arguments[index + 1].dropFirst(sizePrefix.count))
    }

    /// The same launch arguments with another text size.
    static func arguments(_ arguments: [String], at size: String) -> [String] {
        var changed = arguments
        while let index = changed.firstIndex(of: sizeArgument) {
            changed.removeSubrange(index..<min(index + 2, changed.count))
        }
        return changed + [sizeArgument, sizePrefix + size]
    }

    /// The ways a text of several lines is aligned, by the end of its layouts' names. The leading
    /// ones come first, so that a text of one line, the same in all three, is named without one.
    static let alignments: [(name: String, alignment: NSTextAlignment)] = [("", .left), (" centered", .center), (" trailing", .right)]

    /// The whole text in every style, weight and alignment at a text size, in the width it has on
    /// screen. The alignment moves the letters of each line but not the text's size: a centered text
    /// of two lines kept its finding when it was compared with leading lines only.
    ///
    /// Only a layout of about the size on screen is drawn: the others can't match, and have no ink.
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - size: The text size's name.
    ///   - shown: The text's size on screen, in points.
    ///   - scale: The screenshot's pixels per point.
    static func layouts(of text: String, at size: String, shown: CGSize, scale: CGFloat) -> [MeasuredText.Layout] {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(rawValue: sizePrefix + size))
        let fonts = styles.flatMap { name, style -> [(String, UIFont)] in
            let own = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
            var fonts = [(name, own)]
            fonts += weights.map { ("\(name) \($0.name)", UIFont.systemFont(ofSize: own.pointSize, weight: $0.weight)) }
            fonts += [("\(name) monospaced digits", UIFont.monospacedDigitSystemFont(ofSize: own.pointSize, weight: .regular))]
            return fonts
        }
        return alignments.flatMap { end, alignment in
            fonts.map { layout(of: text, in: $0.1, named: $0.0 + end, aligned: alignment, shown: shown, scale: scale) }
        }
    }

    /// The whole text in one font and alignment.
    private static func layout(
        of text: String, in font: UIFont, named name: String, aligned alignment: NSTextAlignment, shown: CGSize, scale: CGFloat
    ) -> MeasuredText.Layout {
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        // One point more than the frame, whose width is rounded.
        let room = CGSize(width: shown.width + 1, height: .greatestFiniteMagnitude)
        let whole = (text as NSString).boundingRect(with: room, options: options, attributes: [.font: font], context: nil).size
        var shape = MeasuredText.Shape(width: whole.width, height: whole.height, ink: nil)
        // Ten points are more than any difference the rule allows but on very long texts, which keep their finding.
        if abs(whole.width - shown.width) < 10, abs(whole.height - shown.height) < 10 {
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            format.opaque = true
            let bounds = CGRect(x: 0, y: 0, width: whole.width.rounded(.up), height: whole.height.rounded(.up))
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = alignment
            // Centered and trailing lines are placed in the text's own width, in which it breaks the same.
            let width = alignment == .left ? room.width : bounds.width
            let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
                UIColor.white.setFill()
                context.fill(bounds)
                (text as NSString).draw(
                    with: CGRect(origin: .zero, size: CGSize(width: width, height: bounds.height)), options: options,
                    attributes: [.font: font, .foregroundColor: UIColor.black, .paragraphStyle: paragraph], context: nil)
            }
            shape.ink = image.cgImage.flatMap { ink(of: $0, scale: scale) }
        }
        return MeasuredText.Layout(style: name, lineHeight: font.lineHeight, shape: shape)
    }

    /// The letters in a picture, or `nil` when it can't be read or shows none.
    static func ink(of image: CGImage, scale: CGFloat) -> MeasuredText.Ink? {
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let drawn = context.makeImage()?.dataProvider?.data as Data?, drawn.count == width * height * 4 else { return nil }
        return MeasuredText.ink(ofRGBA: [UInt8](drawn), width: width, scale: scale)
    }
}

extension XCUIApplication {
    /// Measures a text as it is on screen, or returns `nil` when its element isn't a text or isn't
    /// wholly in the window.
    ///
    /// - Parameters:
    ///   - element: The text's element, read in one snapshot.
    ///   - size: The text size the app was launched at.
    @MainActor
    func measuredText(_ element: XCUIElementSnapshot, at size: String) -> MeasuredText.Reading? {
        let frame = element.frame, appFrame = self.frame
        guard element.elementType == .staticText, !frame.isEmpty, windows.firstMatch.frame.contains(frame),
            let whole = screenshot().image.cgImage, appFrame.width > 0
        else { return nil }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        guard let image = whole.cropping(to: cut) else { return nil }
        let shown = MeasuredText.Shape(
            width: frame.width, height: frame.height, ink: MeasuredTextStyles.ink(of: image, scale: scale))
        return MeasuredText.Reading(
            size: size, shown: shown,
            layouts: MeasuredTextStyles.layouts(of: element.label, at: size, shown: frame.size, scale: scale))
    }
}

extension NopeAppUITests {
    /// Keeps the text findings that are about to fail the test, and measures each after the test:
    /// measuring needs launches of its own, which would take the screen from under the test.
    ///
    /// - Parameters:
    ///   - issues: The findings the audit's rounds left.
    ///   - app: The app, on the audited screen.
    @MainActor
    func measureAfterTheTest(_ issues: [XCUIAccessibilityAuditIssue], in app: XCUIApplication) {
        let arguments = app.launchArguments
        let bar = app.navigationBars.firstMatch
        for issue in issues where issue.auditType == .textClipped || issue.auditType == .dynamicType {
            guard let element = issue.currentElement else {
                NSLog("Text rule (trial): keeps %@: no element to measure", issue.compactDescription)
                continue
            }
            let finding = MeasuredTextFinding(
                description: issue.compactDescription, label: element.label, identifier: element.identifier, frame: element.frame,
                screen: bar.exists ? bar.identifier : "", arguments: arguments,
                reading: app.measuredText(element, at: MeasuredTextStyles.size(of: arguments)))
            textFindings.append(finding)
        }
    }

    /// Measures the findings kept by ``measureAfterTheTest(_:in:)`` and writes to the test log what
    /// the rule would do with each. Called when the test's own steps are over.
    @MainActor
    func measureTextFindings() {
        for finding in textFindings {
            let outcome = verdict(on: finding)
            NSLog(
                "Text rule (trial): %@ on \"%@\" (%@) at %@: %@", finding.description, finding.label, finding.identifier,
                "\(finding.frame)", "\(outcome)")
        }
        textFindings = []
    }

    /// Measures a finding's text at the default and the largest text size, and judges it.
    ///
    /// The app is launched again as the test launched it. A text the launch doesn't show, because
    /// the test reached it by tapping, is not measured, and its finding is kept.
    @MainActor
    func verdict(on finding: MeasuredTextFinding) -> MeasuredText.Verdict {
        guard let reported = finding.reading else { return .kept(reason: "not a text wholly on screen where it was reported") }
        var readings: [MeasuredText.Reading] = []
        for size in Self.textSizeCategories where size == reported.size || size == "L" || size == "AccessibilityXXXL" {
            let app = XCUIApplication()
            app.launchArguments = MeasuredTextStyles.arguments(finding.arguments, at: size)
            app.launchAfterThePreviousRunExits()
            guard let element = textInView(app, finding) else { return .kept(reason: "not found by launching again at \(size)") }
            guard size != reported.size else {
                // The same launch must show the same text on the same screen; a text elsewhere that
                // reads the same proves nothing. Its height on the screen depends on the scrolling.
                let isSame = abs(element.frame.minX - finding.frame.minX) <= 1
                    && abs(element.frame.width - finding.frame.width) <= 1 && abs(element.frame.height - finding.frame.height) <= 1
                guard isSame else { return .kept(reason: "another text by launching again at \(size)") }
                readings.append(reported)
                continue
            }
            guard let reading = app.measuredText(element, at: size) else { return .kept(reason: "not measured at \(size)") }
            readings.append(reading)
        }
        for reading in readings { logReading(reading, of: finding.identifier.isEmpty ? finding.label : finding.identifier) }
        return MeasuredText.verdict(readings)
    }

    /// Scrolls the launched screen until the finding's text is wholly in view, and returns it, or
    /// `nil` when it doesn't come, another screen is shown, or more than one text reads the same.
    @MainActor
    private func textInView(_ app: XCUIApplication, _ finding: MeasuredTextFinding) -> XCUIElementSnapshot? {
        let texts = app.staticTexts.matching(NSPredicate(format: "label == %@ AND identifier == %@", finding.label, finding.identifier))
        _ = texts.firstMatch.waitForExistence(timeout: 10)
        for _ in 0..<12 {
            settle()
            let bar = app.navigationBars.firstMatch
            guard (bar.exists ? bar.identifier : "") == finding.screen, texts.count < 2 else { return nil }
            let text = texts.firstMatch
            // Under the navigation bar a text is in the window and not in view.
            let top = bar.exists ? bar.frame.maxY : app.windows.firstMatch.frame.minY
            if text.exists, text.isHittable, let element = try? text.snapshot(), element.frame.minY >= top,
                app.windows.firstMatch.frame.contains(element.frame) {
                return element
            }
            app.asHeld.swipeUp(velocity: .slow)
        }
        return nil
    }

    /// Writes a measurement to the test log: the text's size and letters, and the layouts nearest it.
    @MainActor
    func logReading(_ reading: MeasuredText.Reading, of name: String) {
        NSLog("Text rule (trial): %@ at %@ shown %@", name, reading.size, "\(reading.shown)")
        for layout in reading.layouts where layout.shape.ink != nil {
            NSLog(
                "Text rule (trial): %@ at %@ %@ %@: %@", name, reading.size, MeasuredText.matches(reading.shown, layout) ? "fits" : "isn't",
                layout.style, "\(layout.shape)")
        }
    }
}
