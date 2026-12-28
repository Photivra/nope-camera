import Foundation
import NopeCore

// Normal Contrast LUT, the switch on the Video page and in Manual Tools, and when the camera shows
// Log video through it (issue #393, decision V25). App logic under the coverage gate
// (App/NopeUI/Logic/).

extension VideoSettings {
    /// Whether the camera shows Log video with the contrast of ordinary video. A table of the
    /// person's own, which only test builds of 1.3.0 up to build 26 could import, counts as on,
    /// also when a preset saved it.
    var showsNormalContrast: Bool {
        get { viewfinderLook != .asRecorded }
        set {
            viewfinderLook = newValue ? .normalContrast : .asRecorded
            viewfinderTable = nil
        }
    }
}

/// Shows Log video with normal contrast on the camera, through the app's own table for the log
/// format being recorded (decision V25). Only the screen changes: the recording never does
/// (decision V9).
public struct LogPreview: Equatable, Sendable {
    /// The log format the camera records.
    public let curve: VideoFormat.LogCurve

    /// The preview the camera shows, or `nil` for the picture as recorded: only while the camera is
    /// in Video and records Log.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - isInVideo: Whether the camera is in Video (`VideoModel.isOn`).
    ///   - plan: What the camera is configured to record (`VideoModel.plan`).
    @MainActor
    public init?(settings: NopeSettings, isInVideo: Bool, plan: VideoPlan?) {
        guard isInVideo, settings.video.showsNormalContrast, let curve = plan?.format.logCurve else { return nil }
        self.curve = curve
    }
}

/// The tables for Log video that test builds of 1.3.0 up to build 26 could import: the app has only its own
/// table since (the maintainer's decision of 2026-12-28).
public enum ImportedViewfinderTables {
    /// Deletes the tables an earlier build kept.
    ///
    /// - Parameter folder: The folder the app's data is in, Application Support.
    public static func delete(in folder: URL) {
        try? FileManager.default.removeItem(at: folder.appending(path: "Viewfinder Tables", directoryHint: .isDirectory))
    }
}
