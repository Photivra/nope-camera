import Foundation

/// What one capture produces: single-frame Bayer RAW, the labeled processed fallback, or a format
/// the app added.
///
/// Stability: stable since 1.2.
///
/// ``CameraModel`` chooses between the package's two with ``init(for:preference:)``; interfaces
/// only display it (AGENTS.md, "One direction of flow"). The package's own RAW is never Apple
/// ProRAW: it is demosaiced and may combine frames (AGENTS.md, "The package's guarantees").
///
/// A `switch` over it in an app ends with `@unknown default`, as for every stable enumeration
/// (docs/PACKAGE.md, "Versions and breaking changes").
public enum CaptureFormat: Equatable, Sendable {
    /// Single-frame Bayer RAW, saved as DNG.
    ///
    /// - Parameter pixelFormat: The four-character code of the Bayer pixel format, such as
    ///   `bgg4`.
    case bayerRAW(pixelFormat: String)

    /// The least-processed photo the lens can give without RAW, labeled as processed.
    ///
    /// Present it with the issue #1 wording: "This device can't save unprocessed RAW; this photo
    /// has some device processing."
    case processedFallback(ProcessedFallback)

    /// A format the app added (``AddedPhotoFormat``), captured by the app's own code. The package
    /// never chooses it: the app does, with ``CameraIntent/setAddedFormat(_:)``, for a lens that
    /// lists it (``Lens/addedFormats``). New in 1.3.
    case added(AddedPhotoFormat)

    /// Chooses the format for a lens: Bayer RAW when the lens has it and the app's preference
    /// uses it, otherwise the lens's processed photo.
    ///
    /// With ``CapturePreference/processedAlways`` every lens gives its processed photo, as a lens
    /// without Bayer RAW does (decision 211, item A11).
    ///
    /// - Parameters:
    ///   - lens: The lens that will take the photo.
    ///   - preference: The app's capture preference (``CaptureOptions/preference``).
    public init(for lens: Lens, preference: CapturePreference) {
        if preference == .bayerRAWWhereAvailable, let pixelFormat = lens.bayerRAWFormat {
            self = .bayerRAW(pixelFormat: pixelFormat)
        } else {
            self = .processedFallback(lens.processedFallback)
        }
    }

    /// Whether a photo in this format, taken with a lens, is processed by the device's camera
    /// although the lens can save Bayer RAW: the processed photo an app chose with
    /// ``CapturePreference/processedAlways``. The signed claim then says the camera processed it,
    /// without saying the lens can't save RAW (decision 211, question 9).
    ///
    /// - Parameter lens: The lens that took the photo.
    /// - Returns: `true` for a processed photo from a lens with Bayer RAW.
    public func isProcessedByChoice(on lens: Lens) -> Bool {
        if case .processedFallback = self { return lens.supportsBayerRAW }
        return false
    }

    /// Whether the photo is the labeled processed fallback.
    public var isProcessedFallback: Bool {
        if case .processedFallback = self { return true }
        return false
    }

    /// The format the app added, or `nil` for one of the package's own.
    public var addedFormat: AddedPhotoFormat? {
        if case .added(let format) = self { return format }
        return nil
    }

    /// Whether the photo is single-frame Bayer RAW.
    public var isBayerRAW: Bool {
        if case .bayerRAW = self { return true }
        return false
    }
}
