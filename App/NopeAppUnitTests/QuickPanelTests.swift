import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The quick menu's tile values and the measurements behind its column count
/// (docs/design/BUILD-SPEC.md, 3.6).
@MainActor
struct QuickPanelTests {
    /// Lays out words the way text wraps: greedily between words, and a word wider than the
    /// line broken between characters. Returns the widest line.
    ///
    /// - Parameters:
    ///   - words: Each word's width, in characters.
    ///   - offered: The width offered, in points.
    ///   - character: Each character's width, in points.
    static func laidOutWidth(words: [Int], offered: CGFloat, character: CGFloat = 7) -> CGFloat {
        let space = character
        var widest: CGFloat = 0
        var line: CGFloat = 0
        for word in words {
            var remaining = CGFloat(word) * character
            let needed = line == 0 ? remaining : line + space + remaining
            if needed <= offered {
                line = needed
                widest = max(widest, line)
                continue
            }
            if line > 0 { widest = max(widest, line) }
            line = 0
            // A word wider than the line fills whole lines with characters.
            let perLine = max(floor(offered / character), 1) * character
            while remaining > offered {
                widest = max(widest, perLine)
                remaining -= perLine
            }
            line = remaining
            widest = max(widest, line)
        }
        return widest
    }

    /// The word-safe width of words, as the grid works it out.
    static func wordSafeWidth(_ words: [Int], character: CGFloat = 7) -> CGFloat {
        let single = laidOutWidth(words: words, offered: .infinity, character: character)
        return QuickTileMetrics.wordSafeWidth(singleLineWidth: single, characterWidth: character * 2) { offered in
            laidOutWidth(words: words, offered: offered, character: character)
        }
    }

    @Test func wordSafeWidthIsTheLongestWord() {
        // "Kurze Verschlusszeit": the longest word, not the whole name, and not less.
        #expect(Self.wordSafeWidth([5, 14]) == 98)
        // "Close-Up", one word: its whole width.
        #expect(Self.wordSafeWidth([8]) == 56)
        // "Night Mode": the longer of two words.
        #expect(Self.wordSafeWidth([5, 4]) == 35)
        // Three words, the longest last.
        #expect(Self.wordSafeWidth([2, 3, 9]) == 63)
    }

    @Test func wordSafeWidthIsNeverNarrowerThanTheLongestWord() {
        for words in [[1], [3, 3], [12, 1, 1], [1, 12], [4, 4, 4, 4], [20], [2, 18, 2]] {
            let longest = CGFloat(words.max()!) * 7
            #expect(Self.wordSafeWidth(words) >= longest)
        }
    }

    @Test func wordSafeWidthStopsAtATinyWidth() {
        #expect(QuickTileMetrics.wordSafeWidth(singleLineWidth: 10, characterWidth: 20) { $0 } == 10)
        #expect(QuickTileMetrics.wordSafeWidth(singleLineWidth: 0, characterWidth: 0) { $0 } == 0)
    }

    @Test func columnCountDropsWhenATileDoesNotFit() {
        // 327 points at 8-point gaps: three columns of 103.67, two of 159.5.
        #expect(QuickTileMetrics.columnCount(requiredWidths: [60, 100, 90], width: 327, spacing: 8) == 3)
        #expect(QuickTileMetrics.columnCount(requiredWidths: [60, 120], width: 327, spacing: 8) == 2)
        #expect(QuickTileMetrics.columnCount(requiredWidths: [200], width: 327, spacing: 8) == 1)
        #expect(QuickTileMetrics.columnCount(requiredWidths: [400], width: 327, spacing: 8) == 1)
        #expect(QuickTileMetrics.columnCount(requiredWidths: [], width: 327, spacing: 8) == 3)
    }

    @Test func columnWidthShareTheWidth() {
        #expect(QuickTileMetrics.columnWidth(columns: 3, width: 316, spacing: 8) == 100)
        #expect(QuickTileMetrics.columnWidth(columns: 1, width: 50, spacing: 8) == 50)
        #expect(QuickTileMetrics.columnWidth(columns: 0, width: 50, spacing: 8) == 50)
        #expect(QuickTileMetrics.columnWidth(columns: 3, width: 4, spacing: 8) == 0)
    }

