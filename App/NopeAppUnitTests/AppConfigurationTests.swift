import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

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
    ///
    /// An entry the policy doesn't name is kept and marked (the maintainer's decision of
    /// 2026-12-30); the Honesty texts, Help and docs/PRIVACY.md say so: change them with the value.
    @Test func theMetadataPolicyIsTheDocumentedOne() {
        #expect(MetadataConfig.unrecognizedEntries == .kept)
        var documented = MetadataPolicy.documented
        documented.unrecognizedEntries = .kept
        #expect(NopeConfiguration.app.metadataPolicy == documented)
        #expect(MetadataConfig.policy.fields == MetadataField.catalog)
        #expect(MetadataConfig.policy.blockedTags == MetadataField.knownIdentifiers)
    }

    /// Lens Correction Instructions has a switch of its own, outside Remove All Optional
    /// Details, and starts off (the maintainer's decisions of 2026-12-21 and 2026-12-25).
    @Test func lensCorrectionsAreOutsideTheMasterAndStartOff() {
        #expect(NopeConfiguration.app.itemsOutsideRemoveAll == [.lensCorrections, .noiseData])
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        #expect(settings.metadata.removesAllOptionalDetails && !settings.metadata.isOn(.lensCorrections))
        settings.setMetadataItem(.lensCorrections, isIncluded: true)
        #expect(settings.metadata.removesAllOptionalDetails && settings.metadata.isOn(.lensCorrections))
        settings.setRemovesAllOptionalDetails(false)
        settings.setRemovesAllOptionalDetails(true)
        #expect(settings.metadata.isOn(.lensCorrections))
        settings.setMetadataItem(.lensCorrections, isIncluded: false)
        #expect(settings.metadata.removesAllOptionalDetails && !settings.metadata.isOn(.lensCorrections))
        #expect(settings.itemsOutsideRemoveAll == [.lensCorrections, .noiseData])
    }

    /// Noise Data has a switch of its own too, off for a new install and for a person whose settings
    /// were stored before it existed (the maintainer's decision of 2026-12-29: a detail a file
    /// opens without starts off).
    @Test func noiseDataIsOutsideTheMasterAndStartsOff() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        #expect(settings.metadata.removesAllOptionalDetails && settings.metadata.enabledItems.isEmpty)
        settings.setMetadataItem(.noiseData, isIncluded: true)
        #expect(settings.metadata.removesAllOptionalDetails && settings.metadata.enabledItems == [.noiseData])
        settings.setMetadataItem(.noiseData, isIncluded: false)
        #expect(settings.metadata.removesAllOptionalDetails && settings.metadata.enabledItems.isEmpty)
        // 1.2.0 stored only Lens Correction Instructions as chosen, here turned on.
        var stored = SaveSettings()
        stored.metadata.set(.lensCorrections, isOn: true, outsideRemoveAll: [.lensCorrections])
        let store = InMemorySettingsStore()
        store.set(try JSONEncoder().encode(stored), forKey: "NopeSettings.save")
        #expect(NopeSettings(store: store, configuration: .app).metadata.enabledItems == [.lensCorrections])
    }

    /// The RAW preview is on until the person turns it off (the maintainer's decision of
    /// 2026-12-24), whatever Remove All Optional Details says.
    @Test func theRAWPreviewStartsOn() {
        #expect(FactorySettingsConfig.values.save.metadata.writesRAWPreview)
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.setWritesRAWPreview(false)
        settings.setRemovesAllOptionalDetails(false)
        settings.setRemovesAllOptionalDetails(true)
        #expect(!settings.metadata.writesRAWPreview)
    }

    /// No detail comes on when the master is turned off: the person turns on each one
    /// (the maintainer's decision of 2026-12-21). Lens Correction Instructions and Noise
    /// Data, which have switches of their own, stay as they were: off.
    @Test func noDetailComesOnWhenCustomizing() {
        #expect(NopeConfiguration.app.itemsOnWhenCustomizing.isEmpty)
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.setRemovesAllOptionalDetails(false)
        #expect(settings.metadata.isCustom)
        #expect(settings.metadata.enabledItems.isEmpty)
    }

    // MARK: - Factory settings

    /// Every setting's factory value, written out.
    @Test func everyFactoryValueIs110s() {
        let values = FactorySettingsConfig.values
        var save = SaveSettings()
        save.setFormat(.heif, isSelected: true)
        save.metadata.set(.lensCorrections, isOn: false, outsideRemoveAll: [.lensCorrections])
        save.metadata.set(.noiseData, isOn: false, outsideRemoveAll: [.noiseData])
        #expect(values.save == save)
        #expect(values.save.metadata.removesAllOptionalDetails && !values.save.metadata.isOn(.lensCorrections))
        // RAW and HEIF from 1.2 (the maintainer's decision of 2026-12-23).
        #expect(values.save.formats == [.raw, .heif])
        #expect(values.save.metadata.removesAllOptionalDetails)
        #expect(values.save.metadata.enabledItems.isEmpty)
        #expect(!values.save.metadata.signsPhotos)
        #expect(values.save.metadata.ownerName.isEmpty && values.save.metadata.copyrightNotice.isEmpty)
        #expect(!values.showsManualControls)
        #expect(!values.startsInCleanView)
        #expect(values.lastPhotoOpens == .photos)
        #expect(values.overlays == OverlayOptions())
        #expect(!values.overlays.isAnyOn)
        #expect(values.overlays.gridStyle == .thirds && values.overlays.zebraLevel == .clipping)
        #expect(values.overlays.focusPeakingColor == .magenta && values.overlays.focusPeakingStrength == .medium)
        #expect(values.fastShutter == .handheld)
        #expect(values.interval == nil)
        #expect(values.flashMode == .off)
        #expect(values.torchLevel == 0.25)
        #expect(!values.isNightModeOn)
        #expect(!values.tintsViewfinderInNightMode)
        #expect(!values.keepsScreenOn)
        #expect(values.dimAfter == .twoMinutes)
        #expect(!values.keepsNightModeAfterAstro)
        #expect(!values.showsLiveActivity)
        #expect(!values.followsFaces)
        #expect(!values.smoothsPhotoFocus)
        #expect(!values.stabilizesLens)
        #expect(values.captureControlItems.isEmpty)
        #expect(!values.offersControlsLock)
        #expect(values.pinch == .switchLenses)
        #expect(values.hiddenDriveModes.isEmpty)
        #expect(values.hiddenManualControls.isEmpty)
        #expect(values.cleanViewTools == .none)
        #expect(values.timerDelay == .threeSeconds)
        #expect(values.burstSpeed == .fast)
        #expect(!values.startsOnTimer)
        #expect(values.showsSteadyHint)
        #expect(values.showsCloseUpHint)
        #expect(values.appearance == "standard")
        #expect(values.customColors.background.description == NopeRGB.black.description)
        #expect(values.customColors.foreground.description == NopeRGB.white.description)
        #expect(values.shutterSound)
        #expect(values.whenSharing == .asSaved)
        #expect(!values.neutralFileNames)
        #expect(values.showsProcessedMarker)
        #expect(values.showsNoRAWOnLensButtons)
        #expect(!values.showsFocalLengths)
        // The one default of every theme, and the drawing's own copy of it (issue #446).
        #expect(values.overlayOpacity.percent == 90)
        #expect(values.overlayOpacity.fraction == NopeMaterial.defaultOverlayOpacity)
        // Distortion Correction is off (decision 211, item A7, as decided by the maintainer on
        // 2026-12-19): processed photos are asked for as before the setting existed.
        #expect(!values.correctsDistortion)
        #expect(values.meterMatch == .off)
        #expect(values.photoSizes.isEmpty)
        #expect(!values.assistantAccess)
        #expect(values.assistantAsk == .everyAction)
        // Video (issue #22): the camera opens in Photo, with both modes offered.
        #expect(values.cameraMode == .photo)
        #expect(values.cameraModeOffer == .photoAndVideo)
        #expect(values.video == VideoConfig.settings)
    }

    // MARK: - Video (issue #22; docs/plans/1.3.0.md, 3.7)

    /// Every format is offered. The highest quality the device has comes first (the maintainer's
    /// decision of 2026-12-28): ProRes RAW HQ and ProRes RAW, which need a drive, then ProRes 422 HQ in
    /// the newest Log curve the lens has, then in standard colors, then HEVC on a lens without ProRes.
    /// The largest size wins (the maintainer's decision of 2026-12-28): where ProRes inside the device
    /// is Full HD and HEVC is 4K, as on a 128 GB iPhone, video starts in HEVC.
    @Test func videoStartsInTheHighestQualityTheDeviceHas() {
        let proxy: Set<VideoFormat> = [.appleLog2ProResProxy, .appleLogProResProxy, .standardProResProxy]
        #expect(
            VideoConfig.options.offeredFormats == Set(VideoFormat.allCases).subtracting(proxy),
            "no ProRes 422 Proxy (the maintainer's decision of 2026-12-29): Help lists the codecs")
        var chosen = VideoSettings.neutral
        chosen.format = .appleLogProResProxy
        let stored = VideoPlan(
            settings: chosen,
            options: [.appleLogProRes, .appleLogProResLT, .appleLogProResProxy, .standard].map {
                VideoFormatOption(
                    format: $0, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
            }, app: VideoConfig.options, hasDrive: false, microphoneIsAllowed: true)
        #expect(stored?.option.format == .appleLogProResLT, "a stored ProRes 422 Proxy is recorded in ProRes 422 LT")
        #expect(stored?.replacesChosenFormat == true)
        #expect(
            VideoConfig.options.preferredFormats
                == [.proResRAWHQ, .proResRAW, .appleLog2ProRes, .appleLogProRes, .standardProRes, .standard])
        let small = [
            VideoFormatOption(
                format: .appleLog2ProRes, resolution: .hd1080, dimensions: PhotoDimensions(width: 1920, height: 1080),
                frameRates: [24, 30]),
            VideoFormatOption(
                format: .standard, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160),
                frameRates: [24, 30, 60]),
        ]
        let plan = VideoPlan(
            settings: .neutral, options: small, app: VideoConfig.options, hasDrive: false, microphoneIsAllowed: true)
        #expect(plan?.option.format == .standard, "the largest size wins")
        let large = [
            VideoFormatOption(
                format: .appleLog2ProRes, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160),
                frameRates: [24, 30]),
            VideoFormatOption(
                format: .standard, resolution: .openGate, dimensions: PhotoDimensions(width: 4032, height: 3024),
                frameRates: [24, 30]),
        ]
        let openGate = VideoPlan(
            settings: .neutral, options: large, app: VideoConfig.options, hasDrive: false, microphoneIsAllowed: true)
        #expect(openGate?.option.format == .appleLog2ProRes, "open gate in HEVC doesn't pass over ProRes in 4K")
        #expect(VideoConfig.options.hevcDataRate == .high)
        #expect(VideoConfig.options.keepsExposurePerMode)
        #expect(VideoConfig.options.recordsLargestSize, "no Resolution setting: Help and the store text say so")
        #expect(VideoConfig.options.clipNames == ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G"))
    }

    /// The documented video allowlist, and a timecode that never tells the time while Date and Time
    /// Taken is off. `VideoTimecodeText.timecodeExplanation` and docs/PRIVACY.md say so: change
    /// them with the value.
    @Test func aVideosDetailsFollowTheDocumentedPolicy() {
        let options = VideoConfig.metadata(appVersion: "1.3.0")
        var documented = MovieMetadataPolicy.documented
        documented.unrecognizedEntries = .kept
        // A video that still holds a blocked entry is the person's to keep or delete
        // (`HeldRecordingText`): change the alert's words with the value.
        documented.blockedEntries = .asked
        #expect(MetadataConfig.blockedEntriesInVideo == .asked)
        #expect(options.policy == documented && options.policy.fields == MovieMetadataField.catalog)
        #expect(options.policy.blockedKeys == MovieMetadataField.knownIdentifiers)
        #expect(options.softwareName == TestBrand.softwareName && options.appVersion == "1.3.0")
        #expect(options.timecodeWithoutDate == .fromZero && options.keepsRecordRunWithoutDate)
    }

    /// Every video setting starts with the least processing and the least added, and a save can end
    /// while the device is locked (the maintainer's decision of 2026-12-23)
    /// (docs/design/release-1.3.md, section 5).
    @Test func theVideoSettingsAddNothing() {
        let video = VideoConfig.settings
        #expect(video.format == nil)
        #expect(video.resolution == nil)
        #expect(video.frameRate == 30)
        #expect(video.keepsShutterAngle)
        #expect(video.stabilization == .off)
        #expect(!video.reducesLowLightNoise)
        #expect(video.smoothsFocus)
        #expect(!video.locksExposureAndWhiteBalance)
        #expect(video.recordsSound)
        #expect(video.soundChannels == .stereo)
        #expect(video.recordsUncompressedSound)
        #expect(!video.usesSystemSoundProcessing)
        #expect(video.microphoneID == nil && video.microphoneDirection == nil)
        #expect(video.inputGain == nil)
        #expect(!video.monitorsSound)
        #expect(video.monitorVolume == nil)
        #expect(video.driveID == nil)
        #expect(!video.alsoSavesUnmodified)
        #expect(video.finishesSavingWhileLocked)
        #expect(video.timecode == .timeOfDay)
        #expect(!video.showsTimecode)
        #expect(!video.showsShutterAngle)
        #expect(!video.showsCleanMonitorPicture)
        #expect(video.slowMotionPlayback == .atRateRecorded)
        #expect(!video.isTimeLapse)
        #expect(video.timeLapseInterval == 2)
        #expect(video.timeLapsePlaybackRate == 30)
        #expect(video.photoWhileRecording == .off)
        #expect(!VideoConfig.options.offersPhotoWhileRecording)
        #expect(video.frameGuide == .off)
        #expect(!video.showsSafeArea)
        #expect(video.viewfinderLook == .asRecorded && video.viewfinderTable == nil)
        #expect(video.showsRedFrame)
        #expect(video.showsFlickerHint)
        #expect(video.showsTooBrightHint)
        #expect(!video.recordsInThemeColor)
        #expect(!video.namesClips)
        #expect(video.clipCamera.isEmpty && video.clipReel == 1)
        #expect(video.clipScene.isEmpty)
        #expect(video.clipTake == 1)
        #expect(video.watchHaptics.isOn)
        #expect(video.watchHaptics.started == .init(isOn: true, pattern: .start))
        #expect(video.watchHaptics.saved == .init(isOn: true, pattern: .stop))
        #expect(video.watchHaptics.failed == .init(isOn: true, pattern: .error))
    }

    /// A fresh install reads every setting as the package's built-in values gave 1.1.0, and the
    /// appearance as 1.1.0's Standard, but a HEIF copy is saved beside the RAW (the maintainer's
    /// decision of 2026-12-23), Lens Correction Instructions is set apart from the master, off (the
    /// decision of 2026-12-25), Noise Data is on (2026-12-24), a video can finish saving while the
    /// device is locked (2026-12-23), a shutter speed set by hand keeps its angle, and the autofocus
    /// moves smoothly in Video (2026-12-27), a video records uncompressed sound (2026-12-28), the backgrounds over the picture are 90%
    /// solid (2026-12-30), and no photo is offered during a recording (2026-12-31); nothing is written to the store.
    @Test func aFreshInstallReadsAs110() {
        let store = InMemorySettingsStore()
        let app = NopeSettings(store: store, configuration: .app)
        var builtInConfiguration = NopeConfiguration.app
        builtInConfiguration.factorySettings = .empty
        let builtIn = NopeSettings(store: InMemorySettingsStore(), configuration: builtInConfiguration)
        var expected = FactorySettings(builtIn)
        expected.appearance = "standard"  // 1.1.0's identifier was never empty: Standard
        expected.save.setFormat(.heif, isSelected: true)
        expected.save.metadata.set(.lensCorrections, isOn: false, outsideRemoveAll: [.lensCorrections])
        expected.save.metadata.set(.noiseData, isOn: false, outsideRemoveAll: [.noiseData])
        expected.overlayOpacity = OverlayOpacity(percent: 90)
        expected.video.finishesSavingWhileLocked = true
        expected.video.keepsShutterAngle = true
        expected.video.smoothsFocus = true
        expected.video.recordsUncompressedSound = true
        expected.video.photoWhileRecording = .off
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
        // No global tone curve (#353; decision 211, question 2 (a)): the copies are Neutral.
        #expect(options.toneCurveAmount == 0)
        // No look of the app's own (decision 208): no tone curve, no color table, no DNG profile.
        #expect(options.look == .none)
        #expect(!options.look.changesCopies)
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

    /// One JPEG preview per DNG, at most 1024 pixels (decision 211, item A15) and 1,048,576 bytes,
    /// at quality 1.0 where that fits and then 1.1.0's qualities (the maintainer's decisions of
    /// 2026-12-19: maximum quality, and the budget raised from 300,000 bytes to about 1 MB).
    @Test func theDNGPreviewIsAtMaximumQualityWithinOneMebibyte() {
        #expect(NopeConfiguration.app.dngPreview == FilesConfig.dngPreview)
        let jpeg = NopeConfiguration.app.dngPreview.jpeg
        #expect(jpeg?.longestSide == 1024)
        #expect(jpeg?.maximumByteCount == 1_048_576)
        #expect(jpeg?.qualities == [1.0, 0.8, 0.6, 0.4])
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

    // MARK: - Capture

    /// As little processing as the camera allows, as in 1.1.0 (decision 211, items A1 to A6 and
    /// A8 to A11): the statement "single frame … as little processing as the camera allows" rests
    /// on these values. Every field is written out against 1.1.0's literal, except the processed
    /// photo's compression: maximum quality since the maintainer's decision of 2026-12-19, where
    /// 1.1.0 passed none.
    @Test func theCaptureOptionsAre110sWithMaximumQuality() {
        let capture = NopeConfiguration.app.capture
        #expect(capture == CaptureConfig.options)
        #expect(capture != .leastProcessing)
        #expect(capture.raw == CaptureOptions.leastProcessing.raw)
        #expect(capture.processed.compressionQuality == .maximum)
        #expect(capture.processed.compressionQuality.lossyCompressionQuality == 1.0)
        #expect(capture.raw.zeroShutterLag == true)
        #expect(capture.raw.responsiveCapture == true)
        #expect(capture.processed.qualityPrioritization == .speed)
        #expect(capture.processed.zeroShutterLag == false)
        #expect(capture.processed.responsiveCapture == false)
        #expect(capture.processed.fastCapturePrioritization == false)
        #expect(capture.processed.constantColor == false)
        #expect(capture.processed.contentAwareDistortionCorrection == false)
        #expect(CaptureOptions.leastProcessing.processed.compressionQuality == .systemDefault)
        #expect(capture.stabilizesBrackets == false)
        #expect(capture.preferredBayerFormats == [])
        #expect(capture.processedContainer == .heifWhereAvailable)
        #expect(capture.preference == .bayerRAWWhereAvailable)
        #expect(capture.frontLenses == .uncroppedOnly)
    }

    /// With the app's preference a lens with Bayer RAW always captures it, so no photo is ever
    /// processed by choice and the signed claim's fourth sentence, "Captured by … and processed by
    /// the device's camera.", never appears in a file this app saves (decision 211, question 9).
    @Test func noLensIsProcessedByChoice() {
        let preference = NopeConfiguration.app.capture.preference
        let withRAW = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let withoutRAW = Lens(id: "front", kind: .front, bayerRAWFormat: nil, processedFallback: .jpeg)
        #expect(CaptureFormat(for: withRAW, preference: preference) == .bayerRAW(pixelFormat: "bgg4"))
        #expect(CaptureFormat(for: withoutRAW, preference: preference) == .processedFallback(.jpeg))
        for lens in [withRAW, withoutRAW] {
            #expect(!CaptureFormat(for: lens, preference: preference).isProcessedByChoice(on: lens))
        }
    }

    // MARK: - Picture styles (#362)

    /// A library of 25 styles, tables applied in sRGB, the no-style hint shown, and the styles'
    /// own folder (plan decisions PS5, PS19, PS22 and PS25).
    @Test func thePictureStyleOptionsAreThePlans() {
        #expect(PictureStylesConfig.capacity == 25)
        #expect(PictureStylesConfig.rendering == PictureStyleRenderingOptions(tableSpace: .sRGB))
        #expect(PictureStylesConfig.showsNoStyleHint)
        // 1.2.0's name: the folder holds the LUTs a person imported there.
        #expect(PictureStylesConfig.folderName == "Picture Styles")
    }

    /// A style is written into the DNG with one base curve for the three channels, a fixed group
    /// name and a fixed look name (issue #362; docs/research/dng-look-settings.md). A sample out of
    /// range would make the curve `nil`, so its presence is checked.
    @Test func theStyleInTheDNGHasTheFittedCurveAndFixedNames() throws {
        let options = PictureStylesConfig.dngLook
        #expect(options.groupName == "LUTs")
        #expect(options.genericName == "LUT")
        let curve = try #require(options.baseCurve)
        #expect(curve.red == [
            0.0000, 0.0235, 0.0469, 0.0701, 0.0932, 0.1160, 0.1387, 0.1616, 0.1846, 0.2073, 0.2294, 0.2511, 0.2723,
            0.2930, 0.3131, 0.3327, 0.3520, 0.3714, 0.3915, 0.4125, 0.4346, 0.4577, 0.4822, 0.5084, 0.5373, 0.5703,
            0.6091, 0.6558, 0.7116, 0.7765, 0.8482, 0.9234, 1.0000,
        ])
        #expect(curve.red.count == 33)
        #expect(curve.green == curve.red && curve.blue == curve.red)
        #expect(curve.red == curve.red.sorted())
    }

    /// Every file starts as its own photo: no copy is paired with the RAW until the person chooses
    /// one (the maintainer's decision of 2026-12-24).
    @Test func everyFileStartsAsItsOwnPhoto() {
        let save = FactorySettingsConfig.values.save
        #expect(save.rawPairing == .separate)
        #expect(save.photoDriveID == nil, "photos go to Photos until the person chooses a drive")
        #expect(save.rawPairingChoices == [.separate, .heif])
    }

    /// No style is chosen, no copy gets the tone curve under a style, no unmodified copy is added
    /// no RAW file holds a style and no file names one until the person turns each on (decisions PS4,
    /// PS8, PS23 and PS24, and the maintainer's decision of 2026-12-23).
    @Test func everyPictureStyleSettingStartsOff() {
        let save = FactorySettingsConfig.values.save
        #expect(save.chosenPictureStyle == nil)
        #expect(!save.toneCurveWithStyles)
        #expect(!save.alsoSaveUnmodified)
        #expect(!save.storesPictureStyleInRAW)
        #expect(!save.metadata.namesPictureStyle)
        // Show LUT Name changes no file: the camera names the active style unless turned off.
        #expect(save.showsPictureStyleName)
        // Show Swipe Hint changes no file either: the hint shows unless turned off.
        #expect(save.showsPictureStyleSwipeHint)
    }

    // MARK: - Timings and thresholds (decision 211, item A18)

    /// Every timing and threshold is 1.1.0's, but for the steady hint's quiet time of an hour, and
    /// the app passes them as its configuration.
    @Test func theTimingsAre110s() {
        let timing = TimingConfig.options
        #expect(NopeConfiguration.app.timing == timing)
        #expect(timing.idlePause == .seconds(180))
        #expect(timing.previewIdleDelay == .seconds(10))
        #expect(timing.constrainedPreviewIdleDelay == .seconds(3))
        #expect(timing.lowStoragePhotoCount == 25)
        #expect(timing.lowBatteryLevel == 0.03)
        #expect(timing.seriesStopBatteryLevel == 0.1)
        #expect(timing.dimmedBrightness == 0.1)
        #expect(timing.liveActivityStaleMarginSeconds == 30)
        #expect(timing.liveActivitySavingStaleSeconds == 60)
        #expect(timing.liveActivityUnattendedStaleSeconds == 600)
        #expect(timing.liveActivityMinimumUpdateInterval == 30)
        #expect(timing.liveActivityEndedDuration == 120)
        #expect(timing.steadyHintQuietTime == .seconds(3600))
        #expect(timing.flickerHintQuietTime == .seconds(3600))
        #expect(timing.tooBrightHintQuietTime == .seconds(3600))
        #expect(timing.closeUpHintQuietTime == .seconds(3600))
        #expect(timing.recordingLockSettleTime == .milliseconds(500))
        #expect(timing.recordingPauseLimit == .seconds(300))
    }

    /// After a hand-off iOS refused, the Lock Screen camera's settings are handed over again four
    /// times by themselves, the last three minutes and 25 seconds after the first.
    @Test func theLockScreenCopyIsRetriedFourTimes() {
        #expect(TimingConfig.lockScreenCopyRetryDelays == [.seconds(5), .seconds(20), .seconds(60), .seconds(120)])
    }

    /// The interface's call sites read the model's timings: the idle pause the camera screen runs
    /// with ("After 3 minutes without a touch" on the Honesty screen), and the level Interval
    /// Shooting's Stop When Battery Is Low names (10%).
    @Test func theInterfaceReadsTheAppsTimings() throws {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        #expect(CameraIdlePause.pauseAfter(model.timingOptions) == .seconds(180))
        // The explanation's placeholder holds the app's level, formatted as a percentage.
        let explanation = IntervalOptionsText.stopOnLowBatteryExplanation(level: model.timingOptions.seriesStopBatteryLevel)
        #expect(Self.strings(in: explanation).contains("10%"))
        #expect(Self.strings(in: IntervalOptionsText.stopOnLowBatteryExplanation(level: 0.3)).contains("30%"))
        #expect(model.deviceStatus.timing.lowBatteryLevel == 0.03)
    }

    /// Every string stored in a value, searched by reflection: the arguments of a `Text` made
    /// from a key with placeholders, which SwiftUI has no API to read.
    ///
    /// - Parameters:
    ///   - value: A `Text`, or a value inside one.
    ///   - depth: How deep the search is, so a cycle can't recurse forever.
    /// - Returns: The strings found.
    static func strings(in value: Any, depth: Int = 0) -> [String] {
        guard depth < 12 else { return [] }
        if let string = value as? String { return [string] }
        return Mirror(reflecting: value).children.flatMap { strings(in: $0.value, depth: depth + 1) }
    }

    // MARK: - Viewfinder (decision 211, item A19)

    /// The viewfinder's placeholder is 1.1.0's dark gray, and the level reads motion 20 times a
    /// second.
    @Test func theViewfinderAndTheLevelAre110s() {
        #expect(ViewfinderConfig.backgroundWhite == 0.12)
        #expect(ViewfinderConfig.levelUpdateInterval == 1.0 / 20.0)
        // The gray card box covers half of the picture's area (issue #418).
        #expect(ViewfinderConfig.whiteBalanceBoxSide == 0.71)
        #expect(ViewfinderConfig.safeAreaShare == 0.9)
    }

    // MARK: - Lists and limits (decision 211, item A17)

    /// The controls offer 1.1.0's lists and limits.
    @Test func theListsAndLimitsAre110s() {
        let options = DriveConfig.options
        #expect(options.exposureBracketFrameCounts == [3, 5, 7])
        #expect(options.exposureBracketSteps == [1.0 / 3.0, 2.0 / 3.0, 1, 2])
        #expect(options.focusBracketFrameCounts == [3, 5, 7, 10, 12, 15, 20, 30, 40, 50])
        #expect(options.astroFrameCounts == [5, 10, 20, 30, 50, 100, 200, 300])
        #expect(options.listedIntervals == [1, 2, 3, 5, 10, 15, 20, 30, 60, 120, 300, 600, 900, 1800, 3600])
        #expect(options.listedPhotoCounts == [2, 3, 5, 10, 20, 30, 50, 100, 200, 500, 999])
        #expect(options.maximumBurstFrames == 50)
        #expect(options.torchLevels == [0.1, 0.25, 0.5, 0.75, 1])
        #expect(options.maximumPresetNameLength == 40)
        #expect(NopeConfiguration.app.drive == options)
    }

    /// The interface reads the lists from the model and the presets, which the app makes with
    /// its configuration.
    @Test func theInterfaceReadsTheAppsLists() {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        #expect(model.driveOptions == DriveConfig.options)
        #expect(model.manual.driveOptions == DriveConfig.options)
        #expect(IntervalSettings.standard.intervalChoices(model.driveOptions) == DriveConfig.options.listedIntervals)
        #expect(IntervalSettings.standard.with(count: 42).countChoices(model.driveOptions) == [2, 3, 5, 10, 20, 30, 42, 50, 100, 200, 500, 999])
        let presets = SettingsPresets(settings: NopeSettings(store: InMemorySettingsStore(), configuration: .app))
        #expect(presets.maximumNameLength == 40)
        #expect(
            PresetText.problem(.tooLong, maximumNameLength: presets.maximumNameLength)
                == "Use 40 characters or fewer.")
        #expect(PresetText.problem(.tooLong, maximumNameLength: 12) == "Use 12 characters or fewer.")
        #expect(PresetText.problem(.empty, maximumNameLength: 40) == "Enter a name.")
        #expect(PresetText.problem(.duplicate, maximumNameLength: 40) == "Another preset has this name.")
    }
}
