import Foundation

/// One file of a photo, on its way to Photos: a DNG, or a HEIF or JPEG.
///
/// Stability: stable since 1.2.
///
/// Privacy: files live in memory only. They go from memory to Photos and are never written to
/// disk by `NopeCore` (AGENTS.md, "Photos never linger").
public struct PhotoFile: Equatable, Sendable {
    /// The file's format.
    public let format: PhotoFormat
    /// The file's bytes.
    public let data: Data
    /// Whether the phone's camera processed the file: the HEIF or JPEG of a lens without Bayer
    /// RAW. `false` for a DNG and for a HEIF or JPEG the app developed from the RAW. The signer
    /// uses it to describe the file truthfully in its Content Credentials.
    public let isProcessedByDevice: Bool
    /// Whether the phone's camera processed the file although the lens can save Bayer RAW: the
    /// processed photo an app chose (``CapturePreference/processedAlways``,
    /// ``CapturedPhoto/isProcessedByChoice``). Never `true` unless ``isProcessedByDevice`` is. The
    /// signer uses it to choose the claim's sentence, so a file from a lens that can save RAW is
    /// never described as from one that can't (decision 211, question 9).
    public let isProcessedByChoice: Bool
    /// Whether the phone's camera may have merged several frames into the file, because its
    /// capture asked for a quality prioritization of balanced or quality
    /// (``CapturedPhoto/mayMergeFrames``). Never `true` unless ``isProcessedByDevice`` is: a DNG
    /// is one checked frame, and a copy the app developed comes from that frame. The signer
    /// writes the IPTC digital source type `computationalCapture` for such a file, and
    /// `digitalCapture` for every other (decision 211, question 9).
    public let mayMergeFrames: Bool
    /// What the file's Content Credentials manifest says, set by the signer on the file it
    /// returns; `nil` for an unsigned file. The "What's in this photo" details show it.
    public let contentCredentials: ContentCredentialsSummary?
    /// The picture style applied to this copy, or `nil` for a file without one (plan decision
    /// PS9). The signer records it in the Content Credentials as a color adjustment.
    public let pictureStyle: AppliedPictureStyle?
    /// Whether this DNG holds a picture style as develop settings (``DNGLookSettings``).
    /// ``PhotoSaver`` marks the DNG (``storingPictureStyle(name:)``) only after the read-back found
    /// exactly the settings it wrote. The signer then says so in the claim, so a DNG without the
    /// settings is never described as holding them (issue #362). Always `false` for a HEIF or JPEG.
    public private(set) var storesPictureStyle = false
    /// The name of the picture style this DNG holds, when the person's LUT Name switch is
    /// on (``MetadataSettings/namesPictureStyle``, PS8); otherwise `nil`. The signer writes it in the
    /// claim as it does a copy's (``AppliedPictureStyle/name``). Never set unless
    /// ``storesPictureStyle`` is `true`.
    public private(set) var storedPictureStyleName: String?
    /// The format an app added (``AddedPhotoFormat``) that this file was captured in, or that the
    /// photo this copy was developed from was captured in; `nil` for a file of the package's own
    /// formats. ``PhotoSaver`` sets it (``inAddedFormat(_:)``). A file with it and
    /// ``isProcessedByDevice`` is the captured file itself; one without is a copy the package
    /// developed from it. The signer describes both as what they are, never as single-frame RAW
    /// or as developed from it.
    public private(set) var addedFormat: AddedPhotoFormat?

