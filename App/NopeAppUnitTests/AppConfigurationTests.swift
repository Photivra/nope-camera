import Foundation
import NopeCore
import NopeUI
import Testing

/// Photivra Nope Camera's configuration, read from `App/NopeUI/Configs/`, against the values
/// 1.1.0 had, written out here (decisions 209, 211 and 212; plan section 7). A change to any value
/// fails a test; the Honesty wording is then reviewed, because the app's statements about privacy
/// and processing rest on these values.
@MainActor
struct AppConfigurationTests {
    // MARK: - Brand

    @Test func theBrandIs110s() {
        #expect(NopeBrand.app.fullName == "Photivra Nope Camera")
        #expect(NopeBrand.app.signerName == TestBrand.signerName)
        #expect(NopeBrand.app.certificateName == TestBrand.certificateName)
        #expect(NopeBrand.app.softwareName == TestBrand.softwareName)
        #expect(NopeBrand.app.logSubsystem == "com.photivra.nope")
    }

    // MARK: - Metadata

    /// The documented allowlist, whose fields the package's metadata tests pin tag by tag for
    /// every format and switch combination.
    @Test func theMetadataPolicyIsTheDocumentedOne() {
        #expect(NopeConfiguration.app.metadataPolicy == .documented)
        #expect(MetadataConfig.policy.fields == MetadataField.catalog)
    }

    /// The seven details of docs/PRIVACY.md's "Default" column; Location stays off.
    @Test func theDetailsOnWhenCustomizingAre110s() {
        let seven: Set<MetadataItem> = [
            .dateAndTime, .cameraMakeAndModel, .lensMakeAndModel, .exactCameraModel, .lensCorrections,
            .exposureSettings, .appNameAndVersion,
        ]
        #expect(NopeConfiguration.app.itemsOnWhenCustomizing == seven)
        #expect(!NopeConfiguration.app.itemsOnWhenCustomizing.contains(.location))
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.setRemovesAllOptionalDetails(false)
        #expect(settings.metadata.enabledItems == seven)
    }

    // MARK: - Factory settings

    /// Every setting's factory value, written out.
    @Test func everyFactoryValueIs110s() {
        let values = FactorySettingsConfig.values
        #expect(values.save == SaveSettings())
        #expect(values.save.formats == [.raw])
        #expect(values.save.metadata.removesAllOptionalDetails)
        #expect(values.save.metadata.enabledItems.isEmpty)
        #expect(!values.save.metadata.signsPhotos)
        #expect(values.save.metadata.ownerName.isEmpty && values.save.metadata.copyrightNotice.isEmpty)
        #expect(values.save.developedLook == .standard)
        #expect(!values.showsManualControls)
        #expect(!values.startsInCleanView)
        #expect(values.lastPhotoOpens == .photos)
        #expect(values.overlays == OverlayOptions())
        #expect(!values.overlays.isAnyOn)
        #expect(values.overlays.gridStyle == .thirds && values.overlays.zebraLevel == .clipping)
        #expect(values.fastShutter == .handheld)
        #expect(values.flashMode == .off)
        #expect(values.torchLevel == 0.25)
        #expect(!values.isNightModeOn)
        #expect(!values.tintsViewfinderInNightMode)
        #expect(!values.keepsScreenOn)
        #expect(values.dimAfter == .twoMinutes)
        #expect(!values.keepsNightModeAfterAstro)
        #expect(!values.showsLiveActivity)
        #expect(!values.followsFaces)
        #expect(values.pinch == .switchLenses)
        #expect(values.hiddenDriveModes.isEmpty)
        #expect(values.timerDelay == .threeSeconds)
        #expect(values.burstSpeed == .fast)
        #expect(!values.startsOnTimer)
        #expect(values.showsSteadyHint)
        #expect(values.appearance == "standard")
        #expect(values.customColors.background.description == NopeRGB.black.description)
        #expect(values.customColors.foreground.description == NopeRGB.white.description)
        #expect(values.shutterSound)
        #expect(values.whenSharing == .asSaved)
        #expect(!values.neutralFileNames)
        #expect(values.showsProcessedMarker)
        #expect(values.photoSizes.isEmpty)
        #expect(!values.assistantAccess)
        #expect(values.assistantAsk == .everyAction)
    }

