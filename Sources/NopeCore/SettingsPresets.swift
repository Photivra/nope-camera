import Foundation
import Observation

/// A named snapshot of every setting (issue #72): what ``NopeSettings`` stores (formats, file
/// options, pairing, privacy, signing, location, mirroring, overlays, flash, night mode and any
/// setting added later) and the camera's own state (``CameraSetup``: lens, manual exposure, drive
/// and timer, bracketing, the interval series and the astro helper).
///
/// Stability: stable since 1.2.
///
/// The settings part is a ``NopeSettingsSnapshot``: every key ``NopeSettings`` stores, copied
/// as it is. A setting added in a later version is therefore part of every preset saved after it
/// exists, without changing this type, and a preset saved before it existed sets it to its
/// default when applied (``NopeSettings/apply(_:)``).
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): a preset holds settings only (Booleans,
/// names of choices, numbers and the name the person typed), never a photo or a location. Presets
/// are stored on the device with the settings and never leave it.
public struct SettingsPreset: Codable, Identifiable, Equatable, Sendable {
    /// The encoding version this version of the app writes. A preset written by a later version
    /// is still read: unknown values are ignored, and missing ones get their defaults.
    public static let encodingVersion = 1

    /// A stable identifier.
    public let id: UUID

    /// The name the person gave it, such as "Astro".
    public internal(set) var name: String

    /// The name as a resource that shows it exactly as typed, for the Shortcuts app. The name
    /// itself is never a string catalog key, so a name that matches one of the app's strings
    /// (such as "Preset") isn't translated: the key is a placeholder that the name fills.
    public var verbatimName: LocalizedStringResource {
        var interpolation = String.LocalizationValue.StringInterpolation(literalCapacity: 0, interpolationCount: 1)
        interpolation.appendInterpolation(name)
        return LocalizedStringResource(String.LocalizationValue(stringInterpolation: interpolation))
    }

    /// The encoding version the preset was written with.
    public let version: Int

    /// Every stored setting.
    public let settings: NopeSettingsSnapshot

    /// The camera's lens, exposure, drive and astro values.
    public let camera: CameraSetup

    /// The picture styles that were turned on, by identifier, never their tables (plan decision
    /// PS13), or `nil` for a preset saved without them (before picture styles, by an app with no
    /// style library, or while the library couldn't be read), which leaves the switches as they
    /// are.
    public let enabledPictureStyles: [PictureStyleID]?

    /// Creates a preset.
    ///
    /// - Parameters:
    ///   - id: A stable identifier.
    ///   - name: The preset's name.
    ///   - settings: Every stored setting.
    ///   - camera: The camera's state.
    ///   - enabledPictureStyles: The picture styles that were turned on, or `nil`.
    public init(
        id: UUID = UUID(), name: String, settings: NopeSettingsSnapshot, camera: CameraSetup,
        enabledPictureStyles: [PictureStyleID]? = nil
    ) {
        self.id = id
        self.name = name
        version = Self.encodingVersion
        self.settings = settings
        self.camera = camera
        self.enabledPictureStyles = enabledPictureStyles
    }

    /// Reads a preset. Only the identifier, the name and the settings are required; the version
    /// defaults to 1, the camera to ``CameraSetup/factory`` and the picture styles to `nil`.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: A `DecodingError` when a required value is missing or unreadable.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        version = (try? container.decodeIfPresent(Int.self, forKey: .version)) ?? 1
        settings = try container.decode(NopeSettingsSnapshot.self, forKey: .settings)
        camera = (try? container.decodeIfPresent(CameraSetup.self, forKey: .camera)) ?? .factory
        enabledPictureStyles = try? container.decodeIfPresent([PictureStyleID].self, forKey: .enabledPictureStyles)
    }

    /// The stored names of the values.
    enum CodingKeys: String, CodingKey {
        /// ``SettingsPreset/id``.
        case id
        /// ``SettingsPreset/name``.
        case name
        /// ``SettingsPreset/version``.
        case version
        /// ``SettingsPreset/settings``.
        case settings
        /// ``SettingsPreset/camera``.
        case camera
        /// ``SettingsPreset/enabledPictureStyles``.
        case enabledPictureStyles
    }

    /// The settings of a fresh install, which Factory Defaults applies: no stored setting
    /// (``NopeSettingsSnapshot/empty``), so every one is the app's factory value
    /// (``NopeConfiguration/factorySettings``), or the package's built-in value where the app's
    /// snapshot holds none.
    public static var factorySettings: NopeSettingsSnapshot {
        // A binary property list of an empty dictionary can always be written, so this can't
        // throw.
        NopeSettingsSnapshot(
            values: try! PropertyListSerialization.data(fromPropertyList: [String: Any](), format: .binary, options: 0))
    }
}

/// A preset to apply: the built-in Factory Defaults or one the person saved.
///
/// Stability: stable since 1.2.
public enum PresetChoice: Hashable, Sendable {
    /// Every setting as a fresh install has it. Always available, and can't be changed or
    /// deleted.
    case factoryDefaults

