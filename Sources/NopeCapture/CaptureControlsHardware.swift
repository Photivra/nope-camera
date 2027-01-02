import Foundation
import NopeCore

/// The hardware calls behind ``AVFoundationCaptureBackend``'s capture button pickers (the Camera
/// Control). A separate protocol from ``CaptureHardware``, so a fake without it needs nothing
/// extra.
///
/// ``SystemCaptureHardware`` implements it with `AVCaptureIndexPicker` and is verified on a
/// device (docs/TESTING.md, "Camera Control on a device").
protocol CaptureControlsHardware: Sendable {
    /// Each option the person chooses on the button.
    var controlPicks: AsyncStream<CaptureControlPick> { get }

    /// Whether the system lets this device's capture session hold controls
    /// (`AVCaptureSession.supportsControls`).
    ///
    /// - Returns: Whether controls can be added.
    func supportsControls() async -> Bool

    /// Replaces the session's controls with one index picker per picker given, as far as the
    /// system takes them (`AVCaptureSession.canAddControl(_:)`).
    ///
    /// - Parameter pickers: The pickers, in order.
    /// - Returns: The items of the pickers added.
    func setControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem]

    /// Sets the selection and the enabled state of an item's picker, if the session holds one.
    ///
    /// - Parameters:
    ///   - item: The picker.
    ///   - selectedIndex: The option in use.
    ///   - isEnabled: Whether the person can change the picker.
    func updateControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async
}

extension AVFoundationCaptureBackend: CaptureControlsBackend {
    /// The picks of the hardware; a stream that ends at once if it has no capture button calls.
    public nonisolated var captureControlPicks: AsyncStream<CaptureControlPick> {
        controlsHardware?.controlPicks ?? AsyncStream { $0.finish() }
    }

    /// Whether the device's capture button can show pickers. `false` with hardware that has no
    /// such calls.
    ///
    /// - Returns: Whether pickers can be shown.
    public func supportsCaptureControls() async -> Bool {
        await controlsHardware?.supportsControls() ?? false
    }

    /// Replaces the button's pickers. Adds none with hardware that has no such calls.
    ///
    /// - Parameter pickers: The pickers, in the order to show them.
    /// - Returns: The items of the pickers the system took.
    public func setCaptureControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem] {
        await controlsHardware?.setControls(pickers) ?? []
    }

    /// Changes the selection and the enabled state of a picker that is shown.
    ///
    /// - Parameters:
    ///   - item: The picker.
    ///   - selectedIndex: The option in use.
    ///   - isEnabled: Whether the person can change the picker now.
    public func updateCaptureControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async {
        await controlsHardware?.updateControl(item, selectedIndex: selectedIndex, isEnabled: isEnabled)
    }
}
