import NopeCore

/// Which settings the Camera Control page lists on this device (docs/design/camera-control.md,
/// section 2): a switch the device can't use isn't shown, as with the other settings.
enum CameraControlOffer {
    /// The settings this device's lenses can use, in the page's order.
    ///
    /// - Aperture is listed only where a lens has a variable aperture (`ApertureRange.isVariable`).
    /// - Lens is listed only where there is a choice: two or more rear lenses, or a choice of
    ///   front lenses (`Lens.frontChoices(in:)`).
    /// - Before the lenses are known, every setting is listed.
    ///
    /// - Parameter lenses: The device's lenses, or none before they are known.
    /// - Returns: The settings to list.
    static func items(on lenses: [Lens]) -> [CaptureControlItem] {
        guard !lenses.isEmpty else { return CaptureControlItem.allCases }
        let hasVariableAperture = lenses.contains { $0.aperture?.isVariable ?? false }
        let rearCount = lenses.count { $0.kind != .front }
        let hasLensChoice = rearCount > 1 || !Lens.frontChoices(in: lenses).isEmpty
        return CaptureControlItem.allCases.filter { item in
            switch item {
            case .aperture: hasVariableAperture
            case .lens: hasLensChoice
            case .exposureCompensation, .iso, .shutter: true
            }
        }
    }

    /// The settings that are on and listed: a switch left on from a preset or another device
    /// isn't counted where the page doesn't show it.
    ///
    /// - Parameters:
    ///   - items: The settings that are on.
    ///   - offered: The settings the page lists (``items(on:)``).
    /// - Returns: The settings on, of those listed.
    static func shown(_ items: [CaptureControlItem], offered: [CaptureControlItem]) -> [CaptureControlItem] {
        items.filter(offered.contains)
    }
}