    /// A saved preset, by identifier (``SettingsPreset/id``).
    case saved(UUID)
}

/// Something about applying a preset that the person should be told.
///
/// Stability: stable since 1.2.
public enum PresetNotice: Equatable, Hashable, Sendable {
    /// The preset includes Location, but location access isn't allowed, so Location stays off.
    case locationNotAllowed

    /// The device has no lens like the preset's, so the lens didn't change.
    case lensUnavailable

    /// Some camera values were moved into what the lens supports, or left on Auto.
    case cameraValuesAdjusted

    /// The camera isn't on yet, so the lens and camera values didn't change; the other settings
    /// did.
    case cameraNotReady

    /// The camera is taking photos (a countdown, burst, series or astro run), so nothing changed.
    case cameraBusy

    /// The preset can't be read, so nothing changed.
    case unreadable

    /// The preset's picture style was deleted, or is turned off, so no style is chosen (plan
    /// section 4.6).
    case pictureStyleUnavailable
}

/// What happened when a preset was applied.
///
/// Stability: stable since 1.2.
public struct PresetApplyResult: Equatable, Sendable {
    /// The preset that was applied.
    public let choice: PresetChoice

    /// The preset's name, or `nil` for Factory Defaults, whose name an interface localizes.
    public let name: String?

    /// Whether the settings changed. `false` only with ``PresetNotice/cameraBusy`` or
    /// ``PresetNotice/unreadable``.
    public let isApplied: Bool

    /// What the person should be told, in the order it happened. Empty when everything applied
    /// as saved.
    public let notices: [PresetNotice]

    /// Whether the Privacy settings were left as they were, because an assistant applied the
    /// preset (``SettingsPresets/apply(_:camera:location:keepsPrivacySettings:)``). The answer
    /// says so.
    public let keptPrivacySettings: Bool

    /// Creates a result.
    ///
    /// - Parameters:
    ///   - choice: The preset.
    ///   - name: Its name, or `nil` for Factory Defaults.
    ///   - isApplied: Whether the settings changed.
    ///   - notices: What the person should be told.
    ///   - keptPrivacySettings: Whether the Privacy settings were left as they were.
    public init(
        choice: PresetChoice, name: String?, isApplied: Bool, notices: [PresetNotice], keptPrivacySettings: Bool = false
    ) {
        self.choice = choice
        self.name = name
        self.isApplied = isApplied
        self.notices = notices
        self.keptPrivacySettings = keptPrivacySettings
    }
}

/// Why a preset name can't be used.
///
/// Stability: stable since 1.2.
public enum PresetNameProblem: Error, Equatable, Sendable {
    /// The name is empty or only spaces.
    case empty

    /// The name is longer than ``SettingsPresets/maximumNameLength`` characters.
    case tooLong

    /// Another saved preset already has this name (ignoring case).
    case duplicate
}

/// The person's saved settings presets, and the built-in Factory Defaults (issue #72).
///
/// Stability: stable since 1.2.
///
/// Every interface uses the same object: it lists ``saved``, saves the current settings with
/// ``saveCurrent(named:camera:)``, renames and deletes with ``rename(_:to:)`` and
/// ``delete(_:)``, and applies with ``apply(_:camera:location:keepsPrivacySettings:)``. The rules live here:
///
/// - A preset changes settings only when the person applies it; nothing is ever applied on its
///   own (owner principle: the app never changes manual settings by itself).
/// - Applying replaces every setting at once. Factory Defaults returns every setting to a fresh
///   install's, without deleting saved presets.
/// - A preset never bypasses a permission: Location is turned on through
///   ``LocationTagging/turnOn(in:)``, which asks for access, and stays off with
///   ``PresetNotice/locationNotAllowed`` when access isn't allowed.
/// - The last apply can be undone (``undo(camera:location:)``), so a preset chosen by mistake
///   costs nothing.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): presets are stored in the same
/// on-device store as the settings, under their own key, and never leave the device. They aren't
/// part of the settings snapshot the Lock Screen camera gets.
///
/// ```swift
/// let presets = SettingsPresets(settings: settings)
/// try presets.saveCurrent(named: "Astro", camera: model)
/// let result = await presets.apply(.factoryDefaults, camera: model, location: model.location)
/// ```
@MainActor
@Observable
public final class SettingsPresets {
    /// The longest name a preset may have, in characters: the app's
    /// ``DriveOptions/maximumPresetNameLength``, from the settings' configuration (decision 211,
    /// item A17).
    public var maximumNameLength: Int {
        settings.configuration.drive.maximumPresetNameLength
    }

    /// The saved presets, sorted by name.
    public private(set) var saved: [SettingsPreset]

    /// The result of the last apply, for an interface to show, or `nil` before any (and after an
    /// undo).
    public private(set) var lastResult: PresetApplyResult?