    /// Creates a file.
    ///
    /// - Parameters:
    ///   - format: The file's format.
    ///   - data: The file's bytes.
    ///   - isProcessedByDevice: Whether the phone's camera processed it (the fallback of a lens
    ///     without Bayer RAW). Defaults to `false`.
    ///   - isProcessedByChoice: Whether the camera processed it although the lens can save Bayer
    ///     RAW. Read only with `isProcessedByDevice`. Defaults to `false`, the processed photo of a
    ///     lens without Bayer RAW.
    ///   - mayMergeFrames: Whether the camera may have merged several frames into it. Read only
    ///     with `isProcessedByDevice`. Defaults to `false`, a single-frame capture.
    ///   - contentCredentials: What the file's manifest says, for a signed file. Defaults to
    ///     `nil`.
    ///   - pictureStyle: The picture style applied to the copy. Defaults to `nil`, none.
    public init(
        format: PhotoFormat, data: Data, isProcessedByDevice: Bool = false, isProcessedByChoice: Bool = false,
        mayMergeFrames: Bool = false, contentCredentials: ContentCredentialsSummary? = nil,
        pictureStyle: AppliedPictureStyle? = nil
    ) {
        self.format = format
        self.data = data
        self.isProcessedByDevice = isProcessedByDevice
        self.isProcessedByChoice = isProcessedByDevice && isProcessedByChoice
        self.mayMergeFrames = isProcessedByDevice && mayMergeFrames
        self.contentCredentials = contentCredentials
        self.pictureStyle = pictureStyle
    }

    /// The same file, marked with the picture style applied to it.
    ///
    /// - Parameter style: The applied style.
    /// - Returns: The marked file.
    public func applying(_ style: AppliedPictureStyle) -> PhotoFile {
        PhotoFile(
            format: format, data: data, isProcessedByDevice: isProcessedByDevice,
            isProcessedByChoice: isProcessedByChoice, mayMergeFrames: mayMergeFrames,
            contentCredentials: contentCredentials, pictureStyle: style
        ).inAddedFormat(addedFormat)
    }

    /// The same file, marked as captured in a format an app added, or as a copy developed from
    /// such a photo (``addedFormat``). The bytes stay as they are.
    ///
    /// - Parameter format: The added format, or `nil` for a file of the package's own formats.
    /// - Returns: The marked file.
    public func inAddedFormat(_ format: AddedPhotoFormat?) -> PhotoFile {
        var file = self
        file.addedFormat = format
        return file
    }

    /// Whether the camera may have merged several frames into the picture this file holds: its
    /// own capture (``mayMergeFrames``), or the added format it comes from
    /// (``AddedPhotoFormat/mayMergeFrames``). The signer chooses the digital source type by it.
    public var holdsMergedFrames: Bool {
        mayMergeFrames || addedFormat?.mayMergeFrames == true
    }

    /// The same file, marked as a DNG that holds a picture style as develop settings
    /// (``storesPictureStyle``). The bytes stay as they are.
    ///
    /// - Parameter name: The style's name, or `nil` when the person's switch leaves it out.
    /// - Returns: The marked DNG, or the file itself for a HEIF or JPEG, which never holds them.
    public func storingPictureStyle(name: String?) -> PhotoFile {
        guard format == .raw else { return self }
        var file = self
        file.storesPictureStyle = true
        file.storedPictureStyleName = name
        return file
    }
}

/// A picture style applied to a copy, as the file's signature records it (plan decision PS9).
public struct AppliedPictureStyle: Equatable, Sendable {
    /// The style's name, or `nil` when the person's LUT Name switch is off
    /// (``MetadataSettings/namesPictureStyle``, PS8).
    public let name: String?
    /// Whether the styled copy also got the decoder's global tone curve, because the app's
    /// Tone Curve with LUTs setting was on (``SaveSettings/toneCurveWithStyles``). The photo's
    /// details say so (``PhotoDetails/Processing/developedWithToneCurve``), so a copy with a
    /// curve is never described as having none (issue #353).
    public let hasToneCurve: Bool

    /// Creates an applied style.
    ///
    /// - Parameters:
    ///   - name: The style's name, or `nil` to leave it out.
    ///   - hasToneCurve: Whether the copy also got the global tone curve. Defaults to `false`.
    public init(name: String?, hasToneCurve: Bool = false) {
        self.name = name
        self.hasToneCurve = hasToneCurve
    }
}

