import Foundation

/// A copy of stored ``NopeSettings`` values: for the Lock Screen camera, which can't read the shared
/// store (issue #42), for presets and for the factory settings.
///
/// Stability: stable since 1.2.
///
/// Apple's LockedCameraCapture documentation says a capture extension "can't read from or write to
/// the App Group's shared container", and offers the `appContext` of its `CameraCaptureIntent`
/// instead: "up to four KB" that the app writes and the extension reads when it opens. The app
/// writes a snapshot there whenever the settings change; the Lock Screen camera applies it to its
/// own settings with ``NopeSettings/apply(_:)``, so it saves photos in the person's formats, with
/// their metadata and signing choices and their night mode.
///
/// The snapshot holds settings only: Booleans, names of choices, numbers and the copyright line the
/// person typed (``CopyrightLine``), which the Lock Screen camera writes too. It holds no photo or
/// location, and stays on the device.
///
/// ``NopeSettings/makeSnapshot()`` copies every key ``SharedSettingsStore/isSettingsKey(_:)`` accepts,
/// and ``NopeSettings/makeLockScreenSnapshot()`` too, with less of the video settings, so a setting
/// added later is included without changing this type: Shutter Sound (issue #128) among them, so the Lock
/// Screen camera asks for silence exactly when the app does, and with no snapshot uses the
/// default, off.
public struct NopeSettingsSnapshot: Codable, Sendable, Equatable {
    /// The most bytes Apple allows in a `CameraCaptureIntent`'s `appContext` (LockedCameraCapture,
    /// "Creating a camera experience for the Lock Screen": "up to four KB").
    public static let appContextLimit = 4096

    /// The stored values, as a binary property list of a dictionary from key to value.
    public let values: Data

    /// The snapshot that holds no setting: every setting reads as the package's built-in value
    /// (decision 202, as changed by decision 209). An app passes it as its
    /// ``NopeConfiguration/factorySettings`` when it has no factory values of its own; it is also
    /// what a fresh install stores, so Factory Defaults applies it (``SettingsPreset/factorySettings``).
    public static var empty: NopeSettingsSnapshot {
        SettingsPreset.factorySettings
    }

    /// Creates a snapshot from its encoded values.
    ///
    /// - Parameter values: A binary property list of a dictionary from key to value.
    public init(values: Data) {
        self.values = values
    }

    /// The size of the snapshot once encoded as JSON, the larger of the two encodings an
    /// `appContext` may use, in bytes. Compare it with ``appContextLimit``.
    ///
    /// - Returns: The size in bytes.
    /// - Throws: An `EncodingError` if the snapshot can't be encoded.
    public func encodedSize() throws -> Int {
        try JSONEncoder().encode(self).count
    }

    /// What stands for ``SharedSettingsStore/keyPrefix`` in the Lock Screen camera's copy
    /// (``NopeSettings/makeLockScreenSnapshot()``), whose size is limited: written out in every key, the
    /// prefix would take about 120 of its bytes.
    static let shortKeyPrefix = "."

    /// The values by the keys the settings are stored under, whichever form the snapshot's keys have.
    ///
    /// - Returns: The values, or `nil` when they aren't a property list of a dictionary. A key that belongs
    ///   to no setting is returned as it is.
    public func storedValues() -> [String: Any]? {
        guard let values = try? PropertyListSerialization.propertyList(from: values, format: nil) as? [String: Any] else { return nil }
        let named = values.map { key, value in
            (key.hasPrefix(Self.shortKeyPrefix) ? SharedSettingsStore.keyPrefix + key.dropFirst(Self.shortKeyPrefix.count) : key, value)
        }
        // A key in both forms, which no app writes, keeps one of them.
        return Dictionary(named) { first, _ in first }
    }
}

