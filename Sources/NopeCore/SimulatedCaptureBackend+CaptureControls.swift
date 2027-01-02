import Foundation

/// The capture button of the simulated camera: a button that takes every picker and never
/// reports a pick, so an interface's setting for it can be shown and tested without a device.
/// The Simulator has no Camera Control; the real button is checked on a device
/// (docs/TESTING.md, "Camera Control on a device").
extension SimulatedCaptureBackend: CaptureControlsBackend {
    /// No picks: the stream is already finished.
    public var captureControlPicks: AsyncStream<CaptureControlPick> {
        AsyncStream { $0.finish() }
    }

    /// The simulated button shows pickers.
    ///
    /// - Returns: `true`.
    public func supportsCaptureControls() async -> Bool {
        true
    }

    /// Takes every picker.
    ///
    /// - Parameter pickers: The pickers.
    /// - Returns: The item of each picker, in order.
    public func setCaptureControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem] {
        pickers.map(\.item)
    }

    /// Does nothing: the simulated button draws no picker.
    ///
    /// - Parameters:
    ///   - item: The picker.
    ///   - selectedIndex: The option in use.
    ///   - isEnabled: Whether the person can change the picker.
    public func updateCaptureControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async {}
}
