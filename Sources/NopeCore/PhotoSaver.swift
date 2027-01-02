import Foundation

/// Turns a captured photo into saved files: develops the selected formats, signs them, reads
/// each one back against its allowlist, and saves only clean files, to Photos or an external drive.
///
/// Stability: stable since 1.2.
///
/// The order is fixed, and each step is a protocol so the whole pipeline is tested with fakes:
///
/// 1. Build the files. A Bayer RAW photo's DNG already has its metadata built from the
///    allowlist by the capture backend; HEIF and JPEG are developed from it
///    (``PhotoDeveloping``). A lens without RAW gives its processed fallback file.
/// 2. Give the DNG its preview for file browsers (``DNGPreviewing``, issue #131), when the
///    developer can make one, and read it back. A preview that can't be made, or a file with it
///    that fails the read-back, leaves the DNG as the camera wrote it: the photo is saved
///    without a preview. The RAW image data is the same either way, which the read-back checks.
///    Then read each file back (``MetadataReading``) and check it with ``MetadataVerifier``.
///    Any violation rejects the whole photo: nothing is saved (AGENTS.md, "Fail closed").
///    A photo with a picture style gets the style as develop settings in its DNG before the
///    preview, when the app passes ``DNGLookOptions`` (``DNGLookWriting``, issue #362). A DNG that
///    can't take them, or fails the read-back or its signature with them, is saved without them.
/// 3. Sign each file (``PhotoSigning``), when signing is on and a signer exists, and check the
///    signed file the same way. A signed file that fails is never saved: the unsigned file,
///    which passed, is saved instead, and the status says it isn't signed
///    (``SignatureStatus/UnsignedReason/signedFileFailedCheck``).
/// 4. Add the files to Photos with add-only access (``PhotoLibrary``), each file as its own
///    asset unless the person pairs a copy with the RAW (``SaveSettings/rawPairing``,
///    ``PhotoLibraryAsset/assets(for:pairing:name:)``), named by the files' read-back
///    (``ExportFileName``, issue #133).
///    With a drive chosen (``SaveSettings/photoDriveID``) and a pipeline that has drives
///    (``savingToDrives(of:)``), the files are written to the drive instead, and to Photos only
///    when the drive can't take them (``PhotoPlace/photosInstead(_:)``).
/// 5. Make the last-photo thumbnail (``PhotoThumbnailing``), the compressed screen-size preview
///    for ``SessionPhotos`` (``PhotoPreviewing``), and the "What's in this photo" details (``PhotoDetails``) from the
///    saved files, in memory.
public struct PhotoSaver: Sendable {
    /// Develops HEIF and JPEG from the RAW.
    private let developer: any PhotoDeveloping
    /// Signs files, or `nil` when this build has no signer.
    private let signer: (any PhotoSigning)?
    /// Reads finished files back.
    private let reader: any MetadataReading
    /// Adds files to Photos.
    private let library: any PhotoLibrary
    /// Makes the last-photo thumbnail, or `nil` for none.
    private let thumbnailer: (any PhotoThumbnailing)?
    /// Makes and decodes the compressed screen-size preview for ``SessionPhotos``, or `nil` for
    /// none. ``CameraModel`` gives it to its ``SessionPhotos`` to decode with.
    let previewer: (any PhotoPreviewing)?
    /// Reads the monotonic clock, for the timings in the details.
    private let now: @Sendable () -> ContinuousClock.Instant

    /// Marks the Save, Sign and Read back stages in Instruments (issue #254), or `nil` for no
    /// signposts. Set by ``signposted(by:)``.
    private var signposter: (any SaveSignposting)?

    /// The external drives photos can be saved to, or `nil` for Photos only. Set by
    /// ``savingToDrives(of:)``.
    private var externalStorage: (any ExternalStorage)?

    /// The app's check of files in a format it added, or `nil` for none: a photo in an added
    /// format is then refused. Set by ``checkingAddedFormats(with:)``.
    private var addedFileChecker: (any AddedFileChecking)?

    /// Writes the files a share hands to the share sheet, and removes them (issue #132), or
    /// `nil` when this pipeline can't share: then Share… is not offered.
    public let shareStaging: (any SharedFileStaging)?

    /// Checks that a copy's image data is the saved file's and every byte is accounted for:
    /// ``ShareWithoutDetails/imageDataMatches(saved:copy:)``, unless a Debug build's simulated
    /// pipeline, whose files aren't images, gives its own, as it gives its own reader.
    private let copyImageDataCheck: @Sendable (_ saved: PhotoFile, _ copy: PhotoFile) -> Bool

    /// Whether a save makes the preview for ``SessionPhotos`` at all: `true`, except in a
    /// Debug build launched to measure what previews cost a burst (issue #104; docs/TESTING.md,
    /// "Burst rate"). With `false` the viewer shows each photo's thumbnail fallback.
    public let makesPreviews: Bool

    /// The app's version, written with its name when ``MetadataItem/appNameAndVersion`` is on.
    public let appVersion: String

    /// The app's name written into `Software` when ``MetadataItem/appNameAndVersion`` is on, the
    /// app's ``NopeBrand/softwareName``.
    public let softwareName: String

    /// The fields a saved file may carry and the switch of each (decision 201): the app's
    /// ``NopeConfiguration/metadataPolicy``. Every plan this pipeline makes (``plan(for:)``)
    /// carries it, so files are built from it and read back against it.
    public let metadataPolicy: MetadataPolicy

    /// The texts the files are written with in the app's words (decision 211, item A14): the
    /// app's ``NopeConfiguration/metadataText``. Every plan this pipeline makes carries it.
    public let metadataText: MetadataTextOptions

    /// Whether a saved DNG gets a preview for file browsers, and its size (decision 211, item
    /// A15): the app's ``NopeConfiguration/dngPreview``. Every plan this pipeline makes carries
    /// it, so the developer's writer makes the preview at this size and the read-back checks it
    /// against the same value.
    public let dngPreview: DNGPreviewOptions

    /// What the Last Photo viewer keeps, and at what size (decision 211, item A16): the app's
    /// ``NopeConfiguration/viewer``. A save makes its preview at
    /// ``ViewerLimits/previewMaximumPixelSize`` unless a burst asks for less, and
    /// ``CameraModel`` gives its ``SessionPhotos`` these limits.
    public let viewer: ViewerLimits

    /// How picture styles are applied to the copies (plan group PE), or `nil` for an app without
    /// picture styles, whose saves then ignore ``SaveSettings/pictureStyle``.
    public let pictureStyleOptions: PictureStyleRenderingOptions?

    /// How a picture style is written into the DNG as develop settings (issue #362), or `nil` for
    /// an app that writes none: its DNGs are then the same with and without a style.
    public let dngLook: DNGLookOptions?

