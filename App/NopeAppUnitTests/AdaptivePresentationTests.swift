import SwiftUI
import Testing

@testable import NopeUI

/// Which style Settings and the format details open in (``AdaptivePresentation``).
@MainActor
struct AdaptivePresentationTests {
    typealias Presentation = AdaptivePresentation<EmptyView>

    @Test func opensAsAPopoverInARegularWidthWhereOffered() {
        #expect(Presentation.style(isRegularWidth: true, offersPopovers: true, prefersSheet: false) == .popover)
    }

    @Test(arguments: [true, false])
    func opensAsASheetWherePopoversAreNotOffered(isRegularWidth: Bool) {
        #expect(Presentation.style(isRegularWidth: isRegularWidth, offersPopovers: false, prefersSheet: false) == .sheet)
    }

    @Test func opensAsASheetInACompactWidth() {
        #expect(Presentation.style(isRegularWidth: false, offersPopovers: true, prefersSheet: false) == .sheet)
    }

    @Test func opensAsASheetWhereOneIsPreferred() {
        #expect(Presentation.style(isRegularWidth: true, offersPopovers: true, prefersSheet: true) == .sheet)
    }

    @Test func popoversAreNotOfferedByDefault() {
        #expect(!EnvironmentValues().offersPopovers)
    }
}
