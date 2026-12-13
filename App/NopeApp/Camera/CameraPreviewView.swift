import AVFoundation
import NopeCapture
import NopeCore
import SwiftUI
import UIKit

/// The live viewfinder for a `CameraPreviewSource`: an `AVCaptureVideoPreviewLayer` for the
/// AVFoundation backend, and a plain dark area for the simulated backend.
///
/// It lives in the app target because `NopeUI` may import only `NopeCore` and SwiftUI, and
/// `NopeCapture` may not import UIKit (AGENTS.md, "Architecture"). The app passes it to
/// `CameraScreen`.
struct Viewfinder: View {
    /// The preview handle from the camera model.
    let source: any CameraPreviewSource

    /// Creates the viewfinder.
    ///
    /// - Parameter source: The preview handle from the camera model.
    init(source: any CameraPreviewSource) {
        self.source = source
    }

    /// The preview layer, or a placeholder when there is no video.
    var body: some View {
        if let capture = source as? CaptureSessionPreviewSource {
            CameraPreviewView(source: capture)
        } else {
            placeholder
        }
    }

    /// The simulated backend's picture: dark gray, or in Debug builds the plain color a UI test
    /// asks for with `-NopeSimulatedViewfinder white`, `yellow` or `black`, to check contrast
    /// over the brightest and darkest scenes (issue #68, "Contrast"; issue #250), or with `target` a white square on black, to
    /// check the focus magnifier enlarges the picture. With
    /// `-NopeSimulatedViewfinderImage <path>`, Debug builds show that still instead, for store
    /// screenshots (``SimulatedViewfinderImage``).
    @ViewBuilder private var placeholder: some View {
        // The Lock Screen capture extension shares this file but not the UI-test scenarios.
        #if DEBUG && !NOPE_CAPTURE_EXTENSION
        if let still = SimulatedViewfinderImage.image {
            SimulatedViewfinderImage.view(still)
        } else if SimulatedCameraLaunch.showsTargetViewfinder {
            SimulatedCameraLaunch.targetViewfinder
        } else {
            SimulatedCameraLaunch.viewfinderColor ?? Color(white: 0.12)
        }
        #else
        Color(white: 0.12)
        #endif
    }
}

/// Shows an `AVCaptureSession` with `AVCaptureVideoPreviewLayer`, upright in every orientation.
///
/// The whole frame is shown (`resizeAspect`), so what is framed is what the 4:3 photo
/// contains. The layer mirrors the front camera's preview by default
/// (`AVCaptureConnection.automaticallyAdjustsVideoMirroring`); saved photos aren't mirrored.
/// `CaptureSessionPreviewSource.connect(_:)` attaches the session and rotates the layer with
/// `AVCaptureDevice.RotationCoordinator`.
///
/// Each session has one preview layer (``SharedPreviewLayer``), whatever the number of these
/// views: the camera screen's viewfinder and the Light Meter page's picture (issue #184) show
/// the same layer, moved to whichever of them came on screen last. A second layer would add a
/// connection to the running session, and attaching one on the main thread froze the camera
/// (see `CameraScreen`).
struct CameraPreviewView: UIViewRepresentable {
    /// The preview handle whose session to show.
    let source: CaptureSessionPreviewSource

    /// Creates the preview view.
    ///
    /// - Parameter source: The preview handle whose session to show.
    init(source: CaptureSessionPreviewSource) {
        self.source = source
    }

    /// Creates a host for the session's shared preview layer.
    ///
    /// - Parameter context: The representable context.
    func makeUIView(context: Context) -> PreviewHostView {
        PreviewHostView(source: source)
    }

    /// Follows a new preview handle, and reconnects the layer if the session changed.
    ///
    /// - Parameters:
    ///   - view: The host.
    ///   - context: The representable context.
    func updateUIView(_ view: PreviewHostView, context: Context) {
        view.source = source
    }
}