/// What the read-back found in one file: the project's own reader's result, plus the property
/// keys ImageIO reports when it opens the file.
///
/// Stability: stable since 1.2.
public struct MetadataReadBack: Equatable, Sendable {
    /// Every tag, block and property, and the RAW image data of a DNG.
    public let file: MetadataFileReader.Result
    /// Every key in ImageIO's property dictionaries for the image, as ``ImageIOKey`` values.
    public let imageIOKeys: [ImageIOKey]
    /// The image's size and bit depth as ImageIO reports them, or `nil` when the reader doesn't
    /// supply them.
    public let image: ImageProperties?

    /// Creates a read-back result.
    ///
    /// - Parameters:
    ///   - file: The project reader's result.
    ///   - imageIOKeys: ImageIO's keys.
    ///   - image: ImageIO's size and bit depth, or `nil`.
    public init(file: MetadataFileReader.Result, imageIOKeys: [ImageIOKey], image: ImageProperties? = nil) {
        self.file = file
        self.imageIOKeys = imageIOKeys
        self.image = image
    }
}

/// Reads a finished file back, before it is saved (AGENTS.md, "Fail closed").
///
/// Stability: stable since 1.2.
///
/// `NopeDevelop` implements it with ``MetadataFileReader`` and ImageIO (`ImageIOReadBack`).
public protocol MetadataReading: Sendable {
    /// Reads a file back.
    ///
    /// - Parameter file: The finished file, after signing.
    /// - Returns: What the file holds.
    /// - Throws: ``CaptureError/metadataNotAllowed`` if the system can't open the file as one
    ///   image of its format, so its contents can't be confirmed.
    func readBack(_ file: PhotoFile) throws(CaptureError) -> MetadataReadBack
}

/// Develops a HEIF or JPEG from a RAW photo.
///
/// Stability: stable since 1.2.
///
/// `NopeDevelop` implements it with Core Image and the system encoders (`RAWDeveloper`).
public protocol PhotoDeveloping: Sendable {
    /// Develops a file from the RAW, with metadata built from the plan.
    ///
    /// - Parameters:
    ///   - raw: The DNG, with its metadata already built from the allowlist.
    ///   - format: ``PhotoFormat/heif`` or ``PhotoFormat/jpeg``.
    ///   - metadata: The plan the new file's metadata is built from.
    /// - Returns: The developed file, with the developer's own development (the package's
    ///   `RAWDeveloper` uses the app's `DevelopmentOptions`).
    /// - Throws: ``CaptureError/developmentFailed`` if the RAW can't be developed or encoded.
    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile

    /// Develops a file from the RAW with the person's encoding options (issue #57).
    ///
    /// ``PhotoSaver`` calls this one. The default implementation ignores `options` and calls
    /// ``develop(_:to:metadata:)``, for developers that have no options, such as test fakes.
    ///
    /// - Parameters:
    ///   - raw: The DNG, with its metadata already built from the allowlist.
    ///   - format: ``PhotoFormat/heif`` or ``PhotoFormat/jpeg``.
    ///   - options: The compression, HEIF bit depth and color space.
    ///   - metadata: The plan the new file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: ``CaptureError/developmentFailed`` if the RAW can't be developed or encoded.
    func develop(
        _ raw: PhotoFile, to format: PhotoFormat, options: DevelopedFileOptions, metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile
}

extension PhotoDeveloping {
    /// Develops a file without encoding options: calls ``develop(_:to:metadata:)``.
    ///
    /// - Parameters:
    ///   - raw: The DNG.
    ///   - format: ``PhotoFormat/heif`` or ``PhotoFormat/jpeg``.
    ///   - options: Ignored.
    ///   - metadata: The plan the new file's metadata is built from.
    /// - Returns: The developed file.
    /// - Throws: Whatever ``develop(_:to:metadata:)`` throws.
    public func develop(
        _ raw: PhotoFile, to format: PhotoFormat, options: DevelopedFileOptions, metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        try await develop(raw, to: format, metadata: metadata)
    }
}

/// The hook where Content Credentials signing plugs in: after the files are built and before
/// they are read back and saved.
///
/// Stability: stable since 1.2.
///
/// `NopeSigning` implements it with a fresh Secure Enclave key for every photo (AGENTS.md,
/// "Every photo is signed, with a fresh key per photo"). ``PhotoSaver`` calls it for each file
/// when ``MetadataSettings/signsPhotos`` is on. The signed file is then read back like any
/// other: its manifest may add only the block the allowlist names for a signed file
/// (``MetadataPlan/allowlist(for:signed:developSettings:)``), and a DNG's RAW image data must not change.
///
/// With no signer, files are saved unsigned and the status says so
/// (``SignatureStatus/unsigned(_:)`` with ``SignatureStatus/UnsignedReason/unavailable``).
public protocol PhotoSigning: Sendable {
    /// Signs one file.
    ///
    /// - Parameter file: The file to sign.
    /// - Returns: The same file with a Content Credentials manifest.
    /// - Throws: Any error; the file is then saved unsigned, and the status says signing failed.
    func sign(_ file: PhotoFile) async throws -> PhotoFile
}

/// One Photos asset to create: one file, or a RAW with its processed version as a pair.
///
/// Stability: stable since 1.2.
public struct PhotoLibraryAsset: Equatable, Sendable {
    /// The asset's main file: the DNG of a RAW pair, otherwise the only file.
    public let primary: PhotoFile
    /// The processed file paired with a RAW, or `nil`.
    public let alternate: PhotoFile?

