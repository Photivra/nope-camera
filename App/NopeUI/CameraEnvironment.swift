import NopeCore
import SwiftUI

/// Which way up the person holds an iPhone whose camera layout stays in portrait, so icons and
/// text blocks can turn to read upright (issue #68, "Landscape (iPhone)").
///
/// The app target sets it from the device's orientation with ``SwiftUICore/EnvironmentValues/cameraUprightRotation``.
/// On iPad the interface itself rotates, so the app leaves it at ``portrait``.
public enum UprightRotation: Equatable, Sendable {
    /// Upright in portrait: nothing turns.
    case portrait

    /// The device is turned so its top points left (`UIDeviceOrientation.landscapeLeft`):
    /// content turns 90 degrees clockwise.
    case landscapeLeft

    /// The device is turned so its top points right (`UIDeviceOrientation.landscapeRight`):
    /// content turns 90 degrees counterclockwise.
    case landscapeRight

    /// The angle that turns content upright for the person.
    var angle: Angle {
        switch self {
        case .portrait: .zero
        case .landscapeLeft: .degrees(90)
        case .landscapeRight: .degrees(-90)
        }
    }

    /// Whether the device is on its side, so content turns a quarter turn.
    var isSideways: Bool { self != .portrait }

    /// The turn upright content needs in a window, given the device's orientation: none in a
    /// window that is regular in both size classes (``CameraLayout/isRegularSize(horizontal:vertical:)``),
    /// because that window rotates with the device, as on iPad and on the unfolded inner display
    /// of a foldable iPhone, where the system turns the interface whatever the app asks.
    ///
    /// - Parameter isRegularSize: Whether the window is regular in both size classes.
    /// - Returns: This rotation in a portrait-only window, otherwise ``portrait``.
    func inWindow(isRegularSize: Bool) -> UprightRotation {
        isRegularSize ? .portrait : self
    }
}

/// Clears ``SwiftUICore/EnvironmentValues/cameraUprightRotation`` in a window that rotates with
/// the device, so icons and text aren't turned twice: once by the interface and again as
/// upright units. The size classes come from the environment, so the same rule covers an iPad
/// and both displays of a foldable iPhone, and changes as it folds or unfolds.
struct WindowUprightRotation: ViewModifier {
    /// Which way up the person holds the device, from the app.
    @Environment(\.cameraUprightRotation) private var rotation

    /// The horizontal size class.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// The vertical size class.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Creates the modifier. It reads everything from the environment.
    init() {}

    /// The content, with the rotation its window needs.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        content.environment(
            \.cameraUprightRotation,
            rotation.inWindow(
                isRegularSize: CameraLayout.isRegularSize(horizontal: horizontalSizeClass, vertical: verticalSizeClass)))
    }
}

/// Leaves the camera undrawn, with only its background, in an iPhone window lying on its side
/// (``SwiftUICore/EnvironmentValues/hidesCameraInSidewaysWindow``). The iPhone's camera is laid out in
/// portrait only, and its window lies on its side only for a sheet. The window turns back once the
/// sheet has closed; until then the camera behind it was laid out for the sideways window, with its
/// controls squeezed and turned the wrong way.
struct HidesCameraInSidewaysWindow: ViewModifier {
    /// Whether the app keeps its camera in portrait.
    @Environment(\.hidesCameraInSidewaysWindow) private var hidesCamera

    /// The vertical size class: compact in an iPhone window lying on its side.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Creates the modifier. It reads everything from the environment.
    init() {}

    /// The camera, drawn or not.
    ///
    /// - Parameter content: The camera, without its background.
    func body(content: Content) -> some View {
        content.opacity(hidesCamera && verticalSizeClass == .compact ? 0 : 1)
    }
}

extension EnvironmentValues {
    /// Whether the camera isn't drawn while its window is compact in height, as an iPhone's window lying
    /// on its side for a sheet. `false` by default, for an app whose camera turns with the window. The
    /// app target sets it on iPhone.
    @Entry public var hidesCameraInSidewaysWindow = false

