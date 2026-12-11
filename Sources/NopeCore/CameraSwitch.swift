import Foundation

/// What Switch Camera switches to, and which lenses the lens buttons show
/// (issue #68; docs/plans/notes-1.1/FL.md).
///
/// Switch Camera goes from a rear lens to the front lens last used (the default front lens,
/// ``Lens/defaultFront(in:)``, until the person chooses another), and from a front lens to the
/// rear lens last used (the rear wide camera until then). The lens buttons show the rear lenses,
/// or, while a front lens is in use on a device that offers a choice of front lens
/// (``Lens/frontChoices(in:)``), the front lenses in their place.
///
/// The interface remembers the last lens used on each side for as long as the camera screen is
/// open, as before; these rules only decide.
public enum CameraSwitch {
    /// The lens Switch Camera switches to.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses, in display order.
    ///   - selected: The lens in use, or `nil` before the camera is ready.
    ///   - lastRearID: The rear lens last used, or `nil`.
    ///   - lastFrontID: The front lens last used, or `nil`.
    /// - Returns: The lens's identifier, or `nil` when the device has no front or no rear camera.
    public static func target(lenses: [Lens], selected: Lens?, lastRearID: Lens.ID?, lastFrontID: Lens.ID?) -> Lens.ID? {
        guard let defaultFront = Lens.defaultFront(in: lenses) else { return nil }
        let rear = lenses.filter { $0.kind != .front }
        guard let firstRear = rear.first else { return nil }
        if selected?.kind == .front {
            if let lastRearID, rear.contains(where: { $0.id == lastRearID }) { return lastRearID }
            return (rear.first { $0.kind == .wide } ?? firstRear).id
        }
        if let lastFrontID, lenses.contains(where: { $0.id == lastFrontID && $0.kind == .front }) { return lastFrontID }
        return defaultFront.id
    }

    /// The lenses the lens buttons show: the front lenses while one is in use and the device
    /// offers a choice of them, otherwise the rear lenses. Pinch to change lens stays rear-only
    /// (``LensPinch``).
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses, in display order.
    ///   - selected: The lens in use, or `nil` before the camera is ready.
    /// - Returns: The lenses to show, in display order.
    public static func lensGroup(lenses: [Lens], selected: Lens?) -> [Lens] {
        let fronts = Lens.frontChoices(in: lenses)
        if selected?.kind == .front, !fronts.isEmpty { return fronts }
        return lenses.filter { $0.kind != .front }
    }
}
