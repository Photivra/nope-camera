import AVFoundation
@_spi(NopeInternals) import NopeCapture
import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeViewfinder

/// A preview source without video, as the simulated backend's.
final class StillSource: CameraPreviewSource {
    @MainActor func devicePoint(forViewfinderPoint point: FramePoint) -> FramePoint? {
        point
    }
}

/// A host whose place on screen the test sets, as a window would.
final class ScreenHost: PreviewHostView {
    private var shown = false

    override var isOnScreen: Bool {
        shown
    }

    /// Comes on screen or leaves it, and reports the move as `didMoveToWindow()` does.
    func show(_ isShown: Bool) {
        shown = isShown
        SharedPreviewLayer.hostMoved(self)
    }
}

/// The viewfinder (decision 183): which view a source gets, and the one shared preview layer of
/// each session.
@MainActor
struct ViewfinderTests {
    @Test func aCaptureSessionGetsItsPreviewLayer() {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        #expect(Viewfinder<ViewfinderPlaceholder>.captureSource(source) === source)
    }

    @Test func anyOtherSourceGetsThePlaceholder() {
        #expect(Viewfinder<ViewfinderPlaceholder>.captureSource(StillSource()) == nil)
        #expect(ViewfinderPlaceholder(background: Color(white: 0.12)).background == Color(white: 0.12))
        #expect(ViewfinderPlaceholder(background: .red).background == .red)
    }

    /// A host that comes on screen, as `didMoveToWindow()` reports it.
    func hostOnScreen(_ source: CaptureSessionPreviewSource) -> ScreenHost {
        let host = ScreenHost(source: source)
        host.show(true)
        return host
    }

    func layers(in host: PreviewHostView) -> [PreviewLayerView] {
        host.subviews.compactMap { $0 as? PreviewLayerView }
    }

    @Test func theLayerMovesToTheHostOnScreenLastAndBack() {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let camera = hostOnScreen(source)
        #expect(layers(in: camera).count == 1)
        let shared = layers(in: camera)[0]
        #expect(shared.previewLayer.session === source.session)
        #expect(shared.previewLayer.videoGravity == .resizeAspect)

        let meter = hostOnScreen(source)
        #expect(layers(in: meter) == [shared])
        #expect(layers(in: camera).isEmpty)

        meter.show(false)
        #expect(layers(in: camera) == [shared])
    }

    /// Closing the Light Meter gives the layer back inside the page's animation; the picture must
    /// be at its full size at once, not grow from the meter's small one.
    @Test func theLayerTakesItsNewSizeWithoutAnimating() {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let camera = ScreenHost(source: source)
        camera.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
        let meter = ScreenHost(source: source)
        meter.frame = CGRect(x: 0, y: 0, width: 90, height: 120)
        camera.show(true)
        meter.show(true)
        let shared = layers(in: meter)[0]
        #expect(shared.frame == meter.bounds)

        UIView.animate(withDuration: 1) { meter.show(false) }
        #expect(layers(in: camera) == [shared])
        #expect(shared.frame == camera.bounds)
        #expect((shared.layer.animationKeys() ?? []).isEmpty)
    }

    @Test func aHostDropsTheLayerOfAnEarlierSource() {
        let first = CaptureSessionPreviewSource(session: AVCaptureSession())
        let second = CaptureSessionPreviewSource(session: AVCaptureSession())
        let host = hostOnScreen(first)
        let firstLayer = layers(in: host)[0]
        host.source = second
        #expect(layers(in: host).count == 1)
        #expect(layers(in: host)[0] !== firstLayer)
        #expect(layers(in: host)[0].previewLayer.session === second.session)
        // Setting the same handle again changes nothing.
        let secondLayer = layers(in: host)[0]
        host.source = second
        #expect(layers(in: host) == [secondLayer])
    }

    @Test func aLayerWhoseSessionChangedIsConnectedAgain() {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let view = SharedPreviewLayer.view(for: source)
        view.previewLayer.session = nil
        #expect(SharedPreviewLayer.view(for: source) === view)
        #expect(view.previewLayer.session === source.session)
    }

    @Test func aHostMadeFromACoderIsRefused() throws {
        let archiver = NSKeyedArchiver(requiringSecureCoding: false)
        archiver.finishEncoding()
        let unarchiver = try NSKeyedUnarchiver(forReadingFrom: archiver.encodedData)
        #expect(PreviewHostView(coder: unarchiver) == nil)
    }
}
