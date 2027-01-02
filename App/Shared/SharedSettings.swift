import AppIntents
import Foundation
import NopeCore
import os

/// The person's settings as the app and its extensions share them (issue #42): the App Group's
/// store, the change signal between processes, and the copy handed to the Lock Screen camera.
///
/// Compiled into the app, the Lock Screen camera and the controls (App/Shared). Each target reads
/// the App Group's identifier from its own Info.plist (`NopeAppGroupIdentifier`, filled in from
/// `NOPE_APP_GROUP_IDENTIFIER` in `Config/Base.xcconfig`). The Lock Screen camera has none, because
/// Apple doesn't let a capture extension use the App Group's container; it reads the
/// ``OpenCameraIntent`` app context instead (``NopeSettingsSnapshot``).
///
/// A later target that shows or changes settings (a Live Activity, a widget) uses the same
/// three pieces: ``store()``, ``changeSignal`` and, after a change, ``publishToLockScreenCamera(_:)``.
enum SharedSettings {
    /// The App Group's identifier from this target's Info.plist, or `nil` in the Lock Screen
    /// camera.
    static let groupIdentifier = SharedSettingsStore.groupIdentifier(infoDictionary: Bundle.main.infoDictionary)

    /// Logs a control's hand-off to the Lock Screen camera that wasn't confirmed; no setting is
    /// logged.
    private static let logger = Logger(subsystem: "com.photivra.nope", category: "SharedSettings")

    /// The App Group's settings store, or `nil` in a target without the App Group.
    ///
    /// - Returns: The shared store.
    static func store() -> UserDefaults? {
        groupIdentifier.flatMap(SharedSettingsStore.defaults(groupIdentifier:))
    }

    /// The app's settings store: the shared one, with Last Photo Opens decided once from whether
    /// 1.0.0 used it, then the settings of earlier versions copied in once from the app's own
    /// `UserDefaults`; or the app's own if the App Group is missing, where Last Photo Opens reads
    /// as its default, Photos.
    ///
    /// Only the app calls this (see ``SharedSettingsStore/prepareAppStore(from:domainName:to:)``).
    ///
    /// - Returns: The store for the app's `NopeSettings`.
    static func appStore() -> UserDefaults {
        guard let shared = store(), let domain = Bundle.main.bundleIdentifier else { return .standard }
        // Reads the 1.0.0 marker before the copy writes it (issue #263).
        let isUpdate = shared.object(forKey: SharedSettingsStore.migrationKey) != nil
        SharedSettingsStore.prepareAppStore(from: .standard, domainName: domain, to: shared)
        // 1.2 starts new installs on RAW and HEIF; a person updating who never chose formats
        // keeps RAW only, as before.
        SharedSettingsStore.keepEarlierFormats([.raw], of: FactorySettingsConfig.values.save, in: shared, isUpdate: isUpdate)
        return shared
    }

    /// The signal that tells the app and its controls the settings changed, or `nil` without the
    /// App Group.
    static var changeSignal: DarwinSettingsChangeSignal? {
        groupIdentifier.map { DarwinSettingsChangeSignal(name: SharedSettingsStore.changeSignalName(groupIdentifier: $0)) }
    }

    /// Hands a copy of the settings to the Lock Screen camera, which reads it when it opens, and
    /// reads it back (``LockScreenCopyOutcome/handOver(_:using:)``, issue #134).
    ///
    /// The controls call this after they change a setting: they can't show anything, so the
    /// outcome is logged, and the app confirms the copy the next time it is in the foreground
    /// (``LockScreenCopyStatus/returnedToForeground()``). The app itself uses a
    /// ``LockScreenCopyStatus``, which Settings shows. Apple documents writing the app context from
    /// the app and the capture extension; that a control's write arrives is an assumption to
    /// verify on a device (docs/TESTING.md, "On-device checks").
    ///
    /// - Parameter settings: The settings to copy.
    @MainActor
    static func publishToLockScreenCamera(_ settings: NopeSettings) async {
        let outcome = await LockScreenCopyOutcome.handOver({ try settings.makeLockScreenSnapshot() }, using: SystemLockScreenCopyHandOff())
        if outcome != .confirmed {
            logger.error("Settings snapshot handed to the Lock Screen camera was not confirmed")
        }
    }
}

/// The system's hand-off to the Lock Screen camera: the "Open nope." intent's app context
/// (`CameraCaptureIntent.updateAppContext(_:)` and `appContext`, App Intents, iOS 18), at most
/// 4 KB, which the Lock Screen camera reads when it opens (issue #134).
///
/// That reading the app context back in the app returns what the Lock Screen camera gets is
/// device check 14 (docs/plans/1.1.0.md, R8). If the read throws, the hand-off counts as sent and
/// unconfirmed, and Settings shows nothing (``LockScreenCopyOutcome/unconfirmed``).
struct SystemLockScreenCopyHandOff: LockScreenCopyHandOff {
    /// Writes the copy into the intent's app context.
    ///
    /// - Parameter snapshot: The copy.
    /// - Throws: The system's error.
    func send(_ snapshot: NopeSettingsSnapshot) async throws {
        try await OpenCameraIntent.updateAppContext(LockScreenSettingsCopy(snapshot))
    }

    /// Reads the intent's app context.
    ///
    /// - Returns: The copy, or `nil` when there is none.
    /// - Throws: ``LockScreenSettingsCopy/Unreadable`` for a copy that is there but can't be
    ///   decoded, damaged or failing its checksum, as the Lock Screen camera would find it
    ///   (`try?`, so its first-launch settings); the system's error otherwise. Whether the system
    ///   passes a decoding error through unchanged is part of device check 14; if it wraps it, the
    ///   hand-off counts as unconfirmed and Settings shows nothing.
    func readBack() async throws -> NopeSettingsSnapshot? {
        do {
            return try await OpenCameraIntent.appContext?.snapshot
        } catch is DecodingError {
            throw LockScreenSettingsCopy.Unreadable()
        }
    }
}

/// The identifiers of the app's Control Center and Lock Screen controls, stable across releases
/// so a placed control keeps working. The app uses them to refresh a control after a change.
///
/// Each is `<prefix>.<control>`, with the prefix from this target's Info.plist
/// (`NopeControlKindPrefix`, filled in from `NOPE_CONTROL_KIND_PREFIX` in
/// `App/NopeUI/Configs/Brand.xcconfig`): `com.photivra.nope.controls.open-camera` and
/// `com.photivra.nope.controls.night-mode` for this app, the kinds of every earlier version, and
/// `com.photivra.nope.controls.light-meter` since 1.2 and `com.photivra.nope.controls.video` since
/// 1.3. The app and the controls have the key; the Lock Screen camera compiles this file but never reads
/// the kinds.
enum NopeControlKind {
    /// The prefix from this target's Info.plist. Empty only when the build didn't fill it in,
    /// which the app and the controls never are; the kinds then match no placed control, so the
    /// mistake shows at once instead of silently using another app's kinds.
    static let prefix = SharedSettingsStore.controlKindPrefix(infoDictionary: Bundle.main.infoDictionary) ?? ""

    /// The Open Camera button.
    static let openCamera = "\(prefix).open-camera"

    /// The Night Mode switch.
    static let nightMode = "\(prefix).night-mode"

    /// The Light Meter button (issue #390).
    static let lightMeter = "\(prefix).light-meter"

    /// The Open in Video button (issue #22).
    static let video = "\(prefix).video"
}