    /// Whether the person chose the theme's color for recording (Theme Color for Recording in
    /// Settings, Video). `false` by default, so a drawing of the record button elsewhere, as in Quick
    /// Start, is red. ``CameraReadyView`` sets it.
    @Entry var choosesThemeColorForRecording = false

    /// Whether the live viewfinder is drawn in Red Viewfinder's red: `true` while Night Mode and
    /// Red Viewfinder are both on (decision 204 (a)). ``CameraScreen`` sets it on the viewfinder
    /// it gets from the app target, which then draws the picture through its brightness-to-red
    /// color table; `NopeUI` can't, because the table mode is in the viewfinder module. `false`
    /// by default: the picture as the camera sees it.
    @Entry public var drawsViewfinderInRed = false

    /// The safe area's top, leading and trailing insets that ``SystemBarsModifier`` keeps while the
    /// status bar is hidden, in points; the bottom is always zero. The camera lays its picture out
    /// with these instead of measuring them once more inside the kept padding: hiding the bar frees an
    /// inset and the padding gives it back within one frame, and SwiftUI then reported only the first
    /// of the two changes. The open iPhone Duo held like a book lost its side strip and its open gate
    /// picture shrank from 867 to 747 points (iOS 27.2 Simulator).
    @Entry var keptBarInsets = EdgeInsets()

    /// Where the camera's list starts in the camera's coordinate space, in points, or `nil` outside the
    /// list of the accessibility text sizes. A line in it is beside iPadOS's window buttons by its place
    /// with the list at its top, so nothing moves sideways while the list scrolls.
    @Entry var cameraListOrigin: CGPoint?

    /// Which way up the person holds the iPhone, for the camera layout's upright icons and text.
    /// ``UprightRotation/portrait`` by default.
    @Entry public var cameraUprightRotation: UprightRotation = .portrait

    /// Opens the app's page in the Settings app, for the Open Settings buttons (camera access
    /// declined, photos access declined). `nil` hides those buttons, so an interface without a
    /// way to open Settings shows no button that does nothing. The app target sets it with
    /// `UIApplication.openSettingsURLString`.
    @Entry public var openAppSettings: CameraAction?

    /// Opens the Photos app, for Open in Photos in the Last Photo viewer and among Last Photo's
    /// VoiceOver actions (issue #36; docs/design/BUILD-SPEC.md, 3.14). A tap on Last Photo opens
    /// the viewer, not Photos. `nil` hides Open in Photos, as in the Lock Screen camera. The app
    /// target sets it; it runs only when the person taps.
    @Entry public var openPhotosApp: CameraAction?

    /// Whether to behave as with VoiceOver or Switch Control on, which the Simulator can't run:
    /// the focus square and Lock then never fade (docs/design/device-feedback-1.0.md, section 5).
    /// `false` by default; the app sets it only for a UI test launch argument.
    @Entry public var simulatesAssistiveTechnology = false

    /// Called with `true` when the camera screen presents Settings or another sheet, and `false`
    /// when it closes. The iPhone app keeps the camera layout in portrait and lets sheets rotate
    /// (issue #68, "Settings and sheets rotate normally"); it uses this to allow rotation while a
    /// sheet is open.
    @Entry public var cameraPresentsSheet = SheetPresentationAction { _ in }

    /// Sets the appearance of the window the camera screen is in, and of its window scene: dark,
    /// whatever the device's light or dark setting, or light for a theme with dark text on a light
    /// background. The app target sets it. `nil` (the default) makes the camera screen ask with
    /// `preferredColorScheme(_:)`.
    @Entry public var windowAppearance: WindowAppearanceAction?

    /// Where the screens learn whether their scene is active (issue #136):
    /// `SceneActivitySource.system` by default, the app's scene phase. The Lock Screen camera
    /// sets `SceneActivitySource.shownWhileRunning`, because the scene phase it is given stays
    /// `background` while it is on screen, which would keep the privacy cover over its camera.
    @Entry public var sceneActivitySource: SceneActivitySource = .system

    /// Whether the scene is active, in the background, or in between, as the screens act on it:
    /// the system's scene phase read through ``sceneActivitySource``. The screens read this and
    /// never `scenePhase` itself.
    var sceneActivity: PrivacyCoverRule.ScenePhase {
        sceneActivitySource.phase(reported: PrivacyCoverModifier.phase(of: scenePhase))
    }
}

