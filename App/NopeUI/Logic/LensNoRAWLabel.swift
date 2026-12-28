import NopeCore

// Whether the lens views say "No RAW" (issue #267; docs/design/release-1.2.md, section 2.3). App
// logic under the coverage gate (App/NopeUI/Logic/).

/// Whether a lens button, the lens label, a lens row and the pinch label show the words "No RAW"
/// under a lens (issue #267).
///
/// They do for a lens that can't save Bayer RAW while Show No RAW on Lens Buttons is on. With
/// the switch off, the lens is drawn as the others are; the format status at the top of the
/// camera, and the reason VoiceOver reads as the lens's hint, still say that the photo won't be
/// RAW.
///
/// All of it is for Photo (2026-12-28, with the switch's move to All Photo Settings): "No RAW" is
/// about a lens's photos, and says nothing about a video's format (ProRes RAW included) or about
/// the photo a recording allows, whose format the recording decides. In Video no lens view shows
/// the words, and VoiceOver reads no reason.
enum LensNoRAWLabel {
    /// Whether the camera's lens views follow Show No RAW on Lens Buttons: the value the camera
    /// puts in the environment for them.
    ///
    /// - Parameters:
    ///   - setting: Whether the switch is on (`NopeSettings.showsNoRAWOnLensButtons`).
    ///   - inVideo: Whether the camera is in Video (`VideoModel.isOn`).
    /// - Returns: `true` in Photo while the switch is on; `false` in Video whatever it says.
    static func isOn(setting: Bool, inVideo: Bool) -> Bool {
        setting && !inVideo
    }

    /// Whether VoiceOver reads why a lens can't save RAW as the lens button's hint.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - inVideo: Whether the camera is in Video.
    /// - Returns: `true` for a lens without Bayer RAW in Photo, also with the switch off.
    static func hasHint(for lens: Lens, inVideo: Bool) -> Bool {
        !inVideo && !lens.supportsBayerRAW
    }

    /// Whether the views of a lens show "No RAW".
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - isOn: Whether Show No RAW on Lens Buttons is on (`NopeSettings.showsNoRAWOnLensButtons`).
    /// - Returns: `true` for a lens without Bayer RAW while the switch is on.
    static func isShown(for lens: Lens, isOn: Bool) -> Bool {
        isOn && !lens.supportsBayerRAW
    }
}
