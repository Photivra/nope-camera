import Foundation

/// A photo format an app adds to the camera, beside the package's own two (``CaptureFormat``):
/// its identifier, the kind of file it saves, the sizes it offers and whether the camera may
/// merge frames for it.
///
/// Stability: stable since 1.3.
///
/// The package has no code for any such format. The app's own code captures it
/// (`AddedPhotoCapturing` in NopeCapture) and checks its file (``AddedFileChecking``); the package
/// carries the photo through the same ``CameraModel`` and ``PhotoSaver`` as its own formats, so the
/// self-timer, bursts, Interval Shooting, the Apple Watch, Siri and Shortcuts, Last Photo, saving to
/// a drive and signing work for it. An app that adds no format is not affected by any of this.
///
/// Honesty: the package's statements about its own formats (one checked single-frame Bayer RAW,
/// metadata built from the allowlist) are not made of an added format. What an added format's file
/// holds and how the camera made it is the app's to check and to describe.
///
/// What an added format doesn't offer: the exposure bracket and the comparison shot, which use the
/// camera's own calls for the package's formats (``CameraModel/addedFormat``).
public struct AddedPhotoFormat: Hashable, Identifiable, Sendable {
    /// The most characters an identifier may have.
    public static let maximumIdentifierLength = 64

    /// The app's own identifier for the format, such as `"wide-gamut-raw"`: 1 to
    /// ``maximumIdentifierLength`` ASCII letters, digits, periods, hyphens and underscores. It
    /// names the format between the app, the camera model and the app's capture code. It is never
    /// written into a file or shown to the person by the package.
    public let id: String

    /// The kind of file a photo in this format is: ``PhotoFormat/raw`` for a DNG, which the
    /// package can develop HEIF and JPEG copies from, or ``PhotoFormat/heif`` or
    /// ``PhotoFormat/jpeg`` for a file that is saved as it is.
    public let container: PhotoFormat

    /// Whether the camera may merge several frames into a photo in this format. The signed claim
    /// of such a photo says so (`computationalCapture`); `false` claims a single frame, so pass
    /// `false` only for a format the platform documents as one frame.
    public let mayMergeFrames: Bool

    /// The photo sizes the format offers on the lens it is listed for, smallest first, or empty
    /// when the app's capture code decides the size alone.
    public let sizes: [PhotoDimensions]

    /// Creates a format.
    ///
    /// - Parameters:
    ///   - id: The app's identifier (``id``).
    ///   - container: The kind of file (``container``).
    ///   - mayMergeFrames: Whether the camera may merge several frames (``mayMergeFrames``).
    ///   - sizes: The sizes the format offers. Defaults to none.
    /// - Returns: `nil` for an identifier that is empty, too long or holds another character.
    public init?(id: String, container: PhotoFormat, mayMergeFrames: Bool, sizes: [PhotoDimensions] = []) {
        guard Self.isIdentifier(id) else { return nil }
        self.id = id
        self.container = container
        self.mayMergeFrames = mayMergeFrames
        self.sizes = sizes
    }

    /// Whether a text can be a format's identifier (``id``).
    ///
    /// - Parameter text: The text.
    /// - Returns: `true` for 1 to ``maximumIdentifierLength`` ASCII letters, digits, periods,
    ///   hyphens and underscores.
    public static func isIdentifier(_ text: String) -> Bool {
        let scalars = text.unicodeScalars
        guard !scalars.isEmpty, scalars.count <= maximumIdentifierLength else { return false }
        return scalars.allSatisfy { scalar in
            switch scalar {
            case "a"..."z", "A"..."Z", "0"..."9", ".", "-", "_": true
            default: false
            }
        }
    }

    /// The size a photo in this format is asked for: the chosen one when the format offers it,
    /// otherwise `nil`, which leaves the size to the app's capture code.
    ///
    /// - Parameter chosen: The size the app chose, or `nil`.
    /// - Returns: The size to configure.
    public func size(for chosen: PhotoDimensions?) -> PhotoDimensions? {
        chosen.flatMap { sizes.contains($0) ? $0 : nil }
    }
}

/// The app's choice of an added format (``CameraIntent/setAddedFormat(_:)``): which format, and
/// at which size.
///
/// Stability: stable since 1.3.
public struct AddedFormatChoice: Hashable, Sendable {
    /// The identifier of the format (``AddedPhotoFormat/id``).
    public let id: AddedPhotoFormat.ID

    /// The photo size, one of the format's ``AddedPhotoFormat/sizes``, or `nil` to leave the size
    /// to the app's capture code. A size the format doesn't offer is read as `nil`.
    public let size: PhotoDimensions?

    /// Creates a choice.
    ///
    /// - Parameters:
    ///   - id: The format's identifier.
    ///   - size: The photo size. Defaults to `nil`.
    public init(id: AddedPhotoFormat.ID, size: PhotoDimensions? = nil) {
        self.id = id
        self.size = size
    }
}

/// The app's check of a file in a format it added (``AddedPhotoFormat``), passed to
/// ``PhotoSaver``.
///
/// Stability: stable since 1.3.
///
/// Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): the package can't check a
/// file in a format it doesn't know against its own rules, so the app's code does, in two steps.
/// The method stays fail closed: a saver with no checker refuses every file in an added format,
/// and a file either step refuses is not saved.
///
/// 1. ``prepared(_:plan:)`` is handed the file as the app's capture code returned it, and returns
///    the file to save, with everything removed that the app's policy doesn't allow.
/// 2. ``accepts(_:signed:plan:)`` is asked about each file as it will be saved, read back with
///    the saver's own reader: once before signing and once for the signed file.
///
/// The copies the package develops from a DNG in an added format are checked by the package
/// against the app's ``MetadataPolicy``, as every copy is.
public protocol AddedFileChecking: Sendable {
    /// The file to save for a captured file, or `nil` to refuse the photo.
    ///
    /// Remove metadata through system APIs, never by editing bytes (AGENTS.md, "Prevention
    /// first").
    ///
    /// - Parameters:
    ///   - file: The captured file. Its ``PhotoFile/addedFormat`` is the format.
    ///   - plan: The metadata plan of the photo: the person's switches and the app's policy.
    /// - Returns: The file to save, in the same format, or `nil`.
    func prepared(_ file: PhotoFile, plan: MetadataPlan) -> PhotoFile?

    /// Whether a file may be saved as it was read back.
    ///
    /// - Parameters:
    ///   - readBack: The file as the saver's reader read it back.
    ///   - signed: Whether the file carries a Content Credentials manifest.
    ///   - plan: The metadata plan of the photo.
    /// - Returns: `false` to refuse the file. A refused unsigned file fails the photo; a refused
    ///   signed file is replaced by the unsigned one, which passed.
    func accepts(_ readBack: MetadataReadBack, signed: Bool, plan: MetadataPlan) -> Bool
}
