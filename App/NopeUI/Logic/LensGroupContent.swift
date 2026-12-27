import NopeCore

// What the lens group's place shows (issue #302; docs/design/release-1.2.md, section 3.1). App
// logic under the coverage gate (App/NopeUI/Logic/).

/// What the lens group's place shows: the lens buttons, or the lens label for a device's only
/// rear lens while it is in use (issue #302, decision 172).
enum LensGroupContent: Equatable {
    /// One button per lens.
    case buttons
    /// The lens label of this lens, not a button: there is nothing to choose.
    case label(Lens)

    /// What the group shows.
    ///
    /// The label is shown for a group of one lens while that lens is in use. A group of two or
    /// more, an empty group, or one lens that is not in use (the front camera is, so a tap on the
    /// rear lens returns to it) shows buttons.
    ///
    /// - Parameters:
    ///   - lenses: The lenses the group shows (`CameraSwitch.lensGroup(lenses:selected:)`).
    ///   - selectedID: The identifier of the lens the group shows selected.
    /// - Returns: The buttons, or the label.
    static func resolve(_ lenses: [Lens], selectedID: Lens.ID?) -> LensGroupContent {
        guard lenses.count == 1, let lens = lenses.first, lens.id == selectedID else { return .buttons }
        return .label(lens)
    }
}
