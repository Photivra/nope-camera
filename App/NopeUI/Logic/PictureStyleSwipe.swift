import NopeCore

// What a horizontal swipe on the picture does with picture styles (issue #362, plan 4.4,
// decisions PS6, PS7 and PS19). App logic under the coverage gate (App/NopeUI/Logic/).

/// The outcome of a style swipe on the viewfinder.
enum PictureStyleSwipe: Equatable {
    /// Choose this style, or None (`nil`).
    case choose(PictureStyleID?)

    /// Show the hint that no style is turned on.
    case showHint

    /// Nothing happens: no style is turned on and the app shows no hint.
    case none

    /// The direction of a horizontal swipe on the picture, or `nil` for any other movement: at
    /// least `minimumDistance` points sideways, and more sideways than up or down, so it is never
    /// the clean-view swipe (`ViewfinderTouches.cleanViewSwipe(_:)`). A swipe to the left goes to
    /// the next style and one to the right to the previous, as pages turn. The viewfinder is laid
    /// out left to right in every language, so the direction doesn't flip with the language.
    ///
    /// - Parameters:
    ///   - width: The finger's sideways movement, in points, positive to the right.
    ///   - height: The finger's vertical movement, in points.
    ///   - minimumDistance: The shortest swipe, in points.
    /// - Returns: The step, or `nil`.
    static func step(width: Double, height: Double, minimumDistance: Double) -> PictureStyleStep? {
        guard abs(width) >= minimumDistance, abs(width) > abs(height) else { return nil }
        return width < 0 ? .next : .previous
    }

    /// What a swipe does.
    ///
    /// - Parameters:
    ///   - step: The swipe's direction.
    ///   - library: The person's styles.
    ///   - current: The chosen style, or `nil` for None.
    ///   - showsHint: Whether the app shows the hint when no style is turned on (its
    ///     configuration, PS19).
    /// - Returns: The style to choose, the hint, or nothing.
    static func outcome(
        of step: PictureStyleStep, library: PictureStyleLibrary, current: PictureStyleID?, showsHint: Bool
    ) -> PictureStyleSwipe {
        guard !library.enabledStyles.isEmpty else { return showsHint ? .showHint : .none }
        return .choose(library.step(step, from: current))
    }
}

/// Which picture style name the format status shows (issue #362, plan decision PS22).
enum PictureStyleStatus: Equatable {
    /// No style is in use: the status shows none.
    case none

    /// The style in use, by name.
    case style(String)

    /// The Lock Screen camera, where a style is chosen but none is applied: it can't read the
    /// style library (PS22), so the status says so.
    case notOnLockScreen

    /// The status for the camera.
    ///
    /// - Parameters:
    ///   - applied: The name of the style the next photo is saved with, or `nil`.
    ///   - chosen: The style chosen in Settings, or `nil` for None.
    ///   - hasLibrary: Whether this camera has the style library: `false` on the Lock Screen.
    ///   - showsName: Whether Show Style Name is on. Off, the applied style's name is hidden;
    ///     the Lock Screen's notice still shows, since it says that no style is applied.
    /// - Returns: What the status shows.
    static func of(applied: String?, chosen: PictureStyleID?, hasLibrary: Bool, showsName: Bool) -> PictureStyleStatus {
        if let applied { return showsName ? .style(applied) : .none }
        return chosen != nil && !hasLibrary ? .notOnLockScreen : .none
    }
}
