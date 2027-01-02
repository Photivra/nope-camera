#if DEBUG
// Debug-only: the simulated save steps the UI tests use. Compiled only in the Debug
// configuration; Release builds always use the RAW developer, the ImageIO read-back and PhotoKit.

import Foundation
@_spi(NopeInternals) import NopeCore
import Synchronization

/// Returns the RAW's placeholder bytes as the developed file: the simulated backend's photo isn't
/// an image.
struct SimulatedDeveloper: PhotoDeveloping {
    /// Returns a file of the requested format with the RAW's bytes.
    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        PhotoFile(format: format, data: raw.data)
    }
}

/// Gives the simulated DNG its preview for file browsers, as the app's developer does for every
/// DNG (issue #131): the placeholder bytes followed by ``previewBytes``, which
/// ``SimulatedReadBack`` reports as the preview `DNGPreviewWriter` makes. `NopeDevelopTests` cover
/// the real writer.
extension SimulatedDeveloper: DNGPreviewing {
    /// The simulated preview's data: 150,000 bytes, about what a 1024-pixel JPEG takes.
    static let previewBytes = Data(repeating: 0, count: 150_000)

    /// The simulated preview's longest side: the app's (`NopeConfiguration.app.dngPreview`), or 0
    /// for an app that passes no preview.
    static let previewLongestSide = NopeConfiguration.app.dngPreview.jpeg?.longestSide ?? 0

    /// The placeholder DNG, padded to ``SimulatedRAWSize/padding`` with
    /// `-NopeSimulatedRAWMegapixels`, with the simulated preview appended.
    func addingPreview(to dng: PhotoFile, jpeg: DNGPreviewOptions.JPEG) -> PhotoFile? {
        guard dng.data == SimulatedCaptureBackend.placeholderPhotoData else { return nil }
        return PhotoFile(format: .raw, data: dng.data + SimulatedRAWSize.padding + Self.previewBytes)
    }
}

/// Lets the simulated camera offer styles with RAW alone, as the app does (issue #362). The
/// placeholder isn't a DNG, so nothing is placed in it and the file is saved without the style;
/// `NopeDevelopTests` cover the real writer.
extension SimulatedDeveloper: DNGLookWriting {
    /// Nothing: the placeholder can't take develop settings.
    func addingLook(_ look: DNGLookSettings, to dng: PhotoFile) -> PhotoFile? { nil }
}

/// A realistic size for the simulated DNG (issue #284), for store pictures of What's in This
/// Photo: off by default, so the UI tests' files stay small. The launch argument
/// `-NopeSimulatedRAWMegapixels <n>` (1 to 100) pads the placeholder DNG with zero bytes to two
/// bytes per photosite of an n-megapixel sensor, the size of an uncompressed DNG with 16-bit
/// samples. That is an approximation: a real DNG's size depends on its compression and tags.
enum SimulatedRAWSize {
    /// The launch argument: `-NopeSimulatedRAWMegapixels`.
    static let argument = "-NopeSimulatedRAWMegapixels"

    /// Bytes per photosite of an uncompressed DNG with 16-bit samples.
    static let bytesPerPhotosite = 2

    /// The padding for the launch arguments of this run: empty without the argument.
    static let padding = Data(count: byteCount(arguments: ProcessInfo.processInfo.arguments))

    /// The padding's size for launch arguments.
    ///
    /// - Parameter arguments: The launch arguments.
    /// - Returns: Two bytes per photosite of the megapixels the argument names, or 0 without
    ///   the argument or with a value that isn't a whole number from 1 to 100.
    static func byteCount(arguments: [String]) -> Int {
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count,
            let megapixels = Int(arguments[index + 1]), (1...100).contains(megapixels)
        else { return 0 }
        return megapixels * 1_000_000 * bytesPerPhotosite
    }
}

/// Makes the simulated copy without optional details (issue #132): the placeholder bytes followed
/// by ``copyMarker``, which ``SimulatedReadBack`` reports with only the tags a file needs. The
/// launch argument `-NopeSimulatedShare <condition>` simulates the conditions the share's UI tests
/// need (``SimulatedShare``). `NopeDevelopTests` and `NopeSigningTests` cover the real writer.
extension SimulatedDeveloper: DetailFreeCopying {
    /// The bytes appended to a simulated copy.
    static let copyMarker = Data(" copy".utf8)