    @Test func rowsFillFromTheStart() {
        #expect(QuickTileMetrics.rows(count: 13, columns: 3) == [0..<3, 3..<6, 6..<9, 9..<12, 12..<13])
        #expect(QuickTileMetrics.rows(count: 2, columns: 3) == [0..<2])
        #expect(QuickTileMetrics.rows(count: 0, columns: 3).isEmpty)
        #expect(QuickTileMetrics.rows(count: 2, columns: 0) == [0..<1, 1..<2])
    }

    @Test func onlyJapaneseAndChineseBreakAnywhere() {
        #expect(QuickTileMetrics.breaksAnywhere(languageCode: "ja"))
        #expect(QuickTileMetrics.breaksAnywhere(languageCode: "zh"))
        for code in ["en", "de", "ko", "fr", "nl", nil] {
            #expect(!QuickTileMetrics.breaksAnywhere(languageCode: code))
        }
    }

    @Test func itemsShowTheirKindsValue() {
        let toggle = QuickControlItem(id: "a", title: Text(verbatim: "A"), systemImage: "a.circle", kind: .toggle(isOn: true, set: { _ in }))
        #expect(toggle.value == QuickControlsText.on)
        #expect(!toggle.closesPanel)
        let off = QuickControlItem(id: "a", title: Text(verbatim: "A"), systemImage: "a.circle", kind: .toggle(isOn: false, set: { _ in }))
        #expect(off.value == QuickControlsText.off)
        let options = [
            QuickControlItem.Option(id: "off", title: Text(verbatim: "Off"), isSelected: false, select: {}),
            QuickControlItem.Option(id: "thirds", title: Text(verbatim: "Thirds"), isSelected: true, select: {}),
        ]
        let menu = QuickControlItem(id: "b", title: Text(verbatim: "B"), systemImage: "b.circle", kind: .menu(options))
        #expect(menu.value == Text(verbatim: "Thirds"))
        #expect(!menu.closesPanel)
        let button = QuickControlItem(id: "c", title: Text(verbatim: "C"), systemImage: "c.circle", kind: .button {})
        #expect(button.value == nil)
        #expect(button.closesPanel)
        #expect(!button.isOn)
    }

    @Test func itemsCanOverrideValueAndState() {
        let item = QuickControlItem(
            id: "c", title: Text(verbatim: "C"), systemImage: "c.circle", kind: .button {}, value: Text(verbatim: "+0.7"), isOn: true)
        #expect(item.value == Text(verbatim: "+0.7"))
        #expect(item.isOn)
    }

    @Test func shortValues() {
        #expect(QuickControlsText.shortName(of: FlashMode.off) == QuickControlsText.off)
        #expect(QuickControlsText.shortName(of: FlashMode.on) == QuickControlsText.on)
        #expect(QuickControlsText.shortName(of: FlashMode.auto) != QuickControlsText.on)
        #expect(QuickControlsText.shortName(of: FastShutter.freezeMotion) == Text(verbatim: "1/500 s"))
        #expect(QuickControlsText.shortName(of: FastShutter.freezeFastMotion) == Text(verbatim: "1/1000 s"))
        #expect(QuickControlsText.shortName(of: FastShutter.handheld) == FastShutterText.name(.handheld))
        #expect(QuickControlsText.lightValue(.off, requestedLevel: 0.25) == QuickControlsText.off)
        #expect(QuickControlsText.lightValue(.on(level: 0.5), requestedLevel: 0.25) == Text(0.5, format: .percent.precision(.fractionLength(0))))
        #expect(QuickControlsText.lightValue(.pending, requestedLevel: 0.25) == Text(0.25, format: .percent.precision(.fractionLength(0))))
        #expect(QuickControlsText.lightValue(.unavailable, requestedLevel: 0.25) != QuickControlsText.off)
        #expect(QuickControlsText.saved(0) != QuickControlsText.saved(2))
    }

