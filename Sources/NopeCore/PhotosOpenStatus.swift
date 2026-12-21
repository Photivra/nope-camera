import Foundation
import Observation

/// Whether Photos could be opened from Open in Photos or Open Photos (issue #148;
/// `docs/design/release-1.1.md`, section 21).
///
/// Stability: stable since 1.2.
///
/// The app opens Photos through an address Apple does not document, so iOS can answer that it did
/// not open. "Did not open" is that answer and nothing else: the open call's completion with
/// `false`. The place that asked then says "Photos couldn't be opened." until one of these:
/// - Photos opens from either place (``recordOpen(_:from:)`` with `true`);
/// - the next photo is taken (``photoTaken()``);
/// - the viewer closes, for the viewer's message (``viewerClosed()``), or opens, for the camera's
///   (``viewerOpened()``);
/// - the person dismisses the camera's banner (``dismissMessage()``).
///
/// Nothing leaves on a timer (AGENTS.md, "Motion and timing"). The status holds no photo, no
/// address and no date; it is kept in memory only.
///
/// ```swift
/// let status = PhotosOpenStatus()
/// status.recordOpen(false, from: .viewer)
/// status.showsMessage(in: .viewer)  // true
/// status.viewerClosed()
/// status.showsMessage(in: .viewer)  // false
/// ```
@MainActor
@Observable
public final class PhotosOpenStatus {
    /// Where Photos was asked to open from.
    public enum Place: Equatable, Sendable {
        /// The Last Photo viewer: Open in Photos, or Photo Details over it.
        case viewer

        /// The camera: Open Photos in the Last Photo spot, Last Photo's Open in Photos action, or
        /// Photo Details over the camera.
        case camera

        /// The place a request comes from: the viewer while it is open, otherwise the camera.
        ///
        /// - Parameter isViewerOpen: Whether the Last Photo viewer is open
        ///   (`CameraModel.isViewerOpen`).
        /// - Returns: The place.
        public static func current(isViewerOpen: Bool) -> Place {
            isViewerOpen ? .viewer : .camera
        }
    }

    /// The place whose request iOS answered that Photos did not open, or `nil` when no message
    /// shows.
    public private(set) var failedPlace: Place?

    /// How many times iOS has answered that Photos did not open, so an interface can announce each
    /// answer once, also a second failure while the message already shows.
    public private(set) var failureCount = 0

    /// Creates a status with no message.
    public init() {}

    /// Records iOS's answer to a request to open Photos.
    ///
    /// - Parameters:
    ///   - didOpen: The answer: `true` when Photos opened, `false` when iOS reported it did not.
    ///   - place: Where the request came from.
    public func recordOpen(_ didOpen: Bool, from place: Place) {
        if didOpen {
            failedPlace = nil
        } else {
            failedPlace = place
            failureCount += 1
        }
    }

    /// Whether the message shows in a place.
    ///
    /// - Parameter place: The viewer or the camera.
    /// - Returns: `true` while the last answer for that place was that Photos did not open.
    public func showsMessage(in place: Place) -> Bool {
        failedPlace == place
    }

    /// Whether Photo Details shows the message as one line of its own, so a failure of its Open
    /// in Photos is seen without closing it.
    ///
    /// Photo Details is a sheet over the place that opened it, and a request from inside it is
    /// that place's request (``Place/current(isViewerOpen:)``). Only one place holds the message
    /// at a time, and the other place's message can't stay while Photo Details is open (opening
    /// the viewer takes the camera's away, closing it the viewer's), so the line shows whenever a
    /// message does, and goes by that place's rules.
    public var showsMessageInPhotoDetails: Bool {
        failedPlace != nil
    }

    /// The person dismissed the camera's banner: the message goes.
    public func dismissMessage() {
        failedPlace = nil
    }

    /// The next photo was taken: every message goes.
    public func photoTaken() {
        failedPlace = nil
    }

    /// The viewer closed: its message goes.
    public func viewerClosed() {
        if failedPlace == .viewer { failedPlace = nil }
    }

    /// The viewer opened: the camera's message goes.
    public func viewerOpened() {
        if failedPlace == .camera { failedPlace = nil }
    }
}
