import NopeCapture
import NopeCore
import SwiftUI

/// The live viewfinder for a camera's preview source (decision 183): the session's preview layer
/// for the AVFoundation backend (``CameraPreviewView``), and a placeholder for any other source,
/// such as the simulated backend.
///
/// Stability: stable since 1.2.
///
/// Pass it to `CameraScreen` as the viewfinder:
///
/// ```swift
/// CameraScreen(model: model, settings: settings) { source in
///     Viewfinder(source: source, background: Color(white: 0.12))
/// }
/// ```
///
/// The live picture fills the view by aspect fit (`resizeAspect`): the whole frame is shown,
/// never cropped. That stays fixed: the color table mode (``SwiftUICore/View/viewfinderColorTable(_:)``)
/// draws its frames the same way, and an app's layout relies on what is framed being what the
/// photo contains.
///
/// It is a module of its own because `NopeUI` may import only `NopeCore` and SwiftUI, and
/// `NopeCapture` may not import UIKit (AGENTS.md, "Architecture").
public struct Viewfinder<Placeholder: View>: View {
    /// The preview handle from the camera model.
    let source: any CameraPreviewSource

    /// What is shown for a source without video.
    let placeholder: Placeholder

    /// Creates the viewfinder with a placeholder of the app's own.
    ///
    /// - Parameters:
    ///   - source: The preview handle from the camera model.
    ///   - placeholder: What to show for a source without video.
    public init(source: any CameraPreviewSource, @ViewBuilder placeholder: () -> Placeholder) {
        self.source = source
        self.placeholder = placeholder()
    }

    /// The preview layer, or the placeholder when there is no video.
    public var body: some View {
        if let capture = Self.captureSource(source) {
            CameraPreviewView(source: capture)
        } else {
            placeholder
        }
    }

    /// The capture session's preview handle, when the source has one.
    ///
    /// - Parameter source: The preview handle from the camera model.
    /// - Returns: The AVFoundation preview handle, or `nil` for any other source.
    static func captureSource(_ source: any CameraPreviewSource) -> CaptureSessionPreviewSource? {
        source as? CaptureSessionPreviewSource
    }
}

extension Viewfinder where Placeholder == ViewfinderPlaceholder {
    /// Creates the viewfinder with the standard placeholder, a plain area of the app's color
    /// (decision 211, item A19).
    ///
    /// - Parameters:
    ///   - source: The preview handle from the camera model.
    ///   - background: The color shown for a source without video. Required: the package has no
    ///     default. A dark color keeps the contrast the controls have over a dark scene.
    public init(source: any CameraPreviewSource, background: Color) {
        self.init(source: source) { ViewfinderPlaceholder(background: background) }
    }
}

/// The standard placeholder for a source without video: a plain area of the app's color.
///
/// Stability: stable since 1.2.
public struct ViewfinderPlaceholder: View {
    /// The color of the area.
    let background: Color

    /// Creates the placeholder.
    ///
    /// - Parameter background: The color of the area. Required: the package has no default
    ///   (decision 211, item A19).
    public init(background: Color) {
        self.background = background
    }

    /// The plain area.
    public var body: some View {
        background
    }
}
