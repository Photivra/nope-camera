import Foundation
import NopeCore

// How the manual controls' one row is laid out (issue #442; docs/design/manual-controls-1.3.md). App
// logic under the coverage gate (App/NopeUI/Logic/); `ManualControlsView.swift` draws it.

/// The rules of the manual controls' row: its order, how wide each control is, and when it slides.
///
/// The controls are always one row. Where all of them fit side by side they share the width;
/// otherwise each keeps the width its widest value needs and the row slides sideways, with Manual
/// Tools in place at its end. No width follows the value in use.
enum ManualControlRow {
    /// The controls in the order they are shown: the exposure triangle first (the maintainer's
    /// decision of 2026-12-30), then the others by how often they are expected to be used, which
    /// is a judgment: the app collects no use data.
    static let order: [ManualControl] = [.iso, .shutter, .aperture, .exposureCompensation, .focus, .whiteBalance]

    /// The controls the row and the list show: those the person chose, a hidden one while something else
    /// has set it by hand (`ManualControlsModel.isShown(_:)`), and the one whose dial is open, so that a
    /// dial moved through 0 or put on Auto doesn't lose its control before it is closed.
    ///
    /// - Parameters:
    ///   - openControl: The control whose dial is open, or `nil`.
    ///   - isShown: Whether a control shows.
    /// - Returns: The controls, in ``order``.
    static func shown(openControl: ManualControl? = nil, isShown: (ManualControl) -> Bool) -> [ManualControl] {
        order.filter { $0 == openControl || isShown($0) }
    }

    /// Whether the dial closes because the person has just hidden its control in Settings, which can be
    /// open beside the camera on iPad.
    ///
    /// - Parameters:
    ///   - openControl: The control whose dial is open, or `nil`.
    ///   - old: The controls hidden before.
    ///   - new: The controls hidden now.
    static func closesDial(of openControl: ManualControl?, hidden old: Set<ManualControl>, now new: Set<ManualControl>) -> Bool {
        openControl.map { new.subtracting(old).contains($0) } ?? false
    }

    /// 600 points: the widest the dial and the meter scale get, and the controls at the default text size
    /// and smaller ones, centered on a wider picture.
    static let maxWidth: CGFloat = 600

    /// The widest the controls get: they grow with their text, so that larger text doesn't hide controls
    /// while the picture has room beside them (the maintainer's decision of 2026-12-31), and are never
    /// narrower than ``maxWidth``.
    ///
    /// - Parameter scaled: ``maxWidth`` scaled as the controls' text is.
    static func maxWidth(scaled: CGFloat) -> CGFloat { max(maxWidth, scaled) }

    /// 26 points: how far the fade reaches into the row where more controls follow.
    static let fade: CGFloat = 26

    /// 2 points: the gap between a control and the ring that marks its open dial.
    static let ringGap: CGFloat = 2

    /// 2.5 points: the width of that ring.
    static let ringWidth: CGFloat = 2.5

    /// 5 points: the room the sliding row keeps around its controls, so that it doesn't cut the ring.
    static let ringRoom: CGFloat = 5

    /// 0.5 seconds: how long a control set by hand is held before it goes back to Auto, the system's
    /// default for a long press.
    static let holdSeconds = 0.5

    /// How much of the way toward the panel's color the filled look goes while another control's dial
    /// is open: 23%, white to about `#C4C4C4`. The label on it keeps 5:1 or more in every provided
    /// theme, by calculation (`ManualControlContrastTests`).
    static let dimmedFillShare = 0.23

    /// Each control's width: the width its widest value needs, plus an equal part of what is left
    /// where all of them fit.
    ///
    /// - Parameters:
    ///   - needs: The width each control needs, in points, in order.
    ///   - available: The width the controls have, in points; 0 before it is measured.
    ///   - spacing: The space between two controls, in points.
    /// - Returns: The widths. Their sum with the gaps is `available` where the controls fit, and more
    ///   than it where the row slides.
    static func widths(needs: [CGFloat], available: CGFloat, spacing: CGFloat) -> [CGFloat] {
        guard !needs.isEmpty else { return [] }
        let left = available - needs.reduce(0, +) - spacing * CGFloat(needs.count - 1)
        let share = max(left, 0) / CGFloat(needs.count)
        return needs.map { $0 + share }
    }

    /// Whether a control is in full sight in the sliding row: inside it, and not under a fade.
    ///
    /// - Parameters:
    ///   - control: Where the control lies along the row, in points from the visible part's start.
    ///   - controls: Where all the controls lie.
    ///   - visible: The visible part's width, in points.
    /// - Returns: `false` where the row should slide to it.
    static func isInSight(_ control: ClosedRange<CGFloat>, among controls: [ClosedRange<CGFloat>], visible: CGFloat) -> Bool {
        let tolerance: CGFloat = 0.5
        let isMoreBefore = controls.contains { $0.lowerBound < -tolerance }
        let isMoreAfter = controls.contains { $0.upperBound > visible + tolerance }
        let start = isMoreBefore ? fade : -tolerance
        let end = isMoreAfter ? visible - fade : visible + tolerance
        return control.lowerBound >= start && control.upperBound <= end
    }

