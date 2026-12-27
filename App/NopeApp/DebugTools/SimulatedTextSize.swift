#if DEBUG
// Debug-only: changes the text size while the app runs, which XCTest can only choose at launch.
// Compiled only in the Debug configuration.

import UIKit
import notify

/// Gives the app's window scenes a text size each time a UI test posts a size's notification, while
/// the app was launched with `-NopeSimulatedTextSizes`, so that a test measures every text size in
/// one launch (docs/TESTING.md, "Every text size in one launch"). The size is a trait override on
/// the scene, which its windows, sheets and popovers inherit.
///
/// Every list is then scrolled to its top, where it is when the app opens at that size, and
/// ``appliedName`` is posted for the test.
@MainActor
enum SimulatedTextSize {
    /// The launch argument: `-NopeSimulatedTextSizes`.
    static let argument = "-NopeSimulatedTextSizes"

    /// The start of the notification a UI test posts; the size's name follows, such as
    /// `AccessibilityXL`. The UI tests use the same string (`TextSizeInOneLaunchUITests.swift`).
    static let notificationPrefix = "com.photivra.nope.debug.simulatedTextSize."

    /// The notification the app posts once the size is applied.
    static let appliedName = "com.photivra.nope.debug.simulatedTextSizeApplied"

    /// The sizes a test can ask for, by the end of their category's name.
    static let names = [
        "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL",
        "AccessibilityXXXL",
    ]

    /// Applies each size asked for, for as long as the task runs.
    static func run() async {
        guard ProcessInfo.processInfo.arguments.contains(argument) else { return }
        let sizes = AsyncStream<String> { continuation in
            var registered: [Int32] = []
            for name in names {
                var token: Int32 = 0
                let status = notify_register_dispatch(notificationPrefix + name, &token, .main) { _ in continuation.yield(name) }
                if status == UInt32(NOTIFY_STATUS_OK) { registered.append(token) }
            }
            let tokens = registered
            continuation.onTermination = { _ in tokens.forEach { notify_cancel($0) } }
        }
        for await name in sizes {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { scene in
                scene.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + name)
                return scene.windows
            }
            windows.forEach { $0.layoutIfNeeded() }
            // The lists size their rows again over the next frames, which moves them.
            try? await Task.sleep(for: .milliseconds(300))
            windows.forEach(scrollToTheTop)
            notify_post(appliedName)
        }
    }

    /// Scrolls every list and scroll view inside a view to its top.
    ///
    /// - Parameter view: The view.
    private static func scrollToTheTop(_ view: UIView) {
        if let scrollView = view as? UIScrollView {
            scrollView.setContentOffset(
                CGPoint(x: scrollView.contentOffset.x, y: -scrollView.adjustedContentInset.top), animated: false)
        }
        view.subviews.forEach(scrollToTheTop)
    }
}
#endif
