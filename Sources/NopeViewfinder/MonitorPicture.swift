@_spi(NopeInternals) import NopeCapture
@_spi(NopeInternals) import NopeCore
import SwiftUI
import os

// The camera's picture alone on a connected monitor (a clean picture: nothing is drawn over it).
// The decisions are here, in plain types the unit tests run with a fake frame source;
// MonitorScreen.swift holds the views and the scene the system connects for the monitor.
//
// How it works. The picture is drawn from the session's live video frames, the ones the histogram
// and the viewfinder's color table mode read (`CaptureSessionPreviewSource`), into a Metal layer on
// the monitor's screen. It is not a second `AVCaptureVideoPreviewLayer`: that would add a connection
// to the running session (see ``CameraPreviewView``), and whether that ends a recording in progress
// is not documented. In Video the video data output is in the session all the time, so connecting
// or disconnecting a monitor, or turning the picture on or off, changes no session configuration
// and can't end a recording (`LiveVideoOutputRule` in NopeCapture).

/// How a connected monitor shows the camera's picture.
///
/// Stability: stable since 1.3.
///
/// Set it with ``SwiftUICore/View/cleanMonitorPicture(_:)``. The picture is the live frame alone,
/// whole, turned the way a recording lies and never mirrored, over black. Nothing an interface
/// draws over its viewfinder is on it.
public struct MonitorPicture: Equatable, Sendable {
    /// The color table the picture is drawn through, or `nil` for the frames as they are.
    public var table: ColorLookupTable?

    /// What the table reads, and with no table how the frames are shown: ``ViewfinderTableInput/displayedColor``
    /// for ordinary video, ``ViewfinderTableInput/recordedSignal`` for the recorded values as they
    /// are, which shows a Log signal flat.
    public var input: ViewfinderTableInput

    /// Creates the description of a monitor's picture.
    ///
    /// - Parameters:
    ///   - table: The color table to draw through, or `nil`. Defaults to `nil`.
    ///   - input: What the table reads. Defaults to the displayed color.
    public init(table: ColorLookupTable? = nil, input: ViewfinderTableInput = .displayedColor) {
        self.table = table
        self.input = input
    }

    /// Whether this system can show the picture: iOS and iPadOS 27 and later, where an app
    /// registers a scene for a connected display (UIKit, `UISceneAccessory`). On an earlier system
    /// ``SwiftUICore/View/cleanMonitorPicture(_:)`` does nothing, and the system mirrors the
    /// device's screen.
    public static var isSupported: Bool {
        if #available(iOS 27.0, *) { true } else { false }
    }
}

extension EnvironmentValues {
    /// The picture a connected monitor shows, or `nil` for none. Set it with
    /// ``SwiftUICore/View/cleanMonitorPicture(_:)``.
    @Entry var cleanMonitorPicture: MonitorPicture? = nil
}

extension View {
    /// Shows the camera's picture alone on a monitor connected to the device, by cable or by
    /// AirPlay, for every ``Viewfinder`` and ``CameraPreviewView`` inside this view; with `nil`, the
    /// system mirrors the device's screen, as it does by itself.
    ///
    /// The monitor shows the live frame whole, over black, turned the way a recording started now
    /// would lie and not mirrored, also for the front camera. Nothing drawn over the viewfinder is
    /// on it. The picture changes only that screen: photos and videos are not affected. It is
    /// shown while a viewfinder with this value is in the app's interface and a monitor is
    /// connected; the system decides when to connect it. It needs iOS or iPadOS 27
    /// (``MonitorPicture/isSupported``), and does nothing before.
    ///
    /// The frames are the session's live video frames, drawn on the GPU at most 60 times a second
    /// (30 in Low Power Mode or when the device is hot), and no larger than
    /// ``MonitorPictureSize/longestSide`` pixels along the longer side. In Video, connecting a
    /// monitor or changing this value never reconfigures the capture session, so it can't end a
    /// recording. In Photo the session's video output is added while the picture is shown.
    ///
    /// The app itself sends nothing anywhere: a monitor the person connects over AirPlay is served
    /// by the system, as its mirroring is.
    ///
    /// ```swift
    /// Viewfinder(source: model.previewSource, background: .black)
    ///     .cleanMonitorPicture(showsCleanPicture ? MonitorPicture() : nil)
    /// ```
    ///
    /// - Parameter picture: How the monitor shows the picture, or `nil` for none.
    /// - Returns: The view with the monitor's picture set for its viewfinders.
    public func cleanMonitorPicture(_ picture: MonitorPicture?) -> some View {
        environment(\.cleanMonitorPicture, picture)
    }
}

