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
    ///   - savesCopy: Whether a HEIF or JPEG copy is saved. With only the RAW, which a style never
    ///     changes, the swipe does nothing (the maintainer's decision of 2026-12-23).
    ///   - showsHint: Whether the app shows the hint when no style is turned on (its
    ///     configuration, PS19).
    /// - Returns: The style to choose, the hint, or nothing.
    static func outcome(
        of step: PictureStyleStep, library: PictureStyleLibrary, current: PictureStyleID?, savesCopy: Bool = true,
        showsHint: Bool
    ) -> PictureStyleSwipe {
        guard savesCopy else { return .none }
        guard !library.enabledStyles.isEmpty else { return showsHint ? .showHint : .none }
        return .choose(library.step(step, from: current))
    }

    /// Whether Picture Styles says that the chosen style isn't used: a style is chosen while only
    /// the RAW is saved, which a style never changes (PS2; the maintainer's decision of
    /// 2026-12-23).
    ///
    /// - Parameters:
    ///   - chosen: The chosen style, or `nil` for None.
    ///   - savesCopy: Whether a HEIF or JPEG copy is saved.
    /// - Returns: Whether to show the note.
    static func showsRAWOnlyNote(chosen: PictureStyleID?, savesCopy: Bool) -> Bool {
        chosen != nil && !savesCopy
    }
}

/// Which picture style name the format status shows (issue #362).
enum PictureStyleStatus: Equatable {
    /// No style is applied, or its name is hidden: the status shows none. The Lock Screen
    /// camera, which applies no style (PS22), says nothing about it (the maintainer's decision
    /// of 2026-12-22); Help says so instead.
    case none

    /// The style the next photo is saved with, by name.
    case style(String)

    /// The status for the camera.
    ///
    /// - Parameters:
    ///   - applied: The name of the style the next photo is saved with, or `nil`.
    ///   - showsName: Whether Show Style Name is on. Off, the name is hidden.
    /// - Returns: What the status shows.
    static func of(applied: String?, showsName: Bool) -> PictureStyleStatus {
        guard let applied, showsName else { return .none }
        return .style(applied)
    }
}