    /// A fresh install reads every setting as the package's built-in values gave 1.1.0, and the
    /// appearance as 1.1.0's Standard; nothing is written to the store.
    @Test func aFreshInstallReadsAs110() {
        let store = InMemorySettingsStore()
        let app = NopeSettings(store: store, configuration: .app)
        var builtInConfiguration = NopeConfiguration.app
        builtInConfiguration.factorySettings = .empty
        let builtIn = NopeSettings(store: InMemorySettingsStore(), configuration: builtInConfiguration)
        var expected = FactorySettings(builtIn)
        expected.appearance = "standard"  // 1.1.0's identifier was never empty: Standard
        #expect(FactorySettings(app) == expected)
        #expect(FactorySettings(app) == FactorySettingsConfig.values)
        #expect(app.theme == .standard)
        #expect(store.keys(withPrefix: "").isEmpty)
    }

    /// Full auto on the default lens, in Single, with the astro helper off.
    @Test func theFactoryCameraIsFullAuto() {
        let camera = NopeConfiguration.app.factoryCamera
        #expect(camera == .factory)
        #expect(camera.lens == nil)
        #expect(camera.iso == nil && camera.shutter == nil && camera.aperture == nil && camera.focus == nil)
        #expect(camera.whiteBalance == nil && camera.exposureCompensation == 0)
        #expect(camera.drive == CameraSetup.driveName(.single))
        #expect(camera.bracket == nil && camera.focusBracket == nil)
        #expect(!camera.astroIsOn)
    }

    // MARK: - Development

    /// Every step of the copies' development off (decision 210), as 1.1.0's: the statement that
    /// the copies turn off noise reduction, sharpening and local tone mapping rests on it.
    @Test func theCopiesDevelopmentIsNeutral() {
        let options = NopeConfiguration.app.development
        #expect(options == DevelopmentConfig.options)
        #expect(options.isNeutral)
        #expect(options.luminanceNoiseReduction == 0 && options.colorNoiseReduction == 0)
        #expect(options.sharpness == 0 && !options.lensCorrection)
        #expect(options.detail == 0 && options.moireReduction == 0)
        #expect(options.localContrast == 0 && options.localToneMapping == 0)
    }

    // MARK: - Generic camera model (A14)

    /// "Generic camera", 1.1.0's text, is the DNG's camera model when the person hides it, and the
    /// app's save pipeline writes it and asks the read-back for exactly it (decision 211, item
    /// A14; docs/PRIVACY.md).
    @Test func theGenericCameraModelIs110s() {
        #expect(NopeConfiguration.app.metadataText == MetadataConfig.text)
        #expect(NopeConfiguration.app.metadataText.genericCameraModel == "Generic camera")
        let plan = MetadataPlan(
            policy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText,
            dngPreview: NopeConfiguration.app.dngPreview)
        let properties = plan.properties(for: .raw, from: [:])
        #expect((properties["{DNG}"] as? [String: Any])?["UniqueCameraModel"] as? String == "Generic camera")
        let model = MetadataAllowlist.TagID(.primary, 0xC614)
        #expect(plan.allowlist(for: .raw, signed: false).textRules[model] == .exactly("Generic camera"))
    }

    // MARK: - DNG preview (A15)

    /// One JPEG preview per DNG, at most 1024 pixels and 300,000 bytes, as in 1.1.0 (decision 211,
    /// item A15).
    @Test func theDNGPreviewIs110s() {
        #expect(NopeConfiguration.app.dngPreview == FilesConfig.dngPreview)
        let jpeg = NopeConfiguration.app.dngPreview.jpeg
        #expect(jpeg?.longestSide == 1024)
        #expect(jpeg?.maximumByteCount == 300_000)
        #expect(NopeConfiguration.app.dngPreview != .none)
    }

    // MARK: - Viewer limits (A16)

    /// 100 records, 20 previews of at most 3072 pixels at quality 0.9, a 156-pixel thumbnail and
    /// 128 MiB of files held for sharing, as in 1.1.0 (decision 211, item A16).
    @Test func theViewerLimitsAre110s() {
        let viewer = NopeConfiguration.app.viewer
        #expect(viewer == FilesConfig.viewer)
        #expect(viewer.maximumRecords == 100)
        #expect(viewer.maximumPreviews == 20)
        #expect(viewer.previewMaximumPixelSize == 3072)
        #expect(viewer.maximumHeldFileBytes == 134_217_728)
        #expect(viewer.maximumHeldFileBytes == 128 * 1024 * 1024)
        #expect(viewer.thumbnailPixelSize == 156)
        #expect(viewer.previewQuality == 0.9)
        let photos = SessionPhotos(decoder: nil, limits: viewer)
        #expect(!photos.makesPreviews)
    }
}
