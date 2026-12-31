import NopeCore

/// A switch of the group "When controls are hidden" (issue #447): which tools it keeps on the screen,
/// and in which mode. The Photos group's switches are on All Photo Settings and Video's on the Video
/// page, each with a value of its own.
struct CleanViewToolRow: Equatable {
    /// Whether the switch is Video's, not Photo's.
    let isVideo: Bool

    /// The tools it keeps.
    let group: CleanViewTools.Groups

    /// The switch of a row in Settings.
    ///
    /// - Parameter id: The row.
    /// - Returns: `nil` for a row that isn't one of the four.
    init?(_ id: SettingsID) {
        switch id {
        case .cleanViewScopes: (isVideo, group) = (false, .scopes)
        case .cleanViewGuides: (isVideo, group) = (false, .guides)
        case .videoCleanViewScopes: (isVideo, group) = (true, .scopes)
        case .videoCleanViewGuides: (isVideo, group) = (true, .guides)
        default: return nil
        }
    }

    /// Whether the switch is on.
    ///
    /// - Parameter tools: The person's choice.
    func isOn(in tools: CleanViewTools) -> Bool {
        (isVideo ? tools.video : tools.photo).contains(group)
    }

    /// The choice after the switch is turned on or off; the other three switches keep theirs.
    ///
    /// - Parameters:
    ///   - tools: The choice before.
    ///   - isOn: Whether the switch is on.
    /// - Returns: The choice.
    func setting(_ tools: CleanViewTools, to isOn: Bool) -> CleanViewTools {
        var groups = isVideo ? tools.video : tools.photo
        if isOn { groups.insert(group) } else { groups.remove(group) }
        return isVideo ? CleanViewTools(photo: tools.photo, video: groups) : CleanViewTools(photo: groups, video: tools.video)
    }
}
