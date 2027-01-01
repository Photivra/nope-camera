import Foundation

/// The product choices an app makes beside its brand (``NopeBrand``): which metadata a photo may
/// carry, and what every setting is before the person changes it (issue #206, part 4; decisions
/// 201 and 202).
///
/// Stability: stable since 1.2.
///
/// There is no default configuration and no default value (decision 209): an app passes every
/// value, so one it forgets is a compile error, as with its ``NopeBrand``. An app passes its
/// configuration to ``NopeSettings/init(store:configuration:)``, its ``metadataPolicy``,
/// ``metadataText``, ``dngPreview`` and ``viewer`` to ``PhotoSaver``, its ``capture`` to the
/// capture backend, its ``timing`` to ``CameraModel`` and ``SeriesScreenKeeper``, and its
/// ``drive`` to ``CameraModel``.
///
/// What stays fixed whatever an app sets: metadata is built from the policy and every file is read
/// back against it (AGENTS.md, "Fail closed"); save settings that can't be read fall back to
/// ``SaveSettings/init()``, the most private choice; and the rules of Factory Defaults (which
/// settings it keeps, such as Assistant Access) stay in ``SettingsPresets``.
///
/// ```swift
/// // A factory snapshot, made with the public API only.
/// let blank = NopeConfiguration(
///     metadataPolicy: .documented, factorySettings: .empty, factoryCamera: .factory,
///     itemsOnWhenCustomizing: [.dateAndTime, .cameraMakeAndModel], itemsOutsideRemoveAll: [],
///     development: .neutral,
///     metadataText: MetadataTextOptions(genericCameraModel: "Example camera")!, dngPreview: .none,
///     viewer: ViewerLimits(
///         maximumRecords: 50, maximumPreviews: 10, previewMaximumPixelSize: 2048,
///         maximumHeldFileBytes: 64 * 1024 * 1024, thumbnailPixelSize: 120, previewQuality: 0.8),
///     capture: .leastProcessing,
///     timing: TimingOptions(
///         idlePause: .seconds(120), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
///         lowStoragePhotoCount: 25, lowBatteryLevel: 0.05, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.1,
///         liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
///         liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
///         liveActivityEndedDuration: 120),
///     drive: DriveOptions(
///         exposureBracketFrameCounts: [3, 5], exposureBracketSteps: [1, 2], focusBracketFrameCounts: [5, 10],
///         astroFrameCounts: [10, 20], listedIntervals: [5, 60], listedPhotoCounts: [10, 100],
///         maximumBurstFrames: 20, torchLevels: [0.5, 1], maximumPresetNameLength: 30)!)
/// let draft = NopeSettings(store: InMemorySettingsStore(), configuration: blank)
/// draft.setFormat(.heif, isSelected: true)
/// var configuration = blank
/// configuration.factorySettings = try draft.makeSnapshot()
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
    /// that wants other starting values for Details in Each File, Location or Sign Each File
    /// puts them here.
    public var factorySettings: NopeSettingsSnapshot

    /// The camera's lens, exposure, drive and astro values that Factory Defaults returns to.
    /// ``CameraSetup/factory`` is full auto on the default lens.
    public var factoryCamera: CameraSetup

    /// The optional details that come on when the person turns off Remove All Optional Details
    /// (``NopeSettings/setRemovesAllOptionalDetails(_:)``). The app's choice; the package has
    /// none of its own.
    public var itemsOnWhenCustomizing: Set<MetadataItem>

    /// The optional details that have a switch of their own, outside Remove All Optional
    /// Details: turning one on leaves the master switch as it is, and the master switch leaves
    /// it as it is (``MetadataSettings/set(_:isOn:outsideRemoveAll:)``). Whether one starts on is
    /// in ``factorySettings``. The app's choice; the package has none of its own.
    public var itemsOutsideRemoveAll: Set<MetadataItem>

    /// The RAW decoder's processing for the HEIF and JPEG copies (decision 210): the app passes
    /// the same value to the package's developer (`RAWDeveloper(options:)`).
    public var development: DevelopmentOptions

    /// The texts the package writes in the app's words: the DNG's camera model when the person
    /// hides it (decision 211, item A14). The app passes the same value to ``PhotoSaver``.
    public var metadataText: MetadataTextOptions

    /// Whether a saved DNG gets a preview for file browsers, and its size (decision 211, item
    /// A15). The app passes the same value to ``PhotoSaver``.
    public var dngPreview: DNGPreviewOptions

    /// What the Last Photo viewer keeps, and at what size (decision 211, item A16). The app
    /// passes the same value to ``PhotoSaver`` and makes its thumbnailer and previewer with it.
    public var viewer: ViewerLimits

    /// How photos are captured: the session's and the processed path's switches, the RAW and
    /// processed formats, and whether a lens with Bayer RAW uses it (decision 211, items A1 to A6
    /// and A8 to A11). The app passes the same value to the capture backend
    /// (`AVFoundationCaptureBackend(brand:capture:)`).
    public var capture: CaptureOptions

    /// The timings and warning thresholds (decision 211, item A18): the idle pause, the
    /// viewfinder's idle delays, the storage and battery warnings, the level a series stops at,
    /// the dimmed screen and the Live Activity's times. The app passes the same value to
    /// ``CameraModel`` and ``SeriesScreenKeeper``; ``LiveActivityCoordinator`` reads the model's.
    public var timing: TimingOptions

    /// The lists and limits the controls offer (decision 211, item A17): the brackets', the
    /// astro run's and Interval Shooting's choices, the most frames of a burst, the torch's
    /// levels and the longest preset name. The app passes the same value to ``CameraModel``;
    /// ``SettingsPresets`` reads it from the settings' configuration.
    public var drive: DriveOptions

    /// Creates a configuration. Every argument is required.
    ///
    /// - Parameters:
    ///   - metadataPolicy: What a saved file may carry, such as ``MetadataPolicy/documented``.
    ///   - factorySettings: The settings before the person changes them, as a snapshot made with
    ///     ``NopeSettings/makeSnapshot()``, or ``NopeSettingsSnapshot/empty`` for the package's
    ///     built-in value of every setting.
    ///   - factoryCamera: The camera's values at first launch and after Factory Defaults, such
    ///     as ``CameraSetup/factory``.
    ///   - itemsOnWhenCustomizing: The details that come on when Remove All Optional Details is
    ///     turned off.
    ///   - itemsOutsideRemoveAll: The details with a switch of their own, outside Remove All
    ///     Optional Details.
    ///   - development: The copies' processing, such as ``DevelopmentOptions/neutral``.
    ///   - metadataText: The generic camera model's text.
    ///   - dngPreview: The DNG's preview, such as ``DNGPreviewOptions/none``.
    ///   - viewer: The Last Photo viewer's limits.
    ///   - capture: How photos are captured, such as ``CaptureOptions/leastProcessing``.
    ///   - timing: The timings and warning thresholds.
    ///   - drive: The lists and limits the controls offer.
    public init(
        metadataPolicy: MetadataPolicy,
        factorySettings: NopeSettingsSnapshot,
        factoryCamera: CameraSetup,
        itemsOnWhenCustomizing: Set<MetadataItem>,
        itemsOutsideRemoveAll: Set<MetadataItem>,
        development: DevelopmentOptions,
        metadataText: MetadataTextOptions,
        dngPreview: DNGPreviewOptions,
        viewer: ViewerLimits,
        capture: CaptureOptions,
        timing: TimingOptions,
        drive: DriveOptions
    ) {
        self.metadataPolicy = metadataPolicy
        self.factorySettings = factorySettings
        self.factoryCamera = factoryCamera
        self.itemsOnWhenCustomizing = itemsOnWhenCustomizing
        self.itemsOutsideRemoveAll = itemsOutsideRemoveAll
        self.development = development
        self.metadataText = metadataText
        self.dngPreview = dngPreview
        self.viewer = viewer
        self.capture = capture
        self.timing = timing
        self.drive = drive
    }
}