    /// The Readout tile is a switch, On or Off, and its presses turn the readout on and off.
    @Test func readoutTileIsASwitch() throws {
        let context = RegistryTests.context(suite: "QuickPanelTests.readout")
        for isOn in [true, false] {
            let tile = try #require(QuickControls.liveReadout(context))
            #expect(tile.isOn != isOn)
            #expect(tile.value == (isOn ? QuickControlsText.off : QuickControlsText.on))
            guard case .toggle(_, let set) = tile.kind else {
                Issue.record("the Readout tile isn't a switch")
                return
            }
            set(isOn)
            #expect(context.settings.overlays.showsLiveReadout == isOn)
        }
    }

    @Test func presetsTileSaysNoneAndReadsItInFull() throws {
        var context = RegistryTests.context(suite: "QuickPanelTests.presets")
        #expect(QuickControls.presetsWithValue(context) == nil, "no presets: the Lock Screen camera")
        let presets = SettingsPresets(settings: context.settings)
        context.presets = presets
        let none = try #require(QuickControls.presetsWithValue(context))
        #expect(none.value == QuickControlsText.saved(0))
        #expect(none.tileValue == QuickControlsText.saved(0))
        #expect(none.accessibilityValue == QuickControlsText.spokenSaved(0))
        #expect(none.hint == nil)
        try presets.saveCurrent(named: "One", camera: nil)
        let one = try #require(QuickControls.presetsWithValue(context))
        #expect(one.value != none.value)
        #expect(one.accessibilityValue != none.accessibilityValue)
        #expect(QuickControlsText.spokenSaved(0) != QuickControlsText.spokenSaved(1))
    }

    /// Q's rule (AGENTS.md; docs/plans/1.1.0.md, 3.16): tiles are fixed. The files that draw Q
    /// and its tiles, the Appearance tile's included, use none of SwiftUI's edit, reorder,
    /// long-press, drag or swipe actions.
    @Test func quickMenuSourcesHaveNoEditReorderLongPressOrSwipeAction() throws {
        let root = ManualCoverageTests.repositoryRoot
        let forbidden = [
            ".contextMenu", ".onLongPressGesture", "LongPressGesture(", ".swipeActions", ".onMove", ".onDelete", ".onDrag",
            ".draggable", ".dropDestination", ".onDrop", "EditButton", ".editMode", "DragGesture(",
        ]
        for file in ["QuickPanel.swift", "QuickControls.swift", "ThemeTile.swift", "LightMeterTile.swift"] {
            let source = try String(contentsOf: root.appending(path: "App/NopeUI/\(file)"), encoding: .utf8)
            for call in forbidden {
                #expect(!source.contains(call), "\(file) uses \(call)")
            }
        }
    }

    @Test func appearanceTileIsLastAndShowsNoValue() throws {
        var context = RegistryTests.context(suite: "QuickPanelTests.appearance")
        #expect(QuickControls.appearance(context) == nil, "left out without the sheet: the Lock Screen camera")
        var isShown = false
        context.presets = SettingsPresets(settings: context.settings)
        context.showsAppearance = Binding(get: { isShown }, set: { isShown = $0 })
        context.settings.setTheme(.hotPink)
        let item = try #require(QuickControls.appearance(context))
        #expect(item.id == "appearance")
        #expect(item.closesPanel)
        #expect(item.tileValue == nil)
        #expect(item.accessibilityValue == Text(AppearanceText.name(of: .hotPink)))
        #expect(item.hint == AppearanceText.hint)
        #expect(QuickControls.current(context).last?.id == "appearance")
        if case .button(let action) = item.kind { action() }
        #expect(isShown)
    }

