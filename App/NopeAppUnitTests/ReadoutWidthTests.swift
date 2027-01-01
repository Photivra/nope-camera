import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The manual controls' fixed widths (docs/design/release-1.1-final.md, section 2A; issues #229 and
/// #442): the widest text of each control on several simulated devices, that no real value is
/// drawn wider than it, that a control is as wide for the shortest, a middle and the
/// longest value, on Auto, by hand and held, and that Manual Tools' footer names
/// everything Set All Controls to Auto resets (section 2B).
@MainActor
struct ReadoutWidthTests {
    /// A recent rear wide lens: ISO 54 to 12,096, 1/71429 s to 1 s, f/1.48 to f/4.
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
        #expect(SlotValue.widestText(for: .iso, in: lenses) == ControlText.value(12_096, of: .iso))
        // The minimum: the shortest exposure as a fraction is wider than "30 s" and "29.5 s".
        #expect(SlotValue.widestText(for: .shutter, in: lenses) == ControlText.shutter(0.000_014))
        #expect(SlotValue.widestText(for: .whiteBalance, in: lenses) == ControlText.value(10_000, of: .whiteBalance))
        // "+3.0": the plus sign is drawn wider than the hyphen-minus of "-3.0".
        #expect(SlotValue.widestText(for: .exposureCompensation, in: lenses) == ControlText.value(3, of: .exposureCompensation))
        #expect(SlotValue.widestText(for: .aperture, in: lenses) == "f/1.48")
        // The focus position's number, without its word.
        #expect(SlotValue.widestText(for: .focus, in: lenses) == "100")
    }

    /// No value holds its control's name or focus's word; VoiceOver and Voice Control keep the name.
    @Test func noValueNamesItsControl() {
        for device in Self.devices {
            for control in ManualControl.allCases {
                let text = SlotValue.widestText(for: control, in: device.lenses)
                let words = [ControlText.name(control), ControlText.shortName(control)] + [0.1, 0.5, 0.9].map(ControlText.focusWord)
                #expect(!words.contains { text.contains($0) }, "\(control): \(text)")
            }
        }
        #expect(ControlText.name(.iso) == "ISO")
    }

    /// A focus set by hand shows its number alone, and VoiceOver its word too; before there is a position
    /// it shows the text.
    @Test func theNumberOfAFocus() async throws {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [Self.wide]),
                capturePreference: .bayerRAWWhereAvailable))
        #expect(SlotValue.visible(for: .focus, in: model.manual) == SlotValue.text(for: .focus, in: model.manual))
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.setValue(.focus, 0.82)))
        #expect(SlotValue.visible(for: .focus, in: model.manual) == "82")
        #expect(SlotValue.text(for: .focus, in: model.manual) == "Far 82")
        #expect(SlotValue.spoken(for: .focus, in: model.manual) == "Manual, Far 82")
        #expect(SlotValue.visible(for: .iso, in: model.manual) == SlotValue.text(for: .iso, in: model.manual))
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
        #expect(SlotValue.widestText(for: .iso, in: [Self.bare]) == notAvailable)
        #expect(SlotValue.widestText(for: .shutter, in: [Self.bare]) == notAvailable)
        #expect(SlotValue.widestText(for: .aperture, in: []) == notAvailable)
        #expect(SlotValue.lensCandidates(for: .focus, on: Self.wide).isEmpty)
    }

    @Test func theEstimateCountsDigitsAlikeAndPunctuationNarrow() {
        #expect(SlotValue.estimatedWidth("1/111") == SlotValue.estimatedWidth("1/888"))
        #expect(SlotValue.estimatedWidth("1/16000 s") > SlotValue.estimatedWidth("29.5 s"))
        #expect(SlotValue.estimatedWidth("Middle") > SlotValue.estimatedWidth("Near"))
        #expect(SlotValue.estimatedWidth("M") == 1.5)
        #expect(SlotValue.estimatedWidth("f") == 0.5)
    }

    /// The width a value set by hand is drawn at in its control.
    static func drawnWidth(_ text: String) throws -> CGFloat {
        let image = try #require(
            ImageRenderer(content: Text(verbatim: text).font(NopeFont.readoutValueSet).fixedSize()).uiImage)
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
                let widest = try Self.drawnWidth(SlotValue.widestText(for: control, in: device.lenses))
                for lens in device.lenses {
                    for value in Self.realValues(for: control, on: lens) {
                        let text = SlotValue.drawn(value, of: control)
                        let width = try Self.drawnWidth(text)
                        #expect(width <= widest + 0.5, "\(device.name): \(control) \(text) is wider than its widest text")
                    }
                }
            }
        }
    }

    // MARK: - The width doesn't follow the value

    /// A control's cell.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - value: The value's text.
    ///   - look: How it looks.
    ///   - lenses: The lenses that set its width.
    static func cell(_ control: ManualControl, value: String, look: ManualControlLook, in lenses: [Lens]) -> some View {
        ManualControlValue(
            look: look, label: SlotValue.label(for: control, look: look), text: ReadoutText(value: value),
            widest: ReadoutText(value: SlotValue.widestText(for: control, in: lenses)),
            nameWhenUnavailable: SlotValue.nameWhenUnavailable(control), inset: SlotValue.inset(for: control),
            lockInset: SlotValue.lockInset(for: control)
        )
        .modifier(ManualControlTile(look: look, isOpen: false, isDimmed: false))
    }

    /// The size a view is drawn at when nothing limits it.
    static func size(_ view: some View) throws -> CGSize {
        try #require(ImageRenderer(content: view.fixedSize()).uiImage).size
    }

    /// The shortest, a middle and the longest value text of a control on a lens.
    static func sampleValues(for control: ManualControl, on lens: Lens) -> [String] {
        let texts = realValues(for: control, on: lens).map { SlotValue.drawn($0, of: control) }
        let sorted = texts.sorted { SlotValue.estimatedWidth($0) < SlotValue.estimatedWidth($1) }
        guard let first = sorted.first, let last = sorted.last else { return ["–"] }
        return [first, sorted[sorted.count / 2], last]
    }

    @Test(arguments: ManualControl.allCases)
    func aControlsWidthIsTheSameForEveryValueAndLook(control: ManualControl) throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        var sizes: Set<CGFloat> = []
        for value in Self.sampleValues(for: control, on: Self.wide) {
            for look in [ManualControlLook.automatic, .set, .held] {
                let size = try Self.size(Self.cell(control, value: value, look: look, in: lenses))
                #expect(size.height == NopeSize.readout)
                #expect(size.width >= NopeSize.minTarget)
                sizes.insert(size.width)
            }
        }
        #expect(sizes.count == 1, "\(control): the control follows its value: \(sizes)")
    }

    /// A fixed aperture's value and lock have 4 points at each side of the tile, at every text size of the row.
    @Test func aFixedAperturesLockStandsClearOfTheTilesSides() throws {
        #expect(SlotValue.lockInset(for: .aperture) == NopeSpace.xxs)
        #expect(ManualControl.allCases.allSatisfy { $0 == .aperture || SlotValue.lockInset(for: $0) == 0 })
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto], widest = SlotValue.widestText(for: .aperture, in: lenses)
        for size in DynamicTypeSize.allCases where !size.isAccessibilitySize {
            let line = HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
                Image(systemName: "lock.fill").font(NopeFont.readoutMode)
                Text(verbatim: widest).font(NopeFont.readoutValue)
            }
            let text = try Self.size(line.environment(\.dynamicTypeSize, size)).width
            let tile = try Self.size(Self.cell(.aperture, value: widest, look: .fixed, in: lenses).environment(\.dynamicTypeSize, size)).width
            #expect(tile >= text + 2 * NopeSpace.xxs - 0.5, "\(size): \(tile) for \(text)")
        }
    }

    /// A lens that can't set a control shows "n/a", with its name if it has one, in its usual width and whole, at
    /// every text size the row is used at. The listing says which of the two sets the width.
    @Test(arguments: ManualControl.allCases)
    func aControlTheLensCannotSetKeepsItsWidth(control: ManualControl) throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        var listing: [String] = []
        for size in DynamicTypeSize.allCases where !size.isAccessibilitySize {
            let look: (ManualControlLook, String) throws -> CGFloat = { look, value in
                try Self.size(Self.cell(control, value: value, look: look, in: lenses).environment(\.dynamicTypeSize, size)).width
            }
            let width = try look(.automatic, Self.sampleValues(for: control, on: Self.wide)[1])
            #expect(try look(.unavailable, SlotValue.notAvailable) == width, "\(control) at \(size)")
            // The name and "n/a" alone, with nothing else to set the width, and the value alone.
            let alone = ReadoutText(value: SlotValue.notAvailable)
            let name = ManualControlValue(
                look: .unavailable, label: nil, text: alone, widest: ReadoutText(value: ""),
                nameWhenUnavailable: SlotValue.label(for: control, look: .unavailable))
            let value = ManualControlValue(
                look: .automatic, label: SlotValue.label(for: control, look: .automatic), text: alone,
                widest: ReadoutText(value: SlotValue.widestText(for: control, in: lenses)), inset: SlotValue.inset(for: control))
            let widths = try [Self.size(name.environment(\.dynamicTypeSize, size)).width, Self.size(value.environment(\.dynamicTypeSize, size)).width]
            #expect(widths[0] <= width, "\(control) at \(size): the name and n/a are cut")
            listing.append("\(size) n/a \(widths[0]) value \(widths[1])")
        }
        print("Control widths \(control): \(listing.joined(separator: ", "))")
    }

    /// The row's length with the three-lens device's widest values, and what shows at rest on each
    /// iPhone: the exposure triangle in full on every one (the maintainer's decision of 2026-12-30). The
    /// listing is written to the test log.
    @Test func theExposureTriangleShowsOnEveryIPhone() throws {
        let lenses = [Self.ultraWide, Self.wide, Self.telephoto]
        var ends: [CGFloat] = []
        var x: CGFloat = 0
        for control in ManualControlRow.order {
            x += try Self.size(Self.cell(control, value: Self.sampleValues(for: control, on: Self.wide)[1], look: .automatic, in: lenses)).width
            ends.append(x)
            x += NopeSpace.xs
        }
        print("Manual controls end at \(ends) points")
        for screen: CGFloat in [375, 390, 393, 402, 420, 430, 440] {
            let visible = screen - 2 * NopeSpace.xs - NopeSpace.xs - NopeSize.minTarget
            #expect(ends[2] <= visible - ManualControlRow.fade, "a \(Int(screen))-point iPhone cuts the aperture")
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