    /// Whether a preset is being applied now; another apply waits for it to finish.
    public private(set) var isApplying = false

    /// The settings and camera from before the last apply, which ``undo(camera:location:)``
    /// restores, or `nil` when there is nothing to undo. Internal so tests can give it one that
    /// can't be read.
    var beforeLastApply: SettingsPreset?

    /// Whether the last apply changed Shutter Sound and Shooting Modes, so
    /// ``undo(camera:location:)`` puts them back: only Factory Defaults does (docs/plans/1.1.0.md,
    /// decision 5; docs/design/release-1.1.md, section 27). After a saved preset, undo keeps them
    /// as they are now, as the apply did.
    private var undoRestoresShutterSound = false

    /// Where Record Run stood before the last apply set it to zero, which ``undo(camera:location:)``
    /// puts back, or `nil` when the apply left it alone: only Factory Defaults sets it to zero.
    ///
    /// Privacy rule (docs/PRIVACY.md, "Settings"): the count says how much was recorded since it was
    /// last at zero, so Factory Defaults doesn't keep it.
    private var recordRunBeforeLastApply: RecordRun?

    /// Whether the last apply changed When Sharing, so ``undo(camera:location:)`` puts it back:
    /// only Factory Defaults applied in the app does (docs/plans/1.1.0.md, 3.9).
    private var undoRestoresWhenSharing = false

    /// The "Manual controls" option (``NopeSettings/showsManualControls``) the last apply or
    /// undo set up on the camera itself, until ``handlesManualControlsChange(to:)`` reports it.
    private var manualControlsSetUp: Bool?

    /// The settings the presets snapshot and replace.
    private let settings: NopeSettings

    /// The person's picture styles, whose switches presets save and apply, or `nil` for an app
    /// without them.
    private let pictureStyles: PictureStyles?

    /// The app's own settings that a preset saved before them leaves as they are
    /// (``olderPresetsKeep(_:)``): each key, with the default's stored form.
    private var appSettingsOlderPresetsKeep: [String: Data] = [:]

    /// Loads the saved presets from the settings' store.
    ///
    /// - Parameters:
    ///   - settings: The person's settings. Presets are stored in the same store.
    ///   - pictureStyles: The person's picture styles, or `nil` for an app without them.
    public init(settings: NopeSettings, pictureStyles: PictureStyles? = nil) {
        self.settings = settings
        self.pictureStyles = pictureStyles
        saved = Self.usablePresets(in: settings)
    }

    /// Says that a preset saved before one of the app's own settings existed leaves that setting as
    /// it is, as an older preset leaves the look. Without this it returns the setting to its default.
    ///
    /// Call it once for each such setting, right after creating the presets and before one is saved
    /// or applied: a preset saved from then on holds the setting even while it is at its default, so
    /// applying it brings the default back. Factory Defaults still returns the setting to its default.
    ///
    /// ```swift
    /// let presets = SettingsPresets(settings: settings)
    /// presets.olderPresetsKeep(.finish)
    /// ```
    ///
    /// - Parameter setting: The setting. One kept on its own (``AppSettingScope/onItsOwn``) is in no
    ///   preset, so nothing changes for it.
    public func olderPresetsKeep<Value>(_ setting: AppSetting<Value>) {
        guard setting.scope == .withSettings else { return }
        appSettingsOlderPresetsKeep[setting.key] = setting.encoded(setting.defaultValue)
    }

    /// Reads the saved presets from the store again, for an app whose store changed without this
    /// object: another process of the app saved a preset, or the app's own ``SettingsStoring``
    /// received one from elsewhere. ``NopeSettings/reload()`` does the same for the settings.
    ///
    /// The settings don't change, and neither does what ``undo(camera:location:)`` restores.
    ///
    /// - Returns: `true` when the list changed.
    @discardableResult
    public func reload() -> Bool {
        let stored = Self.usablePresets(in: settings)
        guard stored != saved else { return false }
        saved = stored
        return true
    }

