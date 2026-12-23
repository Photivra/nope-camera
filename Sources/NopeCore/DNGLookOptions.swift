import Foundation

/// How an app writes a picture style into its DNGs as develop settings (``DNGLookSettings``): its
/// configuration, with no package default (decision 211). An app that passes none to
/// ``PhotoSaver`` writes no style into any DNG.
///
/// Stability: stable since 1.2.
///
/// The two names go into the file, where a RAW editor shows them: they are the file's content, as
/// the generic camera model is (``MetadataTextOptions``), not interface text, so a file doesn't
/// depend on the language the app ran in.
public struct DNGLookOptions: Equatable, Sendable {
    /// The correction put in front of the style's table while the copies are developed without a
    /// tone curve, or `nil` for none. While the person's Tone Curve with Styles setting is on
    /// (``SaveSettings/toneCurveWithStyles``), the table is written alone: the curve is measured
    /// for the development without one.
    public var baseCurve: DNGLookBaseCurve?
    /// The name of the group an editor lists the look under.
    public var groupName: String
    /// The look's name when the person doesn't name the style in files
    /// (``MetadataSettings/namesPictureStyle``).
    public var genericName: String

    /// Creates the options.
    ///
    /// - Parameters:
    ///   - baseCurve: The correction in front of the style's table, or `nil` for none.
    ///   - groupName: The name of the look's group.
    ///   - genericName: The look's name when the style isn't named in files.
    public init(baseCurve: DNGLookBaseCurve?, groupName: String, genericName: String) {
        self.baseCurve = baseCurve
        self.groupName = groupName
        self.genericName = genericName
    }
}

extension DNGLookSettings {
    /// The develop settings for a photo's DNG, or `nil` when no style is chosen or the chosen
    /// style's table can't be read.
    ///
    /// Privacy rule: the style's name is used only with the person's Picture Style Name switch on
    /// (plan decision PS8); otherwise the app's generic name is.
    ///
    /// - Parameters:
    ///   - settings: The save settings, with the chosen style resolved.
    ///   - options: The app's options.
    init?(settings: SaveSettings, options: DNGLookOptions) {
        guard let style = settings.pictureStyle, let table = style.table else { return nil }
        self.init(
            table: table, name: settings.metadata.namesPictureStyle ? style.name : options.genericName,
            group: options.groupName, baseCurve: settings.toneCurveWithStyles ? nil : options.baseCurve)
        styleName = settings.metadata.namesPictureStyle ? style.name : nil
    }
}

/// Puts a picture style's develop settings into a DNG (``DNGLookSettings``).
///
/// Stability: stable since 1.2.
///
/// `NopeDevelop`'s `RAWDeveloper` does it (`DNGLookLayout`): one entry in IFD0 and the packet at
/// the end of the file; the RAW image data and every other byte's meaning stay as they were.
/// ``PhotoSaver`` asks its developer when the developer conforms and the app passes
/// ``DNGLookOptions``. The file is read back like any other, and its tag 700 must hold exactly
/// the packet; one that fails is dropped and the DNG saved without the style.
public protocol DNGLookWriting: Sendable {
    /// The DNG with a look.
    ///
    /// - Parameters:
    ///   - look: The develop settings.
    ///   - dng: The DNG as the camera wrote it.
    /// - Returns: The same file with the settings added, or `nil` when they can't be added safely.
    ///   Never throws: a missing look never fails a save.
    func addingLook(_ look: DNGLookSettings, to dng: PhotoFile) -> PhotoFile?
}