    /// The bytes appended to a simulated copy that fails the read-back.
    static let leakingCopyMarker = Data(" leaking copy".utf8)

    /// The bytes appended to a simulated copy that holds an entry the app doesn't recognize.
    static let unrecognizedCopyMarker = Data(" copy with an unrecognized entry".utf8)

    /// The copy, after the simulated condition's delay, or `nil` when the condition is
    /// ``SimulatedShare/fails``.
    func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        let condition = SimulatedShare.condition
        if condition == .slow { Thread.sleep(forTimeInterval: SimulatedShare.slowSeconds) }
        switch condition {
        case .fails: return nil
        case .readBackFails: return PhotoFile(format: file.format, data: file.data + Self.leakingCopyMarker)
        case .unrecognizedEntry: return PhotoFile(format: file.format, data: file.data + Self.unrecognizedCopyMarker)
        case .slow, nil: return PhotoFile(format: file.format, data: file.data + Self.copyMarker)
        }
    }

    /// The simulated check of a copy's image data: the copy is the saved bytes with a marker.
    /// The files aren't images, so `CopyImageData` can't walk them.
    ///
    /// - Parameters:
    ///   - saved: The saved file.
    ///   - copy: The copy.
    /// - Returns: Whether the copy begins with the saved file's bytes.
    @Sendable static func copyImageDataMatches(saved: PhotoFile, copy: PhotoFile) -> Bool {
        copy.data.starts(with: saved.data)
    }
}

/// The share conditions the UI tests simulate: `-NopeSimulatedShare slow`, `fails`,
/// `readBackFails` or `unrecognizedEntry`.
enum SimulatedShare: String {
    /// The copy takes ``slowSeconds``, so "Making the copy…" stays on screen.
    case slow
    /// The copy can't be made (string 239).
    case fails
    /// The copy fails the read-back (string 34).
    case readBackFails
    /// The copy holds an entry the app doesn't recognize (``SimulatedReadBack/futureSystemTag``).
    case unrecognizedEntry

    /// The launch argument: `-NopeSimulatedShare`.
    static let argument = "-NopeSimulatedShare"

    /// How long a slow copy takes: long enough for a UI test to see and audit the state.
    static let slowSeconds: TimeInterval = 6

    /// The condition in the launch arguments, or `nil` for none.
    static var condition: SimulatedShare? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return SimulatedShare(rawValue: arguments[index + 1])
    }

    /// The launch argument `-NopeSimulatedShareName <name>`: every share's random name is that
    /// name, so a UI test can check the share step with one name, such as one the audit once
    /// reported as clipped (`ShareCopyUITests.swift`).
    static let nameArgument = "-NopeSimulatedShareName"

    /// Gives the model the name in the launch arguments, if any.
    ///
    /// - Parameter model: The camera model.
    @MainActor
    static func applyName(to model: CameraModel) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: nameArgument), index + 1 < arguments.count else { return }
        let name = arguments[index + 1]
        model.makesShareName = { name }
    }
}

/// Reports a clean file for the first-launch settings, or one with a tag the app leaves out, so the UI tests can show both the saved and the rejected states.
struct SimulatedReadBack: MetadataReading {
    /// A tag number no specification defines, standing in for a tag a future iOS adds: the app
    /// keeps it and marks it as not recognized.
    static let futureSystemTag: UInt16 = 0xC7FF

    /// `CameraSerialNumber` (DNG 1.7), a tag the app knows and leaves out: a file that holds it
    /// fails the read-back.
    static let blockedTag: UInt16 = 0xC62F

    /// Whether every file carries ``blockedTag``.
    let addsUnexpectedTag: Bool

    /// The size and depth reported for a HEIF or JPEG: 4032 × 3024 pixels, 8 bits.
    static let processedImage = ImageProperties(pixelWidth: 4032, pixelHeight: 3024, depth: 8)

    /// The fuller tag set of `-NopeSimulatedFileTags`, or `nil` for the minimal one.
    var fullTags: SimulatedFileTags? = SimulatedFileTags.fromLaunchArguments()

