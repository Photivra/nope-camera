import Foundation

/// Which manual controls the camera's row shows (issue #441).
///
/// Stability: stable since 1.3.
///
/// The person chooses the controls in Settings (``NopeSettings/hiddenManualControls``), one choice for
/// Photo and Video. The rules:
///
/// - A hidden control is left to the camera: it stays on Auto, exposure compensation at 0. An
///   interface that hides one sends ``CameraModel/leaveHiddenManualControl(_:)``.
/// - At least one control is always shown, so that the row always has something in it.
/// - A hidden control shows while something other than the row has set it by hand (a preset, the
///   astro helper, the Light Meter, a shortcut), so a value in use is never out of sight. It hides
///   again once it is back on Auto.
/// - The exposure modes an interface lists are those whose controls all show, and the mode in use.
public enum ManualControlVisibility {
    /// A choice of hidden controls as it can be stored: one that hides every control hides none, as
    /// it can't have been made in an interface that keeps one on.
    ///
    /// - Parameter hidden: The controls to hide.
    /// - Returns: The same controls, or none.
    public static func storable(_ hidden: Set<ManualControl>) -> Set<ManualControl> {
        hidden.count == ManualControl.allCases.count ? [] : hidden
    }

    /// Whether a control can be hidden, or hidden still: `false` for the last one shown.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - hidden: The controls the person hid.
    public static func canHide(_ control: ManualControl, hidden: Set<ManualControl>) -> Bool {
        hidden.union([control]).count < ManualControl.allCases.count
    }

    /// How many controls the person chose to see, for a Settings row's value ("All", or "3 of 6").
    /// Every control counts, on every device: the lens in use may not be able to set one that shows.
    ///
    /// - Parameter hidden: The controls the person hid.
    /// - Returns: 1 to 6.
    public static func shownCount(hidden: Set<ManualControl>) -> Int {
        ManualControl.allCases.count - storable(hidden).count
    }

    /// The exposure modes to list.
    ///
    /// - Parameters:
    ///   - offered: The modes the lens offers, in order.
    ///   - hidden: The controls the person hid.
    ///   - current: The mode in use, which is always listed.
    /// - Returns: The modes whose controls all show, and the current one, in the same order.
    public static func exposureModes(
        _ offered: [ExposureMode], hidden: Set<ManualControl>, current: ExposureMode
    ) -> [ExposureMode] {
        offered.filter { $0 == current || $0.controls.isDisjoint(with: hidden) }
    }
}

extension ExposureMode {
    /// The controls the person sets in this mode; none in Program.
    ///
    /// Stability: stable since 1.3.
    public var controls: Set<ManualControl> {
        switch self {
        case .program: []
        case .aperturePriority: [.aperture]
        case .shutterPriority: [.shutter]
        case .isoPriority: [.iso]
        case .manual: [.iso, .shutter]
        }
    }
}

extension ManualControlsModel {
    /// Whether the row shows a control: the person didn't hide it (``hiddenControls``), or something
    /// else has set it by hand on a lens that can use it.
    ///
    /// - Parameter control: A control.
    public func isShown(_ control: ManualControl) -> Bool {
        if !hiddenControls.contains(control) { return true }
        return switch availability(of: control) {
        case .adjustable, .blockedByManualExposure: settings.isManual(control)
        case .fixed, .unavailable: false
        }
    }

    /// The exposure modes to list on the selected lens
    /// (``ManualControlVisibility/exposureModes(_:hidden:current:)``).
    public var shownExposureModes: [ExposureMode] {
        ManualControlVisibility.exposureModes(exposureModes, hidden: hiddenControls, current: exposureMode)
    }

    /// Puts a control on Auto in the mode not in use, where that mode keeps an exposure of its own.
    ///
    /// - Parameter control: The control; focus, white balance and exposure compensation have one
    ///   value for both modes, and change nothing here.
    func leaveControlOfOtherMode(_ control: ManualControl) {
        var other = ManualSettings()
        other.exposure = exposureOfOtherMode
        setAuto(control, in: &other)
        exposureOfOtherMode = other.exposure
    }
}

extension CameraModel {
    /// Puts a control the person has just hidden on Auto, exposure compensation at 0, in Photo and in
    /// Video, so that nothing they can't see stays set by hand.
    ///
    /// During a recording it waits until the recording ends, so that hiding a control never changes
    /// the picture being recorded, and does nothing if the control is shown again by then. While the
    /// astro helper is on, its own values stay, and the control shows until the helper is turned off.
    ///
    /// Send it after ``NopeSettings/setManualControl(_:isShown:)`` hides a control. A control set in
    /// another way while it is hidden (a preset, the Light Meter) keeps its value and shows.
    ///
    /// - Parameter control: The control.
    public func leaveHiddenManualControl(_ control: ManualControl) async {
        if video.state.isActive {
            manualControlsToLeave.insert(control)
            waitToLeaveManualControls()
            return
        }
        guard !astro.isOn else { return }
        manual.leaveControlOfOtherMode(control)
        if control == .whiteBalance { manual.stopAimingWhiteBalance() }
        guard manual.isEnabled, manual.settings.isManual(control) else { return }
        await send(.manual(.setAuto(control)))
    }

    /// Starts the one wait for the recording to end, unless it is already waiting, and then leaves the
    /// controls that are still hidden.
    private func waitToLeaveManualControls() {
        guard manualControlsWait == nil else { return }
        manualControlsWait = Task { @MainActor in
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: self.drive.sleep) { !self.video.state.isActive }
            self.manualControlsWait = nil
            let controls = self.manualControlsToLeave.intersection(self.manual.hiddenControls)
            self.manualControlsToLeave = []
            for control in ManualControl.allCases where controls.contains(control) {
                await self.leaveHiddenManualControl(control)
            }
        }
    }
}
