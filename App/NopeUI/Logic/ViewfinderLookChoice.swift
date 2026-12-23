import Foundation
import NopeCore

// What Settings › Video › Viewfinder Look offers, and what the camera shows of it (issue #393,
// decisions V25 and V33). App logic under the coverage gate (App/NopeUI/Logic/).

/// One choice of Viewfinder Look.
///
/// `VideoSettings.ViewfinderLook.normalContrast` isn't among them yet: the app has no table for it.
enum ViewfinderLookChoice: Hashable {
    /// The picture as recorded.
    case asRecorded
    /// The picture through one of the person's tables.
    case table(ViewfinderTableID)

    /// The choice in use, which gets the checkmark: a table only while it can be drawn, so a
    /// deleted or unreadable one shows as As Recorded, as the camera then shows the picture.
    ///
    /// - Parameters:
    ///   - settings: The video settings.
    ///   - tables: The person's tables.
    @MainActor
    init(_ settings: VideoSettings, tables: ViewfinderTables) {
        if let selected = tables.selected(in: settings), selected.table != nil {
            self = .table(selected.id)
        } else {
            self = .asRecorded
        }
    }

    /// Puts the choice into the video settings.
    ///
    /// - Parameter settings: The video settings.
    func apply(to settings: inout VideoSettings) {
        switch self {
        case .asRecorded:
            settings.viewfinderLook = .asRecorded
            settings.viewfinderTable = nil
        case .table(let id):
            settings.viewfinderLook = .ownTable
            settings.viewfinderTable = id
        }
    }
}

extension ViewfinderTables {
    /// The table the camera draws the video through now, or `nil`: the chosen one, while the
    /// camera is in Video and records Log.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - isInVideo: Whether the camera is in Video (`VideoModel.isOn`).
    ///   - plan: What the camera is configured to record (`VideoModel.plan`).
    /// - Returns: The table, or `nil`.
    public func preview(settings: NopeSettings, isInVideo: Bool, plan: VideoPlan?) -> ViewfinderTable? {
        preview(for: settings.video, recording: isInVideo ? plan?.format : nil)
    }
}