/// A preview handle that can send its live video frames to a monitor's picture: the capture
/// session's, or a fake in the tests.
protocol MonitorFrameSource: AnyObject, Sendable {
    /// Starts or stops sending frames to one monitor picture, beside the viewfinder's.
    ///
    /// - Parameters:
    ///   - handler: Called for each frame, or `nil` to stop.
    ///   - viewer: The identity of the picture the handler belongs to.
    func setMonitorFrameHandler(_ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier) async
}

extension CaptureSessionPreviewSource: MonitorFrameSource {}

/// What a monitor shows: whose frames, and how.
struct MonitorContent {
    /// The preview handle whose frames are shown.
    let source: any MonitorFrameSource

    /// How they are shown.
    let picture: MonitorPicture

    /// Creates the description of what a monitor shows.
    ///
    /// - Parameters:
    ///   - source: The preview handle whose frames are shown.
    ///   - picture: How they are shown.
    init(source: any MonitorFrameSource, picture: MonitorPicture) {
        self.source = source
        self.picture = picture
    }
}

/// What the app's viewfinders ask a connected monitor to show, for the monitor's screen to follow.
///
/// Several viewfinders of one camera can be in the interface at once: the camera screen's stays
/// under the Light Meter page's. Each says what it asks for; the newest that asks for a picture
/// decides, and when it leaves, the one before decides again. The monitor's screen, which the
/// system connects and disconnects by itself, reads ``content`` and is told of each change.
@MainActor
final class MonitorPictureCenter {
    /// The center of the app's one interface.
    static let shared = MonitorPictureCenter()

    /// What each viewfinder asks for, oldest first.
    private var requests: [(owner: ObjectIdentifier, content: MonitorContent)] = []

    /// The screens to tell, by identity.
    private var listeners: [(owner: ObjectIdentifier, listener: @MainActor (MonitorContent?) -> Void)] = []

    /// Creates a center with nothing to show.
    init() {}

    /// What a monitor shows now, or `nil` for nothing.
    var content: MonitorContent? {
        requests.last?.content
    }

    /// Records what one viewfinder asks for, and tells the screens.
    ///
    /// - Parameters:
    ///   - content: What to show, or `nil` when the viewfinder asks for nothing or leaves.
    ///   - owner: The viewfinder's identity.
    func set(_ content: MonitorContent?, for owner: ObjectIdentifier) {
        if let content {
            // A viewfinder that only changes its picture keeps its place.
            if let index = requests.firstIndex(where: { $0.owner == owner }) {
                requests[index].content = content
            } else {
                requests.append((owner, content))
            }
        } else {
            requests.removeAll { $0.owner == owner }
        }
        let current = self.content
        for entry in listeners { entry.listener(current) }
    }

    /// Tells a screen of each change from now on, and of what is shown now.
    ///
    /// - Parameters:
    ///   - owner: The screen's identity.
    ///   - listener: Called on the main actor with what to show.
    func listen(for owner: ObjectIdentifier, _ listener: @escaping @MainActor (MonitorContent?) -> Void) {
        listeners.removeAll { $0.owner == owner }
        listeners.append((owner, listener))
        listener(content)
    }

    /// Stops telling a screen.
    ///
    /// - Parameter owner: The screen's identity.
    func stopListening(for owner: ObjectIdentifier) {
        listeners.removeAll { $0.owner == owner }
    }
}

/// The size a monitor's picture is drawn at.
enum MonitorPictureSize {
    /// The most pixels along the picture's longer side: 1920, a 1080p picture. In Video the live
    /// frames are asked for at 1600 to 3199 pixels along the long side (`LiveVideoFrameSize` in
    /// NopeCapture; 1920 for a 4K recording), so drawing a 4K monitor's 3840 would cost four times
    /// the GPU work for no more detail, beside a recording (AGENTS.md, "Battery"). The monitor
    /// scales the picture up.
    static let longestSide: CGFloat = 1920

    /// The drawing area for a screen area, in pixels: the area itself, or the largest of its shape
    /// within ``longestSide``.
    ///
    /// - Parameter area: The screen area, in pixels.
    /// - Returns: The drawing area, in whole pixels; zero for an empty area.
    static func drawableSize(for area: CGSize) -> CGSize {
        guard area.width > 0, area.height > 0 else { return .zero }
        let scale = min(1, longestSide / max(area.width, area.height))
        return CGSize(width: (area.width * scale).rounded(), height: (area.height * scale).rounded())
    }
}

/// Lets one frame at a time through to a monitor's picture.
///
/// The monitor's picture is drawn on a queue of its own, so that drawing it never holds up the
/// video queue, which the viewfinder's color table mode and the live analysis share. A frame that
/// arrives while the one before is still being drawn is dropped, as the video output drops late
/// frames, so at most one frame is held at a time.
///
/// `Sendable`: its one value is behind a lock.
final class MonitorFrameGate: Sendable {
    /// Whether a frame is being drawn.
    private let isBusy = OSAllocatedUnfairLock(initialState: false)

