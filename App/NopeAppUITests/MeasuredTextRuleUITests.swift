import XCTest

/// The proof that the measured rule on trial (``MeasuredText``) tells whole texts from broken ones
/// on a real screen (docs/TESTING.md, "Trial: text findings settled by measurement").
///
/// UI tests, because what they check is the measuring itself: the frames XCTest reports, the
/// screenshot, and SwiftUI's layout against UIKit's. The judgment is unit-tested in
/// `Tests/TextMeasurementTests`.
extension NopeAppUITests {
    /// The gallery's texts with nothing wrong (`TextRuleGallery`).
    static let wholeGalleryTexts = ["whole.body", "whole.footnote", "whole.headline", "whole.centered", "whole.largeTitle"]

    /// The gallery's texts that are cut, don't grow, or are partly hidden at the largest text size.
    static let brokenGalleryTexts = [
        "broken.oneLine", "broken.twoLines", "broken.lowRoom", "broken.fixedSmall", "broken.fixedLarge", "broken.capped",
        "broken.shrunk", "broken.croppedBelow", "broken.croppedAtTheSide", "broken.covered",
    ]

    /// Every whole text of the gallery passes the rule, and every broken one keeps its finding.
    @MainActor
    func testTheTextRuleTellsWholeTextsFromBrokenOnes() throws {
        // Every text is judged, and each failure reported, not only the first.
        continueAfterFailure = true
        var readings: [String: [MeasuredText.Reading]] = [:]
        for size in ["L", "AccessibilityXXXL"] {
            let app = launchTextRuleGallery(at: size)
            for name in Self.wholeGalleryTexts + Self.brokenGalleryTexts {
                let text = app.staticTexts[name]
                XCTAssertTrue(text.appears(timeout: 5), "\(name) at \(size)")
                // Clear of the status bar and the home indicator, which are drawn over the texts.
                let window = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 70)
                for _ in 0..<20 where text.frame.maxY > window.maxY { app.asHeld.swipeUp(velocity: .slow) }
                settle()
                let element = try text.snapshot()
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "\(name) at \(size)"
                shot.lifetime = .keepAlways
                add(shot)
                // A text that runs out of the window isn't measured, and so keeps its finding.
                guard let reading = app.measuredText(element, at: size) else {
                    NSLog("Text rule (trial): %@ at %@ not measured, at %@", name, size, "\(element.frame)")
                    continue
                }
                logReading(reading, of: name)
                readings[name, default: []].append(reading)
            }
            app.terminate()
        }
        for name in Self.wholeGalleryTexts {
            let verdict = MeasuredText.verdict(readings[name] ?? [])
            guard case .wholeAndGrowing(let style) = verdict else {
                XCTFail("\(name) is whole and grows, and the rule keeps its finding: \(verdict)")
                continue
            }
            NSLog("Text rule (trial): %@ passes as %@", name, style)
        }
        for name in Self.brokenGalleryTexts {
            let verdict = MeasuredText.verdict(readings[name] ?? [])
            NSLog("Text rule (trial): %@: %@", name, "\(verdict)")
            guard case .kept = verdict else {
                XCTFail("\(name) is broken, and the rule would set its finding aside: \(verdict)")
                continue
            }
        }
    }

    /// The whole way of a finding: a whole text found again by launching passes, a cut one doesn't,
    /// and neither does a whole text whose frame isn't the one reported.
    @MainActor
    func testTheTextRuleMeasuresAFindingByLaunchingAgain() throws {
        continueAfterFailure = true
        let whole = try galleryFinding("whole.body")
        // Any style: body, and headline or body with monospaced digits, draw these letters the same.
        let judged = verdict(on: whole)
        if case .kept = judged { XCTFail("a whole text kept its finding: \(judged)") }
        guard case .kept = verdict(on: try galleryFinding("broken.oneLine")) else { return XCTFail("a cut text passed") }
        let elsewhere = MeasuredTextFinding(
            description: whole.description, label: whole.label, identifier: whole.identifier, frame: whole.frame.offsetBy(dx: 40, dy: 0),
            screen: whole.screen, arguments: whole.arguments, reading: whole.reading)
        XCTAssertEqual(verdict(on: elsewhere), .kept(reason: "another text by launching again at L"))
    }

    /// A finding on a text of the gallery at the default text size, as an audit would report it.
    @MainActor
    private func galleryFinding(_ name: String) throws -> MeasuredTextFinding {
        let app = launchTextRuleGallery(at: "L")
        let text = app.staticTexts[name]
        XCTAssertTrue(text.appears(timeout: 5), name)
        settle()
        let element = try text.snapshot()
        return MeasuredTextFinding(
            description: "Text clipped", label: element.label, identifier: name, frame: element.frame, screen: "",
            arguments: app.launchArguments, reading: app.measuredText(element, at: "L"))
    }

    /// Launches the gallery at a text size.
    @MainActor
    private func launchTextRuleGallery(at size: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = MeasuredTextStyles.arguments(["-NopeTextRuleGallery"], at: size)
        app.launchAfterThePreviousRunExits()
        XCTAssertTrue(app.staticTexts["whole.body"].appears(timeout: 15), "the gallery at \(size)")
        return app
    }
}
