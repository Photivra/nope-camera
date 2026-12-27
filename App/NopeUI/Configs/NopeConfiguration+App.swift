import NopeCore

// Photivra Nope Camera's configuration, put together from the files of this folder (decisions
// 209 and 212). The package has no default: every value is the app's. The app's wiring (the app,
// the Lock Screen camera, the controls) reads it from here and declares none of its own.

extension NopeConfiguration {
    /// Photivra Nope Camera's configuration: the metadata choices and the generic camera model's
    /// text of `MetadataConfig`, the factory settings and camera of `FactorySettingsConfig`, the
    /// copies' processing of `DevelopmentConfig`, the DNG preview and viewer limits of
    /// `FilesConfig`, the capture options of `CaptureConfig`, the timings and thresholds of
    /// `TimingConfig`, and the lists and limits of `DriveConfig`. With these values the app behaves, and writes its files, exactly as 1.1.0
    /// did; AppConfigurationTests pins each against 1.1.0's.
    static let app = NopeConfiguration(
        metadataPolicy: MetadataConfig.policy,
        factorySettings: NopeSettingsSnapshot(factory: FactorySettingsConfig.values),
        factoryCamera: FactorySettingsConfig.camera,
        itemsOnWhenCustomizing: MetadataConfig.itemsOnWhenCustomizing,
        itemsOutsideRemoveAll: MetadataConfig.itemsOutsideRemoveAll,
        development: DevelopmentConfig.options,
        metadataText: MetadataConfig.text,
        dngPreview: FilesConfig.dngPreview,
        viewer: FilesConfig.viewer,
        capture: CaptureConfig.options,
        timing: TimingConfig.options,
        drive: DriveConfig.options)
}
