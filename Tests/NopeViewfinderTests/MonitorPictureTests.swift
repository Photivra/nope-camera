import AVFoundation
import CoreImage
@_spi(NopeInternals) @testable import NopeCapture
import NopeCore
import SwiftUI
import Testing
import UIKit
import os

@testable import NopeViewfinder

/// A frame source for a monitor's picture that records each handler set on it.
final class FakeMonitorSource: MonitorFrameSource, @unchecked Sendable {
    /// Whether a handler was set, for each request in order.
    private let requests = OSAllocatedUnfairLock(initialState: [Bool]())
    /// The handler set last.
    private let handler = OSAllocatedUnfairLock<PreviewFrameHandler?>(initialState: nil)

    func setMonitorFrameHandler(_ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier) async {
        self.handler.withLock { $0 = handler }
        requests.withLock { $0.append(handler != nil) }
    }

    /// Whether a handler was set, for each request so far.
    var history: [Bool] { requests.withLock { $0 } }

    /// Sends a frame to the handler, if one is set.
    func send(_ frame: PreviewFrame) {
        handler.withLock { $0 }?(frame)
    }
}

/// A receiver that keeps the turn of each frame it was given.
final class TurnReceiver: TableFrameReceiving, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: [(angle: Double, mirrored: Bool)]())

    func setTable(_ table: ColorLookupTable?, input: ViewfinderTableInput) {}

    func receive(_ frame: PreviewFrame) {
        state.withLock { $0.append((frame.rotationAngle, frame.isMirrored)) }
    }

    var turns: [(angle: Double, mirrored: Bool)] { state.withLock { $0 } }
}

/// The camera's picture alone on a connected monitor: what it shows, whose request counts, and when
/// its frames flow.
@MainActor
struct MonitorPictureTests {
    /// Stands for a viewfinder or a screen in the center.
    private final class Owner {}

    @Test func aPictureIsPlainUnlessSaidOtherwise() throws {
        let plain = MonitorPicture()
        #expect(plain.table == nil && plain.input == .displayedColor)
        let table = try identityTable()
        let log = MonitorPicture(table: table, input: .recordedSignalToSRGB)
        #expect(log.table == table && log.input == .recordedSignalToSRGB)
        #expect(log != plain)
        if #available(iOS 27.0, *) { #expect(MonitorPicture.isSupported) } else { #expect(!MonitorPicture.isSupported) }
    }

    @Test func theEnvironmentCarriesThePicture() {
        var values = EnvironmentValues()
        #expect(values.cleanMonitorPicture == nil)
        values.cleanMonitorPicture = MonitorPicture(input: .recordedSignal)
        #expect(values.cleanMonitorPicture == MonitorPicture(input: .recordedSignal))
        _ = Color.black.cleanMonitorPicture(MonitorPicture())
    }

    /// The newest viewfinder that asks for a picture decides; when it leaves, the one before does.
    @Test func theNewestRequestDecidesWhatTheMonitorShows() {
        let center = MonitorPictureCenter()
        let camera = Owner()
        let meter = Owner()
        let screen = Owner()
        let source = FakeMonitorSource()
        var shown: [MonitorPicture?] = []
        #expect(center.content == nil)
        center.listen(for: ObjectIdentifier(screen)) { shown.append($0?.picture) }
        #expect(shown == [nil])

        let flat = MonitorPicture(input: .recordedSignal)
        center.set(MonitorContent(source: source, picture: MonitorPicture()), for: ObjectIdentifier(camera))
        center.set(MonitorContent(source: source, picture: flat), for: ObjectIdentifier(meter))
        #expect(center.content?.picture == flat)
        #expect(center.content?.source === source)

        // A viewfinder that changes its picture keeps its place: the newer one still decides.
        center.set(MonitorContent(source: source, picture: flat), for: ObjectIdentifier(camera))
        #expect(center.content?.picture == flat)
        center.set(nil, for: ObjectIdentifier(meter))
        #expect(center.content?.picture == flat)
        center.set(MonitorContent(source: source, picture: MonitorPicture()), for: ObjectIdentifier(camera))
        center.set(nil, for: ObjectIdentifier(camera))
        #expect(center.content == nil)
        #expect(shown == [nil, MonitorPicture(), flat, flat, flat, MonitorPicture(), nil])

        // A screen that listens again is told once per change, and not after it stops.
        center.listen(for: ObjectIdentifier(screen)) { shown.append($0?.picture) }
        center.stopListening(for: ObjectIdentifier(screen))
        center.set(MonitorContent(source: source, picture: flat), for: ObjectIdentifier(camera))
        #expect(shown.count == 8)
        #expect(MonitorPictureCenter.shared !== center)
    }