    /// The saved presets in the settings' store, with names an interface can show.
    ///
    /// Stored names are cleaned as typed ones are, so a damaged or crafted store can't show a
    /// name that reads differently from what it holds, or one too long to show.
    ///
    /// - Parameter settings: The person's settings.
    /// - Returns: The presets, sorted by name.
    private static func usablePresets(in settings: NopeSettings) -> [SettingsPreset] {
        let longest = settings.configuration.drive.maximumPresetNameLength
        return load(from: settings.store).compactMap { preset in
            var preset = preset
            preset.name = String(trimmed(preset.name).prefix(longest))
            return preset.name.isEmpty ? nil : preset
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The identifiers of the picture styles turned on now, or `nil` without a style library or
    /// while it can't be read, as while the device is locked: which styles are on isn't known
    /// then, so a preset saved meanwhile leaves the switches as they are when it is applied.
    private func enabledPictureStyleIDs() -> [PictureStyleID]? {
        guard let pictureStyles else { return nil }
        pictureStyles.reloadIfNeeded()
        guard pictureStyles.isLoaded else { return nil }
        return pictureStyles.library.enabledStyles.map(\.id)
    }

    /// Whether ``undo(camera:location:)`` would restore anything.
    public var canUndo: Bool {
        beforeLastApply != nil
    }

    /// The saved preset with an identifier.
    ///
    /// - Parameter id: The identifier.
    /// - Returns: The preset, or `nil`.
    public func preset(withID id: UUID) -> SettingsPreset? {
        saved.first { $0.id == id }
    }

    /// Checks a name for a new or renamed preset.
    ///
    /// - Parameters:
    ///   - name: The name as typed. Spaces at either end are ignored.
    ///   - id: The preset being renamed, which may keep its own name, or `nil` for a new one.
    /// - Returns: Why the name can't be used, or `nil` when it can.
    public func problem(withName name: String, renaming id: UUID? = nil) -> PresetNameProblem? {
        let name = Self.trimmed(name)
        if name.isEmpty { return .empty }
        if name.count > maximumNameLength { return .tooLong }
        let isTaken = saved.contains { $0.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame }
        return isTaken ? .duplicate : nil
    }

    /// Saves the current settings, and the camera's state, as a new preset.
    ///
    /// - Parameters:
    ///   - name: The name, which ``problem(withName:renaming:)`` must accept.
    ///   - camera: The camera, whose ``CameraModel/cameraSetup`` is saved, or `nil` to save
    ///     ``CameraSetup/factory``.
    /// - Returns: The new preset.
    /// - Throws: A ``PresetNameProblem`` for a name that can't be used, or an error from
    ///   ``NopeSettings/makeSnapshot()``.
    @discardableResult
    public func saveCurrent(named name: String, camera: CameraModel?) throws -> SettingsPreset {
        if let problem = problem(withName: name) { throw problem }
        // The look is written even while it is the default, so this preset holds it and isn't
        // taken for one from before 1.1.0 (docs/design/release-1.1.md, 13.5).
        settings.storeLook()
        // The same for the app's own settings that older presets leave as they are.
        settings.storeMissingAppValues(appSettingsOlderPresetsKeep)
        // The camera's Timer and Burst choices, which the app stores as they change, are stored
        // now too, so the preset holds the camera's own, with the delay even at its default
        // (issue #265).
        if let camera { settings.storeRememberedDrive(camera.rememberedDrive) }
        settings.storeTimerDelay()
        let preset = SettingsPreset(
            name: Self.trimmed(name), settings: try settings.makePresetSnapshot(), camera: camera?.cameraSetup ?? .factory,
            enabledPictureStyles: enabledPictureStyleIDs())
        saved.append(preset)
        store()
        return preset
    }

    /// Renames a saved preset.
    ///
    /// - Parameters:
    ///   - id: The preset.
    ///   - name: The new name, which ``problem(withName:renaming:)`` must accept.
    /// - Throws: A ``PresetNameProblem`` for a name that can't be used. A preset that doesn't
    ///   exist is ignored.
    public func rename(_ id: UUID, to name: String) throws {
        if let problem = problem(withName: name, renaming: id) { throw problem }
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index].name = Self.trimmed(name)
        store()
    }

    /// Deletes a saved preset. The settings don't change.
    ///
    /// - Parameter id: The preset.
    public func delete(_ id: UUID) {
        saved.removeAll { $0.id == id }
        store()
    }

    /// Applies a preset: every setting, then the camera's state.
    ///
    /// Shutter Sound is never stored in a preset and never changed by a saved one, so applying a
    /// preset never makes the phone start or stop making a sound; Factory Defaults turns it on,
    /// the default (docs/plans/1.1.0.md, decision 5; issue #233). When Sharing is the same: no preset stores or changes
    /// it, and Factory Defaults applied in the app sets it to As Saved (3.9); it is a Privacy
    /// setting, so Factory Defaults applied through an assistant leaves it as it is. Neutral File
    /// Names is never stored and never changed, by Factory Defaults either (decision 40). Shooting
    /// Modes (``NopeSettings/hiddenDriveModes``) is never stored either, so a saved preset never
    /// changes which controls exist; Factory Defaults shows every mode again
    /// (docs/design/release-1.1.md, section 27). Last Photo Opens is never stored either, as it is
    /// how the camera screen behaves; Factory Defaults sets Photos, the default of a new install
    /// (docs/design/release-1.1-final.md, 35.1). Calibration is never stored either, as it is
    /// about the device and the person's meter; Factory Defaults turns it off (issue #391). The
    /// overlay opacity is never stored either; Factory Defaults returns it to the app's first value (issue #446), and
    /// so with the hidden manual controls (``NopeSettings/hiddenManualControls``, issue #441) and the tools
    /// kept while the controls are hidden (``NopeSettings/cleanViewTools``, issue #447). The
    /// copyright line (``NopeSettings/setCopyrightNotice(_:)``) is never stored either: a preset
    /// only turns its switch on or off, and Factory Defaults applied in the app removes the line. A
    /// preset saved by 1.0.0 may hold a burst count,
    /// which 1.1.0 removed (issue #180): the preset applies, and the limit is ignored.
    ///
    /// The look (``NopeSettings/appearance`` and ``NopeSettings/customColors``) is stored in
    /// presets and applied with them, also through an assistant. A preset saved before 1.1.0
    /// holds no look and leaves it as it is; Factory Defaults returns to Standard and Standard's
    /// two custom colors (docs/design/release-1.1.md, 13.5 and 13.10).
    ///
    /// The app's own settings (``AppSetting``) are applied as their scope says. One the app named
    /// with ``olderPresetsKeep(_:)`` stays as it is when the preset was saved before it existed.
    ///
    /// The places the person moved overlays to (``OverlayOptions/places``) are stored in presets
    /// and applied with them. A preset saved before 1.2.0 holds none and leaves them as they
    /// are; Factory Defaults returns every overlay to the app's place (issue #259).
    ///
    /// The self-timer's delay, the burst speed and whether Timer is the chosen mode are stored in
    /// presets and applied with them, after the camera's own setup, also through an assistant
    /// (issue #265; docs/design/release-1.1-final.md, section 37). A preset saved before 1.1.0
    /// holds no delay: its Timer mode gives the delay, and any other mode leaves 3 seconds.
    /// Factory Defaults gives 3 seconds, Fast and Single.
    ///
    /// Assistant Access is never stored in a preset and never changed by one; Factory Defaults
    /// applied in the app (`keepsPrivacySettings` false) returns it to its defaults, off and
    /// Every Action, and removes the tip's counter (``AssistantSession/tipCounter``). Applied through an assistant (`keepsPrivacySettings` true), the Privacy
    /// settings (``NopeSettings/metadata``: Details in Each File, Location, Sign Each File) and
    /// Assistant Access stay as they are, and everything else applies
    /// (`docs/design/assistant-access.md`, 7.4).
    ///
    /// Side effects: changes and saves every setting; may show the system location prompt when
    /// the preset includes Location; may switch the lens, which restarts the camera.
    ///
    /// - Parameters:
    ///   - choice: The preset.
    ///   - camera: The camera to set up, or `nil` when there is none (the camera part is then
    ///     skipped, with ``PresetNotice/cameraNotReady``).
    ///   - location: Location tagging, or `nil` when the app has no location service, in which
    ///     case Location stays off.
    ///   - keepsPrivacySettings: Whether the Privacy settings stay as they are: `true` when an
    ///     assistant applies the preset.
    /// - Returns: What happened, also kept in ``lastResult``.
    @discardableResult
    public func apply(
        _ choice: PresetChoice, camera: CameraModel?, location: LocationTagging?, keepsPrivacySettings: Bool = false
    ) async -> PresetApplyResult {
        let preset: SettingsPreset? =
            switch choice {
            case .factoryDefaults:
                // No stored setting, so every one reads as the app's factory value; the camera
                // returns to the app's factory camera (decision 202).
                SettingsPreset(
                    name: "", settings: SettingsPreset.factorySettings, camera: settings.configuration.factoryCamera)
            case .saved(let id):
                self.preset(withID: id)
            }
        let name = choice == .factoryDefaults ? nil : preset?.name
        guard let preset else {
            return finish(PresetApplyResult(choice: choice, name: name, isApplied: false, notices: [.unreadable]))
        }
        guard camera?.isBusyForPresets != true, !isApplying else {
            return finish(PresetApplyResult(choice: choice, name: name, isApplied: false, notices: [.cameraBusy]))
        }
        // What Undo restores holds the camera's Timer and Burst choices and its delay, as a saved
        // preset does (issue #265).
        if let camera { settings.storeRememberedDrive(camera.rememberedDrive) }
        settings.storeTimerDelay()
        let before = try? SettingsPreset(
            name: "", settings: settings.makeSnapshot(), camera: camera?.cameraSetup ?? .factory,
            enabledPictureStyles: enabledPictureStyleIDs())
        let keepsAssistantAccess = keepsPrivacySettings || choice != .factoryDefaults
        let keepsShutterSound = choice != .factoryDefaults
        let keepsWhenSharing = keepsAssistantAccess
        let keepsLook = choice != .factoryDefaults && !NopeSettings.holdsLook(preset.settings)
        let keepsOverlayPlaces = choice != .factoryDefaults && !NopeSettings.holdsOverlayPlaces(preset.settings)
        let keepsVideo = choice != .factoryDefaults && !NopeSettings.holdsVideo(preset.settings)
        let keptAppValues =
            choice == .factoryDefaults
            ? [:] : settings.appValues(withKeys: appSettingsOlderPresetsKeep.keys, missingFrom: preset.settings)
        guard
            let notices = await replaceSettings(
                with: preset, camera: camera, location: location, keepsPrivacySettings: keepsPrivacySettings,
                keepsAssistantAccess: keepsAssistantAccess, keepsShutterSound: keepsShutterSound,
                keepsWhenSharing: keepsWhenSharing, keepsLook: keepsLook, keepsOverlayPlaces: keepsOverlayPlaces,
                keepsVideo: keepsVideo, keptAppValues: keptAppValues)
        else {
            return finish(PresetApplyResult(choice: choice, name: name, isApplied: false, notices: [.unreadable]))
        }
        beforeLastApply = before
        // Record Run's count is no setting, so no preset holds it; Factory Defaults starts it again.
        recordRunBeforeLastApply = choice == .factoryDefaults ? settings.recordRun : nil
        if choice == .factoryDefaults { settings.setRecordRun(.zero) }
        // Neither is the note about unrecognized entries: Factory Defaults turns it on and forgets the
        // entries already noted.
        if choice == .factoryDefaults { settings.resetUnrecognizedEntryNotes() }
        undoRestoresShutterSound = !keepsShutterSound
        undoRestoresWhenSharing = !keepsWhenSharing
        return finish(
            PresetApplyResult(
                choice: choice, name: name, isApplied: true, notices: notices, keptPrivacySettings: keepsPrivacySettings))
    }

    /// Returns every setting, and the camera, to what they were before the last apply.
    ///
    /// Side effects: as ``apply(_:camera:location:keepsPrivacySettings:)``.
    ///
    /// - Parameters:
    ///   - camera: The camera to set up again, or `nil`.
    ///   - location: Location tagging, or `nil`.
    /// - Returns: `true` when the settings were restored; `false`, with nothing changed, when
    ///   there was no apply to undo, the camera was busy, or the earlier settings couldn't be
    ///   read (they can't be restored, so Undo is no longer offered). An interface says so.
    @discardableResult
    public func undo(camera: CameraModel?, location: LocationTagging?) async -> Bool {
        guard let before = beforeLastApply, camera?.isBusyForPresets != true, !isApplying else { return false }
        beforeLastApply = nil
        // Undo never changes Assistant Access: it changes on its own page only. Shutter Sound,
        // Shooting Modes, Last Photo Opens and When Sharing come back only from Factory Defaults,
        // the one apply that changed them.
        guard
            await replaceSettings(
                with: before, camera: camera, location: location, keepsPrivacySettings: false, keepsAssistantAccess: true,
                keepsShutterSound: !undoRestoresShutterSound, keepsWhenSharing: !undoRestoresWhenSharing)
                != nil
        else { return false }
        // A video recorded with Record Run since the apply has moved the count on: it stays.
        if let recordRun = recordRunBeforeLastApply, settings.recordRun == .zero { settings.setRecordRun(recordRun) }
        recordRunBeforeLastApply = nil
        lastResult = nil
        return true
    }

    /// Whether a change of the "Manual controls" option (``NopeSettings/showsManualControls``)
    /// was made by an apply or undo that already set the camera up for it, so an interface that
    /// follows the option must not send it to the camera again.
    ///
    /// ``CameraModel/applyCameraSetup(_:manualControlsOn:)`` turns manual controls on or off
    /// itself, before the astro helper, which turns them on again for its frames. An interface
    /// that sent the changed option afterwards (a SwiftUI `.task(id:)` runs later) would turn
    /// manual controls off under the helper, and so the helper too. Each apply's answer is given
    /// once: the next change is the person's again.
    ///
    /// - Parameter isOn: The option's new value.
    /// - Returns: `true` when the interface should skip sending it.
    public func handlesManualControlsChange(to isOn: Bool) -> Bool {
        defer { manualControlsSetUp = nil }
        return manualControlsSetUp == isOn
    }

    /// Replaces the settings and the camera's state with a preset's.
    ///
    /// Location is never turned on by the snapshot itself: it is turned off, then on again
    /// through ``LocationTagging/turnOn(in:)``, which asks for access first (AGENTS.md: a preset
    /// never bypasses a permission).
    ///
    /// - Parameters:
    ///   - preset: The preset.
    ///   - camera: The camera, or `nil`.
    ///   - location: Location tagging, or `nil`.
    ///   - keepsPrivacySettings: Whether the Privacy settings stay as they are.
    ///   - keepsAssistantAccess: Whether Assistant Access stays as it is.
    ///   - keepsShutterSound: Whether Shutter Sound, Shooting Modes, Last Photo Opens and the
    ///     copyright line stay as they are.
    ///   - keepsWhenSharing: Whether When Sharing stays as it is. Neutral File Names always does.
    ///   - keepsLook: Whether the look stays as it is: for a preset from before 1.1.0. Undo
    ///     always returns the look it held.
    ///   - keepsOverlayPlaces: Whether the overlays' places stay as they are: for a preset from
    ///     before 1.2.0 (issue #259). Undo always returns the places it held.
    ///   - keepsVideo: Whether the video choices, the mode and the modes offered stay as they are:
    ///     for a preset from before 1.3.0.
    ///   - keptAppValues: The app's own settings that stay as they are, by key: those a preset from
    ///     before them doesn't hold (``olderPresetsKeep(_:)``).
    /// - Returns: The notices, or `nil` when the preset's settings can't be read and nothing
    ///   changed.
    @discardableResult
    private func replaceSettings(
        with preset: SettingsPreset, camera: CameraModel?, location: LocationTagging?, keepsPrivacySettings: Bool,
        keepsAssistantAccess: Bool, keepsShutterSound: Bool, keepsWhenSharing: Bool, keepsLook: Bool = false,
        keepsOverlayPlaces: Bool = false, keepsVideo: Bool = false, keptAppValues: [String: Data] = [:]
    ) async -> [PresetNotice]? {
        isApplying = true
        defer { isApplying = false }
        let metadata = settings.metadata
        let assistant = (isOn: settings.assistantAccess, ask: settings.assistantAsk)
        let shutterSound = settings.shutterSound
        let whenSharing = settings.whenSharing
        let neutralFileNames = settings.neutralFileNames
        let hiddenDriveModes = settings.hiddenDriveModes
        let lastPhotoOpens = settings.lastPhotoOpens
        let meterMatch = settings.meterMatch
        let overlayOpacity = settings.overlayOpacity
        let hiddenManualControls = settings.hiddenManualControls
        let cleanViewTools = settings.cleanViewTools
        let look = (appearance: settings.appearance, colors: settings.customColors)
        let overlayPlaces = settings.overlays.places
        let video = (settings: settings.video, mode: settings.cameraMode, offer: settings.cameraModeOffer)
        guard settings.apply(preset.settings) else { return nil }
        settings.storeMissingAppValues(keptAppValues)
        if keepsOverlayPlaces { settings.setOverlayPlaces(overlayPlaces) }
        if keepsVideo {
            settings.setVideo(video.settings)
            settings.setCameraMode(video.mode)
            settings.setCameraModeOffer(video.offer)
        }
        // Read before the first wait: while the camera setup runs, the interface may store the
        // camera's passing choices, such as a bracket's start delay before the bracket is on.
        let remembered = settings.rememberedDrive
        settings.restore(
            metadata: keepsPrivacySettings ? metadata : nil, assistant: keepsAssistantAccess ? assistant : nil,
            shutterSound: keepsShutterSound ? shutterSound : nil, whenSharing: keepsWhenSharing ? whenSharing : nil,
            neutralFileNames: neutralFileNames, hiddenDriveModes: keepsShutterSound ? hiddenDriveModes : nil,
            lastPhotoOpens: keepsShutterSound ? lastPhotoOpens : nil, look: keepsLook ? look : nil,
            meterMatch: keepsShutterSound ? meterMatch : nil, overlayOpacity: keepsShutterSound ? overlayOpacity : nil,
            hiddenManualControls: keepsShutterSound ? hiddenManualControls : nil,
            cleanViewTools: keepsShutterSound ? cleanViewTools : nil)
        if keepsShutterSound { settings.setCopyrightNotice(metadata.copyrightNotice) }
        // Factory Defaults in the app also removes the Assistant Access tip's counter, the one
        // counter the app stores (docs/SECURITY_AUDIT.md, "Local data"); an interface tells its
        // ``AssistantSession`` (``AssistantSession/reloadTipCounter()``).
        if !keepsAssistantAccess { settings.store.removeValue(forKey: AssistantSession.tipCounterKey) }
        // Set before the first wait, so an interface that follows the option sees it at once.
        if camera != nil { manualControlsSetUp = settings.showsManualControls }
        var notices = applyPictureStyles(of: preset)
        // Kept privacy settings include Location as it already was, with its permission.
        if !keepsPrivacySettings, settings.metadata.isOn(.location) {
            settings.setMetadataItem(.location, isIncluded: false)
            let isOn = await location?.turnOn(in: settings) ?? false
            if !isOn { notices.append(.locationNotAllowed) }
        }
        guard let camera else { return notices + [.cameraNotReady] }
        // The mode comes first: the lens starts in it, and Astro is only for photos.
        await camera.send(.video(.setSettings(settings.video)))
        await camera.send(.video(.setOffer(settings.cameraModeOffer)))
        await camera.send(.video(.setMode(settings.cameraMode)))
        let cameraNotices = await camera.applyCameraSetup(preset.camera, manualControlsOn: settings.showsManualControls)
        // The delay and the burst speed (issue #265), then what the camera ended with is stored:
        // the delay an older preset's Timer mode gave, and whether the camera is on Timer.
        await camera.applyRememberedDrive(of: preset, remembered: remembered)
        settings.storeRememberedDrive(camera.rememberedDrive)
        return notices + cameraNotices
    }

    /// Turns on the preset's picture styles, when it saved them, then checks its chosen style: a
    /// style that was deleted or is turned off is no longer chosen, and the person is told (plan
    /// section 4.6). Factory Defaults saves no switches, so it leaves them as they are.
    ///
    /// - Parameter preset: The preset just applied to the settings.
    /// - Returns: ``PresetNotice/pictureStyleUnavailable`` when its style couldn't be chosen.
    private func applyPictureStyles(of preset: SettingsPreset) -> [PresetNotice] {
        guard let pictureStyles else { return [] }
        // A library that can't be read yet, as while the device is locked, is left alone, and so
        // is the chosen style: it isn't known to be gone.
        pictureStyles.reloadIfNeeded()
        guard pictureStyles.isLoaded else { return [] }
        if let ids = preset.enabledPictureStyles { pictureStyles.setEnabledStyles(Set(ids)) }
        // Only a chosen style that was deleted or turned off is cleared; one whose table can't
        // be read now stays chosen.
        guard let chosen = settings.save.chosenPictureStyle, pictureStyles.library.style(chosen)?.isEnabled != true
        else { return [] }
        settings.setChosenPictureStyle(nil)
        return [.pictureStyleUnavailable]
    }

    /// Keeps a result as ``lastResult`` and returns it.
    ///
    /// - Parameter result: The result.
    /// - Returns: The same result.
    private func finish(_ result: PresetApplyResult) -> PresetApplyResult {
        lastResult = result
        return result
    }

    /// Writes the saved presets to the store, sorted by name.
    private func store() {
        saved.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        // Encoding presets of strings, numbers and data can't fail.
        settings.store.set(try? JSONEncoder().encode(Library(presets: saved)), forKey: Self.storageKey)
    }

    /// The saved presets in a store.
    ///
    /// Each preset is read on its own, so one that can't be read (damaged data) is skipped
    /// instead of hiding the others.
    ///
    /// - Parameter store: The store.
    /// - Returns: The presets that could be read, sorted by name.
    static func load(from store: any SettingsStoring) -> [SettingsPreset] {
        guard let data = store.data(forKey: storageKey),
            let library = try? JSONDecoder().decode(StoredLibrary.self, from: data)
        else { return [] }
        return library.presets.compactMap(\.preset)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Cleans a name: control characters (line breaks and tabs among them) become spaces,
    /// bidirectional formatting characters and zero-width spaces are removed, so a name can't
    /// read differently from what it holds, and spaces at either end are removed.
    ///
    /// - Parameter name: The name as typed or stored.
    /// - Returns: The cleaned name.
    static func trimmed(_ name: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in name.unicodeScalars {
            if scalar.properties.generalCategory == .control {
                scalars.append(" ")
            } else if !scalar.properties.isBidiControl, !Self.zeroWidthSpaces.contains(scalar.value) {
                scalars.append(scalar)
            }
        }
        return String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Characters that take no room and draw nothing, removed from names: zero width space,
    /// word joiner and zero width no-break space (the byte order mark).
    static let zeroWidthSpaces: Set<UInt32> = [0x200B, 0x2060, 0xFEFF]

    /// The store key of the saved presets. It doesn't start with ``SharedSettingsStore/keyPrefix``,
    /// so the presets aren't part of a settings snapshot (a preset never contains other presets,
    /// and the Lock Screen camera's 4 KB snapshot holds settings only).
    static let storageKey = "NopePresets.saved"

    /// The presets as written: a version and the list.
    struct Library: Encodable {
        /// The encoding version, ``SettingsPreset/encodingVersion``.
        let version = SettingsPreset.encodingVersion

        /// The presets.
        let presets: [SettingsPreset]

        /// Wraps the presets to write.
        ///
        /// - Parameter presets: The presets.
        init(presets: [SettingsPreset]) {
            self.presets = presets
        }
    }

    /// The presets as read: each one may fail on its own.
    struct StoredLibrary: Decodable {
        /// The presets, `nil` for each one that couldn't be read.
        let presets: [LossyPreset]

        /// Reads the list. The version isn't needed: each preset carries its own.
        ///
        /// - Parameter decoder: The decoder.
        /// - Throws: A `DecodingError` when there is no list of presets.
        init(from decoder: any Decoder) throws {
            presets = try decoder.container(keyedBy: CodingKeys.self).decode([LossyPreset].self, forKey: .presets)
        }

        /// The stored names of the values read.
        enum CodingKeys: String, CodingKey {
            /// ``StoredLibrary/presets``.
            case presets
        }
    }

    /// One stored preset, or `nil` when it can't be read.
    struct LossyPreset: Decodable {
        /// The preset, or `nil`.
        let preset: SettingsPreset?

        /// Reads a preset, keeping `nil` instead of failing.
        ///
        /// - Parameter decoder: The decoder.
        init(from decoder: any Decoder) {
            preset = try? SettingsPreset(from: decoder)
        }
    }
}
