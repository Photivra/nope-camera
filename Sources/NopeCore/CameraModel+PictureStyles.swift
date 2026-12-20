import Foundation

extension CameraModel {
    /// The chosen picture style when it is in the library and enabled, or `nil`: None, or a
    /// choice whose style was deleted or disabled, which saves no style (plan section 4.6).
    ///
    /// - Parameters:
    ///   - id: The chosen style's identifier, or `nil`.
    ///   - library: The person's styles.
    /// - Returns: The style to apply, or `nil`.
    static func pictureStyle(_ id: PictureStyleID?, in library: PictureStyleLibrary) -> PictureStyle? {
        guard let id, let style = library.style(id), style.isEnabled else { return nil }
        return style
    }

    /// Sets ``SaveSettings/pictureStyle`` from the chosen style and the library, so the next photo
    /// is saved with that style's table. Assigning only on a change keeps observers quiet.
    func resolvePictureStyle() {
        let style = Self.pictureStyle(saveSettings.chosenPictureStyle, in: pictureStyles)
        if saveSettings.pictureStyle != style { saveSettings.pictureStyle = style }
    }
}