    /// Returns the tags a clean DNG needs (`MetadataPlan`'s required tags, with the app's generic
    /// camera model), the placeholder RAW data, and the future tag if asked for.
    func readBack(_ file: PhotoFile) throws(CaptureError) -> MetadataReadBack {
        var tags: [MetadataInventory.Tag] = []
        if file.format == .raw {
            tags = [0x828D, 0x828E, 0xC612, 0xC621].map { MetadataInventory.Tag(directory: .primary, tag: $0) }
            tags.append(MetadataInventory.Tag(directory: .primary, tag: 0xC614, text: NopeConfiguration.app.metadataText.genericCameraModel))
        }
        let previewed =
            SimulatedCaptureBackend.placeholderPhotoData + SimulatedRAWSize.padding + SimulatedDeveloper.previewBytes
        // A simulated copy without optional details (issue #132) holds only the tags a file
        // needs; a leaking one also holds the blocked tag, so it fails, and one with an entry the
        // app doesn't recognize also holds the future tag, which stays.
        for saved in [SimulatedCaptureBackend.placeholderPhotoData, previewed] {
            let isLeaking = file.data == saved + SimulatedDeveloper.leakingCopyMarker
            let isUnrecognized = file.data == saved + SimulatedDeveloper.unrecognizedCopyMarker
            if file.data == saved + SimulatedDeveloper.copyMarker || isLeaking || isUnrecognized {
                if isLeaking { tags.append(MetadataInventory.Tag(directory: .primary, tag: Self.blockedTag)) }
                if isUnrecognized { tags.append(MetadataInventory.Tag(directory: .primary, tag: Self.futureSystemTag)) }
                let hasPreview = file.format == .raw && saved == previewed
                return MetadataReadBack(
                    file: MetadataFileReader.Result(
                        inventory: MetadataInventory(
                            tags: tags + (hasPreview ? Self.previewTags : []), previews: hasPreview ? [Self.preview] : []),
                        rawImageData: file.format == .raw ? SimulatedCaptureBackend.placeholderPhotoData : nil),
                    imageIOKeys: [], image: file.format == .raw ? nil : Self.processedImage)
            }
        }
        if let fullTags {
            tags = fullTags.tags(for: file.format, replacing: tags)
        }
        let hasPreview = file.format == .raw && file.data == previewed
        if hasPreview { tags += Self.previewTags }
        // A file that isn't the placeholder was changed by a breaking signer: it fails.
        if addsUnexpectedTag || (file.data != SimulatedCaptureBackend.placeholderPhotoData && !hasPreview) {
            tags.append(MetadataInventory.Tag(directory: .primary, tag: Self.blockedTag))
        }
        return MetadataReadBack(
            file: MetadataFileReader.Result(
                inventory: MetadataInventory(tags: tags, previews: hasPreview ? [Self.preview] : []),
                rawImageData: file.format == .raw ? SimulatedCaptureBackend.placeholderPhotoData : nil),
            imageIOKeys: [],
            // A HEIF or JPEG reports a 12-megapixel size, as ImageIO does, so the Last Photo
            // viewer knows its preview is smaller than the photo.
            image: file.format == .raw ? nil : Self.processedImage)
    }
}

extension SimulatedReadBack {
    /// The preview `DNGPreviewWriter` makes, as the project's reader reports it: a 1024 × 768
    /// JPEG with the segments the system encoder writes.
    static let preview = MetadataInventory.EmbeddedPreview(
        newSubFileType: DNGPreviewRules.newSubFileType, width: SimulatedDeveloper.previewLongestSide,
        height: SimulatedDeveloper.previewLongestSide * 3 / 4, bitsPerSample: DNGPreviewRules.bitsPerSample,
        compression: DNGPreviewRules.compression, photometricInterpretation: DNGPreviewRules.photometricInterpretation,
        samplesPerPixel: DNGPreviewRules.samplesPerPixel, byteCount: SimulatedDeveloper.previewBytes.count,
        jpeg: MetadataInventory(blocks: ["jpeg:APP0:JFIF", "jpeg:DQT", "jpeg:SOF", "jpeg:DHT", "jpeg:SOS", "jpeg:EOI"]))

    /// The preview's tags: `SubIFDs` in IFD0 and the preview's own directory.
    static let previewTags: [MetadataInventory.Tag] =
        [MetadataInventory.Tag(directory: .primary, tag: 0x014A)]
        + [0x00FE, 0x0100, 0x0101, 0x0102, 0x0103, 0x0106, 0x0111, 0x0115, 0x0116, 0x0117].map {
            MetadataInventory.Tag(directory: .subImage, tag: $0)
        }
        + [
            MetadataInventory.Tag(directory: .subImage, tag: 0x011C, values: [DNGPreviewRules.planarConfiguration]),
        ]
}