    /// The picture is drawn no larger than 1080p, in the monitor's shape.
    @Test func thePictureIsDrawnNoLargerThan1080p() {
        #expect(MonitorPictureSize.longestSide == 1920)
        #expect(MonitorPictureSize.drawableSize(for: CGSize(width: 3840, height: 2160)) == CGSize(width: 1920, height: 1080))
        #expect(MonitorPictureSize.drawableSize(for: CGSize(width: 1920, height: 1080)) == CGSize(width: 1920, height: 1080))
        #expect(MonitorPictureSize.drawableSize(for: CGSize(width: 1280, height: 720)) == CGSize(width: 1280, height: 720))
        #expect(MonitorPictureSize.drawableSize(for: CGSize(width: 2160, height: 3840)) == CGSize(width: 1080, height: 1920))
        #expect(MonitorPictureSize.drawableSize(for: .zero) == .zero)
        #expect(MonitorPictureSize.drawableSize(for: CGSize(width: 100, height: 0)) == .zero)
    }

    /// One frame at a time: a frame that comes while the one before is drawn is dropped.
    @Test func oneFrameIsDrawnAtATime() throws {
        let gate = MonitorFrameGate()
        #expect(gate.enter())
        #expect(!gate.enter())
        gate.leave()
        #expect(gate.enter())

        let receiver = TurnReceiver()
        let waiting = OSAllocatedUnfairLock(initialState: [@Sendable () -> Void]())
        let relay = MonitorFrameRelay(receiver: receiver) { work in waiting.withLock { $0.append(work) } }
        let frame = try testFrame(angle: 90, mirrored: true)
        relay.relay(frame)
        relay.relay(frame)
        #expect(waiting.withLock { $0.count } == 1)
        #expect(receiver.turns.isEmpty)
        waiting.withLock { $0.removeFirst() }()
        // Turned as a recording lies and never mirrored, whatever the viewfinder does.
        #expect(receiver.turns.count == 1)
        #expect(receiver.turns.first?.angle == 90 && receiver.turns.first?.mirrored == false)
        relay.relay(frame)
        #expect(waiting.withLock { $0.count } == 1)
    }

    /// The relay's own queue draws the frame away from the caller.
    @Test func theRelayDrawsOnItsOwnQueue() async throws {
        let receiver = TurnReceiver()
        let relay = MonitorFrameRelay(receiver: receiver)
        relay.relay(try testFrame())
        for _ in 0..<200 where receiver.turns.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
        #expect(receiver.turns.count == 1)
    }

    /// Frames flow while there is something to show and the monitor's screen has the view.
    @Test func framesFlowWhileThePictureIsOnTheMonitor() async throws {
        let receiver = FakeReceiver()
        let feed = MonitorFeed(receiver: receiver, relay: MonitorFrameRelay(receiver: receiver) { $0() })
        let source = FakeMonitorSource()
        let table = try identityTable()
        let content = MonitorContent(source: source, picture: MonitorPicture(table: table, input: .recordedSignalToSRGB))
        #expect(!feed.isActive)

        // Not on the monitor's screen yet: the picture is set, no frames are asked for.
        #expect(!feed.update(content: content, isOnScreen: false))
        #expect(receiver.tables == [table] && receiver.inputs == [.recordedSignalToSRGB])
        await feed.settled()
        #expect(source.history.isEmpty)

        #expect(feed.update(content: content, isOnScreen: true))
        // The same again changes nothing.
        #expect(feed.update(content: content, isOnScreen: true))
        await feed.settled()
        #expect(source.history == [true])
        #expect(receiver.tables.count == 1)
        source.send(try testFrame())
        #expect(receiver.frames == 1)

        // A new look for the same camera keeps the frames flowing.
        let plain = MonitorContent(source: source, picture: MonitorPicture())
        #expect(feed.update(content: plain, isOnScreen: true))
        #expect(feed.picture == MonitorPicture())
        #expect(receiver.tables == [table, nil])
        await feed.settled()
        #expect(source.history == [true])

        // Another camera's handle: the first stops, the second starts.
        let other = FakeMonitorSource()
        #expect(feed.update(content: MonitorContent(source: other, picture: MonitorPicture()), isOnScreen: true))
        await feed.settled()
        #expect(source.history == [true, false])
        #expect(other.history == [true])

        // Nothing to show stops the frames and keeps the last picture's table set.
        #expect(!feed.update(content: nil, isOnScreen: true))
        await feed.settled()
        #expect(other.history == [true, false])
        #expect(receiver.tables.count == 2)
    }

