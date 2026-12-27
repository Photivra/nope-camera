import XCTest
import notify

/// How the "every text size" tests go from one text size to the next, and what they measured
/// (docs/TESTING.md, "Every text size in one launch").
@MainActor
enum TextSizeRun {
    /// Whether the app is opened once and its text size changed while it runs. `false`, as in every
    /// test but the trial's: the app is opened again at each size.
    static var opensOnce = false

    /// The size of each text measured since the last ``reset(opensOnce:)``, by its name and text size.
    private(set) static var measured: [String: CGSize] = [:]

    /// Forgets what was measured and chooses the way.
    ///
    /// - Parameter opensOnce: Whether the app is opened once.
    static func reset(opensOnce: Bool) {
        self.opensOnce = opensOnce
        measured = [:]
    }

    /// Keeps a text's size for the trial.
    ///
    /// - Parameters:
    ///   - name: The text.
    ///   - category: The text size.
    ///   - size: How large the text is, in points.
    static func record(_ name: String, at category: String, _ size: CGSize) {
        measured["\(name) at \(category)"] = size
    }

    /// The texts that two runs measured differently, or that only one measured.
    ///
    /// - Parameters:
    ///   - one: What one run measured.
    ///   - other: What the other run measured.
    ///   - tolerance: The largest difference of a width or height that counts as the same, in points.
    /// - Returns: One line for each, in the order of their names.
    static func differences(_ one: [String: CGSize], _ other: [String: CGSize], tolerance: CGFloat = 0.5) -> [String] {
        Set(one.keys).union(other.keys).sorted().compactMap { name in
            guard let first = one[name], let second = other[name] else { return "\(name): measured one way only" }
            let isSame = abs(first.width - second.width) <= tolerance && abs(first.height - second.height) <= tolerance
            return isSame ? nil : "\(name): \(first) and \(second)"
        }
    }
}

extension XCTestCase {
    /// Measures the app at each of the nine text sizes, from the default to the largest.
    ///
    /// - Parameters:
    ///   - open: Opens the app on the page with the launch arguments it is given.
    ///   - measure: Measures the page at a text size.
    @MainActor
    func atEveryTextSize(
        open: (_ arguments: [String]) -> XCUIApplication, measure: (_ app: XCUIApplication, _ category: String) throws -> Void
    ) throws {
        let sizes = NopeAppUITests.textSizeCategories
        func argument(_ category: String) -> [String] {
            ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category]
        }
        guard TextSizeRun.opensOnce else {
            for category in sizes {
                let app = open(argument(category))
                try measure(app, category)
                app.terminate()
            }
            return
        }
        let app = open(argument(sizes[0]) + ["-NopeSimulatedTextSizes"])
        for category in sizes {
            // The app does this (`SimulatedTextSize`): the first size too, so that all go the same way.
            let applied = XCTDarwinNotificationExpectation(notificationName: "com.photivra.nope.debug.simulatedTextSizeApplied")
            notify_post("com.photivra.nope.debug.simulatedTextSize." + category)
            guard XCTWaiter().wait(for: [applied], timeout: 10) == .completed else {
                return XCTFail("the app didn't change to \(category)")
            }
            waitForAStillScreen()
            try measure(app, category)
        }
        app.terminate()
    }

    /// Waits until two pictures of the screen half a second apart are the same, for at most three
    /// seconds, as `NopeAppUITests.settle()` does.
    @MainActor
    private func waitForAStillScreen() {
        var last: Data?
        for _ in 0..<6 {
            let now = XCUIScreen.main.screenshot().pngRepresentation
            if now == last { return }
            last = now
            // Fixed wait: the pause between the two pictures compared.
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    /// Runs one "every text size" test both ways, and checks that they measure the same.
    ///
    /// Skipped unless the run asks for the trial, since it takes longer than the test itself.
    ///
    /// - Parameter test: The test.
    @MainActor
    func compareBothWays(_ test: () throws -> Void) throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["NOPE_TEXT_SIZE_TRIAL"] == "1",
            "only with TEST_RUNNER_NOPE_TEXT_SIZE_TRIAL=1 (docs/TESTING.md, \"Every text size in one launch\")")
        continueAfterFailure = true
        defer { TextSizeRun.reset(opensOnce: false) }
        var runs: [[String: CGSize]] = []
        var seconds: [TimeInterval] = []
        for opensOnce in [false, true] {
            TextSizeRun.reset(opensOnce: opensOnce)
            let start = Date()
            try test()
            seconds.append(Date().timeIntervalSince(start))
            runs.append(TextSizeRun.measured)
        }
        let differences = TextSizeRun.differences(runs[0], runs[1])
        NSLog(
            "Text sizes: %ld measured, %ld differ, %.0f s with nine launches, %.0f s with one", runs[0].count, differences.count,
            seconds[0], seconds[1])
        XCTAssertFalse(runs[0].isEmpty, "nothing was measured")
        XCTAssertEqual(differences, [], "nine launches and one launch measure differently")
    }
}

/// The trial: each "every text size" test, run with nine launches and with one.
extension NopeAppUITests {
    @MainActor
    func testOneLaunchMeasuresAssistantAccess() throws {
        try compareBothWays(testAssistantAccessTitleGrowsAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresTheGuidePageNumber() throws {
        try compareBothWays(testGuidePageNumberGrowsAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresTheDetailsSwitch() throws {
        try compareBothWays(testDetailsSwitchTextsGrowAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresChooseDetails() throws {
        try compareBothWays(testChooseDetailsTextGrowsAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresTheFormatSheet() throws {
        try compareBothWays(testFormatSheetTextsGrowAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresTheVideoSwitches() throws {
        try compareBothWays(testVideoSwitchTextsGrowAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresVideoDetails() throws {
        try compareBothWays(testVideoDetailsTextsGrowAtEveryTextSize)
    }

    @MainActor
    func testOneLaunchMeasuresVideoSettings() throws {
        try compareBothWays(testVideoSettingsTextsGrowAtEveryTextSize)
    }

    /// The comparison itself: a text that differs, and one that only one way measured, are found.
    @MainActor
    func testTheTextSizeComparisonFindsADifference() {
        let one = ["a": CGSize(width: 10, height: 20), "b": CGSize(width: 10, height: 20)]
        XCTAssertEqual(TextSizeRun.differences(one, one), [])
        XCTAssertEqual(TextSizeRun.differences(one, ["a": CGSize(width: 10.4, height: 20), "b": CGSize(width: 10, height: 20)]), [])
        XCTAssertEqual(TextSizeRun.differences(one, ["a": CGSize(width: 10, height: 21), "b": CGSize(width: 10, height: 20)]).count, 1)
        XCTAssertEqual(TextSizeRun.differences(one, ["a": CGSize(width: 10, height: 20)]), ["b: measured one way only"])
    }
}

extension OverlayUITests {
    @MainActor
    func testOneLaunchMeasuresGridStyle() throws {
        try compareBothWays(testGridStyleTextGrowsAtEveryTextSize)
    }
}