    /// The Light Meter tile (issue #245; docs/design/release-1.1-final.md, section 22, decisions
    /// 133 and 134): a button after Night Mode and before Compare, with no value, shown with
    /// Manual Controls on or off; Q never has more than 15 tiles.
    @Test func lightMeterTileIsAfterNightModeWithManualControlsOnOrOff() async throws {
        var context = await SettingScopeViewTests.context(suite: "QuickPanelTests.lightMeter")
        #expect(QuickControls.lightMeter(context) == nil, "left out without a sheet to present")
        var isShown = false
        context.showsLightMeter = Binding(get: { isShown }, set: { isShown = $0 })
        context.presets = SettingsPresets(settings: context.settings)
        context.showsAppearance = .constant(false)
        for enabled in [false, true] {
            await context.model.send(.manual(.setEnabled(enabled)))
            let ids = QuickControls.current(context).map(\.id)
            let index = try #require(ids.firstIndex(of: "lightMeter"), "Manual Controls \(enabled)")
            #expect(ids[index - 1] == "night")
            if let compare = ids.firstIndex(of: "compare") { #expect(compare == index + 1) }
            #expect(ids.last == "appearance")
            #expect(ids.count <= 15, "\(ids)")
        }
        let item = try #require(QuickControls.lightMeter(context))
        #expect(item.title == LightMeterText.title)
        #expect(item.systemImage == "gauge.with.needle")
        #expect(item.closesPanel)
        #expect(!item.isOn)
        #expect(item.value == nil)
        #expect(item.tileValue == nil)
        #expect(item.hint == LightMeterTileText.hint)
        if case .button(let action) = item.kind { action() }
        #expect(isShown)
    }

    /// Night Mode's tile turns it on and off. That the change isn't animated is in
    /// ``NopeMotion/instant``; what is drawn in between only a screen recording shows.
    @Test func nightModeTileTurnsItOnAndOff() async throws {
        let context = await SettingScopeViewTests.context(suite: "QuickPanelTests.night")
        for isOn in [true, false] {
            let item = try #require(QuickControls.night(context))
            guard case .toggle(let current, let set) = item.kind else {
                Issue.record("Night Mode isn't a toggle")
                return
            }
            #expect(current == !isOn)
            set(isOn)
            #expect(context.settings.isNightModeOn == isOn)
        }
    }

    /// A camera that reports no exposure readings has no Light Meter, so no tile.
    @Test func lightMeterTileNeedsACameraWithReadings() {
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: NightModeViewfinderTests.CountingBackend())
        let store = MemoryDefaults(name: "QuickPanelTests.lightMeterNoReadings")
        store.removePersistentDomain(forName: "QuickPanelTests.lightMeterNoReadings")
        var context = CameraControlContext(model: model, settings: NopeSettings(defaults: store))
        context.showsLightMeter = .constant(false)
        #expect(!model.manual.isSupported)
        #expect(QuickControls.lightMeter(context) == nil)
    }

    /// Q's gaps (issue #248; design 23, decision 135): 8 points between tiles, 16 between the
    /// tiles and the foot, in the panel and in the list.
    @Test func gapsAreTheirTokens() {
        #expect(QuickPanelMetrics.tileGap == NopeSpace.xs)
        #expect(QuickPanelMetrics.footGap == NopeSpace.m)
        #expect(QuickPanelMetrics.footGap == 2 * QuickPanelMetrics.tileGap)
        #expect(QuickPanelMetrics.listRowInset == NopeSpace.xxs)
        // Two rows of the list are a tile gap apart; the foot's group a foot gap.
        #expect(2 * QuickPanelMetrics.listRowInset == QuickPanelMetrics.tileGap)
        #expect(QuickPanelMetrics.listRowInset + QuickPanelMetrics.listFootTopInset == QuickPanelMetrics.footGap)
    }

    /// Sideways on an iPhone the foot is beside the tiles and the panel's padding is 12 points;
    /// under the tiles it stays 16 (owner decisions of 2026-12-12, design 23).
    @Test func paddingFollowsTheFootsForm() {
        #expect(QuickPanelMetrics.padding(.under) == NopeSpace.m)
        #expect(QuickPanelMetrics.padding(.beside(columns: 3, tileWidth: 108)) == NopeSpace.s)
    }

