import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The presenter that opens the system's color picker from a whole Custom Colors row
/// (`App/NopeUI/Logic/ColorPickerPresenter.swift`; docs/design/release-1.2.md, 9.2): it passes
/// the row's name, the stored color and the pick callback through unchanged, and no presenter is
/// set unless the app sets one.
@MainActor
struct ColorPickerPresenterTests {
    /// What a presenter was called with.
    @MainActor final class Calls {
        var titles: [String] = []
        var colors: [NopeRGB] = []
        var onPick: (@MainActor @Sendable (NopeRGB) -> Void)?
    }

    @Test func passesTheTitleTheColorAndThePickThrough() {
        let calls = Calls()
        let presenter = ColorPickerPresenter { [calls] title, current, onPick in
            calls.titles.append(title)
            calls.colors.append(current)
            calls.onPick = onPick
        }
        let picked = Calls()
        presenter(title: "Background", current: NopeRGB(red: 32, green: 64, blue: 96)) { [picked] in
            picked.colors.append($0)
        }
        #expect(calls.titles == ["Background"])
        #expect(calls.colors == [NopeRGB(red: 32, green: 64, blue: 96)])
        calls.onPick?(NopeRGB(red: 1, green: 2, blue: 3))
        #expect(picked.colors == [NopeRGB(red: 1, green: 2, blue: 3)])
    }

    @Test func noPresenterIsSetByDefault() {
        #expect(EnvironmentValues().colorPickerPresenter == nil)
    }
}
