import NopeCore
import SwiftUI

/// The system share sheet for a share's staged files (issue #132; docs/design/release-1.1.md,
/// 7.3 and 7.7), anchored to the view it is the background of: on iPad it points at Share….
///
/// The sheet is the system's. The actions removed from it are decision 38 of docs/plans/1.1.0.md
/// (``excludedActivityTypes``): Copy, because the app has no clipboard action; Save Image, which
/// would save a second copy to Photos; Assign to Contact; and Print. The sheet isn't red in Night
/// Mode, like the system keyboard. When it closes, finished or canceled, ``ShareSheetAnchor/close``
/// runs: the app doesn't know what the receiving app did (7.7). The share also ends, and the sheet
/// goes, when the app goes to the background (``ShareButton``), so the privacy cover shows in the
/// app switcher's snapshot instead of the sheet; a brief inactive state leaves it open.
///
/// Debug hook (docs/plans/1.1.0.md, 3.9): in a Debug build the sheet holds one hidden element,
/// `share.sheet.record`, whose label lists the file names and the removed actions, so a UI test
/// can assert what was presented without driving the system's sheet.
struct ShareSheetAnchor: UIViewControllerRepresentable {
    /// The actions removed from the sheet (decision 38).
    static let excludedActivityTypes: [UIActivity.ActivityType] = [
        .copyToPasteboard, .saveToCameraRoll, .assignToContact, .print,
    ]

    /// The files to share, or `nil` while no sheet is wanted.
    let urls: [URL]?

    /// Called once when the sheet closes, finished or canceled.
    let close: () -> Void

    /// Creates the anchor.
    ///
    /// - Parameters:
    ///   - urls: The files to share, or `nil` while no sheet is wanted.
    ///   - close: Called once when the sheet closes, finished or canceled.
    init(urls: [URL]?, close: @escaping () -> Void) {
        self.urls = urls
        self.close = close
    }

    /// Makes the anchor: an empty view controller the sheet is presented from.
    ///
    /// - Parameter context: The representable's context.
    /// - Returns: The anchor.
    func makeUIViewController(context: Context) -> AnchorController {
        let controller = AnchorController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        controller.view.accessibilityElementsHidden = true
        return controller
    }

    /// Presents the sheet when files arrive, and closes it when they are taken away.
    ///
    /// - Parameters:
    ///   - controller: The anchor.
    ///   - context: The representable's context.
    func updateUIViewController(_ controller: AnchorController, context: Context) {
        controller.close = close
        if let urls {
            controller.present(urls)
        } else {
            controller.dismissSheet()
        }
    }

    /// The view controller the sheet is presented from.
    final class AnchorController: UIViewController {
        /// Called when the sheet closes.
        var close: () -> Void = {}

        /// The files of the sheet shown or waiting to be shown.
        private var shownURLs: [URL]?

        /// The sheet, while it is shown.
        private weak var sheet: UIActivityViewController?

        /// Presents the sheet for some files, once: when the viewer is still presenting
        /// something that is going away (a step, a confirmation), after it has gone.
        ///
        /// - Parameter urls: The files.
        func present(_ urls: [URL]) {
            guard shownURLs != urls else { return }
            shownURLs = urls
            presentWhenFree(urls, attempts: 20)
        }

        /// Presents the sheet when nothing else is presented from this screen, trying again a
        /// few times while another presentation finishes going away.
        ///
        /// - Parameters:
        ///   - urls: The files.
        ///   - attempts: How many more times to try.
        private func presentWhenFree(_ urls: [URL], attempts: Int) {
            guard shownURLs == urls else { return }
            guard view.window != nil, presentedViewController == nil, parent?.presentedViewController == nil else {
                guard attempts > 0 else {
                    // Never shown: the share ends, and its files are removed.
                    finish()
                    return
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                    self?.presentWhenFree(urls, attempts: attempts - 1)
                }
                return
            }
            let sheet = UIActivityViewController(activityItems: urls, applicationActivities: nil)
            sheet.excludedActivityTypes = ShareSheetAnchor.excludedActivityTypes
            sheet.popoverPresentationController?.sourceView = view
            sheet.popoverPresentationController?.sourceRect = view.bounds
            sheet.completionWithItemsHandler = { [weak self] _, _, _, _ in self?.finish() }
            #if DEBUG
                sheet.view.addSubview(Self.record(of: urls))
            #endif
            self.sheet = sheet
            present(sheet, animated: true)
        }

        /// Closes the sheet when the share was ended another way (the viewer closed).
        func dismissSheet() {
            guard shownURLs != nil else { return }
            shownURLs = nil
            sheet?.dismiss(animated: false)
        }

        /// Reports that the sheet closed, once.
        private func finish() {
            guard shownURLs != nil else { return }
            shownURLs = nil
            close()
        }

        #if DEBUG
            /// The debug hook: a hidden element whose label lists the file names and the removed
            /// actions, such as `8F3K2QXD.heic | excluded: com.apple.UIKit.activity.CopyToPasteboard, …`.
            ///
            /// - Parameter urls: The files.
            /// - Returns: The element.
            static func record(of urls: [URL]) -> UIView {
                let record = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
                record.isAccessibilityElement = true
                record.accessibilityIdentifier = "share.sheet.record"
                record.accessibilityLabel =
                    urls.map(\.lastPathComponent).joined(separator: ", ") + " | excluded: "
                    + ShareSheetAnchor.excludedActivityTypes.map(\.rawValue).joined(separator: ", ")
                return record
            }
        #endif
    }
}
