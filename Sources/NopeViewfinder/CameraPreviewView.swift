import AVFoundation
@_spi(NopeInternals) import NopeCapture
import NopeCore
import SwiftUI
import UIKit

/// Shows an `AVCaptureSession` with `AVCaptureVideoPreviewLayer`, upright in every orientation.
///
/// Stability: stable since 1.2.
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
///
/// With a color table set (``SwiftUICore/View/viewfinderColorTable(_:)``), the view draws the
/// live frames through the table instead, over the hidden layer (issue #350).
///
/// With a monitor's picture set (``SwiftUICore/View/cleanMonitorPicture(_:)``), a connected monitor
/// shows the live frames alone. They are drawn from the same frames, not shown in a second layer.
public struct CameraPreviewView: View {
    /// The preview handle whose session to show.
    let source: CaptureSessionPreviewSource

    /// The color table to draw the live picture through, or `nil` for the layer as it is.
    @Environment(\.viewfinderColorTable) private var colorTable

    /// What the color table reads.
    @Environment(\.viewfinderColorTableInput) private var tableInput

    /// Creates the preview view.
    ///
    /// - Parameter source: The preview handle whose session to show.
    public init(source: CaptureSessionPreviewSource) {
        self.source = source
    }

    /// The picture a connected monitor shows, or `nil` for none.
    @Environment(\.cleanMonitorPicture) private var monitorPicture

    /// The host of the session's shared preview layer, with the picture for a connected monitor
    /// behind it (``SwiftUICore/View/cleanMonitorPicture(_:)``).
    public var body: some View {
        PreviewHost(source: source, colorTable: colorTable, tableInput: tableInput)
            .modifier(MonitorPictureModifier(source: source, picture: monitorPicture))
    }
}

/// The UIKit host of ``CameraPreviewView``.
struct PreviewHost: UIViewRepresentable {
    /// The preview handle whose session to show.
    let source: CaptureSessionPreviewSource

    /// The color table to draw the live picture through, or `nil`.
    let colorTable: ColorLookupTable?

    /// What the color table reads.
    let tableInput: ViewfinderTableInput

    /// Creates a host for a preview handle.
    ///
    /// - Parameters:
    ///   - source: The preview handle whose session to show.
    ///   - colorTable: The color table to draw the live picture through, or `nil`.
    ///   - tableInput: What the color table reads.
    init(
        source: CaptureSessionPreviewSource, colorTable: ColorLookupTable?,
        tableInput: ViewfinderTableInput = .displayedColor
    ) {
        self.source = source
        self.colorTable = colorTable
        self.tableInput = tableInput
    }

    /// Creates a host for the session's shared preview layer.
    ///
    /// - Parameter context: The representable context.
    /// - Returns: The host.
    func makeUIView(context: Context) -> PreviewHostView {
        let view = PreviewHostView(source: source)
        view.setTable(colorTable, input: tableInput)
        return view
    }

    /// Follows a new preview handle, and reconnects the layer if the session changed.
    ///
    /// - Parameters:
    ///   - view: The host.
    ///   - context: The representable context.
    func updateUIView(_ view: PreviewHostView, context: Context) {
        view.source = source
        view.setTable(colorTable, input: tableInput)
    }
}

/// A view that shows its session's shared preview layer while it is the newest such view on
/// screen (``SharedPreviewLayer``). Not final, so the tests can set where it is on screen.
class PreviewHostView: UIView {
    /// The preview handle whose layer to show.
    var source: CaptureSessionPreviewSource {
        // Every SwiftUI update sets it; only a new handle changes who shows the layer.
        didSet {
            guard oldValue !== source else { return }
            // The table mode belongs to the earlier handle's frames.
            tableMode?.update(table: nil, isOnScreen: false)
            tableMode = nil
            tableView?.removeFromSuperview()
            tableView = nil
            SharedPreviewLayer.hostsChanged(for: source)
            updateTableMode()
        }
    }

    /// The color table to draw the live picture through, or `nil` for the preview layer.
    var colorTable: ColorLookupTable? {
        didSet { if oldValue != colorTable { updateTableMode() } }
    }

    /// What the color table reads. Set it with ``setTable(_:input:)``.
    private(set) var tableInput = ViewfinderTableInput.displayedColor

