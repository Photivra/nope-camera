@_spi(NopeInternals) import NopeCapture
import NopeCore
import SwiftUI
import UIKit

// The views and the scene of a connected monitor's picture (MonitorPicture.swift has the
// decisions). They need a connected display and iOS 27's scene accessory, so they are checked on a
// device with a monitor (docs/TESTING.md, "A clean picture on a monitor").

/// The view on the monitor's screen: the camera's picture alone, over black.
///
/// It follows what the app's viewfinders ask for (``MonitorPictureCenter``) while it is in a
/// window, and shows black while they ask for nothing or the camera delivers no frames.
final class MonitorScreenView: UIView {
    /// The view the frames are drawn into, or `nil` on a device without Metal.
    private let pictureView: TableFrameView?

    /// Starts and stops the frames, or `nil` on a device without Metal.
    private let feed: MonitorFeed?

    /// Where the viewfinders say what to show.
    private let pictureCenter: MonitorPictureCenter

    /// What the viewfinders ask for now.
    private var content: MonitorContent?

    /// Creates the view.
    ///
    /// - Parameter center: Where the viewfinders say what to show.
    init(center: MonitorPictureCenter) {
        pictureCenter = center
        let view = TableFrameView()
        if let renderer = TableFrameRenderer(layer: view.metalLayer, drawsWithoutTable: true) {
            // The picture is drawn no larger than the frames are (``MonitorPictureSize``).
            view.onResize = { [weak renderer] size in
                renderer?.setDrawableSize(MonitorPictureSize.drawableSize(for: size))
            }
            pictureView = view
            feed = MonitorFeed(receiver: renderer)
        } else {
            pictureView = nil
            feed = nil
        }
        super.init(frame: .zero)
        backgroundColor = .black
        // A monitor's picture is the camera's, so Smart Invert leaves it alone, as it does the
        // viewfinder (AGENTS.md, "Accessibility").
        accessibilityIgnoresInvertColors = true
        if let pictureView {
            pictureView.frame = bounds
            pictureView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(pictureView)
        }
    }

    /// Not used: the view is made in code.
    ///
    /// - Parameter coder: The coder.
    required init?(coder: NSCoder) {
        nil
    }

    /// Follows the viewfinders while the view is on the monitor's screen, and stops the frames
    /// when it leaves.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        let owner = ObjectIdentifier(self)
        if window != nil {
            pictureCenter.listen(for: owner) { [weak self] content in self?.show(content) }
        } else {
            pictureCenter.stopListening(for: owner)
            feed?.update(content: content, isOnScreen: false)
        }
    }

    /// Shows what the viewfinders ask for.
    ///
    /// - Parameter content: What to show, or `nil` for black.
    private func show(_ content: MonitorContent?) {
        self.content = content
        pictureView?.isHidden = content == nil
        feed?.update(content: content, isOnScreen: window != nil)
    }
}

/// The view controller of the monitor's screen.
final class MonitorScreenController: UIViewController {
    /// Makes the monitor's picture the controller's view.
    override func loadView() {
        view = MonitorScreenView(center: .shared)
    }

    /// The monitor shows no status bar.
    override var prefersStatusBarHidden: Bool {
        true
    }
}

/// The delegate of the scene the system connects for a monitor while a viewfinder asks for a clean
/// picture (UIKit, "Presenting content on a connected display": a scene with the role
/// `windowExternalDisplayNonInteractive`, which spans the monitor's full screen).
@available(iOS 27.0, *)
final class MonitorSceneDelegate: UIResponder, UIWindowSceneDelegate {
    /// The window on the monitor's screen.
    var window: UIWindow?

    /// Puts the picture's window on the monitor's screen.
    ///
    /// The window is shown but not made key: the app's own window keeps the keyboard and the
    /// hardware shutter buttons.
    ///
    /// - Parameters:
    ///   - scene: The monitor's scene.
    ///   - session: The scene's session.
    ///   - connectionOptions: How it was connected.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = MonitorScreenController()
        window.isHidden = false
        self.window = window
    }

    /// Lets the window go when the monitor is disconnected or the picture is turned off; its view
    /// stops the frames as it leaves the window.
    ///
    /// - Parameter scene: The monitor's scene.
    func sceneDidDisconnect(_ scene: UIScene) {
        window?.isHidden = true
        window = nil
    }
}