    /// Creates a pipeline.
    ///
    /// - Parameters:
    ///   - developer: Develops HEIF and JPEG from the RAW.
    ///   - signer: Signs files, or `nil` to save them unsigned (the status says so).
    ///   - reader: Reads finished files back.
    ///   - library: Adds files to Photos.
    ///   - appVersion: The app's version, such as `0.2.0`.
    ///   - softwareName: The app's ``NopeBrand/softwareName``, written into `Software` with the
    ///     version.
    ///   - thumbnailer: Makes the last-photo thumbnail, or `nil` for none.
    ///   - previewer: Makes the compressed screen-size preview the Last Photo viewer shows
    ///     (``SessionPhotos``), or `nil` for none.
    ///   - now: Reads the clock for the timings. Tests pass a scripted one.
    ///   - makesPreviews: Whether a save makes the preview; `false` only to measure what
    ///     previews cost (issue #104).
    ///   - shareStaging: Writes the files a share hands to the share sheet, or `nil` for a
    ///     pipeline that doesn't share.
    ///   - copyImageDataCheck: Checks a copy's image data against the saved file's. Defaults to
    ///     ``ShareWithoutDetails/imageDataMatches(saved:copy:)``; only a simulated pipeline gives
    ///     another.
    ///   - metadataPolicy: The app's metadata policy (``NopeConfiguration/metadataPolicy``), such
    ///     as ``MetadataPolicy/documented``. Required: the package has no default policy.
    ///   - metadataText: The app's ``NopeConfiguration/metadataText``. Required: the package has
    ///     no default.
    ///   - dngPreview: The app's ``NopeConfiguration/dngPreview``, such as
    ///     ``DNGPreviewOptions/none``. Required: the package has no default.
    ///   - viewer: The app's ``NopeConfiguration/viewer``. Required: the package has no default.
    ///   - pictureStyleOptions: How picture styles are applied, or `nil` (the default) for an app
    ///     without them.
    ///   - dngLook: How a picture style is written into the DNG, or `nil` (the default) for an app
    ///     that writes none.
    public init(
        developer: any PhotoDeveloping, signer: (any PhotoSigning)?, reader: any MetadataReading,
        library: any PhotoLibrary, appVersion: String, softwareName: String, thumbnailer: (any PhotoThumbnailing)? = nil,
        previewer: (any PhotoPreviewing)? = nil,
        now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }, makesPreviews: Bool = true,
        shareStaging: (any SharedFileStaging)? = nil,
        copyImageDataCheck: @escaping @Sendable (_ saved: PhotoFile, _ copy: PhotoFile) -> Bool =
            ShareWithoutDetails.imageDataMatches,
        metadataPolicy: MetadataPolicy, metadataText: MetadataTextOptions, dngPreview: DNGPreviewOptions,
        viewer: ViewerLimits, pictureStyleOptions: PictureStyleRenderingOptions? = nil,
        dngLook: DNGLookOptions? = nil
    ) {
        self.dngLook = dngLook
        self.pictureStyleOptions = pictureStyleOptions
        self.metadataPolicy = metadataPolicy
        self.metadataText = metadataText
        self.dngPreview = dngPreview
        self.viewer = viewer
        self.shareStaging = shareStaging
        self.copyImageDataCheck = copyImageDataCheck
        self.makesPreviews = makesPreviews
        self.developer = developer
        self.signer = signer
        self.reader = reader
        self.library = library
        self.appVersion = appVersion
        self.softwareName = softwareName
        self.thumbnailer = thumbnailer
        self.previewer = previewer
        self.now = now
    }

    /// The same pipeline, with its Save, Sign and Read back stages marked as intervals by the
    /// signposter (issue #254; `docs/TESTING.md`, "Capture timing"). Nothing else changes: the
    /// signposter only sees each stage's start and end.
    ///
    /// Stability: stable since 1.2.
    ///
    /// - Parameter signposter: Marks the stages, such as `NopeCapture`'s `SystemSaveSignposter`.
    /// - Returns: The pipeline with the signposter.
    public func signposted(by signposter: any SaveSignposting) -> PhotoSaver {
        var saver = self
        saver.signposter = signposter
        return saver
    }

    /// The same pipeline, which saves a photo to the drive chosen in its settings
    /// (``SaveSettings/photoDriveID``). Without this it saves to Photos whatever the settings say.
    ///
    /// Stability: stable since 1.3.
    ///
    /// - Parameter storage: The device's external drives, the same as ``VideoModel/storage``, or
    ///   `nil` for none. It is never asked for access.
    /// - Returns: The pipeline with the drives.
    public func savingToDrives(of storage: (any ExternalStorage)?) -> PhotoSaver {
        var saver = self
        saver.externalStorage = storage
        return saver
    }

    /// The same pipeline, which also saves photos in the formats the app added
    /// (``AddedPhotoFormat``), each checked by the app's own code. Without this, a photo in an
    /// added format is refused with ``CaptureError/metadataNotAllowed`` and nothing of it is
    /// saved (AGENTS.md, "Fail closed").
    ///
    /// Stability: stable since 1.3.
    ///
    /// What the saver does differently for the captured file of an added format: the checker
    /// prepares it and passes or refuses it, in place of the package's allowlist; no preview,
    /// lens correction instructions or picture style is written into it; and it has no copy
    /// without details to share. Copies the package develops from an added format's DNG are
    /// checked against the app's policy as every copy is.
    ///
    /// - Parameter checker: The app's check, or `nil` for none.
    /// - Returns: The pipeline with the check.
    public func checkingAddedFormats(with checker: (any AddedFileChecking)?) -> PhotoSaver {
        var saver = self
        saver.addedFileChecker = checker
        return saver
    }

    /// The metadata plan for a set of choices, with the app's name and version, its metadata
    /// policy, its texts and its DNG preview.
    ///
    /// - Parameter settings: The person's metadata choices.
    /// - Returns: The plan.
    public func plan(for settings: MetadataSettings) -> MetadataPlan {
        MetadataPlan(
            settings: settings, appVersion: appVersion, softwareName: softwareName, policy: metadataPolicy,
            metadataText: metadataText, dngPreview: dngPreview)
    }

    /// Saves one photo.
    ///
    /// Side effects: may show the add-only Photos prompt; adds the photo to Photos.
    ///
    /// - Parameters:
    ///   - photo: The captured photo, with its metadata already built for the plan.
    ///   - settings: The formats and metadata choices.
    ///   - captureDuration: How long the camera took to return the photo, for the details, or
    ///     `nil` when unknown.
    ///   - distortionCorrection: For a processed fallback, the lens's distortion correction as
    ///     the camera reported it (``Lens/distortionCorrection``), for the details; ignored for
    ///     a RAW photo.
    /// - Returns: What was saved, with its thumbnail and details.
    /// - Throws: ``CaptureError/developmentFailed`` if a format can't be developed,
    ///   ``CaptureError/metadataNotAllowed`` if any unsigned file fails the read-back (nothing is
    ///   saved),
    ///   or the library's ``CaptureError/photosAccessDenied`` or ``CaptureError/saveFailed``.
    public func save(
        _ photo: CapturedPhoto, settings: SaveSettings, captureDuration: Duration? = nil,
        distortionCorrection: DistortionCorrection? = nil
    ) async throws(CaptureError) -> SavedPhoto {
        try await saveReturningFiles(
            photo, settings: settings, captureDuration: captureDuration, distortionCorrection: distortionCorrection,
            makesPreview: false
        ).saved
    }

    /// Saves one photo, as ``save(_:settings:captureDuration:distortionCorrection:)`` does, and
    /// also returns its compressed preview for ``SessionPhotos``; the files are dropped here.
    /// ``CameraModel`` saves with
    /// ``saveReturningFiles(_:settings:captureDuration:distortionCorrection:makesPreview:previewPixelSize:)``
    /// instead, since every photo's files are held for sharing (decision of 2026-12-09, item 32).
    ///
    /// Side effects: may show the add-only Photos prompt; adds the photo to Photos.
    ///
    /// - Parameters:
    ///   - photo: The captured photo, with its metadata already built for the plan.
    ///   - settings: The formats and metadata choices.
    ///   - captureDuration: How long the camera took to return the photo, or `nil`.
    ///   - distortionCorrection: For a processed fallback, the lens's distortion correction, or
    ///     `nil`.
    /// - Returns: What was saved, and its preview (`nil` without a previewer or when the file
    ///   can't be decoded).
    /// - Throws: The same errors as ``save(_:settings:captureDuration:distortionCorrection:)``.
    func saveWithPreview(
        _ photo: CapturedPhoto, settings: SaveSettings, captureDuration: Duration? = nil,
        distortionCorrection: DistortionCorrection? = nil
    ) async throws(CaptureError) -> (saved: SavedPhoto, preview: PhotoPreview?) {
        let result = try await saveReturningFiles(
            photo, settings: settings, captureDuration: captureDuration, distortionCorrection: distortionCorrection)
        return (result.saved, result.preview)
    }

    /// Saves one photo, as ``save(_:settings:captureDuration:distortionCorrection:)`` does, and also returns the
    /// files exactly as they were added to Photos, for the compare view of the comparison shot
    /// (issue #55). The files stay in memory; the caller drops them.
    ///
    /// Side effects: may show the add-only Photos prompt; adds the photo to Photos.
    ///
    /// - Parameters:
    ///   - photo: The captured photo, with its metadata already built for the plan.
    ///   - settings: The formats and metadata choices.
    ///   - captureDuration: How long the camera took to return the photo, or `nil`.
    ///   - distortionCorrection: For a processed fallback, the lens's distortion correction, or
    ///     `nil`.
    ///   - makesPreview: Whether to make the preview; `false` saves the work when the caller
    ///     keeps none.
    ///   - previewPixelSize: The preview's longest side, in pixels, or `nil` for the full size,
    ///     ``ViewerLimits/previewMaximumPixelSize``; a burst asks for less (``BurstPreviewSize``).
    /// - Returns: What was saved, the saved files in the order they were built, and the
    ///   compressed preview for ``SessionPhotos`` (`nil` when not asked for, without a
    ///   previewer, or when the file can't be decoded).
    /// - Throws: The same errors as ``save(_:settings:captureDuration:distortionCorrection:)``.
    func saveReturningFiles(
        _ photo: CapturedPhoto, settings: SaveSettings, captureDuration: Duration?,
        distortionCorrection: DistortionCorrection? = nil, makesPreview: Bool = true,
        previewPixelSize: Int? = nil
    ) async throws(CaptureError) -> (saved: SavedPhoto, files: [PhotoFile], preview: PhotoPreview?) {
        let plan = plan(for: settings.metadata)
        var timings = SaveTimings(capture: captureDuration)
        let built = try await buildFiles(for: photo, settings: settings, plan: plan, timings: &timings)
        let files = built.files
        let unmodified = try await unmodifiedCopies(of: built.source, settings: settings, plan: plan, timings: &timings)
        let look = files.contains { $0.format == .raw } ? dngLookSettings(for: settings) : nil
        var status = SignatureStatus.signed
        var finished: [PhotoDetails.CheckedFile] = []
        var finishedUnmodified: [PhotoFile] = []
        for file in files + unmodified {
            let corrected = addingLensCorrections(
                of: photo, to: file, settings: settings.metadata, plan: plan, timings: &timings)
            let result = try await finish(
                corrected, look: look, signs: settings.metadata.signsPhotos, plan: plan, rawImageData: photo.rawImageData,
                timings: &timings)
            if let reason = result.unsignedReason, status == .signed { status = .unsigned(reason) }
            if finished.count < files.count {
                finished.append(result.checked)
            } else {
                finishedUnmodified.append(result.checked.file)
            }
        }
        // The name comes from the files as written, never from the settings (issue #133).
        let name = ExportFileName.name(for: finished.map(\.readBack.file.inventory), neutral: settings.neutralFileNames)
        let start = now()
        let place = try await store(finished.map(\.file), unmodified: finishedUnmodified, name: name, settings: settings)
        timings.save = now() - start
        // Files on a drive are never one item: pairing is how Photos keeps them.
        let pairing = place.drive == nil ? settings.rawPairing : .separate
        var metadata: [PhotoFormat: MetadataInventory] = [:]
        for checked in finished { metadata[checked.file.format] = checked.readBack.file.inventory }
        var saved = SavedPhoto(
            formats: finished.map(\.file.format), isProcessedFallback: photo.format.isProcessedFallback, signature: status,
            metadata: metadata, thumbnail: thumbnail(of: finished.map(\.file)),
            details: PhotoDetails.build(
                files: finished, plan: plan, signature: status, timings: timings,
                rawClipping: photo.rawClipping,
                // RAW never has the camera's distortion correction (`AVCaptureDevice.h`), and an
                // added format is configured by the app's own code.
                distortionCorrection: photo.format.isProcessedFallback ? distortionCorrection : nil,
                options: settings.fileOptions, pairing: pairing,
                // Privacy: the shutter, ISO and lens the camera reported stay in memory with the
                // details for the session only (docs/PRIVACY.md, "Last photo and its details").
                capture: PhotoDetails.CaptureReport(photo)))
        saved.place = place
        saved.addedFormat = photo.format.addedFormat
        let savedFiles = finished.map(\.file)
        let side = previewPixelSize ?? viewer.previewMaximumPixelSize
        let preview = makesPreview ? self.preview(of: savedFiles, maximumPixelSize: side) : nil
        return (saved, savedFiles, preview)
    }

    /// Makes a preview of a photo's saved files, from the one quickest to read, as a save does:
    /// for a burst's last frame, whose full-size preview is made after the burst
    /// (``BurstPreviewSize``).
    ///
    /// - Parameters:
    ///   - files: The files exactly as they were added to Photos.
    ///   - maximumPixelSize: The preview's longest side, in pixels.
    /// - Returns: The preview, or `nil` without a previewer, when previews are off, or when the
    ///   file can't be decoded.
    func preview(of files: [PhotoFile], maximumPixelSize: Int) -> PhotoPreview? {
        guard makesPreviews, let previewer, let file = quickest(of: files) else { return nil }
        return previewer.preview(of: file, maximumPixelSize: maximumPixelSize)
    }

    /// Makes the copies without optional details of one photo's saved files, and checks each
    /// one (issue #132; docs/design/release-1.1.md, 7.4).
    ///
    /// Each copy is made by the developer (``DetailFreeCopying``) for the plan of
    /// ``ShareWithoutDetails/settings(from:)``, then read back with the project's own reader. It
    /// passes only when the read-back has no violation of that plan's unsigned allowlist (for a
    /// DNG, with the saved file's RAW image data unchanged), holds no optional detail, and its
    /// image data equals the saved file's byte for byte with every byte accounted for
    /// (``ShareWithoutDetails/imageDataMatches(saved:copy:)``) and is in the same format. One
    /// file that fails fails the photo: nothing is shared (AGENTS.md, "Fail closed").
    ///
    /// The work is synchronous and can take a moment for a large DNG: call it off the main
    /// actor.
    ///
    /// - Parameters:
    ///   - files: The saved files, as they were added to Photos.
    ///   - metadata: The person's metadata choices now; only the choice about the color space tags is taken.
    /// - Returns: The copies, or why there are none.
    @_spi(NopeInternals) public func detailFreeCopies(of files: [PhotoFile], metadata: MetadataSettings) -> ShareWithoutDetails.Outcome {
        // The package can't check a copy of a file in a format it doesn't know, so there is none.
        guard let copier = developer as? any DetailFreeCopying, !files.isEmpty, !files.contains(where: Self.isAddedCapture)
        else { return .failed(.couldNotMake) }
        let plan = plan(for: ShareWithoutDetails.settings(from: metadata))
        var copies: [ShareWithoutDetails.Copy] = []
        for file in files {
            guard let saved = try? reader.readBack(file), let copy = copier.detailFreeCopy(of: file, plan: plan) else {
                return .failed(.couldNotMake)
            }
            guard copy.format == file.format else { return .failed(.readBackFailed) }
            guard let readBack = try? reader.readBack(copy),
                // Privacy: the same rule as a saved photo. Blocked entries fail the copy; an entry the
                // policy doesn't name fails it too unless the app's policy keeps such entries.
                MetadataVerifier.blocking(
                    in: readBack, allowlist: plan.allowlist(for: copy.format, signed: false),
                    expectedRawImageData: saved.file.rawImageData
                ).isEmpty,
                !ShareWithoutDetails.holdsAnOptionalDetail(
                    readBack.file.inventory, appName: softwareName,
                    genericCameraModel: plan.metadataText.genericCameraModel),
                copyImageDataCheck(file, copy)
            else { return .failed(.readBackFailed) }
            var checked = ShareWithoutDetails.Copy(
                saved: file, savedInventory: saved.file.inventory, copy: copy, copyInventory: readBack.file.inventory,
                appName: softwareName, genericCameraModel: plan.metadataText.genericCameraModel)
            checked.unrecognizedEntryNames = PhotoDetails.unrecognizedEntryNames(
                in: PhotoDetails.CheckedFile(file: copy, readBack: readBack), plan: plan)
            copies.append(checked)
        }
        return .copies(copies)
    }

    /// Whether this pipeline can write a chosen picture style into the DNG: the app passes
    /// ``dngLook``, its developer can place the settings (``DNGLookWriting``), and its styles are
    /// applied in sRGB, the space the settings state (``DNGLookSettings``).
    ///
    /// It does so only for save settings with ``SaveSettings/storesPictureStyleInRAW`` on, which is
    /// off by default; ``CameraModel/savesStyleInRAW`` says whether both hold. Otherwise a style
    /// changes only the HEIF and JPEG copies.
    ///
    /// Stability: stable since 1.2.
    public var canStoreStyleInRAW: Bool {
        dngLook != nil && pictureStyleOptions?.tableSpace == .sRGB && developer is any DNGLookWriting
    }

    /// The develop settings for a photo's DNG, or `nil` when none are written: this pipeline
    /// can't write them (``canStoreStyleInRAW``), the settings don't ask for them
    /// (``SaveSettings/storesPictureStyleInRAW``), no style is chosen, or its table can't be read.
    ///
    /// - Parameter settings: The save settings, with the chosen style resolved.
    /// - Returns: The develop settings.
    func dngLookSettings(for settings: SaveSettings) -> DNGLookSettings? {
        guard canStoreStyleInRAW, settings.storesPictureStyleInRAW, let dngLook else { return nil }
        return DNGLookSettings(settings: settings, options: dngLook)
    }

    /// The DNG with the camera's own lens correction instructions, when the switch is on, they are
    /// only known corrections and the file passes the read-back with them byte for byte;
    /// otherwise the file as it is.
    ///
    /// - Parameters:
    ///   - photo: The captured photo, with the instructions of the system's own DNG.
    ///   - file: One of its files.
    ///   - settings: The switches.
    ///   - plan: The metadata plan the file is checked against.
    ///   - timings: Where the read-back's time is added.
    /// - Returns: The file to finish and save.
    private func addingLensCorrections(
        of photo: CapturedPhoto, to file: PhotoFile, settings: MetadataSettings, plan: MetadataPlan,
        timings: inout SaveTimings
    ) -> PhotoFile {
        guard file.format == .raw, !Self.isAddedCapture(file), settings.isOn(.lensCorrections),
            let instructions = photo.lensCorrections,
            DNGLensCorrections.isAllowed(instructions),
            let corrected = (developer as? any DNGLensCorrectionWriting)?.addingLensCorrections(instructions, to: file),
            let readBack = try? check(
                corrected, signed: false, plan: plan, developSettings: nil, rawImageData: photo.rawImageData,
                timings: &timings),
            readBack.file.lensCorrections == instructions
        else { return file }
        return corrected
    }

    /// Finishes one built file, with the photo's picture style in it when it is a DNG.
    ///
    /// The style never costs a photo or its signature: a DNG that can't take the settings, or that
    /// fails the read-back with them, is finished as if there were no style, and so is one that can
    /// be signed only without them.
    ///
    /// - Parameters:
    ///   - file: A built file.
    ///   - look: The develop settings for the DNG, or `nil` for none.
    ///   - signs: Whether the person has signing on.
    ///   - plan: The metadata plan.
    ///   - rawImageData: The RAW image data the camera returned.
    ///   - timings: The timings, which get the read-back's and the signer's time.
    /// - Returns: The file to save with its read-back, and why it isn't signed, or `nil` when it is.
    /// - Throws: ``CaptureError/metadataNotAllowed`` if the file fails the read-back without the
    ///   style and without a preview: then nothing of the photo is saved.
    private func finish(
        _ file: PhotoFile, look: DNGLookSettings?, signs: Bool, plan: MetadataPlan, rawImageData: Data?,
        timings: inout SaveTimings
    ) async throws(CaptureError) -> Finished {
        guard file.format == .raw, !Self.isAddedCapture(file), let look,
            let styled = (developer as? any DNGLookWriting)?.addingLook(look, to: file),
            let result = try? await finish(
                styled, signs: signs, plan: plan, developSettings: look, rawImageData: rawImageData,
                timings: &timings)
        else {
            return try await finish(
                file, signs: signs, plan: plan, developSettings: nil, rawImageData: rawImageData, timings: &timings)
        }
        guard result.signingFailed,
            let plain = try? await finish(
                file, signs: signs, plan: plan, developSettings: nil, rawImageData: rawImageData, timings: &timings),
            plain.unsignedReason == nil
        else { return result }
        return plain
    }

    /// Checks, signs and checks again one built file, giving a DNG its preview first.
    ///
    /// The order is fixed (plan 1.1.0, 3.15): the preview, then the read-back of the file with
    /// it, then the signature (whose slot the signer makes in the file with the preview, so the
    /// signature covers it), then the signed file's read-back. A preview never costs a photo or
    /// its signature: a DNG whose preview can't be made or fails the read-back is checked and
    /// signed without one, and so is one that can be signed only without it.
    ///
    /// - Parameters:
    ///   - file: A built file.
    ///   - signs: Whether the person has signing on.
    ///   - plan: The metadata plan.
    ///   - developSettings: The settings the DNG must hold, or `nil`.
    ///   - rawImageData: The RAW image data the camera returned.
    ///   - timings: The timings, which get the read-back's and the signer's time.
    /// - Returns: The file to save with its read-back, and why it isn't signed, or `nil` when it is.
    /// - Throws: ``CaptureError/metadataNotAllowed`` if the file fails the read-back without a
    ///   preview: then nothing of the photo is saved.
    private func finish(
        _ file: PhotoFile, signs: Bool, plan: MetadataPlan, developSettings: DNGLookSettings?, rawImageData: Data?,
        timings: inout SaveTimings
    ) async throws(CaptureError) -> Finished {
        if let previewed = previewed(
            file, plan: plan, developSettings: developSettings, rawImageData: rawImageData, timings: &timings)
        {
            let result = await signAndCheck(
                previewed, signs: signs, plan: plan, developSettings: developSettings, rawImageData: rawImageData,
                timings: &timings)
            guard result.signingFailed else { return result }
            // Signing failed with the preview: the file without it is tried, and kept only if it
            // is signed; otherwise the file with the preview is saved unsigned, as any file is.
            guard
                let plain = try? check(
                    file, signed: false, plan: plan, developSettings: developSettings?.packet, rawImageData: rawImageData,
                    timings: &timings)
            else { return result }
            let retried = await signAndCheck(
                PhotoDetails.CheckedFile(file: file, readBack: plain), signs: signs, plan: plan,
                developSettings: developSettings, rawImageData: rawImageData, timings: &timings)
            return retried.unsignedReason == nil ? retried : result
        }
        // Fail closed: the unsigned file must pass before anything else happens to it.
        let unsigned: PhotoDetails.CheckedFile
        do throws(CaptureError) {
            unsigned = PhotoDetails.CheckedFile(
                file: file,
                readBack: try check(
                    file, signed: false, plan: plan, developSettings: developSettings?.packet, rawImageData: rawImageData,
                    timings: &timings))
        } catch {
            guard let cleaned = cleaned(file, plan: plan, timings: &timings) else { throw error }
            unsigned = cleaned
        }
        return await signAndCheck(
            unsigned, signs: signs, plan: plan, developSettings: developSettings, rawImageData: rawImageData,
            timings: &timings)
    }

    /// The camera's own HEIF or JPEG, which failed the read-back, with its metadata written again from
    /// the plan around the unchanged picture, or `nil` when that can't be done safely.
    ///
    /// Privacy rule (AGENTS.md, "Fail closed"): what isn't on the allowlist is removed, and a file it
    /// can't be removed from isn't saved. The system writes this file and adds entries the app never
    /// asked for: on an iPad (9th generation, iPadOS 27.3.1) every JPEG with the fewest details was
    /// refused (which entry isn't measured; **assumption:** `SceneCaptureType`, which its JPEG has and
    /// its HEIF lacks). The copy is made as a shared one is (``DetailFreeCopying``), and passes only when its
    /// read-back does and its image data is the camera's, byte for byte. With Location on the copy keeps the
    /// camera file's location; where no copy with one passes, the photo is saved without it rather than
    /// not at all, and its details, which come from the copy, say so.
    ///
    /// - Parameters:
    ///   - file: The file that failed.
    ///   - plan: The metadata plan it was checked against.
    ///   - timings: The timings, which get the read-back's time.
    /// - Returns: The copy with its read-back; `nil` for a file the camera didn't make, one in an added format, a
    ///   developer that makes no copies, and a copy that fails.
    private func cleaned(_ file: PhotoFile, plan: MetadataPlan, timings: inout SaveTimings) -> PhotoDetails.CheckedFile? {
        guard file.isProcessedByDevice, !Self.isAddedCapture(file), let writer = developer as? any DetailFreeCopying
        else { return nil }
        if let copy = cleaned(file, by: writer, copying: plan, plan: plan, timings: &timings) { return copy }
        guard plan.settings.isOn(.location) else { return nil }
        var settings = plan.settings
        settings.set(.location, isOn: false)
        return cleaned(file, by: writer, copying: self.plan(for: settings), plan: plan, timings: &timings)
    }

    /// One copy of a refused camera file, checked, or `nil` when it can't be made or fails.
    ///
    /// - Parameters:
    ///   - file: The file that failed.
    ///   - writer: What writes the copy.
    ///   - copyPlan: The plan the copy is written from: `plan`, or `plan` without its location.
    ///   - plan: The metadata plan the copy is checked against.
    ///   - timings: The timings, which get the read-back's time.
    /// - Returns: The copy with its read-back, or `nil`.
    private func cleaned(
        _ file: PhotoFile, by writer: any DetailFreeCopying, copying copyPlan: MetadataPlan, plan: MetadataPlan,
        timings: inout SaveTimings
    ) -> PhotoDetails.CheckedFile? {
        guard let made = writer.detailFreeCopy(of: file, plan: copyPlan), made.format == file.format else { return nil }
        // Only the bytes are taken from the copy: how the picture was made stays as captured, for the signer.
        let copy = PhotoFile(
            format: file.format, data: made.data, isProcessedByDevice: true, isProcessedByChoice: file.isProcessedByChoice,
            mayMergeFrames: file.mayMergeFrames)
        guard
            let readBack = try? check(
                copy, signed: false, plan: plan, developSettings: nil, rawImageData: nil, timings: &timings),
            copyImageDataCheck(file, copy)
        else { return nil }
        return PhotoDetails.CheckedFile(file: copy, readBack: readBack)
    }

    /// A DNG with its preview for file browsers, read back and passed, or `nil`: for a HEIF or
    /// JPEG, when the plan's ``MetadataPlan/dngPreview`` is ``DNGPreviewOptions/none``, with a
    /// developer that makes no previews, when the preview can't be made, and when the file with it
    /// fails the read-back (fail closed: the DNG is then saved without one).
    ///
    /// - Parameters:
    ///   - file: A built file.
    ///   - plan: The metadata plan, whose ``MetadataPlan/dngPreview`` gives the preview's size.
    ///   - developSettings: The settings the DNG must hold, or `nil`.
    ///   - rawImageData: The RAW image data the camera returned, which the file with the preview
    ///     must still hold byte for byte.
    ///   - timings: The timings, which get the preview's time (made or not) and the read-back's.
    /// - Returns: The file with the preview and its read-back, or `nil`.
    private func previewed(
        _ file: PhotoFile, plan: MetadataPlan, developSettings: DNGLookSettings?, rawImageData: Data?,
        timings: inout SaveTimings
    ) -> PhotoDetails.CheckedFile? {
        guard file.format == .raw, !Self.isAddedCapture(file), let jpeg = plan.dngPreview.jpeg,
            let writer = developer as? any DNGPreviewing
        else { return nil }
        let start = now()
        let made = writer.addingPreview(to: file, jpeg: jpeg)
        timings.add(now() - start, to: \.preview)
        guard let withPreview = made,
            let readBack = try? check(
                withPreview, signed: false, plan: plan, developSettings: developSettings?.packet, rawImageData: rawImageData,
                timings: &timings)
        else { return nil }
        return PhotoDetails.CheckedFile(file: withPreview, readBack: readBack)
    }

    /// Signs a file that passed the read-back, and checks the signed file.
    ///
    /// Honesty: the signer is told that a DNG holds a picture style only here, where the read-back
    /// has just found exactly the settings, so the claim never says so of a DNG without them.
    ///
    /// - Parameters:
    ///   - unsigned: The file and its passing read-back.
    ///   - signs: Whether the person has signing on.
    ///   - plan: The metadata plan.
    ///   - developSettings: The settings the DNG must hold, or `nil`.
    ///   - rawImageData: The RAW image data the camera returned.
    ///   - timings: The timings, which get the signer's and the read-back's time.
    /// - Returns: The signed file when it passes; otherwise the unsigned file and why it isn't
    ///   signed.
    private func signAndCheck(
        _ unsigned: PhotoDetails.CheckedFile, signs: Bool, plan: MetadataPlan, developSettings: DNGLookSettings?, rawImageData: Data?,
        timings: inout SaveTimings
    ) async -> Finished {
        let file = developSettings.map { unsigned.file.storingPictureStyle(name: $0.styleName) } ?? unsigned.file
        switch await sign(file, isOn: signs, timings: &timings) {
        case .signed(let signed):
            let signedFile = Self.keepingAddedMarks(of: file, on: signed)
            // A signed file is saved only if it passes too; otherwise the unsigned file, which
            // did, is saved instead and the status says so (issue #66).
            if let readBack = try? check(
                signedFile, signed: true, plan: plan, developSettings: developSettings?.packet, rawImageData: rawImageData,
                timings: &timings)
            {
                return Finished(checked: PhotoDetails.CheckedFile(file: signedFile, readBack: readBack), unsignedReason: nil)
            }
            return Finished(checked: unsigned, unsignedReason: .signedFileFailedCheck)
        case .notSigned(let reason):
            return Finished(checked: unsigned, unsignedReason: reason)
        }
    }

    /// One file ready to save.
    private struct Finished {
        /// The file and its passing read-back.
        let checked: PhotoDetails.CheckedFile
        /// Why the file isn't signed, or `nil` when it is.
        let unsignedReason: SignatureStatus.UnsignedReason?
        /// Whether signing was tried and gave no file that passes, so that a simpler file, without
        /// the preview or the style, may still be signed.
        var signingFailed: Bool { unsignedReason == .failed || unsignedReason == .signedFileFailedCheck }
    }

    /// The last-photo thumbnail, from the file that is quickest to read.
    ///
    /// - Parameter files: The saved files.
    /// - Returns: The thumbnail, or `nil` without a thumbnailer or when the file can't be read.
    private func thumbnail(of files: [PhotoFile]) -> PhotoThumbnail? {
        guard let thumbnailer else { return nil }
        return quickest(of: files).flatMap(thumbnailer.thumbnail(of:))
    }

    /// The saved file that is quickest to read: the HEIF or JPEG when there is one, otherwise
    /// the DNG. The thumbnail and the preview are made from it, in memory; the files are not
    /// kept (AGENTS.md, "Photos never linger").
    ///
    /// - Parameter files: The saved files.
    /// - Returns: The file, or `nil` when there are none.
    private func quickest(of files: [PhotoFile]) -> PhotoFile? {
        files.first { $0.format != .raw } ?? files.first
    }

    /// Reads a file back and checks it against its allowlist (AGENTS.md, "Fail closed").
    ///
    /// - Parameters:
    ///   - file: The finished file.
    ///   - signed: Whether the file carries a Content Credentials manifest.
    ///   - plan: The metadata plan.
    ///   - developSettings: The packet a DNG must hold in tag 700, byte for byte, or `nil` for a
    ///     file that may not have the tag.
    ///   - rawImageData: The RAW image data the camera returned, which a DNG must still hold.
    ///   - timings: The timings, which get the read-back's time.
    /// - Returns: The file's read-back.
    /// - Throws: The reader's error, or ``CaptureError/metadataNotAllowed`` for any violation.
    private func check(
        _ file: PhotoFile, signed: Bool, plan: MetadataPlan, developSettings: Data?, rawImageData: Data?,
        timings: inout SaveTimings
    ) throws(CaptureError) -> MetadataReadBack {
        let start = now()
        let signpost = signposter?.begin(.readBack)
        defer {
            signpost?.end()
            timings.add(now() - start, to: \.readBack)
        }
        let readBack = try reader.readBack(file)
        if Self.isAddedCapture(file) {
            // Privacy: the package has no allowlist for a format it doesn't know, so the app's
            // own check decides, and without one the file is refused (AGENTS.md, "Fail closed").
            guard let addedFileChecker, addedFileChecker.accepts(readBack, signed: signed, plan: plan) else {
                throw .metadataNotAllowed
            }
            return readBack
        }
        let violations = MetadataVerifier.blocking(
            in: readBack, allowlist: plan.allowlist(for: file.format, signed: signed, developSettings: developSettings),
            expectedRawImageData: rawImageData)
        guard violations.isEmpty else { throw .metadataNotAllowed }
        return readBack
    }

    /// Whether a file is the captured file of a format the app added, which the app's own code
    /// checks (``AddedFileChecking``), and not a copy the package developed from it.
    ///
    /// - Parameter file: A file.
    /// - Returns: `true` for a file marked with an added format that the camera made.
    static func isAddedCapture(_ file: PhotoFile) -> Bool {
        file.addedFormat != nil && file.isProcessedByDevice
    }

    /// A signed file with the added-format marks of the file it was signed from. A signer returns
    /// a new file, and one an app wrote may not carry the marks over; without them the signed file
    /// of an added format would be checked as one of the package's own.
    ///
    /// - Parameters:
    ///   - file: The file that was signed.
    ///   - signed: What the signer returned.
    /// - Returns: `signed`, marked with `file`'s added format, and as made by the camera when
    ///   `file` is an added format's captured file.
    static func keepingAddedMarks(of file: PhotoFile, on signed: PhotoFile) -> PhotoFile {
        guard isAddedCapture(file) else { return signed.inAddedFormat(file.addedFormat) }
        return PhotoFile(
            format: signed.format, data: signed.data, isProcessedByDevice: true, mayMergeFrames: file.mayMergeFrames,
            contentCredentials: signed.contentCredentials, pictureStyle: signed.pictureStyle
        ).inAddedFormat(file.addedFormat)
    }

    /// Saves the finished files inside the Save interval: to the chosen drive, or to Photos when
    /// none is chosen or the drive can't take them.
    ///
    /// Side effects: writes to the drive, or adds the photo to Photos, which may show the add-only
    /// Photos prompt.
    ///
    /// - Parameters:
    ///   - files: The photo's files.
    ///   - unmodified: The copies without the picture style (Also Save Unmodified, PS23), each a file
    ///     or an item in Photos of its own.
    ///   - name: The files' name.
    ///   - settings: The drive and the pairing.
    /// - Returns: Where the files are.
    /// - Throws: The library's ``CaptureError/photosAccessDenied`` or ``CaptureError/saveFailed``.
    private func store(
        _ files: [PhotoFile], unmodified: [PhotoFile], name: ExportFileName, settings: SaveSettings
    ) async throws(CaptureError) -> PhotoPlace {
        let signpost = signposter?.begin(.save)
        defer { signpost?.end() }
        var place = PhotoPlace.photos
        if let driveID = settings.photoDriveID, let externalStorage, externalStorage.isSupported {
            let writer = PhotoDriveWriter(storage: externalStorage)
            do throws(PhotoDriveProblem) {
                return .drive(try await writer.save([files, unmodified], named: name.base, on: driveID))
            } catch {
                place = .photosInstead(error)
            }
        }
        // Each unmodified copy is its own item, added in the same change as the photo's own files.
        try await library.add(
            PhotoLibraryAsset.assets(for: files, pairing: settings.rawPairing, name: name)
                + unmodified.map { PhotoLibraryAsset(primary: $0, name: name) })
        return place
    }

    /// Builds the files to save: the DNG and the developed formats for a RAW photo, the
    /// processed fallback file, or the file of a format the app added, with its copies when it
    /// is a DNG.
    ///
    /// - Parameters:
    ///   - photo: The captured photo.
    ///   - settings: The selected formats, picture style and file options.
    ///   - plan: The metadata plan for developed files.
    ///   - timings: The timings, which get the development time.
    /// - Returns: The files, RAW first, and the DNG their copies come from.
    /// - Throws: ``CaptureError/developmentFailed`` from the developer, or
    ///   ``CaptureError/metadataNotAllowed`` for a photo in an added format that the app's check
    ///   refuses, or that the saver has no check for.
    private func buildFiles(
        for photo: CapturedPhoto, settings: SaveSettings, plan: MetadataPlan, timings: inout SaveTimings
    ) async throws(CaptureError) -> BuiltFiles {
        switch photo.format {
        case .processedFallback(let fallback):
            let file = PhotoFile(
                format: fallback == .heif ? .heif : .jpeg, data: photo.data, isProcessedByDevice: true,
                isProcessedByChoice: photo.isProcessedByChoice, mayMergeFrames: photo.mayMergeFrames)
            return BuiltFiles(files: [file], source: nil)
        case .bayerRAW:
            return try await rawAndCopies(
                of: PhotoFile(format: .raw, data: photo.data), lensCorrections: photo.lensCorrections, settings: settings,
                plan: plan, timings: &timings)
        case .added(let added):
            // Fail closed: without the app's check, or when it refuses the file, nothing is saved.
            let captured = Self.addedCapture(photo.data, in: added, mayMergeFrames: photo.mayMergeFrames)
            guard let prepared = addedFileChecker?.prepared(captured, plan: plan), prepared.format == added.container else {
                throw .metadataNotAllowed
            }
            // Only the bytes are taken from the app's code: what the file is stays as captured.
            let file = Self.addedCapture(prepared.data, in: added, mayMergeFrames: photo.mayMergeFrames)
            guard added.container == .raw else { return BuiltFiles(files: [file], source: nil) }
            return try await rawAndCopies(of: file, lensCorrections: nil, settings: settings, plan: plan, timings: &timings)
        }
    }

    /// The captured file of a format the app added, marked as what it is: made by the camera, in
    /// that format.
    ///
    /// - Parameters:
    ///   - data: The file's bytes.
    ///   - added: The format.
    ///   - mayMergeFrames: Whether this capture may have merged frames.
    /// - Returns: The file.
    private static func addedCapture(_ data: Data, in added: AddedPhotoFormat, mayMergeFrames: Bool) -> PhotoFile {
        PhotoFile(format: added.container, data: data, isProcessedByDevice: true, mayMergeFrames: mayMergeFrames)
            .inAddedFormat(added)
    }

    /// The files of a photo whose captured file is a DNG: the DNG when RAW is selected, and the
    /// HEIF and JPEG copies developed from it.
    ///
    /// - Parameters:
    ///   - raw: The DNG: the package's single-frame Bayer RAW, or the checked file of a format
    ///     the app added, whose copies are marked as coming from it.
    ///   - lensCorrections: The camera's lens correction instructions for the photo, or `nil`.
    ///   - settings: The selected formats, picture style and file options.
    ///   - plan: The metadata plan for developed files.
    ///   - timings: The timings, which get the development time.
    /// - Returns: The files, RAW first, with the DNG their copies are developed from.
    /// - Throws: ``CaptureError/developmentFailed`` from the developer.
    private func rawAndCopies(
        of saved: PhotoFile, lensCorrections: Data?, settings: SaveSettings, plan: MetadataPlan, timings: inout SaveTimings
    ) async throws(CaptureError) -> BuiltFiles {
        var files = settings.formats.contains(.raw) ? [saved] : []
        let raw = developSource(for: saved, lensCorrections: lensCorrections, settings: settings)
        for format in [PhotoFormat.heif, .jpeg] where settings.formats.contains(format) {
            let start = now()
            let developed: PhotoFile
            if let styled = styledDevelopment(settings) {
                // Privacy: the style's name goes into the file only with the person's switch
                // on (plan decision PS8).
                developed = try await styled.developer.develop(
                    raw, to: format, rendering: styled.rendering, options: settings.fileOptions, metadata: plan
                ).applying(
                    AppliedPictureStyle(
                        name: settings.metadata.namesPictureStyle ? styled.name : nil,
                        hasToneCurve: styled.rendering.toneCurveAmount > 0))
            } else {
                developed = try await developer.develop(
                    raw, to: format, options: settings.fileOptions, metadata: plan)
            }
            timings.add(now() - start, to: \.develop)
            files.append(developed.inAddedFormat(raw.addedFormat))
        }
        return BuiltFiles(files: files, source: raw)
    }

    /// The DNG the HEIF and JPEG copies are developed from: the captured DNG, or, while the person
    /// chose lens correction for the copies (``DevelopedFileOptions/lensCorrection`` is `true`),
    /// the same DNG with the camera's lens correction instructions, which the system leaves out
    /// of the file (``DNGLensCorrectionWriting``).
    ///
    /// Privacy rule (AGENTS.md, "Photos never linger"; "Metadata is allowlisted and verified"):
    /// the DNG with the instructions exists only in memory, for the developer to read, and is
    /// never saved, signed or written to disk. The saved RAW gets the instructions only through
    /// the person's Lens Correction Instructions detail, and every copy is read back as before.
    /// A list with anything but known corrections is not used (``DNGLensCorrections``). A photo
    /// in a format the app added comes without a list.
    ///
    /// - Parameters:
    ///   - raw: The captured DNG.
    ///   - lensCorrections: The camera's lens correction instructions, or `nil`.
    ///   - settings: The save settings, with the person's choice.
    /// - Returns: The DNG to develop from; `raw` itself when nothing is added.
    private func developSource(for raw: PhotoFile, lensCorrections: Data?, settings: SaveSettings) -> PhotoFile {
        guard settings.fileOptions.lensCorrection == true, let lensCorrections,
            DNGLensCorrections.isAllowed(lensCorrections),
            let corrected = (developer as? any DNGLensCorrectionWriting)?.addingLensCorrections(lensCorrections, to: raw)
        else { return raw }
        return corrected
    }

    /// The files built for one photo.
    private struct BuiltFiles {
        /// The files to save, RAW first.
        let files: [PhotoFile]
        /// The DNG the HEIF and JPEG copies are developed from, or `nil` for a photo that has
        /// none: the processed fallback, and an added format that isn't a DNG.
        let source: PhotoFile?
    }

    /// The developer and rendering for a styled copy, or `nil` when the copies aren't styled: no
    /// style is chosen, the app has no picture styles, or its developer can't render a copy on
    /// its own (``PerCopyPhotoDeveloping``).
    ///
    /// - Parameter settings: The save settings, with the chosen style resolved.
    /// - Returns: The developer, the styled copy's rendering and the style's name.
    func styledDevelopment(
        _ settings: SaveSettings
    ) -> (developer: any PerCopyPhotoDeveloping, rendering: CopyRendering, name: String)? {
        guard let style = settings.pictureStyle, let pictureStyleOptions,
            let perCopy = developer as? any PerCopyPhotoDeveloping
        else { return nil }
        return (
            perCopy,
            CopyRendering.styled(with: style, toneCurve: settings.toneCurveWithStyles, options: pictureStyleOptions),
            style.name
        )
    }

    /// The unmodified copies Also Save Unmodified adds beside the styled ones (plan decision
    /// PS23): one per selected HEIF or JPEG format, developed as an unstyled copy is. Empty
    /// unless the copies are styled and the setting is on.
    ///
    /// - Parameters:
    ///   - raw: The DNG the copies are developed from, or `nil` for a photo without one.
    ///   - settings: The save settings.
    ///   - plan: The metadata plan for developed files.
    ///   - timings: The timings, which get the development time.
    /// - Returns: The unmodified copies.
    /// - Throws: ``CaptureError/developmentFailed`` from the developer.
    private func unmodifiedCopies(
        of raw: PhotoFile?, settings: SaveSettings, plan: MetadataPlan, timings: inout SaveTimings
    ) async throws(CaptureError) -> [PhotoFile] {
        guard settings.alsoSaveUnmodified, let raw, styledDevelopment(settings) != nil else {
            return []
        }
        var copies: [PhotoFile] = []
        for format in [PhotoFormat.heif, .jpeg] where settings.formats.contains(format) {
            let start = now()
            copies.append(
                try await developer.develop(raw, to: format, options: settings.fileOptions, metadata: plan)
                    .inAddedFormat(raw.addedFormat))
            timings.add(now() - start, to: \.develop)
        }
        return copies
    }

    /// Signs one file.
    ///
    /// - Parameters:
    ///   - file: The file, which has passed the read-back.
    ///   - isOn: Whether the person has signing on.
    ///   - timings: The timings, which get the signer's time.
    /// - Returns: The signed file, or why there is none: signing is off, unavailable or failed.
    private func sign(_ file: PhotoFile, isOn: Bool, timings: inout SaveTimings) async -> SigningOutcome {
        guard isOn else { return .notSigned(.turnedOff) }
        guard let signer else { return .notSigned(.unavailable) }
        let start = now()
        let signpost = signposter?.begin(.sign)
        defer {
            signpost?.end()
            timings.add(now() - start, to: \.sign)
        }
        do {
            return .signed(try await signer.sign(file))
        } catch {
            return .notSigned(.failed)
        }
    }

    /// What signing one file gave.
    private enum SigningOutcome {
        /// The signed file, not yet read back.
        case signed(PhotoFile)
        /// No signed file, for this reason.
        case notSigned(SignatureStatus.UnsignedReason)
    }
}

