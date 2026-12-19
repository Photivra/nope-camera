import NopeCore
import SwiftUI

/// The compare view's Details page, pushed from Details in the Compare bar: the metadata of both
/// files (``ComparisonDetailsList``) with back, the "?" of Compare's Help topic and Done in its
/// bar, as every page pushed inside a sheet (docs/design/release-1.1-final.md, 19; decision 128).
/// Done closes the whole comparison, as on the pictures.
///
/// In Night Mode the back button is the night one every pushed page has
/// (``SwiftUICore/View/nightBarBack()``): red, without the system's glass, which the system draws
/// gray outside the views Night Mode's red reaches, with VoiceOver's escape and a swipe from the
/// leading edge; measured by `testCompareBarButtonsAreReadable`.
struct ComparisonDetailsPage: View {
    /// Both photos and their metadata.
    let result: PhotoComparison

    /// Closes the compare view, discarding the comparison.
    let close: () -> Void

    /// Whether Night Mode is on, for the "?".
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - result: Both photos and their metadata.
    ///   - close: Closes the compare view.
    init(result: PhotoComparison, close: @escaping () -> Void) {
        self.result = result
        self.close = close
    }

    /// The list, with its bar.
    var body: some View {
        ComparisonDetailsList(result: result)
            .navigationTitle(ComparisonText.details)
            .navigationBarTitleDisplayMode(.inline)
            .nightBarBack()
            .toolbar {
                HelpToolbarItem(screen: HelpScreen.comparison.rawValue, isNightMode: isNightMode)
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton(action: close)
                }
            }
    }
}
