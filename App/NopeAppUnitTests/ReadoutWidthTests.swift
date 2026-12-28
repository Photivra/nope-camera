import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The manual readout row's fixed widths (docs/design/release-1.1-final.md, section 2A; issue
/// 229): the widest text of each control on several simulated devices, that no real value is
/// drawn wider than it, that the row's arrangement is the same for the shortest, a middle and the
/// longest value of every control at each tested width, and that Manual Tools' footer names
/// everything Set All Controls to Auto resets (section 2B).
@MainActor
struct ReadoutWidthTests {
    /// A recent rear wide lens: ISO 54 to 12,096, 1/71,429 s to 1 s, f/1.48 to f/4.
    static let wide = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, isoRange: 54...12_096,
        exposureDurationRange: 0.000_014...1,
        aperture: ApertureRange(minimumFNumber: 1.48, maximumFNumber: 4, recommendedStops: [1.48, 1.8, 2.8, 4]),
        manualControls: Self.manual(compensation: -8...8))

    /// An ultra wide lens with a fixed aperture and shorter ranges.
    static let ultraWide = Lens(
        id: "ultra-wide", kind: .ultraWide, bayerRAWFormat: "rgg4", magnification: 0.5, isoRange: 15...3600,
        exposureDurationRange: 0.000_014...1, aperture: .fixed(2.2), manualControls: Self.manual(compensation: -8...8))

    /// A telephoto lens with long exposures, up to 30 seconds, and a range of exposure
    /// compensation narrower than the app's ±3.
    static let telephoto = Lens(
        id: "telephoto", kind: .telephoto, bayerRAWFormat: "bgg4", magnification: 5, isoRange: 40...2500,
        exposureDurationRange: (1.0 / 8000)...30, aperture: .fixed(2.8), manualControls: Self.manual(compensation: -2...2))

    /// The front camera.
    static let front = Lens(
        id: "front", kind: .front, bayerRAWFormat: "bgg4", isoRange: 20...1920, exposureDurationRange: 0.000_014...0.5,
        aperture: .fixed(1.9), manualControls: Self.manual(compensation: -8...8))

    /// A lens that reports no ranges at all: every control shows "n/a" or the dash.
    static let bare = Lens(id: "bare", kind: .wide, bayerRAWFormat: nil, manualControls: .none)

    /// The simulated devices: a three-lens iPhone, a two-lens iPhone, and a device whose lens
    /// reports nothing.
    static let devices: [(name: String, lenses: [Lens])] = [
        ("three rear lenses and a front camera", [ultraWide, wide, telephoto, front]),
        ("two rear lenses", [ultraWide, wide]),
        ("a lens without ranges", [bare]),
    ]

    /// Manual capabilities with every control and a compensation range.
    static func manual(compensation: ClosedRange<Double>) -> ManualCapabilities {
        ManualCapabilities(
            supportsManualExposure: true, supportsShutterPriority: true, supportsISOPriority: true,
            supportsAperturePriority: true, exposureCompensationRange: compensation, supportsExposureLock: true,
            supportsAutoFocus: true, supportsFocusLock: true, supportsManualFocus: true, supportsManualWhiteBalance: true,
            meteringModes: [.center])
    }

    // MARK: - Which lenses count

    @Test func everyRearLensCountsAndTheFrontCameraAlone() {
        let lenses = [Self.ultraWide, Self.wide, Self.front]
        #expect(SlotValue.measuredLenses(selected: Self.wide, all: lenses).map(\.id) == ["ultra-wide", "wide"])
        #expect(SlotValue.measuredLenses(selected: Self.ultraWide, all: lenses).map(\.id) == ["ultra-wide", "wide"])
        #expect(SlotValue.measuredLenses(selected: Self.front, all: lenses).map(\.id) == ["front"])
        #expect(SlotValue.measuredLenses(selected: nil, all: lenses).map(\.id) == ["ultra-wide", "wide"])
        #expect(SlotValue.measuredLenses(selected: Self.front, all: []).map(\.id) == ["front"])
        #expect(SlotValue.measuredLenses(selected: Self.wide, all: [Self.front]).map(\.id) == ["wide"])
        #expect(SlotValue.measuredLenses(selected: nil, all: []).isEmpty)
    }

    /// Where two front cameras are offered as a choice, both set the widths while either is in
    /// use, so changing between them doesn't move the row.
    @Test func bothOfferedFrontLensesCount() {
        let frontWide = Lens(id: "front-wide", kind: .front, bayerRAWFormat: nil, magnification: 1, manualControls: .none)
        let frontUltraWide = Lens(
            id: "front-ultra-wide", kind: .front, bayerRAWFormat: nil, magnification: 0.5, manualControls: .none)
        let lenses = [Self.wide, frontUltraWide, frontWide]
        #expect(SlotValue.measuredLenses(selected: frontWide, all: lenses).map(\.id) == ["front-ultra-wide", "front-wide"])
        #expect(SlotValue.measuredLenses(selected: frontUltraWide, all: lenses).map(\.id) == ["front-ultra-wide", "front-wide"])
        #expect(SlotValue.measuredLenses(selected: Self.wide, all: lenses).map(\.id) == ["wide"])
    }

    // MARK: - The widest text

    @Test func theWidestTextOfEachControl() {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        // The maximum of the range: the highest ISO across the rear lenses (the wide lens's).
        #expect(SlotValue.widestText(for: .iso, in: lenses) == "ISO " + ControlText.value(12_096, of: .iso))
        // The minimum: the shortest exposure as a fraction is wider than "30 s" and "29.5 s".
        #expect(SlotValue.widestText(for: .shutter, in: lenses) == ControlText.shutter(0.000_014))
        #expect(SlotValue.widestText(for: .whiteBalance, in: lenses) == ControlText.value(10_000, of: .whiteBalance))
        // "+3.0": the plus sign is drawn wider than the hyphen-minus of "-3.0".
        #expect(SlotValue.widestText(for: .exposureCompensation, in: lenses) == ControlText.value(3, of: .exposureCompensation))
        #expect(SlotValue.widestText(for: .aperture, in: lenses) == "f/1.48")
        // A word and a number: the focus position.
        #expect(SlotValue.widestText(for: .focus, in: lenses) == ControlText.focus(SlotValue.widestFocus))
        #expect(SlotValue.widestText(for: .focus, in: lenses) == "Middle 50")
    }

    /// ISO can put its word beside the mode letter and focus can show its number alone; the other
    /// controls have no such form.
    @Test func theWidestWordAndNumber() throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        let iso = try #require(SlotValue.widestUnitAndNumber(for: .iso, in: lenses))
        #expect(iso.unit == "ISO" && iso.number == SlotValue.widestValue(for: .iso, in: lenses))
        let focus = try #require(SlotValue.widestUnitAndNumber(for: .focus, in: lenses))
        #expect(focus.unit == nil && focus.number == "100")
        for control in [ManualControl.shutter, .aperture, .exposureCompensation, .whiteBalance] {
            #expect(SlotValue.widestUnitAndNumber(for: control, in: lenses) == nil)
            #expect(SlotValue.unitAndNumber(for: control, in: ManualControlsModel(driveOptions: DriveConfig.options, backend: nil)) == nil)
        }
    }

    /// The number of a focus set by hand, and the text shown before there is a position.
    @Test func theNumberOfAFocus() async throws {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [Self.wide]),
                capturePreference: .bayerRAWWhereAvailable))
        let none = try #require(SlotValue.unitAndNumber(for: .focus, in: model.manual))
        #expect(none.unit == nil && none.number == SlotValue.text(for: .focus, in: model.manual))
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setValue(.focus, 0.82)))
        let far = try #require(SlotValue.unitAndNumber(for: .focus, in: model.manual))
        #expect(far.unit == nil && far.number == "82")
        #expect(SlotValue.text(for: .focus, in: model.manual) == "Far 82")
        #expect(SlotValue.unitAndNumber(for: .iso, in: model.manual)?.unit == "ISO")
    }

    /// The word follows the number shown, at each end and on both sides of each third.
    @Test func theFocusPositionIsAWordAndANumber() {
        #expect(ControlText.focus(0) == "Near 0")
        #expect(ControlText.focus(0.334) == "Near 33")
        #expect(ControlText.focus(0.335) == "Middle 34")
        #expect(ControlText.focus(0.664) == "Middle 66")
        #expect(ControlText.focus(0.666) == "Far 67")
        #expect(ControlText.focus(1) == "Far 100")
        #expect([0.1, 0.5, 0.9].map(ControlText.focusWord) == ["Near", "Middle", "Far"])
    }

    @Test func aLongExposureWithAHalfIsACandidate() {
        let longOnly = Lens(
            id: "long", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 100...800, exposureDurationRange: 0.5...30,
            aperture: .fixed(1.8), manualControls: Self.manual(compensation: -8...8))
        #expect(SlotValue.widthCandidates(for: .shutter, in: [longOnly]).contains(ControlText.shutter(29.5)))
        #expect(SlotValue.widestText(for: .shutter, in: [longOnly]) == ControlText.shutter(29.5))
    }

    /// Each exposure mode has its own name and mark.
    @Test func eachExposureModeHasANameAndAMark() {
        #expect(Set(ExposureMode.allCases.map(ControlText.name(_:) as (ExposureMode) -> String)).count == ExposureMode.allCases.count)
        #expect(ExposureMode.allCases.map(ControlText.mark) == ["P", "A", "S", "I", "M"])
        #expect(ControlText.name(ExposureMode.aperturePriority) == "Aperture Priority")
    }

    @Test func aVariableApertureCountsAReadingWithTwoDecimals() {
        let candidates = SlotValue.lensCandidates(for: .aperture, on: Self.wide)
        #expect(candidates.contains(4.88))
        #expect(!SlotValue.lensCandidates(for: .aperture, on: Self.ultraWide).contains { $0 > 2.2 })
    }

    @Test func aLensWithoutRangesShowsAWord() {
        let notAvailable = SlotValue.text(for: .iso, in: ManualControlsModel(driveOptions: DriveConfig.options, backend: nil))
        #expect(SlotValue.widestText(for: .iso, in: [Self.bare]) == "ISO " + notAvailable)
        #expect(SlotValue.widestValue(for: .shutter, in: [Self.bare]) == notAvailable)
        #expect(SlotValue.widestValue(for: .aperture, in: []) == notAvailable)
        #expect(SlotValue.lensCandidates(for: .focus, on: Self.wide).isEmpty)
    }

    @Test func theEstimateCountsDigitsAlikeAndPunctuationNarrow() {
        #expect(SlotValue.estimatedWidth("1/111") == SlotValue.estimatedWidth("1/888"))
        #expect(SlotValue.estimatedWidth("1/16,000") > SlotValue.estimatedWidth("29.5 s"))
        #expect(SlotValue.estimatedWidth("Middle") > SlotValue.estimatedWidth("Near"))
        #expect(SlotValue.estimatedWidth("M") == 1.5)
        #expect(SlotValue.estimatedWidth("f") == 0.5)
    }

    /// The width a value is drawn at in a readout, with monospaced digits.
    static func drawnWidth(_ text: String) throws -> CGFloat {
        let image = try #require(
            ImageRenderer(content: Text(verbatim: text).font(NopeFont.tileName).monospacedDigit().fixedSize()).uiImage)
        return image.size.width
    }

    /// Values a control can show on a lens, from one end of its range to the other: readings
    /// between the steps as well as the steps.
    static func realValues(for control: ManualControl, on lens: Lens) -> [Double] {
        guard let scale = ControlScale.scale(for: control, on: lens) else { return [] }
        let steps = scale.values
        let between = zip(steps, steps.dropFirst()).map { ($0 + $1) / 2 }
        return steps + between
    }

    @Test func noRealValueIsDrawnWiderThanTheWidestText() throws {
        for device in Self.devices {
            for control in ManualControl.allCases {
                let widest = try Self.drawnWidth(SlotValue.widestValue(for: control, in: device.lenses))
                for lens in device.lenses {
                    for value in Self.realValues(for: control, on: lens) {
                        let text = ControlText.value(value, of: control)
                        let width = try Self.drawnWidth(text)
                        #expect(width <= widest + 0.5, "\(device.name): \(control) \(text) is wider than its widest text")
                    }
                }
            }
        }
    }

    // MARK: - The arrangement doesn't follow the value

    /// A readout's ideal and narrowest sizes in its tile, measured as the row measures them: the
    /// value with the widest text, with the tile style's 8 points on each side, and at least the
    /// 44-point target.
    static func readoutSizes(
        control: ManualControl, value: String, in lenses: [Lens]
    ) throws -> (ideal: CGSize, narrowest: CGSize, withWord: CGSize) {
        let widest = ReadoutText(
            value: SlotValue.widestText(for: control, in: lenses), unitAndNumber: SlotValue.widestUnitAndNumber(for: control, in: lenses))
        let visible = SlotValue.visible(value, of: control)
        let unit: (unit: String?, number: String)? =
            switch control {
            case .iso: ("ISO", value)
            // A focus text is its word and number, "Far 82", or the dash.
            case .focus: (nil, value.split(separator: " ").last.map(String.init) ?? value)
            default: nil
            }
        let readout = ReadoutValue(isManual: false, value: visible, unitAndNumber: unit, widest: widest)
        let ideal = try #require(ImageRenderer(content: readout.fixedSize()).uiImage).size
        let narrowest = try #require(ImageRenderer(content: NarrowestWidthProbe { readout }.fixedSize()).uiImage).size
        let tile = { (size: CGSize) in CGSize(width: max(size.width, NopeSize.minTarget), height: NopeSize.readout) }
        let withWord = try #require(
            ImageRenderer(content: NarrowestWidthProbe { readout.keepingWord ?? readout }.fixedSize()).uiImage).size
        return (tile(ideal), tile(narrowest), tile(withWord))
    }

    /// The shortest, a middle and the longest value text of a control on a lens.
    static func sampleValues(for control: ManualControl, on lens: Lens) -> [String] {
        let texts = realValues(for: control, on: lens).map { ControlText.value($0, of: control) }
        let sorted = texts.sorted { SlotValue.estimatedWidth($0) < SlotValue.estimatedWidth($1) }
        guard let first = sorted.first, let last = sorted.last else { return ["–"] }
        return [first, sorted[sorted.count / 2], last]
    }

    @Test func theArrangementIsTheSameForEveryValue() throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        // 320 and 375: the narrowest iPhones; 402 and 440: today's; 600: an iPad column.
        let widths: [CGFloat] = [320, 375, 402, 440, 600]
        for control in ManualControl.allCases {
            var arrangements: [[ReadoutRowLayout.Arrangement]] = []
            for value in Self.sampleValues(for: control, on: Self.wide) {
                var ideals: [CGSize] = []
                var minimums: [CGSize] = []
                for other in ManualControl.allCases {
                    let text = other == control ? value : Self.sampleValues(for: other, on: Self.wide)[1]
                    let sizes = try Self.readoutSizes(control: other, value: text, in: lenses)
                    ideals.append(sizes.ideal)
                    minimums.append(sizes.narrowest)
                }
                let button = CGSize(width: NopeSize.minTarget, height: NopeSize.readout)
                arrangements.append(
                    widths.map {
                        ReadoutRowLayout.arrangement(ideals: ideals + [button], minimums: minimums + [button], width: $0, spacing: NopeSpace.xxs)
                    })
            }
            for arrangement in arrangements.dropFirst() {
                #expect(arrangement == arrangements[0], "\(control): the row follows the value")
            }
        }
    }

    /// The devices that show the compact forms, or two rows, all the time (plan 3.12, the risk;
    /// decision 111): the row's width on each supported iPhone width, less the row's 8-point
    /// inset on each side, with the three-lens device's widest values. The listing is written to
    /// the test log. Measured 2026-12-08 (iOS 27.2 Simulator): iPhones 390 points wide and up keep
    /// one row with the smaller inset or the compact forms; a 375-point iPhone (SE, mini) takes
    /// two rows for every value, which the plan's risk puts to the owner (decision 111).
    @Test func whichIPhonesKeepOneRow() throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        var ideals: [CGSize] = []
        var minimums: [CGSize] = []
        for control in ManualControl.allCases {
            let sizes = try Self.readoutSizes(control: control, value: Self.sampleValues(for: control, on: Self.wide)[1], in: lenses)
            ideals.append(sizes.ideal)
            minimums.append(sizes.narrowest)
        }
        let button = CGSize(width: NopeSize.minTarget, height: NopeSize.readout)
        let idealWidth = (ideals + [button]).reduce(0) { $0 + $1.width } + NopeSpace.xxs * CGFloat(ideals.count)
        // 375: iPhone SE and mini; 390 to 402: the standard iPhones; 420 to 440: Plus and Pro Max.
        for screen: CGFloat in [375, 390, 393, 402, 420, 430, 440] {
            let width = screen - 2 * NopeSpace.xs
            let arrangement = ReadoutRowLayout.arrangement(
                ideals: ideals + [button], minimums: minimums + [button], width: width, spacing: NopeSpace.xxs)
            let form = !arrangement.isOneRow ? "two rows" : (idealWidth > width ? "one row, compact or smaller inset" : "one row, full size")
            print("Readout row on a \(Int(screen))-point iPhone (\(Int(width)) points): \(form)")
            // Two rows on a 375-point iPhone, held for every value, until the owner decides.
            #expect(arrangement.isOneRow == (screen >= 390), "a \(Int(screen))-point iPhone: \(form)")
        }
    }

    /// Focus gives up its word only where the row is too narrow for it: a 402-point iPhone keeps it,
    /// scaled, and a 390-point one shows the number alone rather than two rows.
    @Test func focusKeepsItsWordWhereTheRowHasRoom() throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        let sizes = try ManualControl.allCases.map {
            try Self.readoutSizes(control: $0, value: Self.sampleValues(for: $0, on: Self.wide)[1], in: lenses)
        }
        let focus = try #require(ManualControl.allCases.firstIndex(of: .focus))
        #expect(sizes[focus].withWord.width > sizes[focus].narrowest.width)
        for index in sizes.indices where index != focus {
            #expect(sizes[index].withWord == sizes[index].narrowest, "\(ManualControl.allCases[index])")
        }
        let button = CGSize(width: NopeSize.minTarget, height: NopeSize.readout)
        for (screen, keepsWord) in [(390, false), (402, true), (440, true)] as [(CGFloat, Bool)] {
            let arrangement = ReadoutRowLayout.arrangement(
                ideals: sizes.map(\.ideal) + [button], minimums: sizes.map(\.narrowest) + [button],
                withWords: sizes.map(\.withWord) + [button], width: screen - 2 * NopeSpace.xs, spacing: NopeSpace.xxs)
            #expect(arrangement.isOneRow)
            #expect((arrangement.cellWidths[focus] >= sizes[focus].withWord.width) == keepsWord, "a \(Int(screen))-point iPhone")
        }
    }

    /// Only a value that can lose its word has a copy that keeps it, and it draws at every width.
    @Test func onlyFocusHasACopyThatKeepsItsWord() throws {
        let widest = ReadoutText(value: "Middle 50", unitAndNumber: (nil, "100"))
        let focus = ReadoutValue(isManual: true, value: "Far 82", unitAndNumber: (nil, "82"), widest: widest)
        let copy = try #require(focus.keepingWord)
        #expect(copy.unitAndNumber == nil && copy.value == "Far 82")
        #expect(copy.widest?.value == "Middle 50" && copy.widest?.unitAndNumber == nil)
        #expect(ReadoutValue(isManual: true, value: "ISO 54", unitAndNumber: ("ISO", "54")).keepingWord == nil)
        #expect(ReadoutValue(isManual: true, value: "1/60").keepingWord == nil)
        #expect(ReadoutValue(isManual: true, value: "Far 82", unitAndNumber: (nil, "82")).keepingWord?.widest == nil)
        for width: CGFloat in [44, 50, 60, 80] {
            for value in [focus, copy] {
                #expect(ImageRenderer(content: value.frame(width: width, height: 48)).uiImage != nil)
            }
        }
    }

    /// The row's tries: the narrowest forms with their words come before those without.
    @Test func theRowTriesTheWordsBeforeTheNumberAlone() {
        let sizes = { (widths: [CGFloat]) in widths.map { CGSize(width: $0, height: 48) } }
        let ideals = sizes([60, 80, 44]), minimums = sizes([44, 44, 44]), withWords = sizes([0, 56, 0])
        let row = { (width: CGFloat) in
            ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, withWords: withWords, width: width, spacing: 4)
        }
        // The button and two gaps take 52 points; the words need 44 + 56.
        #expect(row(152).cellWidths == [44, 56])
        #expect(row(151).cellWidths == [49.5, 49.5])
        #expect(row(140).cellWidths == [44, 44])
        #expect(!row(139).isOneRow)
        #expect(ReadoutRowLayout.tiers(needs: [64, 84], ideals: ideals, minimums: minimums, total: 100).count == 3)
        #expect(ReadoutRowLayout.tiers(needs: [64, 84], ideals: ideals, minimums: minimums, withWords: withWords, total: 100).count == 4)
    }

    @Test func theSizesAreTheWiderOfTheValueAndTheWidest() {
        let current = (full: CGSize(width: 30, height: 10), unitBesideMode: CGSize?.some(CGSize(width: 20, height: 12)))
        let measured = ReadoutValueLayout.measures(
            current: current, widestFull: CGSize(width: 50, height: 9), widestUnitBesideMode: CGSize(width: 25, height: 11))
        #expect(measured.full == CGSize(width: 50, height: 10))
        #expect(measured.unitBesideMode == CGSize(width: 25, height: 12))
        // A value wider than the widest text by mistake is still measured whole.
        let wider = ReadoutValueLayout.measures(current: (CGSize(width: 60, height: 10), nil), widestFull: CGSize(width: 50, height: 10), widestUnitBesideMode: nil)
        #expect(wider.full.width == 60)
        #expect(wider.unitBesideMode == nil)
        let alone = ReadoutValueLayout.measures(current: current, widestFull: nil, widestUnitBesideMode: nil)
        #expect(alone.full == current.full)
    }

    @Test func theScaledFormDrawsEveryValueAtTheWidestValuesScale() {
        // The widest value, 50 points, scaled into 44: a 25-point value gets 22.
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 25, measuredWidth: 50, room: 44) == 22)
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 50, measuredWidth: 50, room: 44) == 44)
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 60, measuredWidth: 50, room: 44) == 44)
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 25, measuredWidth: 0, room: 44) == 44)
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 25, measuredWidth: 0, room: -2) == 0)
        // The mode line (the "M" badge and the shutter's angle) doesn't scale: at least its width,
        // and never more than the room.
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 40, measuredWidth: 50, room: 44, modeLineWidth: 40) == 40)
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 50, measuredWidth: 50, room: 44, modeLineWidth: 40) == 44)
        #expect(ReadoutValueLayout.scaledWidth(currentWidth: 46, measuredWidth: 50, room: 44, modeLineWidth: 46) == 44)
    }

    @Test func aShortValueBesideALongWidestDrawsInEveryTile() {
        let widest = ReadoutText(value: "ISO 12,096", unitAndNumber: ("ISO", "12,096"))
        for width: CGFloat in [30, 50, 61, 70, 90] {
            let short = ReadoutLabel(isManual: false, value: "ISO 54", unitAndNumber: ("ISO", "54"), widest: widest)
                .frame(width: width, height: 48)
            #expect(ImageRenderer(content: short).uiImage != nil)
            let noUnit = ReadoutLabel(isManual: true, value: "n/a", widest: widest).frame(width: width, height: 48)
            #expect(ImageRenderer(content: noUnit).uiImage != nil)
        }
    }

    // MARK: - Set All Controls to Auto says what it does

    @Test func theFooterNamesEverythingSetAllControlsToAutoResets() {
        // Each part of ManualSettings, and the words of the footer that name it. A new part fails
        // here until the footer and this map name it.
        let named: [String: String] = [
            "iso": "Every manual control goes back to Auto",
            "shutter": "Every manual control goes back to Auto",
            "aperture": "Every manual control goes back to Auto",
            "exposureCompensation": "Every manual control goes back to Auto",
            "focus": "Every manual control goes back to Auto",
            "whiteBalance": "Every manual control goes back to Auto",
            "metering": "Metering goes back to its default",
            "exposureLocked": "both locks turn off",
            "focusLocked": "both locks turn off",
        ]
        let parts = Set(Mirror(reflecting: ManualSettings.automatic).children.compactMap(\.label))
        #expect(parts == Set(named.keys))
        for words in Set(named.values) {
            #expect(ManualToolsText.setAllAutoFooterText.contains(words), "the footer doesn't say \(words)")
        }
        #expect(ManualToolsText.setAllAutoFooterText.contains("Manual Controls stay on"))
        // What the action sets: ManualControlIntent.allAuto sets ManualSettings.automatic.
        let automatic = ManualSettings.automatic
        #expect(automatic.isAutomatic)
        #expect(!automatic.exposureLocked && !automatic.focusLocked)
        #expect(automatic.metering == ManualSettings().metering)
        #expect(automatic.exposureCompensation == 0)
    }

    @Test func theManualToolsWordsDraw() {
        for text in [ManualToolsText.title, ManualToolsText.buttonHint, ManualToolsText.setAllAuto, ManualToolsText.setAllAutoFooter, ManualToolsText.everythingOnAuto]
            + ManualToolsText.inputLabels
        {
            #expect(ImageRenderer(content: text).uiImage != nil)
        }
        #expect(ManualToolsText.inputLabels.count == 3)
    }
}