/// An action the app target supplies to the camera screen, such as opening Settings. Call it
/// like a function.
public struct CameraAction: Sendable {
    /// Performs the action.
    private let handler: @MainActor @Sendable () -> Void

    /// Creates an action.
    ///
    /// - Parameter handler: Performs the action, on the main actor.
    public init(_ handler: @escaping @MainActor @Sendable () -> Void) {
        self.handler = handler
    }

    /// Performs the action.
    @MainActor public func callAsFunction() {
        handler()
    }
}

/// Tells the app target that the camera screen opened or closed a sheet. Call it like a
/// function with `true` or `false`.
public struct SheetPresentationAction: Sendable {
    /// Handles the change.
    private let handler: @MainActor @Sendable (Bool) -> Void

    /// Creates an action.
    ///
    /// - Parameter handler: Handles the change: `true` when a sheet opens, `false` when it
    ///   closes, on the main actor.
    public init(_ handler: @escaping @MainActor @Sendable (Bool) -> Void) {
        self.handler = handler
    }

    /// Handles the change.
    ///
    /// - Parameter isPresented: Whether a sheet is open.
    @MainActor public func callAsFunction(_ isPresented: Bool) {
        handler(isPresented)
    }
}

/// Turns a block of content upright as one unit while the iPhone is on its side, and gives it
/// the turned size in the layout, so neighbors make room for it.
///
/// It measures the content's natural size, turns it a quarter turn, and swaps the frame's width
/// and height. With `sidewaysWidth`, text wraps at that width before turning, for banners.
///
/// The measured size settles (``settledSize(_:measured:)``): it is rounded up to whole points,
/// and within a point of the size in use it only grows. The turned frame can sit at a
/// fractional position, where the content measured a third of a point larger or smaller; taking
/// every such measurement made the frame move, the content measure again, and so on without end,
/// which kept the main thread busy (a sideways iPhone at the largest text size with manual controls on; UI test
/// testEveryManualControlIsSettableInLandscapeAtTheLargestTextSize).
struct UprightUnit: ViewModifier {
    /// The width the content wraps at while sideways, or `nil` for its natural width.
    let sidewaysWidth: CGFloat?

    /// The most the content may be tall while sideways, before turning, in points: the room
    /// across the window it turns into. `nil` for no limit. Only content that scrolls (or
    /// otherwise fits a smaller height) should be given one.
    let sidewaysMaxHeight: CGFloat?

    /// Which way up the person holds the device.
    @Environment(\.cameraUprightRotation) private var rotation

    /// The content's measured size before turning.
    @State private var size: CGSize = .zero

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - sidewaysWidth: The width the content wraps at while sideways, or `nil` for its
    ///     natural width.
    ///   - sidewaysMaxHeight: The most the content may be tall while sideways, in points, or
    ///     `nil` for no limit.
    init(sidewaysWidth: CGFloat?, sidewaysMaxHeight: CGFloat? = nil) {
        self.sidewaysWidth = sidewaysWidth
        self.sidewaysMaxHeight = sidewaysMaxHeight
    }