/// A view that shows its session's shared preview layer while it is the newest such view on
/// screen (``SharedPreviewLayer``).
final class PreviewHostView: UIView {
    /// The preview handle whose layer to show.
    var source: CaptureSessionPreviewSource {
        // Every SwiftUI update sets it; only a new handle changes who shows the layer.
        didSet { if oldValue !== source { SharedPreviewLayer.hostsChanged(for: source) } }
    }

    /// Creates a host.
    ///
    /// - Parameter source: The preview handle whose layer to show.
    init(source: CaptureSessionPreviewSource) {
        self.source = source
        super.init(frame: .zero)
        backgroundColor = .black
        clipsToBounds = true
    }

    /// Not used: the host is made in code.
    ///
    /// - Parameter coder: The coder.
    required init?(coder: NSCoder) {
        nil
    }

    /// Takes the layer when it comes on screen, and hands it back when it leaves.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        SharedPreviewLayer.hostMoved(self)
    }

    /// Shows the layer's view, filling the host.
    ///
    /// - Parameter view: The shared preview layer's view.
    func adopt(_ view: PreviewLayerView) {
        // A layer of an earlier handle this host showed is no longer wanted here.
        for case let other as PreviewLayerView in subviews where other !== view { other.removeFromSuperview() }
        guard view.superview !== self else { return }
        view.frame = bounds
        addSubview(view)
    }
}

/// The one preview layer of each capture session, and the hosts that show it.
///
/// Moving a layer between views changes no capture connection: the layer keeps its session,
/// rotation and mirroring. The newest host in a window shows it; when that host leaves, the
/// layer goes back to the one before (the camera screen's, under a full-screen cover, comes
/// back with the camera screen).
@MainActor
enum SharedPreviewLayer {
    /// The layer view of each preview handle; an entry goes with its handle.
    private static let views = NSMapTable<CaptureSessionPreviewSource, PreviewLayerView>.weakToStrongObjects()

    /// The hosts, oldest first; a host moves to the end each time it comes on screen.
    private static let hosts = NSHashTable<PreviewHostView>.weakObjects()

    /// The order hosts came on screen, for ``hosts``, which keeps none.
    private static var order: [ObjectIdentifier] = []

    /// The layer view for a preview handle, made and connected the first time.
    ///
    /// - Parameter source: The preview handle.
    /// - Returns: The layer view.
    static func view(for source: CaptureSessionPreviewSource) -> PreviewLayerView {
        if let view = views.object(forKey: source) {
            if view.previewLayer.session !== source.session { source.connect(view.previewLayer) }
            return view
        }
        let view = PreviewLayerView()
        view.previewLayer.videoGravity = .resizeAspect
        view.backgroundColor = .black
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        source.connect(view.previewLayer)
        views.setObject(view, forKey: source)
        return view
    }

    /// Records that a host came on screen or left, and gives the layer to the newest host on
    /// screen.
    ///
    /// - Parameter host: The host.
    static func hostMoved(_ host: PreviewHostView) {
        let id = ObjectIdentifier(host)
        order.removeAll { $0 == id }
        hosts.add(host)
        if host.window != nil { order.append(id) }
        hostsChanged(for: host.source)
    }

    /// Gives a handle's layer to the newest of its hosts in a window, if any.
    ///
    /// - Parameter source: The preview handle.
    static func hostsChanged(for source: CaptureSessionPreviewSource) {
        let live = hosts.allObjects.filter { $0.window != nil && $0.source === source }
        order.removeAll { id in !hosts.allObjects.contains { ObjectIdentifier($0) == id } }
        let newest = live.max { a, b in
            (order.firstIndex(of: ObjectIdentifier(a)) ?? -1) < (order.firstIndex(of: ObjectIdentifier(b)) ?? -1)
        }
        newest?.adopt(view(for: source))
    }
}

/// A view whose backing layer is an `AVCaptureVideoPreviewLayer`, so it resizes with the view.
final class PreviewLayerView: UIView {
    /// Makes the backing layer a preview layer.
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    /// The backing layer.
    var previewLayer: AVCaptureVideoPreviewLayer {
        // The cast always succeeds: layerClass is AVCaptureVideoPreviewLayer.
        layer as! AVCaptureVideoPreviewLayer
    }
}
