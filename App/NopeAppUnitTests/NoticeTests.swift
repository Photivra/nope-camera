import Foundation
@testable import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// The shared parts of notices (issue #221, part 1; docs/design/release-1.1-final.md, 3.2 and
/// 3.5; docs/design/NOTICES.md): each severity's symbol, color and spoken word, and the action
/// row's stacking rule.
struct NoticeTests {
    // MARK: - Severities

    @Test func severitiesAreTheThreeOfDecision92() {
        #expect(NoticeSeverity.allCases == [.information, .warning, .failure])
    }

    @Test func eachSeverityHasItsOwnSymbol() {
        #expect(NoticeSeverity.information.systemImage == "info.circle")
        #expect(NoticeSeverity.warning.systemImage == "exclamationmark.triangle.fill")
        #expect(NoticeSeverity.failure.systemImage == "exclamationmark.octagon.fill")
        // Three shapes, so a severity never rests on color alone.
        #expect(Set(NoticeSeverity.allCases.map(\.systemImage)).count == NoticeSeverity.allCases.count)
    }

    @Test func eachSeverityHasItsColorToken() {
        #expect(NoticeSeverity.information.color == NopeColor.label)
        #expect(NoticeSeverity.warning.color == NopeColor.warning)
        #expect(NoticeSeverity.failure.color == NopeColor.destructive)
        #expect(NoticeSeverity.information.markFill == nil)
        #expect(NoticeSeverity.warning.markFill == NopeColor.warningFill)
        #expect(NoticeSeverity.failure.markFill == NopeColor.stopFill)
    }

    /// Worked out with the WCAG 2.2 formula: each mark at least 3:1 on the solid black backing
    /// (1.4.11), the failure's red about 7:1 as the design calculated, and the black symbol on each
    /// filled square at least 7:1.
    @Test func marksMeetContrast() {
        for severity in NoticeSeverity.allCases {
            #expect(DesignTokensTests.contrast(severity.color, NopeColor.panel) >= 3, "\(severity)")
        }
        let failure = DesignTokensTests.contrast(NoticeSeverity.failure.color, NopeColor.panel)
        #expect(failure > 6.5 && failure < 8, "the failure red on black: \(failure)")
        for fill in NoticeSeverity.allCases.compactMap(\.markFill) {
            #expect(DesignTokensTests.contrast(NopeColor.markInk, fill) >= 7)
        }
    }

    @Test func onlyAFailureTakesFocusAndHasTheNotSavedHaptic() {
        #expect(NoticeSeverity.failure.takesFocus)
        #expect(!NoticeSeverity.warning.takesFocus)
        #expect(!NoticeSeverity.information.takesFocus)
        #expect(NoticeSeverity.failure.haptic == NopeHaptic.notSaved)
        #expect(NoticeSeverity.warning.haptic == nil)
        #expect(NoticeSeverity.information.haptic == nil)
    }

    @Test func eachSeveritySaysItsWordFirst() {
        #expect(NoticeSeverity.information.spokenLabel("Location On") == "Location On")
        #expect(NoticeSeverity.warning.spokenLabel("Storage Low") == "Warning. Storage Low")
        #expect(NoticeSeverity.failure.spokenLabel("Photo Not Saved") == "Not done. Photo Not Saved")
    }

    @Test func aBannersOutlineFollowsTheSeverityIncreaseContrastAndNightMode() {
        for severity in NoticeSeverity.allCases {
            let outline = { (night: Bool, contrast: Bool, standard: Bool) in
                NoticeBanner.outline(for: severity, isNightMode: night, increaseContrast: contrast, isStandardTheme: standard)
            }
            #expect(outline(false, false, true) == severity.color)
            #expect(outline(false, true, true) == NopeColor.label)
            #expect(outline(false, false, false) == NopeColor.label, "a theme: the text color")
            #expect(outline(true, false, true) == NopeColor.nightInk)
            #expect(outline(true, true, false) == NopeColor.nightInk)
        }
    }

    @Test func increaseContrastsLookIsTheSettingOrTheGallerysSample() {
        #expect(!NoticeContrast.isIncreased(.standard, drawsIncreased: false))
        #expect(NoticeContrast.isIncreased(.increased, drawsIncreased: false))
        #expect(NoticeContrast.isIncreased(.standard, drawsIncreased: true), "the gallery's sample")
        #expect(NoticeContrast.isIncreased(.increased, drawsIncreased: true))
        #expect(!EnvironmentValues().drawsIncreasedContrast, "the app never draws the sample")
    }