    /// The content, turned when the device is on its side.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        if rotation.isSideways {
            sized(content)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size = Self.settledSize(size, measured: $0) }
                .rotationEffect(rotation.angle)
                .frame(width: size.height, height: size.width)
        } else {
            content
        }
    }

    /// The size to lay out with, given the size in use and a new measurement: the measurement
    /// rounded up to whole points, so the frame is never smaller than the content. Within a point
    /// of the size in use, in both dimensions, the size only grows, so sub-point changes can't
    /// make it go back and forth; a larger change is taken as it is.
    ///
    /// - Parameters:
    ///   - current: The size in use.
    ///   - measured: The content's new measured size.
    /// - Returns: The size to lay out with.
    static func settledSize(_ current: CGSize, measured: CGSize) -> CGSize {
        let rounded = CGSize(width: measured.width.rounded(.up), height: measured.height.rounded(.up))
        let isSmallChange = abs(rounded.width - current.width) <= 1 && abs(rounded.height - current.height) <= 1
        guard isSmallChange else { return rounded }
        return CGSize(width: max(current.width, rounded.width), height: max(current.height, rounded.height))
    }

    /// The content at its natural size, or wrapped at the sideways width.
    ///
    /// - Parameter content: The content.
    @ViewBuilder private func sized(_ content: Content) -> some View {
        if let sidewaysWidth, let sidewaysMaxHeight {
            // Turned, the content's height runs across the window; without a limit a tall panel
            // ran past both sides of it (424 points on a 402-point window; iPhone 18 Pro
            // Simulator, iOS 27.2, OverlapUITests testMatrixLandscapeLeft).
            HuggingHeight(maxHeight: sidewaysMaxHeight) { content }
                .frame(width: sidewaysWidth)
                .fixedSize(horizontal: false, vertical: true)
        } else if let sidewaysWidth {
            content.frame(width: sidewaysWidth).fixedSize(horizontal: false, vertical: true)
        } else {
            content.fixedSize()
        }
    }
}

extension View {
    /// Turns this block upright as one unit while the iPhone is on its side.
    ///
    /// - Parameters:
    ///   - sidewaysWidth: The width text wraps at while sideways, or `nil` for the natural
    ///     width.
    ///   - sidewaysMaxHeight: The most the block may be tall while sideways, before turning, in
    ///     points, or `nil` for no limit. Give one only to a block that scrolls.
    func uprightUnit(sidewaysWidth: CGFloat? = nil, sidewaysMaxHeight: CGFloat? = nil) -> some View {
        modifier(UprightUnit(sidewaysWidth: sidewaysWidth, sidewaysMaxHeight: sidewaysMaxHeight))
    }
}

extension View {
    /// Wraps the camera in something that takes only the touches inside its own frame, without the
    /// camera losing those below and beside the safe area.
    ///
    /// `onCameraCaptureEvent` puts what it is applied to in a view of its own, which ends at the safe
    /// area: a control drawn below, such as the record button under a wide video's picture, was seen
    /// there but took no touch (measured on iOS 27.2, 2026-12-29; issue #439). The same held for the
    /// controls in the strip beside the safe area of a closed iPhone Duo. Here that view reaches the
    /// screen's lower edge and both its sides, and the camera inside keeps its size and its place. The
    /// keyboard doesn't change it.
    ///
    /// - Parameter wrap: Applies the wrapping modifier to the camera it is given.
    /// - Returns: The wrapped camera.
    public func reachingLowerEdge<Wrapped: View>(
        @ViewBuilder wrap: @escaping (LowerEdgeContent<Self>) -> Wrapped
    ) -> some View {
        GeometryReader { proxy in
            wrap(LowerEdgeContent(content: self, size: proxy.size, insets: proxy.safeAreaInsets))
                // The wider frame starts at the screen's leading edge, not at the safe area's.
                .padding(.leading, -proxy.safeAreaInsets.leading)
        }
        .ignoresSafeArea(.keyboard)
    }
}

/// A view that keeps its size and place in a frame that reaches the screen's lower edge and sides
/// (`reachingLowerEdge(wrap:)`).
public struct LowerEdgeContent<Content: View>: View {
    /// The view.
    let content: Content

    /// The view's own size, in points: the safe area's.
    let size: CGSize

    /// The safe area's insets, in points; the top one is not used.
    let insets: EdgeInsets

    /// Creates the view in its larger frame.
    ///
    /// - Parameters:
    ///   - content: The view.
    ///   - size: The view's own size, in points: the safe area's.
    ///   - insets: The safe area's insets, in points; the top one is not used.
    init(content: Content, size: CGSize, insets: EdgeInsets) {
        self.content = content
        self.size = size
        self.insets = insets
    }

    /// The view in the larger frame.
    public var body: some View {
        content
            .padding(.leading, insets.leading)
            .padding(.trailing, insets.trailing)
            .padding(.bottom, insets.bottom)
            .frame(width: size.width + insets.leading + insets.trailing, height: size.height + insets.bottom)
    }
}
