import Foundation

/// The product choices an app makes beside its brand (``NopeBrand``): which metadata a photo may
/// carry, and what every setting is before the person changes it (issue #206, part 4; decisions
/// 201 and 202).
///
/// ``standard`` is this package's defaults, written out here: the rules the package has always
/// had. An app passes its configuration to ``NopeSettings/init(store:configuration:)`` and its
/// ``metadataPolicy`` to ``PhotoSaver``; nothing else takes it.
///
/// What stays fixed whatever an app sets: metadata is built from the policy and every file is read
/// back against it (AGENTS.md, "Fail closed"); save settings that can't be read fall back to
/// ``SaveSettings/init()``, the most private choice; and the rules of Factory Defaults (which
/// settings it keeps, such as Assistant Access) stay in ``SettingsPresets``.
///
/// ```swift
/// // A factory snapshot, made with the public API only.
/// let draft = NopeSettings(store: InMemorySettingsStore(), configuration: .standard)
/// draft.setFormat(.heif, isSelected: true)
/// let configuration = NopeConfiguration(factorySettings: try draft.makeSnapshot())
/// let settings = NopeSettings(store: UserDefaultsSettingsStore(.standard), configuration: configuration)
/// ```
public struct NopeConfiguration: Equatable, Sendable {
    /// What a saved file may carry, and which switch allows each item (decision 201).
    public var metadataPolicy: MetadataPolicy

    /// The value of every setting before the person changes it, and what Factory Defaults
    /// returns to (decision 202). ``NopeSettings`` reads a setting from its store, then from this
    /// snapshot, then uses the package's default, so a setting this snapshot doesn't hold has the
    /// package's default. Only settings keys are read from it
    /// (``SharedSettingsStore/isSettingsKey(_:)``); any other key is ignored.
    ///
    /// The privacy switches' starting values are part of it, under the save settings' key: an app
    /// that wants other starting values for Details in Each Photo, Location or Sign Each Photo
    /// puts them here.
    public var factorySettings: NopeSettingsSnapshot

    /// The camera's lens, exposure, drive and astro values that Factory Defaults returns to.
    /// A fresh install still opens in full auto on the default lens: these values apply on
    /// Factory Defaults only.
    public var factoryCamera: CameraSetup

    /// The optional details that come on when the person turns off Remove All Optional Details
    /// (``NopeSettings/setRemovesAllOptionalDetails(_:)``).
    public var itemsOnWhenCustomizing: Set<MetadataItem>

    /// Creates a configuration. Each argument left out is the package's default.
    ///
    /// - Parameters:
    ///   - metadataPolicy: What a saved file may carry. ``MetadataPolicy/standard`` by default.
    ///   - factorySettings: The settings before the person changes them, as a snapshot made with
    ///     ``NopeSettings/makeSnapshot()``. The empty ``SettingsPreset/factorySettings`` by
    ///     default: every setting has the package's default.
    ///   - factoryCamera: The camera's values after Factory Defaults. ``CameraSetup/factory`` by
    ///     default.
    ///   - itemsOnWhenCustomizing: The details that come on when Remove All Optional Details is
    ///     turned off. ``MetadataItem/standardItemsOnWhenCustomizing`` by default.
    public init(
        metadataPolicy: MetadataPolicy = .standard,
        factorySettings: NopeSettingsSnapshot = SettingsPreset.factorySettings,
        factoryCamera: CameraSetup = .factory,
        itemsOnWhenCustomizing: Set<MetadataItem> = MetadataItem.standardItemsOnWhenCustomizing
    ) {
        self.metadataPolicy = metadataPolicy
        self.factorySettings = factorySettings
        self.factoryCamera = factoryCamera
        self.itemsOnWhenCustomizing = itemsOnWhenCustomizing
    }

    /// This package's defaults: the standard metadata policy, no factory values of its own, the
    /// factory camera and the standard customizing items. The settings behave exactly as they
    /// did before configurations existed.
    public static let standard = NopeConfiguration()
}