/// The fuller tag set the UI tests of What's in This Photo use (`-NopeSimulatedFileTags full`,
/// or `fullNoLocation` for a location switch that had nothing to write): realistic exposure,
/// lens, camera, date, DNG structure and location values, each only where the allowlist of the
/// current settings allows it, so the read-back still passes the verifier exactly as a real file
/// would. The settings are read from the UI test settings store when the file is read back.
struct SimulatedFileTags: Sendable {
    /// The launch argument: `-NopeSimulatedFileTags`.
    static let argument = "-NopeSimulatedFileTags"

    /// The `UserDefaults` key of the save settings (`NopeSettings`' `NopeSettings.save`).
    static let saveSettingsKey = "NopeSettings.save"

    /// The launch argument that sets the save settings of a UI test launch, as the JSON
    /// `NopeSettings` stores, in Base64: `-NopeSimulatedSaveSettings`.
    static let saveSettingsArgument = "-NopeSimulatedSaveSettings"

    /// Whether the GPS tags are written when the Location switch is on.
    let writesLocation: Bool

    /// The app's version, for the `Software` text rule.
    let appVersion: String

    /// The tag set chosen by the launch arguments, or `nil` without the argument.
    static func fromLaunchArguments(appVersion: String = "") -> SimulatedFileTags? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return SimulatedFileTags(writesLocation: arguments[index + 1] != "fullNoLocation", appVersion: appVersion)
    }

    /// The candidate tags: the values a recent iPhone writes, with the simulated place
    /// (`SimulatedLocationProvider.place`, 0.5° N, 0.5° E).
    static let candidates: [MetadataInventory.Tag] = {
        typealias Tag = MetadataInventory.Tag
        let primary: [Tag] = [
            Tag(directory: .primary, tag: 0x0100, values: [4032]), Tag(directory: .primary, tag: 0x0101, values: [3024]),
            Tag(directory: .primary, tag: 0x0102, values: [12]), Tag(directory: .primary, tag: 0x0103, values: [7]),
            Tag(directory: .primary, tag: 0x010F, text: "Apple"), Tag(directory: .primary, tag: 0x0110, text: "iPhone"),
            Tag(directory: .primary, tag: 0x0131, text: "Photivra Nope Camera"),
            Tag(directory: .primary, tag: 0x0132, text: "2026:11:18 14:41:07"),
            Tag(directory: .primary, tag: 0xC61A, values: [528, 528, 528, 528]), Tag(directory: .primary, tag: 0xC61D, values: [4095]),
            Tag(directory: .primary, tag: 0xC61F, values: [0, 0]), Tag(directory: .primary, tag: 0xC620, values: [4032, 3024]),
            Tag(directory: .primary, tag: 0xC628, values: [0.48, 1, 0.62]), Tag(directory: .primary, tag: 0xC62A, values: [0]),
            Tag(directory: .primary, tag: 0xC68D, values: [0, 0, 3024, 4032]),
        ]
        let exif: [Tag] = [
            Tag(directory: .exif, tag: 0x829A, values: [1.0 / 60]), Tag(directory: .exif, tag: 0x829D, values: [1.78]),
            Tag(directory: .exif, tag: 0x8822, values: [2]), Tag(directory: .exif, tag: 0x8827, values: [100]),
            Tag(directory: .exif, tag: 0x9003, text: "2026:11:18 14:41:07"), Tag(directory: .exif, tag: 0x9203, values: [7.2]),
            Tag(directory: .exif, tag: 0x9204, values: [0]), Tag(directory: .exif, tag: 0x9205, values: [1.66]),
            Tag(directory: .exif, tag: 0x9207, values: [5]), Tag(directory: .exif, tag: 0x9209, values: [16]),
            Tag(directory: .exif, tag: 0x920A, values: [6.86]), Tag(directory: .exif, tag: 0xA002, values: [4032]),
            Tag(directory: .exif, tag: 0xA003, values: [3024]), Tag(directory: .exif, tag: 0xA402, values: [0]),
            Tag(directory: .exif, tag: 0xA403, values: [0]), Tag(directory: .exif, tag: 0xA405, values: [24]),
            Tag(directory: .exif, tag: 0xA433, text: "Apple"),
            Tag(directory: .exif, tag: 0xA434, text: "iPhone back camera 6.86mm f/1.78"),
        ]
        let gps: [Tag] = [
            Tag(directory: .gps, tag: 0x0001, text: "N"), Tag(directory: .gps, tag: 0x0002, values: [0, 30, 0]),
            Tag(directory: .gps, tag: 0x0003, text: "E"), Tag(directory: .gps, tag: 0x0004, values: [0, 30, 0]),
        ]
        return primary + exif + gps
    }()

    /// The save settings in the UI test settings store, or the defaults.
    func settings() -> SaveSettings {
        let store = UserDefaults(suiteName: SimulatedCameraLaunch.settingsSuiteName)
        return store?.data(forKey: Self.saveSettingsKey).flatMap { try? JSONDecoder().decode(SaveSettings.self, from: $0) }
            ?? SaveSettings()
    }

    /// The minimal tags plus every candidate the format's allowlist allows, with the text a
    /// text rule asks for.
    ///
    /// - Parameters:
    ///   - format: The file's format.
    ///   - minimal: The minimal tags.
    /// - Returns: The tags.
    func tags(for format: PhotoFormat, replacing minimal: [MetadataInventory.Tag]) -> [MetadataInventory.Tag] {
        let plan = MetadataPlan(
            settings: settings().metadata, appVersion: appVersion, softwareName: NopeBrand.app.softwareName,
            policy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText,
            dngPreview: NopeConfiguration.app.dngPreview)
        let allowlist = plan.allowlist(for: format, signed: false)
        var tags = minimal
        for candidate in Self.candidates {
            let id = MetadataAllowlist.TagID(candidate.directory, candidate.tag)
            guard allowlist.allows(id), !tags.contains(where: { $0.directory == candidate.directory && $0.tag == candidate.tag }),
                candidate.directory != .gps || writesLocation
            else { continue }
            if format != .raw && candidate.directory == .primary && candidate.tag >= 0xC612 { continue }
            switch allowlist.textRules[id] {
            case .exactly(let text): tags.append(.init(directory: candidate.directory, tag: candidate.tag, text: text))
            case .prefix(let prefix): tags.append(.init(directory: candidate.directory, tag: candidate.tag, text: prefix))
            case .oneOf(let texts): tags.append(.init(directory: candidate.directory, tag: candidate.tag, text: texts.first ?? ""))
            case .blankDate: tags.append(.init(directory: candidate.directory, tag: candidate.tag, text: MetadataPlan.unknownDateTime))
            case .any, nil: tags.append(candidate)
            }
        }
        return tags
    }
}

