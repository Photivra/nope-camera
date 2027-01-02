import NopeCore
import SwiftUI

extension CameraWarnings {
    /// "Saving to Photos" while photos meant for an external drive go to Photos instead (issue #251).
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: Not used.
    static func photoDrive(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> CameraWarning? {
        context.model.photoDriveProblem.map {
            CameraWarning(id: "photoDrive", title: PhotoDriveText.savingToPhotosTitle, explanation: PhotoDriveText.sentence(for: $0))
        }
    }

    /// "Storage Low" when fewer than `DeviceStatus.lowStoragePhotoCount` photos fit, or
    /// "Storage Full" when the next one doesn't (issue #44).
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: Not used.
    static func storage(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> CameraWarning? {
        if let warning = context.model.storageWarning, context.model.storageWarningDrive != nil {
            return CameraWarning(id: "storage", title: PhotoDriveText.almostFullTitle, explanation: PhotoDriveText.almostFull(warning))
        }
        switch context.model.storageWarning {
        case nil:
            return nil
        case .low(let photosThatFit):
            return CameraWarning(
                id: "storage",
                title: String(localized: "Storage Low", bundle: .module, comment: "Warning chip on the camera: the device is almost out of storage for photos."),
                explanation: String(localized: "Photos that still fit on this device: about \(photosThatFit).", bundle: .module, comment: "Explanation of the Storage Low warning on the camera. The number is an estimate of how many more photos, with the chosen formats, fit in the device's free storage."))
        case .full:
            return CameraWarning(
                id: "storage",
                title: String(localized: "Storage Full", bundle: .module, comment: "Warning chip on the camera: the device has no room for another photo."),
                explanation: String(localized: "The next photo won't fit. Free up storage on this device to keep taking photos.", bundle: .module, comment: "Explanation of the Storage Full warning on the camera: saving another photo would fail until the person frees storage."))
        }
    }

    /// "Battery Low" at 3% or less while the device isn't plugged in (issue #44,
    /// `DeviceStatus.lowBatteryLevel`).
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - lastSignature: Not used.
    static func battery(_ context: CameraControlContext, lastSignature: SignatureStatus?) -> CameraWarning? {
        // While a video is recorded its banner says so instead (``RecordingBanner``).
        guard !context.model.isBatteryLowWhileRecording, let warning = context.model.deviceStatus.batteryWarning else { return nil }
        let percent = (Double(warning.percent) / 100).formatted(.percent)
        // Keep Screen On isn't used while Battery Low shows (issue #97), and the warning says so.
        let isKeepScreenOnHeldBack = context.offersKeepScreenOn && context.settings.keepsScreenOn
        let explanation: String =
            switch (warning.isLowPowerMode, isKeepScreenOnHeldBack) {
            case (true, false):
                String(localized: "Battery at \(percent). Low Power Mode is on.", bundle: .module, comment: "Explanation of the Battery Low warning on the camera while Low Power Mode is on. The value is the battery charge as a percentage, such as 3%, formatted by the system. Low Power Mode is Apple's name for the iPhone and iPad setting.")
            case (false, false):
                String(localized: "Battery at \(percent). Charge the device soon to keep taking photos.", bundle: .module, comment: "Explanation of the Battery Low warning on the camera. The value is the battery charge as a percentage, such as 3%, formatted by the system.")
            case (true, true):
                String(localized: "Battery at \(percent). Low Power Mode is on. Keep Screen On is not used now.", bundle: .module, comment: "Explanation of the Battery Low warning on the camera while Low Power Mode is on and the Keep Screen On switch is on: the screen may lock by itself again until the battery is charged. The value is the battery charge as a percentage, such as 3%, formatted by the system. Low Power Mode is Apple's name for the iPhone and iPad setting; Keep Screen On is the name of the app's switch. Approved by the maintainer, 2026-12-31.")
            case (false, true):
                String(localized: "Battery at \(percent). Charge the device soon to keep taking photos. Keep Screen On is not used now.", bundle: .module, comment: "Explanation of the Battery Low warning on the camera while the Keep Screen On switch is on: the screen may lock by itself again until the battery is charged. The value is the battery charge as a percentage, such as 3%, formatted by the system. Keep Screen On is the name of the app's switch. Approved by the maintainer, 2026-12-31.")
            }
        return CameraWarning(
            id: "battery",
            title: String(localized: "Battery Low", bundle: .module, comment: "Warning chip on the camera: the battery is low and the device isn't charging."),
            explanation: explanation)
    }
}

/// Announces the drive, storage and battery warnings to VoiceOver when they first appear or change,
/// so a person who isn't looking at the screen hears them (issue #44).
struct ResourceWarningAnnouncements: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Creates the announcements.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The content with the announcements attached.
    ///
    /// - Parameter content: The camera.
    func body(content: Content) -> some View {
        content
            // Only a change between none, low and full is announced, not each photo that lowers
            // the count.
            .onChange(of: isStorageFull) { _, _ in
                if let warning = model.storageWarning, model.storageWarningDrive != nil {
                    return Self.announce("\(PhotoDriveText.almostFullTitle). \(PhotoDriveText.almostFull(warning))")
                }
                switch model.storageWarning {
                case nil:
                    break
                case .low(let photosThatFit):
                    Self.announce(String(localized: "Storage low. Photos that still fit on this device: about \(photosThatFit).", bundle: .module, comment: "Announced to VoiceOver when the device is almost out of storage. The number is an estimate of how many more photos fit."))
                case .full:
                    Self.announce(String(localized: "Storage full. The next photo won't fit.", bundle: .module, comment: "Announced to VoiceOver when the device has no room for another photo."))
                }
            }
            // Also when it holds as the camera opens: the person expects the photos on the drive.
            .onChange(of: model.photoDriveProblem, initial: true) { _, problem in
                if let problem {
                    Self.announce("\(PhotoDriveText.savingToPhotosTitle). \(PhotoDriveText.sentence(for: problem))")
                }
            }
            .onChange(of: model.deviceStatus.batteryWarning != nil) { _, isLow in
                if isLow {
                    Self.announce(String(localized: "The battery is low.", bundle: .module, comment: "Announced to VoiceOver when the battery is low and the device isn't charging."))
                }
            }
    }

    /// `nil` without a storage warning, `false` when storage is low, `true` when it is full.
    private var isStorageFull: Bool? {
        model.storageWarning.map { $0 == .full }
    }

    /// Posts a VoiceOver announcement.
    ///
    /// - Parameter message: What to say.
    private static func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

extension View {
    /// Announces storage and battery warnings (``ResourceWarningAnnouncements``).
    ///
    /// - Parameter model: The camera model.
    func announcesResourceWarnings(_ model: CameraModel) -> some View {
        modifier(ResourceWarningAnnouncements(model: model))
    }
}