/// Registers the monitor's picture with the system for one viewfinder, and says what it shows.
///
/// From iOS 27 the system connects a scene for a connected display only for an app that registered
/// a scene accessory on a view controller in its interface; while the registration is off, or none
/// exists, the system mirrors the device's screen (UIKit, "Presenting content on a connected
/// display"). So the registration is on only while the viewfinder asks for a picture.
///
/// **Assumptions,** to be checked on a device with a monitor: a controller SwiftUI hosts as a child
/// counts as one "in the app's main interface"; the scene stays connected while a sheet covers the
/// camera; and the app needs no `UIApplicationSupportsMultipleScenes` for it.
@available(iOS 27.0, *)
final class MonitorRegistrationController: UIViewController {
    /// The registration, once the view is loaded.
    private var registration: UISceneAccessoryRegistration?

    /// What this viewfinder asks the monitor to show, or `nil` for nothing.
    private var content: MonitorContent?

    /// Registers the picture's scene, off until a picture is asked for.
    override func viewDidLoad() {
        super.viewDidLoad()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        let configuration = UISceneConfiguration()
        configuration.delegateClass = MonitorSceneDelegate.self
        let registration = registerSceneAccessory(.externalNonInteractive(sceneConfiguration: configuration))
        registration.isEnabled = content != nil
        self.registration = registration
    }

    /// Follows what the viewfinder asks for.
    ///
    /// - Parameter content: What to show, or `nil` for nothing: the system then mirrors the
    ///   device's screen, unless another viewfinder asks for a picture.
    func show(_ content: MonitorContent?) {
        self.content = content
        MonitorPictureCenter.shared.set(content, for: ObjectIdentifier(self))
        registration?.isEnabled = content != nil
    }

    /// Withdraws the picture when the viewfinder leaves the interface.
    func withdraw() {
        show(nil)
        if let registration { unregisterSceneAccessory(registration) }
        registration = nil
    }
}

/// Places ``MonitorRegistrationController`` behind a viewfinder.
@available(iOS 27.0, *)
struct MonitorRegistration: UIViewControllerRepresentable {
    /// The preview handle whose frames the monitor shows.
    let source: CaptureSessionPreviewSource

    /// How the monitor shows them, or `nil` for nothing.
    let picture: MonitorPicture?

    /// Creates the registration's view.
    ///
    /// - Parameters:
    ///   - source: The preview handle whose frames the monitor shows.
    ///   - picture: How the monitor shows them, or `nil` for nothing.
    init(source: CaptureSessionPreviewSource, picture: MonitorPicture?) {
        self.source = source
        self.picture = picture
    }

    /// Creates the controller.
    ///
    /// - Parameter context: The representable context.
    /// - Returns: The controller.
    func makeUIViewController(context: Context) -> MonitorRegistrationController {
        let controller = MonitorRegistrationController()
        controller.show(content)
        return controller
    }

    /// Follows a new picture or preview handle.
    ///
    /// - Parameters:
    ///   - controller: The controller.
    ///   - context: The representable context.
    func updateUIViewController(_ controller: MonitorRegistrationController, context: Context) {
        controller.show(content)
    }

    /// Withdraws the picture when the viewfinder leaves the interface.
    ///
    /// - Parameters:
    ///   - controller: The controller.
    ///   - coordinator: The coordinator, which isn't used.
    static func dismantleUIViewController(_ controller: MonitorRegistrationController, coordinator: ()) {
        controller.withdraw()
    }

    /// What the viewfinder asks the monitor to show.
    private var content: MonitorContent? {
        picture.map { MonitorContent(source: source, picture: $0) }
    }
}

/// Adds the monitor's picture to a viewfinder, where the system can show one.
struct MonitorPictureModifier: ViewModifier {
    /// The preview handle whose frames the monitor shows.
    let source: CaptureSessionPreviewSource

    /// How the monitor shows them, or `nil` for nothing.
    let picture: MonitorPicture?

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - source: The preview handle whose frames the monitor shows.
    ///   - picture: How the monitor shows them, or `nil` for nothing.
    init(source: CaptureSessionPreviewSource, picture: MonitorPicture?) {
        self.source = source
        self.picture = picture
    }

    /// The viewfinder, with the registration behind it from iOS 27 on.
    ///
    /// - Parameter content: The viewfinder.
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            // Behind the viewfinder and without a size of its own: it shows nothing here.
            content.background {
                MonitorRegistration(source: source, picture: picture)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        } else {
            content
        }
    }
}