/// Stands in for the signer: returns each file unchanged, so the status shows "Saved and
/// signed."; fails, so it shows the signing-failed message; or returns a changed file that
/// fails the read-back, so the unsigned file is saved and the status says why (issue #66). The simulated backend's
/// placeholder bytes aren't an image the real signer can sign; `NopeSigningTests` cover real
/// signing.
struct SimulatedSigner: PhotoSigning {
    /// Why the simulated signer failed.
    struct Failure: Error {}

    /// Whether every file fails to sign.
    let fails: Bool

    /// Whether every signed file is changed so that it fails the read-back.
    var breaksFiles = false

    /// Returns the file, a changed copy, or throws ``Failure``.
    func sign(_ file: PhotoFile) async throws -> PhotoFile {
        if fails { throw Failure() }
        guard breaksFiles else { return file }
        return PhotoFile(
            format: file.format, data: file.data + [0], isProcessedByDevice: file.isProcessedByDevice,
            isProcessedByChoice: file.isProcessedByChoice, mayMergeFrames: file.mayMergeFrames)
    }
}

/// Makes a plain gray-blue thumbnail: the simulated backend's photo isn't an image, and
/// `NopeDevelopTests` cover the ImageIO thumbnailer.
struct SimulatedThumbnailer: PhotoThumbnailing {
    /// The thumbnail's side, in pixels.
    static let side = 8

