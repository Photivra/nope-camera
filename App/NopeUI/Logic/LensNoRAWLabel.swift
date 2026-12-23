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
enum LensNoRAWLabel {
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