extension NopeSettings {
    /// Copies every stored setting, including values given as launch arguments to a
    /// ``UserDefaultsSettingsStore``. A removed setting (``Key/retiredKeys``) is never copied, and
    /// neither is a factory value the store doesn't hold (``NopeConfiguration/factorySettings``).
    ///
    /// - Returns: The snapshot.
    /// - Throws: An error from `PropertyListSerialization` if a stored value isn't a property
    ///   list value, which ``NopeSettings`` never stores.
    public func makeSnapshot() throws -> NopeSettingsSnapshot {
        let values = storedSettings().filter { Self.isCopied($0.key) }
        return NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0))
    }

    /// Copies every stored setting the Lock Screen camera uses: all of ``makeSnapshot()``, with only
    /// the video choices that camera uses and that differ from the factory settings. That keeps the
    /// copy under Apple's limit (``NopeSettingsSnapshot/appContextLimit``), and leaves out the names a
    /// person types for clips and the drives' identifiers: that camera saves to no drive. It also
    /// leaves out where the waveform and the vectorscope were moved to
    /// (``MovableOverlay/leftOutOfTheLockScreenCopy``): on that camera they stand in the app's places.
    ///
    /// The camera takes the video choices the copy doesn't hold from the factory settings
    /// (``factoryVideo``), which are the same in the app and its Lock Screen camera.
    ///
    /// Its keys are written short; ``NopeSettingsSnapshot/storedValues()`` gives them as stored.
    ///
    /// - Returns: The snapshot.
    /// - Throws: As ``makeSnapshot()``.
    public func makeLockScreenSnapshot() throws -> NopeSettingsSnapshot {
        var values = storedSettings().filter { Self.isCopied($0.key) }
        if values[Key.video] != nil { values[Key.video] = try video.lockScreenCopy(factory: factoryVideo) }
        if save.photoDriveID != nil {
            var copied = save
            copied.photoDriveID = nil
            // Sorted, so that the same settings always give the same copy (`LockScreenCopyStatus`).
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            values[Key.save] = try encoder.encode(copied)
        }
        // The waveform's and the vectorscope's places stay out, to keep the copy under its limit
        // (``MovableOverlay/leftOutOfTheLockScreenCopy``); their switches and the style are copied.
        if let places = values[OverlayOptions.placesKey] as? String {
            values[OverlayOptions.placesKey] =
                OverlayPlaces(storedValue: places).leavingOut(MovableOverlay.leftOutOfTheLockScreenCopy).storedValue
        }
        let prefix = SharedSettingsStore.keyPrefix
        let short = values.map { key, value in
            (key.hasPrefix(prefix) ? NopeSettingsSnapshot.shortKeyPrefix + key.dropFirst(prefix.count) : key, value)
        }
        return NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(
                fromPropertyList: Dictionary(uniqueKeysWithValues: short), format: .binary, options: 0))
    }

    /// Copies every stored setting a preset holds: all of ``makeSnapshot()`` except the keys no
    /// preset stores (``Key/presetExcludedKeys``), such as Assistant Access
    /// (`docs/design/assistant-access.md`, 3.5), Shutter Sound (docs/plans/1.1.0.md, decision 5)
    /// and Shooting Modes (docs/design/release-1.1.md, section 27), and without the copyright line
    /// (``setCopyrightNotice(_:)``).
    ///
    /// - Returns: The snapshot.
    /// - Throws: As ``makeSnapshot()``.
    func makePresetSnapshot() throws -> NopeSettingsSnapshot {
        var values = storedSettings().filter {
            Self.isCopied($0.key) && !Key.presetExcludedKeys.contains($0.key)
        }
        // A preset saved in 1.2.0 or later always holds the overlay places, even none moved, so
        // applying it returns moved overlays to the app's places; one saved before holds none
        // and leaves them as they are (docs/design/release-1.2.md, section 13).
        if values[OverlayOptions.placesKey] == nil { values[OverlayOptions.placesKey] = OverlayPlaces().storedValue }
        // Likewise the video choices, the mode and the modes offered, from 1.3.0: a preset from
        // before holds none and leaves them as they are.
        if values[Key.video] == nil { values[Key.video] = try JSONEncoder().encode(video) }
        // Privacy: the copyright line is the person's own text, kept in one place, so that removing
        // it leaves no copy in a preset.
        if values[Key.save] != nil, !save.metadata.copyrightNotice.isEmpty {
            var save = save
            save.metadata.copyrightNotice = ""
            values[Key.save] = try JSONEncoder().encode(save)
        }
        return NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0))
    }

    /// Replaces the stored settings with a snapshot's, and reloads them.
    ///
    /// A setting missing from the snapshot goes back to its default. Every value is read back
    /// through the same rules as a stored one, so a value this version doesn't know falls back to
    /// the default (AGENTS.md, "Fail closed"). A snapshot that can't be read changes nothing.
    ///
    /// A removed setting in the snapshot (from an older version or a preset it saved) is not
    /// written back (``Key/retiredKeys``): the snapshot still applies, and the value is ignored.
    ///
    /// Night mode then is the snapshot's, a choice the person made by applying it (a preset), so
    /// the astro helper no longer turns it off when it ends (``isNightModeFromAstro``).
    ///
    /// A snapshot without Last Photo Opens removes it, as a preset's does; the caller writes it
    /// back with ``restore(metadata:assistant:shutterSound:whenSharing:neutralFileNames:hiddenDriveModes:lastPhotoOpens:look:meterMatch:overlayOpacity:hiddenManualControls:cleanViewTools:)``,
    /// which always stores it. Left removed, the next launch would decide it again from 1.0.0's
    /// marker (``SharedSettingsStore/decideLastPhotoOpens(in:)``), which every store holds after
    /// its first 1.1.0 launch, and give Viewer.
    ///
    /// - Parameter snapshot: The snapshot, from ``makeSnapshot()``.
    /// - Returns: `true` when the snapshot could be read.
    @discardableResult
    public func apply(_ snapshot: NopeSettingsSnapshot) -> Bool {
        guard let values = snapshot.storedValues() else { return false }
        for key in storedSettingsKeys() where values[key] == nil {
            store.removeValue(forKey: key)
        }
        for (key, value) in values where Self.isCopied(key) {
            store.set(value, forKey: key)
        }
        setNightModeFromAstro(false)
        reload()
        return true
    }

    /// Every settings key the store holds (``SharedSettingsStore/isSettingsKey(_:)``): the keys
    /// under ``SharedSettingsStore/keyPrefix``, and the "Manual controls" key used before
    /// `NopeSettings` existed when the store holds it. Only the store's values: the factory
    /// settings are never part of a snapshot.
    ///
    /// - Returns: The keys.
    func storedSettingsKeys() -> [String] {
        let legacy = store.object(forKey: Key.legacyManualControls) != nil ? [Key.legacyManualControls] : []
        return store.keys(withPrefix: SharedSettingsStore.keyPrefix) + legacy
    }

    /// The store's settings values, by key (``storedSettingsKeys()``).
    ///
    /// - Returns: The values.
    private func storedSettings() -> [String: Any] {
        var values: [String: Any] = [:]
        for key in storedSettingsKeys() {
            values[key] = store.object(forKey: key)
        }
        return values
    }

    /// Whether a snapshot carries a key: a settings key (``SharedSettingsStore/isSettingsKey(_:)``)
    /// of a setting this version has, not a removed one (``Key/retiredKeys``). Also what the
    /// factory settings may hold (``NopeConfiguration/factorySettings``).
    ///
    /// - Parameter key: A store key.
    /// - Returns: `true` when snapshots copy and apply it.
    nonisolated static func isCopied(_ key: String) -> Bool {
        SharedSettingsStore.isSettingsKey(key) && !Key.retiredKeys.contains(key)
    }
}
