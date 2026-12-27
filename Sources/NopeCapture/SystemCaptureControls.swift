import AVFoundation
import NopeCore

/// The capture button's pickers on a real device: one `AVCaptureIndexPicker` per picker, added
/// to the capture session (the Camera Control, on iPhones that have one).
///
/// Written from Apple's article "Enhancing your app experience with the Camera Control":
///
/// - Controls are added only where `AVCaptureSession.supportsControls` is `true`, each after
///   `canAddControl(_:)`, which is `false` once the session holds `maxControlsCount` controls,
///   inside one configuration transaction that first removes the controls from before.
/// - The system shows the controls only when the session has a controls delegate
///   (`setControlsDelegate(_:queue:)`). This class is that delegate; its methods do nothing,
///   because the pickers lie over the viewfinder and change no layout.
/// - Each picker reports a pick on the session's queue (`setActionQueue(_:action:)`).
///
/// It holds no decision: which pickers exist, their options and what a pick does are
/// ``NopeCore/CameraModel``'s, tested there. This file needs a device with the button, so it is
/// excluded from the coverage gate and verified on a device (docs/TESTING.md, "Camera Control on
/// a device").
///
/// `@unchecked Sendable`: every mutable property and every session call is confined to `queue`.
final class SystemCaptureControls: NSObject, AVCaptureSessionControlsDelegate, @unchecked Sendable {
    /// Each option the person chooses.
    let picks: AsyncStream<CaptureControlPick>

    /// Feeds ``picks``.
    private let continuation: AsyncStream<CaptureControlPick>.Continuation

    /// The capture session.
    private let session: AVCaptureSession

    /// The serial queue every session call runs on.
    private let queue: DispatchQueue

    /// The session's pickers, by item. Queue-confined.
    private var pickers: [CaptureControlItem: AVCaptureIndexPicker] = [:]

    /// Whether the session has its controls delegate. Queue-confined.
    private var hasDelegate = false

    /// Creates the adapter.
    ///
    /// - Parameters:
    ///   - session: The capture session.
    ///   - queue: The serial queue every session call runs on.
    init(session: AVCaptureSession, queue: DispatchQueue) {
        self.session = session
        self.queue = queue
        (picks, continuation) = AsyncStream.makeStream(of: CaptureControlPick.self)
        super.init()
    }

    deinit {
        continuation.finish()
    }

    /// Whether the session can hold controls, read on `queue`.
    func isSupported() async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: self.session.supportsControls) }
        }
    }

    /// Replaces the session's controls, on `queue`.
    ///
    /// - Parameter pickers: The pickers, in order.
    /// - Returns: The items of the pickers the session took.
    func set(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem] {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: self.replace(with: pickers)) }
        }
    }

    /// Sets a picker's selection and enabled state, on `queue`.
    ///
    /// - Parameters:
    ///   - item: The picker.
    ///   - selectedIndex: The option in use; ignored if the picker has no such option.
    ///   - isEnabled: Whether the person can change the picker.
    func update(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                if let picker = self.pickers[item] {
                    picker.isEnabled = isEnabled
                    if (0..<picker.numberOfIndexes).contains(selectedIndex), picker.selectedIndex != selectedIndex {
                        picker.selectedIndex = selectedIndex
                    }
                }
                continuation.resume()
            }
        }
    }

    /// Removes the session's controls and adds the new ones. Queue-confined.
    ///
    /// - Parameter descriptions: The pickers, in order.
    /// - Returns: The items of the pickers the session took.
    private func replace(with descriptions: [CaptureControlPicker]) -> [CaptureControlItem] {
        guard session.supportsControls else { return [] }
        if !hasDelegate {
            session.setControlsDelegate(self, queue: queue)
            hasDelegate = true
        }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        for control in session.controls { session.removeControl(control) }
        pickers = [:]
        var taken: [CaptureControlItem] = []
        for description in descriptions where !description.optionTitles.isEmpty {
            let picker = AVCaptureIndexPicker(
                description.title, symbolName: description.symbolName, localizedIndexTitles: description.optionTitles)
            if description.optionTitles.indices.contains(description.selectedIndex) {
                picker.selectedIndex = description.selectedIndex
            }
            picker.isEnabled = description.isEnabled
            let item = description.item
            picker.setActionQueue(queue) { [continuation] index in
                continuation.yield(CaptureControlPick(item: item, index: index))
            }
            guard session.canAddControl(picker) else { continue }
            session.addControl(picker)
            pickers[item] = picker
            taken.append(item)
        }
        return taken
    }

    // MARK: - AVCaptureSessionControlsDelegate

    /// The system showed the controls. Nothing to do.
    func sessionControlsDidBecomeActive(_ session: AVCaptureSession) {}

    /// The controls will fill the screen. Nothing to do.
    func sessionControlsWillEnterFullscreenAppearance(_ session: AVCaptureSession) {}

    /// The controls will leave the full screen. Nothing to do.
    func sessionControlsWillExitFullscreenAppearance(_ session: AVCaptureSession) {}

    /// The system dismissed the controls. Nothing to do.
    func sessionControlsDidBecomeInactive(_ session: AVCaptureSession) {}
}

extension SystemCaptureHardware: CaptureControlsHardware {
    /// Each option the person chooses on the button.
    var controlPicks: AsyncStream<CaptureControlPick> { buttonControls.picks }

    /// Whether the session can hold controls.
    func supportsControls() async -> Bool {
        await buttonControls.isSupported()
    }

    /// Replaces the session's controls.
    ///
    /// - Parameter pickers: The pickers, in order.
    /// - Returns: The items of the pickers the session took.
    func setControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem] {
        await buttonControls.set(pickers)
    }

    /// Sets a picker's selection and enabled state.
    ///
    /// - Parameters:
    ///   - item: The picker.
    ///   - selectedIndex: The option in use.
    ///   - isEnabled: Whether the person can change the picker.
    func updateControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async {
        await buttonControls.update(item, selectedIndex: selectedIndex, isEnabled: isEnabled)
    }
}