    /// Sets the color table and what it reads together, so no frame is drawn through a table with
    /// another table's input.
    ///
    /// - Parameters:
    ///   - table: The table, or `nil` for the preview layer.
    ///   - input: What the table reads.
    func setTable(_ table: ColorLookupTable?, input: ViewfinderTableInput) {
        let changesInputOnly = tableInput != input && table == colorTable
        tableInput = input
        colorTable = table
        if changesInputOnly { updateTableMode() }
    }

    /// The table mode, made the first time a table is set; `nil` before, and on a device
    /// without Metal.
    private(set) var tableMode: TableMode?

    /// The view the table mode draws into, while it exists.
    private(set) var tableView: TableFrameView?

    /// Whether the table mode is on: the frames are drawn and the preview layer is hidden.
    var isTableModeActive: Bool {
        tableMode?.isActive ?? false
    }

    /// Makes the table mode the first time a table is set, switches it on or off, and shows the
    /// preview layer or the drawn frames to match.
    func updateTableMode() {
        if tableMode == nil, colorTable != nil, let parts = Self.makeTableParts(source) {
            tableView = parts.view
            tableMode = parts.mode
        }
        let active = tableMode?.update(table: colorTable, input: tableInput, isOnScreen: isOnScreen) ?? false
        if let tableView {
            tableView.isHidden = !active
            if tableView.superview !== self {
                tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                Self.withoutAnimations {
                    tableView.frame = bounds
                    addSubview(tableView)
                    tableView.layoutIfNeeded()
                }
            }
            bringSubviewToFront(tableView)
        }
        for case let layerView as PreviewLayerView in subviews { layerView.isHidden = active }
    }

    /// Makes the table mode's view and switch for a preview handle.
    ///
    /// - Parameter source: The preview handle.
    /// - Returns: The view and the mode, or `nil` on a device without Metal.
    static func makeTableParts(_ source: CaptureSessionPreviewSource) -> (view: TableFrameView, mode: TableMode)? {
        let view = TableFrameView()
        guard let renderer = TableFrameRenderer(layer: view.metalLayer) else { return nil }
        view.onResize = { [weak renderer] size in renderer?.setDrawableSize(size) }
        return (view, TableMode(source: source, receiver: renderer))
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

    /// Whether the host is on screen: in a window.
    var isOnScreen: Bool {
        window != nil
    }

    /// Takes the layer when it comes on screen, and hands it back when it leaves.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        SharedPreviewLayer.hostMoved(self)
        updateTableMode()
    }

    /// Shows the layer's view, filling the host at once.
    ///
    /// The layer comes from a host of another size while a page opens or closes, often inside that
    /// page's own animation. With animations on, UIKit animates the view's new frame from the other
    /// host's size at the top left corner. Core Animation's implicit animations are turned off
    /// too (`CATransaction.setDisableActions(_:)`), for the layers the preview layer may hold of
    /// its own, which belong to no view (**assumption**, to be checked on a device). The layout is
    /// done here so that it falls inside the same transaction.
    ///
    /// - Parameter view: The shared preview layer's view.
    func adopt(_ view: PreviewLayerView) {
        // A layer of an earlier handle this host showed is no longer wanted here.
        for case let other as PreviewLayerView in subviews where other !== view { other.removeFromSuperview() }
        view.isHidden = isTableModeActive
        guard view.superview !== self else { return }
        Self.withoutAnimations {
            view.frame = bounds
            insertSubview(view, at: 0)
            view.layoutIfNeeded()
        }
    }

    /// Makes changes with UIKit's and Core Animation's animations off, also inside another
    /// animation, so a picture placed while a page opens or closes has its size at once.
    ///
    /// - Parameter changes: The changes.
    private static func withoutAnimations(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        UIView.performWithoutAnimation(changes)
        CATransaction.commit()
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
        if host.isOnScreen { order.append(id) }
        hostsChanged(for: host.source)
    }

    /// Gives a handle's layer to the newest of its hosts in a window, if any.
    ///
    /// - Parameter source: The preview handle.
    static func hostsChanged(for source: CaptureSessionPreviewSource) {
        let live = hosts.allObjects.filter { $0.isOnScreen && $0.source === source }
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
