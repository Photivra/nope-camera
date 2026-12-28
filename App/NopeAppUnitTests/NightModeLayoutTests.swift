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
    /// navigation bar holds the system field. The room is the system field's, and never less
    /// than the red field is high.
    @Test func theListKeepsTheSystemFieldsRoomInNightMode() {
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: 52, systemFieldRoom: 54) == 54)
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: 72, systemFieldRoom: 134) == 134)
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: 180, systemFieldRoom: 134) == 180)
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: 52, systemFieldRoom: nil) == 52)
        #expect(NightSearchable.roomAboveList(isNightMode: true, fieldHeight: -1, systemFieldRoom: nil) == 0)
        #expect(NightSearchable.roomAboveList(isNightMode: false, fieldHeight: 52, systemFieldRoom: 54) == 0)
    }

    /// The system field's room is the top of the safe area with the field less the top without
    /// it: 108 less 54 at the standard text size and 188 less 54 at the largest, as measured on
    /// the iPhone 18 Pro Simulator. Before Night Mode has shown the bar alone, 54 stands for it.
    @Test func theSystemFieldsRoomIsMeasured() {
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: 108, insetWithoutSystemField: 54, remembered: 10, isAccessibilitySize: false) == 54)
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: 188, insetWithoutSystemField: 54, remembered: nil, isAccessibilitySize: true) == 134)
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: 188, insetWithoutSystemField: nil, remembered: nil, isAccessibilitySize: true) == 134)
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: 120, insetWithoutSystemField: 60, remembered: nil, isAccessibilitySize: false) == 60)
    }

    /// Without a measurement the room is the one remembered for the text size; else 54 at the
    /// standard sizes, and not known at the accessibility sizes. A measurement of no room (the
    /// system field not in the bar yet) counts as none.
    @Test func withoutAMeasurementTheSystemFieldsRoomIsRememberedOrAssumed() {
        for isAccessibilitySize in [false, true] {
            #expect(
                NightSearchable.systemFieldRoom(
                    insetWithSystemField: nil, insetWithoutSystemField: 54, remembered: 61,
                    isAccessibilitySize: isAccessibilitySize) == 61)
            #expect(
                NightSearchable.systemFieldRoom(
                    insetWithSystemField: 54, insetWithoutSystemField: 54, remembered: 61,
                    isAccessibilitySize: isAccessibilitySize) == 61)
        }
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: nil, insetWithoutSystemField: nil, remembered: nil, isAccessibilitySize: false)
                == NightSearchable.assumedSystemFieldRoom)
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: 54, insetWithoutSystemField: nil, remembered: nil, isAccessibilitySize: false) == 54)
        #expect(
            NightSearchable.systemFieldRoom(
                insetWithSystemField: nil, insetWithoutSystemField: nil, remembered: nil, isAccessibilitySize: true) == nil)
        #expect(NightSearchable.assumedBarHeight == 54)
        #expect(NightSearchable.assumedSystemFieldRoom == 54)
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
