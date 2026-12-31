import Foundation

/// How solid the backgrounds of everything an interface lays over the live picture are (issue
/// #446), in percent, from 10 to 100.
///
/// Stability: stable since 1.3.
///
/// The package stores the person's choice (``NopeSettings/overlayOpacity``) and draws nothing with
/// it: what counts as a background over the picture is the interface's. An app sets its own first
/// value in its factory settings (``FactorySettings/overlayOpacity``); without one the value is
/// ``solid``, at which text over the picture has the contrast its own background gives it, whatever
/// the scene. An interface whose first value is lower should check that text keeps 4.5:1 over a white
/// and over a black scene (WCAG 2.2, 1.4.3).
///
/// ```swift
/// settings.setOverlayOpacity(OverlayOpacity(percent: 60))
/// panelColor.opacity(settings.overlayOpacity.fraction)  // 0.6
/// ```
public struct OverlayOpacity: Equatable, Hashable, Sendable {
    /// The percentages a person can choose: 10 to 100 (the maintainer's decision of 2026-12-30).
    public static let percentRange: ClosedRange<Int> = 10...100

    /// Backgrounds the picture doesn't show through: 100%, the value where an app sets none.
    public static let solid = OverlayOpacity(percent: 100)

    /// The opacity in percent, within ``percentRange``.
    public let percent: Int

    /// Creates an opacity, moved inside ``percentRange`` when it lies outside it, as a value stored by
    /// another version could.
    ///
    /// - Parameter percent: The opacity in percent.
    public init(percent: Int) {
        self.percent = min(max(percent, Self.percentRange.lowerBound), Self.percentRange.upperBound)
    }

    /// The opacity as a fraction, 0.1 to 1, as drawing code takes it.
    public var fraction: Double { Double(percent) / 100 }
}
