import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The manual controls' row: its order and widths, when it slides, how a control looks and what it
/// says (docs/design/manual-controls-1.3.md; issue #442).
@MainActor
struct ManualControlsTests {
    // MARK: - The row

    /// The exposure triangle comes first, and every control is in the row once.
    @Test func theExposureTriangleComesFirst() {
        #expect(ManualControlRow.order == [.iso, .shutter, .aperture, .exposureCompensation, .focus, .whiteBalance])
        #expect(Set(ManualControlRow.order) == Set(ManualControl.allCases))
        #expect(ManualControlRow.order.count == ManualControl.allCases.count)
    }

    @Test func theRowsValuesAreTheDesigns() {
        #expect(ManualControlRow.maxWidth == 600)
        #expect(ManualControlRow.maxWidth(scaled: 530) == 600)
        #expect(ManualControlRow.maxWidth(scaled: 810) == 810)
        #expect(ManualControlRow.fade == 26)
        #expect(ManualControlRow.holdSeconds == 0.5)
        #expect(ManualControlRow.ringRoom >= ManualControlRow.ringGap + ManualControlRow.ringWidth)
        #expect(NopeSize.readout >= NopeSize.minTarget)
    }

    /// The row is at most 600 points wide up to the default text size, grows with larger text, and never
    /// passes the space it has. The listing is written to the test log.
    @Test func theRowGrowsWithItsText() throws {
        let width = { (size: DynamicTypeSize, space: CGFloat) throws -> CGFloat in
            let row = Color.black.frame(height: 10).modifier(ManualControlsWidth()).environment(\.dynamicTypeSize, size)
            let renderer = ImageRenderer(content: row)
            renderer.proposedSize = ProposedViewSize(width: space, height: nil)
            return try #require(renderer.uiImage).size.width
        }
        var last = ManualControlRow.maxWidth
        for size in DynamicTypeSize.allCases where !size.isAccessibilitySize {
            let widest = try width(size, 2_000)
            print("Manual controls at \(size): at most \(widest) points")
            if size <= .large { #expect(widest == ManualControlRow.maxWidth, "\(size)") } else { #expect(widest > last, "\(size)") }
            last = widest
            #expect(try width(size, 340) == 340, "\(size)")
        }
    }

    /// Where all controls fit they share what is left equally.
    @Test func controlsThatFitShareTheWidth() {
        #expect(ManualControlRow.widths(needs: [50, 70, 60], available: 226, spacing: 8) == [60, 80, 70])
        #expect(ManualControlRow.widths(needs: [50, 70], available: 128, spacing: 8) == [50, 70])
        #expect(ManualControlRow.widths(needs: [50], available: 300, spacing: 8) == [300])
    }

    /// Where they don't fit, or nothing is measured yet, each keeps its own width.
    @Test func controlsThatDontFitKeepTheirWidths() {
        #expect(ManualControlRow.widths(needs: [50, 70, 60], available: 150, spacing: 8) == [50, 70, 60])
        #expect(ManualControlRow.widths(needs: [50, 70], available: 0, spacing: 8) == [50, 70])
        #expect(ManualControlRow.widths(needs: [], available: 300, spacing: 8).isEmpty)
    }

    /// The row slides to a control only when it is cut or under a fade.
    @Test func aControlUnderAFadeIsOutOfSight() {
        let atRest: [ClosedRange<CGFloat>] = [0...90, 98...190, 198...280, 288...350]
        #expect(ManualControlRow.isInSight(atRest[0], among: atRest, visible: 300))
        #expect(!ManualControlRow.isInSight(atRest[2], among: atRest, visible: 300), "under the fade at the end")
        #expect(ManualControlRow.isInSight(atRest[2], among: atRest, visible: 306))
        #expect(!ManualControlRow.isInSight(atRest[3], among: atRest, visible: 300))
        // Slid to the end: the fade is at the start.
        let slid = atRest.map { ($0.lowerBound - 80)...($0.upperBound - 80) }
        #expect(!ManualControlRow.isInSight(slid[1], among: slid, visible: 270), "under the fade at the start")
        #expect(ManualControlRow.isInSight(slid[3], among: slid, visible: 270))
        // Everything fits: no fade at either end.
        #expect(ManualControlRow.isInSight(atRest[3], among: atRest, visible: 350))
    }

    /// The row's layout: the length the controls need, or the width there is where they fit.
    @Test func theLayoutFollowsTheWidths() throws {
        func size(available: CGFloat) throws -> CGSize {
            let row = ManualControlRowLayout(spacing: 8, available: available) {
                ForEach([50, 70], id: \.self) { width in
                    Color.white.frame(minWidth: CGFloat(width), idealWidth: CGFloat(width), maxWidth: .infinity, minHeight: 44)
                }
            }
            return try #require(ImageRenderer(content: row.fixedSize()).uiImage).size
        }
        #expect(try size(available: 0) == CGSize(width: 128, height: 44))
        #expect(try size(available: 100) == CGSize(width: 128, height: 44))
        #expect(try size(available: 200) == CGSize(width: 200, height: 44))
    }

    // MARK: - The value over the knob

    @Test func theValueStaysOverTheKnobAndTheDial() {
        func center(_ fraction: Double, bubble: CGFloat = 100, overhang: CGFloat = 60) -> CGFloat {
            ManualControlRow.bubbleCenter(fraction: fraction, slider: 200, bubble: bubble, overhang: overhang)
        }
        #expect(center(0.5) == 100)
        #expect(center(0) == ManualControlRow.knobRadius)
        #expect(center(1) == 200 - ManualControlRow.knobRadius)
        // Wider than the room beside the knob: it stops at the overhang.
        #expect(center(0, bubble: 200) == 40)
        #expect(center(1, bubble: 200) == 160)
        // Wider than all of it: the middle.
        #expect(center(0, bubble: 400) == 100)
        // A slider shorter than its knob.
        #expect(ManualControlRow.bubbleCenter(fraction: 1, slider: 20, bubble: 20, overhang: 60) == 10)
    }

    // MARK: - How a control looks

    @Test func whoSetsTheValueDecidesTheLook() {
        #expect(ManualControlLook(availability: .adjustable, isManual: false, isHeld: false) == .automatic)
        #expect(ManualControlLook(availability: .adjustable, isManual: true, isHeld: false) == .set)
        #expect(ManualControlLook(availability: .adjustable, isManual: false, isHeld: true) == .held)
        #expect(ManualControlLook(availability: .adjustable, isManual: true, isHeld: true) == .set)
        #expect(ManualControlLook(availability: .blockedByManualExposure, isManual: false, isHeld: false) == .automatic)
        #expect(ManualControlLook(availability: .fixed(1.78), isManual: false, isHeld: true) == .fixed)
        #expect(ManualControlLook(availability: .unavailable, isManual: false, isHeld: false) == .unavailable)
    }

    @Test func aLockMarksWhatCantChange() {
        #expect(ManualControlLook.allCases.filter(\.hasLock) == [.held, .fixed])
        #expect(ManualControlLook.allCases.filter { !$0.opensDial } == [.fixed])
        #expect(ManualControlLook.allCases.filter { $0.isSecondary(isDimmed: false) } == [.fixed])
        #expect(ManualControlLook.allCases.filter { $0.isSecondary(isDimmed: true) } == [.automatic, .held, .fixed, .unavailable])
    }

    /// Night Mode never dims: a darker red falls under 4.5:1.
    @Test(arguments: ManualControlLook.allCases, [false, true])
    func nightModeDimsNothing(look: ManualControlLook, increaseContrast: Bool) {
        func appearance(_ isDimmed: Bool) -> NopeControlAppearance {
            ManualControlTile.appearance(look: look, isDimmed: isDimmed, isNightMode: true, increaseContrast: increaseContrast)
        }
        #expect(appearance(true) == appearance(false))
    }

    /// Outside Night Mode the text of a control that steps back takes the secondary color, and one set
    /// by hand keeps its label on a fill of its own.
    @Test func theOthersStepBack() {
        func appearance(_ look: ManualControlLook, _ isDimmed: Bool) -> NopeControlAppearance {
            ManualControlTile.appearance(look: look, isDimmed: isDimmed, isNightMode: false, increaseContrast: false)
        }
        #expect(appearance(.automatic, true).label == NopeColor.labelSecondary)
        #expect(appearance(.automatic, false).label != NopeColor.labelSecondary)
        #expect(appearance(.fixed, false).label == NopeColor.labelSecondary)
        #expect(appearance(.set, true).label == NopeColor.selectedLabel)
        #expect(appearance(.set, true).fill != appearance(.set, false).fill)
    }

    // MARK: - Holding a control

    /// What a hold's length and the end of its press do, each time from a new press.
    @Test func aPressOpensTheDialAndAHoldOfAControlSetByHandPutsItOnAuto() {
        var hold = ManualControlHold()
        /// Presses, holds when asked, and lets go: whether the control goes on Auto, and the dial opens.
        func press(held: Bool, isManual: Bool = true, liftsOnButton: Bool = true) -> [Bool] {
            hold.begin()
            let setsAuto = held ? hold.completes(isManual: isManual) : false
            return [setsAuto, liftsOnButton ? hold.opensDial() : false]
        }
        #expect(press(held: false) == [false, true])
        #expect(press(held: true) == [true, false])
        // Held on Auto: a press.
        #expect(press(held: true, isManual: false) == [false, true])
        // Held, then lifted beside the button: the next press opens the dial.
        #expect(press(held: true, liftsOnButton: false) == [true, false])
        #expect(press(held: false) == [false, true])
        // VoiceOver's press comes without a touch, also after a hold.
        #expect(press(held: true) == [true, false])
        let opens = hold.opensDial()
        #expect(opens)
        // Swiped slowly where the row doesn't slide: the control stays set by hand.
        hold.begin()
        hold.move()
        let swipeSetsAuto = hold.completes(isManual: true)
        #expect(!swipeSetsAuto)
        // The next hold counts again.
        #expect(press(held: true) == [true, false])
    }

    @Test func aHoldLastsUntilThePressEnds() async {
        #expect(await ManualControlHold.lasts(0.01))
        let press = Task { await ManualControlHold.lasts(60) }
        press.cancel()
        #expect(await press.value == false)
    }

    // MARK: - What a control says

    @Test func onlyIsoAndFocusShowTheirNames() {
        for look in ManualControlLook.allCases where look != .unavailable {
            #expect(ManualControlRow.order.map { SlotValue.label(for: $0, look: look) } == ["ISO", nil, nil, nil, "Focus", nil])
        }
        #expect(
            ManualControlRow.order.map { SlotValue.label(for: $0, look: .unavailable) }
                == ManualControlRow.order.map { $0 == .aperture ? nil : ControlText.shortName($0) })
    }

