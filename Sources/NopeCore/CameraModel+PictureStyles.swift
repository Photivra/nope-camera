import Foundation

extension CameraModel {
    /// The chosen picture style when it is in the library, enabled and its table can be read, or
    /// `nil`: None, or a choice whose style was deleted, disabled or whose stored table is
    /// damaged, which saves no style (plan section 4.6). This reads the style's table the first
    /// time (``PictureStyle/table``).
    ///
    /// - Parameters:
    ///   - id: The chosen style's identifier, or `nil`.
    ///   - library: The person's styles.
    /// - Returns: The style to apply, or `nil`.
    static func pictureStyle(_ id: PictureStyleID?, in library: PictureStyleLibrary) -> PictureStyle? {
        guard let id, let style = library.style(id), style.isEnabled, style.table != nil else { return nil }
        return style
    }

    /// Sets ``SaveSettings/pictureStyle`` from the chosen style and the library, so the next photo
    /// is saved with that style's table. While only the RAW is saved, which a style never
    /// changes, no style applies, so neither the viewfinder nor the format status shows one; the
    /// choice is kept and applies again once a HEIF or JPEG copy is saved (the maintainer's
    /// decision of 2026-12-23). Assigning only on a change keeps observers quiet.
    func resolvePictureStyle() {
        let savesCopy = saveSettings.formats.contains(where: \.isDevelopedFromRAW)
        let style = savesCopy ? Self.pictureStyle(saveSettings.chosenPictureStyle, in: pictureStyles) : nil
        if saveSettings.pictureStyle != style { saveSettings.pictureStyle = style }
    }
}
