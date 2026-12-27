import Foundation

/// The texts the package writes into a file in an app's words rather than the camera's
/// (decision 211, question 8 (a); item A14).
///
/// Stability: stable since 1.2.
///
/// Today that is one text: the DNG's `UniqueCameraModel` when the person hides the exact camera
/// model (``MetadataItem/exactCameraModel`` off). The DNG standard requires the tag (DNG 1.7,
/// "UniqueCameraModel"), so a value that names no device stands in for the camera's.
///
/// There is no default (decision 209): an app passes its options to ``NopeConfiguration`` and to
/// ``PhotoSaver``, which gives them to every ``MetadataPlan`` it makes. The plan writes the text,
/// the allowlist's text rule asks for exactly it, and the read-back checks it, so a file still
/// carries nothing but what the plan wrote (AGENTS.md, "Fail closed").
///
/// What stays fixed whatever an app passes: the text is not empty and is printable ASCII. A DNG's
/// `UniqueCameraModel` is an ASCII value (DNG 1.7, "UniqueCameraModel": type ASCII); an empty one
/// would leave a required tag with nothing in it, and a control character such as NUL would end
/// or change the value the read-back finds (TIFF 6.0, section 2: an ASCII value ends at its NUL),
/// so every photo would fail its check. ``init(genericCameraModel:)`` refuses all three.
///
/// Privacy: the text is the app's, the same in every file it saves, so it tells nothing about the
/// device. An app should choose one that names no device.
public struct MetadataTextOptions: Equatable, Sendable {
    /// The DNG's `UniqueCameraModel` when the exact camera model is hidden: not empty, printable
    /// ASCII only.
    public let genericCameraModel: String

    /// Creates the options, or `nil` when the text can't be written.
    ///
    /// - Parameter genericCameraModel: The text written in place of the camera model when the
    ///   person hides it. Required: the package has no default.
    /// - Returns: `nil` when the text is empty or holds a character outside printable ASCII
    ///   (space to `~`, U+0020 to U+007E).
    public init?(genericCameraModel: String) {
        guard Self.isWritable(genericCameraModel) else { return nil }
        self.genericCameraModel = genericCameraModel
    }

    /// Creates the options from a text the package chose itself, without the check: only for
    /// ``CaptureRequest/unkeptPlan``, whose text is a printable ASCII literal and is never written
    /// to a file that is kept (`MetadataTextOptionsTests` checks it would pass).
    ///
    /// - Parameter unkeptText: The text.
    init(unkeptText: String) {
        genericCameraModel = unkeptText
    }

    /// The characters a text may hold: printable ASCII, space (U+0020) to `~` (U+007E).
    static let printableASCII: ClosedRange<UInt32> = 0x20...0x7E

    /// Whether a text can be a DNG's `UniqueCameraModel`: not empty, and every character printable
    /// ASCII.
    ///
    /// - Parameter text: The text.
    /// - Returns: `true` if it can be written.
    static func isWritable(_ text: String) -> Bool {
        !text.isEmpty && text.unicodeScalars.allSatisfy { printableASCII.contains($0.value) }
    }
}