    /// Returns the same small thumbnail for every file.
    func thumbnail(of file: PhotoFile) -> PhotoThumbnail? {
        let pixel: [UInt8] = [70, 90, 120, 255]
        return PhotoThumbnail(
            width: Self.side, height: Self.side, rgba: Data(Array(repeating: pixel, count: Self.side * Self.side).joined()))
    }
}

/// Makes the compare view's two pictures (issue #55): plain 4:3 pictures held upright, gray-blue
/// for the app's file and warm orange for the phone-processed one, so the divider is visible. The
/// simulated photos aren't images; `NopeDevelopTests` cover the ImageIO thumbnailer.
struct SimulatedComparisonRenderer: PhotoThumbnailing {
    /// The picture's width, in pixels.
    static let width = 30
    /// The picture's height, in pixels.
    static let height = 40

    /// Returns a picture in the file's color.
    func thumbnail(of file: PhotoFile) -> PhotoThumbnail? {
        let pixel: [UInt8] = file.isProcessedByDevice ? [200, 120, 60, 255] : [70, 90, 120, 255]
        return PhotoThumbnail(
            width: Self.width, height: Self.height,
            rgba: Data(Array(repeating: pixel, count: Self.width * Self.height).joined()))
    }
}

/// Makes the Last Photo viewer's previews (`SessionPhotos`): a plain 3:4 gray-blue picture, held
/// upright, whose "compressed" bytes are its pixels. The simulated photos aren't images;
/// `NopeDevelopTests` cover the ImageIO previewer.
struct SimulatedPreviewer: PhotoPreviewing {
    /// The picture's width, in pixels.
    static let width = 30
    /// The picture's height, in pixels.
    static let height = 40
    /// The picture's pixels.
    static let pixels = Data(Array(repeating: [UInt8]([70, 90, 120, 255]), count: width * height).joined())

    /// Returns the same preview for every file and size.
    func preview(of file: PhotoFile, maximumPixelSize: Int) -> PhotoPreview? {
        PhotoPreview(width: Self.width, height: Self.height, data: Self.pixels)
    }

    /// Returns the picture at its own size.
    func decode(_ preview: PhotoPreview, maximumPixelSize: Int?) -> PhotoThumbnail? {
        PhotoThumbnail(width: preview.width, height: preview.height, rgba: preview.data)
    }
}

/// Accepts or refuses every add, without touching the Simulator's photo library.
struct SimulatedPhotoLibrary: PhotoLibrary {
    /// Whether adding is allowed.
    let allowsAdding: Bool

    /// How long each add takes, in seconds, so a burst runs long enough to watch.
    var addSeconds = 0.0

    /// How many adds succeed before every later one fails with `CaptureError.saveFailed`, or
    /// `nil` for no limit: a photo that fails while the Last Photo viewer is open.
    var successfulAdds: Int?

    /// The adds so far.
    private let adds = AddCount()

    /// The launch argument that holds each add open for a number of seconds, so the UI tests
    /// can see and audit a photo that is still saving (issue #129): `-NopeSimulatedSaveSeconds 15`.
    static let saveSecondsArgument = "-NopeSimulatedSaveSeconds"

    /// The seconds of ``saveSecondsArgument``, or 0 without it.
    static var heldSaveSeconds: Double {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: saveSecondsArgument), index + 1 < arguments.count else { return 0 }
        return Double(arguments[index + 1]) ?? 0
    }

    /// Does nothing, or throws `CaptureError.photosAccessDenied`, or `saveFailed` past
    /// ``successfulAdds``. Each add takes ``addSeconds``, or ``heldSaveSeconds`` when longer; a
    /// held add fails only at its end, so the UI tests can take the next photo while a save that
    /// will fail is still running (issue #129, step 3).
    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
        let held = Self.heldSaveSeconds
        if held > addSeconds { try? await Task.sleep(for: .seconds(held)) }
        guard allowsAdding else { throw .photosAccessDenied }
        if let successfulAdds, adds.next() > successfulAdds { throw .saveFailed }
        if addSeconds > 0, held <= addSeconds { try? await Task.sleep(for: .seconds(addSeconds)) }
    }
}

/// Counts the simulated library's adds.
final class AddCount: Sendable {
    /// The count.
    private let count = Mutex(0)

    /// Adds one and returns the new count.
    func next() -> Int {
        count.withLock { value in
            value += 1
            return value
        }
    }
}
#endif
