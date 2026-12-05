import NopeCore
import SwiftUI

/// The words of Half-Press (issue #130; docs/design/release-1.1.md, section 3A, strings 233 to
/// 237).
enum HalfPressText {
    /// The name of a choice, as the menu and its value show it (string 233).
    ///
    /// - Parameter choice: The choice.
    /// - Returns: "Off", "Focus and Exposure" or "Focus".
    static func name(_ choice: HalfPress) -> LocalizedStringResource {
        switch choice {
        case .off:
            LocalizedStringResource(
                "Half-Press: Off", defaultValue: "Off", bundle: SettingsText.bundle,
                comment: "Half-Press menu choice in Settings › Camera (issue #130): a light press on the Camera Control does nothing.")
        case .focusAndExposure:
            LocalizedStringResource(
                "Half-Press: Focus and Exposure", defaultValue: "Focus and Exposure", bundle: SettingsText.bundle,
                comment: "Half-Press menu choice in Settings › Camera, the default (issue #130): a light press on the Camera Control locks focus and exposure while it is held.")
        case .focus:
            LocalizedStringResource(
                "Half-Press: Focus", defaultValue: "Focus", bundle: SettingsText.bundle,
                comment: "Half-Press menu choice in Settings › Camera (issue #130): a light press on the Camera Control locks focus alone while it is held; exposure keeps adjusting.")
        }
    }

    /// The explanation under the row, the same for every choice (string 234).
    static let explanation = Text(
        "A light press on the Camera Control locks focus, or focus and exposure, while you hold it. Press all the way to take the photo. Let go to unlock. A light press does nothing while focus is locked on the screen or Manual Controls are on.",
        tableName: "Honesty", bundle: .module,
        comment: "Explanation under the Half-Press menu in Settings › Camera (issue #130). Camera Control is Apple's name for the camera button on recent iPhones; Manual Controls is the name of nope.'s button; use its translation. Must not claim more than the English. Draft for the Honesty review.")

    /// The value where the device has no Camera Control (string 235).
    static let notAvailable = LocalizedStringResource(
        "Half-Press: Not Available", defaultValue: "Not Available", bundle: SettingsText.bundle,
        comment: "Value of the Half-Press row in Settings › Camera on a device without a Camera Control (issue #130).")

    /// Why the setting can't be used, under "Not Available" (string 235: the catalog's device
    /// variation names the iPhone or the iPad).
    static let noCameraControl = Text(
        "This iPhone has no Camera Control.", tableName: "Honesty", bundle: .module,
        comment: "Under Not Available in the Half-Press row, on a device without a Camera Control (issue #130). Camera Control is Apple's name for the camera button on recent iPhones. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Draft for the Honesty review.")

    /// The sentence on the Accessibility page, in Focus and Exposure Lock, on a device with a
    /// Camera Control (string 237).
    static let accessibilitySentence = Text(
        "With Half-Press on in Settings › Camera, a light press on the Camera Control locks while you hold it. Lock on the screen does the same without the Camera Control.",
        tableName: "Honesty", bundle: .module,
        comment: "Accessibility screen, Focus and Exposure Lock, on a device with a Camera Control (issue #130). Half-Press, Settings, Camera and Lock are names in nope.; use their translations. Camera Control is Apple's name. Must not claim more than the English. Draft for the Honesty review.")

    /// The pill's short text for a lock: "AE/AF", "AF-L" or "AE-L", as the on-screen lock shows
    /// (docs/design/release-1.1.md, 3A.4).
    ///
    /// - Parameter lock: The lock.
    /// - Returns: The text, not translated, as the lock pill's is.
    static func pillText(_ lock: HalfPressLock) -> String {
        switch lock {
        case .focusAndExposure: "AE/AF"
        case .focus: "AF-L"
        case .exposure: "AE-L"
        }
    }

    /// What VoiceOver says once when a light press locks (string 236, and the existing "Focus and
    /// exposure locked").
    ///
    /// - Parameter lock: The lock.
    /// - Returns: The announcement.
    static func locked(_ lock: HalfPressLock) -> String {
        switch lock {
        case .focusAndExposure: FocusText.announcement(isLocked: true)
        case .focus:
            String(localized: "Focus locked", bundle: .module, comment: "VoiceOver announcement after a light press on the Camera Control locks focus alone (Half-Press, issue #130).")
        case .exposure:
            String(localized: "Exposure locked", bundle: .module, comment: "VoiceOver announcement after a light press on the Camera Control locks exposure alone, on a lens with fixed focus (Half-Press, issue #130).")
        }
    }

