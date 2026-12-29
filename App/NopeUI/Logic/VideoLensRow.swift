import Foundation

// Where the lens row's four controls go while the camera offers Photo and Video (decisions V27 and
// V28; docs/design/release-1.3.md, section 1, "Spacing"). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// The lens row with the Photo and Video button: Manual Controls at the leading end, the lens
/// buttons centered, then Switch Camera and the Photo and Video button at the trailing end.
enum VideoLensRow {
    /// The smallest gap between the lens buttons and their neighbors before the lens buttons leave
    /// the middle: 6 points (docs/design/release-1.3.md, section 1, "Spacing", rule 3).
    static let smallestGap: CGFloat = 6

    /// The gap between Switch Camera and the Photo and Video button on a device with one rear
    /// lens, where the row has no lens buttons: 8 points, the space between two targets
    /// (``NopeSize/targetGap``; docs/design/one-rear-lens.md).
    static let gapWithoutLenses: CGFloat = NopeSize.targetGap

    /// The smallest gap on each side of a control while Manual Controls shows its word, "Auto" or
    /// "Manual": 12 points (``NopeSpace/s``), twice ``smallestGap``, so the row doesn't look crowded.
    static let roomyGap: CGFloat = NopeSpace.s

    /// The narrowest row in which Manual Controls shows its word: the lens buttons stay centered,
    /// at least ``roomyGap`` from the word before them, and ``roomyGap`` is left on both sides of
    /// Switch Camera after them. A narrower row shows the letter, "A" or "M". The lens buttons
    /// are in the same place either way.
    ///
    /// On a device with one rear lens (a lens width of 0) only the space between the word and
    /// Switch Camera counts, as ``origins(manual:lenses:flip:mode:width:)`` places them.
    ///
    /// - Parameters:
    ///   - manual: The width of the Manual Controls button with the wider of its two words, so one
    ///     tap never changes between the word and the letter.
    ///   - lenses: The width of the lens buttons.
    ///   - flip: The width of Switch Camera, 0 on a device without it.
    ///   - mode: The width of the Photo and Video button.
    /// - Returns: The width, in points.
    static func widthForWord(manual: CGFloat, lenses: CGFloat, flip: CGFloat, mode: CGFloat) -> CGFloat {
        guard lenses > 0 else { return manual + roomyGap + flip + gapWithoutLenses + mode }
        let before = manual + roomyGap
        let after = flip + mode + 2 * roomyGap
        return lenses + 2 * max(before, after)
    }

    /// The leading edge of each control, in points from the row's leading edge.
    ///
    /// With no lens buttons (a width of 0, on a device with one rear lens), Switch Camera sits
    /// ``gapWithoutLenses`` before the Photo and Video button at the trailing end, when that
    /// leaves ``smallestGap`` after Manual Controls; the place of the lens buttons, which have no
    /// size, is the row's middle.
    ///
    /// The lens buttons are centered and the two gaps after them are equal. Where a gap would be
    /// under ``smallestGap``, the lens buttons move until the three gaps in the row are equal. A
    /// row too narrow for its controls has no gaps and runs past its trailing edge.
    ///
    /// - Parameters:
    ///   - manual: The width of the Manual Controls button.
    ///   - lenses: The width of the lens buttons.
    ///   - flip: The width of Switch Camera, 0 on a device without it.
    ///   - mode: The width of the Photo and Video button.
    ///   - width: The row's width.
    /// - Returns: The four leading edges, in the row's order.
    static func origins(
        manual: CGFloat, lenses: CGFloat, flip: CGFloat, mode: CGFloat, width: CGFloat
    ) -> [CGFloat] {
        let centered = (width - lenses) / 2
        let flipAtEnd = width - mode - gapWithoutLenses - flip
        if lenses == 0, flipAtEnd - manual >= smallestGap {
            return [0, centered, flipAtEnd, width - mode]
        }
        let gapAfter = (width - centered - lenses - flip - mode) / 2
        if centered - manual >= smallestGap, gapAfter >= smallestGap {
            return [0, centered, centered + lenses + gapAfter, width - mode]
        }
        let gap = max((width - manual - lenses - flip - mode) / 3, 0)
        let start = manual + gap
        return [0, start, start + lenses + gap, start + lenses + flip + 2 * gap]
    }
}