    /// The name the app gives the asset's files, each with its own extension
    /// (`PHAssetResourceCreationOptions.originalFilename`), or `nil` to give none (issue #133;
    /// ``ExportFileName``). Every asset of one photo has the same name.
    public let name: ExportFileName?

    /// Creates an asset.
    ///
    /// - Parameters:
    ///   - primary: The main file.
    ///   - alternate: The paired processed file, or `nil`.
    ///   - name: The name of its files, or `nil`.
    public init(primary: PhotoFile, alternate: PhotoFile? = nil, name: ExportFileName? = nil) {
        self.primary = primary
        self.alternate = alternate
        self.name = name
    }

    /// Groups a photo's files into Photos assets.
    ///
    /// Every file is its own asset, in the files' order, unless `pairing` names a processed file
    /// that is there together with a RAW (issue #50): those two become one asset, with the DNG as
    /// ``primary`` and the processed file as ``alternate``, and come first. ``primary`` and ``alternate`` say which files belong together, not which one
    /// a library shows: `NopeCapture`'s `PhotoKitLibrary` gives Photos the processed file as the
    /// asset's photo and the DNG as its alternate.
    ///
    /// - Parameters:
    ///   - files: The photo's files.
    ///   - pairing: The processed copy to pair with the RAW. Defaults to
    ///     ``RAWPairing/separate``, no pairing.
    ///   - name: The name every asset's files get, or `nil` for none.
    /// - Returns: The assets to create, in one change.
    public static func assets(
        for files: [PhotoFile], pairing: RAWPairing = .separate, name: ExportFileName? = nil
    ) -> [PhotoLibraryAsset] {
        guard let raw = files.first(where: { $0.format == .raw }),
            let partner = files.first(where: { $0.format == pairing.format })
        else {
            return files.map { PhotoLibraryAsset(primary: $0, name: name) }
        }
        let others = files.filter { $0 != raw && $0 != partner }
        return [PhotoLibraryAsset(primary: raw, alternate: partner, name: name)]
            + others.map { PhotoLibraryAsset(primary: $0, name: name) }
    }
}

/// Adds photos to the library with add-only access.
///
/// Stability: stable since 1.2.
///
/// `NopeCapture` implements it with PhotoKit (`PhotoKitLibrary`). Add-only access can't read
/// the library, including the app's own photos.
public protocol PhotoLibrary: Sendable {
    /// Asks for add-only access if needed, then adds every asset in one change.
    ///
    /// Side effects: may show the system's add-only Photos prompt (the localized
    /// `NSPhotoLibraryAddUsageDescription`); adds the assets to Photos.
    ///
    /// - Parameter assets: The assets to add.
    /// - Throws: ``CaptureError/photosAccessDenied`` without access, or
    ///   ``CaptureError/saveFailed`` if Photos reports an error.
    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError)
}