    /// Beside the tiles the panel is 12 + the tiles + 16 + the 44-point symbol buttons + 12, and
    /// the tiles keep the 108 points each they have under a 372-point panel: 424 points, three to
    /// a row, where that fits along the picture.
    @Test func besideKeepsThreeColumnsWhereTheyFit() {
        let result = QuickPanelMetrics.beside(underWidth: 372, maxLength: 492)
        #expect(result.form == .beside(columns: 3, tileWidth: 108))
        #expect(abs(result.width - (12 + 340 + 16 + 44 + 12)) < 0.001, "\(result.width)")
        #expect(QuickPanelMetrics.beside(underWidth: 372, maxLength: 424).form.columns == 3)
    }

    /// Where three to a row would leave the turned status less than its room (the iPhone SE
    /// size), the rows hold fewer tiles of the same width and the tiles scroll; never fewer than
    /// one.
    @Test func besideDropsAColumnWhereThreeDoNotFit() {
        let result = QuickPanelMetrics.beside(underWidth: 372, maxLength: 371)
        #expect(result.form == .beside(columns: 2, tileWidth: 108))
        #expect(abs(result.width - (12 + 224 + 16 + 44 + 12)) < 0.001, "\(result.width)")
        #expect(QuickPanelMetrics.beside(underWidth: 372, maxLength: 10).form == .beside(columns: 1, tileWidth: 108))
        #expect(QuickPanelMetrics.sidewaysStatusRoom == 120)
    }

    /// The tiles' width for a column count, and the foot form's column limit.
    @Test func tilesWidthAndColumns() {
        #expect(QuickPanelMetrics.tilesWidth(columns: 3, tileWidth: 108) == 340)
        #expect(QuickPanelMetrics.tilesWidth(columns: 0, tileWidth: 108) == 108)
        #expect(QuickPanelFootForm.under.columns == 3)
        #expect(QuickTileMetrics.columnCount(requiredWidths: [60], width: 340, spacing: 8, maxColumns: 2) == 2)
    }