    /// What VoiceOver says when the light press is let go without a photo (string 236, and the
    /// existing "Focus and exposure unlocked").
    ///
    /// - Parameter lock: The lock that ended.
    /// - Returns: The announcement.
    static func unlocked(_ lock: HalfPressLock) -> String {
        switch lock {
        case .focusAndExposure: FocusText.announcement(isLocked: false)
        case .focus:
            String(localized: "Focus unlocked", bundle: .module, comment: "VoiceOver announcement after the Camera Control is let go and the focus lock of a light press ends (Half-Press, issue #130).")
        case .exposure:
            String(localized: "Exposure unlocked", bundle: .module, comment: "VoiceOver announcement after the Camera Control is let go and the exposure lock of a light press ends (Half-Press, issue #130).")
        }
    }

    /// The announcement for a change of the lock, or `nil` for none: one when a lock is set, one
    /// when it ends without a photo, and none after a photo, whose own announcements follow.
    ///
    /// - Parameters:
    ///   - old: The lock before.
    ///   - new: The lock now.
    ///   - tookPhoto: Whether the lock that ended took a photo (``HalfPressModel/lastLockTookPhoto``).
    /// - Returns: The announcement, or `nil`.
    static func announcement(from old: HalfPressLock?, to new: HalfPressLock?, tookPhoto: Bool) -> String? {
        if let new { return locked(new) }
        guard let old, !tookPhoto else { return nil }
        return unlocked(old)
    }
}

/// The Half-Press row of Settings › Camera (issue #130; docs/design/release-1.1.md, 3A.3): a menu
/// with Off, Focus and Exposure and Focus, and one explanation that doesn't change with the choice,
/// as Dim After. On a device without a Camera Control it is a value, "Not Available", with the
/// reason under it, never a dimmed menu, and the stored choice is kept.
struct HalfPressSettingRow: View {
    /// The settings.
    let settings: NopeSettings

    /// Whether the device has a Camera Control (``HalfPressModel/deviceHasCameraControl``).
    let hasCameraControl: Bool

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - hasCameraControl: Whether the device has a Camera Control.
    init(settings: NopeSettings, hasCameraControl: Bool) {
        self.settings = settings
        self.hasCameraControl = hasCameraControl
    }

    /// The menu with its explanation, or the value with its reason.
    var body: some View {
        if hasCameraControl {
            Picker(selection: Binding(get: { settings.halfPress }, set: { settings.setHalfPress($0) })) {
                ForEach(HalfPress.allCases, id: \.self) { choice in
                    Text(HalfPressText.name(choice)).tag(choice)
                }
            } label: {
                VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                    Text(SettingsText.halfPress)
                    HalfPressText.explanation
                        .font(.footnote)
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .pickerStyle(.menu)
            .settingsContainerRow(.halfPress)
        } else {
            SettingsValueLabel(
                title: Text(SettingsText.halfPress), value: Text(HalfPressText.notAvailable),
                note: HalfPressText.noCameraControl)
            .settingsRow(.halfPress)
        }
    }
}

/// VoiceOver's announcements of a light press's lock (docs/design/release-1.1.md, 3A.4): once when
/// the lock is set, and once when the button is let go without a photo.
struct HalfPressFeedback: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// The view, announcing each change of the lock.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content.onChange(of: model.halfPress.lock) { old, new in
            guard
                let announcement = HalfPressText.announcement(
                    from: old, to: new, tookPhoto: model.halfPress.lastLockTookPhoto)
            else { return }
            AccessibilityNotification.Announcement(announcement).post()
        }
    }
}

extension View {
    /// Announces a light press's lock of focus and exposure to VoiceOver (Half-Press, issue #130).
    /// The app's camera screen applies it once.
    ///
    /// - Parameter model: The camera model.
    /// - Returns: The view with the announcements.
    public func announcesHalfPress(_ model: CameraModel) -> some View {
        modifier(HalfPressFeedback(model: model))
    }
}