/// Adds a small preview for file browsers to a DNG (issue #131), so Finder, Files and other
/// browsers can show a thumbnail of a RAW file.
///
/// Stability: stable since 1.2.
///
/// `NopeDevelop`'s `RAWDeveloper` makes one (`DNGPreviewWriter`): a JPEG picture made from the
/// file's own RAW data, placed in a directory of its own; the RAW image data and every other
/// byte's meaning stay as they were. ``PhotoSaver`` asks its developer for one when the developer
/// conforms, before the file is read back and signed, so the signature covers the preview. The
/// file with the preview is read back like any file (``DNGPreviewRules``, within the app's
/// ``DNGPreviewOptions``); one that fails is dropped and the DNG saved without a preview. With
/// ``DNGPreviewOptions/none`` the saver asks for none.
public protocol DNGPreviewing: Sendable {
    /// The DNG with its preview.
    ///
    /// - Parameters:
    ///   - dng: The DNG as the camera wrote it.
    ///   - jpeg: The preview's size: the app's ``DNGPreviewOptions``, which the read-back checks
    ///     the preview against.
    /// - Returns: The same file with a preview added, or `nil` when none can be made or placed
    ///   safely. Never throws: a missing preview never fails a save.
    func addingPreview(to dng: PhotoFile, jpeg: DNGPreviewOptions.JPEG) -> PhotoFile?
}
