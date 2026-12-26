import SwiftUI
import Testing

@testable import NopeUI

/// Where Settings and the format details open as a popover and where as a sheet
/// (``AdaptivePresentation``).
@MainActor
struct AdaptivePresentationTests {
    typealias Presentation = AdaptivePresentation<EmptyView>

    @Test func aRegularWidthWindowOnIPadHasAPopover() {
        #expect(Presentation.style(isRegularWidth: true, offersPopovers: true, prefersSheet: false) == .popover)
    }

    /// The unfolded iPhone Duo: iPad's width class, but no room for iPad's popover.
    @Test(arguments: [true, false])
    func anIPhoneHasASheetWhateverItsWidth(_ isRegularWidth: Bool) {
        #expect(Presentation.style(isRegularWidth: isRegularWidth, offersPopovers: false, prefersSheet: false) == .sheet)
    }

    @Test func aCompactWindowOnIPadHasASheet() {
        #expect(Presentation.style(isRegularWidth: false, offersPopovers: true, prefersSheet: false) == .sheet)
    }

    /// Night Mode asks for the sheet.
    @Test func aPreferredSheetIsASheetOnIPadToo() {
        #expect(Presentation.style(isRegularWidth: true, offersPopovers: true, prefersSheet: true) == .sheet)
    }

    /// A sheet unless the app says otherwise.
    @Test func popoversAreNotOfferedByDefault() {
        #expect(!EnvironmentValues().offersPopovers)
    }
}
