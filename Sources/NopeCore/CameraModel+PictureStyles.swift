import Foundation

extension CameraModel {
    /// Whether a saved RAW holds the chosen picture style as develop settings: the person's
    /// setting is on (``SaveSettings/storesPictureStyleInRAW``) and the saver can write them
    /// (``PhotoSaver/canStoreStyleInRAW``); `false` for a model that can't save.
    ///
    /// Stability: stable since 1.2.
    ///
    /// When it is `true`, a style applies with RAW as the only format too, so an interface offers
    /// the styles then. When it is `false`, a style changes only the HEIF and JPEG copies, and with
    /// neither saved none applies.
    public var savesStyleInRAW: Bool { saveSettings.storesPictureStyleInRAW && saver?.canStoreStyleInRAW == true }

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
    /// is saved with that style's table. While a style has no effect on any saved file (only the
    /// RAW is saved, and ``savesStyleInRAW`` is `false`), no style applies, so neither the
    /// viewfinder nor the format status shows one; the choice is kept and applies again once a
    /// HEIF or JPEG copy is saved or the setting is on. Assigning only on a change keeps observers quiet.
    func resolvePictureStyle() {
        let applies = savesStyleInRAW || saveSettings.formats.contains(where: \.isDevelopedFromRAW)
        let style = applies ? Self.pictureStyle(saveSettings.chosenPictureStyle, in: pictureStyles) : nil
        if saveSettings.pictureStyle != style { saveSettings.pictureStyle = style }
        let hasStyle = Self.pictureStyle(saveSettings.chosenPictureStyle, in: pictureStyles) != nil
        if video.hasChosenPictureStyle != hasStyle { video.hasChosenPictureStyle = hasStyle }
        followVideoLook()
    }
}