    @Test func exposureCompensationAlwaysHasASign() {
        #expect(ControlText.signedCompensation(0) == "±0.0")
        #expect(ControlText.signedCompensation(-0.01) == "±0.0")
        #expect(ControlText.signedCompensation(0.7) == "+0.7")
        #expect(ControlText.signedCompensation(-1.3) == ControlText.value(-1.3, of: .exposureCompensation))
        #expect(SlotValue.drawn(0, of: .exposureCompensation) == "±0.0")
        #expect(SlotValue.drawn(0.5, of: .focus) == "50")
        #expect(SlotValue.drawn(200, of: .iso) == "200")
    }

    /// A simulated camera with Manual Controls on.
    ///
    /// - Parameter lens: Its one lens.
    private func manualModel(lens: Lens) async -> CameraModel {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]),
                capturePreference: .bayerRAWWhereAvailable))
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        return model
    }

    /// A fixed aperture says so with its value.
    @Test func aFixedApertureSaysSo() async {
        let model = await manualModel(lens: ReadoutWidthTests.ultraWide)
        #expect(SlotValue.visible(for: .aperture, in: model.manual) == "f/2.2")
        #expect(SlotValue.spoken(for: .aperture, in: model.manual) == "f/2.2, fixed on this lens")
    }

    /// Every control, its dial and the row draw in each state.
    @Test func theControlsAndDialsDraw() async {
        for lens in [ReadoutWidthTests.wide, ReadoutWidthTests.ultraWide, ReadoutWidthTests.bare] {
            let model = await manualModel(lens: lens)
            for step in [false, true] {
                if step { await model.send(.manual(.setValue(.iso, 200))) }
                for control in ManualControlRow.order {
                    for (isOpen, isDimmed) in [(false, false), (true, false), (false, true)] {
                        let cell = ControlReadout(model: model, control: control, isOpen: isOpen, isDimmed: isDimmed) {}
                        #expect(ImageRenderer(content: cell).uiImage != nil)
                    }
                    #expect(ImageRenderer(content: ControlDial(model: model, control: control).frame(width: 386)).uiImage != nil)
                }
                let row = ManualReadoutRow(model: model, openControl: .constant(.iso), showsManualTools: .constant(false))
                #expect(ImageRenderer(content: row.frame(width: 386)).uiImage != nil)
            }
        }
        for angle in [nil, "180°"] {
            #expect(ImageRenderer(content: DialBubble(text: "1/48 s", angle: angle, fraction: 0.2).frame(width: 200, height: 44)).uiImage != nil)
        }
    }

    /// The aperture's stops are segments while they are few; a lens with more gets the slider, so
    /// no f-number is cut short.
    @Test func theAperturePickerTakesUpToFiveStops() {
        #expect(AperturePicker.fits(2))
        #expect(AperturePicker.fits(AperturePicker.mostStops))
        #expect(!AperturePicker.fits(AperturePicker.mostStops + 1))
    }
}

/// The contrast of a control set by hand while another control's dial is open.
struct ManualControlContrastTests {
    /// The label keeps 4.5:1 (WCAG 2.2, 1.4.3) on the dimmed fill in every provided theme, by
    /// calculation: 5:1 at least.
    @Test func theDimmedFillKeepsItsLabelReadable() {
        for theme in [NopeTheme.standard] + NopeTheme.provided {
            let palette = theme.palette
            let fill = palette.selectedFill.mixed(toward: palette.panel, by: ManualControlRow.dimmedFillShare)
            let contrast = palette.selectedLabel.contrast(with: fill)
            #expect(contrast >= 5, "\(theme.identifier): \(contrast)")
        }
    }
}
