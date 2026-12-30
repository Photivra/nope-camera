import SwiftUI

/// How strongly a mark on the live picture is drawn now, 0 to 1, from the person's Overlay
/// Opacity (issue #446; ``NopeMaterial/markStrength(passing:opacity:isSolid:)``). Full strength
/// with Reduce Transparency, Increase Contrast or in Night Mode, where the backgrounds are solid.
///
/// A mark multiplies the opacity of each of its colors by it.
@propertyWrapper
struct MarkStrength: DynamicProperty {
    /// The mark.
    private let mark: PictureMark

    /// The person's Overlay Opacity.
    @Environment(\.overlayOpacity) private var opacity

    /// Whether Reduce Transparency is on.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether Night Mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the property.
    ///
    /// - Parameter mark: The mark.
    init(_ mark: PictureMark) {
        self.mark = mark
    }

    /// The share of the mark's full strength, 0 to 1.
    var wrappedValue: Double {
        NopeMaterial.markStrength(
            passing: mark.passingStrength, opacity: opacity,
            isSolid: NopeMaterial.backing.isSolid(
                reduceTransparency: reduceTransparency || NopeMaterial.simulatesReduceTransparency,
                increaseContrast: contrast == .increased, isNightMode: isNightMode))
    }
}
