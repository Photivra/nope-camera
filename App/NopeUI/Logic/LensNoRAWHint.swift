import NopeCore

// Whether VoiceOver says why a lens's photos aren't RAW. App logic under the coverage gate
// (App/NopeUI/Logic/).

/// Whether VoiceOver reads, as the hint of a lens button or lens row, that the lens can't save RAW.
///
/// The button itself looks as every lens's does (the maintainer's decision of 2026-12-31): the format
/// status at the top of the camera says "Processed" while the lens is in use, and the hint tells someone
/// who can't see it. `NopeSettings.showsNoRAWOnLensButtons` is for other apps of the package; the app
/// doesn't read it.
///
/// It is for Photo (2026-12-28): it is about a lens's photos, and says nothing about a video's format
/// (ProRes RAW included) or about the photo a recording allows, whose format the recording decides.
enum LensNoRAWHint {
    /// Whether the hint applies to a lens.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - inVideo: Whether the camera is in Video.
    /// - Returns: `true` for a lens without Bayer RAW in Photo.
    static func applies(to lens: Lens, inVideo: Bool) -> Bool {
        !inVideo && !lens.supportsBayerRAW
    }
}
