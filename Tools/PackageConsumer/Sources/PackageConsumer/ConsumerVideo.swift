import Foundation
import NopeCapture
import NopeCore
import NopeDevelop
import NopeSigning

/// Video, external drives and LUT import wired with plain imports only: what an app passes to
/// record videos, to save photos and videos to a drive the person picked, and to import `.cube`
/// files (docs/BUILDING-YOUR-OWN-CAMERA.md).
@MainActor
enum ConsumerVideo {
    /// The video formats the app offers and prefers.
    static let options = VideoOptions(
        offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.standard], hevcDataRate: .high,
        clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G"))

    /// What a recording may say about itself: the documented allowlist, with a timecode that
    /// counts from zero while the date is not kept.
    static let metadata = MovieMetadataOptions(
        policy: .documented, softwareName: ConsumerConfiguration.brand.softwareName, appVersion: "1.0",
        timecodeWithoutDate: .fromZero)

    /// The device's external drives.
    static func makeStorage() -> any ExternalStorage {
        SystemExternalStorage(brand: ConsumerConfiguration.brand)
    }

    /// The camera backend, with a renderer for a video recorded with a LUT.
    static func makeBackend() -> AVFoundationCaptureBackend {
        AVFoundationCaptureBackend(
            brand: ConsumerConfiguration.brand, capture: ConsumerConfiguration.configuration.capture
        ) { look in
            let renderer = MovieLookRenderer(look: look)
            return { try renderer.render($0, into: $1) }
        }
    }

    /// The camera model with video on: photos and videos go to the drive the person picked, or
    /// to Photos, and each recording is checked, signed with a new key and given its pictures.
    static func makeModel() -> CameraModel {
        let brand = ConsumerConfiguration.brand
        let configuration = ConsumerConfiguration.configuration
        let storage = makeStorage()
        let model = CameraModel(
            driveOptions: ConsumerConfiguration.drive, timingOptions: ConsumerConfiguration.timing,
            backend: makeBackend(), saver: ConsumerPipeline.makeSaver().savingToDrives(of: storage))
        model.video.options = options
        model.video.metadataOptions = metadata
        model.video.pictureStyleOptions = PictureStyleRenderingOptions(tableSpace: .sRGB)
        model.video.storage = storage
        model.video.saver = RecordingSaver(
            library: PhotoKitMovieLibrary(brand: brand), rewriter: SystemMovieRewriter(brand: brand),
            signer: ContentCredentialsSigner(
                keyProvider: platformKeyProvider(), generator: ClaimGenerator(name: brand.signerName, version: "1.0"),
                certificateName: brand.certificateName),
            storage: storage,
            pictures: MoviePictures(
                reader: SystemMovieFrameReader(),
                previewer: ImageIOPreviewer(
                    maximumPixelSize: configuration.viewer.previewMaximumPixelSize,
                    quality: configuration.viewer.previewQuality),
                limits: configuration.viewer),
            freeBytes: SystemFreeSpace.bytes(at:))
        return model
    }

    /// Changes to Video, looks for drives and starts a recording; a second call stops it.
    static func record(with model: CameraModel) async {
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.findDrives))
        await model.send(.video(.startRecording))
        await model.send(.video(.stopRecording))
    }

    /// Imports `.cube` files the person picked as LUTs and gives the camera the new list.
    ///
    /// - Parameters:
    ///   - names: The picked files' names.
    ///   - read: Reads at most a number of bytes of the file at a place in `names`.
    ///   - styles: The app's LUTs.
    ///   - model: The camera model.
    /// - Returns: What happened to each file.
    static func importLUTs(
        named names: [String], read: @escaping @Sendable (_ index: Int, _ limit: Int) -> Data, into styles: PictureStyles,
        model: CameraModel
    ) async -> PictureStyleImportResult {
        let result = await styles.importFiles(named: names) { index, limit in
            PictureStyleFile(fileName: names[index], data: read(index, limit))
        }
        model.pictureStyles = styles.library
        return result
    }

    /// The tables for previewing Log video, kept apart from the LUTs.
    static func makeViewfinderTables(folder: URL) -> ViewfinderTables {
        ViewfinderTables(store: PictureStyleFileStore(folder: folder), capacity: 25)
    }
}
