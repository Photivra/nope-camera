import UIKit
import XCTest

/// The two text findings the maintainer set aside on an iPhone Duo on 2027-01-01, each while the test itself
/// measures the text (docs/TESTING.md, "Two text findings set aside on an iPhone Duo").
extension NopeAppUITests {
    /// Whether a finding is "Text clipped" on the Assistant Access page's sentence on what the setting
    /// covers (``assistantAccessScope``), on a closed iPhone Duo, while its frame is as high as its lines need.
    ///
    /// - Parameters:
    ///   - type: The finding's type.
    ///   - label: The text of the element it names, or `nil` without one.
    ///   - isOpenDuo: Whether the iPhone Duo is open; `nil` on another device (``isOpenDuo(displays:window:)``).
    ///   - height: The height of the text's frame, in points.
    ///   - needed: The height its lines need in that width, in points.
    static func isApprovedClippedScope(
        _ type: XCUIAccessibilityAuditType, label: String?, isOpenDuo: Bool?, height: CGFloat, needed: CGFloat
    ) -> Bool {
        type == .textClipped && label == assistantAccessScope && isOpenDuo == false && height >= needed
    }

    /// The rule of ``isApprovedClippedScope(_:label:isOpenDuo:height:needed:)`` at the default text size.
    @MainActor
    func isApprovedClippedScope(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .textClipped, let element = issue.currentElement else { return false }
        let frame = element.frame
        let needed = Self.wholeHeight(
            of: element.label, style: .body, size: UIContentSizeCategory.large.rawValue, width: frame.width
        ).height
        let isApproved = Self.isApprovedClippedScope(
            issue.auditType, label: element.label,
            isOpenDuo: Self.isOpenDuo(displays: XCUIScreen.screens.count, window: app.windows.firstMatch.frame.size),
            height: frame.height, needed: needed)
        if isApproved { NSLog("The assistants text on the closed Duo is %.1f high and needs %.1f", frame.height, needed) }
        return isApproved
    }

    /// Whether a finding is the Dynamic Type finding that names no element, the first in its audit, on the
    /// Video page of an open iPhone Duo while the Watch Haptics row is on screen.
    ///
    /// - Parameters:
    ///   - type: The finding's type.
    ///   - namesElement: Whether the finding names an element.
    ///   - isOpenDuo: Whether the iPhone Duo is open; `nil` on another device.
    ///   - showsWatchHaptics: Whether the Video page's Watch Haptics row is on screen.
    ///   - earlier: How many findings were set aside by this rule before, in the same audit.
    static func isApprovedWatchHapticsFinding(
        _ type: XCUIAccessibilityAuditType, namesElement: Bool, isOpenDuo: Bool?, showsWatchHaptics: Bool, earlier: Int
    ) -> Bool {
        type == .dynamicType && !namesElement && isOpenDuo == true && showsWatchHaptics && earlier == 0
    }

    /// Whether the Video page is open with its Watch Haptics row whole on screen.
    @MainActor
    func showsWatchHapticsRow(_ app: XCUIApplication) -> Bool {
        let row = app.descendants(matching: .any)["settings.video.watchHaptics"].firstMatch
        return app.navigationBars["Video"].exists && row.exists && settingsListFrame(app).contains(row.frame)
    }

    /// The title and the value of the Watch Haptics row are whole, and higher at the default text size than at
    /// the smallest and at the largest regular size than at the default: what stands in for the finding set
    /// aside on an open iPhone Duo.
    @MainActor
    func assertTheWatchHapticsRowGrows(file: StaticString = #filePath, line: UInt = #line) {
        var heights: [String: [CGFloat]] = [:]
        for size in ["XS", "L", "XXXL"] {
            let category = UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + size)
            let app = launchOnSettingsPage(
                "manual", page: "settings.video", title: "Video",
                extraArguments: ["-NopeSimulatedVideo", "-UIPreferredContentSizeCategoryName", category.rawValue], file: file, line: line)
            let row = settingsElement(app, "settings.video.watchHaptics")
            settle()
            for name in ["Watch Haptics", "On"] {
                let text = row.staticTexts[name].firstMatch
                XCTAssertTrue(text.exists, "\(name) at \(size)", file: file, line: line)
                guard text.exists else { continue }
                assertHoldsItsWholeText(text, name, style: .body, category: category, in: app, file: file, line: line)
                heights[name, default: []].append(text.frame.height)
            }
            app.terminate()
        }
        for (name, measured) in heights {
            NSLog("%@ at the smallest, default and largest regular size: %@", name, "\(measured)")
            XCTAssertTrue(
                measured.count == 3 && measured[0] < measured[1] && measured[1] < measured[2], "\(name) doesn't grow: \(measured)",
                file: file, line: line)
        }
        XCTAssertEqual(heights.count, 2, "the title and the value", file: file, line: line)
    }
}

/// Tests of the two rules.
final class ApprovedDuoTextFindingsTests: XCTestCase {
    /// Only "Text clipped", only on the one sentence, only on a closed iPhone Duo, only while it is whole.
    func testOnlyTheWholeAssistantsTextOnAClosedDuoIsSetAside() {
        func isApproved(
            _ type: XCUIAccessibilityAuditType = .textClipped, _ label: String? = NopeAppUITests.assistantAccessScope,
            isOpen: Bool? = false, height: CGFloat = 182
        ) -> Bool {
            NopeAppUITests.isApprovedClippedScope(type, label: label, isOpenDuo: isOpen, height: height, needed: 154)
        }
        XCTAssertTrue(isApproved())
        XCTAssertTrue(isApproved(height: 154))
        XCTAssertFalse(isApproved(height: 153), "a cut text fails")
        XCTAssertFalse(isApproved(isOpen: true))
        XCTAssertFalse(isApproved(isOpen: nil), "another device")
        XCTAssertFalse(isApproved(.textClipped, nil), "no element")
        XCTAssertFalse(isApproved(.textClipped, NopeAppUITests.assistantAccessPresetNames))
        for type: XCUIAccessibilityAuditType in [.contrast, .dynamicType, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(isApproved(type), "\(type.rawValue)")
        }
    }

    /// Only the first Dynamic Type finding of an audit, without an element, while the row is on screen.
    func testOnlyOneUnnamedFindingBesideWatchHapticsOnAnOpenDuoIsSetAside() {
        func isApproved(
            _ type: XCUIAccessibilityAuditType = .dynamicType, namesElement: Bool = false, isOpen: Bool? = true, shows: Bool = true,
            earlier: Int = 0
        ) -> Bool {
            NopeAppUITests.isApprovedWatchHapticsFinding(
                type, namesElement: namesElement, isOpenDuo: isOpen, showsWatchHaptics: shows, earlier: earlier)
        }
        XCTAssertTrue(isApproved())
        XCTAssertFalse(isApproved(earlier: 1), "a second one fails")
        XCTAssertFalse(isApproved(namesElement: true))
        XCTAssertFalse(isApproved(isOpen: false))
        XCTAssertFalse(isApproved(isOpen: nil), "another device")
        XCTAssertFalse(isApproved(shows: false), "another page, or the row isn't on screen")
        for type: XCUIAccessibilityAuditType in [.contrast, .textClipped, .hitRegion, .elementDetection, .trait] {
            XCTAssertFalse(isApproved(type), "\(type.rawValue)")
        }
    }
}
