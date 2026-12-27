import Foundation
import NopeCore

/// The kinds of file the app signs, each with the honest description its manifest carries.
///
/// Derived from a `PhotoFile`: its format, whether the phone's camera processed it, whether
/// the lens could have saved Bayer RAW instead (decision 211, question 9), and whether it comes
/// from a format the app added (`AddedPhotoFormat`). A file of an added format is never one of
/// the single-frame RAW kinds: the package has no code for such a format and can't say that of it.
enum SignableFile: Equatable, Hashable, Sendable, CaseIterable {
    /// Single-frame Bayer RAW, saved as DNG.
    case singleFrameRAW
    /// HEIF developed by the app from a single-frame RAW.
    case developedHEIF
    /// JPEG developed by the app from a single-frame RAW.
    case developedJPEG
    /// HEIF processed by the phone's camera, for a lens without Bayer RAW.
    case deviceProcessedHEIF
    /// JPEG processed by the phone's camera, for a lens without Bayer RAW or HEIF.
    case deviceProcessedJPEG
    /// HEIF processed by the phone's camera on a lens that can save Bayer RAW, because the app
    /// chose processed capture (`CapturePreference.processedAlways`).
    case chosenProcessedHEIF
    /// JPEG processed by the phone's camera on a lens that can save Bayer RAW, because the app
    /// chose processed capture (`CapturePreference.processedAlways`).
    case chosenProcessedJPEG
    /// The captured DNG of a format the app added.
    case addedFormatRAW
    /// The captured HEIF of a format the app added.
    case addedFormatHEIF
    /// The captured JPEG of a format the app added.
    case addedFormatJPEG
    /// HEIF developed by the package from the DNG of a format the app added.
    case developedFromAddedHEIF
    /// JPEG developed by the package from the DNG of a format the app added.
    case developedFromAddedJPEG

    /// The kind of a file on its way to Photos.
    ///
    /// - Parameter file: The file.
    init(_ file: PhotoFile) {
        guard file.addedFormat == nil else {
            // Honesty: the mark decides before anything else, so that no file of an added format
            // is described as single-frame RAW or as developed from it.
            switch (file.format, file.isProcessedByDevice) {
            case (.raw, _): self = .addedFormatRAW
            case (.heif, true): self = .addedFormatHEIF
            case (.jpeg, true): self = .addedFormatJPEG
            case (.heif, false): self = .developedFromAddedHEIF
            case (.jpeg, false): self = .developedFromAddedJPEG
            }
            return
        }
        switch (file.format, file.isProcessedByDevice, file.isProcessedByChoice) {
        case (.raw, _, _): self = .singleFrameRAW
        case (.heif, false, _): self = .developedHEIF
        case (.jpeg, false, _): self = .developedJPEG
        case (.heif, true, false): self = .deviceProcessedHEIF
        case (.jpeg, true, false): self = .deviceProcessedJPEG
        case (.heif, true, true): self = .chosenProcessedHEIF
        case (.jpeg, true, true): self = .chosenProcessedJPEG
        }
    }

    /// The file's format.
    var format: PhotoFormat {
        switch self {
        case .singleFrameRAW, .addedFormatRAW: .raw
        case .developedHEIF, .deviceProcessedHEIF, .chosenProcessedHEIF, .addedFormatHEIF, .developedFromAddedHEIF: .heif
        case .developedJPEG, .deviceProcessedJPEG, .chosenProcessedJPEG, .addedFormatJPEG, .developedFromAddedJPEG: .jpeg
        }
    }

    /// Whether the phone's camera made the file as it is: a processed photo, or the captured file
    /// of a format the app added.
    var isProcessedByDevice: Bool {
        switch self {
        case .deviceProcessedHEIF, .deviceProcessedJPEG, .chosenProcessedHEIF, .chosenProcessedJPEG, .addedFormatRAW,
            .addedFormatHEIF, .addedFormatJPEG:
            true
        case .singleFrameRAW, .developedHEIF, .developedJPEG, .developedFromAddedHEIF, .developedFromAddedJPEG: false
        }
    }

    /// Whether the file is of a format the app added, or a copy developed from one.
    var isOfAddedFormat: Bool {
        switch self {
        case .addedFormatRAW, .addedFormatHEIF, .addedFormatJPEG, .developedFromAddedHEIF, .developedFromAddedJPEG: true
        case .singleFrameRAW, .developedHEIF, .developedJPEG, .deviceProcessedHEIF, .deviceProcessedJPEG,
            .chosenProcessedHEIF, .chosenProcessedJPEG:
            false
        }
    }

    /// Whether the phone's camera processed the file on a lens that can save Bayer RAW, because
    /// the app chose processed capture.
    var isProcessedByChoice: Bool {
        self == .chosenProcessedHEIF || self == .chosenProcessedJPEG
    }

    /// The media type the C2PA library is given, which decides where the manifest is stored:
    /// DNG tag 52545 (`0xCD41`) in IFD0, a top-level HEIF `uuid` box with the C2PA UUID
    /// `D8FEC3D6-1B0E-483C-9297-5828877EC481`, or JPEG APP11 (`0xFFEB`) segments (C2PA 2.2,
    /// appendix A). `MetadataPlan.allowlist(for:signed:developSettings:)` in `NopeCore` permits exactly these.
    var mediaType: String {
        switch format {
        case .raw: "image/x-adobe-dng"
        case .heif: "image/heic"
        case .jpeg: "image/jpeg"
        }
    }
}

/// Why a file couldn't be signed. `PhotoSaver` then saves the file unsigned and the status says
/// signing failed.
///
/// Stability: stable since 1.2.
public enum PhotoSigningError: Error, Equatable, Sendable {
    /// A new key couldn't be created, for example because the Secure Enclave is unavailable.
    @_spi(NopeInternals) case keyCreationFailed

    /// The key, the certificate or the C2PA library couldn't produce a signed file, for example
    /// because the file isn't a valid DNG, HEIF or JPEG.
    @_spi(NopeInternals) case signingFailed
}
