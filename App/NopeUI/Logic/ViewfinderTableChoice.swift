import NopeCore

// Which color table the live viewfinder draws through (issue #362, plan decisions PS2 and PS18).
// App logic under the coverage gate (App/NopeUI/Logic/).

/// The viewfinder's color table: Red Viewfinder's or the chosen picture style's.
public enum ViewfinderTableChoice {
    /// The table the viewfinder draws through, or `nil` for the preview as the camera sees it.
    ///
    /// With Night Mode's Red Viewfinder on, its red table wins, so the screen stays red at night;
    /// the chosen style still applies to the saved copies (PS18). Otherwise the chosen style's
    /// table previews the style (PS2). The preview is an approximation: the viewfinder shows
    /// iOS's processed preview, not the copy developed from the RAW (Help, "The viewfinder is a
    /// preview").
    ///
    /// - Parameters:
    ///   - drawsInRed: Whether the camera screen asks for the red picture.
    ///   - redTable: Red Viewfinder's table, or `nil` when the app has none.
    ///   - style: The chosen, enabled picture style, or `nil` for None.
    /// - Returns: The table, or `nil`.
    public static func table(drawsInRed: Bool, redTable: ColorLookupTable?, style: PictureStyle?) -> ColorLookupTable? {
        if drawsInRed { return redTable }
        return style?.table
    }

    /// Whether the viewfinder draws Log video through the person's own table (issue #393,
    /// decision V33): one applies, and Red Viewfinder's table, which wins, isn't on (PS18).
    ///
    /// - Parameters:
    ///   - drawsInRed: Whether the camera screen asks for the red picture.
    ///   - preview: The person's table while the camera records Log
    ///     (`ViewfinderTables.preview(for:recording:)`), or `nil`.
    /// - Returns: Whether the table is drawn, on the signal as recorded.
    public static func showsPreview(drawsInRed: Bool, preview: ViewfinderTable?) -> Bool {
        !drawsInRed && preview?.table != nil
    }
}