    // MARK: - Arrival

    @Test func aNoticeArrivesTheFirstTimeItAppears() {
        #expect(NoticeArrival.arrives(identity: "Photo Not Saved", lastArrived: nil, announces: true))
    }

    /// A row of a lazy list appears again each time it scrolls back into view; that isn't a new
    /// notice (design 3.2: announced once).
    @Test func aNoticeAppearingAgainWithTheSameTextDoesntArriveAgain() {
        #expect(!NoticeArrival.arrives(identity: "Photo Not Saved", lastArrived: "Photo Not Saved", announces: true))
    }

    @Test func aNoticeWhoseTextChangesArrivesAgain() {
        #expect(NoticeArrival.arrives(identity: "No Photo Taken", lastArrived: "Photo Not Saved", announces: true))
    }

    @Test func aNoticeWhoseOwnerAnnouncesItNeverArrives() {
        #expect(!NoticeArrival.arrives(identity: "Photo Not Saved", lastArrived: nil, announces: false))
        #expect(!NoticeArrival.arrives(identity: "No Photo Taken", lastArrived: "Photo Not Saved", announces: false))
    }

    @Test func aBannerAnnouncesByDefaultAndACardLeavesItToItsOwner() {
        #expect(NoticeBanner(severity: .failure, title: "Photo Not Saved").announces)
        #expect(!NoticeBanner(severity: .failure, title: "Photo Not Saved", announces: false).announces)
        #expect(!NoticeCard(severity: .warning, title: "Lock Screen Camera Not Updated").announces)
        #expect(NoticeCard(severity: .warning, title: "Lock Screen Camera Not Updated", announces: true).announces)
    }

    // MARK: - The action row

    @Test func actionsSitSideBySideWhenTheyFit() {
        // 100 + 12 + 80 = 192.
        #expect(!NoticeActionRow.stacks(widths: [100, 80], available: 192, isAccessibilitySize: false))
        #expect(!NoticeActionRow.stacks(widths: [100, 80], available: 300, isAccessibilitySize: false))
        #expect(!NoticeActionRow.stacks(widths: [100, 80], available: nil, isAccessibilitySize: false))
    }

    @Test func actionsStackWhenTheyDontFit() {
        #expect(NoticeActionRow.stacks(widths: [100, 80], available: 191, isAccessibilitySize: false))
        #expect(NoticeActionRow.spacing == NopeSpace.s)
    }

    @Test func actionsStackAtAccessibilitySizes() {
        #expect(NoticeActionRow.stacks(widths: [40, 40], available: 1000, isAccessibilitySize: true))
        #expect(NoticeActionRow.stacks(widths: [40, 40], available: nil, isAccessibilitySize: true))
    }

    @Test func oneActionNeverStacks() {
        #expect(!NoticeActionRow.stacks(widths: [500], available: 100, isAccessibilitySize: false))
        #expect(!NoticeActionRow.stacks(widths: [500], available: 100, isAccessibilitySize: true))
        #expect(!NoticeActionRow.stacks(widths: [], available: 100, isAccessibilitySize: false))
    }

    // MARK: - The primary action

    @Test func aRunningActionSaysItsRunningWordsAndCantBeTapped() {
        let idle = NoticeAction("Try Again", runningTitle: "Trying…") {}
        #expect(idle.shownTitle == "Try Again")
        #expect(idle.canPerform)
        let running = NoticeAction("Try Again", runningTitle: "Trying…", isRunning: true) {}
        #expect(running.shownTitle == "Trying…")
        #expect(!running.canPerform)
        let disabled = NoticeAction("Try Again", isEnabled: false) {}
        #expect(!disabled.canPerform)
        let noRunningWords = NoticeAction("Open Settings", isRunning: true) {}
        #expect(noRunningWords.shownTitle == "Open Settings")
    }

    @Test func actionsAreEmptyOnlyWithoutBoth() {
        #expect(NoticeActions(primary: nil, learnMore: nil).isEmpty)
        #expect(!NoticeActions(primary: nil, learnMore: HelpScreen.warning.rawValue).isEmpty)
        #expect(!NoticeActions(primary: NoticeAction("Try Again") {}, learnMore: nil).isEmpty)
    }

    @Test func dismissIsNamedDismiss() {
        #expect(NoticeDismissButton.title == "Dismiss")
    }