    /// In the column layout a panel that fits above Q's line keeps its bottom level with Q's
    /// (design 23). The numbers are an iPad Air 11-inch held upright: an area 1180 points high
    /// with Q's bottom 504 points down, worked out, not measured.
    @Test func theColumnsPanelStartsUnderTheStatusAboveThePictureWhileItFits() {
        // No status above the picture.
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 0, areaHeight: 834, panelHeight: 424.5) == 0)
        // It fits under the status: 424.5 in 834 - 52 - 16.
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 52, areaHeight: 834, panelHeight: 424.5) == 52)
        // Exactly the room.
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 52, areaHeight: 492.5, panelHeight: 424.5) == 52)
        // Too tall: it keeps the whole area.
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 52, areaHeight: 480, panelHeight: 424.5) == 0)
    }

    @Test func theColumnsPanelClearsTheStatusOnThePictureToo() {
        // Above the picture: down to the picture's top, less the panel's own inset.
        #expect(QuickPanelMetrics.columnStatusReach(pictureTop: 60, statusHeight: 0, isOnPicture: false) == 52)
        #expect(QuickPanelMetrics.columnStatusReach(pictureTop: 4, statusHeight: 0, isOnPicture: false) == 0)
        // On the picture: its 8 points of margin and its height.
        #expect(QuickPanelMetrics.columnStatusReach(pictureTop: 0, statusHeight: 78, isOnPicture: true) == 86)
        #expect(QuickPanelMetrics.columnStatusReach(pictureTop: 20, statusHeight: 78, isOnPicture: true) == 106)
        // Not measured, or not to be cleared: the panel keeps the whole area.
        #expect(QuickPanelMetrics.columnStatusReach(pictureTop: 20, statusHeight: 0, isOnPicture: true) == 0)
        // A picture moved up past the area's top never gives a negative height.
        #expect(QuickPanelMetrics.columnStatusReach(pictureTop: -200, statusHeight: 78, isOnPicture: true) == 0)
    }

    @Test func theColumnsPanelStartsUnderWarningsAlsoWhereItScrolls() {
        // It fits under them: the closed iPhone Duo with "Battery Low".
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 120, areaHeight: 678, panelHeight: 424, holdsNotices: true) == 120)
        // Too tall under them: it starts there and scrolls, while half the area is left.
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 300, areaHeight: 678, panelHeight: 424, holdsNotices: true) == 300)
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 339, areaHeight: 678, panelHeight: 424, holdsNotices: true) == 339)
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 340, areaHeight: 678, panelHeight: 424, holdsNotices: true) == 0)
        // No warning: as before.
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 300, areaHeight: 678, panelHeight: 424) == 0)
        #expect(QuickPanelMetrics.columnTopInset(statusHeight: 0, areaHeight: 678, panelHeight: 424, holdsNotices: true) == 0)
    }

    @Test func theLowestNoticeCounts() {
        var reach = PictureNoticesReach.defaultValue
        for edge: CGFloat in [28, 92, 60] { PictureNoticesReach.reduce(value: &reach) { edge } }
        #expect(reach == 92)
    }

    @Test func columnPanelThatFitsSitsOnQsLine() {
        let placement = QuickPanelMetrics.columnPlacement(areaHeight: 1180, quickLine: 504, panelHeight: 424.5)
        #expect(placement == QuickPanelColumnPlacement(top: 79.5, height: 424.5))
        #expect(placement.top + placement.height == 504)
    }

    /// A panel taller than the space above Q's line starts 8 points under the area's top and
    /// reaches as far down as its content needs, without scrolling (design 23).
    @Test func columnPanelTallerThanQsLineStartsAtTheTopLimit() {
        let placement = QuickPanelMetrics.columnPlacement(areaHeight: 768, quickLine: 330, panelHeight: 424.5)
        #expect(placement == QuickPanelColumnPlacement(top: QuickPanelMetrics.columnInset, height: 424.5))
        #expect(QuickPanelMetrics.columnInset == NopeSpace.xs)
    }

    /// A panel taller than both limits allow fills them, 8 points from the area's top and lower
    /// edge, and scrolls (design 23).
    @Test func columnPanelTallerThanBothLimitsFillsThem() {
        let placement = QuickPanelMetrics.columnPlacement(areaHeight: 400, quickLine: 150, panelHeight: 424.5)
        #expect(placement == QuickPanelColumnPlacement(top: 8, height: 384))
        #expect(placement.top + placement.height == 400 - QuickPanelMetrics.columnInset)
    }

    @Test func appearanceNamesAreDistinctAndOneWordOrDark() {
        #expect(ThemeColorRole.allCases.map(\.identifier) == ["background", "foreground"])
        let names = NopeTheme.Identifier.allCases.map { String(localized: AppearanceText.name(of: $0)) }
        #expect(Set(names).count == names.count)
        // One-word names for 1.1.0's Hot Pink and Purple and Yellow (issue #298), and the seven
        // dark themes (issue #257, decision 167).
        #expect(String(localized: AppearanceText.name(of: .hotPink)) == "Pink")
        #expect(String(localized: AppearanceText.name(of: .purpleAndYellow)) == "Purple")
        #expect(!names.contains("Hot Pink") && !names.contains("Purple and Yellow"))
        let dark: [NopeTheme.Identifier: String] = [
            .darkHotPink: "Dark Pink", .darkGreen: "Dark Green", .darkRed: "Dark Red", .darkBlue: "Dark Blue",
            .darkOrange: "Dark Orange", .darkPurpleAndYellow: "Dark Purple", .darkGray: "Dark Gray",
        ]
        for (identifier, name) in dark {
            #expect(String(localized: AppearanceText.name(of: identifier)) == name)
        }
    }

    @Test func hideControlsIsAButton() {
        let context = RegistryTests.context(suite: "QuickPanelTests.hide")
        #expect(QuickControls.hideControls(context).closesPanel)
    }
}