    /// Where the value over a held slider's knob is centered, in points from the slider's start: over
    /// the knob, but no farther out than keeps it over the dial.
    ///
    /// - Parameters:
    ///   - fraction: Where the knob is on the slider, from 0 to 1.
    ///   - slider: The slider's width, in points.
    ///   - bubble: The value's width with its backing, in points.
    ///   - overhang: How far the value may reach past the slider on each side, in points: over the
    ///     buttons beside it.
    /// - Returns: The center. In the slider's middle when the value is wider than the room.
    static func bubbleCenter(fraction: Double, slider: CGFloat, bubble: CGFloat, overhang: CGFloat) -> CGFloat {
        let knob = min(knobRadius, slider / 2)
        let center = knob + CGFloat(fraction) * (slider - 2 * knob)
        let first = bubble / 2 - overhang
        let last = slider + overhang - bubble / 2
        guard first <= last else { return slider / 2 }
        return min(max(center, first), last)
    }

    /// 19 points: half the width of the system slider's knob, which stops that far from the slider's
    /// ends. Read off a Simulator picture (iOS 27.2); iOS has no value for it.
    static let knobRadius: CGFloat = 19
}

/// One press of a manual control: a press opens or closes its dial, and one held for
/// ``ManualControlRow/holdSeconds`` puts a control set by hand back on Auto instead.
struct ManualControlHold: Equatable {
    /// Whether the press under way, or the last one, has put the control back on Auto.
    private(set) var hasSetAuto = false

    /// Whether the finger has moved along since the press began (``moveDistance``).
    private(set) var hasMoved = false

    /// How far a finger moves, in points, before its press is a swipe and no longer a hold: the distance
    /// SwiftUI's drag gesture has by default.
    static let moveDistance: CGFloat = 10

    /// Creates a hold with no press yet.
    init() {}

    /// A press begins. One that ended elsewhere, as when the row slid under the finger, never reached
    /// the button, so what it did is forgotten here.
    mutating func begin() {
        hasSetAuto = false
        hasMoved = false
    }

    /// The finger moved along: this press sets nothing back to Auto. Where the row slides, sliding ends the
    /// press by itself; where every control is in sight, as on an iPad, nothing else does.
    mutating func move() {
        hasMoved = true
    }

    /// The press has lasted long enough.
    ///
    /// - Parameter isManual: Whether the control is set by hand.
    /// - Returns: Whether it goes back to Auto now. On Auto a hold stays a press, and so does one whose
    ///   finger moved.
    mutating func completes(isManual: Bool) -> Bool {
        hasSetAuto = isManual && !hasMoved
        return hasSetAuto
    }

    /// The finger was lifted on the button.
    ///
    /// - Returns: Whether the dial opens or closes: not after a hold that put the control on Auto. The
    ///   next press does again.
    mutating func opensDial() -> Bool {
        defer { hasSetAuto = false }
        return !hasSetAuto
    }

    /// Waits while a press lasts.
    ///
    /// - Parameter seconds: How long.
    /// - Returns: `false` when the task was cancelled before, because the press had ended.
    static func lasts(_ seconds: Double) async -> Bool {
        do {
            try await Task.sleep(for: .seconds(seconds))
            return true
        } catch {
            return false
        }
    }
}

/// How one manual control looks: who sets its value, or why nobody can. Never told by color alone:
/// a control set by hand is filled and bold, and one the person can't change has a lock.
enum ManualControlLook: CaseIterable, Sendable {
    /// The camera sets it.
    case automatic
    /// The person set it.
    case set
    /// On automatic, and the camera holds its value, as white balance during a locked recording.
    case held
    /// The lens has one value, as most lenses' aperture.
    case fixed
    /// The lens can't set it and has no value for it.
    case unavailable

    /// The look of a control.
    ///
    /// - Parameters:
    ///   - availability: Whether the lens lets it be set.
    ///   - isManual: Whether the person set it.
    ///   - isHeld: Whether the camera holds a value left on automatic.
    init(availability: ControlAvailability, isManual: Bool, isHeld: Bool) {
        switch availability {
        case .fixed: self = .fixed
        case .unavailable: self = .unavailable
        case .adjustable, .blockedByManualExposure: self = isManual ? .set : isHeld ? .held : .automatic
        }
    }

    /// Whether a lock stands before the value.
    var hasLock: Bool { self == .held || self == .fixed }

    /// Whether the control opens a dial: not one with a fixed value, which has nothing to set.
    var opensDial: Bool { self != .fixed }

    /// Whether the text is drawn in the secondary color: always for a fixed value, and for any other
    /// but one set by hand while another control's dial is open.
    ///
    /// - Parameter isDimmed: Whether another control's dial is open.
    func isSecondary(isDimmed: Bool) -> Bool {
        self == .fixed || (isDimmed && self != .set)
    }
}