    /// With no table a frame is still drawn whole: as Core Image reads it, or, for the recorded
    /// signal, with its values as they are.
    @Test func aFrameIsDrawnWithNoTable() throws {
        let area = CGSize(width: 30, height: 20)
        for input in [ViewfinderTableInput.displayedColor, .recordedSignal, .recordedSignalToSRGB] {
            let image = TableFrameGeometry.image(for: try testFrame(), cube: nil, input: input, area: area)
            #expect(image.extent == CGRect(origin: .zero, size: area))
            let picture = TableFrameGeometry.picture(of: try testFrame().pixelBuffer, input: input)
            #expect(TableFrameGeometry.plain(picture, input: input).extent == picture.extent)
        }
    }

    /// The monitor's renderer draws frames with no table set; the viewfinder's doesn't.
    @Test func theMonitorsRendererDrawsWithoutATable() throws {
        let view = TableFrameView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        let renderer = try #require(TableFrameRenderer(layer: view.metalLayer, drawsWithoutTable: true))
        let frame = try testFrame()
        // No area yet: nothing is drawn.
        renderer.receive(frame)
        renderer.setDrawableSize(CGSize(width: 20, height: 10))
        renderer.receive(frame)
        renderer.setTable(nil, input: .recordedSignal)
        renderer.receive(try testFrame())
        renderer.setTable(try identityTable(), input: .displayedColor)
        renderer.receive(try testFrame())
    }

    /// The monitor's view follows the center while it is in a window, and lets go when it leaves.
    @Test func theMonitorsViewFollowsTheCenter() async throws {
        let center = MonitorPictureCenter()
        let view = MonitorScreenView(center: center)
        #expect(view.backgroundColor == .black)
        #expect(view.accessibilityIgnoresInvertColors)
        let picture = try #require(view.subviews.first as? TableFrameView)
        let source = FakeMonitorSource()
        let owner = Owner()
        center.set(MonitorContent(source: source, picture: MonitorPicture()), for: ObjectIdentifier(owner))

        let window = (WindowWithoutScene.self as any WindowMaking.Type).makeWindow()
        window.addSubview(view)
        #expect(!picture.isHidden)
        center.set(nil, for: ObjectIdentifier(owner))
        #expect(picture.isHidden)
        center.set(MonitorContent(source: source, picture: MonitorPicture()), for: ObjectIdentifier(owner))
        #expect(!picture.isHidden)
        view.removeFromSuperview()
        // Out of the window it no longer listens.
        center.set(nil, for: ObjectIdentifier(owner))
        #expect(!picture.isHidden)
        #expect(MonitorScreenView(coder: NSKeyedArchiver(requiringSecureCoding: true)) == nil)

        let controller = MonitorScreenController()
        #expect(controller.view is MonitorScreenView)
        #expect(controller.prefersStatusBarHidden)
    }
}

/// Makes a window for a test.
@MainActor
private protocol WindowMaking {
    /// The window.
    static func makeWindow() -> UIWindow
}

/// A window without a scene: the package's tests run in no app, so there is no window scene to make one
/// with, and the initializer that needs none is deprecated from iOS 26. Used through the protocol, whose
/// requirement isn't deprecated, because the package's build treats that warning as an error.
private enum WindowWithoutScene: WindowMaking {
    @available(iOS, deprecated: 26.0)
    static func makeWindow() -> UIWindow {
        UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
    }
}
