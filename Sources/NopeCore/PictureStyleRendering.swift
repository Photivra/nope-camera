import Foundation

/// How an app applies picture styles to its copies: its configuration, with no package default
/// (decision 211). The repository's app sets its values in `App/NopeUI/Configs/`.
public struct PictureStyleRenderingOptions: Equatable, Sendable {
    /// The color space a style's table is applied in (plan decision PS25). Colors outside it
    /// are clipped in the styled copy.
    public var tableSpace: ColorTableSpace

    /// Creates the options.
    ///
    /// - Parameter tableSpace: The color space a style's table is applied in.
    public init(tableSpace: ColorTableSpace) {
        self.tableSpace = tableSpace
    }
}

extension CopyRendering {
    /// The rendering of a copy with a picture style (plan decisions PS23 and PS24).
    ///
    /// The style's table is applied after the development, in `options.tableSpace`. With
    /// `toneCurve` on (the person's Tone Curve with Styles setting), the copy is developed with
    /// the decoder's own standard tone curve first (amount 1), because most looks are made for
    /// pictures with a contrast curve; off, the table goes on the no-curve development (amount
    /// 0). The RAW is never changed.
    ///
    /// - Parameters:
    ///   - style: The chosen style.
    ///   - toneCurve: Whether the person's Tone Curve with Styles setting is on.
    ///   - options: The app's style options.
    /// - Returns: The rendering for the styled copy.
    public static func styled(
        with style: PictureStyle, toneCurve: Bool, options: PictureStyleRenderingOptions
    ) -> CopyRendering {
        CopyRendering(
            toneCurveAmount: toneCurve ? 1 : 0,
            look: CopyLook(
                toneCurve: nil, colorTable: style.table, colorTableSpace: options.tableSpace, profileName: nil,
                dngLookTableSize: nil))
    }
}