    /// Creates a gate with no frame in it.
    init() {}

    /// Lets a frame in, if none is being drawn.
    ///
    /// - Returns: Whether the frame may be drawn; if so, call ``leave()`` when it is.
    func enter() -> Bool {
        isBusy.withLock { busy in
            guard !busy else { return false }
            busy = true
            return true
        }
    }

    /// Says that the frame let in has been drawn.
    func leave() {
        isBusy.withLock { $0 = false }
    }
}

/// Passes the camera's frames to what draws a monitor's picture, turned as a recording lies, one at
/// a time, on a queue of its own.
///
/// Privacy rule: a frame is for drawing on a screen only (`PreviewFrame`). The one frame being
/// drawn is held until it is drawn and then let go; nothing is stored, copied or logged.
///
/// `Sendable`: its parts are, and the queue is serial.
final class MonitorFrameRelay: Sendable {
    /// What draws the frames.
    private let receiver: any TableFrameReceiving

    /// Lets one frame through at a time.
    private let gate = MonitorFrameGate()

    /// Runs the drawing. The default is a serial queue; the tests run it in place.
    private let run: @Sendable (@escaping @Sendable () -> Void) -> Void

    /// Creates a relay.
    ///
    /// - Parameters:
    ///   - receiver: What draws the frames.
    ///   - run: Runs the drawing of one frame, away from the video queue.
    init(receiver: any TableFrameReceiving, run: @escaping @Sendable (@escaping @Sendable () -> Void) -> Void) {
        self.receiver = receiver
        self.run = run
    }

    /// Creates a relay that draws on a serial queue of its own.
    ///
    /// - Parameter receiver: What draws the frames.
    convenience init(receiver: any TableFrameReceiving) {
        let queue = DispatchQueue(label: "monitor-picture", qos: .userInteractive)
        self.init(receiver: receiver) { work in queue.async(execute: work) }
    }

    /// Takes a frame from the video queue and has it drawn, unless the one before is still being
    /// drawn.
    ///
    /// - Parameter frame: The frame, as the viewfinder gets it.
    func relay(_ frame: PreviewFrame) {
        guard gate.enter() else { return }
        let receiver = receiver
        let gate = gate
        let recorded = frame.turnedAsRecorded()
        run {
            receiver.receive(recorded)
            gate.leave()
        }
    }
}

/// Starts and stops the frames of a monitor's picture.
///
/// The picture is shown while there is something to show and the monitor's screen has the view.
/// Showing it asks the source for frames; hiding it stops them, so in Photo the video output leaves
/// the session again unless an analysis or a viewfinder needs it. The requests reach the source in
/// the order they were made.
@MainActor
final class MonitorFeed {
    /// What draws the frames.
    private let receiver: any TableFrameReceiving

    /// Passes the frames on, away from the video queue.
    private let relay: MonitorFrameRelay

    /// The source whose frames are being shown, or `nil` while none are.
    private var active: (any MonitorFrameSource)?

    /// The picture set last.
    private(set) var picture: MonitorPicture?

    /// The latest request to a source; each waits for the one before.
    private var pending: Task<Void, Never>?

    /// Whether frames are being shown.
    var isActive: Bool {
        active != nil
    }

    /// Creates the feed, showing nothing.
    ///
    /// - Parameters:
    ///   - receiver: What draws the frames.
    ///   - relay: Passes the frames on. The default draws on a serial queue of its own.
    init(receiver: any TableFrameReceiving, relay: MonitorFrameRelay? = nil) {
        self.receiver = receiver
        self.relay = relay ?? MonitorFrameRelay(receiver: receiver)
    }

    /// Follows what the monitor shows and whether its screen has the view.
    ///
    /// - Parameters:
    ///   - content: What to show, or `nil` for nothing.
    ///   - isOnScreen: Whether the monitor's screen has the view.
    /// - Returns: Whether frames are being shown afterwards.
    @discardableResult
    func update(content: MonitorContent?, isOnScreen: Bool) -> Bool {
        if let picture = content?.picture, picture != self.picture {
            self.picture = picture
            receiver.setTable(picture.table, input: picture.input)
        }
        let wanted = isOnScreen ? content?.source : nil
        guard wanted !== active else { return isActive }
        let previous = active
        active = wanted
        let relay = relay
        let viewer = ObjectIdentifier(self)
        let earlier = pending
        pending = Task {
            await earlier?.value
            // The earlier source stops before the new one starts.
            await previous?.setMonitorFrameHandler(nil, for: viewer)
            await wanted?.setMonitorFrameHandler({ @Sendable frame in relay.relay(frame) }, for: viewer)
        }
        return isActive
    }

    /// Waits until every request so far has reached its source.
    func settled() async {
        await pending?.value
    }
}
