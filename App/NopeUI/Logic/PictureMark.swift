import Foundation

// How faint a mark on the picture may be (issue #446). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// A mark drawn on the live picture itself, with the strength at which it still passes.
///
/// Overlay Opacity moves each mark on a scale of its own (`NopeMaterial.markStrength`): at the
/// default of 90% a mark is at its lowest passing strength, at 100% at its full one.
enum PictureMark: CaseIterable, Sendable {
    /// The grid's lines.
    case grid
    /// The level: its bar and marks, or its ring and circle.
    case level
    /// The focus square.
    case focusSquare
    /// A frame guide, the safe area and the box for a gray card, with the shade outside a guide.
    case frameGuide
    /// Focus peaking's marked edges.
    case focusPeaking

    /// The lowest share of the mark's full strength, in hundredths, at which its line, its dark
    /// edge or both stand 3:1 from each other or from the picture over every gray (WCAG 2.2,
    /// 1.4.11), by calculation (`PictureMarkTests`). The level's is its tilted bar's, which is
    /// drawn fainter than the level one. Focus peaking has no dark edge and so no such value; it
    /// keeps its full strength at the default.
    var passingStrength: Double {
        switch self {
        case .grid: 0.74
        case .level: 0.91
        case .focusSquare: 0.64
        case .frameGuide: 0.97
        case .focusPeaking: 1
        }
    }
}
