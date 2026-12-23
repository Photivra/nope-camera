import Foundation
import NopeCore

// What Settings › Video › Viewfinder Look offers, and what the camera shows of it (issue #393,
// decisions V25 and V33). App logic under the coverage gate (App/NopeUI/Logic/).

/// One choice of Viewfinder Look.
enum ViewfinderLookChoice: Hashable {
    /// The picture as recorded.
    case asRecorded
    /// The picture with the contrast of ordinary video, through the app's own table.
    case normalContrast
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
        if settings.viewfinderLook == .normalContrast {
            self = .normalContrast
        } else if let selected = tables.selected(in: settings), selected.table != nil {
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
        case .normalContrast:
            settings.viewfinderLook = .normalContrast
            settings.viewfinderTable = nil
        case .table(let id):
            settings.viewfinderLook = .ownTable
            settings.viewfinderTable = id
        }
    }
}

/// How the camera shows Log video now, when it isn't as recorded. Only the screen changes: the
/// recording never does (decision V9).
public enum LogPreview: Equatable, Sendable {
    /// Through the app's own table for the log format being recorded (decision V25).
    case normalContrast(VideoFormat.LogCurve)
    /// Through one of the person's tables (issue #393, decision V33).
    case table(ViewfinderTable)

    /// The preview the camera shows, or `nil` for the picture as recorded: only while the camera is
    /// in Video and records Log.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - tables: The person's tables, or `nil` where they aren't offered.
    ///   - isInVideo: Whether the camera is in Video (`VideoModel.isOn`).
    ///   - plan: What the camera is configured to record (`VideoModel.plan`).
    @MainActor
    public init?(settings: NopeSettings, tables: ViewfinderTables?, isInVideo: Bool, plan: VideoPlan?) {
        guard isInVideo, let format = plan?.format, let curve = format.logCurve else { return nil }
        if settings.video.viewfinderLook == .normalContrast {
            self = .normalContrast(curve)
        } else if let table = tables?.preview(for: settings.video, recording: format) {
            self = .table(table)
        } else {
            return nil
        }
    }
}
