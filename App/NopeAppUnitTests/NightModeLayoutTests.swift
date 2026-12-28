import SwiftUI
import Testing

@testable import NopeUI

/// Switching Night Mode, or a theme, changes colors and moves nothing: a switch row keeps the
/// same room for the system's switch and for the one the app draws, the red search field keeps
/// the room of the system's, and the Settings list is scrolled only where iPad moves it to a
/// sheet. The positions in the running app are compared by `NightModeLayoutUITests`.
@MainActor
struct NightModeLayoutTests {
    /// A switch with a long explanation, as a settings page draws it.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - width: The row's width, in points.
    ///   - size: The text size.
    /// - Returns: The row's drawing.
    private func drawing(isNightMode: Bool, width: CGFloat, size: DynamicTypeSize) throws -> UIImage {
        let row = ExplainedToggle(
            isOn: .constant(false), title: Text(verbatim: "Keep Night Mode After Astro"),
            explanation: Text(verbatim: "When Astro turns Night Mode on, it stays on after you leave Astro instead of turning off again."))
            .toggleStyle(NopeSwitchRowStyle())
            .nightModeStyle(isNightMode)
        return try #require(ImageRenderer(content: row.frame(width: width).dynamicTypeSize(size)).uiImage)
    }

    /// The row is as tall in Night Mode as in the normal look, at every width a phone or a sheet
    /// gives it, so one where a word just fits beside the switch is among them. Before the fix
    /// the label was 8 points wider beside the drawn switch and broke its lines elsewhere.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func aSwitchRowIsAsTallInNightMode(size: DynamicTypeSize) throws {
        for width in stride(from: CGFloat(240), through: 480, by: 4) {
            let normal = try drawing(isNightMode: false, width: width, size: size)
            let night = try drawing(isNightMode: true, width: width, size: size)
            #expect(normal.size == night.size, "\(width) points")
        }
    }

    /// The switch's room is the system switch's, measured by the row, else by another row, else
    /// the size measured for iOS 27. It doesn't ask which switch is drawn.
    @Test func theSwitchRoomIsTheSystemSwitchs() {
        let measured = CGSize(width: 61, height: 27)
        let remembered = CGSize(width: 51, height: 31)
        #expect(NopeSwitchRow.switchRoom(measured: measured, remembered: remembered) == measured)
        #expect(NopeSwitchRow.switchRoom(measured: measured, remembered: nil) == measured)
        #expect(NopeSwitchRow.switchRoom(measured: nil, remembered: remembered) == remembered)
        #expect(NopeSwitchRow.switchRoom(measured: nil, remembered: nil) == NopeSwitchRow.systemSwitchSize)
    }

    /// The label leaves the switch's room and the system's 8 points before it, 71 points with
    /// the system switch of iOS 27. The drawn track, narrower and taller, fits in that width and
    /// reaches 3 points past that height.
    @Test func theLabelLeavesTheSystemsRoom() {
        let room = NopeSwitchRow.systemSwitchSize
        #expect(NopeSwitchRow.trailingRoom(switchWidth: room.width) == 71)
        #expect(NightModeSwitch.trackSize.width <= room.width)
        #expect(NightModeSwitch.trackSize.height - room.height == 3)
    }

    /// The list keeps room above its rows for the red field only in Night Mode; outside it the
    /// navigation bar holds the system field.
    @Test func theListKeepsRoomForTheRedFieldOnlyInNightMode() {
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: 52) == 52)
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: 180) == 180)
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: -1) == 0)
        #expect(NightSearchable.roomAboveList(isNightMode: false, fieldHeight: 52) == 0)
    }

    /// The red field has no space above it, where the system field starts, and 8 points under
    /// it: 52 points with its 44-point capsule.
    @Test func theRedFieldStartsWhereTheSystemFieldDoes() {
        #expect(NightSearchField.spaceBelow == NopeSpace.xs)
        #expect(NightSearchField.standardHeight == NopeSize.minTarget + NopeSpace.xs)
        #expect(NightSearchField.standardHeight == 52)
    }

    /// The Settings list is scrolled back to the Night Mode row only in iPad's popover, which
    /// Night Mode replaces with a sheet; on iPhone, on a page and during a search, never.
    @Test func settingsScrollsBackOnlyWhenThePopoverBecomesASheet() {
        #expect(SettingsScreen.scrollsBackToNightMode(isInPopover: true, isOnList: true, isSearching: false))
        #expect(!SettingsScreen.scrollsBackToNightMode(isInPopover: false, isOnList: true, isSearching: false))
        #expect(!SettingsScreen.scrollsBackToNightMode(isInPopover: true, isOnList: false, isSearching: false))
        #expect(!SettingsScreen.scrollsBackToNightMode(isInPopover: true, isOnList: true, isSearching: true))
        #expect(!SettingsScreen.scrollsBackToNightMode(isInPopover: false, isOnList: false, isSearching: true))
    }

    /// The search modifier draws with either field.
    @Test func theSearchDrawsInBothModes() {
        for isNightMode in [false, true] {
            let view = Text(verbatim: "Rows")
                .nightSearchable(text: .constant(""), accessibilityName: NightSearchable.prompt, systemPrompt: NightSearchable.prompt)
                .nightModeStyle(isNightMode)
            #expect(ImageRenderer(content: view.frame(width: 360, height: 200)).uiImage != nil)
        }
    }
}
