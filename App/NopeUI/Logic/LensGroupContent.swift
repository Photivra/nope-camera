import NopeCore

// What the lens group's place shows (issue #302; docs/design/one-rear-lens.md). App
// logic under the coverage gate (App/NopeUI/Logic/).

/// What the lens group's place shows: the lens buttons, or nothing on a device with one rear
/// lens (the maintainer's decision of 2026-12-25, which replaces the lens label of decision 172).
enum LensGroupContent: Equatable {
    /// One button per lens.
    case buttons
    /// Nothing, and no place kept: the device has one rear lens, so there is nothing to choose.
    /// The app has no digital zoom, so "1×" would say nothing, and Switch Camera is the way to the
    /// front camera and back.
    case nothing

    /// What the group shows.
    ///
    /// A group of one rear lens shows nothing, whether that lens or the front camera is in use.
    /// A group of two or more lenses shows buttons, and so does an empty group, before the
    /// lenses are known, and a group of front lenses.
    ///
    /// - Parameter lenses: The lenses the group shows (`CameraSwitch.lensGroup(lenses:selected:)`).
    /// - Returns: The buttons, or nothing.
    static func resolve(_ lenses: [Lens]) -> LensGroupContent {
        guard lenses.count == 1, let lens = lenses.first, lens.kind != .front else { return .buttons }
        return .nothing
    }
}
