import Foundation

/// What Switch Camera switches to, and which lenses the lens buttons show
/// (issue #68; docs/plans/notes-1.1/FL.md).
///
/// Switch Camera goes from a rear lens to the front lens last used (the default front lens,
/// ``Lens/defaultFront(in:display:)``, until the person chooses another), and from a front lens to the
/// rear lens last used (the rear wide camera until then). The lens buttons show the rear lenses,
/// or, while a front lens is in use, the front lenses offered as a choice
/// (``Lens/frontChoices(in:)``), or none when there is no choice: the lens buttons are then not
/// shown, as in the built-in Camera app (owner decision 2026-12-14).
///
/// On a device with two displays (the iPhone Duo), the front camera is the one beside the
/// display the camera is shown on (``Lens/Display``): Switch Camera goes to it, and when the camera
/// moves to the other display while a front lens is in use, the front lens follows
/// (``lensFollowing(display:lenses:selected:)``). That the outer and inner cameras face the
/// person using each display is Apple's description of them; it is not yet checked on a device
/// (docs/TESTING.md, "iPhone Duo (foldable) on a device").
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
    ///   - display: The display the camera is shown on, or `nil` when it isn't known or the
    ///     device has one display. The front lens beside it wins over the one last used.
    /// - Returns: The lens's identifier, or `nil` when the device has no front or no rear camera.
    public static func target(
        lenses: [Lens], selected: Lens?, lastRearID: Lens.ID?, lastFrontID: Lens.ID?, display: Lens.Display? = nil
    ) -> Lens.ID? {
        guard let defaultFront = Lens.defaultFront(in: lenses, display: display) else { return nil }
        let rear = lenses.filter { $0.kind != .front }
        guard let firstRear = rear.first else { return nil }
        if selected?.kind == .front {
            if let lastRearID, rear.contains(where: { $0.id == lastRearID }) { return lastRearID }
            return (rear.first { $0.kind == .wide } ?? firstRear).id
        }
        if let beside = Lens.frontBeside(display, in: lenses) { return beside.id }
        if let lastFrontID, lenses.contains(where: { $0.id == lastFrontID && $0.kind == .front }) { return lastFrontID }
        return defaultFront.id
    }

    /// The lens to change to when the camera moves to another display: the front lens beside
    /// the new display, while a front lens beside the other display is in use. `nil` to keep the
    /// lens in use: a rear lens, a front lens of a device with one display, a front lens already
    /// beside this display, or an unknown display.
    ///
    /// - Parameters:
    ///   - display: The display the camera is shown on now, or `nil`.
    ///   - lenses: The device's lenses, in display order.
    ///   - selected: The lens in use, or `nil` before the camera is ready.
    /// - Returns: The lens's identifier, or `nil`.
    public static func lensFollowing(display: Lens.Display?, lenses: [Lens], selected: Lens?) -> Lens.ID? {
        guard let selected, selected.kind == .front, selected.display != nil, selected.display != display,
            let beside = Lens.frontBeside(display, in: lenses)
        else { return nil }
        return beside.id
    }

    /// The lenses the lens buttons show: the rear lenses while a rear lens is in use (or before
    /// the camera is ready); while a front lens is in use, the front lenses offered as a choice,
    /// or none when there is no choice: the lens buttons are then not shown, as in the built-in
    /// Camera app (owner decision 2026-12-14). Pinch to change lens stays rear-only
    /// (``LensPinch``).
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses, in display order.
    ///   - selected: The lens in use, or `nil` before the camera is ready.
    /// - Returns: The lenses to show, in display order; empty when the lens buttons are not shown.
    public static func lensGroup(lenses: [Lens], selected: Lens?) -> [Lens] {
        guard let selected, selected.kind == .front else { return lenses.filter { $0.kind != .front } }
        return Lens.frontChoices(in: lenses)   // empty: no lens buttons on a single front camera
    }
}