    @Test func aLineOnThePictureIsAtMost480PointsWide() {
        #expect(NopeSize.noticeLineMaxWidth == 480)
    }
}

/// The hint drawn with and without its close button: a short hint's symbol and words are centered
/// on the button, and a longer one makes the card taller.
@MainActor
struct NoticeHintLayoutTests {
    /// A drawn hint.
    struct Drawing {
        /// Red, green, blue and alpha of each pixel, row by row from the top.
        let bytes: [UInt8]
        /// The size, in pixels.
        let width: Int, height: Int
    }

    /// The drawing's pixels per point.
    static let scale: CGFloat = 3

    /// The card's vertical padding, both edges together, in points.
    static let padding = NopeSpace.xs * 2

    /// Draws a hint at a width, in Night Mode, whose backing is a solid color.
    ///
    /// The hint is drawn in a window, as the app shows it, not with `ImageRenderer`: on iOS 26.5
    /// that leaves out a view with `accessibilityFocused(_:)`, which ``NoticeArrival`` puts on the
    /// symbol and the words (measured: 0 pixels of ink with it, 7690 without it).
    static func draw(
        _ sentence: String, width: CGFloat = 360, size: DynamicTypeSize = .large, isClosable: Bool = true
    ) -> Drawing? {
        let hint = NoticeHint(
            systemImage: "hand.raised", sentence: sentence, announces: false, dismiss: isClosable ? {} : nil
        )
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.isNightMode, true)
        .environment(\.dynamicTypeSize, size)
        let controller = UIHostingController(rootView: hint)
        controller.safeAreaRegions = []
        controller.view.backgroundColor = .clear
        let height = controller.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let window = (NightModeViewfinderTests.FramedWindowMaker() as any NightModeViewfinderTests.FramedWindowMaking)
            .makeWindow(frame: bounds)
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        CATransaction.flush()
        let pixelWidth = Int((width * scale).rounded(.up)), pixelHeight = Int((height * scale).rounded(.up))
        guard pixelWidth > 0, pixelHeight > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: pixelWidth * pixelHeight * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: pixelWidth, height: pixelHeight, bitsPerComponent: 8,
                bytesPerRow: pixelWidth * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            // UIKit draws from the top down.
            context.translateBy(x: 0, y: CGFloat(pixelHeight))
            context.scaleBy(x: scale, y: -scale)
            // The layers, not `drawHierarchy(in:afterScreenUpdates:)`: that draws nothing in the
            // `xctest` process, which has no app and no window scene.
            controller.view.layer.render(in: context)
            return true
        }
        guard drawn else { return nil }
        return Drawing(bytes: bytes, width: pixelWidth, height: pixelHeight)
    }

    /// The middle of the symbol's ink, in points from the card's top. The symbol is looked for in
    /// the 24 points after the card's leading padding; ink is a pixel with a bright red channel,
    /// which the text color has in every appearance.
    static func symbolMiddle(_ drawing: Drawing) -> CGFloat? {
        let columns = Int(NopeSpace.s * scale)..<Int((NopeSpace.s + 24) * scale)
        let rows = (0..<drawing.height).filter { y in
            columns.contains { x in drawing.bytes[(y * drawing.width + x) * 4] > 128 }
        }
        guard let first = rows.first, let last = rows.last else { return nil }
        return CGFloat(first + last + 1) / 2 / scale
    }

    @Test func aShortHintIsCenteredOnItsCloseButton() throws {
        let drawing = try #require(Self.draw(SteadyHint.text))
        let height = CGFloat(drawing.height) / Self.scale
        #expect(abs(height - (NopeSize.minTarget + Self.padding)) <= 1, "one line: as tall as the button's target")
        let middle = try #require(Self.symbolMiddle(drawing))
        // The symbol sits on the text's baseline, so its ink is not exactly at the line's middle.
        #expect(abs(middle - height / 2) <= 2, "\(middle) of \(height)")
    }

    @Test func aLongHintMakesTheCardTaller() throws {
        let drawing = try #require(Self.draw(SteadyHint.text, width: 240, size: .accessibility3))
        let height = CGFloat(drawing.height) / Self.scale
        #expect(height > NopeSize.minTarget + Self.padding + 1, "\(height)")
    }

    @Test func aHintWithoutACloseButtonIsAsTallAsItsWords() throws {
        let drawing = try #require(Self.draw(SteadyHint.text, isClosable: false))
        #expect(CGFloat(drawing.height) / Self.scale < NopeSize.minTarget + Self.padding)
    }
}
